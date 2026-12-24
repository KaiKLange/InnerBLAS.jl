using Test, InnerBLAS
include("guard_pages.jl")
using .GuardPages
const IB = InnerBLAS

# Every kernel that takes a triangle, with the elements outside it (and a
# unit diagonal) on inaccessible pages: a read of one of them terminates
# this process, and a write raises a `ReadOnlyMemoryError`, which fails the
# item. Each result is compared with the call on an
# ordinary matrix whose other triangle holds NaN.

const SWEEP = "--sweep" in ARGS
const FAMILY = only(filter(a -> !startswith(a, "--"), ARGS))
const ALL_TYPES = (Float32, Float64, ComplexF32, ComplexF64)
const TYPES = SWEEP ? ALL_TYPES : (Float64, ComplexF64)
const PAGE = Int(ccall(:getpagesize, Cint, ()))
fits(::Type{T}, n) where {T} = n * sizeof(T) <= PAGE

# Exact values that differ between neighboring elements, with a diagonal of
# 2 and, with `spd`, a dominant real diagonal for the Cholesky kernels.
function triangle_values(::Type{T}, n; spd::Bool=false) where {T}
    A = T[((i * 7 + j * 3) % 11 - 5) / 32 +
          (T <: Complex ? im * ((i + 2j) % 5 - 2) / 64 : 0) for i in 1:n, j in 1:n]
    for i in 1:n
        A[i, i] = spd ? T(n + 2) : T(2)
    end
    return A
end
# The ordinary matrix of a call: the stored elements of `A`, NaN elsewhere,
# as a view of the rows of a longer matrix, the type of the guarded views,
# so that both calls compile once.
function nan_outside(A::Matrix{T}, uplo, unit=false) where {T}
    n = size(A, 1)
    M = fill(T(NaN), n + 1, n)
    for j in 1:n, i in 1:n
        stored_element(uplo, unit, i, j) && (M[i, j] = A[i, j])
    end
    return view(M, 1:n, 1:n)
end
function stored_equal(A, B, uplo, unit=false)
    n = size(B, 1)
    return all(isequal(A[i, j], B[i, j]) for j in 1:n for i in 1:n
               if stored_element(uplo, unit, i, j))
end
const WORKSPACE = zeros(UInt8, 1 << 25)
workspace(bytes) = view(WORKSPACE, 1:bytes)
with_ws(f, ws, args...) = ws === nothing ? f(args...) : f(args..., ws)
algorithms() = SWEEP ? (nothing, IB.Fast()) : (nothing,)
function padded_tile(::Type{T}) where {T}
    W = 64 ÷ sizeof(real(T))
    return T <: Real ? IB.Packed{W,4,6,2}(4W + 2, 5, 7) : IB.Packed{W,2,6,1}(2W + 2, 5, 7)
end
call(f, alg, args...) = alg === nothing ? f(args...) : f(args..., alg)

# Orders around the vector widths and the blocks of rows of the default
# kernels, small enough for one page per column.
function level2_orders(::Type{T}) where {T}
    W = 64 ÷ sizeof(T)
    orders = SWEEP ? [0:(2W + 2); 4W - 1; 4W; 4W + 1; 5W + 3; 6W + 1] :
                    [0, 1, W - 1, W, W + 1, 4W + 1, 5W + 3]
    return filter(n -> fits(T, n), unique(orders))
end
const LEVEL3_ORDERS = SWEEP ? (1, 3, 8, 17, 33, 70, 130) : (3, 17)
# Those of the triangular products, by default also 33, an order at which the
# complex left trmm! of ComplexF64 with op(A) transposed takes its groups of
# 64-byte vectors (from order 32, `trmm_wide_tile`).
const TRIANGULAR_PRODUCT_ORDERS = SWEEP ? LEVEL3_ORDERS : (LEVEL3_ORDERS..., 33)

