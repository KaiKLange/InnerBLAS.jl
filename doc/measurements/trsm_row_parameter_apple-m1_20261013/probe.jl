using InnerBLAS, LinearAlgebra, Random
const IB = InnerBLAS
BLAS.set_num_threads(1)
function warm(alg, A, B0, B)
    alpha = Ref(real(eltype(A))(0.75))
    side, uplo, trans, diag = Ref('L'), Ref('U'), Ref('N'), Ref('N')
    f() = (copyto!(B, B0); IB.trsm!(side[], uplo[], trans[], diag[], alpha[], A, B, alg))
    f(); f()
    bytes = minimum(@allocated(f()) for _ in 1:5)
    seconds = minimum((@elapsed begin
        for _ in 1:200
            f()
        end
    end) / 200 for _ in 1:7)
    return seconds, bytes
end
function retained(f)
    sum(mi isa Core.MethodInstance && isdefined(mi, :cache) && mi.cache isa Core.CodeInstance
        for method in methods(f) for mi in Base.specializations(method); init=0)
end
T = getfield(Base, Symbol(ARGS[1]))
W = 32 ÷ sizeof(real(T))
rng = MersenneTwister(913)
A = randn(rng, T, 17, 17) + 30I
B0 = randn(rng, T, 17, 9)
for kb in (1, 2, 4)
    alg = IB.Unpacked{W,1,6,1,kb}()
    B = copy(B0)
    r = @timed Base.invokelatest(IB.trsm!, 'L', 'U', 'N', 'N', real(T)(0.75), A, B, alg)
    println("call\t", T, '\t', kb, '\t', r.time, '\t', r.compile_time, '\t', r.bytes)
    for f in (IB.trsm_checked!, IB.trsm_kernel!, IB.trsm_left!, IB.trsm_right!)
        println("instances\t", kb, '\t', nameof(f), '\t', retained(f))
    end
    isdefined(IB, :trsm_unpacked!) &&
        println("instances\t", kb, "\ttrsm_unpacked!\t", retained(IB.trsm_unpacked!))
    flush(stdout)
end
expected = IB.trsm!('L', 'U', 'N', 'N', real(T)(0.75), A, copy(B0), IB.Reference())
for kb in (1, 2, 4)
    alg = IB.Unpacked{W,1,6,1,kb}()
    B = copy(B0)
    IB.trsm!('L', 'U', 'N', 'N', real(T)(0.75), A, B, alg)
    @assert reinterpret(UInt8, vec(B)) == reinterpret(UInt8, vec(expected))
    seconds, bytes = warm(alg, A, B0, B)
    println("warm\t", T, '\t', kb, '\t', seconds, '\t', bytes)
end
