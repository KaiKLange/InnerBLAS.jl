# The workspace queries without dimensions: the largest size that the query
# with dimensions needs for any dimensions, for a caller that sizes one
# workspace per task. The packed algorithms copy blocks of at most `mc`
# rows, `kc` steps and `nc` columns, and each query grows with the
# dimensions up to these blocks, so the query at dimensions of at least the
# largest block is the bound. The queries of `gemv!`, `symv!` and `geqrf!`
# grow with the dimensions without such a bound and have no form without
# them.

# The packed algorithm whose blocks bound the workspace, or `nothing` for an
# algorithm that needs none.
bounding_packed(alg::Packed) = alg
bounding_packed(alg::BySize) = alg.packed
bounding_packed(::Algorithm) = nothing

block_bound(p::Packed) = max(p.mc, p.kc, p.nc)

"""
    gemm_workspace_size(T[, alg]) -> Int

An upper bound on the number of bytes that [`gemm_workspace_size`](@ref)`(T, m, n, k,
alg)` returns for any `m`, `n` and `k`, so that one workspace of this size
serves every call of `gemm!` with `alg` and element type `T`: that of the
packed blocks of `mc` rows, `kc` steps and `nc` columns of a
[`Packed`](@ref) algorithm or of the packed algorithm of a [`BySize`](@ref),
at least the largest copy of `op(A)` of a `BySize` for a BLAS type, and 0
for the others. The same forms without dimensions are defined for
`symm_workspace_size`, `syrk_workspace_size`, `gemmt_workspace_size`,
`trsm_workspace_size` (over both sides), `potrf_workspace_size`,
`getrf_workspace_size`, `trtri_workspace_size`, `potri_workspace_size`,
`potrs_workspace_size` and `getrs_workspace_size`, each a sufficient bound on
its query over the dimensions; the queries of `gemv!`, `symv!`, `geqrf!`,
`trsv!` and `trmm!` grow with the dimensions and have none. An algorithm that the kernel
rejects raises its `ArgumentError`, as in the query with dimensions. Widened
tiled `trsm!` also requires dimensions: its compute-type copies grow with the
matrix sizes, so its dimension-free query raises an `ArgumentError`. This
applies to a `Sided` algorithm with either side using such copies.
"""
gemm_workspace_size(::Type{T}) where {T} =
    plain_gemm_bytes(alg -> gemm_workspace_size(T, alg), T)
function gemm_workspace_size(::Type{T}, alg::Algorithm) where {T}
    check_gemm_algorithm(alg, NoElements{T}())
    p = bounding_packed(alg)
    p === nothing && return 0
    d = block_bound(p)
    bytes = gemm_workspace_size(T, d, d, d, p)
    # A BySize product also copies an op(A) of up to GEMM_COPY_A_BYTES.
    alg isa BySize && is_blas_type(T) && return max(bytes, GEMM_COPY_A_BYTES + 63)
    return bytes
end
gemm_workspace_size(::Type{T}, alg::Widened) where {T} =
    (check_gemm_algorithm(alg, NoElements{T}()); gemm_workspace_size(widened(alg, T), alg.inner))
gemm_workspace_size(::Type{T}, ::Tuned) where {T} = gemm_workspace_size(T, tuned_algorithm(T))

# The products of small orders also hold the dense matrix of the view.
symm_workspace_size(::Type{T}) where {T} =
    plain_products_bytes(alg -> symm_workspace_size(T, alg), T)
function symm_workspace_size(::Type{T}, alg::Algorithm) where {T}
    check_symm_algorithm(:symm!, alg, NoElements{T}())
    a = alg isa Tuned ? tuned_algorithm(T) : alg
    bytes = gemm_workspace_size(T, a)
    d = symm_dense_algorithm(a, T)
    (d === nothing || !is_blas_type(T)) && return bytes
    return symm_dense_bytes(T, symm_dense_max_order(T, d)) + bytes
end

function symm_workspace_size(::Type{T}, alg::Widened) where {T}
    check_symm_algorithm(:symm!, alg, NoElements{T}())
    C = widened(alg, T)
    return gemm_workspace_size(C, symm_packed(alg.inner, C))
end

syrk_workspace_size(::Type{T}) where {T} =
    plain_products_bytes(alg -> syrk_workspace_size(T, alg), T)
function syrk_workspace_size(::Type{T}, alg::Algorithm) where {T}
    check_rank_k_algorithm(:syrk!, alg, NoElements{T}())
    return gemm_workspace_size(T, alg)
end
syrk_workspace_size(::Type{T}, ::Tuned) where {T} = syrk_workspace_size(T, tuned_algorithm(T))

gemmt_workspace_size(::Type{T}) where {T} =
    plain_products_bytes(alg -> gemmt_workspace_size(T, alg), T)
function gemmt_workspace_size(::Type{T}, alg::Algorithm) where {T}
    check_rank_k_algorithm(:gemmt!, alg, NoElements{T}())
    return gemm_workspace_size(T, alg)
end
gemmt_workspace_size(::Type{T}, ::Tuned) where {T} = gemmt_workspace_size(T, tuned_algorithm(T))

trsm_workspace_size(::Type{T}) where {T} =
    plain_products_bytes(alg -> trsm_workspace_size(T, alg), T)
trsm_workspace_size(::Type{T}, alg::Algorithm) where {T} =
    max(trsm_side_bound(T, 'L', alg), trsm_side_bound(T, 'R', alg))

