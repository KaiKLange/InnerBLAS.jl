"""
    Fast([profile]; qr_crossover=DEFAULT_QR_CROSSOVER, trmm_pack_order=16,
         trmm_pack_columns=128, trmm_unpacked_max=0, gemv_batch_rows=0,
         gemm_dots_max=32) <: Algorithm

Select implementations for vector, matrix–vector, matrix and batch
kernels, factorizations, inverses, factor solves, weighted and triple products,
congruences, generalized reductions and direct pullbacks. Selection depends
on explicit policy fields, dimensions, element types, layout and workspace
availability. Generic and mixed-type fallbacks remain supported. The policy
does not detect the machine, allocate workspace, change compute precision or
enable compiler fast math. Coverage does not imply a speedup for every call.

Most calls resolve to their type-specific defaults. Batches resolve once
before the loop. Matrix products use their packing and triangle rules; TRSM and
factor solves retain substitution and pivot order. Factorizations retain
panel widths, branch rules, failure indices and partial-output behavior.
Compositions retain their stated association and panel boundaries, except
the congruences below. The QR, TRMM, batched GEMV and GEMM thresholds below
affect their direct selections.

`profile` sets the register tiles and blocks of the level 3 selections.
`Fast()`, a `Fast{Nothing}`, takes those of the defaults. `Fast(`[`Tuned`](@ref)`())`
takes [`tuned_profile`](@ref)`(T)` for the compute type `T` of each call,
and `Fast(p)` takes a [`GemmProfile`](@ref) `p`, such as `tuned_profile(T)`
obtained once or a profile of [`gemm_profile`](@ref). Wherever `Fast()`
runs the default [`BySize`](@ref) of `gemm!` for arrays of one BLAS element
type, a profile runs its `bysize`, and wherever `Fast()` runs the default
[`Sided`](@ref) of `trsm!`, its `trsm`. This covers `gemm!`, `symm!`,
`hemm!`, `gemmt!`, `syrk!`, `herk!`, `syr2k!`, `her2k!`, `trsm!`, `potrs!`,
`getrs!`, the weighted products, `gemm3!`, the composition and split routes
of `sycong!` and `hecong!`, where the `trmm!` of the split form also takes
the profile's `bysize`, `Split(Fast(profile))` for its rank-2k product,
`sy2cong!`,
`he2cong!`, `pocong!`, `sygst!` and `hegst!`, the update and solve roles of
the default `Blocked` of `potrf!`, `getrf!`, `trtri!` and `potri!`, the
panel role of `trtri!` and `potri!`, whose `trmm!` takes the profile's
`bysize` with the bits of its default `Vectorized`, the update role of the
blocked `geqrf!` with a workspace, and the inner Fast
roles of [`Blocked`](@ref) and `Sided`. `trmm!` takes the profile's
`bysize` in place of its default `Vectorized`, as `Tuned()` does, and its
`packed` where the TRMM rule below packs. For `sycong!` and `hecong!` with
both orders at most 64, a profile takes the composition with its `bysize`,
and the bits of the default, in place of the tiles of the small routes at
the orders where that composition took less time with a profile measured on
a Xeon W-2145: most orders of complex types from 9 for `C` and 16 for `A`,
and Float64 orders from about 48; the other orders take the small routes of
`Fast()`. Level 1 and 2 kernels, batches,
prepacking, direct pullbacks, the derivative kernels of the Enzyme rules
and `Widened{F}(Fast(profile))` select as `Fast()` does, and so does the
`Vectorized` solve role of the blocked `geqrf!`. `Fast` takes a profile
whose `bysize` and both sides of whose `trsm` are `BySize` algorithms with
`kc = PROFILE_KC`, as the profiles of `gemm_profile`,
`measure_gemm_profile` and `tuned_profile` for a BLAS element type are,
and raises an `ArgumentError` for another profile. A profile then changes
the speed only: a call gives the bits of the same call with `Fast()`, except
the congruences of those small orders, which give the bits of the default
call on every machine; the workspace query covers the blocks and the route
of the profile, and the accuracy queries are those of `Fast()`.

`Fast(Tuned())` resolves at each call through the boxed algorithms of the
profile by dynamic dispatch, as `Tuned()` does: the first call for an
element type measures the profile, and calls can allocate boxes of scalar
arguments, results, the policy and of array arguments that are not dense
arrays, such as views: in measurements, up to 160 bytes per Float64 call on
dense matrices, and 290 to 430 bytes per `gemm3!` call on four views. The
factorizations, the inverses, `geqrf!`,
`trmm!` with a workspace, `sycong!` and `hecong!` and their workspace
queries resolve the profile once, behind a function barrier, before their
selections. Code that must not allocate, such as a loop of small calls on
several threads, obtains the policy once,
`alg = Fast(tuned_profile(T))`, whose type is concrete, and passes it across
a function barrier to a worker specialized on its type; the selections of
that policy resolve at compile time and allocate nothing. A profile of one
BLAS element type applies to every BLAS compute type and gives the bits of
`Fast()`, with tiles not tuned for the other types. The profile of another
element type holds [`Reference`](@ref) and raises an `ArgumentError`.

Pass the same policy to execution and its workspace query. Queries cover
selected drivers and their reference fallbacks, so mixed operands can use
fewer bytes than the query reserves. A supplied workspace must meet the
mandatory minimum; GEMM and SYMM queries also reserve optional copies. Accuracy queries bound all selected paths. Direct pullbacks select
their supported derivative compositions. The direct QR pullback additionally
requires `primal_workspace=true` or `false`, matching the primal call, and
factors and cotangents of one element type.

Prepacking with `pack_b` or `pack_triangle` resolves once and stores a concrete
packed algorithm. Reuse calls take that packed operand without another Fast
argument. Triangle packing requires `Val('L')` or `Val('R')`; its size query
also accepts a character side. Packing retains its native-type restrictions
and has no Enzyme rules.

Supported inner roles of [`Blocked`](@ref), QR's [`Unblocked`](@ref) and
[`Sided`](@ref) resolve Fast to their type-specific defaults before
validation and sizing. Outer block sizes and crossovers remain explicit;
inner Fast threshold fields do not override them. [`Split`](@ref) retains
its split-triangle composition.

`Widened{F}(Fast())` selects widened implementations where supported,
including reference fallbacks and compute-type composition intermediates.
See [`Widened`](@ref) for supported families, storage rounding and workspace
requirements. Unsupported precision combinations remain errors.

For QR of a BLAS element type, a call with workspace uses [`blocked_geqrf`](@ref)
with the stated `qr_crossover`: at most that many remaining reflectors use the
unblocked panel. Without workspace it uses [`vectorized_geqrf`](@ref). Other
element types use the default algorithm. Query [`geqrf_workspace_size`](@ref)
with this policy before allocating the workspace.

For left TRMM with transposed real BLAS operands of the same type and
unit-stride columns, a call with workspace uses the default [`Packed`](@ref)
algorithm when the order `m` is at least `trmm_pack_order` and the number of
output columns `n` at least `min(trmm_pack_columns, max(16, m ÷ 16))` for an
upper triangular `op(A)` and `min(trmm_pack_columns, max(32, m ÷ 8))` for a
lower triangular one. The other calls of these operands, with or without a
workspace, take the register tiles of the default `gemm!` reading `op(A)`
transposed from `A`, as the complex types do by default, with the bits of
[`Reference`](@ref) in place of the inner products in lanes of the default,
for an upper triangular `op(A)` up to order 256, and for a lower triangular
one up to order 192 with at least 12 columns (`TRMM_FAST_TILES`).
For left TRMM with transposed complex BLAS
operands of the same type, packing is skipped when both output dimensions are
at most `trmm_unpacked_max`, which is 0 by default, so that these calls keep
the default decision. Other cases use the default algorithm and its
workspace decision. The workspace query covers every flag combination for the
given side and dimensions, including calls that do not use all those bytes.

For [`sycong!`](@ref) and [`hecong!`](@ref) with arrays of one BLAS element
type, `A` of order `m` and `C` of order `n`, a tall basis takes the split
form, [`Split`](@ref) with the default of `gemm!`, and its bits: for
`trans = 'N'` when `m >= 2n` and `m >= 128`; for `'T'` or `'C'` and a complex
type when `m >= 4n` and `m >= 128`, or `m >= 2n` and `m >= 256`; and for a
real type when `m >= 8n` and `m >= 256`, `m >= 4n` and `m >= 512`, or
`m >= 2n` and `m >= 1024`. When both orders are at most 64, the call takes
the small routes that the `sycong!` docstring states: tiles that give the
triangle of [`gemm3!`](@ref) with the order `'L'` and round otherwise than
the default, and, with the bits of the default, the loops of the reference
kernels for both orders at most 2 and the composition for a complex type at
the larger of these orders. Other calls take the
composition in panels of
1024 columns of `C` (rows for `'N'`) instead of 256, with the bits of the
default. The split form needs `m² + mn` elements of workspace, and the wider
panels up to four times the intermediate of the default; the workspace query
covers the route of its dimensions, and the accuracy query the routes of
both flags. On a Xeon W-2145 with AVX-512 code
(`bench/congruence_routes.jl`), the split form took 0.43 to 1.03 of the time
of the default composition at the selected shapes, and the wider panels 0.82
to 1.03 for real and 0.92 to 1.06 for complex types from `n = 1024` to 2048.

The QR crossover is [`DEFAULT_QR_CROSSOVER`](@ref), measured on a Xeon
W-2145 and checked by exploratory Apple M1 measurements of Float64 and
ComplexF64, and the real TRMM rule from measurements of Float32 and Float64 on
a Xeon W-2145 with AVX-512 code (`bench/trmm_pack.jl`), where the packed
product took 0.1 to 0.98 times the default with the same workspace inside the
rule and up to 2.1 times outside it, with few columns of a large upper
triangle; on the M1 it took 0.53 to 0.66 times at orders 128 and 512. They are
performance choices, not a guarantee of a speedup on every machine or
shape. Skipping the packing of
complex transposed products saved time on the M1 up to order 512
(`trmm_unpacked_max=512`), and took 1.2 to 1.6 times as long as the default
with the same workspace on a Xeon W-2145 with AVX-512 code from order 128 to
512, so the portable default leaves it off. All thresholds are nonnegative
`Int` values. A zero `trmm_unpacked_max` disables the complex unpacked
preference for nonempty outputs. A crossover of `typemax(Int)` disables the corresponding selection
below that size.

`gemv_batch_rows` is the minimum number of output rows for the shared-matrix
`gemv_batch!` route through `gemm!`; the other shape, type and scalar rules
below still apply. It is 0 by default. `gemm_dots_max` is the maximum number
of rows and columns of the output for the small-output `gemm!` route through
inner products, 32 by default; 0 disables this route for nonempty outputs.
These explicit thresholds let a measured policy keep the ordinary batch or
matrix driver at shapes where the alternate route loses time. For example,
`Fast(gemv_batch_rows=65, gemm_dots_max=16)` keeps the ordinary batch below
65 output rows and the matrix driver when either output dimension exceeds 16.

`asum`, `nrm2`, `sumsq`, `dotc`, `dotu`, `dot` and `axpy_dot!`, and `gemv!`
and `trmv!` with `'T'` or `'C'`, of one BLAS element type peel the elements
of a unit-stride operand before its first element at a multiple of 64 bytes:
from `PEEL_ASUM_BYTES` (32 KiB) for `asum`, `PEEL_NRM2_BYTES` (32 KiB) for
`nrm2` and `sumsq`, `PEEL_DOT_BYTES ÷ U` per operand (8 KiB for real types,
16 KiB for the complex types) for dot products and
`PEEL_AXPY_DOT_VECTORS` (128) vectors for `axpy_dot!`, whose operands start
at the same offset within a cache line, for `gemv!` from columns of
`PEEL_GEMV_VECTORS` (16) vectors in a matrix of `PEEL_GEMV_BYTES` (16 KiB)
whose columns all start at one offset, and for `trmv!` from orders of
`PEEL_GEMV_VECTORS` vectors with such columns. The vector loads after the
head then start at multiples of 64 bytes; on a Xeon W-2145 these calls took
0.44 to 0.97 of the time of the default on misaligned operands in L1 and L2.
The bits then depend on the address of the operand: the same array gives
the same bits on every call, and a copy at another offset can give others.
Shorter calls run the default.

`symv!` and `hemv!` of one BLAS element type with unit-stride `A` and `x`,
when `y` (for `β == 0`, with unit stride and the compute type) or the
workspace holds the accumulators, take the stored triangle by groups of
`SYMV_FUSED_COLUMNS` (2) columns, each column vector loaded once for the
update of the other elements and for a vector accumulator of the products of
the column with `x`, summed by the tree of `hsum` at the end of the column.
`trsv!` with `op(A)` transposed, one BLAS element type and unit-stride `A`
and `x` solves from order `TRSV_FAST_ORDER + 1` (65) by blocks of
`TRSV_FAST_BLOCK` (32) unknowns, the terms of the unknowns before a block by
`gemv!` with `op(A)`. On a Xeon W-2145 with AVX-512 code these took 0.40 to
0.91 (`symv!`, `hemv!`) and 0.62 to 1.01 (`trsv!`) times the time of the
default at orders 127 to 1024, and on the same machine with AVX2 code
`symv!` and `hemv!` took 0.48 to 0.99 times at orders 32 to 512. Their bits depend on the vector
width and the group or block size, not on addresses; other calls run the
default. `trmv!` and `trsv!` with `op(A)` transposed of Float32 and
ComplexF32 take vectors of 8 lanes in place of 16 below the orders of
`FAST_NARROW_ORDERS` (256 and 128), which took 0.60 to 0.99 times the time
there. `gemv_batch!` of at least `GEMV_BATCH_GEMM_COLUMNS` (4) columns of a
real type, or of ComplexF32 with `op(A)` transposed, with at least
`gemv_batch_rows` output rows and a near-square
`op(A)` of at most `GEMV_BATCH_GEMM_INNER` (64) columns for `'T'` and
`'C'`, or an output column of fewer than `GEMV_BATCH_GEMM_N_BYTES` (256)
bytes for `'N'`, or of at least `GEMV_BATCH_GEMM_BYTES` (1 MiB for the real
types, 1.5 MiB for ComplexF32), and a finite α, runs as one `gemm!` (0.26
to 1.19 times the time of the batch in cache, 0.19 to 1.08 times beyond
these bytes). `trsm!` from the left with a workspace, an order from
`TRSM_FAST_ORDER` (512) and 32 to a quarter of the order columns solves by
blocks of `TRSM_FAST_BLOCK` (64) rows with one `gemm!` update per block
(0.68 to 1.06 times the time of the solve without blocks), and from the
right with `op(A)` transposed and 32 to a quarter of the order rows by
blocks of as many columns (0.35 to 1.00 times). `getrf!` of a
BLAS type with at most `GETRF_FAST_ORDERS` columns (128, 64 for complex
types) and at least as many rows factors by recursion (`RecursiveGetrf`),
and `potri!` with `'L'` of Float32 and Float64 with a workspace multiplies
by copied adjoints of its diagonal blocks (`TransposedLauum`); on a Xeon
W-2145 they took 0.62 to 1.05 and 0.52 to 0.97 times the time of the
default. Below the sizes of the heads, the real dot products, `asum` and
`axpy_dot!` of unit-stride operands from `W` elements and of lengths that
are not multiples of `W` add the elements after the last full vector as one
vector with the other lanes zero (`Masked`) in place of a serial tail (0.44
to 0.97 times the time), and `asum` takes `FAST_ASUM_WIDE_U` (4)
accumulators from `FAST_ASUM_WIDE_BYTES` (4 KiB) (0.80 to 0.92 times). The
complex dot products of unit-stride operands from `FAST_INTERLEAVED_MIN` (7)
elements accumulate the products of the interleaved components, one fused
multiply-add per product in place of two (`Interleaved`, 0.35 to 0.97 times
the time of the default up to 256 KiB). `gemm!` of a BLAS type with
`op(A)` transposed, `op(B) = B`, an inner dimension of at least
`GEMM_DOTS_INNER` (256), at most `gemm_dots_max` (32 by default) rows and columns of
`C` and an `A` of at most `GEMM_DOTS_BYTES` (512 KiB) computes each element
as an inner product of `Vectorized` (0.21 to 0.36 times the time of the
default on held-out shapes), and so does `gemm!` with `op(A) = A` and
`op(B) = B` for one row of `C` whose row of `A` has unit stride (0.07 to
0.32 times); `syrk!`, `herk!` and `gemmt!` with `op(A)` transposed
and these shapes compute the elements of their triangle so, Float64 of more
than 4 rows from `RANK_K_DOTS_FLOAT64` (512) steps (0.08 to 0.97 times).
`geqrf!` from `QR_PEEL_ROWS` (512) rows takes
the heads of `Peeled` in the reflector products of its unblocked panel
(0.85 to 0.98 times the time). `hegst!` and `sygst!` of one BLAS element
type from order `HEGST_FAST_ORDER` (96) take the blocked reduction
`Blocked(HEGST_FAST_BLOCK, d, d)` (64) with the tiles `d` of the policy
(0.68 to 0.94 times the time of the default at orders 96 and 128).

Fast permits reassociation and trailing-bit differences between targets,
layouts, operand addresses, workspace choices and package versions. It does
not promise portable bit identity. The current implementation selects existing kernels without
host detection. Accuracy queries must cover every selected path. Compute
precision, robust division and norms, exceptional-value handling, zero-scalar
access rules, structure, pivot rules and partial-output behavior remain
required. Integer overflow and dual-number branch rules are unchanged.
Use an explicit reproducible algorithm when matching bits is required.
The usual argument, aliasing and allocation contracts still apply.
"""
struct Fast{P} <: Algorithm
    qr_crossover::Int
    trmm_pack_order::Int
    trmm_pack_columns::Int
    trmm_unpacked_max::Int
    gemv_batch_rows::Int
    gemm_dots_max::Int
    profile::P
    function Fast(profile::Union{Nothing,Tuned,GemmProfile}=nothing;
                  qr_crossover::Integer=DEFAULT_QR_CROSSOVER, trmm_pack_order::Integer=16,
                  trmm_pack_columns::Integer=128, trmm_unpacked_max::Integer=0,
                  gemv_batch_rows::Integer=0, gemm_dots_max::Integer=32)
        values = (qr_crossover, trmm_pack_order, trmm_pack_columns, trmm_unpacked_max,
                  gemv_batch_rows, gemm_dots_max)
        all(v -> 0 <= v <= typemax(Int), values) ||
            throw(ArgumentError("Fast thresholds must be nonnegative Int values"))
        profile isa GemmProfile && !fast_profile(profile) && throw_fast_profile()
        return new{typeof(profile)}(Int(qr_crossover), Int(trmm_pack_order),
                                    Int(trmm_pack_columns), Int(trmm_unpacked_max),
                                    Int(gemv_batch_rows), Int(gemm_dots_max), profile)
    end
