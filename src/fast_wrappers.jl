# Ignore unused roles only after checking their native-precision contract.
factorization_roles(f, alg::Algorithm) = alg
function factorization_roles(f, alg::Blocked)
    if f === trtri!
        check_native(:trtri!, alg.update)
        return Blocked(alg.nb, Reference(), alg.solve, alg.panel; crossover=alg.crossover)
    elseif f === getrf! || f === sygst! || f === hegst!
        # GETRF checks native precision even for this unused role. Generalized
        # reductions accept an arbitrary ignored panel and keep that contract.
        f === getrf! && check_native(:getrf!, alg.panel)
        return Blocked(alg.nb, alg.update, alg.solve, Reference(); crossover=alg.crossover)
    end
    return alg
end

# Resolve each inner policy by its role before checks, workspace sizing or
# execution. The caller's block size and crossover remain explicit.
fast_inner(alg::Fast, f, ::Type{T}) where {T} = fast_tiles(alg, default_algorithm(f, T), T)
fast_inner(alg::Algorithm, f, ::Type) = alg
fast_inner(alg::Sided, f, ::Type{T}) where {T} =
    Sided(fast_inner(alg.left, f, T), fast_inner(alg.right, f, T))

function resolve_factorization(f, alg::Blocked, ::Type{T}) where {T}
    # Remove ignored roles before resolving policies, so an unused Tuned role
    # cannot start a measurement or introduce another specialization.
    alg = factorization_roles(f, alg)
    update = fast_inner(alg.update, gemm!, T)
    solve = fast_inner(alg.solve, f === geqrf! ? trmm! :
                       f === hegst! || f === sygst! ? gemm! : trsm!, T)
    panel = if f === geqrf!
        alg.panel isa Fast ? default_geqrf(T) : resolve_factorization(f, alg.panel, T)
    elseif f === trtri! || f === potri!
        fast_inner(alg.panel, trmm!, T)
    else
        alg.panel isa Fast ? Reference() : alg.panel
    end
    return Blocked(alg.nb, update, solve, panel; crossover=alg.crossover)
end
function resolve_factorization(::typeof(geqrf!), alg::Unblocked, ::Type{T}) where {T}
    return Unblocked(fast_inner(alg.norm, nrm2, T), fast_inner(alg.product, gemv!, T),
                     fast_inner(alg.update, gerc!, T))
end

# Dimension-free bounds are also public policy entry points.
for (query, default) in ((:potrf_workspace_size, :default_potrf),
                         (:getrf_workspace_size, :default_getrf),
                         (:trtri_workspace_size, :default_trtri),
                         (:potri_workspace_size, :default_trtri),
                         (:potrs_workspace_size, :default_trsm),
                         (:getrs_workspace_size, :default_trsm))
    @eval $query(::Type{T}, alg::Fast) where {T} = $query(T, fast_tiles(alg, $default(T), T))
end

resolve_factorization(::Union{typeof(potrs!),typeof(getrs!)}, alg::Sided, ::Type{T}) where {T} =
    fast_inner(alg, trsm!, T)
