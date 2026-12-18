# Compare the private chain helpers with the dense implementation in Git.
# Run with: julia --project=bench bench/compare_derivative_chains.jl
# The baseline imports unchanged common helpers but registers no Enzyme rules.
using InnerBLAS, EnzymeCore, Random, LinearAlgebra
using EnzymeCore: Duplicated
const baseline_ref = "22bb8858062c2de25f4263d7b54badd892f32259"
const repo_root = dirname(@__DIR__)
const baseline_source = read(`git -C $repo_root show $(baseline_ref * ":ext/enzyme/triple_products.jl")`, String)
const private_source = first(split(baseline_source, "# The chains and the region of each kernel"; limit=2))
occursin("function EnzymeRules.", private_source) && error("Baseline contains public rules")
const baseline_module = """
module DenseBaseline
using InnerBLAS, EnzymeCore
using EnzymeCore: Const, Duplicated, Active
const IB = InnerBLAS
const Current = Base.get_extension(IB, :InnerBLASEnzymeCoreExt)
const value = Current.value
const triangle_copy = Current.triangle_copy
const triangle_rows = Current.triangle_rows
const ibmul = Current.ibmul
const hermitian_of = Current.hermitian_of
const scalar_cotangent = Current.scalar_cotangent
const inner = Current.inner
const store_triangle! = Current.store_triangle!
const triangle_cotangent = Current.triangle_cotangent
const scale_triangle_cotangent! = Current.scale_triangle_cotangent!
const real_diagonal! = Current.real_diagonal!
""" * private_source * "\nend\n"
include_string(Main, baseline_module, "dense-chain-baseline.jl")
const Current = Base.get_extension(InnerBLAS, :InnerBLASEnzymeCoreExt)
Random.seed!(531)

function closures(::Val{OLD}, kind, T, matrices, directions, G) where {OLD}
    E = OLD ? DenseBaseline : Current
    if kind == "weighted"
        A, d, B = matrices
        a, weight, b = map((M, D) -> Duplicated(M, copy(D)), matrices, directions)
        fs = (E.ChainFactor('N', :plain, a), E.ChainFactor('N', :diag, weight),
              E.ChainFactor('N', :plain, b))
    else
        a, b = map((M, D) -> Duplicated(M, copy(D)), matrices, directions)
        fs = (E.ChainFactor('N', :invtri, b, true),
              E.ChainFactor('N', T <: Complex ? :herm : :sym, a, true),
              E.ChainFactor(T <: Complex ? 'C' : 'T', :invtri, b, true))
    end
    chains = ((:alpha, fs),)
    valuecall() = E.chain_values(T, chains)
    vals = valuecall()
    tangentcall() = E.chain_tangent(T, vals[1], fs)
    function reversecall()
        for f in fs
            fill!(f.src.dval, 0)
        end
        E.chain_pullback!(vals[1], fs, G)
    end
    return (valuecall, tangentcall, reversecall)
end

function paired(kind, T, matrices, directions, G)
    old = closures(Val(true), kind, T, matrices, directions, G)
    new = closures(Val(false), kind, T, matrices, directions, G)
    for (i, name) in enumerate(("values", "tangent", "cotangent"))
        for (label, f) in (("before", old[i]), ("after", new[i]))
            f()
            f()
            GC.gc()
            bytes = @allocated f()
            seconds = minimum(@elapsed(f()) for _ in 1:25)
            println(label, " ", T, " ", kind, " ", name,
                    ": bytes=", bytes, " seconds=", seconds)
            flush(stdout)
        end
    end
end

for T in (Float64, ComplexF64)
    m, k, n = 192, 64, 8
    A, B, d = randn(T, m, k), randn(T, k, n), randn(T, k)
    directions = (randn(T, size(A)), randn(T, size(d)), randn(T, size(B)))
    G = randn(T, m, n)
    paired("weighted", T, (A, d, B), directions, G)
    A = randn(T, k, k)
    A = A + A'
    L = Matrix(LowerTriangular(randn(T, k, k)))
    L[diagind(L)] .+= 100
    directions = (randn(T, size(A)), randn(T, size(L)))
    G = randn(T, k, k)
    paired("inverse congruence", T, (A, L), directions, G)
end
