# The kernel contract table: one entry per public kernel with the arrays of a
# small call, its arguments, the output argument, the family of the default
# algorithm for the BLAS types, and the workspace query. The cross-cutting
# items of `contract_tests.jl` are generated from it, so that a rule holds for
# every kernel, and a meta-test fails when a public kernel has no entry.

@testsetup module KernelContracts
using InnerBLAS, LinearAlgebra, Test
using AllocCheck: check_allocs
using InteractiveUtils: code_llvm
export Contract, CONTRACTS, array_contracts, kernel, arguments, default, call, call_ws
export call_with, written_keys, same_bits, offset_axes_rejected
export check_small_workspace, check_readonly_aliasing, check_allocations, gc_frames
export check_concurrent_calls, check_exceptional_values, check_scalar_conversion
export check_plain_calls, OPERAND_KINDS, operand, check_operands, check_operand_allocations
export check_shared_outputs, check_read_only_outputs

"""
    Contract(name, arrays, arguments, scalars, output, family[, workspace, needs_workspace])

The contract of the public kernel `name` for the generated items: `arrays(T)`
builds the arrays of a small call of element type `T` as a named tuple;
`arguments(a, s)` gives the arguments of the call on those arrays that
precede the workspace and the algorithm, with the first `scalars` elements of
the tuple `s` as its scalars; `output` names the array the kernel writes
(`nothing` for a reduction); `family` is the algorithm type of the default
for the BLAS types; `workspace(T[, alg])` is the workspace query of the call,
or `nothing` for a kernel without one; and `needs_workspace` states that
every call takes a workspace.
"""
struct Contract
    name::Symbol
    arrays::Function
    arguments::Function
    scalars::Int
    output::Union{Symbol,Nothing}
    family::Type
    workspace::Union{Nothing,Function}
    needs_workspace::Bool
end
Contract(name, arrays, arguments, scalars, output, family) =
    Contract(name, arrays, arguments, scalars, output, family, nothing, false)

const IB = InnerBLAS
# The small operands: a well-conditioned triangle for the solves.
vec4(::Type{T}) where {T} = T[1, -2, 3, 4]
mat4(::Type{T}) where {T} = T[4 1 -1 2; 1 5 2 -1; -1 2 6 1; 2 -1 1 7]
upper4(::Type{T}) where {T} = Matrix(UpperTriangular(mat4(T)))
vector_pair(::Type{T}) where {T} = (x=vec4(T), y=-vec4(T))

