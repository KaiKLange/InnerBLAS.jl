# The last column group of the six-column packed schedule with the padded
# six-column tile and with a tile of the exact width, for full and partial
# vectors of rows. Both forms give the bits of the packed default.
# Arguments: seed, callers.
include(joinpath(@__DIR__, "common.jl"))

# The packed schedule of `gemm!` for stored A and adjoint B. `E` is the tile
# width of the last, partial column group: 6 pads it, the remainder is exact.
function packed_edge!(A, B, C, ws, alg::IB.Packed{W,1,6,1}, ::Val{E}) where {W,E}
    T = eltype(A)
    m, k = size(A)
    n = size(C, 2)
    α, β = IB.tile_scalar(T, -one(T)), IB.tile_scalar(T, one(T))
    form = IB.TileProduct{false,false,false}()
    GC.@preserve A B C ws begin
        a, b, _ = IB.gemm_packed_buffers(T, alg, ws, m, n, k)
        c = IB.ColumnPanel{T}(IB.first_address(C), stride(C, 2))
        IB.pack_b!(Val(6), IB.op_flag('C', T), B, b, 1, 1, k, n)
        for i in 1:alg.mc:m
            mb = min(alg.mc, m - i + 1)
            IB.pack_a!(Val(W), IB.NoTrans(), A, a, i, 1, mb, k)
            for j in 1:6:n
                live = min(6, n - j + 1)
                bp = IB.micro_panel(IB.BRows(), b, j, 6, k)
                for r in 1:W:mb
                    rows = min(W, mb - r + 1)
                    ap = IB.micro_panel(IB.a_layout(T), a, r, W, k)
                    cp = IB.panel_at(c, i + r - 1, j)
                    if live == 6
                        IB.gemm_unpacked!(Val(W), Val(1), Val(6), Val(1), form, k, α, ap, bp, β,
                                          cp, rows, 6, true)
                    else
                        IB.gemm_unpacked!(Val(W), Val(1), Val(E), Val(1), form, k, α, ap, bp, β,
                                          cp, rows, live, true)
                    end
                end
            end
        end
    end
    return nothing
end
function edge!(x, method)
    (; A, B, C, ws, g, exact) = x
    if method === :padded || method === :control
        packed_edge!(A, B, C, ws, g.packed, Val(6))
    elseif method === :exact
        packed_edge!(A, B, C, ws, g.packed, exact)
    else
        product!(x, method)
    end
    return nothing
end
function edges(seed, callers)
    rng = Xoshiro(seed)
    println(stderr, (VERSION, Sys.CPU_NAME, BLAS.get_config(), BLAS.get_num_threads(),
                     Threads.nthreads(), "edges", seed, callers))
    header()
    calibration("warmup")
    for T in (Float64, ComplexF64, Float32, ComplexF32), m in (24, 96, 509, 4096, 32768),
        n in (3, 8, 13, 14, 15, 16, 17, 35), k in (4, 32, 128)
        cases = map(1:callers) do _
            x = fixture(rng, T, m, n, k, 0, 'C', one(T))
            fill!(x.ws, 0x00)
            copyto!(x.C, x.initial)
            product!(x, :packed)
            (; x..., exact=Val(n % 6), reps=max(1, 100_000 ÷ (m * n * k)), ref0=copy(x.C))
        end
        measurer(edge!, cases, [:padded, :control, :exact, :packed],
                 ("edges", T, m, n, k, 0, 'C', T), rng; exact=(:padded, :exact))
    end
    calibration("after")
end
edges(parse(Int, ARGS[1]), parse(Int, ARGS[2]))
