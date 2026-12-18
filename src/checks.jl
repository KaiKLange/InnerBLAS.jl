# Validate public arguments before dispatching to unchecked kernel loops.
# Use the same checks for ordinary and fast algorithms, including empty calls.
# Keep these small checks inline so a valid call does not cross an error-path
# function boundary; the throwing helpers remain out of line.

"""
    check_one_based(kernel::Symbol, arrays...)

Raise an `ArgumentError` if an array does not use 1-based indexing. The kernels
index from 1, as the BLAS does.
"""
function check_one_based(kernel::Symbol, arrays::AbstractArray...)
    Base.has_offset_axes(arrays...) && throw_offset_axes(kernel)
    return nothing
end

@noinline throw_offset_axes(kernel::Symbol) =
    throw(ArgumentError("$kernel: arrays with offset axes are not supported"))

"""
    check_arrays(kernel::Symbol, arrays...)

The checks of the array arguments of every entry point: 1-based indexing
(`check_one_based`) and a concrete element type. The compute type, the type of
the accumulators and the conversion of scalars are derived from the element
types, and for an abstract type such as `Number` or `Real`, or a union, Base
gives `Int` (`zero(Number) === 0`), so such arrays raise an `ArgumentError`
instead of a wrong result. The test is resolved at compile time.
"""
function check_arrays(kernel::Symbol, arrays::AbstractArray...)
    check_one_based(kernel, arrays...)
    foreach(a -> isconcretetype(eltype(a)) || throw_abstract_eltype(kernel, eltype(a)),
            arrays)
    if kernel ∉ (:copy!, :swap!, :fill!)
        foreach(a -> eltype(a) <: Number || throw_nonnumeric_eltype(kernel, eltype(a)), arrays)
    end
    return nothing
end

@noinline throw_nonnumeric_eltype(kernel::Symbol, T::Type) =
    throw(ArgumentError("$kernel: element type $T must be a Number"))

@noinline throw_abstract_eltype(kernel::Symbol, T::Type) =
    throw(ArgumentError("$kernel: the element type $T is not concrete; convert the " *
                        "array to a concrete element type"))

"""
    check_algorithm(kernel::Symbol, alg, arrays...)

Raise an `ArgumentError` unless a kernel with optimized implementations can
run `alg` on `arrays`: the reference algorithms (`Reference`,
`Widened{F}(Reference())`, and `Checked` and `Saturating` for machine
integers and their complex types) unless signed and unsigned machine
integers are mixed, except that `Reference()` runs the movement kernels
`copy!`, `swap!` and `fill!` on any arrays, since they assign elements
without a promoted compute type; `Vectorized` for arrays of one element type among the
BLAS types (`check_vectorized`); `Streaming` for `copy!`, `fill!`, `gemv!`,
`gemv_batch!`, `symv!` and `hemv!` on such arrays;
`Widened{F}(Vectorized{W,U}())` for the kernels of
`WIDENED_VECTORIZED_KERNELS` and `Widened{F}(Streaming{W,U}(bytes))` for
`gemv!` and `gemv_batch!`, on arrays of one supported storage type (the BLAS
types, Float16, ComplexF16 or supported BFloat16 storage), computed in a BLAS
type (`check_vectorized` with the compute type). Internal algorithms add
their own methods; every other algorithm raises. An entry point calls it before its quick paths, so that an
unsupported algorithm raises an error for empty arrays as well.
"""
function check_algorithm(kernel::Symbol, alg::ReferenceAlgorithm, arrays::AbstractArray...)
    # Movement uses element assignment, without a promoted arithmetic type.
    alg isa Reference && kernel in (:copy!, :swap!, :fill!) && return nothing
    return check_reference_elements(alg, arrays...)
end
check_algorithm(kernel::Symbol, ::Vectorized, arrays::AbstractArray...) =
    check_vectorized(kernel, arrays...)
function check_algorithm(kernel::Symbol, alg::Streaming, arrays::AbstractArray...)
    kernel in (:copy!, :fill!, :gemv!, :gemv_batch!, :symv!, :hemv!) || throw_algorithm(kernel, alg)
    return check_vectorized(kernel, arrays...)
end
function check_algorithm(kernel::Symbol, alg::WidenedVectorized, arrays::AbstractArray...)
    (kernel in WIDENED_VECTORIZED_KERNELS &&
     (alg.inner isa Vectorized || kernel in (:gemv!, :gemv_batch!))) ||
        throw_algorithm(kernel, alg)
    return check_vectorized(kernel, compute_type(alg, arrays...), arrays...)
end
check_algorithm(kernel::Symbol, alg::Algorithm, arrays::AbstractArray...) =
    throw_algorithm(kernel, alg)

