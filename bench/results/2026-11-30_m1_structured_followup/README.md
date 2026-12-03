# Apple M1 packing, symmetric products and strided triangular operations

The matrix studies compare public kernel calls on dense and padded operands. The triangular vector study compares a strided call with a copy into aligned workspace, including the cost of copying back. The stock sources are `ac48a369ebbe6626b8d69fe11a5f67a4ce6bc785`. TRMM uses the separately built narrow-diagonal candidate described below. All studies used native Julia 1.13.0 and one OpenBLAS thread.

## Padded Float32 TRMM

The cells give packed/unpacked time for left, lower, non-transposed multiplication on the narrow-diagonal candidate. Both arms agreed bit for bit before timing. The same experiments on [dense seven-column inputs](../2026-11-30_m1_product_followup/README.md) give useful points of comparison.

| Order | 6 RHS, 1 caller | 7 RHS, 1 caller | 8 RHS, 1 caller | 6 RHS, 2 callers | 7 RHS, 2 callers | 8 RHS, 2 callers |
|---|---|---|---|---|---|---|
| 88 | 0.890 | 0.984 | 0.933 | 0.893 | 0.980 | 0.929 |
| 112 | 0.683 | 0.816 | 0.772 | 0.683 | 0.819 | 0.784 |
| 136 | 0.920 | 1.019 | 0.969 | 0.918 | 1.016 | 0.970 |
| 176 | 0.722 | 0.852 | 0.817 | 0.722 | 0.851 | 0.820 |
| 208 | 0.752 | 0.890 | 0.855 | 0.754 | 0.890 | 0.854 |

With seven right-hand sides, packing saved 18% at order 112 for both caller counts. At 136 it cost about 2%. Six and eight right-hand sides favored packing at every tested order. Each caller count has one qualifying input seed.

## Real SYMV

At order 31 the ranges span the two output scales (zero and −0.3), dense and padded matrices, and qualifying seeds. A ratio below one favors the numerator. The case-level table retains separate results for each triangle, layout and scale.

| Type and callers | Triangle | OpenBLAS/Fast | Fused/default |
|---|---|---|---|
| Float32, two | L | 1.094–1.285 | 0.680–0.787 |
| Float32, two | U | 1.691–2.066 | 0.892–1.005 |
| Float64, one | L | 0.622–0.669 | 0.658–0.687 |
| Float64, one | U | 0.934–1.085 | 0.601–0.643 |

For lower Float64 at order 31, OpenBLAS took 62–67% of the Fast time. The fused kernel also beat the explicit default on both triangles. The lower Float32 comparison went the other way with two callers across both layouts and output scales.

## Aligned copies for transposed TRMV and TRSV

Each cell is the range of copy/Fast time ratios at stride two over the two triangles, the available transpose flags, and qualifying input seeds. The [full comparisons](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-30_m1_structured_followup/comparisons.csv) also include stride five. Both arms receive workspace. The copy arm aligns a contiguous vector in that workspace and copies the answer back. Each matrix has unit diagonal and small off-diagonal entries. Before timing, the study checks each updated vector against OpenBLAS and verifies the unused parent entries.

| Type | Order | TRMV | TRSV |
|---|---|---|---|
| Float32 | 47 | 0.995–1.014 | 1.122–1.134 |
| Float32 | 95 | 0.997–1.006 | 0.874–0.879 |
| Float32 | 193 | 0.984–0.986 | 0.626–0.791 |
| Float32 | 511 | 0.494–0.523 | 0.671–0.701 |
| Float64 | 47 | 1.007–1.019 | 0.994–1.045 |
| Float64 | 95 | 0.985–1.000 | 0.853–0.876 |
| Float64 | 193 | 0.805–0.807 | 0.829–0.901 |
| Float64 | 511 | 0.756–0.794 | 0.797–0.823 |
| ComplexF32 | 47 | 0.966–0.987 | 1.019–1.051 |
| ComplexF32 | 95 | 0.977–0.993 | 0.887–0.907 |
| ComplexF32 | 193 | 0.983–0.999 | 0.562–0.640 |
| ComplexF32 | 511 | 0.937–0.991 | 0.449–0.514 |
| ComplexF64 | 47 | 0.979–0.999 | 1.091–1.132 |
| ComplexF64 | 95 | 0.998–1.008 | 0.921–0.958 |
| ComplexF64 | 193 | 1.297–1.320 | 0.713–0.777 |
| ComplexF64 | 511 | 1.336–1.348 | 0.661–0.711 |

At stride two the aligned solve is faster from order 95 in every type tested. The multiply behaves differently. At 511 the copy roughly halved Float32 multiplication time and added 34–35% to ComplexF64 multiplication time. A single order cutoff for both operations would lose that distinction.

## NEON GEMM thresholds

The following held-out cases compare a candidate with the shipped NEON profile. NN uses both operands as stored, TN transposes the first, and TT transposes both. The short-inner-dimension Float32 TN probes include two competing cutoff rules. The four thresholds in each rule are minimum rows along the tile, columns across it, inner dimension, and product count. The other fields of the shipped profile are identical.

