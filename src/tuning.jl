# Explicit GEMM and TRSM profiles. Table lookup and measurement run outside
# kernels; callers pass the returned algorithms. The optional process cache
# lives in tuned.jl. All profiles share PROFILE_KC, so profile selection keeps
# the arithmetic of each operation while changing its data access and tile.

"""
    GEMM_TILES

The register tiles of the profiles of `gemm!`, for each register file and for
real and complex element types, in order of preference: tuples
`(vector bytes, R, NR, KU)`, where `vector bytes` is the size of a vector of
elements for a real type and of a vector of real or imaginary parts for a
complex type, so that `W = vector bytes ÷ sizeof(real(T))`. The first tile of
each entry is the tile of [`gemm_profile`](@ref); [`measure_gemm_profile`](@ref)
times all of them.

- `:avx2`, 16 registers of 32 bytes (x86-64 with AVX2 and without AVX-512);
- `:avx512`, 32 registers of 64 bytes (x86-64 with AVX-512);
- `:neon`, 32 registers of 16 bytes (AArch64 with NEON, such as Apple M1).

The x86 tiles were chosen by timing packed and complete products on a Xeon
W-2145 with AVX2 and AVX-512 code, and the NEON tiles on an Apple M1; NEON
uses 1x6 for complex GEMM, faster there than 2x4 in both precisions. The
32-byte 2x4 complex tile uses 512 bytes of accumulators alone, exceeding the
nominal budget before inputs. Register accounting is a heuristic; measured
complete products determine preference. These tables do not establish
optimality across shapes or CPUs; re-measure with `measure_gemm_profile` and
the harness before changing them.
"""
const GEMM_TILES = (avx2=(real=((64, 1, 6, 1), (32, 3, 4, 1), (32, 2, 6, 1)),
                          complex=((32, 1, 6, 1), (32, 1, 4, 1))),
                    avx512=(real=((64, 4, 6, 2), (64, 3, 8, 1), (64, 2, 12, 1)),
                            complex=((64, 2, 6, 1), (64, 1, 12, 1), (64, 1, 8, 1))),
                    neon=(real=((64, 1, 6, 1),), complex=((32, 1, 6, 1),)))

"""
    GEMM_ROW_BLOCK_BYTES

The bytes of each row of `A` in a block of steps of the unpacked algorithm of
`gemm!`, `syrk!` and `herk!`, of the default (`:default`) and of the
profiles of each register file of [`GEMM_TILES`](@ref), for each BLAS type:
the tile reads the rows of `A`
(`transpose(A)*B` and the transposed `syrk!` and `herk!`) in blocks of `KB`
steps, these bytes divided by the size of an element, at least 1 and at most
`W` ([`Unpacked`](@ref)`{W,R,NR,KU,KB}`); 0 reads one element per lane and
step. A block takes registers besides the accumulators of the tile; a load
of one element per lane can require separate loads and lane insertion
instructions; the cost depends on the target and element type. The table uses 32-byte Float64 blocks for the portable default,
16-byte blocks for AVX2, and 64-byte settings for AVX-512. NEON uses scalar
Float64 row loads and 16-byte Float32 blocks. Complex scalar fallbacks apply
regardless of the requested block when the tile does not support block loads.
Profiles give ComplexF64 the default's block setting, clamped to their vector
width, so equivalent settings share one algorithm type. ComplexF32 keeps its
requested setting because narrower edge tiles can use block loads. The
settings come from sweeps of every block size on a Xeon W-2145 and an Apple
M1.
"""
const GEMM_ROW_BLOCK_BYTES = (default=(Float64=32, Float32=64, ComplexF64=64,
                                       ComplexF32=64),
                              avx2=(Float64=16, Float32=16, ComplexF64=16, ComplexF32=16),
                              avx512=(Float64=64, Float32=64, ComplexF64=64,
                                      ComplexF32=64),
                              neon=(Float64=0, Float32=16, ComplexF64=64, ComplexF32=64))

"""
    TRSM_LEFT_TILES

The register tiles of the unpacked algorithm of `trsm!` on the left side in
the profiles ([`GemmProfile`](@ref)), for each register file of
[`GEMM_TILES`](@ref), as its entries `(vector bytes, R, NR, KU)`. The solve
of a tile on the left runs one chain through the rows of each vector, with
one chain per 32 bytes of the columns of a row, so it favors one vector of
rows and many columns. Profiles use their GEMM tile for packed updates.
Right-side solves also use that tile, except that complex profiles with NEON
thresholds, named or measured, use 2x4. The portable default instead uses a
separate 2x3 right tile, faster for most shapes with AVX-512 code. For real
right solves, the 1x6 tile of the `:avx2` and `:neon` profiles is faster than
2x3 with AVX2 code on a Xeon W-2145 and on an Apple M1.

`:avx2` and `:neon` use the portable left tile; `:avx512` uses 16 columns
for real types and 8 for complex types, faster for left solves with AVX-512
code. These are explicit profile settings, not CPU detection. With AVX-512
code the row solve of these tiles spills registers and their update loops do
not; on a Xeon W-2145, tiles of 6, 8 or 12 columns took 0.98 to 1.74 times
as long at orders 16 to 512 with 64 columns, so the spills cost less than
the columns they serve.
"""
const TRSM_LEFT_TILES = (avx2=(real=(64, 1, 6, 1), complex=(32, 1, 6, 1)),
                         avx512=(real=(64, 1, 16, 1), complex=(64, 1, 8, 1)),
                         neon=(real=(64, 1, 6, 1), complex=(32, 1, 6, 1)))

