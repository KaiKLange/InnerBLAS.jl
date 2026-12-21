@testitem "Fast level 2: selection, flags and workspace" tags = [:other] setup = [TestUtils] begin
    using LinearAlgebra
    const IB = InnerBLAS
    # Fast against the reference, which takes no workspace: the output agrees
    # up to the order of the sums, and the other operands are unchanged.
    function compare_call(f, args)
        a = deepcopy(args)
        operands = args[end] isa Vector{UInt8} ? args[1:(end - 1)] : args
        expected = f(deepcopy(operands)..., IB.Reference())
        out = f(a..., IB.Fast())
        @test rounding_close(out, expected, operands)
        for (x, original) in zip(a, operands)
            x === out || @test isequal(x, original)
        end
    end
    for T in (Float32, Float64, ComplexF32, ComplexF64, Float16), n in (0:49..., 65)
        A = T[i == j ? 4 : (i + j) / 128 for i in 1:n, j in 1:n]
        T <: Complex && (A .+= T(0, 1 / 64))
        x, y = T[mod(i, 7) / 8 for i in 1:n], T[mod(i, 5) / 8 for i in 1:n]
        for trans in ('N', 'T', 'C')
            B = T[(i + j) / 128 for i in 1:n, j in 1:(n + 2)]
            m, k = trans == 'N' ? size(B) : reverse(size(B))
            v, out = ones(T, k), fill(T(NaN), m)
            compare_call(IB.gemv!, (trans, 1.25, B, v, 0, out))
            ws = zeros(UInt8, IB.gemv_workspace_size(T, m, k, IB.Fast()))
            compare_call(IB.gemv!, (trans, 1.25, B, v, 0, out, ws))
            flag = IB.op_flag(trans, T)
            for uplo in ('U', 'L'), diag in ('N', 'U')
                # Narrow vectors for 16 lanes and op(A) transposed below
                # FAST_NARROW_ORDERS, and otherwise the default with peeling.
                dm = IB.default_algorithm(IB.trmv!, A, x)
                narrow = IB.fast_narrow(IB.trmv!, dm, flag, n)
                if narrow === dm
                    compare_call(IB.trmv!, (uplo, trans, diag, A, x))
                else
                    @test isequal(IB.trmv!(uplo, trans, diag, A, copy(x), IB.Fast()),
                                  IB.trmv!(uplo, trans, diag, A, copy(x), narrow))
                end
                # trsv! with op(A) transposed takes blocks from an order
                # (test/fast_trsv_tests.jl).
                d = IB.fast_narrow(IB.trsv!, IB.default_algorithm(IB.trsv!, A, x), flag, n)
                alg = trans == 'N' ? d : IB.fast_trsv(d, IB.Trans())
                @test isequal(IB.trsv!(uplo, trans, diag, A, copy(x), IB.Fast()),
                              IB.trsv!(uplo, trans, diag, A, copy(x), alg))
            end
        end
        for f in (IB.ger!, IB.geru!, IB.gerc!)
            compare_call(f, (1.25, x, y, A))
        end
        for uplo in ('U', 'L')
            # SYMV and HEMV take the lane sums of FusedSymv for a BLAS type
            # (test/fast_symv_tests.jl) and the default otherwise.
            fused = IB.fused_symv(IB.default_algorithm(IB.symv!, A, x, y), T)
            for f in (IB.symv!, IB.hemv!)
                @test isequal(f(uplo, 1.25, A, x, 0.5, copy(y), IB.Fast()),
                              f(uplo, 1.25, A, x, 0.5, copy(y), fused))
                ws = zeros(UInt8, IB.symv_workspace_size(T, n, IB.Fast()))
                @test isequal(f(uplo, 1.25, A, x, 0.5, copy(y), ws, IB.Fast()),
                              f(uplo, 1.25, A, x, 0.5, copy(y), ws, fused))
            end
            for f in (IB.syr!, IB.her!)
                compare_call(f, (uplo, 1.25, x, A))
            end
            for f in (IB.syr2!, IB.her2!)
                compare_call(f, (uplo, 1.25, x, y, A))
            end
        end
    end
