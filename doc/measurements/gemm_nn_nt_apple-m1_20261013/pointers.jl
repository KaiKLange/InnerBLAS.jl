# Explicit B column pointers, with unchanged NN data and arithmetic.
using InnerBLAS, Chairmarks, StableRNGs, Random, Statistics, TOML, SHA, Dates
using InteractiveUtils: code_native
const IB = InnerBLAS
const ROOT = normpath(joinpath(@__DIR__, "..", "..", ".."))
include(joinpath(ROOT, "bench", "machine.jl"))
struct Columns{N,T}
    ptrs::NTuple{N,Ptr{T}}
    offset::Int
end
@inline Base.getindex(b::Columns, p::Int, j::Int) = unsafe_load(b.ptrs[j], p - b.offset)
@inline advance(b::Columns{N,T}, k) where {N,T} =
    Columns(ntuple(j -> b.ptrs[j] + k * sizeof(T), Val(N)), b.offset + k)

@inline function accumulate(::Val{mode}, w, r, nr::Val{N}, ku::Val{K}, form, k, a, b) where {mode,N,K}
    mode == :baseline && return IB.step_accumulate(w, r, nr, ku, form, k, a, b, nothing)
    cols = Columns(ntuple(j -> pointer(b, 1, j), Val(N)), 0)
    mode == :indexed && return IB.step_accumulate(w, r, nr, ku, form, k, a, cols, nothing)
    accs = IB.tile_zeros(w, r, nr, IB.tile_eltype(typeof(a)))
    p = 1
    while p + K - 1 <= k
        for q in 0:(K - 1)
            accs = IB.gemm_tile_step(w, r, nr, form, accs, a, cols, p + q, nothing)
        end
        cols = advance(cols, K)
        p += K
    end
    while p <= k
        accs = IB.gemm_tile_step(w, r, nr, form, accs, a, cols, p, nothing)
        cols = advance(cols, 1)
        p += 1
    end
    return accs
end
@noinline function tile!(mode, ::IB.RegisterTile{W,R,N,K}, A, B, C) where {W,R,N,K}
    T = eltype(A)
    GC.@preserve A B C begin
        a = IB.ColumnPanel{T}(pointer(A), stride(A, 2))
        b = IB.ColumnPanel{T}(pointer(B), stride(B, 2))
        c = IB.ColumnPanel{T}(pointer(C), stride(C, 2))
        sums = accumulate(mode, Val(W), Val(R), Val(N), Val(K), IB.TileProduct{false,false,false}(), size(A, 2), a, b)
        IB.gemm_tile_store!(Val(W), Val(R), Val(N), one(T), zero(T), c, sums, nothing)
    end
    return C
end
allocated(args...) = @allocated tile!(args...)
function elapsed(args...)
    trial = Chairmarks.benchmark(() -> tile!(args...); seconds=0.015)
    return median(s.time for s in trial.samples)
end
function probe()
    rng = StableRNG(918)
    rows = Dict{String,Any}[]
    before = load_snapshot()
    for T in (Float32, Float64), shape in (:default, :two_row)
        W = 64 ÷ sizeof(T)
        R, N, K = shape == :default ? (1, 6, 1) : (2, 3, 2)
        tile = IB.RegisterTile{W,R,N,K}()
        for k in (1, 3, 8, 31, 64, 127), pad in (0, 1)
            A = randn(rng, T, R * W, k)
            owner = randn(rng, T, k + pad, N)
            B = view(owner, 1:k, :)
            C = zeros(T, R * W, N)
            expected = IB.gemm!('N', 'N', one(T), A, B, zero(T), similar(C), IB.Reference())
            modes = (:baseline, :indexed, :advancing)
            times = Dict(m => Float64[] for m in modes)
            for m in modes
                tile!(Val(m), tile, A, B, C)
                @assert isequal(C, expected)
                @assert allocated(Val(m), tile, A, B, C) == 0
            end
            for rep in 1:6
                for m in (isodd(rep) ? modes : reverse(modes))
                    push!(times[m], elapsed(Val(m), tile, A, B, C))
                end
            end
            push!(rows, Dict("type"=>string(T), "shape"=>string(shape), "k"=>k, "padding"=>pad,
                "seconds"=>Dict(string(m)=>times[m] for m in modes),
                "indexed_ratio"=>median(times[:indexed] ./ times[:baseline]),
                "advancing_ratio"=>median(times[:advancing] ./ times[:baseline])))
            if k == 64 && pad == 0
                for m in modes
                    open(joinpath(@__DIR__, "native-$(T)-$(shape)-$(m).s"), "w") do io
                        code_native(io, tile!, Tuple{typeof(Val(m)),typeof(tile),typeof(A),typeof(B),typeof(C)};
                                    debuginfo=:none, binary=false)
                    end
                end
            end
        end
    end
    open(joinpath(@__DIR__, "pointers.toml"), "w") do io
        TOML.print(io, Dict("julia"=>string(VERSION), "cpu"=>Sys.CPU_NAME,
            "load_before"=>before, "load_after"=>load_snapshot(), "rows"=>rows,
            "tile_sha256"=>bytes2hex(sha256(read(joinpath(ROOT, "src/level3/gemm/tile.jl"))))); sorted=true)
    end
    println("48 cases, three implementations: bitwise reference and zero-allocation checks passed")
end
abspath(PROGRAM_FILE) == @__FILE__() && probe()
