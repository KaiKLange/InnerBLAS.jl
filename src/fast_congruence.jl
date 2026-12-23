# Arrays of one BLAS type take the route of `congruence_fast_route`, checked
# once here. Others take the reference composition, after the check of the
# workspace against the query of `Fast`, which can exceed that of
# `Reference()`.
function congruence_update!(kernel::Symbol, herm::Val, uploC::UpLo, trans::AbstractChar,
                            uploA::UpLo, alpha::Number, A::AbstractMatrix, U::AbstractMatrix,
                            beta::Number, C::AbstractMatrix, ws::Workspace, alg::Fast)
    left, m, n, T, alpha, beta = congruence_entry(kernel, herm, trans, alpha, A, U, beta, C, alg)
    check_workspace(kernel, ws, sycong_workspace_size(T, trans, m, n, alg))
    f = herm === Val(true) ? hecong! : sycong!
    inner = fast_tiles(alg, default_algorithm(f, A, U, C), T)
    if inner isa BySize
        route = congruence_fast_route(T, left, m, n, fast_profiled(alg))
        trmm = fast_triangular(alg, default_triangular(T), T)
        return congruence_kernel!(T, herm, uploC, uploA, alpha, A, U, beta, C, ws,
                                  inner, route, left, m, n, FAST_CONGRUENCE_PANEL, trmm)
    end
    check_congruence_algorithm(kernel, inner, A, U, C)
    return congruence_kernel!(T, herm, uploC, uploA, alpha, A, U, beta, C, ws,
                              inner, :composition, left, m, n, CONGRUENCE_PANEL)
end

# `Fast(Tuned())` resolves behind the barrier of `with_tuned`, where the split
# form takes the profile's `BySize` for its `trmm!`.
for (P, wrap) in ((Fast{Tuned}, identity), (Split{Fast{Tuned}}, Split))
    @eval begin
        function congruence_update!(kernel::Symbol, herm::Val, uploC::UpLo,
                                    trans::AbstractChar, uploA::UpLo, alpha::Number,
                                    A::AbstractMatrix, U::AbstractMatrix, beta::Number,
                                    C::AbstractMatrix, ws::Workspace, alg::$P)
            check_arrays(kernel, A, U, C)
            return with_tuned($wrap === Split ? alg.inner : alg, compute_type(A, U, C)) do a
                congruence_update!(kernel, herm, uploC, trans, uploA, alpha, A, U, beta, C,
                                   ws, $wrap(a))
            end
        end
        sycong_workspace_size(::Type{T}, trans::AbstractChar, m::Integer, n::Integer,
                              alg::$P) where {T} =
            with_tuned(a -> sycong_workspace_size(T, trans, m, n, $wrap(a)),
                       $wrap === Split ? alg.inner : alg, T)
    end
end

# Panel width of the Fast congruence composition, in columns of C (rows for
# `trans = 'N'`). Each panel repacks A, so a wider panel reduces repeated
# packing at the cost of a larger intermediate workspace.
const FAST_CONGRUENCE_PANEL = 1024

# The largest order of A and of C for which `sycong!` and `hecong!` with
# Fast take a small route of `congruence_fast_route`.
const CONGRUENCE_FAST_ORDER = 64

# Largest orders handled by scalar loops in the small congruence routes.
const CONGRUENCE_DIRECT_ORDER = 2

# The real column route requires a small C and enough rows of A to fill its
# vectors. These constants bound those two orders independently.
const CONGRUENCE_COLUMN_ORDER = 3
const CONGRUENCE_COLUMN_LEAST_ORDER = 16

# A complex congruence uses the composition when `(n >= a && m >= b)` or
# `(n >= c && m >= d)`, for orders m of A and n of C. Packing splits complex
# operands into real and imaginary parts once; direct tiles split them again
# at each step and can leave partial vectors in each output column.
congruence_complex_orders(::Type{ComplexF32}, left::Bool) =
    left ? (36, 40, 47, 31) : (31, 44, 47, 24)
congruence_complex_orders(::Type{ComplexF64}, left::Bool) =
    left ? (31, 52, 47, 31) : (47, 44, 64, 24)
function congruence_complex_composition(::Type{T}, left::Bool, m::Int, n::Int) where {T}
    a, b, c, d = congruence_complex_orders(T, left)
    return (n >= a && m >= b) || (n >= c && m >= d)
end

# Profile-specific cutoffs for replacing small congruence tiles with the
# composition. The composition uses the profile's register tile and follows
# the default accumulation order; the small tiled route can give other bits.
congruence_profile_composition(::Type{Float32}, left::Bool, m::Int, n::Int) = false
congruence_profile_composition(::Type{Float64}, left::Bool, m::Int, n::Int) =
    left ? (m >= 48 && n >= 48 && m + n >= 112) : (n >= 48 && m >= 40)
