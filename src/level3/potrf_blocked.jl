# The blocked kernel of `potrf!`: the composition of the panel, `trsm!` and
# `herk!` over block columns of `nb` columns, on disjoint views of `A`. The
# bits are those of `potrf_reference!` with the same `nb` for every accepted
# inner algorithm: every algorithm of `trsm!` gives the bits of its
# reference, and `herk!` gives the bits of its reference for `k <= kc`,
# which `check_potrf_algorithm` ensures for the block width.

function potrf_kernel!(alg::Blocked, uplo::UpLo, A::AbstractMatrix, n::Int,
                       ws::Union{Workspace,Nothing})
    T = eltype(A)
    lower = uplo isa Lower
    nb = alg.nb
    j0 = 1
    while j0 <= n
        j1 = min(j0 + nb - 1, n)
        info = potrf_block_panel!(uplo, A, j0, j1)
        info == 0 || return info
        j1 == n && break
        block, rest = j0:j1, (j1 + 1):n
        diagonal = view(A, block, block)
        trailing = view(A, rest, rest)
        if lower
            panel = view(A, rest, block)
            compose_trsm!('R', 'L', diagonal, panel, ws, alg.solve)
            compose_herk!('L', 'N', panel, trailing, ws, alg.update)
        else
            panel = view(A, block, rest)
            compose_trsm!('L', 'U', diagonal, panel, ws, alg.solve)
            compose_herk!('U', 'C', panel, trailing, ws, alg.update)
        end
        j0 = j1 + 1
    end
    return 0
end

# The diagonal block of the blocked form. For a matrix of a BLAS type with
# unit-stride columns, the elements below the pivot of each column (lower)
# or to its right (upper) run by vectors (`potrf_panel_vectors!`); otherwise
# the scalar panel of the reference.
@inline function potrf_block_panel!(uplo::UpLo, A::AbstractMatrix{T}, j0::Int,
                                    j1::Int) where {T}
    T <: BlasFloat && layout(A) isa UnitStride &&
        return uplo isa Lower ? potrf_panel_vectors!(Val(panel_width(T)), true, A, j0, j1) :
               potrf_panel_vectors!(Val(upper_width(T)), false, A, j0, j1)
    return potrf_panel!(uplo, A, j0, j1)
end

# The scalar panel with the elements below each pivot (lower) or to its
# right (upper) by vectors of W: each element starts from its value,
# subtracts `L[i, p] conj(L[j, p])` (lower) or `conj(U[p, j]) U[p, i]`
# (upper) for increasing p by `fma` on components, as `fma_dot`, and is
# divided by the conjugated pivot as `divide` divides (`left_divide` for a
# complex type), the operations of the scalar panel, so the bits are the
# same. The lower panel loads its terms from the columns by vectors, the
# upper one along the rows one element per lane. At order 64 a lower
# Float64 factorization took 15 us against 39 us.
@noinline function potrf_panel_vectors!(::Val{W}, lower::Bool, A::AbstractMatrix{T},
                                        j0::Int, j1::Int) where {W,T}
    R = real(T)
    a = ColumnAddress(A)
    GC.@preserve A begin
        @inbounds for j in j0:j1
            s = zero(T)
            for p in j0:(j - 1)
                s = lower ? fma_dot(s, a[j, p], conj(a[j, p])) :
                    fma_dot(s, conj(a[p, j]), a[p, j])
            end
            d = fma(-one(R), real(s), real(a[j, j]))
            branch_value(d) > 0 || return j
            pivot = T(sqrt(d))
            unsafe_store!(pointer(a, j, j), pivot)
            c = conj(pivot)
            i = j + 1
            if lower
                while i + PANEL_VECTORS * W - 1 <= j1
                    potrf_panel_rows!(Val(W), Val(PANEL_VECTORS), a, i, j, j0, c)
                    i += PANEL_VECTORS * W
                end
            end
            while i + W - 1 <= j1
                if lower
                    potrf_panel_rows!(Val(W), Val(1), a, i, j, j0, c)
                else
                    potrf_panel_columns!(Val(W), a, i, j, j0, c)
                end
                i += W
            end
            if lower && i <= j1
                potrf_panel_rows!(Val(W), Val(1), a, i, j, j0, c, j1 - i + 1)
                i = j1 + 1
            end
            while i <= j1
                if lower
                    t = a[i, j]
                    for p in j0:(j - 1)
                        t = fma_dot(t, -a[i, p], conj(a[j, p]))
                    end
                    unsafe_store!(pointer(a, i, j), divide(t, c))
                else
                    t = a[j, i]
                    for p in j0:(j - 1)
                        t = fma_dot(t, -conj(a[p, j]), a[p, i])
                    end
                    unsafe_store!(pointer(a, j, i), divide(t, c))
                end
                i += 1
            end
        end
    end
    return 0
