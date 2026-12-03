@testitem "API contracts: API validation" tags = [:other] begin
    const IB = InnerBLAS
    for T in (Union{Float32,Float64}, Union{Float64,ComplexF64})
        x, y, A, B, C = T[1.0, 2.0], T[3.0, 4.0], T[1.0 0.0; 0.0 1.0], T[1.0 0.0; 0.0 1.0], T[1.0 0.0; 0.0 1.0]
        calls = (() -> IB.dot(x, y), () -> IB.nrm2(x), () -> IB.asum(x),
                 () -> IB.iamax(x), () -> IB.axpy!(1, x, y),
                 () -> IB.axpby!(1, x, 1, y), () -> IB.copy!(y, x),
                 () -> IB.swap!(x, y), () -> IB.fill!(y, 0), () -> IB.scal!(1, y),
                 () -> IB.rot!(x, y, 1, 0), () -> IB.gemv!('N', 1, A, x, 0, y),
                 () -> IB.ger!(1, x, y, A), () -> IB.gemm!(1, A, B, 0, C),
                 () -> IB.syrk!('L', 'N', 1, A, 0, C),
                 () -> IB.trsm!('L', 'L', 'N', 'N', 1, A, B),
                 () -> IB.trsv!('L', 'N', 'N', A, x))
        for call in calls
            @test_throws ArgumentError call()
        end
        @test y == T[3.0, 4.0] && C == T[1.0 0.0; 0.0 1.0]
    end
    @test_throws ArgumentError IB.dot(["a"], ["b"])
    @test_throws ArgumentError IB.nrm2(["a"])
    for T in (Float32, ComplexF64)
        x, A = zeros(T, 2), zeros(T, 2, 2)
        @test IB.default_algorithm(IB.ger!, x, x, A) ===
              IB.default_algorithm(IB.geru!, x, x, A) ===
              IB.default_algorithm(IB.gerc!, x, x, A)
    end
    @test_throws MethodError IB.default_algorithm(sin, 1.0)
    @test_throws MethodError IB.default_algorithm(IB.gemm!, zeros(2, 2), zeros(2, 2))
    @test_throws ArgumentError IB.underflow_weight(IB.herk!, IB.Reference(), ComplexF64,
                                                 1im, 3, 2)
    # The rank-k bounds report their own dimensions (n, k), not those of gemm!.
    for f in (IB.syrk!, IB.herk!)
        err = try
            IB.rounding_depth(f, IB.Reference(), Float64, -1, 3)
        catch e
            e
        end
        @test err isa ArgumentError && occursin("got (-1, 3)", err.msg)
    end
    @test IB.packs(IB.PackThreshold(1, 1, 1, typemax(Int)), typemax(Int),
                   typemax(Int), typemax(Int))
    for side in ('L', 'R')
        m, n = side == 'L' ? (300, 0) : (0, 300)
        A, B = zeros(300, 300), zeros(m, n)
        @test IB.trsm_workspace_size(Float64, side, m, n) == 0
        @test IB.trsm!(side, 'L', 'N', 'N', 1.0, A, B, UInt8[]) === B
    end
end

