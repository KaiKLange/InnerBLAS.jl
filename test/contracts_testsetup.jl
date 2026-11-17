# The kernel contract table: one entry per public
# kernel with the builders of a small call, the output argument, the default
# algorithm and its family for the BLAS types, and the workspace query. The
# cross-cutting items of `contract_tests.jl` are generated from it, so that a
# rule holds for every kernel, and a meta-test fails when a public kernel has
# no entry.

@testsetup module KernelContracts
using InnerBLAS, LinearAlgebra, Test
export Contract, CONTRACTS, array_contracts, call_with, output_of, offset_axes_rejected
export check_small_workspace, check_readonly_aliasing

"""
    Contract(name, arrays, call, output, default, family, workspace, callws)

The contract of one public kernel for the generated items: `arrays(T)` builds
the arrays of a small call of element type `T` as a named tuple, `call(a,
alg)` runs the kernel on those arrays with the algorithm `alg` or the default
for `nothing`, `output` names the array the kernel writes (`nothing` for a
reduction), `default(a)` gives the default algorithm, `family` the algorithm
type of the default for the BLAS types, and `workspace(T, a, alg)` the workspace
query with `callws(a, ws, alg)` the call that takes a workspace, or `nothing` for
a kernel without one.
"""
struct Contract
    name::Symbol
    arrays::Function
    call::Function
    output::Union{Symbol,Nothing}
    default::Function
    family::Type
    workspace::Union{Nothing,Function}
    callws::Union{Nothing,Function}
end
Contract(name, arrays, call, output, default, family) =
    Contract(name, arrays, call, output, default, family, nothing, nothing)

const IB = InnerBLAS
# The small operands: a well-conditioned triangle for the solves.
vec4(::Type{T}) where {T} = T[1, -2, 3, 4]
mat4(::Type{T}) where {T} = T[4 1 -1 2; 1 5 2 -1; -1 2 6 1; 2 -1 1 7]
upper4(::Type{T}) where {T} = Matrix(UpperTriangular(mat4(T)))
# The scalars are Float64 literals, which the entry converts to the compute
# type.
# The entries of the dot products, updates and reductions.
vector_pair(::Type{T}) where {T} = (x=vec4(T), y=-vec4(T))

