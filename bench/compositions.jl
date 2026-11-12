# The cases of the compositions of the package (bench/suites/compositions.jl):
# the congruences sycong! and hecong!, the cross-basis product gemm3!, and the
# reductions of the generalized eigenproblem sygst! and hegst!, with the
# library equivalents symm/hemm and gemmt, two gemm calls, and LAPACK's
# sygst/hegst. Included by kernels.jl; the checks use the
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

"""
Cross-basis product `C = α op(V) A op(U) + β C` of `gemm3!` with the
association `order`: `op(V)` is `m × p`, `A` is `p × q` and `op(U)` is
`q × n`. The libraries form the intermediate of the same order with one
gemm and the result with a second, into a preallocated `Y`.
"""
struct Gemm3CaseKernel <: BenchKernel
    order::Char
    transV::Char
    transU::Char
    p::Int
    q::Int
end

kernel_name(c::Case{CongruenceCaseKernel}) = c.kernel.herm ? "hecong!" : "sycong!"
kernel_name(c::Case{GeneralizedCaseKernel,T}) where {T} = T <: Complex ? "hegst!" : "sygst!"
kernel_name(::Case{Gemm3CaseKernel}) = "gemm3!"

function case_fields(c::Case{CongruenceCaseKernel})
    d = invoke(case_fields, Tuple{Case}, c)
    d["trans"] = string(c.kernel.trans)
    return d
end
function case_fields(c::Case{Gemm3CaseKernel})
    d = invoke(case_fields, Tuple{Case}, c)
    d["order"] = string(c.kernel.order)
    d["transA"] = string(c.kernel.transV)
    d["transB"] = string(c.kernel.transU)
    d["k"] = c.kernel.p
    d["q"] = c.kernel.q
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
    ws = Vector{UInt8}(undef, operand_bytes(InnerBLAS.sycong_workspace_size, InnerBLAS.sycong!, T, c.kernel.trans, m, n))
    # The intermediate of the libraries' composition.
    Y = left ? zeros(T, m, n) : zeros(T, n, m)
    return (; A, U, y, y0=copy(y), ws, Y)
end

function make_operands(c::Case{Gemm3CaseKernel,T}, rng::AbstractRNG;
                       callers::Integer=1) where {T}
    k = c.kernel
    m, n, p, q = c.m, c.n, k.p, k.q
    V = k.transV == 'N' ? stable_randn(rng, T, m, p) : stable_randn(rng, T, p, m)
    A = stable_randn(rng, T, p, q)
    U = k.transU == 'N' ? stable_randn(rng, T, q, n) : stable_randn(rng, T, n, q)
    y = stable_randn(rng, T, m, n)
    # gemm3! requires its workspace, so every case passes one.
    ws = Vector{UInt8}(undef, operand_bytes(InnerBLAS.gemm3_workspace_size, InnerBLAS.gemm3!, T, k.order, m, p, q, n))
    # The intermediate of the libraries' composition.
    Y = k.order == 'L' ? zeros(T, m, q) : zeros(T, p, n)
    return (; V, A, U, y, y0=copy(y), ws, Y)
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
reads_output(c::Case{Gemm3CaseKernel}) = !iszero(c.beta)
function restore!(::Case{Gemm3CaseKernel}, ops)
    restore_output!(ops.y, ops.y0)
    return ops
end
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
workspace_bytes(c::Case{Gemm3CaseKernel,T}, alg) where {T} =
    InnerBLAS.gemm3_workspace_size(T, c.kernel.order, c.m, c.kernel.p, c.kernel.q, c.n, alg)

function call!(b::Backend, c::Case{CongruenceCaseKernel}, ops)
    return bl_congruence!(b, c.kernel.herm, c.kernel.trans, c.alpha, ops.A, ops.U, c.beta,
                          ops.y, case_workspace(c, ops), ops.Y)
end
call!(b::Backend, c::Case{GeneralizedCaseKernel}, ops) =
    bl_generalized!(b, c.kernel.itype, ops.A, ops.B, case_workspace(c, ops))
call!(b::Backend, c::Case{Gemm3CaseKernel}, ops) =
    bl_gemm3!(b, c.kernel, c.alpha, ops.V, ops.A, ops.U, c.beta, ops.y, ops.ws, ops.Y)

bl_gemm3!(b::InnerBLASBackend, k::Gemm3CaseKernel, α, V, A, U, β, C, ws, Y) =
    ib_call(InnerBLAS.gemm3!, b, :gemm3!, eltype(C), ws, k.order, k.transV, k.transU, α, V,
            A, U, β, C)
