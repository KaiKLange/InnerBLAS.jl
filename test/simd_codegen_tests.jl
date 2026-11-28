@testitem "SIMD: reduction ordering and loop metadata" tags = [:other] begin
    using InteractiveUtils, SIMD
    const IB = InnerBLAS
    function llvm(f, types; whole=false)
        io = IOBuffer()
        code_llvm(io, f, types; raw=true, debuginfo=:none, dump_module=whole, optimize=!whole)
        return String(take!(io))
    end
    # Floating additions must retain the written tree. These IR checks do
    # not depend on the target's instruction names or hardware vector width.
    for T in (Float32, Float64), W in (2, 4, 8, 16)
        for (f, args) in ((IB.hsum, Tuple{Vec{W,T}}),
                          (IB.tree_sum, Tuple{NTuple{3,Vec{W,T}}}))
            ir = llvm(f, args)
            additions = filter(line -> occursin(r"\bfadd\b", line), split(ir, '\n'))
            @test !isempty(additions)
            @test all(line -> !occursin(r"\b(fast|reassoc)\b", line), additions)
        end
    end
    # Inspect the loop that accumulates vector products and folds the tail.
    # A check on hsum alone cannot see flags attached to those products.
    for (T, op) in ((Float32, IB.Trans), (Float64, IB.Trans),
                    (ComplexF32, IB.Trans), (ComplexF64, IB.ConjTrans))
        pair = NTuple{2,Vec{4,real(T)}}
        accumulators = T <: Real ? pair : Tuple{pair,pair}
        args = Tuple{Val{4},Val{2},IB.UnitStride,op,Type{T},Vector{T},Vector{T},
                     Int,accumulators,Int}
        ir = llvm(IB.vdot_from, args)
        # Require both arithmetic stages so an outlined wrapper cannot pass.
        @test occursin(r"\bfadd\b", ir)
        fused = r"@(?:llvm\.fma\.|fmaf?\()"
        @test occursin(fused, ir)
        operations = filter(split(ir, '\n')) do line
            occursin(r"\bf(?:add|sub|mul|neg)\b", line) || occursin(fused, line)
        end
        @test all(line -> !occursin(r"\b(fast|reassoc)\b", line), operations)
    end
    function for_sum(p::Ptr{Float64}, n::Int)
        total = 0.0
        IB.@nounroll for i in 1:n
            total += unsafe_load(p, i)
        end
        return total
    end
    function while_sum(p::Ptr{Float64}, n::Int)
        total = 0.0
        i = 1
        IB.@nounroll while i <= n
            total += unsafe_load(p, i)
            i += 1
        end
        return total
    end
    # Inspect metadata before LLVM can synthesize hints for transformed loops.
    for f in (for_sum, while_sum)
        ir = llvm(f, Tuple{Ptr{Float64},Int}; whole=true)
        @test occursin("!llvm.loop", ir)
        @test occursin("llvm.loop.unroll.disable", ir)
    end
end
