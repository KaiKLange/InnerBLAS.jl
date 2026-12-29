# Explicit GEMM and TRSM profiles. Table lookup and measurement run outside
# kernels; callers pass the returned algorithms. The optional process cache
# lives in tuned.jl. All profiles share PROFILE_KC, so profile selection keeps
# the arithmetic of each operation while changing its data access and tile.

"""
    GEMM_TILES

Candidate GEMM register tiles by register file and real or complex element
type, in preference order. Each tuple is `(vector_bytes, R, NR, KU)`:
`vector_bytes` counts real lanes, including the real and imaginary vectors
of a complex kernel, so `W = vector_bytes ÷ sizeof(real(T))`.
[`gemm_profile`](@ref) uses the first candidate; [`measure_gemm_profile`](@ref)
compares them.

The named register files are `:avx2` (16 × 32-byte registers), `:avx512`
(32 × 64-byte registers), and `:neon` (32 × 16-byte registers). These names
select explicit tables and do not trigger host detection. A table supplies
candidates, not a guarantee that its first tile is best for every shape.
"""
const GEMM_TILES = (avx2=(real=((64, 1, 6, 1), (32, 3, 4, 1), (32, 2, 6, 1)),
                          complex=((32, 1, 6, 1), (32, 1, 4, 1))),
                    avx512=(real=((64, 4, 6, 2), (64, 3, 8, 1), (64, 2, 12, 1)),
                            complex=((64, 2, 6, 1), (64, 1, 12, 1), (64, 1, 8, 1))),
                    neon=(real=((64, 1, 6, 1),), complex=((32, 1, 6, 1),)))
# Whether the tile of the algorithm is the first tile of `:avx512` in
# `GEMM_TILES` for the element type `T`: 4 vectors of 64 bytes by 6 columns
# with 2 steps for the real types, 2 vectors of 64 bytes of each part by 6
# columns for the complex types. The rules fitted with these tiles on the
# Xeon W-2145 test it, so that they hold for a measured profile that keeps
# the tile and for no other tile; the entry `left` of `PACKED_BLOCKS` does
# not test it (`measured_blocks`). The row block and the block sizes of the
# algorithm do not enter. The test reads type parameters only.
@inline first_avx512_tile(::Union{Unpacked{W,R,NR,KU},Packed{W,R,NR,KU}},
                          ::Type{T}) where {W,R,NR,KU,T} =
    (W * sizeof(real(T)), R, NR, KU) ===
    first(T <: Complex ? GEMM_TILES.avx512.complex : GEMM_TILES.avx512.real)
@inline first_avx512_tile(::Algorithm, ::Type) = false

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
requested setting because narrower edge tiles can use block loads.
"""
const GEMM_ROW_BLOCK_BYTES = (default=(Float64=32, Float32=64, ComplexF64=64,
                                       ComplexF32=64),
                              avx2=(Float64=16, Float32=16, ComplexF64=16, ComplexF32=16),
                              avx512=(Float64=64, Float32=64, ComplexF64=64,
                                      ComplexF32=64),
                              neon=(Float64=0, Float32=16, ComplexF64=64, ComplexF32=64))

"""
    TRSM_LEFT_TILES

Unpacked left-TRSM register tiles in each [`GemmProfile`](@ref), with tuple
layout `(vector_bytes, R, NR, KU)` as in [`GEMM_TILES`](@ref). A left solve
has a dependent chain through the rows, so independent output columns
provide parallel work. Packed updates use the profile's GEMM tile.

Right solves also use the GEMM tile, except complex profiles with NEON
thresholds use a 2 × 4 tile. The portable default has its own 2 × 3 right
tile. These are explicit algorithm parameters; kernels do not inspect the
host register file.
"""
const TRSM_LEFT_TILES = (avx2=(real=(64, 1, 6, 1), complex=(32, 1, 6, 1)),
                         avx512=(real=(64, 1, 16, 1), complex=(64, 1, 8, 1)),
                         neon=(real=(64, 1, 6, 1), complex=(32, 1, 6, 1)))

"""
    TRSM_THRESHOLDS

Packing thresholds for TRSM, indexed by `:default` or a register-file name,
then by BLAS element type. Each entry has `left` and `right` sides, with a
pair `(trsm, trsm_transposed)` for stored and transposed `op(A)`.

Each [`TrsmThreshold`](@ref) combines alternative conditions on work, stride
span, alignment, and order. Its `large` condition applies to left solves
whose order exceeds the packed algorithm's `kc`. Right solves above `kc`
also use [`TRSM_RIGHT_ORDER_ELEMENTS`](@ref). A work cutoff of `256^3 + 1` requires
strictly more than `256^3` multiply-adds; `typemax(Int)` disables a condition
for practical problem sizes.

