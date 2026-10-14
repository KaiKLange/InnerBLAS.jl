# Run each variant in a fresh process; no repository kernel files are edited.
module PointerExperiment
include("pointers.jl")
end
include("probe.jl")
variant, label = ARGS
variant in ("baseline", "advancing") || error("expected baseline or advancing")
if variant == "advancing"
    @eval IB begin
        @inline function gemm_tile_accumulate(w::Val{W}, r::Val{R}, nr::Val{N}, ku::Val{K},
                                              form::TileProduct, k::Int,
                                              a::ColumnPanel{T}, b::ColumnPanel{T},
                                              rows::Nothing) where {W,R,N,K,T<:Union{Float32,Float64}}
            return Main.PointerExperiment.accumulate(Val(:advancing), w, r, nr, ku, form, k, a, b)
        end
    end
end
for mode in ("default", "two-row")
    output = "product-$(label)-$(mode).toml"
    probe(mode; output)
    path = joinpath(@__DIR__, output)
    record = TOML.parsefile(path)
    record["variant"] = variant
    record["experiment_sha256"] = Dict(f => bytes2hex(sha256(read(joinpath(@__DIR__, f))))
                                       for f in ("pointers.jl", "products.jl", "probe.jl"))
    open(path, "w") do io
        TOML.print(io, record; sorted=true)
    end
end
