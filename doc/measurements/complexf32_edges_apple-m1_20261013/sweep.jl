using InnerBLAS, LinearAlgebra, Random
const IB = InnerBLAS
BLAS.set_num_threads(1)
const T = ComplexF32
const KBS = isempty(ARGS) ? (2, 8) : ARGS == ["reverse"] ? (8, 2) : error("expected reverse or no argument")
canonical_times(v) = first(KBS) == 2 ? v : reverse(v)
const TILES = unique([t for f in keys(IB.GEMM_TILES) for t in IB.GEMM_TILES[f].complex])
# Alternate candidates through the existing tile timer; allocation/setup is excluded.
for tile in TILES
    bytes, R, NR, KU = tile
    W = bytes ÷ sizeof(real(T))
    for (kind, measured) in (("full", tile), ("edge8", (min(bytes, 32), 1, NR, KU)),
                             ("edge4", (16, 1, NR, KU)))
        cases = [IB.TileCase(T, measured, kb) for kb in KBS]
        for pass in 1:3
            times = canonical_times(IB.fastest_cases(cases, 9))
            println("tile\t", join(tile, ','), '\t', kind, '\t', pass, '\t',
                    times[1], '\t', times[2], '\t', times[2] / times[1])
            flush(stdout)
        end
    end
end

struct ProductCase{F}
    call::F
    reps::Int
end
function product_case(tile, kb, m, n, k)
    bytes, R, NR, KU = tile
    W = bytes ÷ sizeof(real(T))
    alg = IB.Unpacked{W,R,NR,KU,kb}()
    rng = Xoshiro(932)
    A, B = randn(rng, T, k, m), randn(rng, T, k, n)
    C = fill(T(NaN), m, n)
    alpha, beta = 0.75f0, 0.0f0
    expected = IB.gemm!(alpha, transpose(A), B, beta, similar(C), IB.Reference())
    a = transpose(A)
    f() = IB.gemm!(alpha, a, B, beta, C, alg)
    f()
    @assert reinterpret(UInt8, vec(C)) == reinterpret(UInt8, vec(expected))
    @assert @allocated(f()) == 0
    once = @elapsed f()
    return ProductCase(f, clamp(ceil(Int, 2e-4 / max(once, 1e-9)), 5, 1000))
end
function seconds(case::ProductCase)
    elapsed = @elapsed for _ in 1:case.reps
        case.call()
    end
    return elapsed / case.reps
end
for tile in TILES
    bytes, R, NR, KU = tile
    W = bytes ÷ sizeof(real(T))
    shapes = unique([(R * W, NR), (W, NR), (W - 1, NR),
                     (R * W + W - 1, NR), (R * W + W - 1, NR + 1),
                     (W - 1, 1)])
    for k in (17, 256), (m, n) in shapes
        cases = [product_case(tile, kb, m, n, k) for kb in KBS]
        for pass in 1:3
            best = fill(Inf, 2)
            for round in 1:9, j in 1:2
                i = mod1(j + round + pass, 2)
                best[i] = min(best[i], seconds(cases[i]))
            end
            best = canonical_times(best)
            println("product\t", join(tile, ','), '\t', m, '\t', n, '\t', k,
                    '\t', pass, '\t', best[1], '\t', best[2], '\t', best[2] / best[1])
            flush(stdout)
        end
    end
end
