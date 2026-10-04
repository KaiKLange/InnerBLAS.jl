# Run from the repository root on macOS:
# VECLIB_MAXIMUM_THREADS=1 julia --startup-file=no --project=bench -t1 \
#     doc/measurements/level1_accelerate_m1_20261004/measure.jl > results.csv
# The direct CBLAS calls use Accelerate's modern ILP64 entry points. Julia's
# LinearAlgebra.BLAS points to OpenBLAS in this environment, not Accelerate.

using InnerBLAS, LinearAlgebra, Random, Statistics, Printf, Dates

const IB = InnerBLAS
const ACCELERATE = "/System/Library/Frameworks/Accelerate.framework/Accelerate"
const ONE = Clong(1)
BLAS.set_num_threads(1)

for (T, letter, nrm_letter, R) in ((Float32, "s", "s", Float32),
                                   (Float64, "d", "d", Float64),
                                   (ComplexF32, "c", "sc", Float32),
                                   (ComplexF64, "z", "dz", Float64))
    copy_sym = Symbol("cblas_", letter, raw"copy$NEWLAPACK$ILP64")
    nrm_sym = Symbol("cblas_", nrm_letter, raw"nrm2$NEWLAPACK$ILP64")
    @eval function apple_copy!(y::Vector{$T}, x::Vector{$T})
        ccall(($(QuoteNode(copy_sym)), ACCELERATE), Cvoid,
              (Clong, Ptr{$T}, Clong, Ptr{$T}, Clong),
              Clong(length(x)), x, ONE, y, ONE)
        return y
    end
    @eval function apple_nrm2(x::Vector{$T})
        return ccall(($(QuoteNode(nrm_sym)), ACCELERATE), $R,
                     (Clong, Ptr{$T}, Clong), Clong(length(x)), x, ONE)
    end
end

for (T, letter) in ((Float32, "s"), (Float64, "d"))
    axpy_sym = Symbol("cblas_", letter, raw"axpy$NEWLAPACK$ILP64")
    dot_sym = Symbol("cblas_", letter, raw"dot$NEWLAPACK$ILP64")
    @eval function apple_axpy!(a::$T, x::Vector{$T}, y::Vector{$T})
        ccall(($(QuoteNode(axpy_sym)), ACCELERATE), Cvoid,
              (Clong, $T, Ptr{$T}, Clong, Ptr{$T}, Clong),
              Clong(length(x)), a, x, ONE, y, ONE)
        return y
    end
    @eval function apple_dotc(x::Vector{$T}, y::Vector{$T})
        return ccall(($(QuoteNode(dot_sym)), ACCELERATE), $T,
                     (Clong, Ptr{$T}, Clong, Ptr{$T}, Clong),
                     Clong(length(x)), x, ONE, y, ONE)
    end
end

for (T, letter) in ((ComplexF32, "c"), (ComplexF64, "z"))
    axpy_sym = Symbol("cblas_", letter, raw"axpy$NEWLAPACK$ILP64")
    dotc_sym = Symbol("cblas_", letter, raw"dotc_sub$NEWLAPACK$ILP64")
    dotu_sym = Symbol("cblas_", letter, raw"dotu_sub$NEWLAPACK$ILP64")
    @eval function apple_axpy!(a::Ref{$T}, x::Vector{$T}, y::Vector{$T})
        ccall(($(QuoteNode(axpy_sym)), ACCELERATE), Cvoid,
              (Clong, Ref{$T}, Ptr{$T}, Clong, Ptr{$T}, Clong),
              Clong(length(x)), a, x, ONE, y, ONE)
        return y
    end
    @eval function apple_dotc(x::Vector{$T}, y::Vector{$T}, out::Ref{$T})
        ccall(($(QuoteNode(dotc_sym)), ACCELERATE), Cvoid,
              (Clong, Ptr{$T}, Clong, Ptr{$T}, Clong, Ref{$T}),
              Clong(length(x)), x, ONE, y, ONE, out)
        return out[]
    end
    @eval function apple_dotu(x::Vector{$T}, y::Vector{$T}, out::Ref{$T})
        ccall(($(QuoteNode(dotu_sym)), ACCELERATE), Cvoid,
              (Clong, Ptr{$T}, Clong, Ptr{$T}, Clong, Ref{$T}),
              Clong(length(x)), x, ONE, y, ONE, out)
        return out[]
    end
