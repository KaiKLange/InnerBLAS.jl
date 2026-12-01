# The accuracy check of every measured case (bench/README.md, section 1.3):
# the backend's output is compared with a result computed in higher
# precision, with the deterministic bound `K γ(D) S + (1 + γ(D))/2 μ η` of the
# backend's depth and weight. The higher-precision result is computed element
# by element, with the arithmetic of the InnerBLAS reference kernels on
# converted scalars, so that large cases do not hold arrays of BigFloat.
# Standard library and InnerBLAS only.

include(joinpath(@__DIR__, "..", "dev", "check_helpers.jl"))

"""
    CheckResult

The outcome of an accuracy check: the depth and whether the backend's bound is
justified, the flag (`"ok"`, `"loose"`, `"inconclusive"` or `"diagnostic"`),
the largest ratio of error to the deterministic bound and to the probabilistic
bound with parameter `λ`, over all checked results, the number of rounding-error
terms that the probabilistic model covers, and the number of results checked.
`passed` is false for non-finite errors, for violated exact output invariants,
or for a ratio above 1 under a justified, defined bound.
"""
struct CheckResult
    depth::Int
    justified::Bool
    flag::String
    ratio::Float64
    prob_ratio::Float64
    terms::Int
    passed::Bool
    results::Int
end

function check_fields(r::CheckResult)
    return Dict{String,Any}("depth" => r.depth, "bound_justified" => r.justified,
                            "check_flag" => r.flag, "error_ratio" => r.ratio,
                            "prob_error_ratio" => r.prob_ratio, "prob_terms" => r.terms,
                            "check_passed" => r.passed, "checked_results" => r.results)
end

# The bound K γ S + (1 + γ)/2 μ η and its probabilistic counterpart, in the
# reference precision R. Returns (bound, prob_bound); a bound is NaN where γ
# is undefined.
function bounds(::Type{T}, D::Integer, K, μ::Real, λ::Real) where {T}
    R = real(reference_type(T))
    u = R(eps(real(T))) / 2
    η = R(nextfloat(zero(real(T))))
    Du = D * u
    γ = Du < 1 ? Du / (1 - Du) : R(NaN)
    γp = R(gamma_prob(D, Float64(u), λ))
    return (S -> K * γ * S + (1 + γ) / 2 * R(μ) * η,
            S -> K * γp * S + (1 + γp) / 2 * R(μ) * η)
end


ratio(err, bound) = !isfinite(err) ? Inf : iszero(err) ? 0.0 : isnan(bound) ? NaN : iszero(bound) ? Inf :
                    Float64(err / bound)

max_ratio(a, b) = isinf(a) || isinf(b) ? Inf : max(a, b)
maximum_ratio(f, xs) = mapreduce(f, max_ratio, xs)

function finish(D, justified, u, worst, worst_prob, terms, nresults)
    flag = check_flag(D, u; justified)
    passed = !isinf(worst) && (!(flag in ("ok", "loose")) || worst <= 1)
    return CheckResult(D, justified, flag, worst, worst_prob, terms, passed, nresults)
end

"""
    check(backend, case, ops, result; λ = 6.0) -> CheckResult

Check `result`, the value that `call!(backend, case, ops)` returned on restored
operands, against the higher-precision result.
"""
check(b::Backend, c::Case, ops, result; λ::Real=6.0) = check_results(b, c, ops, [result]; λ)

"""
    check_results(backend, case, ops, results; λ = 6.0) -> CheckResult

Check several results of the same case on operands with the values of `ops`,
such as the results of concurrent callers, against one higher-precision
result: the ratios are the largest over all results. An array result is
copied from its output before the next call overwrites it. An empty set of
results or an output with different axes raises an error; neither provides
a valid comparison.
"""
function check_results(b::Backend, c::Case{DotKernel,T}, ops, results::AbstractVector;
                       λ::Real=6.0) where {T}
    R = reference_type(T)
    op = c.kernel.conj && T <: Complex ? :dotc : :dotu
    D, μ, justified = depth_weight(b, op, T, one(T), c.n)
    s = zero(R)
    S = zero(real(R))
    for i in eachindex(ops.x, ops.y)
        a = c.kernel.conj ? conj(R(ops.x[i])) : R(ops.x[i])
        v = R(ops.y[i])
        s = InnerBLAS.fma_dot(s, a, v)
        S += abs(a) * abs(v)
    end
    bound, pbound = bounds(T, D, complex_factor(T, 1, 0), μ, λ)
    errs = [abs(R(r) - s) for r in results]
    return finish(D, justified, eps(real(T)) / 2, maximum_ratio(e -> ratio(e, bound(S)), errs),
                  maximum_ratio(e -> ratio(e, pbound(S)), errs), counts(c).terms, length(results))
end

function check_results(b::Backend, c::Case{AxpyKernel,T}, ops, results::AbstractVector;
                       λ::Real=6.0) where {T}
    check_result_axes(results, ops.y)
    R = reference_type(T)
    D, μ, justified = depth_weight(b, :axpy!, T, c.alpha, c.n)
    bound, pbound = bounds(T, D, complex_factor(T, c.alpha, 1), μ, λ)
    α = R(c.alpha)
    worst = worst_prob = 0.0
    for i in eachindex(ops.x, ops.y0)
        x = R(ops.x[i])
        y0 = R(ops.y0[i])
        exact = α * x + y0
        S = abs(α) * abs(x) + abs(y0)
        for result in results
            err = abs(R(result[i]) - exact)
            worst = max_ratio(worst, ratio(err, bound(S)))
            worst_prob = max_ratio(worst_prob, ratio(err, pbound(S)))
        end
    end
    return finish(D, justified, eps(real(T)) / 2, worst, worst_prob, counts(c).terms,
                  length(results))
end

function check_results(b::Backend, c::Case{AxpbyKernel,T}, ops, results::AbstractVector;
                       λ::Real=6.0) where {T}
    check_result_axes(results, ops.y)
    R = reference_type(T)
    D, μ, justified = depth_weight(b, :axpby!, T, c.alpha, c.n; β=c.beta)
    bound, pbound = bounds(T, D, complex_factor(T, c.alpha, c.beta), μ, λ)
    α = R(c.alpha)
    β = R(c.beta)
    worst = worst_prob = 0.0
    for i in eachindex(ops.x, ops.y0)
        x = R(ops.x[i])
        y0 = R(ops.y0[i])
        exact = α * x + β * y0
        S = abs(α) * abs(x) + abs(β) * abs(y0)
        for result in results
            err = abs(R(result[i]) - exact)
            worst = max_ratio(worst, ratio(err, bound(S)))
            worst_prob = max_ratio(worst_prob, ratio(err, pbound(S)))
        end
    end
    return finish(D, justified, eps(real(T)) / 2, worst, worst_prob, counts(c).terms,
                  length(results))
end

function check_results(b::Backend, c::Case{ScalKernel,T}, ops, results::AbstractVector;
                       λ::Real=6.0) where {T}
    check_result_axes(results, ops.y)
    R = reference_type(T)
    D, μ, justified = depth_weight(b, :scal!, T, c.alpha, c.n)
    bound, pbound = bounds(T, D, complex_factor(T, c.alpha, 0), μ, λ)
    α = R(c.alpha)
    worst = worst_prob = 0.0
    for i in eachindex(ops.y0)
        y0 = R(ops.y0[i])
        S = abs(α) * abs(y0)
        for result in results
            err = abs(R(result[i]) - α * y0)
            worst = max_ratio(worst, ratio(err, bound(S)))
            worst_prob = max_ratio(worst_prob, ratio(err, pbound(S)))
        end
    end
    return finish(D, justified, eps(real(T)) / 2, worst, worst_prob, counts(c).terms,
                  length(results))
end