| Study | Candidate | Dimensions m × n × k | Dense | Padded |
|---|---|---|---|---|
| f32nn | 0, 0, 0, 56623104 | 193 × 147 × 259 | 0.894 | 0.922 |
| f32tn | 96, 12, 16, 110592 | 129 × 24 × 79 | 0.908–0.910 | 0.922–0.929 |
| f32tn | 96, 12, 16, 110592 | 511 × 509 × 11 | 1.447 | 1.450–1.454 |
| f32narrow | 128, 24, 0, 0 | 511 × 509 × 11 | 0.993–1.000 | 1.002–1.006 |
| f64nn | 0, 0, 0, 56623104 | 95 × 159 × 139 | 0.994 | 0.995 |
| f64nn | 0, 0, 0, 56623104 | 95 × 161 × 139 | 0.903 | 0.882 |
| f64nn | 0, 0, 0, 56623104 | 127 × 161 × 129 | 0.895 | 0.925 |
| c32tn | 32, 24, 96, 64000 | 33 × 25 × 97 | 1.350 | 1.357 |
| c32tt | 48, 24, 64, 0 | 25 × 49 × 65 | 1.258 | 1.264 |

For the two-caller Float64 NN case, changing the column count from 159 to 161 exposed an advantage on both layouts. The Float32 TN rule that helped at 129 × 24 × 79 cost about 45% at 511 × 509 × 11. Both narrower complex rules still regressed at a held-out shape. These comparisons support further experiments on individual routes. The shipped profile retains its current thresholds.

## Qualification and reproduction

20 of 34 processes qualified on power and calibration. Absolute times in microseconds, every ratio, both interval endpoints and the timing floor are in [comparisons.csv](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-30_m1_structured_followup/comparisons.csv). The floor is the shortest timed batch divided by the measured clock threshold. Ratios and absolute times from disturbed sessions are retained for diagnosis.

| Study | Callers | Qualified seeds | Other seeds (drift) |
|---|---|---|---|
| ComplexF32 | 1 | 6318 | 6211 (9.0%) |
| ComplexF64 | 1 | 6211 | 6318 (8.4%) |
| Float32 | 1 | 6211 | 6318 (13.5%) |
| Float64 | 1 | 6211, 6318 | none |
| c32tn | 1 | 6318 | 6211 (14.5%) |
| c32tt | 1 | 6318 | 6211 (6.9%) |
| f32narrow | 1 | 6211, 6318 | none |
| f32nn | 1 | 6318 | 6211 (6.3%) |
| f32tn | 1 | 6211, 6318 | none |
| f64nn | 2 | 6318 | 6211 (6.6%) |
| symv32 | 2 | 6318 | 6211 (6.9%) |
| symv32fused | 2 | 6425 | 6211 (26.0%), 6318 (14.2%) |
| symv64 | 1 | 6425 | 6211 (5.4%), 6318 (5.3%) |
| symv64fused | 1 | 6211, 6318 | none |
| trmm | 1 | 6318 | 6211 (10.8%) |
| trmm | 2 | 6318 | 6211 (6.6%) |

Each Julia process used a full calibration before and after timing. Qualification requires AC power, Low Power Mode off and at most 5% drift. Every paired matrix case used 30 adjacent pairs, 15 in each order, and six rounds per arm. The slower simultaneous caller determines each round. A control times the first case's first arm in both positions. Intervals in the matrix rows are 95% Student intervals on the 30 log ratios within a process. In the copy experiment the two endpoints are the smallest and largest of three within-pass median ratios. Preflight and warmed allocation checks ran outside timing. The copy runs recorded the revision, target, image partition count and manifest. Only the paired matrix runs also recorded the native binary digest.

Extract the archived records and verify from the repository root with Python 3.11 or later. The verifier requires the raw power samples, complete before/after calibration, balanced orders, the expected grid and successful numerical and allocation checks.

```sh
mkdir -p "$work/records"
tar xzf "$study/records.tar.gz" -C "$work/records"
python3 -B "$study/verify.py" "$work/records" | diff "$study/comparisons.csv" -
```

To repeat the measurements, use a clean checkout of the recorded revision and set `study` to this report's directory outside that checkout. Instantiate its bench project. Build the stock and patched TRMM package images as in the [candidate build instructions](../2026-11-30_m1_product_followup/README.md#reproduction), using `ac48a369` for the archived sources. Keep the compiled depot and Julia environment for the run. Run the following from the clean checkout.

```sh
python3 -B "$study/run.py" "$(command -v julia)" "$work/candidate" "$work/depot" "$work/new-records"
python3 -B "$study/verify.py" --rebuilt-images "$work/new-records" > "$work/new-comparisons.csv"
```

The runner tries two input seeds per family, then up to two more seeds for families with no qualifying process. Each process has its own power log and sleep assertion. A two-caller OpenBLAS comparison also calibrates one caller for the library's threading check. The experiments describe warm calls on this M1, these input distributions and these package images.
