# Utilities shared by the kernel tests: the floating-point environment check,
# error bounds in higher precision, the report of the largest error ratios,
# size grids, array layouts, NaN-filled and guarded buffers, exceptional values,
# bitwise comparison, allocation checks and concurrent calls.
# The bounds follow doc/design.md, section 1, and the theory,
# chapters "Rounding-error analysis" and "Testing kernels".
@testsetup module TestUtils

using InnerBLAS
using LinearAlgebra
using Random
using Test
using AllocCheck: check_allocs

export assert_fp_environment
export unit_roundoff, smallest_subnormal, reference_type, to_reference
export gamma_bound, complex_factor, product_bound, library_depth, library_solve_depth, library_bound
export storage_bound, mixed_library_bound
export error_ratio, abs_dot, abs_matvec
export WorstRatios, record!, report
export sizes_upto, random_sizes, test_randn
export GenericVector, GenericMatrix, vector_variants, matrix_variants
export nan_value, nan_filled, poison_value, poison_filled
export EXCEPTIONAL_VALUES, exceptional_copies, value_class, classes_match
export GuardedBuffer, workspace_view, guards_intact
export bits_equal, components, rounding_close, allocations, concurrent_results_match
export fma_dot_written, fma_axpy_written, scale_written, written_divide
export op_matrix, blocked_reference, residual_ratio, lapack_copy
export pin_tuned_profiles!

"""
    pin_tuned_profiles!(register_file = :avx2)

Store the table profile of `register_file` as the profile of `Tuned()` and
`tuned_profile` for the four BLAS types in this process, unless an earlier
call has measured or stored one. An item that resolves the profile calls
this first: it then compiles one known tile for each type in place of
every candidate of the measurement, and covers the same tile on every
machine, one that differs from the default tile. The measurement has its
own items, "Tuned: the profile is measured once per process", in a process
of its own, and "gemm profiles: measured".
"""
function pin_tuned_profiles!(register_file::Symbol=:avx2)
    for (T, slot) in ((Float32, :f32), (Float64, :f64), (ComplexF32, :c32), (ComplexF64, :c64))
        InnerBLAS.cached_profile!(() -> InnerBLAS.gemm_profile(T, register_file),
                                  getfield(InnerBLAS.TUNED_PROFILES, slot)())
    end
    return nothing
end

op_matrix(c::Char, A::AbstractMatrix) = c == 'N' ? A : c == 'T' ? transpose(A) : adjoint(A)

# A copy of `A` in an element type of LAPACK, for the comparisons of the
# Float16 factorizations: Float32 or ComplexF32 for Float16 or ComplexF16
# data, the element type of `A` otherwise.
lapack_copy(A::AbstractArray{Float16}) = Array{Float32}(A)
lapack_copy(A::AbstractArray{ComplexF16}) = Array{ComplexF32}(A)
lapack_copy(A::AbstractArray) = copy(A)

# `Reference` applied to the blocks of kc steps one after the other: the first
# block with β, the later ones with a real 1.
function blocked_reference(ta, tb, α, A, B, β, C, kc)
    k = ta == 'N' ? size(A, 2) : size(A, 1)
    k == 0 && return InnerBLAS.gemm!(ta, tb, α, A, B, β, C, InnerBLAS.Reference())
    pc = 1
    while pc <= k
        kb = min(kc, k - pc + 1)
        Ab = ta == 'N' ? A[:, pc:(pc + kb - 1)] : A[pc:(pc + kb - 1), :]
        Bb = tb == 'N' ? B[pc:(pc + kb - 1), :] : B[:, pc:(pc + kb - 1)]
        InnerBLAS.gemm!(ta, tb, α, Ab, Bb, pc == 1 ? β : one(real(β)), C, InnerBLAS.Reference())
        pc += kb
    end
    return C
end

# Maximum componentwise residual-to-bound ratio, including exact-zero bounds.
residual_ratio(res, bound) =
    maximum((iszero(r) ? 0.0 : iszero(b) ? Inf : Float64(abs(r) / b)
             for (r, b) in zip(res, bound)); init=0.0)

