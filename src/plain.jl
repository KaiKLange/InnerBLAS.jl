# The selections of a call without an algorithm or without a workspace that
# are the same for every kernel, each stated once: the algorithm
# (`plain_algorithm`), the conversion of the scalars before the checked entry
# point (`plain_scalar`) and the workspace of the task (`takes_task_workspace`,
# `with_task_workspace`). The entry points with flags, the entry points with
# wrappers, the `Fast` driver of `gemm!`, the workspace queries and the
# derivative rules of the extension call these functions.

# The algorithm of a call without an algorithm argument: the Fast policy with
# its default thresholds. The workspace queries take it as their default, so
# that a query without an algorithm sizes such a call.
const PLAIN_FAST = Fast()
plain_algorithm(args...) = PLAIN_FAST

# A plain call with machine scalars can reuse the checked method compiled for
# the arrays' BLAS type. Keep a complex value in a real-only role untouched
# until validation: its imaginary part may vanish when rounded to storage.
const MachineReal = Union{Bool,Base.BitInteger,Base.IEEEFloat}
const MachineScalar = Union{MachineReal,Complex{<:MachineReal}}

@inline plain_scalar(::Symbol, ::Symbol, a::Number, arrays::AbstractArray...) = a
@inline function plain_scalar(kernel::Symbol, name::Symbol, a::MachineScalar,
                              arrays::AbstractArray...)
    T = compute_type(arrays...)
    is_blas_type(T) || return a
    T = scalar_role(kernel, name, T)
    (a isa Real || T <: Complex) || return a
    return convert_scalar(kernel, name, T, a)
end

# Whether arrays of element type `T` are arrays of one BLAS type.
@inline uniform_blas(::Type{T}, arrays::AbstractArray...) where {T} =
    is_blas_type(T) && all(a -> eltype(a) === T, arrays)

# The elementary products `(m, n, k)` of a call of the kernel, from the
# dimensions of its workspace query, and the number of them from which the
# call takes the workspace of the task.
const SidedKernel = Union{typeof(symm!),typeof(hemm!),typeof(trsm!),typeof(trmm!)}
const TriangleProduct = Union{typeof(syrk!),typeof(herk!),typeof(gemmt!),typeof(syr2k!),
                              typeof(her2k!)}
@inline task_products(::typeof(gemm!), m::Integer, n::Integer, k::Integer) = (m, n, k)
@inline task_products(::SidedKernel, side::AbstractChar, m::Integer, n::Integer) =
    (m, n, (side == 'L' || side == 'l') ? m : n)
@inline task_products(::TriangleProduct, n::Integer, k::Integer) = (n, n, k)
@inline task_products(::Union{typeof(potrf!),typeof(trtri!),typeof(potri!)}, n::Integer) =
    (n, n, n)
@inline task_products(::Union{typeof(getrf!),typeof(geqrf!)}, m::Integer, n::Integer) =
    (m, n, min(m, n))
@inline task_products(::Union{typeof(potrs!),typeof(getrs!)}, n::Integer, r::Integer) =
    (n, n, r)
@inline task_work_bound(f) = TASK_WORKSPACE_WORK
@inline task_work_bound(::TriangleProduct) = TASK_WORKSPACE_TRIANGLE_WORK

# The workspace query of a kernel that takes the workspace of the task.
for (f, query) in ((:gemm!, :gemm_workspace_size), (:symm!, :symm_workspace_size),
                   (:hemm!, :symm_workspace_size), (:syrk!, :syrk_workspace_size),
                   (:herk!, :syrk_workspace_size), (:gemmt!, :gemmt_workspace_size),
                   (:syr2k!, :gemmt_workspace_size), (:her2k!, :gemmt_workspace_size),
                   (:trsm!, :trsm_workspace_size), (:trmm!, :trmm_workspace_size),
                   (:potrf!, :potrf_workspace_size), (:getrf!, :getrf_workspace_size),
                   (:geqrf!, :geqrf_workspace_size), (:trtri!, :trtri_workspace_size),
                   (:potri!, :potri_workspace_size), (:potrs!, :potrs_workspace_size),
                   (:getrs!, :getrs_workspace_size))
    @eval @inline workspace_query(::typeof($f)) = $query
end

# `takes_task_workspace(f, alg, T, dims)` and `takes_task_workspace(f, alg,
# dims, arrays...)`: whether a call of the kernel `f` with the algorithm
# `alg` and without a workspace takes the workspace of its task
# (`task_workspace`): `alg` is `Fast`, the algorithm of a call without one,
# the compute type `T` is a BLAS type, and the elementary products of the
# dimensions `dims`, those of the workspace query of `f` after the type,
# reach `TASK_WORKSPACE_WORK`, or eight times that for a product on a
# triangle. The form with the arrays also requires that they all have one
# element type, which is `T`. Dense symmetric products also borrow by the
# shape rule of `symm_task_shape` in the array overload below. The call then
# runs as the call with a workspace of `workspace_query(f)(T, dims..., alg)`
# bytes does.
@inline function takes_task_workspace(f::F, alg::Algorithm, ::Type{T},
                                      dims::Tuple) where {F,T}
    alg isa Fast || return false
    return is_blas_type(T) && task_work(task_products(f, dims...)..., task_work_bound(f))