end

@noinline function timed_reps(f::F, reps::Int) where {F}
    start = time_ns()
    for _ in 1:reps
        Base.donotdelete(f())
    end
    return time_ns() - start
end

function measure_case(op, ::Type{T}, bytes, variants; rounds=7,
                      target_ns=8_000_000) where {T}
    n = bytes ÷ sizeof(T)
    for v in variants
        v.reset()
        v.call()
        v.reset()
    end
    allocated = Dict(v.name => @allocated(v.call()) for v in variants)
    pilots = Float64[]
    for v in variants
        v.reset()
        push!(pilots, timed_reps(v.call, 4) / 4)
    end
    reps = clamp(ceil(Int, target_ns / max(maximum(pilots), 50)), 1, 100_000)
    GC.gc()
    was_enabled = GC.enable(false)
    try
        for pass in 1:rounds
            order = isodd(pass) ? variants : reverse(variants)
            for v in order
                v.reset()
                ns = timed_reps(v.call, reps) / reps
                @printf("%s,%s,%d,%d,%s,%d,%.3f,%d,%d\n", op, string(T), n,
                        bytes, v.name, pass, ns, allocated[v.name], reps)
                flush(stdout)
            end
        end
    finally
        GC.enable(was_enabled)
    end
    return nothing
end

real_type(::Type{T}) where {T<:Real} = T
real_type(::Type{Complex{T}}) where {T} = T

function check_reduction(a, b, x, y)
    R = real_type(eltype(x))
    scale = sum(i -> abs(x[i]) * abs(y[i]), eachindex(x))
    abs(a - b) <= 32 * eps(R) * max(scale, one(R)) ||
        error("dot mismatch: $a versus $b")
end

# The benchmark uses normal random inputs, so a compensated Float64 sum of
# squares gives an independent norm reference without overflow or underflow.
normal_square(z::Real) = Float64(z)^2
normal_square(z::Complex) = Float64(real(z))^2 + Float64(imag(z))^2

function reference_nrm2(x)
    total = 0.0
    correction = 0.0
    for z in x
        term = normal_square(z) - correction
        next = total + term
        correction = (next - total) - term
        total = next
    end
    return sqrt(total)
end

function copy_cases(rng, ::Type{T}) where {T}
    for bytes in (2^15, 2^22, 2^24, 2^26)
        n = bytes ÷ sizeof(T)
        x = randn(rng, T, n)
        ys = [similar(x) for _ in 1:4]
        alg = IB.default_algorithm(IB.copy!, ys[1], x)
        W, U = typeof(alg).parameters
        temporal = IB.Vectorized{W,U}()
        streamed = IB.Streaming{W,U}(0)
        variants = [
            (name="innerblas_default", call=() -> IB.copy!(ys[1], x), reset=() -> nothing),
            (name="innerblas_temporal", call=() -> IB.copy!(ys[2], x, temporal),
             reset=() -> nothing),
            (name="innerblas_stream", call=() -> IB.copy!(ys[3], x, streamed),
             reset=() -> nothing),
            (name="accelerate", call=() -> apple_copy!(ys[4], x), reset=() -> nothing),
        ]
        for v in variants
            v.call()
        end
        all(y -> isequal(y, x), ys) || error("copy mismatch: $T $bytes")
        measure_case("copy", T, bytes, variants)
    end
end

function fill_cases(rng, ::Type{T}) where {T}
    for bytes in (2^22, 2^24, 2^26)
        n = bytes ÷ sizeof(T)
        ys = [Vector{T}(undef, n) for _ in 1:3]
        a = T(0.625)
        alg = IB.default_algorithm(IB.fill!, ys[1])
        W, U = typeof(alg).parameters
        temporal = IB.Vectorized{W,U}()
        streamed = IB.Streaming{W,U}(0)
        variants = [
            (name="innerblas_default", call=() -> IB.fill!(ys[1], a), reset=() -> nothing),
            (name="innerblas_temporal", call=() -> IB.fill!(ys[2], a, temporal),
             reset=() -> nothing),
            (name="innerblas_stream", call=() -> IB.fill!(ys[3], a, streamed),
             reset=() -> nothing),
        ]
        for v in variants
            v.call()
        end
        all(y -> all(z -> isequal(z, a), y), ys) || error("fill mismatch: $T $bytes")
        measure_case("fill", T, bytes, variants)
    end
