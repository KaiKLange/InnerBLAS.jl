# Full Enzyme calls, including first-use compilation and warm allocations.
# Run in the test environment containing Enzyme, one process per invocation:
# julia --project=TEST_ENV bench/ad_matrix_budget.jl trsm|sycong forward|reverse Float32|Float64|ComplexF32|ComplexF64 [order] [columns]
using TOML
include("compilation_timing.jl")
Base.cumulative_compile_timing(true)
compilation_stamp()
rows=Dict{String,Any}[]
measure_run(run::F) where {F} = @timed run()
function budget_phase!(rows, name, start)
    wall,compiled=compilation_seconds(start,compilation_stamp())
    push!(rows,Dict("phase"=>name,"seconds"=>wall,"compile_seconds"=>compiled))
end
start=compilation_stamp()
using InnerBLAS
budget_phase!(rows,"package_load",start)
start=compilation_stamp()
using Enzyme, LinearAlgebra, Random
budget_phase!(rows,"ad_load",start)
include("common.jl")
check_measurement_settings()
BLAS.set_num_threads(1)
source=git_state()
length(ARGS)>=3 || error("expected workload, mode and type")
workload,mode,typename=ARGS[1:3]
workload in ("trsm","sycong") && mode in ("forward","reverse") || error("unknown workload or mode")
T=Dict("Float32"=>Float32,"Float64"=>Float64,"ComplexF32"=>ComplexF32,"ComplexF64"=>ComplexF64)[typename]
n=length(ARGS)>=4 ? parse(Int,ARGS[4]) : 32
r=length(ARGS)>=5 ? parse(Int,ARGS[5]) : 8
n>0 && r>0 || error("dimensions must be positive")
rng=MersenneTwister(831)
const IB=InnerBLAS
alg=IB.Fast()
A=randn(rng,T,n,n)/n
directionA=randn(rng,T,n,n)/n
if workload=="trsm"
    for i in 1:n; A[i,i]=2; end
    directionA=Matrix(LowerTriangular(directionA))
end
U=randn(rng,T,n,r); directionU=randn(rng,T,n,r)
C=randn(rng,T,r,r); directionC=randn(rng,T,r,r)
G=workload=="trsm" ? randn(rng,T,n,r) : Matrix(LowerTriangular(randn(rng,T,r,r)))
A0,U0,C0=copy(A),copy(U),copy(C)
dA,dU,dC=zero(A),zero(U),zero(C)
ws=Vector{UInt8}(undef,workload=="trsm" ? IB.trsm_workspace_size(T,'L',n,r,alg) :
    IB.sycong_workspace_size(T,'T',n,r,alg))
f=workload=="trsm" ? IB.trsm! : IB.sycong!
annotations=workload=="trsm" ?
    (Enzyme.Const('L'),Enzyme.Const('L'),Enzyme.Const('N'),Enzyme.Const('N'),Enzyme.Const(0.75),
     Enzyme.Duplicated(A,dA),Enzyme.Duplicated(U,dU),Enzyme.Const(ws),Enzyme.Const(alg)) :
    (Enzyme.Const('L'),Enzyme.Const('T'),Enzyme.Const('L'),Enzyme.Const(0.75),
     Enzyme.Duplicated(A,dA),Enzyme.Duplicated(U,dU),Enzyme.Const(0.2),
     Enzyme.Duplicated(C,dC),Enzyme.Const(ws),Enzyme.Const(alg))
function restore_ad!(mode,workload,A,U,C,dA,dU,dC,A0,U0,C0,directionA,directionU,directionC,G)
    copyto!(A,A0);copyto!(U,U0);copyto!(C,C0)
    if mode=="forward"
        copyto!(dA,directionA);copyto!(dU,directionU);copyto!(dC,directionC)
    else
        fill!(dA,0);fill!(dU,0);fill!(dC,0)
        copyto!(workload=="trsm" ? dU : dC,G)
    end
