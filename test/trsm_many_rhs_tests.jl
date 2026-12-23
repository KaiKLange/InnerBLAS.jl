@testsetup module TrsmManyRhs
using InnerBLAS
const IB = InnerBLAS
export solve_full_rows!

# Exercise the register solve even when the shape rule selects another driver.
function solve_full_rows!(uplo, trans, diag, α, A, B)
    m, n = size(B)
    @assert m in (8, 16) && stride(A, 1) == stride(B, 1) == 1
    fa = IB.op_flag(trans, eltype(A))
    flags = IB.TrsmFlags(true, IB.op_lower(uplo == 'U', fa), diag == 'U')
    GC.@preserve A B IB.trsm_left_rows!(flags, fa, α, IB.first_address(A), stride(A, 2),
                                        IB.first_address(B), stride(B, 2), m, n)
    return B
end
end

@testitem "trsm!: many right-hand sides in registers" tags = [:structured] setup = [TestUtils, TrsmCases, TrsmManyRhs] begin
    using LinearAlgebra, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(3098)
    for T in (Float64, ComplexF32), (m, n, u, t, d) in (
            (8, 32, 'L', 'N', 'N'), (8, 33, 'U', 'C', 'U'),
            (16, 512, 'L', 'N', 'N'), (16, 67, 'L', 'C', 'N'),
            (16, 34, 'U', 'T', 'N'), (16, 31, 'U', 'N', 'U'))
        A, B = trsm_operands(rng, T, 'L', u, d, m, n)
        if T <: Complex && d == 'N'
            # Exercise both branches of the division by a complex diagonal.
            A[1, 1], A[2, 2] = T(2 + 0.25im), T(0.25 - 2im)
        end
        α = T <: Complex && t != 'N' ? T(0.75 - 0.25im) : real(T)(0.7)
        ref = IB.trsm!('L', u, t, d, α, A, copy(B), IB.Reference())
        blas = BLAS.trsm!('L', u, t, d, T(α), A, copy(B))
        @test isapprox(ref, blas; rtol=8m * eps(real(T)))
        @test bits_equal(solve_full_rows!(u, t, d, α, A, copy(B)), ref)
        @test bits_equal(IB.trsm!('L', u, t, d, α, A, copy(B), IB.Fast()), ref)
        ws = fill(0xff, IB.trsm_workspace_size(T, 'L', m, n, IB.Fast()))
        @test bits_equal(IB.trsm!('L', u, t, d, α, A, copy(B), ws, IB.Fast()), ref)
        if !isempty(ws)
            out = copy(B)
            @test_throws ArgumentError IB.trsm!('L', u, t, d, α, A, out, ws[2:end], IB.Fast())
            @test bits_equal(out, B)
        end
    end
    # A real scale must not mix an infinite component into the other one.
    T = ComplexF32
    A, B = trsm_operands(rng, T, 'L', 'L', 'U', 8, 35)
    B[end, 1] = T(Inf, 1)
    ref = IB.trsm!('L', 'L', 'N', 'U', 0.5f0, A, copy(B), IB.Reference())
    @test bits_equal(solve_full_rows!('L', 'N', 'U', 0.5f0, A, copy(B)), ref)
    @test all(iszero, IB.trsm!('L', 'L', 'N', 'U', 0, fill!(A, T(NaN)),
                               fill!(B, T(NaN)), IB.Fast()))
end

@testitem "trsm!: many right-hand sides allocate no scratch" tags = [:structured, :allocation] setup = [TrsmCases, TrsmManyRhs] begin
    using StableRNGs
    const IB = InnerBLAS
    function solve_bytes(A, B, ws)
        α = one(real(eltype(A)))
        solve_full_rows!('L', 'C', 'N', α, A, B)
        IB.trsm!('L', 'L', 'C', 'N', α, A, B, ws, IB.Fast())
        a = @allocated solve_full_rows!('L', 'C', 'N', α, A, B)
        b = @allocated IB.trsm!('L', 'L', 'C', 'N', α, A, B, ws, IB.Fast())
        return a, b
    end
    rng = StableRNG(3099)
    for T in (Float64, ComplexF32), m in (8, 16)
        A, B = trsm_operands(rng, T, 'L', 'L', 'N', m, 513)
        ws = zeros(UInt8, IB.trsm_workspace_size(T, 'L', m, 513, IB.Fast()))
        @test solve_bytes(A, B, ws) == (0, 0)
    end
end

@testitem "trsm!: many right-hand sides and partial groups" tags = [:structured, :sweep] setup = [TestUtils, TrsmCases, TrsmManyRhs] begin
    using StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(3100)
    for T in (Float64, ComplexF32), m in (8, 16), n in (31, 32, 33, 62, 63, 64, 65, 257),
        u in ('L', 'U'), t in ('N', 'T', 'C'), d in ('N', 'U')
        A, B = trsm_operands(rng, T, 'L', u, d, m, n)
        α = T <: Complex && isodd(n) ? T(-0.25 + 0.5im) : real(T)(-0.75)
        ref = IB.trsm!('L', u, t, d, α, A, copy(B), IB.Reference())
        # Padded columns visited backwards. Check every element outside the view.
        P = fill(T(5), m + 3, n + 2)
        rows, cols = 2:(m + 1), (n + 1):-1:2
        expected = copy(P)
        expected[rows, cols] .= ref
        out = view(P, rows, cols)
        solve_full_rows!(u, t, d, α, A, copyto!(out, B))
        @test bits_equal(P, expected)
        IB.trsm!('L', u, t, d, α, A, copyto!(out, B), IB.Fast())
        @test bits_equal(P, expected)
    end
end

@testitem "trsm!: many right-hand sides selection" tags = [:structured] begin
    const IB = InnerBLAS
    for T in (Float64, Float32, ComplexF32, ComplexF64), m in (7, 8, 9, 15, 16, 17),
        n in (31, 32, 2048, 2049), fa in (IB.NoTrans(), IB.Trans(), IB.ConjTrans())
        want = Sys.ARCH === :aarch64 && 32 <= n <= 2048 &&
               ((T === ComplexF32 && m in (8, 16)) ||
                (T === Float64 && (m == 8 || (m == 16 && !(fa isa IB.NoTrans)))))
        @test IB.trsm_many_rhs(T, fa, m, n) == want
    end
end