"""
    TRSM_THRESHOLDS

The [`TrsmThreshold`](@ref)s from which the [`BySize`](@ref) algorithms of
`trsm!` run their packed algorithm: of the default algorithm (`:default`) and
of the profiles of each register file of [`GEMM_TILES`](@ref)
([`GemmProfile`](@ref)), for each BLAS type, as `(left, right)`, each a pair
of thresholds `(trsm, trsm_transposed)` for `op(A) = A` and for `op(A)`
transposed. They change the speed only. The work threshold of `256^3 + 1`
requires more than `256^3` multiply-adds; a threshold of `typemax(Int)`
disables that packing condition for practical problem sizes.

The portable and AVX-512 entries come from timings of shape, column stride
and alignment on a Xeon W-2145. AVX2 and NEON use the portable entries;
their TRSM thresholds are not independently tuned. On the left, below the
order `kc` packing pays for a real type with `op(A)` transposed, from 64
columns of Float32 and 128 of Float64 with the default tiles and from 96
to 256 rows and 128 to 256 columns with those of the AVX-512 profile, and
for ComplexF64 with `op(A) = A` from order 256 with the tiles of the
profile, and for ComplexF32 with `op(A)` transposed from 64 rows and 128
columns with the tiles of the profile, where packed solves took 0.67 to 0.97
times the time of unpacked ones at orders 64 to 256 and 128 to 256 columns;
other packed complex solves with `op(A)` transposed took up to 3.5 times as
long as unpacked ones up to order 256 with the tiles of the profile,
ComplexF64 up to 1.16 times with 128 columns at order 256, and gained at
most a twentieth with the default ones, and the
solves that these entries leave unpacked took 0.68 to 0.99 times as long
unpacked as packed. The
thresholds `large` set the solves of larger orders that pack: with `op(A) = A`, at orders 320 to 2048 and 5 to
192 columns, packing paid for Float32 from order 512 and about `18 × 10^6`
multiply-adds with either tile, and for Float64 from order 448 with the
default tile and 384 with that of the AVX-512 profile. The packed complex
tiles of the AVX-512 profile run at about twice the rate of the default ones:
with them packing paid from order 384 for ComplexF64 and 448 for ComplexF32
with 12 or more columns, and with the default tiles it gains at most about a
quarter, with 24 or more columns. Packed left solves of 5 to 12 columns
took up to 2.9 times as long as unpacked ones, which take the column form
of `trsv!` for `op(A) = A` from the orders of [`TRSM_COLUMN_ORDERS`](@ref). The size, stride-span, alignment and order
conditions are alternatives, as defined by `TrsmThreshold`. Above the packed
algorithm's `kc`, `BySize` also packs right-side solves of enough elements
(`TRSM_RIGHT_ORDER_ELEMENTS`).
"""
const TRSM_THRESHOLDS = let w = TrsmThreshold(TRSM_PACK_THRESHOLD),
    never = TrsmThreshold(TRSM_NO_PACKING), by_size = TrsmThreshold,
    # By the stride of B from a span of `bytes` and an order of A of k, by the
    # size t, and from u with columns that do not start at multiples of 64
    # bytes.
    by_stride(bytes, k, t=TRSM_NO_PACKING, u=TRSM_NO_PACKING) =
        TrsmThreshold(t, bytes, PackThreshold(0, 0, k, 0), u),
    both(t) = (t, t),
    # `t` that also packs a left solve of an order of A above kc from the
    # size `l`.
    large(t, l) = TrsmThreshold(t.size, t.span, t.aliased, t.unaligned; large=l),
    r = PackThreshold(256, 64, 64, 0),
    complex_right(u=TRSM_NO_PACKING) = by_stride(64 * 1024, 48, r, u),
    real_right(u) = by_stride(512 * 1024, 64, TRSM_NO_PACKING, u),
    f32_large = PackThreshold(512, 12, 0, 18 * 10^6),
    f32_large_t = PackThreshold(0, 16, 0, 0),
    c32_large_t = PackThreshold(0, 32, 0, 6 * 10^6),
    c64_large_t = PackThreshold(0, 8, 0, 128 * 10^6),
    default = (Float32=(left=(large(never, f32_large),
                              large(by_size(PackThreshold(0, 64, 0, 32^3)), f32_large_t)),
                        right=both(by_stride(1024 * 1024, 64))),
               Float64=(left=(large(never, PackThreshold(448, 16, 0, 6 * 10^6)),
                              large(by_size(PackThreshold(0, 128, 0, 32^3)),
                                    PackThreshold(0, 32, 0, 32^3))),
                        right=(real_right(PackThreshold(64, 96, 0, 0)),
                               real_right(PackThreshold(8, 128, 0, 0)))),
               ComplexF32=(left=(large(never, PackThreshold(0, 24, 0, 8 * 10^6)),
                                 large(never, c32_large_t)),
                           right=(complex_right(),
                                  complex_right(PackThreshold(0, 64, 0, 0)))),
               ComplexF64=(left=(large(never, PackThreshold(0, 16, 0, 20 * 10^6)),
                                 large(never, c64_large_t)),
                           right=(complex_right(PackThreshold(0, 96, 0, 0)),
                                  complex_right()))),
    tuned_real = both(by_stride(1536 * 1024, 96)),
    tuned_complex(u=TRSM_NO_PACKING) = by_stride(1024 * 1024, 0, TRSM_NO_PACKING, u)

    (default=default, avx2=default,
     avx512=(Float32=(left=(large(never, f32_large),
                            large(by_size(PackThreshold(256, 256, 0, 0)), f32_large_t)),
                      right=tuned_real),
             Float64=(left=(large(by_size(PackThreshold(128, 128, 128, 0)),
                                  PackThreshold(384, 16, 0, 6 * 10^6)),
                            large(by_size(PackThreshold(96, 128, 0, 0)),
                                  PackThreshold(64, 0, 0, 64^3))),
                      right=tuned_real),
             ComplexF32=(left=(large(by_size(PackThreshold(448, 48, 448, 0)),
                                     PackThreshold(512, 12, 0, 4_500_000)),
                               large(by_size(PackThreshold(64, 128, 0, 0)), c32_large_t)),
                         right=(tuned_complex(),
                                tuned_complex(PackThreshold(0, 0, 0, 160^3)))),
             ComplexF64=(left=(large(by_size(PackThreshold(256, 0, 256, 160^3)),
                                     PackThreshold(384, 12, 0, 0)),
                               large(never, PackThreshold(448, 64, 0, 0))),
                         right=both(tuned_complex()))),
     neon=default)
end

# The entry of a BLAS type in each table of `TRSM_THRESHOLDS` and
# `GEMM_THRESHOLDS`.
type_entry(table, ::Type{Float32}) = table.Float32
type_entry(table, ::Type{Float64}) = table.Float64
type_entry(table, ::Type{ComplexF32}) = table.ComplexF32
type_entry(table, ::Type{ComplexF64}) = table.ComplexF64

# `alg` with the thresholds of `trsm!` `(trsm, trsm_transposed)`.
with_trsm(alg::BySize, (plain, transposed)) =
    BySize(alg.unpacked, alg.packed, alg.a_columns, alg.a_rows, alg.both, plain, transposed,
           alg.rank_k, alg.rank_k_transposed, alg.rank_k_small)

