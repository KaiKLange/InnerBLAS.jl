# CI runtime observations recorded before 7 November 2026

The implementation plan previously recorded an exhausted CI allowance and
unfinished runs. This is historical context, not a statement of current account
usage. No new CI run was requested or inspected during the documentation review.

The October 26 weekly parameter sweep stopped after a runner shutdown signal.
Weekly run 40321224053 exceeded the 90-minute limit in three `structured` jobs.
Push run 40323361150 exceeded the limit in the four-thread products, structured,
enzyme and other groups. A startup failure that runs no jobs provides no
correctness evidence.

Local observations in that plan put the strided-view and widened TRSM forward
items near 20 minutes of compilation with two workers. Each ComplexF64 Fast
congruence rule item took about 20 minutes with seven workers. The recorded
explanation was compilation of the alternative routes used by those rules.
These observations did not specify a complete machine, runtime or source record.
They should guide profiling, not serve as reproducible runtime budgets.

The November 7 simplification work adds explicit test domains, bounded default
tile and guard grids, and separately selectable profile-allocation items. Its
[local validation](../../bench/results/2026-11-07_m1_simplification/README.md)
does not establish that every CI shard now fits its limit. Remaining CI work is
listed in the [implementation plan](../implementation_plan.md).

The workflow comments at `d47da93` also recorded an earlier runner memory
exhaustion while retaining an entire test group's compiled code in one process.
The current restartable worker policy bounds that retention; the comment did
not identify the failed run.

On November 21 the default suite ran on the Xeon W-2145 with six workers and
bounds checks: 782 items, 12,291,919 checks. The items that resolve
`Tuned()` or `tuned_profile` store a table profile first
(`pin_tuned_profiles!`) in place of the measurement: "Tuned: all BLAS types
and level 3 flags" took 19 s in place of 403 s, "Tuned: the bits of the
default call" 5 s in place of 180 s, and the quick-path items of `potrf!`
and `getrf!` 6 s and 5 s in place of 181 s and 172 s. The three items above
900 s (the widened compositions and pullbacks, 1123 s; the Enzyme rules of
several directions, 1071 s; the blocks of Fast TRSM, 982 s) are one item
per element type or part, of at most 716 s. The slowest items are then the
Enzyme rules of strided views (791 s), of the factorizations (765 s) and of
the structured triple chains (742 s). The speed of the CI runners is not
measured.
