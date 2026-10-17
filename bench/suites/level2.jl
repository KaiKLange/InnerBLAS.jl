# Suite of level 2 kernels (implementation plan, section 2.4): gemv! on square
# matrices of every size from 1 to 64 and powers of two up to 4096, and on tall
# matrices with m = 2^10, 2^14 and 2^18 rows and n in {1, 2, 4, 8, 16, 32}
# columns, used as stored and transposed; every transpose flag, and β in
# {0, 1, other}; the rank-one update ger! on the square and tall
# matrices, including conjugated GERC for complex types; and the symmetric
# and Hermitian products symv! and hemv! and rank-one and rank-two updates
# syr!, her!, syr2! and her2! on the square matrices, both triangles. The
# matrices are contiguous.
#
# A suite file defines `cases(; quick, eltypes)`, the cases to measure. With
# `quick`, only the smallest sizes run, for smoke runs.

function cases(; quick::Bool=false, eltypes=[Float64])
    square = quick ? [1, 7, 64] : [collect(1:64); [2^k for k in 7:12]]
    tall = quick ? [(1024, 4)] :
           [(2^k, n) for k in (10, 14, 18) for n in (1, 2, 4, 8, 16, 32)]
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
    return list
end
