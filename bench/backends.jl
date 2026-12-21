# Backend adapters (bench/README.md, section 2.1). Each adapter gives the
# kernels the same calls, reports its version and configuration, confirms that
# its configuration took effect, and states the rounding depth and underflow
# weight that justify its accuracy bound (section 1.3). Standard library and
# InnerBLAS only, so that the test suite can include it; the MKL, AOCL and BLIS
# backends load MKL.jl, AOCL.jl and BLISBLAS.jl from the benchmark environment
# when they are prepared, and the ArmPL backend forwards to a library path.

using InnerBLAS
using LinearAlgebra

abstract type Backend end

"""
    InnerBLASBackend()
    InnerBLASBackend{M}(profiles)

The InnerBLAS kernels with the algorithms of the mode `M`. Their bounds use
the depth and underflow weight that the kernels report for the algorithm of
each call ([`backend_algorithm`](@ref)):

- `:default` (backend `innerblas`): the default algorithms;
- `:fast` (`innerblas-fast`): `Fast()`, the selections of the explicit Fast
  policy, including the Level 1 and Level 2 selections, and for `gemm!` on
  x86-64 the tile that the process timed (`InnerBLAS.PLAIN_WIDE_TILE`),
  which the configuration states for each type;
- `:plain` (`innerblas-plain`): calls without an algorithm and without a
  workspace, as a program that passes neither makes them: `Fast()` with the
  workspace of the task, and for `gemm!` on x86-64 the tile that the process
  timed (`InnerBLAS.PLAIN_WIDE_TILE`). A composition that has no method
  without a workspace keeps its workspace (`WORKSPACE_OPS`). Its rows state
  `Fast()`, whose bounds they use, and the configuration states the tile of
  each type;
- `:tuned` (`innerblas-tuned`): `Fast(tuned_profile(T))`, the Fast policy
  with the profile measured on the host for each BLAS type `T`, and `Fast()`
  for other types;
- `:profile` (`innerblas-profile`): the same-bits algorithms of
  `tuned_profile(T)` for the kernels that `Tuned()` serves (the `BySize`
  algorithm, or its `Sided` algorithm for `trsm!`, `potrs!` and `getrs!`),
  and the defaults for the others.

`profiles` is a named tuple of the measured profiles by element type
(`type_key`), which [`resolve_backend`](@ref) measures once per process,
before the calibration; for the fast and the plain mode it holds the tile of
`gemm!` that the process chose for each type (`:wide`, `:default`, or `:none`
where no second tile exists), and it is empty for the other modes. The profiles are
fields of the backend, so that every call takes a concrete algorithm without
dynamic dispatch.
"""
struct InnerBLASBackend{M,P<:NamedTuple} <: Backend
    profiles::P
end
InnerBLASBackend{M}(profiles::NamedTuple=(;)) where {M} =
    InnerBLASBackend{M,typeof(profiles)}(profiles)
InnerBLASBackend() = InnerBLASBackend{:default}()

"""
    LibraryBackend <: Backend

A BLAS library behind the `LinearAlgebra.BLAS` wrappers, which forward through
libblastrampoline to one library per process: [`OpenBLASBackend`](@ref),
[`MKLBackend`](@ref), [`AOCLBackend`](@ref), [`ArmPLBackend`](@ref) or
[`BLISBackend`](@ref), with one BLAS thread. The kernels are the same calls for
every library. Their bounds assume classical arithmetic in the input
precision: depth `k + 2` for
a real and `2k + 3` for a complex product with inner dimension `k`
(doc/design.md, section 1), `k` the columns of `gemv!` and the inner dimension of `gemm!`,
`syrk!` or `herk!`, with `k = 1` for `axpy!`, `axpby!`, `scal!`, `ger!`
and `gerc!`, and
`k = 2` for `rot!`, whose outputs are each a sum of two products;
`m` for `asum`, a sum of `m` nonnegative terms (`2n` for complex data), whose
depth is at most `m` in any order; and `4m + 2` for `nrm2` with `m` real
components, the assumption of at most four roundings per component in a
scaled sum of squares, then the square root and the scaling, which the package
test of `nrm2` states as well.
"""
abstract type LibraryBackend <: Backend end

"""
    OpenBLASBackend()

OpenBLAS, the library that Julia loads by default (`OpenBLAS_jll`).
"""
struct OpenBLASBackend <: LibraryBackend end

"""
    MKLBackend()

Intel MKL through MKL.jl, which forwards `LinearAlgebra.BLAS` to MKL when it
loads; only the process of this backend loads it. `bench/compare.jl` starts
every process with `MKL_THREADING_LAYER=SEQUENTIAL`, so MKL starts no threads.
MKL selects its code paths by CPU vendor, and its configuration names the CPU
model. MKL is available on x86 only; on other machines its preparation raises
an error.
"""
struct MKLBackend <: LibraryBackend end

"""
    AOCLBackend()

AMD AOCL-BLAS and AOCL-LAPACK through AOCL.jl, which forwards
`LinearAlgebra.BLAS` and LAPACK to AOCL when it loads; only the process of
this backend loads it. AOCL_jll has Linux x86-64 libraries only; on other
machines its preparation raises an error. `bench/compare.jl` starts every
process with `OMP_NUM_THREADS=1` and `BLIS_NUM_THREADS=1`. AOCL selects its
code paths by CPU model at run time, which `AOCL_ENABLE_INSTRUCTIONS` can
restrict; the configuration records that setting.
"""
struct AOCLBackend <: LibraryBackend end

"""
    ArmPLBackend()

Arm Performance Libraries, forwarded with `BLAS.lbt_forward` from the
library at the path in the environment variable `ARMPL_LIB`, which names the
ILP64 OpenMP or serial library of an ArmPL installation (for example
`.../lib/libarmpl_ilp64.so`); no Julia package provides it. ArmPL holds BLAS
and LAPACK. The configuration records the path and, when the library exports
`armplversion`, its version.
"""
struct ArmPLBackend <: LibraryBackend end

"""
    BLISBackend()

BLIS through BLISBLAS.jl, which forwards the BLAS to BLIS and LAPACK to the
reference LAPACK of LAPACK_jll, so that its factorization rows time the
reference LAPACK over BLIS. Available on every platform with blis_jll
artifacts.
"""
struct BLISBackend <: LibraryBackend end

const BACKENDS = Dict("innerblas" => InnerBLASBackend(),
                      "innerblas-fast" => InnerBLASBackend{:fast}(),
                      "innerblas-plain" => InnerBLASBackend{:plain}(),
                      "innerblas-tuned" => InnerBLASBackend{:tuned}(),
                      "innerblas-profile" => InnerBLASBackend{:profile}(),
                      "openblas" => OpenBLASBackend(), "mkl" => MKLBackend(),
                      "aocl" => AOCLBackend(), "armpl" => ArmPLBackend(),
                      "blis" => BLISBackend())