function check_results(b::Backend, c::Case{AsumKernel,T}, ops, results::AbstractVector;
                       λ::Real=6.0) where {T}
    R = real(reference_type(T))
    D, μ, justified = depth_weight(b, :asum, T, one(T), c.n)
    exact = zero(R)
    for v in ops.x
        exact += abs(R(real(v))) + abs(R(imag(v)))
    end
    bound, pbound = bounds(T, D, 1, μ, λ)
    errs = [abs(R(r) - exact) for r in results]
    return finish(D, justified, eps(real(T)) / 2,
                  maximum_ratio(e -> ratio(e, bound(exact)), errs),
                  maximum_ratio(e -> ratio(e, pbound(exact)), errs), counts(c).terms,
                  length(results))
end

function check_results(b::Backend, c::Case{RotKernel,T}, ops, results::AbstractVector;
                       λ::Real=6.0) where {T}
    all(r -> r isa Tuple && length(r) == 2, results) ||
        throw(DimensionMismatch("rot!: each result must contain two output vectors"))
    check_result_axes([r[1] for r in results], ops.x)
    check_result_axes([r[2] for r in results], ops.y)
    R = reference_type(T)
    D, μ, justified = depth_weight(b, :rot!, T, c.alpha, c.n; β=c.beta)
    bound, pbound = bounds(T, D, complex_factor(T, c.alpha, c.beta), μ, λ)
    cr = R(c.alpha)
    sr = R(c.beta)
    worst = worst_prob = 0.0
    for i in eachindex(ops.x0, ops.y0)
        x = R(ops.x0[i])
        y = R(ops.y0[i])
        exact = (cr * x + sr * y, cr * y - conj(sr) * x)
        S = (abs(cr) * abs(x) + abs(sr) * abs(y), abs(cr) * abs(y) + abs(sr) * abs(x))
        for result in results, k in 1:2
            err = abs(R(result[k][i]) - exact[k])
            worst = max_ratio(worst, ratio(err, bound(S[k])))
            worst_prob = max_ratio(worst_prob, ratio(err, pbound(S[k])))
        end
    end
    return finish(D, justified, eps(real(T)) / 2, worst, worst_prob, counts(c).terms,
                  length(results))
end

# The kernels without rounding: copies, exchanges, fills and the index of the
# largest entry are compared exactly, with depth 0. A mismatch has the ratio
# Inf.
function exact_check(c::Case{K,T}, matches::AbstractVector{Bool}) where {K,T}
    isempty(matches) && throw(ArgumentError("an accuracy check needs at least one result"))
    worst = all(matches) ? 0.0 : Inf
    return finish(0, true, eps(real(T)) / 2, worst, worst, 0, length(matches))
end

function check_results(b::Backend, c::Case{CopyKernel}, ops, results::AbstractVector;
                       λ::Real=6.0)
    check_result_axes(results, ops.y)
    return exact_check(c, [isequal(collect(r), collect(ops.x)) for r in results])
end
function check_results(b::Backend, c::Case{SwapKernel}, ops, results::AbstractVector;
                       λ::Real=6.0)
    all(r -> r isa Tuple && length(r) == 2, results) ||
        throw(DimensionMismatch("swap!: each result must contain two output vectors"))
    check_result_axes([r[1] for r in results], ops.x)
    check_result_axes([r[2] for r in results], ops.y)
    return exact_check(c, [isequal(collect(r[1]), ops.y0) && isequal(collect(r[2]), ops.x0)
                           for r in results])
end
function check_results(b::Backend, c::Case{FillKernel}, ops, results::AbstractVector;
                       λ::Real=6.0)
    check_result_axes(results, ops.y)
    return exact_check(c, [all(isequal(eltype_of(c)(c.alpha)), r) for r in results])
end
function check_results(b::Backend, c::Case{IamaxKernel}, ops, results::AbstractVector;
                       λ::Real=6.0)
    expected = InnerBLAS.iamax(ops.x, InnerBLAS.Reference())
    return exact_check(c, [r == expected for r in results])
end

function check_results(b::Backend, c::Case{Nrm2Kernel,T}, ops, results::AbstractVector;
                       λ::Real=6.0) where {T}
    R = real(reference_type(T))
    D, μ, justified = depth_weight(b, :nrm2, T, one(T), c.n)
    sumsq = zero(R)
    for v in ops.x
        sumsq += abs2(reference_type(T)(v))
    end
    exact = sqrt(sumsq)
    bound, pbound = bounds(T, D, 1, μ, λ)
    errs = [abs(R(r) - exact) for r in results]
    return finish(D, justified, eps(real(T)) / 2,
                  maximum_ratio(e -> ratio(e, bound(exact)), errs),
                  maximum_ratio(e -> ratio(e, pbound(exact)), errs), counts(c).terms,
                  length(results))
end

function check_results(b::Backend, c::Case{GemvKernel,T}, ops, results::AbstractVector;
                       λ::Real=6.0) where {T}
    check_result_axes(results, ops.y)
    R = reference_type(T)
    D, μ, justified = depth_weight(b, :gemv!, T, c.alpha, c.m, c.n)
    bound, pbound = bounds(T, D, complex_factor(T, c.alpha, c.beta), μ, λ)
    flag = InnerBLAS.op_flag(c.kernel.trans, T)
    α = R(c.alpha)
    β = R(c.beta)
    worst = worst_prob = 0.0
    for i in 1:c.m
        s = zero(R)
        S = zero(real(R))
        for j in 1:c.n
            a = InnerBLAS.op_conj(flag,
                                  R(c.kernel.trans == 'N' ? ops.A[i, j] : ops.A[j, i]))
            v = R(ops.x[j])
            s = InnerBLAS.fma_dot(s, a, v)
            S += abs(a) * abs(v)
        end
        exact = α * s
        S *= abs(α)
        if !iszero(c.beta)
            y0 = R(ops.y0[i])
            exact += β * y0
            S += abs(β) * abs(y0)
        end
        for result in results
            err = abs(R(result[i]) - exact)
            worst = max_ratio(worst, ratio(err, bound(S)))
            worst_prob = max_ratio(worst_prob, ratio(err, pbound(S)))
        end
    end
    return finish(D, justified, eps(real(T)) / 2, worst, worst_prob, counts(c).terms,
                  length(results))
end

# Bound the higher-precision oracle cost by sampling at most this many rows
# and columns. Include both ends and evenly spaced interior indices. This
# grid is also used for factorizations and solves.
const GEMM_CHECK_LINES = 24
function check_lines(len::Integer)
    len <= GEMM_CHECK_LINES && return collect(1:len)
    return unique(round.(Int, range(1, len; length=GEMM_CHECK_LINES)))
end

# Retain the interior grid and bracket the first, middle and last complete
# register tile. A backend with private tiles uses the portable tile as a probe.
function product_lines(len, tile)
    indices = check_lines(len)
    len <= GEMM_CHECK_LINES && return indices
    blocks = (len - 1) ÷ tile
    for b in (1, cld(blocks, 2), blocks)
        1 <= b <= blocks && append!(indices, (b * tile, b * tile + 1))
    end
    return sort!(unique!(indices))
end

matrix_op(flag, A) = flag == 'N' ? A : flag == 'T' ? transpose(A) : adjoint(A)

function projection_terms(k::Union{GemmKernel,GemmtKernel}, o, alpha)
    return ((alpha, matrix_op(k.transA, o.A), matrix_op(k.transB, o.B)),)
end
function projection_terms(k::SyrkKernel, o, alpha)
    A = matrix_op(k.trans, o.A)
    return ((alpha, A, k.herm ? adjoint(A) : transpose(A)),)
end
function projection_terms(k::Syr2kKernel, o, alpha)
    A, B = matrix_op(k.trans, o.A), matrix_op(k.trans, o.B)
    return ((alpha, A, k.herm ? adjoint(B) : transpose(B)),
            (k.herm ? conj(alpha) : alpha, B, k.herm ? adjoint(A) : transpose(A)))