if FAMILY in ("all", "symv")
@testset "guard pages: symv! and hemv! read only the stored triangle" begin
    for T in ALL_TYPES, n in level2_orders(T), uplo in ('U', 'L'),
        f in (T <: Complex ? (IB.symv!, IB.hemv!) : (IB.symv!,))
        A0 = triangle_values(T, n)
        x = T[(i % 5 - 2) / 4 for i in 1:n]
        y0 = T[(i % 3 - 1) / 2 for i in 1:n]
        for β in (0.0, -1.5), alg in (nothing, IB.Fast()), bytes in (nothing, 1 << 16)
            ws = bytes === nothing ? nothing : workspace(bytes)
            expected = with_ws((args...) -> call(f, alg, args...), ws, uplo, 0.5,
                               nan_outside(A0, uplo), x, β, copy(y0))
            with_guarded_triangle(A0, uplo; writable=false) do A
                y = with_ws((args...) -> call(f, alg, args...), ws, uplo, 0.5, A, x, β,
                            copy(y0))
                @test isequal(y, expected)
            end
        end
    end
end

end

if FAMILY in ("all", "rank_updates")
@testset "guard pages: rank-one and rank-two updates write only the triangle" begin
    for T in TYPES, n in level2_orders(T), uplo in ('U', 'L'),
        herm in (T <: Complex ? (false, true) : (false,))
        A0 = triangle_values(T, n)
        x = T[(i % 5 - 2) / 4 for i in 1:n]
        y = T[(i % 3 - 1) / 4 for i in 1:n]
        xs = view(repeat(x; inner=2), 1:2:(2n - 1))
        one_ = herm ? IB.her! : IB.syr!
        two = herm ? IB.her2! : IB.syr2!
        for alg in algorithms(), bytes in (nothing, 1 << 16), v in (x, xs)
            ws = bytes === nothing ? nothing : workspace(bytes)
            for (f, args) in ((one_, (uplo, 0.5, v)), (two, (uplo, 0.5, v, y)))
                expected = with_ws((a...) -> call(f, alg, a...), ws, args...,
                                   nan_outside(A0, uplo))
                with_guarded_triangle(A0, uplo) do A
                    with_ws((a...) -> call(f, alg, a...), ws, args..., A)
                    @test stored_equal(A, expected, uplo)
                end
            end
        end
    end
end

end

if FAMILY in ("all", "triangular_vectors")
@testset "guard pages: trmv! and trsv! read only the stored triangle" begin
    for T in TYPES, n in level2_orders(T), uplo in ('U', 'L'), trans in ('N', 'T', 'C'),
        diag in ('N', 'U'), f in (IB.trmv!, IB.trsv!)
        unit = diag == 'U'
        A0 = triangle_values(T, n)
        x0 = T[(i % 5 - 2) / 4 for i in 1:n]
        for alg in algorithms(), bytes in (nothing, 1 << 16), stride in (1, 2)
            ws = bytes === nothing ? nothing : workspace(bytes)
            vector() = (v = view(zeros(T, stride * n), 1:stride:(stride * n));
                        copyto!(v, x0); v)
            expected = collect(with_ws((a...) -> call(f, alg, a...), ws, uplo, trans, diag,
                                       nan_outside(A0, uplo, unit), vector()))
            with_guarded_triangle(A0, uplo; unit, writable=false) do A
                x = with_ws((a...) -> call(f, alg, a...), ws, uplo, trans, diag, A, vector())
                @test isequal(collect(x), expected)
            end
        end
    end
end

end

