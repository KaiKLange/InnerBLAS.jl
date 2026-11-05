# The Unblocked kernel of `geqrf!`: the composition of nrm2, the kernel of
# scal!, gemv!('C') and gerc! with the inner algorithms, column by column. For each
# reflector, each column c to its right takes its product with the
# reflector, `w = conj(A[j, c])` plus the inner product of the rows below j
# with the reflector by the `product` algorithm, as an element of
# gemv!('C') with α = β = 1 computes it (`reflector_products`), and then
# its update, `A[j, c]` and the rows below by the elements of gerc! with
# `-conj(tau)` (`reflect_group!`): every element receives the operations
# of the composition, so the bits are those of the composition, and with
# reference inner algorithms those of `geqrf_reference!`. No workspace is
# used.
#
# Schedule: the reflectors are formed in sweeps of `QR_SWEEP_REFLECTORS`
# columns. Within a sweep each reflector is applied to the later columns of
# the sweep as soon as it is formed; the columns after the sweep then take
# all its reflectors in order, a group of columns at a time, so that the
# group stays in cache while the reflectors stream past it. Once the
# trailing matrix holds at most `QR_SWEEP_MIN_BYTES`, each reflector is
# applied to all the later columns as soon as it is formed. A column
# receives the reflectors in the order of the column-by-column form, and
# the operations on a column read only that column and the reflector, so
# the schedule and the group widths change the speed and not the bits. A
# unit-stride matrix takes groups of at most `reflect_width(T)` columns
# whose rows below the reflector fit `QR_SWEEP_BYTES`: the columns after a
# sweep in groups of that width and then of halving width, and those of
# one reflector in groups of that width and then one column at a time.
# Other layouts take one column at a time.

function geqrf_kernel!(alg::Unblocked, A::AbstractMatrix, tau::AbstractVector, m::Int, n::Int,
                       ::Union{Workspace,Nothing})
    T = eltype(A)
    R = real(T)
    product = reflect_product(alg.product)
    lay = layout(A)
    k = min(m, n)
    jb = 1
    @inbounds while jb <= k
        whole = (m - jb + 1) * (n - jb + 1) * sizeof(T) <= QR_SWEEP_MIN_BYTES
        je = whole ? k : min(jb + QR_SWEEP_REFLECTORS - 1, k)
        last = whole ? n : je
        for j in jb:je
            tail = view(A, (j + 1):m, j)
            xnorm = m > j ? nrm2(tail, alg.norm) : zero(R)
            beta, t, s = householder(A[j, j], xnorm)
            tau[j] = t
            iszero(t) && continue
            # The kernel of scal!, without its quick paths, multiplies every
            # element as the reference does, also for s == 0 or s == 1.
            m > j && scal_kernel!(alg.update, layout(tail), s, tail, m - j)
            A[j, j] = beta
            j < last &&
                reflect_columns!(product, alg.update, lay, A, j, m, j + 1, last, -conj(t))
        end
        last < n && reflect_columns!(product, alg.update, lay, A, tau, jb, je, m, je + 1, n)
        jb = je + 1
    end
    return nothing
end

# The algorithm of the reflector products: the loops of `product`, and for
# `Peeled` (src/fast_peel.jl) the loops with a head of rows.
reflect_product(alg::Algorithm) = loop_algorithm(alg)

# The reflectors of a sweep, which the columns after the sweep take one group
# of columns at a time; the most bytes of the rows below the reflector of such
# a group; and the most bytes of a trailing matrix that takes each reflector
# at once. They change the speed and not the bits. On a Xeon W-2145 with
# AVX-512 code, sweeps of 8 reflectors and groups of at most 16 KiB took 0.64
# to 0.92 times the time of the column-by-column form for Float64 from order
# 80 and for 1024 x 32, 0.64 to 0.68 for Float32 from order 64 to 256 and
# 0.89 to 0.99 for the complex types from order 64 to 181, and at most 1.02
# times below; 16 or 32 reflectors gained at most 5 percent more at Float64
# order 256 and lost elsewhere. Sweeps of trailing matrices of up to 16 KiB
# took up to 1.1 times as long.
const QR_SWEEP_REFLECTORS = 8
const QR_SWEEP_BYTES = 16384
const QR_SWEEP_MIN_BYTES = 16384

