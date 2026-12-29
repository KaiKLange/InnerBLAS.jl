"""
    Algorithm

Selects the implementation of a kernel and carries its parameters.

Every parameter that can change the order of floating-point operations, such
as a vector width, an unroll width, an accumulator count or a block size, is a
type parameter or a field of an `Algorithm`, so that it is a stated input of
the call. A parameter that fixes the shape of the generated code is a type
parameter; a parameter that only sets loop bounds is a field.
"""
abstract type Algorithm end

"""
    Reference() <: Algorithm

The reference implementation uses scalar loops for every supported element
type, stride, transpose and conjugation. Products accumulate in index order;
triangular kernels follow their documented substitution or traversal order.
Compositions use these reference operations with stated intermediate stores.
Primitive loops live in `src/reference/`, and compositions live with their
public family. Their rounding depth is stated by
[`rounding_depth`](@ref).

The reference kernels are generic over the element type, so the tests run them
on `Float64` or `BigFloat` copies of the operands to compute higher-precision
results.
"""
struct Reference <: Algorithm end

"""
    Widened{F}(inner) <: Algorithm

Run `inner` in `promote_type(F, T)`, where `T` is the promoted array element
type and `F` is a concrete floating-point type. For example, Float16 storage
computes in Float32 with `Widened{Float32}(Reference())`; ComplexF16 computes
in ComplexF32, while Float64 remains Float64. Complex and other numeric
structure is retained. Scalars convert once at entry using the resolved
compute type; each output store rounds to its storage type.

Supported inner algorithms are:

- [`Reference`](@ref) for kernels that accept widening;
- [`Vectorized`](@ref) for dot products, GEMV, TRSV, TRMV, and TRMM, and
  [`Streaming`](@ref) for GEMV;
- [`Unpacked`](@ref), [`Packed`](@ref), and [`BySize`](@ref) for GEMM,
  symmetric/Hermitian, triangle, and rank-k or rank-2k products;
- those tiled algorithms and [`Sided`](@ref) for TRSM;
- [`Fast`](@ref), which resolves to a supported widened algorithm or reference
  fallback as described in [Fast policy](@ref fast-policy).

SIMD widths count compute-type lanes: a 64-byte vector has sixteen Float32
or eight Float64 lanes. Loads convert storage values before arithmetic;
Float16 lanes are never used for widened SIMD arithmetic. Choose widths from
the compute type's default algorithm. Tiled products accept their supported
storage type alongside arrays already in the compute type; other layouts use
the widened reference where supported. Packing converts operands into the
compute type, including symmetric or Hermitian panel access.

Storage rounding follows the driver. Reference products store once per result;
rank-2k products store after each of their two products. Blocked matrix
products store after each inner block, and compositions can round their
intermediates. `BySize` preserves these same inner blocks with or without
packing. Value reductions return the compute type; `iamax` returns an index
selected from keys in that type. [`rounding_depth`](@ref) and
[`underflow_weight`](@ref) describe the compute arithmetic;
[`storage_roundings`](@ref) counts output roundings.

Widened SIMD triangular-vector kernels require workspace. Tiled TRSM solves
compute-type copies of A and B, rounding each unknown to B's storage type as
it is solved so later substitutions use the same stored values as the widened
reference. Without workspace, widened `BySize` TRSM uses that reference.
Workspace queries include all required compute-type buffers.

Widening is unsupported by ROTG, primal factorizations and inverses, factor
solves and their pullbacks, and the QR pullback. Native factorization inner
algorithms cannot widen. Unsupported algorithm or precision combinations
raise `ArgumentError`. [`default_algorithm`](@ref) never selects widening.
"""
struct Widened{F<:AbstractFloat,A<:Algorithm} <: Algorithm
    inner::A
    function Widened{F}(inner::A) where {F<:AbstractFloat,A<:Algorithm}
        isconcretetype(F) || throw(ArgumentError("Widened needs a concrete type, got $F"))
        return new{F,A}(inner)
    end
end

"""
    Checked() <: Algorithm
    Saturating() <: Algorithm

The reference loops in checked or saturating integer arithmetic, for arrays
of machine integer types (`Base.BitInteger`) and their complex types: the
kernels compute in [`CheckedInt`](@ref) or [`SaturatingInt`](@ref) of the
promoted integer type, with the operations of [`Reference`](@ref) in its
order, each multiply-add a product followed by a sum, and store the
integers; `gemm!` with `op(A) = A` and `gemv!` with `'N'` read `A` along its
columns instead, each element of `C` or `y` taking `β C[i, j]` and then the
terms `A[i, p] (α op(B)[p, j])` in increasing `p`, as the integer path of
`Reference` does. Where `Reference` wraps around, `Checked` raises an
`OverflowError`, and `Saturating` replaces the result of that operation by
the nearest of `typemin` and `typemax` of the compute type, from which the
later operations continue; without an overflow all three give the same
result. The order therefore decides where a checked operation overflows and
what a saturated result is: it can lie strictly between the bounds and
differ from an exact result that is in range, as
`dotu(Int8[100, 100, -100], ones(Int8, 3), Saturating()) == 27`, where the
exact sum is 100. A complex product subtracts the product of the
imaginary parts and negates no factor, while a conjugation negates the
imaginary part, which leaves the range of an unsigned type for a nonzero part
and of a signed type for `typemin`. An `OverflowError` leaves the output with unspecified
values: the elements stored before it keep their new values, and those of
the step of a column of `gemm!` or `gemv!` that overflows hold the wrapped
values of that step, since their loops on integers of at most 32 bits
compute the step in the type of twice the width and test it at its end. The reductions return
integers. Floating-point and other element types raise an `ArgumentError`,
and so do the kernels that need floating-point components, the solves,
`nrm2` and the factorizations. No default algorithm checks or saturates.
"""
struct Checked <: Algorithm end
struct Saturating <: Algorithm end
@doc (@doc Checked) Saturating

const IntegerArithmetic = Union{Checked,Saturating}

# The algorithms whose kernels are the reference loops: `Reference` itself,
# its widened form and the integer arithmetic. The reference kernels dispatch
# on this union and take their compute type from the algorithm
# (`compute_type`, `widened`).
const ReferenceAlgorithm = Union{Reference,Widened{<:AbstractFloat,Reference},
                                 IntegerArithmetic}

"""
    Vectorized{W,U}() <: Algorithm

The SIMD kernels use vectors of `W` lanes, a power of two. In level 1, `U`
is the number of vectors per main-loop iteration and, for a reduction, the
number of independent vector accumulators. Matrix-vector and triangular
kernels use `U` for their documented column groups. Unit-stride arrays whose components are aligned are read
with vector loads (`layout`); the real `dot` reads a misaligned one of
64 KiB and more from aligned vectors and shuffles (`Realigned`). A
reduction reads other strided and generic arrays
with loads of one element at a time into the same vectors; an elementwise
kernel, whose elements do not depend on each other, processes them one element
per step. Every layout gives the same results under the same floating-point
environment. The sign and payload of a NaN
result of arithmetic are unspecified: they depend on the instructions that the
compiler selects, which differ between the scalar and vector code of one kernel.
The order of operations and the default `U` of each kernel are stated at the top
of its implementation source file; its
docstring lists its quick paths. The element types must be one of the four BLAS
types and the same for all arrays; other types raise an `ArgumentError`.

`W` is at most `MAX_VECTOR_LANES = 64`, `U` at most `MAX_UNROLL = 16`, and
`U W` at most `MAX_ITERATION_LANES = 256`; other parameters raise an
`ArgumentError`. These are several times the widest vectors and the most
accumulators of any register file. Within them the accumulator tuples stay
short enough for Base to unroll their operations, so the kernels allocate
nothing. The bounds limit generated code for generic lane loads with bounds
checks and keep `U W` and derived loop bounds far within `Int`. The kernels
accept lengths up to `typemax(Int) ÷ 2` (`check_vectorized_length`).
"""
struct Vectorized{W,U} <: Algorithm
    function Vectorized{W,U}() where {W,U}
        (W isa Int && ispow2(W) && W <= MAX_VECTOR_LANES && U isa Int &&
         1 <= U <= MAX_UNROLL && U * W <= MAX_ITERATION_LANES) ||
            throw_vectorized_parameters(W, U)
        return new{W,U}()
    end
