# BySize thresholds with inlined tile stores, Xeon W-2145

This report describes the recorded sources and settings. See the
[measurement guide](../README.md) for scope and the
[implementation guide](../../implementation_plan.md) for current behavior.


Date: 2026-10-05. Source: b953d79 (the tile store inlined), with the
thresholds of `pack_thresholds` before the commit that adds this directory.
Julia 1.13.0 on an Intel Xeon W-2145 (Skylake-SP, AVX-512), pinned to core 6
with `taskset`. Another measurement ran on core 2 throughout, and test runs
used core 6 for part of the time, so single cases are noisy; the means over
hundreds of cases are what the choice below rests on.

## Purpose

The thresholds of `gemm_thresholds_skylake-avx512_20261005` were measured
while each tile called its store as a function, which cost about 30 ns per
tile. Inlined, the store cost about 11 ns, and the unpacked driver became up
to 2.8 times as fast at small `k`. The comparison of the harness with
OpenBLAS and MKL also showed `k = 1` with both operands transposed, which
that grid did not reach (its smallest `k` was 2), at 7 times the time of the
packed driver for a 4096 × 4096 `C`.

## Method

`validate.jl` is the script of the earlier record with a larger grid: `k`
of 1 and 2, one and two columns, and 256 and 1024 rows, which cover the
updates of small `k` and the long thin shapes of the harness suite; 6160
cases. `search.py` scores every combination of the grid's values for each
form by the mean, over all cases and types, of the time of the chosen
driver divided by that of the faster one, and scores the previous thresholds
on the same cases (`search.txt`). The commands, from the repository root:

```sh
D=doc/measurements/gemm_thresholds2_skylake-avx512_20261005
taskset -c 6 julia --project=bench $D/validate.jl > $D/validate.tsv
python3 $D/search.py $D/validate.tsv > $D/search.txt
```

## Result

| form | previous thresholds: mean | worst | best of the grid | mean | worst |
|---|---|---|---|---|---|
| a_columns | (64, 16, 16, 64^3): 1.014 | 1.92 | (32, 8, 8, 64^3) | 1.011 | 1.57 |
| a_rows | (16, 4, 8, 0): 1.042 | 2.81 | (16, 2, 0, 16^3) | 1.034 | 2.23 |
| both | (32, R W, 2, 0): 1.079 | 6.76 | (32, R W, 0, 0) | 1.019 | 3.44 |

Only `both` changes: it packs at every `k`. For the other two forms the
best combination gains less than 1% on the mean, within the noise of this
run, and they keep their thresholds. The worst cases of `both` that remain
are Float32 products with a `C` of 256 × 8 or 256 × 16, where packing is up
to 3.4 times as fast: the thresholds are minimums of each dimension, which
cannot state "many rows or many columns".
