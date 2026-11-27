# Package image size, 26 November 2026

What the package image of `e2157bf` holds, what its construction and loading
cost, and what changes them. Xeon W-2145 (8 cores, 16 threads, 125 GB, hard
disks), Linux 6.8, Julia 1.13.4, native target, default flags. Sizes are those
of the `.so` file in MB of 10^6 bytes.

Each build ran in a clone of the repository with a first depot of its own
(`JULIA_DEPOT_PATH=<dir>:$HOME/.julia:`), after the dependencies were
precompiled there, as `/usr/bin/time -v julia --startup-file=no
--project=<clone> <flags> -e 'using InnerBLAS'`: the wall time and the largest
resident set are those of this command. The default build and the build of
`2907fd5` ran alone; the others ran beside another build or a test run, which
adds to their times.

## Builds

| Build | Image | Wall time | Peak memory |
|:--|--:|--:|--:|
| Default: 8 partitions (half of the 16 threads) | 966 MB | 14 min 27 s | 37.0 GB |
| 2 partitions (`JULIA_IMAGE_THREADS=2`, the default of a machine of 4 threads) | 966 MB | 22 min 34 s | 36.7 GB |
| 1 partition (`JULIA_IMAGE_THREADS=1`) | 857 MB | 23 min 50 s | 12.7 GB |
| `--compress-sysimage=yes` | 304 MB | 16 min 09 s | 35.9 GB |
| `-g0` | 855 MB | 15 min 05 s | 35.3 GB |
| 1 partition, `-g0`, `--compress-sysimage=yes` | 83 MB | 20 min 59 s | 9.5 GB |
| `2907fd5`, before the wide tile of the other Level 3 kernels, 8 partitions | 746 MB | 10 min 29 s | 27.9 GB |
| Workload of Float64 only, 8 partitions | 194 MB | 2 min 49 s | 7.3 GB |
| Workload of Float64 only, 1 partition | 177 MB | 4 min 16 s | 3.1 GB |
| No workload | 12.7 MB | 7 s | 0.4 GB |

The image is the precompile workload (`src/precompile/workloads.jl`): without
it the package takes 12.7 MB. The wide tile of the Level 3 kernels other than
`gemm!` (`e2157bf`) adds 220 MB, 4 minutes and 9 GB.

A build in more than one partition takes three times the memory of a build
in one, whatever the number of partitions: 2 partitions take what 8 take. A
machine of 16 GB cannot build the partitioned image.

## What the default image holds

| Part | MB |
|:--|--:|
| Julia heap (`.ldata`) | 702 |
| of which optimized IR of inlineable code instances (`CodeInstance.inferred`) | 378 |
| of which `Core.DebugInfo` | 144 |
| DWARF (`.debug_*`) | 111 |
| Symbol tables (`.symtab`, `.strtab`) | 59 |
| Native code (`.text`) | 56 |
| Unwind tables (`.eh_frame`, `.eh_frame_hdr`) | 27 |
| Constants (`.rodata`, `.lrodata`) | 11 |

The heap holds 121,066 code instances, of which 18,690 have native code. The
others are specializations of helpers that their callers inline: Julia keeps
the optimized IR of every code instance that it can inline (`staticdata.c`
discards the IR only when its inlining cost is the maximum), so that code
compiled later can inline it. The heap compresses to 40 MB (zstd).

An image of several partitions holds 882,307 functions of about 7 bytes that
nothing calls: one copy of every `llvmcall` body of SIMD.jl, named
`<caller>u<number>`. Julia emits each `llvmcall` as a function to inline;
the partitioning makes every local function external before the partitions
are optimized, so the copies survive their inlining. They take 19 MB of code,
nearly all of the symbol tables and of the unwind tables, and do not exist in
an image of one partition (40,005 symbols in place of 934,767).

By family, the IR and debug information of the heap (MB): the tiles of
`gemm!` 138, `trsm!` 95, the Level 2 kernels 63, specializations of Base and
SIMD.jl methods 45, `trmm!` 43, the drivers and packing of `gemm!` 30,
`symm!` and `hemm!` 21, Level 1 16. By element type: ComplexF32 162, Float32
135, ComplexF64 123, Float64 100. Of the code instances with a tile shape in
their signature, those of 1 to 5 columns hold 120 MB and those of the full 6
columns 59 MB. `gemm_tile!` has 972 specializations over 95 tile shapes;
`range_steps`, the unpacked tile of `symm!` and `hemm!`, has 1,712 native
specializations (7.5 MB of code, 18 MB of debug information), 1,248 of them
for the wide tile.

## Loading

| Image | `using`, cached file | `using`, file not cached | Resident memory after `using` |
|:--|--:|--:|--:|
| Dependencies only (SIMD, PrecompileTools, LinearAlgebra) | 0.23 s | | 244 MB |
| Default, 966 MB | 1.32 s | 6.9 s | 466 MB |
| 1 partition, 857 MB | 1.32 s | 5.9 to 6.5 s | 465 MB |
| `2907fd5`, 746 MB | 1.09 s | 5.5 s | 444 MB |
| Compressed, 304 MB | 1.45 s | 3.0 s | 989 MB |
| 1 partition, `-g0`, compressed, 83 MB | 1.38 s | 1.8 s | 981 MB |
| Float64 only, 194 MB | 0.49 s | | 332 MB |

Loading checks the file (the whole file is read) and relocates the heap, so
its time follows the size of the heap. A compressed heap is decompressed into
memory of the process at every load: 520 MB more for each process, in
exchange for 660 MB of disk. An image built with `-g0` is not accepted by a
session of the default debug level, which builds its own.

## First calls outside the workload

Seconds for the first call at order 96, steady times unchanged:

| Call | Float64, full image | Float64, no workload | ComplexF32, full image | ComplexF32, no workload |
|:--|--:|--:|--:|--:|
| `gemm!` on matrices | 0.005 | 25.3 | 0.009 | 45.6 |
| `gemm!` on views with steps | 23.2 | 22.5 | 58.9 | 57.2 |
| `trsm!` on matrices | 0.011 | 16.7 | 0.008 | 44.7 |
| `trsm!` with a stepped `B` | 14.7 | 15.2 | 38.7 | 41.3 |
| `symm!` on views with steps | 17.7 | 90.0 | 14.7 | 59.6 |
| `syrk!` on matrices | 0.012 | 4.7 | 0.008 | 7.4 |
| `potrf!` | 0.010 | 4.0 | 0.010 | 9.2 |
| `gemv!` on matrices | 0.009 | 0.7 | 0.006 | 1.3 |
| `gemv!` on a reshaped `A` and a stepped `x` | 6.8 | 7.5 | 14.2 | 14.5 |

The workload removes the first-call time of the calls it holds. The stored IR
of the image does not shorten the first call of a layout outside it: `gemm!`
on views with steps compiles for 23 s with the full image and for 22 s with
no workload.

## What does not reduce the image

- `--strip-ir`, which only `Base.compilecache(pkg; flags=...)` passes to the
  build, gives 538 MB, and strips the sources of the methods as well: every
  call outside the workload then raises `Core.MissingCodeError`.
- Julia has no way to drop the IR of the inlined helpers alone. Clearing
  `CodeInstance.inferred` from package code, or replacing a declared
  `@inline` by an `@inline` at the call, makes the precompiler compile the
  helper to native code instead (`precompile_enq_specialization_`), which is
  larger.
- The reference kernels take 0.05 MB.

## Julia 1.14.0-beta1

The tree of `e2157bf` loads and runs on Julia 1.14.0-beta1 (LLVM 23.1.4,
SIMD 3.8.2, PrecompileTools 1.4.0), in a depot of its own on the same machine.
Plain calls of sixteen kernels at fifteen orders from 1 to 97 agree with the
reference for the four element types, and calls of eight kernels on columns,
rows, blocks, views with steps and reshaped arrays for Float64 and
ComplexF32.

| | Julia 1.13.4 | Julia 1.14.0-beta1 |
|:--|--:|--:|
| No workload: files | `.so` 12.7 MB | `.ji` 12.3 MB, `.so` 0.3 MB |
| Workload of `gemm!` of Float64 only: build | 49 s, 2.2 GB | 5 min 04 s, 2.6 GB |
| its files | `.so` 55.8 MB, `.ji` 2.0 MB | `.ji` 44.9 MB, `.so` 5.9 MB |
| its copies of `llvmcall` bodies | 34,907 | 34,907 |
| the same with `JULIA_IMAGE_THREADS=1` | | 5 min 41 s, 1.4 GB, 34,907 copies |
| Workload of Float64 only: build | 2 min 49 s, 7.3 GB | 46 min 36 s, 8.6 GB |
| its files | `.so` 193.6 MB | `.ji` 137.7 MB, `.so` 24.2 MB |
| its copies of `llvmcall` bodies | 142,479 | 142,479 |
| the same with `JULIA_IMAGE_THREADS=1` | 4 min 16 s, 3.1 GB, no copies | 41 min 59 s, 3.2 GB, 142,479 copies |
| Plain `gemm!` of Float64, no workload: inference of the entry | 11.2 s | 8.1 s |
| then its first call (code generation) | 15.5 s | 44.2 s |
| The plain calls of the check above, no workload: Float64, Float32, ComplexF64, ComplexF32 | 160, 225, 171 and 233 s | 365, 738, 658 and 701 s |

- Julia 1.14 writes the heap into the `.ji` file and compresses the debug
  sections of the `.so`, so the `.so` holds the native code only.
- Julia 1.14 divides the module by its size, not by the number of image
  threads. One image thread keeps every copy of an `llvmcall` body; it still
  lowers the peak memory of the build.
- Native code generation is slower: the build of the `gemm!` workload takes
  six times as long and that of the Float64 workload sixteen times, and the
  first call of plain `gemm!` three times as long after an inference that is
  not slower. At that ratio the image of the four element types takes hours.

## Reproduction

`bench/budget.jl` builds the image in a depot of its own and records its
size and sections, the load time and the first calls
(`bench/README.md`, section 2.7). The numbers above come from the commands
of the first section, and the contents of the heap from a session that
loads the image and walks the code instances whose address lies in the
mapping of the `.so`:

```julia
using InnerBLAS
so = replace(Base.pkgorigins[Base.PkgId(InnerBLAS)].cachepath, r"\.ji$" => ".so")
ranges = [parse.(UInt, split(split(l)[1], '-'); base=16)
          for l in eachline("/proc/self/maps") if occursin(basename(so), l)]
inimage(x) = any(r -> r[1] <= UInt(ccall(:jl_value_ptr, Ptr{Cvoid}, (Any,), x)) < r[2], ranges)
n = native = ir = 0
Base.visit(Core.methodtable) do m
    for mi in Base.specializations(m)
        mi === nothing && continue
        isdefined(mi, :cache) || continue
        ci = mi.cache
        while true
            if inimage(ci)
                global n += 1
                global native += ci.specptr != C_NULL
                ci.inferred isa String && (global ir += sizeof(ci.inferred))
            end
            isdefined(ci, :next) || break
            ci = ci.next
        end
    end
end
@show n native ir
```

The sections are those of `readelf -S`, the functions those of
`nm -S --defined-only`; a copy of an `llvmcall` body is a symbol whose name
ends in `u<number>`.