end

# Check C*r = α*A*(B*r) + β*C0*r independently of the sampled dot products.
# For a triangle, grow B*r by one column per row to project only stored entries.
function product_projection(c, ops, results, bound)
    m, n = size(ops.y)
    (min(m, n) == 0 || max(m, n) <= GEMM_CHECK_LINES) && return 0.0
    R = reference_type(eltype(ops.y))
    F = real(R)
    k = c.kernel
    dense = k isa GemmKernel
    lower = !dense && k.uplo == 'L'
    herm = k isa Union{SyrkKernel,Syr2kKernel} && k.herm
    signs = rand(Xoshiro(0x26b15), Bool, n)
    expected, scale = zeros(R, m), zeros(F, m)
    for (alpha, A, B) in projection_terms(k, ops, R(c.alpha))
        iszero(alpha) && continue
        signed = zeros(R, size(B, 1))
        magnitude = zeros(F, length(signed))
        for i in (dense || lower ? (1:m) : (m:-1:1))
            columns = dense ? (i == 1 ? (1:n) : (1:0)) : (i:i)
            for j in columns, p in eachindex(signed)
                v = R(B[p, j])
                signed[p] += signs[j] ? v : -v
                magnitude[p] += abs(v)
            end
            for p in eachindex(signed)
                a = alpha * R(A[i, p])
                expected[i] += a * signed[p]
                scale[i] += abs(a) * magnitude[p]
            end
        end
    end
    worst = 0.0
    for i in 1:m
        columns = dense ? (1:n) : lower ? (1:i) : (i:n)
        if !iszero(c.beta)
            for j in columns
                y = herm && i == j ? real(ops.y0[i, j]) : ops.y0[i, j]
                v = R(c.beta) * R(y)
                expected[i] += signs[j] ? v : -v
                scale[i] += abs(v)
            end
        end
        w = length(columns)
        # Sum the componentwise deterministic bounds, including one underflow
        # allowance per entry. Allow for the reference-precision projection sums.
        limit = w * bound(scale[i] / w) + 32 * eps(F) * (n + k.k + 2) * scale[i]
        for output in results
            actual = sum(j -> signs[j] ? R(output[i, j]) : -R(output[i, j]), columns)
            worst = max_ratio(worst, ratio(abs(actual - expected[i]), limit))
        end
    end
    return worst
end

function product_check_grid(c, T)
    m = c.kernel isa GemmKernel ? c.m : c.n
    alg = InnerBLAS.default_gemm(T)
    alg isa InnerBLAS.Reference && return check_lines(m), check_lines(c.n)
    W, R, NR = typeof(alg.packed).parameters
    return product_lines(m, W * R), product_lines(c.n, NR)
end

function check_results(b::Backend, c::Case{GemmKernel,T}, ops, results::AbstractVector;
                       λ::Real=6.0) where {T}
    check_result_axes(results, ops.y)
    R = reference_type(T)
    kk = c.kernel.k
    D, μ, justified = depth_weight(b, :gemm!, T, c.alpha, c.m, c.n, kk)
    bound, pbound = bounds(T, D, complex_factor(T, c.alpha, c.beta), μ, λ)
    fa = InnerBLAS.op_flag(c.kernel.transA, T)
    fb = InnerBLAS.op_flag(c.kernel.transB, T)
    α = R(c.alpha)
    β = R(c.beta)
    worst = worst_prob = 0.0
    rows, cols = product_check_grid(c, T)
    for j in cols, i in rows
        s = zero(R)
        S = zero(real(R))
        for p in 1:kk
            a = InnerBLAS.op_conj(fa, R(c.kernel.transA == 'N' ? ops.A[i, p] : ops.A[p, i]))
            v = InnerBLAS.op_conj(fb, R(c.kernel.transB == 'N' ? ops.B[p, j] : ops.B[j, p]))
            s = InnerBLAS.fma_dot(s, a, v)
            S += abs(a) * abs(v)
        end
        exact = α * s
        S *= abs(α)
        if !iszero(c.beta)
            y0 = R(ops.y0[i, j])
            exact += β * y0
            S += abs(β) * abs(y0)
        end
        for result in results
            err = abs(R(result[i, j]) - exact)
            worst = max_ratio(worst, ratio(err, bound(S)))
            worst_prob = max_ratio(worst_prob, ratio(err, pbound(S)))
        end
    end
    terms = length(rows) * length(cols) * (kk + 1)
    worst = max_ratio(worst, product_projection(c, ops, results, bound))
    return finish(D, justified, eps(real(T)) / 2, worst, worst_prob, terms,
                  length(results))
end

# The sampled rows and columns of `gemm!`, at the elements of the triangle;
# for herk! of a complex type, the diagonal is the real part, from the real
# part of C, with an imaginary part of zero.
function check_results(b::Backend, c::Case{SyrkKernel,T}, ops, results::AbstractVector;
                       λ::Real=6.0) where {T}
    check_result_axes(results, ops.y)
    R = reference_type(T)
    k = c.kernel
    op = k.herm ? :herk! : :syrk!
    D, μ, justified = depth_weight(b, op, T, c.alpha, c.n, k.k)
    bound, pbound = bounds(T, D, complex_factor(T, c.alpha, c.beta), μ, λ)
    fa = InnerBLAS.op_flag(k.trans, T)
    conj_b = k.herm && T <: Complex
    α = R(c.alpha)
    β = R(c.beta)
    invariant = all(results) do result
        all(CartesianIndices(result)) do index
            i, j = Tuple(index)
            if k.uplo == 'L' ? i < j : i > j
                isequal(result[i, j], ops.y0[i, j])
            else
                !(conj_b && i == j) || iszero(imag(result[i, j]))
            end
        end
    end
    worst = worst_prob = invariant ? 0.0 : Inf
    rows, cols = product_check_grid(c, T)
    lines = sort!(union(rows, cols))
    for j in lines, i in lines
        (k.uplo == 'L' ? i >= j : i <= j) || continue
        s = zero(R)
        S = zero(real(R))
        for p in 1:(k.k)
            a = InnerBLAS.op_conj(fa, R(k.trans == 'N' ? ops.A[i, p] : ops.A[p, i]))
            v = InnerBLAS.op_conj(fa, R(k.trans == 'N' ? ops.A[j, p] : ops.A[p, j]))
            v = conj_b ? conj(v) : v
            s = InnerBLAS.fma_dot(s, a, v)
            S += abs(a) * abs(v)
        end
        y0 = R(ops.y0[i, j])
        if conj_b && i == j
            s = real(s)
            y0 = real(y0)
        end
        exact = α * s
        S *= abs(α)
        if !iszero(c.beta)
            exact += β * y0
            S += abs(β) * abs(y0)
        end
        for result in results
            err = abs(R(result[i, j]) - exact)
            worst = max_ratio(worst, ratio(err, bound(S)))
            worst_prob = max_ratio(worst_prob, ratio(err, pbound(S)))
        end
    end
    terms = length(lines) * (length(lines) + 1) ÷ 2 * (k.k + 1)
    worst = max_ratio(worst, product_projection(c, ops, results, bound))
    return finish(D, justified, eps(real(T)) / 2, worst, worst_prob, terms,
                  length(results))
end