# The composition of the libraries in the order of the case: Y = op(V) A,
# then α Y op(U) + β C for 'L'; Y = A op(U), then α op(V) Y + β C for 'R'.
function bl_gemm3!(b::LibraryBackend, k::Gemm3CaseKernel, α, V, A::AbstractMatrix{T}, U, β,
                   C, ws, Y) where {T}
    if k.order == 'L'
        bl_gemm!(b, k.transV, 'N', one(T), V, A, zero(T), Y, nothing)
        return bl_gemm!(b, 'N', k.transU, α, Y, U, β, C, nothing)
    end
    bl_gemm!(b, 'N', k.transU, one(T), A, U, zero(T), Y, nothing)
    return bl_gemm!(b, k.transV, 'N', α, V, Y, β, C, nothing)
end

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
function counts(c::Case{Gemm3CaseKernel,T}; line::Integer=64) where {T}
    # The multiply-adds of the two products in the order of the case; V, A,
    # U and C read once, C written once, the intermediate not counted.
    k = c.kernel
    m, n, p, q, s, cx = c.m, c.n, k.p, k.q, sizeof(T), T <: Complex
    madds = k.order == 'L' ? m * p * q + m * q * n : p * q * n + m * p * n
    inter = k.order == 'L' ? m * q : p * n
    bytes = (m * p + p * q + q * n + m * n + (iszero(c.beta) ? 0 : m * n)) * s
    return (; flops=(cx ? 8 : 2) * madds, bytes, modeled_bytes=bytes,
            footprint=(m * p + p * q + q * n + m * n + inter) * s, kind="sum",
            terms=m * n * (p * q + 1))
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

