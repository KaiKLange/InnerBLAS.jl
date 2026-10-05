# The tiled driver of `syrk!` and `herk!`: the register tiles of `gemm!` with
# `B = A`, applied to the triangle of `C` off its diagonal blocks.
#
# Evaluation: each element of the triangle receives the operations of the
# unpacked driver of `gemm!`, from zero over each block of `kc` steps of the
# inner dimension, with `β` for the first block and a real 1 for the later
# ones; with `kc >= k`, one block. These are the operations of the reference
# kernel on the blocks, so the results are those of `gemm!` with the same
# algorithm on the triangle.
#
# Traversal, for each block of steps: the columns of `C` in groups of `NR`,
# then single columns, as in `gemm!`. A group of columns `j, ..., j + nr - 1`
# has a diagonal block of `nr × nr` elements, computed one element at a time
# with the operations of the tile (`rank_k_diagonal!`), since a tile would
# write the other triangle. The rows below it, for the lower triangle, or
# above it, for the upper one, are whole rows of the group in the triangle,
# which the row traversal of `gemm!` covers with its tiles and edges. The
# diagonal blocks hold `n nr / 2` of the `n^2 / 2` elements.
#
# For `op(A) = A`, the tiles read the rows of `op(A)` as vectors from the
# columns of `A` and the second factor from the rows of `A`: the form of
# `gemm!`'s `A*transpose(B)`. For `op(A)` transposed, they read the rows of
# `op(A)`, rows of `A`, one element at a time: the form of
# `transpose(A)*B`, at about a quarter of the speed. A complex `herk!`
# conjugates the second factor or the first by the form of the products.
#
# The triangle selects only the rows of each group of columns, so the driver
# takes it as a Bool, `lower`, and one compiled driver serves both triangles.

rank_k_kernel!(alg::Unpacked, lay::Layout, herm::Val, uplo::UpLo, fa::OpFlag, α::Number,
               A::AbstractMatrix, β::Number, C::AbstractMatrix, n::Int, k::Int, ws) =
    rank_k_blocks!(alg, k, lay, herm, uplo isa Lower, fa, α, A, β, C, n, k)

# BySize: the packed driver with a workspace for the products that gemm!
# packs with the same flags, the unpacked driver on the same blocks of kc
# steps otherwise, with the same bits.
function rank_k_kernel!(alg::BySize, lay::Layout, herm::Val, uplo::UpLo, fa::OpFlag,
                        α::Number, A::AbstractMatrix, β::Number, C::AbstractMatrix, n::Int,
                        k::Int, ws)
    if ws !== nothing && packs(alg, fa, second_flag(herm, fa), n, n, k)
        rank_k_kernel!(alg.packed, lay, herm, uplo, fa, α, A, β, C, n, k, ws)
    else
        rank_k_blocks!(alg.unpacked, alg.packed.kc, lay, herm, uplo isa Lower, fa, α, A, β,
                       C, n, k)
    end
    return nothing
end