end

# Whether the profile gives the bits of `Fast()`: its `BySize` algorithms block
# `k` in steps of `PROFILE_KC`, as the defaults do. The profile of an element
# type without tiles holds `Reference()`, whose `gemm!` does not block `k`.
fast_profile(p::GemmProfile) =
    profile_kc(p.bysize) && p.trsm isa Sided && profile_kc(p.trsm.left) &&
    profile_kc(p.trsm.right)
profile_kc(alg) = alg isa BySize && alg.packed.kc == PROFILE_KC
@noinline throw_fast_profile() =
    throw(ArgumentError("Fast takes a profile whose BySize algorithms, of gemm! and of " *
                        "both sides of trsm!, have kc = PROFILE_KC = $PROFILE_KC"))

# The algorithm that `alg` runs where `Fast()` runs the default `d` of a level
# 3 kernel or composition for the compute type `T`: `d` itself for `Fast()`,
# and for a profile its algorithm in place of the default `BySize` of `gemm!`
# and the default `Sided` of `trsm!`, also in the roles of a default
# `Blocked`. Other defaults, such as the `Vectorized` panel of `trtri!`, which
# `fast_inversion` replaces, and `Reference()` for mixed or other element
# types, stay. `Fast()` resolves at
# compile time; `Tuned()` reads the boxed algorithms of `tuned_profile(T)`.
fast_tiles(::Fast{Nothing}, d::Algorithm, ::Type) = d
fast_tiles(alg::Fast, d::Algorithm, ::Type{T}) where {T} = with_profile(alg.profile, d, T)
with_profile(p, d::Algorithm, ::Type) = d
with_profile(p, ::BySize, ::Type{T}) where {T} = profile_bysize(p, T)
with_profile(p, ::Sided, ::Type{T}) where {T} = profile_trsm(p, T)
with_profile(p, d::Blocked, ::Type{T}) where {T} =
    Blocked(d.nb, with_profile(p, d.update, T), with_profile(p, d.solve, T), d.panel;
            crossover=d.crossover)
