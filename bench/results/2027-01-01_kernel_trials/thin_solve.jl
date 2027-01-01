# julia --startup-file=no -t1 --project=. thin_solve.jl [ComplexF32|ComplexF64] [--extended]
# The x86-64 entry selects a policy. It executes native instructions on every host.
using InnerBLAS, LinearAlgebra, Random
const IB = InnerBLAS
BLAS.set_num_threads(1)

function timed(f, B, B0)
    copyto!(B, B0)
    start = time_ns()
    f()
    return (time_ns() - start) / 1e3
end

function checked(f, B, B0, ws)
    timed(f, B, B0)
    filled = count(!=(0xa5), ws)
    copyto!(B, B0)
    @assert (@allocated f()) == 0
    return copy(B), filled
end

function trial(::Type{T}, m, n, uplo, trans, fa::F, seed) where {T,F}
    rng = Xoshiro(seed)
    A = randn(rng, T, m, m) ./ m
    A[diagind(A)] .+= T(2)
    B0 = randn(rng, T, m, n)
    B = copy(B0)
    alpha = T(0.5 - 0.25im)
    alg = IB.Fast(IB.gemm_profile(T, :avx512))
    nativews = fill(0xa5, IB.trsm_workspace_size(T, 'L', m, n, alg))
    x86ws = fill(0xa5, IB.trsm_fast_workspace(T, 'L', m, n, alg, :x86_64))
    native() = IB.trsm!('L', uplo, trans, 'N', alpha, A, B, nativews, alg)
    x86() = IB.trsm_checked!(true, uplo == 'U', fa, false, alpha, A, B, x86ws, alg,
                             Val(:x86_64))
    X, xn = checked(native, B, B0, nativews)
    Y, yn = checked(x86, B, B0, x86ws)
    @assert reinterpret(UInt8, vec(X)) == reinterpret(UInt8, vec(Y))
    ref = BLAS.trsm('L', uplo, trans, 'N', alpha, A, B0)
    @assert isapprox(Y, ref; rtol=64 * m * eps(real(T)))
    x, y = zeros(23), zeros(23)
    for i in eachindex(x)
        if isodd(i)
            x[i] = timed(native, B, B0)
            y[i] = timed(x86, B, B0)
        else
            y[i] = timed(x86, B, B0)
            x[i] = timed(native, B, B0)
        end
    end
    med(v) = sort(v)[12]
    println(join((Sys.ARCH, T, m, n, uplo, trans, seed, length(nativews), length(x86ws),
                  xn, yn, med(x), med(y), round(med(y ./ x); digits=4)), ","))
    flush(stdout)
end

println("arch,type,m,n,uplo,trans,seed,native_bytes,x86_bytes,native_written,x86_written,native_us,x86_us,paired_ratio")
cases = [(ComplexF64, 448, 8, 'L', 'N'), (ComplexF64, 512, 8, 'U', 'N'),
         (ComplexF32, 448, 24, 'L', 'N'), (ComplexF32, 500, 31, 'U', 'N'),
         (ComplexF64, 480, 31, 'L', 'C'), (ComplexF64, 512, 31, 'L', 'C'),
         (ComplexF64, 512, 16, 'L', 'C')]
if "--extended" in ARGS
    append!(cases, [(T, m, n, u, 'N') for T in (ComplexF32, ComplexF64)
                    for m in (447, 448, 480, 500, 501, 512, 513) for n in (7, 8, 12, 16, 23, 24, 31, 32)
                    for u in ('L', 'U')])
    append!(cases, [(ComplexF64, m, n, 'L', t) for t in ('C', 'T')
                    for m in (479, 480, 512, 513, 1000) for n in (16, 30, 31)])
end
for (T, m, n, uplo, trans) in unique(cases)
    (isempty(ARGS) || first(ARGS) == "--extended" || first(ARGS) == string(T)) || continue
    trial(T, m, n, uplo, trans, IB.op_flag(trans, T), 20270101)
end