function congruence_profile_composition(::Type{ComplexF32}, left::Bool, m::Int, n::Int)
    left && return (m >= 16 && (9 <= n <= 15 || n >= 32)) ||
                   (m >= 32 && (n >= 17 || 5 <= n <= 7))
    return (m >= 16 && n >= 9) || (m >= 8 && n >= 36)
end
congruence_profile_composition(::Type{ComplexF64}, left::Bool, m::Int, n::Int) =
    (m >= 16 && n >= 9) || (m >= 8 && n >= 24) || (5 <= n <= 7 && m >= (left ? 16 : 24))

# Whether `Fast` carries a profile, which selects the routes of
# `congruence_fast_route` with `profiled`.
fast_profiled(::Fast{Nothing}) = false
fast_profiled(::Fast) = true

# The route of a Fast congruence of a BLAS type `T` with `A` of order `m` and
# `C` of order `n`, `left` for `trans = 'T'` or `'C'`. Up to
# `CONGRUENCE_FAST_ORDER`, the routes skip the entry checks of the composed
# kernels:
# - `:direct`, both orders at most `CONGRUENCE_DIRECT_ORDER`: the loops of
#   the reference kernels of the composition, one element at a time, on the
#   triangle of A.
# - `:columns`, for a real type with C of order at most
#   `CONGRUENCE_COLUMN_ORDER` and A of order at least
#   `CONGRUENCE_COLUMN_LEAST_ORDER`: the column form of the tiles, with their
#   bits.
# - `:tiled`, the other orders, except those of a complex type that
#   `congruence_complex_composition` selects: the tiles of
#   `src/level3/congruence/tiles.jl`, with the operations of `gemm3!` with
#   the order `'L'`, `(op(U)*A)*U` or `(U*A)*op(U)`, on the dense matrix of
#   A, which they read from its triangle, and only the triangle of C.
# With `profiled`, for `Fast` with a profile, the orders that
# `congruence_profile_composition` selects also take `:composition`.
# Larger orders use `:composition` with `FAST_CONGRUENCE_PANEL`, or `:split`
# when the order of A is a large enough multiple of that of C. The split form uses `m²n + 2mn²` flops, compared with
# `2m²n + mn²` for the composition, but the triangular and symmetric kernels
# have different data reuse. Explicit cutoffs select the route on every target.
function congruence_fast_route(::Type{T}, left::Bool, m::Int, n::Int,
                               profiled::Bool=false) where {T}
    if max(m, n) <= CONGRUENCE_FAST_ORDER
        max(m, n) <= CONGRUENCE_DIRECT_ORDER && return :direct
        T <: Real && n <= CONGRUENCE_COLUMN_ORDER && m >= CONGRUENCE_COLUMN_LEAST_ORDER &&
            return :columns
        profiled && congruence_profile_composition(T, left, m, n) && return :composition
        T <: Complex && congruence_complex_composition(T, left, m, n) || return :tiled
    end
    split = if !left
        n <= m ÷ 2 && m >= 128
    elseif T <: Complex
        (n <= m ÷ 4 && m >= 128) || (n <= m ÷ 2 && m >= 256)
    else
        (n <= m ÷ 8 && m >= 256) || (n <= m ÷ 4 && m >= 512) || (n <= m ÷ 2 && m >= 1024)
    end
    return split ? :split : :composition
end

function congruence_algorithms(f::F, alg::Fast, arrays...) where {F}
    inner = fast_tiles(alg, default_algorithm(f, arrays...), eltype(last(arrays)))
    return inner, inner isa Reference ? alg : inner
end

function congruence_algorithms(f::F, alg::Split{<:Fast}, arrays...) where {F}
    inner, policy = congruence_algorithms(f, alg.inner, arrays...)
    return Split(inner), Split(policy)
end

# The bytes of the route of the call. Those of the composition and of the
# split form also bound the reference composition of mixed operands, and so
# do those of the small routes, which hold Y.
function sycong_workspace_size(::Type{T}, trans::AbstractChar, m::Integer, n::Integer,
                               alg::Fast) where {T}
    inner = fast_tiles(alg, default_gemm(T), T)
    is_blas_type(T) || return sycong_workspace_size(T, trans, m, n, inner)
    (m >= 0 && n >= 0 && m <= typemax(Int) && n <= typemax(Int)) ||
        throw_workspace_dims(:sycong_workspace_size, m, n)
    left = !(op_flag(trans, T) isa NoTrans)
    route = congruence_fast_route(T, left, Int(m), Int(n), fast_profiled(alg))
    route === :composition &&
        return panel_workspace_size(T, trans, m, n, inner, FAST_CONGRUENCE_PANEL)
    route === :split && return max(sycong_workspace_size(T, trans, m, n, inner),
                                   split_workspace_size(T, trans, m, n, Split(inner),
                                       fast_triangular(alg, default_triangular(T), T)))
    return small_congruence_bytes(T, route, Int(m), Int(n))
end