profile_bysize(::Tuned, ::Type{T}) where {T} = tuned_algorithm(T)
profile_bysize(p::GemmProfile, ::Type) = p.bysize
profile_trsm(::Tuned, ::Type{T}) where {T} = tuned_trsm(T)
profile_trsm(p::GemmProfile, ::Type) = p.trsm

# The algorithm of `trmm!` in place of its default `d`: for a profile and
# arrays of one BLAS type, the profile's `BySize`, which gives the bits of the
# default `Vectorized`, as `Tuned()` selects it.
fast_triangular(::Fast{Nothing}, d::Algorithm, ::Type) = d
fast_triangular(alg::Fast, d::Algorithm, ::Type{T}) where {T} =
    d isa Vectorized ? profile_bysize(alg.profile, T) : d

# `f` of the policy `alg` with `tuned_profile(T)` in place of `Tuned()`, behind
# a function barrier: one dynamic dispatch on the stored profile, inside which
# the selections resolve at compile time. Calls whose selections build or
# take apart profile algorithms, such as a `Blocked` with profile roles or the
# `packed` of the profile's `BySize`, take it: through the boxed algorithms,
# each of those steps boxes a copy of an algorithm of up to 1.5 KB. For an
# element type without a profile, the profile of `Reference()` changes no
# selection, so `f` takes the policy of no profile.
function with_tuned(f::F, alg::Fast{Tuned}, ::Type{T}) where {F,T}
    is_blas_type(T) || return f(with_policy_profile(alg, nothing))
    return with_tuned_profile(f, alg, tuned_profile(T))
