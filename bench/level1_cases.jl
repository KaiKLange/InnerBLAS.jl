# Shared Level 1 case construction for the full and bounded grids.
function level1_cases(eltypes, sizes, layouts)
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