if FAMILY in ("all", "structured_products")
@testset "guard pages: trmm!, trsm!, symm! and hemm! read only the stored triangle" begin
    for T in TYPES, order in TRIANGULAR_PRODUCT_ORDERS, side in ('L', 'R'),
        uplo in ('U', 'L')
        fits(T, order) || continue
        A0 = triangle_values(T, order)
        for other in (1, 5, 17), alg in algorithms(), bytes in (nothing, 1 << 25)
            ws = bytes === nothing ? nothing : workspace(bytes)
            B0 = T[(i % 7 - 3) / 4 for i in 1:(side == 'L' ? order : other),
                                        j in 1:(side == 'L' ? other : order)]
            for f in (IB.trmm!, IB.trsm!), trans in ('N', 'T', 'C'), diag in ('N', 'U')
                unit = diag == 'U'
                expected = with_ws((a...) -> call(f, alg, a...), ws, side, uplo, trans, diag,
                                   0.5, nan_outside(A0, uplo, unit), copy(B0))
                with_guarded_triangle(A0, uplo; unit, writable=false) do A
                    B = with_ws((a...) -> call(f, alg, a...), ws, side, uplo, trans, diag,
                                0.5, A, copy(B0))
                    @test isequal(B, expected)
                end
            end
            for f in (T <: Complex ? (IB.symm!, IB.hemm!) : (IB.symm!,)), β in (0.0, -1.5)
                expected = with_ws((a...) -> call(f, alg, a...), ws, side, uplo, 0.5,
                                   nan_outside(A0, uplo), B0, β, copy(B0))
                with_guarded_triangle(A0, uplo; writable=false) do A
                    C = with_ws((a...) -> call(f, alg, a...), ws, side, uplo, 0.5, A, B0, β,
                                copy(B0))
                    @test isequal(C, expected)
                end
            end
        end
    end
end

end

if FAMILY in ("all", "rank_products")
@testset "guard pages: rank-k products and gemmt! write only the triangle" begin
    for T in TYPES, n in LEVEL3_ORDERS, uplo in ('U', 'L')
        fits(T, n) || continue
        C0 = triangle_values(T, n)
        # The packed tile of the profile `:avx512`, of several vectors by six
        # columns, needs a workspace: its tiles on the diagonal and on the
        # last columns store a range of rows per column, empty for some.
        for k in (1, 7, 33), β in (0.0, -1.5), alg in (algorithms()..., padded_tile(T)),
            bytes in (nothing, 1 << 25)
            alg isa IB.Packed && bytes === nothing && continue
            ws = bytes === nothing ? nothing : workspace(bytes)
            calls = Any[]
            for trans in ('N', T <: Complex ? 'C' : 'T')
                dims = trans == 'N' ? (n, k) : (k, n)
                A = T[(i % 7 - 3) / 8 for i in 1:dims[1], j in 1:dims[2]]
                B = T[(j % 5 - 2) / 8 for i in 1:dims[1], j in 1:dims[2]]
                if trans == 'C'
                    push!(calls, (IB.herk!, (uplo, trans, 0.5, A, β)),
                          (IB.her2k!, (uplo, trans, 0.5, A, B, β)))
                else
                    push!(calls, (IB.syrk!, (uplo, trans, 0.5, A, β)),
                          (IB.syr2k!, (uplo, trans, 0.5, A, B, β)))
                end
            end
            for (ta, tb) in (('N', 'N'), ('T', 'N'), ('N', 'C'))
                A = T[(i % 7 - 3) / 8 for i in 1:(ta == 'N' ? n : k), j in 1:(ta == 'N' ? k : n)]
                B = T[(i % 5 - 2) / 8 for i in 1:(tb == 'N' ? k : n), j in 1:(tb == 'N' ? n : k)]
                push!(calls, (IB.gemmt!, (uplo, ta, tb, 0.5, A, B, β)))
            end
            for (f, args) in calls
                expected = with_ws((a...) -> call(f, alg, a...), ws, args...,
                                   nan_outside(C0, uplo))
                with_guarded_triangle(C0, uplo) do C
                    with_ws((a...) -> call(f, alg, a...), ws, args..., C)
                    @test stored_equal(C, expected, uplo)
                end
            end
        end
    end
end

end