# The bound of the query of one side.
trsm_side_bound(::Type{T}, side::Char, alg::Sided) where {T} =
    trsm_side_bound(T, side, side_flag(side) ? trsm_side_algorithm(alg, Val(true)) :
                                        trsm_side_algorithm(alg, Val(false)))
trsm_side_bound(::Type{T}, side::Char, ::Tuned) where {T} =
    trsm_side_bound(T, side, tuned_trsm(T))
function trsm_side_bound(::Type{T}, side::Char, alg::Widened) where {T}
    alg.inner isa Sided && return trsm_side_bound(T, side,
        side_flag(side) ? trsm_side_algorithm(alg, Val(true)) :
                          trsm_side_algorithm(alg, Val(false)))
    check_trsm_algorithm(alg, NoElements{T}())
    alg.inner isa Union{Unpacked,Packed,BySize} && throw_trsm_unbounded_workspace()
    return trsm_side_bound(widened(alg, T), side, alg.inner)
end
@noinline throw_trsm_unbounded_workspace() =
    throw(ArgumentError("trsm_workspace_size: widened matrix copies require dimensions; " *
                        "use trsm_workspace_size(T, side, m, n, alg)"))
function trsm_side_bound(::Type{T}, side::Char, alg::Algorithm) where {T}
    check_trsm_algorithm(alg, NoElements{T}())
    p = bounding_packed(alg)
    p === nothing && return 0
    d = block_bound(p)
    return trsm_workspace_size(T, side, d, d, p)
end

function potrs_workspace_size(::Type{T}, alg::Algorithm=plain_algorithm()) where {T}
    alg = alg isa Tuned ? tuned_trsm(T) : alg
    alg = resolve_factorization(potrs!, alg, T)
    check_native(:potrs!, alg)
    check_solve_algorithm(alg, NoElements{T}())
    return trsm_side_bound(T, 'L', alg)
end
function getrs_workspace_size(::Type{T}, alg::Algorithm=plain_algorithm()) where {T}
    alg = alg isa Tuned ? tuned_trsm(T) : alg
    alg = resolve_factorization(getrs!, alg, T)
    check_native(:getrs!, alg)
    check_solve_algorithm(alg, NoElements{T}())
    return trsm_side_bound(T, 'L', alg)
end

potrf_workspace_size(::Type{T}) where {T} =
    plain_products_bytes(alg -> potrf_workspace_size(T, alg), T)
function potrf_workspace_size(::Type{T}, alg::Algorithm) where {T}
    alg = resolve_tuned(alg, T)
    alg = resolve_factorization(potrf!, alg, T)
    check_potrf_algorithm(alg, NoElements{T}())
    alg isa Blocked || return 0
    return max(trsm_workspace_size(T, alg.solve), syrk_workspace_size(T, alg.update))
end
getrf_workspace_size(::Type{T}) where {T} =
    plain_products_bytes(alg -> getrf_workspace_size(T, alg), T)
function getrf_workspace_size(::Type{T}, alg::Algorithm) where {T}
    alg = resolve_tuned(factorization_roles(getrf!, alg), T)
    alg = resolve_factorization(getrf!, alg, T)
    check_getrf_algorithm(alg, NoElements{T}())
    alg isa Blocked || return 0
    return max(trsm_side_bound(T, 'L', alg.solve), gemm_workspace_size(T, alg.update))
end
trtri_workspace_size(::Type{T}) where {T} =
    plain_products_bytes(alg -> trtri_workspace_size(T, alg), T)
function trtri_workspace_size(::Type{T}, alg::Algorithm) where {T}
    alg = resolve_tuned_panel(resolve_tuned(factorization_roles(trtri!, alg), T), T)
    alg = resolve_factorization(trtri!, alg, T)
    check_trtri_algorithm(:trtri!, alg, NoElements{T}())
    alg isa Blocked || return 0
    return max(trsm_side_bound(T, 'R', alg.solve), trmm_left_bound(T, alg.panel))
end
# The bound of the query of trmm! on the left: its packed blocks, which grow
# with the dimensions up to the blocks of the packed algorithm, from the
# order at which the product packs.
function trmm_left_bound(::Type{T}, alg::Algorithm) where {T}
    (T <: BlasFloat && alg isa Union{Packed,Vectorized,BySize}) || return 0
    p = alg isa Packed ? alg : trmm_gemm(alg, T).packed
    d = max(block_bound(p), TRMM_DIAGONAL_ORDER + 1,
            alg isa Packed || T <: Real ? 0 : TRMM_LEFT_PACK_ORDER)
    return trmm_workspace_size(T, 'L', d, d, alg)
end
potri_workspace_size(::Type{T}) where {T} =
    plain_products_bytes(alg -> potri_workspace_size(T, alg), T)
function potri_workspace_size(::Type{T}, alg::Algorithm) where {T}
    alg = resolve_tuned_panel(resolve_tuned(alg, T), T)
    alg = resolve_factorization(potri!, alg, T)
    check_potri_algorithm(alg, NoElements{T}())
    alg isa Blocked || return 0
    return max(trtri_workspace_size(T, alg), gemm_workspace_size(T, alg.update),
               syrk_workspace_size(T, alg.update), lauum_copy_bytes(alg, T, typemax(Int)))
end
