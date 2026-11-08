# Triangular vector cases share the harness's restoration and caller protocols.
function make_operands(c::Case{TriangularVectorKernel,T}, rng::AbstractRNG;
                       callers::Integer=1) where {T}
    n = c.n
    parent = stable_randn(rng, T, n + c.offset, n)
    A = view(parent, (c.offset + 1):(c.offset + n), :)
    A ./= max(n, 1)
    for j in 1:n, i in 1:n
        if i == j
            A[i, j] = c.kernel.diag == 'U' ? T(NaN) : T(2)
        elseif (c.kernel.uplo == 'U') != (i < j)
            A[i, j] = T(NaN)
        end
    end
    y = case_vector(rng, T, n, c)
    return (; A, y, y0=copy(y))
end
reads_output(::Case{TriangularVectorKernel}) = true
function restore!(::Case{TriangularVectorKernel}, o)
    restore_output!(o.y, o.y0)
    return o
end
function call!(b::InnerBLASBackend, c::Case{TriangularVectorKernel}, o)
    k = c.kernel
    T = eltype(o.y)
    return k.solve ? ib_call(InnerBLAS.trsv!, b, :trsv!, T, nothing, k.uplo, k.trans, k.diag,
                             o.A, o.y) :
           ib_call(InnerBLAS.trmv!, b, :trmv!, T, nothing, k.uplo, k.trans, k.diag, o.A, o.y)
end
function call!(::LibraryBackend, c::Case{TriangularVectorKernel}, o)
    k = c.kernel
    isempty(o.y) && return o.y
    f = k.solve ? BLAS.trsv! : BLAS.trmv!
    f(k.uplo, k.trans, k.diag, o.A, dense(o.y))
    return o.y
end
# `line` is accepted, as bench/run.jl passes it to every kernel's counts.
function counts(c::Case{TriangularVectorKernel,T}; line::Integer=64) where {T}
    n = c.n
    tri = n * (n + 1) ÷ 2
    bytes = (tri + 2n) * sizeof(T)
    span = n == 0 ? 0 : (n - 1) * c.stride + 1
    return (; flops=(T <: Complex ? 8 : 2) * tri, bytes,
            modeled_bytes=bytes, footprint=((n + c.offset) * n + span) * sizeof(T),
            kind="sum", terms=tri)
end