end

"""
    Vectorized(T; bytes = DEFAULT_VECTOR_BYTES, unroll) -> Vectorized{W,unroll}

`Vectorized{W,unroll}()` with the vectors of `bytes` bytes for the element
type `T`: `W = bytes ÷ sizeof(real(T))` lanes, as [`default_width`](@ref)
counts them, so `Vectorized(T; unroll = U)` is `Vectorized{default_width(T),U}()`.
`bytes` must be a multiple of `sizeof(real(T))` that gives a valid `W`;
other values raise an `ArgumentError`. The type of the result depends on
the values, so a caller builds it once, outside its loops.
"""
Vectorized(::Type{T}; bytes::Integer=DEFAULT_VECTOR_BYTES, unroll::Integer) where {T<:Number} =
    Vectorized{lanes_of(T, bytes),Int(unroll)}()

# The lanes of vectors of `bytes` bytes for the components of `T`.
function lanes_of(::Type{T}, bytes::Integer) where {T}
    size = sizeof(real(T))
    (bytes > 0 && bytes % size == 0) || throw_vector_bytes(T, bytes)
    return Int(bytes ÷ size)
end

@noinline throw_vector_bytes(T::Type, bytes) =
    throw(ArgumentError("the vector bytes must be a positive multiple of " *
                        "$(sizeof(real(T))) for $T, got $bytes"))

"""
    Nrm2Sequential{W,U}() <: Algorithm

Compute `nrm2` with the same vector width, accumulators, and floating-point
operations as `Vectorized{W,U}()`, but load and update each vector in a group
before loading the next. The result is bitwise identical to `Vectorized{W,U}()`
for finite inputs. This schedule can reduce register pressure on machines
where the default group of loads is slower. It is an explicit choice because
the faster schedule depends on the processor. `sumsq` and `nrm2_batch!`
accept it with the same schedule; other kernels do not.
The parameter limits are those of `Vectorized{W,U}`.
"""
struct Nrm2Sequential{W,U} <: Algorithm
    function Nrm2Sequential{W,U}() where {W,U}
        Vectorized{W,U}()
        return new{W,U}()
    end
end

const MAX_VECTOR_LANES = 64
const MAX_UNROLL = 16
const MAX_ITERATION_LANES = 256

@noinline throw_vectorized_parameters(W, U) =
    throw(ArgumentError("Vectorized{W,U} needs Int parameters: W a power of two " *
                        "in 1:$MAX_VECTOR_LANES, U in 1:$MAX_UNROLL, and " *
                        "U*W <= $MAX_ITERATION_LANES; " *
                        "got W = $W, U = $U"))

"""
    Streaming{W,U}(min_bytes) <: Algorithm

The loop of [`Vectorized{W,U}`](@ref Vectorized) with the memory traffic of
a call chosen by its size. `min_bytes` must fit a nonnegative `Int` and changes
only the speed; the results are those of `Vectorized{W,U}`, bit for bit.

For the kernels that write their output without reading it, `copy!` and
`fill!`, non-temporal stores when every array of the call is unit-stride (the
output of `fill!`, both arrays of `copy!`) and the arrays hold at least
`min_bytes` bytes together: `2n` elements for `copy!` and `n` for `fill!`. A
copy from a strided or generic input uses ordinary stores at any size. On x86, a
non-temporal store writes a vector to memory without first reading its cache
line into the caches. A copy larger than the caches then moves two bytes of
memory traffic per byte of output instead of three, and a fill one instead of
two, and the output is not left in the caches, so a caller that reads it next
reads it from memory. The non-temporal stores start at the first element
whose address is a multiple of the vector size, `W` elements (`stream_head`).
The elements before it, the last fewer than `W` elements, and an output whose
elements cannot reach such an address are stored as by `Vectorized`. The
kernel ends with a fence (`sfence` on x86, a sequentially consistent fence
elsewhere), so that other threads that synchronize with the caller see the
output as after ordinary stores. On AArch64 LLVM can emit STNP, a hint whose
cache behavior depends on the core; cache bypass and traffic savings are
target-dependent.

For `gemv!` with `op(A) = A`, unit-stride `A` and `y` (`x` may have any
stride), and either `β == 0` or a workspace, the column form streams the
matrix columns for matrices of at least `min_bytes`, whatever their number of
columns. It keeps accumulators in `y` or the workspace and uses ordinary
stores. `Vectorized` also requires a unit-stride `x`, at least 1 MiB and 32
columns; `Streaming{W,U}(0)` removes these size thresholds. `gemv_batch!`
applies this rule to each problem. `symv!` and `hemv!` accept it and run
as with `Vectorized{W,U}()`, without using `min_bytes`. Other kernels raise
an `ArgumentError` for this algorithm.
"""
struct Streaming{W,U} <: Algorithm
    min_bytes::Int
    function Streaming{W,U}(min_bytes::Integer) where {W,U}
        Vectorized{W,U}()
        0 <= min_bytes <= typemax(Int) || throw_min_bytes(min_bytes)
        return new{W,U}(Int(min_bytes))
    end
end

@noinline throw_min_bytes(min_bytes) =
    throw(ArgumentError("Streaming needs 0 <= min_bytes <= typemax(Int), got $min_bytes"))

"""
    Streaming(T; bytes = DEFAULT_VECTOR_BYTES, unroll, min_bytes = DEFAULT_STREAMING_BYTES)

`Streaming{W,unroll}(min_bytes)` with the lanes `W` of vectors of `bytes`
bytes for the element type `T`, as for `Vectorized(T; bytes, unroll)`.
"""
Streaming(::Type{T}; bytes::Integer=DEFAULT_VECTOR_BYTES, unroll::Integer,
          min_bytes::Integer=DEFAULT_STREAMING_BYTES) where {T<:Number} =
    Streaming{lanes_of(T, bytes),Int(unroll)}(min_bytes)

"""
    Unpacked{W,R,NR,KU,KB}(; row_span=GEMM_ROW_BLOCK_SPAN,
                           column_span=GEMM_COLUMN_BLOCK_SPAN) <: Algorithm
    Unpacked{W,R,NR,KU}(; row_span, column_span) <: Algorithm

The unpacked driver of `gemm!`: register tiles of `R` vectors of `W` lanes by
`NR` columns of `C`, with `KU` steps of the inner loop per iteration
(`RegisterTile`), applied directly to the operands without copying them.
Each element of `C` is the inner product of the reference kernel over the
whole inner dimension, from zero and in the order of the index, followed by
its store, so the results equal those of [`Reference`](@ref) bit for bit for
every parameter, except for the sign and payload of NaN results
([`Vectorized`](@ref)). The parameters change only the speed. Arrays with
unit-stride columns of `A`, `B` and `C` take the tiles for every pair of
flags, and so does a strided `C` whose rows are not contiguous, element by
element; other layouts run the loops of the reference kernel. For a complex
type `W` counts complex elements: the tile holds vectors of `W` real parts
and of `W` imaginary parts.

`KB` sets how a tile reads the rows of `A`, for `transpose(A)*B` and the
transposed `syrk!` and `herk!`: in blocks of `KB` steps, it loads `KB`
contiguous elements of each row and transposes them in registers, and with
`KB = 1` it loads one element per lane and step. `KB` is a power of two of
at most `W`, and `W` without the parameter. Which is faster depends on the
register file. The four-parameter `Unpacked` constructor uses whole-vector
blocks; [`GEMM_ROW_BLOCK_BYTES`](@ref) sets the blocks of the portable and
named profiles. A complex tile of several vectors,
of more than 64 bytes of rows, or of `ComplexF64` loads one element at a
time for every `KB`.

The traversal visits the groups of `NR` columns of `C` over all its rows,
or over blocks of its rows that bound the bytes of `A` read again for each
group: with `op(A) = A`, all rows while the columns of a block of steps
of `A` take fewer than `column_span` bytes, and otherwise, as for `op(A)`
transposed, blocks of rows of `A` of at most `row_span` bytes, at least one
tile. The spans change the speed only; their defaults are
[`GEMM_ROW_BLOCK_SPAN`](@ref) and [`GEMM_COLUMN_BLOCK_SPAN`](@ref).
One tile has a second schedule: `Unpacked{W,4,6,2}` with vectors of 64
bytes of Float32 or Float64, the first tile of the register file `:avx512`,
runs an output of exactly 8 columns and at most `W` rows with
`op(A) = A`, `op(B) = B` and unit-stride columns of the three arrays in one
pass of a tile of 1 vector by 8 columns with 1 step, where the groups of
`NR` columns take 6 columns and then 2 in a second pass over `A`. The pass
changes the speed only, as every parameter does. A call of the driver with
that tile outside the rule runs one more test.

`W` must be a power of two in `1:64`, `R` and `NR` positive with
`R*W <= 256` and `R*NR <= 64`, `KU` in `1:8`, all `Int`s, and the spans
positive integers that fit `Int`. Other parameters raise an `ArgumentError`. `symm!`, `hemm!`, `syrk!`, `herk!`,
`gemmt!`, `syr2k!`, `her2k!`, `trsm!`, `gemm3!` and the weighted products run
the same tiles, and compositions of these kernels, such as `potrs!`,
`getrs!`, the congruences, `sygst!` and `hegst!`, accept it for their inner
calls; `trmm!` does not accept it.
"""
struct Unpacked{W,R,NR,KU,KB} <: Algorithm
    row_span::Int
    column_span::Int
    function Unpacked{W,R,NR,KU,KB}(; row_span::Integer=GEMM_ROW_BLOCK_SPAN,
                                    column_span::Integer=GEMM_COLUMN_BLOCK_SPAN) where {W,R,
                                                                                        NR,KU,
                                                                                        KB}
        check_tile_parameters(:Unpacked, W, R, NR, KU)
        (KB isa Int && ispow2(KB) && KB <= W) || throw_row_block(W, KB)
        (1 <= row_span <= typemax(Int) && 1 <= column_span <= typemax(Int)) ||
            throw_block_spans(row_span, column_span)
        return new{W,R,NR,KU,KB}(Int(row_span), Int(column_span))
    end
