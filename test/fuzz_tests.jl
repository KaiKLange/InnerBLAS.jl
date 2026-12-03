# Weekly seeded differential checks (`FuzzCases`). A case fixes an element
# type, a kernel and the layouts of its operands, and draws shapes, flags and
# scalars for them: compilation of a new type and layout bounds the number of
# cases, so each case takes several draws.

@testitem "fuzz: gemm!, gemmt! and the rank-k products" tags = [:products, :sweep] setup = [FuzzCases] begin
    using LinearAlgebra
    const IB = InnerBLAS
    for case in 1:24
        rng = fuzz_rng(1, case)
        T = fuzz_type(rng)
        kernel = rand(rng, (:gemm, :gemm, :gemmt, :syrk, :herk, :syr2k, :her2k))
        dense = rand(rng, Bool)
        la, lb, lc = ntuple(_ -> dense ? :dense : rand(rng, MATRIX_LAYOUTS), 3)
        for draw in 1:16
            m, n, k = fuzz_size(rng, T), fuzz_size(rng, T), fuzz_size(rng, T)
            upper = rand(rng, Bool)
            uplo = upper ? 'U' : 'L'
            ta, tb = rand(rng, ('N', 'T', 'C')), rand(rng, ('N', 'T', 'C'))
            α, β = fuzz_scalar(rng, T), fuzz_scalar(rng, T)
            text = "stream 1 case $case draw $draw: $kernel $T m=$m n=$n k=$k " *
                   "layouts=($la,$lb,$lc) uplo=$uplo ta=$ta tb=$tb α=$(repr(α)) β=$(repr(β))"
            if kernel === :gemm || kernel === :gemmt
                rows = kernel === :gemm ? m : n
                A = fuzz_matrix(rng, T, (ta == 'N' ? (rows, k) : (k, rows))..., la)
                B = fuzz_matrix(rng, T, (tb == 'N' ? (k, n) : (n, k))..., lb)
                C = unread_if_zero(fuzz_matrix(rng, T, rows, n, lc), β, T)
                oracle = () -> begin
                    wa, wb = op(wide(initial(A)), ta), op(wide(initial(B)), tb)
                    product_oracle(α, wa * wb, absolute(wa) * absolute(wb), β, C, T)
                end
                if kernel === :gemm
                    fuzz_call((a, tail) -> IB.gemm!(ta, tb, α, a[1], a[2], β, a[3], tail...),
                              (A, B, C), (3,), T, k + 1; kernel=IB.gemm!, description=text, oracle,
                              query=(tail...) -> IB.gemm_workspace_size(T, m, n, k, tail...))
                else
                    fuzz_call((a, tail) -> IB.gemmt!(uplo, ta, tb, α, a[1], a[2], β, a[3],
                                                     tail...),
                              (A, B, C), (3,), T, k + 1; kernel=IB.gemmt!, description=text,
                              oracle, masks=(triangle(n, upper),),
                              query=(tail...) -> IB.gemmt_workspace_size(T, n, k, tail...))
                end
                continue
            end
            hermitian = kernel in (:herk, :her2k)
            two = kernel in (:syr2k, :her2k)
            trans = hermitian ? rand(rng, ('N', 'C')) : rand(rng, ('N', 'T'))
            kernel === :herk && (α = fuzz_scalar(rng, T; real_only=true))
            hermitian && (β = fuzz_scalar(rng, T; real_only=true))
            text *= " trans=$trans α=$(repr(α)) β=$(repr(β))"
            dims = trans == 'N' ? (n, k) : (k, n)
            A = fuzz_matrix(rng, T, dims..., la)
            B = fuzz_matrix(rng, T, dims..., lb)
            C = fuzz_matrix(rng, T, n, n, lc)
            hermitian && (C = real_diagonal(C))
            C = unread_if_zero(C, β, T)
            oracle = () -> begin
                wa = wide(initial(A))
                wb = two ? wide(initial(B)) : wa
                a = converted(α, T)
                flip = hermitian ? adjoint : transpose
                left, right = trans == 'N' ? (wa, flip(wb)) : (flip(wa), wb)
                other_left, other_right = trans == 'N' ? (wb, flip(wa)) : (flip(wb), wa)
                bound = absolute(left) * absolute(right)
                if two
                    # α is applied here; the scalar of the oracle is one.
                    P = a .* (left * right) .+ (hermitian ? conj(a) : a) .* (other_left * other_right)
                    bound = Float64(abs(a)) .* (bound .+ absolute(other_left) * absolute(other_right))
                    return product_oracle(1, P, bound, β, C, T)
                end
                return product_oracle(α, left * right, bound, β, C, T)
            end
            f = kernel === :syrk ? IB.syrk! : kernel === :herk ? IB.herk! :
                kernel === :syr2k ? IB.syr2k! : IB.her2k!
            if two
                fuzz_call((a, tail) -> f(uplo, trans, α, a[1], a[2], β, a[3], tail...),
                          (A, B, C), (3,), T, 2k + 2; kernel=f, description=text, oracle,
                          masks=(triangle(n, upper),),
                          query=(tail...) -> IB.gemmt_workspace_size(T, n, k, tail...))
            else
                fuzz_call((a, tail) -> f(uplo, trans, α, a[1], β, a[2], tail...),
                          (A, C), (2,), T, k + 1; kernel=f, description=text, oracle,
                          masks=(triangle(n, upper),),
                          query=(tail...) -> IB.syrk_workspace_size(T, n, k, tail...))
            end
        end
    end
    fuzz_report("fuzz: gemm!, gemmt! and the rank-k products")
