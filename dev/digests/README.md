# Arithmetic digests

`dev/hash_outputs.jl` writes one result per named case. Each result is a
SHA-256 of the output bits or the type and message of an exception. The
catalogue exercises selected Level 1, 2 and 3 kernels with explicit
reproducible algorithms, including those returned by `default_algorithm`.
The cross-machine comparison excludes `Fast` and `Tuned`.

## Creating a baseline

Use the same pinned source revision and committed benchmark manifest on each
machine. From the repository root, write the full catalogue to an external
directory or the ignored `doc/measurements/` directory. For example, on M1:

```sh
mkdir -p doc/measurements/digest-baselines
revision=$(git rev-parse --short=7 HEAD | cut -c1-7)
JULIA_IMAGE_THREADS=1 julia --startup-file=no --project=bench dev/hash_outputs.jl \
    --with-source "doc/measurements/digest-baselines/${revision}_apple-m1.tsv"
```

Use the first seven characters of the measured commit and the Julia
`Sys.CPU_NAME` in the filename. The writer records the full Git revision and
the working-tree fingerprint in the footer. It checks the source again before
publishing the completed file. The footer also records the case count and the
SHA-256 over the case lines in file order, each followed by a newline. A
baseline can be archived or transferred separately from the measured checkout.

The [Apple M1 baseline for revision `c415069`](../../bench/results/2026-11-28_m1_validation/README.md)
includes the complete TSV as a gzip archive and its checksum. It records the original revision ID. Use it to inspect historical results.
For the queue, generate fresh baselines at the exact public commit under
test. A [corresponding checkout](../../bench/results/revisions.md) has a
different Git ID and cannot pass a strict source-identity check against
the original file.

## Verifying a full run

Pass `--digest-reference-dir /path/to/baselines` to `dev/run_queue.py`.
The default directory is `dev/digests/`. The queue reads every
`<prefix>_*.tsv` in that directory, checks its source and footer, and
compares the case names and results. Different row orders are valid.
Verification requires at least one independent baseline, a nonempty grid,
unique names and complete agreement. The job in `status.json` records file
checksums, counts and up to 50 examples each of changed, missing and extra
cases. A missing baseline, invalid file or mismatch stops the queue.
On resume, an intact local digest can be compared again after supplying or
correcting a baseline.

## Comparing a subset

For an exploratory comparison, omit `--with-source` and pass a case-name
regular expression after the output path, such as `'^gemm'`. Disjoint
patterns can run in separate processes.
Compare case rows by name. For example, in Bash or Zsh:

```sh
export LC_ALL=C
join -a 1 -a 2 -e missing -o 0,1.2,2.2 -t$'\t' <(sort a.tsv) <(sort b.tsv) |
    awk -F'\t' '$1 != "all" && $2 != $3'
```

The listing includes differences and names present in only one file.
Filtered and older TSVs with a three-field footer remain suitable for these
comparisons. Generate a new full-grid file with source metadata for the queue.
