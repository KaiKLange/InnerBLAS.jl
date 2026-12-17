# Run one case per process from the repository root. No package files change.
# ad.jl original|barrier forward|reverse Float64|ComplexF64
using LinearAlgebra, Random, TOML, SHA
include(joinpath(pwd(), "bench", "compilation_timing.jl"))
BLAS.set_num_threads(1)
Base.cumulative_compile_timing(true)
compilation_stamp()
start = compilation_stamp()
using InnerBLAS
load_wall, load_compile = compilation_seconds(start, compilation_stamp())
start = compilation_stamp()
using Enzyme
ad_wall, ad_compile = compilation_seconds(start, compilation_stamp())

const IB = InnerBLAS
const ext = Base.get_extension(IB, :InnerBLASEnzymeCoreExt)
@assert ext !== nothing && length(ARGS) == 3
const variant = ARGS[1]
const mode = ARGS[2]
const T = Dict("Float64" => Float64, "ComplexF64" => ComplexF64)[ARGS[3]]
@assert variant in ("barrier", "original") && mode in ("forward", "reverse")
IB.check_environment()
if variant == "barrier"
    # Keep the return and tape types visible. Only the numerical updates
    # cross the dynamic dispatch boundary. These probes use constant scalars.
    @eval ext begin
        probe_call!(f, args...) = Base.inferencebarrier(f)(args...)
        function probe_forward!(args)
            chains, region = triple_chains(IB.sycong!, args[1:3], args[5:6])
            triple_tangent!(:sycong!, region, chains, args[4], args[7], args[8],
                            precision_algorithm(args))
            primal_call(() -> IB.sycong!(map(value, args)...))
            return nothing
        end
        function EnzymeRules.forward(config::Fwd1, ::Const{typeof(IB.sycong!)}, ::Type,
                                     args::Annotation...)
            probe_call!(probe_forward!, args)
            return forward_return(config, args[8])
        end

        function probe_primal!(args)
            IB.sycong!(map(value, args)...)
            return nothing
        end
        function EnzymeRules.augmented_primal(config::Rev1, ::Const{typeof(IB.sycong!)},
                                              ::Type, args::Annotation...)
            chains, _ = triple_chains(IB.sycong!, args[1:3], args[5:6])
            β, C = args[7], args[8]
            active = C isa Dup
            vals = active ? chain_values(IB.widened(precision_algorithm(args),
                                                    chain_type(chains, C)), chains) : nothing
            Cold = active && β isa Active ? copy(C.val) : nothing
            probe_call!(probe_primal!, args)
            primal = needs_primal(config) ? C.val : nothing
            shadow = needs_shadow(config) && active ? C.dval : nothing
            return AugmentedReturn(primal, shadow, (vals, Cold))
        end
        function probe_reverse!(args, tape)
            chains, region = triple_chains(IB.sycong!, args[1:3], args[5:6])
            return triple_cotangents!(:sycong!, region, chains, tape[1], tape[2],
                                      args[4], args[7], args[8], precision_algorithm(args))
        end
        probe_grad(a::Active, x) = x::typeof(a.val)
        probe_grad(a, x) = x::Nothing
        function EnzymeRules.reverse(config::Rev1, ::Const{typeof(IB.sycong!)}, dret,
                                     tape, args::Annotation...)
            gradients = probe_call!(probe_reverse!, args, tape)
            dα = probe_grad(args[4], gradients[1])
            dβ = probe_grad(args[7], gradients[2])
            return ntuple(i -> i == 4 ? dα : i == 7 ? dβ : nothing, Val(length(args)))
        end
    end
end

# Preserve the earlier Float64 fixture and wrapper. The upper triangle of A
# defines a symmetric matrix even when T is complex. Only lower C is updated.
const rng = Xoshiro(20261025)
const (A, U, C, dA, dU, dC) = ntuple(_ -> randn(rng, T, 2, 2), 6)
const (A0, U0, C0, ΔA, ΔU, ΔC) = map(copy, (A, U, C, dA, dU, dC))
const G = randn(rng, T, 2, 2)
const S = Matrix(Symmetric(A0, :U))
const ΔS = Matrix(Symmetric(ΔA, :U))
lower_update(X, Y) = tril(X) + triu(Y, 1)
const expected = lower_update(0.7 * transpose(U0) * S * U0 + 0.2 * C0, C0)
const tangent = lower_update(0.7 * (transpose(ΔU) * S * U0 + transpose(U0) * ΔS * U0 +
                                   transpose(U0) * S * ΔU) + 0.2 * ΔC, ΔC)

