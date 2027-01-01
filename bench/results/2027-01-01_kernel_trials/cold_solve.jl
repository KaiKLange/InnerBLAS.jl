# Run in a fresh process for each revision, mode and sample. Example:
# julia --startup-file=no --compiled-modules=existing --project=. -t1 cold_solve.jl public Float64 avx512
# "typed" estimates the cost with known side and operation before editing the
# public entry. "dynamic" takes the same flags from run-time Char arguments.
# "all" also times the first transpose and right calls after the left solve.
using InnerBLAS, Random, LinearAlgebra
const IB = InnerBLAS
BLAS.set_num_threads(1)

left!(A, B, ws, alg) = IB.trsm!('L', 'L', 'N', 'N', 0.5, A, B, ws, alg)
transposed!(A, B, ws, alg) = IB.trsm!('L', 'L', 'T', 'N', 0.5, A, B, ws, alg)
right!(A, B, ws, alg) = IB.trsm!('R', 'L', 'N', 'N', 0.5, A, B, ws, alg)
typed!(A, B, ws, alg) = IB.trsm_checked!(Val(true), false, IB.NoTrans(), false,
                                         0.5, A, B, ws, alg)
@noinline dynamic!(A, B, ws, alg, side, trans) =
    IB.trsm!(side, 'L', trans, 'N', 0.5, A, B, ws, alg)

function warm(f, A, B, seed, ws, alg, flags...)
    times = zeros(UInt64, 31)
    copyto!(B, seed)
    f(A, B, ws, alg, flags...)
    copyto!(B, seed)
    bytes = @allocated f(A, B, ws, alg, flags...)
    for i in eachindex(times)
        copyto!(B, seed)
        t = time_ns()
        f(A, B, ws, alg, flags...)
        times[i] = time_ns() - t
    end
    return sort!(times)[16] / 1e3, bytes
end

function probe(mode, ::Type{T}, profile) where {T}
    rng = Xoshiro(1)
    n = 128
    A = randn(rng, T, n, n) ./ n
    for i in 1:n
        A[i, i] += 3
    end
    seed = randn(rng, T, n, n)
    B = similar(seed)
    ws = zeros(UInt8, 1 << 25)
    alg = IB.Fast(IB.gemm_profile(T, profile))
    jobs = Any[]
    if mode == "typed"
        push!(jobs, (typed!, 'L', 'N', ()))
    elseif mode == "dynamic"
        push!(jobs, (dynamic!, 'L', 'N', ('L', 'N')))
    elseif mode in ("public", "all")
        push!(jobs, (left!, 'L', 'N', ()))
        if mode == "all"
            push!(jobs, (transposed!, 'L', 'T', ()), (right!, 'R', 'N', ()))
        end
    else
        error("choose public, typed, dynamic or all")
    end
    println("type,profile,mode,side,trans,cold_s,cold_bytes,warm_us,bytes")
    for (f, side, trans, flags) in jobs
        copyto!(B, seed)
        GC.gc()
        cold = @timed Base.invokelatest(f, A, B, ws, alg, flags...)
        first = copy(B)
        us, bytes = Base.invokelatest(warm, f, A, B, seed, ws, alg, flags...)
        ref = IB.trsm!(side, 'L', trans, 'N', 0.5, A, copy(seed), IB.Reference())
        @assert isequal(first, ref) && isequal(B, ref)
        @assert bytes == 0
        println(join((T, profile, mode, side, trans, cold.time, cold.bytes, us, bytes), ','))
        flush(stdout)
    end
end

probe(get(ARGS, 1, "public"), getfield(Base, Symbol(get(ARGS, 2, "Float64"))),
      Symbol(get(ARGS, 3, "avx512")))

# Check the warm cost of the final groups separately from compilation.
function tails(::Type{T}, profile) where {T}
    rng = Xoshiro(2)
    alg = IB.Fast(IB.gemm_profile(T, profile))
    println("order,columns,median_us,bytes")
    for m in (96, 128, 512)
        A = randn(rng, T, m, m) ./ m
        A[diagind(A)] .+= T(3)
        for n in (m == 96 ? (8:16) : (120:131))
            seed = randn(rng, T, m, n)
            B = similar(seed)
            ws = zeros(UInt8, IB.trsm_workspace_size(T, 'L', m, n, alg))
            us, bytes = warm(left!, A, B, seed, ws, alg)
            @assert bytes == 0
            reference = BLAS.trsm('L', 'L', 'N', 'N', T(0.5), A, seed)
            @assert isapprox(B, reference; rtol=16m * eps(real(T)))
            if !IB.trsm_blocks(T, true, m, n)
                @assert isequal(B, IB.trsm!('L', 'L', 'N', 'N', 0.5, A, copy(seed),
                                            IB.Reference()))
            end
            println(join((m, n, us, bytes), ','))
        end
        flush(stdout)
    end
end

if "--tails" in ARGS
    tails(getfield(Base, Symbol(ARGS[2])), Symbol(ARGS[3]))
end
