# Time the alignment peeling of `Fast` (`Peeled`, src/fast_peel.jl) on
# operands that start inside a cache line: `asum` and `dotc` by the bytes of
# each operand, and `gemv!` with `'T'` (`'C'` for a complex type) on the rows
# `off + 1:off + m` of a matrix whose columns start at multiples of 64 bytes,
# so that every column has the same offset. Each line prints the minimum
# times in nanoseconds of the default call and of `Fast()` on operands `off`
# elements past a multiple of 64 bytes, of the default call on aligned
# operands, the bound of any peeling, and the ratios to the misaligned default
# call; a ratio below one is faster. Each operand is used only by its own
# calls, so it stays in the caches it fits. The calls are timed by loops
# through a function that is not inlined. Run one part per process, pinned to
# one core:
#
#     taskset -c 2 julia -t1 --project=bench bench/alignment_peeling.jl level1
#     taskset -c 2 julia -t1 --project=bench bench/alignment_peeling.jl gemv
#
# An optional second argument lists the element types, comma-separated, such
# as `ComplexF32,ComplexF64`, and a third the rows `m` of `gemv`. On a Skylake
# Xeon, set `JULIA_LLVM_ARGS=-x86-branches-within-32B-boundaries`, so that the
# loops compiled in the process do not depend on the placement of their jumps
# (the JCC erratum); without it a loop took up to 1.2 times as long by its
# placement alone.
using InnerBLAS, Printf, Random
const IB = InnerBLAS

@noinline call(f::F, a, b) where {F} = f(a, b)
function call_loop(f::F, a, b, calls::Int) where {F}
    s = call(f, a, b)
    for _ in 2:calls
        s += call(f, a, b)
    end
    return s
end
# The minimum time of one call in nanoseconds, over loops of about 20 ms.
function min_time(f::F, a, b; trials::Int=7) where {F}
    call_loop(f, a, b, 3)
    t = @elapsed call_loop(f, a, b, 64)
    calls = max(64, round(Int, 0.02 / max(t / 64, 1e-9)))
    return 1e9 * minimum(_ -> @elapsed(call_loop(f, a, b, calls)), 1:trials) / calls
end

# A vector of n elements of T that starts `off` elements past a multiple of
# 64 bytes.
function placed(rng, ::Type{T}, n::Int, off::Int) where {T}
    buf = randn(rng, T, n + 64)
    first = Int((-UInt(pointer(buf))) & UInt(63)) ÷ sizeof(T) + off
    return view(buf, (first + 1):(first + n))
end
offsets(::Type{T}) where {T} = unique([1, 32 ÷ sizeof(T), 64 ÷ sizeof(T) - 1])

asum_default(x, _) = IB.asum(x)
asum_fast(x, _) = IB.asum(x, IB.Fast())
dotc_default(x, y) = IB.dotc(x, y)
dotc_fast(x, y) = IB.dotc(x, y, IB.Fast())

function level1(types)
    rng = Xoshiro(1)
    @printf("%-6s %-10s %8s %4s %10s %10s %10s %8s %8s\n", "kernel", "type", "bytes", "off",
            "default", "Fast", "aligned", "Fast/def", "alig/def")
    for T in types, bytes in (1024, 4096, 8192, 16384, 32768, 65536, 262144, 1048576)
        n = bytes ÷ sizeof(T)
        kernels = (("asum", asum_default, asum_fast),
                   (T <: Complex ? (("dotc", dotc_default, dotc_fast),) : ())...)
        for (name, fd, ff) in kernels
            ta = min_time(fd, placed(rng, T, n, 0), placed(rng, T, n, 0))
            for off in offsets(T)
                x, y = placed(rng, T, n, off), placed(rng, T, n, off)
                td, tf = min_time(fd, x, y), min_time(ff, x, y)
                @printf("%-6s %-10s %8d %4d %10.1f %10.1f %10.1f %8.3f %8.3f\n", name, T,
                        bytes, off, td, tf, ta, tf / td, ta / td)
            end
        end
        flush(stdout)
    end
end

# The rows off + 1:off + m of an m × n matrix whose columns start at
# multiples of 64 bytes, and x and y; `buf` holds the storage of the matrix,
# which `A` wraps.
struct GemvCase{M,X,Y,B}
    A::M
    x::X
    y::Y
    buf::B
end
function gemv_case(rng, ::Type{T}, m::Int, n::Int, off::Int) where {T}
    e = 64 ÷ sizeof(T)
    ld = e * cld(m + e, e)
    buf = randn(rng, T, ld * n + e)
    first = Int((-UInt(pointer(buf))) & UInt(63)) ÷ sizeof(T)
    P = unsafe_wrap(Array, pointer(buf, first + 1), (ld, n))
    return GemvCase(view(P, (off + 1):(off + m), :), placed(rng, T, m, off), zeros(T, n), buf)
end
flag(::Type{T}) where {T} = T <: Complex ? 'C' : 'T'
function gemv_default(c::GemvCase, _)
    IB.gemv!(flag(eltype(c.y)), true, c.A, c.x, false, c.y)
    return real(c.y[1])
end
function gemv_fast(c::GemvCase, _)
    IB.gemv!(flag(eltype(c.y)), true, c.A, c.x, false, c.y, IB.Fast())
    return real(c.y[1])
end

function gemv(types, rows)
    rng = Xoshiro(1)
    @printf("%-10s %6s %5s %4s %10s %10s %10s %8s %8s\n", "type", "m", "n", "off",
            "default", "Fast", "aligned", "Fast/def", "alig/def")
    for T in types, m in rows, n in (4, 32, 256)
        ta = min_time(gemv_default, gemv_case(rng, T, m, n, 0), nothing)
        for off in offsets(T)
            c = gemv_case(rng, T, m, n, off)
            td, tf = min_time(gemv_default, c, nothing), min_time(gemv_fast, c, nothing)
            @printf("%-10s %6d %5d %4d %10.1f %10.1f %10.1f %8.3f %8.3f\n", T, m, n, off,
                    td, tf, ta, tf / td, ta / td)
        end
        flush(stdout)
    end
end

types = length(ARGS) >= 2 ? [eval(Symbol(s)) for s in split(ARGS[2], ',')] :
        [Float32, Float64, ComplexF32, ComplexF64]
rows = length(ARGS) >= 3 ? parse.(Int, split(ARGS[3], ',')) : [16, 32, 64, 128, 256, 512, 2048]
part = isempty(ARGS) ? "level1" : ARGS[1]
part == "level1" ? level1(types) : part == "gemv" ? gemv(types, rows) :
    error("the part is level1 or gemv; got $part")
