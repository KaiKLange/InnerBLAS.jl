# Use a fresh process for each row and the same Julia flags for each revision.
# julia --project=ENV cold_bench.jl sycong ComplexF64 forward 2 2 9
# julia --project=ENV cold_bench.jl sycong Float64 reverse 65 17 9
# julia --project=ENV cold_bench.jl gemmt ComplexF64 rows 37 9
# sycong TYPE forward|reverse [m n repeats] uses a caller-owned workspace.
# gemm|gemmt|syrk TYPE rows|both [n repeats] varies only the first operand.
# Clocks exclude package loading, setup, restoration and validation.
using InnerBLAS, LinearAlgebra, Random
const IB = InnerBLAS
const op = Symbol(ARGS[1])
const T = Dict("Float32"=>Float32, "Float64"=>Float64,
               "ComplexF32"=>ComplexF32, "ComplexF64"=>ComplexF64)[ARGS[2]]
const mode = ARGS[3]
arg(i, default) = length(ARGS) >= i ? parse(Int, ARGS[i]) : default
const reps = op === :sycong ? arg(6, 9) : arg(5, 9)
@assert reps > 0
BLAS.set_num_threads(1)
IB.check_environment()
println("julia=", VERSION, " cpu=", Sys.CPU_NAME, " threads=", Threads.nthreads(),
        " package=", pathof(IB), " args=", join(ARGS, ','))
stamp() = (time_ns(), Base.cumulative_compile_time_ns()[1])

# Keep the hot call in a specialized caller. Repeat the first call there
# before collecting samples, so compiling the measurement code costs nothing.
function warm(run::F, restore!, check) where {F}
    restore!()
    check(run())
    times = Float64[]
    bytes = Int[]
    compile = Float64[]
    for _ in 1:reps
        restore!()
        sample = @timed run()
        check(sample.value)
        push!(times, 1e6 * sample.time)
        push!(bytes, sample.bytes)
        push!(compile, sample.compile_time)
    end
    if op !== :sycong
        @assert iszero(maximum(bytes))
    end
    println("warm_us_median=", sort!(times)[cld(reps, 2)], " warm_us_min=", first(times),
            " warm_bytes_min=", minimum(bytes), " warm_bytes_max=", maximum(bytes),
            " warm_compile_s_max=", maximum(compile))
    flush(stdout)
end

# Dynamic invocation keeps compilation of the concrete caller inside the
# first clock. Julia's counter omits some Enzyme LLVM work, so report both.
function trial(label, run, restore!, check)
    Base.@nospecialize run
    println("case=", label)
    flush(stdout)
    restore!()
    start = stamp()
    result = Base.invokelatest(run)
    stop = stamp()
    peak = Sys.maxrss()
    check(result)
    println("first_s=", (stop[1] - start[1]) / 1e9,
            " first_compile_s=", (stop[2] - start[2]) / 1e9, " peak_bytes=", peak)
    flush(stdout)
    Base.invokelatest(warm, run, restore!, check)
end

product!(::Val{:gemm}, a, A, B, C) = IB.gemm!('N', 'N', a, A, B, zero(a), C)
product!(::Val{:gemmt}, a, A, B, C) = IB.gemmt!('L', 'N', 'N', a, A, B, zero(a), C)
product!(::Val{:syrk}, a, A, B, C) = IB.syrk!('L', 'N', a, A, zero(a), C)

function stepped_case(label, A, B, C)
    a = real(T)(0.75)
    X = Matrix(A)
    ref = a * X * (op === :syrk ? transpose(X) : B)
    n = size(C, 1)
    function check(result)
        @assert result === C
        if op === :gemm
            @assert isapprox(C, ref; rtol=12n * eps(real(T)))
        else
            @assert all(isnan(C[i, j]) for j in 1:n for i in 1:(j - 1))
            @assert isapprox(tril(C), tril(ref); rtol=12n * eps(real(T)))
        end
    end
    run = () -> product!(Val(op), a, A, B, C)
    trial(string(label, " strides=", strides(A)), run, () -> fill!(C, T(NaN)), check)
end

