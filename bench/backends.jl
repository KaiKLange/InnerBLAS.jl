# Backend adapters (implementation plan, section 2.1). Each adapter gives the
# kernels the same calls, reports its version and configuration, confirms that
# its configuration took effect, and states the rounding depth and underflow
# weight that justify its accuracy bound (section 3.1). Standard library and
# InnerBLAS only, so that the test suite can include it.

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
    OpenBLASBackend()

OpenBLAS through the `LinearAlgebra.BLAS` wrappers, with one BLAS thread. Its
bounds assume classical arithmetic in the input precision: depth `k + 2` for
a real and `2k + 3` for a complex product with inner dimension `k` (plan,
section 3.1). No bound is justified for `nrm2`, whose algorithm OpenBLAS does
not document; its check is diagnostic.
"""
struct OpenBLASBackend <: Backend end

const BACKENDS = Dict("innerblas" => InnerBLASBackend(), "openblas" => OpenBLASBackend())

function backend_from_name(name::AbstractString)
    haskey(BACKENDS, name) ||
        error("unknown backend $name; known: $(join(sort!(collect(keys(BACKENDS))), ", "))")
    return BACKENDS[name]
end

backend_name(::InnerBLASBackend) = "innerblas"
backend_name(::OpenBLASBackend) = "openblas"

backend_version(::InnerBLASBackend) = string(pkgversion(InnerBLAS))
function backend_version(::OpenBLASBackend)
    id = Base.PkgId(Base.UUID("4536629a-c528-5b80-bd46-f80d51c5b363"), "OpenBLAS_jll")
    mod = get(Base.loaded_modules, id, nothing)
    return mod === nothing ? "unknown" : string(pkgversion(mod))
end

backend_config(::InnerBLASBackend) = "algorithm=Reference"
backend_config(::OpenBLASBackend) = string(BLAS.get_config())

"""
    prepare_backend!(backend, peak_flops)

Set the backend to one thread and confirm that the setting took effect. For
OpenBLAS: `BLAS.get_config()` names OpenBLAS, `BLAS.get_num_threads()` is 1,
and a 1024 × 1024 Float64 product runs at most 1.5 times the calibrated
single-caller peak `peak_flops` (plan, section 2.2). A library that ignored
its thread setting would run on two or more cores and exceed this, unless the
calibration underestimated the peak by more than a quarter; the margin
allows for a calibration a little below the true peak, as a short one on a
shared machine can be.
"""
function prepare_backend!(::InnerBLASBackend, peak_flops::Real)
    BLAS.set_num_threads(1)
    return nothing
end

function prepare_backend!(::OpenBLASBackend, peak_flops::Real)
    BLAS.set_num_threads(1)
    libs = [lowercase(basename(l.libname)) for l in BLAS.get_config().loaded_libs]
    any(occursin("openblas", l) for l in libs) ||
        error("LinearAlgebra.BLAS forwards to $(libs), not to OpenBLAS")
    BLAS.get_num_threads() == 1 || error("OpenBLAS runs $(BLAS.get_num_threads()) threads")
    n = 1024
    A = randn(n, n)
    B = randn(n, n)
    C = zeros(n, n)
    mul!(C, A, B)
    t = minimum(@elapsed(mul!(C, A, B)) for _ in 1:3)
    rate = 2n^3 / t
    rate <= 1.5 * peak_flops ||
        error("OpenBLAS dgemm ran at $(round(rate / 1e9; digits=1)) GFLOP/s, above the " *
              "single-caller peak of $(round(peak_flops / 1e9; digits=1)); " *
              "it does not run on one thread")
    return nothing
end

# Kernel calls. `conj` selects dotc over dotu; for real data both are dot.
bl_dot(::InnerBLASBackend, conj::Bool, x, y) = conj ? InnerBLAS.dotc(x, y) : InnerBLAS.dotu(x, y)
bl_axpy!(::InnerBLASBackend, α, x, y) = InnerBLAS.axpy!(α, x, y)
bl_nrm2(::InnerBLASBackend, x) = InnerBLAS.nrm2(x)
bl_gemv!(::InnerBLASBackend, trans, α, A, x, β, y) = InnerBLAS.gemv!(trans, α, A, x, β, y)

function bl_dot(::OpenBLASBackend, conj::Bool, x::AbstractVector{T}, y) where {T}
    T <: Real && return BLAS.dot(x, y)
    return conj ? BLAS.dotc(x, y) : BLAS.dotu(x, y)
end
bl_axpy!(::OpenBLASBackend, α, x::AbstractVector{T}, y) where {T} = BLAS.axpy!(T(α), x, y)
bl_nrm2(::OpenBLASBackend, x) = BLAS.nrm2(x)
function bl_gemv!(::OpenBLASBackend, trans, α, A::AbstractMatrix{T}, x, β, y) where {T}
    return BLAS.gemv!(trans, T(α), A, x, T(β), y)
end

"""
    innerblas_algorithm(op::Symbol, T) -> InnerBLAS.Algorithm

The algorithm that InnerBLAS's `op` uses by default for arrays of element
type `T`.
"""
function innerblas_algorithm(op::Symbol, ::Type{T}) where {T}
    f = getfield(InnerBLAS, op)
    v = zeros(T, 0)
    op === :nrm2 && return InnerBLAS.default_algorithm(f, v)
    op === :gemv! && return InnerBLAS.default_algorithm(f, zeros(T, 0, 0), v, v)
    return InnerBLAS.default_algorithm(f, v, v)
end

"""
    depth_weight(backend, op::Symbol, T, α, dims...) -> (D, μ, justified)

The rounding depth `D` and underflow weight `μ` of the backend's `op`
(`:dotc`, `:dotu`, `:axpy!`, `:nrm2` or `:gemv!`) in the compute type `T`,
with the scalar `α` (ignored by kernels without one), and whether the bound is
justified. The dimensions are those of `InnerBLAS.rounding_depth`.
"""
function depth_weight(::InnerBLASBackend, op::Symbol, ::Type{T}, α, dims::Integer...) where {T}
    f = getfield(InnerBLAS, op)
    alg = innerblas_algorithm(op, T)
    D = InnerBLAS.rounding_depth(f, alg, T, dims...)
    μ = op in (:axpy!, :gemv!) ? InnerBLAS.underflow_weight(f, alg, T, α, dims...) :
        InnerBLAS.underflow_weight(f, alg, T, dims...)
    return (D, Float64(μ), true)
end

function depth_weight(::OpenBLASBackend, op::Symbol, ::Type{T}, α, dims::Integer...) where {T}
    complexT = T <: Complex
    if op === :nrm2
        # Up to four roundings per real component in a scaled sum of squares,
        # then the square root and the scaling: an assumption, not a bound.
        m = complexT ? 2 * dims[1] : dims[1]
        return (4m + 2, 1.0, false)
    end
    k = op === :axpy! ? 1 : op === :gemv! ? dims[2] : dims[1]
    D = complexT ? 2k + 3 : k + 2
    # The classical product with α applied after the accumulation (plan,
    # section 3.1); the inputs of the harness do not underflow.
    a = op in (:axpy!, :gemv!) ? α : one(T)
    μ = complexT ? sqrt(2) * (2k * (abs(real(a)) + abs(imag(a))) + 4) : abs(a) * k + 2
    return (D, nextfloat(Float64(μ)), true)
end
