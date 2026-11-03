# A solve is checked by its residual, not by forward error amplified by the
# condition number. A product is checked against higher-precision arithmetic.
function check_results(b::Backend, c::Case{TriangularVectorKernel,T}, o,
                       results::AbstractVector; λ::Real=6.0) where {T}
    check_result_axes(results, o.y)
    R = reference_type(T)
    k = c.kernel
    flag = InnerBLAS.op_flag(k.trans, T)
    function opa(i, j)
        r, s = k.trans == 'N' ? (i, j) : (j, i)
        (r == s || (k.uplo == 'U') == (r < s)) || return zero(R)
        r == s && k.diag == 'U' && return one(R)
        return InnerBLAS.op_conj(flag, R(o.A[r, s]))
    end
    D, μ, justified = depth_weight(b, k.solve ? :trsv! : :trmv!, T, one(T), c.n)
    diagonal = k.solve ? maximum(i -> Float64(abs(opa(i, i))), 1:c.n; init=0.0) : 0.0
    bound, pbound = bounds(T, D, T <: Complex ? 2 : 1, μ + diagonal, λ)
    worst = worst_prob = 0.0
    for result in results, i in check_lines(c.n)
        value = k.solve ? -R(o.y0[i]) : -R(result[i])
        scale = k.solve ? abs(R(o.y0[i])) : zero(real(R))
        for j in 1:c.n
            a = opa(i, j)
            iszero(a) && continue
            x = R(k.solve ? result[j] : o.y0[j])
            value += a * x
            scale += abs(a) * abs(x)
        end
        worst = max_ratio(worst, ratio(abs(value), bound(scale)))
        worst_prob = max_ratio(worst_prob, ratio(abs(value), pbound(scale)))
    end
    return finish(D, justified, eps(real(T)) / 2, worst, worst_prob, counts(c).terms,
                  length(results))
end