# The sampled elements of the triangle against the exact sum of both
# products and β C; for her2k! of a complex type, the diagonal is the real
# part, with an imaginary part of zero.
function check_results(b::Backend, c::Case{Syr2kKernel,T}, ops, results::AbstractVector;
                       λ::Real=6.0) where {T}
    check_result_axes(results, ops.y)
    R = reference_type(T)
    k = c.kernel
    op = k.herm ? :her2k! : :syr2k!
    D, μ, justified = depth_weight(b, op, T, c.alpha, c.n, k.k)
    bound, pbound = bounds(T, D, complex_factor(T, c.alpha, c.beta), μ, λ)
    conj_b = k.herm && T <: Complex
    α = R(c.alpha)
    α2 = conj_b ? conj(α) : α
    β = R(c.beta)
    inside(i, j) = k.uplo == 'L' ? i >= j : i <= j
    element(M, i, p) = R(k.trans == 'N' ? M[i, p] : M[p, i])
    invariant = all(results) do result
        all(CartesianIndices(result)) do index
            i, j = Tuple(index)
            inside(i, j) ? !(conj_b && i == j) || iszero(imag(result[i, j])) :
            isequal(result[i, j], ops.y0[i, j])
        end
    end
    worst = worst_prob = invariant ? 0.0 : Inf
    rows, cols = product_check_grid(c, T)
    lines = sort!(union(rows, cols))
    for j in lines, i in lines
        inside(i, j) || continue
        s1, s2 = zero(R), zero(R)
        S = zero(real(R))
        for p in 1:(k.k)
            # op(A)[i, p] op(B)ᵀ[p, j] and op(B)[i, p] op(A)ᵀ[p, j], with the
            # conjugations of the flag and of her2k!.
            a, bj = element(ops.A, i, p), element(ops.B, j, p)
            bi, aj = element(ops.B, i, p), element(ops.A, j, p)
            if k.trans != 'N' && T <: Complex && k.herm
                a, bi = conj(a), conj(bi)
            end
            if conj_b
                k.trans == 'N' ? (bj = conj(bj); aj = conj(aj)) : nothing
            end
            s1 += a * bj
            s2 += bi * aj
            S += abs(a) * abs(bj) + abs(bi) * abs(aj)
        end
        exact = α * s1 + α2 * s2
        S *= abs(α)
        y0 = R(ops.y0[i, j])
        if conj_b && i == j
            exact = real(exact)
            y0 = real(y0)
        end
        if !iszero(c.beta)
            exact += β * y0
            S += abs(β) * abs(y0)
        end
        for result in results
            err = abs(R(result[i, j]) - exact)
            worst = max_ratio(worst, ratio(err, bound(S)))
            worst_prob = max_ratio(worst_prob, ratio(err, pbound(S)))
        end
    end
    terms = length(lines) * (length(lines) + 1) ÷ 2 * (2k.k + 1)
    worst = max_ratio(worst, product_projection(c, ops, results, bound))
    return finish(D, justified, eps(real(T)) / 2, worst, worst_prob, terms,
                  length(results))
end

# The sampled rows and columns of `gemm!`, at the elements of the triangle;
# the other triangle keeps its values.
function check_results(b::Backend, c::Case{GemmtKernel,T}, ops, results::AbstractVector;
                       λ::Real=6.0) where {T}
    check_result_axes(results, ops.y)
    R = reference_type(T)
    k = c.kernel
    D, μ, justified = depth_weight(b, :gemmt!, T, c.alpha, c.n, k.k)
    bound, pbound = bounds(T, D, complex_factor(T, c.alpha, c.beta), μ, λ)
    fa, fb = InnerBLAS.op_flag(k.transA, T), InnerBLAS.op_flag(k.transB, T)
    α = R(c.alpha)
    β = R(c.beta)
    inside(i, j) = k.uplo == 'L' ? i >= j : i <= j
    invariant = all(results) do result
        all(index -> inside(Tuple(index)...) || isequal(result[index], ops.y0[index]),
            CartesianIndices(result))
    end
    worst = worst_prob = invariant ? 0.0 : Inf
    rows, cols = product_check_grid(c, T)
    lines = sort!(union(rows, cols))
    for j in lines, i in lines
        inside(i, j) || continue
        s = zero(R)
        S = zero(real(R))
        for p in 1:(k.k)
            a = InnerBLAS.op_conj(fa, R(k.transA == 'N' ? ops.A[i, p] : ops.A[p, i]))
            v = InnerBLAS.op_conj(fb, R(k.transB == 'N' ? ops.B[p, j] : ops.B[j, p]))
            s = InnerBLAS.fma_dot(s, a, v)
            S += abs(a) * abs(v)
        end
        exact = α * s
        S *= abs(α)
        if !iszero(c.beta)
            y0 = R(ops.y0[i, j])
            exact += β * y0
            S += abs(β) * abs(y0)
        end
        for result in results
            err = abs(R(result[i, j]) - exact)
            worst = max_ratio(worst, ratio(err, bound(S)))
            worst_prob = max_ratio(worst_prob, ratio(err, pbound(S)))
        end
    end
    terms = length(lines) * (length(lines) + 1) ÷ 2 * (k.k + 1)
    worst = max_ratio(worst, product_projection(c, ops, results, bound))
    return finish(D, justified, eps(real(T)) / 2, worst, worst_prob, terms,
                  length(results))
end

function check_results(b::Backend, c::Case{SyrKernel,T}, ops, results::AbstractVector;
                       λ::Real=6.0) where {T}
    check_result_axes(results, ops.A)
    R = reference_type(T)
    op = c.kernel.herm ? :her! : :syr!
    D, μ, justified = depth_weight(b, op, T, c.alpha, c.n)
    bound, pbound = bounds(T, D, complex_factor(T, c.alpha, 1), μ, λ)
    α = R(c.alpha)
    worst = worst_prob = 0.0
    lower = c.kernel.uplo == 'L'
    for j in 1:c.n, i in (lower ? (j:c.n) : (1:j))
        xj = R(ops.x[j])
        c.kernel.herm && T <: Complex && (xj = conj(xj))
        xi = R(ops.x[i])
        a0 = R(ops.A0[i, j])
        exact = α * xi * xj + a0
        c.kernel.herm && T <: Complex && i == j && (exact = real(exact))
        S = abs(α) * abs(xi) * abs(xj) + abs(a0)
        for result in results
            err = abs(R(result[i, j]) - exact)
            worst = max_ratio(worst, ratio(err, bound(S)))
            worst_prob = max_ratio(worst_prob, ratio(err, pbound(S)))
        end
    end
    tri = c.n * (c.n + 1) ÷ 2
    return finish(D, justified, eps(real(T)) / 2, worst, worst_prob, 2tri, length(results))
end

# The residual of the factor against the input triangle, on the checked
# lines: `A - L L^H` (lower) or `A - U^H U` (upper), with the bound of the
# depth of the factorization on the products and the element. The other
# triangle must be unchanged and the diagonal real.
function check_results(b::Backend, c::Case{PotrfKernel,T}, ops, results::AbstractVector;
                       λ::Real=6.0) where {T}
    check_result_axes(results, ops.A)
    R = reference_type(T)
    D, μ, justified = depth_weight(b, :potrf!, T, one(real(T)), c.n)
    bound, pbound = bounds(T, D, complex_factor(T, 1, 0), μ, λ)
    lower = c.kernel.uplo == 'L'
    invariant = all(results) do result
        all(CartesianIndices(result)) do index
            i, j = Tuple(index)
            if lower ? i < j : i > j
                isequal(result[i, j], ops.A0[i, j])
            else
                i != j || (iszero(imag(result[i, j])) && real(result[i, j]) > 0)
            end
        end
    end
    worst = worst_prob = invariant ? 0.0 : Inf
    lines = check_lines(c.n)
    for result in results, j in lines, i in lines
        (lower ? i >= j : i <= j) || continue
        s = zero(R)
        S = zero(real(R))
        for p in 1:min(i, j)
            l = lower ? R(result[i, p]) : conj(R(result[p, i]))
            m = lower ? conj(R(result[j, p])) : R(result[p, j])
            s += l * m
            S += abs(l) * abs(m)
        end
        a = R(ops.A0[i, j])
        i == j && (a = real(a))
        err = abs(s - a)
        S += abs(a)
        worst = max_ratio(worst, ratio(err, bound(S)))
        worst_prob = max_ratio(worst_prob, ratio(err, pbound(S)))
    end
    return finish(D, justified, eps(real(T)) / 2, worst, worst_prob, counts(c).terms,
                  length(results))
