using Random, StableRNGs
const IB = InnerBLAS
function check_tile_bits(; sweep=false)
    assert_fp_environment()
    rng = StableRNG(90)
    parameters = sweep ? TILE_PARAMETERS : TILE_PARAMETERS[[1, 2, 7]]
    for T in (Float32, Float64, ComplexF32, ComplexF64),
        (t, (bytes, R, NR)) in enumerate(parameters), KU in (sweep ? (1, 2, 3) : (1, 3))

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
