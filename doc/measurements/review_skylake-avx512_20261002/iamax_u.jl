using InnerBLAS, Chairmarks, Printf
const IB = InnerBLAS
for T in (Float64, ComplexF64), n in (1000, 16384, 65536)
    x = rand(T, n); x[end ÷ 2] = T(3)
    r = [n * sizeof(T) / minimum(@be IB.iamax($x, $(IB.Vectorized{8,U}())) seconds=0.2).time / 1e9 for U in (2, 3, 4)]
    @printf("%-10s n=%6d  U=2 %6.1f  U=3 %6.1f  U=4 %6.1f GB/s\n", T, n, r...)
end
