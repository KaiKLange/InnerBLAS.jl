# Tests of the register tile of the matrix product (`gemm_tile!`): the bits of
# the reference tile kernel for several tiles and unrolls, every `kc` up to
# three times the unroll and larger ones, both layouts of `B`, leading
# dimensions larger than the panels and `β == 0` with a NaN-filled tile, for
# real and complex types, every form of the complex products and real and
# complex scalars; accuracy in higher precision and against
# LinearAlgebra.BLAS; allocation; and the parameter checks.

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

@testitem "gemm tile: equals the reference bit for bit" setup = [TestUtils, TileCases] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(90)
    for T in (Float32, Float64, ComplexF32, ComplexF64),
        (t, (bytes, R, NR)) in enumerate(TILE_PARAMETERS), KU in (1, 2, 3)

        W = max(1, bytes ÷ sizeof(T))
        mr = R * W
        tile = IB.RegisterTile{W,R,NR,KU}()
        # Every form for the complex budget tile, one per tile and unroll
        # otherwise.
        forms = T <: Real ? TILE_FORMS[1:1] :
                t == 1 && KU == 1 ? TILE_FORMS : [TILE_FORMS[mod1(3t + KU, 8)]]
        for form in forms, kc in [collect(0:(3KU + 1)); rand(rng, 4:300, 2)],
            rowB in (false, true), (α, β) in tile_scalars(T)

            A, B = tile_panels(rng, T, mr, NR, kc; rowB, normal=test_randn)
            PC = iszero(β) ? nan_filled(T, mr + 1, NR + 2) : test_randn(rng, T, mr + 1, NR + 2)
            C = view(PC, 2:(mr + 1), 2:(NR + 1))
            expected = tile_expected(form, α, A, B, β, C)
            outside = copy(PC)
            run_tile!(tile, form, α, A, B, β, C)
            @test bits_equal(collect(C), expected)
            # Only the tile is written.
            outside[2:(mr + 1), 2:(NR + 1)] .= C
            @test bits_equal(PC, outside)
        end
    end
end

