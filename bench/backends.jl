# Backend adapters (bench/README.md, section 2.1). Each adapter gives the
# kernels the same calls, reports its version and configuration, confirms that
# its configuration took effect, and states the rounding depth and underflow
# weight that justify its accuracy bound (section 3.1). Standard library and
# InnerBLAS only, so that the test suite can include it; the MKL backend loads
# MKL.jl from the benchmark environment when it is prepared.

using InnerBLAS
using LinearAlgebra

abstract type Backend end

"""
    InnerBLASBackend()

The InnerBLAS kernels with their default algorithms. Their bounds use the
depth and underflow weight that the kernels report.
"""
struct InnerBLASBackend <: Backend end

"""
    LibraryBackend <: Backend

A BLAS library behind the `LinearAlgebra.BLAS` wrappers, which forward through
libblastrampoline to one library per process: [`OpenBLASBackend`](@ref) or
[`MKLBackend`](@ref), with one BLAS thread. The kernels are the same calls for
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

const BACKENDS = Dict("innerblas" => InnerBLASBackend(), "openblas" => OpenBLASBackend(),
                      "mkl" => MKLBackend())

function backend_from_name(name::AbstractString)
    haskey(BACKENDS, name) ||
        error("unknown backend $name; known: $(join(sort!(collect(keys(BACKENDS))), ", "))")
    return BACKENDS[name]
end

backend_name(::InnerBLASBackend) = "innerblas"
backend_name(::OpenBLASBackend) = "openblas"
backend_name(::MKLBackend) = "mkl"

# The library's package: its version, and the name that its file names contain.
const OPENBLAS_JLL = Base.PkgId(Base.UUID("4536629a-c528-5b80-bd46-f80d51c5b363"),
                                "OpenBLAS_jll")
const MKL_JLL = Base.PkgId(Base.UUID("856f044c-d86e-5d09-b602-aeab76dc8ba7"), "MKL_jll")
const MKL_JL = Base.PkgId(Base.UUID("33e6dc65-8f57-5167-99aa-e5a354878fb2"), "MKL")
library_package(::OpenBLASBackend) = OPENBLAS_JLL
library_package(::MKLBackend) = MKL_JLL
library_name(::OpenBLASBackend) = "openblas"
library_name(::MKLBackend) = "mkl"

backend_version(::InnerBLASBackend) = string(pkgversion(InnerBLAS))
function backend_version(b::LibraryBackend)
    mod = get(Base.loaded_modules, library_package(b), nothing)
    return mod === nothing ? "unknown" : string(pkgversion(mod))
end

# Each row states the algorithm of its kernel (`innerblas_algorithm`).
backend_config(::InnerBLASBackend) = "default algorithms"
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
bl_dot(::InnerBLASBackend, conj::Bool, x, y) =
    conj ? InnerBLAS.dotc(x, y) : InnerBLAS.dotu(x, y)
bl_axpy!(::InnerBLASBackend, α, x, y) = InnerBLAS.axpy!(α, x, y)
bl_axpby!(::InnerBLASBackend, α, x, β, y) = InnerBLAS.axpby!(α, x, β, y)
bl_scal!(::InnerBLASBackend, α, y) = InnerBLAS.scal!(α, y)
bl_copy!(::InnerBLASBackend, y, x) = InnerBLAS.copy!(y, x)
bl_swap!(::InnerBLASBackend, x, y) = InnerBLAS.swap!(x, y)
bl_fill!(::InnerBLASBackend, y, a) = InnerBLAS.fill!(y, a)
bl_asum(::InnerBLASBackend, x) = InnerBLAS.asum(x)
bl_iamax(::InnerBLASBackend, x) = InnerBLAS.iamax(x)
bl_nrm2(::InnerBLASBackend, x) = InnerBLAS.nrm2(x)
bl_rot!(::InnerBLASBackend, x, y, c, s) = InnerBLAS.rot!(x, y, c, s)
bl_gemv!(::InnerBLASBackend, trans, α, A, x, β, y) = InnerBLAS.gemv!(trans, α, A, x, β, y)
bl_gemv!(::InnerBLASBackend, trans, α, A, x, β, y, ws) =
    with_workspace(InnerBLAS.gemv!, ws, trans, α, A, x, β, y)
bl_gemm!(::InnerBLASBackend, ta, tb, α, A, B, β, C, ws) =
    with_workspace(InnerBLAS.gemm!, ws, ta, tb, α, A, B, β, C)
bl_syrk!(::InnerBLASBackend, herm::Bool, uplo, trans, α, A, β, C, ws) =
    with_workspace(herm ? InnerBLAS.herk! : InnerBLAS.syrk!, ws, uplo, trans, α, A, β, C)
bl_syr2k!(::InnerBLASBackend, herm::Bool, uplo, trans, α, A, B, β, C, ws) =
    with_workspace(herm ? InnerBLAS.her2k! : InnerBLAS.syr2k!, ws, uplo, trans, α, A, B, β,
                   C)
bl_gemmt!(::InnerBLASBackend, uplo, ta, tb, α, A, B, β, C, ws) =
    with_workspace(InnerBLAS.gemmt!, ws, uplo, ta, tb, α, A, B, β, C)
bl_ger!(::InnerBLASBackend, conj::Bool, α, x, y, A) =
    conj ? InnerBLAS.gerc!(α, x, y, A) : InnerBLAS.ger!(α, x, y, A)
function bl_potrf!(::InnerBLASBackend, uplo, A, ws)
    A, info = with_workspace(InnerBLAS.potrf!, ws, uplo, A)
    info == 0 || error("potrf!: the pivot of column $info is not positive")
    return A
end
function bl_getrf!(::InnerBLASBackend, A, ipiv, ws)
    A, ipiv, info = with_workspace(InnerBLAS.getrf!, ws, A, ipiv)
    info == 0 || error("getrf!: the pivot of column $info is zero")
    return (A, ipiv)
end
function bl_trtri!(::InnerBLASBackend, uplo, diag, A, ws)
    A, info = with_workspace(InnerBLAS.trtri!, ws, uplo, diag, A)
    info == 0 || error("trtri!: the diagonal element $info is zero")
    return A
end
function bl_potri!(::InnerBLASBackend, uplo, A, ws)
    A, info = with_workspace(InnerBLAS.potri!, ws, uplo, A)
    info == 0 || error("potri!: the diagonal element $info of the factor is zero")
    return A
end
bl_potrs!(::InnerBLASBackend, uplo, A, B, ws) = with_workspace(InnerBLAS.potrs!, ws, uplo, A, B)
bl_getrs!(::InnerBLASBackend, trans, A, ipiv, B, ws) =
    with_workspace(InnerBLAS.getrs!, ws, trans, A, ipiv, B)
# The blocked form with the vectorized panel, an explicit choice that the
# record states; the suites also time the default algorithm.
harness_geqrf(::Type{T}) where {T} = InnerBLAS.blocked_geqrf(T)
function bl_geqrf!(::InnerBLASBackend, A::AbstractMatrix{T}, tau, ws, work,
                   alg=harness_geqrf(T)) where {T}
    A, tau = ws === nothing ? InnerBLAS.geqrf!(A, tau, alg) : InnerBLAS.geqrf!(A, tau, ws, alg)
    return (A, tau)
end
bl_symm!(::InnerBLASBackend, herm::Bool, side, uplo, α, A, B, β, C, ws) =
    with_workspace(herm ? InnerBLAS.hemm! : InnerBLAS.symm!, ws, side, uplo, α, A, B, β, C)
bl_trsm!(::InnerBLASBackend, side, uplo, trans, diag, α, A, B, ws) =
    with_workspace(InnerBLAS.trsm!, ws, side, uplo, trans, diag, α, A, B)
bl_trmm!(::InnerBLASBackend, side, uplo, trans, diag, α, A, B, ws=nothing) =
    with_workspace(InnerBLAS.trmm!, ws, side, uplo, trans, diag, α, A, B)
bl_symv!(::InnerBLASBackend, herm::Bool, uplo, α, A, x, β, y, ws) =
    with_workspace(herm ? InnerBLAS.hemv! : InnerBLAS.symv!, ws, uplo, α, A, x, β, y)
bl_syr!(::InnerBLASBackend, herm::Bool, uplo, α, x, A) =
    herm ? InnerBLAS.her!(uplo, α, x, A) : InnerBLAS.syr!(uplo, α, x, A)
bl_syr2!(::InnerBLASBackend, herm::Bool, uplo, α, x, y, A) =
    herm ? InnerBLAS.her2!(uplo, α, x, y, A) : InnerBLAS.syr2!(uplo, α, x, y, A)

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
    return InnerBLAS.default_algorithm(f, v, v)
end

"""
    depth_weight(backend, op::Symbol, T, α, dims...; β = 0) -> (D, μ, justified)