end

@testitem "Fast level 2: layouts, wrappers and validation" tags = [:other] setup = [TestUtils] begin
    using LinearAlgebra
    const IB = InnerBLAS
    A = [i == j ? 4.0 : (i + j) / 128 for i in 1:7, j in 1:7]
    x = collect(1.0:7.0)
    for (_, M) in matrix_variants(A)
        for trans in ('N', 'T', 'C')
            a, b = view(zeros(14), 1:2:14), view(zeros(14), 1:2:14)
            IB.gemv!(trans, 1, M, x, 0, a, IB.Fast())
            IB.gemv!(trans, 1, M, x, 0, b, IB.Reference())
            @test rounding_close(a, b, 7)
            for f in (IB.trsv!, IB.trmv!)
                a .= x; b .= x
                f('L', trans, 'N', M, a, zeros(UInt8, IB.trsv_workspace_size(Float64, 7)),
                  IB.Fast())
                f('L', trans, 'N', M, b, IB.Reference())
                @test rounding_close(a, b, 7)
            end
        end
        for f in (IB.symv!, IB.hemv!)
            alg = IB.layout(M) isa IB.UnitStride ? IB.fused_symv(IB.default_gemv(Float64), Float64) :
                  IB.default_gemv(Float64)
            @test f('L', 1, M, x, 0, zeros(7), IB.Fast()) ==
                  f('L', 1, M, x, 0, zeros(7), alg)
        end
        for f in (IB.ger!, IB.geru!, IB.gerc!)
            a, b = deepcopy(M), deepcopy(M)
            @test rounding_close(f(1, x, x, a, IB.Fast()), f(1, x, x, b, IB.Reference()), 7)
        end
    end
    @test rounding_close(IB.gemv!(1, transpose(A), x, 0, zeros(7), IB.Fast()),
                         IB.gemv!(1, transpose(A), x, 0, zeros(7), IB.Reference()), 7)
    for f in (IB.trsv!, IB.trmv!), M in (LowerTriangular(A), adjoint(UnitUpperTriangular(A)))
        @test rounding_close(f(M, copy(x), IB.Fast()), f(M, copy(x), IB.Reference()), 7)
    end
    # Query bounds are enforced even when mixed types select a no-scratch fallback.
    B = Float32.(A)
    for (f, query, args) in (
        (IB.gemv!, IB.gemv_workspace_size, ('N', 1, B, x, 0, zeros(7))),
        (IB.symv!, IB.symv_workspace_size, ('L', 1, B, x, 0, zeros(7))))
        bytes = query === IB.gemv_workspace_size ? query(Float64, 7, 7, IB.Fast()) :
                query(Float64, 7, IB.Fast())
        @test bytes > 0
        @test_throws ArgumentError f(args..., zeros(UInt8, bytes - 1), IB.Fast())
        @test args[end] == zeros(7)
        @test rounding_close(f(args..., zeros(UInt8, bytes), IB.Fast()),
                             f(deepcopy(args)..., IB.Reference()), 7)
    end
    @test IB.gemv!('N', 1, Int.(round.(A)), Int.(x), 0, zeros(Int, 7), IB.Fast()) ==
          IB.gemv!('N', 1, Int.(round.(A)), Int.(x), 0, zeros(Int, 7), IB.Reference())
    @test_throws ArgumentError IB.gemv!('X', 1, A, x, 0, zeros(7), IB.Fast())
    @test_throws DimensionMismatch IB.gemv!('N', 1, A, ones(6), 0, zeros(7), IB.Fast())
    @test_throws ArgumentError IB.her!('L', 1im, x, copy(A), IB.Fast())
    for query in (IB.symv_workspace_size, IB.trsv_workspace_size)
        @test_throws ArgumentError query(Float64, -1, IB.Fast())
    end
    @test_throws ArgumentError IB.gemv_workspace_size(Float64, -1, 7, IB.Fast())