end
@noinline with_tuned_profile(f::F, alg::Fast, p::GemmProfile) where {F} =
    f(with_policy_profile(alg, p))
with_policy_profile(alg::Fast, p) =
    Fast(p; qr_crossover=alg.qr_crossover, trmm_pack_order=alg.trmm_pack_order,
         trmm_pack_columns=alg.trmm_pack_columns, trmm_unpacked_max=alg.trmm_unpacked_max,
         gemv_batch_rows=alg.gemv_batch_rows, gemm_dots_max=alg.gemm_dots_max)

# Resolve at the public boundary, retaining the selected implementation's
# validation, scalar conversion and alias handling. No arithmetic is duplicated.
# `asum` and the dot products take the head of a misaligned operand
# (`Peeled`, src/fast_peel.jl).
for f in (:copy!, :swap!)
    @eval $f(x::AbstractVector, y::AbstractVector, ::Fast) =
        $f(x, y, default_algorithm($f, x, y))
end
# The real dot products, `asum` and `axpy_dot!` take the masked tail of
# `Masked` below the sizes of `Peeled`, and the complex dot products the
# interleaved accumulators of `Interleaved` (src/fast_level1.jl). Each
# branch calls one algorithm type, which a union of them would box.
for f in (:dot, :dotc, :dotu)
    @eval @inline function $f(x::AbstractVector, y::AbstractVector, ::Fast)
        d = default_algorithm($f, x, y)
        d isa Vectorized || return $f(x, y, d)
        if eltype(x) <: Complex
            fast_interleaves(x) || return $f(x, y, d)
            return $f(x, y, fast_interleaved(eltype(x)))
        end
        peel_size($f, d, x) && return $f(x, y, fast_peeled(d, true))
        return masked_tail(d, x) ? $f(x, y, masked(d)) : $f(x, y, d)
    end
