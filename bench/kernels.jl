# Benchmark cases: the kernel and its shape, layout and scalars, the generated
# operands, the call through a backend, and the flop, byte and footprint counts
# of the model (implementation plan, sections 1.3, 1.4 and 2.4). Standard
# library only; the suites pass a StableRNG, the tests any AbstractRNG.

using Random

abstract type BenchKernel end

"""Inner product; `conj` selects `dotc` over `dotu`."""
struct DotKernel <: BenchKernel
    conj::Bool
end
struct AxpyKernel <: BenchKernel end
struct Nrm2Kernel <: BenchKernel end
"""Matrix-vector product with the BLAS transpose character `trans`."""
struct GemvKernel <: BenchKernel
    trans::Char
end
"""
The reduction/update sequence of section 2.4 with row chunks of `chunk` rows:
`h = V'x`, `y = x - V h`, `dot(y, y)` and `nrm2(y)`, each chunk with its own
partial results, combined in chunk order.
"""
struct ComposedKernel <: BenchKernel
    chunk::Int
end

"""
    Case(kernel, T, m, n; stride = 1, offset = 0, alpha, beta)

One benchmark case. For vector kernels `n` is the length and `m` is 0; for
`gemv!`, `op(A)` is `m × n`; for the composed workload, `V` is `m × n`.
`stride` and `offset` set the layout of the vectors of level 1 kernels: each
is a view with that stride, starting `offset` elements into its parent.
`alpha` and `beta` have the type `real(T)` if real and `T` otherwise, as the
InnerBLAS entry points convert them.
"""
struct Case{K<:BenchKernel,T<:Number,A<:Number,B<:Number}
    kernel::K
    m::Int
    n::Int
    stride::Int
    offset::Int
    alpha::A
    beta::B
end
function Case(kernel::BenchKernel, ::Type{T}, m::Integer, n::Integer; stride::Integer=1,
              offset::Integer=0, alpha::Number=one(real(T)),
              beta::Number=zero(real(T))) where {T<:Number}
    a = alpha isa Real ? real(T)(alpha) : T(alpha)
    b = beta isa Real ? real(T)(beta) : T(beta)
    return Case{typeof(kernel),T,typeof(a),typeof(b)}(kernel, m, n, stride, offset, a, b)
end

eltype_of(::Case{K,T}) where {K,T} = T

function kernel_name(c::Case{K,T}) where {K,T}
    k = c.kernel
    k isa DotKernel && return T <: Real ? "dot" : k.conj ? "dotc" : "dotu"
    k isa AxpyKernel && return "axpy!"
    k isa Nrm2Kernel && return "nrm2"
    k isa GemvKernel && return "gemv!"
    return "composed"
end

"""
    case_fields(case) -> Dict

The fields of a record row that identify the case.
"""
function case_fields(c::Case{K,T}) where {K,T}
    d = Dict{String,Any}("kernel" => kernel_name(c), "eltype" => string(T), "m" => c.m,
                         "n" => c.n, "stride" => c.stride, "offset" => c.offset,
                         "alpha" => string(c.alpha), "beta" => string(c.beta))
    c.kernel isa GemvKernel && (d["trans"] = string(c.kernel.trans))
    c.kernel isa ComposedKernel && (d["chunk"] = c.kernel.chunk)
    return d
end

"""
    strided_vector(rng, T, n, stride, offset) -> AbstractVector

A view of `n` normally distributed values with the given stride, starting
`offset` elements into a parent of normally distributed values.
"""
function strided_vector(rng::AbstractRNG, ::Type{T}, n::Integer, stride::Integer,
                        offset::Integer) where {T}
    last = offset + stride * (n - 1) + 1
    parent = randn(rng, T, max(last, offset))
    return view(parent, (offset + 1):stride:(offset + stride * (n - 1) + 1))
end

"""
    layout_copy(v) -> AbstractVector

A copy of `v` with the same layout: a view with the same indices of a copy of
its parent.
"""
layout_copy(v::SubArray) = view(copy(parent(v)), parentindices(v)...)
layout_copy(v::AbstractArray) = copy(v)

