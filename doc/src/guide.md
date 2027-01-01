# User guide

```@meta
CurrentModule = InnerBLAS
```

InnerBLAS runs each dense linear-algebra kernel on the calling thread.
You decide which calls to run in parallel. Start with a plain call, then
choose what matters for your workload.

- For reproducible results, pass an explicit algorithm
  such as `IB.default_algorithm(IB.gemm!, Float64)`. Most calls otherwise
  use `Fast()`, which can change the order of operations.
- To avoid allocations in a loop, resolve the algorithm and allocate scratch
  memory before the loop. This assumes that the element arithmetic itself
  does not allocate. See [Workspace](@ref).
- Give concurrent calls separate outputs and scratch space. They can
  share read-only inputs. See [Threaded code](@ref).

The reference pages describe each kernel's contract. The
[kernel design](https://github.com/KaiKLange/InnerBLAS.jl/blob/main/doc/design.md)
explains the implementation, and the
[benchmark guide](https://github.com/KaiKLange/InnerBLAS.jl/blob/main/bench/README.md)
explains how to measure performance.

## Getting started

InnerBLAS requires Julia 1.13 or later. It does not export kernel names.
Use the module prefix to distinguish them from functions such as
`Base.copy!` and `LinearAlgebra.dot`. The examples use `IB` as a short name
for `InnerBLAS`.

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

For repeated matrix products, choose the algorithm and allocate the
workspace once. In GEMM, `m` and `n` are the dimensions of the result, and
`k` is the number of terms in each inner product. Pass the same algorithm
to the workspace query and the kernel.

```@example guide
B = [2.0 0.0; 1.0 2.0]
C = similar(A)
alg = IB.default_algorithm(IB.gemm!, Float64)
m, k = size(A)
n = size(B, 2)
ws = zeros(UInt8, IB.gemm_workspace_size(Float64, m, n, k, alg))
IB.gemm!('N', 'N', 1.0, A, B, 0.0, C, ws, alg)  # [4.0 4.0; 10.0 8.0]
```

See [Profiles tuned to a machine](@ref) to measure alternatives for your
hardware.

A name ending in `!` means that the call modifies an argument. Most such
calls return the output array. `swap!` and `rot!` return both vectors, and
`axpy_dot!` updates `y` but returns a scalar. The table in
[Factorizations](guide.md#Factorizations) lists the factors, pivots and
status codes returned by each factorization.

## Conventions

The guide uses these terms throughout.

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


**Flags.** Matrix kernels use BLAS character flags.

| Flag | Values | Meaning |
| --- | --- | --- |
| `trans` | `'N'`, `'T'`, `'C'` | the matrix as stored, its transpose, its conjugate transpose |
| `uplo` | `'U'`, `'L'` | the stored triangle of a triangular, symmetric or Hermitian matrix |
| `diag` | `'N'`, `'U'` | a stored diagonal, or an implicit unit diagonal that is not read |
| `side` | `'L'`, `'R'` | the triangular, symmetric or Hermitian factor acts on the left or right |

Lowercase letters are accepted. For real data `'C'` means the transpose.
Dimensions refer to `op(A)`, the matrix after the flag is applied. The other
triangle of a triangular, symmetric or Hermitian matrix is never read, and
a Hermitian matrix contributes only the real part of its diagonal.

**Scalars.** For example, `gemm!` computes `α*op(A)*op(B) + β*C`.
The zero tests use the scalars after conversion to the compute precision.
With `β == 0` the kernel overwrites `C` without reading it, so `C` may
contain NaNs or uninitialized values. With `α == 0` or a zero inner
dimension it scales `C` by `β` without reading `A` or `B`. For infinite
`α`, a blocked product can add scaled block sums of opposite sign. The
result can then be NaN even when scaling a single sum would give infinity.

**Element types.** Arithmetic kernels generally compute in the promoted
element type of their array operands. `Widened{F}` also promotes that type
with `F`. For compute type `T`, a real scalar converts to `real(T)` and
stays real. A complex scalar converts to `T`. A complex scalar with a nonzero
imaginary part is rejected for real data, and so is a complex result for a
real output. A real-only scalar, such as β in a Hermitian rank update, must
have zero imaginary part before conversion, even on ComplexF32 arrays.
Arrays need concrete element types and one-based axes.

**Aliasing.** Arrays that a kernel only reads may share memory with each
other, wholly or in part, and give the bits of separate copies, except that
`Fast` can select by address. The same array for `V` and `U` of
[`gemm3!`](@ref) gives the product `U'*A*U` for flags `transV = 'C'` and `transU = 'N'`, and
the same array for `A` and `B` of [`gemm!`](@ref) with flags `'N'`, `'C'`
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
| `asum(x)` | `Σᵢ (abs(real(x[i])) + abs(imag(x[i])))` | a real number |
| `iamax(x)` | the index of the first largest `abs(real(x)) + abs(imag(x))` | an `Int` |
| `nrm2(x)` | the Euclidean norm, using scaled sums of squares | a real number |
| `sumsq(x)` | the scaled sums of squares from which `nrm2` forms the norm | a `SumOfSquares` |

`copy!` takes the destination first. `scal!(0, x)` fills `x` with zeros
without reading it, so NaN entries do not survive; `scal!(1, x)` neither
reads nor writes `x`. `axpy!(0, x, y)` leaves `y` unchanged. `iamax` returns
0 for an empty vector and the index of the first NaN key if there is one.
With `Reference` or `Vectorized`, `axpy_dot!` gives the same bits as `axpy!`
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
IB.trsv!(LowerTriangular(L), c)     # c == [1.0, 2.0]
```

A batch call checks the arguments once and runs each problem on the
calling thread. With a reproducible algorithm, each problem gives the same
bits as a separate call. `Fast` may select a different schedule, such as
one GEMM for several GEMV right-hand sides.

| Kernel | One problem in the batch |
| --- | --- |
| `ger_batch!(α, X, Y, A)`, `gerc_batch!` | Update `A[:, :, i]` using `X[:, i]` and `Y[:, i]`. |
| `trsv_batch!(uplo, trans, diag, A, X)` | Solve with `A[:, :, i]` and overwrite `X[:, i]`. |
| `gemv_batch!(trans, α, A, X, β, Y[, ws])` | Use the shared matrix `A` to update `Y[:, i]` from `X[:, i]`. |
| `nrm2_batch!(r, X)` | Store the norm of `X[:, i]` in `r[i]`. |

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
| `congruence!(α, A, U, β, C, ws)` | Use the triangles of the `Symmetric` or `Hermitian` wrappers. Compute `α*transpose(U)*A*U + β*C` for symmetric data or `α*adjoint(U)*A*U + β*C` for Hermitian data. |
| `sy2cong!(uploC, trans, uploA, α, A, U, V, β, C, ws)` | For `'T'`, update the triangle with `α*transpose(V)*A*U + α*transpose(U)*A*V + β*C`. For `'N'`, transpose the right factors instead. |
| `he2cong!(uploC, trans, uploA, α, A, U, V, β, C, ws)` | For `'C'`, use `α*adjoint(V)*A*U + conj(α)*adjoint(U)*A*V + β*C`. For `'N'`, take adjoints of the right factors instead. `β` must be real. |
| `pocong!(uploC, uploF, α, F, U, β, C, ws)` | Compute the triangle of `α*adjoint(U)*inv(A)*U + β*C` by solving with the Cholesky factor `F`. Here `A = F*F'` for `'L'` and `A = F'*F` for `'U'`. Both scales are real. |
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

### Choosing a matrix operation

Use `gemm!` for a full product and `gemmt!` when you need only one
triangle. The wrapper form `gemm!(α, transpose(A), B, β, C)` is equivalent
to the flag form with `'T'` and `'N'`. The triangular operations accept
wrappers too, as in `trsm!('L', α, UpperTriangular(A), B)`.

For complex data, `syrk!` and `syr2k!` accept `'N'` and `'T'`. Their
Hermitian counterparts `herk!` and `her2k!` accept `'N'` and `'C'`
and write a real diagonal. The rank-2k operations run two `gemmt!`
products in sequence, reusing the same workspace.

Use `sycong!` or `hecong!` to change basis when `A` is symmetric or
Hermitian. Both read only the stored triangle of `A` and write only the
selected triangle of `C`. If `A` has order `m` and `C` has order `n`,
supply an `n × m` basis for `'N'` or an `m × n` basis for `'T'` or
`'C'`. With [`congruence!`](@ref), use the orientation of the underlying
flag call in the workspace query. In particular, a symmetric basis
`transpose(V)` or Hermitian basis `adjoint(V)` selects `'N'` on `V`.

The reproducible default forms `U*A` or `A*U` in panels of at most 256
rows or columns, then applies the remaining factor. Small products can
use register tiles with the same arithmetic. [`Split`](@ref) halves the
diagonal of the stored triangle and combines a triangular product with a
rank-2k update. This saves work when `m > n`, but changes the arithmetic
order. [Fast policy](fast_policy.md) describes when `Fast` selects it.

For general matrices, `gemm3!` takes an explicit multiplication order.
`gemm3_order(m, p, q, n)` chooses the order with fewer multiplications for
factors of sizes `m × p`, `p × q` and `q × n`. The two orders can round
differently. The weighted products `gemmw!`, `syrkw!` and `herkw!` scale
one factor by the weights before multiplication. They accept negative
weights and can apply them while packing. `herkw!` requires real weights
and real scales.

Pass the workspace before the algorithm. Triple products and weighted
products require it. Other matrix kernels can need one for a particular
algorithm, such as `Packed`. See [Workspace](@ref) for the size queries.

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

A pullback computes how a change in each input affects a real objective.
Given the cotangent of a kernel's output, it returns or accumulates the
cotangents of the inputs. For example, if `C = A*B`, the cotangent of
`A` is `C̄ * B'` and that of `B` is `A' * C̄`.

For a real function `L` of an array `X`, we define the cotangent `X̄` by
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
`syrk_pullback_workspace_size` (also `herk_pullback_workspace_size`). To reverse a factorization followed by a solve, first apply
`potrs_pullback!` or `getrs_pullback!` to obtain the cotangent of the
factors. Then use `potrf_pullback!` or `getrf_pullback!` to obtain the
cotangent of `A`. A stored element of a symmetric or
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

For scalar cotangents, pass the arrays to `dotc` as vectors using `vec`.

- For `gemm!`, the cotangent of `α` is `dotc(vec(P), vec(C̄))` with `P = op(A)*op(B)`,
  computed by `gemm!` into a matrix; that of `β` is `dotc(vec(C₀), vec(C̄))` with `C₀`
  the `C` before the call, which the caller saves, and the cotangent of
  `C₀` is `conj(β)*C̄`.
- For `trsm!`, the cotangent of `α` is `dotc(vec(Z), vec(X̄))`, with `X̄` before the pullback
  overwrites it and `Z` the solution with `α = 1`, `op(A)⁻¹*B` for `'L'`
  and `B*op(A)⁻¹` for `'R'`, by `trsm!` on a copy of the saved `B`.
- A real scalar takes the real part of these products, also with complex
  arrays.

The `β` of a pullback scales the cotangent that it accumulates into and is
not the `β` of the forward call. Dual numbers of ForwardDiff give forward
mode through the reference kernels (see Element types).

### Automatic differentiation

Loading Enzyme or EnzymeCore activates the package's custom Enzyme rules.
They cover the vector kernels (`dot`, `dotc`, `dotu`, `nrm2`, `asum`,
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

The forward rule for `sycong!` can reuse the primal workspace for a
matrix shaped like `U` and a square matrix shaped like `C`. Both use the
common BLAS compute type and each needs up to 63 extra bytes for alignment.
Each tangent direction finishes before the next one reuses the storage,
and the primal call can overwrite it afterwards. No view goes on a reverse
tape. Mixed storage, wider computation, or a shorter valid workspace uses
the general derivative with separately allocated intermediates. The
primal workspace minimum is unchanged.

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
and include active scalars. For triangular products and solves with
a constant factor, the reverse rule can skip the factor cotangent. Hermitian scalar tangents follow the primal scalar roles: both scales in
`herk!`, `herkw!`, `hecong!` and `pocong!`, and only `β` in `her2k!` and
`he2cong!`, must be real before conversion. Their cotangents have zero
imaginary part. For widened products, forward rules accumulate the
contributions to an output tangent in compute precision, then store it in
the shadow array. The derivative algorithm can differ from the primal
algorithm. For example, the widened `symm!`, `hemm!` and rank-k forward
rules use reference loops for each tangent term. These loops can take
substantially longer than a tiled primal call.

Triple-product rules apply the product rule with matrix products,
diagonal weighting and triangular solves. They retain diagonal vectors and
triangular factors as structured data and share repeated factor snapshots
within a call. Their derivative arithmetic has its own explicit association.

Array activity can be `Const`, `Duplicated` or `BatchDuplicated`; scalar
activity can also be `Active`. If one array appears in several read-only
roles, it has one shadow: forward rules use that tangent in each role, and
reverse rules add each role's cotangent to it. Batch activity shares one
primal call across all directions. Each direction uses the width-one
derivative rule. Forward rules can compute all tangents before updating
the primal, or share the completed primal result. Only rules that need
both the original and updated values save the original input.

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

The factors use LAPACK-compatible storage. Check the status before using
a factor in a solve or inverse.

- `info` is 0 on success. For `potrf!` a positive `info` is the first column
  whose pivot is not positive (zero, negative or NaN); the factorization stops
  there. For `getrf!` it is the first column with an exactly zero pivot; the
  factorization completes and `U` is singular. For `trtri!` with a stored
  diagonal and for `potri!`, the first zero diagonal entry gives its index
  as `info` and leaves `A` unchanged.
- `ipiv` holds `min(m, n)` entries of type `Int`. Apply the row swaps
  in increasing order of `j`, exchanging rows `j` and `ipiv[j]`. The pivot
  is the first largest entry by `abs(real(x)) + abs(imag(x))`, or the first
  NaN, as in `iamax`.
- `geqrf!` stores `R` on and above the diagonal and the reflectors below it,
  each with an implicit leading one, and their scalars in `tau`, a vector of
  `min(m, n)` elements of the element type of `A`.

Cholesky, LU, QR, inversion and factor solves support `Float16`, `Float32`,
`Float64` and their complex types. A `Float16` factorization uses reference
loops in that precision, so its limited range matters even when the final
result would fit. Except for QR, these operations also support real
ForwardDiff duals of the supported floating-point types.

The plain calls to these operations accept an optional workspace before the
algorithm. Explicit blocked QR, and inner algorithms that require packing,
need a workspace. Generalized eigenproblem reductions always take one.
See [Workspace](@ref) for the queries.

```@example guide
using LinearAlgebra: LowerTriangular

M = [4.0 2.0; 2.0 3.0]
F, info = IB.potrf!('L', copy(M))
@assert info == 0
L = LowerTriangular(F)                  # L * L' ≈ M

A = [1.0 2.0; 3.0 4.0]
LU, ipiv, info = IB.getrf!(copy(A), zeros(Int, 2))   # ipiv == [2, 2]
@assert info == 0

X, info = IB.trtri!('L', 'N', copy(F))  # LowerTriangular(X) ≈ inv(L)
Z, info = IB.potri!('L', copy(F))       # lower triangle of inv(M)
x = IB.potrs!('L', F, [1.0 0.0; 0.0 1.0])  # inv(M)
y = IB.getrs!('N', LU, ipiv, [1.0; 1.0;;])  # A \ [1, 1]
```

### Blocked algorithms

`Blocked(nb, update, solve)` groups `nb` columns at a time for Cholesky
and LU. For Cholesky, an optional fourth argument `Vectorized{W,1}()`
selects the diagonal-panel width. Widths 2, 4 and 8 preserve the factor
bits and failure state for a fixed block width and inner algorithms.
They apply to BLAS element types with unit-stride columns. Other types and
layouts use the scalar panel.

For `trtri!`, `Blocked(nb, update, solve, panel)` uses `panel` for the
triangular multiplication by the part already inverted and `solve` for
the triangular solve with the current diagonal block. The `update` field
is unused here. `potri!` first inverts the factor, then uses `panel` for
`trmm!` and `update` for `gemm!` and `herk!` to form the inverse matrix.
A small residual `X*A - I` does not guarantee an accurate inverse when
`A` is ill-conditioned.

`hegst!` and `sygst!` take a factored `B`. Supply a Cholesky factor for
`hegst!`. For complex symmetric `sygst!`, use a factorization with
transposes in place of adjoints. The full-matrix algorithm expands the
stored triangle of `A` into the workspace, applies two triangular solves
(`itype == 1`) or products (`itype == 2` or `3`), then copies the selected
triangle back. `Blocked(nb, update, solve)` reduces diagonal blocks
separately and updates the other blocks in place. The two schedules can
round differently.

The default updates of `potrf!` and `getrf!` use a portable register tile.
A profile supplies alternative tiles for the update and solve. With the default
factorization block size, `nb <= kc`, so those tile choices preserve the
arithmetic of each update and the bits of the default factorization. Resolve
the profile during setup when these operations are repeated:

```julia
p = IB.tuned_profile(Float64)     # measures once, at setup
alg = IB.Blocked(IB.DEFAULT_FACTORIZATION_NB, p.bysize, p.trsm)
ws = zeros(UInt8, IB.potrf_workspace_size(Float64, n, alg))
IB.potrf!('L', A, ws, alg)        # A must be positive definite
```

`Blocked(DEFAULT_FACTORIZATION_NB, Tuned(), Tuned())` resolves the profile
inside each call and can allocate. Pass a concrete `Blocked` value through a
function boundary for allocation-sensitive work. `Fast(Tuned())` also uses the
profile, with the additional schedule choices allowed by Fast.

### QR

For the four BLAS element types, `vectorized_geqrf(T)` processes one
column at a time with `nrm2`, `gemv!` and `gerc!`. It needs no workspace.
`blocked_geqrf(T)` groups reflector applications into matrix products.
Pass a workspace with an explicit `Blocked` algorithm even for a small
matrix. Omitting it raises an `ArgumentError`.

`Fast()` takes the blocked schedule when a workspace is available, including
one borrowed from the calling task. Otherwise it uses the vectorized
schedule. These choices can change the last bits. For the other supported
types, both constructors return `Reference()`.

```@example guide
A = rand(300, 300)
tau = zeros(300)
alg = IB.blocked_geqrf(Float64)
ws = zeros(UInt8, IB.geqrf_workspace_size(Float64, 300, 300, alg))
IB.geqrf!(A, tau, ws, alg)
nothing # hide
```

## Workspace

A workspace is scratch memory for one active call. Use a `Vector{UInt8}`,
a `Memory{UInt8}`, or a contiguous view of either. The companion query
returns a sufficient size in bytes for the dimensions and algorithm.
Reuse the memory after the call returns. The contents need no initialization.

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

On x86-64, `gemm!` with unprofiled Fast has two register tiles: the default
tile and a tile for 32 registers of 64 bytes (`PLAIN_WIDE_TILE`). A call
with `Fast()` and a call without an algorithm both run unprofiled Fast. The
first such call without a workspace of a process, for each BLAS element
type, times both tiles on a small product, about a millisecond, and
allocates the operands of that timing. Later calls use the wide tile on
eligible shapes when its measured time is below 90% of the default tile's
time. The rule in the docstring of `PLAIN_WIDE_TILE` gives the shape and
flag criteria. Both tiles give the same bits. A call with a workspace skips
timing and uses the choice from an earlier call, or the default tile if no
timing is available or the workspace is too small for the wide tile; the
workspace query of unprofiled Fast covers both. Another algorithm bypasses
this tile choice, including Fast with a profile:
`Fast(gemm_profile(T, :default))` keeps the default tile.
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

Queries listed on the same row with one argument list are aliases.
Error messages use the name of the underlying function. The two distinct
queries for `potrs!` and `getrs!` take the matrix order `n` before the
number of right-hand sides `m`.

For `gemv_batch!`, use the dimensions of `op(A)` and the number of
right-hand sides `b`. The batch query includes optional space for GEMM
packing when `Fast` can select it. A buffer sized by `gemv_workspace_size`
alone is sufficient for column operations or an unpacked batch.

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
holds only their mandatory packed blocks, including with Fast. When SYMM computes in a wider
type, its query omits the optional dense copy. A buffer below the mandatory
minimum raises an
`ArgumentError` before the output changes; a longer buffer is accepted. The
workspace is written during the call and must not be shared with another
active call or alias an operand.

A query without an algorithm sizes the corresponding plain call. Use the same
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

### Reusing a packed operand

If many products use the same right factor `B`, pack it once. `pack_b(transB, B,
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
ws)` follows the substitution order of `Reference()`. For a
left solve, pass the column count of `B` to `trsm_workspace_size(PA, n)`.
For a right solve, pass its row count. When explicitly passing `Fast()` to
`pack_triangle`, use `Val('L')` or `Val('R')` for the side. The example
below omits the algorithm and uses a character flag.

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

Most kernels take an optional final algorithm. A plain call uses `Fast()`
to select a schedule from the dimensions, element types, layout and
available workspace. To choose the portable, reproducible schedule, pass
the result of `default_algorithm(kernel, args...)`. This function depends
only on the kernel and element types.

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
| `Reference()` | ordinary kernels | Plain loops with a specified arithmetic order. Often the only choice for types without an optimized path. |
| `Fast([profile]; ...)` | kernels, batches, factorizations, compositions and direct pullbacks | Permits alternative schedules that can change the last bits. See [Fast policy](fast_policy.md). |
| `Vectorized{W,U}()` | vector and matrix–vector kernels, `gemm!`, `trmm!`, `trtri!` | Vectors of `W` elements. Reductions keep `U` accumulators; in the other kernels `U` groups independent outputs or controls unrolling. |
| `Streaming{W,U}(min_bytes)` | `copy!`, `fill!`, `gemv!`, `gemv_batch!`, `symv!`, `hemv!` | non-temporal stores for copy and fill, or the column form of `gemv!`, above a size in bytes; `symv!` and `hemv!` run as with `Vectorized{W,U}()` |
| `Nrm2Sequential{W,U}()` | `nrm2`, `sumsq`, `nrm2_batch!` | another load schedule with the arithmetic of `Vectorized{W,U}` |
| `Unpacked{W,R,NR,KU,KB}()` | `gemm!`, `gemmt!`, `symm!`, `hemm!`, `syrk!`, `herk!`, `syr2k!`, `her2k!`, `trsm!`, `gemm3!`, the weighted products | register tiles of `R*W` rows and `NR` columns on the operands as stored |
| `Packed{W,R,NR,KU}(mc, kc, nc)` | the same, and `trmm!` | the same tiles on operands copied into packed blocks; needs a workspace; `trmm!` gives the bits of `Reference()` for every flag |
| `BySize(...)` | the same | Select packed or unpacked access by shape, layout and available workspace. |
| `Sided(left, right)` | `trsm!`, `potrs!`, `getrs!` | Separate algorithms for left and right solves. The factor solves use only the left side. |
| `Blocked(nb, update, solve[, panel])` | `potrf!`, `getrf!`, `geqrf!`, `trtri!`, `potri!`, `hegst!`, `sygst!` | factorization by blocks of `nb` columns with the stated inner algorithms |
| `Unblocked(norm, product, update)` | `geqrf!` | QR column by column with the stated algorithms of `nrm2`, `gemv!` and `gerc!` |
| `Split(inner)` | `sycong!`, `hecong!`, `congruence!` | Split the stored triangle into two contributions and combine them with a rank-2k update. |
| `Checked()`, `Saturating()` | supported integer operations | Raise an error on overflow or clamp each arithmetic result to the representable range. |
| `Widened{F}(inner)` | supported reference, vector and tiled kernels; see [`Widened`](@ref) for combinations and exclusions | compute in `promote_type(F, T)` and round each output store to storage precision; blocks, rank-2k products and compositions can introduce multiple stores |
| `Tuned()` | `gemm!`, `symm!`, `hemm!`, `gemmt!`, `syrk!`, `herk!`, `syr2k!`, `her2k!`, `trsm!`, `trmm!`, `potrs!`, `getrs!`, `sycong!`, `hecong!`, also inside `Split`, and supported inner roles of `Blocked` | the measured profile of the machine (see below) |

Construct an algorithm once and reuse it. Parameters that change arithmetic
order can affect results. Examples include the vector width and accumulator
count of a dot product, the inner block size `kc` of packed GEMM, and
the panel width `nb` of blocked LU. The kernel docstrings distinguish these
from choices that only affect memory access or speed.

### Fast policy

Pass [`Fast`](@ref) when a call may use a different arithmetic schedule to
improve performance. It supports the public kernel families, supported
wrappers and direct pullbacks, with generic fallbacks. It preserves compute
precision, robust arithmetic, exceptional values, zero-scalar access,
structure, pivot rules and partial-output behavior. It permits trailing-bit
differences across targets, layouts, operand addresses, workspaces and package
versions, including inside a wrapper or composition.

For example, `Fast(gemv_batch_rows=r, gemm_dots_max=d)` requires at least
`r` output rows to convert an eligible GEMV batch to GEMM. It limits
GEMM's inner-product schedule to `d` output rows and usually `d` columns.
A single untransposed row can qualify with more columns when `B` is small
enough. Set `d = 0` to disable this schedule for nonempty outputs. Other
fields control QR and TRMM. Pass the same policy to the kernel, workspace
query and accuracy queries.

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

### Choosing a vector width and compute type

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

When `gemm!` selects packing, it converts each operand while packing it.

```@example guide
H = Float16.(rand(200, 200))
wide = IB.Widened{Float32}(IB.default_algorithm(IB.gemm!, Float32))
wsh = zeros(UInt8, IB.gemm_workspace_size(Float16, 200, 200, 200, wide))
IB.gemm!('N', 'N', 1, H, H, 0, similar(H), wsh, wide)   # computed in Float32
nothing # hide
```

## Profiles tuned to a machine

The reproducible default for GEMM uses portable register tiles. Select a
named profile to change the tiles and packing thresholds. The supplied
profiles share the same inner block size, `kc = 256`, so their `BySize`
products preserve the default arithmetic.

```@example guide
p = IB.gemm_profile(Float64, :avx512)    # also :avx2 and :neon
A, B, C = rand(256, 256), rand(256, 256), zeros(256, 256)
ws = zeros(UInt8, IB.gemm_workspace_size(Float64, 256, 256, 256, p.bysize))
IB.gemm!('N', 'N', 1.0, A, B, 0.0, C, ws, p.bysize)
nothing # hide
```

The register-file names select tables independently of the host CPU.
`gemm_profile(T, :default)` is the profile of the default algorithms. The
entries of the tables for one element type are `gemm_tiles(T, file)`,
`trsm_left_tile(T, file)`, `gemm_row_block_bytes(T, file)`,
`gemm_thresholds(T, file)`, `trsm_thresholds(T, file)`,
`triangle_orders(T, file)` and
`packed_blocks(T, file)`. The last holds the block rules of the profile's
`BySize` (`PackedBlocks`): other blocks of rows and columns for its packed
driver in the products on a triangle, the symmetric products and `trmm!` on
the left, which the keywords `triangle_blocks`, `symmetric_blocks` and
`left_blocks` of `gemm_profile` replace. The table holds rules for the
`:avx512` profile only, on every architecture on which the profile is
named. A left `trmm!` of Float64 whose rows and columns both lie in 768 to
1000 takes its columns in two equal blocks
(`PackedBlocks(0, 512, 1, 768:1000)`). The products on a triangle take
blocks of `op(A)` of 128 KiB in place of 384 KiB at the orders 256 to 768
for Float32, 288 to 480 for Float64, 192 to 512 for ComplexF32 and 192 to
288 for ComplexF64, for Float64 and ComplexF64 with two blocks of columns
(`PackedBlocks(131072, 258, 2, 288:480)`), and `symm!` and `hemm!` take
these blocks of `op(A)` at the orders 384 to 512 for Float32 and 192 to 320
for Float64.
These rules were fitted with several callers at once, for which the
smaller blocks are faster; [`PACKED_BLOCKS`](@ref) states the measurement.
Every other entry of the table is `PackedBlocks()`, which
applies to no product. A rule changes the speed and
not the bits. `trmm_workspace_size` returns the bytes of the blocks of
`left_blocks`, which can be fewer for a product of more columns, so a
workspace for several sizes takes the largest of their queries. The queries
with dimensions of the kernels that call a left `trmm!` with the profile's
`BySize` shrink with it: `trtri_workspace_size(T, n, alg)` and
`potri_workspace_size(T, n, alg)` with a `BySize` panel. The queries without
dimensions and the other workspace queries, those of the pullbacks among
them, do not change.
On x86-64 a complex left `trmm!` with a workspace also packs by the packed
tile of the `BySize`: with the first tile of `:avx512`, as in
`gemm_profile(T, :avx512)`, in a measured profile that keeps the tile, and
in `Tuned()` and `Fast` with such a profile, a product with `m` rows and
`n` columns of `B` packs with `op(A)` transposed or conjugated from order
192 for ComplexF32 and 512 for ComplexF64 when `4n >= m`, for ComplexF64
also from order 480 when `n >= m`, and with `op(A) = A` from order 960
when `4n >= m`. The bits are those of every other route. With these
algorithms `trmm_workspace_size` returns the packed bytes at these sizes on
x86-64 and, below order 2048, 0 on another architecture, so a program takes the query on the
machine that runs the call; a call with a shorter workspace raises an
`ArgumentError`, a call without a workspace runs the unpacked route, and
`Fast` then takes the workspace of the task. The kernels whose left
`trmm!` calls all have `op(A) = A` require the packed bytes only where
such a product packs: `sycong!` and `hecong!` on the split route of `Fast`
with such a profile, from `A` of order 960, and `trtri!` and `potri!` with
such a `BySize` panel for a block column of at least 240 columns beside at
least 960 rows, so not with their default blocks. The queries of `hegst!`,
of the other routes of the congruences and of the pullbacks do not change.
A `BySize` built by its constructors also takes the keyword
`triangle_orders`, a range of orders for which the products on a triangle
with `op(A) = A` run the unpacked driver of the algorithm at every inner
dimension, and the keyword `a_copy`,
a `PackThreshold` from which a `gemm!` with `op(A)` transposed and
`op(B) = B` copies `op(A)` into a workspace that holds it;
`gemm_workspace_size` with dimensions includes the copy. Both change the
speed and not the bits. No product reaches the threshold in a profile of
the tables. The range of a profile is the entry `triangle_orders(T, file)`
of the table `TRIANGLE_ORDERS`, which the keyword `triangle_orders` of
`gemm_profile` and `measure_gemm_profile` replaces: empty for every
register file except `:avx512`, whose profiles hold `128:240` for Float32,
`120:264` for Float64, `24:48` for ComplexF32 and `24:64` for ComplexF64. At
these orders the driver runs a tile of 8 columns in place of the first tile
of `:avx512`, so the first product on a triangle with such a profile
compiles two tiles. A measured profile holds these orders, and the block
rules of the products on a triangle and of the symmetric products, only with
that first tile; it holds the rule of the left `trmm!` with every tile.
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

For repeated complex symmetric or Hermitian products, measure the whole
operation at setup. For example, `p, times = IB.measure_structured_profile(
IB.hemm!, ComplexF64, 256, 128)` measures a left product with 256 rows
and 128 columns. Pass `IB.Fast(p)` only to the calls for which you selected
the profile, including their workspace queries. The measurement uses a
single caller, dense operands, the lower triangle and a zero output scalar.

Use a profile's `bysize` and `trsm` fields as the inner algorithms of
`Blocked` for Cholesky and LU, as shown in [Factorizations](guide.md#Factorizations).
`Fast(Tuned())` combines measured tiles with the schedule choices of
`Fast`. Resolving the profile on every call can allocate. For repeated
calls, resolve it once and pass the resulting policy to a function that
specializes on its concrete type. For example, given the matrices from
[Getting started](@ref), use the following setup and call.

```julia
function product!(C, A, B, ws, policy)
    IB.gemm!('N', 'N', 1.0, A, B, 0.0, C, ws, policy)
end

policy = IB.Fast(IB.tuned_profile(Float64))
m, k = size(A)
n = size(B, 2)
ws = Vector{UInt8}(undef, IB.gemm_workspace_size(Float64, m, n, k, policy))
product!(C, A, B, ws, policy)
```

## Reproducibility

Within one release, a reproducible algorithm returns the same bits across
supported machines when the inputs, resolved parameters, workspace choice
and floating-point environment are the same. The sign and payload of NaNs
produced by arithmetic are unspecified. Code compiled for a
target without hardware fused multiply-add, such as the generic `x86-64`
target, calls a software `fma` once per product and gives the same result.
On a Xeon W-2145 that routine took about 58 ns per `Float64` product and
2.6 ns per `Float32` product, so a `Float64` `gemm!` took 2,000 to 3,000
times the time of OpenBLAS. See [Compilation and startup](compilation.md)
for CPU targets.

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

A minor release may change the reproducible default. Check the release
notes and record the explicit algorithm and its parameters if the arithmetic
order matters. For example, `repr(d)` prints a constructor expression you
can reuse with `InnerBLAS` loaded. Two different kernels, or calls with and
without workspace, promise identical bits only where their docstrings say so.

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
calling thread. To check every thread in the default pool, run the
following from the main task during setup, outside any threaded loop.

```@example guide
IB.check_environment(threads = true)
```

Other BLAS libraries may return different results because they group the
operations differently. The order of each InnerBLAS kernel is
stated in its docstring and in the reference loops of `src/reference/`.

## Element types

| Element types | Paths |
| --- | --- |
| `Float32`, `Float64`, `ComplexF32`, `ComplexF64` | optimized paths where available, with reference fallbacks |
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

InnerBLAS uses integer arithmetic to round Float32 and Float64 results
directly to BFloat16, rounding to nearest with ties to even and preserving
subnormal values. The conversions of BFloat16s.jl depend on the target and
the package version: on CPUs with AVX512-BF16 (Zen 4, Sapphire Rapids) they
take an instruction that flushes subnormal values to zero, and a Float64
value can round twice. For a given floating-point value, scalar and vector stores in InnerBLAS
therefore round to BFloat16 consistently. A value converted by the caller
follows the caller's conversion rules. `Fast` can still change the value
before storage by reordering arithmetic.

With a resolved algorithm and sufficient caller-owned workspace, numerical
kernels allocate nothing for element types with non-allocating arithmetic. `BigFloat` arithmetic allocates, so the reference paths for it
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

In the next example each loop iteration has its own workspace. Indexing by
the problem keeps the workspace paired with its output even if a task
changes threads.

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

For an ordinary floating-point matrix product without overflow or extra
storage roundings, the following elementwise bound applies when `D*u < 1`.
Here `c` is the exact result for the converted inputs and `ĉ` is the
computed value.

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

A failed entry check leaves the arguments unchanged. Scalar conversions
can also raise a conversion error such as `InexactError`. If arithmetic
fails during the computation, for example on checked integer overflow,
the output may be partially updated. A positive factorization status is
reported separately, as described in [Factorizations](guide.md#Factorizations).

See [Compilation and startup](compilation.md) for cached call coverage, explicit
setup and warming, CPU targets, and compilation measurements.