# The element types of the reference algorithms: `Checked` and `Saturating`
# take machine integers and their complex types (`integer_arithmetic`), so
# that a workspace query raises the error of the kernel for other types; the
# other reference algorithms take every type.
check_reference_elements(alg::ReferenceAlgorithm, arrays::AbstractArray...) =
    check_integer_signs(alg, arrays...)
function check_reference_elements(alg::IntegerArithmetic, arrays::AbstractArray...)
    integer_arithmetic(alg, compute_type(arrays...))
    # The checked and saturating wrappers have the signedness of their storage.
    return check_integer_signs(Reference(), arrays...)
end

# Signed and unsigned machine integers promote to an unsigned type, which
# holds no negative element: the conversion of such an element would raise an
# `InexactError` after part of the output is written, so the kernels that
# compute in the promoted type reject the combination for every value.
check_integer_signs(::Algorithm) = nothing
function check_integer_signs(alg::Algorithm, arrays::AbstractArray...)
    T = real(compute_type(alg, arrays...))
    T <: Unsigned && T <: Base.BitInteger || return nothing
    foreach(arrays) do a
        E = real(eltype(a))
        E <: Base.BitSigned && throw_integer_signs(E, T)
    end
    return nothing
end
@noinline throw_integer_signs(::Type{E}, ::Type{T}) where {E,T} =
    throw(ArgumentError("arrays of the signed element type $E and of an unsigned element " *
                        "type compute in $T, which holds no negative element; convert " *
                        "the arrays to one integer type"))

# The algorithms of `trsv!`, `trmv!` and `trmm!`: those of `check_algorithm`,
# `Widened{F}` over `Vectorized`, which runs on copies in a workspace, and,
# for `trmm!` only, `Packed` and `BySize` on arrays of one BLAS type.
check_triangular_algorithm(kernel::Symbol, alg::Algorithm, arrays::AbstractArray...) =
    check_algorithm(kernel, alg, arrays...)
check_triangular_algorithm(kernel::Symbol, alg::WidenedTriangular, arrays::AbstractArray...) =
    check_vectorized(kernel, compute_type(alg, arrays...), arrays...)
check_triangular_algorithm(kernel::Symbol, alg::Union{Packed,BySize},
                           arrays::AbstractArray...) =
    kernel === :trmm! ? check_vectorized(kernel, arrays...) : throw_algorithm(kernel, alg)

@noinline throw_triangular_workspace(kernel::Symbol, query::Symbol, alg::Algorithm) =
    throw(ArgumentError("$kernel: $(nameof(typeof(alg))) needs a workspace of $query bytes"))

# A matrix of element type T with no elements: the workspace queries know the
# element type but not the arrays, and pass it to the algorithm checks of
# their kernel, which read only the element types.
struct NoElements{T} <: AbstractMatrix{T} end
Base.size(::NoElements) = (0, 0)
Base.getindex(::NoElements, ::Int, ::Int) = throw(BoundsError())

"""
    WIDENED_VECTORIZED_KERNELS

The kernels whose vectorized bodies run under `Widened{F}(Vectorized{W,U}())`:
those that take the compute type through their body and store each result
once, `dot`, `dotc`, `dotu` and `gemv!`, and `gemv_batch!`, which runs
`gemv!` on each column. `gemv!` and `gemv_batch!` also run under
`Widened{F}(Streaming{W,U}(bytes))`; the dot products have no streaming
form.
"""
const WIDENED_VECTORIZED_KERNELS = (:dot, :dotc, :dotu, :gemv!, :gemv_batch!)

@noinline throw_algorithm(kernel::Symbol, alg::Algorithm) =
    throw(ArgumentError("$kernel does not support the algorithm $(nameof(typeof(alg)))"))

"""
    vector_length(x::AbstractVector) -> Int

Return a vector length as `Int`. Step-range views use their stored range
endpoints when the difference is exactly representable in Float64; extreme
ranges fall back to `length`. This avoids repeated checked range arithmetic.
"""
vector_length(x::AbstractVector) = Int(length(x))::Int
@inline function vector_length(x::SubArray{<:Any,1,<:Any,Tuple{StepRange{Int,Int}}})
    r = x.indices[1]
    s = step(r)
    # The constructor of a `StepRange` stores the last element as its stop,
    # so the difference is a multiple of the step, or of the other sign than
    # the step for an empty range.
    d, wrapped = Base.sub_with_overflow(r.stop, r.start)
    s == 1 && !wrapped && return max(0, d + 1)
    (wrapped || !(-(1 << 52) < d < 1 << 52)) && return Int(length(x))::Int
    # The difference is exact in Float64, and so is its quotient by a step
    # that divides it.
    q = Float64(d) / Float64(s)
    return q < 0 ? 0 : unsafe_trunc(Int, q) + 1
end

