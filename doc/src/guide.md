# User guide

```@meta
CurrentModule = InnerBLAS
```

InnerBLAS provides dense linear-algebra kernels for code that runs its own
threads. Kernels run on the calling thread and use caller-owned scratch memory.
With concrete algorithms, sufficient workspace and non-allocating element
arithmetic, their numerical work allocates nothing. Ordinary primal calls
without an algorithm use `Fast`, which selects a schedule and
permits reassociation within the precision and structural contracts.
Explicit algorithms without `Fast` reproduce the same bits for fixed inputs,
parameters and floating-point environment, except arithmetic NaN signs and
payloads. The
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

For repeated GEMM calls, the application can measure a register profile
once and allocate scratch space for the dimensions it will use:

```julia
B = [2.0 0.0; 1.0 2.0]
C = similar(A)
policy = IB.Fast(IB.tuned_profile(Float64))
m, k = size(A)
n = size(B, 2)
ws = zeros(UInt8, IB.gemm_workspace_size(Float64, m, n, k, policy))
IB.gemm!('N', 'N', 1.0, A, B, 0.0, C, ws, policy)
```

`Fast` permits differences in the last bits between machines, layouts and
releases. For reproducible arithmetic, pass `IB.default_algorithm(kernel, T)`.
See [Reproducibility](@ref) and [Profiles tuned to a machine](@ref).

Kernels whose names end in `!` overwrite their output in place, as in the
BLAS, and return it: one array for most of them, both vectors for `swap!`
and `rot!`, the matrix with a status for `potrf!`, `trtri!` and `potri!`,
the factors, pivots and status for `getrf!`, and the factor with `tau`
for `geqrf!` (the table of the
factorizations below). The other kernels return a value.

## Conventions

The following terms distinguish the choices that a call makes:

| Term | Meaning |
| --- | --- |
| Algorithm | An explicit arithmetic schedule and its parameters, such as `Vectorized` or `Packed`. Reproducible algorithms fix the arithmetic order for their documented inputs. |
| Profile | A collection of algorithms and parameters for a named register file or a measured workload. A profile is selected during setup and passed to kernels. |
| Fast policy | An explicit permission to select among schedules and to change trailing bits. It retains the precision, access, numerical and structural contracts described in [Fast policy](fast_policy.md). |
| Storage type / compute type | An array's element type / the type used for arithmetic. A store converts the result to the destination's storage type. `Widened` changes the compute type explicitly. |
| Workspace / packed operand | Scratch memory written during a call / a reusable preprocessed input that later calls only read. Concurrent calls need separate workspaces but may share a packed operand. |
| Register tile / row block / cache block | Outputs accumulated together in registers / rows loaded together within a tile / a larger operand region reused by the driver. These choices can affect access or arithmetic order; each algorithm states which. |
| Unit stride | Adjacent stored elements. A matrix with unit first stride has contiguous columns; successive columns need not be adjacent. |
| Caller / calling thread | The code invoking a kernel / the thread on which the invocation runs. Kernels do not start threads. |
| Transpose / conjugate transpose | Exchange rows and columns / exchange rows and columns and conjugate the entries. They agree for real data. |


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
are not read. With `α = NaN` every written element is NaN. With `α = ±Inf`
an element is ±Inf or NaN: a blocked product scales the sum of each block of
the inner dimension, and scaled block sums of opposite sign give NaN where
the reference algorithm gives ±Inf.

**Element types.** A kernel computes in `T`, the promotion of the element
types of its array arguments. A real scalar converts to `real(T)` and stays
real; a complex scalar converts to `T`. A complex scalar with a nonzero
imaginary part is rejected for real data, and so is a complex result for a
real output. A real-only scalar, such as β in a Hermitian rank update, must
have zero imaginary part before conversion, even on ComplexF32 arrays.
Arrays need concrete element types and one-based axes.