end
Unpacked{W,R,NR,KU}(; row_span::Integer=GEMM_ROW_BLOCK_SPAN,
                    column_span::Integer=GEMM_COLUMN_BLOCK_SPAN) where {W,R,NR,KU} =
    Unpacked{W,R,NR,KU,W}(; row_span, column_span)

@noinline throw_block_spans(row_span, column_span) =
    throw(ArgumentError("Unpacked needs a positive Int row_span and column_span, got " *
                        "row_span = $row_span, column_span = $column_span"))

"""
    GEMM_ROW_BLOCK_SPAN = 262144

The default `row_span` of [`Unpacked`](@ref), 256 KiB of the rows of `A`
in a block of rows, chosen for the 1 MiB level 2 cache of the Xeon W-2145
on which it was measured. It changes the speed only.
"""
const GEMM_ROW_BLOCK_SPAN = 256 * 1024

"""
    GEMM_COLUMN_BLOCK_SPAN = 1048576

The default `column_span` of [`Unpacked`](@ref), 1 MiB: with `op(A) = A`,
the traversal keeps all rows of `C` together while a block of steps of `A`
takes fewer bytes, the level 2 cache of the Xeon W-2145 on which it was
measured. It changes the speed only.
"""
const GEMM_COLUMN_BLOCK_SPAN = 1024 * 1024

@noinline throw_row_block(W, KB) =
    throw(ArgumentError("Unpacked{W,R,NR,KU,KB} needs KB a power of two of at most " *
                        "W = $W, an Int; got KB = $KB"))

"""
    Packed{W,R,NR,KU}(mc, kc, nc) <: Algorithm

The blocked driver of `gemm!` with packing: for blocks of `nc` columns of
`C` and of `kc` steps of the inner dimension, it copies `op(B)` into micro-panels of
`NR` columns, and for blocks of `mc` rows `op(A)` into micro-panels of `R W`
rows, in a workspace that the caller passes (`gemm_workspace_size`), and
runs the register tiles of [`Unpacked`](@ref)`{W,R,NR,KU}` on the panels.

Each block of `kc` steps adds `α` times its inner product, accumulated from
zero in the order of the index, to `C` with the store of the reference
kernel: the first block with `β`, the later ones with `β = 1`. The results
are those of [`Reference`](@ref) applied to the blocks of `kc` steps one
after the other, and for `kc >= k` those of `Reference` itself, bit for bit
except for the sign and payload of NaN results. `kc` therefore changes the
bits, as an accumulator count does, while `W`, `R`, `NR`, `KU`, `mc` and `nc`
change only the speed. Packing reads `op(A)` and `op(B)` through any layout
and every pair of flags, and conjugates for `'C'`; for a complex type it
separates the real and imaginary parts of `op(A)`. A strided `C` whose rows
are not contiguous takes the same tiles, element by element; a `C` of the
generic layout runs the loops of the reference kernel on the same blocks.

`mc`, `kc` and `nc` must fit positive `Int`s; the tile parameters have the
limits of [`Unpacked`](@ref). Other parameters raise an `ArgumentError`. `mc` a multiple of
`R W` and `nc` a multiple of `NR` avoid partial micro-panels inside a block.
`symm!`, `hemm!`, `syrk!`, `herk!`, `gemmt!`, `syr2k!`, `her2k!`, `trsm!`,
`trmm!`, `gemm3!` and the weighted products accept it as well, and so do
compositions of these kernels, such as `potrs!`, `getrs!`, the congruences,
`sygst!` and `hegst!`. For `trsm!`, blocking preserves substitution order, and for `trmm!` the
reference order of each sum, so `kc` does not change the reference result.
"""
struct Packed{W,R,NR,KU} <: Algorithm
    mc::Int
    kc::Int
    nc::Int
    function Packed{W,R,NR,KU}(mc::Integer, kc::Integer, nc::Integer) where {W,R,NR,KU}
        check_tile_parameters(:Packed, W, R, NR, KU)
        (1 <= mc <= typemax(Int) && 1 <= kc <= typemax(Int) && 1 <= nc <= typemax(Int)) ||
            throw_block_sizes(mc, kc, nc)
        return new{W,R,NR,KU}(Int(mc), Int(kc), Int(nc))
    end
    # `alg` with other block sizes, without the checks of the constructor: the
    # caller passes positive values. The result has the type of `alg`, so the
    # drivers compiled for `alg` run it.
    global reblocked(::Packed{W,R,NR,KU}, mc::Int, kc::Int, nc::Int) where {W,R,NR,KU} =
        new{W,R,NR,KU}(mc, kc, nc)
end

"""
    PackThreshold(rows, cols, k, work)

The size from which [`BySize`](@ref) runs its packed driver in place of one
form of its unpacked driver: at least `rows` rows along the tiles of the
unpacked driver, `cols` columns across them, `k` steps of the inner
dimension, and `rows cols k` at least `work` multiply-adds. Each must be a
nonnegative `Int`; other values raise an `ArgumentError`.
"""
struct PackThreshold
    rows::Int
    cols::Int
    k::Int
    work::Int
    function PackThreshold(rows::Integer, cols::Integer, k::Integer, work::Integer)
        all(t -> 0 <= t <= typemax(Int), (rows, cols, k, work)) ||
            throw(ArgumentError("PackThreshold needs nonnegative Int sizes, got rows = " *
                                "$rows, cols = $cols, k = $k, work = $work"))
        return new(Int(rows), Int(cols), Int(k), Int(work))
    end
end

# Up to kc only the four size and stride conditions can select packing.
# All four are monotone in the three dimensions.
const TRSM_SMALL_DIM = 32

