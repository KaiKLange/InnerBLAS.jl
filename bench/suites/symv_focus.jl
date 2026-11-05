# Public default SYMV/HEMV versus isolated library backends, with workspace.
function cases(; quick::Bool=false, eltypes=[Float64])
    orders=quick ? (7,31) : (31,127,128,513)
    return [Case(SymvKernel(T <: Complex,uplo),T,n,n;alpha=0.7,beta)
            for T in eltypes for n in orders for uplo in ('L','U') for beta in (0.0,-0.3)]
end