@noinline function rank_k_blocks!(::Unpacked{W,R,NR,KU}, kc::Int, lay::Layout, herm::Val,
                                  lower::Bool, fa::OpFlag, α::Number, A::AbstractMatrix{T},
                                  β::Number, C::AbstractMatrix, n::Int,
                                  k::Int) where {W,R,NR,KU,T}
    check_vectorized(:syrk!, A, C)
    check_vectorized_length(:syrk!, n)
    check_vectorized_length(:syrk!, k)
    fb = second_flag(herm, fa)
    if T <: BlasFloat && lay isa UnitStride
        GC.@preserve A C begin
            q = ColumnPanel{T}(first_address(A), stride(A, 2))
            c = ColumnPanel{T}(first_address(C), stride(C, 2))
            form = tile_product(T, fa, fb, Val(false))
            αt = tile_scalar(T, α)
            βfirst, βlater = tile_scalar(T, β), tile_scalar(T, one(real(T)))
            pc = 1
            while pc <= k
                kb = min(kc, k - pc + 1)
                βt = pc == 1 ? βfirst : βlater
                # The steps pc, ..., pc + kb - 1: the columns of the vector
                # operand and the rows of the broadcast operand from pc on.
                a = fa isa NoTrans ? panel_at(q, 1, pc) : panel_at(transposed(q), 1, pc)
                b = fa isa NoTrans ? panel_at(transposed(q), pc, 1) : panel_at(q, pc, 1)
                rank_k_tiles!(Val(W), Val(R), Val(NR), Val(KU), lower, form, kb, αt, a, b, βt,
                              c, n)
                if n >= max(W, NR)
                    rank_k_diagonal_tiles!(Val(W), Val(NR), Val(KU), lower, form, kb, αt, a, b,
                                           βt, c, n)
                else
                    rank_k_diagonal!(Val(NR), herm, lower, fa, fb, α, A,
                                     pc == 1 ? β : one(real(β)), C, n, pc, kb)
                end
                pc += kb
            end
        end
        herm === Val(true) && T <: Complex && real_diagonal!(C, n)
    elseif lower
        rank_k_blocks_reference!(kc, lay, herm, Lower(), fa, α, A, β, C, n, k)
    else
        rank_k_blocks_reference!(kc, lay, herm, Upper(), fa, α, A, β, C, n, k)
    end
    return nothing
end

# The tiles of the triangle off the diagonal blocks: groups of NR columns,
# then single columns.
@inline function rank_k_tiles!(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{KU}, lower::Bool, form,
                               k::Int, α, a, b, β, c, n::Int) where {W,R,NR,KU}
    j = 1
    while j + NR - 1 <= n
        rank_k_rows!(Val(W), Val(R), Val(NR), Val(KU), lower, form, k, α, a, b, β, c, n, j)
        j += NR
    end
    while j <= n
        rank_k_rows!(Val(W), Val(R), Val(1), Val(KU), lower, form, k, α, a, b, β, c, n, j)
        j += 1
    end
    return nothing
end

# The rows of the group of columns j, ..., j + nr - 1 outside its diagonal
# block: rows j + nr, ..., n below it for the lower triangle, rows 1, ...,
# j - 1 above it for the upper one.
@inline function rank_k_rows!(::Val{W}, ::Val{R}, ::Val{nr}, ::Val{KU}, lower::Bool, form,
                              k::Int, α, a, b, β, c, n::Int, j::Int) where {W,R,nr,KU}
    i, m = lower ? (j + nr, n) : (1, j - 1)
    i <= m || return nothing
    i = gemm_row_vectors!(Val(W), Val(R), Val(nr), Val(KU), form, k, α, a, b, β, c, m, i, j)
    i <= m && gemm_row_edge!(Val(W), Val(nr), Val(KU), form, k, α, a, b, β, c, m, i, j)
    return nothing
end

# The diagonal blocks of the groups of columns by tiles of one vector that
# store only the elements of the triangle (`gemm_tile_triangle!`), for
# `n >= max(W, NR)`. The single columns after the last group, whose rows off
# the diagonal the row loops cover, take a tile of NR columns that ends at
# column n and stores only their diagonal elements, so that no tile of one
# column is compiled.
@inline function rank_k_diagonal_tiles!(::Val{W}, ::Val{NR}, ::Val{KU}, lower::Bool, form,
                                        k::Int, α, a, b, β, c, n::Int) where {W,NR,KU}
    j = 1
    while j + NR - 1 <= n
        rank_k_diagonal_block!(Val(W), Val(NR), Val(KU), lower, form, k, α, a, b, β, c, n, j,
                               j, j + NR - 1, false)
        j += NR
    end
    j <= n && rank_k_diagonal_block!(Val(W), Val(NR), Val(KU), lower, form, k, α, a, b, β, c,
                                     n, n - NR + 1, j, n, true)
    return nothing
end

