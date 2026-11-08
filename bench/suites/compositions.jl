# Suite of the compositions of Level 3 kernels: the congruences sycong! (and
# for complex types hecong!) with each orientation, `C = α op(U) A op(U)ᴴ +
# β C` with A of order m and C of order n, against the composition of the
# libraries with symm or hemm and gemmt; the cross-basis product gemm3!,
# `C = α op(V) A op(U) + β C`, in both orders against two gemm calls;
# the reductions sygst! (hegst! for complex types) of both kinds against
# LAPACK's sygst/hegst; the weighted products gemmw!, syrkw! and herkw!
# against a scaling and gemm or gemmt; and the inverse congruence pocong!
# against trsm and syrk or herk. The shapes are
# square, a few columns of a large A (n much smaller than m), and the small
# orders where the Fast routes differ. The InnerBLAS backends pass the
# workspace of their algorithm; run with innerblas, innerblas-fast and the
# libraries.
#
# A suite file defines `cases(; quick, eltypes)`, the cases to measure.

function cases(; quick::Bool=false, eltypes=[Float64])
    congruences = quick ? [(32, 32), (256, 16)] :
                  [(8, 8), (16, 16), (32, 32), (64, 64), (128, 128), (256, 256), (512, 512),
                   (256, 16), (512, 32), (32, 256)]
    orders = quick ? [32, 128] : [8, 16, 32, 64, 96, 128, 256, 512]
    # (m, p, q, n) of gemm3!: square, a change of basis to fewer columns,
    # and a projection of a large A onto a few rows and columns.
    products = quick ? [(64, 64, 64, 64), (16, 256, 256, 16)] :
               [(16, 16, 16, 16), (64, 64, 64, 64), (256, 256, 256, 256),
                (256, 256, 256, 32), (16, 256, 256, 16), (32, 512, 512, 32)]
    # gemmw! (m, n, k) and syrkw!/herkw! (n, k): square, few columns of many
    # weighted rows (least squares), and a long sum (quadrature).
    weighted = quick ? [(64, 64, 64), (16, 16, 512)] :
               [(16, 16, 16), (64, 64, 64), (256, 256, 256), (32, 32, 1024), (256, 16, 256)]
    rank = quick ? [(64, 64), (16, 512)] : [(16, 16), (64, 64), (256, 256), (32, 1024)]
    # pocong! (m, n): the Schur complement C - Uᴴ A⁻¹ U of a square and of a
    # large A with few columns.
    inverse = quick ? [(64, 64), (256, 16)] :
              [(16, 16), (64, 64), (256, 256), (256, 16), (512, 32)]
    list = Case[]
    for T in eltypes
        forms = T <: Complex ? ((false, 'N'), (false, 'T'), (true, 'N'), (true, 'C')) :
                ((false, 'N'), (false, 'T'))
        for (herm, trans) in forms, (m, n) in congruences
            push!(list, Case(CongruenceCaseKernel(herm, trans), T, m, n; alpha=0.75,
                             beta=0.5))
        end
        tv = T <: Complex ? 'C' : 'T'
        for (m, p, q, n) in products, (transV, transU) in (('N', 'N'), (tv, 'N')),
            order in ('L', 'R')

            push!(list, Case(Gemm3CaseKernel(order, transV, transU, p, q), T, m, n;
                             alpha=0.75, beta=0.5))
        end
        for itype in (1, 2), n in orders
            push!(list, Case(GeneralizedCaseKernel(itype), T, n, n))
        end
        for (m, n, k) in weighted, transA in ('N', T <: Complex ? 'C' : 'T')
            push!(list, Case(WeightedCaseKernel(false, false, transA, k), T, m, n;
                             alpha=0.75, beta=0.5))
        end
        for herm in (T <: Complex ? (false, true) : (false,)), (n, k) in rank
            push!(list, Case(WeightedCaseKernel(true, herm, 'N', k), T, n, n; alpha=0.75,
                             beta=0.5))
        end
        for (m, n) in inverse
            push!(list, Case(PocongCaseKernel(), T, m, n; alpha=-1.0, beta=1.0))
        end
    end
    return list
end
