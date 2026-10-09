# The specializations of the tiles of `gemm!` that a process holds after one
# call of `trsm!` with the algorithm of the profile of AVX-512 in Float32,
# with the code instances that the call compiled or the package image holds.
# From the root of a clone at the commit to measure:
#
#     julia --project=bench doc/measurements/first_calls_skylake-avx512_20261009/specializations.jl

using InnerBLAS, LinearAlgebra
const IB = InnerBLAS

let T = Float32, n = 64
    A = randn(T, n, n)
    IB.trsm!('R', 'L', 'N', 'N', T(0.5), tril(A) + n * I, randn(T, n, n),
             zeros(UInt8, 1 << 22), IB.gemm_profile(T, :avx512).trsm)
end

for f in (IB.gemm_tile!, IB.gemm_tile_edge!, IB.gemm_tile_lanes!, IB.gemm_tile_store!,
          IB.trsm_tile_left!, IB.trsm_tile_right!)
    count = 0
    for m in methods(f), s in Base.specializations(m)
        s === nothing && continue
        ci = isdefined(s, :cache) ? s.cache : nothing
        while ci !== nothing
            if ci.max_world == typemax(UInt) && (ci.invoke !== C_NULL || isdefined(ci, :inferred))
                count += 1
                break
            end
            ci = isdefined(ci, :next) ? ci.next : nothing
        end
    end
    println(rpad(nameof(f), 20), count)
end
