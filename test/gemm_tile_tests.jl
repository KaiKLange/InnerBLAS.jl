# Tests of the register tile of the matrix product (`gemm_tile!`): the bits of
# the reference tile kernel for several tiles and unrolls, every `kc` up to
# three times the unroll and larger ones, both layouts of `B`, leading
# dimensions larger than the panels and `β == 0` with a NaN-filled tile;
# accuracy in higher precision and against LinearAlgebra.BLAS; allocation;
# and the parameter checks.

@testsetup module TileCases
using InnerBLAS
using LinearAlgebra: Transpose
const IB = InnerBLAS
export TILE_PARAMETERS, run_tile!, tile_panels

# Tiles as (vector bytes, R, NR): the budget tile, the candidates for 32 and
# 64-byte registers, and narrow and single-column tiles.
const TILE_PARAMETERS = [(64, 1, 6), (64, 2, 12), (64, 3, 8), (64, 4, 6), (32, 2, 6),
                         (32, 3, 4), (16, 1, 1), (64, 1, 1), (8, 2, 3)]

# The panels of a tile of `mr × nr` with inner dimension `kc`, each inside a
# larger matrix, so that the leading dimensions exceed the panel sizes: `A`
# by columns, `B` by columns or, with `rowB`, by rows, and `C`.
function tile_panels(rng, ::Type{T}, mr, nr, kc; rowB::Bool) where {T}
    PA = randn(rng, T, mr + 3, kc + 1)
    PB = rowB ? randn(rng, T, nr + 2, kc + 1) : randn(rng, T, kc + 2, nr + 1)
    A = view(PA, 2:(mr + 1), 1:kc)
    B = rowB ? transpose(view(PB, 1:nr, 1:kc)) : view(PB, 1:kc, 1:nr)
    return A, B
end

# Run the tile on `A`, `B` and `C`, which are views of `Matrix` storage or
# transposes of them (`B` by rows).
function run_tile!(tile::IB.RegisterTile, α, A, B, β, C)
    T = eltype(C)
    PA, PB, PC = parent(A), B isa Transpose ? parent(parent(B)) : parent(B), parent(C)
    GC.@preserve PA PB PC begin
        a = IB.ColumnPanel{T}(pointer(A), stride(A, 2))
        b = B isa Transpose ? IB.RowPanel{T}(pointer(parent(B)), stride(parent(B), 2)) :
            IB.ColumnPanel{T}(pointer(B), stride(B, 2))
        c = IB.ColumnPanel{T}(pointer(C), stride(C, 2))
        IB.gemm_tile!(tile, size(A, 2), T(α), a, b, T(β), c)
    end
    return C
end
end

@testitem "gemm tile: equals the reference bit for bit" setup = [TestUtils, TileCases] begin
    using Random
    const IB = InnerBLAS
    assert_fp_environment()
    rng = Xoshiro(90)
    for T in (Float32, Float64), (bytes, R, NR) in TILE_PARAMETERS, KU in (1, 2, 3)
        W = max(1, bytes ÷ sizeof(T))
        mr = R * W
        tile = IB.RegisterTile{W,R,NR,KU}()
        for kc in [collect(0:(3KU + 1)); rand(rng, 4:300, 2)], rowB in (false, true),
            (α, β) in ((T(0.7), zero(T)), (T(-2.5), one(T)), (T(0.7), T(-1.3)))
            A, B = tile_panels(rng, T, mr, NR, kc; rowB)
            PC = iszero(β) ? nan_filled(T, mr + 1, NR + 2) : randn(rng, T, mr + 1, NR + 2)
            C = view(PC, 2:(mr + 1), 2:(NR + 1))
            expected = IB.gemm_tile_reference!(α, A, B, β, copy(C))
            outside = copy(PC)
            run_tile!(tile, α, A, B, β, C)
            @test bits_equal(collect(C), expected)
            # Only the tile is written.
            outside[2:(mr + 1), 2:(NR + 1)] .= C
            @test bits_equal(PC, outside)
        end
    end
end

@testitem "gemm tile: accuracy" setup = [TestUtils, TileCases] begin
    using LinearAlgebra, Random
    const IB = InnerBLAS
    assert_fp_environment()
    rng = Xoshiro(91)
    worst = WorstRatios()
    for T in (Float32, Float64), (bytes, R, NR) in TILE_PARAMETERS[1:4]
        W = bytes ÷ sizeof(T)
        mr = R * W
        tile = IB.RegisterTile{W,R,NR,2}()
        for kc in (1, 7, 64, 513), (α, β) in ((T(0.7), zero(T)), (T(0.7), T(-1.3)))
            A, B = tile_panels(rng, T, mr, NR, kc; rowB=false)
            C0 = iszero(β) ? nan_filled(T, mr, NR) : randn(rng, T, mr, NR)
            C = run_tile!(tile, α, A, B, β, copy(C0))
            C0r = iszero(β) ? zeros(reference_type(T), mr, NR) : to_reference(C0)
            exact = IB.gemm_tile_reference!(to_reference(α), to_reference(collect(A)),
                                            to_reference(collect(B)), to_reference(β), C0r)
            S = abs(to_reference(α)) .* (abs.(to_reference(collect(A))) *
                                         abs.(to_reference(collect(B))))
            iszero(β) || (S .+= abs(to_reference(β)) .* abs.(to_reference(C0)))
            # The depth and underflow weight of the reference tile kernel.
            D = kc + 1
            μ = abs(α) * kc + 2
            bound = product_bound(S, D, 1, μ, T)
            @test record!(worst, (T, mr, NR), error_ratio(C, exact, bound)) <= 1
            library = BLAS.gemm!('N', 'N', α, collect(A), collect(B), β,
                                 iszero(β) ? zeros(T, mr, NR) : copy(C0))
            ratio = error_ratio(C, to_reference(library), library_bound(S, D, kc, T))
            @test record!(worst, (T, mr, NR, :BLAS), ratio) <= 1
        end
    end
    report(worst, "gemm tile")
end

@testitem "gemm tile: allocation and parameters" setup = [TestUtils] begin
    const IB = InnerBLAS
    for T in (Float32, Float64)
        W = 64 ÷ sizeof(T)
        for B in (IB.ColumnPanel{T}, IB.RowPanel{T})
            @test isempty(allocations(IB.gemm_tile!, IB.RegisterTile{W,2,12,2}, Int, T,
                                      IB.ColumnPanel{T}, B, T, IB.ColumnPanel{T}))
        end
    end
    @test IB.RegisterTile{8,4,16,8}() isa IB.RegisterTile
    for (W, R, NR, KU) in ((3, 1, 1, 1), (128, 1, 1, 1), (8, 0, 1, 1), (8, 33, 1, 1),
                           (8, 1, 0, 1), (8, 5, 13, 1), (8, 1, 1, 0), (8, 1, 1, 9),
                           (8.0, 1, 1, 1), (8, 1, 1, Int32(1)))
        @test_throws ArgumentError IB.RegisterTile{W,R,NR,KU}()
    end
end