end
@inline function takes_task_workspace(f::F, alg::Algorithm, dims::Tuple, A::AbstractArray,
                                      arrays::AbstractArray...) where {F}
    T = eltype(A)
    return takes_task_workspace(f, alg, T, dims) && all(a -> eltype(a) === T, arrays)
end

# The algorithm by which the entry of a kernel decides on the workspace of
# the task. In the symmetric, rank-k, rank-2k and triangle products, `trmm!`
# and `trsm!`, `Widened{F}(Fast())` on arrays of one BLAS type that it keeps
# (`keeps_storage`) runs the selection of `Fast`, and its call without a
# workspace takes the workspace of the task as that of `Fast` does. Every
# other algorithm stands for itself.
@inline task_algorithm(alg::Algorithm, arrays::AbstractArray...) = alg
@inline task_algorithm(alg::Widened{F,<:Fast}, arrays::AbstractArray...) where {F} =
    keeps_storage(alg, arrays...) ? alg.inner : alg

# Warm task scratch pays for the dense copy of the symmetric matrix below the
# general threshold, from an order that depends on the side and on the other
# dimension of the product (`symm_task_shape`). Other shapes follow the
# general threshold.
@inline function takes_task_workspace(f::SymmKernel, alg::Fast{Nothing}, dims::Tuple,
                                      A::Matrix{T}, B::Matrix{T}, C::Matrix{T}) where {T<:BlasFloat}
    side, m, n = dims
    left = side == 'L' || side == 'l'
    order, other = left ? (m, n) : (n, m)
    return symm_task_shape(T, left, order, other) || takes_task_workspace(f, alg, T, dims)
end
# The shapes measured per architecture. On x86-64 (Xeon W-2145, AVX-512) the
# call with the workspace takes at most 0.94 of the time without it for an
# other dimension of at least the order from order 8, or 12 for Float32 on
# the right, and at most 0.9 for an other dimension of at least half the
# order from order 12; a thinner product gains nothing or loses
# (bench/results/2026-12-03_xeon_small_rules). On AArch64 a wide product
# amortizes the dense copy. A stepped product can avoid scalar loops even
# at half width when all the operands have row stride two.
@static if Sys.ARCH === :x86_64
    @inline symm_task_shape(::Type{T}, left::Bool, order::Integer,
                            other::Integer) where {T} =
        (other >= order >= (left || T !== Float32 ? 8 : 12)) ||
        (order >= 12 && other >= order - other)
else
    @inline symm_task_shape(::Type{T}, left::Bool, order::Integer,
                            other::Integer) where {T} =
        (Sys.ARCH === :aarch64 && order >= 16 && other ÷ 2 >= order) ||
        other == order >= (left ? 16 : T === ComplexF32 ? 48 : T === Float32 ? 24 : 16)
end

@static if Sys.ARCH === :aarch64
    @inline function takes_task_workspace(f::SymmKernel, alg::Fast{Nothing}, dims::Tuple,
                                          A::StridedMatrix{T}, B::StridedMatrix{T},
                                          C::StridedMatrix{T}) where {T<:BlasFloat}
        side, m, n = dims
        order, other = (side == 'L' || side == 'l') ? (m, n) : (n, m)
        return takes_task_workspace(f, alg, T, dims) ||
               (order >= 16 && other >= order - other &&
                stride(A, 1) == stride(B, 1) == stride(C, 1) == 2)
    end
end

# The call `f(args..., ws, alg)` with the workspace of the task, of the bytes
# of the query of `f` for the compute type `T` and the dimensions `dims`. Not
# inline: the entry that calls it in tail position keeps no reference to the
# vector and sets up no GC frame for its small calls.
@noinline function with_task_workspace(f::F, alg::Algorithm, ::Type{T}, dims::Tuple,
                                       args::Vararg{Any,N}) where {F,T,N}
    return f(args..., task_workspace(workspace_query(f)(T, dims..., alg)), alg)
end
# The same call for a kernel that returns a tuple of its arrays and, for all
# but `geqrf!`, the integer `info`: the result is `info`, or 0 without one,
# and the entry builds the tuple. A tuple with an array that a function out
# of line returns takes a slot in the GC frame of its caller.
@noinline function task_workspace_info(f::F, alg::Algorithm, ::Type{T}, dims::Tuple,
                                       args::Vararg{Any,N}) where {F,T,N}
    r = f(args..., task_workspace(workspace_query(f)(T, dims..., alg)), alg)
    info = r[end]
    return info isa Int ? info : 0
end