const CONTRACTS = Contract[
    Contract(:dot, vector_pair,
             (a, s) -> (a.x, a.y), 0,
             nothing, IB.Vectorized),
    Contract(:dotc, vector_pair,
             (a, s) -> (a.x, a.y), 0,
             nothing, IB.Vectorized),
    Contract(:dotu, vector_pair,
             (a, s) -> (a.x, a.y), 0,
             nothing, IB.Vectorized),
    Contract(:axpy!, vector_pair,
             (a, s) -> (s[1], a.x, a.y), 1,
             :y, IB.Vectorized),
    Contract(:axpy_dot!, T -> (x=vec4(T), y=-vec4(T), z=vec4(T)),
             (a, s) -> (s[1], a.x, a.y, a.z), 1,
             :y, IB.Vectorized),
    Contract(:axpby!, vector_pair,
             (a, s) -> (s[1], a.x, s[2], a.y), 2,
             :y, IB.Vectorized),
    Contract(:scal!, T -> (x=vec4(T),),
             (a, s) -> (s[1], a.x), 1,
             :x, IB.Vectorized),
    Contract(:copy!, vector_pair,
             (a, s) -> (a.y, a.x), 0,
             :y, IB.Streaming),
    Contract(:swap!, vector_pair,
             (a, s) -> (a.x, a.y), 0,
             :y, IB.Vectorized),
    Contract(:fill!, T -> (x=vec4(T),),
             (a, s) -> (a.x, s[1]), 1,
             :x, IB.Streaming),
    Contract(:asum, T -> (x=vec4(T),),
             (a, s) -> (a.x,), 0,
             nothing, IB.Vectorized),
    Contract(:sumsq, T -> (x=vec4(T),),
             (a, s) -> (a.x,), 0,
             nothing, IB.Vectorized),
    Contract(:iamax, T -> (x=vec4(T),),
             (a, s) -> (a.x,), 0,
             nothing, IB.Vectorized),
    Contract(:nrm2, T -> (x=vec4(T),),
             (a, s) -> (a.x,), 0,
             nothing, IB.Vectorized),
    Contract(:rot!, vector_pair,
             (a, s) -> (a.x, a.y, s[1], s[2]), 2,
             :x, IB.Vectorized),
    Contract(:rotg, T -> (;),
             (a, s) -> (3.0, 4.0), 0,
             nothing, IB.Reference),
    Contract(:gemv!, T -> (A=mat4(T), x=vec4(T), y=-vec4(T)),
             (a, s) -> ('N', s[1], a.A, a.x, s[2], a.y), 2,
             :y, IB.Vectorized,
             (T, alg...) -> IB.gemv_workspace_size(T, 4, 4, alg...), false),
    Contract(:symv!, T -> (A=mat4(T), x=vec4(T), y=-vec4(T)),
             (a, s) -> ('U', s[1], a.A, a.x, s[2], a.y), 2,
             :y, IB.Vectorized,
             (T, alg...) -> IB.symv_workspace_size(T, 4, alg...), false),
    Contract(:hemv!, T -> (A=mat4(T), x=vec4(T), y=-vec4(T)),
             (a, s) -> ('L', s[1], a.A, a.x, s[2], a.y), 2,
             :y, IB.Vectorized,
             (T, alg...) -> IB.symv_workspace_size(T, 4, alg...), false),
    # The small symmetric matrix is positive definite; the status of the
    # factorization is dropped, the contract rules concern the matrix.
    Contract(:potrf!, T -> (A=mat4(T),),
             (a, s) -> ('L', a.A), 0,
             :A, IB.Blocked,
             (T, alg...) -> IB.potrf_workspace_size(T, 4, alg...), false),
    # The pivot vector is an Int array argument; the status is dropped.
    Contract(:getrf!, T -> (A=mat4(T), ipiv=zeros(Int, 4)),
             (a, s) -> (a.A, a.ipiv), 0,
             :A, IB.Blocked,
             (T, alg...) -> IB.getrf_workspace_size(T, 4, 4, alg...), false),
    # The small upper triangle is nonsingular; the status is dropped.
    Contract(:trtri!, T -> (A=upper4(T),),
             (a, s) -> ('U', 'N', a.A), 0,
             :A, IB.Blocked,
             (T, alg...) -> IB.trtri_workspace_size(T, 4, alg...), false),
    # The small upper triangle stands for a Cholesky factor; the status is
    # dropped.
    Contract(:potri!, T -> (A=upper4(T),),
             (a, s) -> ('U', a.A), 0,
             :A, IB.Blocked,
             (T, alg...) -> IB.potri_workspace_size(T, 4, alg...), false),
    # The solves with the small triangle as a factor.
    Contract(:potrs!, T -> (A=upper4(T), B=mat4(T)),
             (a, s) -> ('U', a.A, a.B), 0,
             :B, IB.Sided,
             (T, alg...) -> IB.potrs_workspace_size(T, 4, 4, alg...), false),
    Contract(:getrs!, T -> (A=upper4(T), ipiv=[2, 2, 4, 4], B=mat4(T)),
             (a, s) -> ('N', a.A, a.ipiv, a.B), 0,
             :B, IB.Sided,
             (T, alg...) -> IB.getrs_workspace_size(T, 4, 4, alg...), false),
    # The reflector scalars are an output vector of the element type.
    Contract(:geqrf!, T -> (A=mat4(T), tau=zeros(T, 4)),
             (a, s) -> (a.A, a.tau), 0,
             :A, IB.Unblocked,
             (T, alg...) -> IB.geqrf_workspace_size(T, 4, 4, alg...), false),
    Contract(:ger!, T -> (x=vec4(T), y=-vec4(T), A=mat4(T)),
             (a, s) -> (s[1], a.x, a.y, a.A), 1,
             :A, IB.Vectorized),
    Contract(:geru!, T -> (x=vec4(T), y=-vec4(T), A=mat4(T)),
             (a, s) -> (s[1], a.x, a.y, a.A), 1,
             :A, IB.Vectorized),
    Contract(:gerc!, T -> (x=vec4(T), y=-vec4(T), A=mat4(T)),
             (a, s) -> (s[1], a.x, a.y, a.A), 1,
             :A, IB.Vectorized),
    Contract(:syr!, T -> (x=vec4(T), A=mat4(T)),
             (a, s) -> ('U', s[1], a.x, a.A), 1,
             :A, IB.Vectorized,
             (T, alg...) -> IB.syr_workspace_size(T, 4, alg...), false),
    Contract(:her!, T -> (x=vec4(T), A=mat4(T)),
             (a, s) -> ('L', s[1], a.x, a.A), 1,
             :A, IB.Vectorized,
             (T, alg...) -> IB.syr_workspace_size(T, 4, alg...), false),
    Contract(:syr2!, T -> (x=vec4(T), y=-vec4(T), A=mat4(T)),
             (a, s) -> ('U', s[1], a.x, a.y, a.A), 1,
             :A, IB.Vectorized,
             (T, alg...) -> IB.syr_workspace_size(T, 4, alg...), false),
    Contract(:her2!, T -> (x=vec4(T), y=-vec4(T), A=mat4(T)),
             (a, s) -> ('L', s[1], a.x, a.y, a.A), 1,
             :A, IB.Vectorized,
             (T, alg...) -> IB.syr_workspace_size(T, 4, alg...), false),
    # The batches: two problems of the operands above.
    Contract(:ger_batch!, T -> (X=[vec4(T) -vec4(T)], Y=[-vec4(T) vec4(T)], A=cat(mat4(T), mat4(T); dims=3)),
             (a, s) -> (s[1], a.X, a.Y, a.A), 1,
             :A, IB.Vectorized),
    Contract(:gerc_batch!, T -> (X=[vec4(T) -vec4(T)], Y=[-vec4(T) vec4(T)], A=cat(mat4(T), mat4(T); dims=3)),
             (a, s) -> (s[1], a.X, a.Y, a.A), 1,
             :A, IB.Vectorized),
    Contract(:trsv_batch!, T -> (A=cat(upper4(T), upper4(T); dims=3), X=[vec4(T) -vec4(T)]),
             (a, s) -> ('U', 'N', 'N', a.A, a.X), 0,
             :X, IB.Vectorized),
    Contract(:gemv_batch!, T -> (A=mat4(T), X=[vec4(T) -vec4(T)], Y=[-vec4(T) vec4(T)]),
             (a, s) -> ('N', s[1], a.A, a.X, s[2], a.Y), 2,
             :Y, IB.Vectorized,
             (T, alg...) -> IB.gemv_batch_workspace_size(T, 4, 4, 2, alg...), false),
    Contract(:nrm2_batch!, T -> (r=zeros(real(T), 2), X=[vec4(T) -vec4(T)]),
             (a, s) -> (a.r, a.X), 0,
             :r, IB.Vectorized),
    Contract(:trsv!, T -> (A=upper4(T), x=vec4(T)),
             (a, s) -> ('U', 'N', 'N', a.A, a.x), 0,
             :x, IB.Vectorized,
             (T, alg...) -> IB.trsv_workspace_size(T, 4, alg...), false),
    Contract(:trmv!, T -> (A=upper4(T), x=vec4(T)),
             (a, s) -> ('U', 'N', 'N', a.A, a.x), 0,
             :x, IB.Vectorized,
             (T, alg...) -> IB.trsv_workspace_size(T, 4, alg...), false),
    Contract(:gemm!, T -> (A=mat4(T), B=-mat4(T), C=mat4(T)),
             (a, s) -> ('N', 'N', s[1], a.A, a.B, s[2], a.C), 2,
             :C, IB.BySize,
             (T, alg...) -> IB.gemm_workspace_size(T, 4, 4, 4, alg...), false),
    Contract(:syrk!, T -> (A=mat4(T), C=mat4(T)),
             (a, s) -> ('U', 'N', s[1], a.A, s[2], a.C), 2,
             :C, IB.BySize,
             (T, alg...) -> IB.syrk_workspace_size(T, 4, 4, alg...), false),
    Contract(:gemmt!, T -> (A=mat4(T), B=-mat4(T), C=mat4(T)),
             (a, s) -> ('L', 'N', 'T', s[1], a.A, a.B, s[2], a.C), 2,
             :C, IB.BySize,
             (T, alg...) -> IB.gemmt_workspace_size(T, 4, 4, alg...), false),
    Contract(:syr2k!, T -> (A=mat4(T), B=-mat4(T), C=mat4(T)),
             (a, s) -> ('U', 'T', s[1], a.A, a.B, s[2], a.C), 2,
             :C, IB.BySize,
             (T, alg...) -> IB.gemmt_workspace_size(T, 4, 4, alg...), false),
    Contract(:her2k!, T -> (A=mat4(T), B=-mat4(T), C=mat4(T)),
             (a, s) -> ('L', 'N', s[1], a.A, a.B, s[2], a.C), 2,
             :C, IB.BySize,
             (T, alg...) -> IB.gemmt_workspace_size(T, 4, 4, alg...), false),
    Contract(:herk!, T -> (A=mat4(T), C=mat4(T)),
             (a, s) -> ('U', 'N', s[1], a.A, s[2], a.C), 2,
             :C, IB.BySize,
             (T, alg...) -> IB.syrk_workspace_size(T, 4, 4, alg...), false),
    Contract(:symm!, T -> (A=mat4(T), B=mat4(T), C=-mat4(T)),
             (a, s) -> ('L', 'U', s[1], a.A, a.B, s[2], a.C), 2,
             :C, IB.BySize,
             (T, alg...) -> IB.symm_workspace_size(T, 'L', 4, 4, alg...), false),
    Contract(:hemm!, T -> (A=mat4(T), B=mat4(T), C=-mat4(T)),
             (a, s) -> ('R', 'L', s[1], a.A, a.B, s[2], a.C), 2,
             :C, IB.BySize,
             (T, alg...) -> IB.symm_workspace_size(T, 'R', 4, 4, alg...), false),
    Contract(:sycong!, T -> (A=mat4(T), U=mat4(T), C=mat4(T)),
             (a, s) -> ('U', 'T', 'U', s[1], a.A, a.U, s[2], a.C), 2,
             :C, IB.BySize,
             (T, alg...) -> IB.sycong_workspace_size(T, 'T', 4, 4, alg...), true),
    Contract(:hecong!, T -> (A=mat4(T), U=mat4(T), C=mat4(T)),
             (a, s) -> ('L', 'N', 'U', s[1], a.A, a.U, s[2], a.C), 2,
             :C, IB.BySize,
             (T, alg...) -> IB.sycong_workspace_size(T, 'N', 4, 4, alg...), true),
    Contract(:sy2cong!, T -> (A=mat4(T), U=mat4(T), V=-mat4(T), C=mat4(T)),
             (a, s) -> ('U', 'T', 'U', s[1], a.A, a.U, a.V, s[2], a.C), 2,
             :C, IB.BySize,
             (T, alg...) -> IB.sy2cong_workspace_size(T, 'T', 4, 4, alg...), true),
    Contract(:he2cong!, T -> (A=mat4(T), U=mat4(T), V=-mat4(T), C=mat4(T)),
             (a, s) -> ('L', 'N', 'L', s[1], a.A, a.U, a.V, s[2], a.C), 2,
             :C, IB.BySize,
             (T, alg...) -> IB.sy2cong_workspace_size(T, 'N', 4, 4, alg...), true),
    Contract(:hegst!, T -> (A=mat4(T), B=upper4(T)),
             (a, s) -> (1, 'U', a.A, a.B), 0,
             :A, IB.BySize,
             (T, alg...) -> IB.hegst_workspace_size(T, 1, 4, alg...), true),
    Contract(:sygst!, T -> (A=mat4(T), B=upper4(T)),
             (a, s) -> (2, 'L', a.A, a.B), 0,
             :A, IB.BySize,
             (T, alg...) -> IB.hegst_workspace_size(T, 2, 4, alg...), true),
    Contract(:pocong!, T -> (F=upper4(T), U=mat4(T), C=mat4(T)),
             (a, s) -> ('U', 'U', s[1], a.F, a.U, s[2], a.C), 2,
             :C, IB.BySize,
             (T, alg...) -> IB.pocong_workspace_size(T, 4, 4, alg...), true),
    Contract(:gemm3!, T -> (V=mat4(T), A=-mat4(T), U=mat4(T), C=mat4(T)),
             (a, s) -> ('L', 'T', 'N', s[1], a.V, a.A, a.U, s[2], a.C), 2,
             :C, IB.BySize,
             (T, alg...) -> IB.gemm3_workspace_size(T, 'L', 4, 4, 4, 4, alg...), true),
    Contract(:gemm_pullback_a!, T -> (B=mat4(T), Cbar=-mat4(T), Abar=mat4(T)),
             (a, s) -> ('N', 'T', s[1], a.B, a.Cbar, s[2], a.Abar), 2,
             :Abar, IB.BySize,
             (T, alg...) -> IB.gemm_pullback_workspace_size(T, 4, 4, 4, alg...), true),
    Contract(:gemm_pullback_b!, T -> (A=mat4(T), Cbar=-mat4(T), Bbar=mat4(T)),
             (a, s) -> ('T', 'N', s[1], a.A, a.Cbar, s[2], a.Bbar), 2,
             :Bbar, IB.BySize,
             (T, alg...) -> IB.gemm_pullback_workspace_size(T, 4, 4, 4, alg...), true),
    Contract(:trsm_pullback!, T -> (A=upper4(T), X=mat4(T), Xbar=-mat4(T), Abar=mat4(T)),
             (a, s) -> ('L', 'U', 'T', 'N', s[1], a.A, a.X, a.Xbar, s[2], a.Abar), 2,
             :Xbar, IB.BySize,
             (T, alg...) -> IB.trsm_pullback_workspace_size(T, 'L', 4, 4, alg...), true),
    Contract(:symm_pullback_a!, T -> (B=mat4(T), Cbar=-mat4(T), Abar=mat4(T)),
             (a, s) -> ('L', 'U', s[1], a.B, a.Cbar, s[2], a.Abar), 2,
             :Abar, IB.BySize,
             (T, alg...) -> IB.symm_pullback_workspace_size(T, 'L', 4, 4, alg...), true),
    Contract(:hemm_pullback_a!, T -> (B=mat4(T), Cbar=-mat4(T), Abar=mat4(T)),
             (a, s) -> ('R', 'U', s[1], a.B, a.Cbar, s[2], a.Abar), 2,
             :Abar, IB.BySize,
             (T, alg...) -> IB.symm_pullback_workspace_size(T, 'R', 4, 4, alg...), true),
    Contract(:symm_pullback_b!, T -> (A=mat4(T), Cbar=-mat4(T), Bbar=mat4(T)),
             (a, s) -> ('R', 'U', s[1], a.A, a.Cbar, s[2], a.Bbar), 2,
             :Bbar, IB.BySize,
             (T, alg...) -> IB.symm_pullback_workspace_size(T, 'R', 4, 4, alg...), true),
    Contract(:hemm_pullback_b!, T -> (A=mat4(T), Cbar=-mat4(T), Bbar=mat4(T)),
             (a, s) -> ('L', 'U', s[1], a.A, a.Cbar, s[2], a.Bbar), 2,
             :Bbar, IB.BySize,
             (T, alg...) -> IB.symm_pullback_workspace_size(T, 'L', 4, 4, alg...), true),
    Contract(:syrk_pullback!, T -> (A=mat4(T), Cbar=-mat4(T), Abar=mat4(T)),
             (a, s) -> ('L', 'N', s[1], a.A, a.Cbar, s[2], a.Abar), 2,
             :Abar, IB.BySize,
             (T, alg...) -> IB.syrk_pullback_workspace_size(T, 4, 4, alg...), true),
    Contract(:herk_pullback!, T -> (A=mat4(T), Cbar=-mat4(T), Abar=mat4(T)),
             (a, s) -> ('L', 'N', s[1], a.A, a.Cbar, s[2], a.Abar), 2,
             :Abar, IB.BySize,
             (T, alg...) -> IB.syrk_pullback_workspace_size(T, 4, 4, alg...), true),
    Contract(:trmm_pullback!, T -> (A=upper4(T), B=mat4(T), Xbar=-mat4(T), Abar=mat4(T)),
             (a, s) -> ('R', 'U', 'C', 'N', s[1], a.A, a.B, a.Xbar, s[2], a.Abar), 2,
             :Xbar, IB.BySize,
             (T, alg...) -> IB.trmm_pullback_workspace_size(T, 'R', 4, 4, alg...), true),
    Contract(:potrf_pullback!, T -> (F=upper4(T), Fbar=mat4(T)),
             (a, s) -> ('U', a.F, a.Fbar), 0,
             :Fbar, IB.BySize,
             (T, alg...) -> IB.potrf_pullback_workspace_size(T, 4, alg...), true),
    Contract(:potrs_pullback!, T -> (F=upper4(T), X=mat4(T), Xbar=-mat4(T), Fbar=mat4(T)),
             (a, s) -> ('U', a.F, a.X, a.Xbar, s[1], a.Fbar), 1,
             :Xbar, IB.BySize,
             (T, alg...) -> IB.potrs_pullback_workspace_size(T, 4, 4, alg...), true),
    Contract(:getrf_pullback!, T -> (F=upper4(T), ipiv=[1, 2, 3, 4], Fbar=mat4(T)),
             (a, s) -> (a.F, a.ipiv, a.Fbar), 0,
             :Fbar, IB.BySize,
             (T, alg...) -> IB.getrf_pullback_workspace_size(T, 4, 4, alg...), true),
    Contract(:getrs_pullback!, T -> (F=upper4(T), ipiv=[1, 2, 3, 4], X=mat4(T), Xbar=-mat4(T), Fbar=mat4(T)),
             (a, s) -> ('N', a.F, a.ipiv, a.X, a.Xbar, s[1], a.Fbar), 1,
             :Xbar, IB.BySize,
             (T, alg...) -> IB.getrs_pullback_workspace_size(T, 4, 4, alg...), true),
    Contract(:trtri_pullback!, T -> (X=upper4(T), Xbar=mat4(T)),
             (a, s) -> ('U', 'N', a.X, a.Xbar), 0,
             :Xbar, IB.BySize,
             (T, alg...) -> IB.trtri_pullback_workspace_size(T, 4, alg...), true),
    Contract(:potri_pullback!, T -> (F=upper4(T), Cbar=mat4(T)),
             (a, s) -> ('U', a.F, a.Cbar), 0,
             :Cbar, IB.BySize,
             (T, alg...) -> IB.potri_pullback_workspace_size(T, 4, alg...), true),
    Contract(:geqrf_pullback!, T -> (F=mat4(T), tau=vec4(T), Fbar=-mat4(T), taubar=vec4(T)),
             (a, s) -> (a.F, a.tau, a.Fbar, a.taubar), 0,
             :Fbar, IB.Unblocked,
             (T, alg...) -> IB.geqrf_pullback_workspace_size(T, 4, 4, alg...), true),
    Contract(:gemmw!, T -> (A=mat4(T), d=vec4(T), B=-mat4(T), C=mat4(T)),
             (a, s) -> ('N', 'T', s[1], a.A, a.d, a.B, s[2], a.C), 2,
             :C, IB.BySize,
             (T, alg...) -> IB.gemmw_workspace_size(T, 4, 4, 4, alg...), true),
    Contract(:syrkw!, T -> (A=mat4(T), d=real.(vec4(T)), C=mat4(T)),
             (a, s) -> ('U', 'N', s[1], a.A, a.d, s[2], a.C), 2,
             :C, IB.BySize,
             (T, alg...) -> IB.syrkw_workspace_size(T, 4, 4, alg...), true),
    Contract(:herkw!, T -> (A=mat4(T), d=real.(vec4(T)), C=mat4(T)),
             (a, s) -> ('L', 'N', s[1], a.A, a.d, s[2], a.C), 2,
             :C, IB.BySize,
             (T, alg...) -> IB.syrkw_workspace_size(T, 4, 4, alg...), true),
    Contract(:trmm!, T -> (A=upper4(T), B=mat4(T)),
             (a, s) -> ('L', 'U', 'N', 'N', s[1], a.A, a.B), 1,
             :B, IB.Vectorized,
             (T, alg...) -> IB.trmm_workspace_size(T, 'L', 4, 4, alg...), false),
    Contract(:trsm!, T -> (A=upper4(T), B=mat4(T)),
             (a, s) -> ('L', 'U', 'N', 'N', s[1], a.A, a.B), 1,
             :B, IB.Sided,
             (T, alg...) -> IB.trsm_workspace_size(T, 'L', 4, 4, alg...), false),
]