"""
    PROFILE_KC = 256

The steps of the inner dimension per block of the packed algorithm of every
profile of `gemm!`. `kc` changes the bits of `Packed`, so it is the same in
every profile, and two profiles give the same bits.
"""
const PROFILE_KC = 256

"""
    GEMM_THRESHOLDS

The [`PackThreshold`](@ref)s from which the [`BySize`](@ref) algorithms of
`gemm!`, `syrk!` and `herk!` run their packed algorithm: of the default
algorithm (`:default`) and of the profiles of each register file of
[`GEMM_TILES`](@ref) ([`GemmProfile`](@ref)), for each BLAS type, as `(;
a_columns, a_rows, both, rank_k, rank_k_transposed, rank_k_small)`: one for
each form of the unpacked driver of `gemm!` that the packed algorithm
replaces, and those of `syrk!` and `herk!` for `op(A) = A`, for `op(A)`
transposed and for `op(A)` transposed in a small triangle, whose unpacked
driver takes one-vector column groups ([`BySize`](@ref)). They are the same
on every machine and change the speed only.

`a_columns` describes a stored A, `a_rows` a transposed A with stored B,
and `both` two transposed operands. Row panels use the row-load block of the
unpacked algorithm, including its scalar fallbacks. For `both`, threshold rows
are columns of C and threshold columns are rows of C. Rank-k thresholds use
n rows, n columns, and the inner dimension k.

The portable and AVX-512 entries come from shape sweeps on a Xeon W-2145
that compare the packed driver with the blocked unpacked one, with the row
blocks of each profile; AVX2 shares the portable thresholds. The NEON entries
come from a shape sweep on an Apple M1 with its profile row blocks, and the
NEON Float32 transposed rank-k cutoff from held-out shapes with deeper
reductions.

Finite work cutoffs retain packing beyond the measured shape range. A single
set of lower bounds can still select a slower path for individual shapes,
especially both-transposed products, for which the rows of `C` decide: the
portable and AVX-512 `both` entries come from a sweep of 8 to 256 rows, 16
to 1024 columns and inner dimensions of 32 to 1024 and a held-out set of
other shapes, over which the call with a workspace took at most 1.61 times
the faster driver with the default tiles, for wide Float64 products of 16
to 24 rows, which pack only from 1024 columns, and with the AVX-512 profile
1.49 times for the real types and up to 2.1 times for the complex ones,
whose packed tiles pay from 8 rows (ComplexF64) or for rows in multiples
of 32 (ComplexF32).
The `a_columns` entries of the real types and of the AVX-512 ComplexF32
come from a sweep of products with stored A and B of 64 to 4096 rows, 4 to
256 columns and inner dimensions of 8 to 512, with the blocks of rows of
the unpacked driver, and 71 squares and other products of 32 to 2048 with
stored and transposed B, half of them held out: the calls took at most
1.17 to 1.27 times the faster driver on the first set and at most 1.18 to 1.42 times on the
held-out shapes. Thin products of 2048 and 4096 rows, 6 to 32 columns and
inner dimensions of 12 to 64 (0.5 to 2.6 MiB, beyond L2) pack in 62 of 104
Float64 and 30 of 58 Float32 shapes, where the packed call took up to 1.81
(Float64) and 1.60 (Float32) times the unpacked one, more than 1.10 times in
28 and 14 of them; the AVX-512 profile took at most 1.10 times there. The
`a_columns` entries of the default complex types come
from a sweep of products with stored A and stored or transposed B of 16 to
96 rows, 6 to 64 columns and inner dimensions of 6 to 128, and 60 other
shapes of 5 to 160, held out: the calls took at most 1.09 (ComplexF64) and
1.12 (ComplexF32) times the faster driver on the first set, and at most 1.18
and 1.19 times on the held-out shapes, where the entries they replace took
up to 1.64 and 1.78 times. The `a_rows` entries other than that of the AVX-512
ComplexF64 come from a sweep of products with transposed A and stored B of 8
to 1024 rows, 8 to 512 columns and inner dimensions of 8 to 512, and 59
other shapes of 6 to 600, held out: the calls took at most 1.1 to 2.1 times
the faster driver on the first set, the most with the AVX-512 profile at 48
rows, and at most 1.07 to 1.45 times on the held-out shapes. The `rank_k` entries of the default real types and of the AVX-512
types other than ComplexF64, and the AVX-512 ComplexF64 `rank_k_transposed`,
come from a sweep of `syrk!` and `herk!` of orders 8 to 512 and inner
dimensions of 8 to 1024 on both triangles and 56 other shapes of orders 12
to 384, held out: on an idle machine the calls took at most 1.08 to 1.39
times the faster driver on the first set and at most 1.01 to 1.14 times on
the held-out shapes. The `rank_k_transposed` entries of the default
Float32 and ComplexF64 and of the AVX-512 Float64 and ComplexF32 come from
the same sweep for `op(A)` transposed and 63 other shapes of orders 12 to
384, fitted together on an idle machine: the calls took at most 1.00 to
1.39 times the faster driver. The `rank_k_small` entries of the default
Float32, ComplexF32 and ComplexF64 come from a sweep of `syrk!` and `herk!`
with `op(A)` transposed of 6 to 80 rows and inner dimensions of 16 to 2048
on both triangles, which compares the packed driver with the unpacked one of
one-vector column groups: below the entries the unpacked driver took 0.44
to 1.02 times the time of the packed one for Float32 of 16 to 47 rows, 0.77
to 0.97 times for ComplexF32 of 32 to 44 rows and 0.63 to 0.86 times for
ComplexF64 of 8 to 11 rows. At the entries it took 1.06 to 1.16 times as
long for 48 Float32 rows and 0.96 to 1.07 times for 48 ComplexF32 and 12
ComplexF64 rows, so the entries pack there although the unpacked driver
also took 0.73 to 0.98 times as long for Float32 of 49 to 58 rows,
ComplexF32 of 50 to 62 rows and ComplexF64 of 13 to 17 rows. The other
`rank_k_small` entries are those of `rank_k_transposed`, which remains the
threshold of the weighted products, whose other route forms the weighted
copy of `op(A)`, and of the widened products, whose unpacked row panels
convert each element of `op(A)` again for every tile. These tables are not
measured by `measure_gemm_profile`.
"""
const GEMM_THRESHOLDS = let t = PackThreshold,
    default = (Float32=(a_columns=t(0, 6, 12, 128^3), a_rows=t(32, 12, 0, 0),
                        both=t(192, 32, 0, 0), rank_k=t(48, 0, 24, 96^3),
                        rank_k_transposed=t(16, 0, 0, 0),
                        rank_k_small=t(48, 0, 0, 0)),
               Float64=(a_columns=t(0, 6, 12, 96^3), a_rows=t(32, 24, 0, 0),
                        both=t(192, 32, 0, 0), rank_k=t(48, 0, 12, 96^3),
                        rank_k_transposed=t(48, 0, 6, 0),
                        rank_k_small=t(48, 0, 6, 0)),
               ComplexF32=(a_columns=t(24, 24, 12, 24^3), a_rows=t(32, 24, 12, 48^3),
                           both=t(32, 6, 0, 0), rank_k=t(24, 0, 8, 0),
                           rank_k_transposed=t(32, 0, 3, 32^3),
                           rank_k_small=t(48, 0, 3, 32^3)),
               ComplexF64=(a_columns=t(32, 24, 0, 40^3), a_rows=t(8, 12, 8, 12^3),
                           both=t(48, 6, 0, 0), rank_k=t(24, 0, 6, 0),
                           rank_k_transposed=t(8, 0, 0, 0),
                           rank_k_small=t(12, 0, 0, 0)))

    (default=default, avx2=default,
     avx512=(Float32=(a_columns=t(128, 6, 48, 192^3), a_rows=t(64, 0, 0, 0),
                      both=t(192, 64, 0, 0), rank_k=t(192, 0, 24, 160^3),
                      rank_k_transposed=t(64, 0, 3, 0),
                      rank_k_small=t(64, 0, 3, 0)),
             Float64=(a_columns=t(96, 6, 24, 160^3), a_rows=t(32, 12, 0, 0),
                      both=t(256, 32, 0, 0), rank_k=t(192, 0, 12, 128^3),
                      rank_k_transposed=t(48, 0, 0, 32^3),
                      rank_k_small=t(48, 0, 0, 32^3)),
             ComplexF32=(a_columns=t(96, 6, 12, 96^3), a_rows=t(28, 8, 0, 32^3),
                         both=t(32, 32, 0, 0), rank_k=t(64, 0, 0, 64^3),
                         rank_k_transposed=t(32, 0, 0, 0),
                         rank_k_small=t(32, 0, 0, 0)),
             ComplexF64=(a_columns=t(48, 6, 0, 96^3), a_rows=t(24, 24, 4, 0),
                         both=t(128, 16, 0, 0), rank_k=t(128, 0, 8, 0),
                         rank_k_transposed=t(32, 0, 0, 0),
                         rank_k_small=t(32, 0, 0, 0))),
     neon=(Float32=(a_columns=t(0, 0, 0, 192^3), a_rows=t(128, 32, 0, 0),
                     both=t(0, 48, 0, 8^3), rank_k=t(0, 0, 0, 384^3),
                     rank_k_transposed=t(64, 0, 0, 96^3),
                     rank_k_small=t(64, 0, 0, 96^3)),
           Float64=(a_columns=t(0, 160, 0, 128^3), a_rows=t(32, 24, 2, 0),
                     both=t(32, 16, 0, 0), rank_k=t(0, 0, 0, 384^3),
                     rank_k_transposed=t(128, 0, 12, 0),
                     rank_k_small=t(128, 0, 12, 0)),
           ComplexF32=(a_columns=t(0, 0, 0, 512^3), a_rows=t(48, 24, 0, 0),
                        both=t(0, 128, 0, 8^3), rank_k=t(0, 0, 0, 768^3),
                        rank_k_transposed=t(256, 0, 0, 128^3),
                        rank_k_small=t(256, 0, 0, 128^3)),
           ComplexF64=(a_columns=t(24, 128, 0, 0), a_rows=t(24, 24, 0, 0),
                        both=t(0, 0, 0, 256^3), rank_k=t(0, 0, 0, 384^3),
                        rank_k_transposed=t(160, 0, 4, 0),
                        rank_k_small=t(160, 0, 4, 0))))
