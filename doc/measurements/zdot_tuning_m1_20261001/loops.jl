# The main loop of vdot for ComplexF64 dotc with Vectorized{W,U}, as compiled
# by this process: instructions, vector FMAs, vector loads, shuffles, stack
# accesses and scalar floating-point instructions, from dev/asm.jl.
# Run natively on AArch64. Prints CSV.
#
# Adapted for AArch64 shuffle mnemonics; retains assembly and LLVM IR.
# Usage, from the repository root:
#   julia --project=. <dir>/loops.jl
using InnerBLAS
const IB = InnerBLAS
include(joinpath(@__DIR__, "..", "..", "..", "dev", "asm.jl"))

const V = Vector{ComplexF64}
const SHUFFLE = r"\b(uzp[12]|zip[12]|trn[12]|ext|tbl|tbx)(\.|\s)"
# The code target: the `-C` option of this process, "native" by default.
const TARGET = unsafe_string(Base.JLOptions().cpu_target)
println("target,W,U,instructions,fma,loads,shuffles,stack,scalar_fp")
for W in (8, 4, 2), U in (W == 8 ? (1, 2, 4, 6) : (1, 2, 4, 6, 8))
    dir = joinpath(@__DIR__, "assembly")
    loops = inspect_code(IB.vdot, (Val{W}, Val{U}, IB.UnitStride, IB.ConjTrans, V, V, Int);
                         name="vdot_$(W)_$(U)", outdir=dir)
    m = argmax(l -> l.vector_fma, loops)
    lines = split(read(joinpath(dir, "vdot_$(W)_$(U).s"), String), '\n')[m.lines]
    shuffles = count(l -> occursin(SHUFFLE, l), lines)
    println(join((TARGET, W, U, m.instructions, m.vector_fma, m.vector_load,
                  shuffles, m.stack, m.scalar_fp), ','))
end