end
# U vectors of W rows from row i of the lower panel, the first `count` rows
# of one vector with an Int, as U independent chains of the operations of
# one vector (`panel_rows_step`), then divided by the conjugated pivot as
# `divide` divides.
@inline function potrf_panel_rows!(::Val{W}, ::Val{U}, a::ColumnAddress{T}, i::Int, j::Int,
                                   j0::Int, c::T, count=nothing) where {W,U,T}
    V = Vec{W,real(T)}
    ts = ntuple(@inline(u -> panel_load(V, a, i + (u - 1) * W, j, count)), Val(U))
    for p in j0:(j - 1)
        ts = panel_rows_step(Val(W), ts, a, i, p, panel_broadcast(V, conj(@inbounds(a[j, p]))),
                             count)
    end
    for u in 1:U
        panel_store!(a, i + (u - 1) * W, j, panel_divide(ts[u], c), count)
    end
    return nothing
end
@inline panel_divide(t::Vec{W,T}, c::T) where {W,T<:Real} = t / Vec{W,T}(c)
@inline panel_divide((tr, ti)::Tuple{V,V}, c::Complex) where {V<:Vec} = left_divide(tr, ti, c)

# Elements j, i, ..., j, i + W - 1 of the upper panel, along row j, each
# term's first factor the broadcast `-conj(U[p, j])`: the rows p of the
# terms in blocks of W, loaded as W parts of columns and transposed in
# registers (`transposed_block`), and the steps left one element per lane
# through the transposed address `at`.
@inline function potrf_panel_columns!(::Val{W}, a::ColumnAddress{T}, i::Int, j::Int,
                                      j0::Int, c::T) where {W,T<:Real}
    V = Vec{W,T}
    at = transposed(a)
    t = aget(NonUnitStride(), V, at, i, j)
    p = j0
    while p + W - 1 <= j - 1
        t = block_steps(t, transposed_block(Val(W), a, p, i), block_factors(V, a, p, j))
        p += W
    end
    while p <= j - 1
        t = fma(V(-@inbounds(a[p, j])), aget(NonUnitStride(), V, at, i, p), t)
        p += 1
    end
    yput!(NonUnitStride(), Strided{T}(pointer(a, j, 1), a.cs), i, t / V(c))
    return nothing
end
@inline function potrf_panel_columns!(::Val{W}, a::ColumnAddress{Complex{F}}, i::Int, j::Int,
                                      j0::Int, c::Complex{F}) where {W,F}
    V = Vec{W,F}
    at = transposed(a)
    t = asget(NonUnitStride(), V, at, i, j)
    p = j0
    while p + W - 1 <= j - 1
        t = block_steps(t, transposed_block(Val(W), a, p, i), block_factors(V, a, p, j))
        p += W
    end
    while p <= j - 1
        x = -conj(@inbounds(a[p, j]))
        ar, ai = asget(NonUnitStride(), V, at, i, p)
        t = split_fma(Val(false), t[1], t[2], V(real(x)), V(imag(x)), ar, ai)
        p += 1
    end
    tr, ti = left_divide(t[1], t[2], c)
    ysput!(NonUnitStride(), Strided{Complex{F}}(pointer(a, j, 1), a.cs), i, tr, ti)
    return nothing
end
# The broadcasts of `-conj(U[q, j])` for the W rows q of a block from p; a
# function of its own, since a closure over the loop's p would box it.
@inline block_factors(::Type{Vec{W,T}}, a::ColumnAddress{T}, p::Int,
                      j::Int) where {W,T<:Real} =
    ntuple(@inline(l -> Vec{W,T}(-@inbounds(a[p + l - 1, j]))), Val(W))
@inline function block_factors(::Type{Vec{W,F}}, a::ColumnAddress{Complex{F}}, p::Int,
                               j::Int) where {W,F}
    return ntuple(Val(W)) do l
        @inline
        x = -conj(@inbounds(a[p + l - 1, j]))
        return (Vec{W,F}(real(x)), Vec{W,F}(imag(x)))
    end
