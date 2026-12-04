# The widened algorithm beyond the kernels: the workspace sizes, the rounding
# depths and underflow weights, which are those of the inner algorithm in the
# compute type, and the count of storage roundings. The kernels themselves
# dispatch on `ReferenceAlgorithm` (src/reference/) and take their compute type
# from the algorithm (`compute_type`, `widened`).

# The workspace of a widened call holds the packed blocks and the accumulators
# in the compute type, so a query with the storage type counts the bytes of
# `widened(alg, T)`; the entry points pass the compute type, for which the
# widening is the identity. The query first checks the widened algorithm
# with the element type `T`, as the kernel does.
function gemm_workspace_size(::Type{T}, m::Integer, n::Integer, k::Integer,
                             alg::Widened) where {T}
    check_gemm_algorithm(alg, NoElements{T}())
    return gemm_workspace_size(widened(alg, T), m, n, k, alg.inner)
end
function symm_workspace_size(::Type{T}, side::AbstractChar, m::Integer, n::Integer,
                             alg::Widened) where {T}
    check_symm_query_dims(m, n)
    check_symm_algorithm(:symm!, alg, NoElements{T}())
    return symm_minimum_workspace(:symm_workspace_size, widened(alg, T), side, m, n,
                                  alg.inner)
end
function syrk_workspace_size(::Type{T}, n::Integer, k::Integer, alg::Widened) where {T}
    check_rank_k_algorithm(:syrk!, alg, NoElements{T}())
    return syrk_workspace_size(widened(alg, T), n, k, alg.inner)
end
function gemmt_workspace_size(::Type{T}, n::Integer, k::Integer, alg::Widened) where {T}
    check_rank_k_algorithm(:gemmt!, alg, NoElements{T}())
    return gemmt_workspace_size(widened(alg, T), n, k, alg.inner)
end
# These compositions store the intermediate matrix in compute precision.
for (query, args) in (
        (:gemm3_workspace_size, (:(order::AbstractChar), :(m::Integer), :(p::Integer),
                                 :(q::Integer), :(n::Integer))),
        (:sycong_workspace_size, (:(trans::AbstractChar), :(m::Integer), :(n::Integer))),
        (:sy2cong_workspace_size, (:(trans::AbstractChar), :(m::Integer), :(n::Integer))),
        (:pocong_workspace_size, (:(m::Integer), :(n::Integer))),
        (:hegst_workspace_size, (:(itype::Integer), :(n::Integer))),
    )
    names = map(arg -> arg.args[1], args)
    @eval $query(::Type{T}, $(args...), alg::Widened{F,Reference}) where {T,F} =
        $query(widened(alg, T), $(names...), alg.inner)
end
# The widened unpacked and packed `trsm!` hold copies of `A` and of `B` in
# the compute type, each at a 64-byte boundary after the buffers of the
# packed algorithm (`trsm_widened_buffers`). `BySize` needs those of its
# packed algorithm when it packs for some flag and layout, and those of its
# unpacked algorithm otherwise.
function trsm_workspace_size(::Type{T}, side::AbstractChar, m::Integer, n::Integer,
                             alg::Widened{F}) where {T,F}
    alg.inner isa Sided && return trsm_workspace_size(T, side, m, n,
            side_flag(side) ? trsm_side_algorithm(alg, Val(true)) :
                              trsm_side_algorithm(alg, Val(false)))
    check_trsm_algorithm(alg, NoElements{T}())
    S = widened(alg, T)
    inner = alg.inner
    inner isa BySize &&
        return trsm_packs_some(inner, S, side_flag(side), m, n) ?
               trsm_workspace_size(T, side, m, n, Widened{F}(inner.packed)) :
               trsm_workspace_size(T, side, m, n, Widened{F}(inner.unpacked))
    inner isa Union{Unpacked,Packed} || return trsm_workspace_size(S, side, m, n, inner)
    k = side_flag(side) ? m : n
    total = Int128(trsm_workspace_size(S, side, m, n, inner)) + 63 +
            cld(bytes_product(k, k, sizeof(S)), 64) * 64 + bytes_product(m, n, sizeof(S))
    total <= typemax(Int) || throw_trsm_workspace_dims(side, m, n)
    return Int(total)
end
function gemv_workspace_size(::Type{T}, m::Integer, n::Integer, alg::Widened) where {T}
    check_algorithm(:gemv!, alg, NoElements{T}())
    return gemv_workspace_size(widened(alg, T), m, n, alg.inner)
end
function symv_workspace_size(::Type{T}, n::Integer, alg::Widened) where {T}
    check_algorithm(:symv!, alg, NoElements{T}())
    return symv_workspace_size(widened(alg, T), n, alg.inner)
end

# The kernels whose depth or weight is a method of the inner algorithm. The
# depth and the weight of syrk! and herk!, and the weight of asum, are
# methods of every algorithm that call the gemm! methods or return 0, so they
# take `Widened` without a delegate.
for f in (dot, dotc, dotu, asum, nrm2, axpy!, axpby!, scal!, rot!, gemv!, ger!, geru!, gerc!,
          gemm!, trsv!, trmv!, trsm!, trmm!)
    @eval rounding_depth(f::typeof($f), alg::Widened, ::Type{T},
                         dims::Integer...) where {T<:Number} =
        rounding_depth(f, alg.inner, widened(alg, T), dims...)
    f === asum && continue
    @eval underflow_weight(f::typeof($f), alg::Widened, ::Type{T},
                           args...) where {T<:Number} = underflow_weight(f, alg.inner, widened(alg, T), args...)
