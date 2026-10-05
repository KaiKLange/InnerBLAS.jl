# Loop traversal: the main loop over `U` vectors, the tail, the aligned
# head, and the streamed loop with non-temporal stores.

"""
    @nounroll for ... end
    @nounroll while ... end

The loop with LLVM's metadata `llvm.loop.unroll.disable`, which keeps LLVM
from unrolling it: its body already holds as many vectors as the registers
allow. The unroller's thresholds depend on the target and the LLVM version:
for `znver3`, LLVM 18 (Julia 1.12) unrolled the column loop of the complex
'N' `gemv!` eight times, and the loads of the later columns, scheduled
early, made 51 to 93 stack accesses per iteration with AVX2 code, against
none for `haswell`. Julia 1.13 does not unroll it; the metadata keeps a later
LLVM from doing so. It changes neither the operations nor their order.
"""
macro nounroll(loop)
    (loop isa Expr && loop.head in (:for, :while)) ||
        throw(ArgumentError("@nounroll needs a for or while loop"))
    body = loop.args[2]
    info = Expr(:loopinfo, (Symbol("llvm.loop.unroll.disable"),))
    return esc(Expr(loop.head, loop.args[1], Expr(:block, body, info)))
end

"""
    foreach_tail(f, Val(W), i, n)

Process the tail `i:n` of fewer than `W` elements with vector steps of halving
width and then at most one scalar step: for `w = W/2, W/4, ..., 1`, if at
least `w` elements remain, call `f(Val(w), i)` and advance `i` by `w`. The
widths used are the binary digits of the tail length, each at most once, in
decreasing order. NEON has no masked loads, and LLVM emulates masked
operations there with scalar code, so the tail uses narrower full vectors
instead.
"""
@inline foreach_tail(f::F, ::Val{1}, i::Int, n::Int) where {F} = nothing
@inline function foreach_tail(f::F, ::Val{W}, i::Int, n::Int) where {F,W}
    w = W ÷ 2
    if n - i + 1 >= w
        f(Val(w), i)
        i += w
    end
    return foreach_tail(f, Val(w), i, n)
end

"""
    foreach_vector(f, Vectorized{W,U}(), n, h = 0)

The loop of an elementwise kernel over the indices `1:n`: a head of `h < W`
elements in vector steps of halving width as in [`foreach_tail`](@ref), then
`f(Val(W), i)` for `U` consecutive vectors per main-loop iteration, then for
the remaining full vectors one at a time, then `foreach_tail` for the fewer
than `W` elements left. Each index is passed to exactly one call. `f` handles
a vector of `w` elements at index `i`, and one element at a time for
`w = 1`. The head aligns the stores of the vectors after it (`align_head`).
"""
@inline function foreach_vector(f::F, ::Vectorized{W,U}, n::Int, h::Int=0) where {F,W,U}
    h > 0 && foreach_tail(f, Val(W), 1, h)
    i = h + 1
    while i + U * W - 1 <= n
        for u in 0:(U - 1)
            f(Val(W), i + u * W)
        end
        i += U * W
    end
    while i + W - 1 <= n
        f(Val(W), i)
        i += W
    end
    foreach_tail(f, Val(W), i, n)
    return nothing
end

"""
    aligned_loop(head, loop!, alg, layout, out, n, max_bytes, args...)

Run the loop of an elementwise kernel, `loop!(alg, layout, args..., n, h)`, with
the head `h` of its output `out` (`align_head`) if `head` is `Val(true)` and
`h = 0` if it is `Val(false)`. Each kernel has a method without the head, which
takes the `Val(true)` method for outputs that `takes_head` selects and
otherwise runs the loop without an alignment head. Inlining the head path
into short calls that use no head costs about 1 ns; selection adds a
comparison of the output size.
"""
@inline function aligned_loop(head::Val{H}, loop!::L, alg::Vectorized, lay::Layout, out,
                              n::Int, max_bytes::Int, args...) where {H,L}
    h = H ? align_head(alg, lay, out, n, max_bytes) : 0
    return loop!(alg, lay, args..., n, h)
end

"""
    takes_head(alg, layout, out, n) -> Bool

Whether an elementwise kernel takes its method with `Val(true)`, which aligns
the stores of its output `out` (`aligned_loop`): for the loop of `Vectorized`
on a unit-stride output of `n` elements holding at least `ALIGN_HEAD_BYTES`
whose first element is not at a multiple of 64 bytes. An aligned output keeps
the loop without a head; through the head method it took 3-6% longer.
"""
@inline function takes_head(alg::Algorithm, lay::Layout, out::AbstractArray, n::Int)
    loop_algorithm(alg) isa Vectorized && lay isa UnitStride || return false
    n * sizeof(eltype(out)) >= ALIGN_HEAD_BYTES || return false
    return GC.@preserve out UInt(pointer(out, 1)) % UInt(64) != 0
end