end

# The left residual of the inverse on the checked lines: `X A - I`, with
# the bound of the depth on the products, and the error of the scaling or
# the division, which reaches the residual multiplied by a diagonal element
# of `A`, in the underflow weight. The other triangle must be unchanged.
function check_results(b::Backend, c::Case{TrtriKernel,T}, ops, results::AbstractVector;
                       λ::Real=6.0) where {T}
    check_result_axes(results, ops.A)
    R = reference_type(T)
    n = c.n
    upper = c.kernel.uplo == 'U'
    unit = c.kernel.diag == 'U'
    D, μ, justified = depth_weight(b, :trtri!, T, one(real(T)), n)
    d = unit ? 1.0 : maximum(i -> Float64(abs(ops.A0[i, i])), 1:n; init=0.0)
    μ = nextfloat(μ + (T <: Complex ? 2 * sqrt(2) : 1.0) * d)
    bound, pbound = bounds(T, D, complex_factor(T, 1, 0), μ, λ)
    stored(i, j) = upper ? i <= j : i >= j
    element(M, i, j) = i == j && unit ? one(R) : stored(i, j) ? R(M[i, j]) : zero(R)
    invariant = all(results) do result
        all(index -> stored(Tuple(index)...) && !(unit && ==(Tuple(index)...)) ||
                     isequal(result[index], ops.A0[index]), CartesianIndices(result))
    end
    worst = worst_prob = invariant ? 0.0 : Inf
    lines = check_lines(n)
    for result in results, j in lines, i in lines
        s = i == j ? -one(R) : zero(R)
        S = zero(real(R))
        for p in (upper ? (i:j) : (j:i))
            x = element(result, i, p)
            a = element(ops.A0, p, j)
            s += x * a
            S += abs(x) * abs(a)
        end
        err = abs(s)
        worst = max_ratio(worst, ratio(err, bound(S)))
        worst_prob = max_ratio(worst_prob, ratio(err, pbound(S)))
    end
    return finish(D, justified, eps(real(T)) / 2, worst, worst_prob, counts(c).terms,
                  length(results))
end

# The two steps of the inverse from a Cholesky factor on the checked lines,
# the hypotheses of the forward bound of the theory: the left residual of
# the backend's trtri on a copy of the factor, which the backend's potri
# composes, and the error of the result against the exact product of that
# inverse with its adjoint, each with the bound of its depth. The other
# triangle must be unchanged and the diagonal real.
# A workspace for the backend's `trtri!` of order `n`: `wst`, which covers the
# call without an algorithm and the default, or a larger one for the bytes
# of the backend's algorithm.
function trtri_workspace(b::InnerBLASBackend, ::Type{T}, n::Integer, wst) where {T}
    alg = backend_algorithm(b, :trtri!, T)
    alg === nothing && return wst
    bytes = InnerBLAS.trtri_workspace_size(T, n, alg)
    return bytes <= length(wst) ? wst : Vector{UInt8}(undef, bytes)
end
trtri_workspace(::Backend, ::Type, n::Integer, wst) = wst
function check_results(b::Backend, c::Case{PotriKernel,T}, ops, results::AbstractVector;
                       λ::Real=6.0) where {T}
    check_result_axes(results, ops.A)
    R = reference_type(T)
    n = c.n
    upper = c.kernel.uplo == 'U'
    X = bl_trtri!(b, c.kernel.uplo, 'N', copy(ops.A0), trtri_workspace(b, T, n, ops.wst))
    K = complex_factor(T, 1, 0)
    D1, μ1, justified1 = depth_weight(b, :trtri!, T, one(real(T)), n)
    d = maximum(i -> Float64(abs(ops.A0[i, i])), 1:n; init=0.0)
    μ1 = nextfloat(μ1 + (T <: Complex ? 2 * sqrt(2) : 1.0) * d)
    D2, μ2, justified2 = depth_weight(b, :potri!, T, one(real(T)), n)
    bound1, pbound1 = bounds(T, D1, K, μ1, λ)
    bound2, pbound2 = bounds(T, D2, K, μ2, λ)
    stored(i, j) = upper ? i <= j : i >= j
    element(M, i, j) = stored(i, j) ? R(M[i, j]) : zero(R)
    invariant = all(results) do result
        all(CartesianIndices(result)) do index
            i, j = Tuple(index)
            stored(i, j) ? (i != j || iszero(imag(result[i, i]))) :
            isequal(result[i, j], ops.A0[i, j])
        end
    end
    worst = worst_prob = invariant ? 0.0 : Inf
    lines = check_lines(n)
    for j in lines, i in lines
        s = i == j ? -one(R) : zero(R)
        S = zero(real(R))
        for p in (upper ? (i:j) : (j:i))
            x, u = element(X, i, p), element(ops.A0, p, j)
            s += x * u
            S += abs(x) * abs(u)
        end
        worst = max_ratio(worst, ratio(abs(s), bound1(S)))
        worst_prob = max_ratio(worst_prob, ratio(abs(s), pbound1(S)))
    end
    for result in results, j in lines, i in lines
        stored(i, j) || continue
        s = zero(R)
        S = zero(real(R))
        for p in max(i, j):n
            x, y = upper ? (element(X, i, p), conj(element(X, j, p))) :
                   (conj(element(X, p, i)), element(X, p, j))
            s += x * y
            S += abs(x) * abs(y)
        end
        err = abs(R(result[i, j]) - s)
        worst = max_ratio(worst, ratio(err, bound2(S)))
        worst_prob = max_ratio(worst_prob, ratio(err, pbound2(S)))
    end
    return finish(max(D1, D2), justified1 && justified2, eps(real(T)) / 2, worst, worst_prob,
                  counts(c).terms, length(results))
end

# The residual of a solve with two triangular factors on the checked lines,
# `rhs - M1 M2 Z` for each result, with `Z = z(X)` of the result `X`, and the
# bound of the theory for the depth D = a + b of the two solves of depth
# D / 2 each, in which the result of the first solve is bounded by
# `(1 + K γ(b)) / (1 - K γ(b)) |M2| |Z|` from the residual of the second.
# `M1(i, q)`, `M2(q, p)` and `rhs(i, j)` give the elements in the reference
# type.
#
# Underflow: an unknown of a solve that underflows is wrong by at most η/2
# per component from its division and by η/2 from each underflowing product
# of its substitution, a perturbation of the right-hand side of its row by
# `(|d| + 1 + μ) η/2` for its diagonal element `d`, with the weight μ of the
# products. The perturbations of the second solve reach the residual through
# `M1`, so row i adds `(1 + γ)/2 η Kc (|M1(i,i)| + 1 + Σ_q |M1(i,q)| (μ +
# |M2(q,q)| + 1))` to the bound, with Kc = 4 for a complex type, which covers
# the two components of the modulus and the products of the complex
# division. A correctly rounded zero solution of a large factor and a small
# right-hand side needs this term.
function solve_residual(b::Backend, op::Symbol, ::Type{T}, M1, M2, rhs, z, results, c::Case,
                        λ::Real) where {T}
    R = reference_type(T)
    n, m = c.m, c.n
    D, μ, justified = depth_weight(b, op, T, one(real(T)), n)
    K = complex_factor(T, 1, 0)
    hu = (D ÷ 2) * (real(R)(eps(real(T))) / 2)
    γb = hu / (1 - hu)
    factor = 2 + 2 * K * γb / (1 - K * γb)
    bound, pbound = bounds(T, D, K, μ, λ)
    η = real(R)(nextfloat(zero(real(T))))
    u = real(R)(eps(real(T))) / 2
    γ = D * u < 1 ? D * u / (1 - D * u) : real(R)(NaN)
    Kc = T <: Complex ? 4 : 1
    d2 = [abs(M2(q, q)) for q in 1:n]
    rows = check_lines(n)
    under = Dict(i => (1 + γ) / 2 * η * Kc *
                      (abs(M1(i, i)) + 1 + sum(abs(M1(i, q)) * (μ + d2[q] + 1) for q in 1:n;
                                               init=zero(real(R)))) for i in rows)
    worst = worst_prob = 0.0
    for X in results, j in check_lines(m)
        Z = z(X)
        v = [sum(M2(q, p) * R(Z[p, j]) for p in 1:n; init=zero(R)) for q in 1:n]
        w = [sum(abs(M2(q, p)) * abs(R(Z[p, j])) for p in 1:n; init=zero(real(R)))
             for q in 1:n]
        for i in rows
            s = rhs(i, j) - sum(M1(i, q) * v[q] for q in 1:n; init=zero(R))
            S = abs(rhs(i, j)) + factor * sum(abs(M1(i, q)) * w[q] for q in 1:n;
                                              init=zero(real(R)))
            worst = max_ratio(worst, ratio(abs(s), bound(S) + under[i]))
            worst_prob = max_ratio(worst_prob, ratio(abs(s), pbound(S) + under[i]))
        end
    end
    return finish(D, justified, eps(real(T)) / 2, worst, worst_prob, counts(c).terms,
                  length(results))
