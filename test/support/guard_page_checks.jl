using Test, InnerBLAS
include("guard_pages.jl")
using .GuardPages
const IB = InnerBLAS

function check_vector(x::AbstractVector{T}) where {T}
    for i in eachindex(x)
        x[i] = T((i % 7 - 3) / 8)
    end
    expected = collect(x)
    for f in (IB.dotc, IB.dotu)
        @test isequal(f(x, x), f(expected, expected))
    end
    for f in (IB.asum, IB.iamax, IB.nrm2)
        @test isequal(f(x), f(expected))
    end
    out = similar(expected)
    IB.copy!(out, x)
    @test isequal(out, expected)
    IB.scal!(T(2), x)
    IB.scal!(T(2), expected)
    @test isequal(collect(x), expected)
    IB.axpy!(T(0.5), out, x)
    IB.axpy!(T(0.5), out, expected)
    @test isequal(collect(x), expected)
    IB.axpby!(T(0.5), out, T(0.25), x)
    IB.axpby!(T(0.5), out, T(0.25), expected)
    @test isequal(collect(x), expected)
    outref = copy(out)
    IB.rot!(x, out, real(T)(0.5), T(0.5))
    IB.rot!(expected, outref, real(T)(0.5), T(0.5))
    @test isequal(collect(x), expected) && isequal(out, outref)
    IB.swap!(x, out)
    IB.swap!(expected, outref)
    @test isequal(collect(x), expected) && isequal(out, outref)
    IB.copy!(x, out)
    @test isequal(collect(x), out)
    IB.fill!(x, T(0.25))
    @test all(==(T(0.25)), x)
end

@testset "guard pages: matrix operand boundaries" begin
    for T in (Float32, Float64, ComplexF32, ComplexF64),
        n in (0, 1, 3, 7, 8, 9, 15, 16, 17, 31, 32, 33), edge in (:start, :end)
        m = n + 1
        with_guarded_vector(T, m * n; edge) do storage
            # A reshape of the stepped view can select GenericLayout. Wrap
            # the mapped address directly to exercise the pointer fast path.
            A = unsafe_wrap(Matrix{T}, pointer(storage), (m, n); own=false)
            @test IB.layout(A) isa IB.UnitStride
            for i in eachindex(A)
                A[i] = T((i % 5 - 2) / 8)
            end
            reference = copy(A)
            for trans in ('N', 'T', 'C')
                rows, cols = trans == 'N' ? (m, n) : (n, m)
                x = fill(T(0.5), cols)
                y, expected = zeros(T, rows), zeros(T, rows)
                IB.gemv!(trans, 0.5, A, x, 0.0, y)
                IB.gemv!(trans, 0.5, reference, x, 0.0, expected)
                @test isequal(y, expected)
                for step in (2, -2)
                    xo, yo = fill(T(0.5), 2cols + 2), zeros(T, 2rows + 2)
                    xi = cols == 0 ? (1:2:0) : step == 2 ? (2:2:2cols) : (2cols:-2:2)
                    yi = rows == 0 ? (1:2:0) : step == 2 ? (2:2:2rows) : (2rows:-2:2)
                    xv, yv = view(xo, xi), view(yo, yi)
                    IB.gemv!(trans, 0.5, A, xv, 0.0, yv)
                    @test isequal(yv, expected)
                end
            end
            for f in (IB.ger!, IB.geru!, IB.gerc!)
                x, y = fill(T(0.5), m), fill(T(0.25), n)
                f(0.5, x, y, A)
                f(0.5, x, y, reference)
                @test isequal(A, reference)
            end
        end
    end
end

function check_workspace(call, initial, bytes)
    expected = call(copy(initial), zeros(UInt8, bytes))
    for edge in (:start, :end)
        with_guarded_vector(UInt8, bytes; edge) do ws
            @test isequal(call(copy(initial), ws), expected)
        end
    end
end

@testset "guard pages: workspace boundaries" begin
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        m, n, k = 7, 5, 9
        packed = IB.Packed{4,1,3,1}(8, 4, 6)
        A, B, C = fill(T(0.5), m, k), fill(T(0.25), k, n), zeros(T, m, n)
        check_workspace((out, ws) -> IB.gemm!('N', 'N', 0.5, A, B, -0.25,
                                               out, ws, packed),
                        C, IB.gemm_workspace_size(T, m, n, k, packed))
        for f in (IB.syrk!, IB.herk!)
            check_workspace((out, ws) -> f('L', 'N', 0.5, A, -0.25, out, ws, packed),
                            zeros(T, m, m), IB.syrk_workspace_size(T, m, k, packed))
        end
        for side in ('L', 'R')
            order = side == 'L' ? m : n
            triangle = fill(T(0.125), order, order)
            for i in 1:order
                triangle[i, i] = T(2)
            end
            check_workspace((out, ws) -> IB.trsm!(side, 'L', 'N', 'N', 0.5,
                                                  triangle, out, ws, packed),
                            fill(T(0.5), m, n),
                            IB.trsm_workspace_size(T, side, m, n, packed))
        end
        stream = IB.Streaming{4,2}(0)
        x = fill(T(0.5), k)
        check_workspace((out, ws) -> IB.gemv!('N', 0.5, A, x, -0.25, out, ws, stream),
                        zeros(T, m), IB.gemv_workspace_size(T, m, k, stream))
    end
