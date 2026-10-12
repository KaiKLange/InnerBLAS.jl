# From the repository root:
# julia --project=bench doc/measurements/gemm_full_tile_masks_apple-m1_20261012/measure.jl
# Compare the same full tile with a run-time row count and with unmasked loads.
# Only its last column is stored. Times are paired, alternating their order.
using InnerBLAS, Chairmarks, Random
const IB = InnerBLAS

function tile_call!(tile::IB.RegisterTile{W,R,NR,KU}, A::Matrix{T}, B, C, rows) where {W,R,NR,KU,T}
    lanes = ntuple(q -> q == NR ? (1, W * R) : (1, 0), Val(NR))
    alpha = T <: Real ? one(T) : IB.ScalarParts(real(T), one(real(T)))
    beta = T <: Real ? zero(T) : IB.ScalarParts(real(T), zero(real(T)))
    GC.@preserve A B C begin
        a = IB.ColumnPanel{T}(pointer(A), stride(A, 2))
        b = IB.ColumnPanel{T}(pointer(B), stride(B, 2))
        c = IB.ColumnPanel{T}(pointer(C), stride(C, 2))
        IB.gemm_tile_lanes!(tile, IB.TileProduct{false,false,false}(), size(A, 2),
                           alpha, a, b, beta, c, lanes, rows)
    end
    return C
end

function measure(::Type{T}) where {T}
    alg = IB.default_gemm(T).unpacked
    W, R, NR, KU = typeof(alg).parameters[1:4]
    tile = IB.RegisterTile{W,R,NR,KU}()
    rng = Xoshiro(924)
    for k in (32, 200, 512)
        A, B = randn(rng, T, W * R, k), randn(rng, T, k, NR)
        C = zeros(T, W * R, NR)
        masked = copy(tile_call!(tile, A, B, C, W * R))
        plain = tile_call!(tile, A, B, C, nothing)
        @assert reinterpret(UInt8, vec(masked)) == reinterpret(UInt8, vec(plain))
        for pair in 1:7
            elapsed = Dict{Bool,Float64}()
            for mask in (isodd(pair), !isodd(pair))
                rows = mask ? W * R : nothing
                f = () -> tile_call!(tile, A, B, C, rows)
                elapsed[mask] = (@b f() seconds=0.05).time * 1e9
            end
            println(T, '\t', W, '\t', R, '\t', NR, '\t', KU, '\t', k, '\t', pair,
                    '\t', elapsed[true], '\t', elapsed[false], '\t', elapsed[false] / elapsed[true])
        end
    end
end

println("type\tW\tR\tNR\tKU\tk\tpair\tmasked_ns\tunmasked_ns\tunmasked_over_masked")
for T in (Float32, Float64, ComplexF32, ComplexF64)
    Base.invokelatest(measure, T)
end
