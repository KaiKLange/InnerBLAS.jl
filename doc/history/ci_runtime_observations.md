# CI runtime observations

## October and November 2026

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

## Linux push run on 28 November 2026

The [CI run on `653cc82`](https://github.com/KaiKLange/InnerBLAS.jl/actions/runs/46147622059)
passed the products, compositions, contracts and Enzyme factorization jobs.
The generic-x86 runner received a shutdown signal during package precompilation.
GitHub reported loss of contact with the runner. That job produced no test result.

Three jobs reached their 90-minute limit. The counts below come from the completed
ReTestItems lines. Minutes are the sum of those item durations, excluding startup,
worker restarts and the interrupted item.

| Domain | Items finished | Minutes in finished items | Worker restarts |
| --- | ---: | ---: | ---: |
| Other | 153 of 453 | 71.6 | 9 |
| Structured | 55 of 99 | 67.2 | 3 |
| Enzyme | 35 of 77 | 70.8 | 6 |

The structured log also recorded failures in the lower POTRI product test.
Its expectations used the full block width for a one-row trailing block,
and a direct call used a whole-factorization query to size an independently
chosen block and preceding columns. Local revision `b178752` corrected the
fixture and its reference calculation. All 15,646 checks in the six POTRI
items passed on M1 with forced bounds checks.

The unfinished items have no duration from this run. The data establishes
which domains exceeded the limit. Choosing a new shard count also requires
an estimate for the unexecuted items and the repeated startup cost per runner.

## December 1 push

[Hosted Linux run on `55774b30`](https://github.com/KaiKLange/InnerBLAS.jl/actions/runs/46661824486)
completed all three structured and all three Enzyme shards within 90 minutes.
Other shards 3 and 4 timed out. The generic-x86 runner stopped during
precompilation and produced no arithmetic result.

The four other-domain logs contain 395 item durations in seconds. Reassigning
those names with the existing hash to six shards gives about 36, 43, 39,
30, 39 and 35 minutes of measured work. Five shards place 74 minutes on one
runner before startup, worker restarts or unfinished items. Six shards still
need a hosted run to establish their wall times.