end
@inline function asum(x::AbstractVector, ::Fast)
    d = default_algorithm(asum, x)
    d isa Vectorized || return asum(x, d)
    peel_size(asum, x) && return asum(x, fast_peeled(d, true))
    fast_asum_wide(x) && return asum(x, wide_asum(d))
    return masked_tail(d, x) ? asum(x, masked(d)) : asum(x, d)
end
for f in (:nrm2, :sumsq)
    @eval @inline $f(x::AbstractVector, ::Fast) =
        $f(x, fast_peeled(default_algorithm($f, x), peel_size($f, x)))
end
iamax(x::AbstractVector, ::Fast) = iamax(x, default_algorithm(iamax, x))
axpy!(alpha::Number, x::AbstractVector, y::AbstractVector, ::Fast) =
    axpy!(alpha, x, y, default_algorithm(axpy!, x, y))
scal!(alpha::Number, x::AbstractVector, ::Fast) =
    scal!(alpha, x, default_algorithm(scal!, x))
fill!(x::AbstractVector, a::Number, ::Fast) =
    fill!(x, a, default_algorithm(fill!, x))
axpby!(alpha::Number, x::AbstractVector, beta::Number, y::AbstractVector, ::Fast) =
    axpby!(alpha, x, beta, y, default_algorithm(axpby!, x, y))
