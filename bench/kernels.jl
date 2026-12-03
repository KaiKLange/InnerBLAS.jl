# Benchmark cases: the kernel and its shape, layout and scalars, the generated
# operands, the call through a backend, and the flop, byte and footprint counts
# of the model (bench/README.md, sections 1.3, 1.4 and 2.4). Standard
# library only; the suites pass a StableRNG, the tests any AbstractRNG.

using Random

# StableRNGs guarantees real normal draws; form complex values explicitly so
# a change to Random's complex sampler cannot change seeded benchmark inputs.
stable_randn(rng, ::Type{T}, dims...) where {T<:Real} = randn(rng, T, dims...)
function stable_randn(rng, ::Type{Complex{R}}, dims...) where {R<:Real}
    re = randn(rng, R, dims...)
    im = randn(rng, R, dims...)
    return complex.(re, im) ./ sqrt(R(2))
end

abstract type BenchKernel end

"""Inner product; `conj` selects `dotc` over `dotu`."""
struct DotKernel <: BenchKernel
    conj::Bool
end
struct AxpyKernel <: BenchKernel end
"""`y = α x + β y`, with `alpha` and `beta` of the case."""
struct AxpbyKernel <: BenchKernel end
"""`y = α y`, the output named `y` as for the other updates."""
struct ScalKernel <: BenchKernel end
"""`y = x`."""
struct CopyKernel <: BenchKernel end
"""The exchange of `x` and `y`."""
struct SwapKernel <: BenchKernel end
"""Every element of `y` set to `alpha`."""
struct FillKernel <: BenchKernel end
struct AsumKernel <: BenchKernel end
struct IamaxKernel <: BenchKernel end
struct Nrm2Kernel <: BenchKernel end
"""The plane rotation of `x` and `y` with `c = alpha` and `s = beta`."""
struct RotKernel <: BenchKernel end
"""Triangular vector solve or product, with BLAS flags and in-place output."""
struct TriangularVectorKernel <: BenchKernel
    solve::Bool
    uplo::Char
    trans::Char
    diag::Char
end
"""Matrix-vector product with the BLAS transpose character `trans`."""
struct GemvKernel <: BenchKernel
    trans::Char
end
"""
Symmetric or Hermitian matrix-vector product `y = α A x + β y` on the
triangle `uplo` of a square `A`; the case's `m` and `n` are both its order.
"""
struct SymvKernel <: BenchKernel
    herm::Bool
    uplo::Char
end
"""
Cholesky factorization of the triangle `uplo` of a positive definite matrix
of order `n`; the case's `m` and `n` are both its order.
"""
struct PotrfKernel <: BenchKernel
    uplo::Char
end
"""LU factorization with partial pivoting of an `m × n` matrix."""
struct GetrfKernel <: BenchKernel end
"""
Householder QR factorization of an `m × n` matrix: with `blocked`, the
blocks of the default with the vectorized panel (`blocked_geqrf`), as earlier
records state it, and otherwise the default algorithm of `geqrf!`.
"""
struct GeqrfKernel <: BenchKernel
    blocked::Bool
end
GeqrfKernel() = GeqrfKernel(true)
"""
Inverse of the triangle `uplo` of a triangular matrix of order `n` with the
diagonal `diag`; the case's `m` and `n` are both its order.
"""
struct TrtriKernel <: BenchKernel
    uplo::Char
    diag::Char
end
"""
Inverse of a Hermitian positive definite matrix of order `n` from the
Cholesky factor in its triangle `uplo`; the case's `m` and `n` are both its
order.
"""
struct PotriKernel <: BenchKernel
    uplo::Char
end
"""
Solve with the Cholesky factor in the triangle `uplo` of a matrix of order
`m` for `n` right-hand sides.
"""
struct PotrsKernel <: BenchKernel
    uplo::Char
end
"""
Solve `op(M) X = B` with the LU factorization of a matrix of order `m` for
`n` right-hand sides, with the flag `trans`.
"""
struct GetrsKernel <: BenchKernel
    trans::Char
end
"""
Triangular matrix product `B = α op(A) B` (side 'L') or `α B op(A)` (side
'R') with the triangle `uplo` of `A`, the flag `trans` and the diagonal
`diag`; `B` is `m × n`.
"""
struct TrmmKernel <: BenchKernel
    side::Char
    uplo::Char
    trans::Char
    diag::Char
end
"""
Triangular solve `op(A) B = α B₀` (side 'L') or `B op(A) = α B₀`
(side 'R'), overwriting the `m × n` right-hand side.
"""
struct TrsmKernel <: BenchKernel
    side::Char
    uplo::Char
    trans::Char
    diag::Char
end
"""
Symmetric or Hermitian matrix product `C = α A B + β C` (side 'L') or
`α B A + β C` (side 'R') on the triangle `uplo` of `A`; `C` is `m × n`.
"""
struct SymmKernel <: BenchKernel
    herm::Bool
    side::Char
    uplo::Char
end
"""Rank-one update `A + α x yᵀ`, with `y` conjugated if `conj`."""
struct GerKernel <: BenchKernel
    conj::Bool
end
"""
Symmetric or Hermitian rank-one update `A += α x xᵀ` or `A += α x xᴴ` on
the triangle `uplo` of a square `A`; the case's `m` and `n` are both its
order.
"""
struct SyrKernel <: BenchKernel
    herm::Bool
    uplo::Char
end
"""
Symmetric or Hermitian rank-two update `A += α x yᵀ + α y xᵀ` or
`A += α x yᴴ + conj(α) y xᴴ` on the triangle `uplo` of a square `A`.
"""
struct Syr2Kernel <: BenchKernel
    herm::Bool
    uplo::Char
end
"""
Matrix product `C = α op(A) op(B) + β C` with the BLAS characters `transA`
and `transB` and the inner dimension `k`; the case's `m × n` is the size of
`C`.
"""
struct GemmKernel <: BenchKernel
    transA::Char
    transB::Char
    k::Int
end
"""
Rank-k update of one triangle, `C = α op(A) op(A)ᵀ + β C` (`syrk!`) or with
`op(A)ᴴ` (`herk!`, `herm`), with the BLAS characters `uplo` and `trans` and
the inner dimension `k`; the case's `n × n` is the size of `C`.
"""
struct SyrkKernel <: BenchKernel
    herm::Bool
    uplo::Char
    trans::Char
    k::Int
end
"""
Rank-2k update of one triangle, `C = α op(A) op(B)ᵀ + α op(B) op(A)ᵀ + β C`
(`syr2k!`) or with adjoints and `conj(α)` (`her2k!`, `herm`), with the BLAS
characters `uplo` and `trans` and the inner dimension `k`; the case's
`n × n` is the size of `C`.
"""
struct Syr2kKernel <: BenchKernel
    herm::Bool
    uplo::Char
    trans::Char
    k::Int
end
"""
Product of one triangle, `C = α op(A) op(B) + β C` on the triangle `uplo`
(`gemmt!`), with the BLAS characters `uplo`, `transA` and `transB` and the
inner dimension `k`; the case's `n × n` is the size of `C`.
"""
struct GemmtKernel <: BenchKernel
    uplo::Char
    transA::Char
    transB::Char
    k::Int
end
"""
The reduction/update sequence of section 2.4 with row chunks of `chunk` rows:
`h = V'x`, `y = x - V h`, `dot(y, y)` and `nrm2(y)`, each chunk with its own
partial results, combined in chunk order.
"""
struct ComposedKernel <: BenchKernel
    chunk::Int
end

