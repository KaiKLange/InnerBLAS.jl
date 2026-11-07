using Random, StableRNGs
const IB = InnerBLAS
function check_tile_layouts(; sweep=false)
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
        for kind in kinds, KB in (sweep && kind === :row ? (1, 2, 8) : (1,)),
            rowB in (false, true), rowC in (false, true)

            form = T <: Real ? TILE_FORMS[1] : TILE_FORMS[1 + 4rowB + 2rowC + (KB % 2)]
            check_case(T, IB.RegisterTile{4,2,9,2}(), kind, KB, rowB, rowC, form)
        end
        # A single-vector partial row block exercises repeated-row padding,
        # including the ComplexF32 block-transpose path.
        check_case(T, IB.RegisterTile{4,1,9,2}(), :row, 2, false, true, TILE_FORMS[end])
        for KU in (sweep ? (1:8) : (1, 3))
            form = T <: Real ? TILE_FORMS[1] : TILE_FORMS[KU]
            check_case(T, IB.RegisterTile{2,2,5,KU}(), :column, 1,
                       isodd(KU), iseven(KU), form)
        end
    end
end