Base.cumulative_compile_timing(true)
stamp()
Base.invokelatest(identity, nothing)
if op === :sycong
    using Enzyme
    @assert mode in ("forward", "reverse")
    const (m, n) = arg(4, 2), arg(5, 2)
    @assert m > 0 && n > 0
    const rng = Xoshiro(20261025)
    const (A, U, C) = randn(rng, T, m, m), randn(rng, T, m, n), randn(rng, T, n, n)
    const (dA, dU, dC) = randn(rng, T, m, m), randn(rng, T, m, n), randn(rng, T, n, n)
    const (A0, U0, C0, ΔA, ΔU, ΔC) = map(copy, (A, U, C, dA, dU, dC))
    const G = randn(rng, T, n, n)
    const (α, β) = real(T)(0.7), real(T)(0.2)
    const alg = IB.Split(IB.Fast())
    const ws = zeros(UInt8, IB.sycong_workspace_size(T, 'T', m, n, alg))
    const annotations = (Const('L'), Const('T'), Const('U'), Const(α), Duplicated(A, dA),
                         Duplicated(U, dU), Const(β), Duplicated(C, dC), Const(ws), Const(alg))
    # Keep a wrapper so the differentiated body calls the package's custom rule.
    update!(args...) = IB.sycong!(args...)
    if mode == "forward"
        run_ad() = Enzyme.autodiff(ForwardWithPrimal, update!, Duplicated, annotations...)
    else
        run_ad() = Enzyme.autodiff(Reverse, update!, Const, annotations...)
    end
    function restore_ad!()
        copyto!(C, C0)
        if mode == "forward"
            copyto!(dA, ΔA)
            copyto!(dU, ΔU)
            copyto!(dC, ΔC)
        else
            fill!(dA, zero(T))
            fill!(dU, zero(T))
            copyto!(dC, G)
        end
    end
    const (S, ΔS) = Matrix(Symmetric(A0, :U)), Matrix(Symmetric(ΔA, :U))
    const primal = α * transpose(U0) * S * U0 + β * C0
    const tangent = α * (transpose(ΔU) * S * U0 + transpose(U0) * ΔS * U0 +
                         transpose(U0) * S * ΔU) + β * ΔC
    const W = tril(G)
    const H = α * conj.(U0) * W * adjoint(U0)
    close_enough(x, y) = isapprox(x, y; rtol=32(m+n) * eps(real(T)))
    function check_ad(result)
        @assert A == A0 && U == U0 && triu(C, 1) == triu(C0, 1)
        @assert close_enough(tril(C), tril(primal))
        if mode == "forward"
            @assert result[1] === dC && result[2] === C
            @assert dA == ΔA && dU == ΔU && triu(dC, 1) == triu(ΔC, 1)
            @assert close_enough(tril(dC), tril(tangent))
        else
            @assert close_enough(dA, triu(H) + triu(transpose(H), 1))
            @assert close_enough(dU, α * conj.(S * U0) * (W + transpose(W)))
            @assert close_enough(tril(dC), β * W) && triu(dC, 1) == triu(G, 1)
        end
    end
    println("enzyme=", Base.pkgversion(Enzyme), " workspace_bytes=", length(ws))
    trial(mode, run_ad, restore_ad!, check_ad)
else
    @assert op in (:gemm, :gemmt, :syrk) && mode in ("rows", "both")
    let n = arg(4, 37), rng = Xoshiro(7729)
        @assert n > 0
        P, B, C = randn(rng, T, 2n, 2n), randn(rng, T, n, n), zeros(T, n, n)
        rows = view(P, 1:2:2n, 1:n)
        both = view(P, 1:2:2n, 1:2:2n)
        same = view(P, 1:2:2n, 1:1:n)
        @assert typeof(rows) !== typeof(both) && typeof(both) === typeof(same) && rows == same
        stepped_case(:unit, view(P, 1:n, 1:n), B, C)
        cases = ((:rows, rows), (:both, both))
        for (label, input) in (mode == "rows" ? cases : reverse(cases))
            stepped_case(label, input, B, C)
        end
        stepped_case(:same, same, B, C)
        stepped_case(:negative, view(P, 2n:-2:1, 2n:-2:1), B, C)
    end
end