"""
    test_randn(rng, T, dims...)

Normal test samples from an explicit RNG. Use `StableRNG` for reproducible
inputs across Julia versions. Complex samples use alternating real component
draws in column-major order, divided by `sqrt(real(T)(2))`; they do not depend
on Random's complex sampler.
"""
function test_randn(rng::AbstractRNG, ::Type{T}, dims::Integer...) where {T}
    T <: Real && return randn(rng, T, dims...)
    R = real(T)
    return T[complex(randn(rng, R), randn(rng, R)) / sqrt(R(2))
             for _ in CartesianIndices(dims)]
end

"""
    fma_dot_written(s, a, b)

`s + a*b` as the kernels document it, written out with `fma` on components
independently of `InnerBLAS.fma_dot`: a complex product adds the product of
the real parts first, `sr = fma(-ai, bi, fma(ar, br, sr))` and
`si = fma(ai, br, fma(ar, bi, si))`; a real factor gives one `fma` per
component. Scalar fusion uses `InnerBLAS.fma`, including its Float16 and
subnormal rules; the complex composition is written independently.
"""
fma_dot_written(s::Real, a::Real, b::Real) = InnerBLAS.fma(a, b, s)
function fma_dot_written(s::Complex, a::Complex, b::Complex)
    sr, si = reim(s)
    ar, ai = reim(a)
    br, bi = reim(b)
    return complex(InnerBLAS.fma(-ai, bi, InnerBLAS.fma(ar, br, sr)),
                   InnerBLAS.fma(ai, br, InnerBLAS.fma(ar, bi, si)))
end
fma_dot_written(s::Complex, a::Real, b::Complex) =
    complex(InnerBLAS.fma(a, real(b), real(s)), InnerBLAS.fma(a, imag(b), imag(s)))
fma_dot_written(s::Complex, a::Complex, b::Real) =
    complex(InnerBLAS.fma(real(a), b, real(s)), InnerBLAS.fma(imag(a), b, imag(s)))
fma_dot_written(s::Complex, a::Real, b::Real) = complex(InnerBLAS.fma(a, b, real(s)), imag(s))

"""
    fma_axpy_written(α, x, y)

`α*x + y` as the kernels document it, written out independently of
`InnerBLAS.fma_axpy`: for complex `α` and `x` the product with the imaginary
part of `α` is added first, `yr = fma(αr, xr, fma(-αi, xi, yr))` and
`yi = fma(αr, xi, fma(αi, xr, yi))`; a real `α` or `x` gives one `fma` per
component of `y`. Scalar fusion uses `InnerBLAS.fma`.
"""
fma_axpy_written(α::Real, x::Real, y::Real) = InnerBLAS.fma(α, x, y)
function fma_axpy_written(α::Complex, x::Complex, y::Complex)
    αr, αi = reim(α)
    xr, xi = reim(x)
    yr, yi = reim(y)
    return complex(InnerBLAS.fma(αr, xr, InnerBLAS.fma(-αi, xi, yr)),
                   InnerBLAS.fma(αr, xi, InnerBLAS.fma(αi, xr, yi)))
end
fma_axpy_written(α::Real, x::Complex, y::Complex) =
    complex(InnerBLAS.fma(α, real(x), real(y)), InnerBLAS.fma(α, imag(x), imag(y)))
fma_axpy_written(α::Complex, x::Real, y::Complex) =
    complex(InnerBLAS.fma(real(α), x, real(y)), InnerBLAS.fma(imag(α), x, imag(y)))
fma_axpy_written(α::Real, x::Real, y::Complex) = complex(InnerBLAS.fma(α, x, real(y)), imag(y))

"""
    scale_written(β, y)

`β*y` as the kernels document it, written out independently of
`InnerBLAS.scale`: for complex `β` and `y`, `tr = fma(-βi, yi, βr*yr)` and
`ti = fma(βi, yr, βr*yi)`; a real factor multiplies each component of the
other once. Scalar fusion uses `InnerBLAS.fma`.
"""
scale_written(β::Real, y::Real) = β * y
scale_written(β::Real, y::Complex) = complex(β * real(y), β * imag(y))
scale_written(β::Complex, y::Real) = complex(real(β) * y, imag(β) * y)
function scale_written(β::Complex, y::Complex)
    βr, βi = reim(β)
    yr, yi = reim(y)
    return complex(InnerBLAS.fma(-βi, yi, βr * yr), InnerBLAS.fma(βi, yr, βr * yi))
