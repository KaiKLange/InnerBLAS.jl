@testsetup module Level2StudyHarness
include(joinpath(@__DIR__, "..", "bench", "level2_study.jl"))
end

@testitem "harness: Level 2 lane reductions respect triangles and zero beta" tags = [:sweep, :other] setup = [Level2StudyHarness] begin
    using Random
    const H = Level2StudyHarness
    const IB = InnerBLAS
    rng = Xoshiro(513)
    for T in (Float32,Float64,ComplexF32,ComplexF64), n in 0:25,
        uplo in ('U','L'), herm in (false,true), w in (2,4)
        A = randn(rng,T,n,n)
        for j in 1:n, i in 1:n
            (uplo=='U' ? i>j : i<j) && (A[i,j]=T(NaN))
        end
        x = randn(rng,T,n)
        y = fill(T(NaN),n)
        expected = copy(y)
        f = herm ? IB.hemv! : IB.symv!
        f(uplo,0.7,A,x,0,expected,IB.Reference())
        H.lane_symv!(uplo,herm,0.7,A,x,0,y,Val(w))
        @test isapprox(y,expected;rtol=32*max(n,1)*eps(real(T)),atol=32*eps(real(T)))
    end
end

@testitem "harness: Level 2 triangular vectors validate flags, strides and corrupted results" tags = [:other, :allocation] setup = [Harness] begin
    using Random, LinearAlgebra
    const H = Harness
    BLAS.set_num_threads(1)
    rng = Xoshiro(511)
    for T in (Float32,Float64,ComplexF32,ComplexF64), n in (0,1,7,17),
        solve in (false,true), uplo in ('U','L'), trans in ('N','T','C'),
        diag in ('N','U'), stride in (1,2)
        c = H.Case(H.TriangularVectorKernel(solve,uplo,trans,diag),T,n,n;stride,offset=1)
        o = H.make_operands(c,rng)
        for b in (H.InnerBLASBackend(),H.OpenBLASBackend())
            r = copy(H.call!(b,c,H.restore!(c,o)))
            @test H.check_results(b,c,o,[r]).passed
            @test H.allocated_bytes(b,c,o) == 0
            if n > 0
                r[1] += T(1)
                @test !H.check_results(b,c,o,[r]).passed
            end
        end
        # The call of bench/run.jl, with the cache line as a keyword.
        @test H.counts(c; line=64) == H.counts(c)
        copy_o = H.with_output_copy(c,o)
        @test !Base.mightalias(copy_o.y,o.y)
        @test strides(copy_o.y) == strides(o.y)
    end
end

@testitem "harness: Level 2 fused rank updates preserve rounded intermediates and triangle" tags = [:sweep, :other] setup = [Level2StudyHarness] begin
    using Random
    const H = Level2StudyHarness
    const IB = InnerBLAS
    rng = Xoshiro(512)
    for T in (Float32,Float64,ComplexF32,ComplexF64), n in 0:49,
        uplo in ('U','L'), herm in (false,true), stride in (1,2)
        x = view(randn(rng,T,stride*n),1:stride:stride*n)
        y = view(randn(rng,T,stride*n),1:stride:stride*n)
        A = randn(rng,T,n,n)
        for j in 1:n, i in 1:n
            (uplo=='U' ? i>j : i<j) && (A[i,j]=T(NaN))
        end
        expected = copy(A)
        alpha = T <: Complex ? T(0.3-0.7im) : T(0.3)
        f = herm ? IB.her2! : IB.syr2!
        f(uplo,alpha,x,y,expected,IB.Reference())
        H.fused_rank2!(uplo,herm,alpha,x,y,A,IB.default_algorithm(f,T))
        @test isequal(A,expected)
    end
end

@testitem "harness: Level 2 study variants validate restored outputs and allocate nothing" tags = [:sweep, :other, :allocation] setup = [Level2StudyHarness] begin
    const H = Level2StudyHarness
    for T in (Float32,Float64,ComplexF32,ComplexF64)
        groups = (H.gemv_trials(T;shapes=((7,3),)),
                  H.symv_trials(T;sizes=(7,)), H.rank_trials(T;sizes=(7,)),
                  H.batch_trials(T;shapes=((7,3),),batches=(2,)),
                  H.peeling_trials(T;sizes=(7,)))
        for cs in groups, c in cs
            @test c.check()["check_passed"]
            @test H.trial_allocated(c) == 0
        end
    end
end