end

@testitem "fuzz: symm!, hemm!, trmm! and trsm!" tags = [:structured, :sweep] setup = [FuzzCases] begin
    using LinearAlgebra
    const IB = InnerBLAS
    for case in 1:20
        rng = fuzz_rng(2, case)
        T = fuzz_type(rng)
        kernel = rand(rng, (:symm, :hemm, :trmm, :trsm))
        # Integers have no division.
        kernel === :trsm && T <: Integer && (kernel = :trmm)
        dense = rand(rng, Bool)
        la, lb, lc = ntuple(_ -> dense ? :dense : rand(rng, MATRIX_LAYOUTS), 3)
        for draw in 1:16
            m, n = fuzz_size(rng, T), fuzz_size(rng, T)
            left, upper = rand(rng, Bool), rand(rng, Bool)
            side, uplo = left ? 'L' : 'R', upper ? 'U' : 'L'
            order = left ? m : n
            α, β = fuzz_scalar(rng, T), fuzz_scalar(rng, T)
            text = "stream 2 case $case draw $draw: $kernel $T m=$m n=$n layouts=($la,$lb,$lc) " *
                   "side=$side uplo=$uplo α=$(repr(α))"
            if kernel === :symm || kernel === :hemm
                hermitian = kernel === :hemm
                A = fuzz_matrix(rng, T, order, order, la)
                hermitian && (A = real_diagonal(A))
                full = wide(expand(initial(A), upper, hermitian))
                A = unread_triangle(A, upper)
                B = fuzz_matrix(rng, T, m, n, lb)
                C = unread_if_zero(fuzz_matrix(rng, T, m, n, lc), β, T)
                oracle = () -> begin
                    wb = wide(initial(B))
                    P = left ? full * wb : wb * full
                    bound = left ? absolute(full) * absolute(wb) : absolute(wb) * absolute(full)
                    product_oracle(α, P, bound, β, C, T)
                end
                f = hermitian ? IB.hemm! : IB.symm!
                fuzz_call((a, tail) -> f(side, uplo, α, a[1], a[2], β, a[3], tail...),
                          (A, B, C), (3,), T, order + 1; kernel=f,
                          description=text * " β=$(repr(β))", oracle,
                          query=(tail...) -> IB.symm_workspace_size(T, side, m, n, tail...))
                continue
            end
            trans = rand(rng, ('N', 'T', 'C'))
            unit = rand(rng, Bool)
            diag = unit ? 'U' : 'N'
            text *= " trans=$trans diag=$diag"
            A = fuzz_matrix(rng, T, order, order, la)
            kernel === :trsm && (A = dominant_triangle(A))
            factor = op(wide(triangular(initial(A), upper, unit)), trans)
            A = unread_triangle(A, upper; unit)
            B = fuzz_matrix(rng, T, m, n, lb)
            wb = wide(initial(B))
            a = converted(α, T)
            if kernel === :trmm
                oracle = () -> begin
                    P = left ? factor * wb : wb * factor
                    bound = left ? absolute(factor) * absolute(wb) :
                            absolute(wb) * absolute(factor)
                    ((a .* P,), (Float64(abs(a)) .* bound,))
                end
                fuzz_call((x, tail) -> IB.trmm!(side, uplo, trans, diag, α, x[1], x[2], tail...),
                          (A, B), (2,), T, order + 1; kernel=IB.trmm!, description=text, oracle,
                          query=(tail...) -> IB.trmm_workspace_size(T, side, m, n, tail...))
            else
                # The componentwise residual of the solve, which holds
                # whatever the condition of the triangle.
                check = outs -> begin
                    X = wide(outs[1])
                    residual = (left ? factor * X : X * factor) .- a .* wb
                    bound = (left ? absolute(factor) * absolute(X) :
                             absolute(X) * absolute(factor)) .+ Float64(abs(a)) .* absolute(wb)
                    found = outside_bound(residual, zero(residual), bound, T, order + 1, nothing)
                    found === nothing ? nothing :
                    "residual at index $(found[1]): $(found[2]) against $(found[3])"
                end
                fuzz_call((x, tail) -> IB.trsm!(side, uplo, trans, diag, α, x[1], x[2], tail...),
                          (A, B), (2,), T, order + 1; kernel=IB.trsm!, description=text, check,
                          query=(tail...) -> IB.trsm_workspace_size(T, side, m, n, tail...))
            end
        end
    end
    fuzz_report("fuzz: symm!, hemm!, trmm! and trsm!")
