# Harness and test observations preserved during the prose review

These notes preserve timing and compiler observations removed from executable
files and the benchmark guide on 7 November 2026. The source is commit
`d47da93`; this is archival evidence, not a new measurement. The original
comments generally omitted full commands, source identity and calibration.

- `bench/README.md`, section 2.5: on a Xeon W-2145 with a 1 MiB L2, Level 1
  cases with a 1 MiB footprint differed by up to 1.9 times between two passes
  of the same library. Cases with a 2 MiB footprint agreed within 5%. This
  motivated the conservative placement-sensitive filter near cache capacity.
- `dev/hash_outputs.jl`: the full arithmetic-output grid was reported to take
  about seven minutes on one core, mainly compilation. The machine and Julia
  version were not stated.
- `test/entry_tests.jl`: inline error construction was reported to add several
  nanoseconds through a GC frame. A Julia 1.13 strided-view call could itself
  require a frame, so the check uses dense arrays.
- `test/geqrf_tests.jl`, `test/real_diagonal_tests.jl` and
  `test/level2_gathers_codegen_tests.jl`: AVX-512 gathers/scatters were reported
  to cost about 30 cycles on a Xeon W-2145 with the gather-data-sampling
  microcode mitigation. The tests guard the intended load/store form; the
  latency is specific to that configuration.
- `test/native_codegen_tests.jl`: Julia 1.13.0/1.13.2 Float32 transposed-left
  TRSM listings contained 11 row-offset reloads and two vector reloads in
  a 347-instruction loop, alongside 96 FMAs and 64 shuffles. ComplexF32 had
  27 stack accesses in 1.13.0 and 24 in 1.13.2; ComplexF64 had one offset
  reload in 1.13.2. Xeon left solves with six columns and orders 64–256
  took 1.3–1.6 times as long with transpose(A) for Float32, 1.15–1.3 for
  Float64, and 0.9–1.15 for the complex types.
- `test/tuned_tests.jl`: the four-type congruence item was reported to compile
  for about 27 minutes. Splitting by type bounds each item's compilation.
- `test/support/triangle_guard_checks.jl`: compiling congruences for guarded
  views was reported to take 14 minutes. Congruence guard coverage remains
  open; the bounded default item covers the other listed families.

- `bench/model.jl`: cases just above the Xeon W-2145 L2 capacity were
  reported to run up to five times faster than a model using only the L3
  bandwidth value. The model interpolates the measured working-set spectrum.
- `bench/alignment_peeling.jl`: loop placement alone was reported to produce
  up to a 1.2 time ratio without the branch-layout option on Skylake Xeon.
- `bench/kernels.jl`: glibc's dense copy was observed to use non-temporal
  stores above 6 MiB on a Xeon W-2145, motivating an explicit post-copy read
  before timing a warm case.

For measured triangular setup choices, see the
[M1 policy report](2026-10-29_m1_policy.md),
[caller comparisons](2026-10-30_m1_trsm_callers.md) and
[first-use report](2026-10-30_m1_choice_latency.md).
