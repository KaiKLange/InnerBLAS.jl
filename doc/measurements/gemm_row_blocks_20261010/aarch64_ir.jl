# The LLVM IR of the default real tile reading a row panel, for each block of
# steps `KB`, written to `<dir>/<type>_<KB>.ll`, for `aarch64_loop.py`.
#
# Usage, from the root of the repository:
#   julia --project=. doc/measurements/gemm_row_blocks_20261010/aarch64_ir.jl <dir>

using InnerBLAS, InteractiveUtils
const IB = InnerBLAS
dir = ARGS[1]
mkpath(dir)
for T in (Float64, Float32)
    W = 64 ÷ sizeof(T)
    for KB in (1 << e for e in 0:trailing_zeros(W))
        args = (IB.RegisterTile{W,1,6,1}(), IB.TileProduct{false,false,false}(), 1, one(T),
                IB.RowPanel{T,KB}(Ptr{T}(0), 1), IB.ColumnPanel{T}(Ptr{T}(0), 1), one(T),
                IB.ColumnPanel{T}(Ptr{T}(0), 1))
        open(joinpath(dir, "$(T)_$(KB).ll"), "w") do io
            code_llvm(io, IB.gemm_tile!, typeof.(args); debuginfo=:none, dump_module=true)
        end
    end
end