"""
    TrsmThreshold(size, span, aliased[, unaligned]; large, near)
    TrsmThreshold(size; large, near)

The shapes of `B` for which the [`BySize`](@ref) algorithm of `trsm!` runs its
packed algorithm for one flag of `op(A)`:
`B` at least as large as the [`PackThreshold`](@ref) `size`; `B` at least
as large as `aliased` for which the order of `A` times the largest power of
two that divides the stride of its columns in bytes is at least `span`;
`B` at least as large as `unaligned` whose columns do not all start at a
multiple of 64 bytes, because its first element or the stride of its
columns in bytes is not one; `B` at least as large as `near` for which one
to six times the stride of its columns is within 16 bytes of a multiple of
4 KiB without being one (`near_page_stride`); and on the left `B` at least as large as
`large` with an order of `A` above the `kc` of the packed algorithm, for
which the packed blocks of `A` serve more than one block of rows. The
thresholds take the rows and columns of `B` as their rows and columns and
the order of `A` as their `k`. `span` must be a positive `Int`; other values
raise an `ArgumentError`. `unaligned`, `large` and `near` default to
`PackThreshold(0, 0, 0, typemax(Int))`, and `TrsmThreshold(size)` packs by
size only.

The unpacked tiles read the columns of a block of rows of `B` again for each
group of columns that they solve. Columns `2^p` bytes apart fall into a part
of the cache sets that shrinks as `p` grows, and the columns of an order of
`A` of `k` overflow it once `k 2^p` approaches the size of the cache. A
column that does not start at a multiple of 64 bytes splits vectors of 64
bytes across two cache lines. Columns whose distance is within a few bytes
of a multiple of 4 KiB make a load from one column depend on the store to
another, because the processor compares the low 12 bits of the addresses
first. The packed algorithm solves its blocks on a
copy whose leading dimension adds 8 to 15 elements to the rows
(`trsm_diagonal_ld`); this breaks power-of-two strides for row counts that are
powers of two of at least 16, but not for every row count.
"""
struct TrsmThreshold
    size::PackThreshold
    span::Int
    aliased::PackThreshold
    unaligned::PackThreshold
    large::PackThreshold
    near::PackThreshold
    packs_small::Bool
    function TrsmThreshold(size::PackThreshold, span::Integer, aliased::PackThreshold,
                           unaligned::PackThreshold=TRSM_NO_PACKING;
                           large::PackThreshold=TRSM_NO_PACKING,
                           near::PackThreshold=TRSM_NO_PACKING)
        1 <= span <= typemax(Int) ||
            throw(ArgumentError("TrsmThreshold needs a positive Int span, got $span"))
        d = TRSM_SMALL_DIM
        small = packs(size, d, d, d) || packs(aliased, d, d, d) ||
                packs(unaligned, d, d, d) || packs(near, d, d, d)
        return new(size, Int(span), aliased, unaligned, large, near, small)
    end
end
TrsmThreshold(size::PackThreshold; large::PackThreshold=TRSM_NO_PACKING,
              near::PackThreshold=TRSM_NO_PACKING) =
    TrsmThreshold(size, typemax(Int), TRSM_NO_PACKING, TRSM_NO_PACKING; large, near)

# A threshold of the stride conditions that no product reaches: no array has
# typemax(Int) rows, and the first comparison fails.
const STRIDE_NEVER = PackThreshold(typemax(Int), 0, 0, 0)
# The threshold `a_copy` of a `BySize` constructed without it, which no
# product reaches either.
const GEMM_NO_COPY = PackThreshold(typemax(Int), 0, 0, 0)

"""
    StrideThreshold(span, aliased[, unaligned])

The products for which the [`BySize`](@ref) algorithm of `gemm!` runs its
packed algorithm for one pair of flags because of the column strides of the
operands that its unpacked tiles read across the steps of the inner
dimension: a product at least as large as the [`PackThreshold`](@ref)
`aliased` for which `k` times the largest power of two that divides the
stride of the columns of such an operand in bytes is at least `span`, and a
product at least as large as `unaligned` with such an operand whose columns
do not all start at a multiple of 64 bytes. The thresholds take the rows,
columns and `k` of the shape threshold of the same pair of flags. `span` must
be a positive `Int`; `unaligned` defaults to `PackThreshold(typemax(Int), 0,
0, 0)`, which no product reaches. A product below the rows, columns and `k`
of both thresholds fails at their first comparisons, before the strides are
read, so that the condition costs little in small calls.

The unpacked tiles read the columns of such an operand again for each group
of rows or columns of `C`. Columns `2^p` bytes apart fall into a part of the
cache sets that shrinks as `p` grows, and `k` of them overflow it once
`k 2^p` approaches the size of the cache; a column that does not start at a
multiple of 64 bytes splits vectors across cache lines. The packed algorithm
copies the operands into contiguous blocks.
"""
struct StrideThreshold
    span::Int
    aliased::PackThreshold
    unaligned::PackThreshold
    function StrideThreshold(span::Integer, aliased::PackThreshold,
                             unaligned::PackThreshold=STRIDE_NEVER)
        1 <= span <= typemax(Int) ||
            throw(ArgumentError("StrideThreshold needs a positive Int span, got $span"))
        return new(Int(span), aliased, unaligned)
    end
end

"""
    GEMM_NO_STRIDES

The stride thresholds `(nn, nt, tt)` of a [`BySize`](@ref) constructed
without them: [`StrideThreshold`](@ref)s that no product reaches, so that
the algorithm packs by shape only.
"""
const GEMM_NO_STRIDES = let never = StrideThreshold(typemax(Int), STRIDE_NEVER)
    (nn=never, nt=never, tt=never)
end
const GemmStrides = typeof(GEMM_NO_STRIDES)

"""
    PackedBlocks(a_bytes, columns, least, orders)
    PackedBlocks()

The block sizes that a [`BySize`](@ref) gives its packed algorithm for one
family of products, in place of `mc` and `nc` of `packed`, for the products
whose dimensions lie in the unit range `orders`; the docstring of `BySize`
names the dimensions of each family.

- With `a_bytes > 0`, a block of `op(A)` has the largest multiple of `R W`
  rows whose `kc` steps fit in `a_bytes` bytes, at least `R W`. `a_bytes = 0`
  keeps `mc`.
- With `columns > 0`, the `n` columns of the output are taken in
  `q = max(least, cld(n, columns))` blocks of `cld(n, q)` columns, rounded up
  to a multiple of `NR`: equal blocks of at most `columns` columns, and at
  least `least` of them where `n` holds as many blocks of `NR` columns.
  `least = 1` caps the block at `columns` columns; `least = 2` also splits
  the columns of a product that one block would hold. The block is a whole
  number of tiles: where `cld(n, q)` is not a multiple of `NR`, it has up to
  `NR - 1` columns more, also more than `columns`, and the product can then
  take fewer than `q` blocks. `columns = 0` keeps `nc`, and `least` is then
  1.

Neither block exceeds that of `packed`, so the workspace of `packed` holds
the blocks. The tile and `kc` stay those of `packed`: the blocks change the
speed and not the bits ([`Packed`](@ref)). `PackedBlocks()` is
`PackedBlocks(0, 0, 1, 1:0)`, which applies to no product.

`a_bytes` and `columns` must be nonnegative `Int`s, `least` a positive `Int`
and `orders` a unit range of `Int`s that starts at 1 or above; other values
raise an `ArgumentError`.
"""
struct PackedBlocks
    a_bytes::Int
    columns::Int
    least::Int
    orders::UnitRange{Int}
    function PackedBlocks(a_bytes::Integer, columns::Integer, least::Integer,
                          orders::AbstractUnitRange{<:Integer})
        lo, hi = first(orders), last(orders)
        (0 <= a_bytes <= typemax(Int) && 0 <= columns <= typemax(Int) &&
         1 <= least <= typemax(Int) && (columns > 0 || least == 1) &&
         1 <= lo <= typemax(Int) && 0 <= hi <= typemax(Int)) ||
            throw_packed_blocks(a_bytes, columns, least, orders)
        return new(Int(a_bytes), Int(columns), Int(least), Int(lo):Int(hi))
    end
end
PackedBlocks() = PackedBlocks(0, 0, 1, 1:0)

@noinline throw_packed_blocks(a_bytes, columns, least, orders) =
    throw(ArgumentError("PackedBlocks needs nonnegative Int a_bytes and columns, a " *
                        "positive Int least, which is 1 for columns = 0, and a unit " *
                        "range of Int orders from 1 or above; got a_bytes = $a_bytes, " *
                        "columns = $columns, least = $least, orders = $orders"))

