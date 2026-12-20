# The Fast call beside the plain call, whose tile is timed once per process,
# the wide tile as an explicit algorithm and the BLAS library, for thin
# outputs of tall products and for square products.
# Arguments: seed, callers.
include(joinpath(@__DIR__, "common.jl"))

function call!(x, method)
    (; A, B, C, ws, flag, s) = x
    if method === :plain
        IB.gemm!('N', flag, -s, A, B, s, C, ws)
    elseif method === :wide
        IB.gemm!('N', flag, -s, A, B, s, C, ws, x.wide)
    else
        product!(x, method === :control ? :fast : method)
    end
    return nothing
end
function landscape(seed, callers)
    rng = Xoshiro(seed)
    println(stderr, (VERSION, Sys.CPU_NAME, BLAS.get_config(), BLAS.get_num_threads(),
                     Threads.nthreads(), "landscape", seed, callers))
    header()
    # The first plain call without a workspace times the two tiles.
    for T in (Float64, ComplexF64, Float32, ComplexF32)
        A = rand(T, 128, 128)
        IB.gemm!(1, A, A, 0, similar(A))
        println(stderr, T, " plain tile state ", IB.plain_tile_choice(T).state)
    end
    calibration("warmup")
    thin = [(m, 16, k) for m in (1024, 4096, 16384) for k in (1, 8, 32, 48)]
    square = [(n, n, n) for n in (16, 64, 128, 256)]
    for T in (Float64, ComplexF64, Float32, ComplexF32), (m, n, k) in vcat(thin, square)
        wide = IB.plain_wide(T)
        cases = map(1:callers) do _
            x = fixture(rng, T, m, n, k, 0, 'C', one(T))
            bytes = max(length(x.ws), IB.gemm_workspace_size(T, m, n, k),
                        IB.gemm_workspace_size(T, m, n, k, wide))
            (; x..., ws=zeros(UInt8, bytes), wide, reps=max(1, 200_000 ÷ (m * n * k)))
        end
        measurer(call!, cases, [:fast, :control, :plain, :wide, :open],
                 (m == n ? "square" : "thin", T, m, n, k, 0, 'C', T), rng)
    end
    calibration("after")
end
landscape(parse(Int, ARGS[1]), parse(Int, ARGS[2]))