end

@testitem "fuzz: Level 2 products, solves and updates" tags = [:other, :sweep] setup = [FuzzCases] begin
    using LinearAlgebra
    const IB = InnerBLAS
    kernels = (:gemv, :gemv, :symv, :hemv, :trmv, :trsv, :ger, :gerc, :syr, :her, :syr2, :her2)
    for case in 1:36
        rng = fuzz_rng(3, case)
        T = fuzz_type(rng)
        kernel = rand(rng, kernels)
        kernel === :trsv && T <: Integer && (kernel = :trmv)
        dense = rand(rng, Bool)
        la = dense ? :dense : rand(rng, MATRIX_LAYOUTS)
        lx, ly = ntuple(_ -> dense ? :dense : rand(rng, VECTOR_LAYOUTS), 2)
        for draw in 1:12
            m, n = fuzz_size(rng, T), fuzz_size(rng, T)
            upper = rand(rng, Bool)
            uplo = upper ? 'U' : 'L'
            trans = rand(rng, ('N', 'T', 'C'))
            α, β = fuzz_scalar(rng, T), fuzz_scalar(rng, T)
            text = "stream 3 case $case draw $draw: $kernel $T m=$m n=$n " *
                   "layouts=($la,$lx,$ly) uplo=$uplo trans=$trans α=$(repr(α)) β=$(repr(β))"
            if kernel === :gemv
                A = fuzz_matrix(rng, T, m, n, la)
                x = fuzz_vector(rng, T, trans == 'N' ? n : m, lx)
                y = unread_if_zero(fuzz_vector(rng, T, trans == 'N' ? m : n, ly), β, T)
                oracle = () -> begin
                    wa, wx = op(wide(initial(A)), trans), wide(initial(x))
                    product_oracle(α, wa * wx, absolute(wa) * absolute(wx), β, y, T)
                end
                # The query takes the dimensions of op(A).
                rows, columns = trans == 'N' ? (m, n) : (n, m)
                fuzz_call((a, tail) -> IB.gemv!(trans, α, a[1], a[2], β, a[3], tail...),
                          (A, x, y), (3,), T, max(m, n) + 1; kernel=IB.gemv!, description=text,
                          oracle,
                          query=(tail...) -> IB.gemv_workspace_size(T, rows, columns, tail...))
            elseif kernel === :symv || kernel === :hemv
                hermitian = kernel === :hemv
                A = fuzz_matrix(rng, T, n, n, la)
                hermitian && (A = real_diagonal(A))
                full = wide(expand(initial(A), upper, hermitian))
                A = unread_triangle(A, upper)
                x = fuzz_vector(rng, T, n, lx)
                y = unread_if_zero(fuzz_vector(rng, T, n, ly), β, T)
                oracle = () -> begin
                    wx = wide(initial(x))
                    product_oracle(α, full * wx, absolute(full) * absolute(wx), β, y, T)
                end
                f = hermitian ? IB.hemv! : IB.symv!
                fuzz_call((a, tail) -> f(uplo, α, a[1], a[2], β, a[3], tail...),
                          (A, x, y), (3,), T, n + 1; kernel=f, description=text, oracle,
                          query=(tail...) -> IB.symv_workspace_size(T, n, tail...))
            elseif kernel === :trmv || kernel === :trsv
                unit = rand(rng, Bool)
                diag = unit ? 'U' : 'N'
                A = fuzz_matrix(rng, T, n, n, la)
                kernel === :trsv && (A = dominant_triangle(A))
                factor = op(wide(triangular(initial(A), upper, unit)), trans)
                A = unread_triangle(A, upper; unit)
                x = fuzz_vector(rng, T, n, lx)
                wx = wide(initial(x))
                query = (tail...) -> IB.trsv_workspace_size(T, n, tail...)
                if kernel === :trmv
                    oracle = () -> ((factor * wx,), (absolute(factor) * absolute(wx),))
                    fuzz_call((a, tail) -> IB.trmv!(uplo, trans, diag, a[1], a[2], tail...),
                              (A, x), (2,), T, n + 1; kernel=IB.trmv!,
                              description=text * " diag=$diag", oracle, query)
                else
                    check = outs -> begin
                        solved = wide(outs[1])
                        residual = factor * solved .- wx
                        bound = absolute(factor) * absolute(solved) .+ absolute(wx)
                        found = outside_bound(residual, zero(residual), bound, T, n + 1, nothing)
                        found === nothing ? nothing :
                        "residual at index $(found[1]): $(found[2]) against $(found[3])"
                    end
                    fuzz_call((a, tail) -> IB.trsv!(uplo, trans, diag, a[1], a[2], tail...),
                              (A, x), (2,), T, n + 1; kernel=IB.trsv!,
                              description=text * " diag=$diag", check, query)
                end
            elseif kernel === :ger || kernel === :gerc
                x = fuzz_vector(rng, T, m, lx)
                y = fuzz_vector(rng, T, n, ly)
                A = fuzz_matrix(rng, T, m, n, la)
                oracle = () -> begin
                    wx, wy = wide(initial(x)), wide(initial(y))
                    kernel === :gerc && (wy = conj(wy))
                    product_oracle(α, wx * transpose(wy),
                                   absolute(wx) * transpose(absolute(wy)), 1, A, T)
                end
                f = kernel === :ger ? IB.ger! : IB.gerc!
                fuzz_call((a, tail) -> f(α, a[1], a[2], a[3], tail...), (x, y, A), (3,), T, 2;
                          kernel=f, description=text, oracle)
            else
                hermitian = kernel in (:her, :her2)
                two = kernel in (:syr2, :her2)
                kernel === :her && (α = fuzz_scalar(rng, T; real_only=true))
                x = fuzz_vector(rng, T, n, lx)
                y = fuzz_vector(rng, T, n, ly)
                A = fuzz_matrix(rng, T, n, n, la)
                hermitian && (A = real_diagonal(A))
                oracle = () -> begin
                    wx = wide(initial(x))
                    wy = two ? wide(initial(y)) : wx
                    a = converted(α, T)
                    flip = hermitian ? adjoint : transpose
                    P = a .* (wx * flip(wy))
                    two && (P = P .+ (hermitian ? conj(a) : a) .* (wy * flip(wx)))
                    bound = Float64(abs(a)) .* (absolute(wx) * transpose(absolute(wy)))
                    two && (bound = bound .+ transpose(bound))
                    product_oracle(1, P, bound, 1, A, T)
                end
                f = kernel === :syr ? IB.syr! : kernel === :her ? IB.her! :
                    kernel === :syr2 ? IB.syr2! : IB.her2!
                text *= " α=$(repr(α))"
                query = (tail...) -> IB.syr_workspace_size(T, n, tail...)
                if two
                    fuzz_call((a, tail) -> f(uplo, α, a[1], a[2], a[3], tail...), (x, y, A), (3,),
                              T, 3; kernel=f, description=text, oracle, query,
                              masks=(triangle(n, upper),))
                else
                    fuzz_call((a, tail) -> f(uplo, α, a[1], a[2], tail...), (x, A), (2,), T, 2;
                              kernel=f, description=text, oracle, query,
                              masks=(triangle(n, upper),))
                end
            end
        end
    end
    fuzz_report("fuzz: Level 2 products, solves and updates")
end
