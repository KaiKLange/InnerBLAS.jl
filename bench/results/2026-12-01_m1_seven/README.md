# Apple M1 weighted GEMM, QR and workspace comparisons

A workspace-backed Float64 weighted GEMM first call fell from 455 ms to
0.181 ms after adding its native signature to the image and removing repeated
validation. The QR, batched GEMV and triangular measurements identify
crossovers that depend on shape, operation or element type.

All paired kernel timings use Julia 1.13.0 on AC with Low Power Mode off,
a native Apple M1 package image and one BLAS thread. Each kernel comparison
has two independently seeded sessions within 5% full calibration drift.
Every caller passed the numerical oracle and allocated zero bytes in both
arms. Ratios are candidate time divided by baseline time. Timing controls
and the per-case intervals matter most where the ratios are close to one.
The separate fresh-process image probes record power and compare the same
source with each recorded candidate patch.
[Per-case comparisons](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-12-01_m1_seven/ac-comparisons.csv) · [Session qualification](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-12-01_m1_seven/ac-sessions.csv) · [Raw samples and power logs](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-12-01_m1_seven/ac-records.tar.gz)

The strided Enzyme tests cover a right-side lower SYMM with a constant
triangle and an upper POTRS with a constant Cholesky factor. Forward and
reverse mode each use two independent shadow directions. Dense products
or factor solves supply the oracle. The tests also check the untouched
parent storage and constant operands. All eleven assertions passed with
bounds checks enabled. [Regression tests](../../../test/enzyme_strided_tests.jl)

## First use of Float64 weighted GEMM

For `gemmw!('N','N',α,A,d,B,β,C,ws)` on 16-by-16 Float64 matrices, adding only one
entry to the package-image workload eliminated first-call compilation with
Float64 scalars. Int64 scalars still compiled their public wrapper. The
native image grew by 541,808 bytes (529 KiB, 0.112%) and the Julia cache
by 1,627 bytes, from one build of each image using the benchmark manifest
and SIMD 3.7.2. The following AC results use six fresh processes per image
and scalar type. Elapsed time excludes package loading and operand setup.

| Scalars | Baseline first call, median (range) | Workload-only first call, median (range) | Workload-only first-call compilation, median |
| --- | ---: | ---: | ---: |
| Float64 | 454 ms (450–501) | 0.24 ms (0.15–0.84) | 0 ms |
| Int64 | 457 ms (447–885) | 11.2 ms (10.7–13.0) | 11.0 ms |

In the baseline image, warming the weighted copy or the delegated GEMM alone
left 449–455 ms of median first-call time. Executing the resolved weighted
operation took about 442 ms and left 11.4 ms for the public call with either
scalar type. Precompiling the Float64 public signature took about 466 ms and
left 0.15 ms for Float64 scalars and 19.7 ms for Int64. These medians use
three independent fresh processes per stage and scalar type. Every second
public call compiled for zero seconds. Every warm allocation check returned
zero bytes, and the diagonal products were exact.

The shorter warm probe used 11 batches of 256 calls per process. The
median across processes was 331 ns for the baseline and 336 ns for the workload-only
image with either scalar type. One workload-only Int64 process returned a 530 ns
median. Its three independent repeat medians were 335–336 ns.

### Removing repeated validation

The longer warm comparison brackets each new-image process with two
baseline processes, or each baseline with two new-image processes. It
alternates those orders over eight seeded blocks. Each process times 21
batches per case using 4,096 calls at order 16 and 1,024 at order 32.
The ratio uses the middle process and the geometric mean of its two
neighbors. The last-to-first ratio measures same-image variation.

With only the image entry, the eight-block median at order 16 was 1.013
with Float64 scalars and 1.014 with Int64 scalars. The original Fast
method checked arrays, dimensions and workspace before calling the resolved
method, which repeated those checks. The single-pass implementation resolves
the schedule after checking dimensions and validates the workspace against
the caller's policy. This preserves the larger Fast minimum when mixed
operands select Reference. [Original warm comparisons](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-12-01_m1_seven/warm-images.csv)

