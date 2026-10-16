# The outputs of gemm!, syrk!, herk! and trsm! on seeded inputs, as hashes,
# for the comparison of two trees: run `julia --project=. level3_values.jl OUT`
# in each tree and compare the two files.
using InnerBLAS, LinearAlgebra, Random
const IB = InnerBLAS
rng = MersenneTwister(11)
out = open(ARGS[1], "w")
h(A) = string(hash(reinterpret(UInt8, vec(copy(A)))), base=16)
for T in (Float32, Float64, ComplexF32, ComplexF64),
    (m, n, k) in ((7, 5, 3), (33, 40, 70), (200, 150, 300), (65, 129, 257))
    A = T.(randn(rng, m, k))
    B = T.(randn(rng, k, n))
    C = T.(randn(rng, m, n))
    α, β = T(0.75), T(-0.5)
    ws = zeros(UInt8, IB.gemm_workspace_size(T, m, n, k))
    for ta in ('N', 'T', 'C'), tb in ('N', 'T', 'C'), βs in (β, zero(T))
        Ak = ta == 'N' ? A : permutedims(A)
        Bk = tb == 'N' ? B : permutedims(B)
        println(out, "gemm ", T, " ", (m, n, k), ta, tb, " ", βs, " ",
                h(IB.gemm!(ta, tb, α, Ak, Bk, βs, copy(C), ws)), " ",
                h(IB.gemm!(ta, tb, α, Ak, Bk, βs, copy(C))))
    end
    Cs = T.(randn(rng, n, n))
    As = T.(randn(rng, n, k))
    wsk = zeros(UInt8, IB.syrk_workspace_size(T, n, k))
    for uplo in ('U', 'L')
        println(out, "syrk ", T, " ", (n, k), uplo, " ", h(IB.syrk!(uplo, 'N', α, As, β, copy(Cs), wsk)),
                " ", h(IB.syrk!(uplo, 'T', α, permutedims(As), β, copy(Cs))))
        println(out, "herk ", T, " ", (n, k), uplo, " ",
                h(IB.herk!(uplo, 'N', real(α), As, real(β), copy(Cs), wsk)))
        Tri = uplo == 'U' ? UpperTriangular : LowerTriangular
        At = Matrix(Tri(T.(randn(rng, m, m)) + m * I))
        Bt = T.(randn(rng, m, n))
        wt = zeros(UInt8, IB.trsm_workspace_size(T, 'L', m, n))
        At2 = Matrix(Tri(T.(randn(rng, n, n)) + n * I))
        wr = zeros(UInt8, IB.trsm_workspace_size(T, 'R', m, n))
        for tr in ('N', 'T', 'C'), diag in ('N', 'U')
            println(out, "trsm ", T, " ", (m, n), uplo, tr, diag, " ",
                    h(IB.trsm!('L', uplo, tr, diag, α, At, copy(Bt), wt)), " ",
                    h(IB.trsm!('L', uplo, tr, diag, α, At, copy(Bt))), " ",
                    h(IB.trsm!('R', uplo, tr, diag, α, At2, copy(Bt), wr)), " ",
                    h(IB.trsm!('R', uplo, tr, diag, α, At2, copy(Bt))))
        end
    end
end
close(out)