function backend_from_name(name::AbstractString)
    haskey(BACKENDS, name) ||
        error("unknown backend $name; known: $(join(sort!(collect(keys(BACKENDS))), ", "))")
    return BACKENDS[name]
end

backend_name(::InnerBLASBackend{:default}) = "innerblas"
backend_name(::InnerBLASBackend{M}) where {M} = "innerblas-$M"
backend_name(::OpenBLASBackend) = "openblas"
backend_name(::MKLBackend) = "mkl"
backend_name(::AOCLBackend) = "aocl"
backend_name(::ArmPLBackend) = "armpl"
backend_name(::BLISBackend) = "blis"

# The library's package: its version, and the name that its file names contain.
const OPENBLAS_JLL = Base.PkgId(Base.UUID("4536629a-c528-5b80-bd46-f80d51c5b363"),
                                "OpenBLAS_jll")
const MKL_JLL = Base.PkgId(Base.UUID("856f044c-d86e-5d09-b602-aeab76dc8ba7"), "MKL_jll")
const MKL_JL = Base.PkgId(Base.UUID("33e6dc65-8f57-5167-99aa-e5a354878fb2"), "MKL")
const AOCL_JLL = Base.PkgId(Base.UUID("b124843c-0c82-53c8-91a7-62bfdd90e290"), "AOCL_jll")
const AOCL_JL = Base.PkgId(Base.UUID("f52889c3-24a9-4d04-95e9-8e965a4fc4c7"), "AOCL")
const BLIS_JLL = Base.PkgId(Base.UUID("6136c539-28a5-5bf0-87cc-b183200dce32"), "blis_jll")
const BLISBLAS_JL = Base.PkgId(Base.UUID("6f275bd8-fec0-4d39-945b-7e95a765fa1e"), "BLISBLAS")
library_package(::OpenBLASBackend) = OPENBLAS_JLL
library_package(::MKLBackend) = MKL_JLL
library_package(::AOCLBackend) = AOCL_JLL
library_package(::BLISBackend) = BLIS_JLL
library_name(::OpenBLASBackend) = "openblas"
library_name(::MKLBackend) = "mkl"
library_name(::AOCLBackend) = "aocl"
library_name(::ArmPLBackend) = "armpl"
library_name(::BLISBackend) = "blis"

backend_version(::InnerBLASBackend) = string(pkgversion(InnerBLAS))
function backend_version(b::LibraryBackend)
    mod = get(Base.loaded_modules, library_package(b), nothing)
    return mod === nothing ? "unknown" : string(pkgversion(mod))
end
# ArmPL states its version through `armplversion(major, minor, patch, tag)`.
function backend_version(::ArmPLBackend)
    for lib in BLAS.get_config().loaded_libs
        occursin("armpl", lowercase(lib.libname)) || continue
        ptr = Base.Libc.Libdl.dlsym(lib.handle, :armplversion; throw_error=false)
        ptr === nothing && continue
        major, minor, patch = Ref{Cint}(0), Ref{Cint}(0), Ref{Cint}(0)
        tag = Ref{Cstring}(C_NULL)
        ccall(ptr, Cvoid, (Ref{Cint}, Ref{Cint}, Ref{Cint}, Ref{Cstring}), major, minor, patch,
              tag)
        suffix = tag[] == C_NULL ? "" : "-" * unsafe_string(tag[])
        return "$(major[]).$(minor[]).$(patch[])$suffix"
    end
    return "unknown"
end

# Each row states the algorithm of its kernel (`case_algorithm`); the
# configuration names the mode and, for a measured profile, its parameters.
backend_config(::InnerBLASBackend{:default}) = "default algorithms"
function backend_config(b::InnerBLASBackend{:fast})
    tiles = join(("$T: $tile" for (T, tile) in pairs(b.profiles) if tile !== :none), ", ")
    return isempty(tiles) ? "Fast() on every kernel" :
           "Fast() on every kernel; gemm! tile: " * tiles
end
function backend_config(b::InnerBLASBackend{:plain})
    tiles = isempty(b.profiles) ? "not timed" :
            join(("$T: $tile" for (T, tile) in pairs(b.profiles)), ", ")
    return "calls without an algorithm or a workspace; gemm! tile: " * tiles
end
function backend_config(b::InnerBLASBackend{M}) where {M}
    policy = M === :tuned ? "Fast(tuned_profile(T)) on every kernel" :
             "the algorithms of tuned_profile(T) for the kernels of Tuned(), defaults otherwise"
    return policy * "; " * join(("$T: $(profile_summary(p))" for (T, p) in pairs(b.profiles)),
                                "; ")
end

# The parameters of a profile that a record names: the register file of its
# tile, its unpacked, packed and trsm algorithms.
function profile_summary(p::InnerBLAS.GemmProfile)
    return "register_file=$(p.register_file), unpacked=$(p.unpacked), " *
           "packed=$(p.packed), trsm_left=$(p.trsm.left.unpacked), " *
           "trsm_right=$(p.trsm.right.unpacked)"
end

# The key of an element type in the profiles of a backend.
type_key(::Type{T}) where {T} = Symbol(T)
# The profile of `T` among `profiles`, or `nothing`, selected at compile time
# so that the algorithm of a call has a concrete type.
@generated function profile_entry(profiles::NamedTuple{names}, ::Type{T}) where {names,T}
    key = Symbol(T)
    key in names || return :(nothing)
    return :(getfield(profiles, $(QuoteNode(key))))
end

"""
    resolve_backend(backend, eltypes) -> Backend

The backend with what its mode needs measured before the calibration: for
`innerblas-tuned` and `innerblas-profile`, `tuned_profile(T)` of each BLAS
type among `eltypes`, measured once in this process and stored in the
backend; for `innerblas-fast` and `innerblas-plain`, the tile of `gemm!`
that the process chose for each BLAS type among `eltypes` (`plain_tile`,
which times the tiles when no earlier call has); every other backend
unchanged.
"""
resolve_backend(b::Backend, eltypes) = b
function resolve_backend(::InnerBLASBackend{M}, eltypes) where {M}
    blas = filter(T -> T in (Float32, Float64, ComplexF32, ComplexF64), unique(eltypes))
    M in (:fast, :plain) &&
        return InnerBLASBackend{M}(NamedTuple{Tuple(type_key.(blas))}(Tuple(plain_tile.(blas))))
    M in (:tuned, :profile) || return InnerBLASBackend{M}()
    profiles = NamedTuple{Tuple(type_key.(blas))}(Tuple(InnerBLAS.tuned_profile.(blas)))
    return InnerBLASBackend{M}(profiles)
end