"""
    check_lengths(kernel::Symbol, x::AbstractVector, y::AbstractVector) -> Int

Raise a `DimensionMismatch` if `x` and `y` differ in length, and return the
common length as an `Int`.
"""
function check_lengths(kernel::Symbol, x::AbstractVector, y::AbstractVector)
    nx = vector_length(x)
    ny = vector_length(y)
    nx == ny || throw_lengths(kernel, nx, ny)
    return nx
end

@noinline throw_lengths(kernel::Symbol, nx::Int, ny::Int) =
    throw(DimensionMismatch("$kernel: x has length $nx, y has length $ny"))

"""
    check_gemv_dims(flag::OpFlag, A::AbstractMatrix, x::AbstractVector, y::AbstractVector)
        -> (m, n)

Raise a `DimensionMismatch` unless `op(A)` of size `m × n` fits `x` of length
`n` and `y` of length `m`, and return `(m, n)`.
"""
function check_gemv_dims(flag::OpFlag, A::AbstractMatrix, x::AbstractVector,
                         y::AbstractVector)
    m, n = op_size(flag, A)
    nx = vector_length(x)
    ny = vector_length(y)
    nx == n && ny == m && return (m, n)
    throw_gemv_dims(m, n, nx, ny)
end

@noinline throw_gemv_dims(m::Int, n::Int, nx::Int, ny::Int) =
    throw(DimensionMismatch("gemv!: op(A) has size $m × $n, x has length $nx, " *
                            "y has length $ny"))

"""
    compute_type(arrays...) -> Type
    compute_type(alg, arrays...) -> Type

The type in which a kernel computes: the promotion of the element types of
its arrays, and with an algorithm, that type widened by the algorithm
(`widened`): `promote_type(F, T)` for `Widened{F}`, and `T` itself for every
other algorithm. The entry points resolve it once and convert the scalars to
it.
"""
compute_type(arrays::AbstractArray...) = promote_type(map(eltype, arrays)...)
compute_type(alg::Algorithm, arrays::AbstractArray...) = widened(alg, compute_type(arrays...))

"""
    widened(alg, T) -> Type

The type `T` widened by the algorithm `alg`: `promote_type(F, T)` for
`Widened{F}`, which keeps a complex `T` complex, the checked or saturating
wrapper of a machine integer for `Checked` and `Saturating`
(`integer_arithmetic`), and `T` for every other algorithm. A `Widened{F}`
whose promotion with `T` is not a concrete type, such as `BFloat16` with
`Float16`, raises an `ArgumentError`: the kernels need one concrete compute
type.
"""
widened(::Algorithm, ::Type{T}) where {T} = T
function widened(::Widened{F}, ::Type{T}) where {F,T}
    S = promote_type(F, T)
    isconcretetype(S) || throw_widened_type(F, T, S)
    return S
end
widened(alg::Split, ::Type{T}) where {T} = widened(alg.inner, T)
widened(alg::IntegerArithmetic, ::Type{T}) where {T} = integer_arithmetic(alg, T)

@noinline throw_widened_type(::Type{F}, ::Type{T}, ::Type{S}) where {F,T,S} =
    throw(ArgumentError("Widened{$F}: the element type $T gives no concrete compute " *
                        "type; promote_type($F, $T) is $S"))

"""
    convert_scalar(kernel::Symbol, name::Symbol, T::Type, a::Number)

Convert the scalar argument `name` of `kernel` for the compute type `T`: a real
`a` to `real(T)`, so that it stays real and a complex kernel skips the products
with its imaginary part, and a complex `a` to `T`. The kernel computes with
the converted value; a `Float64` scalar for `Float32` data is rounded to
`Float32` once, here. Raise an `ArgumentError` for a complex `a` with a nonzero
imaginary part when `T` is real. A conversion that the type does not allow,
such as `0.5` for integer data, raises the error of `convert`.
"""
function convert_scalar(kernel::Symbol, name::Symbol, ::Type{T}, a::Number) where {T}
    drops_components(real(typeof(a)), real(T)) && throw_dropped_components(kernel, name, T, a)
    a isa Real && return convert(real(T), store_value(real(T), a))
    T <: Real && !exact_real(a) && throw_complex_scalar(kernel, name, T, a)
    return convert(T, store_value(T, a))
end

# A Hermitian update keeps its diagonal real. In paired updates the second
# product uses conj(α), so only β has to be real. The pullback's β scales
# the input cotangent, which may be complex.
@inline function scalar_role(kernel::Symbol, name::Symbol, ::Type{T}) where {T}
    if kernel in (:herk!, :herkw!, :hecong!, :pocong!) ||
       (kernel in (:her2k!, :he2cong!) && name === :β) ||
       (kernel in (:her!, :herk_pullback!) && name === :α) ||
       (kernel === :rot! && name === :c)
        return real(T)
    end
    return T
end