# The widest group of columns that takes a reflector at once: 8 real columns
# and 4 complex ones, whose products overlap their independent chains, and 4
# for Float32, whose groups of 8 took up to 1.3 times as long.
reflect_width(::Type{T}) where {T} = T <: Complex ? 4 : 8
reflect_width(::Type{Float32}) = 4

# The widest group of columns of a unit-stride matrix whose rows below row j
# fit QR_SWEEP_BYTES, and one column for other layouts.
@inline function reflect_group_width(lay::Layout, ::Type{T}, j::Int, m::Int) where {T}
    lay isa UnitStride || return 1
    G = reflect_width(T)
    while G > 1 && G * (m - j) * sizeof(T) > QR_SWEEP_BYTES
        G ÷= 2
    end
    return G
end

# The columns c0, ..., c1 under the reflector of column j with α: groups of
# one width, then single columns. A function per width: with the widths of
# the groups of `reflect_columns!` below in one function, orders up to 40
# took up to 1.2 times as long.
@inline function reflect_columns!(product::Algorithm, update::Algorithm, lay::Layout,
                                  A::AbstractMatrix{T}, j::Int, m::Int, c0::Int, c1::Int,
                                  α::T) where {T}
    G = reflect_group_width(lay, T, j, m)
    if reflect_width(T) >= 8 && G >= 8
        reflect_width_columns!(Val(8), product, update, lay, A, j, m, c0, c1, α)
    elseif G >= 4
        reflect_width_columns!(Val(4), product, update, lay, A, j, m, c0, c1, α)
    elseif G >= 2
        reflect_width_columns!(Val(2), product, update, lay, A, j, m, c0, c1, α)
    else
        reflect_width_columns!(Val(1), product, update, lay, A, j, m, c0, c1, α)
    end
    return nothing
end
@noinline function reflect_width_columns!(::Val{G}, product::Algorithm, update::Algorithm,
                                          lay::Layout, A::AbstractMatrix{T}, j::Int, m::Int,
                                          c0::Int, c1::Int, α::T) where {G,T}
    GC.@preserve A begin
        rows = @inbounds view(A, (j + 1):m, :)
        a = GemvMatrix(lay, below_address(lay, rows))
        x = address(lay, @inbounds(view(A, (j + 1):m, j)))
        c = c0
        if G > 1
            while c + G - 1 <= c1
                reflect_group!(Val(G), product, update, lay, A, a, x, j, m, c, α)
                c += G
            end
        end
        while c <= c1
            reflect_group!(Val(1), product, update, lay, A, a, x, j, m, c, α)
            c += 1
        end
    end
    return nothing
end

# The columns c0, ..., c1 under the reflectors jb, ..., je in order, each
# with α = -conj(tau[j]), by groups of columns.
@noinline function reflect_columns!(product::Algorithm, update::Algorithm, lay::Layout,
                                    A::AbstractMatrix{T}, tau::AbstractVector, jb::Int,
                                    je::Int, m::Int, c0::Int, c1::Int) where {T}
    G = reflect_group_width(lay, T, jb, m)
    c = c0
    GC.@preserve A begin
        # The widths above reflect_width(T) are not compiled for T.
        reflect_width(T) >= 8 && G >= 8 &&
            (c = reflect_groups!(Val(8), product, update, lay, A, tau, jb, je, m, c, c1))
        G >= 4 && (c = reflect_groups!(Val(4), product, update, lay, A, tau, jb, je, m, c, c1))
        G >= 2 && (c = reflect_groups!(Val(2), product, update, lay, A, tau, jb, je, m, c, c1))
        reflect_groups!(Val(1), product, update, lay, A, tau, jb, je, m, c, c1)
    end
    return nothing
end

# The groups of G columns from c while G columns remain up to c1, each under
# the reflectors jb, ..., je; returns the first column after them.
@inline function reflect_groups!(::Val{G}, product::Algorithm, update::Algorithm, lay::Layout,
                                 A::AbstractMatrix{T}, tau::AbstractVector, jb::Int, je::Int,
                                 m::Int, c::Int, c1::Int) where {G,T}
    while c + G - 1 <= c1
        for j in jb:je
            t = @inbounds tau[j]
            iszero(t) && continue
            rows = @inbounds view(A, (j + 1):m, :)
            a = GemvMatrix(lay, below_address(lay, rows))
            x = address(lay, @inbounds(view(A, (j + 1):m, j)))
            reflect_group!(Val(G), product, update, lay, A, a, x, j, m, c, -conj(t))
        end
        c += G
    end
    return c