const CONTRACTS = Contract[
    Contract(:dot, vector_pair, (a, alg) -> alg === nothing ? IB.dot(a.x, a.y) : IB.dot(a.x, a.y, alg),
             nothing, a -> IB.default_algorithm(IB.dotc, a.x, a.y), IB.Vectorized),
    Contract(:dotc, vector_pair, (a, alg) -> alg === nothing ? IB.dotc(a.x, a.y) : IB.dotc(a.x, a.y, alg),
             nothing, a -> IB.default_algorithm(IB.dotc, a.x, a.y), IB.Vectorized),
    Contract(:dotu, vector_pair, (a, alg) -> alg === nothing ? IB.dotu(a.x, a.y) : IB.dotu(a.x, a.y, alg),
             nothing, a -> IB.default_algorithm(IB.dotu, a.x, a.y), IB.Vectorized),
    Contract(:axpy!, vector_pair,
             (a, alg) -> alg === nothing ? IB.axpy!(0.5, a.x, a.y) :
                         IB.axpy!(0.5, a.x, a.y, alg),
             :y, a -> IB.default_algorithm(IB.axpy!, a.x, a.y), IB.Vectorized),
    Contract(:axpy_dot!, T -> (x=vec4(T), y=-vec4(T), z=vec4(T)),
             (a, alg) -> alg === nothing ? IB.axpy_dot!(0.5, a.x, a.y, a.z) :
                         IB.axpy_dot!(0.5, a.x, a.y, a.z, alg),
             :y, a -> IB.default_algorithm(IB.axpy_dot!, a.x, a.y, a.z), IB.Vectorized),
    Contract(:axpby!, vector_pair,
             (a, alg) -> alg === nothing ? IB.axpby!(0.5, a.x, 0.25, a.y) :
                         IB.axpby!(0.5, a.x, 0.25, a.y, alg),
             :y, a -> IB.default_algorithm(IB.axpby!, a.x, a.y), IB.Vectorized),
    Contract(:scal!, T -> (x=vec4(T),),
             (a, alg) -> alg === nothing ? IB.scal!(0.5, a.x) :
                         IB.scal!(0.5, a.x, alg),
             :x, a -> IB.default_algorithm(IB.scal!, a.x), IB.Vectorized),
    Contract(:copy!, vector_pair,
             (a, alg) -> alg === nothing ? IB.copy!(a.y, a.x) : IB.copy!(a.y, a.x, alg),
             :y, a -> IB.default_algorithm(IB.copy!, a.y, a.x), IB.Streaming),
    Contract(:swap!, vector_pair,
             (a, alg) -> alg === nothing ? IB.swap!(a.x, a.y) : IB.swap!(a.x, a.y, alg),
             :y, a -> IB.default_algorithm(IB.swap!, a.x, a.y), IB.Vectorized),
    Contract(:fill!, T -> (x=vec4(T),),
             (a, alg) -> alg === nothing ? IB.fill!(a.x, 0.5) :
                         IB.fill!(a.x, 0.5, alg),
             :x, a -> IB.default_algorithm(IB.fill!, a.x), IB.Streaming),
    Contract(:asum, T -> (x=vec4(T),),
             (a, alg) -> alg === nothing ? IB.asum(a.x) : IB.asum(a.x, alg),
             nothing, a -> IB.default_algorithm(IB.asum, a.x), IB.Vectorized),
    Contract(:sumsq, T -> (x=vec4(T),),
             (a, alg) -> alg === nothing ? IB.sumsq(a.x) : IB.sumsq(a.x, alg),
             nothing, a -> IB.default_algorithm(IB.sumsq, a.x), IB.Vectorized),
    Contract(:iamax, T -> (x=vec4(T),),
             (a, alg) -> alg === nothing ? IB.iamax(a.x) : IB.iamax(a.x, alg),
             nothing, a -> IB.default_algorithm(IB.iamax, a.x), IB.Vectorized),
    Contract(:nrm2, T -> (x=vec4(T),),
             (a, alg) -> alg === nothing ? IB.nrm2(a.x) : IB.nrm2(a.x, alg),
             nothing, a -> IB.default_algorithm(IB.nrm2, a.x), IB.Vectorized),
    Contract(:rot!, vector_pair,
             (a, alg) -> alg === nothing ? IB.rot!(a.x, a.y, 0.5, 0.25) :
                         IB.rot!(a.x, a.y, 0.5, 0.25, alg),
             :x, a -> IB.default_algorithm(IB.rot!, a.x, a.y), IB.Vectorized),
    Contract(:rotg, T -> (;),
             (a, alg) -> alg === nothing ? IB.rotg(3.0, 4.0) : IB.rotg(3.0, 4.0, alg),
             nothing, a -> IB.default_algorithm(IB.rotg, 3.0, 4.0), IB.Reference),
    Contract(:gemv!, T -> (A=mat4(T), x=vec4(T), y=-vec4(T)),
             (a, alg) -> alg === nothing ?
                         IB.gemv!('N', 0.5, a.A, a.x, 0.25, a.y) :
                         IB.gemv!('N', 0.5, a.A, a.x, 0.25, a.y, alg),
             :y, a -> IB.default_algorithm(IB.gemv!, a.A, a.x, a.y), IB.Vectorized,
             (T, a, alg) -> IB.gemv_workspace_size(T, 4, 4, alg),
             (a, ws, alg) -> IB.gemv!('N', 0.5, a.A, a.x, 0.25, a.y, ws, alg)),
    Contract(:symv!, T -> (A=mat4(T), x=vec4(T), y=-vec4(T)),
             (a, alg) -> alg === nothing ? IB.symv!('U', 0.5, a.A, a.x, 0.25, a.y) :
                         IB.symv!('U', 0.5, a.A, a.x, 0.25, a.y, alg),
             :y, a -> IB.default_algorithm(IB.symv!, a.A, a.x, a.y), IB.Vectorized,
             (T, a, alg) -> IB.symv_workspace_size(T, 4, alg),
             (a, ws, alg) -> IB.symv!('U', 0.5, a.A, a.x, 0.25, a.y, ws, alg)),
    Contract(:hemv!, T -> (A=mat4(T), x=vec4(T), y=-vec4(T)),
             (a, alg) -> alg === nothing ? IB.hemv!('L', 0.5, a.A, a.x, 0.25, a.y) :
                         IB.hemv!('L', 0.5, a.A, a.x, 0.25, a.y, alg),
             :y, a -> IB.default_algorithm(IB.hemv!, a.A, a.x, a.y), IB.Vectorized,
             (T, a, alg) -> IB.symv_workspace_size(T, 4, alg),
             (a, ws, alg) -> IB.hemv!('L', 0.5, a.A, a.x, 0.25, a.y, ws, alg)),
    # The small symmetric matrix is positive definite; the status of the
    # factorization is dropped, the contract rules concern the matrix.
    Contract(:potrf!, T -> (A=mat4(T),),
             (a, alg) -> first(alg === nothing ? IB.potrf!('L', a.A) : IB.potrf!('L', a.A, alg)),
             :A, a -> IB.default_algorithm(IB.potrf!, a.A), IB.Blocked,
             (T, a, alg) -> IB.potrf_workspace_size(T, 4, alg), (a, ws, alg) -> first(IB.potrf!('L', a.A, ws, alg))),
    # The pivot vector is an Int array argument; the status is dropped.
    Contract(:getrf!, T -> (A=mat4(T), ipiv=zeros(Int, 4)),
             (a, alg) -> first(alg === nothing ? IB.getrf!(a.A, a.ipiv) :
                               IB.getrf!(a.A, a.ipiv, alg)),
             :A, a -> IB.default_algorithm(IB.getrf!, a.A, a.ipiv), IB.Blocked,
             (T, a, alg) -> IB.getrf_workspace_size(T, 4, 4, alg),
             (a, ws, alg) -> first(IB.getrf!(a.A, a.ipiv, ws, alg))),
    # The small upper triangle is nonsingular; the status is dropped.
    Contract(:trtri!, T -> (A=upper4(T),),
             (a, alg) -> first(alg === nothing ? IB.trtri!('U', 'N', a.A) :
                               IB.trtri!('U', 'N', a.A, alg)),
             :A, a -> IB.default_algorithm(IB.trtri!, a.A), IB.Blocked,
             (T, a, alg) -> IB.trtri_workspace_size(T, 4, alg),
             (a, ws, alg) -> first(IB.trtri!('U', 'N', a.A, ws, alg))),
    # The small upper triangle stands for a Cholesky factor; the status is
    # dropped.
    Contract(:potri!, T -> (A=upper4(T),),
             (a, alg) -> first(alg === nothing ? IB.potri!('U', a.A) : IB.potri!('U', a.A, alg)),
             :A, a -> IB.default_algorithm(IB.potri!, a.A), IB.Blocked,
             (T, a, alg) -> IB.potri_workspace_size(T, 4, alg), (a, ws, alg) -> first(IB.potri!('U', a.A, ws, alg))),
    # The solves with the small triangle as a factor.
    Contract(:potrs!, T -> (A=upper4(T), B=mat4(T)),
             (a, alg) -> alg === nothing ? IB.potrs!('U', a.A, a.B) : IB.potrs!('U', a.A, a.B, alg),
             :B, a -> IB.default_algorithm(IB.potrs!, a.A, a.B), IB.Sided,
             (T, a, alg) -> IB.potrs_workspace_size(T, 4, 4, alg), (a, ws, alg) -> IB.potrs!('U', a.A, a.B, ws, alg)),
    Contract(:getrs!, T -> (A=upper4(T), ipiv=[2, 2, 4, 4], B=mat4(T)),
             (a, alg) -> alg === nothing ? IB.getrs!('N', a.A, a.ipiv, a.B) :
                         IB.getrs!('N', a.A, a.ipiv, a.B, alg),
             :B, a -> IB.default_algorithm(IB.getrs!, a.A, a.ipiv, a.B), IB.Sided,
             (T, a, alg) -> IB.getrs_workspace_size(T, 4, 4, alg),
             (a, ws, alg) -> IB.getrs!('N', a.A, a.ipiv, a.B, ws, alg)),
    # The reflector scalars are an output vector of the element type.
    Contract(:geqrf!, T -> (A=mat4(T), tau=zeros(T, 4)),
             (a, alg) -> first(alg === nothing ? IB.geqrf!(a.A, a.tau) :
                               IB.geqrf!(a.A, a.tau, alg)),
             :A, a -> IB.default_algorithm(IB.geqrf!, a.A, a.tau), IB.Unblocked,
             (T, a, alg) -> IB.geqrf_workspace_size(T, 4, 4, alg),
             (a, ws, alg) -> first(IB.geqrf!(a.A, a.tau, ws, alg))),
    Contract(:ger!, T -> (x=vec4(T), y=-vec4(T), A=mat4(T)),
             (a, alg) -> alg === nothing ? IB.ger!(0.5, a.x, a.y, a.A) :
                         IB.ger!(0.5, a.x, a.y, a.A, alg),
             :A, a -> IB.default_algorithm(IB.ger!, a.x, a.y, a.A), IB.Vectorized),
    Contract(:geru!, T -> (x=vec4(T), y=-vec4(T), A=mat4(T)),
             (a, alg) -> alg === nothing ? IB.geru!(0.5, a.x, a.y, a.A) :
                         IB.geru!(0.5, a.x, a.y, a.A, alg),
             :A, a -> IB.default_algorithm(IB.geru!, a.x, a.y, a.A), IB.Vectorized),
    Contract(:gerc!, T -> (x=vec4(T), y=-vec4(T), A=mat4(T)),
             (a, alg) -> alg === nothing ? IB.gerc!(0.5, a.x, a.y, a.A) :
                         IB.gerc!(0.5, a.x, a.y, a.A, alg),
             :A, a -> IB.default_algorithm(IB.gerc!, a.x, a.y, a.A), IB.Vectorized),
    Contract(:syr!, T -> (x=vec4(T), A=mat4(T)),
             (a, alg) -> alg === nothing ? IB.syr!('U', 0.5, a.x, a.A) :
                         IB.syr!('U', 0.5, a.x, a.A, alg),
             :A, a -> IB.default_algorithm(IB.syr!, a.x, a.A), IB.Vectorized,
             (T, a, alg) -> IB.syr_workspace_size(T, 4, alg),
             (a, ws, alg) -> IB.syr!('U', 0.5, a.x, a.A, ws, alg)),
    Contract(:her!, T -> (x=vec4(T), A=mat4(T)),
             (a, alg) -> alg === nothing ? IB.her!('L', 0.5, a.x, a.A) :
                         IB.her!('L', 0.5, a.x, a.A, alg),
             :A, a -> IB.default_algorithm(IB.her!, a.x, a.A), IB.Vectorized,
             (T, a, alg) -> IB.syr_workspace_size(T, 4, alg),
             (a, ws, alg) -> IB.her!('L', 0.5, a.x, a.A, ws, alg)),
    Contract(:syr2!, T -> (x=vec4(T), y=-vec4(T), A=mat4(T)),
             (a, alg) -> alg === nothing ? IB.syr2!('U', 0.5, a.x, a.y, a.A) :
                         IB.syr2!('U', 0.5, a.x, a.y, a.A, alg),
             :A, a -> IB.default_algorithm(IB.syr2!, a.x, a.y, a.A), IB.Vectorized,
             (T, a, alg) -> IB.syr_workspace_size(T, 4, alg),
             (a, ws, alg) -> IB.syr2!('U', 0.5, a.x, a.y, a.A, ws, alg)),
    Contract(:her2!, T -> (x=vec4(T), y=-vec4(T), A=mat4(T)),
             (a, alg) -> alg === nothing ? IB.her2!('L', 0.5, a.x, a.y, a.A) :
                         IB.her2!('L', 0.5, a.x, a.y, a.A, alg),
             :A, a -> IB.default_algorithm(IB.her2!, a.x, a.y, a.A), IB.Vectorized,
             (T, a, alg) -> IB.syr_workspace_size(T, 4, alg),
             (a, ws, alg) -> IB.her2!('L', 0.5, a.x, a.y, a.A, ws, alg)),
    # The batches: two problems of the operands above.
    Contract(:ger_batch!, T -> (X=[vec4(T) -vec4(T)], Y=[-vec4(T) vec4(T)], A=cat(mat4(T), mat4(T); dims=3)),
             (a, alg) -> alg === nothing ? IB.ger_batch!(0.5, a.X, a.Y, a.A) :
                         IB.ger_batch!(0.5, a.X, a.Y, a.A, alg),
             :A, a -> IB.default_algorithm(IB.ger_batch!, a.X, a.Y, a.A), IB.Vectorized),
    Contract(:gerc_batch!, T -> (X=[vec4(T) -vec4(T)], Y=[-vec4(T) vec4(T)], A=cat(mat4(T), mat4(T); dims=3)),
             (a, alg) -> alg === nothing ? IB.gerc_batch!(0.5, a.X, a.Y, a.A) :
                         IB.gerc_batch!(0.5, a.X, a.Y, a.A, alg),
             :A, a -> IB.default_algorithm(IB.gerc_batch!, a.X, a.Y, a.A), IB.Vectorized),
    Contract(:trsv_batch!, T -> (A=cat(upper4(T), upper4(T); dims=3), X=[vec4(T) -vec4(T)]),
             (a, alg) -> alg === nothing ? IB.trsv_batch!('U', 'N', 'N', a.A, a.X) :
                         IB.trsv_batch!('U', 'N', 'N', a.A, a.X, alg),
             :X, a -> IB.default_algorithm(IB.trsv_batch!, a.A, a.X), IB.Vectorized),
    Contract(:gemv_batch!, T -> (A=mat4(T), X=[vec4(T) -vec4(T)], Y=[-vec4(T) vec4(T)]),
             (a, alg) -> alg === nothing ?
                         IB.gemv_batch!('N', 0.5, a.A, a.X, 0.25, a.Y) :
                         IB.gemv_batch!('N', 0.5, a.A, a.X, 0.25, a.Y, alg),
             :Y, a -> IB.default_algorithm(IB.gemv_batch!, a.A, a.X, a.Y), IB.Vectorized,
             (T, a, alg) -> IB.gemv_workspace_size(T, 4, 4, alg),
             (a, ws, alg) -> IB.gemv_batch!('N', 0.5, a.A, a.X, 0.25, a.Y, ws, alg)),
    Contract(:nrm2_batch!, T -> (r=zeros(real(T), 2), X=[vec4(T) -vec4(T)]),
             (a, alg) -> alg === nothing ? IB.nrm2_batch!(a.r, a.X) :
                         IB.nrm2_batch!(a.r, a.X, alg),
             :r, a -> IB.default_algorithm(IB.nrm2_batch!, a.r, a.X), IB.Vectorized),
    Contract(:trsv!, T -> (A=upper4(T), x=vec4(T)),
             (a, alg) -> alg === nothing ? IB.trsv!('U', 'N', 'N', a.A, a.x) :
                         IB.trsv!('U', 'N', 'N', a.A, a.x, alg),
             :x, a -> IB.default_algorithm(IB.trsv!, a.A, a.x), IB.Vectorized,
             (T, a, alg) -> IB.trsv_workspace_size(T, 4, alg),
             (a, ws, alg) -> IB.trsv!('U', 'N', 'N', a.A, a.x, ws, alg)),
    Contract(:trmv!, T -> (A=upper4(T), x=vec4(T)),
             (a, alg) -> alg === nothing ? IB.trmv!('U', 'N', 'N', a.A, a.x) :
                         IB.trmv!('U', 'N', 'N', a.A, a.x, alg),
             :x, a -> IB.default_algorithm(IB.trmv!, a.A, a.x), IB.Vectorized,
             (T, a, alg) -> IB.trsv_workspace_size(T, 4, alg),
             (a, ws, alg) -> IB.trmv!('U', 'N', 'N', a.A, a.x, ws, alg)),
    Contract(:gemm!, T -> (A=mat4(T), B=-mat4(T), C=mat4(T)),
             (a, alg) -> alg === nothing ?
                         IB.gemm!('N', 'N', 0.5, a.A, a.B, 0.25, a.C) :
                         IB.gemm!('N', 'N', 0.5, a.A, a.B, 0.25, a.C, alg),
             :C, a -> IB.default_algorithm(IB.gemm!, a.A, a.B, a.C), IB.BySize,
             (T, a, alg) -> IB.gemm_workspace_size(T, 4, 4, 4, alg),
             (a, ws, alg) -> IB.gemm!('N', 'N', 0.5, a.A, a.B, 0.25, a.C, ws, alg)),
    Contract(:syrk!, T -> (A=mat4(T), C=mat4(T)),
             (a, alg) -> alg === nothing ?
                         IB.syrk!('U', 'N', 0.5, a.A, 0.25, a.C) :
                         IB.syrk!('U', 'N', 0.5, a.A, 0.25, a.C, alg),
             :C, a -> IB.default_algorithm(IB.syrk!, a.A, a.C), IB.BySize,
             (T, a, alg) -> IB.syrk_workspace_size(T, 4, 4, alg),
             (a, ws, alg) -> IB.syrk!('U', 'N', 0.5, a.A, 0.25, a.C, ws, alg)),
    Contract(:gemmt!, T -> (A=mat4(T), B=-mat4(T), C=mat4(T)),
             (a, alg) -> alg === nothing ?
                         IB.gemmt!('L', 'N', 'T', 0.5, a.A, a.B, 0.25, a.C) :
                         IB.gemmt!('L', 'N', 'T', 0.5, a.A, a.B, 0.25, a.C, alg),
             :C, a -> IB.default_algorithm(IB.gemmt!, a.A, a.B, a.C), IB.BySize,
             (T, a, alg) -> IB.gemmt_workspace_size(T, 4, 4, alg),
             (a, ws, alg) -> IB.gemmt!('L', 'N', 'T', 0.5, a.A, a.B, 0.25, a.C, ws, alg)),
    Contract(:syr2k!, T -> (A=mat4(T), B=-mat4(T), C=mat4(T)),
             (a, alg) -> alg === nothing ?
                         IB.syr2k!('U', 'T', 0.5, a.A, a.B, 0.25, a.C) :
                         IB.syr2k!('U', 'T', 0.5, a.A, a.B, 0.25, a.C, alg),
             :C, a -> IB.default_algorithm(IB.syr2k!, a.A, a.B, a.C), IB.BySize,
             (T, a, alg) -> IB.gemmt_workspace_size(T, 4, 4, alg),
             (a, ws, alg) -> IB.syr2k!('U', 'T', 0.5, a.A, a.B, 0.25, a.C, ws, alg)),
    Contract(:her2k!, T -> (A=mat4(T), B=-mat4(T), C=mat4(T)),
             (a, alg) -> alg === nothing ?
                         IB.her2k!('L', 'N', 0.5, a.A, a.B, 0.25, a.C) :
                         IB.her2k!('L', 'N', 0.5, a.A, a.B, 0.25, a.C, alg),
             :C, a -> IB.default_algorithm(IB.her2k!, a.A, a.B, a.C), IB.BySize,
             (T, a, alg) -> IB.gemmt_workspace_size(T, 4, 4, alg),
             (a, ws, alg) -> IB.her2k!('L', 'N', 0.5, a.A, a.B, 0.25, a.C, ws, alg)),
    Contract(:herk!, T -> (A=mat4(T), C=mat4(T)),
             (a, alg) -> alg === nothing ?
                         IB.herk!('U', 'N', 0.5, a.A, 0.25, a.C) :
                         IB.herk!('U', 'N', 0.5, a.A, 0.25, a.C, alg),
             :C, a -> IB.default_algorithm(IB.herk!, a.A, a.C), IB.BySize,
             (T, a, alg) -> IB.syrk_workspace_size(T, 4, 4, alg),
             (a, ws, alg) -> IB.herk!('U', 'N', 0.5, a.A, 0.25, a.C, ws, alg)),
    Contract(:symm!, T -> (A=mat4(T), B=mat4(T), C=-mat4(T)),
             (a, alg) -> alg === nothing ? IB.symm!('L', 'U', 0.5, a.A, a.B, 0.25, a.C) :
                         IB.symm!('L', 'U', 0.5, a.A, a.B, 0.25, a.C, alg),
             :C, a -> IB.default_algorithm(IB.symm!, a.A, a.B, a.C), IB.BySize,
             (T, a, alg) -> IB.symm_workspace_size(T, 'L', 4, 4, alg),
             (a, ws, alg) -> IB.symm!('L', 'U', 0.5, a.A, a.B, 0.25, a.C, ws, alg)),
    Contract(:hemm!, T -> (A=mat4(T), B=mat4(T), C=-mat4(T)),
             (a, alg) -> alg === nothing ? IB.hemm!('R', 'L', 0.5, a.A, a.B, 0.25, a.C) :
                         IB.hemm!('R', 'L', 0.5, a.A, a.B, 0.25, a.C, alg),
             :C, a -> IB.default_algorithm(IB.hemm!, a.A, a.B, a.C), IB.BySize,
             (T, a, alg) -> IB.symm_workspace_size(T, 'R', 4, 4, alg),
             (a, ws, alg) -> IB.hemm!('R', 'L', 0.5, a.A, a.B, 0.25, a.C, ws, alg)),
    Contract(:sycong!, T -> (A=mat4(T), U=mat4(T), C=mat4(T)),
             (a, alg) -> alg === nothing ?
                         IB.sycong!('U', 'T', 'U', 0.5, a.A, a.U, 0.25, a.C, zeros(UInt8, 1 << 16)) :
                         IB.sycong!('U', 'T', 'U', 0.5, a.A, a.U, 0.25, a.C, zeros(UInt8, 1 << 16),
                                    alg),
             :C, a -> IB.default_algorithm(IB.sycong!, a.A, a.U, a.C), IB.BySize,
             (T, a, alg) -> IB.sycong_workspace_size(T, 'T', 4, 4, alg),
             (a, ws, alg) -> IB.sycong!('U', 'T', 'U', 0.5, a.A, a.U, 0.25, a.C, ws, alg)),
    Contract(:hecong!, T -> (A=mat4(T), U=mat4(T), C=mat4(T)),
             (a, alg) -> alg === nothing ?
                         IB.hecong!('L', 'N', 'U', 0.5, a.A, a.U, 0.25, a.C, zeros(UInt8, 1 << 16)) :
                         IB.hecong!('L', 'N', 'U', 0.5, a.A, a.U, 0.25, a.C, zeros(UInt8, 1 << 16),
                                    alg),
             :C, a -> IB.default_algorithm(IB.hecong!, a.A, a.U, a.C), IB.BySize,
             (T, a, alg) -> IB.sycong_workspace_size(T, 'N', 4, 4, alg),
             (a, ws, alg) -> IB.hecong!('L', 'N', 'U', 0.5, a.A, a.U, 0.25, a.C, ws, alg)),
    Contract(:sy2cong!, T -> (A=mat4(T), U=mat4(T), V=-mat4(T), C=mat4(T)),
             (a, alg) -> alg === nothing ?
                         IB.sy2cong!('U', 'T', 'U', 0.5, a.A, a.U, a.V, 0.25, a.C,
                                     zeros(UInt8, 1 << 16)) :
                         IB.sy2cong!('U', 'T', 'U', 0.5, a.A, a.U, a.V, 0.25, a.C,
                                     zeros(UInt8, 1 << 16), alg),
             :C, a -> IB.default_algorithm(IB.sy2cong!, a.A, a.U, a.V, a.C), IB.BySize,
             (T, a, alg) -> IB.sy2cong_workspace_size(T, 'T', 4, 4, alg),
             (a, ws, alg) -> IB.sy2cong!('U', 'T', 'U', 0.5, a.A, a.U, a.V, 0.25, a.C, ws, alg)),
    Contract(:he2cong!, T -> (A=mat4(T), U=mat4(T), V=-mat4(T), C=mat4(T)),
             (a, alg) -> alg === nothing ?
                         IB.he2cong!('L', 'N', 'L', 0.5, a.A, a.U, a.V, 0.25, a.C,
                                     zeros(UInt8, 1 << 16)) :
                         IB.he2cong!('L', 'N', 'L', 0.5, a.A, a.U, a.V, 0.25, a.C,
                                     zeros(UInt8, 1 << 16), alg),
             :C, a -> IB.default_algorithm(IB.he2cong!, a.A, a.U, a.V, a.C), IB.BySize,
             (T, a, alg) -> IB.sy2cong_workspace_size(T, 'N', 4, 4, alg),
             (a, ws, alg) -> IB.he2cong!('L', 'N', 'L', 0.5, a.A, a.U, a.V, 0.25, a.C, ws, alg)),
    Contract(:hegst!, T -> (A=mat4(T), B=upper4(T)),
             (a, alg) -> alg === nothing ?
                         IB.hegst!(1, 'U', a.A, a.B, zeros(UInt8, 1 << 16)) :
                         IB.hegst!(1, 'U', a.A, a.B, zeros(UInt8, 1 << 16), alg),
             :A, a -> IB.default_algorithm(IB.hegst!, a.A, a.B), IB.BySize,
             (T, a, alg) -> IB.hegst_workspace_size(T, 1, 4, alg),
             (a, ws, alg) -> IB.hegst!(1, 'U', a.A, a.B, ws, alg)),
    Contract(:sygst!, T -> (A=mat4(T), B=upper4(T)),
             (a, alg) -> alg === nothing ?
                         IB.sygst!(2, 'L', a.A, a.B, zeros(UInt8, 1 << 16)) :
                         IB.sygst!(2, 'L', a.A, a.B, zeros(UInt8, 1 << 16), alg),
             :A, a -> IB.default_algorithm(IB.sygst!, a.A, a.B), IB.BySize,
             (T, a, alg) -> IB.hegst_workspace_size(T, 2, 4, alg),
             (a, ws, alg) -> IB.sygst!(2, 'L', a.A, a.B, ws, alg)),
    Contract(:pocong!, T -> (F=upper4(T), U=mat4(T), C=mat4(T)),
             (a, alg) -> alg === nothing ?
                         IB.pocong!('U', 'U', 0.5, a.F, a.U, 0.25, a.C, zeros(UInt8, 1 << 16)) :
                         IB.pocong!('U', 'U', 0.5, a.F, a.U, 0.25, a.C, zeros(UInt8, 1 << 16), alg),
             :C, a -> IB.default_algorithm(IB.pocong!, a.F, a.U, a.C), IB.BySize,
             (T, a, alg) -> IB.pocong_workspace_size(T, 4, 4, alg),
             (a, ws, alg) -> IB.pocong!('U', 'U', 0.5, a.F, a.U, 0.25, a.C, ws, alg)),
    Contract(:gemm3!, T -> (V=mat4(T), A=-mat4(T), U=mat4(T), C=mat4(T)),
             (a, alg) -> alg === nothing ?
                         IB.gemm3!('L', 'T', 'N', 0.5, a.V, a.A, a.U, 0.25, a.C,
                                   zeros(UInt8, 1 << 16)) :
                         IB.gemm3!('L', 'T', 'N', 0.5, a.V, a.A, a.U, 0.25, a.C,
                                   zeros(UInt8, 1 << 16), alg),
             :C, a -> IB.default_algorithm(IB.gemm3!, a.V, a.A, a.U, a.C), IB.BySize,
             (T, a, alg) -> IB.gemm3_workspace_size(T, 'L', 4, 4, 4, 4, alg),
             (a, ws, alg) -> IB.gemm3!('L', 'T', 'N', 0.5, a.V, a.A, a.U, 0.25, a.C, ws, alg)),
    Contract(:gemm_pullback_a!, T -> (B=mat4(T), Cbar=-mat4(T), Abar=mat4(T)),
             (a, alg) -> alg === nothing ?
                         IB.gemm_pullback_a!('N', 'T', 0.5, a.B, a.Cbar, 0.25, a.Abar,
                                             zeros(UInt8, 1 << 16)) :
                         IB.gemm_pullback_a!('N', 'T', 0.5, a.B, a.Cbar, 0.25, a.Abar,
                                             zeros(UInt8, 1 << 16), alg),
             :Abar, a -> IB.default_algorithm(IB.gemm_pullback_a!, a.B, a.Cbar, a.Abar),
             IB.BySize, (T, a, alg) -> IB.gemm_pullback_workspace_size(T, 4, 4, 4, alg),
             (a, ws, alg) -> IB.gemm_pullback_a!('N', 'T', 0.5, a.B, a.Cbar, 0.25, a.Abar, ws, alg)),
    Contract(:gemm_pullback_b!, T -> (A=mat4(T), Cbar=-mat4(T), Bbar=mat4(T)),
             (a, alg) -> alg === nothing ?
                         IB.gemm_pullback_b!('T', 'N', 0.5, a.A, a.Cbar, 0.25, a.Bbar,
                                             zeros(UInt8, 1 << 16)) :
                         IB.gemm_pullback_b!('T', 'N', 0.5, a.A, a.Cbar, 0.25, a.Bbar,
                                             zeros(UInt8, 1 << 16), alg),
             :Bbar, a -> IB.default_algorithm(IB.gemm_pullback_b!, a.A, a.Cbar, a.Bbar),
             IB.BySize, (T, a, alg) -> IB.gemm_pullback_workspace_size(T, 4, 4, 4, alg),
             (a, ws, alg) -> IB.gemm_pullback_b!('T', 'N', 0.5, a.A, a.Cbar, 0.25, a.Bbar, ws, alg)),
    Contract(:trsm_pullback!, T -> (A=upper4(T), X=mat4(T), Xbar=-mat4(T), Abar=mat4(T)),
             (a, alg) -> alg === nothing ?
                         IB.trsm_pullback!('L', 'U', 'T', 'N', 0.5, a.A, a.X, a.Xbar, 0.25,
                                           a.Abar, zeros(UInt8, 1 << 16)) :
                         IB.trsm_pullback!('L', 'U', 'T', 'N', 0.5, a.A, a.X, a.Xbar, 0.25,
                                           a.Abar, zeros(UInt8, 1 << 16), alg),
             :Xbar, a -> IB.default_algorithm(IB.trsm_pullback!, a.A, a.X, a.Xbar, a.Abar),
             IB.BySize, (T, a, alg) -> IB.trsm_pullback_workspace_size(T, 'L', 4, 4, alg),
             (a, ws, alg) -> IB.trsm_pullback!('L', 'U', 'T', 'N', 0.5, a.A, a.X, a.Xbar, 0.25,
                                               a.Abar, ws, alg)),
    Contract(:symm_pullback_a!, T -> (B=mat4(T), Cbar=-mat4(T), Abar=mat4(T)),
             (a, alg) -> alg === nothing ?
                         IB.symm_pullback_a!('L', 'U', 0.5, a.B, a.Cbar, 0.25, a.Abar, zeros(UInt8, 1 << 16)) :
                         IB.symm_pullback_a!('L', 'U', 0.5, a.B, a.Cbar, 0.25, a.Abar, zeros(UInt8, 1 << 16), alg),
             :Abar, a -> IB.default_algorithm(IB.symm_pullback_a!, a.B, a.Cbar, a.Abar), IB.BySize,
             (T, a, alg) -> IB.symm_pullback_workspace_size(T, 'L', 4, 4, alg),
             (a, ws, alg) -> IB.symm_pullback_a!('L', 'U', 0.5, a.B, a.Cbar, 0.25, a.Abar, ws, alg)),
    Contract(:hemm_pullback_a!, T -> (B=mat4(T), Cbar=-mat4(T), Abar=mat4(T)),
             (a, alg) -> alg === nothing ?
                         IB.hemm_pullback_a!('R', 'U', 0.5, a.B, a.Cbar, 0.25, a.Abar, zeros(UInt8, 1 << 16)) :
                         IB.hemm_pullback_a!('R', 'U', 0.5, a.B, a.Cbar, 0.25, a.Abar, zeros(UInt8, 1 << 16), alg),
             :Abar, a -> IB.default_algorithm(IB.hemm_pullback_a!, a.B, a.Cbar, a.Abar), IB.BySize,
             (T, a, alg) -> IB.symm_pullback_workspace_size(T, 'R', 4, 4, alg),
             (a, ws, alg) -> IB.hemm_pullback_a!('R', 'U', 0.5, a.B, a.Cbar, 0.25, a.Abar, ws, alg)),
    Contract(:symm_pullback_b!, T -> (A=mat4(T), Cbar=-mat4(T), Bbar=mat4(T)),
             (a, alg) -> alg === nothing ?
                         IB.symm_pullback_b!('R', 'U', 0.5, a.A, a.Cbar, 0.25, a.Bbar, zeros(UInt8, 1 << 16)) :
                         IB.symm_pullback_b!('R', 'U', 0.5, a.A, a.Cbar, 0.25, a.Bbar, zeros(UInt8, 1 << 16), alg),
             :Bbar, a -> IB.default_algorithm(IB.symm_pullback_b!, a.A, a.Cbar, a.Bbar), IB.BySize,
             (T, a, alg) -> IB.symm_pullback_workspace_size(T, 'R', 4, 4, alg),
             (a, ws, alg) -> IB.symm_pullback_b!('R', 'U', 0.5, a.A, a.Cbar, 0.25, a.Bbar, ws, alg)),
    Contract(:hemm_pullback_b!, T -> (A=mat4(T), Cbar=-mat4(T), Bbar=mat4(T)),
             (a, alg) -> alg === nothing ?
                         IB.hemm_pullback_b!('L', 'U', 0.5, a.A, a.Cbar, 0.25, a.Bbar, zeros(UInt8, 1 << 16)) :
                         IB.hemm_pullback_b!('L', 'U', 0.5, a.A, a.Cbar, 0.25, a.Bbar, zeros(UInt8, 1 << 16), alg),
             :Bbar, a -> IB.default_algorithm(IB.hemm_pullback_b!, a.A, a.Cbar, a.Bbar), IB.BySize,
             (T, a, alg) -> IB.symm_pullback_workspace_size(T, 'L', 4, 4, alg),
             (a, ws, alg) -> IB.hemm_pullback_b!('L', 'U', 0.5, a.A, a.Cbar, 0.25, a.Bbar, ws, alg)),
    Contract(:syrk_pullback!, T -> (A=mat4(T), Cbar=-mat4(T), Abar=mat4(T)),
             (a, alg) -> alg === nothing ?
                         IB.syrk_pullback!('L', 'N', 0.5, a.A, a.Cbar, 0.25, a.Abar, zeros(UInt8, 1 << 16)) :
                         IB.syrk_pullback!('L', 'N', 0.5, a.A, a.Cbar, 0.25, a.Abar, zeros(UInt8, 1 << 16), alg),
             :Abar, a -> IB.default_algorithm(IB.syrk_pullback!, a.A, a.Cbar, a.Abar), IB.BySize,
             (T, a, alg) -> IB.syrk_pullback_workspace_size(T, 4, 4, alg),
             (a, ws, alg) -> IB.syrk_pullback!('L', 'N', 0.5, a.A, a.Cbar, 0.25, a.Abar, ws, alg)),
    Contract(:herk_pullback!, T -> (A=mat4(T), Cbar=-mat4(T), Abar=mat4(T)),
             (a, alg) -> alg === nothing ?
                         IB.herk_pullback!('L', 'N', 0.5, a.A, a.Cbar, 0.25, a.Abar, zeros(UInt8, 1 << 16)) :
                         IB.herk_pullback!('L', 'N', 0.5, a.A, a.Cbar, 0.25, a.Abar, zeros(UInt8, 1 << 16), alg),
             :Abar, a -> IB.default_algorithm(IB.herk_pullback!, a.A, a.Cbar, a.Abar), IB.BySize,
             (T, a, alg) -> IB.syrk_pullback_workspace_size(T, 4, 4, alg),
             (a, ws, alg) -> IB.herk_pullback!('L', 'N', 0.5, a.A, a.Cbar, 0.25, a.Abar, ws, alg)),
    Contract(:trmm_pullback!, T -> (A=upper4(T), B=mat4(T), Xbar=-mat4(T), Abar=mat4(T)),
             (a, alg) -> alg === nothing ?
                         IB.trmm_pullback!('R', 'U', 'C', 'N', 0.5, a.A, a.B, a.Xbar, 0.25,
                                           a.Abar, zeros(UInt8, 1 << 16)) :
                         IB.trmm_pullback!('R', 'U', 'C', 'N', 0.5, a.A, a.B, a.Xbar, 0.25,
                                           a.Abar, zeros(UInt8, 1 << 16), alg),
             :Xbar, a -> IB.default_algorithm(IB.trmm_pullback!, a.A, a.B, a.Xbar, a.Abar),
             IB.BySize, (T, a, alg) -> IB.trmm_pullback_workspace_size(T, 'R', 4, 4, alg),
             (a, ws, alg) -> IB.trmm_pullback!('R', 'U', 'C', 'N', 0.5, a.A, a.B, a.Xbar, 0.25,
                                               a.Abar, ws, alg)),
    Contract(:potrf_pullback!, T -> (F=upper4(T), Fbar=mat4(T)),
             (a, alg) -> alg === nothing ?
                         IB.potrf_pullback!('U', a.F, a.Fbar, zeros(UInt8, 1 << 16)) :
                         IB.potrf_pullback!('U', a.F, a.Fbar, zeros(UInt8, 1 << 16), alg),
             :Fbar, a -> IB.default_algorithm(IB.potrf_pullback!, a.F, a.Fbar), IB.BySize,
             (T, a, alg) -> IB.potrf_pullback_workspace_size(T, 4, alg),
             (a, ws, alg) -> IB.potrf_pullback!('U', a.F, a.Fbar, ws, alg)),
    Contract(:potrs_pullback!, T -> (F=upper4(T), X=mat4(T), Xbar=-mat4(T), Fbar=mat4(T)),
             (a, alg) -> alg === nothing ?
                         IB.potrs_pullback!('U', a.F, a.X, a.Xbar, 0.25, a.Fbar,
                                            zeros(UInt8, 1 << 16)) :
                         IB.potrs_pullback!('U', a.F, a.X, a.Xbar, 0.25, a.Fbar,
                                            zeros(UInt8, 1 << 16), alg),
             :Xbar, a -> IB.default_algorithm(IB.potrs_pullback!, a.F, a.X, a.Xbar, a.Fbar),
             IB.BySize, (T, a, alg) -> IB.potrs_pullback_workspace_size(T, 4, 4, alg),
             (a, ws, alg) -> IB.potrs_pullback!('U', a.F, a.X, a.Xbar, 0.25, a.Fbar, ws, alg)),
    Contract(:getrf_pullback!, T -> (F=upper4(T), ipiv=[1, 2, 3, 4], Fbar=mat4(T)),
             (a, alg) -> alg === nothing ?
                         IB.getrf_pullback!(a.F, a.ipiv, a.Fbar, zeros(UInt8, 1 << 16)) :
                         IB.getrf_pullback!(a.F, a.ipiv, a.Fbar, zeros(UInt8, 1 << 16), alg),
             :Fbar, a -> IB.default_algorithm(IB.getrf_pullback!, a.F, a.ipiv, a.Fbar),
             IB.BySize, (T, a, alg) -> IB.getrf_pullback_workspace_size(T, 4, 4, alg),
             (a, ws, alg) -> IB.getrf_pullback!(a.F, a.ipiv, a.Fbar, ws, alg)),
    Contract(:getrs_pullback!,
             T -> (F=upper4(T), ipiv=[1, 2, 3, 4], X=mat4(T), Xbar=-mat4(T), Fbar=mat4(T)),
             (a, alg) -> alg === nothing ?
                         IB.getrs_pullback!('N', a.F, a.ipiv, a.X, a.Xbar, 0.25, a.Fbar,
                                            zeros(UInt8, 1 << 16)) :
                         IB.getrs_pullback!('N', a.F, a.ipiv, a.X, a.Xbar, 0.25, a.Fbar,
                                            zeros(UInt8, 1 << 16), alg),
             :Xbar, a -> IB.default_algorithm(IB.getrs_pullback!, a.F, a.ipiv, a.X, a.Xbar,
                                              a.Fbar), IB.BySize,
             (T, a, alg) -> IB.getrs_pullback_workspace_size(T, 4, 4, alg),
             (a, ws, alg) -> IB.getrs_pullback!('N', a.F, a.ipiv, a.X, a.Xbar, 0.25, a.Fbar, ws, alg)),
    Contract(:trtri_pullback!, T -> (X=upper4(T), Xbar=mat4(T)),
             (a, alg) -> alg === nothing ?
                         IB.trtri_pullback!('U', 'N', a.X, a.Xbar, zeros(UInt8, 1 << 16)) :
                         IB.trtri_pullback!('U', 'N', a.X, a.Xbar, zeros(UInt8, 1 << 16), alg),
             :Xbar, a -> IB.default_algorithm(IB.trtri_pullback!, a.X, a.Xbar), IB.BySize,
             (T, a, alg) -> IB.trtri_pullback_workspace_size(T, 4, alg),
             (a, ws, alg) -> IB.trtri_pullback!('U', 'N', a.X, a.Xbar, ws, alg)),
    Contract(:potri_pullback!, T -> (F=upper4(T), Cbar=mat4(T)),
             (a, alg) -> alg === nothing ?
                         IB.potri_pullback!('U', a.F, a.Cbar, zeros(UInt8, 1 << 16)) :
                         IB.potri_pullback!('U', a.F, a.Cbar, zeros(UInt8, 1 << 16), alg),
             :Cbar, a -> IB.default_algorithm(IB.potri_pullback!, a.F, a.Cbar), IB.BySize,
             (T, a, alg) -> IB.potri_pullback_workspace_size(T, 4, alg),
             (a, ws, alg) -> IB.potri_pullback!('U', a.F, a.Cbar, ws, alg)),
    Contract(:geqrf_pullback!, T -> (F=mat4(T), tau=vec4(T), Fbar=-mat4(T), taubar=vec4(T)),
             (a, alg) -> alg === nothing ?
                         IB.geqrf_pullback!(a.F, a.tau, a.Fbar, a.taubar, zeros(UInt8, 1 << 16)) :
                         IB.geqrf_pullback!(a.F, a.tau, a.Fbar, a.taubar, zeros(UInt8, 1 << 16),
                                            alg),
             :Fbar, a -> IB.default_algorithm(IB.geqrf_pullback!, a.F, a.tau, a.Fbar, a.taubar),
             IB.Unblocked, (T, a, alg) -> IB.geqrf_pullback_workspace_size(T, 4, 4, alg),
             (a, ws, alg) -> IB.geqrf_pullback!(a.F, a.tau, a.Fbar, a.taubar, ws, alg)),
    Contract(:gemmw!, T -> (A=mat4(T), d=vec4(T), B=-mat4(T), C=mat4(T)),
             (a, alg) -> alg === nothing ?
                         IB.gemmw!('N', 'T', 0.5, a.A, a.d, a.B, 0.25, a.C, zeros(UInt8, 1 << 16)) :
                         IB.gemmw!('N', 'T', 0.5, a.A, a.d, a.B, 0.25, a.C, zeros(UInt8, 1 << 16),
                                   alg),
             :C, a -> IB.default_algorithm(IB.gemmw!, a.A, a.d, a.B, a.C), IB.BySize,
             (T, a, alg) -> IB.gemmw_workspace_size(T, 4, 4, 4, alg),
             (a, ws, alg) -> IB.gemmw!('N', 'T', 0.5, a.A, a.d, a.B, 0.25, a.C, ws, alg)),
    Contract(:syrkw!, T -> (A=mat4(T), d=real.(vec4(T)), C=mat4(T)),
             (a, alg) -> alg === nothing ?
                         IB.syrkw!('U', 'N', 0.5, a.A, a.d, 0.25, a.C, zeros(UInt8, 1 << 16)) :
                         IB.syrkw!('U', 'N', 0.5, a.A, a.d, 0.25, a.C, zeros(UInt8, 1 << 16), alg),
             :C, a -> IB.default_algorithm(IB.syrkw!, a.A, a.d, a.C), IB.BySize,
             (T, a, alg) -> IB.syrkw_workspace_size(T, 4, 4, alg),
             (a, ws, alg) -> IB.syrkw!('U', 'N', 0.5, a.A, a.d, 0.25, a.C, ws, alg)),
    Contract(:herkw!, T -> (A=mat4(T), d=real.(vec4(T)), C=mat4(T)),
             (a, alg) -> alg === nothing ?
                         IB.herkw!('L', 'N', 0.5, a.A, a.d, 0.25, a.C, zeros(UInt8, 1 << 16)) :
                         IB.herkw!('L', 'N', 0.5, a.A, a.d, 0.25, a.C, zeros(UInt8, 1 << 16), alg),
             :C, a -> IB.default_algorithm(IB.herkw!, a.A, a.d, a.C), IB.BySize,
             (T, a, alg) -> IB.syrkw_workspace_size(T, 4, 4, alg),
             (a, ws, alg) -> IB.herkw!('L', 'N', 0.5, a.A, a.d, 0.25, a.C, ws, alg)),
    Contract(:trmm!, T -> (A=upper4(T), B=mat4(T)),
             (a, alg) -> alg === nothing ?
                         IB.trmm!('L', 'U', 'N', 'N', 0.5, a.A, a.B) :
                         IB.trmm!('L', 'U', 'N', 'N', 0.5, a.A, a.B, alg),
             :B, a -> IB.default_algorithm(IB.trmm!, a.A, a.B), IB.Vectorized,
             (T, a, alg) -> IB.trmm_workspace_size(T, 'L', 4, 4, alg),
             (a, ws, alg) -> IB.trmm!('L', 'U', 'N', 'N', 0.5, a.A, a.B, ws, alg)),
    Contract(:trsm!, T -> (A=upper4(T), B=mat4(T)),
             (a, alg) -> alg === nothing ?
                         IB.trsm!('L', 'U', 'N', 'N', 0.5, a.A, a.B) :
                         IB.trsm!('L', 'U', 'N', 'N', 0.5, a.A, a.B, alg),
             :B, a -> IB.default_algorithm(IB.trsm!, a.A, a.B), IB.Sided,
             (T, a, alg) -> IB.trsm_workspace_size(T, 'L', 4, 4, alg),
             (a, ws, alg) -> IB.trsm!('L', 'U', 'N', 'N', 0.5, a.A, a.B, ws, alg)),
]