rot!(x::AbstractVector, y::AbstractVector, c::Number, s::Number, ::Fast) =
    rot!(x, y, c, s, default_algorithm(rot!, x, y))
rotg(a::Number, b::Number, ::Fast) = rotg(a, b, default_algorithm(rotg, a, b))
@inline function axpy_dot!(alpha::Number, x::AbstractVector, y::AbstractVector,
                           z::AbstractVector, ::Fast)
    d = default_algorithm(axpy_dot!, x, y, z)
    d isa Vectorized || return axpy_dot!(alpha, x, y, z, d)
    peel_size(axpy_dot!, d, x) && return axpy_dot!(alpha, x, y, z, fast_peeled(d, true))
    masked_tail(d, x) && return axpy_dot!(alpha, x, y, z, masked(d))
    return axpy_dot!(alpha, x, y, z, d)
end

# A query knows the compute type, not whether mixed operands selected Reference.
# The bound covers both selections because the query cannot inspect arrays.
const FastLevel1BoundKernel = Union{DotKernel,typeof(asum),typeof(nrm2),
                                   typeof(axpy!),typeof(axpby!),typeof(scal!),typeof(rot!)}
function rounding_depth(f::FastLevel1BoundKernel, ::Fast, ::Type{T},
                        n::Integer) where {T<:Number}
    return max(rounding_depth(f, default_algorithm(f, T), T, n),
               rounding_depth(f, Reference(), T, n))
end
function underflow_weight(f::Union{DotKernel,typeof(nrm2)}, ::Fast,
                          ::Type{T}, n::Integer) where {T<:Number}
    return max(underflow_weight(f, default_algorithm(f, T), T, n),
               underflow_weight(f, Reference(), T, n))
end
underflow_weight(f::typeof(asum), ::Fast, ::Type{T}, n::Integer) where {T<:Number} =
    underflow_weight(f, Reference(), T, n)
function underflow_weight(f::Union{typeof(axpy!),typeof(scal!)}, ::Fast,
                          ::Type{T}, alpha::Number, n::Integer) where {T<:Number}
    return max(underflow_weight(f, default_algorithm(f, T), T, alpha, n),
               underflow_weight(f, Reference(), T, alpha, n))
end
function underflow_weight(f::Union{typeof(axpby!),typeof(rot!)}, ::Fast,
                          ::Type{T}, a::Number, b::Number, n::Integer) where {T<:Number}
    return max(underflow_weight(f, default_algorithm(f, T), T, a, b, n),
               underflow_weight(f, Reference(), T, a, b, n))