end

@testitem "Fast level 2: accuracy queries and allocation" tags = [:other, :allocation] setup = [TestUtils] begin
    const IB = InnerBLAS
    for T in (Float64, ComplexF64)
        A, x, y = ones(T, 7, 7), ones(T, 7), ones(T, 7)
        for (f, args, dims, scalars) in (
            (IB.gemv!, ('N', 1, A, x, 0, y), (7, 7), (1,)),
            (IB.symv!, ('L', 1, A, x, 0, y), (7,), (1,)),
            (IB.hemv!, ('L', 1, A, x, 0, y), (7,), (1,)),
            (IB.ger!, (1, x, y, A), (7, 7), (1,)),
            (IB.geru!, (1, x, y, A), (7, 7), (1,)),
            (IB.gerc!, (1, x, y, A), (7, 7), (1,)),
            (IB.syr!, ('L', 1, x, A), (7,), (1,)),
            (IB.her!, ('L', 1, x, A), (7,), (1,)),
            (IB.syr2!, ('L', 1, x, y, A), (7,), (1,)),
            (IB.her2!, ('L', 1, x, y, A), (7,), (1,)),
            (IB.trsv!, ('L', 'N', 'N', A, x), (7,), ()),
            (IB.trmv!, ('L', 'N', 'N', A, x), (7,), ()))
            @test isempty(allocations(f, map(typeof, args)..., typeof(IB.Fast())))
            for inner in (IB.default_algorithm(f, T), IB.Reference())
                @test IB.rounding_depth(f, IB.Fast(), T, dims...) >=
                      IB.rounding_depth(f, inner, T, dims...)
                @test IB.underflow_weight(f, IB.Fast(), T, scalars..., dims...) >=
                      IB.underflow_weight(f, inner, T, scalars..., dims...)
            end
        end
        ws = zeros(UInt8, IB.gemv_workspace_size(T, 7, 7, IB.Fast()))
        @test isempty(allocations(IB.gemv!, Char, Int, typeof(A), typeof(x), Int,
                                 typeof(y), typeof(ws), typeof(IB.Fast())))
        @test isempty(allocations(IB.hemv!, Char, Int, typeof(A), typeof(x), Int,
                                 typeof(y), typeof(ws), typeof(IB.Fast())))
    end
end