end

"""
    storage_roundings(kernel, alg::Algorithm, dims...) -> Int

The number of roundings of a result of `kernel` computed with `alg` on the
way from the compute type to the element type of the output: 0 for an
algorithm that computes in the element type, and for `Widened` the number of
stores of a result into the output, 0 for a reduction, which returns the
compute type, 0 for `copy!`, `swap!` and `fill!`, which convert directly to
the element type of the output with every algorithm, and for a kernel that
stores into an array the number of blocks of steps that end with a store (`storage_blocks`): 1 for the
reference kernels and `trmm!`, and for the blocked drivers of `gemm!`,
`gemmt!`, `symm!`, `hemm!`, `syrk!` and `herk!` one per block of
`kc` steps, twice as many for `syr2k!` and `her2k!`, which store each
element in two calls of `gemmt!`,
`max(1, cld(k, kc))`, where every
block sum is scaled by `α` and stored before the next block adds to it. The
tests compose it with `rounding_depth` in the bound `storage_bound` of the
test utilities. The dimensions are those of `rounding_depth`, except for
`trsm!`, which takes the side and the rows and columns of `B`:
`(side, m, n)`. A triangular solve reuses each stored unknown; the
count covers the store of each unknown, 1 for every algorithm of `trsm!`,
whose widened blocked drivers keep the partial sums in the compute type,
not the propagation of its rounding through later unknowns. `Sided` resolves
the selected side recursively, including widening policies. For `Widened`
it raises an `ArgumentError` for a kernel whose count it does not give: the
batches, the compositions, the triple and weighted products and the
pullbacks, whose intermediates can also round.
"""
storage_roundings(::Any, ::Algorithm, dims...) = 0
storage_roundings(kernel, alg::Widened, dims...) = throw_storage_roundings(kernel, alg)
@noinline throw_storage_roundings(kernel, alg) =
    throw(ArgumentError("storage_roundings has no count for $kernel with $alg"))
storage_roundings(::Union{DotKernel,typeof(asum),typeof(nrm2),typeof(iamax),typeof(sumsq),
                          typeof(copy!),typeof(swap!),typeof(fill!)},
                  ::Widened, dims::Integer...) = 0
storage_roundings(::Union{typeof(axpy!),typeof(axpby!),typeof(scal!),typeof(rot!),
                          typeof(axpy_dot!),
                          typeof(gemv!),SymvKernel,GerKernel,SyrKernel,Syr2Kernel,
                          typeof(trsv!),typeof(trmv!),typeof(trmm!)},
                  ::Widened, dims::Integer...) = 1
storage_roundings(::typeof(gemm!), alg::Widened, m::Integer, n::Integer, k::Integer) =
    storage_blocks(alg.inner, k)
storage_roundings(::Union{typeof(syrk!),typeof(herk!),typeof(gemmt!)}, alg::Widened,
                  n::Integer, k::Integer) = storage_blocks(alg.inner, k)
# syr2k! and her2k! store each element in both calls of gemmt!.
storage_roundings(::Union{typeof(syr2k!),typeof(her2k!)}, alg::Widened, n::Integer,
                  k::Integer) = 2 * storage_blocks(alg.inner, k)
# The widened trsm! keeps the partial sums of B in the compute type and
# rounds each unknown once, when it is solved, for every inner algorithm that
# it accepts (`Fast` in src/fast_widened.jl); an algorithm that it rejects
# raises its error.
for A in (Sided, Widened{<:AbstractFloat,<:Sided})
    @eval storage_roundings(f::typeof(trsm!), alg::$A, side::AbstractChar, m::Integer,
                            n::Integer) = storage_roundings(f,
        side_flag(side) ? trsm_side_algorithm(alg, Val(true)) :
                          trsm_side_algorithm(alg, Val(false)), side, m, n)
end
storage_roundings(::typeof(trsm!),
                  ::Widened{<:AbstractFloat,<:Union{Reference,Unpacked,Packed,BySize}},
                  side::AbstractChar, m::Integer, n::Integer) = 1
storage_roundings(::typeof(trsm!), alg::Widened, side::AbstractChar, m::Integer,
                  n::Integer) = throw_algorithm(:trsm!, alg)

# The number of blocks of steps of `k` that end with a store of the result:
# one for the reference and unpacked drivers, which store once, and
# `cld(k, kc)` for the packed driver and `BySize`, whose unpacked branch
# runs the same blocks of `packed.kc` steps.
storage_blocks(::Union{Reference,Unpacked}, k::Integer) = 1
storage_blocks(alg::Packed, k::Integer) = max(1, cld(Int(k), alg.kc))
storage_blocks(alg::BySize, k::Integer) = storage_blocks(alg.packed, k)