"""
    plain_tile(T) -> Symbol

The tile of `gemm!` with unprofiled Fast for the BLAS type `T` in this
process: `:none` where the architecture has the default tile only, and
otherwise `:wide` or `:default` after one call without an algorithm and
without a workspace, which times the tiles when no earlier call has
(`InnerBLAS.PLAIN_WIDE_TILE`).
"""
function plain_tile(::Type{T}) where {T}
    choice = InnerBLAS.plain_tile_choice(T)
    choice === nothing && return :none
    A = ones(T, 2, 2)
    InnerBLAS.gemm!('N', 'N', 1, A, A, 0, zeros(T, 2, 2))
    return (@atomic choice.state) == InnerBLAS.PLAIN_TILE_WIDE ? :wide : :default
end

"""
    backend_algorithm(backend, op::Symbol, T) -> Union{Nothing,InnerBLAS.Algorithm}

The algorithm that the backend passes to the InnerBLAS function `op` for arrays
of element type `T`, or `nothing` for the reproducible default of the kernel
(`InnerBLAS.default_algorithm`), which the call then passes explicitly: a
call without an algorithm runs `Fast()`, which the fast mode passes and the
plain mode leaves to the kernel (`ib_call`). See [`InnerBLASBackend`](@ref)
for the other modes.
"""
backend_algorithm(::InnerBLASBackend{:default}, op::Symbol, ::Type) = nothing
backend_algorithm(::InnerBLASBackend{:fast}, op::Symbol, ::Type) = InnerBLAS.Fast()
backend_algorithm(::InnerBLASBackend{:plain}, op::Symbol, ::Type) = InnerBLAS.Fast()
@inline function backend_algorithm(b::InnerBLASBackend{:tuned}, op::Symbol,
                                   ::Type{T}) where {T}
    p = profile_entry(b.profiles, T)
    return p === nothing ? InnerBLAS.Fast() : InnerBLAS.Fast(p)
end
# The kernels that `Tuned()` serves, with the profile's `BySize` algorithm,
# and the solves, with its `Sided` algorithm of `trsm!`.
const PROFILE_BYSIZE_OPS = (:gemm!, :symm!, :hemm!, :gemmt!, :syrk!, :herk!, :syr2k!,
                            :her2k!, :trmm!)
const PROFILE_TRSM_OPS = (:trsm!, :potrs!, :getrs!)
@inline function backend_algorithm(b::InnerBLASBackend{:profile}, op::Symbol,
                                   ::Type{T}) where {T}
    p = profile_entry(b.profiles, T)
    p === nothing && return nothing
    op in PROFILE_BYSIZE_OPS && return p.bysize
    op in PROFILE_TRSM_OPS && return p.trsm
    return nothing
end

# A call of the InnerBLAS function `f` named `op` for element type `T`, with
# the workspace `ws` when it is not `nothing` and the backend's algorithm,
# or the reproducible default of `f` when it has none.
@inline function ib_call(f, b::InnerBLASBackend, op::Symbol, ::Type{T}, ws,
                         args...) where {T}
    alg = backend_algorithm(b, op, T)
    if alg === nothing
        d = InnerBLAS.default_algorithm(f, T)
        return ws === nothing ? f(args..., d) : f(args..., ws, d)
    end
    return ws === nothing ? f(args..., alg) : f(args..., ws, alg)
end
# The plain mode passes neither: the kernel selects `Fast()` and takes the
# workspace of the task. The compositions of `WORKSPACE_OPS` have no method
# without a workspace, and keep theirs.
const WORKSPACE_OPS = (:gemm3!, :sycong!, :hecong!, :sygst!, :hegst!, :gemmw!, :syrkw!,
                       :herkw!, :pocong!)
@inline ib_call(f, ::InnerBLASBackend{:plain}, op::Symbol, ::Type, ws, args...) =
    op in WORKSPACE_OPS ? f(args..., ws) : f(args...)
function openblas_detail(name::Symbol)
    for lib in BLAS.get_config().loaded_libs
        occursin("openblas", lowercase(lib.libname)) || continue
        for suffix in unique((lib.suffix, "64_", ""))
            ptr = Base.Libc.Libdl.dlsym(lib.handle, Symbol(name, suffix); throw_error=false)
            ptr === nothing && continue
            value = ccall(ptr, Cstring, ())
            value == C_NULL || return unsafe_string(value)
        end
    end
    return "unknown"
end
function backend_config(::OpenBLASBackend)
    return "$(BLAS.get_config()), config=$(openblas_detail(:openblas_get_config)), " *
           "core=$(openblas_detail(:openblas_get_corename)), " *
           "OPENBLAS_CORETYPE=$(get(ENV, "OPENBLAS_CORETYPE", ""))"
end
function backend_config(::MKLBackend)
    layer = get(ENV, "MKL_THREADING_LAYER", "INTEL")
    return "$(BLAS.get_config()), MKL_THREADING_LAYER=$layer, " *
           "MKL_ENABLE_INSTRUCTIONS=$(get(ENV, "MKL_ENABLE_INSTRUCTIONS", "")), " *
           "MKL_CBWR=$(get(ENV, "MKL_CBWR", "")), " *
           "CPU $(strip(Sys.cpu_info()[1].model))"
end

function backend_config(::AOCLBackend)
    return "$(BLAS.get_config()), " *
           "AOCL_ENABLE_INSTRUCTIONS=$(get(ENV, "AOCL_ENABLE_INSTRUCTIONS", "")), " *
           "BLIS_ARCH_TYPE=$(get(ENV, "BLIS_ARCH_TYPE", "")), " *
           "OMP_NUM_THREADS=$(get(ENV, "OMP_NUM_THREADS", "")), " *
           "CPU $(strip(Sys.cpu_info()[1].model))"
end
function backend_config(::ArmPLBackend)
    return "$(BLAS.get_config()), ARMPL_LIB=$(get(ENV, "ARMPL_LIB", "")), " *
           "OMP_NUM_THREADS=$(get(ENV, "OMP_NUM_THREADS", "")), CPU $(Sys.CPU_NAME)"
end
function backend_config(::BLISBackend)
    return "$(BLAS.get_config()), LAPACK from LAPACK_jll (reference), " *
           "BLIS_ARCH_TYPE=$(get(ENV, "BLIS_ARCH_TYPE", "")), " *
           "BLIS_NUM_THREADS=$(get(ENV, "BLIS_NUM_THREADS", ""))"
end

"""
    prepare_backend!(backend, peak_flops)

Set the backend to one thread and confirm that the setting took effect. For a
library: MKL.jl is loaded for MKL, `BLAS.get_config()` names the library,
`BLAS.get_num_threads()` is 1, and a 1024 × 1024 Float64 product runs at most
1.5 times the calibrated single-caller peak `peak_flops`.
Exceeding that limit can indicate extra threads or an underestimated
calibration. This rate check is a diagnostic; a low rate alone does not prove
that the library uses one thread.
"""
function prepare_backend!(::InnerBLASBackend, peak_flops::Real)
    BLAS.set_num_threads(1)
    return nothing