# The contracts with array arguments.
array_contracts() = filter(c -> c.name !== :rotg, CONTRACTS)
# A call on the arrays `a` with one array replaced.
call_with(c::Contract, a::NamedTuple, key::Symbol, value) =
    c.call(merge(a, NamedTuple{(key,)}((value,))), nothing)
output_of(c::Contract, a::NamedTuple) = c.output === nothing ? nothing : a[c.output]
# Whether the call with the array `key` replaced by a view of it with offset
# axes raises an `ArgumentError` and leaves the output unchanged.
function offset_axes_rejected(c::Contract, a::NamedTuple, key::Symbol)
    v = a[key]
    shifted = view(v, Base.IdentityUnitRange(2:size(v, 1)),
                   ntuple(_ -> Colon(), ndims(v) - 1)...)
    Base.has_offset_axes(shifted) || return false
    before = c.output === nothing ? nothing : copy(a[c.output])
    raised = try
        call_with(c, a, key, shifted)
        false
    catch e
        e isa ArgumentError
    end
    return raised && (c.output === nothing || isequal(reinterpret(UInt8, vec(a[c.output])),
                                                      reinterpret(UInt8, vec(before))))
end

# Equal bits of two results: numbers, arrays or tuples of them.
same_bits(x::Tuple, y::Tuple) = length(x) == length(y) && all(map(same_bits, x, y))
same_bits(x::AbstractArray, y::AbstractArray) = size(x) == size(y) && all(map(===, x, y))
same_bits(x, y) = x === y