"""
    align_head(alg::Vectorized{W}, layout, x, n, max_bytes = typemax(Int)) -> Int

The number of leading elements of the output `x` of an elementwise kernel
that precede its first element at a multiple of 64 bytes, or of the vector
size if smaller: `foreach_vector` stores them first, so that the vectors after
them do not cross cache lines. A vector store that crosses a line writes two
lines; on a Xeon W-2145 the head took 0.5-0.75 of the time for misaligned
outputs in L1 and 0.72-0.94 in L2 (0.61-0.81 with AVX2 code). The head is
taken for a unit-stride output of `n` elements holding at least
`ALIGN_HEAD_BYTES` and below `max_bytes`; shorter outputs, for which the head
cost 1-3 ns, and other layouts return 0, as does an output whose elements
cannot reach such an address. The results do not change: each element is
computed by the same operations in a step of any width.
"""
@inline align_head(::Vectorized, ::Layout, x, n::Int, max_bytes::Int=typemax(Int)) = 0
@inline function align_head(::Vectorized{W}, ::UnitStride, x::Contiguous{T}, n::Int,
                            max_bytes::Int=typemax(Int)) where {W,T}
    ALIGN_HEAD_BYTES <= n * sizeof(T) < max_bytes || return 0
    align = min(W * sizeof(T), 64)
    bytes = Int((-UInt(x.p)) & UInt(align - 1))
    bytes % sizeof(T) == 0 || return 0
    return bytes ÷ sizeof(T)
end

"""
    ALIGN_HEAD_BYTES = 4096

The size from which an elementwise kernel aligns the stores of its output
(`align_head`). Julia allocates arrays of this size and more at multiples of
64 bytes, so the head applies to views and matrix columns that start inside
a cache line.
"""
const ALIGN_HEAD_BYTES = 4096

"""
    stream_head(alg::Streaming{W}, x, n, k) -> Int

The number of leading elements of the unit-stride output `x` of length `n`
that `alg` stores as `Vectorized` does, for a call whose `k` arrays have `n`
elements of the type of `x` each: the elements before the first element whose
address is a multiple of the vector size, `W` elements of `x`. Returns `n`,
so that nothing is streamed, if the arrays hold fewer than `alg.min_bytes`
bytes together or if no element of `x` lies at such an address, which happens
when the address of `x[1]` is not a multiple of the element size.
"""
@inline function stream_head(alg::Streaming{W}, x::AbstractVector{T}, n::Int,
                             k::Int) where {W,T}
    n >= cld(alg.min_bytes, k * sizeof(T)) || return n
    bytes = GC.@preserve x aligned_offset(UInt(pointer(x, 1)), W * sizeof(T))
    bytes % sizeof(T) == 0 || return n
    return min(bytes ÷ sizeof(T), n)
end

"""
    foreach_streamed(f, g, Vectorized{W,U}(), h, n)

The loop of a [`Streaming`](@ref) kernel over the indices `1:n`, whose first
`h < n` elements precede the first address that is a multiple of the vector
size (`stream_head`): `f(Val(w), i)` for the head of `h < W` elements and the
tail of fewer than `W` elements, as in [`foreach_tail`](@ref), and `g(i)` for
the vectors of `W` elements between them, `U` per main-loop iteration, which
`g` stores with non-temporal stores. Ends with [`stream_fence`](@ref).
"""
@inline function foreach_streamed(f::F, g::G, ::Vectorized{W,U}, h::Int,
                                  n::Int) where {F,G,W,U}
    h > 0 && foreach_tail(f, Val(W), 1, h)
    i = h + 1
    while i + U * W - 1 <= n
        for u in 0:(U - 1)
            g(i + u * W)
        end
        i += U * W
    end
    while i + W - 1 <= n
        g(i)
        i += W
    end
    foreach_tail(f, Val(W), i, n)
    stream_fence()
    return nothing
end

"""
    rput_streamed!(x::Contiguous, i, v::Vec)

Store `v` as [`rput!`](@ref) does, with a non-temporal store. The address of
`x[i]` must be a multiple of the size of `v`.
"""
@inline function rput_streamed!(x::Contiguous, i::Integer, v::Vec)
    vstorent(v, Ptr{eltype(v)}(pointer(x, i)))
    return nothing
end

"""
    stream_fence()

Order the non-temporal stores before the stores that follow them. On x86
non-temporal stores are weakly ordered and the fence is `sfence`; on other
targets it is a sequentially consistent fence, `dmb ish` on AArch64.
"""
@inline function stream_fence()
    @static if Sys.ARCH in (:x86_64, :i686)
        ccall("llvm.x86.sse.sfence", llvmcall, Cvoid, ())
    else
        Threads.atomic_fence()
    end
    return nothing
end

"""
    element_loop(layout, alg::Vectorized) -> Vectorized

The loop shape of an elementwise kernel: `alg` for unit stride, and for other
layouts one element per step, four steps per iteration. The elements of an
elementwise kernel do not depend on each other, so the shape does not change
the results. With vectors at a non-unit stride, the compiler combined the
loads of a vector's lanes into gather instructions and kept one register per
lane offset, and the kernels took two to six times as long as with single
elements, which run at the speed of the load and store ports.
"""
@inline element_loop(::UnitStride, alg::Vectorized) = alg
@inline element_loop(::Layout, ::Vectorized) = Vectorized{1,4}()
