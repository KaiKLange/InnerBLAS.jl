# Use the original study's randomized paired rounds, calibration and BLAS checks.
include("../2026-12-19_m1_projection/study.jl")

function update!(x, method)
    if method === :neon
        IB.gemm!('N', x.flag, -x.s, x.A, x.B, x.s, x.C, x.ws, x.neon)
    elseif method === :stream
        IB.gemm!('N', x.flag, -x.s, x.A, x.B, x.s, x.C, x.ws, x.standard)
    elseif method === :bysize
        IB.gemm!('N', x.flag, -x.s, x.A, x.B, x.s, x.C, x.ws, x.g)
    else
        product!(x, method)
    end
    return nothing
end

function sample(rng, callers, T, m, n, k, pad, flag, s)
    neon = IB.Fast(IB.gemm_profile(T, :neon))
    cases = map(1:callers) do _
        x = fixture(rng, T, m, n, k, pad, flag, s)
        bytes = max(length(x.ws), IB.gemm_workspace_size(T, m, n, k, neon))
        (; x..., neon, standard=IB.Fast(IB.gemm_profile(T, :default)), ws=Vector{UInt8}(undef, bytes))
    end
    for x in cases
        copyto!(x.C, x.initial)
        update!(x, :bysize)
        reference = copy(x.C)
        copyto!(x.C, x.initial)
        update!(x, :fast)
        @assert isequal(x.C, reference)
    end
    methods = [:fast, :control, :bysize, :neon, :open, :auto]
    T === ComplexF64 && k == 1 && push!(methods, :stream)
    measure(update!, cases, methods,
            ("gemm", T, m, n, k, pad, flag, typeof(s)), rng)
end

include("strategies.jl")

# 33 columns from the first store and 32 from the second. Gather n
# coefficients from each input column and copy the panel spanning both.
function projection_width(rng, callers, n)
    d = 128
    m = d^2
    T = Float64
    g = IB.default_gemm(T)
    cases = map(1:callers) do _
        left = randn(rng, T, m, 33)
        right = randn(rng, T, m, 32)
        for j in 1:2:31
            w = reshape(view(right, :, j), d, d)
            copyto!(reshape(view(right, :, j + 1), d, d), adjoint(w))
        end
        bridge = similar(right)
        rows = isqrt(n)
        indices = [1 + i % rows + d * (i ÷ rows) for i in 0:(n - 1)]
        initial = randn(rng, T, m, n)
        C = similar(initial)
        F = Matrix{T}(undef, n, 32)
        ws = Vector{UInt8}(undef, maximum(k -> IB.gemm_workspace_size(T, m, n, k, IB.Fast()), (1, 32)))
        W = hcat(left, right)
        ref = initial - W * adjoint(W[indices, :])
        x = (; left, right, bridge, indices, initial, C, F, g, ws, ref, tol=8 * 65 * eps(T))
        projection!(x, :bysize)
        prev = copy(C)
        projection!(x, :fast)
        @assert isequal(C, prev)
        x
    end
    measure(projection!, cases, [:fast, :control, :native, :bysize],
            ("projection", T, m, n, 65, 0, 'C', T), rng)
end

function widths(group, seed)
    rng = Xoshiro(seed)
    @assert Threads.nthreads() == 2 && BLAS.get_num_threads() == 1
    println(stderr, (VERSION, Sys.CPU_NAME, BLAS.get_config(), BLAS.get_num_threads(),
                     Threads.nthreads(), group, seed, basename(pathof(IB))))
    println("group,type,m,n,k,pad,flag,scalar,callers,method,us,p10,ratio,p90,wins,",
            join(("us$i" for i in 1:11), ','))
    calibration("warmup")
    for callers in (isodd(seed) ? (1, 2) : (2, 1))
        GC.gc()
        calibration("before$callers")
        if group == "projection"
            for n in (9, 16, 18, 25, 50)
                projection_width(rng, callers, n)
            end
        elseif group == "grid"
            for (m, pad) in ((8192, 0), (12013, 3), (16384, 0), (24576, 3)),
                (i, n) in enumerate((8, 10, 11, 13, 15, 20, 23, 30, 32, 36, 45, 49, 52, 63, 64))
                k = (24, 32, 39, 48)[mod1(i + pad, 4)]
                sample(rng, callers, Float64, m, n, k, pad, isodd(i) ? 'T' : 'C', 1.0)
                sample(rng, callers, Float64, m, n, 1, pad, 'C', 1.0)
                sample(rng, callers, ComplexF64, m, n, isodd(i) ? 2 : 1, pad, 'C',
                       isodd(i ÷ 2) ? 1.0 : one(ComplexF64))
            end
        elseif group == "target"
            for (T, k) in ((Float64, 32), (Float64, 1), (ComplexF64, 2)), n in (9, 16, 18, 25, 50)
                sample(rng, callers, T, 16384, n, k, 0, 'C', one(T))
            end
        elseif group == "pairs"
            for (m, pad) in ((8192, 0), (12013, 3), (16384, 0), (24576, 3)),
                (i, n) in enumerate((8, 11, 15, 20, 23, 28, 32))
                s = isodd(i + pad) ? one(ComplexF64) : 1.0
                cases = [fixture(rng, ComplexF64, m, n, 2, pad, 'C', s) for _ in 1:callers]
                for x in cases
                    copyto!(x.C, x.initial)
                    outer_pair!(x, :default_ger)
                    expected = copy(x.C)
                    copyto!(x.C, x.initial)
                    outer_pair!(x, :gerc)
                    @assert isequal(x.C, expected)
                end
                measure(outer_pair!, cases, [:gerc, :default_ger, :blocked],
                        ("pairs", ComplexF64, m, n, 2, pad, 'C', typeof(s)), rng)
            end
        elseif group == "strategies"
            for α in (-0.75 + 0.25im, -1.0), n in (32, 64, 128, 256, 513, 1024),
                uplo in ('U', 'L')
                triangle(rng, callers, n, uplo, α)
            end
            for s in (one(ComplexF64), 1.0), n in (9, 16, 18, 25, 50)
                rectangle(rng, callers, 16384, n, s)
            end
        else
            error("unknown group")
        end
        calibration("after$callers")
    end
end

widths(ARGS[1], parse(Int, ARGS[2]))
