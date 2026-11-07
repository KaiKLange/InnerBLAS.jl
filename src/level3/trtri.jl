"""
    InnerBLAS.trtri!(uplo, diag, A[, ws][, alg]) -> (A, info)

Overwrite the triangle `uplo` of the triangular `A` with that of its
inverse, the `trtri` of LAPACK: `'U'` for an upper and `'L'` for a lower
triangular `A`, and `diag == 'U'` for an implicit unit diagonal, which is
not read or written, as that of the inverse is one. The other triangle is
not read or written. `info` is 0 when the inverse was computed, and
otherwise, for `diag == 'N'`, the index of the first diagonal element that
is exactly zero; `A` is then unchanged.

The element type `T` of `A` must satisfy [`factorization_supported`](@ref):
Float16, Float32, Float64 and their complex types, and with the ForwardDiff
extension real dual numbers of these, whose branches read their values. The
inverse is computed in `T` in the stated order of LAPACK's `trti2`. For an
upper triangular `A` the columns are taken in increasing order: for column
`j`, the diagonal element becomes `x = divide(1, A[j, j])` and each element
`i < j`, in increasing `i`, becomes `scale(-x, s)`, with `s` the product of
row `i` of the inverse of the leading block computed so far with the column
of `A` above the diagonal, accumulated from zero with `fma_dot` from the
diagonal outward, the order of the reference [`trmv!`](@ref); with a unit
diagonal `x` is one. A lower triangular `A` takes the columns in decreasing
order, with the inverse of the trailing block and the elements in decreasing
order. [`Reference`](@ref) is this order with scalar loops, and
[`Vectorized`](@ref) computes the products with the vectorized `trmv!`
and the scaling with `scal!`, which give the same bits.

The blocked algorithm [`Blocked`](@ref)`(nb, update, solve, panel)`, the
`trtri` of LAPACK, takes the block columns of `nb` columns in the same
order: for an upper `A`, the block column above the diagonal block becomes
the product of the inverse of the leading block with it, by
[`trmm!`](@ref) with `α = 1` and the algorithm `panel`, and then the
solution of `X * A22 = -W` with the diagonal block `A22`, by
[`trsm!`](@ref) with `α = -1` and the algorithm `solve`; the diagonal
block is then inverted in the order above with `panel`. A `panel` that is a
[`BySize`](@ref) of `gemm!`, or [`Tuned`](@ref)`()`, which stands for the
`BySize` of [`tuned_profile`](@ref), serves the products of `trmm!` with its
tile, with the bits of the default `Vectorized`, and the diagonal blocks are
inverted by that `Vectorized`. A lower `A` takes the block columns from the
last, with the trailing block. `update` is not
used; it is the algorithm of the product of [`potri!`](@ref), which takes
the same `Blocked`. The bits are those of the composition: every algorithm
of `trsm!` gives the bits of its reference, and those of `trmm!` and
`trmv!` that `panel` names give the reference order for these products, so
the bits depend on `nb` only, and `nb >= n` gives the bits of the
reference.

The bound of the residual is that of the theory, chapter "Factorizations,
inverses and solves": `|X A - I| <= K γ(D) |X| |A|` elementwise, with `D`
of [`rounding_depth`](@ref). The workspace holds the buffers of `trsm!`,
[`trtri_workspace_size`](@ref) bytes; a `solve` that needs one, such as
[`Packed`](@ref), raises an `ArgumentError` without it, where a
[`Sided`](@ref) `solve` counts only its right side, the side of the solves.
The products by
`trmm!` take the workspace when it also holds their packed blocks,
[`trmm_workspace_size`](@ref)`(T, 'L', rows, nb, panel)` bytes for the
rows beside a block, with the same bits; on the Xeon, with `Tuned()`, a
workspace of `trmm_workspace_size(T, 'L', n, nb, tuned_profile(T).bysize)`
bytes took the complex inverses of order 1024 from 0.92 to 1.2 times LAPACK
to 0.72 to 0.9 times. An empty `A`
returns `(A, 0)`. Raises a `DimensionMismatch` if `A` is not square, and
an `ArgumentError` for an invalid flag, for arrays with offset axes, for
an unsupported element type, for an algorithm other than these, for
inner algorithms that `trsm!` or `trmm!` do not accept, and for a
workspace of fewer bytes than the query. `alg` defaults to
[`default_algorithm(trtri!, A)`](@ref default_algorithm).
[`Fast`](@ref) selects this default, retaining its singularity preflight,
workspace requirements and arithmetic; with a profile it takes the
profile's algorithms for `update` and `solve` and its `BySize` as `panel`,
with the same bits.
"""
function trtri!(uplo::AbstractChar, diag::AbstractChar, A::AbstractMatrix,
                alg::Algorithm=default_algorithm(trtri!, A))
    return trtri_checked!(uplo_flag(uplo), diag_flag(diag), A, nothing, alg)