# For every kernel with a workspace and the element type `T`: a workspace of
# one byte less than the query raises an `ArgumentError` before any write, and
# the call with the queried workspace gives the bits of the call without one.
function check_small_workspace(::Type{T}) where {T}
    for c in CONTRACTS
        c.workspace === nothing && continue
        a = c.arrays(T)
        alg = c.default(a)
        bytes = c.workspace(T, a, alg)
        @test bytes >= 0
        if bytes > 0
            before = copy(a[c.output])
            @test_throws ArgumentError c.callws(a, zeros(UInt8, bytes - 1), alg)
            @test same_bits(a[c.output], before)
        end
        expected = c.call(c.arrays(T), alg)
        @test same_bits(c.callws(a, zeros(UInt8, bytes), alg), expected)
    end
    return nothing
end

# For every kernel and the element type `T`: every pair of read-only arrays of
# one type and size, the second replaced by the first, gives the bits of the
# call with a copy, also with the queried workspace. The written arrays are
# the output and those that the call changes.
function check_readonly_aliasing(::Type{T}) where {T}
    shared_with(a, k, value) = merge(a, NamedTuple{(k,)}((value,)))
    covered = Set{Symbol}()
    for c in array_contracts()
        a = c.arrays(T)
        b = deepcopy(a)
        c.call(b, nothing)
        written = [k for k in keys(a) if k === c.output || !same_bits(a[k], b[k])]
        readonly = [k for k in keys(a) if !(k in written)]
        for k1 in readonly, k2 in readonly
            k1 === k2 && continue
            typeof(a[k1]) === typeof(a[k2]) && size(a[k1]) == size(a[k2]) || continue
            push!(covered, c.name)
            for usews in (false, c.workspace !== nothing)
                s = deepcopy(a)
                s = shared_with(s, k2, s[k1])
                d = deepcopy(a)
                d = shared_with(d, k2, copy(d[k1]))
                alg = c.default(a)
                go(x) = usews ? c.callws(x, zeros(UInt8, c.workspace(T, x, alg)), alg) :
                        c.call(x, alg)
                @test same_bits(go(s), go(d))
                for k in written
                    @test same_bits(s[k], d[k])
                end
                # The shared array is read only.
                @test same_bits(s[k1], a[k1])
            end
        end
    end
    # The kernels whose read-only arrays the table builds with one type and size.
    @test issubset([:dot, :ger!, :gerc!, :syr2!, :her2!, :gemm!, :gemmt!, :syr2k!,
                    :her2k!, :symm!, :hemm!, :sycong!, :sy2cong!, :he2cong!, :gemm3!, :gemmw!],
                   covered)
    return nothing
end
end
