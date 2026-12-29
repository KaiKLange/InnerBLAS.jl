@testsetup module TrsmRowsRecord
include(joinpath(@__DIR__, "..", "bench", "results", "2026-12-24_xeon_caller_remedies",
                 "trsm_rows_times.jl"))
end

@testitem "harness: row solve placements and unique inputs" tags = [:other] setup = [TrsmRowsRecord] begin
    const H = TrsmRowsRecord
    cases = H.group_cases("columns", Float32)
    @test length(cases) == (4 * 8 - 1) * 3
    @test allunique(H.describe(c) for (c, _) in cases)
    for kernel in (H.TrsmKernel('L', 'L', 'N', 'N'), H.PotrsKernel('L'), H.GetrsKernel('N'))
        c = H.Case(kernel, Float64, 8, 4)
        for placement in 0:2
            H.PLACEMENT[] = placement
            o = H.inputs(c, 1)
            x, y = H.with_output_copy(c, o), H.with_output_copy(c, o)
            @test x.A === y.A === o.A
            @test x.B == y.B == o.B
            @test !Base.mightalias(x.B, o.B) && !Base.mightalias(x.B, y.B)
            for copy in (x, y)
                if placement == 0
                    @test copy.keep === (nothing, nothing)
                else
                    a, b = H.OFFSETS[placement + 1]
                    @test copy.keep[1] === o.keep[1]
                    @test pointer(copy.A) == pointer(copy.keep[1]) + a
                    @test pointer(copy.B) == pointer(copy.keep[2]) + b
                end
            end
        end
        empty!(H.INPUTS)
    end
    H.PLACEMENT[] = 0
end