In three new AC processes per scalar type, the single-pass image brought
the median first call from **455 ms to 0.181 ms** with Float64 scalars and
from **454 ms to 3.79 ms** with Int64 scalars. The Float64 calls had zero
first-call JIT. Int64 compilation took 3.58–3.71 ms. Warm medians were
327 ns for both scalar types at order 16, versus 331 ns for the baseline.
The native image grew from 483,915,968 to 484,438,400 bytes, or 510 KiB
(0.108%). [Measured source patch](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-12-01_m1_seven/checked-image.patch.gz) · [Image identity](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-12-01_m1_seven/checked-image.json)

The longer comparison of the single-pass image gave the following ratios.

| Order | Scalars | Median candidate/baseline | Range across eight blocks | Same-image range |
| ---: | --- | ---: | ---: | ---: |
| 16 | Float64 | 0.987 | 0.979–1.070 | 0.971–1.008 |
| 16 | Int64 | 0.987 | 0.984–1.036 | 0.999–1.011 |
| 32 | Float64 | 0.998 | 0.988–1.001 | 0.992–1.010 |
| 32 | Int64 | 1.000 | 0.989–1.009 | 0.979–1.007 |

With one validation pass, the median order-16 warm time fell by 1.3% for
both scalar types. One block was slower, and the order-32 medians were
within 0.2% of baseline. The shipped change is `e816ad43`. On its exact
source, 10,260 weighted-product assertions, 88 Enzyme assertions, and the
full package-image reuse test passed. The documentation build passed with
a size warning for the guide.

Each block used the same seeded dense inputs for both images. The measurements cover two small orders on this M1. [Single-pass warm comparisons](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-12-01_m1_seven/warm-checked.csv)

## Float64 QR

The schedule comparison uses the same vectorized panel in both arms.
`blocked_geqrf(Float64)` builds block reflectors and applies them to the
trailing matrix. `vectorized_geqrf(Float64)` uses the panel throughout.
The comparison includes the required workspace, reconstruction of the
input, orthogonality of the thin Q, and preservation of padding.

Every integer count from 69 through 164 was tested on square, 3:2 tall
and 2:3 wide matrices, dense and with three padding rows. For each shape,
the table gives the first count from which **both layouts and both seeds**
continued to meet the criterion through 164. Each ratio compares blocked
with unblocked time.

| Shape | Every ratio median below 1 | Every ratio median below 0.95 | Every within-session interval below 1 |
| --- | ---: | ---: | ---: |
| Square | 130 | 139 | 136 |
| Tall | 83 | 100 | 153 |
| Wide | 118 | 131 | 122 |

For the padded tall 228-by-152 case the two median ratios were 0.792 and
0.815, while the wider session interval reached 1.77. This single case sets
the late interval-based threshold for tall inputs. The separate sparse grid
extended to 513 reflectors. At 512, blocking took 0.574 times the unblocked
time on squares, 0.555 on tall matrices and 0.565 on wide matrices. Beyond
164 the grid covers selected orders.

The separate Fast comparison tests raising the remaining-panel cutoff from
64 to 80. At 65 reflectors the higher cutoff took 0.775–0.780 times the
stock time on squares, 0.915–0.919 on tall matrices and 0.824–0.825 on
wide matrices. On padded 80-reflector inputs it helped squares
(0.950–0.954) but slowed tall matrices (1.051–1.052). It also slowed the
padded tall 111-reflector case (1.032–1.035). The decision recurs after
each full panel, so changing it affects orders above 80. At 513 reflectors
the ratios spanned 0.999–1.001. The Fast block width also changes from 32
to 48 at 512 reflectors. These results support keeping 64 as the shared
cutoff and using `Fast(qr_crossover=80)` for workloads dominated by the
small square shapes that benefit.

## Shared-matrix batch GEMV

