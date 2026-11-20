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
# that support sequential access across pages. Register blocking instead reads
# a short piece at each leading-dimension stride. With few matrix columns,
# those pieces already form a small number of streams, and the column form
# adds repeated accumulator traffic. With β != 0 and no workspace, the
# register-blocked form applies at every size.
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
# The real default uses U = 4: four accumulators, one vector of A, and either
# a broadcast (`'N'`) or a vector of x (`'T'`/`'C'`) fit the nominal 384-byte
# budget. Complex arithmetic needs separate vectors for both components;
# U = 2 is an explicit exception to that budget. Default widths and groups
# remain fixed inputs on every target.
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
    S = compute_type(alg, A, x, y)
    # Each array by its own layout, of two outcomes in each branch
    # (`strided_layout`, `settled_layout`).
    if lay isa GenericLayout
        alay = settled_layout(A)
        looplay = flag isa NoTrans ? common_layout(alay, settled_layout(y)) : settled_layout(x)
        gemv_layout_kernel!(alg, alay, GenericLayout(), looplay, flag, α, A, x, β, y, m, n,
                            ws, S)
    else
        alay = strided_layout(A)
        looplay = flag isa NoTrans ? common_layout(alay, strided_layout(y)) : strided_layout(x)
        gemv_layout_kernel!(alg, alay, lay, looplay, flag, α, A, x, β, y, m, n, ws, S)
    end
    return nothing
end
# The widened algorithm: the loops of the inner algorithm in the compute
# type, on the storage layouts of the arrays.
@inline function gemv_kernel!(alg::WidenedVectorized, lay::Layout, flag::OpFlag, α::Number,
                              A::AbstractMatrix, x::AbstractVector, β::Number,
                              y::AbstractVector, m::Int, n::Int,
                              ws::Union{Workspace,Nothing}=nothing)
    S = compute_type(alg, A, x, y)
    if lay isa GenericLayout
        alay = settled_storage_layout(A)
        looplay = flag isa NoTrans ? common_layout(alay, settled_storage_layout(y)) :
                  settled_storage_layout(x)
        gemv_layout_kernel!(alg.inner, alay, GenericLayout(), looplay, flag, α, A, x, β, y,
                            m, n, ws, S)
    else
        alay = strided_layout(A)
        looplay = flag isa NoTrans ? common_layout(alay, strided_layout(y)) : strided_layout(x)
        gemv_layout_kernel!(alg.inner, alay, lay, looplay, flag, α, A, x, β, y, m, n, ws, S)
    end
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