@testitem "API contracts: retryable profile setup and threshold family" tags = [:other] setup = [TestUtils] begin
    pin_tuned_profiles!()
    const IB = InnerBLAS
    slot = IB.ProfileSlot()
    calls = Ref(0)
    measure = () -> begin
        calls[] += 1
        calls[] == 1 && throw(InterruptException())
        IB.gemm_profile(Float64, :neon)
    end
    @test_throws InterruptException IB.cached_profile!(measure, slot)
    @test (@atomic slot.profile) === nothing
    profiles = fetch.([Threads.@spawn IB.cached_profile!(measure, slot) for _ in 1:4])
    @test calls[] == 2
    @test slot.bysize === profiles[1].bysize
    @test slot.trsm === profiles[1].trsm
    @test all(p -> all(name -> getfield(p, name) === getfield(profiles[1], name),
                          fieldnames(typeof(p))), profiles)
    @test IB.measured_threshold_file(nothing, :avx2; arch=:aarch64) === :neon
    @test IB.measured_threshold_file(:avx512, :avx2; arch=:aarch64) === :avx512
    for files in ((), (:missing,), (123,))
        @test_throws ArgumentError IB.measure_gemm_profile(Float64; register_files=files)
    end
    @test_throws DimensionMismatch IB.gemm!(1.0, zeros(2, 3), zeros(2, 2), 0.0,
                                            zeros(2, 2), IB.Tuned())
    @test_throws ArgumentError IB.herk!('L', 'N', 1im, zeros(ComplexF64, 2, 2), 0,
                                       zeros(ComplexF64, 2, 2), IB.Tuned())
    # The compute type alone does not reveal mixed input types, which use Reference.
    for (f, dims) in ((IB.gemm!, (2, 3, 600)), (IB.syrk!, (3, 600)),
                     (IB.herk!, (3, 600)), (IB.trmm!, (600,)))
        @test IB.rounding_depth(f, IB.Tuned(), Float64, dims...) >=
              IB.rounding_depth(f, IB.Reference(), Float64, dims...)
        @test IB.underflow_weight(f, IB.Tuned(), Float64, 0.5, dims...) >=
              IB.underflow_weight(f, IB.Reference(), Float64, 0.5, dims...)
    end
    # trmm! stands for the default lanes of trmv!.
    v = IB.default_triangular(Float64)
    @test IB.rounding_depth(IB.trmm!, IB.Tuned(), Float64, 600) >=
          IB.rounding_depth(IB.trmm!, v, Float64, 600)
    @test IB.underflow_weight(IB.trmm!, IB.Tuned(), Float64, 0.5, 600) >=
          IB.underflow_weight(IB.trmm!, v, Float64, 0.5, 600)
    @test_throws DimensionMismatch IB.trmm!('L', 'U', 'N', 'N', 1.0, zeros(3, 3), zeros(2, 2),
                                            IB.Tuned())
    for (f, dims) in ((IB.gemm!, (2, 3, 4)), (IB.syrk!, (3, 4)),
                       (IB.herk!, (3, 4)), (IB.trsm!, (4,)))
        alg = f === IB.trsm! ? IB.default_trsm(Float64) : IB.default_gemm(Float64)
        @test IB.rounding_depth(f, IB.Tuned(), Float64, dims...) ==
              IB.rounding_depth(f, alg, Float64, dims...)
        @test IB.underflow_weight(f, IB.Tuned(), Float64, 0.5, dims...) ==
              IB.underflow_weight(f, alg, Float64, 0.5, dims...)
    end
end

@testitem "API contracts: long register tuples and indexed slices" tags = [:other, :allocation] setup = [TestUtils] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(909)
    function check_tile(rng, ::Type{T}, alg::Alg, m, n) where {T,Alg}
        A, B, C = test_randn(rng, T, m, 3), test_randn(rng, T, 3, n), zeros(T, m, n)
        expected = IB.gemm!(1.0, A, B, 0.0, similar(C), IB.Reference())
        run = () -> IB.gemm!(1.0, A, B, 0.0, C, alg)
        run()
        @test bits_equal(C, expected)
        @test (@allocated run()) == 0
    end
    for (T, alg, m, n) in ((Float64, IB.Unpacked{1,32,1,1}(), 32, 2),
                            (ComplexF64, IB.Unpacked{2,1,32,1}(), 4, 32))
        Base.invokelatest(check_tile, rng, T, alg, m, n)
    end
    parent = test_randn(rng, Float64, 12, 12)
    A = view(parent, [2, 4, 6, 8], [1, 3, 5, 7])
    x, y = test_randn(rng, Float64, 4), test_randn(rng, Float64, 4)
    B = test_randn(rng, Float64, 4, 4)
    function indexed_allocations(A, x, y, B)
        IB.ger!(0.5, x, y, A)
        IB.gemm!(0.0, B, B, 0.5, A)
        IB.syrk!('L', 'N', 0.0, B, 0.5, A)
        return ((@allocated IB.ger!(0.5, x, y, A)),
                (@allocated IB.gemm!(0.0, B, B, 0.5, A)),
                (@allocated IB.syrk!('L', 'N', 0.0, B, 0.5, A)))
    end
    @test indexed_allocations(A, x, y, B) == (0, 0, 0)
    # Slices preserve the indexing of a vector-indexed parent without copies.
    S = IB.kernel_view(A, 2:4, 1:3)
    @test Matrix(S) == Matrix(A)[2:4, 1:3]
    S[1, 1] = 7
    @test A[2, 1] == 7
end

