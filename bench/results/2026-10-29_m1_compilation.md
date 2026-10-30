# M1 compilation catalogue measurement, 2026-10-29

This compares the package image at `9bd2b10` (Before) with the
shared-catalogue configuration (After), which includes bounded Fast entry
coverage and prepares operands outside compiled calls. The After run measured
the shared-catalogue source that commit `56ae5b8` (parent `9bd2b10`) added
together with this report. The run recorded no commit or diff hash, so it is
not verified that the measured tree equals the source of `56ae5b8`. Both configurations use
the same numerical kernels.

| Measurement | Before | After |
|:--|--:|--:|
| Fresh package precompilation, seconds | 725.915 | 668.828 |
| Native image, bytes | 266,981,536 | 267,976,352 |
| Julia cache, bytes | 1,551,765 | 1,556,503 |
| Total regular cache files, bytes | 268,533,301 | 269,532,855 |
| Load in the process that requested precompilation, seconds | 3.958 | 4.005 |

The cache grows by 999,554 bytes (0.37%). The timings are single observations
on an M1, not a statistically established speedup or universal budget. The
load row is not a fresh-process startup measurement. Debug-symbol directories
are excluded from file sizes.

Both runs used Julia 1.13.0, SIMD 3.7.2, PrecompileTools 1.3.4, automatic bounds
checks, one image partition, a `1G` heap-size hint, and an empty leading
compile depot. Dependencies were already installed and available in later
depots. Heavy Julia processes ran serially. The second run could reuse the
first run's dependency caches; its leading depot held no InnerBLAS image.

To repeat the image measurement, instantiate this repository, choose an empty
scratch depot and put the installed dependency depot after it. Run the
following for each source revision with a different empty scratch depot:

```sh
JULIA_IMAGE_THREADS=1 JULIA_NUM_PRECOMPILE_TASKS=1 \
JULIA_DEPOT_PATH="$scratch_depot:$dependency_depot" \
julia +1.13 --startup-file=no --check-bounds=auto --heap-size-hint=1G \
  --project=. -e '
    t = @elapsed Base.compilecache(Base.identify_package("InnerBLAS"))
    println("precompile_seconds=", t)
    t = @elapsed (@eval using InnerBLAS)
    println("load_seconds=", t)
  '
```

The recorded runs used a temporary test environment pointing to this source,
with the package versions above. Match dependencies and code-generation
settings when comparing. Sum the regular `.ji` and native-library files under
`$scratch_depot/compiled/v1.13/InnerBLAS`; do not count the `.dSYM` directory.
For repeated fresh-process loading, first-use probes and explicit limits,
use `bench/budget.jl`. Its default limits are disabled; select limits from
repeated comparable records on the intended target.

Validation used Julia 1.13 with automatic bounds checks. The shared catalogue's
fresh-process reuse check found no compilation for any declared core call and
no retained fixture arrays. The budget tests cover selection,
measurement boundaries, image accounting and disabled/passing/failing limits.
Fresh-process probes exercised the core Fast entries, a named NEON GEMM,
Float32 and ComplexF32 widened GEMV, and GEMM3. Their second calls reported
zero additional Julia compilation. The application setup example also ran.

The isolated Enzyme probe used Enzyme 0.13.216 and EnzymeCore 0.8.23. With its
dependency caches already built, the measured phases were 0.450 s for package
loading, 1.176 s for AD loading and 25.349 s for the first differentiated dot.
The second differentiated call reported zero additional compilation. An
initial validation had first built Enzyme's dependency caches; that cold load
is a different measurement and is not included in these figures. These
observations illustrate the phase separation, not a budget for matrix AD.