"""
    Case(kernel, T, m, n; stride = 1, offset = 0, generic = false, workspace = true,
         alpha, beta)

One benchmark case. For vector kernels `n` is the length and `m` is 0; for
`gemv!`, `op(A)` is `m × n`; for `gemm!`, `C` is `m × n`; for `syrk!` and
`herk!`, `C` is `n × n` with `m = n`; for the composed
workload, `V` is `m × n`.
`stride` and `offset` set the vector layout of level 1 and level 2 kernels;
the triangular matrix of TRSV and TRMV also has `offset` padding rows. Each
vector is a view with that stride, starting `offset` elements into its parent.
With `generic`, every vector of a level 2 case is a [`GenericVector`](@ref)
over that layout, which InnerBLAS reads through its generic path and a
library through the strided array it wraps. Without `workspace`, the
InnerBLAS backend calls a kernel that takes a workspace without one; the
libraries take none in either case.
`alpha` and `beta` have the type `real(T)` if real and `T` otherwise, as the
InnerBLAS entry points convert them.
"""
struct Case{K<:BenchKernel,T<:Number,A<:Number,B<:Number}
    kernel::K
    m::Int
    n::Int
    stride::Int
    offset::Int
    generic::Bool
    workspace::Bool
    alpha::A
    beta::B
end
function Case(kernel::BenchKernel, ::Type{T}, m::Integer, n::Integer; stride::Integer=1,
              offset::Integer=0, generic::Bool=false, workspace::Bool=true,
              alpha::Number=one(real(T)), beta::Number=zero(real(T))) where {T<:Number}
    a = alpha isa Real ? real(T)(alpha) : T(alpha)
    b = beta isa Real ? real(T)(beta) : T(beta)
    return Case{typeof(kernel),T,typeof(a),typeof(b)}(kernel, m, n, stride, offset, generic,
                                                     workspace, a, b)
end

"""
    without_workspace(case) -> Case

The case with `workspace = false`: the InnerBLAS backend calls its kernel
without a workspace (`bench/run.jl --no-workspace`). A `geqrf!` case takes
the default form, because the blocked algorithm requires a workspace.
"""
function without_workspace(c::Case{K,T,A,B}) where {K,T,A,B}
    return Case{K,T,A,B}(c.kernel, c.m, c.n, c.stride, c.offset, c.generic, false, c.alpha,
                         c.beta)
end
function without_workspace(c::Case{GeqrfKernel,T,A,B}) where {T,A,B}
    return Case{GeqrfKernel,T,A,B}(GeqrfKernel(false), c.m, c.n, c.stride, c.offset,
                                   c.generic, false, c.alpha, c.beta)
end

"""
    case_workspace(case, ops)

The workspace that the InnerBLAS backend passes: `ops.ws`, or `nothing` for a
case without workspace.
"""
case_workspace(c::Case, ops) = c.workspace ? ops.ws : nothing

eltype_of(::Case{K,T}) where {K,T} = T

function kernel_name(c::Case{K,T}) where {K,T}
    k = c.kernel
    k isa DotKernel && return T <: Real ? "dot" : k.conj ? "dotc" : "dotu"
    k isa AxpyKernel && return "axpy!"
    k isa AxpbyKernel && return "axpby!"
    k isa ScalKernel && return "scal!"
    k isa CopyKernel && return "copy!"
    k isa SwapKernel && return "swap!"
    k isa FillKernel && return "fill!"
    k isa AsumKernel && return "asum"
    k isa IamaxKernel && return "iamax"
    k isa Nrm2Kernel && return "nrm2"
    k isa RotKernel && return "rot!"
    k isa TriangularVectorKernel && return k.solve ? "trsv!" : "trmv!"
    k isa GemvKernel && return "gemv!"
    k isa SymvKernel && return k.herm ? "hemv!" : "symv!"
    k isa PotrfKernel && return "potrf!"
    k isa GetrfKernel && return "getrf!"
    k isa GeqrfKernel && return "geqrf!"
    k isa TrtriKernel && return "trtri!"
    k isa PotriKernel && return "potri!"
    k isa PotrsKernel && return "potrs!"
    k isa GetrsKernel && return "getrs!"
    k isa TrmmKernel && return "trmm!"
    k isa TrsmKernel && return "trsm!"
    k isa SymmKernel && return k.herm ? "hemm!" : "symm!"
    k isa GerKernel && return k.conj ? "gerc!" : "ger!"
    k isa SyrKernel && return k.herm ? "her!" : "syr!"
    k isa Syr2Kernel && return k.herm ? "her2!" : "syr2!"
    k isa GemmKernel && return "gemm!"
    k isa SyrkKernel && return k.herm ? "herk!" : "syrk!"
    k isa GemmtKernel && return "gemmt!"
    k isa Syr2kKernel && return k.herm ? "her2k!" : "syr2k!"
    return "composed"
end

"""
    case_algorithm(case[, backend]) -> InnerBLAS.Algorithm

The algorithm of the InnerBLAS call of `case`, which its record row states:
the algorithm of the backend's mode (`backend_algorithm`), or else
`innerblas_algorithm` of its kernel, and for `geqrf!` the form of the case.
"""
function case_algorithm(c::Case{K,T}, b::InnerBLASBackend=InnerBLASBackend()) where {K,T}
    op = algorithm_op(kernel_name(c))
    if op !== nothing
        alg = backend_algorithm(b, op, T)
        alg === nothing || return alg
    end
    c.kernel isa GeqrfKernel && !c.kernel.blocked &&
        return InnerBLAS.default_algorithm(InnerBLAS.geqrf!, zeros(T, 0, 0), zeros(T, 0))
    return innerblas_algorithm(op, T)
end

"""
    algorithm_label(alg) -> String

The text of an algorithm in a record row: `string(alg)`, except that a
profile inside `Fast` is named by its register file, since the backend
configuration of the record states its parameters.
"""
algorithm_label(alg) = string(alg)
algorithm_label(alg::InnerBLAS.Fast{<:InnerBLAS.GemmProfile}) =
    "Fast(tuned_profile, register_file=$(alg.profile.register_file))"

"""
    workspace_bytes(case, alg) -> Int

The workspace in bytes that the InnerBLAS kernel of `case` takes with the
algorithm `alg`, for the kernels whose operands hold a workspace `ws`.
"""
workspace_bytes(c::Case{GemvKernel,T}, alg) where {T} =
    InnerBLAS.gemv_workspace_size(T, c.m, c.n, alg)
workspace_bytes(c::Case{GemmKernel,T}, alg) where {T} =
    InnerBLAS.gemm_workspace_size(T, c.m, c.n, c.kernel.k, alg)
workspace_bytes(c::Case{SyrkKernel,T}, alg) where {T} =
    InnerBLAS.syrk_workspace_size(T, c.n, c.kernel.k, alg)
workspace_bytes(c::Case{<:Union{Syr2kKernel,GemmtKernel},T}, alg) where {T} =
    InnerBLAS.gemmt_workspace_size(T, c.n, c.kernel.k, alg)
workspace_bytes(c::Case{PotrfKernel,T}, alg) where {T} = InnerBLAS.potrf_workspace_size(T, c.n, alg)
workspace_bytes(c::Case{TrtriKernel,T}, alg) where {T} = InnerBLAS.trtri_workspace_size(T, c.n, alg)
workspace_bytes(c::Case{PotriKernel,T}, alg) where {T} = InnerBLAS.potri_workspace_size(T, c.n, alg)
workspace_bytes(c::Case{PotrsKernel,T}, alg) where {T} =
    InnerBLAS.potrs_workspace_size(T, c.m, c.n, alg)
workspace_bytes(c::Case{GetrsKernel,T}, alg) where {T} =
    InnerBLAS.getrs_workspace_size(T, c.m, c.n, alg)
workspace_bytes(c::Case{GetrfKernel,T}, alg) where {T} =
    InnerBLAS.getrf_workspace_size(T, c.m, c.n, alg)
workspace_bytes(c::Case{GeqrfKernel,T}, alg) where {T} =
    InnerBLAS.geqrf_workspace_size(T, c.m, c.n, alg)
workspace_bytes(c::Case{SymmKernel,T}, alg) where {T} =
    InnerBLAS.symm_workspace_size(T, c.kernel.side, c.m, c.n, alg)
workspace_bytes(c::Case{TrmmKernel,T}, alg) where {T} =
    InnerBLAS.trmm_workspace_size(T, c.kernel.side, c.m, c.n, alg)
workspace_bytes(c::Case{TrsmKernel,T}, alg) where {T} =
    InnerBLAS.trsm_workspace_size(T, c.kernel.side, c.m, c.n, alg)
