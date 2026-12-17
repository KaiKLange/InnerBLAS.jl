include("study.jl")

# Overlap the final 16 rows with the preceding block, finishing before any
# stores so that the old y is still available for nonzero beta.
struct End16 <: IB.Algorithm end
IB.loop_algorithm(::End16) = IB.default_gemv(Float32)
IB.check_algorithm(f::Symbol, ::End16, arrays::AbstractArray...) =
    IB.check_algorithm(f, IB.default_gemv(Float32), arrays...)

function IB.symv_kernel!(::End16, lay::IB.Layout, uplo::IB.UpLo, herm::Val,
                         alpha::Float32, A::AbstractMatrix{Float32}, x::Vector{Float32},
                         beta::Float32, y::Vector{Float32}, n::Int,
                         ws::Union{IB.Workspace,Nothing})
    upper = uplo isa IB.Upper
    @assert n >= 16 && stride(A,1) == 1
    n % 16 == 0 && return IB.symv_row_blocks!(IB.default_gemv(Float32), upper, herm,
                                              alpha, A, x, beta, y, n)
    first = n - 15
    a = IB.ColumnAddress(A)
    GC.@preserve A x y begin
        t = zero(IB.Vec{16,Float32})
        if upper
            # The prefix lies across columns. Transpose complete blocks,
            # gathering the last few rows from the stored triangle.
            j = 1
            while j + 15 < first
                t = IB.symv_side_step(Val(16), true, false, a, x, t, j, first)
                j += 16
            end
            @inbounds for i in j:first-1
                v = IB.Vec{16,Float32}(ntuple(k -> A[i, first+k-1], Val(16)))
                t = IB.symv_step(t, v, x[i])
            end
        else
            @inbounds for j in 1:first-1
                t = IB.symv_step(t, IB.column_load(Val(16), a, first, j), x[j])
            end
        end
        t = IB.symv_diagonal_steps(Val(16), upper, false, a, x, t, first)
        last = IB.finish(alpha, beta, t, IB.LayoutLoad(IB.UnitStride(), y, first))
        for r in 1:16:first-1
            sums = IB.symv_block_sums(Val(16), Val(1), upper, false, a, x, n, r)
            IB.symv_block_store!(sums, alpha, beta, y, r)
        end
        IB.yput!(IB.UnitStride(), y, first, last)
    end
    return nothing
end

function fixture(A, u, x, y0, beta)
    n = length(x)
    y = copy(y0)
    expected = 0.7f0 * (Symmetric(Matrix(A), Symbol(u)) * x)
    iszero(beta) || (expected .+= beta .* y0)
    ws = zeros(UInt8, IB.symv_workspace_size(Float32, n, IB.Fast()))
    rows = IB.default_gemv(Float32)
    fused = IB.fused_symv(rows, Float32)
    function arm(alg)
        run = () -> IB.symv!(u, 0.7f0, A, x, beta, y, ws, alg)
        copyto!(y, y0)
        run()
        copyto!(y, y0)
        @assert (@allocated run()) == 0
        ratio = norm(y - expected) / (8n * eps(Float32) * norm(expected))
        @assert 0 <= ratio <= 1
        return (; run, ratio, bits=copy(reinterpret(UInt32,y)))
    end
    arms = map(arm, (IB.Fast(), rows, End16(), fused, fused))
    @assert arms[2].bits == arms[3].bits && arms[4].bits == arms[5].bits
    @assert arms[1].bits == arms[n <= (u == 'U' ? 64 : 80) ? 2 : 4].bits
    return (; arms, y, y0)
end

function inputs(seed, n, padded, u, beta)
    rng = Xoshiro(seed)
    M = randn(rng, Float32, n, n)
    A = padded ? copyto!(view(Matrix{Float32}(undef,128,n), 2:n+1, :), M) : M
    for j in 1:n, i in 1:n
        (u == 'U' ? i > j : i < j) && (A[i,j] = NaN32)
    end
    return fixture(A, u, randn(rng,Float32,n),
                   iszero(beta) ? fill(NaN32,n) : randn(rng,Float32,n), beta)
end

@noinline function sample(run::F, y, y0, reps) where F
    total = UInt64(0)
    for _ in 1:reps
        copyto!(y, y0)
        start = time_ns()
        Base.donotdelete(run())
        total += time_ns() - start
    end
    return total / reps
end

function measure(xs, j, reps)
    values = zeros(callers)
    ready = Threads.Atomic{Int}(0)
    Threads.@threads :static for i in eachindex(xs)
        x = xs[i]
        Threads.atomic_add!(ready, 1)
        while ready[] < callers
            GC.safepoint()
        end
        values[i] = sample(x.arms[j].run, x.y, x.y0, reps)
    end
    return maximum(values)
end

function sweep(seed, warm)
    rng = Xoshiro(seed)
    rows = Dict[]
    orders = warm ? [31, 64] : [29:35; 39; 40; 47:49; 55; 63:65; 71; 79:81; 95:97; 111; 112]
    cases = [(n,p,u,b) for n in orders for p in (false,true) for u in "UL" for b in (0f0,-0.3f0)]
    for (n,p,u,b) in shuffle!(rng, cases)
        xs = [inputs(seed + 100n + i, n, p, u, b) for i in 1:callers]
        reps = clamp(ceil(Int, 65000 / measure(xs, 1, 32)), 24, 512)
        times = zeros(5, 10)
        order = collect(1:5)
        for pass in axes(times,2)
            isodd(pass) ? shuffle!(rng, order) : reverse!(order)
            for j in order
                times[j,pass] = measure(xs, j, reps)
            end
        end
        push!(rows, Dict("case"=>join((n,p,u,b), "/"), "reps"=>reps,
                         "ratio"=>maximum(a.ratio for x in xs for a in x.arms),
                         "times"=>collect.(eachrow(times))))
    end
    return rows
end
study(sweep, parse(Int, ARGS[1]), ARGS[2])