@testitem "Fast level 2: alignment peeling of gemv! with 'T' and 'C', and allocation" tags = [:other, :allocation] setup = [TestUtils] begin
    using StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(43)
    # m rows of a matrix whose leading dimension is a multiple of 64 bytes,
    # from the row `off` elements past a multiple of 64 bytes, so that every
    # column starts at that offset.
    function placed_matrix(T, m, n, off)
        e = 64 ÷ sizeof(T)
        P = test_randn(rng, T, e * cld(m + 2e, e), n)
        first = Int((-UInt(pointer(P))) & UInt(63)) ÷ sizeof(T) + off
        return view(P, (first + 1):(first + m), :)
    end
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        W = IB.default_width(T)
        e = 64 ÷ sizeof(T)
        rows = IB.PEEL_GEMV_VECTORS * W
        # Columns of the threshold rows, one row fewer, and a ragged tail; a
        # matrix of fewer bytes than the threshold; a single column.
        for (m, n) in ((rows, cld(IB.PEEL_GEMV_BYTES, rows * sizeof(T)) + 3),
                       (rows - 1, 2 * cld(IB.PEEL_GEMV_BYTES, rows * sizeof(T))),
                       (rows + W + 3, 2 * cld(IB.PEEL_GEMV_BYTES, rows * sizeof(T)) + 1),
                       (rows, 2), (cld(IB.PEEL_GEMV_BYTES, sizeof(T)) + 5, 1)),
            off in (0, 1, e ÷ 2, e - 1), trans in ('T', 'C'),
            (α, β) in ((1, 0), (T(0.75), T(-0.5)))

            A = placed_matrix(T, m, n, off)
            x = test_randn(rng, T, m)
            y0 = iszero(β) ? nan_filled(T, n) : test_randn(rng, T, n)
            y = IB.gemv!(trans, α, A, x, β, copy(y0), IB.Fast())
            peels = m >= rows && m * n * sizeof(T) >= IB.PEEL_GEMV_BYTES && off != 0
            # Without a head of the address, the rows after the last vector
            # can form the head (`GEMV_HEAD_ROWS`).
            peels || IB.head_rows(Val(W), m) > 0 ||
                @test isequal(y, IB.gemv!(trans, α, A, x, β, copy(y0)))
            opA = trans == 'T' ? transpose(to_reference(A)) : adjoint(to_reference(A))
            exact = to_reference(α) .* (opA * to_reference(x))
            iszero(β) || (exact .+= to_reference(β) .* to_reference(y0))
            S = abs(to_reference(α)) .* (abs.(opA) * abs.(to_reference(x)))
            iszero(β) || (S .+= abs(to_reference(β)) .* abs.(to_reference(y0)))
            D = IB.rounding_depth(IB.gemv!, IB.Fast(), T, n, m)
            μ = IB.underflow_weight(IB.gemv!, IB.Fast(), T, α, n, m)
            @test error_ratio(y, exact, product_bound(S, D, complex_factor(T, α, β), μ, T)) <= 1
            # A strided x with the peeled matrix, and exceptional values in
            # the head, at its end, after it and in the last vector.
            xs = view(repeat(x; inner=2), 1:2:(2m))
            @test error_ratio(IB.gemv!(trans, α, A, xs, β, copy(y0), IB.Fast()), exact,
                              product_bound(S, D, complex_factor(T, α, β), μ, T)) <= 1
            (peels && n > 1 && β == 0) || continue
            h = (e - off) % e
            for p in unique([1, h, h + 1, W, W + 1, m - W, m]), v in (Inf, NaN)
                a = A[p, 2]
                A[p, 2] = T(v)
                ye = IB.gemv!(trans, α, A, x, β, copy(y0), IB.Fast())
                yr = IB.gemv!(trans, α, A, x, β, copy(y0), IB.Reference())
                @test classes_match(ye, yr)
                A[p, 2] = a
            end
        end
    end
    T = Float64
    A = placed_matrix(T, 1024, 8, 3)
    x, y = ones(T, 1024), zeros(T, 8)
    @test isempty(allocations(IB.gemv!, Char, T, typeof(A), typeof(x), T, typeof(y),
                              typeof(IB.Fast())))
    T = ComplexF64
    A = placed_matrix(T, 1024, 8, 3)
    x, y = ones(T, 1024), zeros(T, 8)
    @test isempty(allocations(IB.gemv!, Char, T, typeof(A), typeof(x), T, typeof(y),
                              typeof(IB.Fast())))
end