# The composition with the default and the reference fallback, the small
# routes, and the split form wherever a route of either side selects it.
function rounding_depth(f::CongruenceKernel, alg::Fast, ::Type{T}, m::Integer,
                        n::Integer) where {T<:Number}
    check_dims(m, n)
    (m == 0 || n == 0) && return congruence_scale_depth(f, T, n)
    d = checked_depth_sum(rounding_depth(symm!, alg, T, m, n, m),
                          rounding_depth(gemmt!, alg, T, n, m))
    is_blas_type(T) || return d
    # The small routes: two products with the inner dimension m, each from
    # zero over all m steps, as the reference kernel of `gemm!`.
    max(m, n) <= CONGRUENCE_FAST_ORDER &&
        return max(d, rounding_depth(gemm!, Reference(), T, n, m, m) +
                      rounding_depth(gemm!, Reference(), T, n, n, m))
    split = any(left -> congruence_fast_route(T, left, Int(m), Int(n)) === :split,
                (true, false))
    return split ? max(d, rounding_depth(f, Split(default_gemm(T)), T, m, n)) : d
end

sy2cong_workspace_size(::Type{T}, trans::AbstractChar, m::Integer, n::Integer,
                        alg::Fast) where {T} =
    sy2cong_workspace_size(T, trans, m, n, fast_tiles(alg, default_gemm(T), T))
pocong_workspace_size(::Type{T}, m::Integer, n::Integer, alg::Fast) where {T} =
    pocong_workspace_size(T, m, n, fast_tiles(alg, default_gemm(T), T))

"""
    HEGST_FAST_ORDER = 96
    HEGST_FAST_BLOCK = 64

Minimum order and block size for Fast generalized symmetric or Hermitian
reduction on arrays of one BLAS element type. The selected algorithm is
`Blocked(HEGST_FAST_BLOCK, d, d)`, where `d` is the default `gemm!`
algorithm of the element type, or the `gemm!` algorithm of the profile for a
Fast policy with a profile.
It avoids forming the full two-product composition and has its own
accumulation order. Fast accuracy queries include the blocked reduction.
"""
const HEGST_FAST_ORDER = 96
const HEGST_FAST_BLOCK = 64
@inline hegst_fast_blocked(::Type{T}, n::Integer) where {T} =
    is_blas_type(T) && n >= HEGST_FAST_ORDER
@inline hegst_fast_algorithm(d::Algorithm) = Blocked(HEGST_FAST_BLOCK, d, d)

function reduce_generalized!(kernel::Symbol, herm::Val, itype::Integer, uplo::UpLo,
                             A::AbstractMatrix, B::AbstractMatrix, ws::Workspace, alg::Fast)
    # The rules of `congruence_update!` with `Fast`.
    f = herm === Val(true) ? hegst! : sygst!
    d = fast_tiles(alg, default_algorithm(f, A, B), eltype(A))
    check_itype(kernel, itype)
    check_arrays(kernel, A, B)
    n = check_generalized_dims(kernel, A, B)
    T = compute_type(A, B)
    check_workspace(kernel, ws, hegst_workspace_size(T, itype, n, alg))
    !(d isa Reference) && hegst_fast_blocked(T, n) &&
        return reduce_generalized!(kernel, herm, itype, uplo, A, B, ws,
                                   hegst_fast_algorithm(d))
    return reduce_generalized!(kernel, herm, itype, uplo, A, B, ws, d)
end

# The composition with the tiles of the policy, which also bounds the
# reference composition of mixed operands, and from `HEGST_FAST_ORDER` the
# blocked reduction.
function hegst_workspace_size(::Type{T}, itype::Integer, n::Integer, alg::Fast) where {T}
    d = fast_tiles(alg, default_gemm(T), T)
    bytes = hegst_workspace_size(T, itype, n, d)
    hegst_fast_blocked(T, n) || return bytes
    return max(bytes, hegst_workspace_size(T, itype, n, hegst_fast_algorithm(d)))
end
function rounding_depth(f::GeneralizedKernel, ::Fast, ::Type{T}, itype::Integer,
                        n::Integer) where {T<:Number}
    d = max(rounding_depth(f, default_gemm(T), T, itype, n),
            rounding_depth(f, Reference(), T, itype, n))
    hegst_fast_blocked(T, n) || return d
    return max(d, rounding_depth(f, hegst_fast_algorithm(default_gemm(T)), T, itype, n))
end

sycong_workspace_size(::Type{T}, trans::AbstractChar, m::Integer, n::Integer,
                       alg::Split{<:Fast}) where {T} =
    sycong_workspace_size(T, trans, m, n, Split(fast_tiles(alg.inner, default_gemm(T), T)))
function rounding_depth(f::CongruenceKernel, ::Split{<:Fast}, ::Type{T}, m::Integer,
                        n::Integer) where {T<:Number}
    return max(rounding_depth(f, Split(default_gemm(T)), T, m, n),
               rounding_depth(f, Split(Reference()), T, m, n))
end
