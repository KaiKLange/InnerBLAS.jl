# The convenience layer of tuned parameters (doc/design.md, section
# 10): the profile of `measure_gemm_profile` for the code that runs, measured
# once per process, and the algorithm `Tuned()` that the entry points of the
# level 3 kernels replace by the algorithm of that profile.
#
# The kernels never see `Tuned`: an entry point resolves it to an ordinary
# algorithm and calls itself with that algorithm, so the kernels keep no state
# and detect nothing. Every profile has `kc = PROFILE_KC`, the `kc` of the
# default, so a call with `Tuned()` gives the bits of the default call on every
# machine; only the speed depends on the measurement.

"""
    Tuned() <: Algorithm

The algorithm of the profile of `gemm!` measured on the host, for `gemm!`,
`symm!`, `hemm!`, `gemmt!`, `syrk!`, `herk!`, `syr2k!`, `her2k!`, `trsm!`,
`trmm!`, `potrs!`, `getrs!`, `sycong!`, `hecong!` and their workspace sizes,
also as the inner algorithm of a [`Split`](@ref) congruence: the entry point
replaces it by the [`BySize`](@ref) algorithm of [`tuned_profile`](@ref)`(T)`,
or for `trsm!`, `potrs!` and `getrs!` by its [`Sided`](@ref) algorithm
`trsm`, for arrays of one BLAS
element type `T`, and by [`Reference`](@ref) otherwise, and calls itself with
that algorithm; as the algorithm of a side of a `Sided` algorithm of
`trsm!`, it stands for that algorithm on that side. The results are the bits
of the default call: every profile changes the speed only.

The first call in a process measures the profile; each kernel can also compile
on its first call with the selected algorithm. Later calls reuse the profile.
Flags are parsed before dynamic dispatch, so the selected kernel compiles only
for the requested flags. Profile measurement has its own compilation
cost. An explicit algorithm with run-time character flags can instead compile
all four real or nine complex pairs at once; matrix wrappers defer unused pairs.
The resolved algorithms are boxed once and reused. Dynamic dispatch can still
allocate scalar arguments or return values.
Code that must not allocate, such as a loop of small calls on several threads,
fetches the algorithm once, `alg = tuned_profile(T).bysize` (`.trsm` for
`trsm!`), and passes it across a function barrier to a worker specialized on
its concrete type. Warm each kernel and flag combination before timing.
Supported inner roles of [`Blocked`](@ref), including inverse panels, also
resolve `Tuned()` at entry. Other kernels do not accept it directly. The
precompile workload holds default tiles and does not run profile measurement.
[`Fast`](@ref)`(Tuned())` runs the selections and routes of `Fast()` with
this profile in place of the default tiles, for these kernels and the Fast
compositions and factorizations that compose them; `Fast(tuned_profile(T))`
is the same policy with the profile as a concrete value, for code that
passes it across a function barrier.
"""
struct Tuned <: Algorithm end

side_algorithm(::Tuned) = true

"""
    tuned_profile(T) -> GemmProfile

The [`GemmProfile`](@ref) of [`measure_gemm_profile`](@ref)`(T)` for the code
that runs, measured on the first call for `T` in the process and returned
again by every later call, from any thread; concurrent first calls wait for
one measurement. The measurement times the tiles of [`GEMM_TILES`](@ref) for
every register file on the calling thread; work on other threads of the same
core during it can change the choice, which changes the speed only. The value
is not saved in the package image, so a process that loads a code variant for
another CPU measures that variant, and each process of a cluster of different
machines measures its own; the profiles differ in speed only. Loading the
package measures nothing: a program that does not use the profile pays
nothing for it. A program that wants the measurement and the compilation of
the kernels for its tile done before timing obtains the profile at startup,
then calls each required kernel and flag combination with that profile.
A failed or interrupted measurement can be retried by the next call. For an
element type other than the four BLAS types, the profile of
[`Reference`](@ref).
"""
tuned_profile(::Type{T}) where {T} = GemmProfile(:measured, Reference(), Reference())
# OncePerProcess resets the slot for each process; a failed measurement leaves
# the slot empty, so the next caller can retry. Only calls that find the slot
# empty take the lock: the release store of `profile` publishes `bysize` and
# `trsm`, which a call that reads a stored profile with acquire then sees.
mutable struct ProfileSlot
    const lock::ReentrantLock
    @atomic profile::Union{Nothing,GemmProfile}
    bysize::Any
    trsm::Any