# The scalars of the calls, which the entry converts to the compute type.
const SCALARS = (0.5, 0.25)
kernel(c::Contract) = getfield(IB, c.name)
arguments(c::Contract, a::NamedTuple, s::Tuple=SCALARS) = c.arguments(a, s)
# The default algorithm of the call on the arrays `a`: that of its array
# arguments in their order, or of its scalars for a kernel without arrays.
function default(c::Contract, a::NamedTuple)
    args = arguments(c, a)
    arrays = Tuple(x for x in args if x isa AbstractArray)
    return IB.default_algorithm(kernel(c), (isempty(arrays) ? args : arrays)...)
end
# A workspace that holds every small call.
scratch() = zeros(UInt8, 1 << 16)
# The call on the arrays `a` with the algorithm `alg`, or without an algorithm
# for `nothing`; a kernel that always takes a workspace gets a new one.
function call(c::Contract, a::NamedTuple, alg=nothing; s::Tuple=SCALARS)
    args = arguments(c, a, s)
    c.needs_workspace && (args = (args..., scratch()))
    return alg === nothing ? kernel(c)(args...) : kernel(c)(args..., alg)
end
# The call with the workspace `ws`.
function call_ws(c::Contract, a::NamedTuple, ws, alg=nothing; s::Tuple=SCALARS)
    args = arguments(c, a, s)
    return alg === nothing ? kernel(c)(args..., ws) : kernel(c)(args..., ws, alg)