# The cross-basis product on the checked rows and columns: the products in
# the reference precision, with each row of op(V) A formed once. The depth
# is that of the two gemm! calls of the algorithm of the call; for a
# library, the classical depth of each product, an assumption about its
# summation order as for gemm!.
function check_results(b::Backend, c::Case{Gemm3CaseKernel,T}, ops,
                       results::AbstractVector; λ::Real=6.0) where {T}
    check_result_axes(results, ops.y)
    R = reference_type(T)
    k = c.kernel
    m, n, p, q = c.m, c.n, k.p, k.q
    if b isa InnerBLASBackend
        alg = backend_op_algorithm(b, :gemm3!, T)
        D = InnerBLAS.rounding_depth(InnerBLAS.gemm3!, alg, T, k.order, m, p, q, n)
    else
        D = sum(d -> T <: Complex ? 2d + 3 : d + 2, (p, q))
    end
    μ = composition_weight(T, c.alpha, m, p, q, n)
    bound, pbound = bounds(T, D, complex_factor(T, c.alpha, c.beta), μ, λ)
    opV(i, a) = k.transV == 'N' ? R(ops.V[i, a]) :
                k.transV == 'C' ? conj(R(ops.V[a, i])) : R(ops.V[a, i])
    opU(a, j) = k.transU == 'N' ? R(ops.U[a, j]) :
                k.transU == 'C' ? conj(R(ops.U[j, a])) : R(ops.U[j, a])
    α, β = R(c.alpha), R(c.beta)
    worst = worst_prob = 0.0
    for i in check_lines(m)
        row = zeros(R, q)
        rowabs = zeros(real(R), q)
        for a in 1:p
            v = opV(i, a)
            for t in 1:q
                x = R(ops.A[a, t])
                row[t] += v * x
                rowabs[t] += abs(v) * abs(x)
            end
        end
        for j in check_lines(n)
            s = zero(R)
            S = zero(real(R))
            for t in 1:q
                u = opU(t, j)
                s += row[t] * u
                S += rowabs[t] * abs(u)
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
    end
    return finish(D, true, eps(real(T)) / 2, worst, worst_prob, counts(c).terms,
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

"""
Diagonal-weighted products with real weights `d` of length `k`: for
`rank = false`, `gemmw!`, `C = α op(A) Diagonal(d) B + β C` with `op(A)`
`m × k` and `B` `k × n`; for `rank = true`, the lower triangle of
`C = α A Diagonal(d) op(A) + β C` with `A` `n × k`, by `syrkw!` (transpose)
or `herkw!` (`herm`, adjoint). The libraries scale `B` (`W = Diagonal(d) B`)
or `A` (`W = A Diagonal(d)`) into a preallocated `W` and call gemm or gemmt,
the operations that the package composes.
"""
struct WeightedCaseKernel <: BenchKernel
    rank::Bool
    herm::Bool
    transA::Char
    k::Int
end

"""
Inverse congruence `C = α Uᴴ A⁻¹ U + β C` of `pocong!` on the lower
triangle of `C` (order `n`), with `A = F Fᴴ` given by its lower Cholesky
factor `F` of order `m` and `U` `m × n`. The libraries copy `U` into a
preallocated `Y`, solve `Y = F⁻¹ U` with trsm and form the triangle with
syrk or herk, the operations that the package composes.
"""
struct PocongCaseKernel <: BenchKernel end

kernel_name(c::Case{WeightedCaseKernel}) =
    !c.kernel.rank ? "gemmw!" : c.kernel.herm ? "herkw!" : "syrkw!"
kernel_name(::Case{PocongCaseKernel}) = "pocong!"

function case_fields(c::Case{WeightedCaseKernel})
    d = invoke(case_fields, Tuple{Case}, c)
    d["transA"] = string(c.kernel.transA)
    d["k"] = c.kernel.k
    return d
end

function make_operands(c::Case{WeightedCaseKernel,T}, rng::AbstractRNG;
                       callers::Integer=1) where {T}
    k = c.kernel
    m, n, kk = c.m, c.n, k.k
    d = stable_randn(rng, real(T), kk)
    if k.rank
        A = stable_randn(rng, T, n, kk)
        B = A
        y = stored_symmetric(rng, T, n, k.herm)
        ws = Vector{UInt8}(undef, operand_bytes(InnerBLAS.syrkw_workspace_size, InnerBLAS.syrkw!, T, n, kk))
        W = zeros(T, n, kk)
    else
        A = k.transA == 'N' ? stable_randn(rng, T, m, kk) : stable_randn(rng, T, kk, m)
        B = stable_randn(rng, T, kk, n)
        y = stable_randn(rng, T, m, n)
        ws = Vector{UInt8}(undef, operand_bytes(InnerBLAS.gemmw_workspace_size, InnerBLAS.gemmw!, T, m, n, kk))
        W = zeros(T, kk, n)
    end
    return (; A, d, B, y, y0=copy(y), ws, W)
end

function make_operands(c::Case{PocongCaseKernel,T}, rng::AbstractRNG;
                       callers::Integer=1) where {T}
    # The factor of G Gᴴ / m + I, whose eigenvalues lie in [1, 5], from the
    # reference potrf!, as for the generalized reduction.
    m, n = c.m, c.n
    G = stable_randn(rng, T, m, m)
    F = G * G'
    for j in 1:m, i in 1:m
        F[i, j] = F[i, j] / m + (i == j ? one(T) : zero(T))
    end
    InnerBLAS.potrf!('L', F, InnerBLAS.Reference())
    U = stable_randn(rng, T, m, n)
    y = stored_symmetric(rng, T, n, true)
    ws = Vector{UInt8}(undef, operand_bytes(InnerBLAS.pocong_workspace_size, InnerBLAS.pocong!, T, m, n))
    # The solve of the libraries' composition.
    Y = zeros(T, m, n)
    return (; F, U, y, y0=copy(y), ws, Y)
end

reads_output(c::Case{<:Union{WeightedCaseKernel,PocongCaseKernel}}) = !iszero(c.beta)
function restore!(::Case{<:Union{WeightedCaseKernel,PocongCaseKernel}}, ops)
    restore_output!(ops.y, ops.y0)
    return ops
end

workspace_bytes(c::Case{WeightedCaseKernel,T}, alg) where {T} =
    c.kernel.rank ? InnerBLAS.syrkw_workspace_size(T, c.n, c.kernel.k, alg) :
    InnerBLAS.gemmw_workspace_size(T, c.m, c.n, c.kernel.k, alg)
workspace_bytes(c::Case{PocongCaseKernel,T}, alg) where {T} =
    InnerBLAS.pocong_workspace_size(T, c.m, c.n, alg)

# Both kernels require their workspace, so every case passes one.
call!(b::Backend, c::Case{WeightedCaseKernel}, ops) =
    bl_weighted!(b, c.kernel, c.alpha, ops.A, ops.d, ops.B, c.beta, ops.y, ops.ws, ops.W)
call!(b::Backend, c::Case{PocongCaseKernel}, ops) =
    bl_pocong!(b, c.alpha, ops.F, ops.U, c.beta, ops.y, ops.ws, ops.Y)

function bl_weighted!(b::InnerBLASBackend, k::WeightedCaseKernel, α, A, d, B, β, C, ws, W)
    T = eltype(C)
    k.rank || return ib_call(InnerBLAS.gemmw!, b, :gemmw!, T, ws, k.transA, 'N', α, A, d, B,
                             β, C)
    k.herm && return ib_call(InnerBLAS.herkw!, b, :herkw!, T, ws, 'L', 'N', α, A, d, β, C)
    return ib_call(InnerBLAS.syrkw!, b, :syrkw!, T, ws, 'L', 'N', α, A, d, β, C)
end
# The libraries' composition: the weighted copy W, then one gemm or gemmt.
function bl_weighted!(b::LibraryBackend, k::WeightedCaseKernel, α, A::AbstractMatrix{T}, d, B,
                      β, C, ws, W) where {T}
    if !k.rank
        @inbounds for j in axes(W, 2), p in axes(W, 1)
            W[p, j] = d[p] * B[p, j]
        end
        return bl_gemm!(b, k.transA, 'N', α, A, W, β, C, nothing)
    end
    @inbounds for p in axes(W, 2), i in axes(W, 1)
        W[i, p] = A[i, p] * d[p]
    end
    return bl_gemmt!(b, 'L', 'N', k.herm && T <: Complex ? 'C' : 'T', α, W, A, β, C)
end

bl_pocong!(b::InnerBLASBackend, α, F, U, β, C, ws, Y) =
    ib_call(InnerBLAS.pocong!, b, :pocong!, eltype(C), ws, 'L', 'L', α, F, U, β, C)
function bl_pocong!(b::LibraryBackend, α, F::AbstractMatrix{T}, U, β, C, ws, Y) where {T}
    copyto!(Y, U)
    bl_trsm!(b, 'L', 'L', 'N', 'N', one(T), F, Y, nothing)
    return bl_syrk!(b, T <: Complex, 'L', T <: Complex ? 'C' : 'T', α, Y, β, C, nothing)
end

function counts(c::Case{WeightedCaseKernel,T}; line::Integer=64) where {T}
    # The multiply-adds of the product and the k n (k n for the rank form)
    # multiplications of the weights; A, d, B and C (its triangle) read once
    # and C written once, the weighted copy not counted.
    k = c.kernel
    m, n, kk, s, cx = c.m, c.n, k.k, sizeof(T), T <: Complex
    if k.rank
        tri = n * (n + 1) ÷ 2
        madds = tri * kk
        bytes = (n * kk + tri + (iszero(c.beta) ? 0 : tri)) * s + kk * sizeof(real(T))
        return (; flops=(cx ? 8 : 2) * madds + (cx ? 2 : 1) * n * kk, bytes,
                modeled_bytes=bytes, footprint=(2 * n * kk + n * n) * s, kind="sum",
                terms=tri * (kk + 1))
    end
    madds = m * n * kk
    bytes = (m * kk + kk * n + m * n + (iszero(c.beta) ? 0 : m * n)) * s +
            kk * sizeof(real(T))
    return (; flops=(cx ? 8 : 2) * madds + (cx ? 2 : 1) * kk * n, bytes, modeled_bytes=bytes,
            footprint=(m * kk + 2 * kk * n + m * n) * s, kind="sum", terms=m * n * (kk + 1))
end
function counts(c::Case{PocongCaseKernel,T}; line::Integer=64) where {T}
    # The solve, m² n / 2 multiply-adds, and the triangle, m n (n + 1) / 2;
    # F's triangle, U and C's triangle read once, the triangle written once.
    m, n, s, cx = c.m, c.n, sizeof(T), T <: Complex
    tri, trim = n * (n + 1) ÷ 2, m * (m + 1) ÷ 2
    madds = n * trim + m * tri
    bytes = (trim + m * n + tri + (iszero(c.beta) ? 0 : tri)) * s
    return (; flops=(cx ? 8 : 2) * madds, bytes, modeled_bytes=bytes,
            footprint=(m * m + 2 * m * n + n * n) * s, kind="sum", terms=tri * (m + 1))
end

# The depth of a composition of the libraries: that of the package's default,
# an assumption about the libraries' summation order, as for gemm!.
function composition_depth(b::Backend, op::Symbol, ::Type{T}, dims::Integer...) where {T}
    alg = b isa InnerBLASBackend ? backend_op_algorithm(b, op, T) : innerblas_algorithm(op, T)
    return InnerBLAS.rounding_depth(getfield(InnerBLAS, op), alg, T, dims...)
end

# The weighted products on the checked rows and columns (the lower triangle
# for the rank form): the products in the reference precision and the bound
# of the depth of the product with the rounding of the weights.
function check_results(b::Backend, c::Case{WeightedCaseKernel,T}, ops,
                       results::AbstractVector; λ::Real=6.0) where {T}
    check_result_axes(results, ops.y)
    R = reference_type(T)
    k = c.kernel
    m, n, kk = c.m, c.n, k.k
    op = Symbol(kernel_name(c))
    D = k.rank ? composition_depth(b, op, T, n, kk) : composition_depth(b, op, T, m, n, kk)
    μ = composition_weight(T, c.alpha, m, n, kk)
    bound, pbound = bounds(T, D, complex_factor(T, c.alpha, c.beta), μ, λ)
    herm = k.herm && T <: Complex
    opA(i, p) = k.rank || k.transA == 'N' ? R(ops.A[i, p]) :
                k.transA == 'C' ? conj(R(ops.A[p, i])) : R(ops.A[p, i])
    second(p, j) = !k.rank ? R(ops.B[p, j]) : herm ? conj(R(ops.A[j, p])) : R(ops.A[j, p])
    α, β = R(c.alpha), R(c.beta)
    worst = worst_prob = 0.0
    rows = k.rank ? check_lines(n) : check_lines(m)
    for i in rows, j in check_lines(n)
        k.rank && j > i && continue
        s = zero(R)
        S = zero(real(R))
        for p in 1:kk
            w = R(ops.d[p])
            t = opA(i, p) * w
            s += t * second(p, j)
            S += abs(t) * abs(second(p, j))
        end
        exact = α * s
        S *= abs(α)
        if !iszero(c.beta)
            y0 = k.rank ? lower_element(ops.y0, i, j, herm, R) : R(ops.y0[i, j])
            exact += β * y0
            S += abs(β) * abs(y0)
        end
        for result in results
            err = abs(R(result[i, j]) - exact)
            worst = max_ratio(worst, ratio(err, bound(S)))
            worst_prob = max_ratio(worst_prob, ratio(err, pbound(S)))
        end
    end
    return finish(D, true, eps(real(T)) / 2, worst, worst_prob, counts(c).terms,
                  length(results))
end

# The inverse congruence on the checked elements of the lower triangle, from
# the columns y = F⁻¹ u of the checked columns of U, solved in the reference
# precision. The solve's backward error (F + ΔF) ŷ = u, |ΔF| ≤ γ |F|, makes
# |ŷ - y| ≤ γ G |y| with G = |F⁻¹| |F|, which is computed in Float64; with
# the depth of the solve and the product together, the error of an element
# is bounded to first order by γ(D) times |α| (gᵢᵀ|yⱼ| + |yᵢ|ᵀgⱼ + |yᵢ|ᵀ|yⱼ|)
# + |β c|, with g = G |y|. The inputs have a factor whose condition is at
# most √5.
function check_results(b::Backend, c::Case{PocongCaseKernel,T}, ops,
                       results::AbstractVector; λ::Real=6.0) where {T}
    check_result_axes(results, ops.y)
    R = reference_type(T)
    m, n = c.m, c.n
    D = composition_depth(b, :pocong!, T, m, n)
    μ = composition_weight(T, c.alpha, m, n)
    bound, pbound = bounds(T, D, complex_factor(T, c.alpha, c.beta), μ, λ)
    herm = T <: Complex
    F64 = T <: Complex ? ComplexF64 : Float64
    L = LinearAlgebra.LowerTriangular(F64.(ops.F))
    G = abs.(inv(L)) * abs.(L)
    lines = check_lines(n)
    Y = Dict{Int,Vector{R}}()
    for j in lines
        y = R.(ops.U[:, j])
        for p in 1:m
            for q in 1:(p - 1)
                y[p] -= R(ops.F[p, q]) * y[q]
            end
            y[p] /= R(ops.F[p, p])
        end
        Y[j] = y
    end
    absY = Dict(j => Float64.(abs.(y)) for (j, y) in Y)
    g = Dict(j => G * a for (j, a) in absY)
    α, β = R(c.alpha), R(c.beta)
    worst = worst_prob = 0.0
    for i in lines, j in lines
        j <= i || continue
        s = zero(R)
        for p in 1:m
            s += (herm ? conj(Y[i][p]) : Y[i][p]) * Y[j][p]
        end
        S = real(R)(abs(c.alpha) * sum(p -> g[i][p] * absY[j][p] + absY[i][p] * g[j][p] +
                                            absY[i][p] * absY[j][p], 1:m; init=0.0))
        exact = α * s
        if !iszero(c.beta)
            y0 = lower_element(ops.y0, i, j, true, R)
            exact += β * y0
            S += abs(β) * abs(y0)
        end
        for result in results
            err = abs(R(result[i, j]) - exact)
            worst = max_ratio(worst, ratio(err, bound(S)))
            worst_prob = max_ratio(worst_prob, ratio(err, pbound(S)))
        end
    end
    return finish(D, true, eps(real(T)) / 2, worst, worst_prob, counts(c).terms,
                  length(results))
end