workspace_bytes(c::Case{SymvKernel,T}, alg) where {T} =
    InnerBLAS.symv_workspace_size(T, c.n, alg)

"""
    backend_operands(backend, case, ops) -> NamedTuple

The operands of `make_operands` for the backend: unchanged for the
libraries; for an InnerBLAS mode, with a workspace `ws` of at least the
bytes that the algorithm of its call takes (`case_algorithm`,
`workspace_bytes`), so that every mode runs with the workspace that a
caller would pass to it. The query runs here, outside the timed calls.
"""
function backend_operands(b::Backend, c::Case, ops)
    (b isa InnerBLASBackend && haskey(ops, :ws)) || return ops
    op = algorithm_op(kernel_name(c))
    op === nothing && return ops
    bytes = workspace_bytes(c, case_algorithm(c, b))
    bytes <= length(ops.ws) && return ops
    return merge(ops, (; ws=Vector{UInt8}(undef, bytes)))
end

"""
    case_fields(case) -> Dict

The fields of a record row that identify the case.
"""
function case_fields(c::Case{K,T}) where {K,T}
    d = Dict{String,Any}("kernel" => kernel_name(c), "eltype" => string(T), "m" => c.m,
                         "n" => c.n, "stride" => c.stride, "offset" => c.offset,
                         "alpha" => string(c.alpha), "beta" => string(c.beta))
    c.kernel isa GemvKernel && (d["trans"] = string(c.kernel.trans))
    if c.kernel isa TriangularVectorKernel
        d["uplo"] = string(c.kernel.uplo)
        d["trans"] = string(c.kernel.trans)
        d["diag"] = string(c.kernel.diag)
    end
    if c.kernel isa GemmKernel
        d["transA"] = string(c.kernel.transA)
        d["transB"] = string(c.kernel.transB)
        d["k"] = c.kernel.k
    end
    if c.kernel isa Union{SyrkKernel,Syr2kKernel}
        d["uplo"] = string(c.kernel.uplo)
        d["trans"] = string(c.kernel.trans)
        d["k"] = c.kernel.k
    end
    if c.kernel isa GemmtKernel
        d["uplo"] = string(c.kernel.uplo)
        d["transA"] = string(c.kernel.transA)
        d["transB"] = string(c.kernel.transB)
        d["k"] = c.kernel.k
    end
    c.kernel isa Union{SymvKernel,SyrKernel,Syr2Kernel,PotrfKernel,PotriKernel,PotrsKernel} &&
        (d["uplo"] = string(c.kernel.uplo))
    c.kernel isa GetrsKernel && (d["trans"] = string(c.kernel.trans))
    if c.kernel isa TrtriKernel
        d["uplo"] = string(c.kernel.uplo)
        d["diag"] = string(c.kernel.diag)
    end
    if c.kernel isa SymmKernel
        d["side"] = string(c.kernel.side)
        d["uplo"] = string(c.kernel.uplo)
    end
    if c.kernel isa Union{TrmmKernel,TrsmKernel}
        d["side"] = string(c.kernel.side)
        d["uplo"] = string(c.kernel.uplo)
        d["trans"] = string(c.kernel.trans)
        d["diag"] = string(c.kernel.diag)
    end
    c.kernel isa ComposedKernel && (d["chunk"] = c.kernel.chunk)
    # Fields that earlier records lack keep their rows' identity: a field is
    # written only where a case differs from those rows.
    c.generic && (d["layout"] = "generic")
    c.workspace || (d["workspace"] = "none")
    c.kernel isa GeqrfKernel && !c.kernel.blocked && (d["form"] = "default")
    return d
end

"""
    strided_vector(rng, T, n, stride, offset) -> AbstractVector

`n` normally distributed values with the given stride, starting `offset`
elements into a parent of normally distributed values: the parent itself for
unit stride at offset 0, a unit-range view for unit stride at an offset, and
a step-range view otherwise. A step-range view costs a division in every
evaluation of its length, about 15 ns per call at the entry of a kernel on
the M1, which would inflate the latency of the unit-stride cases; the
stride 2 cases keep that cost, as any strided caller does.
"""
function strided_vector(rng::AbstractRNG, ::Type{T}, n::Integer, stride::Integer,
                        offset::Integer) where {T}
    last = offset + stride * (n - 1) + 1
    parent = stable_randn(rng, T, max(last, offset))
    stride == 1 && offset == 0 && return parent
    stride == 1 && return view(parent, (offset + 1):(offset + n))
    return view(parent, (offset + 1):stride:last)
end

"""
    GenericVector(v)

A vector that only forwards `size` and `getindex`/`setindex!` to `v`: it has
no strides, so InnerBLAS takes its generic path, as for any caller's vector
type without a strided layout.
"""
struct GenericVector{T,V<:AbstractVector{T}} <: AbstractVector{T}
    v::V
end
Base.size(g::GenericVector) = size(g.v)
Base.IndexStyle(::Type{<:GenericVector}) = IndexLinear()
Base.@propagate_inbounds Base.getindex(g::GenericVector, i::Int) = g.v[i]
Base.@propagate_inbounds Base.setindex!(g::GenericVector, x, i::Int) = (g.v[i] = x; g)

"""
    dense(v) -> AbstractVector

The strided array of `v` for a library call: the vector that a
[`GenericVector`](@ref) wraps, and `v` itself otherwise.
"""
dense(v::GenericVector) = v.v
dense(v::AbstractArray) = v

"""
    case_vector(rng, T, n, case) -> AbstractVector

A vector of `n` normally distributed values with the stride and offset of the
case (`strided_vector`), wrapped in a [`GenericVector`](@ref) for a generic
case. Unit-stride cases at offset 0 draw the same values as a plain
`stable_randn(rng, T, n)`.
"""
function case_vector(rng::AbstractRNG, ::Type{T}, n::Integer, c::Case) where {T}
    v = strided_vector(rng, T, n, c.stride, c.offset)
    return c.generic ? GenericVector(v) : v
end

"""
    layout_copy(v) -> AbstractVector

A copy of `v` with the same layout: a view with the same indices of a copy of
its parent.
"""
layout_copy(v::SubArray) = view(copy(parent(v)), parentindices(v)...)
layout_copy(v::GenericVector) = GenericVector(layout_copy(v.v))
layout_copy(v::AbstractArray) = copy(v)

"""
    make_operands(case, rng; callers = 1) -> NamedTuple

Generate the operands of `case` from `rng`. Kernels that write their output
also get `y0`, the values to restore before each timed call. The composed
workload gets its partial outputs and the number of callers among which its
chunks are divided.
"""
function make_operands(c::Case{DotKernel,T}, rng::AbstractRNG; callers::Integer=1) where {T}
    x = strided_vector(rng, T, c.n, c.stride, c.offset)
    y = strided_vector(rng, T, c.n, c.stride, c.offset)
    return (; x, y)
end
function make_operands(c::Case{AxpyKernel,T}, rng::AbstractRNG;
                       callers::Integer=1) where {T}
    x = strided_vector(rng, T, c.n, c.stride, c.offset)
    y = strided_vector(rng, T, c.n, c.stride, c.offset)
    return (; x, y, y0=collect(y))
end
function make_operands(c::Case{AxpbyKernel,T}, rng::AbstractRNG;
                       callers::Integer=1) where {T}
    x = strided_vector(rng, T, c.n, c.stride, c.offset)
    y = strided_vector(rng, T, c.n, c.stride, c.offset)
    return (; x, y, y0=collect(y))
end
function make_operands(c::Case{ScalKernel,T}, rng::AbstractRNG;
                       callers::Integer=1) where {T}
    y = strided_vector(rng, T, c.n, c.stride, c.offset)
    return (; y, y0=collect(y))
end
function make_operands(c::Case{CopyKernel,T}, rng::AbstractRNG;
                       callers::Integer=1) where {T}
    x = strided_vector(rng, T, c.n, c.stride, c.offset)
    y = strided_vector(rng, T, c.n, c.stride, c.offset)
    return (; x, y)