end

# The contracts with array arguments.
array_contracts() = filter(c -> c.name !== :rotg, CONTRACTS)
# A call on the arrays `a` with one array replaced.
call_with(c::Contract, a::NamedTuple, key::Symbol, value) =
    call(c, merge(a, NamedTuple{(key,)}((value,))))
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
same_bits(x::NamedTuple, y::NamedTuple) = same_bits(values(x), values(y))
# A copy of a result that later calls do not change.
snapshot(r::AbstractArray) = copy(r)
snapshot(r::Tuple) = map(snapshot, r)
snapshot(r) = r
restore!(a::NamedTuple, from::NamedTuple) = foreach(k -> copyto!(a[k], from[k]), keys(a))

# The arrays that the call writes: the output and those that the call changes.
function written_keys(c::Contract, a::NamedTuple)
    b = deepcopy(a)
    call(c, b)
    return Tuple(k for k in keys(a) if k === c.output || !same_bits(a[k], b[k]))
end

# For every kernel with a workspace and the element type `T`: a workspace of
# one byte less than the query raises an `ArgumentError` before any write, and
# the call with the queried workspace gives the bits of the call without one.
function check_small_workspace(::Type{T}) where {T}
    for c in CONTRACTS
        c.workspace === nothing && continue
        a = c.arrays(T)
        alg = default(c, a)
        bytes = c.workspace(T, alg)
        @test bytes >= 0
        if bytes > 0
            before = copy(a[c.output])
            @test_throws ArgumentError call_ws(c, a, zeros(UInt8, bytes - 1), alg)
            @test same_bits(a[c.output], before)
        end
        expected = call(c, c.arrays(T), alg)
        @test same_bits(call_ws(c, a, zeros(UInt8, bytes), alg), expected)
    end
    return nothing
