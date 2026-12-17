# A call without an algorithm and without a workspace takes the workspace of
# its task from TASK_WORKSPACE_WORK elementary products; smaller calls, calls
# with an explicit algorithm and calls with a workspace do not touch it.

@testitem "task workspace: default and Fast gemm! without a workspace" tags = [:products, :allocation] setup = [TestUtils] begin
    using StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261112)
    key = :InnerBLAS_task_workspace
    held() = get(task_local_storage(), key, nothing)
    for T in (Float64, ComplexF32)
        # A fresh task: its storage starts without the vector.
        fetch(Threads.@spawn begin
            @test held() === nothing
            n = 16
            A, B, C = test_randn(rng, T, n, n), test_randn(rng, T, n, n), test_randn(rng, T, n, n)
            d = IB.default_algorithm(IB.gemm!, A, B, C)
            @test bits_equal(IB.gemm!('N', 'N', 0.7, A, B, -0.3, copy(C)),
                             IB.gemm!('N', 'N', 0.7, A, B, -0.3, copy(C), d))
            @test held() === nothing
            n = 96
            @test n^3 >= IB.TASK_WORKSPACE_WORK
            A, B, C = test_randn(rng, T, n, n), test_randn(rng, T, n, n), test_randn(rng, T, n, n)
            ws = zeros(UInt8, IB.gemm_workspace_size(T, n, n, n, d))
            # An explicit algorithm leaves the task's storage alone.
            IB.gemm!('N', 'N', 0.7, A, B, -0.3, copy(C), d)
            @test held() === nothing
            for ta in ('N', 'T', 'C'), tb in ('N', 'T')
                expected = IB.gemm!(ta, tb, 0.7, A, B, -0.3, copy(C), ws)
                @test bits_equal(IB.gemm!(ta, tb, 0.7, A, B, -0.3, copy(C)), expected)
            end
            @test bits_equal(IB.gemm!(0.7, A, transpose(B), -0.3, copy(C)),
                             IB.gemm!(0.7, A, transpose(B), -0.3, copy(C), ws))
            v = held()
            @test v isa Vector{UInt8} && length(v) >= length(ws)
            @test IB.task_workspace(1) === v
            # Later calls reuse the vector and allocate nothing.
            Cc = copy(C)
            IB.gemm!('N', 'N', 0.7, A, B, -0.3, Cc)
            @test (@allocated IB.gemm!('N', 'N', 0.7, A, B, -0.3, Cc)) == 0
            @test held() === v
            fw = zeros(UInt8, IB.gemm_workspace_size(T, n, n, n, IB.Fast()))
            @test bits_equal(IB.gemm!('N', 'N', 0.7, A, B, -0.3, copy(C), IB.Fast()),
                             IB.gemm!('N', 'N', 0.7, A, B, -0.3, copy(C), fw, IB.Fast()))
            # Mixed element types run without it.
            fetch(Threads.@spawn begin
                IB.gemm!('N', 'N', 0.7, A, Float32.(real.(B)), -0.3, copy(ComplexF64.(C)))
                @test held() === nothing
            end)
            # A growing request keeps the same vector.
            big = IB.task_workspace(length(v) + 100)
            @test big === v && length(v) >= length(ws) + 100
        end)
    end
    # Dimension errors are raised before the workspace is used.
    @test_throws DimensionMismatch IB.gemm!('N', 'N', 1, ones(200, 100), ones(99, 200), 0,
                                           zeros(200, 200))
end

@testitem "task workspace: geqrf! without an algorithm runs Fast with the workspace of the task" tags = [:compositions] setup = [TestUtils] begin
    using StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261113)
    for T in (Float64, ComplexF32), (m, n) in ((90, 70), (70, 90), (530, 520))
        A = test_randn(rng, T, m, n)
        k = min(m, n)
        alg = IB.Fast()
        ws = zeros(UInt8, IB.geqrf_workspace_size(T, m, n))
        @test length(ws) == IB.geqrf_workspace_size(T, m, n, alg) > 0
        F, tau = IB.geqrf!(copy(A), zeros(T, k), ws, alg)
        G, gt = IB.geqrf!(copy(A), zeros(T, k), ws)
        @test bits_equal(F, G) && bits_equal(tau, gt)
        # Without a workspace, a call of this size takes that of the task.
        @test m * n * k >= IB.TASK_WORKSPACE_WORK
        for extra in ((), (alg,))
            G, gt = fetch(Threads.@spawn IB.geqrf!(copy(A), zeros(T, k), extra...))
            @test bits_equal(F, G) && bits_equal(tau, gt)
        end
        # An explicit default algorithm runs the vectorized form without one.
        d = IB.default_algorithm(IB.geqrf!, A, zeros(T, k))
        @test d isa IB.Unblocked
        H, ht = IB.geqrf!(copy(A), zeros(T, k), d)
        @test bits_equal(H, first(IB.geqrf!(copy(A), zeros(T, k), ws, d)))
    end
    # A small call without an algorithm runs Fast without a workspace.
    A = test_randn(rng, Float64, 20, 12)
    @test bits_equal(first(IB.geqrf!(copy(A), zeros(12))),
                     first(IB.geqrf!(copy(A), zeros(12), IB.Fast())))
