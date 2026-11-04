"""Paired log-time ratios for three-pass screens and 30-block confirmations.

The unit of replication is a pass or adjacent A/B block, never a Chairmarks
sample. Intervals estimate the geometric mean ratio, conditional on the
machine session. They assume independent, approximately normal log ratios;
they do not cover systematic bias, timer quantization or multiple selection.
"""

import math
import statistics

# Two-sided 95% Student-t critical values, df = observations - 1.
# https://www.itl.nist.gov/div898/handbook/prc/section3/prc312.htm
T95 = {3: 4.302652729911275, 30: 2.045229642132703}


def ratio_interval(baseline, candidate):
    if len(baseline) != len(candidate) or len(baseline) not in T95:
        raise ValueError("expected 3 or 30 complete paired observations")
    if any(not math.isfinite(t) or t <= 0 for t in baseline + candidate):
        raise ValueError("paired times must be positive and finite")
    ratios = [b / a for a, b in zip(baseline, candidate)]
    logs = [math.log(r) for r in ratios]
    mean = statistics.mean(logs)
    spread = statistics.stdev(logs)
    half = T95[len(logs)] * spread / math.sqrt(len(logs))
    low, high = math.exp(mean - half), math.exp(mean + half)
    # A constant series cannot establish zero measurement uncertainty.
    direction = ("unresolved-spread" if spread == 0 else
                 "faster" if high < 1 else "slower" if low > 1 else "inconclusive")
    return dict(pairs=len(logs), ratio=math.exp(mean), ci95_low=low, ci95_high=high,
                direction=direction, log_sd=spread, ratio_median=statistics.median(ratios),
                ratio_min=min(ratios), ratio_max=max(ratios),
                baseline_median_seconds=statistics.median(baseline),
                candidate_median_seconds=statistics.median(candidate))
