using Test, Random, StableRNGs, InnerBLAS
include("guard_pages.jl")
using .GuardPages
const IB = InnerBLAS

function aligned_vector(::Type{T}, n, W) where {T}
    storage = Vector{T}(undef, n + W)
    offset = GC.@preserve storage mod(-Int(UInt(pointer(storage)) ÷ sizeof(T)), W)
    return view(storage, (offset + 1):(offset + n))
end

function check_algorithm(::Type{T}, alg::IB.Vectorized{W,U}) where {T,W,U}
    rng = StableRNG(162)
    base = IB.REALIGN_BYTES ÷ sizeof(T)
    lengths = [collect((base - 1):(base + 2U * W + W + 1)); 3base + 7]
    for n in lengths
        px, py = aligned_vector(T, n + W, W), aligned_vector(T, n + W, W)
        randn!(rng, px)
        randn!(rng, py)
        xc, yc = aligned_vector(T, n, W), aligned_vector(T, n, W)
        for offset in 1:(W - 1)
            x = view(px, (offset + 1):(offset + n))
            y = view(py, (offset + 1):(offset + n))
            copyto!(xc, x)
            copyto!(yc, y)
            @test UInt(pointer(x)) % (W * sizeof(T)) == offset * sizeof(T)
            @test UInt(pointer(y)) % (W * sizeof(T)) == offset * sizeof(T)
            @test UInt(pointer(xc)) % (W * sizeof(T)) == 0
            @test UInt(pointer(yc)) % (W * sizeof(T)) == 0
            for f in (IB.dotc, IB.dotu)
                @test isequal(f(x, y, alg), f(xc, yc, alg))
            end
        end
        # At an end guard, n determines the starting lane offset. Consecutive
        # lengths cover every offset and every tail without readable padding.
        for edge in (:start, :end)
            with_guarded_vector(T, n; edge) do x
                with_guarded_vector(T, n; edge) do y
                    randn!(rng, x)
                    randn!(rng, y)
                    copyto!(xc, x)
                    copyto!(yc, y)
                    for f in (IB.dotc, IB.dotu)
                        @test isequal(f(x, y, alg), f(xc, yc, alg))
                    end
                end
            end
        end
    end
end

@testset "dot: explicit realigned widths, offsets and guard pages" begin
    @test !get_zero_subnormals()
    @test rounding(Float32) == RoundNearest && rounding(Float64) == RoundNearest
    for T in (Float32, Float64)
        default = IB.default_algorithm(IB.dotc, zeros(T, 1), zeros(T, 1))
        algorithms = Any[default, IB.Vectorized{2,1}(), IB.Vectorized{4,3}(),
                         IB.Vectorized{8,1}(), IB.Vectorized{8,5}(),
                         IB.Vectorized{16,2}(), IB.Vectorized{32,2}()]
        for alg in unique(algorithms)
            Base.invokelatest(check_algorithm, T, alg)
        end
    end
end
