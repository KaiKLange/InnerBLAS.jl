# Run one type and entry mode per fresh Julia process; see README.md.
using InnerBLAS, LinearAlgebra, Random
const IB = InnerBLAS
BLAS.set_num_threads(1)

function driver_pairs(alg)
    pairs = Set{String}()
    for method in methods(IB.gemm_unpacked_blocks!), mi in Base.specializations(method)
        mi isa Core.MethodInstance || continue
        sig = mi.specTypes
        sig isa DataType || continue
        p = sig.parameters
        length(p) >= 6 && p[2] === typeof(alg.unpacked) || continue
        isdefined(mi, :cache) && mi.cache isa Core.CodeInstance || continue
        push!(pairs, string(p[5], '/', p[6]))
    end
    return join(sort!(collect(pairs)), ',')
end

function warm_character!(fa, fb, alpha, A, B, beta, C, alg)
    f() = IB.gemm!(fa[], fb[], alpha[], A, B, beta[], C, alg)
    f(); f()
    bytes = minimum(@allocated(f()) for _ in 1:5)
    times = [(@elapsed begin
                  for _ in 1:1000
                      f()
                  end
              end) / 1000 for _ in 1:10]
    return minimum(times), bytes
end
function warm_wrapper!(alpha, a, b, beta, C, alg)
    f() = IB.gemm!(alpha[], a, b, beta[], C, alg)
    f(); f()
    bytes = minimum(@allocated(f()) for _ in 1:5)
    times = [(@elapsed begin
                  for _ in 1:1000
                      f()
                  end
              end) / 1000 for _ in 1:10]
    return minimum(times), bytes
end

T = getfield(Base, Symbol(ARGS[1]))
mode = ARGS[2]
mode in ("character", "wrapper", "cached_tuned") || error("unknown entry mode")
profile = IB.gemm_profile(T, :avx512)
alg = profile.bysize
if mode == "cached_tuned"
    field = T === Float32 ? :f32 : T === Float64 ? :f64 : T === ComplexF32 ? :c32 : :c64
    IB.cached_profile!(() -> profile, getproperty(IB.TUNED_PROFILES, field)())
    alg = IB.Tuned()
end
rng = MersenneTwister(1813)
A, B, C0 = (rand(rng, T, 65, 65) for _ in 1:3)
alpha, beta = real(T)(0.75), real(T)(0.25)
# Warm the diagnostic before the measured entry. It does not invoke GEMM.
println("before\t", driver_pairs(profile.bysize))
for form in (T <: Real ? ("NN", "TT") : ("NN", "TT", "CC"))
    C = copy(C0)
    fa, fb = form[1], form[2]
    a = fa == 'N' ? A : fa == 'T' ? transpose(A) : adjoint(A)
    b = fb == 'N' ? B : fb == 'T' ? transpose(B) : adjoint(B)
    args = mode == "wrapper" ? (alpha, a, b, beta, C, alg) :
           (fa, fb, alpha, A, B, beta, C, alg)
    result = @timed Base.invokelatest(IB.gemm!, args...)
    println("call\t", T, '\t', mode, '\t', form, '\t', result.time, '\t',
            result.compile_time, '\t', result.bytes)
    println("pairs\t", form, '\t', driver_pairs(profile.bysize))
    flush(stdout)
end
# Validate values only after all compilation observations, using BLAS-free Reference.
for form in (T <: Real ? ("NN", "TT") : ("NN", "TT", "CC")), n in (8, 65)
    local A, B, C0 = (rand(rng, T, n, n) for _ in 1:3)
    C = copy(C0)
    fa, fb = form[1], form[2]
    a = fa == 'N' ? A : fa == 'T' ? transpose(A) : adjoint(A)
    b = fb == 'N' ? B : fb == 'T' ? transpose(B) : adjoint(B)
    args = mode == "wrapper" ? (alpha, a, b, beta, C, alg) :
           (fa, fb, alpha, A, B, beta, C, alg)
    Base.invokelatest(IB.gemm!, args...)
    expected = IB.gemm!(fa, fb, alpha, A, B, beta, copy(C0), IB.Reference())
    @assert isapprox(C, expected; rtol=32n * eps(real(T)), atol=32n * eps(real(T)))
    stats = mode == "wrapper" ?
        warm_wrapper!(Ref(alpha), a, b, Ref(beta), C, alg) :
        warm_character!(Ref(fa), Ref(fb), Ref(alpha), A, B, Ref(beta), C, alg)
    println("warm\t", T, '\t', mode, '\t', form, '\t', n, '\t', stats[1], '\t', stats[2])
    flush(stdout)
end