@testitem "API contracts: explicit errors and public parameters" tags = [:other] begin
    const IB = InnerBLAS
    struct NonFloatingReal <: Real
        value::Float64
    end
    Base.zero(::Type{NonFloatingReal}) = NonFloatingReal(0.0)
    Base.abs2(x::NonFloatingReal) = NonFloatingReal(abs2(x.value))
    Base.sqrt(x::NonFloatingReal) = NonFloatingReal(sqrt(x.value))
    Base.float(x::NonFloatingReal) = x
    @test_throws ArgumentError IB.nrm2(NonFloatingReal[NonFloatingReal(1)])
    @test_throws ArgumentError IB.rotg(NonFloatingReal(1), NonFloatingReal(2))
    for alg in (IB.Vectorized{8,2}(), IB.Nrm2Sequential{8,2}()), T in (Float16, BigFloat, Int)
        @test_throws ArgumentError IB.rounding_depth(IB.nrm2, alg, T, 10)
        @test_throws ArgumentError IB.underflow_weight(IB.nrm2, alg, T, 10)
    end
    for (name, call) in (("dot:", () -> IB.dot(zeros(1), zeros(2))),
                         ("geru!:", () -> IB.geru!(1, zeros(1), zeros(2), zeros(1, 1))),
                         ("gerc!:", () -> IB.gerc!(1, zeros(1), zeros(2), zeros(1, 1))),
                         ("syrk_workspace_size:", () -> IB.syrk_workspace_size(Float64, -1, 2)),
                         ("trsm_workspace_size:", () -> IB.trsm_workspace_size(Float64, 'R', 2, -1)))
        err = try call(); nothing catch ex; ex end
        @test err isa Exception
        @test startswith(sprint(showerror, err), err isa DimensionMismatch ? "DimensionMismatch: $name" : "ArgumentError: $name")
    end
    # The queries of the compositions name themselves and all their
    # dimensions.
    W = IB.Widened{Float64}(IB.default_gemm(Float64))
    cases = (("symm_workspace_size: ", "got m = -1, n = 3",
              () -> IB.symm_workspace_size(Float64, 'L', -1, 3)),
             ("symm_workspace_size: ", "got m = 3, n = -2",
              () -> IB.symm_workspace_size(Float16, 'R', 3, -2, W)),
             ("gemmw_workspace_size: ", "got m = 2, n = 2, k = -3",
              () -> IB.gemmw_workspace_size(Float64, 2, 2, -3)),
             ("syrkw_workspace_size: ", "got n = 2, k = -3",
              () -> IB.syrkw_workspace_size(Float64, 2, -3)),
             ("gemm3_workspace_size: ", "got m = 2, p = -3, q = 2, n = 2",
              () -> IB.gemm3_workspace_size(Float64, 'L', 2, -3, 2, 2)),
             ("gemm3_order: ", "got m = 2, p = 1, q = -1, n = 2",
              () -> IB.gemm3_order(2, 1, -1, 2)),
             ("getrs_workspace_size: ", "got n = -1, m = 2",
              () -> IB.getrs_workspace_size(Float64, -1, 2)),
             ("potrs_workspace_size: ", "got n = 2, m = -1",
              () -> IB.potrs_workspace_size(Float64, 2, -1)),
             ("syrk_pullback_workspace_size: ", "got n = 2, k = -3",
              () -> IB.syrk_pullback_workspace_size(Float64, 2, -3)),
             ("potrs_pullback_workspace_size: ", "got n = 3, r = -1",
              () -> IB.potrs_pullback_workspace_size(Float64, 3, -1)),
             ("getrs_pullback_workspace_size: ", "got n = -2, r = 3",
              () -> IB.getrs_pullback_workspace_size(Float64, -2, 3)),
             ("potrf_pullback_workspace_size: ", "got n = -1",
              () -> IB.potrf_pullback_workspace_size(Float64, -1)),
             ("trtri_pullback_workspace_size: ", "got n = -1",
              () -> IB.trtri_pullback_workspace_size(Float64, -1)),
             ("potri_pullback_workspace_size: ", "got n = -1",
              () -> IB.potri_pullback_workspace_size(Float64, -1)),
             ("trtri_workspace_size: ", "got n = -1",
              () -> IB.trtri_workspace_size(Float64, -1)),
             ("potrf_workspace_size: ", "got n = -1",
              () -> IB.potrf_workspace_size(Float64, -1)),
             ("potri_workspace_size: ", "got n = -1",
              () -> IB.potri_workspace_size(Float64, -1)),
             ("hegst_workspace_size: ", "got n = -1",
              () -> IB.hegst_workspace_size(Float64, 1, -1)))
    for (name, dims, call) in cases
        err = try call(); nothing catch ex; ex end
        @test err isa ArgumentError
        text = sprint(showerror, err)
        @test startswith(text, "ArgumentError: " * name) && endswith(text, dims)
    end
    # A byte count of the packed blocks that does not fit Int raises the error
    # of the query of symm!, plain or widened.
    huge = IB.Packed{1,1,1,1}(typemax(Int), typemax(Int), typemax(Int))
    for (T, alg) in ((Float64, huge), (Float16, IB.Widened{Float64}(huge)))
        err = try
            IB.symm_workspace_size(T, 'L', typemax(Int), typemax(Int), alg); nothing
        catch ex
            ex
        end
        @test err isa ArgumentError
        @test startswith(sprint(showerror, err), "ArgumentError: symm_workspace_size: ")
    end
    for T in (Float32, Float64, ComplexF32, ComplexF64, BigFloat)
        alg = IB.default_algorithm(IB.gemv!, zeros(T, 0, 0), T[], T[])
        @test IB.gemv_workspace_size(T, 3, 4) == IB.gemv_workspace_size(T, 3, 4, alg)
    end
    for name in (:GEMM_ROW_BLOCK_BYTES, :DEFAULT_VECTOR_BYTES, :default_width, :narrow_width,
                 :Widened)
        @test Base.ispublic(IB, name)
    end
    alg = IB.default_gemm(Float64)
    @test occursin("unpacked =", repr(MIME"text/plain"(), alg))
    err = try IB.dot(zeros(1), zeros(1), alg); nothing catch ex; ex end
    @test err isa ArgumentError
    @test occursin("BySize", sprint(showerror, err))
    @test length(sprint(showerror, err)) < 100
