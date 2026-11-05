# The Vectorized kernel of `gemv!`.
#
# Evaluation. The stored matrix `A` is read down its columns in both forms,
# which are the two forms of the theory (chapter "Matrix-vector kernels").
#
# `'N'`, the axpy form with register blocking: a block of `U` vectors of `W`
# rows of `y` keeps its accumulators, which start at zero, in registers while
# all `n` columns stream past; column `j` adds `fma(A[i, j], x[j], acc)` to
# each lane `i`, so every element collects its terms in the order of the
# columns, from zero, and is then stored as `fma_axpy(α, acc, scale(β, y))`,
# or with `-0.0` in place of `β*y` when `β == 0`. This is the evaluation of
# the reference kernel for every element, so the results equal the reference
# kernel's bit for bit for every `W`, `U` and layout, except for the sign and
# payload of NaN results (`Vectorized`). For a unit-stride matrix, when the
# number of rows after the last block is not a power of two, they take one
# more pass over all columns, with the whole vectors left and, when needed, a
# masked vector after them, stored by the layout of `y`; otherwise they take
# the blocks of the other layouts. Other layouts take blocks of
# `U ÷ 2, U ÷ 4, ..., 1` vectors, as many of each as fit, and then vectors
# of halving width, each a pass over all columns. A complex type keeps a
# vector of real and a vector of imaginary parts per row vector
# (`split_fma`, the operations of `fma_dot` lane by lane) and loads `x[j]`
# as two broadcasts.
#
# A matrix of `GEMV_COLUMNS_BYTES` and more with `GEMV_COLUMNS_MIN` columns
# and more takes the column form instead
# when `β == 0` or the call passes a workspace: the accumulators, `y` itself
# or the workspace, are zeroed, and groups of `U` columns are added to all
# of them in column order, the lanes of each vector by `fma` with the `U`
# columns one after the other; at the end `y = fma_axpy(α, acc, scale(β,
# y))`, with `-0.0` for `β == 0`. Each element again collects its terms in
# the order of the columns from zero and is then stored as by the blocks,
# so the bits are the same. The form reads `A` as `U` contiguous streams,
# which the hardware prefetches across pages; the blocks read a piece of
# `U W` rows per column at the stride of the leading dimension, one page
# per column for a large leading dimension, which on a Xeon W-2145 ran at
# half the memory bandwidth of the column form for a 4096 × 4096 Float64
# matrix and no faster in the caches from `GEMV_COLUMNS_BYTES`. A matrix of
# few columns is different: its pieces form as many sequential streams as
# columns, which the hardware prefetches, and the column form streams `y`
# once per group of `U` columns, half of the traffic of `A` for `U = 4`; a
# 262144 × 8 Float64 matrix in memory ran at 22.9 GB/s in blocks and 16.5
# in columns, and 262144 × 32 at 11.5 and 13.7. With `β != 0` and no
# workspace the blocks apply at every size.
#
# `'T'` and `'C'`, the dot form: a group of `U` columns is read together,
# each with one vector accumulator, so that each loaded vector of `x` serves
# `U` columns; the elements after the last full vector are added serially
# into a scalar from zero, and the result is the vector sum plus the scalar.
# Each `y[j]` is therefore the inner product of the column with `x` as
# `dotu(A[:, j], x, Vectorized{W,1}())` computes it for `'T'` and `dotc` for
# `'C'`, then stored as above. The columns after the last group are taken in
# groups of halving width, each column an independent chain. `x` is loaded
# by its own layout: `y` is read and written one element at a time.
#
# Rounding depth: `'N'` has the depth of the reference kernel, `k + 1` for a
# real and `2k + 2` for a complex type with `k` columns of `op(A)`; `'T'` has
# the depth of the dot of `k` elements with `Vectorized{W,1}` plus the store,
# one rounding for a real and two for a complex type. The function returns
# the larger of the two. The underflow weight is the reference kernel's: the
# `k` products of a row can each underflow once and are multiplied by `α`
# later, and the additions of the trees are exact in the subnormal range.
#
# The defaults follow the rule of `dot`: the accumulators, the operands and
# the broadcasts live in one step of the loop take at most 384 bytes, six
# vectors of 64 bytes. A real type takes `U = 4`: the `'N'` form holds 4
# accumulators, the vector of `A` of the row vector in hand and one
# broadcast, and the `'T'` form 4 accumulators, one vector of `x` and one of
# `A`. A complex type holds two vectors per accumulator and per operand, so
# `U = 1` fills the rule; `U = 2` is the exception that timings decide: it
# is faster than `U = 1` in L1 and L2 on a Xeon W-2145 with AVX-512 code and
# on an Apple M1 for both precisions and all three forms, at a small cost on
# matrices of 16 rows and fewer. With AVX2 code the `'N'` loop has no stack
# access and the `'T'` loop 4 to 6.
default_algorithm(::typeof(gemv!), A::AbstractMatrix{T}, x::AbstractVector{T},
                  y::AbstractVector{T}) where {T<:BlasFloat} =
    default_gemv(T)

