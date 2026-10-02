using InnerBLAS, Chairmarks, Printf
const IB = InnerBLAS
T = Float64; W = 8; U = 4
for (m, n) in ((262144, 4), (262144, 8), (262144, 16), (262144, 32), (262144, 64), (65536, 16), (65536, 64), (4096, 256), (16384, 128))
    A = rand(T, m, n); x = rand(T, n); y = rand(T, m); α = 0.7; β = -1.3
    ws = Vector{UInt8}(undef, IB.gemv_workspace_size(T, m, n, IB.Vectorized{W,U}()))
    lay = IB.UnitStride()
    bytes = (m * n + n + 2m) * 8
    gb(b) = bytes / minimum(b).time / 1e9
    panel = @be (GC.@preserve A x y IB.gemv_n!(Val(W), Val(U), lay, α, IB.ColumnAddress($A), IB.Contiguous($x), β, IB.Contiguous($y), m, n)) seconds=0.4
    acc = IB.workspace_address(T, ws)
    cols = @be (GC.@preserve A x y ws IB.gemv_n_columns!(Val(W), Val(U), lay, α, IB.ColumnAddress($A), IB.Contiguous($x), $acc, m, n, β, IB.Contiguous($y))) seconds=0.4
    @printf("%7d x %4d (%5.0f MB)  panel %5.1f GB/s  columns %5.1f GB/s\n", m, n, m*n*8/1e6, gb(panel), gb(cols))
end
