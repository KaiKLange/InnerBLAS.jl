# Bounded comparison grid of the Level 3 products, triangular kernels and
# factorizations; the full grids are in gemm.jl, syrk.jl, symm.jl,
# triangular.jl, trsm.jl and factorization.jl.

function cases(; quick::Bool=false, eltypes=[Float64])
    sq = quick ? [32, 128] : [8, 24, 32, 64, 100, 128, 256, 512, 1024]
    mid = quick ? [32, 128] : [32, 128, 256, 512, 1024]
    list = Case[]
    for T in eltypes
        cx = T <: Complex
        pairs = cx ? (('N', 'N'), ('T', 'N'), ('N', 'T'), ('C', 'N'), ('N', 'C')) :
                (('N', 'N'), ('T', 'N'), ('N', 'T'), ('T', 'T'))
        for (ta, tb) in pairs, n in sq
            push!(list, Case(GemmKernel(ta, tb, n), T, n, n; alpha=1.0, beta=0.5))
        end
        push!(list, Case(GemmKernel('N', 'N', 2048), T, 2048, 2048; alpha=1.0, beta=0.5))
        for (ta, tb) in (('N', 'N'), ('T', 'N')), (L, s) in ((1024, 16), (4096, 8))
            push!(list, Case(GemmKernel(ta, tb, L), T, s, s; alpha=1.0, beta=0.5))
            push!(list, Case(GemmKernel(ta, tb, s), T, L, s; alpha=1.0, beta=0.5))
            push!(list, Case(GemmKernel(ta, tb, s), T, L, L; alpha=1.0, beta=1.0))
        end
        rk = cx ? ((false, 'N'), (true, 'N'), (true, 'C')) : ((false, 'N'), (false, 'T'))
        for (herm, trans) in rk, uplo in ('L', 'U'), n in mid
            push!(list, Case(SyrkKernel(herm, uplo, trans, n), T, n, n; alpha=1.0, beta=0.5))
        end
        for (herm, trans) in rk, n in (64, 512)
            push!(list, Case(Syr2kKernel(herm, 'L', trans, n), T, n, n; alpha=1.0, beta=0.5))
        end
        for n in (64, 512)
            push!(list, Case(GemmtKernel('L', 'N', 'T', n), T, n, n; alpha=1.0, beta=0.5))
        end
        for herm in (cx ? (false, true) : (false,)), side in ('L', 'R'), uplo in ('L', 'U'),
            n in mid
            push!(list, Case(SymmKernel(herm, side, uplo), T, n, n; alpha=1.0, beta=0.5))
        end
        tflags = (('L', 'L', 'N', 'N'), ('L', 'U', 'N', 'N'), ('L', 'L', 'T', 'N'),
                  ('L', 'U', cx ? 'C' : 'T', 'U'), ('R', 'L', 'N', 'N'), ('R', 'U', 'N', 'U'),
                  ('R', 'L', 'T', 'N'), ('R', 'U', cx ? 'C' : 'T', 'N'))
        for f in tflags, n in mid
            push!(list, Case(TrmmKernel(f...), T, n, n; alpha=0.7))
            push!(list, Case(TrsmKernel(f...), T, n, n; alpha=0.7))
        end
        for f in (('L', 'L', 'N', 'N'), ('R', 'U', 'N', 'N')), (m, n) in ((512, 16), (16, 512))
            push!(list, Case(TrsmKernel(f...), T, m, n; alpha=0.7))
        end
        for n in mid
            for uplo in ('L', 'U')
                push!(list, Case(PotrfKernel(uplo), T, n, n))
                push!(list, Case(TrtriKernel(uplo, 'N'), T, n, n))
                push!(list, Case(PotriKernel(uplo), T, n, n))
            end
            push!(list, Case(GetrfKernel(), T, n, n))
            push!(list, Case(GeqrfKernel(), T, n, n))
            push!(list, Case(PotrsKernel('L'), T, n, n))
            push!(list, Case(GetrsKernel('N'), T, n, n))
            push!(list, Case(GetrsKernel('N'), T, n, 1))
        end
    end
    return list
end