end
function trtri!(uplo::AbstractChar, diag::AbstractChar, A::AbstractMatrix, ws::Workspace,
                alg::Algorithm=default_algorithm(trtri!, A))
    return trtri_checked!(uplo_flag(uplo), diag_flag(diag), A, ws, alg)
end

function trtri_checked!(uplo::UpLo, unit::Bool, A::AbstractMatrix,
                        ws::Union{Workspace,Nothing}, alg::Algorithm)
    check_arrays(:trtri!, A)
    n = check_square(:trtri!, A)
    T = eltype(A)
    factorization_supported(T) || throw_factorization_type(:trtri!, T)
    alg = resolve_tuned_panel(resolve_tuned(factorization_roles(trtri!, alg), T), T)
    alg = resolve_factorization(trtri!, alg, T)
    check_trtri_algorithm(:trtri!, alg, A)
    ws === nothing && trtri_needs_workspace(alg) &&
        throw_factorization_workspace(:trtri!, alg)
    ws === nothing || check_workspace(:trtri!, ws, trtri_workspace_size(T, n, alg))
    n == 0 && return (A, 0)
    info = unit ? 0 : zero_diagonal(A, n)
    info == 0 || return (A, info)
    trtri_kernel!(alg, uplo isa Lower, unit, A, n, ws)
    return (A, 0)
end

function check_square(kernel::Symbol, A::AbstractMatrix)
    m, n = size(A)
    m == n && return n
    throw(DimensionMismatch("$kernel: A has size $m × $n; A must be square"))
end

# The index of the first diagonal element that is exactly zero, or 0; the
# value of a dual number decides.
function zero_diagonal(A::AbstractMatrix, n::Int)
    @inbounds for j in 1:n
        iszero(branch_value(A[j, j])) && return j
    end
    return 0
end

check_trtri_algorithm(::Symbol, ::Reference, A::AbstractMatrix) = nothing
check_trtri_algorithm(kernel::Symbol, alg::Vectorized, A::AbstractMatrix) =
    check_algorithm(kernel, alg, A)
function check_trtri_algorithm(kernel::Symbol, alg::Blocked, A::AbstractMatrix)
    check_native(kernel, alg)
    check_solve_algorithm(alg.solve, A)
    if alg.panel isa BySize
        check_vectorized(kernel, A)
    else
        alg.panel isa Union{Reference,Vectorized} || throw_algorithm(kernel, alg.panel)
        check_trtri_algorithm(kernel, alg.panel, A)
    end
    return nothing
end

# A `BySize` panel of `trtri!` and `potri!` serves the products of `trmm!`,
# which it gives the bits of the default `Vectorized`; the diagonal blocks
# are inverted by that `Vectorized`. A `Tuned()` panel stands for the
# `BySize` of the profile.
inversion_panel(alg::BySize, ::Type{T}) where {T} = default_triangular(T)
inversion_panel(alg::Algorithm, ::Type) = alg
resolve_tuned_panel(alg::Algorithm, ::Type) = alg
resolve_tuned_panel(alg::Blocked, ::Type{T}) where {T} =
    alg.panel isa Tuned ?
    Blocked(alg.nb, alg.update, alg.solve, tuned_algorithm(T); crossover=alg.crossover) : alg