if FAMILY in ("all", "factors")
@testset "guard pages: factorizations and inverses use only the triangle" begin
    for T in TYPES, n in LEVEL3_ORDERS, uplo in ('U', 'L')
        fits(T, n) || continue
        S0 = triangle_values(T, n; spd=true)
        for alg in algorithms(), bytes in (nothing, 1 << 25)
            ws = bytes === nothing ? nothing : workspace(bytes)
            check(f, args...; unit=false) = begin
                expected = with_ws((a...) -> call(f, alg, a...), ws, args...,
                                   nan_outside(S0, uplo, unit))
                with_guarded_triangle(S0, uplo; unit) do A
                    with_ws((a...) -> call(f, alg, a...), ws, args..., A)
                    @test stored_equal(A, expected[1], uplo, unit)
                end
            end
            check(IB.potrf!, uplo)
            check(IB.potri!, uplo)
            check(IB.trtri!, uplo, 'N')
            check(IB.trtri!, uplo, 'U'; unit=true)
            B0 = T[(i % 7 - 3) / 4 for i in 1:n, j in 1:5]
            expected = with_ws((a...) -> call(IB.potrs!, alg, a...), ws, uplo,
                               nan_outside(S0, uplo), copy(B0))
            with_guarded_triangle(S0, uplo; writable=false) do A
                B = with_ws((a...) -> call(IB.potrs!, alg, a...), ws, uplo, A, copy(B0))
                @test isequal(B, expected)
            end
        end
    end
end

end

if FAMILY in ("all", "generalized")
@testset "guard pages: sygst! and hegst! use only the triangles" begin
    for T in TYPES, n in LEVEL3_ORDERS, uplo in ('U', 'L')
        fits(T, n) || continue
        S0 = triangle_values(T, n; spd=true)
        ws = workspace(1 << 25)
        F0 = nan_outside(triangle_values(T, n; spd=true), uplo)
        f = T <: Complex ? IB.hegst! : IB.sygst!
        # Bound this subprocess to default algorithms; the congruences
        # have a family and a subprocess of their own.
        for itype in (1, 2, 3), alg in (nothing,)
            expected = call(f, alg, itype, uplo, nan_outside(S0, uplo), F0, ws)
            with_guarded_triangle(S0, uplo) do A
                with_guarded_triangle(F0, uplo; writable=false) do B
                    call(f, alg, itype, uplo, A, B, ws)
                    @test stored_equal(A, expected, uplo)
                end
            end
        end
    end
end
end

# The family is not part of "all": the complex congruences compile outside
# the package image, so they run in a subprocess of their own.
if FAMILY == "congruence"
@testset "guard pages: sycong! and hecong! use only the triangles" begin
    # Orders of `A` and of `C`: below and above the order 64 to which the
    # small route of `trans = 'N'` extends.
    orders = SWEEP ? ((1, 3), (3, 1), (8, 17), (33, 8), (70, 33), (33, 70), (130, 70)) :
                     ((3, 5), (17, 9), (70, 33))
    ws = workspace(1 << 25)
    for T in TYPES, (m, n) in orders, uplo_c in ('U', 'L'), uplo_a in ('U', 'L'),
        herm in (T <: Complex ? (false, true) : (false,))
        fits(T, m) && fits(T, n) || continue
        f = herm ? IB.hecong! : IB.sycong!
        A0, C0 = triangle_values(T, m), triangle_values(T, n)
        for trans in ('N', herm ? 'C' : 'T'), β in (0.0, -1.5), alg in algorithms()
            dims = trans == 'N' ? (n, m) : (m, n)
            U = T[(i % 7 - 3) / 8 + (2j % 5 - 2) / 16 for i in 1:dims[1], j in 1:dims[2]]
            expected = call(f, alg, uplo_c, trans, uplo_a, 0.5, nan_outside(A0, uplo_a), U, β,
                            nan_outside(C0, uplo_c), ws)
            with_guarded_triangle(A0, uplo_a; writable=false) do A
                with_guarded_triangle(C0, uplo_c) do C
                    call(f, alg, uplo_c, trans, uplo_a, 0.5, A, U, β, C, ws)
                    @test stored_equal(C, expected, uplo_c)
                end
            end
        end
    end
end
end