end
reset=()->restore_ad!(mode,workload,A,U,C,dA,dU,dC,A0,U0,C0,directionA,directionU,directionC,G)
# The independent solve and product references use at least double precision.
# Convert beta at entry as the measured kernel does on Float32 storage.
function derivative_reference(workload,A,U,C,dA,dU,dC)
    R = promote_type(eltype(A), Float64)
    alpha = R(0.75)
    beta = R(real(eltype(A))(0.2))
    a, u, c, da, du, dc = map(x -> R.(x), (A,U,C,dA,dU,dC))
    if workload == "trsm"
        factor = LowerTriangular(a)
        x = factor \ (alpha * u)
        return x, factor \ (alpha * du - da * x)
    end
    sym = Symmetric(a,:L)
    dsym = Symmetric(da,:L)
    x = alpha * transpose(u) * sym * u + beta * c
    tangent = alpha * (transpose(du) * sym * u + transpose(u) * dsym * u +
                       transpose(u) * sym * du) + beta * dc
    return x, tangent
end
X,tangent=derivative_reference(workload,A0,U0,C0,directionA,directionU,directionC)
# This is a normwise probe on well-conditioned inputs. Allow roundoff from
# the storage-precision updates and the public call's reduction depth.
tolerance = max(1e-10, 8 * max(n,r) * eps(real(T)))
function validate_ad(mode,workload,U,C,dA,dU,dC,X,tangent,directionA,directionU,directionC,G,tolerance)
    select(M)=workload=="trsm" ? M : Matrix(LowerTriangular(M))
    if mode=="forward"
        isapprox(select(workload=="trsm" ? U : C),select(X);rtol=tolerance,atol=tolerance) || error("incorrect primal")
        isapprox(select(workload=="trsm" ? dU : dC),select(tangent);rtol=tolerance,atol=tolerance) || error("incorrect tangent")
    else
        R = eltype(tangent)
        pairing(a,b) = real(dot(R.(a), R.(b)))
        lhs = pairing(dA,directionA) + pairing(dU,directionU)
        workload == "sycong" && (lhs += pairing(dC,directionC))
        rhs = pairing(G,select(tangent))
        isapprox(lhs,rhs;rtol=tolerance,atol=tolerance) || error("incorrect adjoint identity: $lhs != $rhs")
    end
end
# Public primal preparation is separate from the first AD call.
start=compilation_stamp()
if workload=="trsm"
    IB.trsm!('L','L','N','N',0.75,A,U,ws,alg)
else
    IB.sycong!('L','T','L',0.75,A,U,0.2,C,ws,alg)
end
budget_phase!(rows,"primal_prepare",start)
reset()
start=compilation_stamp()
if mode=="forward"
    Enzyme.autodiff(Enzyme.Forward,f,annotations...)
else
    Enzyme.autodiff(Enzyme.Reverse,f,Enzyme.Const,annotations...)
end
budget_phase!(rows,"ad_first",start)
validate_ad(mode,workload,U,C,dA,dU,dC,X,tangent,directionA,directionU,directionC,G,tolerance)
@noinline forward_call(f::F,args::A) where {F,A}=Enzyme.autodiff(Enzyme.Forward,f,args...)
@noinline reverse_call(f::F,args::A) where {F,A}=Enzyme.autodiff(Enzyme.Reverse,f,Enzyme.Const,args...)
make_ad_run(f::F,args::A,mode) where {F,A}=mode=="forward" ? ()->forward_call(f,args) : ()->reverse_call(f,args)
run=make_ad_run(f,annotations,mode)
reset();run() # Compile the timing wrapper before warm measurements.
for sample in 1:10
    reset()
    timed=measure_run(run)
    push!(rows,Dict("phase"=>"ad_warm","sample"=>sample,"seconds"=>timed.time,
        "allocated_bytes"=>timed.bytes,"gc_seconds"=>timed.gctime))
    validate_ad(mode,workload,U,C,dA,dU,dC,X,tangent,directionA,directionU,directionC,G,tolerance)
end
# Isolate the two dense copies used by scalar cotangent inner products.
# This is a diagnostic prototype, separate from the full AD timing above.
copy_inner(P,Q)=IB.dotc(vec(collect(P)),vec(collect(Q)))
readonly_inner(P,Q)=IB.dotc(vec(P),vec(Q))
function inner_probe!(rows,P,Q)
    isequal(copy_inner(P,Q),readonly_inner(P,Q)) || error("inner-product bits differ")
    for (name,call) in (("inner_copied",copy_inner),("inner_readonly",readonly_inner))
        call(P,Q)
        for sample in 1:10
            timed=@timed call(P,Q)
            push!(rows,Dict("phase"=>name,"sample"=>sample,"seconds"=>timed.time,
                "allocated_bytes"=>timed.bytes,"gc_seconds"=>timed.gctime))
        end
    end