check_trtri_algorithm(kernel::Symbol, alg::Algorithm, A::AbstractMatrix) =
    throw_algorithm(kernel, alg)

# `trtri!` solves from the right only.
trtri_needs_workspace(alg::Blocked) = needs_workspace(alg.solve, Val(false))
trtri_needs_workspace(::Algorithm) = false

"""
    trtri_workspace_size(T, n[, alg]) -> Int

The number of bytes of workspace that `trtri!` with the algorithm `alg` can
use for `A` of order `n` and element type `T`: the maximum over the block
columns of the [`Blocked`](@ref) algorithm of [`trsm_workspace_size`](@ref)
for the solve from the right with the diagonal block and of
[`trmm_workspace_size`](@ref) for the product from the left with the inverse
beside it, whose packed blocks give the same bits, and 0 for the unblocked
algorithms. The rules of [`gemm_workspace_size`](@ref) apply,
with the checks of `trtri!`.
"""
function trtri_workspace_size(::Type{T}, n::Integer, alg::Algorithm=default_trtri(T)) where {T}
    n >= 0 || throw_named_workspace_dims(:trtri_workspace_size, :n => n)
    alg = resolve_tuned_panel(resolve_tuned(factorization_roles(trtri!, alg), T), T)
    alg = resolve_factorization(trtri!, alg, T)
    check_trtri_algorithm(:trtri!, alg, NoElements{T}())
    alg isa Blocked || return 0
    n <= typemax(Int) || throw_named_workspace_dims(:trtri_workspace_size, :n => n)
    n = Int(n)
    bytes = 0
    j0 = 1
    while j0 <= n
        j1 = block_end(j0, alg.nb, n)
        rows = max(j0 - 1, n - j1)
        if rows > 0
            b = j1 - j0 + 1
            bytes = max(bytes, trsm_workspace_size(T, 'R', rows, b, alg.solve),
                        trmm_workspace_size(T, 'L', j0 - 1, b, alg.panel),
                        trmm_workspace_size(T, 'L', n - j1, b, alg.panel))
        end
        j1 == n && break
        j0 = j1 + 1
    end
    return bytes
end

# The last index of the block of `nb` indices from `j0` among `1:n`, without
# overflow for an `nb` or an `n` near `typemax(Int)`; the loops of the
# queries end after the block that ends at `n`, whose successor `n + 1`
# would overflow for `n = typemax(Int)`.
@inline block_end(j0::Int, nb::Int, n::Int) = j0 - 1 + min(nb, n - j0 + 1)

"""
    trtri_kernel!(alg, lower, unit, A, n, ws)

Invert the triangle of the nonempty `A` of order `n` in place, after the
check of the diagonal. Methods are defined per algorithm; the unblocked
kernels are in `src/reference/trtri.jl`.
"""
function trtri_kernel! end

# The blocked kernel: the block columns in the order of LAPACK's trtri, on
# disjoint views of A. For an upper A, block column j0:j1 above the diagonal
# block is multiplied by the inverse of the leading block from the left and
# solved with the diagonal block from the right; then the diagonal block is
# inverted. A lower A takes the blocks from the last, with the trailing
# block.
function trtri_kernel!(alg::Blocked, lower::Bool, unit::Bool, A::AbstractMatrix, n::Int,
                       ws::Union{Workspace,Nothing})
    T = eltype(A)
    nb = alg.nb
    d = unit ? 'U' : 'N'
    blocks = cld(n, nb)
    for s in 1:blocks
        b = lower ? blocks - s + 1 : s
        j0 = (b - 1) * nb + 1
        j1 = min(b * nb, n)
        block = j0:j1
        D = view(A, block, block)
        rest = lower ? ((j1 + 1):n) : (1:(j0 - 1))
        if !isempty(rest)
            X = view(A, rest, rest)
            W = view(A, rest, block)
            compose_trtri_product!(lower ? 'L' : 'U', d, X, W, ws, alg.panel)
            compose_trtri_solve!(lower ? 'L' : 'U', d, D, W, ws, alg.solve)
        end
        trtri_kernel!(inversion_panel(alg.panel, T), lower, unit, D, j1 - j0 + 1, nothing)
    end
    return nothing
