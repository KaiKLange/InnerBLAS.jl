# Ignore unused roles only after checking their native-precision contract.
# The kernel argument `f` is only compared and passed on, never called, so
# its type is a static parameter: Julia otherwise compiles these methods for
# `Function` beside each kernel. The unused update of `trtri!` becomes the
# reference only when it is `Tuned` or holds a `Fast` policy, so that the
# entry does not copy a large default; the unused panel of `getrf!`, `sygst!`
# and `hegst!` becomes the reference unless it is the reference.
factorization_roles(f::F, alg::Algorithm) where {F} = alg
@inline function factorization_roles(f::F, alg::Blocked) where {F}
    if f === trtri!
        check_native(:trtri!, alg.update)
        (alg.update isa Tuned || has_fast_role(typeof(alg.update))) || return alg
        return Blocked(alg.nb, Reference(), alg.solve, alg.panel; crossover=alg.crossover)
    elseif f === getrf! || f === sygst! || f === hegst!
        # GETRF checks native precision even for this unused role. Generalized
        # reductions accept an arbitrary ignored panel and keep that contract.
        f === getrf! && check_native(:getrf!, alg.panel)
        alg.panel isa Reference && return alg
        return Blocked(alg.nb, alg.update, alg.solve, Reference(); crossover=alg.crossover)
    end
    return alg
end

# Whether an algorithm has a Fast policy in an inner role, decided by its
# type: without one, the resolution returns its argument and copies nothing.
has_fast_role(::Type{<:Algorithm}) = false
has_fast_role(::Type{<:Fast}) = true
has_fast_role(::Type{Sided{L,R}}) where {L,R} = has_fast_role(L) || has_fast_role(R)
has_fast_role(::Type{Blocked{U,S,P}}) where {U,S,P} =
    has_fast_role(U) || has_fast_role(S) || has_fast_role(P)
has_fast_role(::Type{Unblocked{N,P,U}}) where {N,P,U} =
    has_fast_role(N) || has_fast_role(P) || has_fast_role(U)

# Resolve each inner policy by its role before checks, workspace sizing or
# execution. The caller's block size and crossover remain explicit.
fast_inner(alg::Fast, f::F, ::Type{T}) where {F,T} = fast_tiles(alg, default_algorithm(f, T), T)
fast_inner(alg::Algorithm, f::F, ::Type) where {F} = alg
@inline fast_inner(alg::Sided, f::F, ::Type{T}) where {F,T} =
    has_fast_role(typeof(alg)) ? Sided(fast_inner(alg.left, f, T), fast_inner(alg.right, f, T)) :
    alg

@inline function resolve_factorization(f::F, alg::Blocked, ::Type{T}) where {F,T}
    # Remove ignored roles before resolving policies, so an unused Tuned role
    # cannot start a measurement or introduce another specialization.
    alg = factorization_roles(f, alg)
    has_fast_role(typeof(alg)) || return alg
    return resolve_fast_roles(f, alg, T)
end
function resolve_fast_roles(f::F, alg::Blocked, ::Type{T}) where {F,T}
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