end

# The blocked QR of the policy with the default inner algorithms, which
# bounds and the pullback take, and with those of its profile.
function fast_qr_blocked(::Type{T}, alg::Fast) where {T}
    is_blas_type(T) || return default_geqrf(T)
    b = blocked_geqrf(T)
    return Blocked(b.nb, b.update, b.solve, b.panel; crossover=alg.qr_crossover)
end
fast_qr(::Type{T}, alg::Fast) where {T} = fast_tiles(alg, fast_qr_blocked(T, alg), T)

fast_qr(::Type{T}, ::Nothing, ::Fast) where {T} = default_geqrf(T)
fast_qr(::Type{T}, ::Workspace, alg::Fast) where {T} = fast_qr(T, alg)

function geqrf_checked!(A::AbstractMatrix, tau::AbstractVector,
                        ws::Union{Workspace,Nothing}, alg::Fast)
    inner = fast_qr(eltype(A), ws, alg)
    # One call per algorithm type, which a union of the two would box.
    size(A, 1) >= QR_PEEL_ROWS && return geqrf_checked!(A, tau, ws, peeled_panel(inner))
    return geqrf_checked!(A, tau, ws, inner)
end

"""
    QR_PEEL_ROWS = 512

The rows from which `geqrf!` with `Fast` takes the heads of `Peeled` in the
reflector products of its unblocked QR, alone or as the panel of the
blocked one: the rows below the diagonal start one row lower at each step,
so that their offset within a cache line changes from column to column. The
products of the parts of at least `PEEL_GEMV_VECTORS` vectors of a matrix
whose columns all start at one offset take the rows up to the next multiple
of 64 bytes first. On a Xeon W-2145 with AVX-512 code the factorization took
0.85 to 0.98 times the time of the default from 512 rows, and 1.00 to 1.04
times at 64 to 256 rows, where few products take a head.
"""
const QR_PEEL_ROWS = 512

# The unblocked QR, alone or as the panel of the blocked one, with the heads
# of rows of `Peeled` in its reflector products: the rows below the diagonal
# start one row lower at each step, so that their offset within a cache line
# changes from column to column.
peeled_panel(alg::Unblocked{N,Vectorized{W,U}}) where {N,W,U} =
    Unblocked(alg.norm, Peeled{W,U}(), alg.update)
peeled_panel(alg::Blocked) =
    Blocked(alg.nb, alg.update, alg.solve, peeled_panel(alg.panel); crossover=alg.crossover)
peeled_panel(alg::Algorithm) = alg

geqrf_workspace_size(::Type{T}, m::Integer, n::Integer, alg::Fast) where {T} =
    geqrf_workspace_size(T, m, n, fast_qr(T, alg))

geqrf_checked!(A::AbstractMatrix, tau::AbstractVector, ws::Workspace, alg::Fast{Tuned}) =
    with_tuned(a -> geqrf_checked!(A, tau, ws, a), alg, eltype(A))
geqrf_workspace_size(::Type{T}, m::Integer, n::Integer, alg::Fast{Tuned}) where {T} =
    with_tuned(a -> geqrf_workspace_size(T, m, n, a), alg, T)

function trmm_checked!(side::Union{Bool,Val{true},Val{false}}, upper::Bool, fa::OpFlag,
                       unit::Bool, alpha::Number, A::AbstractMatrix, B::AbstractMatrix,
                       ws::Union{Workspace,Nothing}, alg::Fast)
    check_arrays(:trmm!, A, B)
    left = side isa Bool ? side : side === Val(true)
    m, n = check_trmm_dims(left, A, B)
    T = promote_type(eltype(A), eltype(B))
    ws === nothing || check_workspace(:trmm!, ws,
        trmm_workspace_size(T, left ? 'L' : 'R', m, n, alg))
    inner = fast_triangular(alg, default_algorithm(trmm!, A, B), T)
    if left && !(fa isa NoTrans) && eltype(A) === eltype(B) && is_blas_type(T)
        lower = op_lower(upper, fa)
        if T <: Real && layout(A, B) isa UnitStride
            if ws !== nothing && fast_trmm_packs(alg, lower, m, n)
                inner = fast_tiles(alg, default_gemm(T), T).packed
            elseif fast_trmm_tiles(lower, m, n)
                αT = convert_scalar(:trmm!, :α, T, alpha)
                (m == 0 || n == 0) && return B
                if exact_zero(αT)
                    scale_columns!(inner, B, αT, m, n)
                else
                    trmm_transposed_tiles!(default_gemm(T).unpacked, default_triangular(T),
                                           lower, unit, fa, αT, A, B, m, n)
                end
                return B
            end
        elseif ws !== nothing && T <: Complex && m <= alg.trmm_unpacked_max &&
               n <= alg.trmm_unpacked_max
            ws = nothing
        end
    end
    return trmm_checked!(side, upper, fa, unit, alpha, A, B, ws, inner)
