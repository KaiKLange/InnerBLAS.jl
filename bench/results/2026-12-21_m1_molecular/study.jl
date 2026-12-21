# Standalone, synthetic contractions. The timing loop also checks allocation
# and agreement with the one-thread BLAS result before measuring any method.
include("../2026-12-19_m1_projection/study.jl")

# For these finite inputs the optimized schedules should also give
# the same bits as an explicit call with the same association.
function check_schedule!(f, cases, baseline)
    for x in cases
        copyto!(x.C, x.initial)
        f(x, baseline)
        expected = copy(x.C)
        copyto!(x.C, x.initial)
        f(x, :fast)
        @assert isequal(x.C, expected)
    end
end

function weight!(x, method)
    (; A, B, C, ws, g, neon) = x
    if method == :open
        BLAS.gemm!('N', 'T', 0.5, A, B, 0.0, C)
    elseif method == :auto
        IB.gemm!('N', 'T', 0.5, A, B, 0.0, C, IB.Fast())
    elseif method == :direct
        IB.gemm!('N', 'T', 0.5, A, B, 0.0, C, g.unpacked)
    elseif method == :packed
        IB.gemm!('N', 'T', 0.5, A, B, 0.0, C, ws, g.packed)
    elseif method == :neon
        IB.gemm!('N', 'T', 0.5, A, B, 0.0, C, ws, neon)
    elseif method == :prepacked
        IB.gemm!('N', 0.5, A, x.pb, 0.0, C, ws)
    else
        IB.gemm!('N', 'T', 0.5, A, B, 0.0, C, ws, IB.Fast())
    end
    return nothing
end

function weight_case(rng, m, n, k)
    A = randn(rng, m, k)
    B = randn(rng, n, k)
    C = fill(NaN, m, n)
    g = IB.default_gemm(Float64)
    neon = IB.Fast(IB.gemm_profile(Float64, :neon))
    ws = zeros(UInt8, 2^21)
    ref = BLAS.gemm!('N', 'T', 0.5, A, B, 0.0, copy(C))
    buf = zeros(UInt8, IB.packed_b_size(Float64, k, n, g.packed))
    pb = IB.pack_b('T', B, buf, g.packed)
    return (; A, B, C, g, neon, ws, pb, ref, initial=copy(C), tol=8k * eps())
end

function weight(rng, callers, m, n, k)
    cases = [weight_case(rng, m, n, k) for _ in 1:callers]
    methods = [:fast, :control, :open, :auto, :direct, :packed, :neon, :prepacked]
    check_schedule!(weight!, cases, :direct)
    measure(weight!, cases, methods, ("weight",m, n, k), rng)
end

function dense!(d, method)
    (; A, x, C) = d
    if method == :open
        BLAS.gemv!('N', 1.0, A, x, 0.0, C)
    elseif method == :one
        IB.gemv!('N', 1.0, A, x, 0.0, C, IB.Vectorized{8,1}())
    elseif method == :two
        IB.gemv!('N', 1.0, A, x, 0.0, C, IB.Vectorized{8,2}())
    elseif method == :four
        IB.gemv!('N', 1.0, A, x, 0.0, C, IB.Vectorized{8,4}())
    elseif method == :eight
        IB.gemv!('N', 1.0, A, x, 0.0, C, IB.Vectorized{8,8}())
    else
        IB.gemv!('N', 1.0, A, x, 0.0, C, IB.Fast())
    end
    return nothing
end

function dense(rng, callers, m, n)
    cases = map(1:callers) do _
        A = randn(rng, m, n)
        x = randn(rng, n)
        C = fill(NaN, m)
        ref = BLAS.gemv!('N', 1.0, A, x, 0.0, copy(C))
        (; A, x, C, initial=copy(C), ref, tol=8n * eps())
    end
    methods = [:fast, :control, :open, :one, :two, :four, :eight]
    check_schedule!(dense!, cases, :four)
    measure(dense!, cases, methods, ("dense",m, n, 1), rng)
end