@inline product_scalar(kernel::Symbol, name::Symbol, T::Type, value::Number) =
    convert_scalar(kernel, name, scalar_role(kernel, name, T), value)

# Shared symmetric/Hermitian drivers carry the real-only role in their flag.
# Using that flag keeps each scalar concrete through the packed kernels.
@inline product_scalar(kernel::Symbol, name::Symbol, T::Type, value::Number, real_only::Val) =
    convert_scalar(kernel, name, real_only === Val(true) ? real(T) : T, value)

@noinline throw_dropped_components(kernel::Symbol, name::Symbol, ::Type{T}, a) where {T} =
    throw(ArgumentError("$kernel: $name = $a has components that the compute type $T " *
                        "cannot hold"))

@noinline throw_complex_scalar(kernel::Symbol, name::Symbol, ::Type{T}, a) where {T} =
    throw(ArgumentError("$kernel: $name = $a cannot be converted to the required real scalar type $T"))

"""
    solve_supported(T) -> Bool
    norm_supported(T) -> Bool
    rotg_supported(T) -> Bool
    rounding_store(T, S) -> Bool

The support of each kernel family by element type, one predicate per family,
so that a new element type enables one family at a time: the triangular
solves `trsv!` and `trsm!` need floating-point components of the compute type
`T` (`throw_solve_type` otherwise); `nrm2` needs floating-point, integer or
rational components of its element type `T`, whose square root is an
`AbstractFloat` result type that the kernel scales by its constants (the
test precedes the result type, whose square root a type without
floating-point components need not define); `rotg` needs floating-point
components of its type; and a store of results of type `T` into an output
of element type `S` that does not contain `T` is allowed when both have
floating-point components, between which the store only rounds
(`check_result_type`).
"""
solve_supported(::Type{T}) where {T} = real(T) <: AbstractFloat
norm_supported(::Type{T}) where {T} = real(T) <: Union{AbstractFloat,Integer,Rational}
rotg_supported(::Type{T}) where {T} = real(T) <: AbstractFloat

"""
    factorization_supported(T) -> Bool

The support of the factorizations `potrf!`, `getrf!` and `geqrf!` and of
the inverses `trtri!` and `potri!` and the solves `potrs!` and `getrs!` by
the compute type `T`: the four BLAS types, `Float16` and `ComplexF16`.

A `Float16` or `ComplexF16` matrix is factored in its own type, in the
stated order of the four BLAS types: every intermediate store, of a panel
and of the composed kernels, rounds to the storage type, and the inner
algorithms of `Blocked` are those that the composed kernels accept for it,
the reference, since the tiled and vectorized algorithms take only the four
BLAS types; a widening inner algorithm is rejected as well. The bounds of
the theory hold with the unit roundoff of `Float16` while the depth times
the unit roundoff stays below one, and the narrow range of `Float16`, up to
`floatmax(Float16) = 65504`, makes an overflow to `Inf` or NaN reachable for
data of moderate size.

With the ForwardDiff extension, a real dual number over these types is
supported too, by every kernel here except `geqrf!`, whose norms `nrm2` does
not compute for duals. A dual matrix is factored with the reference inner
algorithms, in the stated order with the scalar operations of the dual type,
and every data-dependent branch, the pivot tests and the pivot selection by
`iamax`, reads the value of a dual (`branch_value`): the pivots and the
status are those of the values, and the partials follow them. A complex
dual is rejected, as in the solves. Integer and rational types are
rejected, since a factorization needs values outside their storage. A
factorization raises `throw_factorization_type` before any write.
"""
factorization_supported(::Type{T}) where {T} =
    is_blas_type(T) || T <: Union{Float16,ComplexF16}

@noinline throw_factorization_type(kernel::Symbol, T::Type) =
    throw(ArgumentError("$kernel: the compute type $T is not supported; the factorizations " *
                        "take Float16, Float32, Float64 and their complex types"))
rounding_store(::Type{T}, ::Type{S}) where {T,S} =
    real(T) <: AbstractFloat && real(S) <: AbstractFloat

@noinline throw_solve_type(kernel::Symbol, ::Type{T}) where {T} =
    throw(ArgumentError("$kernel: the compute type $T does not have floating-point " *
                        "components"))

"""
    check_output_type(kernel::Symbol, T::Type, y::AbstractArray, name::Symbol = :y)

Raise an `ArgumentError` if the compute type `T` is complex and the output `y`,
the argument `name` of `kernel`, has a real element type, which cannot hold
the result.
"""
function check_output_type(kernel::Symbol, ::Type{T}, y::AbstractArray,
                           name::Symbol=:y) where {T}
    if T <: Complex && !(eltype(y) <: Complex)
        throw(ArgumentError("$kernel: the result has the complex element type $T, " *
                            "but $name has the real element type $(eltype(y))"))
    end
    return nothing
