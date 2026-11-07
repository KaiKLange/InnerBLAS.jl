@testsetup module TrsmCallerHarness
include(joinpath(@__DIR__, "..", "bench", "trsm_callers.jl"))
end

@testitem "harness: TRSM caller views and candidate allocation" tags = [:other, :allocation] setup = [TrsmCallerHarness] begin
    const H = TrsmCallerHarness
    for T in (Float32, Float64, ComplexF32, ComplexF64), trans in ('N', 'T'),
        layout in ("dense", "padded", "strided-a", "strided-b", "strided-ab")
        c = H.Case(H.TrsmKernel('R', 'L', trans, 'N'), T, 7, 17; alpha=0.75)
        for b in H.trsm_caller_variants(T)
            make = () -> H.caller_operands(b, c, 1, layout)
            a, o = make(), make()
            @test !Base.mightalias(a.A, o.A) && !Base.mightalias(a.B, o.B)
            @test !Base.mightalias(a.ws, o.ws) && !Base.mightalias(a.B, a.B0)
            @test stride(a.A, 1) == (layout in ("strided-a", "strided-ab") ? 2 : 1)
            @test stride(a.B, 1) == (layout in ("strided-b", "strided-ab") ? 2 : 1)
            @test strides(H.with_output_copy(c, a).B) == strides(a.B)
            result = H.time_rounds(b, c, make, min(2, Threads.nthreads()); rounds=3)
            @test !result.allocated
            @test H.check_results(b, c, o, result.results).passed
        end
    end
end
