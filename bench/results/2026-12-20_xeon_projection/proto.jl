# The tall Float64 update of src/level3/gemm/tall_update.jl with the vector
# width W, R row vectors and NC columns per group as parameters. The source
# kernel is W=2, R=5, NC=4. Each element keeps one fused sum from zero over
# the inner steps, so every shape gives the bits of the default schedule.
include(joinpath(@__DIR__, "..", "2026-12-19_m1_projection", "study.jl"))
# As in the December 20 study: the explicit default schedule is the control.
function update!(x, method)
    if method == :bysize
        IB.gemm!('N', x.flag, -1.0, x.A, x.B, 1.0, x.C, x.ws, x.g)
    else
        product!(x, method)
    end
    return nothing
end
using SIMD

@inline function proto_tile!(::Val{W}, ::Val{R}, ::Val{NC}, a, b, c, k, scratch) where {W,R,NC}
    V = Vec{W,Float64}
    sums = IB.tile_zeros(Val(W), Val(R), Val(NC), Float64)
    for p in 1:k
        x = ntuple(@inline(r -> vload(V, pointer(a, (r - 1) * W + 1, p))), Val(R))
        if scratch !== nothing
            for r in 1:R
                vstore(x[r], pointer(scratch, (r - 1) * W + 1, p))
            end
        end
        prev = sums
        sums = ntuple(@inline(j -> IB.gemm_tile_column(prev[j], x, V(b[p, j]))), Val(NC))
    end
    IB.gemm_tile_store!(Val(W), Val(R), Val(NC), -1.0, 1.0, c, sums, nothing)
    return nothing
end

@noinline function proto_update!(::Val{W}, ::Val{R}, ::Val{NC}, a, b, c, m, k, scratch) where {W,R,NC}
    rows = W * R
    i = 1
    while i <= m - rows + 1
        cp = IB.panel_at(c, i, 1)
        proto_tile!(Val(W), Val(R), Val(NC), IB.panel_at(a, i, 1), b, cp, k, scratch)
        for j in (NC + 1):NC:16
            proto_tile!(Val(W), Val(R), Val(NC), scratch, IB.panel_at(b, 1, j),
                        IB.panel_at(cp, 1, j), k, nothing)
        end
        i += rows
    end
    for j in 1:16, r in i:m
        s = 0.0
        for p in 1:k
            s = fma(a[r, p], b[p, j], s)
        end
        y = IB.tile_column(c, j)
        y[r] -= s
    end
    return nothing
end

function proto!(x, ::Val{W}, ::Val{R}, ::Val{NC}) where {W,R,NC}
    (; A, B, C, ws) = x
    m, k = size(A)
    GC.@preserve A B C ws begin
        a = IB.ColumnPanel{Float64}(IB.first_address(A), stride(A, 2))
        b = IB.RowPanel{Float64}(IB.first_address(B), stride(B, 2))
        c = IB.ColumnPanel{Float64}(IB.first_address(C), stride(C, 2))
        scratch = IB.ColumnPanel{Float64}(Ptr{Float64}(first(IB.workspace_buffers(ws))), W * R)
        proto_update!(Val(W), Val(R), Val(NC), a, b, c, m, k, scratch)
    end
    return nothing
end

# Four output columns per step with vectors of W lanes: the rank-one stream.
@noinline function proto_rank_one!(::Val{W}, a, b, c, m) where {W}
    V = Vec{W,Float64}
    for j in 1:4:16
        bs = ntuple(g -> V(b[1, j + g - 1]), Val(4))
        ys = ntuple(g -> IB.tile_column(c, j + g - 1), Val(4))
        for i in 1:W:(m - W + 1)
            x = vload(V, pointer(a, i, 1))
            cs = map(y -> vload(V, pointer(y, i)), ys)
            for g in 1:4
                vstore(cs[g] - fma(x, bs[g], zero(V)), pointer(ys[g], i))
            end
        end
        for g in 1:4, i in (m - m % W + 1):m
            ys[g][i] -= fma(a[i, 1], bs[g][1], 0.0)
        end
    end
    return nothing
end

function proto_call!(x, method)
    if method === :w2r5c4
        proto!(x, Val(2), Val(5), Val(4))
    elseif method === :w4r5c4
        proto!(x, Val(4), Val(5), Val(4))
    elseif method === :w8r2c4
        proto!(x, Val(8), Val(2), Val(4))
    elseif method === :w8r3c4
        proto!(x, Val(8), Val(3), Val(4))
    elseif method === :w8r5c4
        proto!(x, Val(8), Val(5), Val(4))
    elseif method === :w8r2c8
        proto!(x, Val(8), Val(2), Val(8))
    elseif method === :w8r3c8
        proto!(x, Val(8), Val(3), Val(8))
    elseif method === :w8r1c16
        proto!(x, Val(8), Val(1), Val(16))
    elseif method === :w4r3c8
        proto!(x, Val(4), Val(3), Val(8))
    elseif method in (:one4, :one8)
        (; A, B, C) = x
        GC.@preserve A B C begin
            a = IB.ColumnPanel{Float64}(IB.first_address(A), stride(A, 2))
            b = IB.RowPanel{Float64}(IB.first_address(B), stride(B, 2))
            c = IB.ColumnPanel{Float64}(IB.first_address(C), stride(C, 2))
            method == :one4 ? proto_rank_one!(Val(4), a, b, c, size(A, 1)) :
                              proto_rank_one!(Val(8), a, b, c, size(A, 1))
        end
    else
        update!(x, method)
    end
    return nothing
end

function proto_study(seed)
    rng = Xoshiro(seed)
    println(stderr, (VERSION, Sys.CPU_NAME, BLAS.get_config(), BLAS.get_num_threads(),
                     Threads.nthreads(), "proto", seed))
    println("group,type,m,n,k,pad,flag,scalar,callers,method,us,p10,ratio,p90,wins,",
            join(("us$i" for i in 1:11), ','))
    calibration("warmup")
    for callers in (isodd(seed) ? (1, 2) : (2, 1))
        calibration("before$callers")
        for m in (4096, 8192, 16384, 24576), k in (1, 24, 32, 48), pad in (0, 3)
            cases = [fixture(rng, Float64, m, 16, k, pad, 'C', 1.0) for _ in 1:callers]
            protos = k == 1 ? [:one4, :one8] :
                     [:w2r5c4, :w4r5c4, :w8r2c4, :w8r3c4, :w8r5c4, :w8r2c8, :w8r3c8, :w8r1c16, :w4r3c8]
            for x in cases
                copyto!(x.C, x.initial)
                update!(x, :bysize)
                ref = copy(x.C)
                for method in protos
                    copyto!(x.C, x.initial)
                    proto_call!(x, method)
                    @assert isequal(x.C, ref) (m, k, pad, method)
                end
            end
            measure(proto_call!, cases, [:fast, :control, :open, protos...],
                    ("proto", Float64, m, 16, k, pad, 'C', Float64), rng)
        end
        calibration("after$callers")
    end
end
proto_study(parse(Int, ARGS[2]))