end

@testset "guard pages: vector boundaries" begin
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        algorithms = [IB.default_algorithm(f, zeros(T, 1))
                      for f in (IB.asum, IB.iamax, IB.nrm2)]
        push!(algorithms, IB.default_algorithm(IB.dotc, zeros(T, 1), zeros(T, 1)))
        limit = 3maximum(prod(typeof(a).parameters[1:2]) for a in algorithms)
        for step in (1, -1, 2, -2, 3, -3), edge in (:start, :end), n in 0:limit
            with_guarded_vector(check_vector, T, n; step, edge)
        end
        # Lengths around the realignment threshold, including misaligned ends.
        large = IB.REALIGN_BYTES ÷ sizeof(T)
        for n in (large - 1, large, large + 1, large + 7), edge in (:start, :end)
            with_guarded_vector(check_vector, T, n; edge)
        end
    end
end

@testset "guard pages: rank-update triangles" begin
    for T in (Float32, Float64, ComplexF32, ComplexF64),
        n in (0, 1, 3, 4, 5, 7, 8, 9, 15, 16, 17, 31, 32, 33), edge in (:start, :end),
        trans in ('N', T <: Complex ? 'C' : 'T')
        k = 9
        dims = trans == 'N' ? (n, k) : (k, n)
        with_guarded_vector(T, n * k; edge) do storage
            A = unsafe_wrap(Matrix{T}, pointer(storage), dims; own=false)
            for i in eachindex(A)
                A[i] = T((i % 7 - 3) / 8)
            end
            with_guarded_vector(T, n * n; edge) do output
                C = unsafe_wrap(Matrix{T}, pointer(output), (n, n); own=false)
                for uplo in ('L', 'U'), alg in
                    (IB.Unpacked{4,2,5,2}(), IB.Packed{4,2,5,2}(11, 5, 13),
                     IB.Packed{4,4,6,2}(19, 5, 13))
                    fill!(C, T(NaN))
                    expected = fill(T(NaN), n, n)
                    # The reference follows the explicit kc=5 blocks for Packed.
                    step = alg isa IB.Packed ? 5 : k
                    for start in 1:step:k
                        stop = min(start + step - 1, k)
                        block = trans == 'N' ? view(A, :, start:stop) : view(A, start:stop, :)
                        IB.herk!(uplo, trans, 0.5, block, start == 1 ? 0.0 : 1.0,
                                 expected, IB.Reference())
                    end
                    bytes = IB.syrk_workspace_size(T, n, k, alg)
                    with_guarded_vector(UInt8, bytes; edge) do ws
                        IB.herk!(uplo, trans, 0.5, A, 0.0, C, ws, alg)
                        @test isequal(C, expected)
                    end
                end
            end
        end
    end
end

# Call `f` with a copy of `values` whose storage ends at an inaccessible page
# (`edge = :end`) or starts after one (`:start`). With `padded = Val(true)`,
# the matrix is a view of the rows of a matrix with one more row, placed so
# that its last element (`:end`) or its first (`:start`) lies at the edge, and
# its columns are one element further apart than its rows. `padded` is a type,
# so that a call compiles `f` for one matrix type only.
function with_guarded_matrix(f, values::Matrix{T}; edge::Symbol,
                             padded::Val{P}=Val(false)) where {T,P}
    m, n = size(values)
    rows = P ? m + 1 : m
    return with_guarded_vector(T, rows * n; edge) do storage
        M = unsafe_wrap(Matrix{T}, pointer(storage), (rows, n); own=false)
        A = P ? view(M, (edge === :end ? 2 : 1):(edge === :end ? rows : m), :) : M
        copyto!(A, values)
        return f(A)
    end
end

# Exact values that differ between neighboring elements.
guard_values(::Type{T}, dims...) where {T} =
    T[(i % 7 - 3) / 8 + (T <: Complex ? im * (i % 5 - 2) / 16 : 0)
      for i in reshape(1:prod(dims), dims)]