end

"""
    shares_elements(y::AbstractArray) -> Bool

Return whether two elements of the writable array refer to the same storage.
Ranges and axis permutations usually decide this directly. For a selection
within a parent that repeats elements, compare the selected storage locations.
"""
@inline shares_elements(y::AbstractArray) = !isempty(y) && any(repeated_dimensions(y))

# For each dimension of `y`, whether `y` has more than one element along it
# and they are the same elements of memory.
@inline repeated_dimensions(y::Union{Transpose,Adjoint}) =
    ndims(parent(y)) == 1 ? (false, only(repeated_dimensions(parent(y)))) :
                            reverse(repeated_dimensions(parent(y)))
@inline function repeated_dimensions(y::PermutedDimsArray{T,N,P}) where {T,N,P}
    repeated = repeated_dimensions(parent(y))
    return ntuple(d -> repeated[P[d]], Val(N))
end
@inline repeated_dimensions(y::AbstractArray) = ntuple(Returns(false), Val(ndims(y)))
@inline function repeated_dimensions(y::Union{Base.ReshapedArray,Base.ReinterpretArray})
    shared = any(repeated_dimensions(parent(y)))
    return ntuple(d -> shared & (size(y, d) > 1), Val(ndims(y)))
end
@inline repeated_dimensions(y::SubArray) = repeated_dimensions(y, repeated_dimensions(parent(y)))
@inline function repeated_dimensions(y::SubArray, p::Tuple)
    # A linear index, or indices beyond the dimensions of the parent.
    if length(p) != length(y.indices)
        shared = any(p) || any(repeats_index, y.indices)
        return ntuple(d -> shared && size(y, d) > 1, Val(ndims(y)))
    end
    return selected_repeats(p, y.indices)
end
@inline selected_repeats(::Tuple{}, ::Tuple{}) = ()
@inline selected_repeats(p::Tuple, indices::Tuple) =
    (index_repeats(first(p), first(indices))...,
     selected_repeats(Base.tail(p), Base.tail(indices))...)
# The dimensions that one index of a view keeps: none for a scalar.
@inline index_repeats(repeated::Bool, i) = ()
@inline function index_repeats(repeated::Bool, i::AbstractArray{<:Any,N}) where {N}
    shared = repeated || repeats_index(i)
    return ntuple(d -> shared && size(i, d) > 1, Val(N))
end
@inline repeats_index(i) = false
@inline repeats_index(i::AbstractRange) = false
function repeats_index(indices::AbstractArray)
    if indices isa AbstractVector{<:Integer}
        length(indices) < 2 && return false
        start = firstindex(indices)
        descending = indices[start + 1] < indices[start]
        for i in (start + 1):lastindex(indices)
            previous, current = indices[i - 1], indices[i]
            current == previous && return true
            if (current < previous) != descending
                if indices isa AbstractVector{<:Base.BitInteger} && length(indices) >= 64
                    return repeats_in_windows(indices)
                end
                break
            end
            i == lastindex(indices) && return false
        end
    end
    return repeats_in_pairs(indices)
end

# The repeat search of an index vector that is not monotone. Its scratch is
# `W` words on the stack of the call, so views can share an index vector:
# 4 KiB for a short vector and 32 KiB otherwise. A pass over the indices
# holds either a bitmap of 64 values per word or a table of `W ÷ 4` values.
repeats_in_windows(indices::AbstractVector{<:Base.BitInteger}) =
    length(indices) <= 1024 ? repeats_in_windows(indices, Val(512)) :
    repeats_in_windows(indices, Val(4096))

# Track `64W` consecutive index values per pass in a bitmap. A dense
# permutation fits in one or a few windows. A window that holds fewer
# indices than a pass of the table would take marks sparse indices, which
# `repeats_in_table` finishes.
@noinline function repeats_in_windows(indices::AbstractVector{T},
                                      ::Val{W}) where {T<:Base.BitInteger,W}
    buffer = Ref{NTuple{W,UInt64}}()
    first_value, last_value = extrema(indices)
    GC.@preserve buffer begin
        bitmap = Ptr{UInt64}(pointer_from_objref(buffer))
        while true
            # Clear the words that the remaining values can reach.
            reach = unsigned(last_value - first_value) >> 6
            for i in 1:(reach < W ? Int(reach) + 1 : W)
                unsafe_store!(bitmap, zero(UInt64), i)
            end
            next_value = typemax(T)
            inside = 0
            beyond = 0
            for x in indices
                x < first_value && continue
                distance = unsigned(x - first_value)
                if distance < 64W
                    i = Int(distance >> 6) + 1
                    bit = UInt64(1) << (distance & 63)
                    old = unsafe_load(bitmap, i)
                    old & bit != 0 && return true
                    unsafe_store!(bitmap, old | bit, i)
                    inside += 1
                else
                    beyond += 1
                    next_value = min(next_value, x)
                end
            end
            beyond == 0 && return false
            first_value = next_value
            if sizeof(T) <= 8 && 4inside < W
                return repeats_in_table(bitmap, W, indices, first_value, beyond)
            end
        end
    end