"""
    BySize(unpacked::Unpacked, packed::Packed, a_columns, a_rows, both[, trsm,
           trsm_transposed[, rank_k, rank_k_transposed[, rank_k_small[, strides]]]])
        <: Algorithm

The algorithm of `gemm!` that takes `packed` for large products and `unpacked`
for the others. A call with a workspace of [`gemm_workspace_size`](@ref)
bytes runs `packed` for a product at least as large as the
[`PackThreshold`](@ref) of the form of the unpacked driver that it would run
otherwise:

- `a_columns`, for `op(A) = A`: the tiles run down the rows of `C` and read
  `A` by columns;
- `a_rows`, for `op(A)` transposed and `op(B) = B`: the tiles run down the
  rows of `C` and read row panels of `A` with the row-load block of `unpacked`;
- `both`, for both operands transposed: the driver computes `transpose(C)`,
  and its tiles run down the columns of `C`, which are the rows of the
  threshold.

With `A`, `B` and `C` of unit-stride columns, it also runs `packed` for a
product that reaches the [`StrideThreshold`](@ref) of its flags in
`strides`, a named tuple `(nn, nt, tt)`: `nn` for `op(A) = A` and
`op(B) = B`, which concerns the columns of `A`; `nt` for `op(A) = A` and
`op(B)` transposed, which concerns those of `A` and `B`, the stride with
the larger power of two and the alignment of both; and `tt` for both
transposed, which concerns those of `B`, with the rows and columns of
`both`. `op(A)` transposed with `op(B) = B` has no stride threshold. The
condition holds when the workspace holds the packed blocks,
`gemm_workspace_size(T, m, n, k, packed)` bytes. The workspace query does
not see the strides: it gives 0 for a product that no shape threshold
packs, so such a call packs by stride only with a larger workspace.
Without `strides`, it is [`GEMM_NO_STRIDES`](@ref), which packs by shape
only.

It also runs `packed`, at every size, for an `A` or `B` without unit-stride
columns and a strided `C` when the workspace holds the packed blocks,
`gemm_workspace_size(T, m, n, k, packed)` bytes: `unpacked` reads such
operands by the loops of `Reference`. The rank-k products do the same, and
`trsm!` on the left for an `A` without unit-stride columns and a `B` with
them, with `trsm_workspace_size(T, 'L', m, n, packed)` bytes. A product of a
BLAS type with unit-stride columns, `op(A)` transposed and `op(B) = B`,
with at least 128 columns of `C` and 4 per row, or of a size that reaches
the [`PackThreshold`](@ref) `a_copy`, with at least one vector of 64
bytes of the real type of rows, an `op(A)` of at most 128 KiB and no
packing by `a_columns`, copies `op(A)` into a workspace that holds it and
runs `unpacked` on the copy as for `op(A) = A`. Only the keywords of the
constructors set `a_copy`, which takes the rows and columns of `C` and the
inner dimension; without the keyword it is
`PackThreshold(typemax(Int), 0, 0, 0)`, which no product reaches. The copy
is the route of every such call of `gemm!` with this algorithm, also
inside a composition. A call of `gemm!` with a workspace below the copy
takes the route that it has without the copy, so the least workspace of
`gemm!` does not depend on `a_copy`. A kernel that sizes an inner `gemm!`
by `gemm_workspace_size` with its dimensions, such as [`gemm3!`](@ref), the
congruences and the blocked LU and QR factorizations, includes the copy in
its own query with dimensions and requires the bytes of that query, so its
least workspace grows with `a_copy`.

Every other call runs `unpacked` on the same blocks of `packed.kc` steps of
the inner dimension, the first with `β` and the later ones with `β = 1`, as
`packed` adds them to `C`. Both give the bits of [`Reference`](@ref)
applied to these blocks one after the other, so the shape, the thresholds and
the presence of a workspace change only the speed; for `k <= packed.kc`
they are the bits of `Reference` itself; the copy of `op(A)` changes no
value. `gemm_workspace_size` is the size of `packed`'s workspace for a
product that takes it with some pair of flags, and 0 otherwise, or that of
the copy of `op(A)` when it is larger. The tiles and block sizes are those of `unpacked` and
`packed`, except the blocks of rows and columns of the block rules below.

`syrk!` and `herk!` accept it. A call with a workspace of
[`syrk_workspace_size`](@ref) bytes runs `packed` for an `n × n` product
with inner dimension `k` that reaches the [`PackThreshold`](@ref) `rank_k`
for `op(A) = A` or, for `op(A)` transposed, `rank_k_small` below the rows
of a small triangle of the element type (40 for Float64, 64 for ComplexF64,
128 for Float32 and ComplexF32), for which `unpacked` takes one-vector
column groups, and `rank_k_transposed` from them, with `n` rows and
columns; every other call runs `unpacked`, with the same bits. Without
them, `rank_k` and `rank_k_transposed` are `a_columns` and `a_rows`, the
thresholds of the forms of `gemm!` that the products take, and
`rank_k_small` is `rank_k_transposed`. The weighted and the widened rank-k
products, and `gemmt!` with both flags transposed, decide by `rank_k` and
`rank_k_transposed` alone.

The field `triangle_orders`, a unit range of orders that only the keywords
of the constructors set, gives `syrk!`, `herk!`, `gemmt!`, `syr2k!` and
`her2k!` with `op(A) = A` another route, also inside a composition that
calls them with this algorithm, such as a factorization or a weighted
product that runs `gemmt!` on a weighted copy. For an order `n` in the
range, at every inner dimension, the call runs the unpacked driver on the
same blocks of `packed.kc` steps, in place of the selection by `rank_k`,
with the same bits. The driver runs the tile of `unpacked`, with one
exception: for the first tile of the register file `:avx512`
([`GEMM_TILES`](@ref)), 4 vectors of 64 bytes by 6 columns with 2 steps for
a real BLAS type and 2 vectors by 6 columns for a complex one, it runs 3
vectors by 8 columns with 1 step, for a complex type 1 vector by 8
columns, with the same row block. Every other tile, also that tile with an
element type of the other kind, runs as it is. In the range, a call whose
workspace holds the packed blocks runs `packed` for an operand without
unit-stride columns and, from 32 steps, for a stored `A` of a BLAS type
whose columns are a multiple of 1024 bytes and at least 3072 bytes apart;
the products outside the range do so for every multiple of 1024 bytes.
The workspace queries do not see the range, and the widened products do
not read it. Without the keyword the range is `1:0`, which holds no order.
It must be a unit range of `Int`s that starts at 1 or above; other values
raise an `ArgumentError`. With the first tile of `:avx512` as `unpacked`,
a kernel of these products compiles the unpacked driver for both tiles,
whether or not the range holds an order.

`trsm!` accepts it as well. A call with a workspace of
[`trsm_workspace_size`](@ref) bytes runs `packed` for `B` that reaches the
[`TrsmThreshold`](@ref) `trsm` for `op(A) = A` or `trsm_transposed` for
`op(A)` transposed, and on side 'R' for an order of `A` above `packed.kc`
with the order, the rows and the elements of `B` of
[`TRSM_RIGHT_ORDER_ELEMENTS`](@ref); every other call runs `unpacked`. All give the bits of
`Reference`. Without them, both are
`TrsmThreshold(PackThreshold(0, 0, 0, 256^3 + 1))`, more than `256^3`
multiply-adds whatever the stride of `B`.

`symm!`, `hemm!`, `gemmt!`, `syr2k!`, `her2k!`, `trmm!`, `gemm3!`, the
weighted products and the inner roles of the factorizations and
compositions also accept it; their docstrings state which of `unpacked` and
`packed` they take.

The fields `triangle_blocks`, `symmetric_blocks` and `left_blocks` hold block
rules ([`PackedBlocks`](@ref)), which only the keywords of the constructors set:
the blocks of rows and columns that the packed driver takes in place of
`packed.mc` and `packed.nc` where `BySize` selects it for one family of
products. A call on another route reads no rule: a `symm!` or `hemm!` that
copies a small `A` to a dense matrix and runs `gemm!`, and a thin product
that the unpacked driver takes. `triangle_blocks` serves `syrk!`, `herk!`,
`gemmt!`, `syr2k!` and
`her2k!`, also inside a composition that calls them with this algorithm, for
an order `n` in the orders of the rule and an inner dimension of at least
their first order. `symmetric_blocks` serves `symm!` and `hemm!` for both
dimensions of `C` in the orders of the rule. `left_blocks` serves `trmm!` on
the left, where this algorithm, `Tuned()` or `Fast` with its profile packs
the product, for both dimensions of `B` in the orders of the rule. A rule
changes neither `kc`, nor the tile, nor a threshold, so every call runs the
driver and gives the bits that it has without the rule. The workspace
queries of the products on a triangle and of the symmetric products size
the blocks of `packed`, which hold the blocks of the rule;
[`trmm_workspace_size`](@ref) sizes the blocks of the rule, the workspace
that the call needs. Without the keywords the fields are `PackedBlocks()`,
which applies to no product. `gemm!`, `trsm!`, `trmm!` on the right,
`gemm3!`, the widened products and the weighted products that pack the
weighted elements take the blocks of `packed`; a weighted product that runs
`gemmt!` on a weighted copy takes `triangle_blocks`. A [`Packed`](@ref) that
the caller passes has no rule.
"""
struct BySize{U<:Unpacked,P<:Packed} <: Algorithm
    unpacked::U
    packed::P
    a_columns::PackThreshold
    a_rows::PackThreshold
    both::PackThreshold
    trsm::TrsmThreshold
    trsm_transposed::TrsmThreshold
    rank_k::PackThreshold
    rank_k_transposed::PackThreshold
    rank_k_small::PackThreshold
    strides::GemmStrides
    triangle_blocks::PackedBlocks
    symmetric_blocks::PackedBlocks
    left_blocks::PackedBlocks
    triangle_orders::UnitRange{Int}
    a_copy::PackThreshold
    # The positional form holds the thresholds; the block rules, the
    # triangle orders and the threshold of the copy of `op(A)` are keywords.
    function BySize(unpacked::U, packed::P, a_columns::PackThreshold, a_rows::PackThreshold,
                    both::PackThreshold, trsm::TrsmThreshold, trsm_transposed::TrsmThreshold,
                    rank_k::PackThreshold, rank_k_transposed::PackThreshold,
                    rank_k_small::PackThreshold, strides::GemmStrides;
                    triangle_blocks::PackedBlocks=PackedBlocks(),
                    symmetric_blocks::PackedBlocks=PackedBlocks(),
                    left_blocks::PackedBlocks=PackedBlocks(),
                    triangle_orders::AbstractUnitRange{<:Integer}=1:0,
                    a_copy::PackThreshold=GEMM_NO_COPY) where {U<:Unpacked,P<:Packed}
        valid_triangle_orders(triangle_orders) || throw_triangle_orders(triangle_orders)
        lo, hi = first(triangle_orders), last(triangle_orders)
        return new{U,P}(unpacked, packed, a_columns, a_rows, both, trsm, trsm_transposed,
                        rank_k, rank_k_transposed, rank_k_small, strides, triangle_blocks,
                        symmetric_blocks, left_blocks, Int(lo):Int(hi), a_copy)
    end