end

@testitem "API contracts: wide TRSM tiles use bounded solve code" tags = [:sweep, :other, :allocation] setup = [
    TestUtils,
] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(940)
    allocation_count(A, B, alpha, alg) =
        @allocated IB.trsm!('L', 'L', 'N', 'N', alpha, A, B, alg)
    assert_fp_environment()
    for (T, W, R) in ((Float32, 64, 1), (Float64, 32, 2),
                       (ComplexF32, 32, 2), (ComplexF64, 16, 4))
        alg = IB.Unpacked{W,R,3,1}()
        alpha = T <: Real ? T(0.75) : T(0.75, 0.125)
        for n in (1, W - 1, W, W + 1, R * W, R * W + 1),
            uplo in ('L', 'U'), trans in ('N', 'T', 'C'), diag in ('N', 'U')
            A = test_randn(rng, T, n, n) ./ T(4n)
            for i in 1:n
                A[i, i] = diag == 'U' ? nan_value(T) : T(2)
            end
            B = test_randn(rng, T, n, 4)
            expected = IB.trsm!('L', uplo, trans, diag, alpha, A, copy(B), IB.Reference())
            actual = IB.trsm!('L', uplo, trans, diag, alpha, A, copy(B), alg)
            @test bits_equal(actual, expected; nan_bits=false)
        end
        n = R * W + 1
        A, B = zeros(T, n, n), zeros(T, n, 4)
        for i in 1:n
            A[i, i] = T(2)
        end
        allocation_count(A, B, alpha, alg)
        @test allocation_count(A, B, alpha, alg) == 0
    end
end

@testitem "API contracts: storage roundings of widening algorithms" tags = [:other] begin
    const IB = InnerBLAS
    W = IB.Widened{Float64}(IB.Reference())
    # A reduction returns the compute type; an update stores once.
    @test IB.storage_roundings(IB.dot, W, 5) == 0
    @test IB.storage_roundings(IB.sumsq, W, 5) == 0
    @test IB.storage_roundings(IB.axpy_dot!, W, 5) == 1
    @test IB.storage_roundings(IB.gemv!, W, 3, 4) == 1
    @test IB.storage_roundings(IB.gemm!, IB.Reference(), 3, 4, 5) == 0
    # copy!, swap! and fill! convert directly to the output type with every
    # algorithm, as without widening.
    for f in (IB.copy!, IB.swap!, IB.fill!)
        @test IB.storage_roundings(f, W, 3) == 0
        @test IB.storage_roundings(f, IB.Widened{Float64}(IB.Fast()), 3) == 0
    end
    @test IB.copy!(zeros(Float16, 3), Float32[1, 2, 3], W) == Float16[1, 2, 3]
    # Kernels without a count raise rather than return 0.
    @test_throws ArgumentError IB.storage_roundings(IB.gemv_batch!, W, 3, 4)
    @test_throws ArgumentError IB.storage_roundings(IB.sycong!, W, 3, 4)
