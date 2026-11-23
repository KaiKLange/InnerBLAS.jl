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
# the order after `TRSV_FAST_ORDER`; other calls take the default.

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
    TRSV_FAST_BLOCK = (Float32=(wide=16, narrow=8), Float64=8, ComplexF32=32,
                       ComplexF64=8)
    TRSV_FAST_ORDER = (Float32=36, Float64=36, ComplexF32=48, ComplexF64=36)

Block sizes and unblocked cutoffs per BLAS element type for Fast transposed
TRSV. Orders through `TRSV_FAST_ORDER` use the default solve; larger
eligible calls solve groups of `TRSV_FAST_BLOCK` unknowns and update through
GEMV. Float32 takes blocks of 16 with its 16 lanes and of 8 with the eight
lanes of `FAST_NARROW_ORDERS`. Diagonal blocks below `TRSV_REFERENCE_ORDERS`
take the loop of the reference kernel, so small blocks move work from the
transposed register blocks into the inner products of GEMV. On AVX-512
(Xeon W-2145) at orders 96 to 512, blocks of 8 took 0.88-0.97 of the time
of blocks of 32 for Float64 and ComplexF64, blocks of 16 0.67-0.83 for
Float32, and ComplexF32 was fastest with 32; with eight lanes, at orders 72
to 127, Float32 blocks of 8 took 0.86-0.91 of the time of blocks of 16 for
a backward and 1.00-1.05 for a forward solve. The cutoffs are the orders
from which the blocks were faster on that machine: at orders 38 to 64 they
took 0.81 to 0.98 of the time of the default solve for Float32, Float64 and
ComplexF64, and 0.88 to 0.98 for ComplexF32 from 50; at orders 16 to 29
they took 0.95 to 1.48 times for the real types. The block size and the
cutoff change the reduction order, which is covered by Fast accuracy
queries.
"""
const TRSV_FAST_BLOCK = (Float32=(wide=16, narrow=8), Float64=8, ComplexF32=32, ComplexF64=8)
const TRSV_FAST_ORDER = (Float32=36, Float64=36, ComplexF32=48, ComplexF64=36)
@inline trsv_fast_order(::Type{T}) where {T} = type_entry(TRSV_FAST_ORDER, T)
# The block for vectors of W lanes: `wide` from 16 lanes.
@inline function trsv_fast_block(::Type{T}, W::Integer) where {T}
    nb = type_entry(TRSV_FAST_BLOCK, T)
    return nb isa Integer ? nb : W >= 16 ? nb.wide : nb.narrow
end

@inline fast_trsv(::Vectorized{W,U}, fa::Union{Trans,ConjTrans}) where {W,U} =
    BlockedTrsv{W,U}()
@inline fast_trsv(alg::Algorithm, ::OpFlag) = alg

function trsv_kernel!(alg::BlockedTrsv{W,U}, lay::Layout, flags::TrsmFlags, fa::OpFlag,
                      A::AbstractMatrix{T}, x::AbstractVector, n::Int) where {W,U,T}
    if T <: BlasFloat && !(fa isa NoTrans) && lay isa UnitStride && eltype(x) === T &&
       n > trsv_fast_order(T)
        trsv_blocks!(Vectorized{W,U}(), flags, fa, A, x, n)
    else
        trsv_kernel!(Vectorized{W,U}(), lay, flags, fa, A, x, n)
    end
    return nothing
end

@noinline function trsv_blocks!(alg::Vectorized{W}, flags::TrsmFlags, fa::OpFlag,
                                A::AbstractMatrix{T}, x::AbstractVector, n::Int) where {W,T}
    nb = trsv_fast_block(T, W)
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
