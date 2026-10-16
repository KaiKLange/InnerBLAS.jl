# The widened algorithm beyond the kernels: the workspace sizes, the rounding
# depths and underflow weights, which are those of the inner algorithm in the
# compute type, and the count of storage roundings. The kernels themselves
# dispatch on `ReferenceAlgorithm` (src/reference/) and take their compute type
# from the algorithm (`compute_type`, `widened`).

gemm_workspace_size(::Type{T}, m::Integer, n::Integer, k::Integer,
                    alg::Widened) where {T} = gemm_workspace_size(T, m, n, k, alg.inner)
syrk_workspace_size(::Type{T}, n::Integer, k::Integer, alg::Widened) where {T} =
    syrk_workspace_size(T, n, k, alg.inner)
trsm_workspace_size(::Type{T}, side::AbstractChar, m::Integer, n::Integer,
                    alg::Widened) where {T} = trsm_workspace_size(T, side, m, n, alg.inner)
gemv_workspace_size(::Type{T}, m::Integer, n::Integer, alg::Widened) where {T} =
    gemv_workspace_size(T, m, n, alg.inner)

# The kernels whose depth or weight is a method of the inner algorithm. The
# depth and the weight of syrk! and herk!, and the weight of asum, are
# methods of every algorithm that call the gemm! methods or return 0, so they
# take `Widened` without a delegate.
for f in (dot, dotc, dotu, asum, nrm2, axpy!, axpby!, scal!, rot!, gemv!, ger!, geru!, gerc!,
          gemm!, trsv!, trmv!, trsm!)
    @eval rounding_depth(f::typeof($f), alg::Widened, ::Type{T},
                         dims::Integer...) where {T<:Number} =
        rounding_depth(f, alg.inner, T, dims...)
    f === asum && continue
    @eval underflow_weight(f::typeof($f), alg::Widened, ::Type{T},
                           args...) where {T<:Number} = underflow_weight(f, alg.inner, T, args...)
end

"""
    storage_roundings(kernel, alg::Algorithm, dims...) -> Int

The number of roundings of a result of `kernel` computed with `alg` on the
way from the compute type to the element type of the output: 0 for an
algorithm that computes in the element type, and for `Widened` 1 for a
kernel that stores into an array, and 0 for a reduction, which returns the
compute type. The tests compose it with `rounding_depth` in the bound
`storage_bound` of the test utilities. A triangular solve reuses each stored
unknown; the count covers the store of each unknown, not the propagation of
its rounding through later unknowns.
"""
storage_roundings(::Any, ::Algorithm, dims::Integer...) = 0
storage_roundings(::Union{typeof(axpy!),typeof(axpby!),typeof(scal!),typeof(rot!),
                          typeof(gemv!),GerKernel,typeof(gemm!),typeof(syrk!),typeof(herk!),
                          typeof(trsv!),typeof(trmv!),typeof(trsm!)},
                  ::Widened, dims::Integer...) = 1