end

# The address of the rows below the reflector: for unit stride, with the
# row stride 1 as a constant, which the stride of a view is not.
@inline below_address(::UnitStride, A::AbstractMatrix{T}) where {T} =
    ColumnAddress{T}(first_address(A), 1, stride(A, 2))
@inline below_address(lay::Layout, A::AbstractMatrix) = matrix_address(lay, A)

# Columns c, ..., c + G - 1: their products with the reflector, then their
# updates.
@inline function reflect_group!(::Val{G}, product::Algorithm, update::Algorithm,
                                lay::Layout, A::AbstractMatrix{T}, a, x, j::Int, m::Int,
                                c::Int, α::T) where {G,T}
    R = real(T)
    rows = m - j
    sums = reflector_products(product, Val(G), lay, A, a, x, j, rows, c)
    vs = ntuple(@inline(g -> row_element(lay, A, j, c + g - 1)), Val(G))
    cws = ntuple(Val(G)) do g
        @inline
        w = conj(vs[g])
        conj(rows > 0 ? fma_axpy(one(R), sums[g], w) : w)
    end
    for g in 1:G
        row_store!(lay, A, j, c + g - 1, fma_axpy(α, cws[g], vs[g]))
    end
    rows > 0 && reflect_updates!(update, lay, A, x, j, rows, c, α, cws)
    return nothing
end

# The element of row j in column c and its store. A unit-stride matrix takes
# unordered atomic scalar loads and stores, which the compiler does not
# combine into a gather along the row; a hardware gather took about 30
# cycles on a Xeon W-2145 with the microcode against Gather Data Sampling,
# and without these loads orders 16 to 64 took up to 1.09 times as long.
@inline row_element(::Layout, A::AbstractMatrix, j::Int, c::Int) = @inbounds A[j, c]
@inline row_store!(::Layout, A::AbstractMatrix, j::Int, c::Int, v) =
    (@inbounds A[j, c] = v; nothing)
@inline row_element(::UnitStride, A::AbstractMatrix{T}, j::Int, c::Int) where {T<:Real} =
    unsafe_load(pointer(ColumnAddress(A), j, c), :unordered)
@inline function row_element(::UnitStride, A::AbstractMatrix{Complex{F}}, j::Int,
                             c::Int) where {F}
    q = Ptr{F}(pointer(ColumnAddress(A), j, c))
    return complex(unsafe_load(q, :unordered), unsafe_load(q + sizeof(F), :unordered))
end
@inline row_store!(::UnitStride, A::AbstractMatrix{T}, j::Int, c::Int,
                   v::T) where {T<:Real} =
    (unsafe_store!(pointer(ColumnAddress(A), j, c), v, :unordered); nothing)
@inline function row_store!(::UnitStride, A::AbstractMatrix{Complex{F}}, j::Int, c::Int,
                            v::Complex{F}) where {F}
    q = Ptr{F}(pointer(ColumnAddress(A), j, c))
    unsafe_store!(q, real(v), :unordered)
    unsafe_store!(q + sizeof(F), imag(v), :unordered)
    return nothing
end

# The updates of the columns of `cws` in groups of at most `ger_group(T)`,
# the group of the vectorized ger!, whose broadcasts and column vectors fit
# the registers.
@inline function reflect_updates!(update::Algorithm, lay::Layout, A::AbstractMatrix{T}, x,
                                  j::Int, rows::Int, c::Int, α::T,
                                  cws::NTuple{G,T}) where {G,T}
    H = ger_group(T)
    if G > H
        reflect_update!(update, Val(H), lay, A, x, j, rows, c, α, cws[1:H])
        reflect_updates!(update, lay, A, x, j, rows, c + H, α, cws[(H + 1):G])
    else
        reflect_update!(update, Val(G), lay, A, x, j, rows, c, α, cws)
    end
    return nothing
end

# The inner products of the `rows` rows below j of the columns c, ... with
# the reflector `x`, conjugating the columns: by the lanes of the 'C' form of
# the vectorized gemv! (`gemv_t_sums`), or from zero one row at a time by
# `fma_dot` as the reference gemv! sums.
@inline reflector_products(::Vectorized{W}, ::Val{G}, lay::Layout, A::AbstractMatrix{T}, a,
                           x, j::Int, rows::Int, c::Int) where {W,G,T} =
    rows > 0 ? gemv_t_sums(Val(W), Val(G), lay, T, adjoint_flag(T), a, x, rows, c) :
    ntuple(_ -> zero(T), Val(G))
