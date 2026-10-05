# Run from the repository root on an Apple M1 with normal power mode:
# VECLIB_MAXIMUM_THREADS=1 julia --startup-file=no --project=bench -t1 \
#     doc/measurements/m1_dot_axpy_20261004/exact.jl > \
#     doc/measurements/m1_dot_axpy_20261004/exact.csv
# Each variant of a case uses the same arrays. The smallest and largest sizes
# reproduce the per-vector sizes of the earlier comparison; the middle sizes
# distinguish L2 behavior from capacity effects.

include("../level1_accelerate_m1_20261004/measure.jl")

function candidates(op, ::Type{T}) where {T<:Union{Float32,Float64}}
    if op == "dotc"
        return T === Float32 ? ((32, 2), (32, 1)) : ((16, 2), (16, 1))
    end
    return T === Float32 ? ((32, 4), (32, 1)) : ((16, 4), (16, 8))
end

function exact_dot(rng, ::Type{T}, bytes) where {T<:Union{Float32,Float64}}
    n = bytes ÷ sizeof(T)
    x, y = randn(rng, T, n), randn(rng, T, n)
    fdefault = () -> IB.dotc(x, y)
    fapple = () -> apple_dotc(x, y)
    check_reduction(fdefault(), fapple(), x, y)
    variants = NamedTuple[(name="innerblas_default", call=fdefault,
                           reset=() -> nothing)]
    for (W, U) in candidates("dotc", T)
        alg = IB.Vectorized{W,U}()
        f = () -> IB.dotc(x, y, alg)
        check_reduction(f(), fapple(), x, y)
        push!(variants, (name="innerblas_W$(W)_U$(U)", call=f,
                         reset=() -> nothing))
    end
    push!(variants, (name="accelerate", call=fapple, reset=() -> nothing))
    measure_case("dotc", T, bytes, variants; rounds=9)
end

function exact_axpy(rng, ::Type{T}, bytes) where {T<:Union{Float32,Float64}}
    n = bytes ÷ sizeof(T)
    x, y0 = randn(rng, T, n), randn(rng, T, n)
    y = copy(y0)
    a = T(0.625)
    reset = () -> copyto!(y, y0)
    fdefault = () -> IB.axpy!(a, x, y)
    fapple = () -> apple_axpy!(a, x, y)
    variants = NamedTuple[(name="innerblas_default", call=fdefault, reset=reset)]
    for (W, U) in candidates("axpy", T)
        alg = IB.Vectorized{W,U}()
        f = () -> IB.axpy!(a, x, y, alg)
        push!(variants, (name="innerblas_W$(W)_U$(U)", call=f, reset=reset))
    end
    push!(variants, (name="accelerate", call=fapple, reset=reset))
    expected = similar(y0)
    @. expected = a * x + y0
    for v in variants
        v.reset()
        v.call()
        all(isapprox.(y, expected; rtol=32eps(T), atol=32eps(T))) ||
            error("axpy mismatch: $(v.name), $T, $bytes bytes per vector")
    end
    measure_case("axpy", T, bytes, variants; rounds=9)
end

function exact_main()
    get(ENV, "VECLIB_MAXIMUM_THREADS", "") == "1" ||
        error("Set VECLIB_MAXIMUM_THREADS=1 before Julia starts")
    Threads.nthreads() == 1 || error("Run with one Julia thread")
    println("# time_utc=", now(UTC), " commit=",
            strip(read(`git rev-parse HEAD`, String)), " cpu=", Sys.CPU_NAME,
            " julia=", VERSION, " blas_threads=", BLAS.get_num_threads(),
            " veclib_maximum_threads=", ENV["VECLIB_MAXIMUM_THREADS"])
    println("op,type,n,vector_bytes,variant,pass,ns_per_call,allocated_bytes,reps")
    rng = Xoshiro(20261004)
    for T in (Float32, Float64), bytes in (2^15, 2^20, 2^21, 2^22)
        exact_dot(rng, T, bytes)
        exact_axpy(rng, T, bytes)
    end
end

abspath(PROGRAM_FILE) == @__FILE__() && exact_main()