end

"""
    written_divide(t, a)

`t / a` as `InnerBLAS.divide` documents it, written out independently: a real
divisor divides each component once, and a complex divisor takes Smith's
algorithm, with the branch of `|ar| >= |ai|` and the other one written
separately. Scalar fusion uses `InnerBLAS.fma`, and no result of an `fma` is
negated, which keeps the sign of an exact zero the same in every evaluation
context (see `InnerBLAS.divide`).
"""
function written_divide(t::Complex, a::Complex)
    fma = InnerBLAS.fma
    if abs(real(a)) >= abs(imag(a))
        r = imag(a) / real(a)
        e = fma(imag(a), r, real(a))
        return complex(fma(imag(t), r, real(t)) / e, fma(-real(t), r, imag(t)) / e)
    else
        r = real(a) / imag(a)
        e = fma(real(a), r, imag(a))
        return complex(fma(real(t), r, imag(t)) / e, fma(imag(t), r, -real(t)) / e)
    end
end
written_divide(t::Complex, a::Real) = complex(real(t) / a, imag(t) / a)
written_divide(t::Real, a::Real) = t / a

include(joinpath(@__DIR__, "support", "fp_environment.jl"))
using .FPEnvironment: assert_fp_environment

# Precision.

"""
    unit_roundoff(T) -> real(T)

`u = eps(real(T)) / 2`, the unit roundoff of the real type of `T`.
"""
unit_roundoff(::Type{T}) where {T} = eps(real(T)) / 2

"""
    smallest_subnormal(T) -> real(T)

`η = nextfloat(zero(real(T)))`, the smallest positive subnormal number.
"""
smallest_subnormal(::Type{T}) where {T} = nextfloat(zero(real(T)))

include(joinpath(@__DIR__, "..", "dev", "check_helpers.jl"))

"""
    to_reference(A) -> Array

A dense copy of `A` with elements converted to `reference_type(eltype(A))`.
Conversion from a binary format to a wider one is exact.
"""
to_reference(A::AbstractArray{T}) where {T} = convert(Array{reference_type(T)}, collect(A))
to_reference(a::Number) = convert(reference_type(typeof(a)), a)

"""
    gamma_bound(D, T) -> real(reference_type(T))

An upper bound on `γ(D) = D u / (1 - D u)` with the unit roundoff `u` of `T`,
computed in the reference precision. Requires nonnegative `D`, `D u < 1`,
and reference precision at least as wide as the element precision.
"""
function gamma_bound(D::Integer, ::Type{T}) where {T}
    R = real(reference_type(T))
    D >= 0 || throw(ArgumentError("rounding depth must be nonnegative"))
    precision(R) >= precision(real(T)) ||
        throw(ArgumentError("reference precision is narrower than the element precision"))
    Du = R(D) * R(unit_roundoff(T))
    Du < 1 || error("γ($D) is undefined for $T: D u = $(Float64(Du)) >= 1")
    iszero(D) && return zero(R)
    # Under these precision and depth limits, Du and 1-Du are exact. One
    # upward step bounds the quotient rounded to nearest.
    return nextfloat(Du / (1 - Du))
end

"""
    product_bound(S, D, K, μ, T) -> Array or Number

The elementwise bound `K γ(D) S + (1 + γ(D))/2 μ η` for data of type `T`, in the
reference precision. `S` is `|α| |op(A)| |op(B)| + |β| |C₀|` or its analogue for
the kernel, computed in the reference precision. `μ` is the kernel's underflow
weight (`InnerBLAS.underflow_weight`): each underflowing rounding adds at most
`η/2`, carried through at most `D` later roundings (theory, proposition on
underflow). For `D u <= 1/2` the second term is at most `μ η`.
"""
function product_bound(S, D::Integer, K, μ, ::Type{T}) where {T}
    R = real(reference_type(T))
    γ = gamma_bound(D, T)
    return K * γ .* S .+ (1 + γ) / 2 * R(μ) * R(smallest_subnormal(T))
end

"""
    library_depth(T, k) -> Int

The depth assumed for a result from `LinearAlgebra.BLAS` of an operation with
inner dimension `k`: `k + 2` for a real product and `2k + 3` for a complex one
(doc/design.md, section 1).
"""
library_depth(::Type{T}, k::Integer) where {T} = T <: Complex ? 2k + 3 : k + 2

