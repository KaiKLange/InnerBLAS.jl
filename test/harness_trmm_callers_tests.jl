@testsetup module TrmmCallerHarness
include(joinpath(@__DIR__, "..", "bench", "trmm_callers.jl"))
end

@testitem "harness: TRMM caller views own storage and validate every worker allocation" tags = [:other, :allocation] setup = [TrmmCallerHarness] begin
    const H = TrmmCallerHarness
    for T in (Float32, Float64), layout in ("dense", "padded", "strided-a", "strided-b", "strided-ab")
        c = H.Case(H.TrmmKernel('L', 'U', 'T', 'N'), T, 191, 32; alpha=0.75)
        for alg in (InnerBLAS.Fast(), InnerBLAS.Fast(trmm_pack_columns=32))
            b = H.FocusVariant("test", alg, true)
            make = () -> H.caller_operands(b, c, 1, layout)
            a, o = make(), make()
            @test a.A == o.A && a.B == o.B && a.B == a.B0
            @test !Base.mightalias(a.A, o.A)
            @test !Base.mightalias(a.B, o.B)
            @test !Base.mightalias(a.ws, o.ws)
            @test !Base.mightalias(a.B, a.B0)
            @test stride(a.A, 1) == (layout in ("strided-a", "strided-ab") ? 2 : 1)
            @test stride(a.B, 1) == (layout in ("strided-b", "strided-ab") ? 2 : 1)
            copied = H.with_output_copy(c, a)
            @test strides(copied.B) == strides(a.B)
            @test !Base.mightalias(copied.B, a.B)
            result = H.time_rounds(b, c, make, min(2, Threads.nthreads()); rounds=3)
            @test !result.allocated
            @test length(result.results) == min(2, Threads.nthreads())
            @test H.check_results(b, c, o, result.results; λ=6.0).passed
        end
    end
end
