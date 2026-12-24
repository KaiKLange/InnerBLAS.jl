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

@testitem "gemm tile: a store by lanes skips columns without lanes" tags = [:products] setup = [TestUtils, TileCases] begin
    using InteractiveUtils, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    @test IB.skips_dead_columns(:x86_64) && !IB.skips_dead_columns(:aarch64)
    @test IB.skips_dead_columns() == (Sys.ARCH === :x86_64)
    @test IB.stores_column(nothing, 2) && IB.stores_column(3, 2)
    @test !IB.stores_column(((1, 0), (2, 2), (5, 3)), 1)
    @test IB.stores_column(((1, 0), (2, 2), (5, 3)), 2)
    @test !IB.stores_column(((1, 0), (2, 2), (5, 3)), 3)

    # The entries of the store pass the choice of the architecture to the
    # stores by columns: with real scalars for a real and for a complex
    # type, and with complex scalars. Their typed code holds that choice as
    # its one constant of a type `Val` of a `Bool`.
    for (T, S) in ((Float64, Float64), (ComplexF64, Float64), (ComplexF64, ComplexF64))
        column = NTuple{6,Tuple{IB.SIMD.Vec{4,Float64}}}
        accs = T <: Real ? column : Tuple{column,column}
        types = Tuple{Val{4},Val{1},Val{6},S,S,IB.ColumnPanel{T},accs,NTuple{6,Tuple{Int,Int}}}
        code = only(code_typed(IB.gemm_tile_store!, types; optimize=false))[1]
        choices = [t.val for t in code.ssavaluetypes if t isa Core.Const && t.val isa Val &&
                   typeof(t.val).parameters[1] isa Bool]
        @test choices == [Val(IB.skips_dead_columns())]
    end

    # The statements of the store by columns with functions that record each
    # value, each store and each column store in place of the operations on
    # `C`, and count the tests of a column: with `skip`, no operation names a
    # column after the last one with lanes, nor, column by column, any column
    # without lanes, and the operations of the other columns are those of
    # the statements without `skip`, in their order.
    recorder = Module()
    Core.eval(recorder, quote
        const EVENTS = Tuple{Symbol,Int,Int}[]
        const TESTS = Ref(0)
        struct ColumnPanel end
        struct UnitStride end
        struct NonUnitStride end
        tile_column(c, j) = j
        column_rows(rows, j) = rows[j]
        stores_column(rows, j) = (TESTS[] += 1; rows[j][1] <= rows[j][2])
        vector_rows(rows, ::Val, r, W) = r
        finish_rows(::Val, α, β, j, i, r, acc...) =
            (push!(EVENTS, (:value, j, r)); length(acc) == 1 ? acc[1] : acc)
        put_rows!(::Val, j, i, r, v) = (push!(EVENTS, (:store, j, r)); nothing)
        store_rows!(lay, ::Val, α, β, j, i, r, acc...) = (push!(EVENTS, (:column, j, r)); nothing)
    end)
    tests() = Base.invokelatest(getfield, recorder, :TESTS)[]
    function recorded(body::Expr)
        f = Core.eval(recorder, :(function (W, R, NR, α, β, c, accs, rows)
                                      empty!(EVENTS)
                                      TESTS[] = 0
                                      (() -> $body)()
                                      return copy(EVENTS)
                                  end))
        return (args...) -> Base.invokelatest(f, args...)
    end
    NR = 6
    for (W, R, parts) in ((8, 1, false), (8, 4, false), (16, 4, false), (8, 1, true),
                          (8, 2, true))
        column = ntuple(j -> ntuple(r -> 10.0j + r, R), NR)
        accs = parts ? (column, column) : column
        c = Base.invokelatest(recorder.ColumnPanel)
        # The order of the masked stores: every value before the first store
        # for a tile of one vector, and the stores of a column after the
        # values of the next one otherwise.
        ordered = if R == 1
            [[(:value, j, 1) for j in 1:NR]; [(:store, j, 1) for j in 1:NR]]
        else
            reduce(vcat, [[[(:value, j, r) for r in 1:R];
                           [(:store, j - 1, r) for r in 1:R if j > 1]] for j in 1:NR];
                   init=Tuple{Symbol,Int,Int}[])
        end
        R == 1 || append!(ordered, [(:store, NR, r) for r in 1:R])
        columns = [(:column, j, r) for j in 1:NR for r in 1:R]
        # The store of a tile (`column_store_code`) for a store by ranges of
        # lanes into columns with unit stride: every column when the last
        # one has lanes, and otherwise, with `skips`, the statements with
        # `skip`.
        T = parts ? ComplexF64 : Float64
        ranges = NTuple{NR,Tuple{Int,Int}}
        whole = IB.orders_masked_stores(R, parts) ? ordered : columns
        tile = map(skips -> recorded(IB.column_store_code(W, R, NR, parts, IB.ColumnPanel{T},
                                                          ranges, skips)), (false, true))
        other = [recorded(IB.column_store_code(W, R, NR, parts, C, rows, true))
                 for (C, rows) in ((IB.ColumnPanel{T}, Int), (IB.ColumnAddress{T}, ranges),
                                   (IB.RowPanel{T,1}, ranges))]
        bodies = [(recorded(builder(W, R, NR, parts, false)),
                   recorded(builder(W, R, NR, parts, true)), expected, masked)
                  for (builder, expected, masked) in ((IB.masked_column_store, ordered, true),
                                                      (IB.column_store_body, columns, false))]
        for pattern in 0:(2^NR - 1)
            live = [j for j in 1:NR if isodd(pattern >> (j - 1))]
            lanes = ntuple(j -> j in live ? (2, R * W - 1) : (1, 0), NR)
            args = (W, R, NR, 1.0, 1.0, c, accs, lanes)
            # The masked statements with `skip` end at the last column with
            # lanes; the statements by columns execute the columns with lanes.
            kept(masked) = masked ? (e -> e[2] <= maximum(live; init=0)) : (e -> e[2] in live)
            for (plain, skipping, expected, masked) in bodies
                @test plain(args...) == expected
                @test tests() == 0
                @test skipping(args...) == filter(kept(masked), expected)
                # One test per column: the stores of a column are on the
                # path of its values.
                @test tests() == NR
            end
            @test tile[1](args...) == whole
            @test tests() == 0
            padded = filter(kept(IB.orders_masked_stores(R, parts)), whole)
            @test tile[2](args...) == (NR in live ? whole : padded)
            @test tests() == (NR in live ? 1 : NR + 1)
            # Other outputs and stores of the first rows execute every column.
            @test all(f -> Set(e[2] for e in f(args...)) == Set(1:NR), other)
        end
    end

    # The stores with and without the test of the columns give the same bits
    # in every element of `C` and of the columns beside it, for real tiles,
    # complex tiles with real scalars and the store with a complex scalar:
    # columns without lanes after the others (a padded tile), before them (a
    # tile that starts before the triangle), around one column, and ranges
    # of a diagonal block.
    rng = StableRNG(94)
    for T in (Float32, Float64, ComplexF32, ComplexF64), (W, R) in ((4, 1), (4, 2), (8, 4)),
        rows in (R * W - 1, R * W)

        W * sizeof(real(T)) <= 64 || continue
        F = real(T)
        V = IB.SIMD.Vec{W,F}
        draw() = ntuple(j -> ntuple(r -> V(ntuple(l -> test_randn(rng, F), W)), R), NR)
        accs = T <: Real ? draw() : (draw(), draw())
        scalars = Any[(F(0.7), zero(F)), (F(-1.3), F(0.4))]
        T <: Complex && push!(scalars, (T(0.3 - 1.1im), zero(T)), (T(0.3 - 1.1im), T(0.2 + 0.6im)))
        patterns = [ntuple(j -> j <= live ? (1, rows) : (1, 0), NR) for live in 0:NR]
        append!(patterns, [ntuple(j -> j > dead ? (1, rows) : (1, 0), NR) for dead in 1:(NR - 1)])
        push!(patterns, ntuple(j -> j == 3 ? (2, rows) : (1, 0), NR),
              ntuple(j -> (min(j, rows), min(2j, rows)), NR),
              ntuple(j -> isodd(j) ? (rows, rows) : (W, 1), NR))
        for lanes in patterns, (α, β) in scalars
            # NaN in the columns without lanes, in the columns beside the
            # tile and, with `β == 0`, in the stored lanes.
            P0 = test_randn(rng, T, rows, NR + 2)
            iszero(β) && (P0 .= T(NaN))
            P0[:, [1; [j + 1 for j in 1:NR if lanes[j][1] > lanes[j][2]]; NR + 2]] .= T(NaN)
            stored = falses(rows, NR + 2)
            for j in 1:NR
                stored[lanes[j][1]:lanes[j][2], j + 1] .= true
            end
            results = map((true, false)) do skip
                PC = copy(P0)
                GC.@preserve PC begin
                    c = IB.ColumnPanel{T}(pointer(PC, rows + 1), rows)
                    if α isa Real
                        IB.column_store!(Val(W), Val(R), Val(NR), α, β, c, accs, lanes, Val(skip))
                    else
                        IB.scalar_column_store!(Val(W), Val(R), Val(NR), α, β, c, accs, lanes,
                                                Val(skip))
                    end
                end
                PC
            end
            @test bits_equal(results[1], results[2])
            @test bits_equal(results[1][.!stored], P0[.!stored])
            @test all(!isnan, results[1][stored])
        end
    end
end