@testitem "Fast level 2: alignment peeling of trmv! with 'T' and 'C', and allocation" tags = [:other, :allocation] setup = [TestUtils] begin
    using LinearAlgebra, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(47)
    # An n × n matrix whose leading dimension is a multiple of 64 bytes, from
    # the row `off` elements past a multiple of 64 bytes, and a vector at the
    # same offset.
    function placed_matrix(T, n, off)
        e = 64 ÷ sizeof(T)
        P = test_randn(rng, T, e * cld(n + 2e, e), n)
        first = Int((-UInt(pointer(P))) & UInt(63)) ÷ sizeof(T) + off
        return view(P, (first + 1):(first + n), :)
    end
    function placed(T, n, off)
        buf = test_randn(rng, T, n + 64)
        first = Int((-UInt(pointer(buf))) & UInt(63)) ÷ sizeof(T) + off
        return view(buf, (first + 1):(first + n))
    end
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        W = IB.default_width(T)
        e = 64 ÷ sizeof(T)
        t = IB.PEEL_GEMV_VECTORS * W
        for n in (t - 1, t, t + W + 3), off in (0, 1, e ÷ 2, e - 1), uplo in ('U', 'L'),
            trans in ('T', 'C'), diag in ('N', 'U')

            A = placed_matrix(T, n, off)
            x0 = placed(T, n, off)
            x = copyto!(placed(T, n, off), x0)
            IB.trmv!(uplo, trans, diag, A, x, IB.Fast())
            # Below the threshold, and for an aligned matrix whose parts all
            # start at row 1 (op(A) lower), the default bits, with the narrow
            # vectors of FAST_NARROW_ORDERS for 16 lanes; the parts of an
            # upper op(A) start below the diagonal, each at its own offset.
            if n < t || (off == 0 && uplo == 'U')
                xd = copyto!(placed(T, n, off), x0)
                d = IB.fast_narrow(IB.trmv!, IB.default_algorithm(IB.trmv!, A, xd),
                                   IB.op_flag(trans, T), n)
                @test isequal(x, IB.trmv!(uplo, trans, diag, A, xd, d))
            end
            M = to_reference(uplo == 'U' ? triu(A) : tril(A))
            diag == 'U' && (M[diagind(M)] .= 1)
            opM = trans == 'T' ? transpose(M) : adjoint(M)
            exact = opM * to_reference(x0)
            S = abs.(opM) * abs.(to_reference(x0))
            D = IB.rounding_depth(IB.trmv!, IB.Fast(), T, n)
            μ = IB.underflow_weight(IB.trmv!, IB.Fast(), T, n)
            @test error_ratio(x, exact, product_bound(S, D, complex_factor(T, 1, 0), μ, T)) <= 1
            # A strided x with the peeled matrix.
            xs = view(repeat(x0; inner=2), 1:2:(2n))
            IB.trmv!(uplo, trans, diag, A, xs, IB.Fast())
            @test error_ratio(xs, exact, product_bound(S, D, complex_factor(T, 1, 0), μ, T)) <= 1
            # Exceptional values at the first rows, at the end of the head and in
            # the last rows of a column.
            (n >= t && off != 0 && diag == 'N') || continue
            h = (e - off) % e
            for p in unique([1, h, h + 1, W + 1, n - 1, n]), v in (Inf, NaN)
                c = uplo == 'U' ? n : 1
                a = A[p, c]
                A[p, c] = T(v)
                xe = copyto!(placed(T, n, off), x0)
                xr = copy(x0)
                IB.trmv!(uplo, trans, diag, A, xe, IB.Fast())
                IB.trmv!(uplo, trans, diag, A, xr, IB.Reference())
                @test classes_match(xe, xr)
                A[p, c] = a
            end
        end
    end
    for T in (Float64, ComplexF64)
        A = placed_matrix(T, 256, 3)
        x = placed(T, 256, 3)
        @test isempty(allocations(IB.trmv!, Char, Char, Char, typeof(A), typeof(x),
                                  typeof(IB.Fast())))
    end
end

@testitem "Fast transposed triangular calls with a workspace and strided vector" tags = [:other, :allocation] begin
    using LinearAlgebra, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(7342)
    function check(f, A, x, ws)
        f('U', 'C', 'N', A, x, ws, IB.Fast())
        return @allocated f('U', 'C', 'N', A, x, ws, IB.Fast())
    end
    if Sys.ARCH === :aarch64
        for (f, T, n) in ((IB.trsv!, ComplexF64, 87), (IB.trmv!, Float32, 256),
                          (IB.trmv!, Float64, 143))
            @test !IB.fast_copy_order(f, T, n - 1)
            @test IB.fast_copy_order(f, T, n)
        end
        @test !IB.fast_copy_order(IB.trmv!, ComplexF32, 512)
    end
    # Orders at which the call copies the vector on every architecture.
    for (f, T, n) in ((IB.trsv!, ComplexF64, 128), (IB.trmv!, Float64, 193))
        @test IB.fast_copy_order(f, T, n)
        A = Matrix{T}(I, n, n) + triu(randn(rng, T, n, n), 1) / n
        parent_x = randn(rng, T, 2n)
        x = view(parent_x, (2n):-2:2)
        unused = parent_x[1:2:end]
        op = adjoint(UpperTriangular(A))
        expected = f === IB.trsv! ? op \ (op \ x) : op * (op * x)
        ws = zeros(UInt8, IB.trsv_workspace_size(T, n, IB.Fast()))
        @test check(f, A, x, ws) == 0
        @test x ≈ expected
        @test parent_x[1:2:end] == unused
    end