end

# `BySize` of `unpacked` and `packed` with the thresholds `th`, an entry of
# `GEMM_THRESHOLDS`, and those of `trsm!` without an entry.
default_bysize(unpacked::Unpacked, packed::Packed, th::NamedTuple) =
    BySize(unpacked, packed, th.a_columns, th.a_rows, th.both,
           TrsmThreshold(TRSM_PACK_THRESHOLD), TrsmThreshold(TRSM_PACK_THRESHOLD), th.rank_k,
           th.rank_k_transposed, th.rank_k_small)

# The default algorithm of `gemm!`: the budget tiles, 6 accumulators of 64
# bytes for a real type and 6 pairs of 32 bytes for a complex one
# (`narrow_width`), whose vectors of parts, broadcasts and accumulators take
# the 512 bytes of the real tile, unpacked with the blocks of the rows of `A`
# of `:default` in `GEMM_ROW_BLOCK_BYTES` and packed with the block sizes of
# the profiles, and the reference kernel for other element types.
const BUDGET_TILES = (real=(64, 1, 6, 1), complex=(32, 1, 6, 1))

function default_gemm(::Type{T}) where {T}
    is_blas_type(T) || return Reference()
    tile = T <: Complex ? BUDGET_TILES.complex : BUDGET_TILES.real
    unpacked, packed = profile_algorithms(T, tile, row_block_bytes(T, :default))
    return default_bysize(unpacked, packed, type_entry(GEMM_THRESHOLDS.default, T))
end
default_algorithm(::typeof(gemm!), A::AbstractMatrix{T}, B::AbstractMatrix{T},
                  C::AbstractMatrix{T}) where {T<:BlasFloat} = default_gemm(T)

# The default TRSM uses the portable GEMM tile on the left and two vectors
# by three columns on the right. Right solves advance by columns; independent
# vectors of rows provide concurrent arithmetic chains within each column.
# The packed complex solves take one vector of 64 bytes for the same rows
# (`TRSM_RIGHT_WIDE_ORDER`): on a Xeon W-2145 they took 0.57 to 0.96 times
# the time with AVX-512 code for B of 256 to 512 rows and 48 to 128 columns,
# and 0.98 to 1.04 times with AVX2 code.
const TRSM_RIGHT_TILES = (real=(64, 2, 3, 1), complex=(32, 2, 3, 1),
                          complex_packed=(64, 1, 3, 1))

