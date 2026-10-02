using InnerBLAS
const IB = InnerBLAS
include(joinpath(@__DIR__, "clone3", "dev", "asm.jl"))
for (T, U) in ((Float64, 4), (Float64, 3), (Float64, 2), (ComplexF64, 2), (ComplexF64, 1), (Float32, 4))
    W = IB.default_width(T)
    loops = inspect_code(IB.viamax_search, (Val{W}, Val{U}, IB.UnitStride, Vector{T}, Int, Int); name="iamax_$(T)_$U", outdir=joinpath(@__DIR__, "hwasm"))
    main = argmax(l -> l.vector_load, loops)
    println(T, " U=", U, ": main loop instr ", main.instructions, " loads ", main.vector_load, " stack ", main.stack)
end
