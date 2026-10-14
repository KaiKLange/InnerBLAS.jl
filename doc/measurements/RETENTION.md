# Measurement retention and release size

Measurement evidence supports numerical contracts and performance choices.
Keep a readable report, the exact scripts and patches, input seeds, algorithm
parameters, environment limits, and raw results needed to recompute every
reported comparison. Negative results and disturbed controls are evidence too.
Do not remove them merely because a candidate is not adopted.

For each new experiment, retain the smallest complete evidence set. Avoid
copies of unchanged source trees, executable package images, full compiler
object graphs, and repeated console dumps when a structured result already
contains the same information. Keep source hashes and explicit unknown values.
Compact diagnostic tables may remain in reports; do not replace raw timing
samples with summary statistics alone. Remove personal paths and hostnames
before adding records.

## Release policy

Bulk raw evidence should live in a separately versioned evidence archive for a
registered release. Keep the measurement index, readable reports, reproduction
scripts, and a manifest in the package tree. The manifest must give each moved
file's original relative path, uncompressed byte count and SHA-256, plus the
archive's immutable identifier, retrieval location and SHA-256. Reports must
explain how to retrieve and verify their inputs. Normal package use and tests
must not download evidence or depend on that archive.

A migration is complete only when all report links resolve, archive retrieval
and checksums pass from a clean directory, and the package's tests still run
without the bulk evidence. Preserve the original data until those checks pass.
Do not rewrite Git history as part of this migration. No archive destination
is configured yet, and existing evidence remains tracked.

Use `python3 dev/archive_budget.py REVISION` to record the committed blob totals
and a streamed level-6 gzip archive before each release. Set a review target of
10 MiB for the compressed package source; exceeding it requires an explicit
size disposition in the release report. This target is a project policy, not
a registry limit. Also measure the actual downloaded and unpacked package for
the intended distribution method. Do not treat a local `git archive` result or
an `export-ignore` rule as proof of a smaller registered package.

The [current inventory](archive_budget_20261014/README.md) exceeds the review
target. DOC-12 remains open for archive migration and distribution validation;
the retention rules and reproducible size inventory are implemented.