"""
    make_operands(case, rng; callers = 1) -> NamedTuple

Generate the operands of `case` from `rng`. Kernels that write their output
also get `y0`, the values to restore before each timed call. The composed
workload gets its partial outputs and the number of callers among which its
chunks are divided.
"""
function make_operands(c::Case{DotKernel,T}, rng::AbstractRNG; callers::Integer=1) where {T}
    x = strided_vector(rng, T, c.n, c.stride, c.offset)
    y = strided_vector(rng, T, c.n, c.stride, c.offset)
    return (; x, y)
end
function make_operands(c::Case{AxpyKernel,T}, rng::AbstractRNG; callers::Integer=1) where {T}
    x = strided_vector(rng, T, c.n, c.stride, c.offset)
    y = strided_vector(rng, T, c.n, c.stride, c.offset)
    return (; x, y, y0=collect(y))
end
function make_operands(c::Case{Nrm2Kernel,T}, rng::AbstractRNG; callers::Integer=1) where {T}
    return (; x=strided_vector(rng, T, c.n, c.stride, c.offset))
end
function make_operands(c::Case{GemvKernel,T}, rng::AbstractRNG; callers::Integer=1) where {T}
    A = c.kernel.trans == 'N' ? randn(rng, T, c.m, c.n) : randn(rng, T, c.n, c.m)
    x = randn(rng, T, c.n)
    y = randn(rng, T, c.m)
    return (; A, x, y, y0=copy(y))
end
function make_operands(c::Case{ComposedKernel,T}, rng::AbstractRNG;
                       callers::Integer=1) where {T}
    n, k, L = c.m, c.n, c.kernel.chunk
    n % L == 0 || error("composed: chunk length $L does not divide $n")
    nchunks = n ÷ L
    V = randn(rng, T, n, k)
    x = randn(rng, T, n)
    return (; V, x, y=zeros(T, n), H=zeros(T, k, nchunks), h=zeros(T, k),
            d=zeros(T, nchunks), cn=zeros(real(T), nchunks), callers=Int(callers))
end

"""
    reads_output(case) -> Bool

Whether the kernel reads the output that it writes, so that repeated calls
work on changed data: `axpy!`, and `gemv!` with `β != 0`.
"""
reads_output(::Case{DotKernel}) = false
reads_output(::Case{Nrm2Kernel}) = false
reads_output(::Case{AxpyKernel}) = true
reads_output(c::Case{GemvKernel}) = !iszero(c.beta)
reads_output(::Case{ComposedKernel}) = false

"""
    restore!(case, ops)

Restore the output of a kernel that reads it.
"""
restore!(::Case, ops) = ops
restore!(::Union{Case{AxpyKernel},Case{GemvKernel}}, ops) = (copyto!(ops.y, ops.y0); ops)

"""
    with_output_copy(case, ops) -> NamedTuple

Operands that share the inputs of `ops` and have their own copy of the output,
for the prepared batches of the timing.
"""
with_output_copy(::Case, ops) = merge(ops, (; y=layout_copy(ops.y)))

"""
    call!(backend, case, ops)

Run the case once and return its result: the value of a reduction, or the
output.
"""
call!(b::Backend, c::Case{DotKernel}, ops) = bl_dot(b, c.kernel.conj, ops.x, ops.y)
call!(b::Backend, c::Case{AxpyKernel}, ops) = bl_axpy!(b, c.alpha, ops.x, ops.y)
call!(b::Backend, c::Case{Nrm2Kernel}, ops) = bl_nrm2(b, ops.x)
function call!(b::Backend, c::Case{GemvKernel}, ops)
    return bl_gemv!(b, c.kernel.trans, c.alpha, ops.A, ops.x, c.beta, ops.y)
end
call!(b::Backend, c::Case{ComposedKernel}, ops) = composed!(b, c, ops)