# The rows of the default register tile, its columns and the vector width.
function tile_shape(alg::IB.BySize)
    W, R, NR = typeof(alg.unpacked).parameters[1:3]
    return W * R, NR, W
end
# The packed algorithm of `alg` with blocks smaller than the sizes below, so
# that they take several blocks with partial micro-panels.
function small_blocks(alg::IB.BySize)
    rows, NR = tile_shape(alg)
    return typeof(alg.packed)(rows + 2, 5, NR + 1)
end
# `alg` with these blocks and every threshold zero, so that each product with
# a workspace takes the packed algorithm. It has the type of the default, the
# type of the calls of the package image.
function packing(alg::IB.BySize)
    t = IB.PackThreshold(0, 0, 0, 0)
    return IB.with_fields(alg; packed=small_blocks(alg), a_columns=t, a_rows=t, both=t,
                          rank_k=t, rank_k_transposed=t, rank_k_small=t,
                          strides=IB.GEMM_NO_STRIDES)
end

# A, B and C at the guard pages for every pair of flags, with sizes that leave
# partial register tiles, vectors and blocks of the inner dimension: the
# default with and without a workspace, the default forced to pack, and its
# packed algorithm called directly.
@testset "guard pages: gemm! operands" begin
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        default = IB.default_algorithm(IB.gemm!, zeros(T, 0, 0), zeros(T, 0, 0),
                                       zeros(T, 0, 0))
        forced = packing(default)
        rows, NR, W = tile_shape(default)
        # 'C' is 'T' for a real type.
        flags = T <: Real ? ('N', 'T') : ('N', 'T', 'C')
        for (m, n, k) in ((rows + 3, NR + 1, W + 3), (rows - 1, 2NR + 1, 3),
                          (2rows + 1, NR - 1, 2W + 1), (1, 1, 1)),
            ta in flags, tb in flags, edge in (:start, :end)
            A0 = guard_values(T, (ta == 'N' ? (m, k) : (k, m))...)
            B0 = guard_values(T, (tb == 'N' ? (k, n) : (n, k))...)
            C0 = guard_values(T, m, n)
            # Scalars of the real type, the calls of the package image.
            α = real(T)(0.5)
            for β in real(T).((0, -0.25)), alg in (default, forced, forced.packed)
                ws = zeros(UInt8, IB.gemm_workspace_size(T, m, n, k, alg))
                expected = IB.gemm!(ta, tb, α, A0, B0, β, copy(C0), ws, alg)
                with_guarded_matrix(A0; edge) do A
                    with_guarded_matrix(B0; edge) do B
                        with_guarded_matrix(C0; edge) do C
                            IB.gemm!(ta, tb, α, A, B, β, C, ws, alg)
                            @test isequal(C, expected)
                        end
                    end
                end
                alg === default || continue
                with_guarded_matrix(A0; edge) do A
                    with_guarded_matrix(B0; edge) do B
                        with_guarded_matrix(C0; edge) do C
                            IB.gemm!(ta, tb, α, A, B, β, C, alg)
                            @test isequal(C, expected)
                        end
                    end
                end
            end
        end
    end
end

# The packed tiles of the profile `:avx512`, of four vectors by six columns
# for a real type and of two for a complex one, with C at the guard pages.
# The tile of the last columns of C covers six columns for every `n`; its
# store executes nothing at the addresses of the missing columns on x86-64
# (`IB.skips_dead_columns`) and masked operations without a lane elsewhere,
# which read and write nothing in either case.
@testset "guard pages: gemm! outputs of padded tiles of several vectors" begin
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        W = 64 ÷ sizeof(real(T))
        rows, NR = (T <: Real ? 4W : 2W), 6
        alg = T <: Real ? IB.Packed{W,4,6,2}(rows + 2, 5, NR + 1) :
              IB.Packed{W,2,6,1}(rows + 2, 5, NR + 1)
        for (m, n, k) in ((rows + 3, NR + 1, W + 3), (rows - 1, 2NR + 1, 3),
                          (2rows + 1, NR - 1, 7), (1, 1, 1)),
            (ta, tb) in (('N', 'N'), ('T', 'N')), edge in (:start, :end)

            A0 = guard_values(T, (ta == 'N' ? (m, k) : (k, m))...)
            B0 = guard_values(T, k, n)
            C0 = guard_values(T, m, n)
            α = real(T)(0.5)
            for β in real(T).((0, -0.25))
                ws = zeros(UInt8, IB.gemm_workspace_size(T, m, n, k, alg))
                expected = IB.gemm!(ta, tb, α, A0, B0, β, copy(C0), ws, alg)
                @test isequal(expected, IB.gemm!(ta, tb, α, A0, B0, β, copy(C0), IB.Reference()))
                with_guarded_matrix(C0; edge) do C
                    IB.gemm!(ta, tb, α, A0, B0, β, C, ws, alg)
                    @test isequal(C, expected)
                end
            end
        end
    end
