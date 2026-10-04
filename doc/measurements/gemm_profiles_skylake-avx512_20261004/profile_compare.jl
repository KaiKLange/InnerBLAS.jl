# The profiles of `gemm!` against the machine-independent default. With the
# argument `compare`: for each BLAS type, `C = A*B + 0.5*C` on square matrices,
# timed with the default `Unpacked`, with `Packed` of the default tile and the
# block sizes of the profiles, and with the unpacked and packed algorithms of
# `gemm_profile(T, :avx512)`, the minimum over 2 Chairmarks runs of 0.3 s; and
# the time of the first call with each algorithm of the profile in this
# process, which compiles it, against the second. With the argument `choose`:
# the choice of `measure_gemm_profile` for each type and the time per
# multiply-add of every tile, and the time of the measurement, first and
# second call.
#
# Usage, from the repository root:
#   taskset -c 6 julia --project=bench <this file> compare
#   taskset -c 6 julia --project=bench <this file> choose
#   taskset -c 6 julia -C haswell --compiled-modules=no --project=bench <this file> choose

using Chairmarks, InnerBLAS, Random
const IB = InnerBLAS

const TYPES = (Float64, Float32, ComplexF64, ComplexF32)
const SIZES = [16, 64, 256, 1024]

seconds(f) = (f(); minimum((@b f() seconds = 0.3).time for _ in 1:2))
fmt(t) = t < 1e-3 ? "$(round(t * 1e6; sigdigits=3)) µs" : "$(round(t * 1e3; sigdigits=3)) ms"

function compare(::Type{T}) where {T}
    p = IB.gemm_profile(T, :avx512)
    default = IB.default_algorithm(IB.gemm!, T[;;], T[;;], T[;;])
    W, R, NR, KU = typeof(default).parameters
    packed_default = IB.Packed{W,R,NR,KU}(IB.profile_algorithms(T, (W * sizeof(real(T)), R,
                                                                    NR, KU))[2].mc,
                                          IB.PROFILE_KC, 2048)
    rng = Xoshiro(1)
    # The first call of each algorithm of the profile compiles it.
    A, B, C = randn(rng, T, 64, 64), randn(rng, T, 64, 64), randn(rng, T, 64, 64)
    ws = zeros(UInt8, IB.gemm_workspace_size(T, 64, 64, 64, p.packed))
    for (name, f) in (("unpacked", () -> IB.gemm!('N', 'N', one(T), A, B, T(0.5), C,
                                                  p.unpacked)),
                      ("packed", () -> IB.gemm!('N', 'N', one(T), A, B, T(0.5), C, ws,
                                                p.packed)))
        first = @elapsed f()
        second = @elapsed f()
        println("$T first call of the $name profile algorithm: $(fmt(first)), second ",
                "$(fmt(second))")
    end
    for n in SIZES
        A, B, C = randn(rng, T, n, n), randn(rng, T, n, n), randn(rng, T, n, n)
        cases = Any[("default", default, nothing), ("profile unpacked", p.unpacked, nothing)]
        for alg in (packed_default, p.packed)
            push!(cases, (alg === p.packed ? "profile packed" : "default tile packed", alg,
                          zeros(UInt8, IB.gemm_workspace_size(T, n, n, n, alg))))
        end
        flops = (T <: Complex ? 8 : 2) * n^3
        line = ["$T n = $n:"]
        for (name, alg, w) in cases
            t = w === nothing ? seconds(() -> IB.gemm!('N', 'N', one(T), A, B, T(0.5), C, alg)) :
                seconds(() -> IB.gemm!('N', 'N', one(T), A, B, T(0.5), C, w, alg))
            push!(line, "$name $(fmt(t)) ($(round(flops / t / 1e9; sigdigits=3)) GF/s)")
        end
        println(join(line, "  "))
    end
end

function choose(::Type{T}) where {T}
    first = @elapsed (p, s) = IB.measure_gemm_profile(T)
    second = @elapsed IB.measure_gemm_profile(T)
    println("$T chooses $(p.unpacked); measurement $(round(first; digits=2)) s first, ",
            "$(round(second; digits=3)) s second")
    for (alg, t) in s
        println("    $alg: $(round(t * 1e12; digits=1)) ps per multiply-add")
    end
end

mode = ARGS[1]
for T in TYPES
    mode == "compare" ? compare(T) : choose(T)
end
