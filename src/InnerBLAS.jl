"""
    InnerBLAS

Single-threaded, non-allocating dense linear-algebra kernels for threaded code
or constrained environments.

The kernels use BLAS names and are not exported; call them qualified, as in
`InnerBLAS.gemv!('N', α, A, x, β, y)`, so that they do not clash with the
exported names of `LinearAlgebra`. A matrix operand is given either with a BLAS
character flag (`'N'`, `'T'`, `'C'`) or as a `LinearAlgebra` `transpose` or
`adjoint` wrapper. Every kernel takes an optional last argument, an
[`Algorithm`](@ref), that selects the implementation and carries its parameters.
"""
module InnerBLAS

using LinearAlgebra: LinearAlgebra, Adjoint, Transpose

public Algorithm, Reference, default_algorithm
public NoTrans, Trans, ConjTrans
public rounding_depth, underflow_weight
public dot, dotc, dotu, axpy!, nrm2, gemv!

include("algorithms.jl")
include("flags.jl")
include("layout.jl")
include("checks.jl")
include("workspace.jl")
include("depth.jl")

include("level1/dot.jl")
include("level1/axpy.jl")
include("level1/nrm2.jl")
include("level2/gemv.jl")

include("reference/dot.jl")
include("reference/axpy.jl")
include("reference/nrm2.jl")
include("reference/gemv.jl")

end
