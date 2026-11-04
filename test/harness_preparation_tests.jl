@testsetup module PreparationHarness
using LinearAlgebra
include(joinpath(@__DIR__, "..", "bench", "profile_preparation.jl"))

function fixture(::Type{T}, m, n, layout) where {T}
    parent = zeros(T, layout == :rowstride ? 2m + 1 : m + 3, n + 2)
    A = layout == :dense ? zeros(T, m, n) :
        layout == :padded ? view(parent, 1:m, 1:n) : view(parent, 2:2:2m, 1:n)
    for j in 1:n, i in 1:m
        A[i, j] = T((i - j) / (64 * max(m, n)))
    end
    return A
end

function execute!(kernel, side, trans, alpha, A, B, prepared)
    return kernel(side, 'L', trans, 'N', alpha, A, B, prepared.ws, prepared.alg)
end
end

@testitem "harness: triangular preparation restores inputs and owns workspace" setup = [PreparationHarness] begin
    const H = PreparationHarness
    H.BLAS.set_num_threads(1)
    for T in (Float32, Float64), side in ('L', 'R'), trans in ('N', 'T'), order in (9, 129),
        layout in (:dense, :padded, :rowstride)
        width = order == 9 ? 5 : 32
        m, n = side == 'L' ? (order, width) : (width, order)
        A = H.fixture(T, order, order, layout)
        for i in 1:order
            A[i, i] = 2
        end
        B = H.fixture(T, m, n, layout)
        A0, B0 = copy(A), copy(B)
        alpha = T(0.75)
        for kernel in (H.InnerBLAS.trsm!, H.InnerBLAS.trmm!)
            prepared = kernel === H.InnerBLAS.trsm! ?
                H.prepare_trsm!(side, 'L', trans, 'N', alpha, A, B; register_file=:neon) :
                H.prepare_trmm!(side, 'L', trans, 'N', alpha, A, B;
                               policy=H.InnerBLAS.Fast(trmm_pack_columns=32))
            @test isequal(A, A0) && isequal(B, B0)
            @test !Base.mightalias(prepared.ws, A) && !Base.mightalias(prepared.ws, B)
            reference = kernel === H.InnerBLAS.trsm! ?
                H.BLAS.trsm!(side, 'L', trans, 'N', alpha, copy(A), copy(B)) :
                H.BLAS.trmm!(side, 'L', trans, 'N', alpha, copy(A), copy(B))
            H.execute!(kernel, side, trans, alpha, A, B, prepared)
            bound = max(100, order) * eps(T)
            @test isapprox(B, reference; rtol=bound, atol=bound)
            copyto!(B, B0)
            @test (@allocated H.execute!(kernel, side, trans, alpha, A, B, prepared)) == 0
            copyto!(B, B0)
        end
        first = H.prepare_trsm!(side, 'L', trans, 'N', alpha, A, B; register_file=:neon)
        second = H.prepare_trsm!(side, 'L', trans, 'N', alpha, A, B; register_file=:neon)
        @test first.ws !== second.ws
    end
    A, B = ones(3, 3), ones(3, 2)
    @test_throws ArgumentError H.prepare_trsm!('L', 'L', 'N', 'N', 0.75, A, B;
                                              register_file=:unknown)
    @test_throws DimensionMismatch H.prepare_trsm!('R', 'L', 'N', 'N', 0.75, A, B;
                                                  register_file=:neon)
    @test B == ones(3, 2)
    fail_after_write(side, uplo, trans, diag, alpha, A, B, ws, alg) =
        (B[1, 1] = 0; error("warmup failed"))
    @test_throws ErrorException H.warm_triangular!(fail_after_write, 'L', 'L', 'N', 'N',
                                                   0.75, A, B, UInt8[], nothing)
    @test B == ones(3, 2)
end

@testitem "harness: preparation clocks surround top-level public calls" setup = [PreparationHarness] begin
    const H = PreparationHarness
    for T in (Float32, Float64), kernel in ("trsm", "trmm")
        code = H.profile_preparation_code(T, :neon, kernel)
        @test Meta.parseall(code) isa Expr
        @test occursin("start = compilation_stamp()\nInnerBLAS.$(kernel)!", code)
        @test occursin("alg, ws = prepared.alg, prepared.ws\nsetup_wall, setup_compile = compilation_seconds", code)
        @test occursin("@assert isequal(B,B0)", code)
    end
    @test_throws ErrorException H.profile_preparation_code(Float64, :neon, "gemm")
end