end

# Rows p, ..., p + W - 1 of the columns i, ..., i + W - 1 of `a`, as W
# vectors along the rows, or W pairs of vectors of parts: the columns loaded
# as vectors and transposed in registers.
@inline function transposed_block(::Val{W}, a::ColumnAddress{T}, p::Int,
                                  i::Int) where {W,T<:Real}
    cols = ntuple(@inline(k -> vload(Vec{W,T}, pointer(a, p, i + k - 1))), Val(W))
    return transpose_square(Val(W), cols)
end
@inline function transposed_block(::Val{W}, a::ColumnAddress{Complex{F}}, p::Int,
                                  i::Int) where {W,F}
    cols = ntuple(@inline(k -> deinterleave(vload(Vec{2W,F}, Ptr{F}(pointer(a, p, i + k - 1))))),
                  Val(W))
    re = transpose_square(Val(W), map(first, cols))
    im = transpose_square(Val(W), map(last, cols))
    return map(tuple, re, im)
end
# The W steps of a block in order: the broadcast factors `xs` times the rows,
# by `fma` on components, as `fma_dot`.
@generated function block_steps(t, rows::NTuple{W,Any}, xs::NTuple{W,Any}) where {W}
    body = Expr[]
    for l in 1:W
        if t <: Tuple
            push!(body, :(t = split_fma(Val(false), t[1], t[2], xs[$l][1], xs[$l][2],
                                        rows[$l][1], rows[$l][2])))
        else
            push!(body, :(t = fma(xs[$l], rows[$l], t)))
        end
    end
    return quote
        $(Expr(:meta, :inline))
        $(body...)
        return t
    end
end

# The composed calls, with the workspace when the caller passed one. The
# conjugate transpose of a real type is its transpose.
@inline function compose_trsm!(side::Char, uplo::Char, A::AbstractMatrix{T}, B::AbstractMatrix{T},
                               ws::Union{Workspace,Nothing}, alg::Algorithm) where {T}
    trans = T <: Complex ? 'C' : 'T'
    ws === nothing && return trsm!(side, uplo, trans, 'N', one(real(T)), A, B, alg)
    return trsm!(side, uplo, trans, 'N', one(real(T)), A, B, ws, alg)
end
@inline function compose_herk!(uplo::Char, trans::Char, A::AbstractMatrix{T},
                               C::AbstractMatrix{T}, ws::Union{Workspace,Nothing},
                               alg::Algorithm) where {T}
    t = trans == 'N' ? 'N' : T <: Complex ? 'C' : 'T'
    ws === nothing && return herk!(uplo, t, -one(real(T)), A, one(real(T)), C, alg)
    return herk!(uplo, t, -one(real(T)), A, one(real(T)), C, ws, alg)
end

# `Tuned()` as an inner algorithm stands for the profile's algorithm of the
# kernel, resolved once at the entry as the kernels resolve it
# (`src/tuned.jl`); a `Tuned` side of a `Sided` solve resolves in `trsm!`.
resolve_tuned(alg::Algorithm, ::Type{T}) where {T} = alg
resolve_tuned(alg::Blocked, ::Type{T}) where {T} =
    Blocked(alg.nb, alg.update isa Tuned ? tuned_algorithm(T) : alg.update,
            alg.solve isa Tuned ? tuned_trsm(T) : alg.solve, alg.panel;
            crossover=alg.crossover)
check_solve_algorithm(::Tuned, A::AbstractMatrix) = nothing

# The default algorithm: the blocks of DEFAULT_FACTORIZATION_NB columns with the
# defaults of herk! and trsm!, and the reference for other element types.
default_algorithm(::typeof(potrf!), A::AbstractMatrix{T}) where {T<:BlasFloat} =
    default_potrf(T)
function default_potrf(::Type{T}) where {T}
    is_blas_type(T) || return Reference()
    return Blocked(DEFAULT_FACTORIZATION_NB, default_gemm(T), default_trsm(T))
end

# The lanes of the upper panel: the elements of a row that the chunks of
# columns leave are scalar, so narrower vectors leave fewer. On a Xeon W-2145
# these widths took the least time at orders 16 to 512. The width changes the
# speed and not the bits.
upper_width(::Type{Float64}) = 4
upper_width(::Type{Float32}) = 8
upper_width(::Type{ComplexF64}) = 8
upper_width(::Type{ComplexF32}) = 4