end

# The vectorized inverse by groups of TRTRI_GROUP columns in the order of
# the columns, then the columns left one at a time, with the operations of
# trmv! and scal! on each column (`trtri_group!`), by vectors of W rows.
@noinline function trtri_groups!(::Vectorized{W}, lower::Bool, unit::Bool,
                                 A::AbstractMatrix{T}, n::Int) where {W,T}
    G = TRTRI_GROUP
    a = ColumnAddress(A)
    GC.@preserve A begin
        s = 1
        while s <= n
            if s + G - 1 <= n
                trtri_group!(Val(W), Val(G), lower, unit, a, n, s)
                s += G
            else
                trtri_group!(Val(W), Val(1), lower, unit, a, n, s)
                s += 1
            end
        end
    end
    return nothing
end
# The columns of a group. On a Xeon W-2145 groups of 8 columns took up to
# 1.3 times as long at order 64 for a real type and groups of 2 columns 1.2
# to 1.4 times. The number changes the speed and not the bits.
const TRTRI_GROUP = 4

# The G columns from position s of the order of the columns. Their diagonal
# elements are inverted first; each column then reads the inverted diagonal
# elements of the columns before it only. The rows beyond the group take
# vectors of W rows, in the order in which trmv! writes them (upper:
# increasing, lower: decreasing), each in registers for all the columns:
# the terms of the columns before the group, from the diagonal term of the
# row on, then for each column in turn the terms of the group's columns
# before it, from their finished elements, and the scaling, as `scale`.
# A vector reads only its own rows of the inverse and the rows of the
# columns of the group from its own on, which no earlier vector writes. The
# rows of the group then take their elements one at a time, in that order,
# from the original elements of their columns.
@inline function trtri_group!(::Val{W}, ::Val{G}, lower::Bool, unit::Bool,
                              a::ColumnAddress{T}, n::Int, s::Int) where {W,G,T}
    cs = ntuple(@inline(k -> lower ? n - s - k + 2 : s + k - 1), Val(G))
    unit && return trtri_group!(Val(W), lower, true, a, n, cs,
                                ntuple(@inline(_ -> -one(real(T))), Val(G)))
    return trtri_group!(Val(W), lower, false, a, n, cs,
                        ntuple(@inline(k -> trtri_pivot!(a, cs[k])), Val(G)))
end
@inline function trtri_group!(::Val{W}, lower::Bool, unit::Bool, a::ColumnAddress{T},
                              n::Int, cs::NTuple{G,Int}, as::Tuple) where {W,G,T}
    if lower
        i1 = n
        while i1 > cs[1]
            i = max(cs[1] + 1, i1 - W + 1)
            trtri_group_rows!(Val(W), Val(G), true, unit, a, i, i1 - i + 1, cs, as)
            i1 = i - 1
        end
    else
        i = 1
        while i < cs[1]
            rows = min(W, cs[1] - i)
            trtri_group_rows!(Val(W), Val(G), false, unit, a, i, rows, cs, as)
            i += rows
        end
    end
    R = real(T)
    @inbounds for k in 2:G
        c = cs[k]
        for q in 1:(k - 1)
            i = cs[q]
            acc = zero(T)
            for p in (lower ? (i:-1:(c + 1)) : (i:(c - 1)))
                x = p == i && unit ? one(R) : a[i, p]
                acc = fma_dot(acc, x, a[p, c])
            end
            unsafe_store!(pointer(a, i, c), scale(as[k], acc))
        end
    end
    return nothing
end
# The reciprocal of diagonal element j, stored, and the scalar of its
# column, as `trtri_diagonal!` for a diagonal that is not unit.
@inline function trtri_pivot!(a::ColumnAddress{T}, j::Int) where {T}
    x = divide(one(T), @inbounds(a[j, j]))
    unsafe_store!(pointer(a, j, j), x)
    return -x