split_fast(f, args...) = f(args..., zeros(UInt8, 1 << 15), IB.Split(IB.Fast()))
const annotations = (Const(IB.sycong!), Const('L'), Const('T'), Const('U'), Const(0.7),
                     Duplicated(A, dA), Duplicated(U, dU), Const(0.2), Duplicated(C, dC))
if mode == "forward"
    run_ad() = Enzyme.autodiff(ForwardWithPrimal, split_fast, Duplicated, annotations...)
else
    run_ad() = Enzyme.autodiff(Reverse, split_fast, Const, annotations...)
end
function restore!()
    copyto!(C, C0)
    if mode == "forward"
        copyto!(dA, ΔA)
        copyto!(dU, ΔU)
        copyto!(dC, ΔC)
    else
        fill!(dA, zero(T))
        fill!(dU, zero(T))
        copyto!(dC, G)
    end
end

function check_ad(result)
    @assert A == A0 && U == U0 && C[1, 2] == C0[1, 2]
    close(x, y) = isapprox(x, y; atol=128eps(Float64), rtol=128eps(Float64))
    @assert close(C, expected)
    if mode == "forward"
        shadow, primal = result
        @assert primal === C && shadow === dC
        @assert dA == ΔA && dU == ΔU && dC[1, 2] == ΔC[1, 2]
        @assert close(dC, tangent)
    else
        # The adjoint uses the real Frobenius pairing. The off-diagonal
        # entries of both halves of the symmetric input share one variable.
        W = tril(G)
        H = 0.7 * conj.(U0) * W * adjoint(U0)
        @assert close(dA, triu(H) + triu(transpose(H), 1))
        @assert close(dU, 0.7 * conj.(S * U0) * (W + transpose(W)))
        @assert close(dC, lower_update(0.2 * W, G))
        @assert close(real(dot(dA, ΔA) + dot(dU, ΔU) + dot(dC, ΔC)), real(dot(G, tangent)))
    end
    outputs = mode == "forward" ? (C, dC) : (C, dA, dU, dC)
    return bytes2hex(sha256(reinterpret(UInt8, vcat(map(vec, outputs)...))))
end

# Keep the first timer at top level to include compilation of the concrete
# caller. Julia's cumulative counter excludes some Enzyme LLVM work.
cache = Base.pkgorigins[Base.PkgId(IB)].cachepath
@assert cache !== nothing
restore!()
println(stderr, "starting ", variant, " ", mode, " ", T, " cache=", cache)
flush(stderr)
start = compilation_stamp()
first_result = run_ad()
first_wall, first_compile = compilation_seconds(start, compilation_stamp())
peak = Sys.maxrss()
digest = check_ad(first_result)
println(stderr, "validated first call in ", first_wall, " s")
flush(stderr)
function warm_samples()
    samples = Dict{String,Any}[]
    for _ in 1:5
        restore!()
        timed = @timed run_ad()
        @assert check_ad(timed.value) == digest
        push!(samples, Dict("wall_s"=>timed.time, "bytes"=>timed.bytes,
                            "gc_s"=>timed.gctime, "compile_s"=>timed.compile_time))
    end
    return samples
end
samples = warm_samples()
filehash(path) = bytes2hex(open(sha256, path))
TOML.print(stdout, Dict("variant"=>variant, "mode"=>mode, "type"=>string(T),
    "julia"=>string(VERSION), "enzyme"=>string(pkgversion(Enzyme)),
    "enzyme_core"=>string(pkgversion(ext.EnzymeCore)), "cpu"=>Sys.CPU_NAME,
    "image_sha256"=>filehash(Base.ocachefile_from_cachefile(cache)),
    "script_sha256"=>filehash(@__FILE__), "result_sha256"=>digest,
    "package_load_s"=>load_wall, "package_load_compile_s"=>load_compile,
    "ad_load_s"=>ad_wall, "ad_load_compile_s"=>ad_compile,
    "first_s"=>first_wall, "first_compile_s"=>first_compile, "peak_bytes"=>Int(peak),
    "workspace_bytes"=>1 << 15, "warm"=>samples); sorted=true)