end
ProfileSlot() = ProfileSlot(ReentrantLock(), nothing, nothing, nothing)
function cached_profile!(measure, slot::ProfileSlot)
    profile = @atomic :acquire slot.profile
    profile === nothing || return profile::GemmProfile
    lock(slot.lock)
    try
        # Another caller may have filled the slot while this caller waited.
        profile = @atomic :acquire slot.profile
        if profile === nothing
            profile = measure()::GemmProfile
            # Store the large isbits algorithms in boxes once, at setup. Field
            # extraction from an abstract GemmProfile would box on every call.
            slot.bysize = profile.bysize
            slot.trsm = profile.trsm
            @atomic :release slot.profile = profile
        end
        return profile::GemmProfile
    finally
        unlock(slot.lock)
    end
end
const TUNED_PROFILES =
    (f32=Base.OncePerProcess{ProfileSlot}(ProfileSlot),
     f64=Base.OncePerProcess{ProfileSlot}(ProfileSlot),
     c32=Base.OncePerProcess{ProfileSlot}(ProfileSlot),
     c64=Base.OncePerProcess{ProfileSlot}(ProfileSlot))
for (T, field) in ((Float32, :f32), (Float64, :f64), (ComplexF32, :c32), (ComplexF64, :c64))
    @eval begin
        tuned_profile(::Type{$T}) =
            cached_profile!(() -> first(measure_gemm_profile($T)), TUNED_PROFILES.$field())
        function tuned_cached_algorithm(::Type{$T}, ::Val{which}) where {which}
            slot = TUNED_PROFILES.$field()
            cached_profile!(() -> first(measure_gemm_profile($T)), slot)
            return getfield(slot, which)
        end
    end
end

# The algorithm that `Tuned()` stands for with arrays of these element types:
# that of the profile for one BLAS type, and the reference kernel otherwise,
# which is the default of mixed or other types.
function tuned_algorithm(arrays::AbstractArray...)
    T = eltype(first(arrays))
    (is_blas_type(T) && all(a -> eltype(a) === T, arrays)) || return Reference()
    return tuned_cached_algorithm(T, Val(:bysize))
end
tuned_algorithm(::Type{T}) where {T} = is_blas_type(T) ? tuned_cached_algorithm(T, Val(:bysize)) : Reference()

# Flags are parsed by the ordinary public methods before reaching these
# overloads. Cheap validation precedes any host measurement.
function gemm_checked!(fa::OpFlag, fb::OpFlag, α::Number, A::AbstractMatrix,
                       B::AbstractMatrix, β::Number, C::AbstractMatrix,
                       ws::Union{Workspace,Nothing}, ::Tuned)
    gemm_entry(fa, fb, α, A, B, β, C, nothing)
    ws === nothing || check_workspace(:gemm!, ws, 0)
    return gemm_checked!(fa, fb, α, A, B, β, C, ws, tuned_algorithm(A, B, C))
end
function gemmt_checked!(uplo::UpLo, fa::OpFlag, fb::OpFlag, α::Number, A::AbstractMatrix,
                        B::AbstractMatrix, β::Number, C::AbstractMatrix,
                        ws::Union{Workspace,Nothing}, ::Tuned)
    gemmt_entry(fa, fb, α, A, B, β, C, nothing)
    ws === nothing || check_workspace(:gemmt!, ws, 0)
    return gemmt_checked!(uplo, fa, fb, α, A, B, β, C, ws, tuned_algorithm(A, B, C))
end
function rank_2k!(kernel::Symbol, herm::Val, uplo::UpLo, fa::OpFlag, α::Number,
                  A::AbstractMatrix, B::AbstractMatrix, β::Number, C::AbstractMatrix,
                  ws::Union{Workspace,Nothing}, ::Tuned)
    rank_2k_entry(kernel, herm, fa, α, A, B, β, C, nothing)
    ws === nothing || check_workspace(kernel, ws, 0)
    return rank_2k!(kernel, herm, uplo, fa, α, A, B, β, C, ws, tuned_algorithm(A, B, C))
end
function rank_k!(kernel::Symbol, herm::Val, uplo::UpLo, fa::OpFlag, α::Number,
                 A::AbstractMatrix, β::Number, C::AbstractMatrix,
                 ws::Union{Workspace,Nothing}, ::Tuned)
    rank_k_entry(kernel, herm, fa, α, A, β, C, nothing)
    ws === nothing || check_workspace(kernel, ws, 0)
    return rank_k!(kernel, herm, uplo, fa, α, A, β, C, ws, tuned_algorithm(A, C))
end

