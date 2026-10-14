# Realignment unit of the real dot, Xeon W-2145

The real `dot` loads misaligned operands of `REALIGN_BYTES` and more
realigned (`Realigned`, src/simd/realigned.jl). It realigns to
`realign_unit(Val(W), T)`, the vector size or 64 bytes if smaller, and
compiles one loop per nonzero lane offset within that unit. The default
widths have 64-byte vectors and are unchanged; an explicit width with wider
vectors compiles `64 ÷ sizeof(T) - 1` loops instead of `W - 1`, and an
operand whose offset is a multiple of 64 bytes takes the plain loads. The
lanes of every vector, and so the bits, are those of unaligned loads.

## Method

`probe.jl` calls `dotu` with `Vectorized{32,2}` for Float64 (256-byte
vectors) and `Vectorized{64,2}` for Float32 on operands of
`4 REALIGN_BYTES`, StableRNG seed 953. It times the first call, at a lane
offset of one (`@timed`: elapsed and compilation seconds, allocated bytes),
then the median of a 20-ms Chairmarks sample at every lane offset from 0 to
`W - 1`. `base_*.tsv` are from commit `78778c0`, which realigns to the vector
size; `candidate_*.tsv` from the source with `realign_unit`. Three rounds
alternate one baseline and one candidate process, pinned to core 2 with one
thread, `JULIA_IMAGE_THREADS=1`, turbo off and the performance governor,
Julia 1.13.0. From the root of a clone, with a worktree of `78778c0` at
`base`:

```sh
export JULIA_LOAD_PATH="@:$PWD/bench:@stdlib" JULIA_IMAGE_THREADS=1
for r in 1 2 3; do
  taskset -c 2 julia --project=base doc/measurements/dot_realign_unit_skylake-avx512_20261014/probe.jl > base_$r.tsv
  taskset -c 2 julia --project=. doc/measurements/dot_realign_unit_skylake-avx512_20261014/probe.jl > candidate_$r.tsv
done
```

## Results

| Type, width | Variant | First call (s) | Allocated (MB) |
|---|---|---:|---:|
| Float64, W = 32 | baseline | 1.02–1.03 | 75.4 |
| Float64, W = 32 | candidate | 0.34–0.35 | 24.6 |
| Float32, W = 64 | baseline | 1.90–1.92 | 144.1 |
| Float32, W = 64 | candidate | 0.53–0.54 | 41.7 |

The first call, almost all compilation, takes 0.28 to 0.34 of the
baseline time and allocates 0.29 to 0.33 of its bytes. The ratio of the
candidate to the baseline median time is 0.950–0.992 (median 0.968) at the
31 nonzero Float64 offsets and 0.972–1.003 (median 0.990) at the 63 nonzero
Float32 offsets, and 1.000 and 1.005 for aligned operands: offsets that are
multiples of 64 bytes take the plain loads, which cross no cache line, and
the others are at least as fast.
