# julia --startup-file=no -t1 --project=<test environment> forward.jl [Float64|ComplexF64] [repeats]
# Measure the registered forward rule directly, excluding restoration and checks.
using InnerBLAS, EnzymeCore, LinearAlgebra, Random
using EnzymeCore: EnzymeRules, Duplicated, Const
const IB = InnerBLAS
BLAS.set_num_threads(1)
function probe(::Type{T}, m, n, repeats) where {T}
    rng = Xoshiro(20261025)
    A, U, C = randn(rng, T, m, m), randn(rng, T, m, n), randn(rng, T, n, n)
    dA, dU, dC = randn(rng, T, m, m), randn(rng, T, m, n), randn(rng, T, n, n)
    A0, U0, C0, ΔA, ΔU, ΔC = map(copy, (A, U, C, dA, dU, dC))
    α, β = real(T)(0.7), real(T)(0.2)
    alg = IB.Split(IB.Fast())
    ws = zeros(UInt8, IB.sycong_workspace_size(T, 'T', m, n, alg))
    args = (Const('L'), Const('T'), Const('U'), Const(α), Duplicated(A, dA),
            Duplicated(U, dU), Const(β), Duplicated(C, dC), Const(ws), Const(alg))
    cfg = EnzymeRules.FwdConfig{true,true,1,false,false}()
    run() = EnzymeRules.forward(cfg, Const(IB.sycong!), Duplicated, args...)
    S, ΔS = Symmetric(A0, :U), Symmetric(ΔA, :U)
    P = α * transpose(U0) * S * U0 + β * C0
    dP = α * (transpose(ΔU) * S * U0 + transpose(U0) * ΔS * U0 +
              transpose(U0) * S * ΔU) + β * ΔC
    times, bytes = zeros(repeats), zeros(Int, repeats)
    for k in -2:repeats
        copyto!(C, C0)
        copyto!(dC, ΔC)
        trial = @timed run()
        r = trial.value
        @assert r.val === C && r.dval === dC && A == A0 && U == U0 && dA == ΔA && dU == ΔU
        @assert triu(C, 1) == triu(C0, 1) && triu(dC, 1) == triu(ΔC, 1)
        @assert isapprox(tril(C), tril(P); rtol=32(m+n)*eps(real(T)))
        @assert isapprox(tril(dC), tril(dP); rtol=32(m+n)*eps(real(T)))
        if k > 0
            times[k], bytes[k] = 1e6 * trial.time, trial.bytes
        end
    end
    println(join((T,m,n,length(ws),sort!(times)[cld(repeats,2)],minimum(bytes),maximum(bytes)), ","))
    flush(stdout)
end
println("# Julia ",VERSION," ",Sys.CPU_NAME," threads=",Threads.nthreads()," ",pathof(IB))
println("type,m,n,workspace_bytes,median_us,min_bytes,max_bytes")
types = isempty(ARGS) ? (Float64,ComplexF64) : (Dict("Float64"=>Float64,"ComplexF64"=>ComplexF64)[ARGS[1]],)
for T in types, (m,n) in ((2,2),(65,17))
    probe(T,m,n,length(ARGS) < 2 ? 31 : parse(Int,ARGS[2]))
end
