# The convenience layer of tuned parameters (implementation plan, section
# 3.10): the profile of `measure_gemm_profile` for the code that runs, measured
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
`syrk!`, `herk!`, `trsm!` and their workspace sizes: the entry point replaces
it by the [`BySize`](@ref) algorithm of [`tuned_profile`](@ref)`(T)`, or for
`trsm!` by its [`Sided`](@ref) algorithm `trsm`, for arrays of one BLAS
element type `T`, and by [`Reference`](@ref) otherwise, and calls itself with
that algorithm; as the algorithm of a side of a `Sided` algorithm of
`trsm!`, it stands for that algorithm on that side. The results are the bits
of the default call: every profile changes the speed only.

The first call in a process measures the profile, about a second per element
type, and the first call of each kernel with its algorithm compiles that
kernel, a few seconds; later calls take the time of the kernel. The algorithm
of the profile is known only when the call runs, so each call dispatches on
it at run time: on a Xeon W-2145 that added 80 ns and 160 bytes of
allocation to a call of `gemm!`, where the kernels allocate nothing. Code
that must not allocate, such as a loop of small calls on several threads,
fetches the algorithm once, `alg = tuned_profile(T).bysize` (`.trsm` for
`trsm!`), and passes it to every call. Other kernels do not accept `Tuned()`; it is not in the
precompile workload, whose package image holds the default tiles only.
"""
struct Tuned <: Algorithm end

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
the kernels for its tile done before the first timed call makes one call at
startup, in each process. For an element type other than the four BLAS types,
the profile of [`Reference`](@ref).
"""
tuned_profile(::Type{T}) where {T} = GemmProfile(:measured, Reference(), Reference())
tuned_profile(::Type{Float32}) = TUNED_PROFILES.f32()
tuned_profile(::Type{Float64}) = TUNED_PROFILES.f64()
tuned_profile(::Type{ComplexF32}) = TUNED_PROFILES.c32()
tuned_profile(::Type{ComplexF64}) = TUNED_PROFILES.c64()

const TUNED_PROFILES =
    (f32=Base.OncePerProcess{GemmProfile}(() -> first(measure_gemm_profile(Float32))),
     f64=Base.OncePerProcess{GemmProfile}(() -> first(measure_gemm_profile(Float64))),
     c32=Base.OncePerProcess{GemmProfile}(() -> first(measure_gemm_profile(ComplexF32))),
     c64=Base.OncePerProcess{GemmProfile}(() -> first(measure_gemm_profile(ComplexF64))))

# The algorithm that `Tuned()` stands for with arrays of these element types:
# that of the profile for one BLAS type, and the reference kernel otherwise,
# which is the default of mixed or other types.
function tuned_algorithm(arrays::AbstractArray...)
    T = eltype(first(arrays))
    (T <: BlasFloat && all(a -> eltype(a) === T, arrays)) || return Reference()
    return tuned_profile(T).bysize
end
tuned_algorithm(::Type{T}) where {T} = T <: BlasFloat ? tuned_profile(T).bysize : Reference()

gemm!(transA::AbstractChar, transB::AbstractChar, α::Number, A::AbstractMatrix,
      B::AbstractMatrix, β::Number, C::AbstractMatrix, ::Tuned) =
    gemm!(transA, transB, α, A, B, β, C, tuned_algorithm(A, B, C))
gemm!(transA::AbstractChar, transB::AbstractChar, α::Number, A::AbstractMatrix,
      B::AbstractMatrix, β::Number, C::AbstractMatrix, ws::Workspace, ::Tuned) =
    gemm!(transA, transB, α, A, B, β, C, ws, tuned_algorithm(A, B, C))
gemm!(α::Number, opA::AbstractMatrix, opB::AbstractMatrix, β::Number, C::AbstractMatrix,
      ::Tuned) = gemm!(α, opA, opB, β, C, tuned_algorithm(opA, opB, C))
gemm!(α::Number, opA::AbstractMatrix, opB::AbstractMatrix, β::Number, C::AbstractMatrix,
      ws::Workspace, ::Tuned) = gemm!(α, opA, opB, β, C, ws, tuned_algorithm(opA, opB, C))

syrk!(uplo::AbstractChar, trans::AbstractChar, α::Number, A::AbstractMatrix, β::Number,
      C::AbstractMatrix, ::Tuned) = syrk!(uplo, trans, α, A, β, C, tuned_algorithm(A, C))
syrk!(uplo::AbstractChar, trans::AbstractChar, α::Number, A::AbstractMatrix, β::Number,
      C::AbstractMatrix, ws::Workspace, ::Tuned) =
    syrk!(uplo, trans, α, A, β, C, ws, tuned_algorithm(A, C))
herk!(uplo::AbstractChar, trans::AbstractChar, α::Number, A::AbstractMatrix, β::Number,
      C::AbstractMatrix, ::Tuned) = herk!(uplo, trans, α, A, β, C, tuned_algorithm(A, C))
herk!(uplo::AbstractChar, trans::AbstractChar, α::Number, A::AbstractMatrix, β::Number,
      C::AbstractMatrix, ws::Workspace, ::Tuned) =
    herk!(uplo, trans, α, A, β, C, ws, tuned_algorithm(A, C))

# trsm! takes the `Sided` algorithm of the profile.
function tuned_trsm(A::AbstractMatrix, B::AbstractMatrix)
    T = eltype(A)
    (T <: BlasFloat && eltype(B) === T) || return Reference()
    return tuned_profile(T).trsm
end
tuned_trsm(::Type{T}) where {T} = T <: BlasFloat ? tuned_profile(T).trsm : Reference()

trsm!(side::AbstractChar, uplo::AbstractChar, transA::AbstractChar, diag::AbstractChar,
      α::Number, A::AbstractMatrix, B::AbstractMatrix, ::Tuned) =
    trsm!(side, uplo, transA, diag, α, A, B, tuned_trsm(A, B))
trsm!(side::AbstractChar, uplo::AbstractChar, transA::AbstractChar, diag::AbstractChar,
      α::Number, A::AbstractMatrix, B::AbstractMatrix, ws::Workspace, ::Tuned) =
    trsm!(side, uplo, transA, diag, α, A, B, ws, tuned_trsm(A, B))

# `Tuned` as the algorithm of a side of a `Sided` one.
trsm_checked!(side::Union{Bool,Val{true},Val{false}}, upper::Bool, fa::OpFlag, unit::Bool,
              α::Number, A::AbstractMatrix, B::AbstractMatrix,
              ws::Union{Workspace,Nothing}, ::Tuned) =
    trsm_checked!(side, upper, fa, unit, α, A, B, ws, tuned_trsm(A, B))

gemm_workspace_size(::Type{T}, m::Integer, n::Integer, k::Integer, ::Tuned) where {T} =
    gemm_workspace_size(T, m, n, k, tuned_algorithm(T))
syrk_workspace_size(::Type{T}, n::Integer, k::Integer, ::Tuned) where {T} =
    syrk_workspace_size(T, n, k, tuned_algorithm(T))
trsm_workspace_size(::Type{T}, side::AbstractChar, m::Integer, n::Integer,
                    ::Tuned) where {T} =
    trsm_workspace_size(T, side, m, n, tuned_trsm(T))