**Aliasing.** Arrays that a kernel only reads may share memory with each
other, wholly or in part, and give the bits of separate copies, except that
`Fast` can select by address. The same array for `V` and `U` of
[`gemm3!`](@ref) gives the congruence `op(U)*A*op(U)` of a general `A`, and
the same array for `A` and `B` of [`gemm!`](@ref) with `transB = 'C'`
gives `A*Aᴴ`. An array that a kernel writes, its output, an operand updated
in place or a workspace, must not share memory with another argument unless
a docstring says so. Aliasing is not checked, except that a written array
whose own elements share memory, such as a view with a range of step 0,
raises an `ArgumentError`.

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
With `Reference` or `Vectorized`, `axpy_dot!` gives the bits of `axpy!`
followed by `dotc(z, y)` with the same algorithm. `Fast` may change the
reduction order. The call can use `y` itself for `z`.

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
sets `r[j]` to the norm of `X[:, j]`. With reproducible algorithms each
problem gives the bits of its corresponding single call. `Fast` may select
a different schedule, such as GEMM for a block of GEMV right-hand sides.
Both forms run on the calling thread.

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
and `gemm!` beside it apply with the same bits. For `trans = 'N'`, orders
`m` and `n` of at most 64 and one BLAS element type, the default runs the
register tiles of the small `Fast` routes instead, except at the complex
orders where `Fast` composes: they compute `(U*A)*op(U)` in the order of
the composition, with its bits, and skip the entry checks and packing of
the composed calls. The workspace query covers these tiles. `Split(inner)` is the
explicit split `A = H + Hᴴ` with the diagonal of `H` halved: one `trmm!`
and one `her2k!` or `syr2k!`, fewer flops when the order of `A` exceeds
that of `C`, with other bits; `Fast()` selects it for arrays of one BLAS
element type when the order of `C` is a small enough fraction of a large
enough order of `A` ([Fast policy reference](fast_policy.md)). The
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
optional for the others. Workspace lets eligible products pack operand blocks
for reuse. With a workspace, the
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
Each pullback composes kernels with an explicit algorithm. Reproducible
algorithms give reproducible gradients under the same floating-point
conditions as the primal; a pullback containing `Fast` permits reassociation.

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
`symm_pullback_workspace_size` (also `hemm_pullback_workspace_size`) and
`syrk_pullback_workspace_size` (also `herk_pullback_workspace_size`). The pullbacks of `potrs!` and `getrs!`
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

Scalar cotangents use these kernels with the arrays viewed as vectors:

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

