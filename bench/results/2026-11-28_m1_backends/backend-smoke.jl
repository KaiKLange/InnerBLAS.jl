using BFloat16s: BFloat16
import InnerBLAS as IB
include(joinpath(pwd(), "bench", "backends.jl"))
function check_bfloat()
    T = BFloat16
    A = T[1 2; 2 3]
    B = T[2 3; 4 5]
    alg = IB.Widened{Float32}(IB.Fast())
    C = zeros(T, 2, 2)
    expected = T.(Float64.(A) * Float64.(B))
    for (f, flags) in ((IB.symm!, ('L','U')), (IB.gemm!, ('N','N')))
        fill!(C, T(NaN))
        f(flags..., 1f0, A, B, 0f0, C, alg)
        @assert C == expected
        println(f, " BFloat16 entries agree with Float64")
    end
end
check_bfloat()
try
    load_library(AOCLBackend())
    error("Unexpected AOCL availability")
catch err
    occursin("Linux on x86-64 only",sprint(showerror,err)) || rethrow()
    println("AOCL platform guard passed")
end
