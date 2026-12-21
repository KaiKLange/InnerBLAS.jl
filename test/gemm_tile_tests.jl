# Tests of the register tile of the matrix product (`gemm_tile!`): the bits of
# the reference tile kernel for several tiles and unrolls, every `kc` up to
# three times the unroll and larger ones, both layouts of `B`, leading
# dimensions larger than the panels and `β == 0` with a NaN-filled tile, for
# real and complex types, every form of the complex products and real and
# complex scalars; accuracy in higher precision and against
# LinearAlgebra.BLAS; allocation; the parameter checks; and edge tiles on
# columns of their own length, whose masked vectors cover the next columns.

@testsetup module TileCases
using InnerBLAS
using LinearAlgebra: Transpose
const IB = InnerBLAS
export TILE_PARAMETERS, TILE_FORMS, run_tile!, tile_panels, tile_expected, tile_scalars

# Tiles as (vector bytes, R, NR): the budget tile, the candidates for 32 and
# 64-byte registers, and narrow and single-column tiles. For a complex type
# the vectors hold `bytes ÷ sizeof(T)` elements, so `(64, 1, 6)` is the
# complex budget tile, of 32-byte vectors of parts.
const TILE_PARAMETERS = [(64, 1, 6), (64, 2, 12), (64, 3, 8), (64, 4, 6), (32, 2, 6),
                         (32, 3, 4), (16, 1, 1), (64, 1, 1), (8, 2, 3)]

# The eight forms of the complex products: conjugation of the vector operand,
# of the broadcast operand, and the swap of the factors.
const TILE_FORMS = [IB.TileProduct{cv,cu,sw}() for cv in (false, true), cu in (false, true),
                    sw in (false, true)][:]

# Pairs (α, β) with β in {0, 1, other}, and for a complex type complex
# scalars and the mixed kinds.
function tile_scalars(::Type{T}) where {T}
    R = real(T)
    pairs = Any[(R(0.7), zero(R)), (R(-2.5), one(R)), (R(0.7), R(-1.3))]
    T <: Complex && push!(pairs, (T(0.3 - 1.1im), zero(T)), (R(0.8), T(-0.5 + 0.9im)),
                          (T(-1.2 + 0.4im), R(0.6)))
    return pairs
end

# The panels of a tile of `mr × nr` with inner dimension `kc`, each inside a
# larger matrix, so that the leading dimensions exceed the panel sizes: `A`
# by columns, `B` by columns or, with `rowB`, by rows, and `C`.
function tile_panels(rng, ::Type{T}, mr, nr, kc; rowB::Bool, normal) where {T}
    PA = normal(rng, T, mr + 3, kc + 1)
    PB = rowB ? normal(rng, T, nr + 2, kc + 1) : normal(rng, T, kc + 2, nr + 1)
    A = view(PA, 2:(mr + 1), 1:kc)
    B = rowB ? transpose(view(PB, 1:nr, 1:kc)) : view(PB, 1:kc, 1:nr)
    return A, B
end

# The scalars of the tile: of the type itself for a real type, and the parts
# of either kind for a complex one.
tile_scalar(::Type{T}, a) where {T<:Real} = T(a)
tile_scalar(::Type{T}, a) where {T<:Complex} = IB.ScalarParts(real(T), a)

# Run the tile on `A`, `B` and `C`, which are views of `Matrix` storage or
# transposes of them (`B` by rows).
function run_tile!(tile::IB.RegisterTile, form::IB.TileProduct, α, A, B, β, C)
    T = eltype(C)
    PA, PB, PC = parent(A), B isa Transpose ? parent(parent(B)) : parent(B), parent(C)
    GC.@preserve PA PB PC begin
        a = IB.ColumnPanel{T}(pointer(A), stride(A, 2))
        b = B isa Transpose ? IB.RowPanel{T}(pointer(parent(B)), stride(parent(B), 2)) :
            IB.ColumnPanel{T}(pointer(B), stride(B, 2))
        c = IB.ColumnPanel{T}(pointer(C), stride(C, 2))
        IB.gemm_tile!(tile, form, size(A, 2), tile_scalar(T, α), a, b, tile_scalar(T, β), c)
    end
    return C
end
run_tile!(tile::IB.RegisterTile, α, A, B, β, C) =
    run_tile!(tile, IB.TileProduct{false,false,false}(), α, A, B, β, C)