end
# Whether `orders` can be the triangle orders of a `BySize`: a unit range of
# integers other than `Bool` whose ends are `Int`s, from 1 or above.
@inline valid_triangle_orders(orders) =
    orders isa AbstractUnitRange{<:Integer} && !(orders isa AbstractUnitRange{Bool}) &&
    1 <= first(orders) <= typemax(Int) && 0 <= last(orders) <= typemax(Int)
# `caller` is the function that took the range.
@noinline throw_triangle_orders(orders, caller="BySize") =
    throw(ArgumentError("$caller needs a unit range of Int triangle_orders from 1 or " *
                        "above, got triangle_orders = $orders"))
# The form with the type parameters written out: the positional form with
# every threshold and the stride thresholds, and the other fields as keywords.
BySize{U,P}(unpacked::U, packed::P, thresholds::Vararg{Any,9};
            rules...) where {U<:Unpacked,P<:Packed} =
    BySize(unpacked, packed, thresholds...; rules...)
BySize(unpacked::Unpacked, packed::Packed, a_columns::PackThreshold, a_rows::PackThreshold,
       both::PackThreshold, trsm::TrsmThreshold, trsm_transposed::TrsmThreshold,
       rank_k::PackThreshold, rank_k_transposed::PackThreshold,
       rank_k_small::PackThreshold) =
    BySize(unpacked, packed, a_columns, a_rows, both, trsm, trsm_transposed, rank_k,
           rank_k_transposed, rank_k_small, GEMM_NO_STRIDES)
BySize(unpacked::Unpacked, packed::Packed, a_columns::PackThreshold, a_rows::PackThreshold,
       both::PackThreshold) =
    BySize(unpacked, packed, a_columns, a_rows, both, TrsmThreshold(TRSM_PACK_THRESHOLD),
           TrsmThreshold(TRSM_PACK_THRESHOLD))
BySize(unpacked::Unpacked, packed::Packed, a_columns::PackThreshold, a_rows::PackThreshold,
       both::PackThreshold, trsm::TrsmThreshold, trsm_transposed::TrsmThreshold) =
    BySize(unpacked, packed, a_columns, a_rows, both, trsm, trsm_transposed, a_columns,
           a_rows)
BySize(unpacked::Unpacked, packed::Packed, a_columns::PackThreshold, a_rows::PackThreshold,
       both::PackThreshold, trsm::TrsmThreshold, trsm_transposed::TrsmThreshold,
       rank_k::PackThreshold, rank_k_transposed::PackThreshold) =
    BySize(unpacked, packed, a_columns, a_rows, both, trsm, trsm_transposed, rank_k,
           rank_k_transposed, rank_k_transposed)

"""
    BySize(unpacked, packed; a_columns, a_rows, both, trsm, trsm_transposed,
           rank_k = a_columns, rank_k_transposed = a_rows,
           rank_k_small = rank_k_transposed, strides = GEMM_NO_STRIDES,
           triangle_blocks = PackedBlocks(), symmetric_blocks = PackedBlocks(),
           left_blocks = PackedBlocks(), triangle_orders = 1:0,
           a_copy = PackThreshold(typemax(Int), 0, 0, 0))

The positional [`BySize`](@ref) with its thresholds named: `a_columns`,
`a_rows` and `both` are required, and `trsm` and `trsm_transposed` default to
the threshold of the positional form without them. `triangle_blocks`,
`symmetric_blocks` and `left_blocks` are the block rules
([`PackedBlocks`](@ref)), `triangle_orders` the orders of the products on a
triangle that run `unpacked` at every inner dimension and `a_copy` the size
from which a product with `op(A)` transposed and `op(B) = B` copies
`op(A)`, which the
positional form with every threshold and the stride thresholds takes as
keywords as well.
"""
BySize(unpacked::Unpacked, packed::Packed; a_columns::PackThreshold, a_rows::PackThreshold,
       both::PackThreshold, trsm::TrsmThreshold=TrsmThreshold(TRSM_PACK_THRESHOLD),
       trsm_transposed::TrsmThreshold=TrsmThreshold(TRSM_PACK_THRESHOLD),
       rank_k::PackThreshold=a_columns, rank_k_transposed::PackThreshold=a_rows,
       rank_k_small::PackThreshold=rank_k_transposed, strides::GemmStrides=GEMM_NO_STRIDES,
       triangle_blocks::PackedBlocks=PackedBlocks(),
       symmetric_blocks::PackedBlocks=PackedBlocks(),
       left_blocks::PackedBlocks=PackedBlocks(),
       triangle_orders::AbstractUnitRange{<:Integer}=1:0,
       a_copy::PackThreshold=GEMM_NO_COPY) =
    BySize(unpacked, packed, a_columns, a_rows, both, trsm, trsm_transposed, rank_k,
           rank_k_transposed, rank_k_small, strides; triangle_blocks, symmetric_blocks,
           left_blocks, triangle_orders, a_copy)