end

# For every kernel and the element type `T`: every pair of read-only arrays of
# one type and size, the second replaced by the first, gives the bits of the
# call with a copy, also with the queried workspace.
function check_readonly_aliasing(::Type{T}) where {T}
    shared_with(a, k, value) = merge(a, NamedTuple{(k,)}((value,)))
    covered = Set{Symbol}()
    for c in array_contracts()
        a = c.arrays(T)
        written = written_keys(c, a)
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
                alg = default(c, a)
                go(x) = usews ? call_ws(c, x, zeros(UInt8, c.workspace(T, alg)), alg) :
                        call(c, x, alg)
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

# The call of each kernel that allocates nothing: with the default algorithm
# and, for a kernel that takes one, a workspace, on arrays of the element
# type `T` with scalars of its real type. AllocCheck proves it for the
# compiled method.
function check_allocations(::Type{T}) where {T}
    R = real(T)
    for c in CONTRACTS
        a = c.arrays(T)
        args = (arguments(c, a, (R(0.5), R(0.25)))..., default(c, a))
        c.workspace === nothing || (args = (args[1:(end - 1)]..., scratch(), args[end]))
        @testset "$(c.name)" begin
            @test isempty(check_allocs(kernel(c), Tuple{map(typeof, args)...}))
        end
    end
    return nothing