end

# The indices from `lower` on, `count` of them, in `4count / W` passes,
# whatever the spread of the values: a pass takes the values of one hash
# class and stores them in an open-addressing table in the scratch, so equal
# values meet in one pass. A class that overfills the table, which needs
# values chosen against the hash, falls back to comparing all pairs.
@inline function index_hash(x::Base.BitInteger)
    h = x % UInt64
    h = (h ⊻ (h >> 33)) * 0xff51afd7ed558ccd
    h = (h ⊻ (h >> 33)) * 0xc4ceb9fe1a85ec53
    return h ⊻ (h >> 33)
end
function repeats_in_table(table::Ptr{UInt64}, words::Int, indices::AbstractVector{T},
                          lower::T, count::Int) where {T<:Base.BitInteger}
    # A short vector takes a table of at least four slots per value.
    slots = min(words, max(64, nextpow(2, 4count)))
    passes = UInt64(cld(4count, words))
    # An empty slot holds this key; the value with this key is counted apart.
    empty = typemax(UInt64)
    for pass in zero(UInt64):(passes - one(UInt64))
        for i in 1:slots
            unsafe_store!(table, empty, i)
        end
        stored = 0
        seen_empty = false
        for x in indices
            x < lower && continue
            h = index_hash(x)
            ((h >> 32) * passes) >> 32 == pass || continue
            key = x % UInt64
            if key == empty
                seen_empty && return true
                seen_empty = true
                continue
            end
            i = Int(h & UInt64(slots - 1)) + 1
            while true
                old = unsafe_load(table, i)
                old == key && return true
                old == empty && break
                i = i == slots ? 1 : i + 1
            end
            stored += 1
            4stored > 3slots && return repeats_in_pairs(indices)
            unsafe_store!(table, key, i)
        end
    end
    return false
end
function repeats_in_pairs(indices::AbstractArray)
    for j in 2:length(indices), i in 1:(j - 1)
        indices[i] == indices[j] && return true
    end
    return false
end

# A reshape mixes the original axes. Resolve the selected linear indices
# back to the backing array when a view might have skipped the repeated rows.
storage_index(a, i, byte) = (i, byte)
storage_index(a::Base.ReshapedArray, i, byte) = storage_index(parent(a), i, byte)
function storage_index(a::SubArray, i, byte)
    coords = Tuple(CartesianIndices(a)[i])
    indices = Base.reindex(parentindices(a), coords)
    return storage_index(parent(a), LinearIndices(parent(a))[indices...], byte)
end
function storage_index(a::Union{Transpose,Adjoint}, i, byte)
    row, col = Tuple(CartesianIndices(a)[i])
    p = parent(a)
    return storage_index(p, ndims(p) == 1 ? col : LinearIndices(p)[col, row], byte)
end
function storage_index(a::PermutedDimsArray{T,N,P,Q}, i, byte) where {T,N,P,Q}
    coords = Tuple(CartesianIndices(a)[i])
    return storage_index(parent(a), LinearIndices(parent(a))[ntuple(d -> coords[Q[d]], Val(N))...], byte)
end
function storage_index(a::Base.ReinterpretArray, i, byte)
    p = parent(a)
    offset = (i - 1) * sizeof(eltype(a)) + byte
    j, inner = divrem(offset, sizeof(eltype(p)))
    return storage_index(p, j + 1, inner)
end
may_split_storage(a) = false
may_split_storage(a::Base.ReinterpretArray) = true
may_split_storage(a::Union{SubArray,Base.ReshapedArray,Transpose,Adjoint,PermutedDimsArray}) =
    may_split_storage(parent(a))
shares_elements(y::Union{Transpose,Adjoint,PermutedDimsArray,Base.ReshapedArray}) =
    shares_elements(parent(y))
@inline function shares_elements(y::Base.ReinterpretArray{T,N,S}) where {T,N,S}
    # Equal-width elements cover exactly the bytes selected by the parent.
    sizeof(T) == sizeof(S) && return shares_elements(parent(y))
    return length(y) > 1 && any(repeated_dimensions(parent(y)))
end
function shares_elements(y::SubArray)
    isempty(y) && return false
    parent_repeats = repeated_dimensions(parent(y))
    any(repeated_dimensions(y, parent_repeats)) || return false
    any(parent_repeats) || return true
    # Exact selection can discard every duplicate in the parent.
    for j in 2:length(y), i in 1:(j - 1)
        if may_split_storage(y)
            for u in 0:(sizeof(eltype(y)) - 1), v in 0:(sizeof(eltype(y)) - 1)
                storage_index(y, i, u) == storage_index(y, j, v) && return true
            end
        elseif storage_index(y, i, 0) == storage_index(y, j, 0)
            return true
        end
    end
    return false
