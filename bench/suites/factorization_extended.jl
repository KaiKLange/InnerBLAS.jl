# Suite of the factorization shapes that factorization.jl does not have: the
# LU factorization getrf! and the QR factorization geqrf! (both forms) of
# tall matrices with m/n from 8 to 64 and of wide matrices for geqrf!; the
# call cost of every factorization, inverse and solve of order 1 to 8; and
# the solves potrs! and getrs! with many more right-hand sides than the order.
# The inputs and checks are those of factorization.jl. Run it with the
# backends innerblas and innerblas-fast for the rows of the default and the
# Fast algorithms next to the libraries. Quick runs take one shape of each
# group.
#
# A suite file defines `cases(; quick, eltypes)`, the cases to measure.

function cases(; quick::Bool=false, eltypes=[Float64])
    tall = quick ? [(512, 16)] :
           [(m, n) for n in (8, 16, 32, 64) for m in (8n, 16n, 32n, 64n) if m <= 4096]
    wide = quick ? [(16, 512)] : [(16, 512), (64, 1024)]
    small = quick ? [1, 8] : collect(1:8)
    rhs = quick ? [(16, 512)] : [(8, 256), (16, 1024), (32, 1024), (64, 2048)]
    list = Case[]
    for T in eltypes
        for (m, n) in tall
            push!(list, Case(GetrfKernel(), T, m, n))
            push!(list, Case(GeqrfKernel(), T, m, n))
            push!(list, Case(GeqrfKernel(false), T, m, n))
        end
        for (m, n) in wide
            push!(list, Case(GeqrfKernel(), T, m, n))
            push!(list, Case(GeqrfKernel(false), T, m, n))
        end
        for n in small
            push!(list, Case(PotrfKernel('L'), T, n, n))
            push!(list, Case(GetrfKernel(), T, n, n))
            push!(list, Case(GeqrfKernel(false), T, n, n))
            push!(list, Case(TrtriKernel('L', 'N'), T, n, n))
            push!(list, Case(PotriKernel('L'), T, n, n))
            push!(list, Case(PotrsKernel('L'), T, n, 1))
            push!(list, Case(GetrsKernel('N'), T, n, 1))
        end
        for (n, nrhs) in rhs
            push!(list, Case(PotrsKernel('L'), T, n, nrhs))
            for trans in (T <: Complex ? ('N', 'C') : ('N', 'T'))
                push!(list, Case(GetrsKernel(trans), T, n, nrhs))
            end
        end
    end
    return list
end