# A stored factor and its implicit adjoint share the same slice of A.
function rotate!(x, method)
    (; A, V, U, C, ws, Y, Z, ns) = x
    T = eltype(C)
    o = one(T)
    z = zero(T)
    for j in axes(C, 3)
        id = j <= ns ? j : ns + cld(j - ns, 2)
        L = view(A, :, :, id)
        out = view(C, :, :, j)
        adj = j > ns && iseven(j - ns)
        t = adj ? 'C' : 'N'
        if method == :open
            BLAS.gemm!('C', t, o, V, L, z, Y)
            BLAS.gemm!('N', 'N', o, Y, U, z, out)
        elseif method == :explicit
            IB.gemm!('C', t, o, V, L, z, Y, ws, IB.Fast())
            IB.gemm!('N', 'N', o, Y, U, z, out, ws, IB.Fast())
        elseif method == :right
            IB.gemm3!('R', 'C', 'N', o, V, adj ? adjoint(L) : L, U, z, out, ws, IB.Fast())
        elseif method == :copy
            adj && copyto!(Z, adjoint(L))
            IB.gemm3!('L', 'C', 'N', o, V, adj ? Z : L, U, z, out, ws, IB.Fast())
        elseif method == :wrapper
            IB.gemm!('C', 'N', o, V, adj ? adjoint(L) : L, z, Y, ws, IB.Fast())
            IB.gemm!('N', 'N', o, Y, U, z, out, ws, IB.Fast())
        else
            IB.gemm3!('L', 'C', 'N', o, V, adj ? adjoint(L) : L, U, z, out, ws, IB.Fast())
        end
    end
    return nothing
end

function rotation_case(rng, ns, np)
    m, p, n = 5, 24, 19
    T = ComplexF64
    coef = randn(rng, T, p, m + n)
    V = view(coef, :, 1:m)
    U = view(coef, :, (m + 1):(m + n))
    A = randn(rng, T, p, p, ns + np)
    C = fill(T(NaN), m, n, ns + 2np)
    Y = Matrix{T}(undef, m, p)
    Z = similar(Y, p, p)
    ws = zeros(UInt8, 2^20)
    base = (; A, V, U, C, Y, Z, ws, ns, np, initial=copy(C))
    rotate!(base, :open)
    return (; base..., ref=copy(C), tol=16p * eps())
end

function rotation(rng, callers, ns, np)
    cases = [rotation_case(rng, ns, np) for _ in 1:callers]
    methods = [:fast, :control, :open, :explicit, :wrapper, :copy, :right]
    check_schedule!(rotate!, cases, :explicit)
    measure(rotate!, cases, methods, ("rotate",ns, np, ns + 2np), rng)
end

function campaign(group, seed)
    rng = Xoshiro(seed)
    @assert realpath(dirname(dirname(pathof(IB)))) == realpath(dirname(Base.active_project()))
    @assert Threads.nthreads() == 2 && BLAS.get_num_threads() == 1
    println(stderr, (VERSION, Sys.CPU_NAME, BLAS.get_config(), BLAS.get_num_threads(),
                     Threads.nthreads(), group, seed))
    println("group,m,n,k,callers,method,us,p10,ratio,p90,wins,",
            join(("us$i" for i in 1:11), ','))
    calibration("warmup")
    for callers in (isodd(seed) ? (1, 2) : (2, 1))
        GC.gc()
        calibration("before$callers")
        if group == "focus"
            for m in (600, 1310)
                weight(rng, callers, m, 55, 55)
            end
            dense(rng, callers, 1681, 1681)
            for (a, b) in ((144, 48), (240, 0), (0, 120))
                rotation(rng, callers, a, b)
            end
        elseif group == "grid"
            for m in (512, 601, 1310, 2048), n in 54:59
                weight(rng, callers, m, n, 55)
            end
            for m in (600, 1310, 2048), (n, k) in ((48, 48), (49, 64), (55, 60), (62, 51), (64, 64))
                weight(rng, callers, m, n, k)
            end
            for (m, n) in ((384, 384), (576, 576), (1024, 1024), (1280, 1280), (1537, 1537),
                          (1600, 1600), (1680, 1680), (1682, 1682), (1728, 1728), (2048, 2048),
                          (2305, 2305), (3072, 3072), (1024, 2304), (2304, 1024), (4096, 512),
                          (1024, 2048), (1536, 1366), (3072, 1024))
                dense(rng, callers, m, n)
            end
        else
            error("expected focus or grid")
        end
        calibration("after$callers")
    end
end

campaign(ARGS[1], parse(Int, ARGS[2]))