end
function make_operands(c::Case{<:Union{SwapKernel,RotKernel},T}, rng::AbstractRNG;
                       callers::Integer=1) where {T}
    x = strided_vector(rng, T, c.n, c.stride, c.offset)
    y = strided_vector(rng, T, c.n, c.stride, c.offset)
    return (; x, y, x0=collect(x), y0=collect(y))
end
function make_operands(c::Case{FillKernel,T}, rng::AbstractRNG;
                       callers::Integer=1) where {T}
    return (; y=strided_vector(rng, T, c.n, c.stride, c.offset))
end
function make_operands(c::Case{<:Union{Nrm2Kernel,AsumKernel,IamaxKernel},T},
                       rng::AbstractRNG; callers::Integer=1) where {T}
    return (; x=strided_vector(rng, T, c.n, c.stride, c.offset))
end
# The workspace of the InnerBLAS gemv!, which its column form uses for a
# large matrix with β != 0, as a caller in threaded code would pass it; the
# libraries take none.
function make_operands(c::Case{GemvKernel,T}, rng::AbstractRNG;
                       callers::Integer=1) where {T}
    A = c.kernel.trans == 'N' ? stable_randn(rng, T, c.m, c.n) : stable_randn(rng, T, c.n, c.m)
    x = case_vector(rng, T, c.n, c)
    y = case_vector(rng, T, c.m, c)
    alg = InnerBLAS.default_algorithm(InnerBLAS.gemv!, A, x, y)
    ws = Vector{UInt8}(undef, InnerBLAS.gemv_workspace_size(T, c.m, c.n, alg))
    return (; A, x, y, y0=copy(y), ws)
end
# The product, with the output `C` named `y` as for the other kernels, and the
# workspace of the default InnerBLAS gemm!, which packs a large product into
# it, as a caller in threaded code would pass it; the libraries take none.
function make_operands(c::Case{GemmKernel,T}, rng::AbstractRNG;
                       callers::Integer=1) where {T}
    k = c.kernel.k
    A = c.kernel.transA == 'N' ? stable_randn(rng, T, c.m, k) : stable_randn(rng, T, k, c.m)
    B = c.kernel.transB == 'N' ? stable_randn(rng, T, k, c.n) : stable_randn(rng, T, c.n, k)
    y = stable_randn(rng, T, c.m, c.n)
    ws = Vector{UInt8}(undef, InnerBLAS.gemm_workspace_size(T, c.m, c.n, k))
    return (; A, B, y, y0=copy(y), ws)
end
# The update, with the output `C` named `y`, and the workspace of the default
# InnerBLAS syrk!. For herk! of a complex type the diagonal of C is real, as
# the BLAS assumes.
function make_operands(c::Case{SyrkKernel,T}, rng::AbstractRNG;
                       callers::Integer=1) where {T}
    k = c.kernel.k
    A = c.kernel.trans == 'N' ? stable_randn(rng, T, c.n, k) : stable_randn(rng, T, k, c.n)
    y = stable_randn(rng, T, c.n, c.n)
    c.kernel.herm && T <: Complex && foreach(i -> (y[i, i] = real(y[i, i])), 1:c.n)
    ws = Vector{UInt8}(undef, InnerBLAS.syrk_workspace_size(T, c.n, k))
    return (; A, y, y0=copy(y), ws)
end
# The rank-2k update, as the rank-k update, with the second operand B of
# the size of A and the workspace of gemmt!.
function make_operands(c::Case{Syr2kKernel,T}, rng::AbstractRNG;
                       callers::Integer=1) where {T}
    k = c.kernel.k
    A = c.kernel.trans == 'N' ? stable_randn(rng, T, c.n, k) : stable_randn(rng, T, k, c.n)
    B = c.kernel.trans == 'N' ? stable_randn(rng, T, c.n, k) : stable_randn(rng, T, k, c.n)
    y = stable_randn(rng, T, c.n, c.n)
    c.kernel.herm && T <: Complex && foreach(i -> (y[i, i] = real(y[i, i])), 1:c.n)
    ws = Vector{UInt8}(undef, InnerBLAS.gemmt_workspace_size(T, c.n, k))
    return (; A, B, y, y0=copy(y), ws)
end
# The product of one triangle, with the output `C` named `y`, and the
# workspace of the default InnerBLAS gemmt!.
function make_operands(c::Case{GemmtKernel,T}, rng::AbstractRNG;
                       callers::Integer=1) where {T}
    k = c.kernel.k
    A = c.kernel.transA == 'N' ? stable_randn(rng, T, c.n, k) : stable_randn(rng, T, k, c.n)
    B = c.kernel.transB == 'N' ? stable_randn(rng, T, k, c.n) : stable_randn(rng, T, c.n, k)
    y = stable_randn(rng, T, c.n, c.n)
    ws = Vector{UInt8}(undef, InnerBLAS.gemmt_workspace_size(T, c.n, k))
    return (; A, B, y, y0=copy(y), ws)
end
function make_operands(c::Case{GerKernel,T}, rng::AbstractRNG;
                       callers::Integer=1) where {T}
    A = stable_randn(rng, T, c.m, c.n)
    return (; x=case_vector(rng, T, c.m, c), y=case_vector(rng, T, c.n, c), A, A0=copy(A))
end
function make_operands(c::Case{PotrfKernel,T}, rng::AbstractRNG;
                       callers::Integer=1) where {T}
    # B B^H / n + I: Hermitian positive definite with eigenvalues in [1, 5].
    B = stable_randn(rng, T, c.n, c.n)
    A = B * B'
    for j in 1:c.n, i in 1:c.n
        A[i, j] = A[i, j] / c.n + (i == j ? one(T) : zero(T))
    end
    ws = Vector{UInt8}(undef, InnerBLAS.potrf_workspace_size(T, c.n))
    return (; A, A0=copy(A), ws)
end
function make_operands(c::Case{TrtriKernel,T}, rng::AbstractRNG;
                       callers::Integer=1) where {T}
    # Off-diagonal elements of order 1/n and a diagonal of modulus between 1
    # and 2 with random signs: a well-conditioned triangle. The other
    # triangle holds normal values, which the kernel must not change.
    n = c.n
    A = stable_randn(rng, T, n, n)
    for j in 1:n, i in 1:n
        if i == j
            A[i, i] = (1 + abs(real(A[i, i])) / (1 + abs(real(A[i, i])))) *
                      (real(A[i, i]) < 0 ? -1 : 1)
        elseif (c.kernel.uplo == 'U') == (i < j)
            A[i, j] /= n
        end
    end
    ws = Vector{UInt8}(undef, operand_bytes(InnerBLAS.trtri_workspace_size, InnerBLAS.trtri!, T, n))
    return (; A, A0=copy(A), ws)
end
function make_operands(c::Case{PotriKernel,T}, rng::AbstractRNG;
                       callers::Integer=1) where {T}
    # The Cholesky factor of B B^H / n + I, whose eigenvalues lie in [1, 5],
    # computed by the reference potrf!; the other triangle holds the matrix.
    n = c.n
    B = stable_randn(rng, T, n, n)
    A = B * B'
    for j in 1:n, i in 1:n
        A[i, j] = A[i, j] / n + (i == j ? one(T) : zero(T))
    end
    InnerBLAS.potrf!(c.kernel.uplo, A, InnerBLAS.Reference())
    ws = Vector{UInt8}(undef, operand_bytes(InnerBLAS.potri_workspace_size, InnerBLAS.potri!, T, n))
    wst = Vector{UInt8}(undef, operand_bytes(InnerBLAS.trtri_workspace_size, InnerBLAS.trtri!, T, n))
    return (; A, A0=copy(A), ws, wst)
end
# The bytes of a workspace that covers a call of `f` without an algorithm and
# with its reproducible default, which select different routes. `query` is
# the workspace query of `f` and `dims` its arguments after the element type.
operand_bytes(query, f, ::Type{T}, dims...) where {T} =
    max(query(T, dims...), query(T, dims..., InnerBLAS.default_algorithm(f, T)))