"""
    library_solve_depth(T, k) -> Int

Assumed residual depth for a BLAS triangular solve of order `k`: `k + 3`
for real and `2k + 6` for complex data. This reserves two roundings beyond
InnerBLAS's solve model for reciprocal-and-multiply evaluation. It is a test
model, not a guarantee for every BLAS implementation. Check the library
residual against it directly, without underflow or overflow, before comparing
solutions through the absolute inverse (doc/design.md, section 12).
"""
library_solve_depth(::Type{T}, k::Integer) where {T} = T <: Complex ? 2k + 6 : k + 3

"""
    library_bound(S, D, k, T) -> Array or Number

The tolerance `K (γ(D) + γ(D')) S` for comparing a result of depth `D` with a
`LinearAlgebra.BLAS` result of assumed depth `D' = library_depth(T, k)`, with
`K = 1` for a real and `K = 2` for a complex `T`. Valid for inputs whose
evaluation has no underflow or overflow.
"""
function library_bound(S, D::Integer, k::Integer, ::Type{T}) where {T}
    R = real(reference_type(T))
    K = T <: Complex ? R(2) : one(R)
    return K * (gamma_bound(D, T) + gamma_bound(library_depth(T, k), T)) .* S
end

"""
    storage_bound(S, D, K, μ, C, T; roundings = 1) -> Array or Number

The elementwise tolerance for a result computed in `C` to depth `D` and rounded
`roundings` times to the storage type `T`, in the reference precision of the
wider of the two. For accumulated products whose stored partial results are
subsequently only added to, its relative part is `K γ_C(D) S` for the arithmetic,
as `product_bound`, then
`γ_T(r) (1 + K γ_C(D)) S` for `r` storage roundings of the computed value,
whose magnitude without underflow errors is at most `(1 + K γ_C(D)) S`.
The absolute allowance is
`(1 + γ_C(D)) (1 + γ_T(r)) (μ η_C + r v η_T) / 2`, with `v = √2`
for complex storage and `v = 1` for real storage. This propagates compute
underflow through later stores and storage underflow through later arithmetic.
Assume no overflow, gradual underflow, `D u_C < 1` and `r u_T < 1`.
A store count alone does not bound solves or
compositions that multiply stored intermediates by other operands.
With `C == T` and no storage rounding the bound is `product_bound`.
"""
function storage_bound(S, D::Integer, K, μ, ::Type{C}, ::Type{T}; roundings::Integer=1) where {C,T}
    roundings >= 0 || throw(ArgumentError("the number of storage roundings must be nonnegative"))
    R = promote_type(real(reference_type(C)), real(reference_type(T)))
    γc = R(gamma_bound(D, C))
    γt = R(gamma_bound(roundings, T))
    relative = (K * γc + γt * (1 + K * γc)) .* S
    modulus = T <: Complex ? sqrt(R(2)) : one(R)
    underflow = (1 + γc) * (1 + γt) / 2 *
                (R(μ) * R(smallest_subnormal(C)) +
                 R(roundings) * modulus * R(smallest_subnormal(T)))
    return relative .+ underflow
end

"""
    mixed_library_bound(S, D, k, T, L) -> Array or Number

The tolerance `K (γ_T(D) + γ_L(D')) S` for comparing a result of type `T`
and depth `D` with a `LinearAlgebra.BLAS` result of type `L` and assumed
depth `D' = library_depth(L, k)`, computed on exact copies of the operands;
`K` is that of `library_bound`. With `L == T` the bound is `library_bound`.
"""
function mixed_library_bound(S, D::Integer, k::Integer, ::Type{T}, ::Type{L}) where {T,L}
    R = real(reference_type(T))
    K = T <: Complex ? R(2) : one(R)
    return K * (gamma_bound(D, T) + gamma_bound(library_depth(L, k), L)) .* S
end