end

function check_results(b::Backend, c::Case{PotrsKernel,T}, ops, results::AbstractVector;
                       λ::Real=6.0) where {T}
    check_result_axes(results, ops.B)
    R = reference_type(T)
    upper = c.kernel.uplo == 'U'
    F(i, j) = (upper ? i <= j : i >= j) ? R(ops.A[i, j]) : zero(R)
    M1(i, q) = upper ? conj(F(q, i)) : F(i, q)
    M2(q, p) = upper ? F(q, p) : conj(F(p, q))
    return solve_residual(b, :potrs!, T, M1, M2, (i, j) -> R(ops.B0[i, j]), identity, results,
                          c, λ)
end

# The residual with the factors of P M = L U: `P B - L U X` for 'N', and
# `B - op(U) op(L) (P X)` for 'T' and 'C'.
function check_results(b::Backend, c::Case{GetrsKernel,T}, ops, results::AbstractVector;
                       λ::Real=6.0) where {T}
    check_result_axes(results, ops.B)
    R = reference_type(T)
    n = c.m
    perm = collect(1:n)
    for j in 1:n
        perm[j], perm[ops.ipiv[j]] = perm[ops.ipiv[j]], perm[j]
    end
    L(i, j) = i == j ? one(R) : i > j ? R(ops.A[i, j]) : zero(R)
    U(i, j) = i <= j ? R(ops.A[i, j]) : zero(R)
    t = c.kernel.trans
    op(f, i, j) = t == 'T' || T <: Real ? f(j, i) : conj(f(j, i))
    t == 'N' && return solve_residual(b, :getrs!, T, L, U, (i, j) -> R(ops.B0[perm[i], j]),
                                      identity, results, c, λ)
    return solve_residual(b, :getrs!, T, (i, q) -> op(U, i, q), (q, p) -> op(L, q, p),
                          (i, j) -> R(ops.B0[i, j]), X -> X[perm, :], results, c, λ)
end

# The residual of the LU factors against the permuted input on the checked
# lines: `P A - L U`, with the rows of `P A` read through the interchanges
# of the pivot vector, and the bound of the depth on the products and the
# element. The pivots must be valid row indices.
function check_results(b::Backend, c::Case{GetrfKernel,T}, ops, results::AbstractVector;
                       λ::Real=6.0) where {T}
    check_result_axes([r[1] for r in results], ops.A)
    R = reference_type(T)
    m, n = c.m, c.n
    k = min(m, n)
    D, μ, justified = depth_weight(b, :getrf!, T, one(real(T)), m, n)
    bound, pbound = bounds(T, D, complex_factor(T, 1, 0), μ, λ)
    worst = worst_prob = 0.0
    rows, cols = check_lines(m), check_lines(n)
    for (F, ipiv) in results
        valid = length(ipiv) == k && all(j -> j <= ipiv[j] <= m, 1:k)
        valid || (worst = worst_prob = Inf; continue)
        perm = collect(1:m)
        for j in 1:k
            perm[j], perm[ipiv[j]] = perm[ipiv[j]], perm[j]
        end
        for j in cols, i in rows
            s = zero(R)
            S = zero(real(R))
            for p in 1:min(i, j, k)
                l = p == i ? one(R) : R(F[i, p])
                u = R(F[p, j])
                s += l * u
                S += abs(l) * abs(u)
            end
            a = R(ops.A0[perm[i], j])
            err = abs(s - a)
            S += abs(a)
            worst = max_ratio(worst, ratio(err, bound(S)))
            worst_prob = max_ratio(worst_prob, ratio(err, pbound(S)))
        end
    end
    return finish(D, justified, eps(real(T)) / 2, worst, worst_prob, counts(c).terms,
                  length(results))
end

# The residual of the QR factors on the checked columns: the column of
# `Q R`, the stored column of `R` taken through the reflectors in the
# precision of the reference, against the input column, with the bound of
# the depth on the norm of the input column.
function check_results(b::Backend, c::Case{GeqrfKernel,T}, ops, results::AbstractVector;
                       λ::Real=6.0) where {T}
    check_result_axes([r[1] for r in results], ops.A)
    R = reference_type(T)
    m, n = c.m, c.n
    k = min(m, n)
    # The default and the blocked form have their own depths; other backends
    # of the scripts state their algorithm themselves.
    form = b isa InnerBLASBackend ? (; alg=case_algorithm(c, b)) : (;)
    D, μ, justified = depth_weight(b, :geqrf!, T, one(real(T)), m, n; form...)
    bound, pbound = bounds(T, D, complex_factor(T, 1, 0), μ, λ)
    worst = worst_prob = 0.0
    for (F, tau) in results
        length(tau) == k || (worst = worst_prob = Inf; continue)
        for j in check_lines(n)
            x = zeros(R, m)
            for p in 1:min(j, k)
                x[p] = R(F[p, j])
            end
            for p in min(j, k):-1:1
                t = R(tau[p])
                iszero(t) && continue
                s = x[p]
                for i in (p + 1):m
                    s += conj(R(F[i, p])) * x[i]
                end
                s *= t
                x[p] -= s
                for i in (p + 1):m
                    x[i] -= R(F[i, p]) * s
                end
            end
            a = [R(ops.A0[i, j]) for i in 1:m]
            err = sqrt(sum(abs2, x .- a))
            S = sqrt(sum(abs2, a))
            worst = max_ratio(worst, ratio(err, bound(S)))
            worst_prob = max_ratio(worst_prob, ratio(err, pbound(S)))
        end
    end
    return finish(D, justified, eps(real(T)) / 2, worst, worst_prob, counts(c).terms,
                  length(results))
end

