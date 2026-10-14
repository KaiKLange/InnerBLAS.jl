# GER matrix and vector layouts, Xeon W-2145

The Vectorized `ger!` loads and stores `A` by its own layout and loads `x`
by its own (`ger_layouts`, src/level2/ger_vectorized.jl), when all three
operands are strided with one element type. A unit-stride `A` therefore keeps
vector loads, stores, column groups and aligned heads with a strided or
reversed `x` or `y`; a strided `x` is loaded one element at a time, once per
group of columns. The arithmetic of every element is unchanged, so every
layout gives the bits of `Reference`.

## Method

`probe.jl` times `ger!` with the default algorithm and with `Reference` for
the four BLAS types, square orders 64, 256 and 1024 (`Reference` at 64 and
256 only), α = 1e-3, and four layouts of the vectors: both contiguous
(`dense`), `x` with stride 2 (`x2`), `y` with stride 2 (`y2`), and both with
stride −2 (`rev`). `A` is a contiguous matrix in every case. StableRNG seed
2026 supplies the inputs. Each case records the median of a 50-ms Chairmarks
sample in nanoseconds.

`base_*.tsv` are from commit `78778c0`, where the three operands share one
layout and a strided vector makes `A` load one element at a time;
`candidate_*.tsv` are from the source with independent layouts. Five rounds
alternate one baseline and one candidate process. Each process ran pinned to
core 2 with one thread, `JULIA_IMAGE_THREADS=1` package images, turbo off and
the performance governor, Julia 1.13.0. Short Julia commands, but no test
suite or package compilation, ran on other cores during some rounds. From the
root of a clone, with a worktree of `78778c0` at `base`:

```sh
export JULIA_LOAD_PATH="@:$PWD/bench:@stdlib" JULIA_IMAGE_THREADS=1
for r in 1 2 3 4 5; do
  taskset -c 2 julia --project=base doc/measurements/ger_split_layouts_skylake-avx512_20261014/probe.jl > base_$r.tsv
  taskset -c 2 julia --project=. doc/measurements/ger_split_layouts_skylake-avx512_20261014/probe.jl > candidate_$r.tsv
done
```

## Results

The ratio is the candidate median over the baseline median, each the median
of its five process medians, for the default algorithm. The range across
orders 64, 256 and 1024 is given; values below one favor the candidate. The
last column divides the candidate default by the candidate `Reference` at
orders 64 and 256.

| Type | Layout | Min | Median | Max | Default/Reference |
|---|---|---:|---:|---:|---:|
| Float32 | dense | 0.974 | 0.999 | 1.000 | 0.50–0.85 |
| Float32 | x2 | 0.083 | 0.152 | 0.171 | 0.07–0.09 |
| Float32 | y2 | 0.093 | 0.950 | 1.003 | 0.53–0.83 |
| Float32 | rev | 0.084 | 0.152 | 0.184 | 0.08–0.10 |
| Float64 | dense | 0.958 | 1.001 | 1.002 | 0.51–0.89 |
| Float64 | x2 | 0.056 | 0.149 | 0.201 | 0.06–0.06 |
| Float64 | y2 | 0.160 | 1.007 | 1.009 | 0.56–0.85 |
| Float64 | rev | 0.056 | 0.150 | 0.208 | 0.06–0.07 |
| ComplexF32 | dense | 0.987 | 0.993 | 1.009 | 0.12–0.14 |
| ComplexF32 | x2 | 0.103 | 0.113 | 0.142 | 0.24–0.27 |
| ComplexF32 | y2 | 0.210 | 0.215 | 0.533 | 0.12–0.13 |
| ComplexF32 | rev | 0.104 | 0.115 | 0.142 | 0.24–0.27 |
| ComplexF64 | dense | 0.997 | 1.008 | 1.013 | 0.23–0.31 |
| ComplexF64 | x2 | 0.080 | 0.091 | 0.194 | 0.33–0.37 |
| ComplexF64 | y2 | 0.266 | 0.355 | 0.611 | 0.24–0.31 |
| ComplexF64 | rev | 0.081 | 0.094 | 0.195 | 0.34–0.38 |

A strided or reversed `x` costs 4.8 to 18 times less than with the shared
layout, and the default is faster than `Reference` in every recorded case;
with the shared layout, the complex default with a strided `x` took 2.3 to 4.1
times as long as `Reference`. A strided `y` alone with a real type at orders
256 and 1024 was already near the contiguous time with the shared layout and
is unchanged. Contiguous calls are within 4% of the baseline, with medians
of 0.99 to 1.01. The x86 result does not establish the gain on other
targets.
