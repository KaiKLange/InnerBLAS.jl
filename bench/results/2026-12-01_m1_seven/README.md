# M1 follow-up measurements

## Numerical validation and compilation

On the native image of `54a375b6`, both arms passed the independent
oracle and allocated zero warm kernel bytes for all 634 cases. This includes
32 batch shapes with two simultaneous callers, 42 Float64 QR shapes, 368
strided triangular operations, 96 small symmetric or Hermitian products,
and 96 unchanged-precision cases. The QR grid spans 72–513 reflectors.
The validation used seed 9803. [Case counts and image identity](validation.json)

For the 16-by-16 Float64 weighted product, compiling the public method
signature in advance eliminated first-call JIT for native scalars. Integer
scalars still compiled their entry wrapper. Running the weighted copy or
the delegated GEMM on the actual workspace operand types left the
expensive compilation in the first public call. Running the resolved
weighted product before the public call moved most compilation into that
warm-up. Every second public call recorded zero compilation, and the warm
kernel allocated zero bytes. These ten diagnostic processes ran on battery
with Low Power Mode on. Their wall times are unsuitable for setting a
performance threshold. [Per-stage compiler counters and image identity](compilation-diagnostics.tar.gz)

One Float64 entry in the [experimental workload](weighted-image.patch.gz)
increased the native image from 483,915,968 to 484,457,776 bytes
(529 KiB, 0.112%) and the Julia cache by 1,627 bytes. In one fresh
process per scalar type the candidate recorded zero first-call compilation
for Float64 and some remaining compilation for Int64. Both scalar types
gave the exact diagonal product and allocated zero warm kernel bytes.
The image sizes are one build per configuration. The experiment uses SIMD
3.7.2 from the benchmark manifest. The weighted selection, contract, bound and allocation tests passed 9,331
assertions. The full image-reuse test passed with the benchmark manifest.
The AD test environment pins SIMD 3.8.0, so it cannot test reuse of this
3.7.2 image. The AC comparison measures both warm
throughput and cold latency before this entry is considered for the shipped
workload. [Image identities and diagnostic records](image-diagnostics.json)

## Reproduction

Use Julia 1.13.0, the repository's pinned benchmark environment and Python 3.11
or later. Build the native package image in a clean checkout of `54a375b6`.
Keep the study scripts and the output directory outside that checkout. The
runner accepts `--wait-for-power` to wait between sessions without keeping
the laptop awake. It checks AC power and Low Power Mode before, during and after each
process. Run from the clean checkout, with the absolute paths to the study
directory and the output directory in `study` and `output`.

```sh
export JULIA_CPU_TARGET=native JULIA_IMAGE_THREADS=1 JULIA_NUM_PRECOMPILE_TASKS=1
export OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1
julia --startup-file=no -t1 --project=bench -e 'using Pkg; Pkg.instantiate(); using InnerBLAS'
python3 "$study/run.py" "$(command -v julia)" "$output" cold batch qr tri small precision
python3 "$study/verify.py" "$output" > "$output/pairs.csv"
python3 "$study/verify.py" "$output" --cold > "$output/cold.csv"
python3 "$study/verify.py" "$output" --across-seeds > "$output/repeats.csv"
```

To reproduce the package-image experiment, set `candidate` to a new
checkout path and `candidate_depot` to a new depot path. Run from the same
clean baseline checkout with its depot first in `JULIA_DEPOT_PATH`.

```sh
git clone --no-hardlinks . "$candidate"
mkdir -p "$output"
gzip -dc "$study/weighted-image.patch.gz" > "$output/weighted-image.patch"
git -C "$candidate" apply "$output/weighted-image.patch"
mkdir -p "$candidate_depot"
JULIA_DEPOT_PATH="$candidate_depot:$JULIA_DEPOT_PATH" julia --startup-file=no -t1 \
    --project="$candidate/bench" -e 'using InnerBLAS'
python3 "$study/run.py" "$(command -v julia)" "$output" images --wait-for-power \
    --candidate "$candidate" --candidate-depot "$candidate_depot" --patch "$output/weighted-image.patch"
python3 "$study/verify.py" "$output/baseline" --cold > "$output/baseline.csv"
python3 "$study/verify.py" "$output/candidate" --cold > "$output/candidate.csv"
```

This comparison alternates images and scalar types in seeded order across
three repetitions. Its warm-call times use the median of eleven batches of
256 calls with identical operands. The first-call timer starts outside the
public call and includes its compilation.

For numerical and allocation validation alone, run the following commands
from the same checkout. They skip calibration and timing records.

```sh
julia --startup-file=no --project=bench -t2 "$study/pairs.jl" batch 9803 check
julia --startup-file=no --project=bench -t1 "$study/pairs.jl" qr,tri,small,precision 9803 check
```

## Comparisons

| Family | Baseline | Candidate | Independent numerical check |
| --- | --- | --- | --- |
| Float64 QR | Vectorized unblocked panel | Blocked QR with the same panel and sufficient workspace | Reconstruct the matrix and check the Gram matrix of the thin Q from the stored reflectors |
| Shared-matrix batch GEMV | Column-sized workspace | Batch workspace query | Dense matrix product, plus bitwise agreement between workspace sizes |
| Transposed triangular vector operations | Direct strided Fast call | Copy into aligned scratch, operate, copy back | One-thread BLAS and untouched entries of the parent vector |
| Small lower SYMM and HEMM | Checked Fast call without scratch | Fast with warm task-local scratch | Dense product using the indicated triangle |
| Unchanged precision | Explicit widened reference at the promoted precision | Native Fast | Dense reduction or product, including the initial output when its coefficient is nonzero |

Each timing case runs twelve adjacent pairs with six in each order and a
same-arm control after each pair. Each caller owns its arrays and workspace.
A two-caller sample synchronizes the workers before the batch and uses the
slower caller's mean kernel time. Kernels that overwrite an input restore it
before **each** call, outside the timer. The interval includes two clock reads.
For small calls the absolute time therefore includes clock overhead. The
small-product comparison excludes the initial growth of task scratch.

A ratio below one favors the candidate. The per-session CSV reports the
median of the twelve paired ratios and their third and tenth order statistics.
For independent continuous pairs those order statistics give a 96.1% interval
for the median. Repeated blocks share a process. Check the effect against the
same-arm controls and independent input seeds before interpreting a crossover.
The runner seeks two AC sessions per family and caller count within the
harness's 5% calibration-drift limit. The output keeps rejected sessions.

The cold-call experiment starts a new process for each stage, scalar type
and repetition. The Float64 matrices have order 16. The query and operand
setup precede the timer. Each record separates the elapsed and compilation
times of the selected warm-up, first public call and second public call.
The native-scalar precompile case prepares the method without executing the
weighted product. The other warm-ups execute the weighted copy, the delegated
GEMM, or the resolved weighted algorithm on the actual operand types. These
durations measure different work and do not add up to a decomposition of
the cold call.
