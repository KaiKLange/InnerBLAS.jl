@testitem "trsm!: default and shipped profile tile edges" setup = [TestUtils, TrsmCases] begin
    using Random
    const IB = InnerBLAS
    assert_fp_environment()
    function check_algorithm(::Type{T}, alg::Alg) where {T,Alg}
        rng = Xoshiro(156)
        for side in ('L', 'R')
            selected = side == 'L' ? alg.left : alg.right
            W, R, NR = typeof(selected.unpacked).parameters[1:3]
            rows = W * R
            # Sweep each output dimension while the other contains a full tile
            # and a remainder. Include the first packed diagonal-block edge.
            shapes = unique(vcat([(m, NR + 1) for m in 0:(3rows + 1)],
                                 [(rows + 1, n) for n in 0:(3NR + 1)],
                                 [side == 'L' ? (selected.packed.kc + 1, NR + 1) :
                                  (rows + 1, selected.packed.kc + 1)]))
            bytes = maximum(IB.trsm_workspace_size(T, side, m, n, alg) for (m, n) in shapes)
            ws = fill(0xff, bytes)
            for (m, n) in shapes, uplo in ('L', 'U'), trans in ('N', 'T', 'C'),
                diag in ('N', 'U')
                A, B = trsm_operands(rng, T, side, uplo, diag, m, n)
                alpha = T <: Complex ? T(0.5 + 0.25im) : T(0.75)
                expected = IB.trsm!(side, uplo, trans, diag, alpha, A, copy(B), IB.Reference())
                @test bits_equal(IB.trsm!(side, uplo, trans, diag, alpha, A, copy(B), alg),
                                 expected)
                @test bits_equal(IB.trsm!(side, uplo, trans, diag, alpha, A, copy(B), ws, alg),
                                 expected)
            end
        end
    end
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        empty = zeros(T, 0, 0)
        algorithms = Any[Base.invokelatest(IB.default_algorithm, IB.trsm!, empty, empty)]
        for file in keys(IB.GEMM_TILES)
            profile = Base.invokelatest(IB.gemm_profile, T, file)
            push!(algorithms, profile.trsm)
        end
        for alg in unique(algorithms)
            @info "TRSM tile sweep" type=T left=typeof(alg.left.unpacked) right=typeof(alg.right.unpacked)
            # Specialize one profile at a time, outside the heterogeneous table loop.
            Base.invokelatest(check_algorithm, T, alg)
        end
    end
end
