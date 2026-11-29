# First padded M1 image

All 1,974 public Level 3 cases passed the reference and warm zero-allocation
checks in an image built with one padding step. Of four fresh timing
processes on that binary, the third met the 5% calibration limit. The
observed drifts were 6.46%, 12.45%, 3.55% and 10.18%.

The unpadded and padded builds each yielded one qualified timing process.
Across the 1,974 matched cases, the median padded/unpadded minimum-time
ratio was 0.99994. The 10th and 90th percentiles were 0.99591 and 1.00219.
Those numbers describe the spread across cases in a single pair of
processes. Estimating placement limits still requires more distinct images
and qualified process repeats on each. [Unpadded records](../placement/README.md)

Both builds used the kernel sources of `3340f1f`, seed 1, native M1 code,
one image partition and the same virtual offsets for operands. Their source
module and native library hashes differ. The archived scripts reproduce
the padded source and all attempted process runs. From the checkout of
`e6662cf`, with the scripts at this report path, run the following.

```sh
python3 bench/results/2026-11-28_m1_compilation/placement-one/placement.py \
    "$(command -v julia)" 1 /private/tmp/m1-placement-one --source 6cdf41f
```

Run `python3 verify.py` here to verify the case grid, source-image
identities and process calibration. Run `python3 compare.py` to reproduce
the summary against the unpadded archive.
