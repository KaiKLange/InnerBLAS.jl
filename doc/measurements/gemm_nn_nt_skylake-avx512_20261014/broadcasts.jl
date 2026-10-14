# Compare broadcast scheduling with identical NN data and arithmetic.
include("pointers.jl")
@inline function scheduled_step(::Val{:preload}, ::Val{W}, ::Val{R}, ::Val{N}, accs, a, b, p) where {W,R,N}
    V = IB.Vec{W,IB.tile_eltype(typeof(a))}
    bs = ntuple(@inline(j -> V(b[p, j])), Val(N))
    av = ntuple(@inline(i -> IB.panel_column(V, a, (i - 1) * W + 1, p, nothing)), Val(R))
    return ntuple(@inline(j -> IB.gemm_tile_column(accs[j], av, bs[j])), Val(N))
end
@generated function scheduled_step(::Val{:rowfirst}, ::Val{W}, ::Val{R}, ::Val{N}, accs, a, b, p) where {W,R,N}
    steps = [:(accs = scheduled_row(accs, IB.panel_column(V, a, $((i - 1) * W + 1), p, nothing), b, p, $i, Val($N))) for i in 1:R]
    return quote
        $(Expr(:meta, :inline))
        V = IB.Vec{$W,IB.tile_eltype(typeof(a))}
        $(steps...)
        return accs
    end
end
@inline function scheduled_row(accs, av::V, b, p, i, ::Val{N}) where {V,N}
    return ntuple(@inline(j -> IB.tuple_replace(accs[j], IB.fma(av, V(b[p, j]), accs[j][i]), i)), Val(N))
end
@noinline function scheduled!(mode::Val{M}, ::IB.RegisterTile{W,R,N,K}, A, B, C) where {M,W,R,N,K}
    T = eltype(A)
    GC.@preserve A B C begin
        a = IB.ColumnPanel{T}(pointer(A), stride(A, 2))
        b = IB.ColumnPanel{T}(pointer(B), stride(B, 2))
        c = IB.ColumnPanel{T}(pointer(C), stride(C, 2))
        if M == :baseline
            sums = IB.step_accumulate(Val(W), Val(R), Val(N), Val(K), IB.TileProduct{false,false,false}(), size(A, 2), a, b, nothing)
        else
            sums = IB.tile_zeros(Val(W), Val(R), Val(N), T)
            k, p = size(A, 2), 1
            while p + K - 1 <= k
                for q in 0:(K - 1)
                    sums = scheduled_step(mode, Val(W), Val(R), Val(N), sums, a, b, p + q)
                end
                p += K
            end
            while p <= k
                sums = scheduled_step(mode, Val(W), Val(R), Val(N), sums, a, b, p)
                p += 1
            end
        end
        IB.gemm_tile_store!(Val(W), Val(R), Val(N), one(T), zero(T), c, sums, nothing)
    end
    return C
end
schedule_allocated(args...) = @allocated scheduled!(args...)
function schedule_time(args...)
    trial = Chairmarks.benchmark(() -> scheduled!(args...); seconds=0.04)
    return median(s.time for s in trial.samples)
end
function broadcasts()
    rng, rows, checks = StableRNG(921), Dict{String,Any}[], 0
    before = load_snapshot()
    for T in (Float32, Float64), R in (1, 2), K in (1, 2)
        W, N = 64 ÷ sizeof(T), 6 ÷ R
        tile = IB.RegisterTile{W,R,N,K}()
        for k in (0, 1, 3, 64, 127)
            A, B, C = randn(rng, T, R * W, k), randn(rng, T, k, N), zeros(T, R * W, N)
            expected = IB.gemm!('N', 'N', one(T), A, B, zero(T), similar(C), IB.Reference())
            modes = (:baseline, :preload, :rowfirst)
            for m in modes
                scheduled!(Val(m), tile, A, B, C)
                @assert isequal(C, expected)
                bytes = schedule_allocated(Val(m), tile, A, B, C)
                @assert bytes == 0 (T, R, K, k, m, bytes)
                checks += 1
            end
            k < 64 && continue
            times = Dict(m => Float64[] for m in modes)
            for rep in 1:8
                for m in (isodd(rep) ? modes : reverse(modes))
                    push!(times[m], schedule_time(Val(m), tile, A, B, C))
                end
            end
            push!(rows, Dict("type"=>string(T), "R"=>R, "NR"=>N, "KU"=>K, "k"=>k,
                "seconds"=>Dict(string(m)=>times[m] for m in modes),
                "preload_ratio"=>median(times[:preload] ./ times[:baseline]),
                "rowfirst_ratio"=>median(times[:rowfirst] ./ times[:baseline])))
            if k == 64
                for m in modes
                    open(joinpath(@__DIR__, "broadcast-$(T)-R$(R)-K$(K)-$(m).s"), "w") do io
                        code_native(io, scheduled!, Tuple{typeof(Val(m)),typeof(tile),typeof(A),typeof(B),typeof(C)};
                                    debuginfo=:none, binary=false)
                    end
                end
            end
        end
    end
    open(joinpath(@__DIR__, "broadcasts.toml"), "w") do io
        TOML.print(io, Dict("julia"=>string(VERSION), "cpu"=>Sys.CPU_NAME,
            "threads"=>Threads.nthreads(), "load_before"=>before, "load_after"=>load_snapshot(),
            "checks"=>checks, "rows"=>rows,
            "source_sha256"=>Dict(f=>bytes2hex(sha256(read(joinpath(ROOT, f)))) for f in
                ("src/level3/gemm/tile.jl", "src/arithmetic.jl")),
            "experiment_sha256"=>Dict(f=>bytes2hex(sha256(read(joinpath(@__DIR__, f)))) for f in
                ("pointers.jl", "broadcasts.jl"))); sorted=true)
    end
    println(checks, " implementation cases passed; 16 timed cases")
end
abspath(PROGRAM_FILE) == @__FILE__() && broadcasts()