# The reference result of a tile of the form `form`: the reference tile
# kernel on the conjugated panels, and with swapped factors on their
# transposes.
function tile_expected(::IB.TileProduct{cv,cu,sw}, α, A, B, β, C) where {cv,cu,sw}
    Ae = cv ? conj(collect(A)) : collect(A)
    Be = cu ? conj(collect(B)) : collect(B)
    sw || return IB.gemm_tile_reference!(α, Ae, Be, β, collect(C))
    return permutedims(IB.gemm_tile_reference!(α, permutedims(Be), permutedims(Ae), β,
                                               permutedims(C)))
end
end

@testitem "gemm tile: equals the reference bit for bit" tags = [:products] setup = [TestUtils, TileCases] begin
    include("support/check_tile_bits.jl")
    check_tile_bits(; sweep=false)
end

@testitem "gemm tile: equals the reference bit for bit sweep" tags = [:sweep, :products] setup = [TestUtils, TileCases] begin
    include("support/check_tile_bits.jl")
    check_tile_bits(; sweep=true)
end

@testitem "gemm tile: accuracy" tags = [:products] setup = [TestUtils, TileCases] begin
    include("support/check_tile_accuracy.jl")
    check_tile_accuracy(; sweep=false)
end

@testitem "gemm tile: accuracy sweep" tags = [:sweep, :products] setup = [TestUtils, TileCases] begin
    include("support/check_tile_accuracy.jl")
    check_tile_accuracy(; sweep=true)
end

@testitem "gemm tile: allocation and parameters" tags = [:products, :allocation] setup = [TestUtils] begin
    const IB = InnerBLAS
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        W = 64 ÷ sizeof(T)
        S = T <: Real ? T : IB.ScalarParts{real(T)}
        form = T <: Real ? IB.TileProduct{false,false,false} :
               IB.TileProduct{true,false,true}
        for B in (IB.ColumnPanel{T}, IB.RowPanel{T,1})
            @test isempty(allocations(IB.gemm_tile!, IB.RegisterTile{W,2,12,2}, form, Int,
                                      S, IB.ColumnPanel{T}, B, S, IB.ColumnPanel{T}))
        end
    end
    # The limits are reached exactly: R W = 256 and R NR = 64.
    @test IB.RegisterTile{8,4,16,8}() isa IB.RegisterTile
    @test IB.RegisterTile{8,32,2,1}() isa IB.RegisterTile
    @test IB.RegisterTile{1,64,1,1}() isa IB.RegisterTile
    # Parameters whose products R W and R NR wrap to small values are
    # rejected, as are parameters just past the limits.
    for (W, R, NR, KU) in ((3, 1, 1, 1), (128, 1, 1, 1), (8, 0, 1, 1), (8, 33, 1, 1),
                           (8, 1, 0, 1), (8, 5, 13, 1), (8, 1, 1, 0), (8, 1, 1, 9),
                           (8.0, 1, 1, 1), (8, 1, 1, Int32(1)), (1, 65, 1, 1),
                           (4, 2^62, 4, 1), (8, 2^61, 8, 1), (4, 1, 2^62, 1),
                           (2, typemax(Int), 1, 1))
        @test_throws ArgumentError IB.RegisterTile{W,R,NR,KU}()
    end
    # The algorithms check their tiles the same way.
    @test_throws ArgumentError IB.Unpacked{4,2^62,4,1}()
    @test_throws ArgumentError IB.Packed{4,2^62,4,1}(8, 8, 8)
end

