# Suite of the compositions of Level 3 kernels: the congruences sycong! (and
# for complex types hecong!) with each orientation, `C = α op(U) A op(U)ᴴ +
# β C` with A of order m and C of order n, against the composition of the
# libraries with symm or hemm and gemmt; and the reductions sygst! (hegst! for
# complex types) of both kinds against LAPACK's sygst/hegst. The shapes are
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
    list = Case[]
    for T in eltypes
        forms = T <: Complex ? ((false, 'N'), (false, 'T'), (true, 'N'), (true, 'C')) :
                ((false, 'N'), (false, 'T'))
        for (herm, trans) in forms, (m, n) in congruences
            push!(list, Case(CongruenceCaseKernel(herm, trans), T, m, n; alpha=0.75,
                             beta=0.5))
        end
        for itype in (1, 2), n in orders
            push!(list, Case(GeneralizedCaseKernel(itype), T, n, n))
        end
    end
    return list
end