end

load_library(::OpenBLASBackend) = nothing
load_library(::MKLBackend) = (Base.require(MKL_JL); nothing)
function load_library(::AOCLBackend)
    (Sys.islinux() && Sys.ARCH === :x86_64) ||
        error("AOCL has libraries for Linux on x86-64 only")
    Base.require(AOCL_JL)
    return nothing
end
function load_library(::ArmPLBackend)
    path = get(ENV, "ARMPL_LIB", "")
    isfile(path) || error("set ARMPL_LIB to the path of the ILP64 ArmPL library, got \"$path\"")
    BLAS.lbt_forward(path; clear=true)
    return nothing
end
load_library(::BLISBackend) = (Base.require(BLISBLAS_JL); nothing)

function prepare_backend!(b::LibraryBackend, peak_flops::Real)
    load_library(b)
    BLAS.set_num_threads(1)
    name = library_name(b)
    libs = [lowercase(basename(l.libname)) for l in BLAS.get_config().loaded_libs]
    any(occursin(name, l) for l in libs) ||
        error("LinearAlgebra.BLAS forwards to $(libs), not to $name")
    BLAS.get_num_threads() == 1 || error("$name runs $(BLAS.get_num_threads()) threads")
    n = 1024
    A = randn(n, n)
    B = randn(n, n)
    C = zeros(n, n)
    mul!(C, A, B)
    t = minimum(@elapsed(mul!(C, A, B)) for _ in 1:3)
    rate = 2n^3 / t
    rate <= 1.5 * peak_flops ||
        error("$name dgemm ran at $(round(rate / 1e9; digits=1)) GFLOP/s, above the " *
              "single-caller peak of $(round(peak_flops / 1e9; digits=1)); " *
              "verify the thread setting and repeat the calibration")
    return nothing
end

# Kernel calls. `conj` selects dotc over dotu; for real data both are dot.
# A workspace argument `nothing` calls the kernel without one.
with_workspace(f, ws::Nothing, args...) = f(args...)
with_workspace(f, ws, args...) = f(args..., ws)
bl_dot(b::InnerBLASBackend, conj::Bool, x, y) =
    conj ? ib_call(InnerBLAS.dotc, b, :dotc, eltype(x), nothing, x, y) :
    ib_call(InnerBLAS.dotu, b, :dotu, eltype(x), nothing, x, y)
bl_axpy!(b::InnerBLASBackend, α, x, y) = ib_call(InnerBLAS.axpy!, b, :axpy!, eltype(y), nothing,
                                                 α, x, y)
bl_axpby!(b::InnerBLASBackend, α, x, β, y) =
    ib_call(InnerBLAS.axpby!, b, :axpby!, eltype(y), nothing, α, x, β, y)
bl_scal!(b::InnerBLASBackend, α, y) = ib_call(InnerBLAS.scal!, b, :scal!, eltype(y), nothing,
                                              α, y)
bl_copy!(b::InnerBLASBackend, y, x) = ib_call(InnerBLAS.copy!, b, :copy!, eltype(y), nothing,
                                              y, x)
bl_swap!(b::InnerBLASBackend, x, y) = ib_call(InnerBLAS.swap!, b, :swap!, eltype(y), nothing,
                                              x, y)
bl_fill!(b::InnerBLASBackend, y, a) = ib_call(InnerBLAS.fill!, b, :fill!, eltype(y), nothing,
                                              y, a)
bl_asum(b::InnerBLASBackend, x) = ib_call(InnerBLAS.asum, b, :asum, eltype(x), nothing, x)
bl_iamax(b::InnerBLASBackend, x) = ib_call(InnerBLAS.iamax, b, :iamax, eltype(x), nothing, x)
bl_nrm2(b::InnerBLASBackend, x) = ib_call(InnerBLAS.nrm2, b, :nrm2, eltype(x), nothing, x)
bl_rot!(b::InnerBLASBackend, x, y, c, s) =
    ib_call(InnerBLAS.rot!, b, :rot!, eltype(y), nothing, x, y, c, s)
bl_gemv!(b::InnerBLASBackend, trans, α, A, x, β, y, ws=nothing) =
    ib_call(InnerBLAS.gemv!, b, :gemv!, eltype(y), ws, trans, α, A, x, β, y)
bl_gemm!(b::InnerBLASBackend, ta, tb, α, A, B, β, C, ws) =
    ib_call(InnerBLAS.gemm!, b, :gemm!, eltype(C), ws, ta, tb, α, A, B, β, C)
bl_syrk!(b::InnerBLASBackend, herm::Bool, uplo, trans, α, A, β, C, ws) =
    herm ? ib_call(InnerBLAS.herk!, b, :herk!, eltype(C), ws, uplo, trans, α, A, β, C) :
    ib_call(InnerBLAS.syrk!, b, :syrk!, eltype(C), ws, uplo, trans, α, A, β, C)
bl_syr2k!(b::InnerBLASBackend, herm::Bool, uplo, trans, α, A, B, β, C, ws) =
    herm ? ib_call(InnerBLAS.her2k!, b, :her2k!, eltype(C), ws, uplo, trans, α, A, B, β, C) :
    ib_call(InnerBLAS.syr2k!, b, :syr2k!, eltype(C), ws, uplo, trans, α, A, B, β, C)
bl_gemmt!(b::InnerBLASBackend, uplo, ta, tb, α, A, B, β, C, ws) =
    ib_call(InnerBLAS.gemmt!, b, :gemmt!, eltype(C), ws, uplo, ta, tb, α, A, B, β, C)
bl_ger!(b::InnerBLASBackend, conj::Bool, α, x, y, A) =
    conj ? ib_call(InnerBLAS.gerc!, b, :gerc!, eltype(A), nothing, α, x, y, A) :
    ib_call(InnerBLAS.ger!, b, :ger!, eltype(A), nothing, α, x, y, A)
function bl_potrf!(b::InnerBLASBackend, uplo, A, ws)
    A, info = ib_call(InnerBLAS.potrf!, b, :potrf!, eltype(A), ws, uplo, A)
    info == 0 || error("potrf!: the pivot of column $info is not positive")
    return A
end
function bl_getrf!(b::InnerBLASBackend, A, ipiv, ws)
    A, ipiv, info = ib_call(InnerBLAS.getrf!, b, :getrf!, eltype(A), ws, A, ipiv)
    info == 0 || error("getrf!: the pivot of column $info is zero")
    return (A, ipiv)
end
function bl_trtri!(b::InnerBLASBackend, uplo, diag, A, ws)
    A, info = ib_call(InnerBLAS.trtri!, b, :trtri!, eltype(A), ws, uplo, diag, A)
    info == 0 || error("trtri!: the diagonal element $info is zero")
    return A
