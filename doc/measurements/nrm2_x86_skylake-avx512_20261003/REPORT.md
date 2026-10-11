# nrm2 on the Xeon W-2145: the M1 candidates

This report describes the recorded sources and settings. See the
[measurement guide](../README.md) for scope and the
[implementation guide](../../implementation_plan.md) for current behavior.


The scripts of `m1_open_items_20261002` (`nrm2_sequential.jl`,
`nrm2_short.jl`), run on 2026-10-03 on the Xeon W-2145 (AVX-512), Julia
1.13.0, one thread pinned to an idle core, against the same `f4b7052`
baseline exported with `git archive`, from a copy of the record directory
inside the repository tree. Time relative to `f4b7052`, lower is faster,
normal inputs of 16384 elements (`nrm2_sequential.csv`):

| Type | Recorded | Sequential, group 16 | Sequential, group 32 | Sequential, group 64 |
|---|---:|---:|---:|---:|
| Float64 | 1.00 | 1.30 | 1.48 | 1.48 |
| ComplexF64 | 1.00 | 1.27 | 1.41 | 1.43 |
| Float32 | 1.01 | 1.31 | 1.48 | 1.52 |
| ComplexF32 | 1.02 | 1.33 | 1.51 | 1.50 |

The measured kernel runs at the speed of `f4b7052` on this machine, and the
sequential prototype, which recovers the M1's 5 to 8%, takes 1.3 times the
time here: its serial extrema updates lengthen the dependency chain that
the tree keeps short. The current API exposes this schedule as
`Nrm2Sequential`; it is not the portable default. The small-input
cases take 0.14 to 0.16 of the time of `f4b7052` on every variant, the
gain of the classified groups.

Short strided norms, time relative to the recorded baseline kernel
(`nrm2_short.csv`, stride 2):

| Type, n | Full-width partial helper | Narrow short helper |
|---|---:|---:|
| Float64, 2 | 0.76 | 0.72 |
| Float64, 7 | 0.77 | 0.78 |
| ComplexF64, 1 | 0.80 | 0.77 |
| Float32, 7 | 0.85 | 0.77 |
| ComplexF32, 3 | 0.83 | 0.72 |

The narrow helper wins here as on the M1, so strided vectors of fewer than
`W` elements take `nrm2_short`. Its code for the real types holds a gather instruction, in
straight-line code rather than a loop; the bits are those of the full-width
vector.
