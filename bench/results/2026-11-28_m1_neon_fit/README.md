# Float32 packing thresholds for the NEON profile on Apple M1

Raising the normal-left GEMM work threshold from 7,077,888 to 56,623,104
products kept 13 additional held-out shapes on the unpacked path. Unpacked
was faster at all 13. The geometric mean of the selected time ratios to the
shipped choice on those shapes was 0.9115.

The transposed-left candidate changed 24 held-out choices. It improved 17,
with a geometric mean time ratio of 0.9232 over the 24, but it took 1.551
times the shipped time at 512×512×12. That candidate requires the inner
dimension to be at least 16 before packing. The lost cases with large output
matrices and short inner dimensions matter when deciding whether to adopt it.

| Family | Shipped minimum (rows, columns, depth, work) | Fitted minimum | Held-out log regret, shipped | Held-out log regret, fitted |
|---|---|---|---:|---:|
| Normal left operand | (0, 0, 0, 7077888) | (0, 0, 0, 56623104) | 1.27 | 0.06 |
| Transposed left operand with normal right operand | (128, 32, 0, 0) | (96, 12, 16, 110592) | 9.33 | 7.41 |

A narrower change lowers only the minimum number of output columns in the
transposed-left rule, from 32 to 24. It changed ten training decisions and
three held-out decisions. All 13 took less time under the alternative. These
counts come from the original fit file and do not establish a general speedup.
The prospective comparison includes short inner dimensions and shapes on
both sides of 24 columns.

The fit used 294 training shapes and 146 held-out shapes per listed family.
Log regret sums the natural logarithm of selected time divided by the faster
time at each shape. The raw file covers 2,041 shape and stride cases. Each
case reports the least time for each path over seven alternating rounds.
This fit measures forced kernel paths and supplies candidate thresholds.
Independent calibrated public-call trials on new dimensions provide the
evidence for a change to the shipped profile.

Use native Julia 1.13.0 at revision 76a9a5c on an Apple M1. With one image
partition and one Julia and BLAS thread, run the following from the root.

```sh
julia --startup-file=no --compiled-modules=existing --project=bench -t1 bench/fit_thresholds.jl Float32 --profile=neon --out=thresholds-Float32.tsv
```

Pass `--from=thresholds-Float32.tsv` instead of `--out` to refit the file
without timing. The file header identifies the kernel and fitting sources,
tile, machine and settings. Run `python3 verify.py` in this directory to
verify its checksum and reproduce the held-out results in the table.