end
function bl_potri!(b::InnerBLASBackend, uplo, A, ws)
    A, info = ib_call(InnerBLAS.potri!, b, :potri!, eltype(A), ws, uplo, A)
    info == 0 || error("potri!: the diagonal element $info of the factor is zero")
    return A
end
bl_potrs!(b::InnerBLASBackend, uplo, A, B, ws) =
    ib_call(InnerBLAS.potrs!, b, :potrs!, eltype(B), ws, uplo, A, B)
bl_getrs!(b::InnerBLASBackend, trans, A, ipiv, B, ws) =
    ib_call(InnerBLAS.getrs!, b, :getrs!, eltype(B), ws, trans, A, ipiv, B)
# The blocked form with the vectorized panel, an explicit choice that the
# record states; the suites also time the default algorithm. A backend with
# an algorithm of its own (`backend_algorithm`) passes it in place of `alg`.
harness_geqrf(::Type{T}) where {T} = InnerBLAS.blocked_geqrf(T)
function bl_geqrf!(b::InnerBLASBackend, A::AbstractMatrix{T}, tau, ws, work,
                   alg=harness_geqrf(T)) where {T}
    if b isa InnerBLASBackend{:plain}
        A, tau = InnerBLAS.geqrf!(A, tau)
        return (A, tau)
    end
    own = backend_algorithm(b, :geqrf!, T)
    a = own === nothing ? alg : own
    A, tau = ws === nothing ? InnerBLAS.geqrf!(A, tau, a) : InnerBLAS.geqrf!(A, tau, ws, a)
    return (A, tau)
end
bl_symm!(b::InnerBLASBackend, herm::Bool, side, uplo, α, A, B, β, C, ws) =
    herm ? ib_call(InnerBLAS.hemm!, b, :hemm!, eltype(C), ws, side, uplo, α, A, B, β, C) :
    ib_call(InnerBLAS.symm!, b, :symm!, eltype(C), ws, side, uplo, α, A, B, β, C)
bl_trsm!(b::InnerBLASBackend, side, uplo, trans, diag, α, A, B, ws) =
    ib_call(InnerBLAS.trsm!, b, :trsm!, eltype(B), ws, side, uplo, trans, diag, α, A, B)
bl_trmm!(b::InnerBLASBackend, side, uplo, trans, diag, α, A, B, ws=nothing) =
    ib_call(InnerBLAS.trmm!, b, :trmm!, eltype(B), ws, side, uplo, trans, diag, α, A, B)
bl_symv!(b::InnerBLASBackend, herm::Bool, uplo, α, A, x, β, y, ws) =
    herm ? ib_call(InnerBLAS.hemv!, b, :hemv!, eltype(y), ws, uplo, α, A, x, β, y) :
    ib_call(InnerBLAS.symv!, b, :symv!, eltype(y), ws, uplo, α, A, x, β, y)
bl_syr!(b::InnerBLASBackend, herm::Bool, uplo, α, x, A) =
    herm ? ib_call(InnerBLAS.her!, b, :her!, eltype(A), nothing, uplo, α, x, A) :
    ib_call(InnerBLAS.syr!, b, :syr!, eltype(A), nothing, uplo, α, x, A)
bl_syr2!(b::InnerBLASBackend, herm::Bool, uplo, α, x, y, A) =
    herm ? ib_call(InnerBLAS.her2!, b, :her2!, eltype(A), nothing, uplo, α, x, y, A) :
    ib_call(InnerBLAS.syr2!, b, :syr2!, eltype(A), nothing, uplo, α, x, y, A)

function bl_dot(::LibraryBackend, conj::Bool, x::AbstractVector{T}, y) where {T}
    T <: Real && return BLAS.dot(x, y)
    return conj ? BLAS.dotc(x, y) : BLAS.dotu(x, y)
end
bl_axpy!(::LibraryBackend, α, x::AbstractVector{T}, y) where {T} = BLAS.axpy!(T(α), x, y)
function bl_axpby!(::LibraryBackend, α, x::AbstractVector{T}, β, y) where {T}
    return BLAS.axpby!(T(α), x, T(β), y)
end
bl_scal!(::LibraryBackend, α, y::AbstractVector{T}) where {T} = BLAS.scal!(T(α), y)

# Use the real-scalar complex-vector routines; Julia's complex scal!
# wrapper instead calls zscal/cscal.
for (fname, T, R) in ((:zdscal_, :ComplexF64, :Float64), (:csscal_, :ComplexF32, :Float32))
    @eval function bl_scal!(::LibraryBackend, α::Real, y::AbstractVector{$T})
        inc = stride(y, 1)
        iszero(inc) && throw(ArgumentError("destination vector must have nonzero stride"))
        isempty(y) && return y
        a = $R(α)
        GC.@preserve y begin
            p = pointer(y, inc < 0 ? length(y) : 1)
            ccall((BLAS.@blasfunc($fname), BLAS.libblastrampoline), Cvoid,
                  (Ref{BLAS.BlasInt}, Ref{$R}, Ptr{$T}, Ref{BLAS.BlasInt}),
                  length(y), a, p, abs(inc))
        end
        return y
    end
end

function bl_copy!(::LibraryBackend, y, x)
    return BLAS.blascopy!(length(x), x, stride(x, 1), y, stride(y, 1))
end
bl_swap!(::LibraryBackend, x, y) = blas_swap!(x, y)
bl_fill!(::LibraryBackend, y::AbstractVector{T}, a) where {T} = blas_fill!(y, T(a))
bl_asum(::LibraryBackend, x) = BLAS.asum(x)
bl_iamax(::LibraryBackend, x) = BLAS.iamax(x)
bl_nrm2(::LibraryBackend, x) = BLAS.nrm2(x)
function bl_rot!(::LibraryBackend, x::AbstractVector{T}, y, c, s) where {T}
    return BLAS.rot!(length(x), x, stride(x, 1), y, stride(y, 1), real(T)(c), s)
end

# `LinearAlgebra.BLAS` has no wrapper of `swap` and the BLAS has no fill; the
# calls go through the same library interface as the wrappers. The fill is
# `copy` with the source stride 0, which repeats one element; the element is
# passed by reference from the stack, so the call allocates nothing.
for (fname, T) in ((:scopy_, Float32), (:dcopy_, Float64), (:ccopy_, ComplexF32),
                   (:zcopy_, ComplexF64))
    @eval function blas_fill!(y::AbstractVector{$T}, a::$T)
        GC.@preserve y ccall((BLAS.@blasfunc($fname), BLAS.libblastrampoline), Cvoid,
                             (Ref{BLAS.BlasInt}, Ref{$T}, Ref{BLAS.BlasInt}, Ptr{$T},
                              Ref{BLAS.BlasInt}),
                             length(y), a, 0, pointer(y), stride(y, 1))
        return y
    end