end
# The `rows` rows from row i beyond the group, rows <= W, as one vector per
# column.
@inline function trtri_group_rows!(::Val{W}, ::Val{G}, lower::Bool, unit::Bool,
                                   a::ColumnAddress{T}, i::Int, rows::Int,
                                   cs::NTuple{G,Int}, as::Tuple) where {W,G,T}
    V = Vec{W,real(T)}
    count = rows == W ? nothing : rows
    ts = ntuple(@inline(_ -> zero_parts(Val(W), T)), Val(G))
    # The steps of the rows of the vector: lane l takes the steps from its
    # own row on.
    for q in 1:rows
        p = lower ? i + rows - q : i + q - 1
        x = trtri_triangle_load(V, a, i, p, rows, lower, unit)
        rs = lane_rows(Val(W), i)
        active = lower ? rs >= p : rs <= p
        # Row p's lane holds a unit diagonal element; no lane is row 0.
        ts = trtri_masked_steps(ts, x, a, p, cs, active, rs == ifelse(unit, p, 0))
    end
    # The steps of the columns before the group beyond the vector.
    ps = lower ? ((i - 1):-1:(cs[1] + 1)) : ((i + rows):(cs[1] - 1))
    for p in ps
        ts = trtri_full_steps(ts, panel_load(V, a, i, p, count), a, p, cs)
    end
    fins = trtri_group_finish(ts, as, a, cs)
    for k in 1:G
        panel_store!(a, i, cs[k], fins[k], count)
    end
    return nothing
end
@inline lane_rows(::Val{W}, i::Int) where {W} =
    Vec{W,Int}(ntuple(@inline(l -> i + l - 1), Val(W)))
# Column p of the vector's rows from row p on (lower) or up to row p
# (upper), zeros in the other lanes, with 1 on the diagonal for a unit
# triangle.
@inline function trtri_triangle_load(::Type{Vec{W,F}}, a::ColumnAddress{T}, i::Int, p::Int,
                                     rows::Int, lower::Bool, unit::Bool) where {W,F,T}
    rs = lane_rows(Val(W), i)
    ins = (rs <= i + rows - 1) & (lower ? rs >= p : rs <= p)
    unit && (ins &= rs != p)
    if T <: Real
        x = vload(Vec{W,T}, pointer(a, i, p), ins)
        return unit ? vifelse(rs == p, one(Vec{W,T}), x) : x
    end
    rs2 = Vec{2W,Int}(ntuple(@inline(k -> i + (k - 1) >> 1), Val(2W)))
    ins2 = (rs2 <= i + rows - 1) & (lower ? rs2 >= p : rs2 <= p)
    unit && (ins2 &= rs2 != p)
    xr, xi = deinterleave(vload(Vec{2W,F}, Ptr{F}(pointer(a, i, p)), ins2))
    return unit ? (vifelse(rs == p, one(Vec{W,F}), xr), xi) : (xr, xi)
end
# Step p of the chains of all columns, the lanes of `active` only. The lane
# of a unit diagonal element, `diagonal`, takes the real 1 of the reference.
@inline trtri_masked_steps(ts::NTuple{G,Any}, x, a::ColumnAddress, p::Int,
                           cs::NTuple{G,Int}, active, diagonal) where {G} =
    ntuple(Val(G)) do k
        @inline
        b = panel_broadcast(typeof(first_part(x)), @inbounds(a[p, cs[k]]))
        return trtri_select(active, trtri_step(ts[k], x, b, diagonal), ts[k])
    end
@inline trtri_full_steps(ts::NTuple{G,Any}, x, a::ColumnAddress, p::Int,
                         cs::NTuple{G,Int}) where {G} =
    ntuple(@inline(k -> trtri_step(ts[k], x, panel_broadcast(typeof(first_part(x)),
                                                             @inbounds(a[p, cs[k]])))),
           Val(G))
@inline trtri_select(m, t::V, s::V) where {V<:Vec} = vifelse(m, t, s)
@inline trtri_select(m, (tr, ti)::Tuple{V,V}, (sr, si)::Tuple{V,V}) where {V<:Vec} =
    (vifelse(m, tr, sr), vifelse(m, ti, si))