"""
    error_ratio(computed, exact, bound) -> Float64

Return the largest ratio `|computed - exact| / bound`, evaluated in the
reference precision. The inputs must have matching axes. A zero error gives
0; a nonzero error with a zero bound gives `Inf`. A value above 1 is a failure.
Matching empty inputs give 0.
"""
function error_ratio(computed, exact, bound)
    axes(computed) == axes(exact) == axes(bound) ||
        throw(DimensionMismatch("computed values, reference values and bounds must " *
                                "have matching axes"))
    worst = 0.0
    for (c, e, b) in zip(computed, exact, bound)
        err = abs(to_reference(c) - e)
        r = iszero(err) ? 0.0 : iszero(b) ? Inf : Float64(err / b)
        worst = max(worst, r)
    end
    return worst
end
error_ratio(computed::Number, exact::Number, bound::Number) =
    error_ratio((computed,), (exact,), (bound,))

"""
    abs_dot(x, y) -> real(reference_type)

`Σᵢ |xᵢ| |yᵢ|` in the reference precision, the `S` of an inner product.
"""
abs_dot(x::AbstractVector, y::AbstractVector) =
    sum(abs.(to_reference(x)) .* abs.(to_reference(y));
        init=zero(real(reference_type(eltype(x)))))

"""
    abs_matvec(opA, x) -> Vector

`|op(A)| |x|` in the reference precision, where `opA` is the matrix as used,
for example `transpose(A)`.
"""
abs_matvec(opA::AbstractMatrix, x::AbstractVector) =
    abs.(to_reference(opA)) * abs.(to_reference(x))

# Report of the largest error ratios.

"""
    WorstRatios()

The largest ratio of error to bound seen for each key, such as a kernel and
an element type. A depth or weight that is too loose shows as a small ratio,
and one that is wrong as a ratio above 1.
"""
struct WorstRatios
    ratios::Dict{Any,Float64}
end
WorstRatios() = WorstRatios(Dict{Any,Float64}())

"""
    record!(w::WorstRatios, key, ratio) -> ratio

Record `ratio` under `key` and return it, so that a test can write
`@test record!(w, key, error_ratio(...)) <= 1`.
"""
function record!(w::WorstRatios, key, ratio::Real)
    w.ratios[key] = max(get(w.ratios, key, 0.0), Float64(ratio))
    return ratio
end

"""
    report(w::WorstRatios, title) -> String

Log the recorded ratios, one line per key in sorted order, and return the
text.
"""
function report(w::WorstRatios, title::AbstractString)
    lines = sort!([string(k) * ": " * string(round(r; sigdigits=3)) for (k, r) in w.ratios])
    text = join(lines, "\n")
    @info "$title: largest ratio of error to bound\n$text"
    return text
end

# Sizes.

"""
    sizes_upto(U, W) -> UnitRange

Every size from 0 to `3 U W`, where `U` is the unroll width and `W` the vector
width: every remainder with zero, one and two main-loop iterations.
"""
sizes_upto(U::Integer, W::Integer) = 0:(3 * U * W)

"""
    random_sizes(rng, count, lo, hi) -> Vector{Int}

`count` sorted sizes drawn uniformly from `lo:hi`.
"""
random_sizes(rng::AbstractRNG, count::Integer, lo::Integer, hi::Integer) =
    sort!(rand(rng, lo:hi, count))

# Layouts.

"""
    GenericVector(data)

A vector that supports only indexing, with no strided storage, so that a kernel
takes its generic path.
"""
struct GenericVector{T} <: AbstractVector{T}
    data::Vector{T}
end
Base.size(v::GenericVector) = size(v.data)
Base.getindex(v::GenericVector, i::Int) = v.data[i]
Base.setindex!(v::GenericVector, x, i::Int) = (v.data[i] = x; v)

"""
    GenericMatrix(data)

A matrix that supports only indexing, with no strided storage.
"""
struct GenericMatrix{T} <: AbstractMatrix{T}
    data::Matrix{T}
end
Base.size(A::GenericMatrix) = size(A.data)
Base.getindex(A::GenericMatrix, i::Int, j::Int) = A.data[i, j]
Base.setindex!(A::GenericMatrix, x, i::Int, j::Int) = (A.data[i, j] = x; A)

