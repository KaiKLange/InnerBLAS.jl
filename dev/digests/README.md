# Arithmetic digests

Each file here holds the output of `dev/hash_outputs.jl` for one commit on one
CPU: one line per case with its name and the SHA-256 of its output bits, and a
last line with the hash of all lines and the number of cases. Matching files
check cross-machine reproducibility for the explicit algorithms in the grid,
including those returned by `default_algorithm`. The grid covers selected
Level 1, Level 2 and Level 3 kernels.
Omitting the algorithm selects `Fast()`, which permits reassociation.

## File names

`<commit>_<cpu>.tsv`, where `<commit>` is the first seven characters of the
commit hash of the measured tree and `<cpu>` is `Sys.CPU_NAME` of the Julia
process that wrote it, for example `4c7bbc7_skylake-avx512.tsv` and
`4c7bbc7_apple-m1.tsv`. Generate each baseline on a clean checkout of the source revision using its
committed `bench/Manifest.toml`. If you commit the resulting file, its name
still identifies the earlier revision used to compute it.

## Writing a file

From the repository root, with the package image of one partition:

    JULIA_IMAGE_THREADS=1 julia --project=bench dev/hash_outputs.jl \
        dev/digests/<commit>_<cpu>.tsv

The run takes about 30 minutes on one core of a Xeon W-2145, half of it in
`trsm!`, and needs no calibration. Patterns split it across processes
(`'^gemm' '^trsm'`); then concatenate the case lines of the parts, which the
comparison reads by name.

## Comparing machines

Compare two files by case name, not by line or by the final digest, which
depends on the selected cases:

    join -a 1 -a 2 -e missing -o 0,1.2,2.2 -t$'\t' <(sort a.tsv) <(sort b.tsv) | awk -F'\t' '$1 != "all" && $2 != $3'

prints changed cases and cases present in only one file. `dev/run_queue.py` (phase `digests`)
writes the file of the host and compares it with every file here of the same
commit. The queue compares shared case names. Check the expected case counts
and missing names separately before claiming complete coverage. The grid
exercises explicit reproducible algorithms and omits `Fast` and `Tuned`.
A case whose call raised is recorded with its error, so an error on one
machine only is also a difference.