end

# Every small order, the orders around the copy thresholds of each kernel and
# type (`fast_copy_order`), both triangles, every flag and two steps: the
# call with the queried workspace gives the reference within the bound,
# writes only the elements of `x` and allocates nothing.
@testitem "Fast triangular calls with a workspace and strided vector, grid" tags = [:other, :allocation] begin
    using LinearAlgebra, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(7343)
    timed_bytes(f, u, t, d, A, x, ws) = @allocated f(u, t, d, A, x, ws, IB.Fast())
    for T in (Float32, Float64, ComplexF32, ComplexF64), f in (IB.trsv!, IB.trmv!)
        for n in vcat(0:24, [47, 48, 63, 64, 86, 87, 94, 95, 111, 112, 127, 128, 142, 143,
                             159, 160, 192, 193, 255, 256,
                             510, 511, 512, 513]), uplo in ('U', 'L')
            S = randn(rng, T, n, n) / max(n, 1)
            A = Matrix{T}(I, n, n) + (uplo == 'U' ? triu(S, 1) : tril(S, -1))
            ws = zeros(UInt8, IB.trsv_workspace_size(T, n, IB.Fast()))
            for trans in ('N', 'T', 'C'), diag in ('N', 'U'), step in (2, -3)
                len = 1 + (n - 1) * abs(step)
                parent_x = randn(rng, T, max(len, 0) + 2)
                saved = copy(parent_x)
                x = n == 0 ? view(parent_x, 1:0) :
                    step > 0 ? view(parent_x, 2:step:(1 + len)) :
                    view(parent_x, (1 + len):step:2)
                expected = f(uplo, trans, diag, A, copy(x), IB.Reference())
                f(uplo, trans, diag, A, x, ws, IB.Fast())
                @test norm(x - expected) <= 64 * max(n, 1) * eps(real(T)) * norm(expected)
                written = parentindices(x)[1]
                @test all(i -> i in written || isequal(parent_x[i], saved[i]),
                          eachindex(parent_x))
                @test timed_bytes(f, uplo, trans, diag, A, x, ws) == 0
            end
        end
    end
end

@testitem "Fast GEMV streams large Float64 matrices in column order" tags = [:other, :allocation] begin
    using Random
    const IB = InnerBLAS
    function check(rng, m, n)
        A = randn(rng, m, n)
        x = randn(rng, n)
        y = randn(rng, m)
        ws = zeros(UInt8, IB.gemv_workspace_size(Float64, m, n, IB.Fast()))
        for β in (0.0, 0.25)
            initial = iszero(β) ? fill(NaN, m) : copy(y)
            ref = IB.gemv!('N', 0.75, A, x, β, copy(initial), IB.Vectorized{8,4}())
            @test isequal(IB.gemv!('N', 0.75, A, x, β, copy(initial), IB.Fast()), ref)
            @test isequal(IB.gemv!('N', 0.75, A, x, β, copy(initial), ws, IB.Fast()), ref)
            @test (@allocated IB.gemv!('N', 0.75, A, x, β, y, ws, IB.Fast())) == 0
        end
    end
    rng = Xoshiro(2173)
    for (m, n) in ((1024, 2047), (1024, 2048), (1681, 1681))
        check(rng, m, n)
    end
end