The two rectangles have effective dimensions 512 × 576 and 576 × 512.
Each caller used an independent matrix and batch. Both workspace sizes gave
identical output bits, satisfied the dense-product error bound and allocated
zero bytes. The table gives batch-query time divided by column-workspace time
at width 16. Ranges span both rectangles and both qualifying seeds.

| Element type and operation | One caller | Two callers |
| --- | ---: | ---: |
| Float32, normal | 1.446–1.479 | 1.431–1.469 |
| Float32, transpose | 0.768–0.782 | 0.778–0.786 |
| Float64, normal | 1.394–1.425 | 1.389–1.420 |
| Float64, transpose | 0.992–1.000 | 0.998–1.001 |
| ComplexF32 or ComplexF64, normal or adjoint | 0.998–1.002 | 0.999–1.002 |

At width four the queries supplied the same byte count. At width 16 a larger
buffer lets eligible GEMM calls use packing. The query covers all flags
and can reserve space even when the operation skips GEMM. ComplexF64 did
so throughout this grid. The raw records include the eligibility flag and
both workspace sizes for every case. On this M1, callers working with the
measured real, normal products can use column-sized scratch. The larger
buffer was worthwhile for the Float32 transpose on both caller counts.

The 19 initial batch sessions above the 5% calibration limit independently
preserved the direction of all three large effects. Across their 38 rectangle
observations per operation, normal Float32 ratios were 1.428–1.480, normal
Float64 ratios 1.363–1.433, and transposed Float32 ratios 0.762–0.787.
These runs support the direction of the effects. The table uses only the
qualified sessions for their magnitude.

## Transposed triangular operations on strided vectors

The first comparison used the public no-workspace call as the baseline.
Supplying scratch or explicitly copying into it took 0.477–0.698 times the
direct Float32 TRMV time at the sampled orders from 448 to 544. For Float64
at 160, 192, 193 and 224, the range was 0.759–0.929. For ComplexF64 at 95
and 193, the copy took 1.28–1.33 times the direct time. Both triangles,
strides +2, −2, +5 and −5, and complex transpose and adjoint were measured.

The second comparison separates the outer Fast copy from a copy already
available inside the selected vectorized TRMV kernel. It compares the public
call with and without workspace, then the forced copy with the public call
**with** workspace. Its strides are +2 and −5. The table shows where the
extra copy made a measurable difference.

| Operation | Evidence on the M1 |
| --- | --- |
| Float32 TRMV | At 255 the public workspace already helped. At 256 it performed like the direct call, while forcing the copy took 0.466–0.690 times the supplied-workspace time. The forced copy continued to win at 321, 383, 447 and 510. |
| Float64 TRMV | At 127 the public workspace already helped. At the sampled orders 143, 159, 175 and 192, forcing the copy took 0.718–0.905 times the supplied-workspace time. |
| Complex TRMV | The ComplexF32 vectorized path already benefited from workspace at 63–193. For ComplexF64, supplying scratch was slower at 63, 95 and 127, and forcing a copy was slower at 193 and 257. |
| TRSV | Against a supplied workspace, a forced copy was faster for every tested type and triangle at 87 and 94. At 47 it was slower for Float32, ComplexF32 and ComplexF64. The original four-stride comparison at 79 included near-ties for complex inputs. |

The public Fast copy cutoffs are 511 for Float32 TRMV, 193 for Float64 TRMV
and 95 for TRSV. The M1 evidence favors testing 256, 143 and 87 respectively
on a second CPU before changing those shared cutoffs. For Float64 TRMV,
143 is the first measured order above 127 in the supplied-workspace comparison.

## Small lower SYMM and HEMM

Warm task scratch paid for copying the structured operand in every measured
case where all three arrays selected every second row and column. Across 48
such cases, scratch took 0.077–0.364 times the direct kernel time. Both
independent seeds favored scratch, on both sides, for all four BLAS types.
This comparison excludes growing the task buffer on first use.

