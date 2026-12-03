# M1 Cholesky panels and rectangular LU

The four-column Cholesky panel at lower Float32 order 31 took about half the default time. At order 65 it took about a quarter longer. Both results held with one or two callers and padded storage. A tall Float64 LU study placed the public Fast/Reference crossover between 13 and 15 columns on these inputs.

## Float32 Cholesky

Each ratio divides four-column panel time by default panel time in three shuffled passes. For concurrent callers, each pass uses the median time of the slowest caller. Every row passed the numerical check and allocated zero bytes. These sessions used revision `af7a21f`, native Julia 1.13.0 and one BLAS thread on an Apple M1.

| Triangle | Storage | Callers | Order 31 | Order 65 | Order 511 | Drift |
|---|---|---:|---:|---:|---:|---:|
| Lower | Padded | 1 | 0.492 | 1.260 | 1.015 | 1.89% |
| Lower | Padded | 2 | 0.529 | 1.283 | 1.009 | 3.22% |
| Lower | Dense | 2 | 0.462 | 1.270 | 1.008 | 1.42% |
| Upper | Padded | 1 | 1.011 | 1.155 | 1.004 | 1.87% |
| Upper | Padded | 2 | 0.996 | 1.132 | 1.007 | 1.73% |

The upper triangle showed little difference at 31. At 511 the times of both variants were close across all five sessions. [Ratios for every measured order](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-28_m1_panels/paired-ratios.csv)

The two-caller ComplexF32 follow-up covers both triangles with padded storage at six orders. [Measurements and calibration](two-callers/README.md)

## Tall Float64 LU

For a matrix with five more rows than columns, public Fast/Reference time ratios on dense arrays were 1.168, 1.009, 0.960, 0.836 and 0.649 at 9, 13, 15, 17 and 25 columns. With three extra rows in the leading dimension they were 1.161, 1.009, 0.954, 0.827 and 0.656. Calibration drift was 3.85%. Pivot arrays and factor bits agreed, factor reconstruction passed, and calls allocated zero bytes. This run covers one family of tall inputs at one seed. [Session checks](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-28_m1_panels/session-checks.csv)

## Qualification and reproduction

The triangular-solve block, pivot-group and inverse-cutoff probes passed their numerical and allocation checks. Calibration drift exceeded 5% in each session. Their raw records are available for checking arithmetic and planning repeats. Only the five Cholesky sessions and the LU session contribute ratios here.

To reproduce, check out `af7a21f`, extract the scripts at the repository root, use the benchmark manifest with one native image partition, and run each session's command with Julia 1.13.0, replacing `REPO` with the checkout path. Each raw TOML includes pass order, layouts or flags, and calibration. Run `python3 verify.py` in this directory to check the archive and the ratios. [Commands](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-28_m1_panels/sessions.json) · [Inputs](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-28_m1_panels/experiments.tar.gz) · [Raw records](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-28_m1_panels/records.tar.gz)
