# The cases of the compositions of the package (bench/suites/compositions.jl):
# the congruences sycong! and hecong!, and the reductions of the generalized
# eigenproblem sygst! and hegst!, with the library equivalents symm/hemm and
# gemmt, and LAPACK's sygst/hegst. Included by kernels.jl; the checks use the
# helpers of check.jl.

"""
Congruence `C = α op(U) A op(U)ᴴ + β C` on the lower triangles of `A`
(order `m`) and `C` (order `n`), with transposes for `herm = false`
(`sycong!`) and adjoints for `herm = true` (`hecong!`); `U` is `n × m` for
`trans = 'N'` and `m × n` otherwise. A case has `m` and `n` of the
congruence. The libraries compute `Y = U A` or `A U` with `symm`/`hemm` and
the triangle with `gemmt`.
"""
struct CongruenceCaseKernel <: BenchKernel
    herm::Bool
    trans::Char
end

"""
Reduction of the generalized eigenproblem `itype` with the lower Cholesky
factor `L` of a positive definite matrix: the lower triangle of the
Hermitian `A` of order `n` becomes `L⁻¹ A L⁻ᴴ` (`itype = 1`) or `Lᴴ A L`
(`itype = 2`). `sygst!` for a real type, `hegst!` for a complex one; the
libraries call LAPACK's `sygst`/`hegst`.
"""
struct GeneralizedCaseKernel <: BenchKernel
    itype::Int
end

kernel_name(c::Case{CongruenceCaseKernel}) = c.kernel.herm ? "hecong!" : "sycong!"
kernel_name(c::Case{GeneralizedCaseKernel,T}) where {T} = T <: Complex ? "hegst!" : "sygst!"

function case_fields(c::Case{CongruenceCaseKernel})
    d = invoke(case_fields, Tuple{Case}, c)
    d["trans"] = string(c.kernel.trans)
    return d
end
function case_fields(c::Case{GeneralizedCaseKernel})
    d = invoke(case_fields, Tuple{Case}, c)
    d["itype"] = c.kernel.itype
    return d
end

# A Hermitian (`herm`) or symmetric matrix of order n with its lower triangle
# stored; the diagonal of a Hermitian one is real.
function stored_symmetric(rng, ::Type{T}, n::Integer, herm::Bool) where {T}
    A = stable_randn(rng, T, n, n)
    herm && T <: Complex && foreach(i -> (A[i, i] = real(A[i, i])), 1:n)
    return A
end

function make_operands(c::Case{CongruenceCaseKernel,T}, rng::AbstractRNG;
                       callers::Integer=1) where {T}
    m, n = c.m, c.n
    left = c.kernel.trans != 'N'
    A = stored_symmetric(rng, T, m, c.kernel.herm)
    U = left ? stable_randn(rng, T, m, n) : stable_randn(rng, T, n, m)
    y = stored_symmetric(rng, T, n, c.kernel.herm)
    ws = Vector{UInt8}(undef, InnerBLAS.sycong_workspace_size(T, c.kernel.trans, m, n))
    # The intermediate of the libraries' composition.
    Y = left ? zeros(T, m, n) : zeros(T, n, m)
    return (; A, U, y, y0=copy(y), ws, Y)
end

function make_operands(c::Case{GeneralizedCaseKernel,T}, rng::AbstractRNG;
                       callers::Integer=1) where {T}
    # The factor of G Gᴴ / n + I, whose eigenvalues lie in [1, 5], from the
    # reference potrf!, and a Hermitian A.
    n = c.n
    G = stable_randn(rng, T, n, n)
    B = G * G'
    for j in 1:n, i in 1:n
        B[i, j] = B[i, j] / n + (i == j ? one(T) : zero(T))
    end
    InnerBLAS.potrf!('L', B, InnerBLAS.Reference())
    A = stored_symmetric(rng, T, n, true)
    alg = InnerBLAS.default_algorithm(InnerBLAS.hegst!, A, B)
    ws = Vector{UInt8}(undef, InnerBLAS.hegst_workspace_size(T, c.kernel.itype, n, alg))
    return (; A, A0=copy(A), B, ws)
