# User guide

```@meta
CurrentModule = InnerBLAS
```

InnerBLAS provides dense linear-algebra kernels for code that runs its own
threads. Kernels run on the calling thread and use caller-owned scratch memory.
They allocate nothing when element arithmetic does not allocate. Algorithms
without `Fast` reproduce the same bits for fixed inputs, parameters and
floating-point environment, except arithmetic NaN signs and payloads. `Fast`
permits reassociation within the precision and structural contracts. The
`Tuned()` convenience layer resolves a cached profile outside the kernels.
This guide explains how to call the kernels,
how to supply workspace, how to choose an algorithm, and how to use the
kernels from threaded code. The docstrings state the exact contract of each
kernel and are collected in the reference pages; the
[kernel design](https://github.com/KaiKLange/InnerBLAS.jl/blob/main/doc/design.md)
describes the internals, and the
[harness description](https://github.com/KaiKLange/InnerBLAS.jl/blob/main/bench/README.md)
the measurement harness.

## Getting started

InnerBLAS needs Julia 1.13 or later. Load it and call the kernels with the
module prefix, since several names, such as `dot`, `copy!` and `fill!`, are
also defined by Base or LinearAlgebra:

```@example guide
using InnerBLAS
const IB = InnerBLAS

x = [1.0, 2.0, 3.0]
y = [4.0, 5.0, 6.0]
IB.dot(x, y)                 # 32.0
IB.axpy!(2.0, x, y)          # y == [6.0, 9.0, 12.0]

A = [1.0 2.0; 3.0 4.0]
v = [1.0, 1.0]
w = zeros(2)
IB.gemv!('N', 1.0, A, v, 0.0, w)   # w == [3.0, 7.0]
```

Kernels whose names end in `!` overwrite their output in place, as in the
BLAS, and return it: one array for most of them, both vectors for `swap!`
and `rot!`, the matrix with a status for `potrf!`, `getrf!`, `trtri!` and
`potri!`, and the factor with `tau` for `geqrf!` (the table of the
factorizations below). The other kernels return a value.

## Conventions

**Flags.** Matrix kernels take the characters of the BLAS:

| Flag | Values | Meaning |
| --- | --- | --- |
| `trans` | `'N'`, `'T'`, `'C'` | the matrix as stored, its transpose, its conjugate transpose |
| `uplo` | `'U'`, `'L'` | the stored triangle of a triangular, symmetric or Hermitian matrix |
| `diag` | `'N'`, `'U'` | a stored diagonal, or an implicit unit diagonal that is not read |
| `side` | `'L'`, `'R'` | the triangular or symmetric matrix multiplies from the left or the right |

Lowercase letters are accepted. For real data `'C'` means the transpose.
Dimensions refer to `op(A)`, the matrix after the flag is applied. The other
triangle of a triangular, symmetric or Hermitian matrix is never read, and
a Hermitian kernel reads only the real part of the diagonal.

**Scalars.** Products take `α` and `β` and compute `α*op(A)*op(B) + β*C`.
With `β == 0` the output is overwritten without being read, so it may hold
NaN or uninitialized values. With `α == 0` the matrix and vector operands
are not read.

**Element types.** A kernel computes in `T`, the promotion of the element
types of its array arguments. A real scalar converts to `real(T)` and stays
real; a complex scalar converts to `T`. A complex scalar with a nonzero
imaginary part is rejected for real data, and so is a complex result for a
real output. Arrays need concrete element types and one-based axes.

**Aliasing.** Arrays that a kernel only reads may share memory with each
other, wholly or in part, and give the bits of separate copies, except that
`Fast` can select by address. The same array for `V` and `U` of
[`gemm3!`](@ref) gives the congruence `op(U)*A*op(U)` of a general `A`, and
the same array for `A` and `B` of [`gemm!`](@ref) with `transB = 'C'`
gives `A*Aᴴ`. An array that a kernel writes, its output, an operand updated
in place or a workspace, must not share memory with another argument unless
a docstring says so. Aliasing is not checked.

**Layouts.** Kernels accept dense arrays, strided views, reversed views and
other `AbstractArray`s. Contiguous columns take the fast paths; other
layouts use strided or generic paths. Reproducible algorithms preserve their
stated arithmetic across layouts; `Fast` may select a different schedule.

## Vector kernels

| Kernel | Operation | Returns |
| --- | --- | --- |
| `copy!(y, x)` | `y = x` | `y` |
| `swap!(x, y)` | exchange `x` and `y` | `(x, y)` |
| `fill!(x, a)` | `x .= a` | `x` |
| `scal!(α, x)` | `x = α*x` | `x` |
| `axpy!(α, x, y)` | `y = α*x + y` | `y` |
| `axpby!(α, x, β, y)` | `y = α*x + β*y` | `y` |
| `axpy_dot!(α, x, y, z)` | `y = α*x + y`, then `Σ conj(z[i]) y[i]` in the same pass | a number |
| `rot!(x, y, c, s)` | apply the plane rotation `(c, s)` to the pairs `(x[i], y[i])` | `(x, y)` |
| `rotg(a, b)` | construct the rotation that maps `(a, b)` to `(r, 0)` | `(c, s, r)` |
| `dot(x, y)`, `dotc(x, y)` | `Σ conj(x[i]) y[i]` | a number |
| `dotu(x, y)` | `Σ x[i] y[i]` | a number |
| `asum(x)` | `Σ |real(x[i])| + |imag(x[i])|` | a real number |
| `iamax(x)` | the index of the first largest `|real| + |imag|` | an `Int` |
| `nrm2(x)` | the Euclidean norm, without overflow or harmful underflow | a real number |
| `sumsq(x)` | the scaled sums of squares from which `nrm2` forms the norm | a `SumOfSquares` |

`copy!` takes the destination first. `scal!(0, x)` fills `x` with zeros
without reading it, so NaN entries do not survive; `scal!(1, x)` neither
reads nor writes `x`. `axpy!(0, x, y)` leaves `y` unchanged. `iamax` returns
0 for an empty vector and the index of the first NaN key if there is one.
`axpy_dot!` gives `y` the bits of `axpy!` and returns the bits of `dotc(z,
y)` on the updated `y`, reading each vector once; `z` may be `y` itself.

```@example guide
x = [3.0, -4.0]
IB.nrm2(x)            # 5.0
IB.iamax(x)           # 2
c, s, r = IB.rotg(3.0, 4.0)
IB.rot!([3.0], [4.0], c, s)   # ([5.0], [-2.2e-16]): (5, 0) up to rounding
```

`nrm2(sumsq(x))` gives the bits of `nrm2(x)`, and `sumsq(a, b)` combines the
sums of two parts of a vector without overflow, so that parts on several
threads give one norm: the bits depend on the parts and the order of the
combinations, which the caller fixes.

```@example guide
v = collect(1.0:100.0)
parts = [IB.sumsq(view(v, r)) for r in (1:40, 41:70, 71:100)]
IB.nrm2(foldl(IB.sumsq, parts))   # ≈ IB.nrm2(v), within the bound of its depth
```

## Matrix–vector kernels

| Kernel | Operation |
| --- | --- |
| `gemv!(trans, α, A, x, β, y)` | `y = α*op(A)*x + β*y` |
| `symv!(uplo, α, A, x, β, y)` | `y = α*A*x + β*y`, `A` symmetric |
| `hemv!(uplo, α, A, x, β, y)` | `y = α*A*x + β*y`, `A` Hermitian |
| `ger!(α, x, y, A)`, `geru!` | `A = A + α*x*transpose(y)` |
| `gerc!(α, x, y, A)` | `A = A + α*x*adjoint(y)` |
| `syr!(uplo, α, x, A)` | `A = A + α*x*transpose(x)` on the triangle `uplo` |
| `her!(uplo, α, x, A)` | `A = A + α*x*adjoint(x)` on the triangle, real `α` |
| `syr2!(uplo, α, x, y, A)` | `A = A + α*x*transpose(y) + α*y*transpose(x)` on the triangle |
| `her2!(uplo, α, x, y, A)` | `A = A + α*x*adjoint(y) + conj(α)*y*adjoint(x)` on the triangle |
| `trmv!(uplo, trans, diag, A, x)` | `x = op(A)*x`, `A` triangular |
| `trsv!(uplo, trans, diag, A, x)` | solve `op(A)*z = x` and overwrite `x` with `z` |

For complex data `ger!` does not conjugate `y`, unlike
`LinearAlgebra.BLAS.ger!`, which does; use `gerc!` for the conjugated update.
`gemv!` also accepts wrappers instead of a flag:
`gemv!(α, transpose(A), x, β, y)` and `gemv!(α, adjoint(A), x, β, y)`.
`gemv!`, `symv!` and `hemv!` accept an optional workspace before the
algorithm (see [Workspace](@ref)). The transposed forms of `gemv!` compute
several dot products in one pass, each column of `A` with `x`: with
`Vectorized{W,U}()`, `gemv!('C', 1, A, x, 0, y)` gives `y[j]` the bits of
`dotc(view(A, :, j), x, Vectorized{W,1}())`, and `'T'` those of `dotu`. `trmv!` and `trsv!` also take the flags
from a triangular wrapper of LinearAlgebra: `trsv!(A, x)` with `A` an
`UpperTriangular`, `LowerTriangular`, `UnitUpperTriangular` or
`UnitLowerTriangular` of a matrix, its transpose or its adjoint, or the
transpose or adjoint of such a wrapper, gives the bits of the flag form on
the matrix. A wrapper passed as the matrix of the flag form is an ordinary
matrix instead and takes the reference loops.

```@example guide
using LinearAlgebra: Symmetric

S = [2.0 1.0; 0.0 3.0]       # the upper triangle holds the symmetric matrix
x = [1.0, 1.0]
y = zeros(2)
IB.symv!('U', 1.0, S, x, 0.0, y)   # y == Symmetric(S) * x == [3.0, 4.0]

L = [2.0 0.0; 1.0 4.0]
b = [2.0, 9.0]
IB.trsv!('L', 'N', 'N', L, b)       # b == [1.0, 2.0]

using LinearAlgebra: LowerTriangular
c = [2.0, 9.0]
IB.trsv!(LowerTriangular(L), c)     # the same call: c == [1.0, 2.0]
```

Batches of small problems run in one call, which checks the arguments once:
`ger_batch!(α, X, Y, A)` and `gerc_batch!` update `A[:, :, i]` with the
columns `X[:, i]` and `Y[:, i]`, `trsv_batch!(uplo, trans, diag, A, X)`
solves with `A[:, :, i]` for `X[:, i]`, and `gemv_batch!(trans, α, A, X, β,
Y[, ws])` multiplies one `A` by every column of `X`, and `nrm2_batch!(r, X)`
sets `r[j]` to the norm of `X[:, j]`. Each problem gives the bits of the
single call, in the order of the batch index, on the calling thread.

```@example guide
As3 = zeros(3, 2, 4)                  # four 3 × 2 matrices
IB.ger_batch!(1.0, ones(3, 4), ones(2, 4), As3)
As3[:, :, 4]                          # all ones
```

## Matrix kernels

| Kernel | Operation |
| --- | --- |
| `gemm!(transA, transB, α, A, B, β, C)` | `C = α*op(A)*op(B) + β*C` |
| `symm!(side, uplo, α, A, B, β, C)` | `C = α*A*B + β*C` (`side == 'L'`) or `α*B*A + β*C`, `A` symmetric |
| `hemm!(side, uplo, α, A, B, β, C)` | the same with `A` Hermitian |
| `sycong!(uploC, trans, uploA, α, A, U, β, C, ws)` | `C = α*U*A*transpose(U) + β*C` (`'N'`) or `α*transpose(U)*A*U + β*C` (`'T'`) on the triangle `uploC`, `A` symmetric |
| `hecong!(uploC, trans, uploA, α, A, U, β, C, ws)` | the same with adjoints (`'N'`, `'C'`), `A` Hermitian, real `α` and `β`, real diagonal of `C` |
| `congruence!(α, A, U, β, C, ws)` | `sycong!` or `hecong!` with the kind and the triangles of the `Symmetric` or `Hermitian` wrappers `A` and `C`: `α*U'*A*U + β*C`, or `α*V*A*V' + β*C` for `U = V'` (transpose or adjoint, as the kind) |
| `sy2cong!(uploC, trans, uploA, α, A, U, V, β, C, ws)`, `he2cong!` | `C = α*op(V)*A*U + α'*op(U)*A*V + β*C` on the triangle (`'T'`; `'N'` puts the transposes on the right), `α' = conj(α)` and adjoints for `he2cong!` |
| `pocong!(uploC, uploF, α, F, U, β, C, ws)` | `C = α*adjoint(U)*inv(F*F')*U + β*C` on the triangle, `F` a Cholesky factor (`F'*F` for `'U'`) |
| `gemm3!(order, transV, transU, α, V, A, U, β, C, ws)` | `C = α*op(V)*A*op(U) + β*C`, `(op(V)*A)*op(U)` for `'L'`, `op(V)*(A*op(U))` for `'R'` |
| `gemmw!(transA, transB, α, A, d, B, β, C, ws)` | `C = α*op(A)*Diagonal(d)*op(B) + β*C` |
| `syrkw!(uplo, trans, α, A, d, β, C, ws)`, `herkw!` | `C = α*op(A)*Diagonal(d)*transpose(op(A)) + β*C` on the triangle, adjoint for `herkw!` with real weights |
| `gemmt!(uplo, transA, transB, α, A, B, β, C)` | `C = α*op(A)*op(B) + β*C` on the triangle `uplo` |
| `syrk!(uplo, trans, α, A, β, C)` | `C = α*op(A)*transpose(op(A)) + β*C` on the triangle `uplo` |
| `herk!(uplo, trans, α, A, β, C)` | `C = α*op(A)*adjoint(op(A)) + β*C` on the triangle, real `α` and `β` |
| `syr2k!(uplo, trans, α, A, B, β, C)` | `C = α*op(A)*transpose(op(B)) + α*op(B)*transpose(op(A)) + β*C` on the triangle |
| `her2k!(uplo, trans, α, A, B, β, C)` | `C = α*op(A)*adjoint(op(B)) + conj(α)*op(B)*adjoint(op(A)) + β*C` on the triangle, real `β` |
| `trmm!(side, uplo, transA, diag, α, A, B)` | `B = α*op(A)*B` or `α*B*op(A)`, `A` triangular |
| `trsm!(side, uplo, transA, diag, α, A, B)` | solve `op(A)*X = α*B` or `X*op(A) = α*B` and overwrite `B` with `X` |

The congruences `sycong!` and `hecong!` compute one triangle of `C`, so the
result is exactly symmetric or Hermitian, as `symm!` or `hemm!` into an
intermediate in their workspace (`sycong_workspace_size`) followed by
`gemmt!`, with the bits of those two calls; the intermediate holds the part
of up to 256 columns of `C` at a time, which `gemmt!` on the diagonal block
and `gemm!` beside it apply with the same bits. `Split(inner)` is the
explicit split `A = H + Hᴴ` with the diagonal of `H` halved: one `trmm!`
and one `her2k!` or `syr2k!`, fewer flops for a tall `U`, with other
bits; `Fast()` selects it for a tall `U` of one BLAS element type. The
weighted products `gemmw!`, `syrkw!` and `herkw!` copy `Diagonal(d)*op(B)` into their workspace
(`gemmw_workspace_size`, `syrkw_workspace_size`), each element rounded
once, and run `gemm!` or `gemmt!` on it, or, where that product packs, pack
the weighted elements directly with the same bits; the weights may be
negative.
`gemm3!` takes the association of its two calls of `gemm!` as its first
argument, since the two orders round differently; `gemm3_order(m, p, q, n)`
returns the order with fewer multiplications, a function of the dimensions
alone.

`gemm!` also accepts wrappers: `gemm!(α, transpose(A), B, β, C)`, and `trmm!`
and `trsm!` take a triangular wrapper as `trsv!` does:
`trsm!('L', α, UpperTriangular(A), B)`. For complex
data `syrk!` and `syr2k!` accept the flags `'N'` and `'T'` and `herk!` and
`her2k!` the flags `'N'` and `'C'`. `herk!` and `her2k!` keep the diagonal of
`C` real. `syr2k!` and `her2k!` are two calls of `gemmt!`, whose workspace
they take. The matrix kernels accept a workspace before the algorithm,
required by the triple products, which hold their intermediate in it, and
optional for the others; with a workspace, large products copy their
operands into packed blocks, which is faster. With a workspace, the
vectorized `trmm!` packs the large products whose bits packing keeps, on
the left with `op(A) = A` and on the right, and its widened form holds
copies of `A` and `B` in it.

```@example guide
A = rand(100, 80)
B = rand(80, 60)
C = zeros(100, 60)
ws = zeros(UInt8, IB.gemm_workspace_size(Float64, 100, 60, 80))
IB.gemm!('N', 'N', 1.0, A, B, 0.0, C, ws)

G = zeros(80, 80)
IB.syrk!('U', 'T', 1.0, A, 0.0, G)     # upper triangle of transpose(A)*A
nothing # hide
```

## Derivatives

The pullbacks of reverse-mode differentiation map the cotangent of a
kernel's result to the cotangents of its inputs. The cotangent `X̄` of an
array `X` is defined for a real function `L` by
`dL = real(sum(conj(X̄[i, j])*dX[i, j]))`, the convention of ChainRules.
Each pullback is a composition of the kernels above with a stated order,
so a gradient has the same bits on every machine.

| Kernel | Pullback of | Operation |
| --- | --- | --- |
| `gemm_pullback_a!(transA, transB, α, B, C̄, β, Ā, ws)` | `gemm!` | `Ā = β*Ā` + the cotangent of `A`, `conj(α)*C̄*op(B)'` mapped through `op` |
| `gemm_pullback_b!(transA, transB, α, A, C̄, β, B̄, ws)` | `gemm!` | `B̄ = β*B̄` + the cotangent of `B`, `conj(α)*op(A)'*C̄` mapped through `op` |
| `trsm_pullback!(side, uplo, transA, diag, α, A, X, X̄, β, Ā, ws)` | `trsm!` | `X̄` becomes the cotangent of `B`; the triangle of `Ā` is `β*Ā` + the cotangent of `A` there |
| `trmm_pullback!(side, uplo, transA, diag, α, A, B, X̄, β, Ā, ws)` | `trmm!` | as `trsm_pullback!`, with `B` the operand before the call |
| `potrf_pullback!(uplo, F, F̄, ws)` | `potrf!` | the triangle of `F̄`, the cotangent of the factor `F`, becomes the cotangent of the triangle of `A` |
| `potrs_pullback!(uplo, F, X, X̄, β, F̄, ws)` | `potrs!` | `X̄` becomes the cotangent of `B`; the triangle of `F̄` is `β*F̄` + the cotangent of the factor |
| `getrf_pullback!(F, ipiv, F̄, ws)` | `getrf!` | `F̄`, the cotangent of the factors, becomes the cotangent of `A` |
| `getrs_pullback!(trans, F, ipiv, X, X̄, β, F̄, ws)` | `getrs!` | `X̄` becomes the cotangent of `B`; `F̄ = β*F̄` + the cotangent of the factors |
| `trtri_pullback!(uplo, diag, X, X̄, ws)` | `trtri!` | the triangle of `X̄`, the cotangent of the inverse `X`, becomes the cotangent of the triangle of `A` |
| `potri_pullback!(uplo, F, C̄, ws)` | `potri!` | the triangle of `C̄`, the cotangent of the inverse, becomes the cotangent of the factor `F` |
| `geqrf_pullback!(F, tau, F̄, τ̄, ws)` | `geqrf!` | `F̄`, the cotangent of `R` and the reflectors, becomes the cotangent of `A`, with `τ̄` that of `tau` |
| `symm_pullback_a!(side, uplo, α, B, C̄, β, Ā, ws)`, `hemm_pullback_a!` | `symm!`, `hemm!` | the triangle of `Ā` is `β*Ā` + the cotangent of the stored triangle of `A` |
| `symm_pullback_b!(side, uplo, α, A, C̄, β, B̄, ws)`, `hemm_pullback_b!` | `symm!`, `hemm!` | `B̄ = β*B̄` + the cotangent of `B` |
| `syrk_pullback!(uplo, trans, α, A, C̄, β, Ā, ws)`, `herk_pullback!` | `syrk!`, `herk!` | `Ā = β*Ā` + the cotangent of `A`, from the triangle of `C̄` |

`β = 1` accumulates, as a reverse pass adds the contributions of several
uses of an array, and `β == 0` does not read the output. The workspace
queries are `gemm_pullback_workspace_size`, `trsm_pullback_workspace_size`,
`trmm_pullback_workspace_size`, `potrf_pullback_workspace_size`,
`potrs_pullback_workspace_size`, `getrf_pullback_workspace_size`,
`getrs_pullback_workspace_size`, `trtri_pullback_workspace_size`,
`potri_pullback_workspace_size`, `geqrf_pullback_workspace_size`,
`symm_pullback_workspace_size` and
`syrk_pullback_workspace_size`. The pullbacks of `potrs!` and `getrs!`
give the cotangent of the factors, which `potrf_pullback!` and
`getrf_pullback!` then map to that of `A`, as a reverse pass through the
factorization and the solve runs them. A stored element of a symmetric or
Hermitian matrix off the diagonal stands for two elements of the matrix,
so its cotangent collects both; a Hermitian diagonal, of which the kernels
read the real part, has a real cotangent. The pullbacks of the
factorizations differentiate the branch that the forward call took: the
pivots of `getrf!` are fixed, as for dual numbers, whose pivot search reads
their values, and a reflector of `geqrf!` with `tau[j] == 0`, which left its
column unchanged, stays the identity. `geqrf_pullback!` takes the
algorithms of `geqrf!`: with `Blocked`, it reverses the blocks with
`gemm!` and `trmm!` on the columns to their right, which puts most of
the work at large orders in `gemm!`.

The cotangents of the scalars are compositions of these kernels, with the
arrays taken as vectors of their elements:

- For `gemm!`, that of `α` is `dotc(P, C̄)` with `P = op(A)*op(B)`,
  computed by `gemm!` into a matrix; that of `β` is `dotc(C₀, C̄)` with `C₀`
  the `C` before the call, which the caller saves, and the cotangent of
  `C₀` is `conj(β)*C̄`.
- For `trsm!`, that of `α` is `dotc(Z, X̄)`, with `X̄` before the pullback
  overwrites it and `Z` the solution with `α = 1`, `op(A)⁻¹*B` for `'L'`
  and `B*op(A)⁻¹` for `'R'`, by `trsm!` on a copy of the saved `B`.
- A real scalar takes the real part of these products, also with complex
  arrays.

The `β` of a pullback scales the cotangent that it accumulates into and is
not the `β` of the forward call. Dual numbers of ForwardDiff give forward
mode through the reference kernels (see Element types).

Loading Enzyme, or EnzymeCore alone, loads a package extension with Enzyme
rules for the vector kernels (`dot`, `dotc`, `dotu`, `nrm2`, `asum`,
`axpy!`, `axpby!`, `axpy_dot!`, `scal!`, `copy!`, `swap!`, `fill!`, `rot!`;
`iamax` is inactive), the matrix–vector kernels (`gemv!`, `symv!`, `hemv!`, `trsv!`,
`trmv!`, `ger!`, `geru!`, `gerc!`, `syr!`, `her!`, `syr2!`, `her2!`), the
batches (`gemv_batch!`, `ger_batch!`, `gerc_batch!`, `trsv_batch!`,
`nrm2_batch!`), the
matrix kernels (`gemm!`, `gemmt!`, `symm!`, `hemm!`, `syrk!`, `herk!`,
`syr2k!`, `her2k!`, `trsm!`, `trmm!`), the triple products (`gemm3!`,
`gemmw!`, `syrkw!`, `herkw!`, `sycong!`, `hecong!`, `sy2cong!`, `he2cong!`,
`pocong!`, `sygst!`, `hegst!`) and the factorizations (`potrf!`,
`potrs!`, `getrf!`, `getrs!`, `trtri!`, `potri!`, `geqrf!`), in
their flag forms and the wrapper forms of `gemm!`, `gemv!`, `trsv!`,
`trmv!`, `trsm!` and `trmm!`, so that Enzyme does not differentiate the vectorized code,
which it cannot: for a kernel without a rule, Enzyme fails to compile the
derivative or stops the process. `sumsq` and the calls that take the
packed operands of `pack_b` and `pack_triangle` have no rules: their
derivatives go through `nrm2` and the calls on the matrices, and a
differentiated call on a packed operand raises an `ArgumentError`. `rotg` is scalar
code, which Enzyme differentiates without a rule. `asum` takes the sign of
each component as its derivative, zero at zero. The rules of the factorizations return the status with the
factored array, and a caller may read either. The forward rules compute the tangents
with the kernels, and the reverse rules the cotangents with the pullbacks
above, including those of active scalars by the recipes above; with a
constant triangle, the rules of `trsm!`, `trmm!`, `trsv!`, `trmv!` and
`trsv_batch!` compute the cotangent of the right-hand side alone; those of
the triple products apply the product rule with matrix products, diagonal
weighting and triangular solves. They save diagonal vectors and triangular
factors rather than dense diagonal matrices or explicit inverses, and share
repeated factor snapshots within a call. Their arithmetic does not depend on
the association of the primal call. The arrays
are `Const`, `Duplicated` or `BatchDuplicated` and the scalars `Const`,
`Active`, `Duplicated` or `BatchDuplicated`. An array in several read-only
roles, such as one array as `V` and `U` of `gemm3!`, has one shadow: the
forward rules take its tangent in each role, and the reverse rules add the
cotangent of each role to it. A width above one, several directions in one
call, calls the kernel once and computes the tangent or
the cotangent of each direction with the rules of width one, so it costs
one call and the derivatives of each direction. A call that no rule takes, such as one on a packed operand,
raises an `ArgumentError`. A reverse rule copies the inputs that the
call or a later write would overwrite before its pullback reads them, such
as the `C` before the call when `β` is active, and allocates the workspaces
of the pullbacks: that memory belongs to the rules, not to the kernels.

Derivative rules separate the primal's compute precision from the algorithm
used for derivative products. Supported explicit widening is retained, often
through a widened reference composition. Matrix-product and triangular rules
adapt the selected algorithm to their pullbacks; vector rules use default
kernels or the explicit precision policy. QR reverse reconstructs the selected
`Unblocked` or `Blocked` schedule, including workspace availability and the
Fast crossover: a `Blocked` call without a workspace runs, and is
differentiated as, the reference. Unresolved defects are tracked in
`doc/implementation_plan.md`.

```@example guide
A = rand(4, 3)
B = rand(3, 2)
Cbar = ones(4, 2)    # the cotangent of C = A*B
Abar = zeros(4, 3)
Bbar = zeros(3, 2)
ws = zeros(UInt8, IB.gemm_pullback_workspace_size(Float64, 4, 2, 3))
IB.gemm_pullback_a!('N', 'N', 1.0, B, Cbar, 0.0, Abar, ws)   # Cbar*B'
IB.gemm_pullback_b!('N', 'N', 1.0, A, Cbar, 0.0, Bbar, ws)   # A'*Cbar
Abar ≈ Cbar * B' && Bbar ≈ A' * Cbar
```

## Factorizations

| Kernel | Factorization | Returns |
| --- | --- | --- |
| `potrf!(uplo, A)` | Cholesky: `A = L*L'` (`'L'`) or `U'*U` (`'U'`) on the triangle | `(A, info)` |
| `getrf!(A, ipiv)` | LU with partial pivoting by rows: `P*A = L*U` | `(A, ipiv, info)` |
| `geqrf!(A, tau)` | Householder QR: `A = Q*R` | `(A, tau)` |
| `trtri!(uplo, diag, A)` | inverse of a triangular matrix, in place | `(A, info)` |
| `potri!(uplo, A)` | inverse of a positive definite matrix from its Cholesky factor | `(A, info)` |
| `potrs!(uplo, A, B)` | solve with the Cholesky factor | `B` |
| `getrs!(trans, A, ipiv, B)` | solve with the LU factorization | `B` |
| `hegst!(itype, uplo, A, B, ws)`, `sygst!` | reduction of `A x = λ B x` (`itype` 1) or `A B x = λ x`, `B A x = λ x` (2, 3) to standard form with the Cholesky factor in `B` | `A` |

The factorizations, the inverses and the solves follow the conventions of
LAPACK's `potrf`, `getrf`, `geqrf`, `trtri`, `potri`, `potrs`, `getrs`
and `hegst`,
so their results can be passed to code that expects LAPACK's layout:

- `info` is 0 on success. For `potrf!` a positive `info` is the first column
  whose pivot is not positive (zero, negative or NaN); the factorization stops
  there. For `getrf!` it is the first column with an exactly zero pivot; the
  factorization completes and `U` is singular. For `trtri!` and `potri!` it
  is the first diagonal element that is exactly zero, and `A` is unchanged.
- `ipiv` is a `Vector{Int}` of length `min(m, n)`: row `j` was interchanged
  with row `ipiv[j]`, in the order of the columns. The pivot of a column is
  its first largest entry by `|real| + |imag|`, as `iamax` chooses it.
- `geqrf!` stores `R` on and above the diagonal and the reflectors below it,
  each with an implicit leading one, and their scalars in `tau`, a vector of
  `min(m, n)` elements of the element type of `A`.

The factorizations, the inverses and the solves support `Float16`, `Float32`,
`Float64` and their complex types. A `Float16` matrix is factored in
`Float16`: every intermediate store rounds to it, the inner algorithms are
the reference loops, and the range of `Float16` limits the data. They take an optional workspace before the
algorithm, sized by `potrf_workspace_size(T, n)`,
`getrf_workspace_size(T, m, n)`, `geqrf_workspace_size(T, m, n)`,
`trtri_workspace_size(T, n)`, `potri_workspace_size(T, n)`,
`potrs_workspace_size(T, n, m)` and `getrs_workspace_size(T, n, m)`.

```@example guide
using LinearAlgebra: LowerTriangular

M = [4.0 2.0; 2.0 3.0]
F, info = IB.potrf!('L', copy(M))      # info == 0
L = LowerTriangular(F)                  # L * L' ≈ M

A = [1.0 2.0; 3.0 4.0]
LU, ipiv, info = IB.getrf!(copy(A), zeros(Int, 2))   # ipiv == [2, 2]

X, info = IB.trtri!('L', 'N', copy(F))  # LowerTriangular(X) ≈ inv(L)
Z, info = IB.potri!('L', copy(F))       # lower triangle of inv(M)
x = IB.potrs!('L', F, [1.0 0.0; 0.0 1.0])  # inv(M)
y = IB.getrs!('N', LU, ipiv, [1.0; 1.0;;])  # A \ [1, 1]
```

For Cholesky, `Blocked(nb, update, solve, Vectorized{4,1}())` explicitly
selects a four-column diagonal-panel register block. Widths 2, 4 and 8 are
supported with unroll 1. The choice preserves the factor bits and failure
state for the same `nb`, update and solve algorithms; it changes only the
schedule for BLAS types with unit-stride columns. Other types and layouts
retain the scalar panel. The default panel selection is unchanged. Size
workspace with `potrf_workspace_size(T, n, alg)` for the chosen algorithm.

The blocked factorizations take a block width and the algorithms of the
kernels they compose: `Blocked(nb, update, solve)` for `potrf!` and
`getrf!`, and `Blocked(nb, update, solve, panel)` for `trtri!`, which
multiplies by the inverse of the blocks before with `trmm!` and the
algorithm `panel` and solves with the diagonal block by `trsm!`. The
residual of the inverse, `X*A - I`, has the bound of the theory; the
difference from the exact inverse grows with the condition of `A`.
`potri!` takes the same `Blocked` and forms the product of the inverse
with its adjoint with `trmm!` and the algorithm `panel` and with `gemm!`
and `herk!` and the algorithm `update`. The solves `potrs!` and `getrs!` take the algorithm of `trsm!`,
whose bits do not depend on it, and overwrite `B`, a matrix of right-hand
sides. `hegst!` and `sygst!` apply two calls of `trsm!` (`itype` 1) or of
`trmm!` to the full matrix of `A` in their required workspace and store
its triangle; this costs twice the multiplications of LAPACK's reduction.
`Blocked(nb, update, solve)` is that reduction, an explicit choice with
other bits: blocks of `nb` columns in place, with `hemm!` and `her2k!` by
`update` and `trsm!` or `trmm!` by `solve` beside each diagonal block.

The default `update` of `potrf!` and `getrf!` runs the portable register
tile of the matrix products, which leaves wide vector registers partly
unused, and the update takes most of the time from orders of a few hundred.
Their bits do not depend on the tiles of `update` and `solve`, because `nb`
does not exceed `kc`, so the algorithms of a profile tuned to the machine
(see [Profiles tuned to a machine](@ref)) give the bits of the default call
in less time:

```julia
p = IB.tuned_profile(Float64)     # measures once, at setup
alg = IB.Blocked(IB.DEFAULT_FACTORIZATION_NB, p.bysize, p.trsm)
ws = zeros(UInt8, IB.potrf_workspace_size(Float64, n, alg))
IB.potrf!('L', A, ws, alg)        # the bits of IB.potrf!('L', A)
```

On a Xeon W-2145 with AVX-512 code, `potrf!` took 0.75–0.9 of the time of
the default call for real types and 0.54–0.69 for complex types at orders
256 and 1024, and `getrf!` at order 512 took 0.92 of it for Float64 and
0.67 for ComplexF64. `Blocked(DEFAULT_FACTORIZATION_NB, Tuned(), Tuned())`
and `Fast(Tuned())` select the same algorithms but resolve the profile at
each call and can allocate.
For `geqrf!` the default, `vectorized_geqrf(T)`, composes the vectorized
`nrm2`, `gemv!` and `gerc!` column by column without a workspace;
`blocked_geqrf(T)` is the faster explicit choice for large matrices, with
other bits, and needs a workspace to run blocked:

```@example guide
A = rand(300, 300)
tau = zeros(300)
alg = IB.blocked_geqrf(Float64)
ws = zeros(UInt8, IB.geqrf_workspace_size(Float64, 300, 300, alg))
IB.geqrf!(A, tau, ws, alg)
nothing # hide
```

## Workspace

A kernel never allocates scratch memory. Kernels that can use it take a
workspace argument, a `Vector{UInt8}` or a `Memory{UInt8}`, or a contiguous
view of either, and a companion function returns the number of bytes for
given dimensions and algorithm:

| Kernels | Query |
| --- | --- |
| `gemv!` | `gemv_workspace_size(T, m, n[, alg])` |
| `symv!`, `hemv!` | `symv_workspace_size(T, n[, alg])` |
| `trsv!`, `trmv!` | `trsv_workspace_size(T, n[, alg])` |
| `syr!`, `her!`, `syr2!`, `her2!` | `syr_workspace_size(T, n[, alg])` |
| `gemm!` | `gemm_workspace_size(T, m, n, k[, alg])` |
| `symm!`, `hemm!` | `symm_workspace_size(T, side, m, n[, alg])` |
| `syrk!`, `herk!` | `syrk_workspace_size(T, n, k[, alg])` |
| `gemmt!`, `syr2k!`, `her2k!` | `gemmt_workspace_size(T, n, k[, alg])` |
| `trsm!` | `trsm_workspace_size(T, side, m, n[, alg])` |
| `trmm!` | `trmm_workspace_size(T, side, m, n[, alg])` |
| `potrf!` | `potrf_workspace_size(T, n[, alg])` |
| `getrf!` | `getrf_workspace_size(T, m, n[, alg])` |
| `geqrf!` | `geqrf_workspace_size(T, m, n[, alg])` |
| `trtri!` | `trtri_workspace_size(T, n[, alg])` |
| `potri!` | `potri_workspace_size(T, n[, alg])` |
| `potrs!`, `getrs!` | `potrs_workspace_size(T, n, m[, alg])`, `getrs_workspace_size(T, n, m[, alg])` |
| `hegst!`, `sygst!` | `hegst_workspace_size(T, itype, n[, alg])` |
| `sycong!`, `hecong!`, `congruence!` | `sycong_workspace_size(T, trans, m, n[, alg])` |
| `sy2cong!`, `he2cong!` | `sy2cong_workspace_size(T, trans, m, n[, alg])` |
| `pocong!` | `pocong_workspace_size(T, m, n[, alg])` |
| `gemm3!` | `gemm3_workspace_size(T, order, m, p, q, n[, alg])` |
| `gemmw!` | `gemmw_workspace_size(T, m, n, k[, alg])` |
| `syrkw!`, `herkw!` | `syrkw_workspace_size(T, n, k[, alg])` |

`T` is the compute type. A query checks the algorithm as its kernel does for
arrays of element type `T`, and raises the kernel's `ArgumentError` for one
that the kernel rejects. The dimensions may have any `Integer` type;
negative dimensions and a size above `typemax(Int)` bytes raise an
`ArgumentError`. The queries of the blocked factorizations, of the LU and
QR pullbacks and of `Fast` congruences, which count blocks or select routes
in `Int`, also raise it for a dimension above `typemax(Int)`, which no array
has. The size includes the alignment slack, so a buffer
of that length at any address works. GEMM and SYMM queries can include
optional copies used for speed; these kernels also accept a buffer that
holds only their mandatory packed blocks, including with Fast. Widened
SYMM does not reserve the optional dense copy. A buffer below the mandatory
minimum raises an
`ArgumentError` before the output changes; a longer buffer is accepted. The
workspace is written during the call and must not be shared with another
active call or alias an operand.

With the default algorithms a workspace changes the speed only: a call with
the queried workspace gives the same bits as the call without one. Some
explicit algorithms need a workspace, such as `Packed` and the blocked
`geqrf!`; the docstring of each states what happens without one.

A buffer sized for the largest problem serves every smaller one:

```@example guide
nmax = 512
ws = zeros(UInt8, IB.gemm_workspace_size(Float64, nmax, nmax, nmax))
for n in (64, 128, 512)
    P, Q, R = rand(n, n), rand(n, n), zeros(n, n)
    IB.gemm!('N', 'N', 1.0, P, Q, 0.0, R, ws)
end
nothing # hide
```

A query without dimensions, such as `gemm_workspace_size(T[, alg])`, returns
a sufficient upper bound over all dimensions, so that one workspace per task serves
every call: the packed algorithms copy blocks of a fixed size. The queries of
`gemm!`, `symm!`, `syrk!`, `gemmt!`, `trsm!`, `potrf!`, `getrf!`, `trtri!`,
`potri!`, `potrs!` and `getrs!` have this form, except that of a widened
tiled `trsm!`; those of `gemv!`, `symv!`, `trsv!`, `syr!`, `trmm!`, `geqrf!`,
`hegst!`, the triple products and the pullbacks need the dimensions.

A `B` that many products share can be packed once: `pack_b(transB, B,
buffer[, alg])` copies `op(B)` into caller-owned bytes, `packed_b_size(T, k,
n[, alg])` of them, in the micro-panels of a `Packed` algorithm, and
`gemm!(transA, α, A, PB, β, C, ws)` reads them in place of `B`, with the bits
of the flag form with that algorithm. Its workspace holds the packed blocks
of `op(A)` only, `gemm_workspace_size(PB, m)` bytes. The calls only read the
packed operand, so tasks on several threads can share it; it holds the
bytes, not `B`, and stays valid while the bytes are not written.

```@example guide
Bs = rand(256, 64)
PB = IB.pack_b('N', Bs, zeros(UInt8, IB.packed_b_size(Float64, 256, 64)))
As, Cs = rand(100, 256), zeros(100, 64)
IB.gemm!('N', 1.0, As, PB, 0.0, Cs, zeros(UInt8, IB.gemm_workspace_size(PB, 100)))
Cs ≈ As * Bs                         # true
```

A triangle that many solves share is packed the same way:
`pack_triangle(side, uplo, transA, diag, A, buffer[, alg])` copies `op(A)`
into `packed_triangle_size(T, side, k[, alg])` bytes, and `trsm!(α, PA, B,
ws)` solves with it, with the bits of `trsm!(side, uplo, transA, diag, α, A,
B)` and a workspace of `trsm_workspace_size(PA, n)` bytes for the other
dimension `n` of `B`.

```@example guide
Ls = Matrix(LowerTriangular(rand(300, 300)))
for i in 1:300
    Ls[i, i] += 300
end
PA = IB.pack_triangle('L', 'L', 'N', 'N', Ls,
                      zeros(UInt8, IB.packed_triangle_size(Float64, 'L', 300)))
Xs = rand(300, 20)
IB.trsm!(1.0, PA, Xs, zeros(UInt8, IB.trsm_workspace_size(PA, 20)))
nothing # hide
```

## Algorithms

Every kernel takes an optional algorithm as its last argument. Without one
it uses `default_algorithm(kernel, args...)`, which depends only on the
kernel and the element types, never on the machine:

```@example guide
x = rand(1000)
IB.default_algorithm(IB.dotc, x, x)     # Vectorized{8, 4}()
IB.default_algorithm(IB.dotc, Float64)  # the same, from the element type
IB.dot(x, x, IB.Reference())            # the plain loops
```

`default_algorithm(kernel, T)` takes one element type for all the arrays, or
one type per array argument, so that an algorithm or a workspace can be
chosen before the arrays exist.

| Algorithm | Used by | Meaning |
| --- | --- | --- |
| `Reference()` | every kernel | plain loops with a stated order of operations; the default for element types without an optimized path |
| `Fast([profile]; ...)` | level 1/2 and batches, direct `gemm!`, `gemmt!`, `symm!`, `hemm!`, `syrk!`, `herk!`, `syr2k!`, `her2k!`, `geqrf!`, `trmm!`, `trsm!`, `potrs!`, `getrs!`, `potrf!`, `getrf!`, `trtri!`, `potri!`, direct pullbacks, weighted product, `gemm3!`, congruence and generalized reduction calls | the type-specific defaults for level 1/2 and matrix products, with alignment peeling of misaligned operands of `asum`, `nrm2`, `sumsq`, the dot products, `axpy_dot!`, and transposed `gemv!` and `trmv!`; QR/TRMM selection by shape and workspace may change accumulation order; `Fast(Tuned())` or `Fast(profile)` with the tiles of a profile in the level 3 selections |
| `Vectorized{W,U}()` | vector and matrix–vector kernels, `gemm!`, `trmm!`, `trtri!` | vectors of `W` elements, `U` vectors per step; reductions keep `U` accumulators |
| `Streaming{W,U}(min_bytes)` | `copy!`, `fill!`, `gemv!`, `gemv_batch!`, `symv!`, `hemv!` | non-temporal stores for copy and fill, or the column form of `gemv!`, above a size in bytes; `symv!` and `hemv!` run as with `Vectorized{W,U}()` |
| `Nrm2Sequential{W,U}()` | `nrm2`, `sumsq`, `nrm2_batch!` | another load schedule with the arithmetic of `Vectorized{W,U}` |
| `Unpacked{W,R,NR,KU,KB}()` | `gemm!`, `gemmt!`, `symm!`, `hemm!`, `syrk!`, `herk!`, `syr2k!`, `her2k!`, `trsm!`, `gemm3!`, the weighted products | register tiles of `R*W` rows and `NR` columns on the operands as stored |
| `Packed{W,R,NR,KU}(mc, kc, nc)` | the same, and `trmm!` | the same tiles on operands copied into packed blocks; needs a workspace; `trmm!` gives the bits of `Reference()` for every flag |
| `BySize(...)` | the same | the packed or the unpacked driver, by size and by the presence of a workspace; the default |
| `Sided(left, right)` | `trsm!`, `potrs!`, `getrs!` | separate algorithms for the two sides; the default of `trsm!` |
| `Blocked(nb, update, solve[, panel])` | `potrf!`, `getrf!`, `geqrf!`, `trtri!`, `potri!`, `hegst!`, `sygst!` | factorization by blocks of `nb` columns with the stated inner algorithms |
| `Unblocked(norm, product, update)` | `geqrf!` | QR column by column with the stated algorithms of `nrm2`, `gemv!` and `gerc!` |
| `Widened{F}(inner)` | supported reference, vector and tiled kernels; see [`Widened`](@ref) for combinations and exclusions | compute in `promote_type(F, T)` and round each output store to storage precision; blocks, rank-2k products and compositions can introduce multiple stores |
| `Tuned()` | `gemm!`, `symm!`, `hemm!`, `gemmt!`, `syrk!`, `herk!`, `syr2k!`, `her2k!`, `trsm!`, `trmm!`, `potrs!`, `getrs!`, `sycong!`, `hecong!`, also inside `Split`, and supported inner roles of `Blocked` | the measured profile of the machine (see below) |

An algorithm is a value: build it once and pass it to every call. Different
algorithms can give different bits; the docstrings state which parameters
change the order of the arithmetic. In particular `Vectorized{W,U}` with
another `W` or `U` changes the bits of a reduction, `Packed` with another
`kc` changes the bits of a product, and `Blocked` with another `nb` changes
the bits of a factorization. Tile shapes and the other cache blocks change
the speed only.

### Fast policy

[`Fast`](@ref) supports the public kernel families, their supported wrappers
and direct pullbacks. It reuses existing implementations and generic fallbacks.
Coverage does not imply a speedup for each call.

`Fast(gemv_batch_rows=r, gemm_dots_max=d)` controls two shape selections.
Shared-matrix GEMV batches use GEMM only with at least `r` output rows;
small-output GEMM uses inner products only when both output dimensions are
at most `d`. The defaults are 0 and 32. A zero `gemm_dots_max` disables inner
products for nonempty outputs. These values are explicit caller inputs, as
are the TRMM packing thresholds. For the measured M1 cases, a minimum of 65
batch output rows avoids the Float32 transposed regressions near order 64;
an output maximum of 16 for ComplexF32 or 31 for Float64 avoids the measured
larger-output GEMM regressions while retaining the smaller-output gains.
Measure neighboring shapes, layouts and caller counts before using these
values for another workload. The workspace and accuracy queries take the
same policy as execution.

A profile changes the tiles of a Fast policy while retaining its threshold
fields. Compare it with the same threshold fields when checking the stated
bit equality of profiled and unprofiled calls; changing a shape threshold
can select another arithmetic schedule.

| Family | Selection and constraints |
| --- | --- |
| Level 1, level 2 and serial batches | Existing defaults; batches resolve once outside the loop. `sumsq` uses the default norm schedule, and `nrm2_batch!` includes the output type in promotion. `asum`, `nrm2`, `sumsq`, the dot products, `axpy_dot!`, and `gemv!` and `trmv!` with `'T'` or `'C'` peel the elements before the first multiple of 64 bytes of a misaligned unit-stride operand, so that the vector loads after them do not cross cache lines: `asum`, `nrm2` and `sumsq` from 32 KiB (`PEEL_ASUM_BYTES`, `PEEL_NRM2_BYTES`), the dot products from `PEEL_DOT_BYTES ÷ U` per operand at the same offset (8 KiB for real types, 16 KiB for the complex types), `axpy_dot!` from `PEEL_AXPY_DOT_VECTORS` (128) vectors per operand at the same offset, and `gemv!` and `trmv!` for columns that all start at one offset, of `PEEL_GEMV_VECTORS` (16) vectors and more, `gemv!` in a matrix of `PEEL_GEMV_BYTES` (16 KiB) and more. The bits then depend on the address of the operand. Without such a head, `gemv!` with `'T'` or `'C'` of a unit-stride matrix takes the rows after the last vector of each column as a masked head when they are `GEMV_HEAD_ROWS` (4) or more, at every size, and a column of 4 to 15 rows as one masked vector of 16 lanes; the bits then differ from those of the default. `symv!` and `hemv!` with unit-stride `A` and `x` and a workspace, or `β == 0` and a unit-stride `y`, sum the products of each column with `x` in vector lanes, and `trsv!` with `'T'` or `'C'` and unit-stride operands solves from order 65 by blocks of 32 unknowns with the inner products of `gemv!`; both change the order of the sums, and on a Xeon W-2145 took 0.4 to 1.0 times the time of the default. `gemv_batch!` of at least 4 columns, with a near-square `op(A)`, a finite α and a real type, or ComplexF32 with `'T'` or `'C'`, runs as one `gemm!` (`GEMV_BATCH_GEMM_COLUMNS`) for at most 64 columns of `op(A)` with `'T'` and `'C'` (`GEMV_BATCH_GEMM_INNER`) and output columns under 256 bytes with `'N'` (`GEMV_BATCH_GEMM_N_BYTES`); the queries of `gemv!` cover its bound. `trmv!` and `trsv!` with `'T'` or `'C'` of Float32 and ComplexF32 take vectors of 8 lanes below orders 256 and 128 (`FAST_NARROW_ORDERS`). Below the sizes from which they peel, the real dot products, `asum` and `axpy_dot!` of unit-stride operands of at least one vector and a length that is not a multiple of the vector width add the elements after the last full vector as one vector with the other lanes zero in place of a serial tail, and `asum` takes four accumulators from 4 KiB (`FAST_ASUM_WIDE_BYTES`). The complex dot products of unit-stride operands from 7 elements (`FAST_INTERLEAVED_MIN`) accumulate the products of the interleaved components, with one fused multiply-add per product in place of two. |
| GEMM, structured matrix products and TRSM | Existing defaults, including their packing, triangle access, substitution order and generic fallbacks. SYMM/HEMM pack at every size when eligible and workspace is supplied. `trsm!` from the left with `Fast`, a BLAS type, a workspace, an order from `TRSM_FAST_ORDER` (512) and 32 to a quarter of the order columns solves by blocks of 64 rows with `gemm!` updates, and from the right with `op(A)` transposed and 32 to a quarter of the order rows by blocks of 64 columns, which changes the order of the sums. `gemm!` with `op(A)` transposed, `op(B) = B`, an inner dimension from 256, at most 32 rows and columns of `C` and an `A` of at most 512 KiB computes each element as an inner product of the `Vectorized` `gemv!` (`GEMM_DOTS_INNER`), and so does `gemm!` with `op(A) = A` and `op(B) = B` for one row of `C` whose row of `A` has unit stride, as in a `1 × k` `Matrix`; `syrk!`, `herk!` and `gemmt!` with the transposed flags and shapes compute the elements of their triangle so, Float64 of more than 4 rows from 512 steps (`RANK_K_DOTS_FLOAT64`). `geqrf!` from 512 rows takes the alignment heads in the reflector products of its unblocked panel (`QR_PEEL_ROWS`). |
| QR | With workspace and a BLAS element type, `blocked_geqrf(T)` with `qr_crossover`; without workspace, the unblocked default. |
| TRMM | Eligible real transposed left products pack from order `trmm_pack_order` (16) with at least `min(trmm_pack_columns, max(16, order ÷ 16))` columns for an upper triangular `op(A)` and `min(trmm_pack_columns, max(32, order ÷ 8))` for a lower one (`trmm_pack_columns` is 128). Other real transposed left products, with or without a workspace, take register tiles with the bits of the reference order up to order 256 for an upper `op(A)` and 192 with at least 12 columns for a lower one. Complex transposed left products avoid packing within `trmm_unpacked_max`, which is 0 (off) by default. Other calls retain the default choice. |
| Other factorizations, inverses and factor solves | Existing defaults; pivot, positivity, singularity and partial-output rules remain unchanged. `getrf!` of a BLAS type with at most 128 columns (64 for complex types) and at least as many rows factors by recursion (`RecursiveGetrf`), and `potri!` with `'L'` of Float32 and Float64 with a workspace multiplies by copied adjoints of the diagonal blocks (`TransposedLauum`); both change the order of the sums. |
| Weighted, triple and congruence products; generalized reductions | Existing compositions, explicit GEMM3 association and panel boundaries. `sycong!` and `hecong!` with arrays of one BLAS type take, with both orders at most 64, the triangle of `gemm3!` with the order `'L'` and the dense matrix of `A`, bit for bit, by tiles that read the triangle of `A` and store only the triangle of `C`, with other bits than the default, except for both orders at most 2, which take the reference loops, and a complex type at shapes with both orders at least 24 and one at least 40, listed in the `sycong!` docstring, which takes the composition, both with the bits of the default; at larger orders the split form of `Split` for a tall basis and otherwise panels of 1024 columns of `C`. The thresholds are fixed and listed in the `Fast` and `sycong!` docstrings. `Split(Fast())` keeps the split-triangle composition. `hegst!` and `sygst!` with arrays of one BLAS type take, from order 96 (`HEGST_FAST_ORDER`), the blocked reduction `Blocked(64, d, d)` with the tiles `d` of the policy, which has other bits and about half the multiplications of the composition. |
| Direct pullbacks | Existing derivative compositions. The QR pullback requires `primal_workspace=true` or `false` to reproduce the primal selection; factors and cotangents must have the same element type. |
| Prepacking | `pack_b` and `pack_triangle` resolve once and store a concrete packed algorithm. Triangle packing takes `Val('L')` or `Val('R')`; its size query also accepts a character. Reuse calls take the packed operand without another Fast argument. |

Use the policy in both execution and the matching workspace query. Queries
cover the selected implementation and its fallback; a type-only query can
reserve more than a mixed-type call uses. Accuracy queries conservatively
cover the selected paths. Enzyme rules accept Fast and Tuned as the primal
policy and resolve supported derivative algorithms separately; with Tuned
the derivative kernels take the default algorithms, and with a Fast profile
those of `Fast()`. Packing retains its
native-type restrictions and has no Enzyme rules.

`Fast(Tuned())` keeps these selections and routes and runs the measured
profile of [`tuned_profile`](@ref) wherever `Fast()` runs the default tile
of a level 3 kernel: the matrix products, TRSM and TRMM, the factor solves,
the weighted and triple products, the congruences on their composition and
split routes, the generalized reductions, the update and solve roles of
the factorizations and inverses, the panels of the inverses and the update
role of the blocked QR.
Congruences with both orders at most 64 take the composition with the
profile's tile instead of the small routes at the orders, most of them for
complex types, where it was faster with a measured profile, and the small
routes of `Fast()` at the others. Level 1 and 2 kernels, batches,
prepacking, pullbacks, the derivative kernels of the Enzyme rules, widened
policies and the `trmm!` role of the blocked QR select as `Fast()` does.
The profiles share `kc` ([`PROFILE_KC`](@ref)), so the bits are those of
`Fast()`, except those small congruences, which give the bits of the
default call; the accuracy queries are those of `Fast()`, and the
workspace queries take the profile's blocks and routes.
`Fast(p)` takes a `GemmProfile` `p` of a BLAS element type instead, such
as `tuned_profile(T)` obtained once, and resolves without dynamic dispatch
(see the profiles section below). A profile whose `BySize` algorithms
block `k` by another `kc` raises an `ArgumentError`.

`Blocked` and QR's `Unblocked` accept Fast in supported inner roles. Each role
resolves to its type-specific default before checking and sizing.
A QR panel resolves to the unblocked default; an inverse panel resolves to
the triangular default. The outer block size and crossover remain explicit;
inner Fast threshold fields do not override them. `Sided` resolves the policy
for each side of TRSM, including `Fast` and `Widened{F}(Fast())` sides and
in supported compositions.

### Widened Fast policy

`Widened{F}(Fast())` separates compute precision from algorithm selection.
It selects compute-type vector or tiled implementations where supported,
and widened reference implementations for other supported kernels and for
mixed or generic operands. It does not add widening to `rotg`, primal
factorizations or inverses, factor solves and their pullbacks, or QR
pullbacks. Native factorization inner roles cannot widen.

| Family | Precision and workspace |
| --- | --- |
| Dot products, GEMV and GEMV batches | Compute-type SIMD parameters for supported storage. Value reductions return the compute type; GEMV rounds each output once. |
| TRSV and TRMV | SIMD with workspace, widened reference otherwise. `trsv_workspace_size` includes the compute-type vector copy. TRSV rounds each solved unknown before later unknowns use it. |
| TRSV batches | Widened reference per column, with no workspace argument. |
| TRMM | SIMD with compute-type copies of A and B in workspace, widened reference otherwise. Each output is stored once; native Fast packing thresholds do not apply. |
| GEMM, SYMM/HEMM, rank-k, rank-2k and GEMMT | Compute-type matrix selection and block boundaries, also when some arrays already have the compute type. Storage rounding occurs per inner block, and rank-2k includes both products. Query [`storage_roundings`](@ref) for the conservative count. |
| TRSM | Compute-type sided tiled solve with workspace, widened reference otherwise. Matrix copies require a dimensioned workspace query. Each solved unknown rounds to storage before later unknowns use it. |
| TRMM and TRSM on arrays already in the compute type | The selection of `Fast()`, without compute-type copies. A workspace query for the compute type covers this selection and the widened one. |
| Pullbacks of GEMM, SYMM/HEMM, SYRK/HERK, TRSM and TRMM | The widened tiled algorithm for arrays of one storage type, with intermediates in the compute type; the widened reference for other arrays. Their workspace queries bound both. |
| Other supported kernels, compositions and pullbacks | Widened reference arithmetic, including `Split(Widened{F}(Fast()))`. Queries include compute-type intermediates. |

Derivative rules retain explicit widening in their products, reductions and
scalar contributions. Narrow tangent and cotangent arrays round when stored.
The forward rules of `trsm!`, `trsv!` and `trsv_batch!` form the
right-hand side of the tangent solve and solve it in the compute type, and
round the tangent to its storage type once.
The supported algorithm combinations and layout restrictions are listed in
[`Widened`](@ref) and the individual kernel docstrings.

```@example guide
policy = IB.Fast()
A = randn(96, 80)
tau = zeros(80)
ws = Vector{UInt8}(undef, IB.geqrf_workspace_size(Float64, 96, 80, policy))
IB.geqrf!(A, tau, ws, policy);
```

The policy changes algorithm selection, not the compute precision or the
handling of zero scalars and ignored triangles. Its result can differ from
the default's trailing bits and can depend on workspace availability. Keep
the policy and its fields with a recorded call. Its thresholds are explicit
inputs, not machine detection. The complex unpacked TRMM preference is off
by default; `Fast(trmm_unpacked_max=512)` enables that preference up to its
size limit. Performance depends on element type, shape, layout and target;
a measured advantage for one configuration does not establish a general
crossover.

For repeated symmetric or Hermitian matrix-vector products with nonzero
`beta`, reuse a workspace from `symv_workspace_size(T, n, alg)` as well.
That selects the column-accumulation path and avoids the extra matrix reads
of the no-workspace path. These kernels use their existing algorithms;
`Fast()` is not needed.

`Vectorized(T; bytes, unroll)` and `Streaming(T; bytes, unroll, min_bytes)`
give the lanes from the bytes of a vector for the element type `T`, and
`BySize(unpacked, packed; a_columns, a_rows, both, ...)` names its
thresholds:

```@example guide
IB.Vectorized(Float32; bytes = 32, unroll = 4)   # Vectorized{8, 4}()
```

`Widened` can compute Float16 data in Float32, or Float32 data in Float64.
Dot products convert on load; other kernels may need workspace copies:

```@example guide
h = Float16.(rand(1000))
IB.dot(h, h, IB.Widened{Float32}(IB.Reference()))   # a Float32 result
```

Over the packed `gemm!` it converts the operands while it packs them:

```@example guide
H = Float16.(rand(200, 200))
wide = IB.Widened{Float32}(IB.default_algorithm(IB.gemm!, Float32))
wsh = zeros(UInt8, IB.gemm_workspace_size(Float16, 200, 200, 200, wide))
IB.gemm!('N', 'N', 1, H, H, 0, similar(H), wsh, wide)   # computed in Float32
nothing # hide
```

## Profiles tuned to a machine

The defaults use one portable register tile on every machine, so that a
default call gives the same bits everywhere. A profile supplies tiles and
thresholds for a register file; it changes the speed and keeps the bits of
the default, because all profiles share the inner block `kc = 256`:

```@example guide
p = IB.gemm_profile(Float64, :avx512)    # also :avx2 and :neon
A, B, C = rand(256, 256), rand(256, 256), zeros(256, 256)
ws = zeros(UInt8, IB.gemm_workspace_size(Float64, 256, 256, 256, p.bysize))
IB.gemm!('N', 'N', 1.0, A, B, 0.0, C, ws, p.bysize)
nothing # hide
```

The register-file names select tables; no kernel detects the machine.
`gemm_profile(T, :default)` is the profile of the default algorithms. The
entries of the tables for one element type are `gemm_tiles(T, file)`,
`trsm_left_tile(T, file)`, `gemm_row_block_bytes(T, file)`,
`gemm_thresholds(T, file)` and `trsm_thresholds(T, file)`.
`measure_gemm_profile(T)` times the candidate tiles on the running machine
and returns a profile and the timings. `tuned_profile(T)` measures once per
process and element type and caches the result, and `Tuned()` uses that
profile. `Tuned()` can allocate and dispatch dynamically at each call, so
resolve the profile at setup and pass its algorithm in loops:

```julia
alg = IB.tuned_profile(Float64).bysize     # measures once, at setup
# ... later, inside the hot loop:
# IB.gemm!('N', 'N', 1.0, A, B, 0.0, C, ws, alg)
```

The factorizations take the profile's algorithms as the inner algorithms
of `Blocked`; for `potrf!` and `getrf!` these give the bits of the default
call (see the section on factorizations).

`Fast(Tuned())` combines the profile with the selections of [`Fast`](@ref):
the routes of the congruences, the packing rule of TRMM, the update role of
QR and the roles of the factorizations take the profile's tiles. It
resolves at each call as `Tuned()` does and can allocate small boxes of
scalars, results and the policy; calls whose selections build algorithms
from the profile, such as the factorizations, resolve it once behind a
function barrier. `Fast(tuned_profile(T))` is the same policy with the
profile as a value of concrete type; passed across a function barrier, its
calls resolve at compile time and allocate nothing:

```julia
policy = IB.Fast(IB.tuned_profile(Float64))   # measures once, at setup
ws = zeros(UInt8, IB.sycong_workspace_size(Float64, 'T', m, n, policy))
run_loop(policy, ws, data)   # a function specialized on typeof(policy)
```

## Reproducibility

For the same inputs, the same algorithm and parameters, and the same
floating-point environment, an algorithm that does not contain Fast returns the same bits on every call
and on every machine, including x86 and AArch64, with or without hardware
fused multiply-add. The only exception is the sign and payload of a NaN that
arithmetic produces. The default parameters are the same on every machine,
so a default call gives the same bits everywhere.

Fast permits reassociation and trailing-bit differences across targets,
layouts, workspace choices and package versions. This exception also applies
to Fast inside a precision wrapper or a composition. It does not permit lower
compute precision, approximate division, ignored NaNs, flushed subnormals or
unscaled norms. Structural, zero-scalar, pivot and partial-output contracts
still apply; integer overflow and dual-number branches keep their own rules.
Accuracy bounds, residuals and derivative identities test Fast correctness.
Choose an explicit reproducible algorithm when portable bits are required.

The floating-point environment means round-to-nearest and gradual
underflow on every thread that calls a kernel. Julia uses this environment
unless code calls `set_zero_subnormals(true)` or changes the rounding mode;
the kernels neither check nor change it. `check_environment()` checks the
calling thread, and `check_environment(threads = true)` also each thread of
the default pool, at setup:

```@example guide
IB.check_environment(threads = true)
```

Results differ from another BLAS library in the last bits, because the
order of the operations differs. The order of each InnerBLAS kernel is
stated in its docstring and in the reference loops of `src/reference/`.

## Element types

| Element types | Paths |
| --- | --- |
| `Float32`, `Float64`, `ComplexF32`, `ComplexF64` | vectorized and blocked paths, all kernels |
| `Float16`, `ComplexF16`, `BigFloat` | reference paths; `Widened` for a wider compute type; the factorizations, inverses and solves for `Float16` and `ComplexF16`, in that type |
| machine integers and their complex types | reference paths with wrapping arithmetic, or checked (`Checked()`, an `OverflowError` at an overflow) or saturating (`Saturating()`) arithmetic; not the solves or the factorizations |
| `Rational` | reference paths with checked arithmetic; not the solves or the factorizations |
| ForwardDiff dual numbers | reference paths, after `using ForwardDiff`, which loads a package extension; the factorizations, inverses and solves except `geqrf!` for real duals |
| `BFloat16` | after `using BFloat16s`, which supplies its conversions: the BLAS kernels with `Widened{Float32}(Reference())`, and the widened vectorized and tiled algorithms with `Widened{Float32}` |
| mixed element types | reference paths in the promoted type |

BFloat16s.jl rounds a Float32 value to BFloat16 to nearest even on every
machine, but a Float64 value by the instruction of the target, which on
x86-64 rounds through Float32, twice; a compute type of Float32 gives
BFloat16 results that are the same on every machine.

A kernel allocates nothing for element types whose arithmetic does not
allocate. `BigFloat` arithmetic allocates, so the reference paths for it
allocate what its arithmetic allocates; its precision and rounding mode
determine the results. The compositions that keep an intermediate in their
workspace, the congruences, the weighted and cross-basis products, the
reductions of the generalized eigenproblem and most pullbacks, allocate
arrays for it instead when the compute type is not a bits type, since the
workspace is bytes; for `BigFloat` this costs little beside the allocation
of every operation, and the workspace argument and its query stay the
same.

The ForwardDiff extension propagates the partials of dual numbers in the
order of the reference loops. A dual scalar whose partials the compute type
cannot hold, such as a dual `α` with arrays of plain floats, is rejected
before any write. The pivot tests of the factorizations and inverses and the
pivot search of `getrf!` read the value of a dual, so the pivots and the
status are those of the values, which match the call on the values with the
reference algorithm bit for bit.

## Threaded code

Kernels never start tasks or threads; each call runs on its calling thread.
Give each task its own output and its own workspace, and share the read-only
inputs:

```@example guide
A = rand(500, 500)
xs = [rand(500) for _ in 1:8]
ys = [zeros(500) for _ in 1:8]
Threads.@threads for i in 1:8
    IB.gemv!('N', 1.0, A, xs[i], 0.0, ys[i])
end
nothing # hide
```

With workspaces, allocate one per task before the loop:

```@example guide
n = 256
Bs = [rand(n, n) for _ in 1:4]
Cs = [zeros(n, n) for _ in 1:4]
A = rand(n, n)
bytes = IB.gemm_workspace_size(Float64, n, n, n)
wss = [zeros(UInt8, bytes) for _ in 1:4]
Threads.@threads for i in 1:4
    IB.gemm!('N', 'N', 1.0, A, Bs[i], 0.0, Cs[i], wss[i])
end
nothing # hide
```

Each result is bitwise identical to the same call made alone. Blocking a
larger problem across tasks is up to the caller; for example, the rows of
a product can be split into blocks, each computed by `gemm!` on views, and
the bits of each element do not depend on the split.

The package image precompiles a declared core set of default and Fast calls
for the four BLAS types on `Vector` and `Matrix` arguments. It also covers
Float32 and Float64 right-side TRSM with the explicit NEON profile and normal
or transposed flags, and real transposed left TRMM with a workspace and
`Fast()` or `Fast(trmm_pack_columns=32)`, and some default calls on views:
columns and blocks of a matrix, and rows of a matrix for the rank-one and
rank-two updates and the triangular matrix-vector kernels with a workspace
(see [Compilation and startup](compilation.md)). Other argument types and explicit
algorithms can compile at their first call. Warm the exact entry during setup
when first-call latency matters, and restore an in-place operand afterward:

```@example guide
function right_solve!(alg, ws, A, B)
    IB.trsm!('R', 'L', 'N', 'N', 0.75, A, B, ws, alg)
end

# Name the table selected for the application's code and workload.
alg = IB.gemm_profile(Float64, :neon).trsm
A = fill(0.01, 33, 33)
for i in 1:33
    A[i, i] = 2.0
end
B = ones(8, 33)
ws = Vector{UInt8}(undef, IB.trsm_workspace_size(Float64, 'R', 8, 33, alg))
initial_B = copy(B)
right_solve!(alg, ws, A, B)
copyto!(B, initial_B)
# Repeated work uses the same concrete algorithm and private workspace.
right_solve!(alg, ws, A, B)
nothing # hide
```

The repository helper `bench/profile_preparation.jl` supplies
`prepare_trsm!(...; register_file)` and `prepare_trmm!(...; policy)` for this
setup. They return an algorithm and a private workspace after warming the
exact entry and restoring `B`. Run preparation for each caller before its
repeated work. The table, policy, flags, scalar types and array layouts remain
application choices.

## Accuracy queries

Each kernel states a bound on its rounding error. Two functions give its
parameters for a given algorithm, element type and dimensions:

- `rounding_depth(kernel, alg, T, dims...)`: the depth `D`, the largest
  number of roundings on a path from an exact term to an output element;
- `underflow_weight(kernel, alg, T, scalars..., dims...)`: the weight `μ` of
  the underflow term.

For a product, the computed element `ĉ` satisfies
`|ĉ - c| ≤ K γ(D) S + (1 + γ(D))/2 · μ η`, where `γ(D) = D u / (1 - D u)`,
`u = eps(real(T))/2`, `η` is the smallest positive subnormal number,
`S = |α| |op(A)| |op(B)| + |β| |C|`, and `K` is 1 for real data and `√2` or
2 for complex data. The
[theory](https://github.com/KaiKLange/InnerBLAS.jl/blob/main/doc/theory/theory.tex)
derives these bounds.

```@example guide
IB.rounding_depth(IB.gemm!, IB.Reference(), Float64, 100, 100, 50)   # 51
```

## Errors

The entry point of each kernel checks its arguments before it writes
anything:

- a `DimensionMismatch` for operands whose sizes do not fit;
- an `ArgumentError` for an invalid flag, an abstract or union element type,
  offset axes, a complex scalar for real data, an output that cannot hold
  the result type, an algorithm the kernel does not accept, an element type
  the kernel does not support, or a workspace that is too short.

A failed check leaves every argument unchanged. Arithmetic that raises an
error itself, such as the checked arithmetic of `Rational`, can leave a
partial output.

See [Compilation and startup](compilation.md) for cached call coverage, explicit
setup and warming, CPU targets, and compilation measurements.
