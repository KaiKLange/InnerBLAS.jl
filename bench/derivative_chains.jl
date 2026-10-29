# Warm time and allocation measurements of the Enzyme triple-product chains.
# Run with: julia --project=bench bench/derivative_chains.jl
# Each case measures saved factors, a tangent and a cotangent separately.
# These are small exploratory cases, not a whole-workload performance claim.

using InnerBLAS, EnzymeCore, Random, LinearAlgebra
using EnzymeCore: Duplicated

const E = Base.get_extension(InnerBLAS, :InnerBLASEnzymeCoreExt)
Random.seed!(531)

function measure(label, chains, C)
    T = E.chain_type(chains, C)
    valuecall() = E.chain_values(T, chains)
    vals = valuecall()
    fs = chains[1][2]
    tangentcall() = E.chain_tangent(T, vals[1], fs)
    G = randn(T, size(C))
    function reversecall()
        for f in fs
            f.src isa Duplicated && fill!(f.src.dval, 0)
        end
        E.chain_pullback!(vals[1], fs, G)
    end
    for (name, f) in (("values", valuecall), ("tangent", tangentcall),
                      ("cotangent", reversecall))
        f()
        f()
        GC.gc()
        bytes = @allocated f()
        seconds = minimum(@elapsed(f()) for _ in 1:25)
        println(label, " ", name, ": bytes=", bytes, " seconds=", seconds)
        flush(stdout)
    end
end

with_tangent(M) = Duplicated(M, randn(eltype(M), size(M)...))
for T in (Float64, ComplexF64)
    m, k, n = 192, 64, 8
    A, B, d = randn(T, m, k), randn(T, k, n), randn(T, k)
    fs = (E.ChainFactor('N', :plain, with_tangent(A)),
          E.ChainFactor('N', :diag, with_tangent(d)),
          E.ChainFactor('N', :plain, with_tangent(B)))
    measure("$T weighted", ((:alpha, fs),), zeros(T, m, n))

    A = randn(T, k, k)
    A = A + A'
    L = Matrix(LowerTriangular(randn(T, k, k)))
    L[diagind(L)] .+= 100
    chains, _ = E.reduction_chains(T <: Complex, 1, 'L', with_tangent(A), with_tangent(L))
    measure("$T inverse congruence", chains, zeros(T, k, k))
end