"""
    vector_variants(x::Vector) -> Vector{Pair{String,AbstractVector}}

Vectors with the values of `x` in different layouts: contiguous, stride 2, a
unit-stride view offset by one element (so that it does not start on an
aligned address), a reversed view (stride -1), and a generic vector. Each
variant has its own storage, so a kernel may overwrite it.
"""
function vector_variants(x::Vector{T}) where {T}
    n = length(x)
    s2 = zeros(T, 2n); v2 = view(s2, 1:2:(2n - 1)); copyto!(v2, x)
    s1 = zeros(T, n + 1); v1 = view(s1, 2:(n + 1)); copyto!(v1, x)
    sr = zeros(T, n); vr = view(sr, n:-1:1); copyto!(vr, x)
    return ["contiguous" => copy(x), "stride 2" => v2, "offset 1" => v1,
            "reversed" => vr, "generic" => GenericVector(copy(x))]
end

"""
    matrix_variants(A::Matrix) -> Vector{Pair{String,AbstractMatrix}}

Matrices with the values of `A` in different layouts: contiguous, a submatrix
view whose leading dimension exceeds its row count and whose first element is
not the first of its parent, a view with row stride 2, and a generic matrix.
"""
function matrix_variants(A::Matrix{T}) where {T}
    m, n = size(A)
    P = zeros(T, m + 3, n + 2); Vs = view(P, 2:(m + 1), 2:(n + 1)); copyto!(Vs, A)
    Q = zeros(T, 2m, n); Vr = view(Q, 1:2:(2m - 1), :); copyto!(Vr, A)
    return ["contiguous" => copy(A), "submatrix" => Vs, "row stride 2" => Vr,
            "generic" => GenericMatrix(copy(A))]
end

# Buffers.

"""
    nan_value(T)

A NaN of type `T`; for a complex type both parts are NaN.
"""
nan_value(::Type{T}) where {T<:Real} = T(NaN)
nan_value(::Type{Complex{T}}) where {T} = Complex{T}(NaN, NaN)

"""
    nan_filled(T, dims...) -> Array

An array filled with `nan_value(T)`: an output that a kernel must not read, or
an input that a quick path must not read.
"""
nan_filled(::Type{T}, dims::Integer...) where {T} = fill(nan_value(T), dims...)

"""
    poison_value(T)

The value of type `T` with which an output that a kernel must not read is
filled: `nan_value(T)` for a floating-point or complex type, `typemin(T)`
for an integer type and `typemin(T) // 1` for a `Rational{T}`, values that
no test input produces and that a read would carry into the result. A number
type with further components, such as a dual number, adds a method whose
value and every partial are NaN.
"""
poison_value(::Type{T}) where {T<:AbstractFloat} = nan_value(T)
poison_value(::Type{Complex{T}}) where {T} = Complex{T}(poison_value(T), poison_value(T))
poison_value(::Type{T}) where {T<:Integer} = typemin(T)
poison_value(::Type{Rational{T}}) where {T} = typemin(T) // one(T)

"""
    poison_filled(T, dims...) -> Array

An array filled with `poison_value(T)`.
"""
poison_filled(::Type{T}, dims::Integer...) where {T} = fill(poison_value(T), dims...)

"""
    EXCEPTIONAL_VALUES

`(Inf, -Inf, NaN)`, the values that the exceptional-value tests place in the
operands.
"""
const EXCEPTIONAL_VALUES = (Inf, -Inf, NaN)

"""
    exceptional_copies(A; positions) -> Vector

Copies of the array `A`, each with one element replaced: every value of
[`EXCEPTIONAL_VALUES`](@ref) at each specified linear index, in the real part
and, for a complex `A`, in the imaginary part. The default positions are the
first, middle and last entries; duplicates are removed.
"""
function exceptional_copies(A::AbstractArray{T};
                            positions=(1, cld(length(A), 2), length(A))) where {T}
    copies = typeof(A)[]
    isempty(A) && return copies
    for v in EXCEPTIONAL_VALUES, p in unique(positions),
        part in (T <: Complex ? (1, 2) : (1,))
        C = copy(A)
        C[p] = _replace_part(C[p], part, v)
        push!(copies, C)
    end
    return copies
end

_replace_part(a::Real, _, v) = oftype(a, v)
function _replace_part(a::Complex, part, v)
    part == 1 && return complex(oftype(real(a), v), imag(a))
    return complex(real(a), oftype(imag(a), v))
end