end

@testitem "task workspace: the triangular wrappers of trsm! and trmm! take it as the flag forms do" tags = [:structured] setup = [TestUtils] begin
    using LinearAlgebra, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261116)
    held() = get(task_local_storage(), :InnerBLAS_task_workspace, nothing)
    # The result and the vector of a fresh task after the call.
    fresh(f, args...) = fetch(Threads.@spawn (f(args...), held()))
    for T in (Float64, ComplexF32), side in ('L', 'R'), f in (IB.trsm!, IB.trmm!)
        for n in (8, 96)
            A = test_randn(rng, T, n, n) + n * I
            B = test_randn(rng, T, n, n)
            forms = ((UpperTriangular(A), 'U', 'N', 'N'),
                     (transpose(UnitLowerTriangular(A)), 'L', 'T', 'U'),
                     (adjoint(LowerTriangular(A)), 'L', 'C', 'N'))
            for (wrapped, uplo, trans, diag) in forms, extra in ((), (IB.Fast(),))
                expected, flag_vector = fresh(f, side, uplo, trans, diag, 0.7, A, copy(B),
                                              extra...)
                got, vector = fresh(f, side, 0.7, wrapped, copy(B), extra...)
                @test bits_equal(got, expected)
                @test (vector === nothing) == (flag_vector === nothing)
                vector === nothing || @test length(vector) == length(flag_vector)
            end
            # The flag form takes the vector at the larger order only.
            taken = last(fresh(f, side, 'U', 'N', 'N', 0.7, A, copy(B))) !== nothing
            @test taken == (n == 96)
            # An explicit reproducible algorithm leaves the storage of the task alone.
            d = IB.default_algorithm(f, A, B)
            @test last(fresh(f, side, 0.7, UpperTriangular(A), copy(B), d)) === nothing
        end
    end
end

@testitem "task workspace: a widening that keeps the type takes it as Fast does" tags = [:structured] setup = [TestUtils] begin
    using LinearAlgebra, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261205)
    held() = get(task_local_storage(), :InnerBLAS_task_workspace, nothing)
    # The result and the vector of a fresh task after the call.
    fresh(f, args...) = fetch(Threads.@spawn (f(args...), held()))
    for T in (Float32, ComplexF32)
        fast, kept = IB.Fast(), IB.Widened{real(T)}(IB.Fast())
        wider = IB.Widened{widen(real(T))}(IB.Fast())
        # Orders below and above the work of the task for every kernel; the
        # dense symmetric products also borrow at the smaller one.
        for n in (16, 160)
            A = test_randn(rng, T, n, n) + n * I
            B, C = test_randn(rng, T, n, n), test_randn(rng, T, n, n)
            @test IB.task_algorithm(kept, A, B, C) === fast
            @test IB.task_algorithm(fast, A, B, C) === fast
            @test IB.task_algorithm(wider, A, B, C) === wider
            @test IB.task_algorithm(kept, A, B, Matrix{widen(T)}(C)) === kept
            calls = ((IB.symm!, ('L', 'U', 0.7, A, B, 0.3), C),
                     (IB.hemm!, ('R', 'L', 0.7, A, B, 0.3), C),
                     (IB.syrk!, ('U', 'N', 0.7, A, 0.3), C),
                     (IB.herk!, ('L', 'C', 0.7, A, 0.3), C),
                     (IB.syr2k!, ('U', 'N', 0.7, A, B, 0.3), C),
                     (IB.her2k!, ('L', 'N', 0.7, A, B, 0.3), C),
                     (IB.gemmt!, ('U', 'N', 'T', 0.7, A, B, 0.3), C),
                     (IB.trmm!, ('L', 'U', 'N', 'N', 0.7, A), B),
                     (IB.trsm!, ('R', 'L', 'T', 'U', 0.7, A), B),
                     (IB.trmm!, ('R', 0.7, UpperTriangular(A)), B),
                     (IB.trsm!, ('L', 0.7, LowerTriangular(A)), B))
            for (f, args, out) in calls
                expected, vector = fresh(f, args..., copy(out), fast)
                got, kept_vector = fresh(f, args..., copy(out), kept)
                # One task, one selection and one workspace: the same bits.
                @test bits_equal(got, expected)
                @test (kept_vector === nothing) == (vector === nothing)
                vector === nothing || @test length(kept_vector) == length(vector)
                n == 160 && @test vector !== nothing
                # A widening of the type leaves the storage of the task alone.
                @test last(fresh(f, args..., copy(out), wider)) === nothing
            end
        end
    end
