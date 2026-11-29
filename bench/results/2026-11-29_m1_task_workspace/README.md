# Apple M1 task workspace at the allocation threshold

For one caller of lower transposed ComplexF32 HERK, supplying the workspace reduced warm call time by 11–12% immediately below the task allocation threshold. At and above the threshold both forms took essentially the same time (supplied/automatic ratios 0.9995–1.0005). The qualified comparison covered two shapes, with calibration drift of 1.30%. In both shapes retaining scratch for the first time incurred a measurable memory cost.

| Call at the threshold | Elementary products | Bytes allocated on first automatic call | Bytes of task scratch retained |
|---|---:|---:|---:|
| Float64 GEMM, 64 × 64 × 64 | 262,144 | 98,688 | 66,686 |
| Float64 GEMM, 128 × 32 × 64 | 262,144 | 98,688 | 84,094 |
| ComplexF32 HERK, order 128, inner dimension 128 | 2,097,152 | 295,296 | 266,366 |
| ComplexF32 HERK, order 64, inner dimension 512 | 2,097,152 | 295,296 | 266,366 |

Every first-call measurement used three fresh tasks. An automatic call just below the boundary and a call with a supplied workspace allocated zero bytes. Every timed warm call passed the numerical and allocation checks. The Float64 GEMM timing session had 12.05% calibration drift, above the 5% limit. Its allocation counts remain reproducible. These sessions cover one calling task and a reused input. They do not establish how often a caller reuses retained scratch.

Use the native Apple M1 image of Julia 1.13.0 at the revision in `sessions.json`. Extract `experiments.tar.gz` at the repository root and run each recorded command with the bench environment. Run `python3 verify.py` in this directory to check the raw records and reproduce the warm timing ratios.