function default_trsm(::Type{T}) where {T}
    is_blas_type(T) || return Reference()
    unpacked, packed = profile_algorithms(T, T <: Complex ? TRSM_RIGHT_TILES.complex :
                                             TRSM_RIGHT_TILES.real)
    T <: Complex && (packed = profile_algorithms(T, TRSM_RIGHT_TILES.complex_packed)[2])
    th = type_entry(TRSM_THRESHOLDS.default, T)
    return Sided(with_trsm(default_gemm(T), th.left),
                 with_trsm(default_bysize(unpacked, packed,
                                          type_entry(GEMM_THRESHOLDS.default, T)),
                           th.right))
end

# The bytes of the packed block of op(A) that sets `mc`, a portable table
# choice: with `kc = 256`, the speed of Float64 products varies little over
# `mc` from 96 to 384 rows on a Xeon W-2145.
const PACKED_A_BYTES = 384 * 1024

# The columns of the packed block of op(B): the workspace grows with them.
const PROFILE_NC = 2048

"""
    GemmProfile(register_file, unpacked, packed, left, gemm_thresholds,
                trsm_thresholds; right=unpacked)

Parameters of `gemm!` for one element type, which the caller passes to
`gemm!`: `unpacked`, an algorithm without workspace; `packed`, an algorithm
with a workspace of [`gemm_workspace_size`](@ref) bytes; and `bysize`, the
[`BySize`](@ref) algorithm of the two with the thresholds `gemm_thresholds`,
an entry of [`GEMM_THRESHOLDS`](@ref), which packs the large products of the
calls with a workspace. `trsm` is the algorithm of `trsm!` of the profile, a
[`Sided`](@ref): on the left the `BySize` of the unpacked algorithm `left`,
with a tile of [`TRSM_LEFT_TILES`](@ref), and of `packed`, and on the right
the `BySize` of `right` and `packed`, with the thresholds `trsm_thresholds`, an entry of
[`TRSM_THRESHOLDS`](@ref).
`register_file` is the key of [`GEMM_TILES`](@ref) that gave them,
`:default` for the profile of the default algorithms, or `:measured` for
[`measure_gemm_profile`](@ref). Every profile of [`gemm_profile`](@ref) and
`measure_gemm_profile` gives the same bits ([`PROFILE_KC`](@ref)):
`unpacked` those of the reference kernel, and `packed` and `bysize` those of
the reference kernel on blocks of `PROFILE_KC` steps; `trsm` those of the
reference kernel of `trsm!`. A profile constructed with a `packed` of
another `kc` blocks `k` by that `kc`.
"""
struct GemmProfile{U<:Algorithm,P<:Algorithm,S<:Algorithm,M<:Algorithm}
    register_file::Symbol
    unpacked::U
    packed::P
    bysize::S
    trsm::M
end
function GemmProfile(register_file::Symbol, unpacked::Unpacked, packed::Packed,
                     left::Unpacked, gemm_thresholds::NamedTuple,
                     trsm_thresholds::NamedTuple; right::Unpacked=unpacked)
    bysize = default_bysize(unpacked, packed, gemm_thresholds)
    left_bysize = default_bysize(left, packed, gemm_thresholds)
    right_bysize = default_bysize(right, packed, gemm_thresholds)
    return GemmProfile(register_file, unpacked, packed, bysize,
                       Sided(with_trsm(left_bysize, trsm_thresholds.left),
                             with_trsm(right_bysize, trsm_thresholds.right)))
end
GemmProfile(register_file::Symbol, ::Reference, ::Reference) =
    GemmProfile(register_file, Reference(), Reference(), Reference(), Reference())

"""
    gemm_profile(T, register_file::Symbol) -> GemmProfile

The profile of `gemm!` for element type `T` from the table [`GEMM_TILES`](@ref):
its first tile for `register_file`, as [`Unpacked`](@ref) with the blocks of
the rows of `A` of [`GEMM_ROW_BLOCK_BYTES`](@ref) and as [`Packed`](@ref) with
`kc = PROFILE_KC`. The caller names the register file of the code that will
run, which can be narrower than the host's: a Julia image built for AVX2 runs
AVX2 code on an AVX-512 machine. Nothing here reads the host. For an element
type other than the four BLAS types, both algorithms are [`Reference`](@ref).
`register_file = :default` gives the profile of the default algorithms, whose
`bysize` is `default_algorithm(gemm!, T)` and whose `trsm` is
`default_algorithm(trsm!, T)`, without reference to a register file. An
unknown register file raises an `ArgumentError`.

The first call of `gemm!` with a profile's algorithm can compile it. The
package image covers the default product algorithms and a bounded set of
explicit triangular calls, including right-side Float32 and Float64 TRSM
with `gemm_profile(T, :neon).trsm` on matrices with native real scalars.
Run-time character flags can compile all four real or nine complex operation
pairs at once. The matrix-wrapper form specializes on the requested pair and
defers other pairs until used. Warm the chosen entry form before timing.
"""
function gemm_profile(::Type{T}, register_file::Symbol) where {T}
    register_file === :default && return default_profile(T)
    entry = gemm_tiles(register_file)
    is_blas_type(T) || return GemmProfile(register_file, Reference(), Reference())
    tile = first(T <: Complex ? entry.complex : entry.real)
    row_bytes = row_block_bytes(T, register_file)
    unpacked, packed = profile_algorithms(T, tile, row_bytes)
    return GemmProfile(register_file, unpacked, packed,
                       trsm_left_unpacked(T, register_file),
                       type_entry(GEMM_THRESHOLDS[register_file], T),
                       type_entry(TRSM_THRESHOLDS[register_file], T);
                       right=trsm_right_unpacked(T, register_file, unpacked, row_bytes))
end

# The profile of the default algorithms of `gemm!` and `trsm!`.
function default_profile(::Type{T}) where {T}
    is_blas_type(T) || return GemmProfile(:default, Reference(), Reference())
    bysize = default_gemm(T)
    return GemmProfile(:default, bysize.unpacked, bysize.packed, bysize, default_trsm(T))
end

