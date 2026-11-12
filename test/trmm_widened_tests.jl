# Tests of `trmm!` with `Widened{F}(Vectorized{W,U}())`: the bits of the
# vectorized product in the compute type on converted copies, each element
# rounded once, for both sides, every triangle, flag and diagonal, scalars
# and orders, real and complex storage, strided operands; the other triangle
# and a unit diagonal not read; the workspace, the errors and allocation.

@testitem "trmm!: widened vectorized products have the bits of the vectorized product in the compute type" tags = [:structured] setup = [
    TestUtils, TrmmCases,
] begin
    using BFloat16s
    using LinearAlgebra, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(4601)
    for (T, F) in ((Float16, Float32), (BFloat16, Float32), (ComplexF16, Float32), (Float32, Float64),
                   (ComplexF32, Float64)), side in ('L', 'R'), uplo in ('U', 'L'),
        ta in (T <: Complex ? ('N', 'T', 'C') : ('N', 'T')), diag in ('N', 'U'),
        (k, other) in ((1, 3), (9, 13), (37, 6))

        S = promote_type(F, T)
        m, n = side == 'L' ? (k, other) : (other, k)
        # The fixture holds NaN in the other triangle and a unit diagonal.
        A, B = trmm_operands(rng, T, side, uplo, diag, m, n)
        for inner in (IB.default_algorithm(IB.trmm!, S, S), IB.Vectorized{4,1}()),
            α in (one(T), T(0.5), T(-3))

            alg = IB.Widened{F}(inner)
            expected = T.(IB.trmm!(side, uplo, ta, diag, α, S.(A), S.(B), inner))
            @test all(isfinite, expected)
            ws = zeros(UInt8, IB.trmm_workspace_size(T, side, m, n, alg))
            @test bits_equal(IB.trmm!(side, uplo, ta, diag, α, A, copy(B), ws, alg), expected)
            # Strided operands are copied with unit-stride columns.
            Bs = copyto!(view(zeros(T, 2m, n), 1:2:(2m), :), B)
            As = copyto!(view(fill(T(NaN), 2k, k), 1:2:(2k), :), A)
            @test bits_equal(collect(IB.trmm!(side, uplo, ta, diag, α, As, Bs, ws, alg)),
                             expected)
        end
    end
end

@testitem "trmm!: widened vectorized products check and do not allocate" tags = [:structured, :allocation] setup = [
    TestUtils,
] begin
    using BFloat16s
    using LinearAlgebra
    const IB = InnerBLAS
    WV = IB.Widened{Float32}(IB.Vectorized{8,2}())
    A, B = Float16.(Matrix(2.0I, 4, 4)), Float16.(ones(4, 3))
    Bc = copy(B)
    bytes = IB.trmm_workspace_size(Float16, 'L', 4, 3, WV)
    # The copies of A and B, each at a 64-byte boundary.
    @test bytes == 63 + 64 + 4 * 3 * 4
    @test IB.trmm_workspace_size(Float16, 'R', 3, 4, WV) == bytes
    @test IB.trmm_workspace_size(Float32, 'L', 4, 3, WV) == bytes
    @test IB.trmm_workspace_size(Float64, 'L', 40, 30, IB.default_algorithm(IB.trmm!, Float64)) == 0
    @test IB.trmm_workspace_size(Float64, 'L', 40, 30, IB.Reference()) == 0
    @test IB.trmm_workspace_size(Float16, 'L', 0, 0, WV) == 63
    @test_throws ArgumentError IB.trmm_workspace_size(Float16, 'X', 4, 3, WV)
    @test_throws ArgumentError IB.trmm_workspace_size(Float16, 'L', -1, 3, WV)
    @test_throws ArgumentError IB.trmm_workspace_size(BigFloat, 'L', 4, 3, WV)
    @test_throws ArgumentError IB.trmm_workspace_size(Float64, 'L', 4, 3,
                                                      IB.Unpacked{8,1,6,1}())
    # A missing or short workspace, mixed element types and a Float16
    # compute type are rejected before B is written.
    @test_throws ArgumentError IB.trmm!('L', 'U', 'N', 'N', 1, A, Bc, WV)
    @test_throws ArgumentError IB.trmm!('L', 'U', 'N', 'N', 1, A, Bc,
                                        zeros(UInt8, bytes - 1), WV)
    @test_throws ArgumentError IB.trmm!('L', 'U', 'N', 'N', 1, A, Float32.(Bc),
                                        zeros(UInt8, 4096), WV)
    @test_throws ArgumentError IB.trmm!('L', 'U', 'N', 'N', 1, A, Bc, zeros(UInt8, 4096),
                                        IB.Widened{Float16}(IB.Vectorized{8,2}()))
    @test Bc == B
    # α == 0 writes zeros without reading A or B; an empty B returns B.
    Z = IB.trmm!('R', 'U', 'N', 'N', 0, fill(Float16(NaN), 3, 3), fill(Float16(NaN), 4, 3),
                 zeros(UInt8, IB.trmm_workspace_size(Float16, 'R', 4, 3, WV)), WV)
    @test all(iszero, Z)
    E = zeros(Float16, 0, 3)
    @test IB.trmm!('L', 'U', 'N', 'N', 1, zeros(Float16, 0, 0), E, zeros(UInt8, 63), WV) === E
    # A workspace given with another algorithm is not used.
    @test IB.trmm!('L', 'U', 'N', 'N', 1, Float32.(A), Float32.(B), UInt8[]) ==
          IB.trmm!('L', 'U', 'N', 'N', 1, Float32.(A), Float32.(B))
    # The wrapper form takes the workspace as well.
    ws = zeros(UInt8, bytes)
    @test IB.trmm!('L', 2, UpperTriangular(A), copy(B), ws, WV) ==
          IB.trmm!('L', 'U', 'N', 'N', 2, A, copy(B), ws, WV)
    # The depth is that of the vectorized product in the compute type, with
    # one storage rounding.
    @test IB.rounding_depth(IB.trmm!, WV, Float32, 40) ==
          IB.rounding_depth(IB.trmm!, IB.Vectorized{8,2}(), Float32, 40)
    @test IB.storage_roundings(IB.trmm!, WV, 40) == 1
    for T in (Float16, BFloat16, ComplexF16)
        M, V = Matrix{T}, Vector{UInt8}
        @test isempty(allocations(IB.trmm!, Char, Char, Char, Char, T, M, M, V, typeof(WV)))
    end
end