end
@inline repeats_index(r::Union{StepRangeLen,LinRange}) = length(r) > 1 && iszero(step(r))

"""
    check_written(kernel::Symbol, arrays...)

Raise an `ArgumentError` if elements of an array that the kernel writes
share memory ([`shares_elements`](@ref)), as in a view with the step 0. The
kernels write the elements of an output in an order that depends on the
algorithm and the layout, and read some of them back, so that such a call
has no result to define; the BLAS rejects a zero increment likewise. An
array that the kernel only reads may be such a view. A range, or a view,
reshape or transpose of one, has no elements to write and raises an
`ArgumentError` as well, before the first store.
"""
@inline function check_written(kernel::Symbol, arrays::AbstractArray...)
    foreach(y -> read_only(y) && throw_read_only(kernel), arrays)
    foreach(y -> shares_elements(y) && throw_shared_elements(kernel), arrays)
    return nothing
end
# Whether the type of `y` shows that it cannot be written: resolved at compile
# time. Other arrays without `setindex!` raise the error of Base at a store.
@inline read_only(y::AbstractArray) = false
@inline read_only(y::AbstractRange) = true
@inline read_only(y::Union{SubArray,Base.ReshapedArray,Base.ReinterpretArray,Transpose,
                           Adjoint,PermutedDimsArray}) = read_only(parent(y))
@noinline throw_read_only(kernel::Symbol) =
    throw(ArgumentError("$kernel: an array that the call writes is a range, which " *
                        "cannot be written; pass a copy (`collect`)"))
@noinline throw_shared_elements(kernel::Symbol) =
    throw(ArgumentError("$kernel: elements of an array that the call writes share " *
                        "memory, as in a view with the step 0"))

"""
    check_result_type(kernel::Symbol, T::Type, y::AbstractArray, name::Symbol = :y)

Raise an `ArgumentError` unless the output `y` of an arithmetic kernel can
hold its results, values of the compute type `T`: `check_output_type`, and
the element type `S` of `y` must contain `T` (`promote_type(T, S) == S`)
unless both have floating-point components, between which a store only
rounds. Boolean compute types are rejected because sums and differences of
Boolean values produce integers. An integer, `Bool` or `Rational` output for floating-point data, or
an `Int8` output for `Int` data, would otherwise raise an `InexactError`
after some elements have been written. An output whose elements share
memory is rejected as well (`check_written`).
"""
function check_result_type(kernel::Symbol, ::Type{T}, y::AbstractArray,
                           name::Symbol=:y) where {T}
    check_output_type(kernel, T, y, name)
    check_written(kernel, y)
    S = eltype(y)
    real(T) === Bool && throw_result_type(kernel, T <: Complex ? Complex{Int} : Int, S, name)
    (promote_type(storage_of(T), S) === S || rounding_store(T, S)) ||
        throw_result_type(kernel, T, S, name)
    return nothing
end

@noinline function throw_result_type(kernel::Symbol, ::Type{T}, ::Type{S},
                                     name::Symbol) where {T,S}
    throw(ArgumentError("$kernel: the result has the element type $T, which $name of " *
                        "element type $S cannot hold"))
end

"""
    scale_output!(alg, y::AbstractVector, β, n)

The quick path of a product whose other term vanishes: set `y = β*y` for `y`
of length `n`, by the `fill_kernel!` and `scal_kernel!` of
`quick_algorithm(alg)`: the loop of `alg` (`loop_algorithm`), or
`Widened{F}(Reference())` for a widening algorithm over `Vectorized` or
`Streaming`. With
`β == 0` the elements are set to zero without being read, so NaN or
uninitialized values in `y` do not propagate; with `β == 1`, `y` is not
written. `β` is the converted scalar of the entry point.
"""
function scale_output!(alg::Algorithm, y::AbstractVector, β::Number, n::Int)
    loop = quick_algorithm(alg)
    if exact_zero(β)
        fill_kernel!(loop, layout(y), zero(eltype(y)), y, n)
    elseif !exact_one(β)
        scal_kernel!(loop, layout(y), β, y, n)
    end
    return nothing
end

"""
    check_vectorized_length(kernel::Symbol, n::Int)

Raise an `ArgumentError` for a length `n` above `typemax(Int) ÷ 2`. The
vectorized loops compare `i + U W - 1` with `n`; below this length these sums
cannot overflow. `nrm2` bounds its block span before multiplying the number
of iterations by the step size.
No array in memory comes near it; a lazy generic vector can.
"""
function check_vectorized_length(kernel::Symbol, n::Int)
    n <= typemax(Int) ÷ 2 && return nothing
    throw_vectorized_length(kernel, n)