end

reads_output(c::Case{CongruenceCaseKernel}) = !iszero(c.beta)
reads_output(::Case{GeneralizedCaseKernel}) = true
function restore!(::Case{CongruenceCaseKernel}, ops)
    restore_output!(ops.y, ops.y0)
    return ops
end
function restore!(::Case{GeneralizedCaseKernel}, ops)
    restore_output!(ops.A, ops.A0)
    return ops
end
with_output_copy(::Case{GeneralizedCaseKernel}, ops) = merge(ops, (; A=layout_copy(ops.A)))
output_bytes(::Case{GeneralizedCaseKernel}, ops) = storage_bytes(ops.A)

workspace_bytes(c::Case{CongruenceCaseKernel,T}, alg) where {T} =
    InnerBLAS.sycong_workspace_size(T, c.kernel.trans, c.m, c.n, alg)
workspace_bytes(c::Case{GeneralizedCaseKernel,T}, alg) where {T} =
    InnerBLAS.hegst_workspace_size(T, c.kernel.itype, c.n, alg)

function call!(b::Backend, c::Case{CongruenceCaseKernel}, ops)
    return bl_congruence!(b, c.kernel.herm, c.kernel.trans, c.alpha, ops.A, ops.U, c.beta,
                          ops.y, case_workspace(c, ops), ops.Y)
end
call!(b::Backend, c::Case{GeneralizedCaseKernel}, ops) =
    bl_generalized!(b, c.kernel.itype, ops.A, ops.B, case_workspace(c, ops))

function bl_congruence!(b::InnerBLASBackend, herm::Bool, trans, α, A, U, β, C, ws, Y)
    T = eltype(C)
    herm && return ib_call(InnerBLAS.hecong!, b, :hecong!, T, ws, 'L', trans, 'L', α, A, U,
                           β, C)
    return ib_call(InnerBLAS.sycong!, b, :sycong!, T, ws, 'L', trans, 'L', α, A, U, β, C)
end
# The composition of the libraries: Y = U A (`'N'`) or A U, with symm or
# hemm on the lower triangle of A, then the lower triangle of
# α op(U) op(Y) + β C with gemmt.
function bl_congruence!(b::LibraryBackend, herm::Bool, trans, α, A::AbstractMatrix{T}, U, β,
                        C, ws, Y) where {T}
    h = herm && T <: Complex
    t = h ? 'C' : 'T'
    if trans == 'N'
        bl_symm!(b, h, 'R', 'L', one(T), A, U, zero(T), Y, nothing)
        return bl_gemmt!(b, 'L', 'N', t, α, Y, U, β, C)
    end
    bl_symm!(b, h, 'L', 'L', one(T), A, U, zero(T), Y, nothing)
    return bl_gemmt!(b, 'L', t, 'N', α, U, Y, β, C)
end

bl_generalized!(b::InnerBLASBackend, itype, A::AbstractMatrix{T}, B, ws) where {T} =
    T <: Complex ? ib_call(InnerBLAS.hegst!, b, :hegst!, T, ws, itype, 'L', A, B) :
    ib_call(InnerBLAS.sygst!, b, :sygst!, T, ws, itype, 'L', A, B)