end
for (fname, T) in ((:sswap_, Float32), (:dswap_, Float64), (:cswap_, ComplexF32),
                   (:zswap_, ComplexF64))
    @eval function blas_swap!(x::AbstractVector{$T}, y::AbstractVector{$T})
        length(x) == length(y) || throw(DimensionMismatch("swap: lengths differ"))
        GC.@preserve x y ccall((BLAS.@blasfunc($fname), BLAS.libblastrampoline), Cvoid,
                               (Ref{BLAS.BlasInt}, Ptr{$T}, Ref{BLAS.BlasInt}, Ptr{$T},
                                Ref{BLAS.BlasInt}),
                               length(x), pointer(x), stride(x, 1), pointer(y),
                               stride(y, 1))
        return (x, y)
    end
end
function bl_gemv!(b::LibraryBackend, trans, α, A::AbstractMatrix{T}, x, β, y,
                  ws=nothing) where {T}
    # BLAS quick-returns for an empty matrix before applying beta. The
    # benchmark case defines an empty inner product as y = beta*y.
    if isempty(x)
        iszero(β) ? fill!(y, zero(T)) : isone(β) ? y : bl_scal!(b, β, dense(y))
        return y
    end
    BLAS.gemv!(trans, T(α), A, dense(x), T(β), dense(y))
    return y
end
function bl_gemm!(::LibraryBackend, ta, tb, α, A::AbstractMatrix{T}, B, β, C,
                  ws=nothing) where {T}
    return BLAS.gemm!(ta, tb, T(α), A, B, T(β), C)
end
# LinearAlgebra.BLAS has herk! for complex types only; for a real type herk!
# is syrk!.
function bl_syrk!(::LibraryBackend, herm::Bool, uplo, trans, α, A::AbstractMatrix{T}, β, C,
                  ws=nothing) where {T}
    herm && T <: Complex && return BLAS.herk!(uplo, trans, real(T)(α), A, real(T)(β), C)
    return BLAS.syrk!(uplo, trans == 'C' ? 'T' : trans, T(α), A, T(β), C)
end
function bl_syr2k!(::LibraryBackend, herm::Bool, uplo, trans, α, A::AbstractMatrix{T}, B, β,
                   C, ws=nothing) where {T}
    herm && T <: Complex && return BLAS.her2k!(uplo, trans, T(α), A, B, real(T)(β), C)
    return BLAS.syr2k!(uplo, trans == 'C' ? 'T' : trans, T(α), A, B, T(β), C)
end
# The library's gemmt, the BLAS extension of OpenBLAS and MKL, which
# LinearAlgebra.BLAS does not wrap.
for (fn, T) in ((:dgemmt_, Float64), (:sgemmt_, Float32), (:zgemmt_, ComplexF64),
                (:cgemmt_, ComplexF32))
    @eval function bl_gemmt!(::LibraryBackend, uplo, ta, tb, α, A::AbstractMatrix{$T},
                             B::AbstractMatrix{$T}, β, C::AbstractMatrix{$T}, ws=nothing)
        n = size(C, 1)
        k = ta == 'N' ? size(A, 2) : size(A, 1)
        ccall((BLAS.@blasfunc($fn), BLAS.libblastrampoline), Cvoid,
              (Ref{UInt8}, Ref{UInt8}, Ref{UInt8}, Ref{BLAS.BlasInt}, Ref{BLAS.BlasInt},
               Ref{$T}, Ptr{$T}, Ref{BLAS.BlasInt}, Ptr{$T}, Ref{BLAS.BlasInt}, Ref{$T},
               Ptr{$T}, Ref{BLAS.BlasInt}, Clong, Clong, Clong),
              uplo, ta, tb, n, k, $T(α), A, max(1, stride(A, 2)), B, max(1, stride(B, 2)),
              $T(β), C, max(1, stride(C, 2)), 1, 1, 1)
        return C
    end
end
# LinearAlgebra.BLAS wraps ger and gerc as `ger!`, which conjugates y for a
# complex type, and geru as `geru!`.
function bl_ger!(::LibraryBackend, conj::Bool, α, x, y, A::AbstractMatrix{T}) where {T}
    conj || T <: Real || return BLAS.geru!(T(α), dense(x), dense(y), A)
    return BLAS.ger!(T(α), dense(x), dense(y), A)
end
# The BLAS wraps her for the complex types; syr serves the real ones.
function bl_potrf!(::LibraryBackend, uplo, A, ws)
    A, info = LinearAlgebra.LAPACK.potrf!(uplo, A)
    info == 0 || error("potrf: the pivot of column $info is not positive")
    return A
end
function bl_getrf!(::LibraryBackend, A, ipiv, ws)
    A, ipiv, info = LinearAlgebra.LAPACK.getrf!(A, ipiv)
    info == 0 || error("getrf: the pivot of column $info is zero")
    return (A, ipiv)
end
bl_trtri!(::LibraryBackend, uplo, diag, A, ws) = LinearAlgebra.LAPACK.trtri!(uplo, diag, A)
bl_potri!(::LibraryBackend, uplo, A, ws) = LinearAlgebra.LAPACK.potri!(uplo, A)
bl_potrs!(::LibraryBackend, uplo, A, B, ws) = LinearAlgebra.LAPACK.potrs!(uplo, A, B)
bl_getrs!(::LibraryBackend, trans, A, ipiv, B, ws) = LinearAlgebra.LAPACK.getrs!(trans, A, ipiv, B)
# The library's geqrf on the caller's work array: the Julia wrapper queries
# and allocates its work array on every call, which the harness would
# count as an allocation of the kernel.
for (fn, T) in ((:dgeqrf_, Float64), (:sgeqrf_, Float32), (:zgeqrf_, ComplexF64),
                (:cgeqrf_, ComplexF32))
    @eval function bl_geqrf!(::LibraryBackend, A::AbstractMatrix{$T}, tau::AbstractVector{$T},
                             ws, work::Vector{$T}, alg=nothing)
        m, n = size(A)
        length(tau) >= min(m, n) || error("geqrf: tau is too short")
        length(work) >= max(1, n) || error("geqrf: the work array is too short")
        lda = max(1, stride(A, 2))
        info = Ref{BLAS.BlasInt}(0)
        ccall((BLAS.@blasfunc($fn), BLAS.libblastrampoline), Cvoid,
              (Ref{BLAS.BlasInt}, Ref{BLAS.BlasInt}, Ptr{$T}, Ref{BLAS.BlasInt}, Ptr{$T},
               Ptr{$T}, Ref{BLAS.BlasInt}, Ref{BLAS.BlasInt}),
              m, n, A, lda, tau, work, length(work), info)
        info[] == 0 || error("geqrf: LAPACK returned info = $(info[])")
        return (A, tau)
    end
end
function bl_symm!(::LibraryBackend, herm::Bool, side, uplo, α, A::AbstractMatrix{T}, B, β, C,
                  ws) where {T}
    herm && T <: Complex && return BLAS.hemm!(side, uplo, T(α), A, B, T(β), C)
    return BLAS.symm!(side, uplo, T(α), A, B, T(β), C)