@inline trtri_step(t::V, x::V, b::V) where {V<:Vec} = fma(x, b, t)
@inline trtri_step((tr, ti)::Tuple{V,V}, (xr, xi)::Tuple{V,V},
                    (br, bi)::Tuple{V,V}) where {V<:Vec} =
    split_fma(Val(false), tr, ti, xr, xi, br, bi)
@inline trtri_step(t::V, x::V, b::V, diagonal) where {V<:Vec} = trtri_step(t, x, b)
# One FMA per component in the lanes of `diagonal`, where `xr` holds 1:
# the product of the zero imaginary part would turn an infinite `b` into NaN.
@inline function trtri_step((tr, ti)::Tuple{V,V}, (xr, xi)::Tuple{V,V},
                            (br, bi)::Tuple{V,V}, diagonal) where {V<:Vec}
    sr, si = trtri_step((tr, ti), (xr, xi), (br, bi))
    return (vifelse(diagonal, fma(xr, br, tr), sr), vifelse(diagonal, fma(xr, bi, ti), si))
end
# The columns of the group in turn: the terms of the finished columns before
# it, then the scaling.
@generated function trtri_group_finish(ts::NTuple{G,Any}, as::Tuple, a::ColumnAddress,
                                       cs::NTuple{G,Int}) where {G}
    body = Expr[]
    names = [Symbol(:t, k) for k in 1:G]
    fins = [Symbol(:f, k) for k in 1:G]
    for k in 1:G
        push!(body, :($(names[k]) = ts[$k]))
    end
    for k in 1:G
        push!(body, :($(fins[k]) = trtri_scale(as[$k], $(names[k]))))
        for m in (k + 1):G
            b = :(panel_broadcast(typeof(first_part($(fins[k]))),
                                  @inbounds(a[cs[$k], cs[$m]])))
            push!(body, :($(names[m]) = trtri_step($(names[m]), $(fins[k]), $b)))
        end
    end
    return quote
        $(Expr(:meta, :inline))
        $(body...)
        return ($(fins...),)
    end
end
@inline trtri_scale(β::Real, t::V) where {V<:Vec} = V(β) * t
@inline trtri_scale(β::Number, (tr, ti)::Tuple{V,V}) where {V<:Vec} = split_scale(β, tr, ti)

# The product of the block column by the inverse of the blocks beside it,
# with the workspace when it holds the packed blocks of `trmm!`, which give
# the same bits.
@inline function compose_trtri_product!(uplo::Char, diag::Char, X::AbstractMatrix{T},
                                        W::AbstractMatrix{T}, ws::Union{Workspace,Nothing},
                                        alg::Algorithm) where {T}
    o = one(real(T))
    (ws === nothing || length(ws) < trmm_workspace_size(T, 'L', size(W)..., alg)) &&
        return trmm!('L', uplo, 'N', diag, o, X, W, alg)
    return trmm!('L', uplo, 'N', diag, o, X, W, ws, alg)
end
@inline function compose_trtri_solve!(uplo::Char, diag::Char, A::AbstractMatrix{T},
                                      B::AbstractMatrix{T}, ws::Union{Workspace,Nothing},
                                      alg::Algorithm) where {T}
    ws === nothing && return trsm!('R', uplo, 'N', diag, -one(real(T)), A, B, alg)
    return trsm!('R', uplo, 'N', diag, -one(real(T)), A, B, ws, alg)
end

# The default algorithm: the blocks of DEFAULT_FACTORIZATION_NB columns with
# the defaults of gemm! (for potri!), trsm! and the triangular products.
default_algorithm(::typeof(trtri!), A::AbstractMatrix{T}) where {T<:BlasFloat} =
    default_trtri(T)
default_algorithm(::typeof(trtri!), A::AbstractMatrix) = Reference()
function default_trtri(::Type{T}) where {T}
    is_blas_type(T) || return Reference()
    return Blocked(DEFAULT_FACTORIZATION_NB, default_gemm(T), default_trsm(T),
                   default_triangular(T))
end

