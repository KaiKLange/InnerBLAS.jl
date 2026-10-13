# Run each type/profile/form in a fresh process from the repository root.
using InnerBLAS, LinearAlgebra, Random
const IB = InnerBLAS
BLAS.set_num_threads(1)
function probe(::Type{T}, profile, form) where {T}
    rng = MersenneTwister(713)
    A, B, C = (rand(rng, T, 65, 65) for _ in 1:3)
    alg = IB.gemm_profile(T, profile).unpacked
    a = form[1] == 'T' ? transpose(A) : A
    b = form[2] == 'T' ? transpose(B) : B
    # Prevent inference of this profile-selecting caller from compiling extra
    # entry specializations within the timer. Compile only the actual call.
    first = @timed Base.invokelatest(IB.gemm!, T(0.75), a, b, T(0.25), C, alg)
    println("first\t", T, '\t', profile, '\t', form, '\t', typeof(alg), '\t',
            first.time, '\t', first.compile_time, '\t', first.bytes)
    flush(stdout)
    for n in (16, 31, 64, 65, 128)
        A, B, C = (rand(rng, T, n, n) for _ in 1:3)
        a = form[1] == 'T' ? transpose(A) : A
        b = form[2] == 'T' ? transpose(B) : B
        runtime(a, b, C, alg, T)
    end
end
function runtime(a, b, C, alg, ::Type{T}) where {T}
    f() = IB.gemm!(T(0.75), a, b, T(0.25), C, alg)
    f(); f()
    samples = Float64[]
    for _ in 1:15
        t = @elapsed for _ in 1:100
            f()
        end
        push!(samples, t / 100)
    end
    bytes = @allocated f()
    println("warm\t", T, '\t', size(C, 1), '\t', minimum(samples), '\t', bytes)
    flush(stdout)
end
probe(getfield(Base, Symbol(ARGS[1])), Symbol(ARGS[2]), ARGS[3])
