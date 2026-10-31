# `Tuned()` for `sycong!` and `hecong!` (`src/tuned.jl`): the entry runs the
# checks that need no profile, then resolves `Tuned()` once to the `BySize`
# of the profile, or to `Reference()` for mixed or other element types, and
# calls the ordinary path with it. The composed `symm!`, `gemmt!` and `gemm!`
# keep `kc` of the default, so the call gives the bits of the default call.
# `Split(Tuned())` resolves the same way to `Split` of that algorithm.
function congruence_update!(kernel::Symbol, herm::Val, uploC::UpLo, trans::AbstractChar,
                            uploA::UpLo, α::Number, A::AbstractMatrix, U::AbstractMatrix,
                            β::Number, C::AbstractMatrix, ws::Workspace,
                            alg::Union{Tuned,Split{Tuned}})
    tuned_congruence_entry(kernel, herm, trans, α, A, U, β, C, ws, alg)
    t = tuned_algorithm(A, U, C)
    return congruence_update!(kernel, herm, uploC, trans, uploA, α, A, U, β, C, ws,
                              alg isa Split ? Split(t) : t)
end

function tuned_congruence_entry(kernel::Symbol, herm::Val, trans::AbstractChar, α::Number,
                                A::AbstractMatrix, U::AbstractMatrix, β::Number,
                                C::AbstractMatrix, ws::Workspace, alg::Algorithm)
    check_arrays(kernel, A, U, C)
    left = !(congruence_flag(kernel, herm, trans, eltype(U)) isa NoTrans)
    check_congruence_dims(kernel, left, A, U, C)
    T = compute_type(A, U, C)
    alg isa Split && check_split_type(kernel, T)
    check_result_type(kernel, T, C, :C)
    S = herm === Val(true) ? real(T) : T
    convert_scalar(kernel, :α, S, α)
    convert_scalar(kernel, :β, S, β)
    check_workspace(kernel, ws, 0)
    return nothing
end

function sycong_workspace_size(::Type{T}, trans::AbstractChar, m::Integer, n::Integer,
                               ::Tuned) where {T}
    (m >= 0 && n >= 0) || throw_workspace_dims(:sycong_workspace_size, m, n)
    return sycong_workspace_size(T, trans, m, n, tuned_algorithm(T))
end
function sycong_workspace_size(::Type{T}, trans::AbstractChar, m::Integer, n::Integer,
                               ::Split{Tuned}) where {T}
    (m >= 0 && n >= 0) || throw_workspace_dims(:sycong_workspace_size, m, n)
    return sycong_workspace_size(T, trans, m, n, Split(tuned_algorithm(T)))
end

# The larger of the bounds of the default and of the reference fallback of
# mixed types, as for the kernels of `src/tuned.jl`; no measurement.
function rounding_depth(f::CongruenceKernel, ::Tuned, ::Type{T}, m::Integer,
                        n::Integer) where {T<:Number}
    return max(rounding_depth(f, default_gemm(T), T, m, n),
               rounding_depth(f, Reference(), T, m, n))
end
function rounding_depth(f::CongruenceKernel, ::Split{Tuned}, ::Type{T}, m::Integer,
                        n::Integer) where {T<:Number}
    return max(rounding_depth(f, Split(default_gemm(T)), T, m, n),
               rounding_depth(f, Split(Reference()), T, m, n))
end