end

@testitem "API contracts: sided solve precision, queries and allocation" tags = [:other, :allocation] setup = [TestUtils] begin
    pin_tuned_profiles!()
    const IB = InnerBLAS
    R = IB.Reference()
    W = IB.Widened{Float64}(R)
    # The unused side must not affect precision or query results.
    pairs = ((IB.Sided(W, R), W, R),
             (IB.Sided(R, W), R, W),
             (IB.Sided(IB.Sided(W, R), IB.Sided(R, W)), W, W),
             (IB.Widened{Float64}(IB.Sided(R, IB.Sided(R, R))), W, W))
    A = Float32[3 0 0; 1 7 0; 2 1 11]
    B = reshape(Float32.(1:9), 3, 3)
    for (alg, left, right) in pairs, side in ('L', 'R')
        selected = side == 'L' ? left : right
        @test IB.storage_roundings(IB.trsm!, alg, side, 3, 3) ==
              (selected isa IB.Widened ? 1 : 0)
        @test IB.trsm_workspace_size(Float32, side, 3, 3, alg) ==
              IB.trsm_workspace_size(Float32, side, 3, 3, selected)
        @test IB.trsm_workspace_size(Float32, alg) == 0
        @test bits_equal(IB.trsm!(side, 'L', 'N', 'N', 0.7f0, A, copy(B), alg),
                         IB.trsm!(side, 'L', 'N', 'N', 0.7f0, A, copy(B), selected))
        @test isempty(allocations(IB.trsm!, Char, Char, Char, Char, Float32,
                                 Matrix{Float32}, Matrix{Float32}, typeof(alg)))
    end
    @test_throws ArgumentError IB.storage_roundings(IB.trsm!, IB.Sided(W, R), 'X', 3, 3)
    # A widened Sided widens the algorithm of each side: a side that trsm!
    # rejects when widened makes an enclosing Sided and the count of that
    # side raise.
    for bad in (IB.Tuned(), W, IB.Widened{Float32}(IB.Fast()))
        WS = IB.Widened{Float64}(IB.Sided(bad, R))
        @test_throws ArgumentError IB.Sided(WS, R)
        @test_throws ArgumentError IB.storage_roundings(IB.trsm!, WS, 'L', 3, 3)
        @test IB.storage_roundings(IB.trsm!, WS, 'R', 3, 3) == 1
    end
    @test IB.Sided(IB.Widened{Float64}(IB.Sided(R, IB.Fast())), R) isa IB.Sided
    @test_throws ArgumentError IB.storage_roundings(IB.trsm!, IB.Widened{Float64}(IB.Tuned()),
                                                    'L', 3, 3)
    # A packed side's workspace includes the compute-type copies.
    P = IB.Widened{Float64}(IB.Packed{2,1,2,1}(4, 4, 4))
    alg = IB.Sided(IB.Sided(P, R), R)
    @test IB.trsm_workspace_size(Float32, 'L', 3, 3, alg) ==
          IB.trsm_workspace_size(Float32, 'L', 3, 3, P)
    @test IB.trsm_workspace_size(Float32, 'R', 3, 3, alg) == 0
    @test_throws ArgumentError IB.trsm_workspace_size(Float32, alg)
end

