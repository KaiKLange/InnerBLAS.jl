# Shared full and bounded Level 2 grids.
function level2_cases(eltypes, square, tall; triangular_layouts=((1, 0), (2, 1)))
    list = Case[]
    for T in eltypes
        flags = T <: Complex ? ('N', 'T', 'C') : ('N', 'T')
        for trans in flags, beta in (0.0, 1.0, -1.3)
            k = GemvKernel(trans)
            for n in square
                push!(list, Case(k, T, n, n; alpha=0.7, beta))
            end
            # The stored matrix is m × n; op(A) is n × m when transposed.
            for (m, n) in tall
                dims = trans == 'N' ? (m, n) : (n, m)
                push!(list, Case(k, T, dims...; alpha=0.7, beta))
            end
        end
        for (m, n) in [[(n, n) for n in square]; tall]
            push!(list, Case(GerKernel(false), T, m, n; alpha=0.7))
            if T <: Complex
                push!(list, Case(GerKernel(true), T, m, n; alpha=0.7))
            end
        end
        for n in square, uplo in ('U', 'L'), beta in (0.0, -1.3)
            push!(list, Case(SymvKernel(false, uplo), T, n, n; alpha=0.7, beta))
            T <: Complex && push!(list, Case(SymvKernel(true, uplo), T, n, n; alpha=0.7, beta))
        end
        for n in square, uplo in ('U', 'L')
            push!(list, Case(SyrKernel(false, uplo), T, n, n; alpha=0.7))
            push!(list, Case(Syr2Kernel(false, uplo), T, n, n; alpha=0.7))
            if T <: Complex
                push!(list, Case(SyrKernel(true, uplo), T, n, n; alpha=0.7))
                push!(list, Case(Syr2Kernel(true, uplo), T, n, n; alpha=0.7))
            end
        end
    end
    for T in eltypes, n in square, solve in (false, true), uplo in ('U', 'L'),
        trans in (T <: Complex ? ('N', 'T', 'C') : ('N', 'T')),
        diag in ('N', 'U'), (stride, offset) in triangular_layouts
        push!(list, Case(TriangularVectorKernel(solve, uplo, trans, diag), T, n, n; stride, offset))
    end
    return list
end
