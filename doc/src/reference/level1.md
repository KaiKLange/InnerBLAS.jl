# Vector kernels

```@meta
CurrentModule = InnerBLAS
```

Vector kernels copy or update elements, apply plane rotations, or reduce a
vector to a value. Each entry states its scalar, aliasing and arithmetic-order
contracts.

```@docs
copy!
swap!
fill!
scal!
axpy!
axpby!
axpy_dot!
rot!
rotg
dot
dotc
dotu
asum
iamax
nrm2
sumsq
SumOfSquares
```
