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
