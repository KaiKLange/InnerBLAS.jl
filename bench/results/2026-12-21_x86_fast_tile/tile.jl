# `Fast()` with the tile choice of the process beside Fast with the default
# tile, the call without an algorithm, the wide tile as an explicit algorithm
# and the BLAS library, for thin outputs of tall products and for square
# products. Every InnerBLAS method must give the bits of the default tile.
# Arguments: seed, callers.
include(joinpath(@__DIR__, "..", "2026-12-20_x86_fast_gemm", "common.jl"))

function call!(x, method)
    (; A, B, C, ws, flag, s) = x
    if method === :fast || method === :control
        IB.gemm!('N', flag, -s, A, B, s, C, ws, IB.Fast())
    elseif method === :plain
        IB.gemm!('N', flag, -s, A, B, s, C, ws)
    elseif method === :wide
        IB.gemm!('N', flag, -s, A, B, s, C, ws, x.wide)
    elseif method === :default
        IB.gemm!('N', flag, -s, A, B, s, C, ws, x.default)
    else
        product!(x, method)
    end
    return nothing
end
function tile(seed, callers)
    rng = Xoshiro(seed)
    println(stderr, (VERSION, Sys.CPU_NAME, BLAS.get_config(), BLAS.get_num_threads(),
                     Threads.nthreads(), "tile", seed, callers))
    header()
    # The first call with `Fast()` and without a workspace times the two tiles.
    for T in (Float64, ComplexF64, Float32, ComplexF32)
        A = rand(T, 128, 128)
        IB.gemm!(1, A, A, 0, similar(A), IB.Fast())
        println(stderr, T, " tile state ", IB.plain_tile_choice(T).state)
    end
    calibration("warmup")
    thin = [(m, 16, k) for m in (1024, 4096, 16384) for k in (1, 8, 32, 48)]
    square = [(n, n, n) for n in (4, 8, 16, 32, 64, 128, 256)]
    for T in (Float64, ComplexF64, Float32, ComplexF32), (m, n, k) in vcat(thin, square)
        wide, default = IB.plain_wide(T), IB.Fast(IB.gemm_profile(T, :default))
        cases = map(1:callers) do _
            x = fixture(rng, T, m, n, k, 0, 'C', one(T))
            bytes = max(length(x.ws), IB.gemm_workspace_size(T, m, n, k))
            y = (; x..., ws=zeros(UInt8, bytes), wide, default,
                 reps=max(1, 200_000 ÷ (m * n * k)))
            copyto!(y.C, y.initial)
            call!(y, :default)
            (; y..., ref0=copy(y.C))
        end
        measurer(call!, cases, [:fast, :control, :default, :plain, :wide, :open],
                 (m == n ? "square" : "thin", T, m, n, k, 0, 'C', T), rng;
                 exact=(:fast, :default, :plain, :wide))
    end
    calibration("after")
end
tile(parse(Int, ARGS[1]), parse(Int, ARGS[2]))
