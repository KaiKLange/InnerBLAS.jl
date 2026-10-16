# Complex tile stores in partitioned package images

Step A2 of the [refactoring plan](../../refactor_plan.md) asks for a procedure
that inspects, in the package image rather than in a session, the `β == 0`
starts of the complex GEMM row and element stores of `src/level3/gemm/tile.jl`.
Section 3.2 of the implementation plan states the risk: a choice between a
loaded value and a composite constant can compile, in a partitioned image, to a
select between the address of the constant and the address of the operand,
followed by one load, because the constant of another partition has no
initializer there. The `parts_or_zero` form of the TRSM tiles avoids this by
selecting each real component; the GEMM stores still choose between a
composite constant and a scaled load.

## Procedure

`image_stores.jl` loads InnerBLAS from its package image, reads the partition
count from the image header, maps every specialization of `gemm_tile!`,
`gemm_tile_edge!` and `gemm_tile_lanes!` with a complex output panel to the
image symbol that holds its code, disassembles each symbol with `objdump`, and
counts its conditional moves (`cmov`, or `csel` on AArch64) and the
conditional moves that select a register defined by an address computation
relative to the instruction pointer (`lea ...(%rip)`, or `adrp`) within the
twelve preceding instructions. The second count is the number of address
selections. The output panel is the eighth argument of each tile method and
is read at that position, because the edge and lane methods take further
arguments after it; the script stops with an error when a tile method has no
specialization for one of the complex element types in the image. The
detector was checked on a synthetic listing with one x86-64 and one AArch64
instance of the pattern, not on a reproduced failure; the AArch64 form has not
run on an M1.

For each partition count `N`, build the image in a clone with a private depot
that falls back to the user's depot for packages, then run the script in that
clone:

```
git clone <repository> imgN && cd imgN
JULIA_DEPOT_PATH="<scratch>/depotN:" JULIA_IMAGE_THREADS=N \
    julia --project=. -e 'using Pkg; Pkg.instantiate(); using InnerBLAS'
JULIA_DEPOT_PATH="<scratch>/depotN:" \
    julia --project=. doc/measurements/gemm_store_image_skylake-avx512_20261015/image_stores.jl stores_pN.tsv
```

The counts were taken for `N = 1`, the value of every timing record, `N = 2`,
the default of a GitHub-hosted Linux runner with four CPU threads (Julia takes
half the CPU threads), and `N = 8`, the default on the 16-thread host. The
last line of each `stores_pN.tsv` names the image, its partition count and
the totals.

## Result

Julia 1.13.0, `skylake-avx512`, at revision e361812 plus the A2 tooling.

| Partitions | Specializations | `cmov` | Address selections |
| ---: | ---: | ---: | ---: |
| 1 | 356 | 1608 | 0 |
| 2 | 356 | 1608 | 0 |
| 8 | 356 | 1608 | 0 |

The 356 specializations are 140 of `gemm_tile!`, 96 of `gemm_tile_edge!` and
120 of `gemm_tile_lanes!`. The specializations, their sizes in bytes and their
`cmov` counts are the same in the one-, two- and eight-partition images. The
conditional moves are the `min(rows, W)` computations of the edge tiles (72)
and the comparisons of the lane counts of the lane tiles (1536), not
the stores. No `β == 0` start compiles to an address selection in these
images, so the composite constants of the GEMM stores fold in every partition
here. The form remains a risk by the rule of section 3.2, and step C4
replaces it; this record is the baseline for that step. The images of
revision 14256b6, after step C4, give the same three counts at one, two and
eight partitions, with two lane specializations of other sizes between the
one- and eight-partition images.
