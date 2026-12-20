# Reuse the projection fixture, timing barrier and reference checks.
include("../2026-12-19_m1_projection/study.jl")

function update!(x, method)
    if method == :bysize
        IB.gemm!('N', x.flag, -1.0, x.A, x.B, 1.0, x.C, x.ws, x.g)
    else
        product!(x, method)
    end
    return nothing
end

function projections(rng, callers, d)
    cases = [projection_case(rng, Float64, d) for _ in 1:callers]
    methods = [:fast, :control, :native, :bysize, :main_only, :tail_only]
    for x in cases
        projection!(x, :bysize)
        ref = copy(x.C)
        for method in (:fast, :main_only, :tail_only)
            projection!(x, method)
            @assert isequal(x.C, ref)
        end
    end
    measure(projection!, cases, methods, ("projection", Float64, d^2, 16, 65, 0, 'C', Float64), rng)
end

function products(rng, callers, m, k, pad)
    cases = [fixture(rng, Float64, m, 16, k, pad, 'C', 1.0) for _ in 1:callers]
    for x in cases
        copyto!(x.C, x.initial)
        update!(x, :bysize)
        ref = copy(x.C)
        copyto!(x.C, x.initial)
        update!(x, :fast)
        @assert isequal(x.C, ref)
    end
    measure(update!, cases, [:fast, :control, :open, :bysize, :auto],
            ("gemm", Float64, m, 16, k, pad, 'C', Float64), rng)
end

function compare(group, seed)
    rng = Xoshiro(seed)
    @assert Threads.nthreads() == 2 && BLAS.get_num_threads() == 1
    println(stderr, (VERSION, Sys.CPU_NAME, BLAS.get_config(), BLAS.get_num_threads(),
                     Threads.nthreads(), group, seed))
    println("group,type,m,n,k,pad,flag,scalar,callers,method,us,p10,ratio,p90,wins,",
            join(("us$i" for i in 1:11), ','))
    calibration("warmup")
    for callers in (isodd(seed) ? (1, 2) : (2, 1))
        GC.gc()
        calibration("before$callers")
        if group == "projection"
            for d in (128, 96, 152)
                projections(rng, callers, d)
            end
        elseif group == "gemm"
            for m in (8192, 12013, 16384, 24576), k in (1, 24, 32, 39, 48), pad in (0, 3)
                products(rng, callers, m, k, pad)
            end
        elseif group == "target"
            projections(rng, callers, 128)
            for k in (1, 32)
                products(rng, callers, 16384, k, 0)
            end
        else
            error("expected projection, gemm or target")
        end
        calibration("after$callers")
    end
end

compare(ARGS[1], parse(Int, ARGS[2]))