# The elements of the triangle in rows and columns jf, ..., jl, or with
# `diagonal` only their diagonal elements, by the tiles of columns g, ...,
# g + NR - 1, g <= jf: the rows in pieces of at most W,
# each by a tile that starts at the piece or, near the last row, at row
# n - W + 1, so that its W rows are rows of C.
@inline function rank_k_diagonal_block!(::Val{W}, ::Val{NR}, ::Val{KU}, lower::Bool, form,
                                        k::Int, α, a, b, β, c, n::Int, g::Int, jf::Int,
                                        jl::Int, diagonal::Bool) where {W,NR,KU}
    lo = jf
    while lo <= jl
        hi = min(lo + W - 1, jl)
        t = min(lo, n - W + 1)
        lanes = triangle_lanes(Val(NR), lower, diagonal, g, jf, jl, lo, hi, t)
        gemm_tile_triangle!(RegisterTile{W,1,NR,KU}(), form, k, α, panel_at(a, t, 1),
                            panel_at(b, 1, g), β, panel_at(c, t, g), lanes)
        lo = hi + 1
    end
    return nothing
end

# The lanes of each column g, ..., g + NR - 1 of a tile from row t that hold
# elements of the triangle in rows lo, ..., hi, with `diagonal` only its
# diagonal elements; none for a column outside jf, ..., jl. A function of its
# arguments, so that the closure captures no variable that a loop assigns,
# which Julia would allocate.
@inline function triangle_lanes(::Val{NR}, lower::Bool, diagonal::Bool, g::Int, jf::Int,
                                jl::Int, lo::Int, hi::Int, t::Int) where {NR}
    return ntuple(Val(NR)) do q
        col = g + q - 1
        first = col < jf || col > jl ? hi + 1 : lower || diagonal ? max(lo, col) : lo
        last = !lower || diagonal ? min(hi, col) : hi
        return (first - t + 1, last - t + 1)
    end
end

# The real diagonal of a complex herk!: the tiles compute the real part of a
# diagonal element with the operations of the reference kernel and also an
# imaginary part, which is replaced by zero.
function real_diagonal!(C::AbstractMatrix{T}, n::Int) where {T<:Complex}
    @inbounds for i in 1:n
        C[i, i] = complex(real(C[i, i]), zero(real(T)))
    end
    return nothing
end

# The diagonal blocks of the groups of columns, steps pc, ..., pc + kb - 1,
# one element at a time with the operations of the reference kernel, for
# `n < max(W, NR)`.
function rank_k_diagonal!(::Val{NR}, herm::Val, lower::Bool, fa::OpFlag, fb::OpFlag,
                          α::Number, A::AbstractMatrix, β::Number, C::AbstractMatrix, n::Int,
                          pc::Int, kb::Int) where {NR}
    S = accumulator_type(eltype(A), eltype(A), eltype(C))
    negzero = beta_zero_term(α, S, typeof(scale(β, zero(eltype(C)))))
    j = 1
    while j <= n
        nr = j + NR - 1 <= n ? NR : 1
        for jj in j:(j + nr - 1)
            rows = lower ? (jj:(j + nr - 1)) : (j:jj)
            for i in rows
                s = zero(S)
                @inbounds for p in pc:(pc + kb - 1)
                    a = fa isa NoTrans ? A[i, p] : A[p, i]
                    b = fa isa NoTrans ? A[jj, p] : A[p, jj]
                    s = fma_dot(s, op_conj(fa, a), op_conj(fb, b))
                end
                @inbounds C[i, jj] = rank_k_store(herm, i == jj, α, s, β, C, i, jj, negzero)
            end
        end
        j += nr
    end
    return nothing
end

# The loops of the reference kernel on blocks of kc steps: the first with β,
# the later ones with a real 1.
function rank_k_blocks_reference!(kc::Int, lay::Layout, herm::Val, uplo::UpLo, fa::OpFlag,
                                  α::Number, A::AbstractMatrix, β::Number,
                                  C::AbstractMatrix, n::Int, k::Int)
    pc = 1
    while pc <= k
        kb = min(kc, k - pc + 1)
        Ab = fa isa NoTrans ? view(A, :, pc:(pc + kb - 1)) : view(A, pc:(pc + kb - 1), :)
        rank_k_kernel!(Reference(), lay, herm, uplo, fa, α, Ab, pc == 1 ? β : one(real(β)),
                       C, n, kb)
        pc += kb
    end
    return nothing
end
