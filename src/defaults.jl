# Reference defaults for valid public signatures. Optimized methods specialize
# these signatures on one concrete BLAS element type.
default_algorithm(::Union{typeof(asum),typeof(iamax),typeof(nrm2),typeof(scal!),typeof(fill!)},
                  ::AbstractVector) = Reference()
default_algorithm(::Union{DotKernel,typeof(axpy!),typeof(axpby!),typeof(rot!),typeof(copy!),
                           typeof(swap!)}, ::AbstractVector, ::AbstractVector) = Reference()
default_algorithm(::Union{typeof(trsv!),typeof(trmv!)}, ::AbstractMatrix,
                  ::AbstractVector) = Reference()
default_algorithm(::typeof(gemv!), ::AbstractMatrix, ::AbstractVector,
                  ::AbstractVector) = Reference()
default_algorithm(::GerKernel, ::AbstractVector, ::AbstractVector,
                  ::AbstractMatrix) = Reference()
default_algorithm(::SyrKernel, ::AbstractVector, ::AbstractMatrix) = Reference()
default_algorithm(::Syr2Kernel, ::AbstractVector, ::AbstractVector, ::AbstractMatrix) =
    Reference()
default_algorithm(::SymvKernel, ::AbstractMatrix, ::AbstractVector, ::AbstractVector) =
    Reference()
default_algorithm(::Union{typeof(gemm!),typeof(gemmt!),typeof(syr2k!),typeof(her2k!)},
                  ::AbstractMatrix, ::AbstractMatrix, ::AbstractMatrix) = Reference()
default_algorithm(::Union{typeof(syrk!),typeof(herk!),typeof(trsm!)}, ::AbstractMatrix,
                  ::AbstractMatrix) = Reference()
default_algorithm(::typeof(rotg), ::Number, ::Number) = Reference()