AVX2 and NEON share the portable thresholds; they have no independently
tuned TRSM cutoff table. Packing changes data access while preserving the
solve's substitution order.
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
    # `t` that also packs a `B` whose columns are nearly a multiple of 4 KiB
    # apart (`near_page_stride`) from an order of A of k.
    near(t, k=96) = TrsmThreshold(t.size, t.span, t.aliased, t.unaligned; large=t.large,
                                  near=PackThreshold(0, 0, k, 0)),
    # Right solves, from timings of packed against unpacked solves on a
    # Xeon W-2145 at orders 64 to 640 and 64 to 2048 rows: a complex `B` of
    # at least 256 rows packs from order 320, a `B` with columns a power
    # of two of bytes apart from a span of 640 KiB, and a `B` with columns
    # nearly a multiple of 4 KiB apart from order 96, or 64 in single
    # precision.
    r = PackThreshold(256, 320, 0, 0),
    complex_right(u=TRSM_NO_PACKING, k=96) = near(by_stride(640 * 1024, 128, r, u), k),
    # Left solves, from timings on the Xeon W-2145 at orders 64 to 2048 and
    # 8 to 1024 columns (`bench/trsm_left_thresholds.jl`), checked at other
    # orders and column counts. Above kc, the packed solve of a `B` of 8
    # columns took up to 2.9 times the unpacked time with the default tiles
    # and up to 5.9 times with those of the `:avx512` profile with `op(A)`
    # transposed. With these thresholds the selected driver took at most
    # 1.25 times the time of the faster one on that grid and 1.4 times at
    # the other shapes, except for a Float64 `B` of 8 columns at orders 1664
    # to 1920 with `op(A) = A` (up to 1.8 times): from order 2048 the
    # unpacked solve takes the column form (`TRSM_COLUMN_ORDERS`), and
    # packing 8 columns there took 1.0 to 1.4 times its time.
    f32_large = PackThreshold(512, 12, 0, 16 * 10^6),
    c32_large_t = PackThreshold(0, 96, 0, 0),
    c64_large_t = PackThreshold(0, 64, 0, 96 * 10^6),
    default = (Float32=(left=(large(by_size(PackThreshold(512, 64, 0, 0)),
                                    PackThreshold(512, 12, 0, 48 * 10^6)),
                              large(by_size(PackThreshold(0, 48, 0, 32^3)),
                                    PackThreshold(768, 32, 0, 0))),
                        right=both(near(by_stride(1024 * 1024, 64), 64))),
               Float64=(left=(large(never, PackThreshold(384, 9, 0, 20 * 10^6)),
                              large(by_size(PackThreshold(0, 64, 0, 32^3)),
                                    PackThreshold(0, 24, 0, 8 * 10^6))),
                        right=(near(by_stride(768 * 1024, 160, TRSM_NO_PACKING,
                                              PackThreshold(64, 256, 0, 0))),
                               near(by_stride(640 * 1024, 128, TRSM_NO_PACKING,
                                              PackThreshold(8, 128, 0, 0))))),
               ComplexF32=(left=(large(never, PackThreshold(0, 16, 0, 3 * 10^6)),
                                 large(by_size(PackThreshold(48, 128, 0, 0)), c32_large_t)),
                           right=(complex_right(PackThreshold(256, 192, 0, 0), 64),
                                  complex_right(PackThreshold(0, 64, 0, 0), 64))),
               ComplexF64=(left=(large(never, PackThreshold(0, 16, 0, 20 * 10^6)),
                                 large(never, c64_large_t)),
                           right=(complex_right(PackThreshold(0, 96, 0, 0)),
                                  complex_right()))),
    # Right solves of the `:avx512` profile. With its tiles, a `B` with
    # columns nearly a multiple of 4 KiB apart took 0.84 to 0.95 of the
    # unpacked time packed from order 128 for `op(A) = A`, and for Float32
    # with `op(A)` transposed.
    tuned_real = by_stride(1536 * 1024, 96),
    tuned_complex(u=TRSM_NO_PACKING) = by_stride(1024 * 1024, 0, TRSM_NO_PACKING, u)

    (default=default, avx2=default,
     avx512=(Float32=(left=(large(never, f32_large),
                            large(by_size(PackThreshold(256, 256, 0, 0)),
                                  PackThreshold(0, 64, 0, 24 * 10^6))),
                      right=both(near(tuned_real, 128))),
             Float64=(left=(large(by_size(PackThreshold(96, 48, 96, 0)),
                                  PackThreshold(384, 9, 0, 6 * 10^6)),
                            large(by_size(PackThreshold(96, 80, 0, 0)),
                                  PackThreshold(0, 56, 0, 0))),
                      right=(near(tuned_real, 128), tuned_real)),
             ComplexF32=(left=(large(by_size(PackThreshold(384, 64, 0, 0)),
                                     PackThreshold(512, 8, 0, 3 * 10^6)),
                               large(by_size(PackThreshold(48, 160, 0, 0)),
                                     PackThreshold(384, 96, 0, 18 * 10^6))),
                         right=(tuned_complex(),
                                tuned_complex(PackThreshold(0, 0, 0, 160^3)))),
             ComplexF64=(left=(large(by_size(PackThreshold(256, 0, 256, 160^3)),
                                     PackThreshold(384, 12, 0, 0)),
                               large(by_size(PackThreshold(384, 192, 0, 0)),
                                     PackThreshold(0, 64, 0, 100 * 10^6))),
                         right=(near(tuned_complex(), 128), tuned_complex()))),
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
    with_fields(alg; trsm=plain, trsm_transposed=transposed)

"""
    PROFILE_KC = 256

The steps of the inner dimension per block of the packed algorithm of every
profile of `gemm!`. `kc` changes the bits of `Packed`, so it is the same in
every profile, and two profiles give the same bits.
"""
const PROFILE_KC = 256

"""
    GEMM_THRESHOLDS

GEMM and rank-k packing thresholds for the default and named profiles,
indexed by BLAS element type. Each entry holds [`PackThreshold`](@ref)
values for these matrix layouts:

- `a_columns`: stored A;
- `a_rows`: transposed A with stored B;
- `both`: both operands transposed;
- `rank_k`: untransposed SYRK/HERK;
- `rank_k_transposed`: transposed SYRK/HERK;
- `rank_k_small`: transposed SYRK/HERK using one-vector column groups;
- `strides`: the [`StrideThreshold`](@ref)s `(nn, nt, tt)` of `gemm!` with
  operands whose columns are a large power of two of bytes apart or do not
  start at multiples of 64 bytes.

For `both`, threshold rows refer to columns of C and threshold columns to
rows of C. Rank-k checks use `(n, n, k)`. Row panels retain the unpacked
algorithm's row block and scalar load fallbacks. Weighted and widened
products use `rank_k_transposed` rather than `rank_k_small`, because their
alternative drivers form or repeatedly convert an operand.

Thresholds are explicit, identical on every machine, and preserve arithmetic
order. They select a driver for a region of shapes, not an optimal driver for
every shape. The stride thresholds of `default` were fitted on the Xeon
W-2145 from blocks of a parent matrix with leading dimensions of 512 bytes
to 32 KiB; `avx512` and `neon` have none ([`GEMM_NO_STRIDES`](@ref)).
[`measure_gemm_profile`](@ref) measures tiles and row blocks; it does not
refit these tables. `bench/fit_thresholds.jl` times both drivers over grids
of shapes on a host and prints candidate entries.
"""
const GEMM_THRESHOLDS = let t = PackThreshold, s = StrideThreshold, K = 1024,
    none = GEMM_NO_STRIDES,
    # Complex products pack blocks of columns 32 KiB apart from 24^3. The
    # fits had no output of fewer than 16 rows or columns, and outputs of 1 to
    # 8 rows or columns ran up to 2.4 times slower packed, so every stride
    # threshold takes at least 16 of each; they also let a small call fail
    # the first comparison.
    complex_strides(unaligned) = s(32K, t(16, 16, 0, 24^3), unaligned),
    default = (Float32=(a_columns=t(96, 6, 12, 128^3), a_rows=t(48, 12, 0, 0),
                        both=t(48, 96, 0, 0), rank_k=t(48, 0, 24, 96^3),
                        rank_k_transposed=t(16, 0, 0, 0),
                        rank_k_small=t(48, 0, 0, 0),
                        strides=(nn=s(768K, t(16, 48, 0, 0)), nt=s(192K, t(24, 16, 0, 32^3)),
                                 tt=s(32K, t(64, 32, 0, 0)))),
               Float64=(a_columns=t(96, 6, 12, 96^3), a_rows=t(48, 24, 0, 0),
                        both=t(48, 64, 0, 0), rank_k=t(0, 0, 24, 112^3),
                        rank_k_transposed=t(48, 0, 6, 0),
                        rank_k_small=t(48, 0, 6, 0),
                        strides=(nn=s(192K, t(24, 48, 0, 0), t(24, 24, 0, 64^3)),
                                 nt=s(192K, t(16, 16, 0, 24^3)),
                                 tt=s(768K, t(16, 24, 0, 0), t(96, 96, 0, 0)))),
               ComplexF32=(a_columns=t(24, 12, 0, 24^3), a_rows=t(32, 24, 0, 40^3),
                           both=t(96, 16, 0, 0), rank_k=t(24, 0, 8, 0),
                           rank_k_transposed=t(32, 0, 3, 32^3),
                           rank_k_small=t(48, 0, 3, 32^3),
                           strides=(nn=complex_strides(t(16, 16, 0, 24^3)),
                                    nt=complex_strides(t(16, 16, 0, 24^3)),
                                    tt=s(768K, t(16, 16, 0, 0)))),
               # ComplexF64 with op(A) transposed and a stored B runs unpacked
               # below 40 rows or columns, and the triangles of fewer than
               # `rank_k_small_rows` rows: the gathers of the rows of A in
               # pairs of elements (`quad_parts`) took 0.48 to 0.89 of the
               # time of the packed driver there. From 40 rows and columns the
               # unpacked driver gains at most 14% and, with columns of A a
               # power of two of at least 4 KiB apart, takes up to 1.17 times
               # as long, depending on the placement of the operands.
               ComplexF64=(a_columns=t(48, 12, 0, 40^3), a_rows=t(40, 40, 0, 0),
                           both=t(48, 12, 0, 32^3), rank_k=t(48, 0, 0, 56^3),
                           rank_k_transposed=t(0, 0, 32, 160^3),
                           rank_k_small=t(64, 0, 0, 0),
                           strides=(nn=complex_strides(t(16, 16, 0, 48^3)),
                                    nt=complex_strides(t(16, 16, 0, 48^3)),
                                    tt=complex_strides(t(16, 16, 0, 48^3)))))

    (default=default, avx2=default,
     avx512=(Float32=(a_columns=t(384, 0, 0, 320^3), a_rows=t(64, 0, 0, 0),
                      both=t(96, 128, 0, 0), rank_k=t(256, 0, 48, 0),
                      rank_k_transposed=t(64, 0, 3, 0),
                      rank_k_small=t(64, 0, 3, 0),
                      strides=none),
             Float64=(a_columns=t(384, 0, 48, 136^3), a_rows=t(32, 12, 0, 0),
                      both=t(96, 96, 0, 0), rank_k=t(256, 0, 0, 248^3),
                      rank_k_transposed=t(48, 0, 0, 32^3),
                      rank_k_small=t(48, 0, 0, 32^3),
                      strides=none),
             ComplexF32=(a_columns=t(96, 6, 12, 96^3), a_rows=t(28, 8, 0, 32^3),
                         both=t(0, 64, 0, 0), rank_k=t(64, 0, 16, 72^3),
                         rank_k_transposed=t(32, 0, 0, 0),
                         rank_k_small=t(32, 0, 0, 32^3),
                         strides=none),
             ComplexF64=(a_columns=t(128, 0, 0, 72^3), a_rows=t(48, 12, 0, 32^3),
                         both=t(48, 32, 0, 0), rank_k=t(128, 0, 24, 0),
                         rank_k_transposed=t(32, 0, 0, 0),
                         rank_k_small=t(48, 0, 0, 0),
                         strides=none)),
     neon=(Float32=(a_columns=t(0, 0, 0, 192^3), a_rows=t(128, 32, 0, 0),
                     both=t(0, 48, 0, 8^3), rank_k=t(0, 0, 0, 384^3),
                     rank_k_transposed=t(64, 0, 0, 96^3),
                     rank_k_small=t(64, 0, 0, 96^3),
                     strides=none),
           Float64=(a_columns=t(0, 160, 0, 128^3), a_rows=t(32, 24, 2, 0),
                     both=t(32, 16, 0, 0), rank_k=t(0, 0, 0, 384^3),
                     rank_k_transposed=t(128, 0, 12, 0),
                     rank_k_small=t(128, 0, 12, 0),
                     strides=none),
           ComplexF32=(a_columns=t(0, 0, 0, 512^3), a_rows=t(48, 24, 0, 0),
                        both=t(0, 128, 0, 8^3), rank_k=t(0, 0, 0, 768^3),
                        rank_k_transposed=t(256, 0, 0, 128^3),
                        rank_k_small=t(0, 96, 0, 0),
                        strides=none),
           ComplexF64=(a_columns=t(24, 128, 0, 0), a_rows=t(24, 24, 0, 0),
                        both=t(0, 0, 0, 256^3), rank_k=t(0, 0, 0, 384^3),
                        rank_k_transposed=t(160, 0, 4, 0),
                        rank_k_small=t(160, 0, 4, 0),
                        strides=none)))
end

# `BySize` of `unpacked` and `packed` with the thresholds `th`, an entry of
# `GEMM_THRESHOLDS`, those of `trsm!` without an entry, and the block rules
# `rules`, keywords of `BySize`.
default_bysize(unpacked::Unpacked, packed::Packed, th::NamedTuple; rules...) =
    BySize(unpacked, packed, th.a_columns, th.a_rows, th.both,
           TrsmThreshold(TRSM_PACK_THRESHOLD), TrsmThreshold(TRSM_PACK_THRESHOLD), th.rank_k,
           th.rank_k_transposed, th.rank_k_small, get(th, :strides, GEMM_NO_STRIDES);
           rules...)

"""
    PACKED_BLOCKS

The block rules ([`PackedBlocks`](@ref)) that the profiles give their
[`BySize`](@ref), by register file, with `:default` for the default
algorithms, and by BLAS type: `triangle` for the products on a triangle
(`triangle_blocks`), `symmetric` for the symmetric products
(`symmetric_blocks`) and `left` for `trmm!` on the left (`left_blocks`).
The entries of `:avx512`:

| type       | `triangle`                            | `symmetric`                         |
|:-----------|:--------------------------------------|:------------------------------------|
| Float32    | `PackedBlocks(131072, 0, 1, 256:768)`   | `PackedBlocks(131072, 0, 1, 384:512)` |
| Float64    | `PackedBlocks(131072, 258, 2, 288:480)` | `PackedBlocks(131072, 0, 1, 192:320)` |
| ComplexF32 | `PackedBlocks(131072, 0, 1, 192:512)`   | `PackedBlocks()`                    |
| ComplexF64 | `PackedBlocks(131072, 258, 2, 192:288)` | `PackedBlocks()`                    |

A product of the family whose dimensions lie in the orders of its entry,
where the `BySize` of the profile runs its packed driver, takes blocks of
`op(A)` of 128 KiB in place of 384 KiB, and for Float64 and ComplexF64 on a
triangle also its columns in equal blocks of at most 258, at least two.
The orders bound the order of a product on a triangle from both sides and
its inner dimension from below, and both dimensions of the output of a
symmetric product. The entries were fitted on the Xeon W-2145 with the
first tiles of `:avx512` in [`GEMM_TILES`](@ref), with 1, 8 and 16 callers
at once, at the orders 192 to 1024: `syrk!` and `herk!` with both triangles
and both flags, `gemmt!` with three pairs of flags, `syr2k!` and `her2k!`
with three forms, and `symm!` and `hemm!` with both sides and both
triangles, with inner dimensions below and above the order and with
rectangular symmetric outputs. The orders of an entry are the measured
orders between which every product of the fit took at most 0.98 of the time
with the blocks of the packed algorithm with 8 callers, in every process,
and at most 1.02 times that time with one caller, or 1.05 where 8 callers
gained 10%; an entry also needs a median gain of 5% with 8 callers. With 8
callers the products took 0.71 to 0.98 of the time, by entry 0.84 to 0.95
in the median, with 16 callers 0.69 to 0.98 and with one caller 0.93 to
1.04. A second measurement timed orders between those of the fit and the
other forms of `gemmt!`, `syr2k!` and `her2k!`. At order 272 of ComplexF64
it left the bound of one caller: `her2k!` and `gemmt!` took up to 1.024
times the time with one caller for 0.88 to 0.91 of the time with 8. Its
other products met the bounds, one of them in five of six processes
(bench/results/2026-12-24_xeon_caller_remedies, section "Packed blocks of
the triangle and symmetric products"). `symm!` and `hemm!` of the complex
types have no entry: the ranges that passed the bounds of the time gained
4.6% in the median with 8 callers.

The entry `left` of Float64 for `:avx512` is `PackedBlocks(0, 512, 1,
768:1000)`: a left `trmm!` whose rows and columns both lie in 768 to 1000
takes its columns in two equal blocks, rounded up to whole tiles. On the
Xeon W-2145 these products took 0.87 to 0.91 of the time with one block
with 8 callers, 0.90 to 0.93 with 16 and 0.96 to 1.03 with one
(bench/results/2026-12-24_xeon_caller_remedies, section "Left `trmm!` under
the `:avx512` profile").

The entries hold wherever the profile is named, on every architecture. Every
other entry is `PackedBlocks()`: the products take the blocks of the packed
algorithm of the profile. [`gemm_profile`](@ref) and
[`measure_gemm_profile`](@ref) take other rules as keywords. Without the
keywords, a measured profile holds the entries `triangle` and `symmetric` of
its threshold file only with the first tile of `:avx512`, and the entry
`left` with every tile.
"""
const PACKED_BLOCKS = let none = PackedBlocks(), a = 128 * 1024,
    entry(triangle, symmetric, left) = (; triangle, symmetric, left),
    types = (Float32=entry(none, none, none), Float64=entry(none, none, none),
             ComplexF32=entry(none, none, none), ComplexF64=entry(none, none, none))

    (default=types, avx2=types,
     avx512=(Float32=entry(PackedBlocks(a, 0, 1, 256:768), PackedBlocks(a, 0, 1, 384:512),
                           none),
             Float64=entry(PackedBlocks(a, 258, 2, 288:480), PackedBlocks(a, 0, 1, 192:320),
                           PackedBlocks(0, 512, 1, 768:1000)),
             ComplexF32=entry(PackedBlocks(a, 0, 1, 192:512), none, none),
             ComplexF64=entry(PackedBlocks(a, 258, 2, 192:288), none, none)),
     neon=types)
end

"""
    TRIANGLE_ORDERS

The orders `triangle_orders` that the profiles give their [`BySize`](@ref),
by register file, with `:default` for the default algorithms, and by BLAS
type: the orders of the products on a triangle with `op(A) = A` (`syrk!`,
`herk!`, `gemmt!`, `syr2k!` and `her2k!`) that run the unpacked driver at
every inner dimension.
The `:avx512` profiles hold `128:240` for Float32, `120:264` for Float64,
`24:48` for ComplexF32 and `24:64` for ComplexF64: the orders at which, on a
Xeon W-2145 with the first tile of `:avx512` in [`GEMM_TILES`](@ref), every
measured product on a triangle met the following bounds on the tile of 8
columns that the route runs for that tile, against the selection by the
thresholds and by the least time over the processes of the measurement. With
8 callers it took at least 2% less time. With one caller it took at most 2%
more, or 5% more where 8 callers gained at least 10%. With 16 callers it
took at most 3% more. In single processes some products show no gain with 8
callers; the section "Triangle route" of
bench/results/2026-12-24_xeon_caller_remedies/README.md names them. The ends
of a range are measured orders.
The entries hold wherever the profile is named, on every architecture. Every
other entry is `1:0`, which holds no order: the products select by the
threshold `rank_k`. [`gemm_profile`](@ref) and
[`measure_gemm_profile`](@ref) take another range as `triangle_orders`.
Without it, a measured profile holds the entry of its threshold file only
with the first tile of `:avx512`, and no order with another tile.
"""
const TRIANGLE_ORDERS = let none = 1:0,
    types = (Float32=none, Float64=none, ComplexF32=none, ComplexF64=none)

    (default=types, avx2=types,
     avx512=(Float32=128:240, Float64=120:264, ComplexF32=24:48, ComplexF64=24:64),
     neon=types)
end

# The keywords of the profiles that hold block rules, and the entries of
# `PACKED_BLOCKS` that are their defaults.
const BLOCK_RULE_NAMES = (triangle_blocks=:triangle, symmetric_blocks=:symmetric,
                          left_blocks=:left)

# The rules of a profile as keywords of `BySize`, the block rules and the
# triangle orders: those among the keywords `blocks` of the profile, and for
# the others the entries of `PACKED_BLOCKS` of the register file `file` for
# type T and the orders `orders`, by default the entry of `TRIANGLE_ORDERS`.
function block_rules(::Type{T}, file::Symbol, blocks=(;),
                     orders::UnitRange{Int}=type_entry(TRIANGLE_ORDERS[file], T)) where {T}
    entry = type_entry(PACKED_BLOCKS[file], T)
    rules = map(name -> get(blocks, name, getfield(entry, BLOCK_RULE_NAMES[name])),
                NamedTuple{keys(BLOCK_RULE_NAMES)}(keys(BLOCK_RULE_NAMES)))
    return (; rules..., triangle_orders=get(blocks, :triangle_orders, orders))
end
# The triangle orders that a measured profile takes without the keyword, for
# its unpacked algorithm and the register file `file` of its thresholds: the
# entry of `TRIANGLE_ORDERS` for the first tile of `:avx512`
# (`first_avx512_tile`), the tile that the entries were fitted with, and no
# order for every other tile, whose route was not measured.
measured_triangle_orders(::Type{T}, file::Symbol, unpacked::Unpacked) where {T} =
    first_avx512_tile(unpacked, T) ? type_entry(TRIANGLE_ORDERS[file], T) : 1:0
# The keywords `blocks` of a measured profile with the rules that it takes
# without them for the products on a triangle and the symmetric products,
# for its packed algorithm: the entries of `PACKED_BLOCKS`, which
# `block_rules` supplies, for the first tile of `:avx512`
# (`first_avx512_tile`), the tile that the entries were fitted with, and no
# rule for every other tile, whose blocks were not measured. The rule
# `left_blocks` of the table holds with every tile.
measured_blocks(::Type{T}, packed::Packed, blocks) where {T} =
    first_avx512_tile(packed, T) ? (; blocks...) :
    (; triangle_blocks=PackedBlocks(), symmetric_blocks=PackedBlocks(), blocks...)
# The keywords of a profile that set block sizes.
block_sizes(blocks) =
    (; (name => value for (name, value) in pairs(blocks)
        if !haskey(BLOCK_RULE_NAMES, name) && name !== :triangle_orders)...)

# The default algorithm of `gemm!`: the budget tiles, 6 accumulators of 64
# bytes for a real type and 6 pairs of 32 bytes for a complex one
# (`narrow_width`), whose vectors of parts, broadcasts and accumulators take
# the 512 bytes of the real tile, unpacked with the blocks of the rows of `A`
# of `:default` in `GEMM_ROW_BLOCK_BYTES` and packed with the block sizes of
# the profiles, and the reference kernel for other element types.
const BUDGET_TILES = (real=(64, 1, 6, 1), complex=(32, 1, 6, 1))

default_gemm(::Type{T}) where {T} =
    is_blas_type(T) ? type_entry(DEFAULT_GEMMS, T) : Reference()
function build_default_gemm(::Type{T}) where {T}
    tile = T <: Complex ? BUDGET_TILES.complex : BUDGET_TILES.real
    unpacked, packed = profile_algorithms(T, tile, row_block_bytes(T, :default))
    return default_bysize(unpacked, packed, type_entry(GEMM_THRESHOLDS.default, T);
                          block_rules(T, :default)...)
end
default_algorithm(::typeof(gemm!), A::AbstractMatrix{T}, B::AbstractMatrix{T},
                  C::AbstractMatrix{T}) where {T<:BlasFloat} = default_gemm(T)

# The default left TRSM uses the portable GEMM tile. The right solve uses
# two row vectors and three columns: independent row vectors provide parallel
# chains while substitution advances through columns. Unpacked complex right
# solves hold the rows of their two 32-byte vectors in one 64-byte vector from
# order `TRSM_RIGHT_WIDE_ORDER`, and at every order with a unit diagonal; the
# packed complex right algorithm uses the 64-byte vector at every order
# (`complex_packed`).
const TRSM_RIGHT_TILES = (real=(64, 2, 3, 1), complex=(32, 2, 3, 1),
                          complex_packed=(64, 1, 3, 1))

default_trsm(::Type{T}) where {T} =
    is_blas_type(T) ? type_entry(DEFAULT_TRSMS, T) : Reference()
function build_default_trsm(::Type{T}) where {T}
    unpacked, packed = profile_algorithms(T, T <: Complex ? TRSM_RIGHT_TILES.complex :
                                             TRSM_RIGHT_TILES.real)
    T <: Complex && (packed = profile_algorithms(T, TRSM_RIGHT_TILES.complex_packed)[2])
    th = type_entry(TRSM_THRESHOLDS.default, T)
    return Sided(with_trsm(default_gemm(T), th.left),
                 with_trsm(default_bysize(unpacked, packed,
                                          type_entry(GEMM_THRESHOLDS.default, T)),
                           th.right))
end

"""
    PACKED_A_BYTES = 393216

The bytes of the packed block of `op(A)`, 384 KiB, from which the profiles of
`gemm!` take `mc` of [`Packed`](@ref): the largest multiple of `R W` rows
whose `PROFILE_KC` steps fit in it, at least `R W`. It is an explicit
blocking parameter, not a query of the host cache, and changes the speed
only; [`gemm_profile`](@ref) and [`measure_gemm_profile`](@ref) take another
as `a_block_bytes`.
"""
const PACKED_A_BYTES = 384 * 1024

# The columns of the packed block of op(B): the workspace grows with them.
const PROFILE_NC = 2048

"""
    GemmProfile(register_file, unpacked, packed, left, gemm_thresholds,
                trsm_thresholds; right=unpacked, triangle_blocks=PackedBlocks(),
                symmetric_blocks=PackedBlocks(), left_blocks=PackedBlocks(),
                triangle_orders=1:0)

Parameters of `gemm!` for one element type, which the caller passes to
`gemm!`: `unpacked`, an algorithm without workspace; `packed`, an algorithm
with a workspace of [`gemm_workspace_size`](@ref) bytes; and `bysize`, the
[`BySize`](@ref) algorithm of the two with the thresholds `gemm_thresholds`,
an entry of [`GEMM_THRESHOLDS`](@ref), which packs the large products of the
calls with a workspace. `trsm` is the algorithm of `trsm!` of the profile, a
[`Sided`](@ref): on the left the `BySize` of the unpacked algorithm `left`,
with a tile of [`TRSM_LEFT_TILES`](@ref), and of `packed`, and on the right
the `BySize` of `right` and `packed`, with the thresholds `trsm_thresholds`, an entry of
[`TRSM_THRESHOLDS`](@ref). `triangle_blocks`, `symmetric_blocks` and
`left_blocks` are the block rules of `bysize` ([`PackedBlocks`](@ref)) and
`triangle_orders` its orders of the products on a triangle that run the
unpacked driver; the algorithms of `trsm` have none.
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
                     trsm_thresholds::NamedTuple; right::Unpacked=unpacked,
                     triangle_blocks::PackedBlocks=PackedBlocks(),
                     symmetric_blocks::PackedBlocks=PackedBlocks(),
                     left_blocks::PackedBlocks=PackedBlocks(),
                     triangle_orders::AbstractUnitRange{<:Integer}=1:0)
    valid_triangle_orders(triangle_orders) ||
        throw_triangle_orders(triangle_orders, "GemmProfile")
    bysize = default_bysize(unpacked, packed, gemm_thresholds; triangle_blocks,
                            symmetric_blocks, left_blocks, triangle_orders)
    left_bysize = default_bysize(left, packed, gemm_thresholds)
    right_bysize = default_bysize(right, packed, gemm_thresholds)
    return GemmProfile(register_file, unpacked, packed, bysize,
                       Sided(with_trsm(left_bysize, trsm_thresholds.left),
                             with_trsm(right_bysize, trsm_thresholds.right)))
end
GemmProfile(register_file::Symbol, ::Reference, ::Reference) =
    GemmProfile(register_file, Reference(), Reference(), Reference(), Reference())

"""
    gemm_profile(T, register_file::Symbol; a_block_bytes, row_span, column_span,
                 triangle_blocks, symmetric_blocks, left_blocks, triangle_orders)
        -> GemmProfile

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

The keywords `a_block_bytes = PACKED_A_BYTES`, `row_span =
GEMM_ROW_BLOCK_SPAN` and `column_span = GEMM_COLUMN_BLOCK_SPAN` set the
block sizes of `unpacked`, `packed` and `bysize`: the bytes of the packed
block of `op(A)` from which `mc` follows ([`PACKED_A_BYTES`](@ref)) and the
spans of the unpacked traversal ([`Unpacked`](@ref)). They change the speed
only; `kc` stays [`PROFILE_KC`](@ref). The `trsm` of a named register file,
built from `packed` and on the right from `unpacked` where it shares that
tile, takes them as well; that of `:default` is `default_algorithm(trsm!,
T)`. Values
that are not positive `Int`s and other keywords raise an `ArgumentError`.

The keywords `triangle_blocks`, `symmetric_blocks` and `left_blocks` set the
block rules of `bysize` ([`PackedBlocks`](@ref)), by default the entries of
[`PACKED_BLOCKS`](@ref) for the register file. They change the speed only;
`left_blocks` also changes the workspace query of `trmm!`. A value that is
not a `PackedBlocks` raises an `ArgumentError`.

The keyword `triangle_orders` sets the orders of `bysize` whose products on
a triangle with `op(A) = A` run the unpacked driver at every inner
dimension ([`BySize`](@ref)), by default the entry of
[`TRIANGLE_ORDERS`](@ref) for the register file. It changes the speed only.
A value that is not a unit range of `Int`s from 1 or above raises an
`ArgumentError`.

The first call of `gemm!` with a profile's algorithm can compile it. The
package image covers the default product algorithms and a bounded set of
explicit triangular calls, including right-side Float32 and Float64 TRSM
with `gemm_profile(T, :neon).trsm` on matrices with native real scalars.
Run-time character flags can compile all four real or nine complex operation
pairs at once. The matrix-wrapper form specializes on the requested pair and
defers other pairs until used. Warm the chosen entry form before timing.
"""
function gemm_profile(::Type{T}, register_file::Symbol; blocks...) where {T}
    check_blocks(blocks, "gemm_profile")
    register_file === :default && return default_profile(T; blocks...)
    register_file in keys(GEMM_TILES) ||
        throw_register_file(register_file, (:default, keys(GEMM_TILES)...))
    entry = gemm_tiles(register_file)
    is_blas_type(T) || return GemmProfile(register_file, Reference(), Reference())
    tile = first(T <: Complex ? entry.complex : entry.real)
    row_bytes = row_block_bytes(T, register_file)
    unpacked, packed = profile_algorithms(T, tile, row_bytes; block_sizes(blocks)...)
    return GemmProfile(register_file, unpacked, packed,
                       trsm_left_unpacked(T, register_file),
                       type_entry(GEMM_THRESHOLDS[register_file], T),
                       type_entry(TRSM_THRESHOLDS[register_file], T);
                       right=trsm_right_unpacked(T, register_file, unpacked, row_bytes),
                       block_rules(T, register_file, blocks)...)
end

# The profile of the default algorithms of `gemm!` and `trsm!`; with block
# sizes among `blocks`, the default tiles and thresholds of `gemm!` with those
# block sizes, and with block rules among them, with those rules.
function default_profile(::Type{T}; blocks...) where {T}
    is_blas_type(T) || return GemmProfile(:default, Reference(), Reference())
    bysize = default_gemm(T)
    sizes = block_sizes(blocks)
    if !isempty(sizes)
        tile = T <: Complex ? BUDGET_TILES.complex : BUDGET_TILES.real
        unpacked, packed = profile_algorithms(T, tile, row_block_bytes(T, :default); sizes...)
        bysize = with_drivers(bysize, unpacked, packed)
    end
    bysize = with_fields(bysize; block_rules(T, :default, blocks)...)
    return GemmProfile(:default, bysize.unpacked, bysize.packed, bysize, default_trsm(T))
end

# `alg` with the algorithms `unpacked` and `packed`.
with_drivers(alg::BySize, unpacked::Unpacked, packed::Packed) =
    with_fields(alg; unpacked, packed)

# The block sizes, the block rules and the triangle orders that the profiles
# take as keywords. `caller` is the function that took them.
function check_blocks(blocks, caller::String)
    for (name, value) in pairs(blocks)
        if name === :triangle_orders
            valid_triangle_orders(value) || throw_triangle_orders(value, caller)
            continue
        end
        if haskey(BLOCK_RULE_NAMES, name)
            value isa PackedBlocks ||
                throw(ArgumentError("$name must be a PackedBlocks, got $value"))
            continue
        end
        name in (:a_block_bytes, :row_span, :column_span) ||
            throw(ArgumentError("unknown block size $name; known: a_block_bytes, " *
                                "row_span, column_span, " *
                                join(keys(BLOCK_RULE_NAMES), ", ") * ", triangle_orders"))
        value isa Integer && 1 <= value <= typemax(Int) ||
            throw(ArgumentError("$name must be a positive Int, got $value"))
    end
    return nothing
end

# Unpacked right-TRSM tile for a profile. Complex NEON profiles use a 2 × 4
# tile independently of their GEMM tile; other profiles reuse that tile.
trsm_right_unpacked(::Type{T}, file::Symbol, unpacked::Unpacked, row_bytes) where {T} =
    file === :neon && T <: Complex ? first(profile_algorithms(T, (32, 2, 4, 1), row_bytes)) :
    unpacked

# The unpacked algorithm of the left side of `trsm!` for a register file.
function trsm_left_unpacked(::Type{T}, register_file::Symbol) where {T}
    entry = TRSM_LEFT_TILES[register_file]
    return first(profile_algorithms(T, T <: Complex ? entry.complex : entry.real))
end

function gemm_tiles(register_file::Symbol)
    register_file in keys(GEMM_TILES) ||
        throw_register_file(register_file, keys(GEMM_TILES))
    return GEMM_TILES[register_file]
end

# `names` are the names that the lookup accepts.
@noinline throw_register_file(register_file, names) =
    throw(ArgumentError("unknown register file :$register_file; known: " *
                        join((":$k" for k in names), ", ")))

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
rank_k_small, strides)` of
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

"""
    packed_blocks(T, register_file) -> NamedTuple

The block rules `(triangle, symmetric, left)` of [`PACKED_BLOCKS`](@ref) for the
element type `T`, one of the four BLAS types, and the register file
`register_file`, or `:default` for the entry of the default algorithms: each
a [`PackedBlocks`](@ref). Another register file or element type raises an
`ArgumentError`.
"""
packed_blocks(::Type{T}, register_file::Symbol) where {T} =
    type_entry(table_entry(PACKED_BLOCKS, register_file), blas_type(T))

"""
    triangle_orders(T, register_file) -> UnitRange{Int}

The orders of [`TRIANGLE_ORDERS`](@ref) for the element type `T`, one of the
four BLAS types, and the register file `register_file`, or `:default` for
the entry of the default algorithms. Another register file or element type
raises an `ArgumentError`.
"""
triangle_orders(::Type{T}, register_file::Symbol) where {T} =
    type_entry(table_entry(TRIANGLE_ORDERS, register_file), blas_type(T))

complex_entry(entry::NamedTuple, ::Type{T}) where {T} = T <: Complex ? entry.complex : entry.real
function table_entry(table::NamedTuple, register_file::Symbol)
    register_file in keys(table) || throw_register_file(register_file, keys(table))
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
# `a_block_bytes`, `row_span` and `column_span` set the bytes of the packed
# block of `op(A)` from which `mc` follows and the spans of the unpacked
# traversal.
function profile_algorithms(::Type{T}, (bytes, R, NR, KU),
                            row_bytes::Union{Int,Nothing}=nothing;
                            a_block_bytes::Integer=PACKED_A_BYTES,
                            row_span::Integer=GEMM_ROW_BLOCK_SPAN,
                            column_span::Integer=GEMM_COLUMN_BLOCK_SPAN) where {T}
    W = bytes ÷ sizeof(real(T))
    MR = R * W
    mc = MR * max(1, a_block_bytes ÷ (PROFILE_KC * sizeof(T) * MR))
    KB = row_bytes === nothing ? W : row_block_steps(T, W, row_bytes)
    KB = effective_row_block_steps(T, W, KB)
    return (Unpacked{W,R,NR,KU,KB}(; row_span, column_span),
            Packed{W,R,NR,KU}(mc, PROFILE_KC, PROFILE_NC))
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

# The blocks of the rows of `A`, in bytes, that `measure_gemm_profile` times
# for a register file and for the default. The list is apart from
# `GEMM_ROW_BLOCK_BYTES`: an entry fitted there for one register file neither
# removes nor adds a candidate of a measurement on another machine.
const ROW_BLOCK_CANDIDATE_BYTES =
    (default=(Float64=32, Float32=64, ComplexF64=64, ComplexF32=64),
     avx2=(Float64=16, Float32=16, ComplexF64=16, ComplexF32=16),
     avx512=(Float64=64, Float32=64, ComplexF64=64, ComplexF32=64),
     neon=(Float64=0, Float32=16, ComplexF64=64, ComplexF32=64))

function profile_row_steps(::Type{T}, (bytes, R, NR, KU), register_files) where {T}
    W = bytes ÷ sizeof(real(T))
    return unique([effective_row_block_steps(T, W,
                       row_block_steps(T, W, type_entry(ROW_BLOCK_CANDIDATE_BYTES[k], T)))
                   for k in (register_files..., :default)])
end

# Whether the tile reads a panel of rows in blocks, so that the panel of
# `measure_gemm_profile` ranks them. A complex tile of several vectors, of
# vectors whose elements take more than 64 bytes, or of elements of 16 bytes
# or more loads elements for every block (`gemm_tile_accumulate`).
function panel_ranks_row_blocks(::Type{T}, (bytes, R, NR, KU)) where {T}
    W = bytes ÷ sizeof(real(T))
    return !(T <: Complex && (R > 1 || W * sizeof(T) > 64 || sizeof(T) >= 16))
end

# The block of `GEMM_ROW_BLOCK_BYTES` for a register file, in steps of a tile.
function table_row_steps(::Type{T}, (bytes, R, NR, KU), register_file::Symbol) where {T}
    W = bytes ÷ sizeof(real(T))
    return effective_row_block_steps(T, W,
               row_block_steps(T, W, row_block_bytes(T, register_file)))
end

# The entry of `GEMM_ROW_BLOCK_BYTES` of a register file for type T.
row_block_bytes(::Type{T}, register_file::Symbol) where {T} =
    type_entry(GEMM_ROW_BLOCK_BYTES[register_file], T)

"""
    measure_gemm_profile(T; register_files=keys(GEMM_TILES), rounds=7,
                         threshold_file=nothing, row_shapes=nothing, a_block_bytes,
                         row_span, column_span, triangle_blocks, symmetric_blocks,
                         left_blocks, triangle_orders)
        -> (profile, seconds)

Time every tile of [`GEMM_TILES`](@ref) for the given register files on this
host, and return the profile of the fastest, with `register_file = :measured`,
and the time per multiply-add of each tile, its time per call divided by its
`R W × NR` elements and `PROFILE_KC` steps, as a vector of
`unpacked => seconds` pairs in the order of the table, where `unpacked` is
the [`Unpacked`](@ref) algorithm of the tile. A tile is timed alone, on packed panels of
`PROFILE_KC` steps that stay in the cache, as the packed algorithm runs it;
each time is the least of `rounds` rounds, in which the tiles take turns, so
that a change of clock speed during the measurement affects them alike.
The unpacked algorithm of the profile reads the rows of `A` in the block that
the fastest tile runs fastest on a panel of rows of `PROFILE_KC` steps, timed
the same way. The candidates are, for each given register file in turn and
then for the default, a block of 16 bytes (`:avx2`), of 64 bytes (`:avx512`),
of one element for Float64, 16 bytes for Float32 and 64 bytes for the complex
types (`:neon`), and of 32 bytes for Float64 and 64 bytes for the other types
(the default). They do not follow [`GEMM_ROW_BLOCK_BYTES`](@ref): an entry
fitted there for one register file changes the candidates of no measurement.
Settings ignored by both full and edge tiles share the default's block setting.
A single remaining block candidate needs no row-panel timing. ComplexF32 keeps
distinct settings because its edge tiles can use block loads even when its full
tile cannot. A ComplexF32 tile of several vectors, or of vectors of more than
8 elements, loads elements from the panel for every block, so the panel does
not rank its candidates: without `row_shapes` the profile takes the block of
[`GEMM_ROW_BLOCK_BYTES`](@ref) for the first given register file that lists
the tile.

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

The keywords `a_block_bytes`, `row_span` and `column_span` set the block
sizes as for [`gemm_profile`](@ref), and `triangle_blocks`,
`symmetric_blocks` and `left_blocks` the block rules, by default the entries of
[`PACKED_BLOCKS`](@ref) for the register file of the thresholds, of which
`triangle_blocks` and `symmetric_blocks` hold only when the measured tile is
the first tile of `:avx512` in [`GEMM_TILES`](@ref), the tile that they
were fitted with, and are `PackedBlocks()` for every other tile, and
`triangle_orders` the orders of the products on a triangle that run the
unpacked driver; they are not measured. By default the orders are the entry
of [`TRIANGLE_ORDERS`](@ref) for that register file when the measured tile
is the first tile of `:avx512` in [`GEMM_TILES`](@ref), the tile that the
entries were fitted with, and `1:0` for every other tile.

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
                              row_shapes=nothing, blocks...) where {T}
    check_blocks(blocks, "measure_gemm_profile")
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
    # with the tile on a panel of rows. A tile that loads elements from the
    # panel for every block takes the block of the table for its register
    # file: its narrower edge tiles read blocks, which the panel does not
    # time.
    steps = profile_row_steps(T, tile, register_files)
    kb = shapes === nothing && !panel_ranks_row_blocks(T, tile) ?
         table_row_steps(T, tile, winner_file) :
         length(steps) == 1 ? only(steps) :
         steps[within_margin(row_block_scores(T, tile, steps, shapes, rounds))]
    unpacked, packed = profile_algorithms(T, tile, kb * sizeof(T); block_sizes(blocks)...)
    profile = GemmProfile(:measured, unpacked, packed, trsm_left_unpacked(T, file),
                          type_entry(GEMM_THRESHOLDS[file], T),
                          type_entry(TRSM_THRESHOLDS[file], T);
                          right=trsm_right_unpacked(T, file, unpacked, kb * sizeof(T)),
                          block_rules(T, file, measured_blocks(T, packed, blocks),
                                      measured_triangle_orders(T, file, unpacked))...)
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