"""
    composed!(backend, case, ops) -> (; s, r)

The reduction/update sequence of section 2.4, with the chunks divided among
`ops.callers` callers in contiguous blocks, one Julia thread each:

1. each chunk `r` computes its partial `H[:, r] = V[r, :]' * x[r]` with
   `gemv!`, and the partials are added into `h` with `axpy!` in chunk order;
2. each chunk computes `y[r] = x[r] - V[r, :] * h` with `gemv!` (`α = -1`,
   `β = 1` on a copy of `x[r]`), its partial `d[r] = dot(y[r], y[r])` and its
   norm `cn[r] = nrm2(y[r])`;
3. `s` is the sum of the partials in chunk order, and `r = nrm2(cn)`.
"""
function composed!(b::Backend, c::Case{ComposedKernel,T}, ops) where {T}
    L = c.kernel.chunk
    nchunks = size(ops.H, 2)
    trans = T <: Complex ? 'C' : 'T'
    on_chunks(ops.callers, nchunks) do r
        rows = ((r - 1) * L + 1):(r * L)
        bl_gemv!(b, trans, one(real(T)), view(ops.V, rows, :), view(ops.x, rows), zero(real(T)),
                 view(ops.H, :, r))
    end
    fill!(ops.h, zero(T))
    for r in 1:nchunks
        bl_axpy!(b, one(real(T)), view(ops.H, :, r), ops.h)
    end
    on_chunks(ops.callers, nchunks) do r
        rows = ((r - 1) * L + 1):(r * L)
        yr = view(ops.y, rows)
        copyto!(yr, view(ops.x, rows))
        bl_gemv!(b, 'N', -one(real(T)), view(ops.V, rows, :), ops.h, one(real(T)), yr)
        ops.d[r] = bl_dot(b, true, yr, yr)
        ops.cn[r] = bl_nrm2(b, yr)
    end
    s = zero(T)
    for r in 1:nchunks
        s += ops.d[r]
    end
    return (; s, r=bl_nrm2(b, ops.cn))
end

# Run f(r) for the chunks r = 1:nchunks, divided in contiguous blocks among
# `callers` Julia threads.
function on_chunks(f, callers::Integer, nchunks::Integer)
    if callers == 1
        for r in 1:nchunks
            f(r)
        end
    else
        Threads.@threads :static for t in 1:callers
            lo = div((t - 1) * nchunks, callers) + 1
            hi = div(t * nchunks, callers)
            for r in lo:hi
                f(r)
            end
        end
    end
    return nothing
end

"""
    counts(case; line = 64) -> (; flops, bytes, modeled_bytes, footprint, kind, terms)

The nominal flops, the useful bytes (each input read once, each output written
once and read once if the kernel reads it), the modeled traffic where it
differs from the useful bytes, the bytes spanned by the operands, the
bandwidth kind that bounds the kernel (`"sum"` for reads, `"triad"` for
updates), and the number of rounding-error terms of the probabilistic
diagnostic. `line` is the cache line size in bytes.
"""
function counts(c::Case{K,T}; line::Integer=64) where {K,T}
    s = sizeof(T)
    cx = T <: Complex
    n, m = c.n, c.m
    span(len) = len == 0 ? 0 : (c.stride * (len - 1) + 1) * s
    waste = min(c.stride, max(1, line ÷ s))
    k = c.kernel
    if k isa DotKernel
        bytes = 2n * s
        return (; flops=(cx ? 8 : 2) * n, bytes, modeled_bytes=bytes * waste,
                footprint=2span(n), kind="sum", terms=n)
    elseif k isa AxpyKernel
        bytes = 3n * s
        return (; flops=(cx ? 8 : 2) * n, bytes, modeled_bytes=bytes * waste,
                footprint=2span(n), kind="triad", terms=2n)
    elseif k isa Nrm2Kernel
        bytes = n * s
        return (; flops=(cx ? 4 : 2) * n, bytes, modeled_bytes=bytes * waste,
                footprint=span(n), kind="sum", terms=(cx ? 2 : 1) * n)
    elseif k isa GemvKernel
        bytes = (m * n + n + m + (iszero(c.beta) ? 0 : m)) * s
        return (; flops=(cx ? 8 : 2) * m * n, bytes, modeled_bytes=bytes,
                footprint=(m * n + n + m) * s, kind="sum", terms=m * (n + 1))
    else
        # V is m × n. Useful bytes: V and x read once, y written once. The
        # traffic model reads V and x in both passes; chunk-local vectors are
        # served from cache.
        nchunks = m ÷ k.chunk
        f = cx ? 8 : 2
        flops = f * (2m * n + n * nchunks) + f * m + (cx ? 4 : 2) * m
        return (; flops, bytes=(m * n + 2m) * s, modeled_bytes=(2m * n + 3m) * s,
                footprint=(m * n + 2m) * s, kind="sum", terms=2m * n + 3m)
    end
end
