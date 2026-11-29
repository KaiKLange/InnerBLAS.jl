# Unpadded M1 image for the code-placement study

The same native image ran all 1,974 Level 3 cases in two fresh processes.
Before timing, a separate process compared each public kernel with its
reference algorithm on the seeded operands and checked that its warmed
call allocated zero bytes. All seven orders from 2 through 128 and all
four BLAS types passed.

The first timing process had 14.50% calibration drift. The second met
the 5% limit at 3.63%. This yields one calibrated process on the unpadded
image. Estimating the effect of placement requires independent padded
images and repeated qualified processes per image.

The 483,722,848-byte native image used one partition. The record archive
contains its SHA-256, validation, both complete timing CSVs and their
before/after calibration. Every timing process verified its loaded image
path. The slab fixes virtual operand offsets relative to a 2 MiB boundary.
macOS core assignment and physical page placement were unobserved.

## Reproduction

From revision `3340f1f`, use Julia 1.13.0, an instantiated benchmark
environment, and the three scripts in this report. Set one Julia image
thread and one BLAS thread. Run the following command with the report
copied to its path in the checkout. The script builds in a temporary
checkout and prepends a temporary Julia depot.

```sh
python3 bench/results/2026-11-28_m1_compilation/placement/placement.py \
    "$(command -v julia)" 0 /private/tmp/m1-placement-output
```

Run `python3 verify.py` in this report directory to verify the raw hashes,
case coverage, image identity and both calibration drifts.