end

# A `BySize` that packs every product with a workspace and gives its packed
# driver other blocks (`PackedBlocks`): the workspace of the query, which
# sizes the blocks of `packed`, holds the blocks of the rule at both edges.
@testset "guard pages: workspace boundaries with block rules" begin
    z = IB.PackThreshold(0, 0, 0, 0)
    rules = (IB.PackedBlocks(1, 5, 2, 1:typemax(Int)), IB.PackedBlocks(0, 10, 1, 4:30))
    for T in (Float32, Float64, ComplexF32, ComplexF64), r in rules
        alg = IB.BySize(IB.Unpacked{4,2,5,2}(), IB.Packed{4,2,5,2}(24, 9, 20); a_columns=z,
                        a_rows=z, both=z, triangle_blocks=r, symmetric_blocks=r)
        n, k = 23, 19
        A, B = guard_values(T, n, k), guard_values(T, n, k)
        bytes = IB.syrk_workspace_size(T, n, k, alg)
        for f in (IB.syrk!, IB.herk!)
            check_workspace((out, ws) -> f('U', 'N', 0.5, A, -0.25, out, ws, alg),
                            zeros(T, n, n), bytes)
        end
        for f in (IB.syr2k!, IB.her2k!)
            check_workspace((out, ws) -> f('L', 'N', 0.5, A, B, -0.25, out, ws, alg),
                            zeros(T, n, n), IB.gemmt_workspace_size(T, n, k, alg))
        end
        check_workspace((out, ws) -> IB.gemmt!('U', 'N', 'T', 0.5, A, B, -0.25, out, ws, alg),
                        zeros(T, n, n), IB.gemmt_workspace_size(T, n, k, alg))
        for side in ('L', 'R'), f in (IB.symm!, IB.hemm!)
            m = 29
            S = guard_values(T, (side == 'L' ? (m, m) : (n, n))...)
            X = guard_values(T, m, n)
            # The least workspace takes the packed driver at every order.
            for size in (IB.symm_minimum_workspace(:symm!, T, side, m, n, alg),
                         IB.symm_workspace_size(T, side, m, n, alg))
                check_workspace((out, ws) -> f(side, 'L', 0.5, S, X, -0.25, out, ws, alg),
                                zeros(T, m, n), size)
            end
        end
    end
    # A left `trmm!` with the tiles of the default: its query sizes the
    # blocks of the rule `left_blocks`, fewer bytes than those of `packed`.
    for T in (Float32, Float64)
        d = IB.default_gemm(T)
        rows, NR = tile_shape(d)
        base = IB.with_fields(d; packed=typeof(d.packed)(2rows, 24, 8NR))
        alg = IB.with_fields(base; left_blocks=IB.PackedBlocks(1, NR, 2, 1:typemax(Int)))
        m, n = 70, 4NR + 1
        bytes = IB.trmm_workspace_size(T, 'L', m, n, alg)
        @test 0 < bytes < IB.trmm_workspace_size(T, 'L', m, n, base)
        for uplo in ('U', 'L')
            A = guard_values(T, m, m)
            check_workspace((out, ws) -> IB.trmm!('L', uplo, 'N', 'N', 0.5, A, out, ws, alg),
                            guard_values(T, m, n), bytes)
        end
    end
end

# A triangular matrix with the diagonal 2 and NaN in the other triangle, which
# is not read.
function guard_triangle(::Type{T}, uplo, n) where {T}
    A = guard_values(T, n, n) ./ max(n, 1)
    for j in 1:n, i in 1:n
        i == j && (A[i, i] = T(2))
        i != j && (uplo == 'U') == (i > j) && (A[i, j] = T(NaN))
    end
    return A
end

