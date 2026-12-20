# Run from the repository root. See README.md for the grids and arguments.
using InnerBLAS
using LinearAlgebra
using Random
using Statistics
const IB = InnerBLAS
include("../../barrier.jl")
include("../../calibration.jl")
BLAS.set_num_threads(1)

function calibration(label)
    a = rand(Xoshiro(73), 2^19)
    b = similar(a)
    stream_copy(b, a, length(a))
    rates = [fma_rate(Float64, 2, 16) / 1e9 for _ in 1:3]
    copies = [16 * length(a) / best_seconds(() -> stream_copy(b, a, length(a)), 7) / 1e9
              for _ in 1:3]
    println(stderr, label, " GF/s ", rates, " copy GB/s ", copies)
end

# A second copy of the baseline in the random order measures timing noise.
function trial!(f, data, methods, order, times, barrier)
    try
        for r in axes(order, 2), i in @view(order[:, r])
            f === projection! || copyto!(data.C, data.initial)
            wait_barrier(barrier)
            t = time_ns()
            f(data, methods[i])
            times[i, r] = (time_ns() - t) / 1000
        end
    catch
        abort_barrier!(barrier)
        rethrow()
    end
end

function measure(f, cases, methods, label, rng)
    callers = length(cases)
    for data in cases
        for method in methods
            copyto!(data.C, data.initial)
            f(data, method)
            method == :packA || @assert isapprox(data.C, data.ref; rtol=data.tol)
            bytes = @allocated f(data, method)
            @assert iszero(bytes) (label, method, bytes)
        end
    end
    order = hcat([randperm(rng, length(methods)) for _ in 1:15]...)
    times = [zeros(size(order)) for _ in cases]
    barrier = SpinBarrier(callers)
    if callers == 1
        trial!(f, only(cases), methods, order, only(times), barrier)
    else
        Threads.@threads :static for i in 1:callers
            trial!(f, cases[i], methods, order, times[i], barrier)
        end
    end
    # Score concurrent calls by the slower completion in each round.
    us = reduce((x, y) -> max.(x, y), times)[:, 5:end]
    for (i, method) in enumerate(methods)
        ratios = us[i, :] ./ us[1, :]
        row = (label..., callers, method, median(us[i, :]), quantile(ratios, 0.1),
               median(ratios), quantile(ratios, 0.9), count(<(1), ratios), us[i, :]...)
        println(join(row, ','))
    end
    flush(stdout)
end

# Time the A copies alone, reusing the same packing buffer as the driver.
# This probe cannot account for changes to cache locality during multiplication.
function pack_only!(A, ws, n, g::IB.Packed{W, R}) where {W, R}
    T = eltype(A)
    m, k = size(A)
    @assert n < IB.PACKED_WIDE_COLUMNS && k <= g.kc
    @assert length(ws) >= IB.gemm_workspace_size(T, m, n, k, g)
    GC.@preserve ws A begin
        a, _, _ = IB.gemm_packed_buffers(T, g, ws, m, n, k)
        for i in 1:g.mc:m
            IB.pack_a!(Val(W * R), IB.NoTrans(), A, a, i, 1, min(g.mc, m - i + 1), k)
        end
    end
end

function product!(x, method)
    (; A, B, C, ws, g, flag, s) = x
    if method == :open
        BLAS.gemm!('N', flag, -one(eltype(A)), A, B, one(eltype(A)), C)
    elseif method == :direct
        IB.gemm!('N', flag, -s, A, B, s, C, g.unpacked)
    elseif method == :packed
        IB.gemm!('N', flag, -s, A, B, s, C, ws, g.packed)
    elseif method == :packA
        pack_only!(A, ws, size(C, 2), g.packed)
    elseif method == :auto
        IB.gemm!('N', flag, -s, A, B, s, C, IB.Fast())
    elseif method == :ger
        IB.gerc!(-s, view(A, :, 1), view(B, :, 1), C, IB.Fast())
    else
        IB.gemm!('N', flag, -s, A, B, s, C, ws, IB.Fast())
    end
    return nothing
end

function fixture(rng, T, m, n, k, pad, flag, s)
    matrix(r, c) = view(randn(rng, T, r + pad, c), 1:r, :)
    A = matrix(m, k)
    B = flag == 'N' ? matrix(k, n) : matrix(n, k)
    C = matrix(m, n)
    initial = copy(C)
    ref = copy(C)
    BLAS.gemm!('N', flag, -one(T), A, B, one(T), ref)
    g = IB.default_gemm(T)
    @assert k <= g.packed.kc
    bytes = max(IB.gemm_workspace_size(T, m, n, k, IB.Fast()),
                IB.gemm_workspace_size(T, m, n, k, g.packed))
    ws = Vector{UInt8}(undef, bytes)
    return (; A, B, C, initial, ref, g, ws, flag, s, tol=8k * eps(real(T)))
end

function product_grid(group, rng)
    for T in (Float64, ComplexF64, Float32, ComplexF32)
        for (m, n, k, pad, flag, real_scale, callers) in grid(group, T)
            s = real_scale ? one(real(T)) : one(T)
            cases = [fixture(rng, T, m, n, k, pad, flag, s) for _ in 1:callers]
            methods = [:fast, :control, :direct, :packed]
            if group == "focus"
                append!(methods, [:open, :auto, :packA])
                k == 1 && push!(methods, :ger)
            end
            label = (group, T, m, n, k, pad, flag, typeof(s))
            measure(product!, cases, methods, label, rng)
        end
    end
end

function grid(group, T)
    rows = Tuple{Int, Int, Int, Int, Char, Bool, Int}[]
    if group == "focus"
        for m in (4096, 16384), k in (1, 32), real_scale in (false, true), callers in 1:2
            T <: Real && real_scale && continue
            push!(rows, (m, 16, k, 0, 'C', real_scale, callers))
        end
    elseif group == "width"
        for n in (4, 8, 12, 13, 15, 16, 17, 18, 19, 24, 32, 48, 64), pad in (0, 3)
            push!(rows, (4096, n, 32, pad, 'C', false, 1))
        end
    elseif group == "depth"
        for k in (1,4,8,16,24,32,48,64,96,128), pad in (0,3), flag in ('C','N')
            push!(rows, (4096, 16, k, pad, flag, false, 1))
        end
    elseif group == "held"
        for m in (2039, 8193, 16384), n in (12, 16, 18), k in (16, 32, 48), callers in 1:2
            push!(rows, (m, n, k, 0, 'C', false, callers))
        end
    else
        error("unknown grid")
    end
    return rows
end

include("projection.jl")
include("edge.jl")
include("related.jl")

function study(group, seed)
    rng = Xoshiro(seed)
    println(stderr, (VERSION, Sys.CPU_NAME, BLAS.get_config(), BLAS.get_num_threads(),
                     Threads.nthreads(), group, seed))
    println("group,type,m,n,k,pad,flag,scalar,callers,method,us,p10,ratio,p90,wins,",
            join(("us$i" for i in 1:11), ','))
    @assert Threads.nthreads() >= 2 && BLAS.get_num_threads() == 1
    calibration("warmup")
    calibration("before")
    for part in split(group, ',')
        GC.gc()
        if part == "projection"
            projection_grid(rng)
        elseif part == "related"
            related_grid(rng)
        elseif part == "edge"
            edge_grid(rng)
        else
            product_grid(part, rng)
        end
        calibration(part)
    end
end
if abspath(PROGRAM_FILE) == @__FILE__
    study(ARGS[1], parse(Int, ARGS[2]))
end