end

@noinline throw_vectorized_length(kernel::Symbol, n::Int) =
    throw(ArgumentError("$kernel: this algorithm supports lengths up to " *
                        "$(typemax(Int) ÷ 2), got $n"))

"""
    check_vectorized(kernel::Symbol, arrays...)
    check_vectorized(kernel::Symbol, S, arrays...)

Raise an `ArgumentError` unless all arrays have the same element type among
the four BLAS types, as `Vectorized` requires. A union of these types, such as
`Union{Float32,Float64}`, is not one of them. With the compute type `S` of a
widening algorithm, the element type may also be `Float16` or `ComplexF16`,
or a BLAS type narrower than `S`, with the same real or complex structure as
`S`, which is a BLAS type: the loads convert the elements to `S`; and
`Core.BFloat16` with `S` Float32 only, whose stores round once from it
(`store_lanes`).
"""
function check_vectorized(kernel::Symbol, arrays::AbstractArray...)
    T = eltype(first(arrays))
    (T <: BlasFloat && isconcretetype(T) && all(a -> eltype(a) === T, arrays)) &&
        return nothing
    return throw_vectorized_type(kernel, arrays...)
end
function vectorized_supported(::Type{S}, arrays::AbstractArray...) where {S}
    T = eltype(first(arrays))
    return (T <: Union{Float16,ComplexF16,BlasFloat} && isconcretetype(T) &&
            S <: BlasFloat && isconcretetype(S) && (T <: Complex) == (S <: Complex) &&
            all(a -> eltype(a) === T, arrays)) ||
           (T === Core.BFloat16 && S === Float32 && all(a -> eltype(a) === T, arrays))
end
function check_vectorized(kernel::Symbol, ::Type{S}, arrays::AbstractArray...) where {S}
    vectorized_supported(S, arrays...) && return nothing
    return throw_vectorized_type(kernel, S, arrays...)
end

"""
    check_tiled(kernel::Symbol, S, arrays...)

Raise an `ArgumentError` unless the arrays of a widened tiled matrix product
(`gemm!`, `symm!`, `hemm!` and the rank-k products) computed in `S` are those
of `check_vectorized` with the
compute type, except that any of them may have the element type `S` itself.
The packers and the converted panels convert each array from its own element
type, and a store into an array of type `S` does not round. The pullbacks
keep their intermediates in `S` this way.
"""
function check_tiled(kernel::Symbol, ::Type{S}, arrays::AbstractArray...) where {S}
    tiled_supported(S, arrays...) && return nothing
    return throw_tiled_type(kernel, S, arrays...)
end
function tiled_supported(::Type{S}, arrays::AbstractArray...) where {S}
    T = stored_eltype(S, arrays...)
    return all(a -> eltype(a) === T || eltype(a) === S, arrays) &&
           vectorized_supported(S, NoElements{T}())
end
# The element type of the first array not of the compute type `S`, or `S`.
@inline stored_eltype(::Type{S}) where {S} = S
@inline stored_eltype(::Type{S}, a::AbstractArray, rest::AbstractArray...) where {S} =
    eltype(a) === S ? stored_eltype(S, rest...) : eltype(a)

@noinline function throw_tiled_type(kernel::Symbol, S::Type, arrays::AbstractArray...)
    throw(ArgumentError("$kernel: this widened algorithm needs arrays of one element type " *
                        "among Float16, Float32, Float64 and their complex types, computed " *
                        "in a BLAS type of the same structure, or BFloat16 computed in " *
                        "Float32, with any array of the compute type, got " *
                        join(map(a -> string(eltype(a)), arrays), ", ") *
                        " computed in $S"))
end

@noinline function throw_vectorized_type(kernel::Symbol, arrays::AbstractArray...)
    throw(ArgumentError("$kernel: this algorithm needs arrays of one element type among " *
                        "Float32, Float64, ComplexF32 and ComplexF64, got " *
                        join(map(a -> string(eltype(a)), arrays), ", ")))
end
@noinline function throw_vectorized_type(kernel::Symbol, S::Type, arrays::AbstractArray...)
    throw(ArgumentError("$kernel: this widened algorithm needs arrays of one element type " *
                        "among Float16, Float32, Float64 and their complex types, computed " *
                        "in a BLAS type of the same structure, or BFloat16 computed in " *
                        "Float32, got " *
                        join(map(a -> string(eltype(a)), arrays), ", ") *
                        " computed in $S"))
end

@noinline throw_norm_type(kernel::Symbol, T::Type) =
    throw(ArgumentError("$kernel: the elements must have floating-point, integer or " *
                        "rational components, got $T"))
