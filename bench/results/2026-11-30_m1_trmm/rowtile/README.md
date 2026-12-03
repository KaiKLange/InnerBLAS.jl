# Two eight-lane vectors in the rectangular update

At order 512, changing the rectangular tile from one 16-lane vector to two eight-lane vectors took 0.981–1.005 times the full Fast call time in four M1 processes. Only the second dense session passed calibration. Its paired estimate was 0.981 (95% interval 0.968–0.995). All three other intervals included equal time. The same candidate took 0.963–0.979 times Fast at 257 × 131 and 0.976–0.992 at 511 × 257. These results support a small shape-dependent effect.

Both tiles cover the same 16 packed rows and six columns. The diagonal, packing strides and FMA order stay the same. All 1,200 timed arms passed numerical and warm-allocation checks, and an independent check passed 520 full-output reference comparisons. [Paired estimates](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-30_m1_trmm/rowtile/comparisons.csv) and [candidate patch](candidate.patch).