@testitem "gemm tile: the edge tile covers only its rows" tags = [:products] setup = [TestUtils, TileCases] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(92)
    # A tile of one vector with `rows < W` rows, A by columns, B by columns and
    # by rows, C by columns and by rows: the bits of the reference tile for
    # those rows, NaN in A after them does not reach C, and nothing after
    # them in C is read or written.
    for T in (Float32, Float64, ComplexF32, ComplexF64), W in (4, 8, 16), NR in (1, 6)
        W * sizeof(real(T)) <= 64 || continue
        tile = IB.RegisterTile{W,1,NR,1}()
        for rows in 1:(W - 1), kc in (0, 1, 7), rowB in (false, true), rowC in (false, true),
            (α, β) in tile_scalars(T)[[1, end]]

            A, B = tile_panels(rng, T, W, NR, kc; rowB, normal=test_randn)
            parent(A)[(rows + 2):end, :] .= T(NaN)
            # C as the rows of a matrix, or as the columns of its transpose.
            PC = test_randn(rng, T, (rowC ? (NR + 2, W + 2) : (W + 2, NR + 2))...)
            iszero(β) && (rowC ? (PC[2:(NR + 1), 2:(rows + 1)] .= T(NaN)) :
                          (PC[2:(rows + 1), 2:(NR + 1)] .= T(NaN)))
            C = rowC ? transpose(view(PC, 2:(NR + 1), 2:(W + 1))) :
                view(PC, 2:(W + 1), 2:(NR + 1))
            expected = IB.gemm_tile_reference!(α, A[1:rows, :], B, β, collect(C[1:rows, :]))
            outside = copy(PC)
            S = T <: Real ? T : IB.ScalarParts{real(T)}
            sc(x) = T <: Real ? T(x) : IB.ScalarParts(real(T), x)
            GC.@preserve PC A B begin
                a = IB.ColumnPanel{T}(pointer(A), stride(A, 2))
                b = rowB ? IB.RowPanel{T}(pointer(parent(B)), stride(parent(B), 2)) :
                    IB.ColumnPanel{T}(pointer(B), stride(B, 2))
                c = rowC ? IB.RowPanel{T}(pointer(PC, 2 + size(PC, 1)), stride(PC, 2)) :
                    IB.ColumnPanel{T}(pointer(PC, 2 + size(PC, 1)), stride(PC, 2))
                IB.gemm_tile_edge!(tile, IB.TileProduct{false,false,false}(), kc, sc(α), a, b,
                                   sc(β), c, rows)
            end
            @test bits_equal(collect(C[1:rows, :]), expected)
            rowC ? (outside[2:(NR + 1), 2:(rows + 1)] .= transpose(C[1:rows, :])) :
                   (outside[2:(rows + 1), 2:(NR + 1)] .= C[1:rows, :])
            @test bits_equal(PC, outside)
        end
    end
end

@testitem "gemm tile: panel layouts, lane masks and unrolls" tags = [:products] setup = [TestUtils, TileCases] begin
    include("support/check_tile_layouts.jl")
    check_tile_layouts(; sweep=false)
end

@testitem "gemm tile: panel layouts, lane masks and unrolls sweep" tags = [:sweep, :products] setup = [TestUtils, TileCases] begin
    include("support/check_tile_layouts.jl")
    check_tile_layouts(; sweep=true)
end

@testitem "gemm tile: an edge tile on columns of its own length" tags = [:products] setup = [TestUtils, TileCases] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(93)
    # An edge tile of `R` vectors on columns of `rows` elements, A and C by
    # columns: the masked last vector of a column covers elements of the next
    # columns, and the store orders its loads and stores by columns
    # (`masked_column_store`). The bits are those of the reference tile for
    # every kind of scalar, `β == 0` does not read C, and the columns beside
    # the tile keep their bits.
    for T in (Float32, Float64, ComplexF32, ComplexF64),
        (W, R) in ((4, 1), (8, 1), (8, 2), (8, 4), (16, 2))

        W * sizeof(real(T)) <= 64 || continue
        NR = 6
        tile = IB.RegisterTile{W,R,NR,1}()
        sc(x) = T <: Real ? T(x) : IB.ScalarParts(real(T), x)
        for rows in ((R - 1) * W + 1):(R * W - 1), kc in (1, 7), rowB in (false, true),
            (α, β) in tile_scalars(T)

            A, B = tile_panels(rng, T, R * W, NR, kc; rowB, normal=test_randn)
            parent(A)[(rows + 2):end, :] .= T(NaN)
            PC = test_randn(rng, T, rows, NR + 2)
            iszero(β) && (PC[:, 2:(NR + 1)] .= T(NaN))
            C = view(PC, :, 2:(NR + 1))
            expected = IB.gemm_tile_reference!(α, A[1:rows, :], B, β, collect(C))
            outside = copy(PC)
            GC.@preserve PC A B begin
                a = IB.ColumnPanel{T}(pointer(A), stride(A, 2))
                b = rowB ? IB.RowPanel{T}(pointer(parent(B)), stride(parent(B), 2)) :
                    IB.ColumnPanel{T}(pointer(B), stride(B, 2))
                c = IB.ColumnPanel{T}(pointer(PC, rows + 1), rows)
                IB.gemm_tile_edge!(tile, IB.TileProduct{false,false,false}(), kc, sc(α), a, b,
                                   sc(β), c, rows)
            end
            @test bits_equal(collect(C), expected)
            outside[:, 2:(NR + 1)] .= C
            @test bits_equal(PC, outside)
        end
    end
end
