using LinearAlgebra, Random, StableRNGs
const IB = InnerBLAS
function check_tile_accuracy(; sweep=false)
    assert_fp_environment()
    rng = StableRNG(91)
    worst = WorstRatios()
    for T in (Float32, Float64, ComplexF32, ComplexF64),
        (bytes, R, NR) in (sweep ? TILE_PARAMETERS[1:4] : TILE_PARAMETERS[1:1])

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