"""
    value_class(a)

`:nan`, `:posinf`, `:neginf` or `:finite` for a real `a`, and the pair of the
classes of the real and imaginary parts for a complex `a`.
"""
value_class(a::Real) = isnan(a) ? :nan : isinf(a) ? (a > 0 ? :posinf : :neginf) : :finite
value_class(a::Complex) = (value_class(real(a)), value_class(imag(a)))

"""
    classes_match(computed, reference) -> Bool

Whether every element of `computed` has the class of the corresponding element
of `reference`: NaN where the reference is NaN, `±Inf` with the same sign
where the reference is `±Inf`, and finite where it is finite, for each real
component. The finite entries of the tests are small enough that no order of
evaluation overflows, so the class does not depend on the order.
"""
function classes_match(computed, reference)
    size(computed) == size(reference) || return false
    return all(value_class(c) == value_class(r) for (c, r) in zip(computed, reference))
end

const GUARD_BYTE = 0xa5

const GUARD_ALIGN = 128

"""
    GuardedBuffer(len; offset = 0, guard = 256)

Storage for a workspace of `len` bytes whose first byte lies at an address
congruent to `offset` modulo 128, the largest cache line of the supported
targets, surrounded by at least `guard` bytes on each side. The bytes outside
the workspace hold a fixed pattern; [`guards_intact`](@ref) checks that a kernel
wrote only inside the workspace. Offsets `0:align-1` place the workspace at
every address residue modulo any `align` that divides 128.
"""
struct GuardedBuffer
    storage::Vector{UInt8}
    first::Int
    len::Int
end
function GuardedBuffer(len::Integer; offset::Integer=0, guard::Integer=256)
    0 <= offset < GUARD_ALIGN ||
        throw(ArgumentError("offset must be in 0:$(GUARD_ALIGN - 1)"))
    storage = fill(GUARD_BYTE, GUARD_ALIGN + guard + offset + len + guard)
    base = UInt(pointer(storage)) + guard
    shift = Int((-base) & UInt(GUARD_ALIGN - 1))
    return GuardedBuffer(storage, shift + guard + offset + 1, len)
end

"""
    workspace_view(g::GuardedBuffer)

The workspace inside `g`, a contiguous view of a `Vector{UInt8}`.
"""
workspace_view(g::GuardedBuffer) = view(g.storage, g.first:(g.first + g.len - 1))

"""
    guards_intact(g::GuardedBuffer) -> Bool

Whether every byte outside the workspace still holds the guard pattern.
"""
function guards_intact(g::GuardedBuffer)
    for i in eachindex(g.storage)
        g.first <= i < g.first + g.len && continue
        g.storage[i] == GUARD_BYTE || return false
    end
    return true
end

# Comparison.

_bits(x::Float64) = reinterpret(UInt64, x)
_bits(x::Float32) = reinterpret(UInt32, x)
_bits(x::Float16) = reinterpret(UInt16, x)
_bits(x) = x

"""
    components(a) -> Tuple

The primitive components of the number `a` in a fixed order: `a` itself for a
primitive type or a type without a bit pattern such as `BigFloat`; the real
and imaginary parts of a complex number; the numerator and denominator of a
rational; and for another number type, the components of its fields in
field order, with a tuple or array field flattened element by element, so
that a dual number gives its value followed by its partials.
"""
components(a::Number) =
    isprimitivetype(typeof(a)) || !isstructtype(typeof(a)) || fieldcount(typeof(a)) == 0 ?
    (a,) : _flatten(ntuple(i -> getfield(a, i), fieldcount(typeof(a))))
components(a::Complex) = (components(real(a))..., components(imag(a))...)
components(a::Rational) = (a.num, a.den)
components(a::BigFloat) = (a,)
components(a::BigInt) = (a,)
components(a::Union{Tuple,AbstractArray}) = _flatten(a)
_flatten(xs) = isempty(xs) ? () : (components(first(xs))..., _flatten(Base.tail(Tuple(xs)))...)

