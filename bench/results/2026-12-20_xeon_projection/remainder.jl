# Padded and exact tiles for every column remainder of the six-column packed
# schedule, with full and partial row vectors. Reuses the fixture, timing
# barrier and checks of the December 19 projection study.
include(joinpath(@__DIR__, "..", "2026-12-19_m1_projection", "study.jl"))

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

function remainder!(x, method)
    (; A, B, C, ws, g, s, exact) = x
    if method == :padded
        packed_edge!(A, B, C, ws, g.packed, Val(6))
    elseif method == :exact
        packed_edge!(A, B, C, ws, g.packed, exact)
    else
        product!(x, method)
    end
    return nothing
end

function remainders(seed)
    rng = Xoshiro(seed)
    println(stderr, (VERSION, Sys.CPU_NAME, BLAS.get_config(), BLAS.get_num_threads(),
                     Threads.nthreads(), "remainder", seed))
    println("group,type,m,n,k,pad,flag,scalar,callers,method,us,p10,ratio,p90,wins,",
            join(("us$i" for i in 1:11), ','))
    calibration("warmup")
    calibration("before")
    for T in (Float64, ComplexF64, Float32, ComplexF32)
        W = typeof(IB.default_gemm(T).packed).parameters[1]
        for m in (4096, 4096 + W - 1), n in 13:17, callers in 1:2
            cases = map(1:callers) do _
                x = fixture(rng, T, m, n, 32, 0, 'C', one(T))
                fill!(x.ws, 0x00)
                (; x..., exact=Val(n % 6))
            end
            methods = [:padded, :control, :exact, :packed, :fast, :open]
            for x in cases
                copyto!(x.C, x.initial)
                remainder!(x, :packed)
                expected = copy(x.C)
                for method in (:padded, :exact)
                    copyto!(x.C, x.initial)
                    remainder!(x, method)
                    @assert isequal(x.C, expected) (T, m, n, method)
                end
            end
            # `:control` repeats `:padded` to measure noise.
            measure((x, method) -> remainder!(x, method == :control ? :padded : method),
                    cases, methods, ("remainder", T, m, n, 32, 0, 'C', T), rng)
        end
        calibration(string(T))
    end
end
remainders(parse(Int, ARGS[2]))
