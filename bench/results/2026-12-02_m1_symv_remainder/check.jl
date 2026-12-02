include("measure.jl")
using Test

@testset "Lower Float32 SYMV end blocks" begin
    rng = Xoshiro(61121)
    for n in 0:63
        for offset in (0, 1)
            parent = fill(NaN32, n+2, n)
            A = view(parent, 1+offset:n+offset, :)
            for j in 1:n, i in j:n
                A[i,j] = randn(rng,Float32)
            end
            x = randn(rng,Float32,n)
            ws = zeros(UInt8,IB.symv_workspace_size(Float32,n,IB.Fast()))
            for beta in (0f0,-0f0,-0.3f0), alpha in (-1.25f0,0f0)
                initial = iszero(beta) ? fill(NaN32,n) : randn(rng,Float32,n)
                ref = IB.symv!('L',alpha,A,x,beta,copy(initial),IB.Reference())
                for alg in (EndBlock{8}(),EndBlock{16}())
                    actual = IB.symv!('L',alpha,A,x,beta,copy(initial),ws,alg)
                    @test isequal(reinterpret(UInt32,actual),reinterpret(UInt32,ref))
                end
            end
            # Include a nonfinite stored term and zeros of both signs.
            if n>0
                A[end,1] = Inf32
                x[1] = -0f0
                ref = IB.symv!('L',1f0,A,x,0f0,zeros(Float32,n),IB.Reference())
                for alg in (EndBlock{8}(),EndBlock{16}())
                    @test isequal(IB.symv!('L',1f0,A,x,0f0,zeros(Float32,n),ws,alg),ref)
                end
            end
            @test all(isnan(parent[i,j]) for j in axes(parent,2) for i in axes(parent,1)
                      if i<=offset || i>n+offset || i-offset<j)
        end
    end
end
