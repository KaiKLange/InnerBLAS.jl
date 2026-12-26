"""
    CONGRUENCE_PANEL

The number of columns of `C`, or of its rows for `trans = 'N'`, that
`sycong!` and `hecong!` take per panel: the intermediate holds the panel's
part of `Y`, `m × 256` elements, instead of all of `Y`. The panel changes
neither the inner dimension nor its blocks, so the bits do not depend on it.
"""
const CONGRUENCE_PANEL = 256

# The intermediate Y in the compute type, `m × n` for U on the left and
# `n × m` otherwise, at the first 64-byte boundary of the workspace, and the
# rest of the workspace for the composed kernels after it.
@inline function congruence_buffers(::Type{T}, ws::Workspace, m::Int, n::Int,
                                    left::Bool) where {T}
    return workspace_buffer(T, ws, left ? m : n, left ? n : m)
end

"""
    sycong_workspace_size(T, trans, m, n[, alg]) -> Int

The number of bytes of workspace that `sycong!` and `hecong!` with the
algorithm `alg` need for `A` of order `m` and `C` of order `n` in the
compute type `T`: the part of the intermediate `Y` of one panel, `m b`
elements of `T` for `b = min(n, 256)` (`CONGRUENCE_PANEL`), at a 64-byte
boundary, and after it the largest of the workspaces of the composed
`symm!` (`symm_workspace_size`), `gemmt!` (`gemmt_workspace_size`) and
`gemm!` (`gemm_workspace_size`) on the panel, and for the calls with `'N'`
that take the register tiles, at least the bytes of the tiles. Without `alg` the query sizes a call without an algorithm, which runs [`Fast`](@ref). The reproducible default is the default algorithm for arrays of element type `T`. Negative
dimensions or a byte count above `typemax(Int)` raise an `ArgumentError`, as
does an algorithm that the kernels do not accept.
For a non-bits compute type such as `BigFloat`, typed intermediates use
separate arrays and contribute zero bytes to this query.
"""
function sycong_workspace_size(::Type{T}, trans::AbstractChar, m::Integer, n::Integer,
                               alg::Algorithm=plain_algorithm()) where {T}
    (m >= 0 && n >= 0) || throw_workspace_dims(:sycong_workspace_size, m, n)
    alg isa Split && return split_workspace_size(T, trans, m, n, alg)
    bytes = panel_workspace_size(T, trans, m, n, alg, CONGRUENCE_PANEL)
    # The small routes take orders up to 64; larger orders, including those
    # beyond Int, take the composition.
    (is_blas_type(T) && m <= typemax(Int) && n <= typemax(Int)) || return bytes
    route = congruence_small_route(alg, T, !(op_flag(trans, T) isa NoTrans), Int(m), Int(n))
    route === :composition && return bytes
    return max(bytes, small_congruence_bytes(T, route, Int(m), Int(n)))
end

# The composition in panels of `panel` columns or rows of C.
function panel_workspace_size(::Type{T}, trans::AbstractChar, m::Integer, n::Integer,
                              alg::Algorithm, panel::Int) where {T}
    check_congruence_algorithm(:sycong!, alg, NoElements{T}())
    left = !(op_flag(trans, T) isa NoTrans)
    b = min(n, panel)
    # A query is monotone in the dimensions, so the largest panel shapes
    # bound every panel.
    inner = max(symm_workspace_size(T, left ? 'L' : 'R', left ? m : b, left ? b : m, alg),
                gemmt_workspace_size(T, b, m, alg),
                gemm_workspace_size(T, left ? n : b, left ? b : n, m, alg))
    total = intermediate_bytes(T, m, b) + inner
    total <= typemax(Int) || throw_workspace_dims(:sycong_workspace_size, m, n)
    return Int(total)
end

# The split congruence: H of m² and Y of m n elements of the compute type,
# each at a 64-byte boundary, and the larger of the workspaces of `trmm!`
# and of the rank-2k product, with `p` as the algorithm of `trmm!`. The
# product from the left has op(A) = A, and its bytes are those of a product
# with this flag (`trmm_workspace_bytes`).
function split_workspace_size(::Type{T}, trans::AbstractChar, m::Integer, n::Integer,
                              alg::Split,
                              p::Algorithm=triangular_product_algorithm(alg.inner,
                                                                        widened(alg, T))) where {T}
    check_congruence_algorithm(:sycong!, alg.inner, NoElements{T}())
    left = !(op_flag(trans, T) isa NoTrans)
    S = widened(alg, T)
    product = left ? trmm_workspace_bytes(S, 'L', m, n, p, Sys.ARCH, NoTrans()) :
              trmm_workspace_size(S, 'R', n, m, p)
    inner = max(product, gemmt_workspace_size(S, n, m, alg.inner))
    total = intermediate_bytes(S, m, m) + intermediate_bytes(S, m, n) + inner
    total <= typemax(Int) || throw_workspace_dims(:sycong_workspace_size, m, n)
    return Int(total)
end

# Only the symmetric forms can scale C by a complex β.
function congruence_scale_depth(f, ::Type{T}, n::Integer) where {T}
    S = f === sycong! || f === sy2cong! ? T : real(T)
    return rounding_depth(scal!, Reference(), S, n)
end

# The depth of the composition: that of the product Y and that of gemmt! on
# Y with inner dimension m; the error of Y reaches C through |op(U)|, and the
# two bounds compose to γ(D1 + D2).
function rounding_depth(f::CongruenceKernel, alg::Algorithm, ::Type{T}, m::Integer,
                        n::Integer) where {T<:Number}
    check_dims(m, n)
    (m == 0 || n == 0) && return congruence_scale_depth(f, T, n)
    return checked_depth_sum(rounding_depth(symm!, alg, T, m, n, m),
                             rounding_depth(gemmt!, alg, T, n, m))
end
# The split congruence: that of `trmm!` of order m and that of the rank-2k
# product with inner dimension m; |H| + |H|ᴴ = |A| elementwise, so the bound
# keeps the form of the composition. The halving is exact unless its result
# is subnormal.
function rounding_depth(f::CongruenceKernel, alg::Split, ::Type{T}, m::Integer,
                        n::Integer) where {T<:Number}
    check_dims(m, n)
    (m == 0 || n == 0) && return congruence_scale_depth(f, T, n)
    p = triangular_product_algorithm(alg.inner, T)
    return checked_depth_sum(rounding_depth(trmm!, p, T, m),
                             rounding_depth(syr2k!, alg.inner, T, n, m))
end