Dense rectangles had a different crossover. With a 32-by-32 structured
operand and seven right-hand sides or rows, right-side scratch took
1.37–1.43 times the direct time for ComplexF32 and 1.09–1.12 times for
ComplexF64. On the left at the same order, Float32 scratch took 0.60 times
the direct time. The 48-by-24 and 63-by-31 cases favored scratch on both
sides for every type. For a 16-by-16 dense right Float32 product, scratch
took 1.12 times the direct time. These measurements support caller-owned
workspace for repeated stepped products. A single cutoff based on the order
of the structured operand would slow some dense rectangles.

## Strided arithmetic at unchanged precision

The ratios below compare native Fast with the widened reference schedule
when both compute at the same precision. The vectors have strides +2 or −2.
ASUM and NRM2 each have one input type. AXPBY and the lower-triangle
matrix-vector products include both matching types and a narrower input
vector, with β = −0.25. In mixed ComplexF32 cases the input vector is
Float32. Each range spans both sizes, both strides and both qualifying seeds.

| Compute type | ASUM | NRM2 | AXPBY, matching | AXPBY, mixed | SYMV or HEMV, matching or mixed |
| --- | ---: | ---: | ---: | ---: | ---: |
| Float32 | 0.170–0.194 | 0.099–0.107 | 0.708–0.842 | 0.997–1.001 | 0.983–1.010 |
| Float64 | 0.154–0.179 | 0.135–0.144 | 0.708–1.006 | 0.999–1.015 | 0.995–1.020 |
| ComplexF32 | 0.077–0.154 | 0.066–0.071 | 0.709–0.996 | 0.997–1.003 | 0.989–1.018 |
| ComplexF64 | 0.097–0.169 | 0.105–0.111 | 0.731–0.998 | 0.998–1.001 | 0.997–1.005 |