@testitem "gemm tile: accuracy" setup = [TestUtils, TileCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(91)
    worst = WorstRatios()
    for T in (Float32, Float64, ComplexF32, ComplexF64),
        (bytes, R, NR) in TILE_PARAMETERS[1:4]

        W = bytes ÷ sizeof(T)
        mr = R * W
        tile = IB.RegisterTile{W,R,NR,2}()
        for kc in (1, 7, 64, 513), (α, β) in unique(tile_scalars(T)[[1, 3, end]])
            A, B = tile_panels(rng, T, mr, NR, kc; rowB=false, normal=test_randn)
            C0 = iszero(β) ? nan_filled(T, mr, NR) : test_randn(rng, T, mr, NR)
            C = run_tile!(tile, α, A, B, β, copy(C0))
            C0r = iszero(β) ? zeros(reference_type(T), mr, NR) : to_reference(C0)
            exact = IB.gemm_tile_reference!(to_reference(α), to_reference(collect(A)),
                                            to_reference(collect(B)), to_reference(β), C0r)
            S = abs(to_reference(α)) .* (abs.(to_reference(collect(A))) *
                                         abs.(to_reference(collect(B))))
            iszero(β) || (S .+= abs(to_reference(β)) .* abs.(to_reference(C0)))
            # The depth and underflow weight of the reference tile kernel,
            # those of gemm! with inner dimension kc.
            D = IB.rounding_depth(IB.gemm!, IB.Reference(), T, mr, NR, kc)
            μ = IB.underflow_weight(IB.gemm!, IB.Reference(), T, α, mr, NR, kc)
            bound = product_bound(S, D, complex_factor(T, α, β), μ, T)
            @test record!(worst, (T, mr, NR), error_ratio(C, exact, bound)) <= 1
            library = BLAS.gemm!('N', 'N', T(α), collect(A), collect(B), T(β),
                                 iszero(β) ? zeros(T, mr, NR) : copy(C0))
            ratio = error_ratio(C, to_reference(library), library_bound(S, D, kc, T))
            @test record!(worst, (T, mr, NR, :BLAS), ratio) <= 1
        end
    end
    report(worst, "gemm tile")
end

@testitem "gemm tile: allocation and parameters" setup = [TestUtils] begin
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

@testitem "gemm tile: the edge tile covers only its rows" setup = [TestUtils, TileCases] begin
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

@testitem "gemm tile: panel layouts, lane masks and unrolls" setup = [TestUtils, TileCases] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(921)
    draw(::Type{T}, m, n) where {T<:Real} = test_randn(rng, T, m, n)
    draw(::Type{Complex{T}}, m, n) where {T} =
        complex.(draw(T, m, n), draw(T, m, n))

    # Extra rows and columns surround each panel. Split storage has a padded
    # pitch too, so its imaginary offset is independent of the tile height.
    function input_panel(A::Matrix{T}, kind, KB) where {T}
        m, n = size(A)
        if kind === :split
            pitch = m + 2
            owner = fill(real(T)(NaN), 2pitch, n + 2)
            owner[2:(m + 1), 2:(n + 1)] .= real.(A)
            owner[(pitch + 2):(pitch + m + 1), 2:(n + 1)] .= imag.(A)
            panel = IB.SplitPanel{real(T)}(pointer(owner, 2 + size(owner, 1)), pitch)
        elseif kind === :row
            owner = fill(T(NaN), n + 2, m + 2)
            owner[2:(n + 1), 2:(m + 1)] .= transpose(A)
            panel = IB.RowPanel{T,KB}(pointer(owner, 2 + size(owner, 1)), size(owner, 1))
        else
            owner = fill(T(NaN), m + 2, n + 2)
            owner[2:(m + 1), 2:(n + 1)] .= A
            panel = IB.ColumnPanel{T}(pointer(owner, 2 + size(owner, 1)), size(owner, 1))
        end
        return owner, panel
    end

    function check_case(::Type{T}, tile::IB.RegisterTile{W,R,NR,KU}, kind, KB,
                        rowB, rowC, form) where {T,W,R,NR,KU}
        mr = W * R
        α = T <: Real ? T(0.7) : T(0.7 - 0.3im)
        sc(x) = TileCases.tile_scalar(T, x)
        depths = unique([collect(0:(3KU + 1)); KB - 1; KB; KB + 1; rand(rng, 31:47)])
        for kc in depths, mode in (:full, :edge, :lanes, :lanes_rows), β in (zero(T), T(-0.4))
            # Row panels expose their partial-row interface through lanes,
            # while edge tiles accept only column and split panels.
            kind === :row && mode === :edge && continue
            rows = mode in (:edge, :lanes_rows) ? mr - 1 : mr
            A, B = draw(T, mr, kc), draw(T, kc, NR)
            A[(rows + 1):end, :] .= T(NaN)
            OA, a = input_panel(A, kind, KB)
            OB, b = input_panel(B, rowB ? :row : :column, 1)
            C0 = iszero(β) ? fill(T(NaN), mr, NR) : draw(T, mr, NR)
            OC, c = input_panel(C0, rowC ? :row : :column, 1)
            C = rowC ? transpose(view(OC, 2:(NR + 1), 2:(mr + 1))) :
                view(OC, 2:(mr + 1), 2:(NR + 1))
            # Empty, full, within-vector and cross-vector ranges, including
            # first > 1 and distinct masks in successive transpose blocks.
            lanes = ntuple(j -> ((1, 0), (1, rows), (2, min(W, rows)),
                                  (W, rows), (rows, rows))[mod1(j, 5)], Val(NR))
            expected = copy(OC)
            E = rowC ? transpose(view(expected, 2:(NR + 1), 2:(mr + 1))) :
                view(expected, 2:(mr + 1), 2:(NR + 1))
            reference = tile_expected(form, α, A[1:rows, :], B, β, C0[1:rows, :])
            for j in 1:NR
                lo, hi = mode in (:lanes, :lanes_rows) ? lanes[j] : (1, rows)
                E[lo:hi, j] .= reference[lo:hi, j]
            end
            GC.@preserve OA OB OC begin
                if mode === :full
                    IB.gemm_tile!(tile, form, kc, sc(α), a, b, sc(β), c)
                elseif mode === :edge
                    IB.gemm_tile_edge!(tile, form, kc, sc(α), a, b, sc(β), c, rows)
                elseif mode === :lanes
                    IB.gemm_tile_lanes!(tile, form, kc, sc(α), a, b, sc(β), c, lanes)
                else
                    IB.gemm_tile_lanes!(tile, form, kc, sc(α), a, b, sc(β), c, lanes, rows)
                end
            end
            @test bits_equal(OC, expected)
        end
    end

    for T in (Float32, Float64, ComplexF32, ComplexF64)
        kinds = T <: Real ? (:column, :row) : (:column, :row, :split)
        for kind in kinds, KB in (kind === :row ? (1, 2, 8) : (1,)),
            rowB in (false, true), rowC in (false, true)

            form = T <: Real ? TILE_FORMS[1] : TILE_FORMS[1 + 4rowB + 2rowC + (KB % 2)]
            check_case(T, IB.RegisterTile{4,2,9,2}(), kind, KB, rowB, rowC, form)
        end
        # A single-vector partial row block exercises repeated-row padding,
        # including the ComplexF32 block-transpose path.
        check_case(T, IB.RegisterTile{4,1,9,2}(), :row, 2, false, true, TILE_FORMS[end])
        for KU in 1:8
            form = T <: Real ? TILE_FORMS[1] : TILE_FORMS[KU]
            check_case(T, IB.RegisterTile{2,2,5,KU}(), :column, 1,
                       isodd(KU), iseven(KU), form)
        end
    end
end
