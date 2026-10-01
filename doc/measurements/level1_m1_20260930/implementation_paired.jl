# Compare the new kernels with the old loops in the same process, alternating
# their order. The baseline has its own algorithm type and changes no methods
# of the production algorithms.
include(joinpath(@__DIR__, "focused.jl"))
include(joinpath(@__DIR__, "split_updates_baseline.jl"))

open(joinpath(@__DIR__, "implementation_paired_checks.csv"), "w") do checkio
    println(checkio, "mode,profile,variant,kernel,type,n,bits_match_default")
    open(joinpath(@__DIR__, "implementation_paired.csv"), "w") do io
        println(io, "mode,pass,variant,kernel,type,n,stride,scalar,min_ns,median_ns,samples,policy,batch,allocated")
        for T in (ComplexF32, ComplexF64), k in (AxpyKernel(), AxpbyKernel(), ScalKernel(), RotKernel())
            scalars = k isa AxpbyKernel ? ("real", "complex", "mixed_alpha", "mixed_beta") : ("real", "complex")
            W = k isa Union{AxpbyKernel,RotKernel} ? IB.narrow_width(T) : IB.default_width(T)
            variants = ["split" => AlgorithmBackend(SplitUpdatesBaseline.SplitUpdates{W,2}()),
                        "interleaved" => AlgorithmBackend(IB.Vectorized{W,2}())]
            for scalar in scalars, n in (65, 4096, 65536)
                c = if scalar == "mixed_alpha"
                    Case(k, T, 0, n; alpha=T(0.6, 0.2), beta=real(T)(0.8))
                elseif scalar == "mixed_beta"
                    Case(k, T, 0, n; alpha=real(T)(0.6), beta=T(0.7, -0.3))
                else
                    makecase(k, T, n; scalar)
                end
                fixed_compare(io, checkio, "paired_" * scalar, c, variants;
                              passes=6, seconds=0.025)
            end
        end
    end
end

for T in (ComplexF32, ComplexF64)
    for (name, f, args) in (("axpy", IB.axpy_kernel!, (T, Vector{T}, Vector{T}, Int)),
                           ("axpby", IB.axpby_kernel!, (T, Vector{T}, T, Vector{T}, Int)),
                           ("scal", IB.scal_kernel!, (T, Vector{T}, Int)),
                           ("rot", IB.rot_kernel!, (real(T), T, Vector{T}, Vector{T}, Int)))
        W = name in ("axpby", "rot") ? IB.narrow_width(T) : IB.default_width(T)
        open(joinpath(@__DIR__, "implemented_" * name * "_" * string(T) * ".s"), "w") do io
            code_native(io, f, Tuple{IB.Vectorized{W,2},IB.UnitStride,args...}; debuginfo=:none)
        end
    end
end
println("paired implementation measurements complete")