function make_operands(c::Case{PotrsKernel,T}, rng::AbstractRNG;
                       callers::Integer=1) where {T}
    # The Cholesky factor of B B^H / m + I, computed by the reference potrf!,
    # and normal right-hand sides.
    m = c.m
    G = stable_randn(rng, T, m, m)
    A = G * G'
    for j in 1:m, i in 1:m
        A[i, j] = A[i, j] / m + (i == j ? one(T) : zero(T))
    end
    InnerBLAS.potrf!(c.kernel.uplo, A, InnerBLAS.Reference())
    B = stable_randn(rng, T, m, c.n)
    ws = Vector{UInt8}(undef, InnerBLAS.potrs_workspace_size(T, m, c.n))
    return (; A, B, B0=copy(B), ws)
end
function make_operands(c::Case{GetrsKernel,T}, rng::AbstractRNG;
                       callers::Integer=1) where {T}
    # The LU factorization of a normal matrix divided by m plus twice the
    # identity, computed by the reference getrf!, and normal right-hand
    # sides.
    m = c.m
    A = stable_randn(rng, T, m, m)
    for j in 1:m, i in 1:m
        A[i, j] = A[i, j] / m + (i == j ? 2 * one(T) : zero(T))
    end
    ipiv = zeros(Int, m)
    InnerBLAS.getrf!(A, ipiv, InnerBLAS.Reference())
    B = stable_randn(rng, T, m, c.n)
    ws = Vector{UInt8}(undef, InnerBLAS.getrs_workspace_size(T, m, c.n))
    return (; A, ipiv, B, B0=copy(B), ws)
end
function make_operands(c::Case{GetrfKernel,T}, rng::AbstractRNG;
                       callers::Integer=1) where {T}
    A = stable_randn(rng, T, c.m, c.n)
    ipiv = zeros(Int, min(c.m, c.n))
    ws = Vector{UInt8}(undef, InnerBLAS.getrf_workspace_size(T, c.m, c.n))
    return (; A, A0=copy(A), ipiv, ws)
end
function make_operands(c::Case{GeqrfKernel,T}, rng::AbstractRNG;
                       callers::Integer=1) where {T}
    A = stable_randn(rng, T, c.m, c.n)
    tau = zeros(T, min(c.m, c.n))
    # The algorithm is resolved here, because its query allocates and the
    # timed call must not.
    alg = case_algorithm(c)
    ws = Vector{UInt8}(undef, InnerBLAS.geqrf_workspace_size(T, c.m, c.n, alg))
    # The work array of the library's geqrf, 64 elements per column, which
    # covers the blocked form of LAPACK; the Julia wrapper would allocate
    # one on every call.
    work = Vector{T}(undef, max(1, 64 * c.n))
    return (; A, A0=copy(A), tau, ws, work, alg)
end
function make_operands(c::Case{SymmKernel,T}, rng::AbstractRNG;
                       callers::Integer=1) where {T}
    k = c.kernel.side == 'L' ? c.m : c.n
    A = stable_randn(rng, T, k, k)
    B = stable_randn(rng, T, c.m, c.n)
    y = stable_randn(rng, T, c.m, c.n)
    ws = Vector{UInt8}(undef, InnerBLAS.symm_workspace_size(T, c.kernel.side, c.m, c.n))
    return (; A, B, y, y0=copy(y), ws)
end
function make_operands(c::Case{TrmmKernel,T}, rng::AbstractRNG;
                       callers::Integer=1) where {T}
    k = c.kernel.side == 'L' ? c.m : c.n
    A = stable_randn(rng, T, k, k)
    B = stable_randn(rng, T, c.m, c.n)
    ws = Vector{UInt8}(undef, InnerBLAS.trmm_workspace_size(T, c.kernel.side, c.m, c.n))
    return (; A, B, B0=copy(B), ws)
end
function make_operands(c::Case{TrsmKernel,T}, rng::AbstractRNG;
                       callers::Integer=1) where {T}
    k = c.kernel.side == 'L' ? c.m : c.n
    A = stable_randn(rng, T, k, k) ./ max(k, 1)
    # Small off-diagonal entries keep unit and non-unit solves well conditioned.
    for i in 1:k
        A[i, i] = T(2)
    end
    B = stable_randn(rng, T, c.m, c.n)
    ws = Vector{UInt8}(undef, InnerBLAS.trsm_workspace_size(T, c.kernel.side, c.m, c.n))
    return (; A, B, B0=copy(B), ws)
end
function make_operands(c::Case{SymvKernel,T}, rng::AbstractRNG;
                       callers::Integer=1) where {T}
    A = stable_randn(rng, T, c.n, c.n)
    x = case_vector(rng, T, c.n, c)
    y = case_vector(rng, T, c.n, c)
    alg = InnerBLAS.default_algorithm(InnerBLAS.symv!, A, x, y)
    ws = Vector{UInt8}(undef, InnerBLAS.symv_workspace_size(T, c.n, alg))
    return (; A, x, y, y0=copy(y), ws)
end
function make_operands(c::Case{SyrKernel,T}, rng::AbstractRNG;
                       callers::Integer=1) where {T}
    A = stable_randn(rng, T, c.n, c.n)
    return (; x=case_vector(rng, T, c.n, c), A, A0=copy(A))
end
function make_operands(c::Case{Syr2Kernel,T}, rng::AbstractRNG;
                       callers::Integer=1) where {T}
    A = stable_randn(rng, T, c.n, c.n)
    return (; x=case_vector(rng, T, c.n, c), y=case_vector(rng, T, c.n, c), A, A0=copy(A))
end
function make_operands(c::Case{ComposedKernel,T}, rng::AbstractRNG;
                       callers::Integer=1) where {T}
    n, k, L = c.m, c.n, c.kernel.chunk
    n % L == 0 || error("composed: chunk length $L does not divide $n")
    nchunks = n ÷ L
    V = stable_randn(rng, T, n, k)
    x = stable_randn(rng, T, n)
    return (; V, x, y=zeros(T, n), H=zeros(T, k, nchunks), h=zeros(T, k),
            d=zeros(T, nchunks), cn=zeros(real(T), nchunks), callers=Int(callers))
end

"""
    reads_output(case) -> Bool

Whether the kernel reads the output that it writes, so that repeated calls
work on changed data: `axpy!`, `scal!`, `swap!`, `rot!`, `ger!` and `gerc!`;
`axpby!`, `gemv!`, `gemm!`, `syrk!` and `herk!` with `β != 0`.
"""
reads_output(::Case{<:Union{DotKernel,Nrm2Kernel,AsumKernel,IamaxKernel}}) = false
reads_output(::Case{<:Union{CopyKernel,FillKernel}}) = false
reads_output(::Case{<:Union{AxpyKernel,ScalKernel,SwapKernel,RotKernel}}) = true
reads_output(c::Case{AxpbyKernel}) = !iszero(c.beta)
reads_output(c::Case{<:Union{GemvKernel,SymvKernel,GemmKernel,SyrkKernel,GemmtKernel,
                             Syr2kKernel,SymmKernel}}) = !iszero(c.beta)
reads_output(::Case{<:Union{PotrfKernel,GetrfKernel,GeqrfKernel,TrtriKernel,PotriKernel,
                             TrmmKernel,TrsmKernel,PotrsKernel,GetrsKernel}}) = true
reads_output(::Case{GerKernel}) = true
reads_output(::Case{<:Union{SyrKernel,Syr2Kernel}}) = true
reads_output(::Case{ComposedKernel}) = false

"""
    restore!(case, ops)

Restore the output of a kernel that reads it, and leave it in the caches
(`restore_output!`).
"""
restore!(::Case, ops) = ops
function restore!(::Case{<:Union{AxpyKernel,AxpbyKernel,ScalKernel,GemvKernel,SymvKernel,
                                 GemmKernel,SyrkKernel,GemmtKernel,Syr2kKernel,
                                 SymmKernel}}, ops)
    restore_output!(ops.y, ops.y0)
    return ops
end
function restore!(::Case{<:Union{TrmmKernel,TrsmKernel,PotrsKernel,GetrsKernel}}, ops)
    restore_output!(ops.B, ops.B0)
    return ops