# `alg` with the given fields in place of its own. Every other field stays,
# the block rules, the triangle orders and the threshold of the copy
# included, so a copy with other drivers or thresholds keeps them.
with_fields(alg::BySize; unpacked::Unpacked=alg.unpacked, packed::Packed=alg.packed,
            a_columns::PackThreshold=alg.a_columns, a_rows::PackThreshold=alg.a_rows,
            both::PackThreshold=alg.both, trsm::TrsmThreshold=alg.trsm,
            trsm_transposed::TrsmThreshold=alg.trsm_transposed,
            rank_k::PackThreshold=alg.rank_k,
            rank_k_transposed::PackThreshold=alg.rank_k_transposed,
            rank_k_small::PackThreshold=alg.rank_k_small, strides::GemmStrides=alg.strides,
            triangle_blocks::PackedBlocks=alg.triangle_blocks,
            symmetric_blocks::PackedBlocks=alg.symmetric_blocks,
            left_blocks::PackedBlocks=alg.left_blocks,
            triangle_orders::AbstractUnitRange{<:Integer}=alg.triangle_orders,
            a_copy::PackThreshold=alg.a_copy) =
    BySize(unpacked, packed, a_columns, a_rows, both, trsm, trsm_transposed, rank_k,
           rank_k_transposed, rank_k_small, strides; triangle_blocks, symmetric_blocks,
           left_blocks, triangle_orders, a_copy)

# Fallback TRSM threshold for a BySize constructed without explicit solve
# thresholds. Packing large problems reduces repeated strided reads and
# cache-set conflicts; copying small diagonal blocks can cost more than it saves.
const TRSM_PACK_THRESHOLD = PackThreshold(0, 0, 0, 256^3 + 1)
# A threshold that no `B` reaches with an order of A up to kc.
const TRSM_NO_PACKING = PackThreshold(0, 0, 0, typemax(Int))

"""
    Sided(left::Algorithm, right::Algorithm) <: Algorithm

The algorithm of `trsm!` that runs `left` for side `'L'` and `right` for side
`'R'`, each an algorithm that `trsm!` accepts, with the workspace that
[`trsm_workspace_size`](@ref) gives for that side. The constructor raises an
`ArgumentError` for an algorithm of a type that `trsm!` does not accept:
`Reference`, `Unpacked`, `Packed`, `BySize`, `Sided`, `Fast`, supported
`Widened{F}` policies, `Widened{F}(Fast())` and `Tuned` are accepted; the
element types are checked by the call. A `Sided` algorithm of a side runs
its own algorithm for that side, `Fast` the default choice for that side
(with a profile, the profile's), and `Tuned()` that of the profile. Native-precision reproducible algorithms
give the bits of [`Reference`](@ref), so choosing among them changes speed
only. `Widened` keeps the selected side's precision policy, and `Fast` retains
its reassociation allowance. The default of `trsm!` is a `Sided` of two [`BySize`](@ref): the
solves of the two sides favor different shapes of the register tile.
`potrs!`, `getrs!` and the solve roles of the factorization compositions
accept it for their `trsm!` calls; other kernels do not accept it.
"""
struct Sided{L<:Algorithm,R<:Algorithm} <: Algorithm
    left::L
    right::R
    function Sided(left::L, right::R) where {L<:Algorithm,R<:Algorithm}
        (side_algorithm(left) && side_algorithm(right)) || throw_side_algorithm(left, right)
        return new{L,R}(left, right)
    end
end

# The algorithm types of a side of `trsm!`; `Tuned` adds its method in
# `src/tuned.jl`.
side_algorithm(::Union{Reference,Widened{<:AbstractFloat,Reference},Unpacked,Packed,BySize,
                      Sided}) = true
side_algorithm(::Widened{<:AbstractFloat,<:Union{Unpacked,Packed,BySize}}) = true
# A widened `Sided` widens the algorithm of each side (`trsm_side_algorithm`).
side_algorithm(alg::Widened{<:AbstractFloat,<:Sided}) =
    side_algorithm(trsm_side_algorithm(alg, Val(true))) &&
    side_algorithm(trsm_side_algorithm(alg, Val(false)))
side_algorithm(::Algorithm) = false

@noinline function throw_side_algorithm(left::Algorithm, right::Algorithm)
    alg = side_algorithm(left) ? right : left
    throw(ArgumentError("Sided: trsm! does not accept the algorithm $(nameof(typeof(alg)))"))
end

"""
    Blocked(nb, update::Algorithm, solve::Algorithm[, panel::Algorithm]; crossover=0) <: Algorithm

Process the matrix in blocks of `nb` columns or rows. The block width must
fit a positive `Int`. Changing it can change the order of arithmetic and
therefore the result. The roles of the inner algorithms depend on the kernel.

- [`potrf!`](@ref) uses `update` for HERK and `solve` for TRSM. A
  `Vectorized{W,1}()` panel with `W` in `(2, 4, 8)` sets the register block
  width of the diagonal panel. Other choices retain the default width.
- [`getrf!`](@ref) uses `update` for GEMM and `solve` for TRSM. The `panel`
  argument must respect native precision but does not select the LU panel.
  For both LU and Cholesky, `nb` must fit in one reduction block of a
  packed update (`nb <= kc`). Reproducible inner algorithms give the bits
  of the reference operations on those blocks.
- [`geqrf!`](@ref) requires a workspace. The panel is [`Reference`](@ref)
  or [`Unblocked`](@ref). Its GEMV algorithm forms reflector products.
  The blocked steps use `solve` for TRMV and TRMM and `update` for GEMM.
  Once at most `crossover` reflectors remain, the panel algorithm factors
  the entire trailing matrix. For wide matrices, even a single block can
  leave columns to its right that need a block update.
- [`trtri!`](@ref) uses `solve` for TRSM and ignores `update`. A
  `Reference` or [`Vectorized`](@ref) panel controls TRMM and the inversion
  of diagonal blocks. A [`BySize`](@ref) or [`Tuned`](@ref) panel selects
  TRMM tiles and uses the default vectorized diagonal inversion.
  [`potri!`](@ref) uses the same inversion and then uses `update` for
  GEMM and HERK in the triangular self-product.
- [`hegst!`](@ref) and [`sygst!`](@ref) use `solve` for TRSM or TRMM and
  `update` for HEMM and HER2K or their symmetric counterparts. They ignore
  `panel`.

`crossover` must fit a nonnegative `Int`. Only QR accepts a nonzero value.
An inner `Fast()` selects the corresponding type-specific algorithm before
validation and workspace sizing. A Fast QR panel selects the unblocked
default. A Fast inverse panel selects the triangular default. A profile
can supply the GEMM and TRSM algorithms. Inner policies preserve the
outer `nb` and `crossover`.
"""
struct Blocked{U<:Algorithm,S<:Algorithm,P<:Algorithm} <: Algorithm
    nb::Int
    update::U
    solve::S
    panel::P
    crossover::Int
    function Blocked(nb::Integer, update::Algorithm, solve::Algorithm,
                     panel::Algorithm=Reference(); crossover::Integer=0)
        1 <= nb <= typemax(Int) || throw_block_width(nb)
        0 <= crossover <= typemax(Int) || throw_crossover(crossover)
        return new{typeof(update),typeof(solve),typeof(panel)}(Int(nb), update, solve, panel,
                                                               Int(crossover))
    end
end
@noinline throw_crossover(c) =
    throw(ArgumentError("Blocked needs a nonnegative Int crossover, got crossover = $c"))

@noinline throw_block_width(nb) =
    throw(ArgumentError("Blocked needs a positive Int block width, got nb = $nb"))

"""
    Split(inner::Algorithm) <: Algorithm

The split algorithm of the congruences [`sycong!`](@ref) and
[`hecong!`](@ref): with `A = H + Hᴴ` (`Hᵀ` for `sycong!`), where `H` is the
stored triangle of `A` with its diagonal halved, `op(U)*A*U` is
`op(U)*Y + op(Y)*U` for `Y = H*U`, one [`trmm!`](@ref) and one
[`her2k!`](@ref) or [`syr2k!`](@ref) with the algorithm `inner`, at
`m²n + 2mn²` flops for `A` of order `m` and `C` of order `n` against the
`2m²n + mn²` of the composition: fewer for `m > n`. Its bits are those of
these calls, not those of the composition. `inner` is an algorithm of the
congruences; the products of `trmm!` take `inner` for `Reference` and its
widened form and the default of `trmm!` for the compute type otherwise.
`Split(Tuned())` is `Split` of the algorithm that [`Tuned`](@ref)`()`
stands for, with the bits of `Split` of the default.
"""
struct Split{A<:Algorithm} <: Algorithm
    inner::A