end

# The forms of the call of `c` on dense arrays of the element type `T` whose
# entry point sets up a GC frame: without an algorithm, with the default
# algorithm, and with a workspace and the default algorithm.
function gc_frames(c::Contract, ::Type{T}) where {T}
    R = real(T)
    a = c.arrays(T)
    args = arguments(c, a, (R(0.5), R(0.25)))
    alg = default(c, a)
    forms = Pair{Symbol,Tuple}[]
    if c.needs_workspace
        push!(forms, :plain => (args..., scratch()), :algorithm => (args..., scratch(), alg))
    else
        push!(forms, :plain => args, :algorithm => (args..., alg))
        c.workspace === nothing || push!(forms, :workspace => (args..., scratch(), alg))
    end
    frame(x) = occursin("gcframe", sprint(io -> code_llvm(io, kernel(c), map(typeof, x);
                                                         debuginfo=:none)))
    return [name for (name, x) in forms if frame(x)]
end

# For every kernel that reads arrays and the element type `T`: tasks that
# share the read-only arrays and own their written arrays and workspace give
# the bits of the call made alone, and leave the shared arrays unchanged.
function check_concurrent_calls(::Type{T}; ntasks::Integer=2 * Threads.nthreads(),
                                repeats::Integer=3) where {T}
    for c in array_contracts()
        a = c.arrays(T)
        alg = default(c, a)
        written = written_keys(c, a)
        bytes = c.workspace === nothing ? 0 : c.workspace(T, alg)
        make() = (NamedTuple{written}(map(k -> copy(a[k]), written)), zeros(UInt8, bytes))
        function run(own, ws)
            restore!(own, a)
            x = merge(a, own)
            r = c.workspace === nothing ? call(c, x, alg) : call_ws(c, x, ws, alg)
            return (snapshot(r), snapshot(values(own)))
        end
        before = deepcopy(a)
        alone = run(make()...)
        tasks = map(1:ntasks) do _
            Threads.@spawn begin
                own, ws = make()
                ok = true
                for _ in 1:repeats
                    ok &= same_bits(run(own, ws), alone)
                end
                ok
            end
        end
        @testset "$(c.name)" begin
            @test all(fetch, tasks)
            @test same_bits(a, before)
        end
    end
    return nothing
end

# The class of each real component: NaN, the sign of an infinity, or finite.
value_class(x::Real) = isnan(x) ? :nan : isinf(x) ? (x > 0 ? :posinf : :neginf) : :finite
same_classes(x::AbstractFloat, y::AbstractFloat) = value_class(x) === value_class(y)
same_classes(x::Complex, y::Complex) =
    same_classes(real(x), real(y)) && same_classes(imag(x), imag(y))
same_classes(x::AbstractArray, y::AbstractArray) =
    size(x) == size(y) && all(map(same_classes, x, y))
same_classes(x::Tuple, y::Tuple) = length(x) == length(y) && all(map(same_classes, x, y))
# Another result: equal integers, and the classes of the floating-point
# fields of a structure, such as the accumulators of `sumsq`, whose other
# fields describe the algorithm.
same_classes(x::Integer, y::Integer) = x == y
same_classes(x::S, y::S) where {S} =
    all(same_classes(getfield(x, i), getfield(y, i)) for i in 1:fieldcount(S)
        if getfield(x, i) isa Union{AbstractFloat,Complex})
replace_part(x::Real, part, v) = oftype(x, v)
replace_part(x::Complex, part, v) =
    part == 1 ? complex(oftype(real(x), v), imag(x)) : complex(real(x), oftype(imag(x), v))

# For every kernel that reads arrays and the element type `T`: with Inf, -Inf
# or NaN in the first, middle or last element of one array, in the real or
# the imaginary part, the default algorithm gives the class of the reference
# in every component of the result and of the arrays, and the same integers.
# The finite values are small, so no order of evaluation overflows.
function check_exceptional_values(::Type{T}) where {T}
    for c in array_contracts()
        a0 = c.arrays(T)
        alg = default(c, a0)
        failures = String[]
        for k in keys(a0)
            eltype(a0[k]) <: Union{AbstractFloat,Complex} || continue
            n = length(a0[k])
            for p in unique((1, cld(n, 2), n)), v in (Inf, -Inf, NaN),
                part in (eltype(a0[k]) <: Complex ? (1, 2) : (1,))
                a, r = deepcopy(a0), deepcopy(a0)
                a[k][p] = r[k][p] = replace_part(a0[k][p], part, v)
                got, expected = call(c, a, alg), call(c, r, IB.Reference())
                same_classes(got, expected) && same_classes(values(a), values(r)) ||
                    push!(failures, "$k[$p] part $part = $v")
            end
        end
        @testset "$(c.name)" begin
            @test failures == String[]
        end
    end
    return nothing
end

