using InnerBLAS, Chairmarks, Printf
const IB = InnerBLAS
for T in (Float64, ComplexF64), n in (8, 32, 1000, 50000)
    x = rand(T, n); y = rand(T, n)
    @printf("%-10s n=%6d dot %7.1f ns asum %7.1f ns nrm2 %7.1f ns\n", T, n, minimum(@be IB.dot($x, $y) seconds=0.2).time*1e9, minimum(@be IB.asum($x) seconds=0.2).time*1e9, minimum(@be IB.nrm2($x) seconds=0.2).time*1e9)
end