end
function restore!(::Case{<:Union{GerKernel,SyrKernel,Syr2Kernel,PotrfKernel,GetrfKernel,
                                 GeqrfKernel,TrtriKernel,PotriKernel}}, ops)
    restore_output!(ops.A, ops.A0)
    return ops
end
function restore!(::Case{<:Union{SwapKernel,RotKernel}}, ops)
    restore_output!(ops.x, ops.x0)
    restore_output!(ops.y, ops.y0)
    return ops
end

"""
    restore_output!(y, y0)

Restore `y` from `y0`, then read every restored element to prepare a warm
case. A dense copy can use a library routine with non-temporal stores;
reading afterward brings the working set into cache as far as it fits.
Both restoration and this read occur outside the timed kernel call.
"""
function restore_output!(y::AbstractArray, y0::AbstractArray)
    copyto!(y, y0)
    Base.donotdelete(sum(y))
    return y
end

"""
    with_output_copy(case, ops) -> NamedTuple

Operands that share the inputs of `ops` and have their own copy of the output,
for the prepared batches of the timing.
"""
with_output_copy(::Case, ops) = merge(ops, (; y=layout_copy(ops.y)))
with_output_copy(::Case{<:Union{GerKernel,SyrKernel,Syr2Kernel,PotrfKernel,TrtriKernel,
                                 PotriKernel}}, ops) =
    merge(ops, (; A=layout_copy(ops.A)))
with_output_copy(::Case{GetrfKernel}, ops) =
    merge(ops, (; A=layout_copy(ops.A), ipiv=copy(ops.ipiv)))
with_output_copy(::Case{<:Union{TrmmKernel,TrsmKernel,PotrsKernel,GetrsKernel}}, ops) =
    merge(ops, (; B=layout_copy(ops.B)))
with_output_copy(::Case{GeqrfKernel}, ops) =
    merge(ops, (; A=layout_copy(ops.A), tau=copy(ops.tau), work=copy(ops.work)))
with_output_copy(::Case{<:Union{SwapKernel,RotKernel}}, ops) =
    merge(ops, (; x=layout_copy(ops.x), y=layout_copy(ops.y)))

"""
    call!(backend, case, ops)

Run the case once and return its result: the value of a reduction, or the
output.
"""
call!(b::Backend, c::Case{DotKernel}, ops) = bl_dot(b, c.kernel.conj, ops.x, ops.y)
call!(b::Backend, c::Case{AxpyKernel}, ops) = bl_axpy!(b, c.alpha, ops.x, ops.y)
call!(b::Backend, c::Case{AxpbyKernel}, ops) = bl_axpby!(b, c.alpha, ops.x, c.beta, ops.y)
call!(b::Backend, c::Case{ScalKernel}, ops) = bl_scal!(b, c.alpha, ops.y)
call!(b::Backend, c::Case{CopyKernel}, ops) = bl_copy!(b, ops.y, ops.x)
call!(b::Backend, c::Case{SwapKernel}, ops) = bl_swap!(b, ops.x, ops.y)
call!(b::Backend, c::Case{FillKernel}, ops) = bl_fill!(b, ops.y, c.alpha)
call!(b::Backend, c::Case{AsumKernel}, ops) = bl_asum(b, ops.x)
call!(b::Backend, c::Case{IamaxKernel}, ops) = bl_iamax(b, ops.x)
call!(b::Backend, c::Case{Nrm2Kernel}, ops) = bl_nrm2(b, ops.x)
call!(b::Backend, c::Case{RotKernel}, ops) = bl_rot!(b, ops.x, ops.y, c.alpha, c.beta)
function call!(b::Backend, c::Case{GemvKernel}, ops)
    return bl_gemv!(b, c.kernel.trans, c.alpha, ops.A, ops.x, c.beta, ops.y,
                    case_workspace(c, ops))
end
function call!(b::Backend, c::Case{GemmKernel}, ops)
    k = c.kernel
    return bl_gemm!(b, k.transA, k.transB, c.alpha, ops.A, ops.B, c.beta, ops.y,
                    case_workspace(c, ops))
end
function call!(b::Backend, c::Case{SyrkKernel}, ops)
    k = c.kernel
    return bl_syrk!(b, k.herm, k.uplo, k.trans, c.alpha, ops.A, c.beta, ops.y,
                    case_workspace(c, ops))
end
function call!(b::Backend, c::Case{Syr2kKernel}, ops)
    k = c.kernel
    return bl_syr2k!(b, k.herm, k.uplo, k.trans, c.alpha, ops.A, ops.B, c.beta, ops.y,
                     case_workspace(c, ops))
end
function call!(b::Backend, c::Case{GemmtKernel}, ops)
    k = c.kernel
    return bl_gemmt!(b, k.uplo, k.transA, k.transB, c.alpha, ops.A, ops.B, c.beta, ops.y,
                     case_workspace(c, ops))
end
call!(b::Backend, c::Case{GerKernel}, ops) =
    bl_ger!(b, c.kernel.conj, c.alpha, ops.x, ops.y, ops.A)
call!(b::Backend, c::Case{PotrfKernel}, ops) =
    bl_potrf!(b, c.kernel.uplo, ops.A, case_workspace(c, ops))
call!(b::Backend, c::Case{GetrfKernel}, ops) =
    bl_getrf!(b, ops.A, ops.ipiv, case_workspace(c, ops))
call!(b::Backend, c::Case{GeqrfKernel}, ops) =
    bl_geqrf!(b, ops.A, ops.tau, case_workspace(c, ops), ops.work, ops.alg)
call!(b::Backend, c::Case{TrtriKernel}, ops) =
    bl_trtri!(b, c.kernel.uplo, c.kernel.diag, ops.A, case_workspace(c, ops))
call!(b::Backend, c::Case{PotriKernel}, ops) =
    bl_potri!(b, c.kernel.uplo, ops.A, case_workspace(c, ops))
call!(b::Backend, c::Case{PotrsKernel}, ops) =
    bl_potrs!(b, c.kernel.uplo, ops.A, ops.B, case_workspace(c, ops))
call!(b::Backend, c::Case{GetrsKernel}, ops) =
    bl_getrs!(b, c.kernel.trans, ops.A, ops.ipiv, ops.B, case_workspace(c, ops))
function call!(b::Backend, c::Case{SymmKernel}, ops)
    k = c.kernel
    return bl_symm!(b, k.herm, k.side, k.uplo, c.alpha, ops.A, ops.B, c.beta, ops.y,
                    case_workspace(c, ops))
end
function call!(b::Backend, c::Case{TrmmKernel}, ops)
    k = c.kernel
    return bl_trmm!(b, k.side, k.uplo, k.trans, k.diag, c.alpha, ops.A, ops.B,
                    case_workspace(c, ops))
end
function call!(b::Backend, c::Case{TrsmKernel}, ops)
    k = c.kernel
    return bl_trsm!(b, k.side, k.uplo, k.trans, k.diag, c.alpha, ops.A, ops.B,
                    case_workspace(c, ops))
end
call!(b::Backend, c::Case{SymvKernel}, ops) =
    bl_symv!(b, c.kernel.herm, c.kernel.uplo, c.alpha, ops.A, ops.x, c.beta, ops.y,
             case_workspace(c, ops))
call!(b::Backend, c::Case{SyrKernel}, ops) =
    bl_syr!(b, c.kernel.herm, c.kernel.uplo, c.alpha, ops.x, ops.A)
call!(b::Backend, c::Case{Syr2Kernel}, ops) =
    bl_syr2!(b, c.kernel.herm, c.kernel.uplo, c.alpha, ops.x, ops.y, ops.A)
call!(b::Backend, c::Case{ComposedKernel}, ops) = composed!(b, c, ops)

function composed_partial!(b::Backend, c::Case{ComposedKernel,T}, ops, r) where {T}
    L = c.kernel.chunk
    rows = ((r - 1) * L + 1):(r * L)
    trans = T <: Complex ? 'C' : 'T'
    bl_gemv!(b, trans, one(real(T)), view(ops.V, rows, :), view(ops.x, rows),
             zero(real(T)), view(ops.H, :, r))
    return nothing
