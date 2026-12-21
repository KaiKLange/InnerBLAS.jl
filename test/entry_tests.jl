# Argument checks and quick paths of the entry points. These run before any
# kernel, so they are tested independently of the kernels; NaN-filled operands
# show that a quick path reads nothing it must not read.

@testitem "argument checks" tags = [:other] begin
    using LinearAlgebra
    const IB = InnerBLAS
    x = ones(3)
    @test_throws DimensionMismatch IB.dotc(x, ones(4))
    @test_throws DimensionMismatch IB.dotu(x, ones(4))
    @test_throws DimensionMismatch IB.dot(x, ones(4))
    @test_throws DimensionMismatch IB.axpy!(1.0, x, ones(4))
    A = ones(3, 2)
    @test_throws DimensionMismatch IB.gemv!('N', 1.0, A, ones(3), 0.0, ones(3))
    @test_throws DimensionMismatch IB.gemv!('T', 1.0, A, ones(2), 0.0, ones(2))
    @test_throws DimensionMismatch IB.gemv!(1.0, transpose(A), ones(2), 0.0, ones(2))
    @test_throws ArgumentError IB.gemv!('X', 1.0, A, ones(2), 0.0, ones(3))
    Z = ones(ComplexF64, 3, 3)
    @test_throws ArgumentError IB.gemv!(1.0, transpose(Z'), ones(ComplexF64, 3), 0.0,
                                        ones(ComplexF64, 3))
    # Offset axes: a view indexed by an IdentityUnitRange keeps the axes 2:3.
    v = view(ones(4), Base.IdentityUnitRange(2:3))
    @test Base.has_offset_axes(v)
    @test_throws ArgumentError IB.dotc(v, v)
    @test_throws ArgumentError IB.nrm2(v)
    @test_throws ArgumentError IB.axpy!(1.0, v, v)
    @test_throws ArgumentError IB.Streaming{8,2}(-1)
    @test_throws ArgumentError IB.Streaming{8,2}(big(typemax(Int)) + 1)
end

@testitem "gemv! rejects unsupported algorithms before quick paths" tags = [:other] begin
    using LinearAlgebra
    const IB = InnerBLAS
    struct OtherAlgorithm <: IB.Algorithm end
    for (m, n, α) in ((0, 2, 1.0), (2, 0, 1.0), (2, 2, 0.0), (2, 2, 1.0))
        A, x, y = ones(m, n), ones(n), ones(m)
        # An unknown algorithm; Vectorized and Streaming need one BLAS type.
        for (alg, B) in ((OtherAlgorithm(), A), (IB.Vectorized{8,4}(), Float32.(A)),
                         (IB.Streaming{8,4}(0), Float32.(A)))
            @test_throws ArgumentError IB.gemv!('N', α, B, x, 1.0, y, alg)
            @test_throws ArgumentError IB.gemv!(α, transpose(B), y, 1.0, x, alg)
            @test y == ones(m)
            @test x == ones(n)
        end
    end
end

@testitem "gemv! quick paths" tags = [:other] setup = [TestUtils] begin
    using LinearAlgebra
    const IB = InnerBLAS
    for T in (Float64, ComplexF32)
        # op(A) has no columns: y = β*y without reading A or x, also for trans = 'T'.
        y = nan_filled(T, 3)
        @test IB.gemv!('N', one(T), nan_filled(T, 3, 0), T[], zero(T), y) === y
        @test all(iszero, y)
        y = nan_filled(T, 3)
        IB.gemv!('T', one(T), nan_filled(T, 0, 3), T[], zero(T), y)
        @test all(iszero, y)
        y0 = T[1, 2, 3]
        y = copy(y0)
        IB.gemv!('C', one(T), nan_filled(T, 0, 3), T[], T(2), y)
        @test y == 2 .* y0
        # α == 0: A and x are not read. The wrapper form gets a wrapper whose
        # parent is NaN-filled; `transpose(transpose(A))` would be `A` itself.
        for (form, β) in ((:char, zero(T)), (:wrapper, one(T)), (:char, T(3)))
            y = copy(y0)
            x = nan_filled(T, 4)
            if form === :char
                IB.gemv!('N', zero(T), nan_filled(T, 3, 4), x, β, y)
            else
                IB.gemv!(zero(T), transpose(nan_filled(T, 4, 3)), x, β, y)
            end
            @test y == β .* y0
        end
        # β == 1 leaves y unwritten, bit for bit.
        y = T[-0.0, 1, NaN]
        IB.gemv!('T', zero(T), nan_filled(T, 2, 3), nan_filled(T, 2), one(T), y)
        @test bits_equal(y, T[-0.0, 1, NaN])
        # β == 0 overwrites NaN without reading it.
        y = nan_filled(T, 2)
        IB.gemv!('N', zero(T), nan_filled(T, 2, 5), nan_filled(T, 5), zero(T), y)
        @test all(iszero, y)
        y = nan_filled(T, 5)
        IB.gemv!(zero(T), nan_filled(T, 2, 5)', nan_filled(T, 2), zero(T), y)
        @test all(iszero, y)
        # Empty y: nothing is read or written.
        y = T[]
        @test IB.gemv!('N', one(T), nan_filled(T, 0, 3), nan_filled(T, 3), T(NaN), y) === y
    end
end

@testitem "level 1 quick paths" tags = [:other] setup = [TestUtils] begin
    const IB = InnerBLAS
    for T in (Float32, ComplexF64)
        @test IB.dotc(T[], T[]) === zero(T)
        @test IB.dotu(T[], T[]) === zero(T)
        @test IB.dot(T[], T[]) === zero(T)
        @test IB.nrm2(T[]) === zero(real(T))
        y = T[1, 2]
        @test IB.axpy!(zero(T), nan_filled(T, 2), y) === y
        @test y == T[1, 2]
        @test IB.axpy!(one(T), T[], T[]) == T[]
    end
end

@testitem "scale_output!: zero, scaling, one and allocation" tags = [:other, :allocation] setup = [TestUtils] begin
    const IB = InnerBLAS
    for alg in (IB.Reference(), IB.Vectorized{8,2}())
        y = nan_filled(Float64, 4)
        IB.scale_output!(alg, y, 0.0, 4)
        @test all(iszero, y)
        y = [1.0, -2.0]
        IB.scale_output!(alg, y, 3.0, 2)
        @test y == [3.0, -6.0]
        y = [NaN, -0.0]
        IB.scale_output!(alg, y, 1.0, 2)
        @test bits_equal(y, [NaN, -0.0])
        @test isempty(allocations(IB.scale_output!, typeof(alg), Vector{Float64}, Float64,
                                  Int))
        @test isempty(allocations(IB.scale_output!, typeof(alg),
                                  typeof(view(zeros(4), 1:2:3)), Float64, Int))
    end
end

@testitem "kernels accept vectors whose length is not an Int" tags = [:other] begin
    # A range of Int128 or UInt64 values reports its length in its own type;
    # the entry points count in Int.
    const IB = InnerBLAS
    r = Int128(1):Int128(3)
    u = UInt64(1):UInt64(3)
    @test IB.asum(r) === Int128(6) && IB.asum(u) === UInt64(6)
    @test IB.iamax(r) == 3 && IB.iamax(u) == 3
    @test IB.nrm2(r) ≈ sqrt(14) && IB.nrm2(u) ≈ sqrt(14)
    @test IB.dot(r, r) === Int128(14)
    @test IB.copy!(zeros(3), r) == [1, 2, 3]
    @test IB.axpy!(2, r, zeros(3)) == [2, 4, 6]
    @test IB.axpby!(2, r, 1, ones(3)) == [3, 5, 7]
    @test IB.gemv!('N', 1.0, ones(2, 3), r, 0.0, zeros(2)) == [6, 6]
    @test IB.gemv!('T', 1.0, ones(3, 2), r, 0.0, zeros(2)) == [6, 6]
end

# Coverage counters change inlining and can introduce GC frames, so the
# items that only inspect LLVM are skipped under coverage.
@testitem "entry points set up no GC frame" skip=(Base.JLOptions().code_coverage != 0) tags = [:other] begin
    # Keep allocating error construction outside the successful call path.
    # Check both the public default call and its explicit-algorithm entry.
    # Dense arrays isolate entry validation from compiler frames associated
    # with view arguments; this is a code-generation check, not an allocation
    # guarantee for every layout.
    using InteractiveUtils
    const IB = InnerBLAS
    function sets_up_gc_frame(f, args...)
        alg = IB.default_algorithm(f, filter(a -> a isa AbstractArray, collect(args))...)
        frame(types) = occursin("gcframe", sprint(io -> code_llvm(io, f, types;
                                                                debuginfo=:none)))
        return frame(map(typeof, args)) || frame((map(typeof, args)..., typeof(alg)))
    end
    for T in (Float64, ComplexF32)
        R = real(T)
        x, y, A = zeros(T, 2), zeros(T, 2), zeros(T, 2, 2)
        # A complex scalar for real data is checked at run time.
        C = complex(R)
        for (f, args) in ((IB.copy!, (y, x)), (IB.swap!, (x, y)), (IB.fill!, (x, R(1))),
                          (IB.scal!, (R(1), x)), (IB.scal!, (C(1), x)),
                          (IB.axpy!, (R(1), x, y)), (IB.axpy!, (C(1), x, y)),
                          (IB.axpby!, (R(1), x, R(1), y)), (IB.dot, (x, y)),
                          (IB.dotc, (x, y)), (IB.dotu, (x, y)), (IB.asum, (x,)),
                          (IB.nrm2, (x,)), (IB.iamax, (x,)),
                          (IB.rot!, (x, y, R(1), R(0))), (IB.rot!, (x, y, C(1), C(0))),
                          (IB.gemv!, ('N', R(1), A, x, R(0), y)),
                          (IB.gemv!, (C(1), transpose(A), x, C(0), y)),
                          (IB.ger!, (R(1), x, y, A)), (IB.geru!, (R(1), x, y, A)),
                          (IB.gerc!, (C(1), x, y, A)),
                          (IB.syrk!, ('U', 'N', R(1), A, R(0), zeros(T, 2, 2))),
                          (IB.herk!, ('U', 'N', R(1), A, R(0), zeros(T, 2, 2))),
                          (IB.gemm!, ('N', 'T', R(1), A, A, R(0), zeros(T, 2, 2))),
                          (IB.gemm!, (C(1), transpose(A), A, C(0), zeros(T, 2, 2))),
                          (IB.trsm!, ('L', 'U', 'N', 'N', R(1), A, zeros(T, 2, 2))),
                          (IB.trsv!, ('L', 'T', 'N', A, x)), (IB.trmv!, ('U', 'N', 'U', A, x)))
            @test !sets_up_gc_frame(f, args...)
        end
    end
end

# Under coverage this item inspects no LLVM and keeps its allocation checks.
@testitem "view entries of level 1 set up no GC frame" tags = [:other, :allocation] setup = [TestUtils] begin
    # Julia 1.13.0 roots the parent of a view in each of the two calls
    # from a Fast norm (peeled and ordinary). Allow just those two slots
    # plus the frame header. Dense vectors need no frame.
    using InteractiveUtils
    const IB = InnerBLAS
    instrumented = Base.JLOptions().code_coverage != 0
    llvm(f, args...) = sprint(io -> code_llvm(io, f, map(typeof, args); debuginfo=:none))
    frame(f, args...) = occursin("gcframe", llvm(f, args...))
    function norm_frame_ok(f, x)
        ir = llvm(f, x, IB.Fast())
        !occursin("gcframe", ir) && return true
        return VERSION == v"1.13.0" && occursin(".roots.x", ir) &&
               occursin(r"gcframe\d* = alloca \[[34] x ptr\]", ir)
    end
    for T in (Float64, ComplexF32)
        R = real(T)
        A, v = zeros(T, 4, 2), zeros(T, 8)
        col, unit, step, step2 = view(A, :, 1), view(v, 1:4), view(v, 1:2:8), view(zeros(T, 8), 1:2:8)
        for f in (IB.nrm2, IB.sumsq)
            @test !frame(f, v, IB.Fast()) skip=instrumented
            @test norm_frame_ok(f, col) skip=instrumented
            @test norm_frame_ok(f, unit) skip=instrumented
        end
        for X in (Vector{T}, typeof(col), typeof(unit))
            @test isempty(allocations(IB.nrm2, X, typeof(IB.Fast())))
            @test isempty(allocations(IB.sumsq, X, typeof(IB.Fast())))
        end
        @test !frame(IB.scal!, R(2), step) skip=instrumented
        @test !frame(IB.scal!, complex(R(2)), step) skip=instrumented
        @test !frame(IB.fill!, step, R(1)) skip=instrumented
        @test !frame(IB.axpby!, R(1), step, R(2), step2) skip=instrumented
    end
end

@testitem "checked matrix entries set up no GC frame" skip=(Base.JLOptions().code_coverage != 0) tags = [:other] begin
    using InteractiveUtils
    const IB = InnerBLAS
    function has_frame(f, args)
        return occursin("gcframe", sprint(io -> code_llvm(io, f, map(typeof, args);
                                                          debuginfo=:none)))
    end
    for T in (Float64, ComplexF32)
        A, B, C = zeros(T, 2, 2), zeros(T, 2, 2), zeros(T, 2, 2)
        a, b = one(real(T)), zero(real(T))
        alg = IB.default_algorithm(IB.gemm!, A, B, C)
        for ws in (nothing, zeros(UInt8, 4096))
            @test !has_frame(IB.gemm_checked!,
                             (IB.NoTrans(), IB.NoTrans(), a, A, B, b, C, ws, alg))
            for (name, herm) in ((:syrk!, false), (:herk!, true))
                @test !has_frame(IB.rank_k!,
                                 (name, Val(herm), IB.Upper(), IB.NoTrans(), a, A, b, C, ws, alg))
            end
            trsm = IB.default_algorithm(IB.trsm!, A, B)
            for (side, side_alg) in ((Val(true), trsm.left), (Val(false), trsm.right))
                @test !has_frame(IB.trsm_checked!,
                                 (side, false, IB.NoTrans(), false, a, A, B, ws, side_alg))
            end
        end
    end
end

@testitem "factorization entries set up no GC frame and copy no default" skip=(Base.JLOptions().code_coverage != 0) tags = [:other] begin
    # The message of a dimension error is built out of line, and a default
    # algorithm without Tuned or Fast roles reaches the driver uncopied.
    using InteractiveUtils
    const IB = InnerBLAS
    function frame_and_copies(f, args)
        s = sprint(io -> code_llvm(io, f, map(typeof, args); debuginfo=:none))
        # With bounds checks, LLVM can copy the two matrix dimensions
        # on the error path of a solve. Reject all other copies.
        copies = filter(line -> occursin("llvm.memcpy", line), split(s, '\n'))
        shape_copy(line) = (f === IB.potrs_checked! || f === IB.getrs_checked!) &&
                           occursin("Array.size_ptr", line) &&
                           occursin(", i64 $(2 * sizeof(Int)), i1 false)", line)
        return occursin("gcframe", s), any(!shape_copy, copies)
    end
    for T in (Float64, ComplexF32)
        A, B, ip = zeros(T, 2, 2), zeros(T, 2, 2), [1, 2]
        trsm = IB.default_trsm(T)
        for ws in (nothing, zeros(UInt8, 4096))
            for (f, args) in ((IB.potrf_checked!, (IB.Lower(), A, ws, IB.default_potrf(T))),
                              (IB.getrf_checked!, (A, ip, ws, IB.default_getrf(T))),
                              (IB.trtri_checked!, (IB.Upper(), false, A, ws, IB.default_trtri(T))),
                              (IB.potri_checked!, (IB.Upper(), A, ws, IB.default_trtri(T))),
                              (IB.potrs_checked!, (IB.Lower(), A, B, ws, trsm)),
                              (IB.getrs_checked!, ('N', A, ip, B, ws, trsm)))
                @test frame_and_copies(f, args) == (false, false)
            end
        end
    end
end

@testitem "internal loop algorithms reject unsupported kernel roles" tags = [:contracts] begin
    const IB = InnerBLAS
    for alg in (IB.Masked, IB.Interleaved, IB.Peeled, IB.BlockedTrsv, IB.FusedSymv)
        @test_throws ArgumentError alg{3,1}()
        @test_throws ArgumentError alg{4,0}()
    end
    x = ones(4)
    A = ones(4, 4)
    for (alg, allowed) in ((IB.BlockedTrsv{4,1}(), (:trsv!,)),
                           (IB.FusedSymv{4,2}(), (:symv!,)),
                           (IB.Masked{4,1}(), ()),
                           (IB.Interleaved{4,1}(), ()),
                           (IB.Peeled{4,1}(), (:gemv!, :trmv!)))
        for (kernel, run) in ((:trsv!, () -> IB.trsv!('L','T','U',A,copy(x),alg)),
                              (:trmv!, () -> IB.trmv!('L','T','U',A,copy(x),alg)),
                              (:symv!, () -> IB.symv!('L',1,A,x,0,copy(x),alg)),
                              (:gemv!, () -> IB.gemv!('N',1,A,x,0,copy(x),alg)),
                              (:gemv_batch!, () -> IB.gemv_batch!('N',1,A,A,0,copy(A),alg)))
            if kernel in allowed
                @test all(isfinite, run())
            else
                @test_throws ArgumentError run()
            end
        end
    end
    @test_throws ArgumentError IB.rounding_depth(IB.dot, IB.FusedSymv{4,2}(), Float64, 4)
    @test_throws ArgumentError IB.underflow_weight(IB.dot, IB.BlockedTrsv{4,1}(), Float64, 4)
end