Loading Enzyme or EnzymeCore enables differentiation of the vector kernels (`dot`, `dotc`, `dotu`, `nrm2`, `asum`,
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
`trmv!`, `trsm!` and `trmm!`. The `congruence!` wrapper uses the rule
for its symmetric or Hermitian flag form. The rules use the package’s arithmetic kernels.

In the direct reverse rules for `syr!`, `her!`, `syr2!` and `her2!`, a dense
Float64 or ComplexF64 triangle and vector use one structured product plus
a diagonal correction. The correction counts the diagonal once for each
of the two contributions. Other layouts and precisions use two triangular
products.

Use `nrm2` to differentiate norms and ordinary matrices to differentiate
products. `sumsq` has no rule. Packed operands raise `ArgumentError` under
differentiation. Enzyme differentiates scalar `rotg` directly. The Enzyme rule for `asum` uses the sign of each
real component and assigns zero derivative at zero. ForwardDiff follows its
`abs` rule, which gives derivative +1 at positive zero for a unit tangent. The Cholesky and LU rules preserve the integer status
returned with the factors. The QR rule returns the factor array and the
reflector coefficients.

Forward rules propagate tangents. Reverse rules use the pullbacks above
and include active scalars. For a constant triangle they compute only the
right-hand-side cotangent. Hermitian scalar tangents follow the primal scalar roles: both scales in
`herk!`, `herkw!`, `hecong!` and `pocong!`, and only `β` in `her2k!` and
`he2cong!`, must be real before conversion. Their cotangents have zero
imaginary part. Widened forward rules accumulate the contributions to an
output tangent in compute precision before storing it in the shadow. Those
of `gemm!`, `trmm!` and `trsm!` keep the tiles of a widened tiled algorithm;
the other widened forward rules, `symm!`, `hemm!` and the rank-k products
among them, compute each tangent term with the widened reference loops:
for `symm!` of order 500 a tangent then takes about 50 times the time of the
primal call.
Triple-product rules apply the product rule with matrix products,
diagonal weighting and triangular solves. They retain diagonal vectors and
triangular factors as structured data and share repeated factor snapshots
within a call. Their derivative arithmetic has its own explicit association.

Array activity can be `Const`, `Duplicated` or `BatchDuplicated`; scalar
activity can also be `Active`. If one array appears in several read-only
roles, it has one shadow: forward rules use that tangent in each role, and
reverse rules add each role's cotangent to it. Batch activity evaluates the
primal once, then computes each direction using the width-one derivative
rules.

A reverse rule saves inputs that the primal or later writes would overwrite
before the pullback reads them. For example, active `β` needs the old output.
Rules also allocate their pullback workspaces. These snapshots and workspaces
belong to the derivative rule; the called kernels retain their allocation
contract.

Derivative rules separate the primal's compute precision from the algorithm
used for derivative products. Supported explicit widening is retained, often
through a widened reference composition. Matrix-product and triangular rules
adapt the selected algorithm to their pullbacks; vector rules use default
kernels or the explicit precision policy. QR reverse reconstructs the selected
`Unblocked` or `Blocked` schedule, including workspace availability and the
Fast crossover. Explicit blocked QR requires a workspace in both primal and differentiated calls.

- The QR forward rule differentiates the signed column norm using scaled
  products and forms the reflector coefficient tangent without squaring
  that norm. It follows the primal branch and requires usable primal factors.
- Forward and reverse rules for `nrm2_batch!` divide by the column norm
  in its compute type, before conversion to the output element type.
  A true zero column contributes zero in both modes.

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
and `herk!` and the algorithm `update`. The solves `potrs!` and `getrs!`
overwrite the right-hand sides in `B`. Their substitutions follow the
reference order. `hegst!` and `sygst!` apply two calls of `trsm!` (`itype` 1) or of
`trmm!` to the full matrix of `A` in their required workspace, which also
holds the workspace of those calls, and store its triangle; this costs
twice the multiplications of LAPACK's reduction.
`Blocked(nb, update, solve)` is that reduction, an explicit choice with
other bits: blocks of `nb` columns in place, with `hemm!` and `her2k!` by
`update` and `trsm!` or `trmm!` by `solve` beside each diagonal block.

The default updates of `potrf!` and `getrf!` use a portable register tile.
A profile supplies alternative tiles for the update and solve. With the default
factorization block size, `nb <= kc`, so those tile choices preserve the
arithmetic of each update and the bits of the default factorization. Resolve
the profile during setup when these operations are repeated:

```julia
p = IB.tuned_profile(Float64)     # measures once, at setup
alg = IB.Blocked(IB.DEFAULT_FACTORIZATION_NB, p.bysize, p.trsm)
ws = zeros(UInt8, IB.potrf_workspace_size(Float64, n, alg))
IB.potrf!('L', A, ws, alg)        # the bits of IB.potrf!('L', A)
```

`Blocked(DEFAULT_FACTORIZATION_NB, Tuned(), Tuned())` resolves the profile
inside each call and can allocate. Pass a concrete `Blocked` value through a
function boundary for allocation-sensitive work. `Fast(Tuned())` also uses the
profile, with the additional schedule choices allowed by Fast.

For `geqrf!`, `vectorized_geqrf(T)` composes the vectorized `nrm2`, `gemv!`
and `gerc!` column by column without a workspace; `blocked_geqrf(T)` groups
reflector applications into matrix products and requires a workspace: a call
with it and without one raises an `ArgumentError`. For an element type
other than the BLAS types both are `Reference()`. The two schedules can
produce different bits. `Fast`, and so a call without an algorithm, takes the blocked
schedule when it has a workspace, its own or that of its task, and the
vectorized one otherwise. Both can be named explicitly:

```@example guide
A = rand(300, 300)
tau = zeros(300)
alg = IB.blocked_geqrf(Float64)
ws = zeros(UInt8, IB.geqrf_workspace_size(Float64, 300, 300, alg))
IB.geqrf!(A, tau, ws, alg)
nothing # hide
```

## Workspace

Kernels take scratch memory from the caller. A workspace is a `Vector{UInt8}`,
a `Memory{UInt8}`, or a contiguous view of either. The companion query returns
the required byte count for the dimensions and algorithm.

Level 3 kernels with an optional workspace can borrow a byte vector from
the calling task when the arrays share one BLAS element type and the call
uses `Fast` or omits the algorithm. `Widened{F}(Fast())` on arrays of one
BLAS type that it keeps takes the selection of `Fast` in `symm!`, `hemm!`,
`syrk!`, `herk!`, `syr2k!`, `her2k!`, `gemmt!`, `trmm!` and `trsm!`, and
borrows as `Fast` does. The usual threshold is
`TASK_WORKSPACE_WORK` elementary products. For `syrk!`, `herk!`, `syr2k!`,
`her2k!` and `gemmt!` the threshold is eight times as large, counting
`n*n*k` products. Symmetric and Hermitian products with unprofiled Fast
borrow below that threshold on `Matrix` operands and, on AArch64, on strided
matrices with row stride two, from orders that depend on
the architecture, the side, the element type and the other dimension of the
product, listed in the
[Fast policy reference](fast_policy.md). A task allocates the vector on first use and grows it
when it needs more bytes. Give each caller a workspace of sufficient size
to avoid those allocations. Compositions with a non-bits compute type such
as `BigFloat` still allocate typed intermediates. See [Element types](@ref).

On x86-64, `gemm!` without an algorithm has two register tiles: the default
tile and a tile for 32 registers of 64 bytes (`PLAIN_WIDE_TILE`). The first
call without an algorithm and without a workspace of a process, for each BLAS
element type, times both on a small product, about a millisecond, and
allocates the operands of that timing. Later calls of `gemm!` without an
algorithm use the wide tile on eligible shapes when its measured time is
below 90% of the default tile's time. The rule in the docstring of
`PLAIN_WIDE_TILE` gives the shape and flag criteria. Both tiles give the same bits, so the choice changes the speed only.
A call with a workspace never times: it uses the choice of an earlier call,
or the default tile. An explicit algorithm bypasses this tile choice.
`Tuned()` has its own process-local profile cache.


| Kernels | Query |
| --- | --- |
| `gemv!` | `gemv_workspace_size(T, m, n[, alg])` |
| `gemv_batch!` | `gemv_batch_workspace_size(T, m, n, b[, alg])` |
| `symv!`, `hemv!` | `symv_workspace_size(T, n[, alg])`, `hemv_workspace_size` |
| `trsv!`, `trmv!` | `trsv_workspace_size(T, n[, alg])`, `trmv_workspace_size` |
| `syr!`, `her!`, `syr2!`, `her2!` | `syr_workspace_size(T, n[, alg])`, `her_workspace_size`, `syr2_workspace_size`, `her2_workspace_size` |
| `gemm!` | `gemm_workspace_size(T, m, n, k[, alg])` |
| `symm!`, `hemm!` | `symm_workspace_size(T, side, m, n[, alg])`, `hemm_workspace_size` |
| `syrk!`, `herk!` | `syrk_workspace_size(T, n, k[, alg])`, `herk_workspace_size` |
| `gemmt!`, `syr2k!`, `her2k!` | `gemmt_workspace_size(T, n, k[, alg])`, `syr2k_workspace_size`, `her2k_workspace_size` |
| `trsm!` | `trsm_workspace_size(T, side, m, n[, alg])` |
| `trmm!` | `trmm_workspace_size(T, side, m, n[, alg])` |
| `potrf!` | `potrf_workspace_size(T, n[, alg])` |
| `getrf!` | `getrf_workspace_size(T, m, n[, alg])` |
| `geqrf!` | `geqrf_workspace_size(T, m, n[, alg])` |
| `trtri!` | `trtri_workspace_size(T, n[, alg])` |
| `potri!` | `potri_workspace_size(T, n[, alg])` |
| `potrs!`, `getrs!` | `potrs_workspace_size(T, n, m[, alg])`, `getrs_workspace_size(T, n, m[, alg])` |
| `hegst!`, `sygst!` | `hegst_workspace_size(T, itype, n[, alg])`, `sygst_workspace_size` |
| `sycong!`, `hecong!`, `congruence!` | `sycong_workspace_size(T, trans, m, n[, alg])`, `hecong_workspace_size`, `congruence_workspace_size` |
| `sy2cong!`, `he2cong!` | `sy2cong_workspace_size(T, trans, m, n[, alg])`, `he2cong_workspace_size` |
| `pocong!` | `pocong_workspace_size(T, m, n[, alg])` |
| `gemm3!` | `gemm3_workspace_size(T, order, m, p, q, n[, alg])` |
| `gemmw!` | `gemmw_workspace_size(T, m, n, k[, alg])` |
| `syrkw!`, `herkw!` | `syrkw_workspace_size(T, n, k[, alg])`, `herkw_workspace_size` |

Every kernel with a workspace has a query under its own name. Kernels of
one family share the query: the names of a row that shows one argument list
are the same function, and an error message of the query carries the first
name. `potrs_workspace_size` and `getrs_workspace_size` are separate
functions with the same arguments: they take the order `n` before the number
of right-hand sides `m`, as LAPACK orders `n` and `nrhs`.

Pass the promoted array element type as `T`. Without widening this is the
compute type; a `Widened` query derives its wider compute type from `T`.
A query checks the algorithm as its kernel does for arrays of element type `T`, and raises the kernel's `ArgumentError` for one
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

A query without an algorithm sizes the corresponding call. Use the same
algorithm for both when selecting one explicitly. Most kernels require the
full queried size when a workspace is supplied. A kernel that supports
optional buffers or a smaller-workspace schedule states its minimum in its
docstring. `Packed` GEMM and explicit `Blocked` QR require a workspace.

For a known set of problem sizes, take the largest of their byte counts:

```@example guide
orders = (64, 128, 512)
bytes = maximum(n -> IB.gemm_workspace_size(Float64, n, n, n), orders)
ws = zeros(UInt8, bytes)
for n in orders
    P, Q, R = rand(n, n), rand(n, n), zeros(n, n)
    IB.gemm!('N', 'N', 1.0, P, Q, 0.0, R, ws)
end
nothing # hide
```

A query without dimensions, such as `gemm_workspace_size(T[, alg])`, returns
a sufficient upper bound over all dimensions, so that one workspace per task serves
every call covered by that query: the packed algorithms copy blocks of a fixed size. The queries of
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
ws)` follows the substitution order of `Reference()`. The workspace size is
`trsm_workspace_size(PA, n)` bytes for the other dimension `n` of `B`.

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

Most primal kernels take an optional final algorithm. Omitting it selects `Fast()`, which selects among the algorithms below by dimensions,
element types, layout and workspace. `default_algorithm(kernel, args...)` is
the reproducible default of a kernel, called "the default" in this guide; it
depends only on the kernel and the element types, never on the machine:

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

Pass [`Fast`](@ref) when a call may use a different arithmetic schedule to
improve performance. It supports the public kernel families, supported
wrappers and direct pullbacks, with generic fallbacks. It preserves compute
precision, robust arithmetic, exceptional values, zero-scalar access,
structure, pivot rules and partial-output behavior. It permits trailing-bit
differences across targets, layouts, operand addresses, workspaces and package
versions, including inside a wrapper or composition.

The policy's fields control selection. For example,
`Fast(gemv_batch_rows=r, gemm_dots_max=d)` sets the minimum output rows for
converting an eligible GEMV batch to GEMM and the maximum output dimensions
for GEMM's inner-product schedule. A zero `gemm_dots_max` disables that schedule
for nonempty outputs. Other fields control QR and TRMM choices. Use the same
policy for execution, workspace queries and accuracy queries.

`Fast(p)` uses a concrete profile `p` in supported matrix roles.
`Fast(Tuned())` obtains a cached measured profile and can allocate while
resolving it. For repeated calls, resolve the profile during setup and pass
`Fast(p)` through a function boundary. A profile changes register tiles and
cache parameters; it does not replace the policy's threshold fields.

The [Fast policy reference](fast_policy.md) describes the selection rules,
profile restrictions, inner roles and prepacking. Performance depends on the
workload and target; compare the selected policy with the default on the
shapes, layouts and caller counts that matter to the application.

### Widened Fast policy

`Widened{F}(Fast())` chooses the compute type before selecting a schedule.
When widening preserves the storage type, homogeneous BLAS ASUM, NRM2, SYMV
and HEMV use ordinary Fast. ComplexF32 and ComplexF64 dot products do the
same. With a workspace, these SYMV and HEMV calls need the native size that
`symv_workspace_size` returns for the widened policy; a shorter buffer
raises an `ArgumentError`. TRSV, TRMV, TRMM and TRSM also take the ordinary
Fast selection when the widening keeps the promoted array type, and so do
SYMM, HEMM, the rank-k and rank-2k products and GEMMT on arrays of one BLAS
type that the widening keeps. The remaining supported vector and matrix
paths select their widened implementation or widened Reference. Widening is unsupported for scalar `rotg`, primal
factorizations and inverses, factor solves and their pullbacks, and QR
pullbacks.

Workspace may hold compute-type copies of operands or intermediates. Stores
convert to the output's storage type. A triangular solve rounds each solved
unknown before later unknowns use it; a blocked product can store each output
more than once. Use [`storage_roundings`](@ref) with the selected algorithm to
account for these conversions. Derivative rules retain explicit widening,
and tangent or cotangent arrays round when stored.

See [`Widened`](@ref) and [Fast policy](fast_policy.md) for the supported
combinations, workspace requirements and layout restrictions.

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
inputs, not machine detection. Performance depends on element type,
shape, layout and target; a measured advantage for one configuration does
not establish a general crossover.

For repeated symmetric or Hermitian matrix-vector products with nonzero
`beta`, reuse a workspace from `symv_workspace_size(T, n, alg)` as well.
That makes column accumulation available at the sizes where it is selected,
avoiding the extra matrix reads of the row-block path. The default algorithms
already support this workspace choice.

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

The algorithms of `default_algorithm` use one portable register tile on every
machine, so that they give the same bits everywhere, and `Fast()` uses the
same tile. The supplied profiles provide
tiles and thresholds for named register files. Their `BySize` choices preserve
the default arithmetic because they share its inner block `kc = 256`:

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
arithmetic produces.

Code compiled for a target without hardware fused multiply-add, such as the
generic `x86-64` target, calls the library routine `fma` once per product.
Julia loads the software routine of its own math library for it: about 58 ns
per `Float64` product and 2.6 ns per `Float32` product on a Xeon W-2145, so
that a `Float64` `gemm!` takes 2000 to 3000 times the time of OpenBLAS. The
bits are those of the other targets. Julia compiles a package image for
the host by default, so the software routine runs only with an explicit
target without the instruction or on a CPU without it.

Ordinary primal calls without an algorithm use `Fast()`. Direct pullbacks
without an algorithm use their reproducible default. For example,
`geqrf_pullback!` accepts an explicit `Fast` policy when the caller supplies
`primal_workspace` to identify the primal QR schedule.
`default_algorithm(kernel, T)` returns the reproducible algorithm of a kernel
for arrays of element type `T`; its parameters are the same on every machine,
so a call with it gives the same bits everywhere:

```@example guide
d = IB.default_algorithm(IB.gemm!, Float64)
P, Q, R = rand(4, 3), rand(3, 5), zeros(4, 5)
IB.gemm!('N', 'N', 1.0, P, Q, 0.0, R, d)
nothing # hide
```

This holds within one release. `default_algorithm` returns the schedule that
measurements favor, and a minor release may return another one, which changes
its bits; the release notes state such changes. Pass an algorithm written
out with its parameters to keep one schedule across releases: `repr(d)` is
a call of the constructors that gives `d` again where `InnerBLAS` is
loaded under that name, so it can be stored in a record or pasted into
source. Equal
bits between different kernels, or between a call with and without a
workspace, are promised only where a docstring states them.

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

The reference paths of `Float16` and `ComplexF16` round every fused
multiply-add once: they compute it in `Float64` and round the result to
`Float16`. On x86-64 the rounding uses integer operations and the
conversion from `Float32`, one instruction with the F16C extension, instead
of a call to a conversion routine, so the elementwise kernels such as
`axpy!` vectorize; on AArch64 the conversion from `Float64` is one
instruction. A reduction such as `dot` rounds its accumulator to `Float16`
at every step, which bounds its speed; for long vectors
`Widened{Float32}(Fast())` computes it in Float32, close to the speed of
the Float32 kernel.

The kernels round a result to BFloat16 themselves, with integer arithmetic:
to nearest even from Float32, and once, correctly, from Float64, keeping
subnormal values. The conversions of BFloat16s.jl depend on the target and
the package version: on CPUs with AVX512-BF16 (Zen 4, Sapphire Rapids) they
take an instruction that flushes subnormal values to zero, and a Float64
value can round twice. The BFloat16 results of the kernels are therefore the
same on every machine, and the same in the vector and the scalar paths of a
call; a value that the caller converts with BFloat16s.jl, such as an input,
follows that package.

A kernel allocates nothing for element types whose arithmetic does not
allocate. `BigFloat` arithmetic allocates, so the reference paths for it
allocate what its arithmetic allocates; its precision and rounding mode
determine the results. The compositions that keep an intermediate in their
workspace, the congruences, the weighted and cross-basis products, the
reductions of the generalized eigenproblem and most pullbacks, allocate
arrays for it instead when the compute type is not a bits type, since the
workspace holds bytes. These typed intermediates add zero bytes to the
product and product-pullback workspace queries.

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

Splitting a matrix product across tasks changes its call dimensions and
can change the schedule chosen by `Fast`. Where bitwise agreement with a
single GEMM matters, use an explicit reproducible algorithm that keeps the
same inner-product order for the full matrix and for each row block.

The package image covers a bounded set of default and Fast signatures,
including selected views and explicit triangular algorithms. Other argument
types and algorithms can compile at their first call; [Compilation and
startup](compilation.md) describes the coverage. Warm the exact entry during
setup when first-call latency matters, and restore an in-place operand
afterward:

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

The arithmetic kernels expose error parameters for a given algorithm,
element type and dimensions. Consult the kernel's docstring for the scope
of the bound. For widened arithmetic use the compute precision for unit roundoff and
account separately for rounding to output storage. QR reports empirical
test budgets. Even when all factors are finite, a complex reflector can
lose its tail at large magnitudes. The QR analysis gives range-dependent
bounds and an exact check on stored factors.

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
  offset axes, a scalar with a nonzero imaginary part for real data, an output that cannot hold
  the result type, an output that is a range or whose elements share memory,
  an algorithm the kernel does not accept, an element type
  the kernel does not support, or a workspace that is too short.

A failed check leaves every argument unchanged. Arithmetic that raises an
error itself, such as the checked arithmetic of `Rational`, can leave a
partial output.

See [Compilation and startup](compilation.md) for cached call coverage, explicit
setup and warming, CPU targets, and compilation measurements.