end
function composed_combine!(b::Backend, ops)
    T = eltype(ops.h)
    fill!(ops.h, zero(T))
    for r in axes(ops.H, 2)
        bl_axpy!(b, one(real(T)), view(ops.H, :, r), ops.h)
    end
    return nothing
end
function composed_update!(b::Backend, c::Case{ComposedKernel,T}, ops, r) where {T}
    L = c.kernel.chunk
    rows = ((r - 1) * L + 1):(r * L)
    yr = view(ops.y, rows)
    copyto!(yr, view(ops.x, rows))
    bl_gemv!(b, 'N', -one(real(T)), view(ops.V, rows, :), ops.h, one(real(T)), yr)
    ops.d[r] = bl_dot(b, true, yr, yr)
    ops.cn[r] = bl_nrm2(b, yr)
    return nothing
end
function composed_result(b::Backend, ops)
    s = zero(eltype(ops.d))
    for r in eachindex(ops.d)
        s += ops.d[r]
    end
    return (; s, r=bl_nrm2(b, ops.cn))
end
"""
    composed!(backend, case, ops) -> (; s, r)

The reduction/update sequence of section 2.4, with the chunks divided among
`ops.callers` callers in contiguous blocks, one Julia thread each:

1. each chunk `r` computes its partial `H[:, r] = V[r, :]' * x[r]` with
   `gemv!`, and the partials are added into `h` with `axpy!` in chunk order;
2. each chunk computes `y[r] = x[r] - V[r, :] * h` with `gemv!` (`α = -1`,
   `β = 1` on a copy of `x[r]`), its partial `d[r] = dot(y[r], y[r])` and its
   norm `cn[r] = nrm2(y[r])`;
3. `s` is the sum of the partials in chunk order, and `r = nrm2(cn)`.
"""
function composed!(b::Backend, c::Case{ComposedKernel}, ops)
    nchunks = size(ops.H, 2)
    on_chunks(r -> composed_partial!(b, c, ops, r), ops.callers, nchunks)
    composed_combine!(b, ops)
    on_chunks(r -> composed_update!(b, c, ops, r), ops.callers, nchunks)
    return composed_result(b, ops)
end

# Run f(r) for the chunks r = 1:nchunks, divided in contiguous blocks among
# `callers` Julia threads.
function on_chunks(f, callers::Integer, nchunks::Integer)
    if callers == 1
        for r in 1:nchunks
            f(r)
        end
    else
        Threads.@threads :static for t in 1:callers
            lo = div((t - 1) * nchunks, callers) + 1
            hi = div(t * nchunks, callers)
            for r in lo:hi
                f(r)
            end
        end
    end
    return nothing
end

