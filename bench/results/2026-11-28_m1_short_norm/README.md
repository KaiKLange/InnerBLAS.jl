# Short Euclidean norms and lower triangular vectors on Apple M1

A scalar candidate for Float64 NRM2 took less time than Fast at lengths 2–16 on dense vectors and contiguous views, and at lengths 1–16 on stride-two views. Both calls include public input validation. The median ratio across the 16 lengths was 0.816 for dense vectors, 0.791 for contiguous views and 0.656 for stride-two views. Each timed interval contained 128 calls with consumed results.

| Storage type | Dense | Contiguous view | Stride-two view | Calibration drift |
|---|---:|---:|---:|---:|
| Float64 | 0.816 | 0.791 | 0.656 | 2.79% |
| ComplexF32 | 1.293 | 1.236 | 1.126 | 4.12% |
| ComplexF64 | 0.916 | 0.866 | 0.731 | 1.55% |

The ratios divide candidate time by Fast time. The ComplexF32 candidate lost at 15 of the 16 dense lengths. ComplexF64 depended on length and layout. Float32 passed numerical and allocation checks, but its 5.30% drift exceeded the timing limit. Each storage type used a separate process. The candidate uses the public norm checks in an experimental wrapper. [Per-case ratios](paired-ratios.csv)

## Scalar rounding bound

For a real vector of length at most 16 there are at most 16 real components. For a complex vector there are at most 32. Let `q` be this component count. The candidate checks the magnitude of each nonzero component against the two middle-bin thresholds of the production scaled norm. If a component falls outside that interval, including an infinity or NaN, it restarts the existing scaled kernel on the original vector.

In the middle bin the smallest accepted square is normal. In Float32 and Float64, 32 times the largest accepted square, multiplied by `(1+u)^32` for unit roundoff `u`, is less than the largest finite number. The experiment checks both inequalities with exact rational arithmetic. Each FMA therefore rounds a sum of nonnegative terms once in the relative-error regime. For an exact positive sum of squares `S`, the computed sum lies between `(1-u)^q S` and `(1+u)^q S`. A square root halves the exponents, and its final rounding adds one factor. Thus `γ(q+1) = (q+1)u / (1-(q+1)u)` bounds the relative error of the returned norm. All-zero inputs return zero exactly. The current Fast depth query bounds `q+1` for every nonempty length in this study. The fallback retains the existing scaled-kernel bound.

The checks use exact rational sums of squares. They square both sides of the proposed norm interval to avoid rounding a reference square root. They cover the endpoints of both bins, their neighbors, zeros, subnormals, infinities, NaNs and every length. The timing rows use ordinary finite inputs. A timing comparison at extreme scales and an independent Float32 session remain open.

## Workspace copies with a lower triangle

The Float32 session used a transposed lower triangle, orders 47–511 and strides two and five. Copying a stride-two vector into aligned workspace, solving and copying it back took 1.172 times the existing TRSV path at order 47, 0.860 times at 95 and 0.696 times at 511. For TRMV the corresponding ratios were 1.017, 0.994 and 0.495. All calls passed the OpenBLAS numerical and unused-storage checks and allocated zero bytes. The comparison includes both copies. Calibration drift was 2.79%. This session used inputs scaled by 256. Its cutoffs need independent confirmation at other scales.

## Reproduction

The records use revision `9702a9a`, native Julia 1.13.0, one image partition and one library thread. Extract the input scripts at the repository root and run the command for each session with the benchmark manifest, replacing `REPO` with the checkout. Run `python3 verify.py` from this directory to verify the hashes, source, calibration and ratios. [Commands](sessions.json) · [Experiments](experiments.tar.gz) · [Raw records](records.tar.gz) · [Session checks](session-checks.csv)