"""
    bits_equal(a, b; nan_bits = true) -> Bool

Whether `a` and `b` are bitwise identical: numbers, or arrays of the same size
compared element by element. Numbers of the same type compare component by
component (`components`), so `0.0` and `-0.0` differ, and NaNs are equal only
with the same sign and payload. With `nan_bits = false`, a NaN component
equals any NaN: the sign and payload of a NaN result of arithmetic depend on
the instructions the compiler selects, for example on whether a negation is
applied to the NaN operand, and are not part of the results that kernels
guarantee. Components without a bit pattern compare with `isequal`.
"""
function bits_equal(a::Number, b::Number; nan_bits::Bool=true)
    typeof(a) === typeof(b) || return false
    return all(_part_equal(p, q, nan_bits) for (p, q) in zip(components(a), components(b)))
end
function bits_equal(a::AbstractArray, b::AbstractArray; nan_bits::Bool=true)
    size(a) == size(b) || return false
    return all(bits_equal(x, y; nan_bits) for (x, y) in zip(a, b))
end
_part_equal(p, q, nan_bits) =
    (!nan_bits && p isa AbstractFloat && isnan(p) && isnan(q)) || isequal(_bits(p), _bits(q))

"""
    rounding_close(computed, reference, terms) -> Bool
    rounding_close(computed, reference, operands::Tuple) -> Bool

Whether `computed` agrees with `reference`, a result of the same call by
another schedule, up to the rounding of sums of `terms` terms in another
order: numbers, or arrays of the same size compared element by element. Two
elements agree when they are equal (`isequal`, so an element that neither
call wrote and a NaN in both agree) or differ by at most
`min(4 (terms + 2) ε, 0.05)` times the largest finite magnitude of `reference`, or times one when that is
smaller, where `ε` is the epsilon of the real type of the elements. With a
tuple of operands, `terms` is the largest dimension of its arrays.

The bound is that of `Fast`, which permits another association than the
reference, for operands whose products do not cancel to less than the
largest element. It is a check of the selected route, not an error analysis:
a wrong flag, a wrong tail or a read of unreferenced storage gives an error
of the size of the result or a NaN in one result only.
"""
function rounding_close(computed, reference, terms::Integer)
    size(computed) == size(reference) || return false
    R = real(float(promote_type(eltype(computed), eltype(reference))))
    scale = one(R)
    for r in reference
        a = abs(r)
        isfinite(a) && (scale = max(scale, a))
    end
    # These route checks use well-scaled fixtures. Even a long low-precision
    # reduction must retain the leading digits of its largest result.
    tol = min(4 * (terms + 2) * Float64(eps(R)), 0.05) * scale
    return all(isequal(c, r) || abs(c - r) <= tol for (c, r) in zip(computed, reference))
end
function rounding_close(computed, reference, operands::Tuple)
    terms = 0
    for a in operands
        a isa AbstractArray && (terms = max(terms, maximum(size(a); init=0)))
    end
    return rounding_close(computed, reference, terms)
end

# Allocations.

"""
    allocations(f, argtypes...) -> Vector

The allocation sites that AllocCheck finds in `f` compiled for `argtypes`,
ignoring those on error paths. An empty result proves that the compiled
method allocates nothing.
"""
allocations(f, argtypes::Type...) = check_allocs(f, Tuple{argtypes...})

# Concurrency.

"""
    concurrent_results_match(call, make_output, inputs; ntasks, repeats) -> Bool

Run `call(out)` once, then `repeats` times in each of `ntasks` concurrent
tasks. Each task owns an output from `make_output()` and shares the arrays in
`inputs`. The call must restore any output it reads and return its result.
Return whether every result matches the first result bit for bit and the
inputs remain unchanged. Wait for every task before returning or propagating
task failures.

With one Julia thread, tasks can interleave but cannot execute in parallel.
"""
function concurrent_results_match(call, make_output, inputs::Tuple;
                                  ntasks::Integer=2 * Threads.nthreads(),
                                  repeats::Integer=10)
    assert_fp_environment()
    before = deepcopy(inputs)
    alone = deepcopy(call(make_output()))
    tasks = @sync map(1:ntasks) do _
        Threads.@spawn begin
            out = make_output()
            ok = true
            for _ in 1:repeats
                ok &= bits_equal(call(out), alone)
            end
            ok
        end
    end
    results_ok = all(fetch, tasks)
    inputs_ok = all(bits_equal(a, b) for (a, b) in zip(inputs, before))
    return results_ok && inputs_ok
end

end