"""
    counts(case; line = 64) -> (; flops, bytes, modeled_bytes, footprint, kind, terms)

The nominal flops, the useful bytes (each input read once, each output written
once and read once if the kernel reads it), the modeled traffic where it
differs from the useful bytes, the bytes spanned by the operands, the
bandwidth kind that bounds the kernel, and the number of rounding-error terms
of the probabilistic diagnostic. The kind is the access pattern: `"sum"` for a
kernel that only reads, `"update"` for one that reads two arrays and writes
one of them in place, `"scale"` for one that writes in place what it reads,
`"copy"` for one that writes an array it does not read, and `"fill"` for one
that only writes. `line` is the cache line size in bytes.
"""
function counts(c::Case{K,T}; line::Integer=64) where {K,T}
    s = sizeof(T)
    cx = T <: Complex
    n, m = c.n, c.m
    span(len) = len == 0 ? 0 : (c.stride * (len - 1) + 1) * s
    waste = min(c.stride, max(1, line ÷ s))
    k = c.kernel
    if k isa DotKernel
        bytes = 2n * s
        return (; flops=(cx ? 8 : 2) * n, bytes, modeled_bytes=bytes * waste,
                footprint=2span(n), kind="sum", terms=n)
    elseif k isa AxpyKernel
        bytes = 3n * s
        # A complex α costs a complex multiply-add (8 flops) per element, a
        # real one two real multiply-adds (4), as for scal! and rot!.
        flops = (cx ? (c.alpha isa Complex ? 8 : 4) : 2) * n
        return (; flops, bytes, modeled_bytes=bytes * waste,
                footprint=2span(n), kind="update", terms=2n)
    elseif k isa AxpbyKernel
        bytes = (iszero(c.beta) ? 2 : 3) * n * s
        # Per complex element: 6 flops for a product with a complex scalar, 2
        # with a real one, and 2 for the sum.
        scaling(a) = a isa Complex ? 6 : 2
        flops = (iszero(c.beta) ? (cx ? scaling(c.alpha) : 1) :
                 cx ? scaling(c.alpha) + scaling(c.beta) + 2 : 3) * n
        return (; flops, bytes, modeled_bytes=bytes * waste,
                footprint=2span(n), kind=iszero(c.beta) ? "copy" : "update",
                terms=(iszero(c.beta) ? 1 : 3) * n)
    elseif k isa ScalKernel
        bytes = 2n * s
        flops = cx ? (c.alpha isa Complex ? 6 : 2) * n : n
        return (; flops, bytes, modeled_bytes=bytes * waste, footprint=span(n),
                kind="scale", terms=n)
    elseif k isa Union{CopyKernel,SwapKernel}
        bytes = (k isa SwapKernel ? 4 : 2) * n * s
        return (; flops=0, bytes, modeled_bytes=bytes * waste, footprint=2span(n),
                kind=k isa SwapKernel ? "scale" : "copy", terms=0)
    elseif k isa FillKernel
        bytes = n * s
        return (; flops=0, bytes, modeled_bytes=bytes * waste, footprint=span(n),
                kind="fill", terms=0)
    elseif k isa AsumKernel
        bytes = n * s
        return (; flops=(cx ? 2 : 1) * n, bytes, modeled_bytes=bytes * waste,
                footprint=span(n), kind="sum", terms=(cx ? 2 : 1) * n)
    elseif k isa IamaxKernel
        # The key |re| + |im| of a complex element is one addition; absolute
        # values and comparisons are not flops (theory, section "Counting flops").
        bytes = n * s
        return (; flops=cx ? n : 0, bytes, modeled_bytes=bytes * waste, footprint=span(n),
                kind="sum", terms=0)
    elseif k isa Nrm2Kernel
        bytes = n * s
        return (; flops=(cx ? 4 : 2) * n, bytes, modeled_bytes=bytes * waste,
                footprint=span(n), kind="sum", terms=(cx ? 2 : 1) * n)
    elseif k isa RotKernel
        # Each output is c times one input plus s times the other: 3 flops
        # per real component with a real s, and 5 with a complex s.
        bytes = 4n * s
        flops = cx ? (c.beta isa Complex ? 20 : 12) * n : 6n
        return (; flops, bytes, modeled_bytes=bytes * waste, footprint=2span(n),
                kind="scale", terms=4n)
    elseif k isa GemvKernel
        bytes = (m * n + n + m + (iszero(c.beta) ? 0 : m)) * s
        return (; flops=(cx ? 8 : 2) * m * n, bytes, modeled_bytes=bytes,
                footprint=(m * n + n + m) * s, kind="sum", terms=m * (n + 1))
    elseif k isa GemmKernel
        # A and B read once, C written once and read with β != 0; a product
        # with enough reuse is bound by flops, which the roofline states.
        kk = k.k
        bytes = (m * kk + kk * n + m * n + (iszero(c.beta) ? 0 : m * n)) * s
        return (; flops=(cx ? 8 : 2) * m * n * kk, bytes, modeled_bytes=bytes,
                footprint=(m * kk + kk * n + m * n) * s, kind="sum", terms=m * n * (kk + 1))
    elseif k isa SyrkKernel
        # The nominal counts of the triangle: n (n + 1) / 2 elements, each an
        # inner product of k terms; A read once, the triangle written once and
        # read with β != 0.
        kk = k.k
        tri = n * (n + 1) ÷ 2
        bytes = (n * kk + tri + (iszero(c.beta) ? 0 : tri)) * s
        return (; flops=(cx ? 8 : 2) * tri * kk, bytes, modeled_bytes=bytes,
                footprint=(n * kk + n * n) * s, kind="sum", terms=tri * (kk + 1))
    elseif k isa Syr2kKernel
        # The nominal counts of the triangle: inner products of 2k terms, A
        # and B each read once, the triangle written once and read with
        # β != 0.
        kk = k.k
        tri = n * (n + 1) ÷ 2
        bytes = (2 * n * kk + tri + (iszero(c.beta) ? 0 : tri)) * s
        return (; flops=(cx ? 8 : 2) * tri * 2kk, bytes, modeled_bytes=bytes,
                footprint=(2 * n * kk + n * n) * s, kind="sum", terms=tri * (2kk + 1))
    elseif k isa GemmtKernel
        # The nominal counts of the triangle, as for syrk!, with A and B each
        # read once.
        kk = k.k
        tri = n * (n + 1) ÷ 2
        bytes = (2 * n * kk + tri + (iszero(c.beta) ? 0 : tri)) * s
        return (; flops=(cx ? 8 : 2) * tri * kk, bytes, modeled_bytes=bytes,
                footprint=(2 * n * kk + n * n) * s, kind="sum", terms=tri * (kk + 1))
    elseif k isa GerKernel
        # A is read and written; each element takes one product and one fma.
        bytes = (2 * m * n + m + n) * s
        return (; flops=(cx ? 8 : 2) * m * n, bytes, modeled_bytes=bytes,
                footprint=(m * n + m + n) * s, kind="scale", terms=2m * n)
    elseif k isa PotrfKernel
        # The triangle is read and written; n^3 / 3 multiply-adds for a real
        # type, four times as many real ones for a complex type.
        tri = n * (n + 1) ÷ 2
        return (; flops=(cx ? 8 : 2) * n^3 ÷ 6, bytes=2 * tri * s, modeled_bytes=2 * tri * s,
                footprint=n * n * s, kind="sum", terms=n)
    elseif k isa GetrfKernel
        # The matrix is read and written; m n^2 - n^3 / 3 multiply-adds for
        # a real type with m >= n, four times as many real ones for a
        # complex type.
        kk = min(m, n)
        madds = m * n * kk - (m + n) * kk^2 ÷ 2 + kk^3 ÷ 3
        return (; flops=(cx ? 8 : 2) * madds, bytes=2 * m * n * s, modeled_bytes=2 * m * n * s,
                footprint=m * n * s, kind="sum", terms=kk)
    elseif k isa SymmKernel
        # The triangle of A, B and C read once, C written; m n k
        # multiply-adds.
        order = k.side == 'L' ? m : n
        tri = order * (order + 1) ÷ 2
        bytes = (tri + 2 * m * n + (iszero(c.beta) ? 0 : m * n)) * s
        return (; flops=(cx ? 8 : 2) * m * n * order, bytes, modeled_bytes=bytes,
                footprint=(order * order + 2 * m * n) * s, kind="sum", terms=order + 1)
    elseif k isa TrmmKernel
        # The stored triangle of A read once and B read and written once, as
        # the useful bytes of every kernel count them (bench/README.md,
        # section 1.4); each element of the triangle takes one multiply-add
        # per column of B (side 'L') or row (side 'R').
        order = k.side == 'L' ? m : n
        vectors = k.side == 'L' ? n : m
        tri = order * (order + 1) ÷ 2
        bytes = (tri + 2 * m * n) * s
        return (; flops=(cx ? 8 : 2) * tri * vectors, bytes, modeled_bytes=bytes,
                footprint=(order * order + m * n) * s, kind="sum", terms=order)
    elseif k isa TrsmKernel
        order = k.side == 'L' ? m : n
        vectors = k.side == 'L' ? n : m
        tri = order * (order + 1) ÷ 2
        bytes = (tri + 2 * m * n) * s
        # Conventional real solve count includes diagonal divisions; complex
        # solves use the corresponding four-times real operation estimate.
        flops = (cx ? 4 : 1) * order * order * vectors
        return (; flops, bytes, modeled_bytes=bytes,
                footprint=(order * order + m * n) * s, kind="sum", terms=order)
    elseif k isa GeqrfKernel
        # The matrix is read and written; 2 (m n^2 - n^3 / 3) multiply-adds
        # for a real type with m >= n, four times as many real ones for a
        # complex type.
        kk = min(m, n)
        madds = 2 * (m * n * kk - (m + n) * kk^2 ÷ 2 + kk^3 ÷ 3)
        return (; flops=(cx ? 8 : 2) * madds, bytes=2 * m * n * s, modeled_bytes=2 * m * n * s,
                footprint=m * n * s, kind="sum", terms=kk)
    elseif k isa TrtriKernel
        # The triangle is read and written; n^3 / 6 multiply-adds for a real
        # type, four times as many real ones for a complex type.
        tri = n * (n + 1) ÷ 2
        return (; flops=(cx ? 8 : 2) * n^3 ÷ 6, bytes=2 * tri * s, modeled_bytes=2 * tri * s,
                footprint=n * n * s, kind="sum", terms=n)
    elseif k isa PotriKernel
        # The triangle is read and written; n^3 / 6 multiply-adds for the
        # inverse and as many for the product, four times as many real ones
        # for a complex type.
        tri = n * (n + 1) ÷ 2
        return (; flops=(cx ? 8 : 2) * n^3 ÷ 3, bytes=2 * tri * s, modeled_bytes=2 * tri * s,
                footprint=n * n * s, kind="sum", terms=n)
    elseif k isa Union{PotrsKernel,GetrsKernel}
        # Two triangular solves of order m with n right-hand sides, m^2 n / 2
        # multiply-adds each for a real type, four times as many real ones
        # for a complex type; the triangles are read once and B is read and
        # written by each solve.
        tri = m * (m + 1) ÷ 2
        mat = k isa PotrsKernel ? tri : m * m
        bytes = (mat + 4 * m * n) * s
        return (; flops=(cx ? 8 : 2) * 2 * tri * n, bytes, modeled_bytes=bytes,
                footprint=(m * m + m * n) * s, kind="sum", terms=2m)
    elseif k isa SymvKernel
        # The triangle is read once; each of its elements feeds two products
        # (one per output it touches) and the diagonal one.
        tri = n * (n + 1) ÷ 2
        bytes = (tri + n + n + (iszero(c.beta) ? 0 : n)) * s
        return (; flops=(cx ? 8 : 2) * n * n, bytes, modeled_bytes=bytes,
                footprint=(n * n + 2n) * s, kind="sum", terms=n * (n + 1))
    elseif k isa SyrKernel
        # The triangle is read and written; each of its elements takes one
        # product and one fma.
        tri = n * (n + 1) ÷ 2
        bytes = (2 * tri + n) * s
        return (; flops=(cx ? 8 : 2) * tri, bytes, modeled_bytes=bytes,
                footprint=(n * n + n) * s, kind="scale", terms=2tri)
    elseif k isa Syr2Kernel
        # Two products and two fmas per element of the triangle, which is
        # read and written once per update.
        tri = n * (n + 1) ÷ 2
        bytes = (4 * tri + 2n) * s
        return (; flops=(cx ? 16 : 4) * tri, bytes, modeled_bytes=bytes,
                footprint=(n * n + 2n) * s, kind="scale", terms=4tri)
    else
        # V is m × n. Useful bytes: V and x read once, y written once. The
        # traffic model reads V and x in both passes; chunk-local vectors are
        # served from cache.
        nchunks = m ÷ k.chunk
        f = cx ? 8 : 2
        flops = f * (2m * n + n * nchunks) + f * m + (cx ? 4 : 2) * m
        return (; flops, bytes=(m * n + 2m) * s, modeled_bytes=(2m * n + 3m) * s,
                footprint=(m * n + 2m) * s, kind="sum", terms=2m * n + 3m)
    end
end

include("triangular_vectors.jl")
include("compositions.jl")
