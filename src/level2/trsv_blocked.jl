# The kernel of `trsv!` with `op(A)` transposed and `Fast`: blocks of
# columns with the inner products of `gemv!`.
#
# The default `trsv!` with `op(A)` transposed gives every unknown the terms of
# its row of `op(A)` one at a time in the order of the reference kernel
# (src/level2/trsv_vectorized.jl), which the columns of the stored matrix
# only reach transposed in registers. `BlockedTrsv{W,U}` takes the unknowns
# by blocks of `TRSV_FAST_BLOCK`: the terms of the unknowns solved before
# a block enter its right-hand side by one `gemv!` with `op(A)`, `α = -1`
# and `β = 1`, whose inner products run in the lanes of the columns of the
# stored matrix (src/level2/gemv/dot.jl), and the diagonal block is then
# solved by the default kernel. A forward solve (lower `op(A)`) takes the
# blocks from the first; a backward one from the last. The order of the sums
# differs from the default, so the bits depend on `W` and the block size.
#
# It runs for a BLAS element type with unit-stride `A` and `x` from order
# `TRSV_FAST_ORDER + 1`; other calls take the default.

"""
    BlockedTrsv{W,U}()

The algorithm of `trsv!` with `op(A)` transposed that [`Fast`](@ref) selects
for a BLAS element type (src/level2/trsv_blocked.jl): blocks of
`TRSV_FAST_BLOCK` unknowns, the terms of the unknowns before a block by
`gemv!` with `Vectorized{W,U}`, the diagonal block by the default kernel.
Internal; it needs no workspace.
"""
struct BlockedTrsv{W,U} <: Algorithm end

@inline loop_algorithm(::BlockedTrsv{W,U}) where {W,U} = Vectorized{W,U}()
check_algorithm(kernel::Symbol, ::BlockedTrsv{W,U}, arrays::AbstractArray...) where {W,U} =
    check_algorithm(kernel, Vectorized{W,U}(), arrays...)

"""
    TRSV_FAST_BLOCK = 32
    TRSV_FAST_ORDER = 64

The unknowns of a block of `trsv!` with `op(A)` transposed and `Fast`, and
the order up to which such calls take the default (src/level2/trsv_blocked.jl).
The block size changes the order of the sums and so the bits of `Fast`. On a
Xeon W-2145 with AVX-512 code, blocks of 32 took 0.64 to 1.02 times the time
of the default at orders 256 to 1024 for every BLAS type and both triangles,
blocks of 64 and 128 took 0.98 to 1.16 times the time of blocks of 32 there,
and at order 64 the blocked solve took 0.93 to 1.07 times the time of the
default.
"""
const TRSV_FAST_BLOCK = 32
const TRSV_FAST_ORDER = 64

@inline fast_trsv(::Vectorized{W,U}, fa::Union{Trans,ConjTrans}) where {W,U} =
    BlockedTrsv{W,U}()
@inline fast_trsv(alg::Algorithm, ::OpFlag) = alg

function trsv_kernel!(alg::BlockedTrsv{W,U}, lay::Layout, flags::TrsmFlags, fa::OpFlag,
                      A::AbstractMatrix{T}, x::AbstractVector, n::Int) where {W,U,T}
    if T <: BlasFloat && !(fa isa NoTrans) && lay isa UnitStride && eltype(x) === T &&
       n > TRSV_FAST_ORDER
        trsv_blocks!(Vectorized{W,U}(), flags, fa, A, x, n)
    else
        trsv_kernel!(Vectorized{W,U}(), lay, flags, fa, A, x, n)
    end
    return nothing
end

@noinline function trsv_blocks!(alg::Vectorized, flags::TrsmFlags, fa::OpFlag,
                                A::AbstractMatrix{T}, x::AbstractVector, n::Int) where {T}
    nb = TRSV_FAST_BLOCK
    lay = UnitStride()
    if flags.forward
        j0 = 1
        while j0 <= n
            j1 = min(j0 + nb - 1, n)
            j0 > 1 && trsv_block_update!(alg, fa, view(A, 1:(j0 - 1), j0:j1),
                                         view(x, 1:(j0 - 1)), view(x, j0:j1))
            d = j1 - j0 + 1
            trsv_kernel!(alg, lay, flags, fa, view(A, j0:j1, j0:j1), view(x, j0:j1), d)
            j0 = j1 + 1
        end
    else
        j1 = n
        while j1 >= 1
            j0 = max(j1 - nb + 1, 1)
            j1 < n && trsv_block_update!(alg, fa, view(A, (j1 + 1):n, j0:j1),
                                         view(x, (j1 + 1):n), view(x, j0:j1))
            d = j1 - j0 + 1
            trsv_kernel!(alg, lay, flags, fa, view(A, j0:j1, j0:j1), view(x, j0:j1), d)
            j1 = j0 - 1
        end
    end
    return nothing
end

# xb = xb - op(B) xs: the stored rows of the solved unknowns `xs` in the
# columns of the block `xb`, by the 'T' or 'C' form of `gemv!`.
@inline function trsv_block_update!(alg::Vectorized, fa::OpFlag, B::AbstractMatrix{T},
                                    xs::AbstractVector, xb::AbstractVector) where {T}
    gemv_kernel!(alg, UnitStride(), fa, -one(real(T)), B, xs, one(real(T)), xb, size(B, 2),
                 size(B, 1), nothing)
    return nothing
end