# The product on the checked lines against the exact products of the dense
# symmetric or Hermitian matrix of the stored triangle with the input,
# with the bound of the depth of gemm! on the products and the element.
function check_results(b::Backend, c::Case{SymmKernel,T}, ops, results::AbstractVector;
                       λ::Real=6.0) where {T}
    check_result_axes(results, ops.y)
    R = reference_type(T)
    k = c.kernel
    left = k.side == 'L'
    order = left ? c.m : c.n
    op = k.herm ? :hemm! : :symm!
    D, μ, justified = depth_weight(b, op, T, c.alpha, c.m, c.n, order)
    bound, pbound = bounds(T, D, complex_factor(T, c.alpha, c.beta), μ, λ)
    herm = k.herm && T <: Complex
    upper = k.uplo == 'U'
    function sym(i, j)
        stored = i == j || (upper == (i < j))
        a = R(stored ? ops.A[i, j] : ops.A[j, i])
        herm || return a
        i == j && return R(real(a))
        return stored ? a : conj(a)
    end
    α, β = R(c.alpha), R(c.beta)
    worst = worst_prob = 0.0
    for j in check_lines(c.n), i in check_lines(c.m)
        s = zero(R)
        S = zero(real(R))
        for p in 1:order
            a = left ? sym(i, p) : R(ops.B[i, p])
            v = left ? R(ops.B[p, j]) : sym(p, j)
            s = InnerBLAS.fma_dot(s, a, v)
            S += abs(a) * abs(v)
        end
        exact = α * s
        S *= abs(α)
        if !iszero(c.beta)
            y0 = R(ops.y0[i, j])
            exact += β * y0
            S += abs(β) * abs(y0)
        end
        for result in results
            err = abs(R(result[i, j]) - exact)
            worst = max_ratio(worst, ratio(err, bound(S)))
            worst_prob = max_ratio(worst_prob, ratio(err, pbound(S)))
        end
    end
    return finish(D, justified, eps(real(T)) / 2, worst, worst_prob, counts(c).terms,
                  length(results))
end

# The product on the checked lines against the exact products of the stored
# triangle with the input, with the bound of the depth of trmm! on the
# products and the element.
function check_results(b::Backend, c::Case{TrmmKernel,T}, ops, results::AbstractVector;
                       λ::Real=6.0) where {T}
    check_result_axes(results, ops.B)
    R = reference_type(T)
    k = c.kernel
    left = k.side == 'L'
    order = left ? c.m : c.n
    D, μ, justified = depth_weight(b, :trmm!, T, c.alpha, order)
    bound, pbound = bounds(T, D, complex_factor(T, c.alpha, 0), μ, λ)
    fa = InnerBLAS.op_flag(k.trans, T)
    upper = k.uplo == 'U'
    # op(A)[i, j] of the stored triangle, zero elsewhere, one on a unit
    # diagonal.
    function opa(i, j)
        r, s = fa isa InnerBLAS.NoTrans ? (i, j) : (j, i)
        stored = r == s || (upper == (r < s))
        stored || return zero(R)
        r == s && k.diag == 'U' && return one(R)
        return InnerBLAS.op_conj(fa, R(ops.A[r, s]))
    end
    α = R(c.alpha)
    worst = worst_prob = 0.0
    for result in results, j in check_lines(c.n), i in check_lines(c.m)
        s = zero(R)
        S = zero(real(R))
        for p in 1:order
            a = left ? opa(i, p) : opa(p, j)
            iszero(a) && continue
            b = R(left ? ops.B0[p, j] : ops.B0[i, p])
            s += a * b
            S += abs(a) * abs(b)
        end
        err = abs(R(result[i, j]) - α * s)
        S *= abs(α)
        worst = max_ratio(worst, ratio(err, bound(S)))
        worst_prob = max_ratio(worst_prob, ratio(err, pbound(S)))
    end
    return finish(D, justified, eps(real(T)) / 2, worst, worst_prob, counts(c).terms,
                  length(results))
end

function check_results(b::Backend, c::Case{SymvKernel,T}, ops, results::AbstractVector;
                       λ::Real=6.0) where {T}
    check_result_axes(results, ops.y)
    R = reference_type(T)
    op = c.kernel.herm ? :hemv! : :symv!
    D, μ, justified = depth_weight(b, op, T, c.alpha, c.n)
    bound, pbound = bounds(T, D, complex_factor(T, c.alpha, c.beta), μ, λ)
    α, β = R(c.alpha), R(c.beta)
    herm = c.kernel.herm && T <: Complex
    upper = c.kernel.uplo == 'U'
    worst = worst_prob = 0.0
    for i in 1:c.n
        s = zero(R)
        S = zero(real(R))
        for j in 1:c.n
            stored = upper ? i <= j : i >= j
            a = R(stored ? ops.A[i, j] : ops.A[j, i])
            herm && (a = i == j ? real(a) : stored ? a : conj(a))
            v = R(ops.x[j])
            s = InnerBLAS.fma_dot(s, a, v)
            S += abs(a) * abs(v)
        end
        exact = α * s
        S *= abs(α)
        if !iszero(c.beta)
            y0 = R(ops.y0[i])
            exact += β * y0
            S += abs(β) * abs(y0)
        end
        for result in results
            err = abs(R(result[i]) - exact)
            worst = max_ratio(worst, ratio(err, bound(S)))
            worst_prob = max_ratio(worst_prob, ratio(err, pbound(S)))
        end
    end
    return finish(D, justified, eps(real(T)) / 2, worst, worst_prob, counts(c).terms,
                  length(results))
end

function check_results(b::Backend, c::Case{Syr2Kernel,T}, ops, results::AbstractVector;
                       λ::Real=6.0) where {T}
    check_result_axes(results, ops.A)
    R = reference_type(T)
    op = c.kernel.herm ? :her2! : :syr2!
    D, μ, justified = depth_weight(b, op, T, c.alpha, c.n)
    bound, pbound = bounds(T, D, complex_factor(T, c.alpha, 1), μ, λ)
    α = R(c.alpha)
    herm = c.kernel.herm && T <: Complex
    worst = worst_prob = 0.0
    lower = c.kernel.uplo == 'L'
    for j in 1:c.n, i in (lower ? (j:c.n) : (1:j))
        xi, yi = R(ops.x[i]), R(ops.y[i])
        xj, yj = R(ops.x[j]), R(ops.y[j])
        herm && ((xj, yj) = (conj(xj), conj(yj)))
        a0 = R(ops.A0[i, j])
        exact = α * xi * yj + (herm ? conj(α) : α) * yi * xj + a0
        herm && i == j && (exact = real(exact))
        S = abs(α) * (abs(xi) * abs(yj) + abs(yi) * abs(xj)) + abs(a0)
        for result in results
            err = abs(R(result[i, j]) - exact)
            worst = max_ratio(worst, ratio(err, bound(S)))
            worst_prob = max_ratio(worst_prob, ratio(err, pbound(S)))
        end
    end
    tri = c.n * (c.n + 1) ÷ 2
    return finish(D, justified, eps(real(T)) / 2, worst, worst_prob, 4tri, length(results))
end

function check_results(b::Backend, c::Case{GerKernel,T}, ops, results::AbstractVector;
                       λ::Real=6.0) where {T}
    check_result_axes(results, ops.A)
    R = reference_type(T)
    op = c.kernel.conj ? :gerc! : :ger!
    D, μ, justified = depth_weight(b, op, T, c.alpha, c.m, c.n)
    bound, pbound = bounds(T, D, complex_factor(T, c.alpha, 1), μ, λ)
    α = R(c.alpha)
    worst = worst_prob = 0.0
    for j in 1:c.n, i in 1:c.m
        yj = R(ops.y[j])
        c.kernel.conj && (yj = conj(yj))
        xi = R(ops.x[i])
        a0 = R(ops.A0[i, j])
        exact = α * xi * yj + a0
        S = abs(α) * abs(xi) * abs(yj) + abs(a0)
        for result in results
            err = abs(R(result[i, j]) - exact)
            worst = max_ratio(worst, ratio(err, bound(S)))
            worst_prob = max_ratio(worst_prob, ratio(err, pbound(S)))
        end
    end
    return finish(D, justified, eps(real(T)) / 2, worst, worst_prob, counts(c).terms,
                  length(results))
end

