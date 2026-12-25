# The time to load the package and the times of the first calls of the
# kernels that read the fields `triangle_orders` and `a_copy` of `BySize`,
# for one element type at order 128 in a fresh process: the rank-k and
# rank-2k products and `gemmt!` on a triangle and `gemm!` with a transposed
# `A`, with `Fast()`, whose code is in the package image, and then with
# `Fast(gemm_profile(T, :avx512))`, whose tiles the first calls compile. One
# line per quantity: label, type, quantity, value. The values are seconds,
# except the bytes of the package image that the process loaded and, after
# the calls, the number of tiles for which the unpacked driver of the
# products on a triangle (`rank_k_blocks!`) has compiled code and the
# number of them with groups of 8 columns.
#
#     julia --project=bench route_fields_first_call.jl LABEL TYPE >> OUT.csv
const START = time_ns()
using InnerBLAS
const LOAD = (time_ns() - START) / 1e9
using Random
const IB = InnerBLAS

# The bytes of the package image of InnerBLAS among the files that the
# process has mapped.
function image_bytes()
    for line in eachline("/proc/self/maps")
        m = match(r"(/\S*/InnerBLAS/\S+\.so)$", line)
        m === nothing || return filesize(m[1])
    end
    return 0
end

# The tile types of the compiled specializations of `rank_k_blocks!`.
function driver_tiles()
    tiles = Set{Any}()
    for m in methods(IB.rank_k_blocks!), s in Base.specializations(m)
        (isdefined(s, :cache) && s.cache.invoke != C_NULL) || continue
        push!(tiles, s.specTypes.parameters[2])
    end
    return tiles
end

function main(label, T)
    row(quantity, value) = println(label, ",", T, ",", quantity, ",", value)
    row("image bytes", image_bytes())
    row("load", LOAD)
    rng = Xoshiro(1)
    n = 128
    R = real(T)
    A, B, C = randn(rng, T, n, n), randn(rng, T, n, n), randn(rng, T, n, n)
    ws = zeros(UInt8, 1 << 23)
    tc = T <: Complex ? 'C' : 'T'
    rk = T <: Complex ? IB.herk! : IB.syrk!
    r2k = T <: Complex ? IB.her2k! : IB.syr2k!
    for (name, alg) in (("fast", IB.Fast()), ("fast avx512", IB.Fast(IB.gemm_profile(T, :avx512))))
        calls = (("rank-k L N", () -> rk('L', 'N', one(R), A, R(0.5), C, ws, alg)),
                 ("rank-k U N", () -> rk('U', 'N', one(R), A, R(0.5), C, ws, alg)),
                 ("rank-k L N without a workspace", () -> rk('L', 'N', one(R), A, R(0.5), C, alg)),
                 ("rank-2k L N", () -> r2k('L', 'N', one(T), A, B, R(0.5), C, ws, alg)),
                 ("gemmt L N $tc", () -> IB.gemmt!('L', 'N', tc, one(T), A, B, T(0.5), C, ws, alg)),
                 ("gemmt L N N", () -> IB.gemmt!('L', 'N', 'N', one(T), A, B, T(0.5), C, ws, alg)),
                 ("rank-k U $tc", () -> rk('U', tc, one(R), A, R(0.5), C, ws, alg)),
                 ("syrk L N on views", () -> IB.syrk!('L', 'N', one(T), view(A, 1:2:n, :), T(0.5),
                                                      view(C, 1:64, 1:64), ws, alg)),
                 ("gemm $tc N", () -> IB.gemm!(tc, 'N', one(T), A, B, T(0.5), C, ws, alg)))
        # The calls are closures of nine types, so that each compiles at its
        # call and not with this function.
        total = 0.0
        for (form, call) in calls
            seconds = @elapsed call()
            startswith(form, "gemm ") || (total += seconds)
            row("$name $form", seconds)
        end
        row("$name total on a triangle", total)
    end
    tiles = driver_tiles()
    row("tiles of the unpacked driver", length(tiles))
    row("tiles of 8 columns of the unpacked driver", count(t -> t.parameters[3] == 8, tiles))
end
main(ARGS[1], getfield(Base, Symbol(ARGS[2])))