# The unpacked algorithm of the right side of `trsm!` for a profile with the
# thresholds of `file`: the GEMM tile `unpacked`, except 2x4 for complex types
# with NEON thresholds, which the M1 right-solve comparison favors for
# ComplexF64 over the 1x6 GEMM tile.
trsm_right_unpacked(::Type{T}, file::Symbol, unpacked::Unpacked, row_bytes) where {T} =
    file === :neon && T <: Complex ? first(profile_algorithms(T, (32, 2, 4, 1), row_bytes)) :
    unpacked

# The unpacked algorithm of the left side of `trsm!` for a register file.
function trsm_left_unpacked(::Type{T}, register_file::Symbol) where {T}
    entry = TRSM_LEFT_TILES[register_file]
    return first(profile_algorithms(T, T <: Complex ? entry.complex : entry.real))
end

function gemm_tiles(register_file::Symbol)
    register_file in keys(GEMM_TILES) || throw_register_file(register_file)
    return GEMM_TILES[register_file]
end

@noinline throw_register_file(register_file) =
    throw(ArgumentError("unknown register file :$register_file; known: " *
                        join((":$k" for k in keys(GEMM_TILES)), ", ")))

"""
    gemm_tiles(T, register_file) -> Tuple

The candidate tiles `(bytes, R, NR, KU)` of [`GEMM_TILES`](@ref) for the
element type `T`, one of the four BLAS types, and the register file
`register_file`, a key of the table, best first: the entry of the real or of
the complex types. Another register file or element type raises an
`ArgumentError`.
"""
gemm_tiles(::Type{T}, register_file::Symbol) where {T} =
    complex_entry(gemm_tiles(register_file), blas_type(T))

"""
    trsm_left_tile(T, register_file) -> Tuple

The tile of the left side of `trsm!` in [`TRSM_LEFT_TILES`](@ref) for the
element type `T`, one of the four BLAS types, and the register file
`register_file`: the entry of the real or of the complex types. Another
register file or element type raises an `ArgumentError`.
"""
trsm_left_tile(::Type{T}, register_file::Symbol) where {T} =
    complex_entry(table_entry(TRSM_LEFT_TILES, register_file), blas_type(T))

"""
    gemm_row_block_bytes(T, register_file) -> Int

The bytes of [`GEMM_ROW_BLOCK_BYTES`](@ref) for the element type `T`, one of
the four BLAS types, and the register file `register_file`, or `:default`
for the entry of the default algorithms. Another register file or element
type raises an `ArgumentError`.
"""
gemm_row_block_bytes(::Type{T}, register_file::Symbol) where {T} =
    type_entry(table_entry(GEMM_ROW_BLOCK_BYTES, register_file), blas_type(T))

"""
    gemm_thresholds(T, register_file) -> NamedTuple

The thresholds `(a_columns, a_rows, both, rank_k, rank_k_transposed,
rank_k_small)` of
[`GEMM_THRESHOLDS`](@ref) for the element type `T`, one of the four BLAS
types, and the register file `register_file`, or `:default` for the entry
of the default algorithms. Another register file or element type raises an
`ArgumentError`.
"""
gemm_thresholds(::Type{T}, register_file::Symbol) where {T} =
    type_entry(table_entry(GEMM_THRESHOLDS, register_file), blas_type(T))

"""
    trsm_thresholds(T, register_file) -> NamedTuple

The thresholds `(left, right)` of [`TRSM_THRESHOLDS`](@ref) for the element
type `T`, one of the four BLAS types, and the register file
`register_file`, or `:default` for the entry of the default algorithms:
each a pair of [`TrsmThreshold`](@ref)s for `op(A) = A` and for a
transposed `A`. Another register file or element type raises an
`ArgumentError`.
"""
trsm_thresholds(::Type{T}, register_file::Symbol) where {T} =
    type_entry(table_entry(TRSM_THRESHOLDS, register_file), blas_type(T))

complex_entry(entry::NamedTuple, ::Type{T}) where {T} = T <: Complex ? entry.complex : entry.real
function table_entry(table::NamedTuple, register_file::Symbol)
    register_file in keys(table) || throw_register_file(register_file)
    return table[register_file]
end
function blas_type(::Type{T}) where {T}
    is_blas_type(T) || throw(ArgumentError("the tables hold entries for Float32, Float64, " *
                                           "ComplexF32 and ComplexF64, got $T"))
    return T
end

# `Unpacked` and `Packed` with the tile `(bytes, R, NR, KU)` for type T, and
# blocks of `row_bytes` of each row of `A` (`GEMM_ROW_BLOCK_BYTES`), whole
# vectors without it, with equivalent scalar-fallback settings canonicalized.
function profile_algorithms(::Type{T}, (bytes, R, NR, KU),
                            row_bytes::Union{Int,Nothing}=nothing) where {T}
    W = bytes ÷ sizeof(real(T))
    MR = R * W
    mc = MR * max(1, PACKED_A_BYTES ÷ (PROFILE_KC * sizeof(T) * MR))
    KB = row_bytes === nothing ? W : row_block_steps(T, W, row_bytes)
    KB = effective_row_block_steps(T, W, KB)
    return (Unpacked{W,R,NR,KU,KB}(), Packed{W,R,NR,KU}(mc, PROFILE_KC, PROFILE_NC))
end

# The steps of a block of `row_bytes` of the rows of `A`, from 1 to W.
row_block_steps(::Type{T}, W::Int, row_bytes::Int) where {T} =
    clamp(row_bytes ÷ sizeof(T), 1, W)

# Complex elements of at least 16 bytes use scalar loads even in edge tiles.
# Match the portable setting to reuse equivalent specializations. ComplexF32
# edges can use blocks even when the full tile cannot, so retain their KB.
effective_row_block_steps(::Type{T}, W::Int, KB::Int) where {T} =
    T <: Complex && sizeof(T) >= 16 ?
    row_block_steps(T, W, row_block_bytes(T, :default)) : KB

function profile_row_steps(::Type{T}, (bytes, R, NR, KU), register_files) where {T}
    W = bytes ÷ sizeof(real(T))
    return unique([effective_row_block_steps(T, W,
                       row_block_steps(T, W, row_block_bytes(T, k)))
                   for k in (register_files..., :default)])
end

# The entry of `GEMM_ROW_BLOCK_BYTES` of a register file for type T.
row_block_bytes(::Type{T}, register_file::Symbol) where {T} =
    type_entry(GEMM_ROW_BLOCK_BYTES[register_file], T)