# Records keep the compact form, a call of the constructors (src/show.jl);
# interactive displays name the fields of composite parameter objects.
function Base.show(io::IO, ::MIME"text/plain",
                   value::Union{PackThreshold,TrsmThreshold,PackedBlocks,BySize,Sided,
                                GemmProfile})
    print(io, nameof(typeof(value)), "(")
    for name in fieldnames(typeof(value))
        print(io, "\n  ", name, " = ")
        show(io, getfield(value, name))
    end
    print(io, "\n)")
end

# The default algorithms of `gemm!` for the BLAS types, built once: a call
# passes a reference to the constant instead of building the `BySize`, of a
# few hundred bytes, on its stack.
const DEFAULT_GEMMS = (Float32=build_default_gemm(Float32),
                       Float64=build_default_gemm(Float64),
                       ComplexF32=build_default_gemm(ComplexF32),
                       ComplexF64=build_default_gemm(ComplexF64))
# The default algorithms of `trsm!`, and those of the factorizations and of
# the inverses, which hold the defaults of `gemm!` and `trsm!` with their
# thresholds in about 2 KiB: built once for the same reason. A call without
# an algorithm then costs about 30 ns less at order 4.
const DEFAULT_TRSMS = (Float32=build_default_trsm(Float32),
                       Float64=build_default_trsm(Float64),
                       ComplexF32=build_default_trsm(ComplexF32),
                       ComplexF64=build_default_trsm(ComplexF64))
build_default_blocked(::Type{T}) where {T} =
    Blocked(DEFAULT_FACTORIZATION_NB, default_gemm(T), default_trsm(T))
const DEFAULT_FACTORIZATIONS = (Float32=build_default_blocked(Float32),
                                Float64=build_default_blocked(Float64),
                                ComplexF32=build_default_blocked(ComplexF32),
                                ComplexF64=build_default_blocked(ComplexF64))
build_default_inverse(::Type{T}) where {T} =
    Blocked(DEFAULT_FACTORIZATION_NB, default_gemm(T), default_trsm(T),
            default_triangular(T))
const DEFAULT_INVERSES = (Float32=build_default_inverse(Float32),
                          Float64=build_default_inverse(Float64),
                          ComplexF32=build_default_inverse(ComplexF32),
                          ComplexF64=build_default_inverse(ComplexF64))
