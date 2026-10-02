using InnerBLAS
const IB = InnerBLAS
include(joinpath(@__DIR__, "clone3", "dev", "asm.jl"))
for (T, W, U) in ((Float64, 8, 4), (ComplexF32, 16, 1), (Float32, 16, 4), (ComplexF64, 8, 1))
    flag = T <: Complex ? IB.ConjTrans : IB.Trans
    step = sizeof(T) ÷ sizeof(real(T))
    Rx = IB.Realigned{T,step}
    loops = inspect_code(IB.vdot, (Val{W}, Val{U}, IB.UnitStride, flag, Rx, Rx, Int); name="dot_realigned_$T", outdir=joinpath(@__DIR__, "hwasm"))
    for l in loops
        println(T, " loop ", l.lines, ": instr ", l.instructions, " fma ", l.vector_fma, " loads ", l.vector_load, " stack ", l.stack)
    end
    V = IB.raw_type(Val(W), T)
    loops = inspect_code(IB.vasum, (Val{W}, Val{3}, IB.UnitStride, Rx, Int); name="asum_realigned_$T", outdir=joinpath(@__DIR__, "hwasm"))
    for l in loops
        println(T, " asum loop ", l.lines, ": instr ", l.instructions, " loads ", l.vector_load, " stack ", l.stack)
    end
end