@inline function reflector_products(::Algorithm, ::Val{G}, lay::Layout, A::AbstractMatrix{T},
                                    a, x, j::Int, rows::Int, c::Int) where {G,T}
    return ntuple(Val(G)) do g
        @inline
        acc = zero(T)
        @inbounds for i in (j + 1):(j + rows)
            acc = fma_dot(acc, conj(A[i, c + g - 1]), A[i, j])
        end
        acc
    end
end

# The rows below j of the columns c, ...: `A[i, c] = fma_axpy(α, scale(cw,
# v_i), A[i, c])`, the element of gerc! with the conjugated product `cw` of
# the column, by the group kernels of the vectorized ger! on a unit-stride
# matrix and one element at a time otherwise; the bits are the same.
@inline function reflect_update!(update::Vectorized{W}, ::Val{G}, ::UnitStride,
                                 A::AbstractMatrix{T}, x, j::Int, rows::Int, c::Int, α::T,
                                 cws::NTuple{G,T}) where {W,G,T}
    p = ColumnAddress(A)
    cols = ntuple(g -> Contiguous{T}(pointer(p, j + 1, c + g - 1)), Val(G))
    if rows < W
        foreach_tail(@inline((v, i) -> ger_group_step!(UnitStride(), v, T, α, cws, x, cols,
                                                       i)), Val(W), 1, rows)
    else
        ger_group_rows!(update, UnitStride(), T, α, cws, x, cols, rows)
    end
    return nothing
end
@inline function reflect_update!(::Algorithm, ::Val{G}, ::Layout, A::AbstractMatrix{T}, x,
                                 j::Int, rows::Int, c::Int, α::T,
                                 cws::NTuple{G,T}) where {G,T}
    @inbounds for g in 1:G, i in (j + 1):(j + rows)
        A[i, c + g - 1] = fma_axpy(α, scale(cws[g], A[i, j]), A[i, c + g - 1])
    end
    return nothing
end

# The default algorithm: the vectorized composition, which uses no
# workspace, so that a default call gives the same bits with or without one;
# the reference for other element types. The blocked form needs a workspace
# for its triangular factor and products and runs the reference without
# one, so it is an explicit choice (`blocked_geqrf`).
default_algorithm(::typeof(geqrf!), A::AbstractMatrix{T},
                  ::AbstractVector{T}) where {T<:BlasFloat} = default_geqrf(T)
default_geqrf(::Type{T}) where {T} = vectorized_geqrf(T)

"""
    vectorized_geqrf(T) -> Unblocked

The [`Unblocked`](@ref) algorithm of `geqrf!` for the BLAS element type `T`
with the default vectorized algorithms of `nrm2`, `gemv!` and `gerc!`, the
default of `geqrf!`: the norms and the products accumulate in lanes, so its
bits differ from the reference. It uses no workspace. The reference for
other element types.
"""
function vectorized_geqrf(::Type{T}) where {T}
    is_blas_type(T) || return Reference()
    return Unblocked(default_nrm2(T), default_gemv(T), default_ger(T))
end

"""
    blocked_geqrf(T) -> Blocked

The [`Blocked`](@ref) algorithm of `geqrf!` for the BLAS element type `T`:
blocks of [`DEFAULT_QR_NB`](@ref) columns, the default algorithms of `gemm!`
and `trmv!` for the compact representation of each block and its
application, the panel of [`vectorized_geqrf`](@ref)`(T)`, and the
crossover [`DEFAULT_QR_CROSSOVER`](@ref), below which the panel factors the
trailing matrix. Its bits are
those of that composition, which differ from the reference and from the
default; a call with it needs a workspace of `geqrf_workspace_size(T, m, n,
blocked_geqrf(T))` bytes, without which the reference runs. The reference
for other element types.
"""
function blocked_geqrf(::Type{T}) where {T}
    is_blas_type(T) || return Reference()
    return Blocked(DEFAULT_QR_NB, default_gemm(T), default_triangular(T),
                   vectorized_geqrf(T); crossover=DEFAULT_QR_CROSSOVER)
end
