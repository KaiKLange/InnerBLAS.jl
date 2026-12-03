# Measurement data and built theory of InnerBLAS.jl

This branch holds the data files of the measurement records of InnerBLAS.jl
(samples, tables, logs and environment listings) and the built theory,
`doc/theory/theory.pdf`. It holds nothing else, and it has no common
history with `main`. An installation of the package downloads `main` only.

The reports of the records, the scripts that produced and analyzed the data
and the environments of the runs are on `main` under `bench/results/`. A
data file has the same path here as it would have there, so the files of
`bench/results/<record>/` on the two branches together form the record.
The [index of the reports](https://github.com/KaiKLange/InnerBLAS.jl/blob/main/bench/results/README.md)
lists the records.

In a clone of `main`, `dev/records.sh fetch bench/results/<record>` writes
the data files of a record beside its report and scripts, where the scripts
expect them. `main` ignores these files. `dev/records.sh archive` adds the
data files of a new record to this branch. `bench/README.md` on `main`
describes both commands.

The sources of the theory are on `main` under `doc/theory/`.
`dev/records.sh theory` builds the PDF and adds it here in a commit whose
message names the revision of the sources.