default_gemv(::Type{T}) where {T} =
    is_blas_type(T) ? Vectorized{default_width(T),T <: Complex ? 2 : 4}() : Reference()

# The loops, in src/level2/gemv/, are inlined into `gemv_layout_kernel!`, where the
# addresses are made, so that they are values in registers: a
# `ColumnAddress` argument is passed by reference, and the compiler reloads
# its fields after each store. Not inlined: the addresses are preserved
# here, and inlined into the entry point the preservation would give every
# call a GC frame.
# Both methods share a source template, with the column-form condition
# inserted into each body. Separate methods keep the portable thresholds
# constant and the Streaming threshold in its algorithm argument. The
# compute element type `S` of the loops, the last argument, is the type
# that the algorithm gives (`compute_type`), the element type for every
# default call and `promote_type(F, T)` under `Widened{F}`: the loads
# convert the lanes of `A`, `x` and `y` to it and the stores back, the
# scalar tails convert each element (`widen_to`), and the workspace holds
# accumulators of `S`.
@inline function gemv_kernel!(alg::Union{Vectorized,Streaming}, lay::Layout, flag::OpFlag,
                              α::Number, A::AbstractMatrix, x::AbstractVector, β::Number,
                              y::AbstractVector, m::Int, n::Int,
                              ws::Union{Workspace,Nothing}=nothing)
    alay = layout(A)
    looplay = flag isa NoTrans ? _combine(alay, layout(y)) : layout(x)
    gemv_layout_kernel!(alg, alay, lay, looplay, flag, α, A, x, β, y, m, n, ws,
                        compute_type(alg, A, x, y))
    return nothing
end
# The widened algorithm: the loops of the inner algorithm in the compute
# type, on the storage layouts of the arrays.
@inline function gemv_kernel!(alg::WidenedVectorized, lay::Layout, flag::OpFlag, α::Number,
                              A::AbstractMatrix, x::AbstractVector, β::Number,
                              y::AbstractVector, m::Int, n::Int,
                              ws::Union{Workspace,Nothing}=nothing)
    alay = storage_layout(A)
    looplay = flag isa NoTrans ? _combine(alay, storage_layout(y)) : storage_layout(x)
    gemv_layout_kernel!(alg.inner, alay, lay, looplay, flag, α, A, x, β, y, m, n, ws,
                        compute_type(alg, A, x, y))
    return nothing
end

for (signature, columns_condition) in (
    (:(alg::Vectorized{W,U}), :(vlay isa UnitStride && lay isa UnitStride && n >= GEMV_COLUMNS_MIN &&
                            m * n * sizeof(T) >= GEMV_COLUMNS_BYTES)),
    (:(alg::Streaming{W,U}), :(lay isa UnitStride && m * n * sizeof(T) >= alg.min_bytes)),
)
    @eval @noinline function gemv_layout_kernel!($signature, alay::Layout, vlay::Layout,
                                    lay::Layout, flag::OpFlag, α::Number,
                                    A::AbstractMatrix{T}, x::AbstractVector, β::Number,
                                    y::AbstractVector, m::Int, n::Int,
                                    ws::Union{Workspace,Nothing},
                                    ::Type{S}) where {W,U,T,S}
        check_vectorized(:gemv!, S, A, x, y)
        check_vectorized_length(:gemv!, m)
        check_vectorized_length(:gemv!, n)
        GC.@preserve A x y ws begin
            a = GemvMatrix(alay, matrix_address(alay, A))
            xa, ya = address(flag isa NoTrans ? vlay : lay, x), address(vlay, y)
            if flag isa NoTrans
                columns = $columns_condition
                # The accumulators are y itself only when y holds the compute
                # type; a widened call keeps them in the workspace.
                if columns && exact_zero(β) && S === T
                    gemv_n_columns!(Val(W), Val(U), lay, S, α, a, xa, ya,
                                    m, n)
                elseif columns && ws !== nothing
                    acc = workspace_address(S, ws)
                    gemv_n_columns!(Val(W), Val(U), lay, S, α, a, xa, acc, m, n, β,
                                    ya)
                else
                    gemv_n!(Val(W), Val(U), lay, S, α, a, xa, β, ya, m,
                            n)
                end
            else
                # The stored matrix has n rows, the length of x, and m columns.
                gemv_t!(Val(W), Val(U), lay, S, flag, α, a, xa, β, ya,
                        n, m)
            end
        end
        return nothing
    end
end

function rounding_depth(f::typeof(gemv!), ::Vectorized{W,U}, ::Type{T}, m::Integer,
                        k::Integer) where {W,U,T<:Number}
    reference = rounding_depth(f, Reference(), T, m, k)
    (m == 0 || k == 0) && return reference
    store = T <: Complex ? 2 : 1
    return max(reference, rounding_depth(dotc, Vectorized{W,1}(), T, k) + store)
end

underflow_weight(f::typeof(gemv!), ::Vectorized, ::Type{T}, α::Number, m::Integer,
                 k::Integer) where {T<:Number} =
    underflow_weight(f, Reference(), T, α, m, k)