end

function axpy_cases(rng, ::Type{T}) where {T}
    for bytes in (2^15, 2^22, 2^25)
        n = bytes ÷ sizeof(T)
        x, y0 = randn(rng, T, n), randn(rng, T, n)
        yi, ya = copy(y0), copy(y0)
        a = T(0.625)
        apple_a = T <: Complex ? Ref{T}(a) : a
        variants = [
            (name="innerblas", call=() -> IB.axpy!(a, x, yi),
             reset=() -> copyto!(yi, y0)),
            (name="accelerate", call=() -> apple_axpy!(apple_a, x, ya),
             reset=() -> copyto!(ya, y0)),
        ]
        for v in variants
            v.reset()
            v.call()
        end
        R = real_type(T)
        all(isapprox.(yi, ya; rtol=32eps(R), atol=32eps(R))) ||
            error("axpy mismatch: $T $bytes")
        measure_case("axpy", T, bytes, variants)
    end
end

function dot_cases(rng, ::Type{T}) where {T}
    for bytes in (2^15, 2^22, 2^25)
        n = bytes ÷ sizeof(T)
        x, y = randn(rng, T, n), randn(rng, T, n)
        for op in (T <: Real ? ("dotc",) : ("dotc", "dotu"))
            out = Ref{T}(zero(T))
            fi = op == "dotc" ? () -> IB.dotc(x, y) : () -> IB.dotu(x, y)
            fa = T <: Real ? () -> apple_dotc(x, y) :
                 op == "dotc" ? () -> apple_dotc(x, y, out) :
                                () -> apple_dotu(x, y, out)
            check_reduction(fi(), fa(), x, y)
            variants = [(name="innerblas", call=fi, reset=() -> nothing),
                        (name="accelerate", call=fa, reset=() -> nothing)]
            measure_case(op, T, bytes, variants)
        end
    end
end

function nrm2_cases(rng, ::Type{T}) where {T}
    for bytes in (2^15, 2^22, 2^25)
        n = bytes ÷ sizeof(T)
        x = randn(rng, T, n)
        fi, fa = () -> IB.nrm2(x), () -> apple_nrm2(x)
        R = real_type(T)
        reference = reference_nrm2(x)
        tolerance = 512eps(R) * reference
        for (name, value) in (("InnerBLAS", fi()), ("Accelerate", fa()))
            abs(value - reference) <= tolerance ||
                error("nrm2 mismatch: $name $T $bytes, $value versus $reference")
        end
        variants = [(name="innerblas", call=fi, reset=() -> nothing),
                    (name="accelerate", call=fa, reset=() -> nothing)]
        measure_case("nrm2", T, bytes, variants)
    end
end

function main()
    get(ENV, "VECLIB_MAXIMUM_THREADS", "") == "1" ||
        error("Set VECLIB_MAXIMUM_THREADS=1 before Julia starts")
    Threads.nthreads() == 1 || error("Run with one Julia thread")
    println("# time_utc=", now(UTC), " commit=",
            strip(read(`git rev-parse HEAD`, String)), " cpu=", Sys.CPU_NAME,
            " julia=", VERSION, " blas=", BLAS.get_config(),
            " blas_threads=", BLAS.get_num_threads(),
            " veclib_maximum_threads=", ENV["VECLIB_MAXIMUM_THREADS"])
    println("op,type,n,vector_bytes,variant,pass,ns_per_call,allocated_bytes,reps")
    rng = Xoshiro(20261004)
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        println(stderr, "Measuring ", T)
        copy_cases(rng, T)
        fill_cases(rng, T)
        axpy_cases(rng, T)
        dot_cases(rng, T)
        nrm2_cases(rng, T)
    end
end

abspath(PROGRAM_FILE) == @__FILE__() && main()