# trsm! takes the `Sided` algorithm of the profile.
function tuned_trsm(A::AbstractMatrix, B::AbstractMatrix)
    T = eltype(A)
    (is_blas_type(T) && eltype(B) === T) || return Reference()
    return tuned_cached_algorithm(T, Val(:trsm))
end
tuned_trsm(::Type{T}) where {T} = is_blas_type(T) ? tuned_cached_algorithm(T, Val(:trsm)) : Reference()

function trsm_checked!(side::Union{Bool,Val{true},Val{false}}, upper::Bool, fa::OpFlag,
                       unit::Bool, α::Number, A::AbstractMatrix, B::AbstractMatrix,
                       ws::Union{Workspace,Nothing}, ::Tuned)
    left = side isa Bool ? side : side === Val(true)
    trsm_entry(left, α, A, B, nothing)
    ws === nothing || check_workspace(:trsm!, ws, 0)
    return trsm_checked!(side, upper, fa, unit, α, A, B, ws, tuned_trsm(A, B))
end

function gemm_workspace_size(::Type{T}, m::Integer, n::Integer, k::Integer,
                             ::Tuned) where {T}
    (m >= 0 && n >= 0 && k >= 0) || throw_gemm_workspace_dims(m, n, k)
    return gemm_workspace_size(T, m, n, k, tuned_algorithm(T))
end
function syrk_workspace_size(::Type{T}, n::Integer, k::Integer, ::Tuned) where {T}
    (n >= 0 && k >= 0) || throw_rank_k_workspace_dims(n, k)
    return syrk_workspace_size(T, n, k, tuned_algorithm(T))
end
function gemmt_workspace_size(::Type{T}, n::Integer, k::Integer, ::Tuned) where {T}
    (n >= 0 && k >= 0) || throw_gemmt_workspace_dims(n, k)
    return gemmt_workspace_size(T, n, k, tuned_algorithm(T))
end
function trsm_workspace_size(::Type{T}, side::AbstractChar, m::Integer, n::Integer,
                             ::Tuned) where {T}
    left = side_flag(side)
    (m >= 0 && n >= 0) || throw_trsm_workspace_dims(side, m, n)
    return trsm_workspace_size(T, side, m, n, tuned_trsm(T))
end

# trmm! takes the `BySize` algorithm of the profile: its tile and packed
# blocks, with the inner products of the default.
function trmm_checked!(side::Union{Bool,Val{true},Val{false}}, upper::Bool, fa::OpFlag,
                       unit::Bool, α::Number, A::AbstractMatrix, B::AbstractMatrix,
                       ws::Union{Workspace,Nothing}, ::Tuned)
    left = side isa Bool ? side : side === Val(true)
    check_arrays(:trmm!, A, B)
    check_trmm_dims(left, A, B)
    ws === nothing || check_workspace(:trmm!, ws, 0)
    return trmm_checked!(side, upper, fa, unit, α, A, B, ws, tuned_algorithm(A, B))
end
function trmm_workspace_size(::Type{T}, side::AbstractChar, m::Integer, n::Integer,
                             ::Tuned) where {T}
    side_flag(side)
    (m >= 0 && n >= 0) || throw_trmm_workspace_dims(side, m, n)
    return trmm_workspace_size(T, side, m, n, tuned_algorithm(T))
end

# The default algorithm of a kernel that `Tuned` stands for, which gives its
# bits.
tuned_default(::typeof(trsm!), ::Type{T}) where {T} = default_trsm(T)
tuned_default(::typeof(trmm!), ::Type{T}) where {T} = default_triangular(T)
tuned_default(::Any, ::Type{T}) where {T} = default_gemm(T)

# Measurement does not alter kc. Bounds also cover the Reference fallback for
# mixed array types, which a compute type alone cannot distinguish.
for f in (gemm!, gemmt!, syrk!, herk!, syr2k!, her2k!, trsm!, trmm!)
    @eval function rounding_depth(f::typeof($f), ::Tuned, ::Type{T},
                                  dims::Integer...) where {T<:Number}
        alg = tuned_default(f, T)
        return max(rounding_depth(f, alg, T, dims...),
                   rounding_depth(f, Reference(), T, dims...))
    end
    @eval function underflow_weight(f::typeof($f), ::Tuned, ::Type{T}, α::Number,
                                    dims::Integer...) where {T<:Number}
        alg = tuned_default(f, T)
        return max(underflow_weight(f, alg, T, α, dims...),
                   underflow_weight(f, Reference(), T, α, dims...))
    end
end
