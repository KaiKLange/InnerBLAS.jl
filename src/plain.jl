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

# The scalars that convert to a BLAS type without an error.
const MachineReal = Union{Bool,Base.BitInteger,Base.IEEEFloat}
const MachineScalar = Union{MachineReal,Complex{<:MachineReal}}

# `plain_scalar(kernel, name, a, arrays...)`: the scalar `a` of a call of
# `kernel` without an algorithm on `arrays`, converted as the checked entry
# point converts it (`convert_scalar`) when the compute type of the arrays is
# a BLAS type and `a` is an integer or a floating-point number of the machine
# or a complex number of them; `a` itself otherwise, which includes a complex
# `a` for a real compute type, whose check stays in the entry point. The
# conversion cannot raise an error and gives the value that the entry point
# computes with, so the results are those of the call with `a`. The entry
# point then runs with scalars of the compute type, and a call with integer
# scalars, as `gemm!(1, A, B, 0, C)`, takes the compiled code of the call
# with floating-point scalars: its first call compiles the small entry
# method only.
@inline plain_scalar(::Symbol, ::Symbol, a::Number, arrays::AbstractArray...) = a
@inline function plain_scalar(kernel::Symbol, name::Symbol, a::MachineScalar,
                              arrays::AbstractArray...)
    T = compute_type(arrays...)
    (is_blas_type(T) && (a isa Real || T <: Complex)) || return a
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
# element type, which is `T`. The call then runs as the call with a
# workspace of `workspace_query(f)(T, dims..., alg)` bytes does.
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

"""
    PLAIN_WIDE_ORDERS = (triangle=(Float32=48, Float64=48, ComplexF32=32, ComplexF64=8),
                         trmm_left=24, trmm_left_columns=32, trmm_right=512, trsm=512,
                         factorization=(Float32=192, Float64=128, ComplexF32=96,
                                        ComplexF64=96),
                         potri=(Float32=256, Float64=192, ComplexF32=96, ComplexF64=96),
                         trtri=512)

The shapes for which the Level 3 kernels other than `gemm!`, called without
an algorithm on x86-64 with arrays of one BLAS element type, run the wide
tile in a process that chose it ([`PLAIN_WIDE_TILE`](@ref)). They read the
choice of `gemm!` for the element type; a call without a workspace of such a
shape times the tiles when no call has. The other shapes, and every shape
in a process that kept the default tile, run the default tile. The call
with the wide tile is the call with `Fast` and the profile
`gemm_profile(T, :avx512)` with the default algorithm of `trsm!` in place
of its own: the matrix products run the wide tile, and the triangular
solves keep the default tile. The factorizations and `trsm!` of both
choices give equal bits where their docstrings state the bits of the
reference, and the products can differ in the last bits, as `Fast` permits.

- `syrk!`, `herk!`, `syr2k!`, `her2k!` and `gemmt!` with operands that are
  not transposed: the order is at least `triangle`, by element type. With a
  transposed operand: the dimensions reach the work from which a call
  without a workspace takes the workspace of the task
  (`TASK_WORKSPACE_TRIANGLE_WORK`).
- `symm!` and `hemm!`: the dimensions reach that work
  (`TASK_WORKSPACE_WORK`).
- `trmm!` of a real type from the left: the order is at least `trmm_left`,
  and with a transposed `A` the dimensions also reach that work and `B` has
  at least `trmm_left_columns` columns. From the right, for every type: the
  order is at least `trmm_right`. A complex `trmm!` from the left keeps the
  default tile.
- `trsm!` from the left, and from the right with a transposed `A`: the
  order is at least `trsm`, from which `Fast` subtracts solved blocks with
  `gemm!`.
- `potrf!`, `getrf!` and `geqrf!`: the order, the smaller dimension, is at
  least `factorization`. `potri!`: at least `potri`. `trtri!` of a real
  type: at least `trtri`; a complex `trtri!` keeps the default tile.

`potrs!` and `getrs!` keep the default tile: their time follows the tile of
`trsm!`, and the wide tile of `trsm!` is not in the package image.

The rule follows the times of both choices on a Xeon W-2145 for orders 4 to
1024, with and without a workspace: where it selects the wide tile, the
call takes 0.5 to 0.95 of the time of the default tile in the geometric
mean of each order, and at most 1.1 times in a single case.
"""
const PLAIN_WIDE_ORDERS = (triangle=(Float32=48, Float64=48, ComplexF32=32, ComplexF64=8),
                           trmm_left=24, trmm_left_columns=32, trmm_right=512, trsm=512,
                           factorization=(Float32=192, Float64=128, ComplexF32=96,
                                          ComplexF64=96),
                           potri=(Float32=256, Float64=192, ComplexF32=96, ComplexF64=96),
                           trtri=512)