# LAPACK's dsygst, ssygst, zhegst and chegst; LinearAlgebra.LAPACK has no
# wrapper of them.
for (fn, T) in ((:dsygst_, Float64), (:ssygst_, Float32), (:zhegst_, ComplexF64),
                (:chegst_, ComplexF32))
    @eval function bl_generalized!(::LibraryBackend, itype, A::AbstractMatrix{$T},
                                   B::AbstractMatrix{$T}, ws)
        n = size(A, 1)
        info = Ref{BLAS.BlasInt}(0)
        ccall((BLAS.@blasfunc($fn), BLAS.libblastrampoline), Cvoid,
              (Ref{BLAS.BlasInt}, Ref{UInt8}, Ref{BLAS.BlasInt}, Ptr{$T}, Ref{BLAS.BlasInt},
               Ptr{$T}, Ref{BLAS.BlasInt}, Ref{BLAS.BlasInt}, Clong),
              itype, 'L', n, A, max(1, stride(A, 2)), B, max(1, stride(B, 2)), info, 1)
        info[] == 0 || error("$($(string(fn))): LAPACK returned info = $(info[])")
        return A
    end
end

function counts(c::Case{CongruenceCaseKernel,T}; line::Integer=64) where {T}
    # The composition of the default: 2 m² n multiply-adds for Y and m n²
    # for the triangle, counted as m² n + m n (n + 1) / 2 useful ones; A's
    # triangle, U and C's triangle read once, the triangle written once.
    m, n, s, cx = c.m, c.n, sizeof(T), T <: Complex
    tri, trim = n * (n + 1) ÷ 2, m * (m + 1) ÷ 2
    madds = m * m * n + m * tri
    bytes = (trim + m * n + tri + (iszero(c.beta) ? 0 : tri)) * s
    return (; flops=(cx ? 8 : 2) * madds, bytes, modeled_bytes=bytes,
            footprint=(m * m + m * n + n * n) * s, kind="sum", terms=tri * (m * m + 1))
end
function counts(c::Case{GeneralizedCaseKernel,T}; line::Integer=64) where {T}
    # The useful work of LAPACK's reduction, n³ multiply-adds; the triangles
    # of A and of the factor read once and A's written once.
    n, s, cx = c.n, sizeof(T), T <: Complex
    tri = n * (n + 1) ÷ 2
    return (; flops=(cx ? 8 : 2) * n^3, bytes=3 * tri * s, modeled_bytes=3 * tri * s,
            footprint=2 * n * n * s, kind="sum", terms=n * n)
end

# The element (i, j) of the matrix whose lower triangle `M` stores, with the
# conjugate above the diagonal for a Hermitian one and a real diagonal.
function lower_element(M, i::Integer, j::Integer, herm::Bool, ::Type{R}) where {R}
    i >= j || return herm ? conj(R(M[j, i])) : R(M[j, i])
    herm && i == j && return R(real(M[i, i]))
    return R(M[i, j])
end

# The congruence on the checked elements of the lower triangle: the
# products in the reference precision, with each row of op(U) A formed once,
# and the bound of the depth on the products and β C.
function check_results(b::Backend, c::Case{CongruenceCaseKernel,T}, ops,
                       results::AbstractVector; λ::Real=6.0) where {T}
    check_result_axes(results, ops.y)
    R = reference_type(T)
    m, n = c.m, c.n
    herm = c.kernel.herm && T <: Complex
    op = c.kernel.herm ? :hecong! : :sycong!
    D, μ, justified = depth_weight(b, op, T, c.alpha, m, n)
    bound, pbound = bounds(T, D, complex_factor(T, c.alpha, c.beta), μ, λ)
    # op(U)[i, p] and the second factor op(U)ᴴ or op(U)ᵀ at (q, j).
    V(i, p) = c.kernel.trans == 'N' ? R(ops.U[i, p]) :
              herm ? conj(R(ops.U[p, i])) : R(ops.U[p, i])
    W(q, j) = herm ? conj(V(j, q)) : V(j, q)
    α, β = R(c.alpha), R(c.beta)
    worst = worst_prob = 0.0
    lines = check_lines(n)
    for i in lines
        row = zeros(R, m)
        rowabs = zeros(real(R), m)
        for p in 1:m
            v = V(i, p)
            for q in 1:m
                a = lower_element(ops.A, p, q, herm, R)
                row[q] += v * a
                rowabs[q] += abs(v) * abs(a)
            end
        end
        for j in lines
            j <= i || continue
            s = zero(R)
            S = zero(real(R))
            for q in 1:m
                w = W(q, j)
                s += row[q] * w
                S += rowabs[q] * abs(w)
            end
            exact = α * s
            S *= abs(α)
            if !iszero(c.beta)
                y0 = lower_element(ops.y0, i, j, herm, R)
                exact += β * y0
                S += abs(β) * abs(y0)
            end
            for result in results
                err = abs(R(result[i, j]) - exact)
                worst = max_ratio(worst, ratio(err, bound(S)))
                worst_prob = max_ratio(worst_prob, ratio(err, pbound(S)))
            end
        end
    end
    return finish(D, justified, eps(real(T)) / 2, worst, worst_prob, counts(c).terms,
                  length(results))
