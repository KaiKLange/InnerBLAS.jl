# Suite of level 1 kernels (implementation plan, section 2.4): every n from 0
# to 64, then powers of two from 128 to 2^24, each with 2^k - 1 and 2^k + 1;
# unit stride, stride 2, and a unit-stride view offset by one element. The
# kernels are dot (dotc and dotu for complex types), axpy!, axpby!, scal!,
# copy!, swap!, fill!, asum, iamax, nrm2 and rot!.
#
# A suite file defines `cases(; quick, eltypes)`, the cases to measure. With
# `quick`, only the smallest sizes run, for smoke runs.

function cases(; quick::Bool=false, eltypes=[Float64])
    sizes = quick ? [0, 1, 7, 64] :
            [collect(0:64); [2^k + d for k in 7:24 for d in (-1, 0, 1)]]
    layouts = quick ? [(1, 0), (2, 0)] : [(1, 0), (2, 0), (1, 1)]
    list = Case[]
    for T in eltypes, (stride, offset) in layouts, n in sizes
        dots = T <: Complex ? (DotKernel(true), DotKernel(false)) : (DotKernel(true),)
        for k in dots
            push!(list, Case(k, T, 0, n; stride, offset))
        end
        alpha = T <: Complex ? T(0.7 - 0.3im) : 0.7
        beta = T <: Complex ? T(-0.4 + 1.1im) : -1.3
        push!(list, Case(AxpyKernel(), T, 0, n; stride, offset, alpha))
        push!(list, Case(AxpbyKernel(), T, 0, n; stride, offset, alpha, beta))
        push!(list, Case(ScalKernel(), T, 0, n; stride, offset, alpha))
        push!(list, Case(CopyKernel(), T, 0, n; stride, offset))
        push!(list, Case(SwapKernel(), T, 0, n; stride, offset))
        push!(list, Case(FillKernel(), T, 0, n; stride, offset, alpha))
        push!(list, Case(AsumKernel(), T, 0, n; stride, offset))
        push!(list, Case(IamaxKernel(), T, 0, n; stride, offset))
        push!(list, Case(Nrm2Kernel(), T, 0, n; stride, offset))
        # A rotation with c² + |s|² = 1; complex types take a complex s.
        s = T <: Complex ? T(0.48 - 0.64im) : 0.8
        push!(list, Case(RotKernel(), T, 0, n; stride, offset, alpha=0.6, beta=s))
    end
    return list
end
