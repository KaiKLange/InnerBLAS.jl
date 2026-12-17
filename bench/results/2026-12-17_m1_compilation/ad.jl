# Run in a fresh process. This comparison only changes the forward rule in memory.
using InnerBLAS, Enzyme, LinearAlgebra, Random, TOML, SHA
const IB = InnerBLAS
const ext = Base.get_extension(IB, :InnerBLASEnzymeCoreExt)
const variant = only(ARGS)
if variant == "barrier"
    # Keep the annotation-dependent return visible to the Enzyme interpreter.
    # Let Julia dispatch the side effects once, outside the numerical loops.
    @eval ext begin
        function probe_update!(args)
            flags, α = args[1:3], args[4]
            arrays, β, C = args[5:6], args[7], args[8]
            chains, region = triple_chains(IB.sycong!, flags, arrays)
            triple_tangent!(:sycong!, region, chains, α, β, C, precision_algorithm(args))
            primal_call(() -> IB.sycong!(map(value, args)...))
            return nothing
        end
        function EnzymeRules.forward(config::Fwd1, ::Const{typeof(IB.sycong!)}, ::Type,
                                     args::Annotation...)
            Base.inferencebarrier(probe_update!)(args)
            return forward_return(config, args[8])
        end
    end
else
    @assert variant == "original"
end
const rng = Xoshiro(20261025)
const (A, U, C, dA, dU, dC) = ntuple(_ -> randn(rng, 2, 2), 6)
const initial = copy(C)
const direction = copy(dC)
const sym = Symmetric(A, :U)
const expected = 0.7 * U' * sym * U + 0.2 * C
const tangent = 0.7 * (dU' * sym * U + U' * Symmetric(dA, :U) * U + U' * sym * dU) + 0.2 * dC
split_fast(f, args...) = f(args..., zeros(UInt8, 1 << 15), IB.Split(IB.Fast()))
const annotations = (Const(IB.sycong!), Const('L'), Const('T'), Const('U'), Const(0.7),
                     Duplicated(A,dA), Duplicated(U,dU), Const(0.2), Duplicated(C,dC))
run_ad() = Enzyme.autodiff(ForwardWithPrimal, split_fast, Duplicated, annotations...)
function check_ad(result)
    shadow, primal = result
    @assert primal === C && shadow === dC
    @assert LowerTriangular(C) ≈ LowerTriangular(expected)
    @assert LowerTriangular(dC) ≈ LowerTriangular(tangent)
    @assert C[1,2] == initial[1,2] && dC[1,2] == direction[1,2]
    return nothing
end
# Include compilation of the wrapper on the first call by timing at top level.
println(stderr, "starting forward ", variant)
flush(stderr)
start = time_ns()
first_result = run_ad()
elapsed = (time_ns() - start) / 1e9
peak = Sys.maxrss()
check_ad(first_result)
copyto!(C, initial)
copyto!(dC, direction)
warm = @timed run_ad()
check_ad(warm.value)
cache = Base.pkgorigins[Base.PkgId(IB)].cachepath
TOML.print(stdout, Dict("variant"=>variant, "julia"=>string(VERSION),
    "enzyme"=>string(pkgversion(Enzyme)), "first_s"=>elapsed,
    "peak"=>peak, "warm_bytes"=>warm.bytes, "warm_s"=>warm.time,
    "image_sha256"=>bytes2hex(open(sha256, Base.ocachefile_from_cachefile(cache))),
    "result_sha256"=>bytes2hex(sha256(reinterpret(UInt8, [vec(C); vec(dC)])))))