end

"""
    Unblocked(norm::Algorithm, product::Algorithm, update::Algorithm) <: Algorithm

The algorithm of the unblocked Householder QR factorization `geqrf!`: one
reflector per column, composed of [`nrm2`](@ref) with the algorithm `norm`
for the norm of the column below the diagonal, the kernel of
[`scal!`](@ref) with the algorithm `update`, without its quick paths, for
the scaling of the reflector, [`gemv!`](@ref) with
`'C'` and the algorithm `product` for the products of the reflector with
the columns to its right, and [`gerc!`](@ref) with the algorithm `update`
for their update. The leading one of a reflector is a separate term of
the stated order, never written into its storage. With reference inner
algorithms the bits are those of [`Reference`](@ref); the vectorized
algorithms of `nrm2` and `gemv!('C')` accumulate in lanes, so their bits
differ, and the three inner algorithms are stated inputs. `Fast()` in each
role selects the corresponding existing default for the factor element type.
"""
struct Unblocked{N<:Algorithm,P<:Algorithm,U<:Algorithm} <: Algorithm
    norm::N
    product::P
    update::U
end

@noinline throw_block_sizes(mc, kc, nc) =
    throw(ArgumentError("Packed needs positive Int block sizes, got mc = $mc, " *
                        "kc = $kc, nc = $nc"))

"""
    loop_algorithm(alg) -> Algorithm

The algorithm whose loop `alg` runs, and whose requirements it has:
`Vectorized{W,U}()` for `Streaming{W,U}`, and `alg` itself otherwise. Inlined,
so that it costs nothing in an entry point.
"""
@inline loop_algorithm(::Streaming{W,U}) where {W,U} = Vectorized{W,U}()
@inline loop_algorithm(alg::Algorithm) = alg

"""
    quick_algorithm(alg) -> Algorithm

The algorithm of the quick paths of an entry point, which scale or fill the
output without the kernel: `loop_algorithm(alg)`, and for a widening
algorithm over a vectorized one the widened reference, whose elementwise
scaling computes in the compute type and rounds once, as the kernel does.
"""
@inline quick_algorithm(alg::Algorithm) = loop_algorithm(alg)
@inline quick_algorithm(::Widened{F,<:Union{Vectorized,Streaming}}) where {F} =
    Widened{F}(Reference())

# The widening algorithm over a vectorized one, whose kernels take the
# storage layout of the arrays (`kernel_layout`).
const WidenedVectorized = Widened{<:AbstractFloat,<:Union{Vectorized,Streaming}}
# The widening algorithm over the tiled algorithms of the products, which
# convert while they pack or load (`src/level3/gemm/widened.jl`).
const WidenedTiled = Widened{<:AbstractFloat,<:Union{Unpacked,Packed,BySize}}
# The widening algorithm over a vectorized one of the triangular kernels
# `trsv!`, `trmv!` and `trmm!`, which run it on copies in a workspace.
const WidenedTriangular = Widened{<:AbstractFloat,<:Vectorized}

"""
    DEFAULT_STREAMING_BYTES = 16 * 2^20

Combined byte threshold for [`Streaming`](@ref) in the reproducible defaults
of `copy!` and `fill!`. A unit-stride copy reaches the threshold at 8 MiB of
output because it counts both vectors. A unit-stride fill reaches it at
16 MiB. The kernel requests non-temporal stores for aligned full vectors.
The effect on the cache depends on the target.
"""
const DEFAULT_STREAMING_BYTES = 16 * 2^20

"""
    default_algorithm(kernel, args...) -> Algorithm

Return the reproducible default algorithm of `kernel`: the algorithm to pass
for the same bits on every machine, and the one that [`Fast`](@ref) starts
from. A call without an algorithm runs `Fast()`, not this algorithm. The
result depends only on the kernel and the types of `args`, never on global
state or on the machine. A kernel with an optimized implementation defaults to
[`Vectorized`](@ref) with the width `default_width(T)`, or `narrow_width(T)`
where its register budget requires it, when all its arrays have the same
element type `T` among the four BLAS types; `copy!` and `fill!` default to
[`Streaming`](@ref) with the same loop and the threshold documented for copy and fill.
For one BLAS element type, `gemm!`, `symm!`, `hemm!`, `syrk!`, `herk!`,
`gemmt!`, `syr2k!` and `her2k!` use the portable profile's [`BySize`](@ref),
and `trsm!`, `potrs!` and `getrs!` use its [`Sided`](@ref) algorithm;
`trmm!` uses the algorithm of `trmv!`; `potrf!`, `getrf!`, `trtri!` and
`potri!` use [`Blocked`](@ref) with the defaults of their composed kernels,
and `geqrf!` uses [`vectorized_geqrf`](@ref)`(T)`, an [`Unblocked`](@ref)
with the vectorized `nrm2`, `gemv!` and `gerc!`. The other compositions use
the defaults of the kernels they compose. `rotg` uses `Reference`. Other element types and mixed element types use
[`Reference`](@ref).
Pass only the array arguments, or the two numbers for `rotg`; unsupported
kernels and argument lists have no method.
"""
function default_algorithm end

"""
    DEFAULT_VECTOR_BYTES = 64

The size in bytes of the vectors of the default algorithms, the same on every
target. LLVM splits wider vectors into the vectors the hardware supports.
Lane arithmetic and explicit reduction trees retain their order, so default
parameters do not depend on instruction-set detection or the machine that
compiled a package image. Results agree under the same floating-point
environment, except for the sign and payload of arithmetic NaNs, on machines
with or without a hardware fused multiply-add. Scalar and vector floating-point
operations both use LLVM fused instructions, with a correctly rounded library
fallback when hardware FMA is unavailable. On 128-bit NEON a 64-byte vector
occupies four registers.
"""
const DEFAULT_VECTOR_BYTES = 64

"""
    default_width(T) -> Int

The number of lanes `W` of a default vector for data of element type `T`:
`DEFAULT_VECTOR_BYTES ÷ sizeof(real(T))`, so 8 for `Float64` and 16 for
`Float32`. For complex data the width counts complex elements: `dot` and
matrix-vector, triangular and matrix-product kernels use split real and
imaginary vectors. Componentwise kernels can load the interleaved components
of `W` elements as one vector of `2W` lanes, twice the nominal size; `iamax`
uses both representations in its two loops.
"""
default_width(::Type{T}) where {T<:Number} = DEFAULT_VECTOR_BYTES ÷ sizeof(real(T))

"""
    narrow_width(T) -> Int

The number of lanes of a vector of half the default size, 32 bytes: the
default width of a kernel whose operands and scalar broadcasts of one vector
exceed the register budget with 64-byte vectors. The budget is 384 bytes,
three quarters of the 512 bytes of vector registers of both 128-bit NEON and
AVX2. Complex `axpby!`, `rot!`, `nrm2`, `sumsq`, `asum`, the rank-1 and
rank-2 updates (`ger!`, `geru!`, `gerc!`, `syr!`, `her!`, `syr2!`, `her2!`)
and the batches of these use this width, and so do the complex default
tiles of `gemm!` and of the matrix kernels that take its tile, whose vectors
hold 32 bytes of real and of imaginary parts.
The budget is a design heuristic with measured exceptions, described in the
doc/design.md, section 3. Like `default_width`, this value is the same
on every target.
"""
narrow_width(::Type{T}) where {T<:Number} = (DEFAULT_VECTOR_BYTES ÷ 2) ÷ sizeof(real(T))

# Compositions with reference-only widening resolve precision policies at entry.
reference_precision(alg::Algorithm) = alg
reference_precision(alg::Split) = Split(reference_precision(alg.inner))

resolve_factorization(f::F, alg::Algorithm, ::Type) where {F} = alg