@testitem "API contracts: factorizations without a workspace check only the solve side they use" tags = [:other] setup = [
    TestUtils,
] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(5170)
    T, n = Float64, 100
    R = IB.Reference()
    P = IB.default_trsm(T).right.packed
    @test IB.needs_workspace(P)
    # Sided(left, right); the first runs, the second needs a workspace on
    # the side the kernel uses.
    left_free = (IB.Sided(R, P), IB.Sided(IB.Sided(R, P), P))
    left_packed = IB.Sided(P, R)
    right_free = (IB.Sided(P, R), IB.Sided(P, IB.Sided(P, R)))
    right_packed = IB.Sided(R, P)
    G = test_randn(rng, T, n, n)
    S = G * G' + n * I
    U = Matrix(UpperTriangular(test_randn(rng, T, n, n) + 10I))
    X = test_randn(rng, T, n, 3)
    # Without a workspace and with the queried one: the same bits.
    function same(call, query)
        @test bits_equal(call(nothing), call(zeros(UInt8, query)))
    end
    with(f, ws, args...) = ws === nothing ? f(args...) : f(args[1:(end - 1)]..., ws, args[end])
    for solve in left_free
        alg = IB.Blocked(32, R, solve)
        same(ws -> first(with(IB.getrf!, ws, copy(G), zeros(Int, n), alg)),
             IB.getrf_workspace_size(T, n, n, alg))
        same(ws -> first(with(IB.potrf!, ws, 'U', copy(S), alg)),
             IB.potrf_workspace_size(T, n, alg))
        F, ipiv, _ = IB.getrf!(copy(G), zeros(Int, n), R)
        same(ws -> with(IB.getrs!, ws, 'N', F, ipiv, copy(X), solve),
             IB.getrs_workspace_size(T, n, 3, solve))
        same(ws -> with(IB.potrs!, ws, 'U', U, copy(X), solve),
             IB.potrs_workspace_size(T, n, 3, solve))
    end
    for solve in right_free
        alg = IB.Blocked(32, R, solve, R)
        @test IB.trtri_workspace_size(T, n, alg) == 0
        same(ws -> first(with(IB.trtri!, ws, 'U', 'N', copy(U), alg)),
             IB.trtri_workspace_size(T, n, alg))
        same(ws -> first(with(IB.potri!, ws, 'U', copy(U), alg)),
             IB.potri_workspace_size(T, n, alg))
        same(ws -> first(with(IB.potrf!, ws, 'L', copy(S), IB.Blocked(32, R, solve))),
             IB.potrf_workspace_size(T, n, IB.Blocked(32, R, solve)))
    end
    # The side the kernel uses needs a workspace.
    @test_throws ArgumentError IB.getrf!(copy(G), zeros(Int, n), IB.Blocked(32, R, left_packed))
    @test_throws ArgumentError IB.potrf!('U', copy(S), IB.Blocked(32, R, left_packed))
    @test_throws ArgumentError IB.potrs!('U', U, copy(X), left_packed)
    @test_throws ArgumentError IB.potrf!('L', copy(S), IB.Blocked(32, R, right_packed))
    @test_throws ArgumentError IB.trtri!('U', 'N', copy(U), IB.Blocked(32, R, right_packed, R))
    @test_throws ArgumentError IB.potri!('U', copy(U), IB.Blocked(32, R, right_packed, R))
end

@testitem "API contracts: algorithms print as calls of their constructors" tags = [:other] begin
    const IB = InnerBLAS
    algorithms = Any[IB.Reference(), IB.Fast(), IB.Fast(qr_crossover=3, gemm_dots_max=0),
                     IB.Fast(IB.Tuned()), IB.Tuned(), IB.Checked(), IB.Saturating(),
                     IB.Vectorized{8,2}(), IB.Streaming{8,2}(4096), IB.Nrm2Sequential{4,2}(),
                     IB.Widened{Float64}(IB.Fast()), IB.Widened{Float32}(IB.Vectorized{8,2}()),
                     IB.Split(IB.Widened{Float64}(IB.Reference())),
                     IB.Blocked(8, IB.Reference(), IB.Reference(); crossover=3),
                     IB.Unblocked(IB.Reference(), IB.Reference(), IB.Reference())]
    scalar_kernels = (:dot, :dotu, :dotc, :asum, :nrm2, :iamax, :sumsq)
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        for file in (:avx2, :avx512, :neon)
            p = IB.gemm_profile(T, file)
            push!(algorithms, p.unpacked, p.packed, p.bysize, p.trsm, IB.Fast(p))
        end
        # Every default that the element type alone determines.
        for name in names(IB)
            f = getfield(IB, name)
            f isa Function && (endswith(string(name), "!") || name in scalar_kernels) || continue
            alg = try
                IB.default_algorithm(f, T)
            catch err
                # A public function without a default algorithm.
                err isa ArgumentError || rethrow()
                continue
            end
            push!(algorithms, alg)
        end
    end
    unique!(algorithms)
    @test length(algorithms) > 60
    for alg in algorithms
        text = repr(alg)
        @test Core.eval(@__MODULE__, Meta.parse(text)) === alg
        # The interactive display of composite parameters names their fields.
        @test !isempty(sprint(show, MIME"text/plain"(), alg))
    end
    @test repr(IB.Fast()) == "InnerBLAS.Fast(; qr_crossover=64, trmm_pack_order=4, " *
                             "trmm_pack_columns=128, gemv_batch_rows=0, gemm_dots_max=32)"
end
