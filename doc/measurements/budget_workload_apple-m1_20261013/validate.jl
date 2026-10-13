using InnerBLAS, LinearAlgebra, Test
include(joinpath(pwd(), "bench", "budget.jl"))
BLAS.set_num_threads(1)
@testset "matrix budget calls execute" begin
    for T in (Float32, Float64, ComplexF32, ComplexF64), (name, call, setup) in matrix_budget_calls()
        println("case ", T, " ", name); flush(stdout)
        result = Core.eval(Main, Meta.parse("let T = $T; $setup; $call; end"))
        @test all(isfinite, result)
        reference_call = replace(call, ", ws, alg)" => ")", ", alg)" => ")", ", ws)" => ")")
        reference_call = reference_call[1:prevind(reference_call, lastindex(reference_call))] * ", InnerBLAS.Reference())"
        expected = Core.eval(Main, Meta.parse("let T = $T; $MATRIX_SETUP; $reference_call; end"))
        @test result ≈ expected rtol=128eps(real(T))
    end
end