end

function trmm_checked!(side::Union{Bool,Val{true},Val{false}}, upper::Bool, fa::OpFlag,
                       unit::Bool, alpha::Number, A::AbstractMatrix, B::AbstractMatrix,
                       ws::Workspace, alg::Fast{Tuned})
    check_arrays(:trmm!, A, B)
    check_trmm_dims(side isa Bool ? side : side === Val(true), A, B)
    return with_tuned(a -> trmm_checked!(side, upper, fa, unit, alpha, A, B, ws, a), alg,
                      promote_type(eltype(A), eltype(B)))
end

# Whether a real left TRMM of order m with n columns and op(A) transposed,
# lower triangular or not, packs. On a Xeon W-2145 with AVX-512 code, at
# orders 64 to 256, the packed product took 0.72 to 0.94 times the time of
# the tiles (`fast_trmm_tiles`) for Float64 with an upper op(A) from 16
# columns and a lower one from 32, and 0.4 to 0.8 for Float32; with 4 to 12
# columns it took up to 2.4 times as long. The query packs for the rule of an
# upper op(A), which includes the other.
fast_trmm_packs(alg::Fast, lower::Bool, m::Integer, n::Integer) =
    m >= alg.trmm_pack_order &&
    n >= min(alg.trmm_pack_columns, lower ? max(32, m ÷ 8) : max(16, m ÷ 16))

"""
    TRMM_FAST_TILES = (upper=256, lower=192, lower_columns=12)

The orders of `A` up to which the real left `trmm!` with `op(A)` transposed
and [`Fast`](@ref) takes the register tiles of the default `gemm!` in place
of the inner products in lanes, when it does not pack: up to `upper` for an
upper triangular `op(A)` and up to `lower` for a lower triangular one with at
least `lower_columns` columns. The tiles give the bits of the reference
order. On a Xeon W-2145 with AVX-512 code they took 0.43 to 0.95 times the
time of the inner products for an upper `op(A)` at orders 16 to 256 with 4
to 128 columns, and 0.60 to 0.98 for a lower one up to order 192 with 12 or
more columns, where with 4 or 8 columns from order 128 and from order 256
they took up to 1.4 times as long.
"""
const TRMM_FAST_TILES = (upper=256, lower=192, lower_columns=12)
fast_trmm_tiles(lower::Bool, m::Integer, n::Integer) =
    lower ? m <= TRMM_FAST_TILES.lower && n >= TRMM_FAST_TILES.lower_columns :
            m <= TRMM_FAST_TILES.upper

function trmm_workspace_size(::Type{T}, side::AbstractChar, m::Integer, n::Integer,
                             alg::Fast) where {T}
    bytes = trmm_workspace_size(T, side, m, n, fast_triangular(alg, default_triangular(T), T))
    if side_flag(side) && is_blas_type(T) && T <: Real && fast_trmm_packs(alg, false, m, n)
        bytes = max(bytes, trmm_workspace_size(T, side, m, n,
                                               fast_tiles(alg, default_gemm(T), T).packed))
    end
    return bytes
end
trmm_workspace_size(::Type{T}, side::AbstractChar, m::Integer, n::Integer,
                    alg::Fast{Tuned}) where {T} =
    with_tuned(a -> trmm_workspace_size(T, side, m, n, a), alg, T)

function rounding_depth(::typeof(geqrf!), alg::Fast, ::Type{T}, m::Integer,
                         n::Integer) where {T<:Number}
    return max(rounding_depth(geqrf!, default_geqrf(T), T, m, n),
               rounding_depth(geqrf!, fast_qr_blocked(T, alg), T, m, n))
end
function underflow_weight(::typeof(geqrf!), alg::Fast, ::Type{T}, m::Integer,
                           n::Integer) where {T<:Number}
    return max(underflow_weight(geqrf!, default_geqrf(T), T, m, n),
               underflow_weight(geqrf!, fast_qr_blocked(T, alg), T, m, n))
end
function rounding_depth(::typeof(trmm!), ::Fast, ::Type{T}, k::Integer) where {T<:Number}
    return max(rounding_depth(trmm!, default_triangular(T), T, k),
               rounding_depth(trmm!, Reference(), T, k))
end
function underflow_weight(::typeof(trmm!), ::Fast, ::Type{T}, alpha::Number,
                           k::Integer) where {T<:Number}
    return max(underflow_weight(trmm!, default_triangular(T), T, alpha, k),
               underflow_weight(trmm!, Reference(), T, alpha, k))
end