# Check the entire output, including its shape, before indexing it. In
# particular, an empty or oversized vector cannot pass a partial comparison.
function check_result_axes(results, output)
    isempty(results) && throw(ArgumentError("an accuracy check needs at least one result"))
    for result in results
        result isa AbstractArray && axes(result) == axes(output) ||
            throw(DimensionMismatch("accuracy check: result axes must match the output"))
    end
    return nothing
end

"""
    check_results(backend, case::Case{ComposedKernel}, ops, [result])

The composed workload is checked through its parts, each against the exact
result of the exact inputs, with errors carried forward:

- `h`, a sum over chunks of partial products combined by `axpy!`, with depth
  `D_h = D_gemv(k, L) + (nchunks - 1) D_axpy`: `|ĥ - h| <= K γ(D_h) |V|'|x|`;
- `y = x - V h`: `|ŷ - y| <= K γ(D_y) (|x| + |V||ĥ|) + |V| e_h`, with `e_h`
  the bound of `h`;
- `s = Σ y'y`: `|ŝ - s| <= K γ(D_s) Σ|ŷ|² + |Σŷ'ŷ - Σy'y|`, the second term
  computed exactly from `ŷ`;
- `r = ‖y‖`: `|r̂ - r| <= γ(D_r) ‖ŷ‖ + |‖ŷ‖ - ‖y‖|`, with `D_r` the sum of the
  depths of the chunk norms and of their norm.

The inputs are normally distributed and do not underflow, so the underflow
terms are omitted. The check is justified only if every part is.
"""
function check_results(b::Backend, c::Case{ComposedKernel,T}, ops, results::AbstractVector;
                       λ::Real=6.0) where {T}
    # The parts h and y are read from `ops`, so only the result of the call
    # that wrote them can be checked.
    length(results) == 1 || error("composed: check one result at a time")
    result = only(results)
    R = reference_type(T)
    RR = real(R)
    n, k, L = c.m, c.n, c.kernel.chunk
    nchunks = n ÷ L
    Dg1, _, j1 = depth_weight(b, :gemv!, T, one(real(T)), k, L)
    Dax, _, j2 = depth_weight(b, :axpy!, T, one(real(T)), k)
    Dy, _, j3 = depth_weight(b, :gemv!, T, -one(real(T)), L, k)
    Dd, _, j4 = depth_weight(b, :dotc, T, one(T), L)
    Dc, _, j5 = depth_weight(b, :nrm2, T, one(T), L)
    Dn, _, j6 = depth_weight(b, :nrm2, real(T), one(real(T)), nchunks)
    Dh = Dg1 + (nchunks - 1) * Dax
    Ds = Dd + nchunks - 1
    Dr = Dc + Dn
    justified = j1 && j2 && j3 && j4 && j5 && j6
    K = complex_factor(T, 1, 0)
    u = RR(eps(real(T))) / 2
    γ(D) = D * u < 1 ? D * u / (1 - D * u) : RR(NaN)
    γp(D) = RR(gamma_prob(D, Float64(u), λ))
    V = ops.V
    # Exact h and its bound.
    h = [sum(conj(R(V[i, j])) * R(ops.x[i]) for i in 1:n) for j in 1:k]
    Sh = [sum(abs(R(V[i, j])) * abs(R(ops.x[i])) for i in 1:n) for j in 1:k]
    worst = worst_prob = 0.0
    for j in 1:k
        err = abs(R(ops.h[j]) - h[j])
        worst = max_ratio(worst, ratio(err, K * γ(Dh) * Sh[j]))
        worst_prob = max_ratio(worst_prob, ratio(err, K * γp(Dh) * Sh[j]))
    end
    # y, with the error of ĥ carried through V.
    ĥ = R.(ops.h)
    ysq_hat = zero(R)
    ysq = zero(R)
    nrm_hat = zero(RR)
    nrm = zero(RR)
    Sy2 = zero(RR)
    for i in 1:n
        x = R(ops.x[i])
        y = x - sum(R(V[i, j]) * h[j] for j in 1:k)
        Sy = abs(x) + sum(abs(R(V[i, j])) * abs(ĥ[j]) for j in 1:k)
        carry = sum(abs(R(V[i, j])) * K * γ(Dh) * Sh[j] for j in 1:k)
        carry_p = sum(abs(R(V[i, j])) * K * γp(Dh) * Sh[j] for j in 1:k)
        ŷ = R(ops.y[i])
        err = abs(ŷ - y)
        worst = max_ratio(worst, ratio(err, K * γ(Dy) * Sy + carry))
        worst_prob = max_ratio(worst_prob, ratio(err, K * γp(Dy) * Sy + carry_p))
        ysq_hat += conj(ŷ) * ŷ
        ysq += conj(y) * y
        Sy2 += abs2(ŷ)
    end
    # s and r.
    err = abs(R(result.s) - ysq)
    diff = abs(ysq_hat - ysq)
    worst = max_ratio(worst, ratio(err, K * γ(Ds) * Sy2 + diff))
    worst_prob = max_ratio(worst_prob, ratio(err, K * γp(Ds) * Sy2 + diff))
    r_hat = sqrt(real(ysq_hat))
    r = sqrt(real(ysq))
    err = abs(RR(result.r) - r)
    worst = max_ratio(worst, ratio(err, γ(Dr) * r_hat + abs(r_hat - r)))
    worst_prob = max_ratio(worst_prob, ratio(err, γp(Dr) * r_hat + abs(r_hat - r)))
    D = max(Dh, Dy, Ds, Dr)
    return finish(D, justified, eps(real(T)) / 2, worst, worst_prob, counts(c).terms, 1)
end

# Check the solve residual, not the forward error, which also depends on the
# condition of the triangle. Division underflow reaches the residual through
# the diagonal, as in the TRSM accuracy tests.
function check_results(b::Backend, c::Case{TrsmKernel,T}, ops, results::AbstractVector;
                       λ::Real=6.0) where {T}
    check_result_axes(results, ops.B)
    if iszero(c.alpha)
        exact = all(result -> all(iszero, result), results) ? 0.0 : Inf
        return finish(0, true, eps(real(T)) / 2, exact, exact, 0, length(results))
    end
    R = reference_type(T)
    k = c.kernel
    left = k.side == 'L'
    order = left ? c.m : c.n
    fa = InnerBLAS.op_flag(k.trans, T)
    function opa(i, j)
        r, s = fa isa InnerBLAS.NoTrans ? (i, j) : (j, i)
        (r == s || (k.uplo == 'U') == (r < s)) || return zero(R)
        r == s && k.diag == 'U' && return one(R)
        return InnerBLAS.op_conj(fa, R(ops.A[r, s]))
    end
    D, μ, justified = depth_weight(b, :trsm!, T, c.alpha, order)
    diagonal = maximum(i -> Float64(abs(opa(i, i))), 1:order; init=0.0)
    bound, pbound = bounds(T, D, T <: Complex ? 2 : 1, μ + diagonal, λ)
    α = R(c.alpha)
    worst = worst_prob = 0.0
    for result in results, j in check_lines(c.n), i in check_lines(c.m)
        rhs = α * R(ops.B0[i, j])
        residual = -rhs
        magnitude = abs(rhs)
        for p in 1:order
            a = left ? opa(i, p) : opa(p, j)
            iszero(a) && continue
            x = R(left ? result[p, j] : result[i, p])
            residual += a * x
            magnitude += abs(a) * abs(x)
        end
        worst = max_ratio(worst, ratio(abs(residual), bound(magnitude)))
        worst_prob = max_ratio(worst_prob, ratio(abs(residual), pbound(magnitude)))
    end
    return finish(D, justified, eps(real(T)) / 2, worst, worst_prob, counts(c).terms,
                  length(results))
end

include("triangular_vector_checks.jl")
