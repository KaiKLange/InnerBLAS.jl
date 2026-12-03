# Validation of the narrower diagonal tile

Nine repository test items passed 125,691 assertions against a temporary copy of the pinned source with the diagonal-only patch applied. Each item ran in a fresh, two-thread Julia 1.13.0 process with one BLAS thread. The runner checked the loaded package path, the candidate's source hash and the name and nonzero count of the completed item. Allocation items used automatic bounds checking. [Test summaries](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-30_m1_trmm/validation/test-summaries.txt) · [Machine-readable status](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-30_m1_trmm/validation/status.json)

| Test item | Bounds checks | Passed |
| --- | --- | ---: |
| trmm!: accuracy | yes | 4,608 |
| trmm!: the bits of trmv! on each column or row | yes | 99,768 |
| trmm!: quick paths, mixed types and errors | yes | 134 |
| trmm!: allocation, concurrent calls and depth | auto | 184 |
| trmm!: BySize gives the bits of the default, and allocation | auto | 3,395 |
| trmm!: packed and with a workspace, and allocation | auto | 5,574 |
| Fast: TRMM flags, thresholds and layouts | yes | 5,040 |
| Fast: the real transposed TRMM packing rule | yes | 3,484 |
| trmm!: packed partial row blocks take the tile of fewer vectors | yes | 3,504 |

To rerun the selection, supply an instantiated Julia environment whose project contains the package test dependencies and whose manifest identifies InnerBLAS by a local path. From the pinned repository checkout, set `JULIA_DEPOT_PATH` to a depot with those dependencies installed and run `python3 /absolute/path/to/run.py /absolute/path/to/julia /absolute/path/to/test-environment NEW_OUTPUT`. The runner extracts the pinned source into a temporary directory, patches the kernel there and redirects the temporary test manifest to that directory.

The [native image checks](../images/README.md) cover the built binaries across all four BLAS element types. The alternative rectangular kernels and diagonal block order have separate [full-output checks](../check_update.jl). From the same checkout, run the following for each alternative with `report` set to an absolute path and `variant` set to the corresponding directory name:

```sh
julia --startup-file=no --compiled-modules=existing --check-bounds=yes \
    --project=bench -t2 "$report/check_update.jl" "$report/$variant/candidate.patch"
```