# Scalars of other types than the compute type `T`, in pairs.
function scalar_alternatives(::Type{T}) where {T}
    R = real(T)
    S = R === Float64 ? Float32 : Float64
    alternatives = Tuple[(2, -1), (S(0.5), S(0.25)), (1 // 2, 1 // 4), (true, false),
                         (complex(R(0.5)), complex(R(0.25))), (complex(2), complex(-1))]
    T <: Complex && push!(alternatives, (Complex{S}(0.5, 0.25), Complex{S}(0.25, -0.5)),
                          (2 - im, 1 + im))
    return alternatives
end
# The value that the entry computes with: a real scalar in `real(T)`, a
# complex scalar in `T`.
converted(::Type{T}, v::Real) where {T} = convert(real(T), v)
converted(::Type{T}, v::Complex) where {T} = convert(T, v)
# The result of a call, or `nothing` when it raises an `ArgumentError`.
function outcome(f)
    try
        return Some(snapshot(f()))
    catch e
        e isa ArgumentError || rethrow()
        return nothing
    end
end
# The forms of the call of `c` with the algorithm `alg`: functions of the
# arrays, the scalars and a workspace.
function call_forms(c::Contract, alg)
    forms = Pair{Symbol,Function}[]
    if c.needs_workspace
        push!(forms, :plain => (x, s, ws) -> call_ws(c, x, ws; s),
              :algorithm => (x, s, ws) -> call_ws(c, x, ws, alg; s))
    else
        push!(forms, :plain => (x, s, ws) -> call(c, x; s),
              :algorithm => (x, s, ws) -> call(c, x, alg; s))
        c.workspace === nothing ||
            push!(forms, :workspace => (x, s, ws) -> call_ws(c, x, ws, alg; s))
    end
    return forms
end

# For every kernel with scalars and the element type `T`: a scalar of another
# type gives the bits of the call with the scalar converted, a real scalar to
# `real(T)` and a complex scalar to `T`, or both calls raise an
# `ArgumentError` before any write; and for a real `T`, a complex scalar with
# a nonzero imaginary part raises an `ArgumentError` before any write. Each
# pair of calls runs on the same arrays and workspace, so that the rule holds
# for a call without an algorithm as well.
function check_scalar_conversion(::Type{T}) where {T}
    for c in CONTRACTS
        c.scalars == 0 && continue
        a0 = c.arrays(T)
        x, ws = deepcopy(a0), scratch()
        failures = String[]
        for (form, f) in call_forms(c, default(c, a0))
            for s in scalar_alternatives(T)
                restore!(x, a0)
                given = outcome(() -> f(x, s, ws))
                arrays = deepcopy(x)
                restore!(x, a0)
                expected = outcome(() -> f(x, map(v -> converted(T, v), s), ws))
                if given === nothing || expected === nothing
                    given === expected && same_bits(arrays, a0) && same_bits(x, a0) ||
                        push!(failures, "$form $(typeof(s)): one call raises or writes")
                else
                    same_bits(something(given), something(expected)) && same_bits(arrays, x) ||
                        push!(failures, "$form $(typeof(s)): bits differ")
                end
            end
            T <: Real || continue
            for i in 1:(c.scalars)
                restore!(x, a0)
                s = Base.setindex(map(T, SCALARS), complex(T(0.5), T(1)), i)
                outcome(() -> f(x, s, ws)) === nothing && same_bits(x, a0) ||
                    push!(failures, "$form: complex scalar $i accepted or written")
            end
        end
        @testset "$(c.name)" begin
            @test failures == String[]
        end
    end
    return nothing
end

# The operand catalogue: the kinds of strided arrays, beside those of
# `vector_variants` and `matrix_variants`, that every kernel takes with the
# values of a call on arrays.
const OPERAND_KINDS = (:reinterpreted, :memory, :reversed, :zero_stride)
"""
    operand(kind, x::Array, written::Bool)

An array of the kind `kind` with its own storage, or `nothing` where the kind
does not apply:

- `:reinterpreted`: for a complex `x`, the reinterpretation of an array of its
  real type; for a real `x`, the real parts of a complex array, a view of
  stride 2 of its reinterpretation; for an integer `x`, the reinterpretation
  of an array of the unsigned type;
- `:memory`: a `Memory`, reshaped for a matrix;
- `:reversed`: a view with the step -1 in every dimension;
- `:zero_stride`: a view whose first dimension has the step 0, so that every
  row is the first row. Its elements share memory, so it is an operand that
  the call only reads (`written` false).

Every kind but `:zero_stride` has the values of `x`.
"""
function operand(kind::Symbol, x::Array{T,N}, written::Bool) where {T,N}
    rest = ntuple(_ -> Colon(), N - 1)
    if kind === :reinterpreted
        if T <: Complex
            v = reinterpret(T, Array{real(T)}(undef, 2 * size(x, 1), size(x)[2:end]...))
        elseif T <: AbstractFloat
            parent = reinterpret(T, zeros(Complex{T}, size(x)))
            v = view(parent, 1:2:(2 * size(x, 1) - 1), rest...)
        else
            v = reinterpret(T, Array{unsigned(T)}(undef, size(x)))
        end
    elseif kind === :memory
        memory = Memory{T}(undef, length(x))
        v = N == 1 ? memory : reshape(memory, size(x))
    elseif kind === :reversed
        v = view(similar(x), map(n -> n:-1:1, size(x))...)
    elseif kind === :zero_stride
        written && return nothing
        return view(copy(x), StepRangeLen(1, 0, size(x, 1)), rest...)
    else
        throw(ArgumentError("unknown operand kind $kind"))
    end
    return copyto!(v, x)
end
# The arrays of a result as `Array`s.
materialize(r::AbstractArray) = collect(r)
materialize(r::Tuple) = map(materialize, r)
materialize(r::NamedTuple) = map(materialize, r)
materialize(r) = r
# The arrays `a` with those of `keys` replaced by operands of the kind `kind`.
function with_operands(a::NamedTuple, kind::Symbol, replaced, written)
    return map(keys(a)) do k
        v = k in replaced ? operand(kind, a[k], k in written) : nothing
        return v === nothing ? copy(a[k]) : v
    end |> NamedTuple{keys(a)}
end

# For every kernel that takes arrays, the element type `T` and each kind of
# `kinds(i)` for the kernel `i`: the call with the default algorithm, and a
# workspace where the kernel takes one, on operands of the kind gives the
# bits of the call on `Array`s of the same values, in the result and in
# every array. All arrays are replaced at once, and with `each` also one
# array at a time, beside `Array`s.
function check_operands(::Type{T}, kinds=_ -> OPERAND_KINDS; each::Bool=false) where {T}
    for (i, c) in enumerate(array_contracts())
        a0 = c.arrays(T)
        alg = default(c, a0)
        written = written_keys(c, a0)
        run(x) = c.workspace === nothing ? call(c, x, alg) : call_ws(c, x, scratch(), alg)
        failures = String[]
        for kind in kinds(i)
            sets = each ? [keys(a0), map(tuple, keys(a0))...] : [keys(a0)]
            for replaced in unique(sets)
                x = with_operands(a0, kind, replaced, written)
                plain = materialize(x)
                got = outcome(() -> materialize(run(x)))
                expected = run(plain)
                got !== nothing && same_bits(something(got), expected) &&
                    same_bits(materialize(x), plain) ||
                    push!(failures, "$kind $(join(replaced, ' '))" *
                                    (got === nothing ? ": ArgumentError" : ""))
            end
        end
        @testset "$(c.name)" begin
            @test failures == String[]
        end
    end
    return nothing
end

# For every kernel that writes arrays and the element type `T`: a written
# array whose elements share memory, a view with the step 0 in one dimension
# of more than one element, raises an `ArgumentError`, and the call writes
# nothing.
function check_shared_outputs(::Type{T}) where {T}
    for c in array_contracts()
        a0 = c.arrays(T)
        alg = default(c, a0)
        failures = String[]
        for k in written_keys(c, a0), d in 1:ndims(a0[k])
            size(a0[k], d) > 1 || continue
            indices = ntuple(i -> i == d ? StepRangeLen(1, 0, size(a0[k], i)) : Colon(),
                             ndims(a0[k]))
            x = merge(deepcopy(a0), NamedTuple{(k,)}((view(copy(a0[k]), indices...),)))
            before = deepcopy(x)
            raised = try
                c.workspace === nothing ? call(c, x, alg) : call_ws(c, x, scratch(), alg)
                false
            catch e
                e isa ArgumentError || rethrow()
                true
            end
            raised && same_bits(x, before) && same_bits(parent(x[k]), parent(before[k])) ||
                push!(failures, "$k dimension $d" * (raised ? ": written" : ": no error"))
        end
        @testset "$(c.name)" begin
            @test failures == String[]
        end
    end
    return nothing
end

# For every kernel that writes arrays and the real element type `T`: a
# written array that is a range, or a reshape of one, raises an
# `ArgumentError` before any store, in place of the error of `setindex!`.
function check_read_only_outputs(::Type{T}) where {T<:Real}
    for c in array_contracts()
        a0 = c.arrays(T)
        alg = default(c, a0)
        failures = String[]
        for k in written_keys(c, a0)
            E = eltype(a0[k])
            E <: Real || continue
            values = range(one(E); step=one(E), length=length(a0[k]))
            ndims(a0[k]) == 1 || (values = reshape(values, size(a0[k])))
            x = merge(deepcopy(a0), NamedTuple{(k,)}((values,)))
            before = deepcopy(x)
            raised = try
                c.workspace === nothing ? call(c, x, alg) : call_ws(c, x, scratch(), alg)
                "no error"
            catch e
                e isa ArgumentError ? "" : string(typeof(e))
            end
            isempty(raised) && same_bits(x, before) || push!(failures, "$k: $raised")
        end
        @testset "$(c.name)" begin
            @test failures == String[]
        end
    end
    return nothing
end

# For every kernel that takes arrays, the element type `T` and each kind of
# `kinds(i)`: the call of `check_allocations` on operands of the kind
# allocates nothing.
function check_operand_allocations(::Type{T}, kinds=_ -> OPERAND_KINDS) where {T}
    R = real(T)
    for (i, c) in enumerate(array_contracts())
        a0 = c.arrays(T)
        alg = default(c, a0)
        written = written_keys(c, a0)
        failures = Symbol[]
        for kind in kinds(i)
            x = with_operands(a0, kind, keys(a0), written)
            args = arguments(c, x, (R(0.5), R(0.25)))
            c.workspace === nothing || (args = (args..., scratch()))
            isempty(check_allocs(kernel(c), Tuple{map(typeof, (args..., alg))...})) ||
                push!(failures, kind)
        end
        @testset "$(c.name)" begin
            @test failures == Symbol[]
        end
    end
    return nothing
end

# The algorithm that a call without one runs: `Fast()`, and for a pullback
# its default algorithm, which keeps the schedule of the primal call.
plain_algorithm(c::Contract, a::NamedTuple) =
    endswith(String(c.name), "_pullback!") ? default(c, a) : IB.Fast()

# For every kernel and the element type `T`: the call without an algorithm
# gives the bits of the call with the algorithm that it runs
# (`plain_algorithm`) on the same arrays and workspace; and for a kernel with
# a workspace, the query without an algorithm is the query with that
# algorithm, a workspace of that size holds the call, and a call that
# rejects a shorter workspace writes nothing.
function check_plain_calls(::Type{T}) where {T}
    for c in CONTRACTS
        a0 = c.arrays(T)
        x = deepcopy(a0)
        alg = plain_algorithm(c, a0)
        @testset "$(c.name)" begin
            if c.workspace === nothing
                plain = snapshot(call(c, x))
                arrays = deepcopy(x)
                restore!(x, a0)
                @test same_bits(snapshot(call(c, x, alg)), plain)
                @test same_bits(x, arrays)
            else
                bytes = c.workspace(T)
                @test bytes == c.workspace(T, alg)
                ws = zeros(UInt8, bytes)
                plain = snapshot(call_ws(c, x, ws))
                arrays = deepcopy(x)
                restore!(x, a0)
                @test same_bits(snapshot(call_ws(c, x, ws, alg)), plain)
                @test same_bits(x, arrays)
                # The query bounds the calls of every flag, so a shorter
                # workspace can hold this call; a call that raises writes
                # nothing.
                restore!(x, a0)
                bytes > 0 && outcome(() -> call_ws(c, x, zeros(UInt8, bytes - 1))) === nothing &&
                    @test same_bits(x, a0)
            end
        end
    end
    return nothing
end
end