end
inner_probe!(rows,A0,directionA)
# Caller-owned intermediates for a complete symmetric-congruence forward pass.
# This prototype includes expanding A and dA on every call; setup allocation
# is reported separately. It uses Fast because the tangent is reassociated.
function congruence_forward_prototype(A,U,C,dA,dU,dC)
    T=eltype(A); n,r=size(U)
    S=similar(A); dS=similar(A); P=zeros(T,r,n); Q=similar(P)
    X=similar(C); Y=similar(C); alg=IB.Fast()
    ws=Vector{UInt8}(undef,max(IB.gemm_workspace_size(T,r,n,n,alg),
                              IB.gemm_workspace_size(T,r,r,n,alg)))
    function run()
        for j in 1:n, i in 1:n
            S[i,j]=i>=j ? A[i,j] : A[j,i]
            dS[i,j]=i>=j ? dA[i,j] : dA[j,i]
        end
        IB.gemm!('T','N',1,U,S,0,P,ws,alg)
        IB.gemm!('T','N',1,dU,S,0,Q,ws,alg)
        IB.gemm!('T','N',1,U,dS,1,Q,ws,alg)
        IB.gemm!('N','N',0.75,P,U,0,X,ws,alg)
        IB.gemm!('N','N',0.75,Q,U,0,Y,ws,alg)
        IB.gemm!('N','N',0.75,P,dU,1,Y,ws,alg)
        for j in 1:r, i in j:r
            X[i,j]+=0.2*C[i,j]
            Y[i,j]+=0.2*dC[i,j]
        end
        return nothing
    end
    return (;run,X,Y,workspace_bytes=length(ws),intermediate_bytes=sum(sizeof,(S,dS,P,Q,X,Y)))
end
if workload=="sycong" && mode=="forward"
    setup=@timed congruence_forward_prototype(A0,U0,C0,directionA,directionU,directionC)
    prototype=setup.value
    push!(rows,Dict("phase"=>"shared_intermediates_setup","seconds"=>setup.time,
        "allocated_bytes"=>setup.bytes,"intermediate_bytes"=>prototype.intermediate_bytes,
        "workspace_bytes"=>prototype.workspace_bytes))
    prototype.run()
    for sample in 1:10
        timed=measure_run(prototype.run)
        isapprox(LowerTriangular(prototype.X),LowerTriangular(X);rtol=tolerance,atol=tolerance) || error("prototype primal")
        isapprox(LowerTriangular(prototype.Y),LowerTriangular(tangent);rtol=tolerance,atol=tolerance) || error("prototype tangent")
        push!(rows,Dict("phase"=>"shared_intermediates_forward","sample"=>sample,
            "seconds"=>timed.time,"allocated_bytes"=>timed.bytes,"gc_seconds"=>timed.gctime))
    end
end

include("budget_specializations.jl")
attribution=budget_inferred_code(IB)
attribution["method_groups"]=first(attribution["method_groups"],20)
git_state()==source || error("source changed during AD probe")
TOML.print(stdout,Dict("workload"=>workload,"mode"=>mode,"eltype"=>typename,"n"=>n,"r"=>r,
    "julia"=>string(VERSION),"enzyme"=>string(pkgversion(Enzyme)),"settings"=>julia_settings(),
    "source"=>Dict(string(k)=>v for (k,v) in pairs(source)),"rows"=>rows,
    "reference_eltype"=>string(eltype(X)),"check_tolerance"=>tolerance,
    "inferred_code"=>attribution,"workspace_bytes"=>length(ws),"peak_rss_bytes"=>Sys.maxrss(),"validated"=>true,
    "scope"=>"first-use latency and warm allocation probe; not calibrated throughput",
    "compile_counter_scope"=>"Julia cumulative compilation; excludes some Enzyme LLVM work"))