end

# The reduction on the checked elements of the lower triangle: for
# `itype = 1` the residual `L X Lᴴ - A` of the result X, which the error of
# the two triangular solves bounds by the depth on `|L| |X| |Lᴴ|`, and for
# `itype = 2` the products `Lᴴ A L` against the result.
function check_results(b::Backend, c::Case{GeneralizedCaseKernel,T}, ops,
                       results::AbstractVector; λ::Real=6.0) where {T}
    check_result_axes(results, ops.A)
    R = reference_type(T)
    n = c.n
    herm = T <: Complex
    op = herm ? :hegst! : :sygst!
    D, μ, justified = depth_weight(b, op, T, one(real(T)), c.kernel.itype, n)
    bound, pbound = bounds(T, D, complex_factor(T, 1, 0), μ, λ)
    L(i, j) = i >= j ? R(ops.B[i, j]) : zero(R)
    lines = check_lines(n)
    # The upper triangle is not written.
    invariant = all(r -> all(j -> all(i -> isequal(r[i, j], ops.A0[i, j]), 1:(j - 1)), 1:n),
                    results)
    worst = worst_prob = invariant ? 0.0 : Inf
    for result in results, i in lines
        if c.kernel.itype == 1
            # Row i of L X, then its product with column j of Lᴴ.
            row = zeros(R, n)
            rowabs = zeros(real(R), n)
            for p in 1:i, q in 1:n
                l = L(i, p)
                x = lower_element(result, p, q, herm, R)
                row[q] += l * x
                rowabs[q] += abs(l) * abs(x)
            end
            for j in lines
                j <= i || continue
                s = -lower_element(ops.A0, i, j, herm, R)
                S = zero(real(R))
                for q in 1:j
                    l = herm ? conj(L(j, q)) : L(j, q)
                    s += row[q] * l
                    S += rowabs[q] * abs(l)
                end
                err = abs(s)
                worst = max_ratio(worst, ratio(err, bound(S)))
                worst_prob = max_ratio(worst_prob, ratio(err, pbound(S)))
            end
        else
            # Row i of Lᴴ A, then its product with column j of L.
            row = zeros(R, n)
            rowabs = zeros(real(R), n)
            for p in i:n, q in 1:n
                l = herm ? conj(L(p, i)) : L(p, i)
                a = lower_element(ops.A0, p, q, herm, R)
                row[q] += l * a
                rowabs[q] += abs(l) * abs(a)
            end
            for j in lines
                j <= i || continue
                s = zero(R)
                S = zero(real(R))
                for q in j:n
                    s += row[q] * L(q, j)
                    S += rowabs[q] * abs(L(q, j))
                end
                err = abs(R(result[i, j]) - s)
                worst = max_ratio(worst, ratio(err, bound(S)))
                worst_prob = max_ratio(worst_prob, ratio(err, pbound(S)))
            end
        end
    end
    return finish(D, justified, eps(real(T)) / 2, worst, worst_prob, counts(c).terms,
                  length(results))
end