The existing native reduction route also pays off on reversed inputs.
Mixed AXPBY and mixed matrix-vector products give little timing reason to
extend their dispatch. For matching-type AXPBY, these strided measurements
favor native execution in several cases. The earlier dense
[AXPBY comparison](../2026-12-01_m1_review/README.md#unchanged-precision-comparisons)
included slower cases. The two layouts need separate consideration.

## Measurement method

The clean numerical baseline was `54a375b6`. The original preflight at seed 9803
checked 634 cases. The AC study repeated the rectangular batch cases at both
caller counts and added 81 QR comparisons, 448 triangular comparisons and
576 consecutive-order QR cases. Each of the resulting **1,771 case and caller
combinations** has 12 paired samples in each of two qualified processes.
Each process uses six pairs in each order and a same-arm timing control after
every pair. Rows of the comparison CSV give the range of the two median
ratios, the outer endpoints of their within-process intervals, and the range
of their median controls. Each interval uses the third and tenth sorted
ratios. Its nominal coverage for the median of 12 independent continuous
observations is 96.1%. Measurements within a process can be correlated.
[Initial numerical preflight and image identity](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-12-01_m1_seven/validation.json)

Each caller owns its operands and workspace. Two-caller samples synchronize
the workers before a batch and use the slower caller's mean. Modified inputs
are restored outside the timer before every call. Small-call timings include
the clock reads. The paired kernels use dense products, one-thread BLAS,
factor reconstruction or vector-norm checks as appropriate. Every QR run
also checks orthogonality and padding, and triangular vector calls check
untouched parent entries. Timing qualification requires AC, Low Power Mode
off, power samples less than ten seconds apart, and at most 5% full
calibration drift. The cold and warm image probes check power separately and
use fresh processes. They do not supply host calibration measurements.

Earlier on-battery diagnostics isolate compiler work but give no AC timing
evidence. [Compiler records](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-12-01_m1_seven/compilation-diagnostics.tar.gz) · [Image metadata](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-12-01_m1_seven/image-diagnostics.json)

## Reproduction

Use Julia 1.13.0 on Apple M1, the pinned benchmark manifest and Python 3.11
or later. Set `study` to the absolute directory containing this report and
`output` to a new directory outside all source checkouts. Set `base` to a
clean checkout of `54a375b6`, and `julia_bin` to the Julia executable.
Use a separate first depot for each candidate and keep a populated dependency
depot on the search path. These commands run heavy processes serially.

```sh
export JULIA_CPU_TARGET=native JULIA_IMAGE_THREADS=1 JULIA_NUM_PRECOMPILE_TASKS=1
export OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1
mkdir -p "$output"
cd "$base"
"$julia_bin" --startup-file=no -t1 --project=bench -e 'using Pkg; Pkg.instantiate(); using InnerBLAS'
```

Set `candidate` to another checkout of the same revision and
`candidate_depot` to a fresh depot. Apply only the workload patch.

```sh
gzip -dc "$study/weighted-image.patch.gz" > "$output/weighted-image.patch"
git -C "$candidate" apply "$output/weighted-image.patch"
mkdir -p "$candidate_depot"
JULIA_DEPOT_PATH="$candidate_depot:$JULIA_DEPOT_PATH" "$julia_bin" --startup-file=no -t1 \
    --project="$candidate/bench" -e 'using InnerBLAS'
python3 "$study/run.py" "$julia_bin" "$output/qualified" images batch qr tri small precision cold \
    --wait-for-power --candidate "$candidate" --candidate-depot "$candidate_depot" --patch "$output/weighted-image.patch"
python3 "$study/run.py" "$julia_bin" "$output/image-repeat" images --wait-for-power \
    --candidate "$candidate" --candidate-depot "$candidate_depot" --patch "$output/weighted-image.patch"
```

If a family exhausts its initial seeds, the queue reports its missing count
after the other families finish. The supplementary runner warms the full
calibration once before recording its usual before-and-after pair. It fills
missing independent seeds and tests the additional QR and triangular cases.

```sh
python3 "$study/additional_repeats.py" "$study" "$base" "$output/qualified" "$output/settled" "$julia_bin"
python3 "$study/warm_images.py" "$study" "$base" "$candidate" "$candidate_depot" \
    "$output/weighted-image.patch" "$output/warm-images" "$julia_bin"
python3 "$study/additional_repeats.py" "$study" "$base" "$output/qualified" "$output/qr-window" "$julia_bin" --qr-window
```

For the candidate with one validation pass, set `checked` to a clean checkout
of `eb7339da` and `checked_depot` to a fresh depot. Its source, extensions
and benchmark manifest match the baseline before applying the patch.

```sh
gzip -dc "$study/checked-image.patch.gz" > "$output/checked-image.patch"
git -C "$checked" apply "$output/checked-image.patch"
mkdir -p "$checked_depot"
JULIA_DEPOT_PATH="$checked_depot:$JULIA_DEPOT_PATH" "$julia_bin" --startup-file=no -t1 \
    --project="$checked/bench" -e 'using InnerBLAS'
python3 "$study/run.py" "$julia_bin" "$output/checked/images" images --wait-for-power \
    --candidate "$checked" --candidate-depot "$checked_depot" --patch "$output/checked-image.patch"
python3 "$study/warm_images.py" "$study" "$base" "$checked" "$checked_depot" \
    "$output/checked-image.patch" "$output/checked/warm" "$julia_bin"
python3 "$study/export.py" "$output" "$output/summary"
```

To reproduce the four summary CSVs from the archived samples and power logs,
run the following commands. The verifier checks the source revision,
workload patch, script and image digests, power continuity, calibration,
timing order, seed coverage, warm allocations and numerical results.

```sh
mkdir -p "$output/archived"
tar -xzf "$study/ac-records.tar.gz" -C "$output/archived"
python3 "$study/export.py" "$output/archived" "$output/summary" --archived-images
for file in ac-sessions.csv ac-comparisons.csv warm-images.csv warm-checked.csv; do
    cmp "$study/$file" "$output/summary/$file"
done
```
