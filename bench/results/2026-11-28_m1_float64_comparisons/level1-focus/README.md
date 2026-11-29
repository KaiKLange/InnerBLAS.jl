# Float64 Level 1 on one M1 caller

For the 341 cases with a resolved timer and a qualified Fast/OpenBLAS pair,
the median of the individual Fast/OpenBLAS time ratios was 0.741. Each case
counts once, regardless of its size or elapsed time. The ratio describes
this grid on one M1. It does not predict the time of a caller's workload.

| Kernel | Resolved pairs | Median Fast/OpenBLAS time |
|---|---:|---:|
| dot | 51 | 0.726 |
| copy! | 51 | 0.858 |
| fill! | 51 | 0.534 |
| asum | 51 | 0.890 |
| iamax | 51 | 0.715 |
| nrm2 | 51 | 0.698 |
| axpy! | 8 | 0.865 |
| axpby! | 8 | 0.902 |
| scal! | 3 | 0.822 |
| swap! | 9 | 0.958 |
| rot! | 7 | 0.899 |

The library fill uses BLAS copy with a zero source stride. The grid covers
17 lengths from 0 through 65,536, each at unit stride, stride two and unit
stride with a one-element offset. All ten sessions passed their numerical
and allocation checks on all 561 cases. Four sessions met the calibration
limit. A comparison requires two qualified sessions from the same pass,
identical inputs, and a resolved timer in both. This left one Fast/OpenBLAS
pass. The recorded times and ratios are in `backend-pairs.csv`.

At revision `32161da`, run the following command with one BLAS thread and
one Julia image thread. The exact flags, source and per-session hashes are
in `sessions.json`. The archive retains the rejected sessions.

```sh
julia --startup-file=no --compiled-modules=existing --project=bench -t1 \
    bench/compare.jl level1_focus --eltypes=Float64 --callers=1 \
    --passes=2 --seconds=0.03 --rounds=20 --out=records
```

Run the parent directory's `verify.py` with this directory as its argument
to recheck source identity, calibration, numerical and allocation checks,
case matching, and every Fast/OpenBLAS ratio.