end

# The rule of the workspace of the task is stated once (`takes_task_workspace`)
# for the entry points, the wrappers and the derivative rules.
@testitem "task workspace: one rule per kernel for the work and the query" tags = [:other] setup = [TestUtils] begin
    pin_tuned_profiles!()
    const IB = InnerBLAS
    fast, T = IB.Fast(), Float64
    w = IB.TASK_WORKSPACE_WORK
    @test w == 64^3
    # The elementary products of each kernel from the dimensions of its query.
    @test IB.task_products(IB.gemm!, 2, 3, 5) == (2, 3, 5)
    for f in (IB.symm!, IB.hemm!, IB.trsm!, IB.trmm!)
        @test IB.task_products(f, 'L', 2, 3) == IB.task_products(f, 'l', 2, 3) == (2, 3, 2)
        @test IB.task_products(f, 'R', 2, 3) == (2, 3, 3)
    end
    for f in (IB.syrk!, IB.herk!, IB.gemmt!, IB.syr2k!, IB.her2k!)
        @test IB.task_products(f, 3, 5) == (3, 3, 5)
        @test IB.task_work_bound(f) == 8w
        @test !IB.takes_task_workspace(f, fast, T, (64, 8 * 64 - 1))
        @test IB.takes_task_workspace(f, fast, T, (64, 8 * 64))
    end
    for f in (IB.potrf!, IB.trtri!, IB.potri!)
        @test IB.task_products(f, 7) == (7, 7, 7)
        @test !IB.takes_task_workspace(f, fast, T, (63,))
        @test IB.takes_task_workspace(f, fast, T, (64,))
    end
    for f in (IB.getrf!, IB.geqrf!)
        @test IB.task_products(f, 7, 3) == (7, 3, 3)
        @test !IB.takes_task_workspace(f, fast, T, (4096, 7))
        @test IB.takes_task_workspace(f, fast, T, (4096, 8))
    end
    for f in (IB.potrs!, IB.getrs!)
        @test IB.task_products(f, 7, 3) == (7, 7, 3)
        @test IB.takes_task_workspace(f, fast, T, (64, 64))
    end
    @test IB.takes_task_workspace(IB.gemm!, fast, T, (64, 64, 64))
    @test !IB.takes_task_workspace(IB.gemm!, fast, T, (64, 64, 63))
    @test IB.takes_task_workspace(IB.trsm!, fast, T, ('R', 1, 512))
    @test !IB.takes_task_workspace(IB.trsm!, fast, T, ('L', 1, 512))
    # Fast only, a BLAS type, and arrays of one element type.
    for alg in (IB.Reference(), IB.default_algorithm(IB.gemm!, T), IB.Tuned())
        @test !IB.takes_task_workspace(IB.gemm!, alg, T, (64, 64, 64))
    end
    @test !IB.takes_task_workspace(IB.gemm!, fast, Float16, (64, 64, 64))
    @test !IB.takes_task_workspace(IB.gemm!, fast, BigFloat, (64, 64, 64))
    A, B = zeros(64, 64), zeros(Float32, 64, 64)
    @test IB.takes_task_workspace(IB.gemm!, fast, (64, 64, 64), A, A, A)
    @test !IB.takes_task_workspace(IB.gemm!, fast, (64, 64, 64), A, B, A)
    @test !IB.takes_task_workspace(IB.gemm!, fast, (64, 64, 64), B, A, A)
    @test IB.uniform_blas(Float64, A, A) && !IB.uniform_blas(Float64, A, B)
    @test !IB.uniform_blas(BigFloat, zeros(BigFloat, 1))
    # The query of each kernel takes the dimensions of the rule.
    for (f, dims) in ((IB.gemm!, (64, 64, 64)), (IB.symm!, ('L', 64, 64)),
                      (IB.hemm!, ('R', 64, 64)), (IB.syrk!, (64, 512)), (IB.herk!, (64, 512)),
                      (IB.gemmt!, (64, 512)), (IB.syr2k!, (64, 512)), (IB.her2k!, (64, 512)),
                      (IB.trsm!, ('L', 64, 64)), (IB.trmm!, ('R', 64, 64)), (IB.potrf!, (64,)),
                      (IB.getrf!, (64, 64)), (IB.geqrf!, (64, 64)), (IB.trtri!, (64,)),
                      (IB.potri!, (64,)), (IB.potrs!, (64, 64)), (IB.getrs!, (64, 64)))
        @test IB.takes_task_workspace(f, fast, T, dims)
        @test IB.workspace_query(f)(T, dims..., fast) isa Int
    end
    @test IB.plain_algorithm() === IB.plain_algorithm(IB.gemm!, A, A, A) === IB.PLAIN_FAST ===
          IB.Fast()