end
bl_trsm!(::LibraryBackend, side, uplo, trans, diag, α, A::AbstractMatrix{T}, B, ws) where {T} =
    BLAS.trsm!(side, uplo, trans, diag, T(α), A, B)
bl_trmm!(::LibraryBackend, side, uplo, trans, diag, α, A::AbstractMatrix{T}, B,
         ws=nothing) where {T} =
    BLAS.trmm!(side, uplo, trans, diag, T(α), A, B)
function bl_symv!(::LibraryBackend, herm::Bool, uplo, α, A::AbstractMatrix{T}, x, β, y,
                  ws) where {T}
    if herm && T <: Complex
        BLAS.hemv!(uplo, T(α), A, dense(x), T(β), dense(y))
    else
        BLAS.symv!(uplo, T(α), A, dense(x), T(β), dense(y))
    end
    return y
end
function bl_syr!(::LibraryBackend, herm::Bool, uplo, α, x, A::AbstractMatrix{T}) where {T}
    herm && T <: Complex && return BLAS.her!(uplo, real(T)(α), dense(x), A)
    return BLAS.syr!(uplo, T(α), dense(x), A)
end
# The BLAS of Julia wraps no rank-two update: two rank-one updates of the
# whole matrix stand in, so the library case reads and writes both
# triangles, and the Hermitian case then takes the real part of the
# diagonal, as the BLAS her2 writes it.
function bl_syr2!(::LibraryBackend, herm::Bool, uplo, α, x, y, A::AbstractMatrix{T}) where {T}
    x, y = dense(x), dense(y)
    if herm && T <: Complex
        BLAS.ger!(conj(T(α)), y, x, BLAS.ger!(T(α), x, y, A))
        for i in 1:size(A, 1)
            A[i, i] = real(A[i, i])
        end
        return A
    end
    T <: Complex && return BLAS.geru!(T(α), y, x, BLAS.geru!(T(α), x, y, A))
    return BLAS.ger!(T(α), y, x, BLAS.ger!(T(α), x, y, A))
end

"""
    algorithm_op(name) -> Union{Symbol,Nothing}

The InnerBLAS function whose default algorithm a record row of the kernel
`name` (`kernel_name` of a case) states: `:dotc` for `"dot"`, whose
benchmark kernel is the conjugated dot product, the function of that name
for every other kernel of the package, and `nothing` for a workload that is
not one kernel, such as `"composed"`.
"""
function algorithm_op(name::AbstractString)
    name == "dot" && return :dotc
    op = Symbol(name)
    return isdefined(InnerBLAS, op) && getfield(InnerBLAS, op) isa Function ? op : nothing
end

"""
    innerblas_algorithm(op::Symbol, T) -> InnerBLAS.Algorithm

The algorithm that InnerBLAS's `op` uses by default for arrays of element
type `T`.
"""
function innerblas_algorithm(op::Symbol, ::Type{T}) where {T}
    f = getfield(InnerBLAS, op)
    v = zeros(T, 0)
    op in (:nrm2, :scal!, :fill!, :asum, :iamax) && return InnerBLAS.default_algorithm(f, v)
    op in (:trsv!, :trmv!) && return InnerBLAS.default_algorithm(f, zeros(T, 0, 0), v)
    op === :gemv! && return InnerBLAS.default_algorithm(f, zeros(T, 0, 0), v, v)
    op === :gemm! && return InnerBLAS.default_algorithm(f, zeros(T, 0, 0), zeros(T, 0, 0),
                                                        zeros(T, 0, 0))
    op in (:syrk!, :herk!) && return InnerBLAS.default_algorithm(f, zeros(T, 0, 0),
                                                                 zeros(T, 0, 0))
    op in (:gemmt!, :syr2k!, :her2k!) &&
        return InnerBLAS.default_algorithm(f, zeros(T, 0, 0), zeros(T, 0, 0), zeros(T, 0, 0))
    op in (:ger!, :gerc!) && return InnerBLAS.default_algorithm(f, v, v, zeros(T, 0, 0))
    op in (:syr!, :her!) && return InnerBLAS.default_algorithm(f, v, zeros(T, 0, 0))
    op in (:symv!, :hemv!) && return InnerBLAS.default_algorithm(f, zeros(T, 0, 0), v, v)
    op === :potrf! && return InnerBLAS.default_algorithm(f, zeros(T, 0, 0))
    op === :getrf! && return InnerBLAS.default_algorithm(f, zeros(T, 0, 0), zeros(Int, 0))
    op === :geqrf! && return harness_geqrf(T)  # the blocked rows; see `case_algorithm`
    op in (:trtri!, :potri!) && return InnerBLAS.default_algorithm(f, zeros(T, 0, 0))
    op === :potrs! && return InnerBLAS.default_algorithm(f, zeros(T, 0, 0), zeros(T, 0, 0))
    op === :getrs! && return InnerBLAS.default_algorithm(f, zeros(T, 0, 0), zeros(Int, 0),
                                                         zeros(T, 0, 0))
    op in (:trmm!, :trsm!) && return InnerBLAS.default_algorithm(f, zeros(T, 0, 0), zeros(T, 0, 0))
    op in (:symm!, :hemm!) && return InnerBLAS.default_algorithm(f, zeros(T, 0, 0),
                                                                 zeros(T, 0, 0), zeros(T, 0, 0))
    op in (:syr2!, :her2!) && return InnerBLAS.default_algorithm(f, v, v, zeros(T, 0, 0))
    op in (:sycong!, :hecong!) &&
        return InnerBLAS.default_algorithm(f, zeros(T, 0, 0), zeros(T, 0, 0), zeros(T, 0, 0))
    op in (:sygst!, :hegst!) && return InnerBLAS.default_algorithm(f, zeros(T, 0, 0),
                                                                   zeros(T, 0, 0))
    op === :gemm3! && return InnerBLAS.default_algorithm(f, zeros(T, 0, 0), zeros(T, 0, 0),
                                                         zeros(T, 0, 0), zeros(T, 0, 0))
    op === :gemmw! && return InnerBLAS.default_algorithm(f, zeros(T, 0, 0), zeros(real(T), 0),
                                                         zeros(T, 0, 0), zeros(T, 0, 0))
    op in (:syrkw!, :herkw!) &&
        return InnerBLAS.default_algorithm(f, zeros(T, 0, 0), zeros(real(T), 0), zeros(T, 0, 0))
    op === :pocong! && return InnerBLAS.default_algorithm(f, zeros(T, 0, 0), zeros(T, 0, 0),
                                                          zeros(T, 0, 0))
    return InnerBLAS.default_algorithm(f, v, v)
end

