@testitem "Fast SYR2K HER2K short products preserve both rounded updates" tags = [:other, :allocation] setup = [Rank2kCases] begin
    using Random
    const IB = InnerBLAS

    function check(rng, f::F, ::Type{T}, n, k, ul, α, β) where {F,T}
        herm = f === IB.her2k!
        rows = 2:(n + 1)
        A = view(randn(rng, T, n + 2, k), rows, k:-1:1)
        B = view(randn(rng, T, n + 2, k), rows, k:-1:1)
        P = randn(rng, T, n + 2, n)
        C = view(P, rows, n:-1:1)
        if n == 33
            A[1, 1] = -zero(T)
            B[2, 1] = T(floatmax(Float64))
            B[end, 2] = T(NaN)
            if T <: Complex
                A[4, 2] = complex(Inf, -0.0)
                C[3, 3] = complex(0.5, NaN)
                C[5, 6] = complex(0.25, Inf)
            end
        end
        iszero(β) && fill!(C, T(NaN))
        C0, guard = copy(C), P[[1, end], :]
        ws = zeros(UInt8, IB.gemmt_workspace_size(T, n, k, IB.Fast()))
        ref = composed_rank_2k!(herm, ul, 'N', α, A, B, β, copy(C0), ws, IB.Reference())
        @test isequal(f(ul, 'N', α, A, B, β, C, ws, IB.Fast()), ref)
        @test isequal(f(ul, 'N', α, A, B, β, copy(C0), IB.Fast()), ref)
        copyto!(C, C0)
        @test (@allocated f(ul, 'N', α, A, B, β, C, ws, IB.Fast())) == 0

        # Exercise the fused loop even on hosts where Fast uses two passes.
        copyto!(C, C0)
        IB.fused_rank_2k!(Val(k), Val(herm), IB.uplo_flag(ul), α, A, B, β, C, n)
        @test isequal(C, ref)
        @test P[[1, end], :] == guard
    end

    rng = Xoshiro(6154)
    for n in ((0:7)..., 31, 32, 33, 63, 64, 65), k in 2:4, ul in ('L', 'U')
        for β in (0.0, 1.0, -0.25)
            check(rng, IB.syr2k!, Float64, n, k, ul, -0.75, β)
            check(rng, IB.her2k!, ComplexF64, n, k, ul, -0.75 + 0.25im, β)
        end
        check(rng, IB.her2k!, Float64, n, k, ul, -1.0, 1.0)
        check(rng, IB.her2k!, ComplexF64, n, k, ul, -1.0, 1.0)
        check(rng, IB.syr2k!, ComplexF64, n, k, ul, -0.75 + 0.25im, 1.0)
        check(rng, IB.syr2k!, ComplexF64, n, k, ul, 1.0 + 0.0im, 1.0 + 0.0im)
        check(rng, IB.syr2k!, ComplexF64, n, k, ul, -0.5, -0.75 + 0.25im)
    end
    A = fill(ComplexF64(NaN), 33, 2)
    C = randn(rng, ComplexF64, 33, 33)
    before = copy(C)
    IB.syr2k!('L', 'N', 0.0, A, A, 1.0, C, IB.Fast())
    @test isequal(C, before)
    randn!(rng, A)
    ref = IB.her2k!('U', 'N', -1.0, A, copy(A), 1.0, copy(C), IB.Reference())
    @test isequal(IB.her2k!('U', 'N', -1.0, A, A, 1.0, C, IB.Fast()), ref)
end

@testitem "Fast SYR2K HER2K short products at the selection boundaries" tags = [:sweep, :other] begin
    using LinearAlgebra, Random
    const IB = InnerBLAS
    function check(rng, f::F, ::Type{T}, n, k, ul, α) where {F,T}
        A, B = randn(rng, T, n, k), randn(rng, T, n, k)
        C = randn(rng, T, n, n)
        if f === IB.her2k!
            for i in 1:n
                C[i, i] = real(C[i, i])
            end
        end
        d = IB.default_algorithm(f, A, B, C)
        ws = zeros(UInt8, IB.gemmt_workspace_size(T, n, k, IB.Fast()))
        ref = f(ul, 'N', α, A, B, 1.0, copy(C), ws, d)
        out = f(ul, 'N', α, A, B, 1.0, copy(C), ws, IB.Fast())
        @test isequal(out, ref)
        blas = f === IB.her2k! ? BLAS.her2k! : BLAS.syr2k!
        blas(ul, 'N', T(α), A, B, f === IB.her2k! ? 1.0 : one(T), C)
        @test isapprox(out, C; rtol=32k * eps(Float64))
    end
    for (T, limits) in ((Float64, (512, 256, 128)), (ComplexF64, (1024, 1024, 1024)))
        @test !IB.short_rank_2k(T, 64, 1)
        @test !IB.short_rank_2k(T, 64, 5)
        for (k, limit) in zip(2:4, limits)
            @test !IB.short_rank_2k(T, 31, k)
            @test IB.short_rank_2k(T, 32, k)
            @test IB.short_rank_2k(T, limit, k)
            @test !IB.short_rank_2k(T, limit + 1, k)
        end
    end
    rng = Xoshiro(6155)
    for (f, T, α) in ((IB.syr2k!, Float64, -1.0),
                      (IB.syr2k!, ComplexF64, -0.75 + 0.25im),
                      (IB.her2k!, ComplexF64, -0.75 + 0.25im))
        for ul in ('L', 'U'), n in (31, 32, 33, 127, 128, 129, 257), k in 1:5
            check(rng, f, T, n, k, ul, α)
        end
        for n in (1023, 1024, 1025)
            check(rng, f, T, n, 2, 'L', α)
        end
    end
end