"""
    measure_gemm_profile(T; register_files=keys(GEMM_TILES), rounds=7,
                         threshold_file=nothing, row_shapes=nothing)
        -> (profile, seconds)

Time every tile of [`GEMM_TILES`](@ref) for the given register files on this
host, and return the profile of the fastest, with `register_file = :measured`,
and the time per multiply-add of each tile, its time per call divided by its
`R W × NR` elements and `PROFILE_KC` steps, as a vector of `tile => seconds`
pairs in the order of the table. A tile is timed alone, on packed panels of
`PROFILE_KC` steps that stay in the cache, as the packed algorithm runs it;
each time is the least of `rounds` rounds, in which the tiles take turns, so
that a change of clock speed during the measurement affects them alike.
The unpacked algorithm of the profile reads the rows of `A` in the blocks of
[`GEMM_ROW_BLOCK_BYTES`](@ref) of the given register files and of the
default that the fastest tile runs fastest on a panel of rows of
`PROFILE_KC` steps, timed the same way.
Settings ignored by both full and edge tiles share the default's block setting.
A single remaining block candidate needs no row-panel timing. ComplexF32 keeps
distinct settings because its edge tiles can use block loads even when its full
tile cannot; full-tile timing alone does not rank those edge costs.

With `row_shapes = [(m, n, k, weight), ...]`, row-block selection instead times
complete unpacked `transpose(A) * B` products of the supplied positive dimensions,
with alpha one and beta zero. Positive finite weights describe relative call
frequencies; the score is the weighted sum of the least seconds per call.
Weights are converted to Float64 and scaled by their maximum; extremely small
relative weights can round to zero. This option changes only row-block selection,
not the packed-tile score returned in `seconds`, the thresholds, or portable
defaults. Record the shapes, weights and returned profile with results. The
matrices are dense, deterministic, and reused between calls; this measures a
warm workload, not streaming data or other scalar/transpose/layout patterns.
Supplying many or large shapes increases setup memory and compilation cost.

`threshold_file` selects the packing-threshold family independently of the
measured tile. Its default is `:neon` on AArch64 and the winning tile's first
register file elsewhere. All requested tile candidates remain eligible.

The choice measures the code that runs, whatever the host reports. It can
differ between runs when two tiles are about as fast; the bits do not depend
on it. The first call compiles every tile, a few seconds in all; the timing
itself takes a few milliseconds per tile. For an element type other than the
four BLAS types, the profile of `Reference` is returned without timing.
"""
function measure_gemm_profile(::Type{T}; register_files=keys(GEMM_TILES),
                              rounds::Integer=7, threshold_file::Union{Nothing,Symbol}=nothing,
                              row_shapes=nothing) where {T}
    # The first listed file that holds the winning tile supplies the default
    # thresholds, so the collection must have an order.
    register_files isa Union{Tuple,AbstractVector} ||
        throw(ArgumentError("measure_gemm_profile: register_files must be a tuple or vector of names"))
    register_files = Tuple(register_files)
    isempty(register_files) && throw(ArgumentError("measure_gemm_profile: register_files must not be empty"))
    all(k -> k isa Symbol && k in keys(GEMM_TILES), register_files) ||
        throw(ArgumentError("measure_gemm_profile: register_files must name known register files"))
    threshold_file === nothing || gemm_tiles(threshold_file)
    rounds >= 1 || throw(ArgumentError("measure_gemm_profile: rounds must be positive"))
    shapes = validate_row_shapes(row_shapes)
    is_blas_type(T) || return (GemmProfile(:measured, Reference(), Reference()),
                              Pair{Algorithm,Float64}[])
    tiles = unique([t for k in register_files
                    for t in (T <: Complex ? gemm_tiles(k).complex : gemm_tiles(k).real)])
    best = fastest_cases([TileCase(T, t) for t in tiles], rounds)
    tile = tiles[within_margin(best)]
    # Tile candidates remain independent of the threshold family: a wide
    # tile can win on NEON without selecting x86 packing thresholds.
    winner_file = first(k for k in register_files
                        if tile in (T <: Complex ? gemm_tiles(k).complex : gemm_tiles(k).real))
    file = measured_threshold_file(threshold_file, winner_file)
    # The blocks of the rows of `A` of the register files and of the default,
    # with the tile on a panel of rows.
    steps = profile_row_steps(T, tile, register_files)
    kb = length(steps) == 1 ? only(steps) :
         steps[within_margin(row_block_scores(T, tile, steps, shapes, rounds))]
    unpacked, packed = profile_algorithms(T, tile, kb * sizeof(T))
    profile = GemmProfile(:measured, unpacked, packed, trsm_left_unpacked(T, file),
                          type_entry(GEMM_THRESHOLDS[file], T),
                          type_entry(TRSM_THRESHOLDS[file], T);
                          right=trsm_right_unpacked(T, file, unpacked, kb * sizeof(T)))
    seconds = Pair{Algorithm,Float64}[profile_algorithms(T, t)[1] => s
                                      for (t, s) in zip(tiles, best)]
    return (profile, seconds)
end

"""
    PROFILE_MARGIN

The margin of `measure_gemm_profile`, 0.03: it takes the first candidate, in
the order of the tables, whose time is within this fraction of the least
time, so that a later candidate replaces an earlier one only when it is
faster by more than the run-to-run variation of the measurement.
"""
const PROFILE_MARGIN = 0.03

# The index of the first time within `PROFILE_MARGIN` of the least.
within_margin(times) = findfirst(<=(minimum(times) * (1 + PROFILE_MARGIN)), times)

# Shapes describe call frequencies, so their score uses seconds per complete
# product rather than seconds per multiply-add. Scaling all weights is neutral.
function validate_row_shapes(shapes)
    shapes === nothing && return nothing
    result = Tuple{Int,Int,Int,Float64}[]
    for shape in shapes
        shape isa Tuple && length(shape) == 4 ||
            throw(ArgumentError("row_shapes entries must be (m, n, k, weight) tuples"))
        m, n, k, weight = shape
        all(d -> d isa Integer && !(d isa Bool) && 0 < d <= typemax(Int), (m, n, k)) ||
            throw(ArgumentError("row_shapes dimensions must be positive integers fitting Int"))
        weight isa Real && isfinite(weight) && weight > 0 ||
            throw(ArgumentError("row_shapes weights must be positive and finite"))
        w = Float64(weight)
        isfinite(w) && w > 0 ||
            throw(ArgumentError("row_shapes weights must fit positive finite Float64 values"))
        push!(result, (Int(m), Int(n), Int(k), w))
    end
    isempty(result) && throw(ArgumentError("row_shapes must not be empty"))
    scale = maximum(last, result)
    return [(m, n, k, w / scale) for (m, n, k, w) in result]