end

# A call without an algorithm converts integer and floating-point scalars of
# the machine before its checked entry point (`plain_scalar`), so that the
# entry point runs with the scalars of the compute type.
@testitem "plain call: scalars convert before the checked entry point" tags = [:other] setup = [TestUtils] begin
    using StableRNGs, LinearAlgebra
    const IB = InnerBLAS
    ps(a, arrays...) = IB.plain_scalar(:gemm!, :α, a, arrays...)
    A64, A32, Ac = zeros(2, 2), zeros(Float32, 2, 2), zeros(ComplexF32, 2, 2)
    for a in (1, true, 0x02, Int8(-3), 0.5f0, 0.5, Float16(0.5))
        @test ps(a, A64, A64) === Float64(a)
        @test ps(a, A32) === Float32(a)
        @test ps(a, A32, A64) === Float64(a)
        # A real scalar stays real for a complex compute type.
        @test ps(a, Ac, A32) === Float32(a)
        @test ps(a, Ac, A64) === Float64(a)
        # Other compute types keep the scalar for the entry point.
        for X in (zeros(Float16, 2), zeros(BigFloat, 2), zeros(Int, 2), Real[1.0])
            @test ps(a, X) === a
        end
    end
    @test ps(0.1, A32) === Float32(0.1)
    @test ps(1 + 2im, Ac) === ComplexF32(1, 2)
    @test ps(1.0 + 2.0im, Ac, A64) === ComplexF64(1, 2)
    # A complex scalar for a real compute type keeps its check in the entry.
    @test ps(1 + 2im, A64) === 1 + 2im
    @test ps(1 + 0im, A64) === 1 + 0im
    # Scalars of other types are unchanged.
    for a in (1 // 2, big(1), big(0.5), π)
        @test ps(a, A64) === a
    end
    # The dot operand has an independent promotion after the update to y.
    x = Float32[2, 3]
    y = zeros(Float32, 2)
    @test_throws ArgumentError IB.axpy_dot!(complex(1.0, 2.0^-180), x, y, ComplexF64[1, 2])
    @test iszero(y)
    @test IB.axpy_dot!(2, x, y, ComplexF64[1, 2]) == 16
    @test y == [4, 6]
    @test ps(2, adjoint(A64), A64) === 2.0
    # The calls give the bits of the calls with the converted scalars.
    rng = StableRNG(20261117)
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        n = 9
        A, B, C = test_randn(rng, T, n, n), test_randn(rng, T, n, n), test_randn(rng, T, n, n)
        x, y = test_randn(rng, T, n), test_randn(rng, T, n)
        R = real(T)
        tc = T <: Complex ? 'C' : 'T'
        ws = zeros(UInt8, IB.gemm_workspace_size(T, n, n, n))
        @test bits_equal(IB.gemm!('N', tc, 2, A, B, true, copy(C)),
                         IB.gemm!('N', tc, R(2), A, B, R(1), copy(C)))
        @test bits_equal(IB.gemm!('N', tc, 2, A, B, 0.5, copy(C), ws),
                         IB.gemm!('N', tc, R(2), A, B, R(0.5), copy(C), ws))
        @test bits_equal(IB.gemm!(2, A, adjoint(B), -1, copy(C)),
                         IB.gemm!(R(2), A, adjoint(B), R(-1), copy(C)))
        @test bits_equal(IB.gemm!(2, A, adjoint(B), -1, copy(C), ws),
                         IB.gemm!(R(2), A, adjoint(B), R(-1), copy(C), ws))
        @test bits_equal(IB.gemv!(tc, 2, A, x, -1, copy(y)),
                         IB.gemv!(tc, R(2), A, x, R(-1), copy(y)))
        @test bits_equal(IB.gemv!(2, transpose(A), x, -1, copy(y)),
                         IB.gemv!(R(2), transpose(A), x, R(-1), copy(y)))
        for (f!, g!) in ((IB.symv!, IB.symm!), (IB.hemv!, IB.hemm!))
            @test bits_equal(f!('U', 2, A, x, -1, copy(y)), f!('U', R(2), A, x, R(-1), copy(y)))
            @test bits_equal(g!('L', 'U', 2, A, B, -1, copy(C)),
                             g!('L', 'U', R(2), A, B, R(-1), copy(C)))
        end
        for f! in (IB.syrk!, IB.herk!)
            @test bits_equal(f!('U', 'N', 2, A, -1, copy(C)), f!('U', 'N', R(2), A, R(-1), copy(C)))
        end
        for f! in (IB.syr2k!, IB.her2k!)
            @test bits_equal(f!('L', 'N', 2, A, B, -1, copy(C)),
                             f!('L', 'N', R(2), A, B, R(-1), copy(C)))
        end
        @test bits_equal(IB.gemmt!('U', 'N', tc, 2, A, B, -1, copy(C)),
                         IB.gemmt!('U', 'N', tc, R(2), A, B, R(-1), copy(C)))
        U = A + n * I
        for f! in (IB.trsm!, IB.trmm!)
            @test bits_equal(f!('L', 'U', tc, 'N', 2, U, copy(B)),
                             f!('L', 'U', tc, 'N', R(2), U, copy(B)))
        end
        # A Float64 scalar is rounded to the compute type once.
        @test bits_equal(IB.gemm!('N', 'N', 0.1, A, B, 0.3, copy(C)),
                         IB.gemm!('N', 'N', R(0.1), A, B, R(0.3), copy(C)))
        # A complex scalar: converted for a complex type, rejected for a real
        # type unless its imaginary part is zero.
        if T <: Complex
            @test bits_equal(IB.gemm!('N', 'N', 1 + 2im, A, B, 0, copy(C)),
                             IB.gemm!('N', 'N', T(1, 2), A, B, R(0), copy(C)))
            @test_throws ArgumentError IB.herk!('U', 'N', 1 + 2im, A, 0, copy(C))
        else
            @test_throws ArgumentError IB.gemm!('N', 'N', 1 + 2im, A, B, 0, copy(C))
            @test bits_equal(IB.gemm!('N', 'N', 1 + 0im, A, B, 0, copy(C)),
                             IB.gemm!('N', 'N', R(1), A, B, R(0), copy(C)))
        end
    end
    # Mixed element types and types outside the BLAS keep their conversions.
    A, B, C = ones(Float32, 3, 3), ones(3, 3), ones(3, 3)
    @test IB.gemm!('N', 'N', 2, A, B, 1, copy(C)) == 2 * A * B + C
    Ab = ones(BigFloat, 3, 3)
    @test IB.gemm!('N', 'N', 2, Ab, Ab, 1, copy(Ab)) == 2 * Ab * Ab + Ab
    Ai = ones(Int, 3, 3)
    @test IB.gemm!('N', 'N', 2, Ai, Ai, 1, copy(Ai)) == 2 * Ai * Ai + Ai
    @test_throws InexactError IB.gemm!('N', 'N', 0.5, Ai, Ai, 1, copy(Ai))
end

@testitem "task workspace: structured products and factorization entry points" tags = [:structured] begin
    using LinearAlgebra: I
    const IB = InnerBLAS
    key = :InnerBLAS_task_workspace
    function check_call(f, dims, args...)
        # A fresh task catches an entry point that silently skips acquisition.
        fetch(Threads.@spawn begin
            bytes = IB.workspace_query(f)(Float64, dims..., IB.Fast())
            expected = f(deepcopy(args)..., zeros(UInt8, bytes), IB.Fast())
            @test !haskey(task_local_storage(), key)
            @test f(args...) == expected
            @test length(task_local_storage(key)) >= bytes
        end)
    end
    # The least square orders of each architecture's rule (`symm_task_shape`).
    squares = Sys.ARCH === :x86_64 ?
        ((Float32,'L',8), (Float32,'R',12), (Float64,'R',8), (ComplexF32,'R',8),
         (ComplexF64,'L',8)) :
        ((Float32,'L',16), (Float32,'R',24), (Float64,'R',16), (ComplexF32,'R',48),
         (ComplexF64,'L',16))
    for (T, side, least) in squares
        for n in (least - 1, least)
            M = zeros(T, n, n)
            @test IB.takes_task_workspace(IB.symm!, IB.Fast(), (side,n,n), M,M,M) == (n == least)
            @test !IB.takes_task_workspace(IB.hemm!, IB.Fast(), (side,n,n), view(M,:,:),M,M)
        end
    end
    # The other dimension of the product: the rows of a right product, the
    # columns of a left one. On x86-64 a product of half the order borrows
    # from order 12. These narrow cases stay below the other cutoffs.
    for (T, side) in ((Float64,'L'), (ComplexF32,'R')), (order, other) in ((12,6), (12,5), (11,10), (8,32), (16,15))
        m, n = side == 'L' ? (order, other) : (other, order)
        A = zeros(T, order, order); B = zeros(T, m, n)
        expected = Sys.ARCH === :x86_64 &&
                   (other >= order >= 8 || (order >= 12 && 2other >= order))
        @test IB.takes_task_workspace(IB.symm!, IB.Fast(), (side,m,n), A,B,copy(B)) == expected
    end
    if Sys.ARCH === :aarch64
        stepped(m,n) = view(zeros(2m,2n), 1:2:2m, 1:2:2n)
        for (k,w,step,borrow) in ((16,31,false,false), (16,32,false,true),
                                  (15,8,true,false), (16,7,true,false), (16,8,true,true))
            mat = step ? stepped : zeros
            A, B, C = mat(k,k), mat(k,w), mat(k,w)
            @test IB.takes_task_workspace(IB.symm!, IB.Fast(), ('L',k,w), A,B,C) == borrow
            @test IB.takes_task_workspace(IB.hemm!, IB.Fast(), ('R',w,k), A,mat(w,k),mat(w,k)) == borrow
        end
        for f in (IB.symm!, IB.hemm!)
            A = stepped(16,16)
            A .= Matrix{Float64}(I,16,16)
            B, C = stepped(8,16), stepped(8,16)
            fill!(B, 1)
            check_call(f, ('R',8,16), 'R','L',1,A,B,0,C)
        end
    end
    # A shape outside the rule borrows from the general work on.
    let A = zeros(128, 128)
        B = zeros(128, 15)
        @test !IB.takes_task_workspace(IB.symm!, IB.Fast(), ('L',128,15), A,B,copy(B))
        B = zeros(128, 16)
        @test IB.takes_task_workspace(IB.symm!, IB.Fast(), ('L',128,16), A,B,copy(B))
    end
    M = Matrix{Float64}(I, 16, 16)
    check_call(IB.symm!, ('R', 16, 16), 'R', 'U', 1, M, M, 0, copy(M))
    A = Matrix{Float64}(I, 64, 64)
    B = ones(64, 64)
    for f in (IB.symm!, IB.hemm!)
        check_call(f, ('L', 64, 64), 'L', 'U', 1, A, B, 0, copy(B))
    end
    # Triangle products cross the higher threshold at 64^2 * 512.
    X = ones(64, 512)
    for f in (IB.syrk!, IB.herk!)
        check_call(f, (64, 512), 'U', 'N', 1, X, 0, copy(B))
    end
    for f in (IB.syr2k!, IB.her2k!)
        check_call(f, (64, 512), 'U', 'N', 1, X, X, 0, copy(B))
    end
    check_call(IB.gemmt!, (64, 512), 'U', 'N', 'T', 1, X, X, 0, copy(B))
    for f in (IB.potrf!, IB.potri!)
        check_call(f, (64,), 'L', copy(A))
    end
    check_call(IB.trtri!, (64,), 'L', 'N', copy(A))
    check_call(IB.getrf!, (64, 64), copy(A), zeros(Int, 64))
    check_call(IB.potrs!, (64, 64), 'L', A, copy(B))
    check_call(IB.getrs!, (64, 64), 'N', A, collect(1:64), copy(B))
end