The rounding depth `D` and underflow weight `μ` of the backend's `op`
(`:dotc`, `:dotu`, `:axpy!`, `:axpby!`, `:scal!`, `:asum`, `:nrm2`, `:rot!`,
`:gemv!`, `:gemm!`, `:gemmt!`, `:syrk!`, `:herk!`, `:syr2k!`, `:her2k!`, `:ger!` or `:gerc!`) in the compute type `T`, with the scalar `α` (ignored by kernels
without one) and, for `:axpby!` and for `:rot!` with `c = α`, `s = β`, and
whether the bound is justified. The
dimensions are those of `InnerBLAS.rounding_depth`. For InnerBLAS, `alg` is
the algorithm of the call, by default that of `innerblas_algorithm`; the
libraries ignore it.
"""
function depth_weight(::InnerBLASBackend, op::Symbol, ::Type{T}, α, dims::Integer...;
                      β=0, alg=innerblas_algorithm(op, T)) where {T}
    f = getfield(InnerBLAS, op)
    D = InnerBLAS.rounding_depth(f, alg, T, dims...)
    μ = op in (:axpby!, :rot!) ? InnerBLAS.underflow_weight(f, alg, T, α, β, dims...) :
        op in (:axpy!, :scal!, :gemv!, :gemm!, :gemmt!, :syrk!, :herk!, :syr2k!, :her2k!,
               :ger!, :gerc!, :syr!, :her!, :syr2!, :her2!, :symv!, :hemv!, :trmm!, :trsm!, :symm!,
               :hemm!) ?
        InnerBLAS.underflow_weight(f, alg, T, α, dims...) :
        InnerBLAS.underflow_weight(f, alg, T, dims...)
    return (D, Float64(μ), true)
end

function depth_weight(::LibraryBackend, op::Symbol, ::Type{T}, α, dims::Integer...;
                      β=0, alg=nothing) where {T}
    complexT = T <: Complex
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