end

row_block_scores(::Type{T}, tile, steps, ::Nothing, rounds) where {T} =
    fastest_cases([TileCase(T, tile, s) for s in steps], rounds)

function row_block_scores(::Type{T}, tile, steps, shapes, rounds) where {T}
    cases = [RowProductCase(T, first(profile_algorithms(T, tile, s * sizeof(T))), m, n, k)
             for s in steps for (m, n, k, _) in shapes]
    return weighted_row_scores(fastest_cases(cases, rounds), last.(shapes))
end

function weighted_row_scores(times, weights)
    count = length(weights)
    return [sum(times[offset + j] * weights[j] for j in 1:count)
            for offset in 0:count:(length(times) - count)]
end

mutable struct RowProductCase{T,A<:Unpacked}
    algorithm::A
    a::Matrix{T}
    b::Matrix{T}
    c::Matrix{T}
    reps::Int
end

function RowProductCase(::Type{T}, algorithm::Unpacked, m::Int, n::Int, k::Int) where {T}
    a = [T(0.5 + 0.5 * mod(7i + j, 97) / 97) for i in 1:k, j in 1:m]
    b = [T(0.5 + 0.5 * mod(5i + j, 89) / 89) for i in 1:k, j in 1:n]
    case = RowProductCase(algorithm, a, b, zeros(T, m, n), 1)
    run_row_product(case)
    once = run_row_product(case)
    case.reps = clamp(ceil(Int, TIMING_SECONDS / max(once, 1e-9)), 1, 10^6)
    return case
end

tile_seconds(case::RowProductCase) = run_row_product(case)

@noinline function run_row_product(case::RowProductCase{T}) where {T}
    start = time_ns()
    for _ in 1:case.reps
        gemm!('T', 'N', one(real(T)), case.a, case.b, zero(real(T)), case.c,
              case.algorithm)
    end
    return (time_ns() - start) * 1e-9 / case.reps
end

# The least time of each case over `rounds` rounds, in which the cases take
# turns.
function fastest_cases(cases::Vector, rounds::Integer)
    best = fill(Inf, length(cases))
    for r in 1:rounds, j in eachindex(cases)
        i = mod1(j + r, length(cases))
        best[i] = min(best[i], tile_seconds(cases[i]))
    end
    return best
end

# A tile on its own panels: `A` packed as the packed driver packs it, by
# columns of elements or, for a complex type, of separate parts, or for
# `P > 0` by rows of `PROFILE_KC` elements, `PROFILE_ROW_STRIDE` elements
# apart, read in blocks of `P` steps (`RowPanel{T,P}`); `B` by rows; `α = 1` and `β = 0`, so that repeated calls
# keep `C` bounded. `reps` calls take about `TIMING_SECONDS`.
mutable struct TileCase{T,K<:RegisterTile,P,A<:Vector}
    tile::K
    a::A
    b::Vector{T}
    c::Vector{T}
    reps::Int
end

const TIMING_SECONDS = 2e-4
# The row stride of `A` by rows: not a power of two, whose rows would share
# cache sets, as rows of an unpacked `A` usually do not.
const PROFILE_ROW_STRIDE = PROFILE_KC + 8

function TileCase(::Type{T}, (bytes, R, NR, KU), P::Int=0) where {T}
    F = real(T)
    W = bytes ÷ sizeof(F)
    MR = R * W
    parts = P == 0 ? components(a_layout(T)) : 1
    # Values in [0.5, 1), the same on every run.
    E = P == 0 ? F : T
    a = [E(0.5 + 0.5 * ((7i) % 97) / 97)
         for i in 1:(parts * MR * (P == 0 ? PROFILE_KC : PROFILE_ROW_STRIDE))]
    b = [T(0.5 + 0.5 * ((5i) % 89) / 89) for i in 1:(NR * PROFILE_KC)]
    tile = RegisterTile{W,R,NR,KU}()
    case = TileCase{T,typeof(tile),P,typeof(a)}(tile, a, b, zeros(T, MR * NR), 1)
    run_tile(case)
    once = run_tile(case)
    case.reps = clamp(ceil(Int, TIMING_SECONDS / max(once, 1e-9)), 1, 10^6)
    return case
end

# The seconds per multiply-add of the tile.
tile_seconds(case::TileCase{T,RegisterTile{W,R,NR,KU}}) where {T,W,R,NR,KU} =
    run_tile(case) / (R * W * NR * PROFILE_KC)

# The seconds per call of `case.reps` calls of the tile.
@noinline function run_tile(case::TileCase{T,RegisterTile{W,R,NR,KU},P}) where {T,W,R,NR,
                                                                                KU,P}
    F = real(T)
    MR = R * W
    form = TileProduct{false,false,false}()
    α, β = tile_scalar(T, one(F)), tile_scalar(T, zero(F))
    GC.@preserve case begin
        a = P > 0 ? RowPanel{T,P}(pointer(case.a), PROFILE_ROW_STRIDE) :
            micro_panel(a_layout(T), Ptr{T}(pointer(case.a)), 1, MR, PROFILE_KC)
        b = RowPanel{T}(pointer(case.b), NR)
        c = ColumnPanel{T}(pointer(case.c), MR)
        t0 = time_ns()
        for _ in 1:(case.reps)
            gemm_tile!(case.tile, form, PROFILE_KC, α, a, b, β, c)
        end
        t1 = time_ns()
    end
    return (t1 - t0) * 1e-9 / case.reps
end

# This is a setup policy, not an instruction-set query inside a kernel.
measured_threshold_file(requested, winner; arch=Sys.ARCH) =
    requested === nothing ? (arch === :aarch64 ? :neon : winner) : requested

# Keep the compact representation used in records; interactive displays name
# the fields of composite parameter objects.
function Base.show(io::IO, ::MIME"text/plain", value::Union{PackThreshold,TrsmThreshold,BySize,Sided,GemmProfile})
    print(io, nameof(typeof(value)), "(")
    for name in fieldnames(typeof(value))
        print(io, "\n  ", name, " = ")
        show(io, getfield(value, name))
    end
    print(io, "\n)")
end
