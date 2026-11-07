# Tests of `trsv!` and `trmv!` with `Widened{F}(Vectorized{W,U}())`: for
# `trsv!` the bits of the widened reference, for `trmv!` those of the
# vectorized kernel in the compute type on converted values, each element
# rounded once, for every triangle, flag and diagonal, orders across the
# vectors, real and complex storage, strided and generic operands; the other
# triangle and a unit diagonal not read; the workspace, the errors and
# allocation.

@testitem "trsv!, trmv!: widened vectorized kernels in the compute type" tags = [:other] setup = [
    TestUtils, TriangularCases,
] begin
    using BFloat16s
    using LinearAlgebra, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(4701)
    for (T, F) in ((Float16, Float32), (BFloat16, Float32), (ComplexF16, Float32), (Float32, Float64),
                   (ComplexF32, Float64)), uplo in ('U', 'L'),
        trans in (T <: Complex ? ('N', 'T', 'C') : ('N', 'T')), diag in ('N', 'U'),
        n in (1, 7, 40)

        S = promote_type(F, T)
        # The fixture holds NaN in the other triangle and a unit diagonal.
        A, x = triangular_operands(rng, T, uplo, diag, n)
        # A without unit stride, and an A of the generic layout.
        As = copyto!(view(fill(T(NaN), 2n, n), 1:2:(2n), :), A)
        Ag = PermutedDimsArray(permutedims(A), (2, 1))
        for inner in (IB.default_algorithm(IB.trsv!, S, S), IB.Vectorized{4,1}())
            alg = IB.Widened{F}(inner)
            ws = zeros(UInt8, IB.trsv_workspace_size(T, n, alg))
            solved = IB.trsv!(uplo, trans, diag, A, copy(x), IB.Widened{F}(IB.Reference()))
            @test all(isfinite, solved)
            @test bits_equal(IB.trsv!(uplo, trans, diag, A, copy(x), ws, alg), solved)
            xs = copyto!(view(zeros(T, 3n), 1:3:(3n)), x)
            @test bits_equal(collect(IB.trsv!(uplo, trans, diag, As, xs, ws, alg)), solved)
            @test bits_equal(IB.trsv!(uplo, trans, diag, Ag, copy(x), ws, alg), solved)
            product = T.(IB.trmv!(uplo, trans, diag, S.(A), S.(x), inner))
            @test all(isfinite, product)
            @test bits_equal(IB.trmv!(uplo, trans, diag, A, copy(x), ws, alg), product)
            xs = copyto!(view(zeros(T, 3n), 1:3:(3n)), x)
            @test bits_equal(collect(IB.trmv!(uplo, trans, diag, As, xs, ws, alg)), product)
            @test bits_equal(IB.trmv!(uplo, trans, diag, Ag, copy(x), ws, alg), product)
            # For op(A) = A the vectorized product has the bits of the
            # reference order.
            trans == 'N' &&
                @test bits_equal(product, IB.trmv!(uplo, trans, diag, A, copy(x),
                                                   IB.Widened{F}(IB.Reference())))
        end
    end
end

@testitem "trsv!, trmv!: widened vectorized kernels check and do not allocate" tags = [:other, :allocation] setup = [
    TestUtils,
] begin
    using BFloat16s
    using LinearAlgebra
    const IB = InnerBLAS
    WV = IB.Widened{Float32}(IB.Vectorized{8,2}())
    A, x = Float16.(Matrix(2.0I, 4, 4)), Float16.(ones(4))
    bytes = IB.trsv_workspace_size(Float16, 4, WV)
    # The copy of x at a 64-byte boundary.
    @test bytes == 63 + 4 * 4
    @test IB.trsv_workspace_size(Float32, 4, WV) == bytes
    @test IB.trsv_workspace_size(Float16, 0, WV) == 63
    @test IB.trsv_workspace_size(Float64, 40) == 40 * 8 + 63
    @test IB.trsv_workspace_size(Float16, 40, IB.Widened{Float32}(IB.Reference())) == 0
    @test_throws ArgumentError IB.trsv_workspace_size(Float16, -1, WV)
    @test_throws ArgumentError IB.trsv_workspace_size(BigFloat, 4, WV)
    @test_throws ArgumentError IB.trsv_workspace_size(Float64, 4, IB.Packed{8,1,6,1}(8, 8, 8))
    for f in (IB.trsv!, IB.trmv!)
        xc = copy(x)
        # A missing or short workspace, mixed element types, a Float16
        # compute type and the batch are rejected before x is written.
        @test_throws ArgumentError f('U', 'N', 'N', A, xc, WV)
        @test_throws ArgumentError f('U', 'N', 'N', A, xc, zeros(UInt8, bytes - 1), WV)
        @test_throws ArgumentError f('U', 'N', 'N', A, Float32.(xc), zeros(UInt8, 4096), WV)
        @test_throws ArgumentError f('U', 'N', 'N', A, xc, zeros(UInt8, 4096),
                                     IB.Widened{Float16}(IB.Vectorized{8,2}()))
        @test xc == x
        # An empty x returns x; a workspace given with another algorithm is
        # not used; the wrapper form takes the workspace as well.
        E = Float16[]
        @test f('U', 'N', 'N', zeros(Float16, 0, 0), E, zeros(UInt8, 63), WV) === E
        @test f('U', 'N', 'N', Float32.(A), Float32.(x), UInt8[], IB.Reference()) ==
              f('U', 'N', 'N', Float32.(A), Float32.(x), IB.Reference())
        ws = zeros(UInt8, bytes)
        @test f(UpperTriangular(A), copy(x), ws, WV) == f('U', 'N', 'N', A, copy(x), ws, WV)
        for T in (Float16, BFloat16, ComplexF16)
            @test isempty(allocations(f, Char, Char, Char, Matrix{T}, Vector{T},
                                      Vector{UInt8}, typeof(WV)))
        end
    end
    @test_throws ArgumentError IB.trsv_batch!('U', 'N', 'N', zeros(Float16, 4, 4, 2),
                                              ones(Float16, 4, 2), WV)
    # The depths are those of the inner algorithm in the compute type, with
    # one storage rounding.
    @test IB.rounding_depth(IB.trsv!, WV, Float32, 40) ==
          IB.rounding_depth(IB.trsv!, IB.Vectorized{8,2}(), Float32, 40)
    @test IB.rounding_depth(IB.trmv!, WV, Float32, 40) ==
          IB.rounding_depth(IB.trmv!, IB.Vectorized{8,2}(), Float32, 40)
    @test IB.storage_roundings(IB.trsv!, WV, 40) == 1
    @test IB.storage_roundings(IB.trmv!, WV, 40) == 1
end
