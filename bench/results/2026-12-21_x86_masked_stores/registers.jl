# The native code of the edge tiles of `W` lanes by `R` vectors by 6 columns
# on column panels: its lines and the instructions that move a vector
# register to or from the stack, which show a tile that no longer fits the
# registers. Prints one row per tile.
using InnerBLAS, InteractiveUtils
const IB = InnerBLAS
function registers(T, W, R, KU)
    S = T <: Real ? T : IB.ScalarParts{real(T)}
    P = IB.ColumnPanel{T}
    types = Tuple{IB.RegisterTile{W,R,6,KU},IB.TileProduct{false,false,false},Int,S,P,P,S,P,Int}
    io = IOBuffer()
    code_native(io, IB.gemm_tile_edge!, types; debuginfo=:none, syntax=:intel)
    lines = split(String(take!(io)), '\n')
    stack = count(l -> occursin(r"[yz]mm", l) && occursin("rsp", l), lines)
    return length(lines), stack
end
println("type,lanes,vectors,lines,stack_moves")
for (T, W, R, KU) in ((Float64, 8, 1, 1), (Float64, 8, 2, 2), (Float64, 8, 3, 2), (Float64, 8, 4, 2),
                      (Float32, 16, 1, 1), (Float32, 16, 2, 2), (Float32, 16, 4, 2),
                      (ComplexF64, 4, 1, 1), (ComplexF64, 8, 1, 1), (ComplexF64, 8, 2, 1),
                      (ComplexF32, 8, 1, 1), (ComplexF32, 16, 1, 1), (ComplexF32, 16, 2, 1))
    println(join((T, W, R, registers(T, W, R, KU)...), ','))
end