"""
    backend_op_algorithm(backend, op::Symbol, T) -> InnerBLAS.Algorithm

The algorithm of the call of `op` for element type `T` that an InnerBLAS
backend makes: its own (`backend_algorithm`), or the default
(`innerblas_algorithm`).
"""
function backend_op_algorithm(b::InnerBLASBackend, op::Symbol, ::Type{T}) where {T}
    alg = backend_algorithm(b, op, T)
    return alg === nothing ? innerblas_algorithm(op, T) : alg
end

"""
    depth_weight(backend, op::Symbol, T, α, dims...; β = 0) -> (D, μ, justified)

The rounding depth `D` and underflow weight `μ` of the backend's `op` (a
kernel of the harness, such as `:dotc`, `:gemv!`, `:gemm!`, `:trsm!`,
`:potrs!` or `:sycong!`) in the compute type `T`, with the scalar `α` (ignored by kernels
without one) and, for `:axpby!` and for `:rot!` with `c = α`, `s = β`, and
whether the bound is justified. The
dimensions are those of `InnerBLAS.rounding_depth`. For InnerBLAS, `alg` is
the algorithm of the call, by default that of the backend
(`backend_op_algorithm`); the libraries ignore it.
"""
function depth_weight(b::InnerBLASBackend, op::Symbol, ::Type{T}, α, dims::Integer...;
                      β=0, alg=backend_op_algorithm(b, op, T)) where {T}
    f = getfield(InnerBLAS, op)
    D = InnerBLAS.rounding_depth(f, alg, T, dims...)
    op in COMPOSITION_OPS && return (D, composition_weight(T, α, dims...), true)
    μ = op in (:axpby!, :rot!) ? InnerBLAS.underflow_weight(f, alg, T, α, β, dims...) :
        op in (:axpy!, :scal!, :gemv!, :gemm!, :gemmt!, :syrk!, :herk!, :syr2k!, :her2k!,
               :ger!, :gerc!, :syr!, :her!, :syr2!, :her2!, :symv!, :hemv!, :trmm!, :trsm!, :symm!,
               :hemm!) ?
        InnerBLAS.underflow_weight(f, alg, T, α, dims...) :
        InnerBLAS.underflow_weight(f, alg, T, dims...)
    return (D, Float64(μ), true)
end

# The compositions, whose kernels state a depth but no underflow weight.
const COMPOSITION_OPS = (:sycong!, :hecong!, :sygst!, :hegst!)

# The underflow weight of a composition: an allowance above that of the
# classical product with α applied after the accumulation,
# `(|α| + 1) k + 2`, with `k` twice the largest dimension for the two
# products of the composition, times `√2` for a complex type. An assumption, as for
# the libraries: the inputs of the harness do not underflow, and the term
# `μ η` of the bound is then far below the term of the depth.
composition_weight(::Type{T}, α, dims::Integer...) where {T} =
    nextfloat(Float64((abs(α) + 1) * 2 * maximum(dims) + 2) * (T <: Complex ? sqrt(2) : 1))

function depth_weight(::LibraryBackend, op::Symbol, ::Type{T}, α, dims::Integer...;
                      β=0, alg=nothing) where {T}
    complexT = T <: Complex
    if op in COMPOSITION_OPS
        # The depth of the package's default composition, an assumption about
        # the library's: LAPACK's blocked sygst reorders the same products.
        f = getfield(InnerBLAS, op)
        D = InnerBLAS.rounding_depth(f, innerblas_algorithm(op, T), T, dims...)
        return (D, composition_weight(T, α, dims...), true)
    end
    if op === :nrm2
        # A scaled sum of squares in an unknown order: at most four roundings
        # per real component, then the square root and the scaling. An
        # assumption about the library's algorithm, the same as in the package
        # test of nrm2, rather than a bound derived from its code.
        m = complexT ? 2 * dims[1] : dims[1]
        return (4m + 2, 1.0, true)
    end
    if op === :asum
        # A sum of m nonnegative terms in any order: each term passes through
        # at most m - 1 additions, which cannot underflow harmfully.
        return (complexT ? 2 * dims[1] : dims[1], 0.0, true)
    end
    if op in (:trsv!, :trmv!)
        f, alg = getfield(InnerBLAS, op), InnerBLAS.Reference()
        return (InnerBLAS.rounding_depth(f, alg, T, dims...),
                Float64(InnerBLAS.underflow_weight(f, alg, T, dims...)), true)
    end
    if op === :trsm!
        # The reference solve bound is an assumption for an external library.
        f, alg = InnerBLAS.trsm!, InnerBLAS.Reference()
        return (InnerBLAS.rounding_depth(f, alg, T, dims...),
                Float64(InnerBLAS.underflow_weight(f, alg, T, α, dims...)), true)
    end
    if op === :geqrf!
        # A Householder QR with the operations of the package's stated
        # bound per reflector and column, blocked or not: an assumption
        # about the library's algorithm, as for nrm2.
        f = InnerBLAS.geqrf!
        return (InnerBLAS.rounding_depth(f, InnerBLAS.Reference(), T, dims...),
                Float64(InnerBLAS.underflow_weight(f, InnerBLAS.Reference(), T, dims...)), true)
    end
    if op in (:trtri!, :potri!, :potrs!, :getrs!)
        # The blocked inverse of LAPACK's trtri, the product of lauum and
        # the two solves of potrs and getrs, with the depths of the
        # package's defaults: an assumption about the library's algorithm,
        # as for geqrf.
        f = getfield(InnerBLAS, op)
        alg = innerblas_algorithm(op, T)
        return (InnerBLAS.rounding_depth(f, alg, T, dims...),
                Float64(InnerBLAS.underflow_weight(f, alg, T, dims...)), true)
    end
    k = op in (:axpy!, :axpby!, :scal!, :ger!, :gerc!, :syr!, :her!) ? 1 :
        op in (:rot!, :syr2!, :her2!) ? 2 : op in (:symv!, :hemv!) ? dims[1] :
        op in (:gemv!, :syrk!, :herk!, :gemmt!) ? dims[2] :
        op in (:syr2k!, :her2k!) ? 2 * dims[2] :
        op in (:gemm!, :symm!, :hemm!) ? dims[3] :
        dims[1]
    D = complexT ? 2k + 3 : k + 2
    # The classical product with α applied after the accumulation
    # (doc/design.md, section 1); the inputs of the harness do not underflow.
    # `axpby!` adds the roundings of β y.
    a = op in (:axpy!, :axpby!, :scal!, :gemv!, :gemm!, :gemmt!, :syrk!, :herk!, :syr2k!,
               :her2k!, :symv!, :hemv!, :trmm!, :trsm!, :symm!, :hemm!) ? α : one(T)
    μ = complexT ? sqrt(2) * (2k * (abs(real(a)) + abs(imag(a))) + 4) : abs(a) * k + 2
    op === :axpby! && (μ += complexT ? 4 * sqrt(2) : 2)
    return (D, nextfloat(Float64(μ)), true)
end