# `plain_wide_shape(f, T, dims...)`: whether the shape of a call of the
# kernel `f` is one of the rule of `PLAIN_WIDE_ORDERS`. The dimensions are
# those of the workspace query of `f`, after a flag that states a transposed
# operand where the rule reads one.
const RankKProduct = Union{typeof(syrk!),typeof(herk!),typeof(syr2k!),typeof(her2k!),
                           typeof(gemmt!)}
@inline function plain_wide_shape(f::RankKProduct, ::Type{T}, transposed::Bool, n::Int,
                                  k::Int) where {T}
    transposed && return task_work(n, n, k, TASK_WORKSPACE_TRIANGLE_WORK)
    return n >= type_entry(PLAIN_WIDE_ORDERS.triangle, T)
end
@inline plain_wide_shape(f::Union{typeof(symm!),typeof(hemm!)}, ::Type{T},
                         side::AbstractChar, m::Int, n::Int) where {T} =
    task_work(task_products(f, side, m, n)...)
@inline function plain_wide_shape(::typeof(trmm!), ::Type{T}, side::AbstractChar,
                                  transposed::Bool, m::Int, n::Int) where {T}
    rule = PLAIN_WIDE_ORDERS
    plain_left(side) || return n >= rule.trmm_right
    T <: Real || return false
    m >= rule.trmm_left || return false
    return !transposed || (n >= rule.trmm_left_columns && task_work(m, n, m))
end
@inline function plain_wide_shape(::typeof(trsm!), ::Type{T}, side::AbstractChar,
                                  transposed::Bool, m::Int, n::Int) where {T}
    plain_left(side) && return m >= PLAIN_WIDE_ORDERS.trsm
    return transposed && n >= PLAIN_WIDE_ORDERS.trsm
end
@inline plain_wide_shape(::typeof(potrf!), ::Type{T}, n::Int) where {T} =
    n >= type_entry(PLAIN_WIDE_ORDERS.factorization, T)
@inline plain_wide_shape(::Union{typeof(getrf!),typeof(geqrf!)}, ::Type{T}, m::Int,
                         n::Int) where {T} =
    min(m, n) >= type_entry(PLAIN_WIDE_ORDERS.factorization, T)
@inline plain_wide_shape(::typeof(potri!), ::Type{T}, n::Int) where {T} =
    n >= type_entry(PLAIN_WIDE_ORDERS.potri, T)
@inline plain_wide_shape(::typeof(trtri!), ::Type{T}, n::Int) where {T} =
    T <: Real && n >= PLAIN_WIDE_ORDERS.trtri
# Another character than `'L'` counts as the right side; the checked entry
# point rejects an invalid flag.
@inline plain_left(side::AbstractChar) = side == 'L' || side == 'l'

# Whether a call of the Level 3 kernel `f` without an algorithm runs the wide
# tile: arrays of one BLAS element type, a shape of the rule, a process
# that chose the tile, and a workspace `ws`, when the call has one, of the
# bytes of the query of the wide tile. A call without a workspace (`ws`
# is `nothing`) times the tiles when no call has. The shape is tested first:
# a call of another shape reads no state and never times. A workspace that
# holds the bytes of `Fast()` only keeps the default tile, so that the call
# raises no error that depends on the choice of the process.
@inline function plain_kernel_wide(f::F, ws::Union{Workspace,Nothing}, dims::Tuple,
                                   A::AbstractArray{T},
                                   arrays::AbstractArray...) where {F,T}
    choice = plain_tile_choice(T)
    choice === nothing && return false
    all(a -> eltype(a) === T, arrays) || return false
    plain_wide_shape(f, T, dims...) || return false
    state = @atomic choice.state
    state == PLAIN_TILE_OPEN && ws === nothing && (state = resolve_plain_tile!(choice, T))
    state == PLAIN_TILE_WIDE || return false
    ws === nothing && return true
    bytes = workspace_query(f)(T, query_dims(f, dims)..., plain_wide_products(T))
    return length(ws) >= bytes
end
# The dimensions of the workspace query of `f` from those of its rule, which
# can start with a flag for a transposed operand.
@inline query_dims(::RankKProduct, dims::Tuple) = (dims[2], dims[3])
@inline query_dims(::Union{typeof(trmm!),typeof(trsm!)}, dims::Tuple) =
    (dims[1], dims[3], dims[4])
@inline query_dims(f, dims::Tuple) = dims

# The call `f(args..., alg)` with the wide tile for element type `T`, out of
# line as `gemm_wide!`, and the same call for a kernel that returns a tuple
# of its arrays and the integer `info` (`task_workspace_info`).
@noinline function plain_wide!(f::F, ::Type{T}, args::Vararg{Any,N}) where {F,T,N}
    return f(args..., plain_wide_products(T))
end
@noinline function plain_wide_info(f::F, ::Type{T}, args::Vararg{Any,N}) where {F,T,N}
    r = f(args..., plain_wide_products(T))
    info = r[end]
    return info isa Int ? info : 0
end