# `trtri!` and `potri!` with a panel that holds a rule `left_blocks`: their
# queries with dimensions size the blocks of the rule in the left products,
# and the bounds without dimensions hold them. The blocked reduction of
# `sygst!` for itype 2 and 3 sizes the products of every block by the largest
# ones, with the blocks that the default algorithm of `gemm!` gives a left
# product.
@testset "guard pages: workspace boundaries of compositions with block rules" begin
    for T in (Float32, Float64)
        d = IB.default_gemm(T)
        rows, NR = tile_shape(d)
        base = IB.with_fields(d; packed=typeof(d.packed)(2rows, 24, 8NR))
        panel = IB.with_fields(base; left_blocks=IB.PackedBlocks(1, NR, 2, 1:typemax(Int)))
        n, nb = 150, 4NR + 1
        ruled, plain = IB.Blocked(nb, base, base, panel), IB.Blocked(nb, base, base, base)
        for (f, query) in ((IB.trtri!, IB.trtri_workspace_size),
                           (IB.potri!, IB.potri_workspace_size))
            bytes, whole = query(T, n, ruled), query(T, n, plain)
            @test bytes <= whole
            f === IB.trtri! && @test 0 < bytes < whole
            @test bytes <= query(T, ruled) == query(T, plain)
            for uplo in ('U', 'L')
                call(out, ws, alg) = f === IB.trtri! ? first(f(uplo, 'N', out, ws, alg)) :
                                     first(f(uplo, out, ws, alg))
                A = guard_triangle(T, uplo, n)
                check_workspace((out, ws) -> call(out, ws, ruled), A, bytes)
                @test isequal(call(copy(A), zeros(UInt8, bytes), ruled),
                              call(copy(A), zeros(UInt8, whole), plain))
            end
        end
        for itype in 2:3, uplo in ('U', 'L')
            alg = IB.Blocked(24, d, d)
            F = guard_triangle(T, uplo, n)
            check_workspace((out, ws) -> IB.sygst!(itype, uplo, out, F, ws, alg),
                            guard_values(T, n, n), IB.hegst_workspace_size(T, itype, n, alg))
        end
    end
end

# A and B at the guard pages on both sides for every triangle, flag and
# diagonal: the default Sided with and without a workspace, and the packed
# algorithms of both sides, with blocks smaller than the order of A.
@testset "guard pages: trsm! operands" begin
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        default = IB.default_algorithm(IB.trsm!, zeros(T, 0, 0), zeros(T, 0, 0))
        rows, NR = tile_shape(default.left)
        # The packed algorithms of both sides as a Sided, the form of the
        # package image.
        packed = IB.Sided(small_blocks(default.left), small_blocks(default.right))
        α = real(T)(0.5)
        for side in ('L', 'R'), (m, n) in ((rows + 3, NR + 1), (3, 2NR + 1)),
            uplo in ('L', 'U'), trans in ('N', 'T', 'C'), diag in ('N', 'U'),
            edge in (:start, :end)
            A0 = guard_triangle(T, uplo, side == 'L' ? m : n)
            B0 = guard_values(T, m, n)
            for alg in (default, packed)
                ws = zeros(UInt8, IB.trsm_workspace_size(T, side, m, n, alg))
                expected = IB.trsm!(side, uplo, trans, diag, α, A0, copy(B0), ws, alg)
                # The stored triangle is finite, so a finite result shows that
                # the NaN of the other triangle was not read.
                @test all(isfinite, expected)
                with_guarded_matrix(A0; edge) do A
                    with_guarded_matrix(B0; edge) do B
                        IB.trsm!(side, uplo, trans, diag, α, A, B, ws, alg)
                        @test isequal(B, expected)
                    end
                end
                alg === packed && continue
                with_guarded_matrix(A0; edge) do A
                    with_guarded_matrix(B0; edge) do B
                        IB.trsm!(side, uplo, trans, diag, α, A, B, alg)
                        @test isequal(B, expected)
                    end
                end
            end
        end
    end
end

# A, also as a view with longer columns, and x at the guard pages for every
# triangle, flag and diagonal, sizes around the vector width and the unroll
# width of the default, and strides of x of 1, -1 and 2.
@testset "guard pages: trsv! and trmv! operands" begin
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        alg = IB.default_algorithm(IB.trsv!, zeros(T, 0, 0), zeros(T, 0))
        W, U = typeof(alg).parameters
        for f in (IB.trsv!, IB.trmv!), n in (0, 1, 3, W - 1, W + 1, W * U + 1, 2W * U + 3),
            uplo in ('L', 'U'), trans in ('N', 'T', 'C'), diag in ('N', 'U'),
            edge in (:start, :end), padded in (Val(false), Val(true)), step in (1, -1, 2)
            A0 = guard_triangle(T, uplo, n)
            x0 = guard_values(T, n)
            expected = f(uplo, trans, diag, A0, copy(x0), alg)
            @test all(isfinite, expected)
            with_guarded_matrix(A0; edge, padded) do A
                with_guarded_vector(T, n; step, edge) do x
                    copyto!(x, x0)
                    f(uplo, trans, diag, A, x, alg)
                    @test isequal(collect(x), expected)
                end
            end
        end
    end
end
