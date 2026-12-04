# Shared full and bounded Level 2 grids. `layout_orders` are the orders whose
# GEMV, GER, SYMV, SYR and SYR2 cases are repeated with stride-two vectors at
# offset one and with generic vectors, and whose TRSV and TRMV cases are
# repeated with generic vectors; `odd` are further stored GEMV shapes m × n,
# most with an odd column count, used as stored and transposed, as `tall` is.
function level2_cases(eltypes, square, tall; triangular_layouts=((1, 0), (2, 1)),
                      layout_orders=Int[], odd=Tuple{Int,Int}[])
    list = Case[]
    # (stride, offset, generic) of the vectors.
    layouts = ((2, 1, false), (1, 0, true))
    for T in eltypes
        flags = T <: Complex ? ('N', 'T', 'C') : ('N', 'T')
        for trans in flags, beta in (0.0, 1.0, -1.3)
            k = GemvKernel(trans)
            for n in square
                push!(list, Case(k, T, n, n; alpha=0.7, beta))
            end
            # The stored matrix is m × n; op(A) is n × m when transposed.
            for (m, n) in [tall; odd]
                dims = trans == 'N' ? (m, n) : (n, m)
                push!(list, Case(k, T, dims...; alpha=0.7, beta))
            end
            beta == 1.0 && continue
            for n in layout_orders, (stride, offset, generic) in layouts
                push!(list, Case(k, T, n, n; alpha=0.7, beta, stride, offset, generic))
            end
        end
        for (m, n) in [[(n, n) for n in square]; tall]
            push!(list, Case(GerKernel(false), T, m, n; alpha=0.7))
            if T <: Complex
                push!(list, Case(GerKernel(true), T, m, n; alpha=0.7))
            end
        end
        for n in layout_orders, (stride, offset, generic) in layouts
            push!(list, Case(GerKernel(false), T, n, n; alpha=0.7, stride, offset, generic))
            T <: Complex &&
                push!(list, Case(GerKernel(true), T, n, n; alpha=0.7, stride, offset, generic))
        end
        for n in square, uplo in ('U', 'L'), beta in (0.0, -1.3)
            push!(list, Case(SymvKernel(false, uplo), T, n, n; alpha=0.7, beta))
            T <: Complex && push!(list, Case(SymvKernel(true, uplo), T, n, n; alpha=0.7, beta))
        end
        for n in layout_orders, (stride, offset, generic) in layouts, uplo in ('U', 'L')
            for herm in (T <: Complex ? (false, true) : (false,))
                push!(list, Case(SymvKernel(herm, uplo), T, n, n; alpha=0.7, beta=-1.3,
                                 stride, offset, generic))
            end
        end
        for n in square, uplo in ('U', 'L')
            push!(list, Case(SyrKernel(false, uplo), T, n, n; alpha=0.7))
            push!(list, Case(Syr2Kernel(false, uplo), T, n, n; alpha=0.7))
            if T <: Complex
                push!(list, Case(SyrKernel(true, uplo), T, n, n; alpha=0.7))
                push!(list, Case(Syr2Kernel(true, uplo), T, n, n; alpha=0.7))
            end
        end
        for n in layout_orders, (stride, offset, generic) in layouts, uplo in ('U', 'L')
            for herm in (T <: Complex ? (false, true) : (false,))
                push!(list, Case(SyrKernel(herm, uplo), T, n, n; alpha=0.7, stride, offset,
                                 generic))
                push!(list, Case(Syr2Kernel(herm, uplo), T, n, n; alpha=0.7, stride, offset,
                                 generic))
            end
        end
    end
    for T in eltypes, n in square, solve in (false, true), uplo in ('U', 'L'),
        trans in (T <: Complex ? ('N', 'T', 'C') : ('N', 'T')),
        diag in ('N', 'U'), (stride, offset) in triangular_layouts
        push!(list, Case(TriangularVectorKernel(solve, uplo, trans, diag), T, n, n; stride, offset))
    end
    for T in eltypes, n in layout_orders, solve in (false, true), uplo in ('U', 'L'),
        trans in (T <: Complex ? ('N', 'T', 'C') : ('N', 'T'))
        push!(list, Case(TriangularVectorKernel(solve, uplo, trans, 'N'), T, n, n;
                         generic=true))
    end
    return list
end