# The depth (theory, chapter "Factorizations, inverses and solves"): for the
# unblocked algorithms, the depth Dy of the product of order n - 1, then
# max(Dy, 2) for a real type, the reciprocal and the scaling, and Dy + 6 for
# a complex one, the bound of the Smith reciprocal and of the complex
# scaling. For Blocked, the largest over the block columns of the depth of
# the unblocked inverse of the diagonal block and of the sum of the depths
# of the product with the inverse of the leading or trailing block and of
# the solve with the diagonal block. The underflow weight is that of the
# product, or of the product and the solve for a block column. For a complex
# type the weight of the product is multiplied by √2: the bounds of the
# scaling or of the solve contain the modulus of the computed product, which
# carries its allowance, and (1 + √2 γ(c)) (1 + γ(a)) <= √2 (1 + γ(D)) for
# the depth a of the product and the depth c that follows it. The tests add
# the error of the scaling or the division, which reaches the residual
# multiplied by the diagonal element: max |A[j, j]| for a real type and
# 2√2 max |A[j, j]| for a complex one.
function rounding_depth(::typeof(trtri!), alg::Union{Reference,Vectorized}, ::Type{T},
                        n::Integer) where {T<:Number}
    check_dims(n)
    n == 0 && return 0
    Dy = rounding_depth(trmv!, alg, T, Int(n) - 1)
    return T <: Complex ? Dy + 6 : max(Dy, 2)
end
# A `BySize` or `Tuned()` panel inverts the diagonal blocks with the default
# `Vectorized`, or the reference for other element types.
panel_inversion(::Type{T}) where {T} = is_blas_type(T) ? default_triangular(T) : Reference()
rounding_depth(f::typeof(trtri!), ::Union{BySize,Tuned}, ::Type{T},
               n::Integer) where {T<:Number} = rounding_depth(f, panel_inversion(T), T, n)
underflow_weight(f::typeof(trtri!), ::Union{BySize,Tuned}, ::Type{T},
                 n::Integer) where {T<:Number} = underflow_weight(f, panel_inversion(T), T, n)
function rounding_depth(::typeof(trtri!), alg::Blocked, ::Type{T}, n::Integer) where {T<:Number}
    alg = resolve_factorization(trtri!, alg, T)
    check_dims(n)
    D = 0
    j0 = 1
    while j0 <= n
        j1 = min(j0 + alg.nb - 1, Int(n))
        b = j1 - j0 + 1
        D = max(D, rounding_depth(trtri!, alg.panel, T, b))
        rows = max(j0 - 1, Int(n) - j1)
        rows == 0 || (D = max(D, rounding_depth(trmm!, alg.panel, T, rows) +
                                 rounding_depth(trsm!, Reference(), T, b)))
        j0 = j1 + 1
    end
    return D
end

function underflow_weight(::typeof(trtri!), alg::Union{Reference,Vectorized}, ::Type{T},
                          n::Integer) where {T<:Number}
    check_dims(n)
    n <= 1 && return 0
    w = underflow_weight(trmv!, alg, T, Int(n) - 1)
    return T <: Complex ? mul_up(SQRT2_UP, up(w)) : w
end
function underflow_weight(::typeof(trtri!), alg::Blocked, ::Type{T},
                          n::Integer) where {T<:Number}
    alg = resolve_factorization(trtri!, alg, T)
    check_dims(n)
    μ = 0.0
    j0 = 1
    while j0 <= n
        j1 = min(j0 + alg.nb - 1, Int(n))
        b = j1 - j0 + 1
        μ = max(μ, Float64(underflow_weight(trtri!, alg.panel, T, b)))
        rows = max(j0 - 1, Int(n) - j1)
        if rows > 0
            p = up(underflow_weight(trmm!, alg.panel, T, one(real(T)), rows))
            T <: Complex && (p = mul_up(SQRT2_UP, p))
            w = add_up(p, up(underflow_weight(trsm!, Reference(), T, -one(real(T)), b)))
            μ = max(μ, w)
        end
        j0 = j1 + 1
    end
    return μ
end
