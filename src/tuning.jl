# Tuned parameters of `gemm!` (implementation plan, section 3.10): a table of
# register tiles keyed by a register file that the caller names, and a chooser
# that times the tiles of the table on the host. Both run outside the kernels,
# once, and return algorithms that the caller passes to `gemm!` as it passes
# any other algorithm. Nothing here is read by a kernel or kept in the process.
#
# Every profile gives the same bits. A tile changes the speed only, and so do
# `mc` and `nc`; the one parameter that changes the bits of `Packed`, `kc`, is
# `PROFILE_KC` in every profile. So `gemm!` with the unpacked algorithm of any
# profile gives the bits of the reference kernel, and with the packed
# algorithm of any profile the bits of the reference kernel applied to blocks
# of `PROFILE_KC` steps, on every machine.
#
# The tiles of the table are those measured fastest on one machine of each
# register file (records in `doc/measurements`):
# - `:avx2`, 16 registers of 32 bytes: the budget tiles, measured with AVX2
#   code on a Xeon W-2145 (`gemm_tile_skylake-avx512_20261004`,
#   `gemm_complex_tile_skylake-avx512_20261004`).
# - `:avx512`, 32 registers of 64 bytes: the tiles of 24 accumulators, the
#   real one in `gemm_packed_skylake-avx512_20261004` and the complex one in
#   `gemm_complex_packed_skylake-avx512_20261004`.
# - `:neon`, 32 registers of 16 bytes: the tiles that an exploratory sweep of
#   `Packed` on an Apple M1 found fastest for Float64 and ComplexF64 at 512;
#   the sweep is not in the repository. Float32 and ComplexF32 take tiles of
#   the same vector bytes.
# Block sizes were measured on the Xeon only: `mc` within 3% from 96 to 384
# rows, the packed block of `op(A)` of about `PACKED_A_BYTES`.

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
"""
const GEMM_TILES = (avx2=(real=((64, 1, 6, 1), (32, 3, 4, 1), (32, 2, 6, 1)),
                          complex=((32, 1, 6, 1), (32, 1, 4, 1))),
                    avx512=(real=((64, 4, 6, 2), (64, 3, 8, 1), (64, 2, 12, 1)),
                            complex=((64, 2, 6, 1), (64, 1, 12, 1), (64, 1, 8, 1))),
                    neon=(real=((64, 1, 6, 1),), complex=((32, 2, 4, 1),)))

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
of one element per lane takes an instruction per lane on x86 and per pair of
lanes on NEON. Measured with the default tiles
(`doc/measurements/gemm_row_blocks_20261010`), on 96 × 96 × 96 and
64 × 64 × 256:

- `:default`, 32 bytes in Float64 and whole vectors in the other types:
  blocks of 32 bytes in Float64 took 0.91 of the time of whole vectors on a
  Xeon W-2145, 0.90 to 0.92 in code for 16 registers of 32 bytes there, and
  were 14 to 17% faster on an Apple M1. In Float32, blocks of 16 or 32
  bytes took 1.10 to 1.15 times as long on the Xeon.
- `:avx512`, 64 bytes, whole vectors of the default tiles: on a Xeon
  W-2145, blocks of 16 bytes took 1.07 to 1.47 times as long.
- `:avx2`, 16 bytes: in code for 16 registers of 32 bytes on the Xeon, 0.85
  to 0.88 of the time of whole vectors in Float64, 0.90 to 0.92 in Float32
  and 0.71 to 0.72 in ComplexF32.
- `:neon`, one element in Float64 and 16 bytes in Float32: on an Apple M1,
  whole vectors took 1.20 to 1.32 times the time of one element in the real
  types, and blocks of 16 bytes were 17 to 23% faster than one element in
  Float32. The AArch64 code of the Float64 tile with blocks moves registers
  through the stack, 4 to 14.5 loads and stores per 24 multiply-adds, and with
  one element at a time none. The complex tile of `:neon`, of two vectors,
  reads one element at a time for every block.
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
rows and many columns, where the update and the solve of the right side
favor the tiles of `GEMM_TILES`; the packed algorithm of the profile, which
runs the large problems, keeps its tile.

- `:avx2` and `:neon`: the budget tiles, those of the default;
- `:avx512`: 16 columns for a real type and 8 for a complex one. On a Xeon
  W-2145, with the packed algorithm of the profile and against MKL, the left
  side took 2.03 times MKL's time in Float64 for 8 rows of 600 columns where
  the tile of the profile took 5.06, 0.68 for 16 × 16 where it took 2.31, and
  1.71 for 64 × 64 where it took 2.29; in ComplexF64 0.96 for 16 × 16 where
  it took 1.89.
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
transposed. They change the speed only. `TRSM_PACK_THRESHOLD` is more than
`256^3` multiply-adds, and `TRSM_NO_PACKING` packs no `B` with an order of
`A` up to `kc`.

Measured on a Xeon W-2145, with the mean over the shapes of the time of the
choice divided by that of the faster algorithm: on the left for orders of `A`
from 16 to 256 and 16 to 6000 columns of `B`
(`doc/measurements/trsm_left_skylake-avx512_20261008`), and on the right for
the same orders and 16 to 4096 rows of `B`
(`doc/measurements/trsm_thresholds_skylake-avx512_20261007`),
for `B` with columns an odd multiple of 2^6 to 2^14 bytes apart and for
shapes between those (`doc/measurements/trsm_stride_skylake-avx512_20261007`).
On the left, a real type with `op(A)` transposed was measured on random
shapes of orders up to 256 and up to 2048 columns and on every size of one
dimension (`doc/measurements/bysize_thresholds_skylake-avx512_20261008`),
where a fixed rule that packed from an order of 16 took 1.029 to 1.176 on
average and up to 3.68 times as long. On the right, random shapes of orders
up to 256 and up to 4096 rows with columns of every alignment
(`doc/measurements/trsm_right_skylake-avx512_20261008`) chose the
thresholds for columns that do not all start at a multiple of 64 bytes,
which the records of the stride did not time; with them the groups that
changed take 1.002 to 1.007 of the faster time on average, against 1.004 to
1.017:

- `:default`: on the left, `TRSM_PACK_THRESHOLD`, except that Float32 never
  packs with `op(A) = A` (1.002, where `TRSM_PACK_THRESHOLD` gave 1.005 and
  up to 1.17 times as long) and ComplexF64 packs from an order of 224 with
  200 columns (1.002, against 1.005 and up to 1.33 times as long), and that
  with `op(A)` transposed ComplexF64 never packs (1.005), ComplexF32 packs
  from 64 columns (1.002, against 1.008 from 128 columns), Float32 from 8
  columns and `32^3` multiply-adds (1.002) and Float64 from 24 columns and
  `32^3` multiply-adds (1.001). On the
  right, the span of the stride of `B` decides ([`TrsmThreshold`](@ref)):
  real types pack from a span of 1 MiB (Float32) or 512 KiB (Float64) and an
  order of 64, and not by size (1.004 to 1.008, against 1.025 to 1.065 and
  up to 2.67 times as long by size); with columns an odd multiple of 64 or
  256 bytes apart, packing took 0.92 to 1.45 of the unpacked time from an
  order of 96. Complex types pack from 256 rows and an order of 64, and from
  a span of 64 KiB and an order of 48 (1.001 to 1.007, against 1.014 to
  1.028). With columns that do not all start at a multiple of 64 bytes,
  Float64 also packs from 64 rows and an order of 96 with `op(A) = A` and
  from 8 rows and an order of 128 with `op(A)` transposed, ComplexF64 from an
  order of 96 with `op(A) = A` and ComplexF32 from an order of 64 with
  `op(A)` transposed.
- `:avx512`: the left tiles of [`TRSM_LEFT_TILES`](@ref) and the packed tile
  of the profile differ. With `op(A) = A`, Float64 packs from an order of
  128 with 128 columns and ComplexF64 from an order of 192 and `160^3`
  multiply-adds (1.005 each); Float32 and ComplexF32 never (1.000). With
  `op(A)` transposed, ComplexF64 packs from an order of 48 with 64 columns
  (1.002, against 1.014 from an order of 64 with 128 columns) and ComplexF32
  from an order of 80 with 64 columns and `96^3` multiply-adds (1.001,
  against 1.013 from an order of 96 with 128 columns), Float32 from an order
  of 160 with 6 columns and Float64 from an order of 64 and `64^3`
  multiply-adds (1.004 each). On the right, real
  types pack from a span of 1.5 MiB and an order of 96, and complex types
  from a span of 1 MiB, and not by size (1.001 to 1.014, against 1.014 to
  1.077 and up to 2.05 times as long with `TRSM_PACK_THRESHOLD`). With
  columns that do not all start at a multiple of 64 bytes, ComplexF32 also
  packs from `160^3` multiply-adds with `op(A)` transposed.
- `:avx2` and `:neon`: those of `:default`, whose tiles they share on the
  left with AVX2; not measured separately.
"""
const TRSM_THRESHOLDS = let w = TrsmThreshold(TRSM_PACK_THRESHOLD),
    never = TrsmThreshold(TRSM_NO_PACKING), by_size = TrsmThreshold,
    # By the stride of B from a span of `bytes` and an order of A of k, by the
    # size t, and from u with columns that do not start at multiples of 64
    # bytes.
    by_stride(bytes, k, t=TRSM_NO_PACKING, u=TRSM_NO_PACKING) =
        TrsmThreshold(t, bytes, PackThreshold(0, 0, k, 0), u),
    both(t) = (t, t),
    r = PackThreshold(256, 64, 64, 0),
    complex_right(u=TRSM_NO_PACKING) = by_stride(64 * 1024, 48, r, u),
    real_right(u) = by_stride(512 * 1024, 64, TRSM_NO_PACKING, u),
    default = (Float32=(left=(never, by_size(PackThreshold(0, 8, 0, 32^3))),
                        right=both(by_stride(1024 * 1024, 64))),
               Float64=(left=(w, by_size(PackThreshold(0, 24, 0, 32^3))),
                        right=(real_right(PackThreshold(64, 96, 0, 0)),
                               real_right(PackThreshold(8, 128, 0, 0)))),
               ComplexF32=(left=(w, by_size(PackThreshold(16, 64, 16, 0))),
                           right=(complex_right(),
                                  complex_right(PackThreshold(0, 64, 0, 0)))),
               ComplexF64=(left=(by_size(PackThreshold(224, 200, 224, 0)), never),
                           right=(complex_right(PackThreshold(0, 96, 0, 0)),
                                  complex_right()))),
    tuned_real = both(by_stride(1536 * 1024, 96)),
    tuned_complex(u=TRSM_NO_PACKING) = by_stride(1024 * 1024, 0, TRSM_NO_PACKING, u)

    (default=default, avx2=default,
     avx512=(Float32=(left=(never, by_size(PackThreshold(160, 6, 0, 0))),
                      right=tuned_real),
             Float64=(left=(by_size(PackThreshold(128, 128, 128, 0)),
                            by_size(PackThreshold(64, 0, 0, 64^3))),
                      right=tuned_real),
             ComplexF32=(left=(never, by_size(PackThreshold(80, 64, 80, 96^3))),
                         right=(tuned_complex(),
                                tuned_complex(PackThreshold(0, 0, 0, 160^3)))),
             ComplexF64=(left=(by_size(PackThreshold(192, 0, 192, 160^3)),
                               by_size(PackThreshold(48, 64, 48, 0))),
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
           alg.rank_k, alg.rank_k_transposed)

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
a_columns, a_rows, both, rank_k, rank_k_transposed)`: one for each form of
the unpacked driver of `gemm!` that the packed algorithm replaces, and those
of `syrk!` and `herk!` for `op(A) = A` and transposed. They are the same on
every machine and change the speed only.

The unpacked driver reads `A` by columns as vectors (`a_columns`), the rows
of `A` one element at a time (`a_rows`), or computes `transpose(C)` and
stores it into the rows of `C` (`both`), by vectors of the rows of tiles
transposed in registers for real `α` and `β`, and one element at a time for
complex ones and for the tiles of few columns or rows; packing
copies each element of `op(B)` once for all the rows of the tiles. Measured
on a Xeon W-2145 with random shapes of 1 to 768 rows, columns and inner
dimension, against the unpacked driver on the blocks of `kc` steps of the
inner dimension that `BySize` runs
(`doc/measurements/bysize_thresholds_skylake-avx512_20261009`, after
`doc/measurements/bysize_thresholds_skylake-avx512_20261008` and
`doc/measurements/sizes_skylake-avx512_20261008`, which timed it on the
whole inner dimension). A threshold changed where it gained in a test on
shapes that its search did not see. With `A` by rows the unpacked driver
reads blocks of steps transposed in registers, and packing pays from larger
products: the thresholds of `a_rows` and `rank_k_transposed` of the real
types changed with it
(`doc/measurements/gemm_rows_transposed_skylake-avx512_20261009`), where
the 7 changed took 1.002 to 1.027 times the time of the faster algorithm on
average, and 1.007 to 1.066 before. ComplexF64 reads its rows one element at
a time (`doc/measurements/gemm_register_file_20261010`). The default Float64
reads blocks of 32 bytes of the rows, which took 0.91 of the time of whole
vectors in `gemm!` and 0.89 in `syrk!` on shapes from 1 μs; its
`rank_k_transposed` changed with it to `PackThreshold(48, 0, 6, 0)`, 1.008
times the time of the faster algorithm on average where that before took
1.016, and its `a_rows` stayed
(`doc/measurements/default_row_blocks_skylake-avx512_20261011`). Over both
sets of shapes, the 12 changed
thresholds of `gemm!` took 1.003 to 1.023 times the time of the faster
algorithm on average, where those of 2ddf90d took 1.008 to 1.065, and the 5
of `syrk!` and `herk!` 1.001 to 1.007, where those took 1.006 to 1.012. No
single threshold fits `both` well: these took 1.011 to 1.051 after the
transposed store, which made the unpacked driver of the real types take 0.77
to 0.94 of its time on average, and only the default Float64 changed, to
packing from 32 columns and 16 rows of `C`
(`doc/measurements/gemm_both_skylake-avx512_20261009`). `:avx2` takes the
thresholds of `:default`; it was not measured.

The thresholds of `:neon` were measured on an Apple M1, on two sets of
random shapes from 1 to 768 with the profile's row blocks
(`doc/measurements/bysize_thresholds_apple-m1_20261011`). Each changed
threshold improved both held-out sets. Over 6400 GEMM and 3200 rank-k
shapes, the chosen driver took 1.005 and 1.001 times the time of the faster
driver on average, against 1.029 and 1.049 with the default thresholds.
Finite work cutoffs keep packing available for larger products: checks at
1024 and 2048 found gains where no packing was best on the smaller shapes.
"""
const GEMM_THRESHOLDS = let t = PackThreshold,
    default = (Float32=(a_columns=t(64, 16, 16, 64^3), a_rows=t(6, 12, 0, 12^3),
                        both=t(0, 32, 0, 0), rank_k=t(64, 0, 128, 0),
                        rank_k_transposed=t(24, 0, 0, 24^3)),
               Float64=(a_columns=t(24, 16, 0, 64^3), a_rows=t(12, 8, 0, 16^3),
                        both=t(32, 16, 0, 0), rank_k=t(0, 0, 0, 160^3),
                        rank_k_transposed=t(48, 0, 6, 0)),
               ComplexF32=(a_columns=t(16, 6, 0, 24^3), a_rows=t(6, 24, 0, 0),
                           both=t(12, 6, 0, 8^3), rank_k=t(24, 0, 8, 0),
                           rank_k_transposed=t(32, 0, 3, 32^3)),
               ComplexF64=(a_columns=t(16, 6, 6, 24^3), a_rows=t(8, 8, 6, 0),
                           both=t(24, 6, 0, 0), rank_k=t(24, 0, 6, 0),
                           rank_k_transposed=t(16, 4, 8, 0)))

    (default=default, avx2=default,
     avx512=(Float32=(a_columns=t(0, 0, 0, 128^3), a_rows=t(12, 12, 0, 0),
                      both=t(0, 48, 0, 0), rank_k=t(0, 0, 0, 256^3),
                      rank_k_transposed=t(64, 0, 3, 0)),
             Float64=(a_columns=t(128, 0, 0, 96^3), a_rows=t(12, 6, 0, 0),
                      both=t(32, 32, 1, 0), rank_k=t(0, 0, 0, 256^3),
                      rank_k_transposed=t(48, 0, 4, 48^3)),
             ComplexF32=(a_columns=t(64, 16, 16, 64^3), a_rows=t(6, 24, 0, 0),
                         both=t(0, 32, 0, 0), rank_k=t(0, 0, 0, 192^3),
                         rank_k_transposed=t(32, 0, 0, 32^3)),
             ComplexF64=(a_columns=t(48, 6, 0, 96^3), a_rows=t(24, 24, 4, 0),
                         both=t(32, 16, 1, 0), rank_k=t(128, 0, 8, 0),
                         rank_k_transposed=t(96, 0, 6, 0))),
     neon=(Float32=(a_columns=t(0, 0, 0, 192^3), a_rows=t(128, 32, 0, 0),
                     both=t(0, 48, 0, 8^3), rank_k=t(0, 0, 0, 384^3),
                     rank_k_transposed=t(128, 0, 0, 160^3)),
           Float64=(a_columns=t(0, 160, 0, 128^3), a_rows=t(32, 24, 2, 0),
                     both=t(32, 16, 0, 0), rank_k=t(0, 0, 0, 384^3),
                     rank_k_transposed=t(128, 0, 12, 0)),
           ComplexF32=(a_columns=t(0, 0, 0, 512^3), a_rows=t(48, 24, 0, 0),
                        both=t(0, 128, 0, 8^3), rank_k=t(0, 0, 0, 768^3),
                        rank_k_transposed=t(256, 0, 0, 128^3)),
           ComplexF64=(a_columns=t(24, 128, 0, 0), a_rows=t(24, 24, 0, 0),
                        both=t(0, 0, 0, 256^3), rank_k=t(0, 0, 0, 384^3),
                        rank_k_transposed=t(160, 0, 4, 0))))
end

# `BySize` of `unpacked` and `packed` with the thresholds `th`, an entry of
# `GEMM_THRESHOLDS`, and those of `trsm!` without an entry.
default_bysize(unpacked::Unpacked, packed::Packed, th::NamedTuple) =
    BySize(unpacked, packed, th.a_columns, th.a_rows, th.both,
           TrsmThreshold(TRSM_PACK_THRESHOLD), TrsmThreshold(TRSM_PACK_THRESHOLD), th.rank_k,
           th.rank_k_transposed)

# The default algorithm of `gemm!`: the budget tiles, 6 accumulators of 64
# bytes for a real type and 6 pairs of 32 bytes for a complex one
# (`narrow_width`), whose vectors of parts, broadcasts and accumulators take
# the 512 bytes of the real tile, unpacked with the blocks of the rows of `A`
# of `:default` in `GEMM_ROW_BLOCK_BYTES` and packed with the block sizes of
# the profiles, and the reference kernel for other element types.
const BUDGET_TILES = (real=(64, 1, 6, 1), complex=(32, 1, 6, 1))

function default_gemm(::Type{T}) where {T}
    T <: BlasFloat || return Reference()
    tile = T <: Complex ? BUDGET_TILES.complex : BUDGET_TILES.real
    unpacked, packed = profile_algorithms(T, tile, row_block_bytes(T, :default))
    return default_bysize(unpacked, packed, type_entry(GEMM_THRESHOLDS.default, T))
end
default_algorithm(::typeof(gemm!), A::AbstractMatrix{T}, B::AbstractMatrix{T},
                  C::AbstractMatrix{T}) where {T<:BlasFloat} = default_gemm(T)

# The default algorithm of `trsm!`: the default of `gemm!` on the left, and on
# the right the accumulators of the budget tile as 2 vectors of rows by 3
# columns. The solve of the right side divides each column of a tile by
# vectors, one column after the other, so the vectors of rows are its
# independent chains: on a Xeon W-2145, with 2 the solve of 8 to 256 columns
# took 0.60 to 0.81 of the time of the tile of 1 vector by 6 columns, and with
# a workspace 0.70 to 0.90 in Float64 and 0.80 to 1.02 in ComplexF64. Compiled for
# Haswell (AVX2), the tiles and the updates of both shapes keep their
# accumulators in registers.
const TRSM_RIGHT_TILES = (real=(64, 2, 3, 1), complex=(32, 2, 3, 1))

function default_trsm(::Type{T}) where {T}
    T <: BlasFloat || return Reference()
    unpacked, packed = profile_algorithms(T, T <: Complex ? TRSM_RIGHT_TILES.complex :
                                             TRSM_RIGHT_TILES.real)
    th = type_entry(TRSM_THRESHOLDS.default, T)
    return Sided(with_trsm(default_gemm(T), th.left),
                 with_trsm(default_bysize(unpacked, packed,
                                          type_entry(GEMM_THRESHOLDS.default, T)),
                           th.right))
end

# The bytes of the packed block of op(A) that sets `mc`: on the Xeon W-2145,
# with `kc = 256`, `mc` from 96 to 384 rows of Float64 ran within 3%.
const PACKED_A_BYTES = 384 * 1024

# The columns of the packed block of op(B): the workspace grows with them.
const PROFILE_NC = 2048

"""
    GemmProfile(register_file, unpacked, packed, left, gemm_thresholds,
                trsm_thresholds)

Parameters of `gemm!` for one element type, which the caller passes to
`gemm!`: `unpacked`, an algorithm without workspace; `packed`, an algorithm
with a workspace of [`gemm_workspace_size`](@ref) bytes; and `bysize`, the
[`BySize`](@ref) algorithm of the two with the thresholds `gemm_thresholds`,
an entry of [`GEMM_THRESHOLDS`](@ref), which packs the large products of the
calls with a workspace. `trsm` is the algorithm of `trsm!` of the profile, a
[`Sided`](@ref): on the left the `BySize` of the unpacked algorithm `left`,
with a tile of [`TRSM_LEFT_TILES`](@ref), and of `packed`, and on the right
`bysize`, with the thresholds of `trsm!` `trsm_thresholds`, an entry of
[`TRSM_THRESHOLDS`](@ref).
`register_file` is the key of [`GEMM_TILES`](@ref) that gave them, or
`:measured` for [`measure_gemm_profile`](@ref). Every profile gives the same
bits ([`PROFILE_KC`](@ref)): `unpacked` those of the reference kernel, and
`packed` and `bysize` those of the reference kernel on blocks of
`PROFILE_KC` steps; `trsm` those of the reference kernel of `trsm!`.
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
                     trsm_thresholds::NamedTuple)
    bysize = default_bysize(unpacked, packed, gemm_thresholds)
    left_bysize = default_bysize(left, packed, gemm_thresholds)
    return GemmProfile(register_file, unpacked, packed, bysize,
                       Sided(with_trsm(left_bysize, trsm_thresholds.left),
                             with_trsm(bysize, trsm_thresholds.right)))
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
An unknown register file raises an `ArgumentError`.

The first call of `gemm!` with a profile's algorithm compiles it, unless it is
the default: the package image holds the default algorithms only.
"""
function gemm_profile(::Type{T}, register_file::Symbol) where {T}
    entry = gemm_tiles(register_file)
    T <: BlasFloat || return GemmProfile(register_file, Reference(), Reference())
    tile = first(T <: Complex ? entry.complex : entry.real)
    return GemmProfile(register_file,
                       profile_algorithms(T, tile, row_block_bytes(T, register_file))...,
                       trsm_left_unpacked(T, register_file),
                       type_entry(GEMM_THRESHOLDS[register_file], T),
                       type_entry(TRSM_THRESHOLDS[register_file], T))
end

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

# `Unpacked` and `Packed` with the tile `(bytes, R, NR, KU)` for type T, and
# blocks of `row_bytes` of each row of `A` (`GEMM_ROW_BLOCK_BYTES`), whole
# vectors without it.
function profile_algorithms(::Type{T}, (bytes, R, NR, KU),
                            row_bytes::Union{Int,Nothing}=nothing) where {T}
    W = bytes ÷ sizeof(real(T))
    MR = R * W
    mc = MR * max(1, PACKED_A_BYTES ÷ (PROFILE_KC * sizeof(T) * MR))
    KB = row_bytes === nothing ? W : row_block_steps(T, W, row_bytes)
    return (Unpacked{W,R,NR,KU,KB}(), Packed{W,R,NR,KU}(mc, PROFILE_KC, PROFILE_NC))
end

# The steps of a block of `row_bytes` of the rows of `A`, from 1 to W.
row_block_steps(::Type{T}, W::Int, row_bytes::Int) where {T} =
    clamp(row_bytes ÷ sizeof(T), 1, W)

# The entry of `GEMM_ROW_BLOCK_BYTES` of a register file for type T.
row_block_bytes(::Type{T}, register_file::Symbol) where {T} =
    type_entry(GEMM_ROW_BLOCK_BYTES[register_file], T)

"""
    measure_gemm_profile(T; register_files=keys(GEMM_TILES), rounds=7)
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

The choice measures the code that runs, whatever the host reports. It can
differ between runs when two tiles are about as fast; the bits do not depend
on it. The first call compiles every tile, a few seconds in all; the timing
itself takes a few milliseconds per tile. For an element type other than the
four BLAS types, the profile of `Reference` is returned without timing.
"""
function measure_gemm_profile(::Type{T}; register_files=keys(GEMM_TILES),
                              rounds::Integer=7) where {T}
    rounds >= 1 || throw(ArgumentError("measure_gemm_profile: rounds must be positive"))
    T <: BlasFloat || return (GemmProfile(:measured, Reference(), Reference()),
                              Pair{Algorithm,Float64}[])
    tiles = unique([t for k in register_files
                    for t in (T <: Complex ? gemm_tiles(k).complex : gemm_tiles(k).real)])
    best = fastest_cases([TileCase(T, t) for t in tiles], rounds)
    tile = tiles[argmin(best)]
    # The thresholds and the left tile of `trsm!` of the first register file
    # that lists the fastest tile.
    file = first(k for k in register_files
                 if tile in (T <: Complex ? gemm_tiles(k).complex : gemm_tiles(k).real))
    # The blocks of the rows of `A` of the register files and of the default,
    # with the tile on a panel of rows.
    W = first(tile) ÷ sizeof(real(T))
    steps = unique([row_block_steps(T, W, row_block_bytes(T, k))
                    for k in (register_files..., :default)])
    kb = length(steps) == 1 ? only(steps) :
         steps[argmin(fastest_cases([TileCase(T, tile, s) for s in steps], rounds))]
    profile = GemmProfile(:measured, profile_algorithms(T, tile, kb * sizeof(T))...,
                          trsm_left_unpacked(T, file),
                          type_entry(GEMM_THRESHOLDS[file], T),
                          type_entry(TRSM_THRESHOLDS[file], T))
    seconds = Pair{Algorithm,Float64}[profile_algorithms(T, t)[1] => s
                                      for (t, s) in zip(tiles, best)]
    return (profile, seconds)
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
# `P > 0` by rows of `PROFILE_KC` elements, read in blocks of `P` steps
# (`RowPanel{T,P}`); `B` by rows; `α = 1` and `β = 0`, so that repeated calls
# keep `C` bounded. `reps` calls take about `TIMING_SECONDS`.
mutable struct TileCase{T,K<:RegisterTile,P,A<:Vector}
    tile::K
    a::A
    b::Vector{T}
    c::Vector{T}
    reps::Int
end

const TIMING_SECONDS = 2e-4

function TileCase(::Type{T}, (bytes, R, NR, KU), P::Int=0) where {T}
    F = real(T)
    W = bytes ÷ sizeof(F)
    MR = R * W
    parts = T <: Complex && P == 0 ? 2 : 1
    # Values in [0.5, 1), the same on every run.
    E = P == 0 ? F : T
    a = [E(0.5 + 0.5 * ((7i) % 97) / 97) for i in 1:(parts * MR * PROFILE_KC)]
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
        a = P > 0 ? RowPanel{T,P}(pointer(case.a), PROFILE_KC) :
            T <: Complex ? SplitPanel{F}(pointer(case.a), MR) :
            ColumnPanel{T}(pointer(case.a), MR)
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
