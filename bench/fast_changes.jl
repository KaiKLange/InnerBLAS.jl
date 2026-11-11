# Current public Fast selections against their portable baselines.
# julia -t1 --project=bench bench/fast_changes.jl PART TYPE [seconds]
include("level2_study.jl")

struct PublicStudy{A} <: Backend
    algorithm::A
end
struct BatchStudy{A} <: Backend
    algorithm::A
end
function depth_weight(b::BatchStudy, ::Symbol, ::Type{T}, alpha,
                      m::Integer, columns::Integer, k::Integer; β=0) where {T}
    d = IB.rounding_depth(IB.gemv!, b.algorithm, T, m, k)
    u = IB.underflow_weight(IB.gemv!, b.algorithm, T, alpha, m, k)
    return (d, Float64(u), true)
end
function depth_weight(b::PublicStudy, op::Symbol, ::Type{T}, alpha,
                      dims::Integer...; β=0) where {T}
    f = getfield(IB, op)
    d = IB.rounding_depth(f, b.algorithm, T, dims...)
    scaled = op in (:gemv!, :symv!, :hemv!, :gemm!, :trsm!)
    u = scaled ? IB.underflow_weight(f, b.algorithm, T, alpha, dims...) :
                 IB.underflow_weight(f, b.algorithm, T, dims...)
    return (d, Float64(u), op !== :geqrf!)
end
function bl_trtri!(b::PublicStudy, uplo, diag, A, ws)
    A, info = IB.trtri!(uplo, diag, A, ws, b.algorithm)
    info == 0 || error("singular triangular factor")
    return A
end
function public_trial(c, o, name, alg, f; workspace=true, bound_alg=alg)
    extra = Dict{String,Any}("algorithm"=>string(alg), "workspace"=>workspace,
                             "workspace_bytes"=>workspace && hasproperty(o, :ws) ? length(o.ws) : 0)
    t = trial(c, o, name, f; extra, backend=PublicStudy(bound_alg))
    check = () -> begin
        result = t.check()
        # Enforce QR's empirical residual budget while retaining its flag.
        @assert result["error_ratio"] <= 1 "residual exceeds the reported budget"
        return result
    end
    return merge(t, (; check))
end

function changed_symv(T; sizes=(31,64,127,256,513))
    list=[]; rng=Xoshiro(601)
    for n in sizes, u in ('L','U'), herm in (T <: Complex ? (false,true) : (false,)),
        beta in (0.0,-0.3), ws in (false,true)
        c=Case(SymvKernel(herm,u),T,n,n;alpha=0.7,beta)
        o=make_operands(c,rng); f=herm ? IB.hemv! : IB.symv!
        for (name,alg) in (("default",IB.default_algorithm(f,T)),("fast",IB.Fast()))
            run=ws ? ()->f(u,c.alpha,o.A,o.x,c.beta,o.y,o.ws,alg) :
                     ()->f(u,c.alpha,o.A,o.x,c.beta,o.y,alg)
            push!(list,public_trial(c,o,name,alg,run;workspace=ws))
        end
    end
    return list
end
function changed_triangular(T; sizes=(31,64,65,127,128,255,256,513), strides=(1,2))
    list=[]; rng=Xoshiro(602)
    for n in sizes, solve in (false,true), u in ('L','U'),
        trans in (T <: Complex ? ('T','C') : ('T',)), stride in strides
        c=Case(TriangularVectorKernel(solve,u,trans,'N'),T,n,n;stride,offset=1)
        o=make_operands(c,rng); f=solve ? IB.trsv! : IB.trmv!
        for (name,alg) in (("default",IB.default_algorithm(f,T)),("fast",IB.Fast()))
            push!(list,public_trial(c,o,name,alg,()->f(u,trans,'N',o.A,o.y,alg);workspace=false))
        end
    end
    return list
end
function changed_batch(T; shapes=((15,15),(17,17),(63,65),(129,127),(256,256),(300,8)), batches=(3,4,8,32))
    list=[]; rng=Xoshiro(603)
    for (m,k) in shapes, b in batches, trans in (T <: Complex ? ('N','T','C') : ('N','T')), ws in (false,true)
        c=Case(GemmKernel(trans,'N',k),T,m,b;alpha=0.7,beta=-0.3)
        o0=make_operands(c,rng)
        # Small unpacked GEMM can need no workspace; GEMV still needs its
        # own query size when a workspace argument is supplied.
        bytes=max(length(o0.ws),IB.gemv_workspace_size(T,m,k),
                  IB.gemv_workspace_size(T,m,k,IB.Fast()))
        o=merge(o0,(;ws=Vector{UInt8}(undef,bytes)))
        for (name,alg) in (("default",IB.default_algorithm(IB.gemv_batch!,T)),("fast",IB.Fast()))
            run=ws ? ()->IB.gemv_batch!(trans,c.alpha,o.A,o.B,c.beta,o.y,o.ws,alg) :
                     ()->IB.gemv_batch!(trans,c.alpha,o.A,o.B,c.beta,o.y,alg)
            push!(list,trial(c,o,name,run;extra=Dict("algorithm"=>string(alg),"workspace"=>ws,
                "workspace_bytes"=>ws ? length(o.ws) : 0,"batch_columns"=>b),
                backend=BatchStudy(alg)))
        end
    end
    return list
end
function changed_gemm(T; shapes=((7,5,255),(7,5,256),(17,23,513),(32,32,1024),(33,17,513)))
    list=[]; rng=Xoshiro(604)
    for (m,n,k) in shapes, trans in (T <: Complex ? ('T','C') : ('T',)), ws in (false,true)
        c=Case(GemmKernel(trans,'N',k),T,m,n;alpha=0.7,beta=-0.3)
        o0=make_operands(c,rng)
        for (name,alg) in (("default",IB.default_algorithm(IB.gemm!,T)),("fast",IB.Fast()))
            o=merge(o0,(;ws=Vector{UInt8}(undef,IB.gemm_workspace_size(T,m,n,k,alg))))
            run=ws ? ()->IB.gemm!(trans,'N',c.alpha,o.A,o.B,c.beta,o.y,o.ws,alg) :
                     ()->IB.gemm!(trans,'N',c.alpha,o.A,o.B,c.beta,o.y,alg)
            push!(list,public_trial(c,o,name,alg,run;workspace=ws))
        end
    end
    return list
end
function changed_trsm(T; shapes=((384,32),(512,31),(512,32),(769,64)))
    list=[]; rng=Xoshiro(605)
    for (n,r) in shapes, side in ('L','R'), u in ('L','U'), trans in ('N','T')
        m,k=side=='L' ? (n,r) : (r,n)
        c=Case(TrsmKernel(side,u,trans,'N'),T,m,k;alpha=0.7)
        o0=make_operands(c,rng)
        for (name,alg) in (("default",IB.default_algorithm(IB.trsm!,T)),("fast",IB.Fast()))
            o=merge(o0,(;ws=Vector{UInt8}(undef,IB.trsm_workspace_size(T,side,m,k,alg))))
            run=()->IB.trsm!(side,u,trans,'N',c.alpha,o.A,o.B,o.ws,alg)
            push!(list,public_trial(c,o,name,alg,run))
        end
    end
    return list
end
function changed_lu(T; shapes=((31,31),(64,64),(65,65),(127,127),(128,128),(129,129),(257,64)))
    list=[]; rng=Xoshiro(606)
    for (m,n) in shapes
        c=Case(GetrfKernel(),T,m,n); o0=make_operands(c,rng)
        for (name,alg) in (("default",IB.default_algorithm(IB.getrf!,T)),("fast",IB.Fast()))
            o=merge(o0,(;ws=Vector{UInt8}(undef,IB.getrf_workspace_size(T,m,n,alg))))
            run=()->begin
                A,p,info=IB.getrf!(o.A,o.ipiv,o.ws,alg)
                info==0 || error("singular LU input")
                (A,p)
            end
            push!(list,public_trial(c,o,name,alg,run))
        end
    end
    return list
end
function changed_potri(T; sizes=(31,65,127,257))
    list=[]; rng=Xoshiro(607)
    for n in sizes, u in ('L','U')
        c=Case(PotriKernel(u),T,n,n); o0=make_operands(c,rng)
        for (name,alg) in (("default",IB.default_algorithm(IB.potri!,T)),("fast",IB.Fast()))
            o=merge(o0,(;ws=Vector{UInt8}(undef,IB.potri_workspace_size(T,n,alg))))
            run=()->begin
                A,info=IB.potri!(u,o.A,o.ws,alg)
                info==0 || error("singular Cholesky factor")
                A
            end
            push!(list,public_trial(c,o,name,alg,run))
        end
    end
    return list
end
function changed_qr(T; shapes=((255,32),(511,32),(512,32),(769,32),(1024,96)))
    list=[]; rng=Xoshiro(608)
    for (m,n) in shapes, ws in (false,true)
        c=Case(GeqrfKernel(),T,m,n); o0=make_operands(c,rng)
        # Compare the same outer QR algorithm to isolate panel peeling.
        base=ws ? IB.fast_qr(T,IB.Fast(),m,n) : IB.vectorized_geqrf(T)
        for (name,alg) in (("unpeeled",base),("fast",IB.Fast()))
            o=merge(o0,(;ws=Vector{UInt8}(undef,IB.geqrf_workspace_size(T,m,n,alg))))
            run=ws ? ()->IB.geqrf!(o.A,o.tau,o.ws,alg) : ()->IB.geqrf!(o.A,o.tau,alg)
            push!(list,public_trial(c,o,name,alg,run;workspace=ws))
        end
    end
    return list
end
const CHANGED_BUILDERS=Dict("symv"=>changed_symv,"triangular"=>changed_triangular,
    "batch"=>changed_batch,"gemm"=>changed_gemm,"trsm"=>changed_trsm,
    "lu"=>changed_lu,"potri"=>changed_potri,"qr"=>changed_qr)
const CHANGED_SEEDS=Dict("symv"=>601,"triangular"=>602,"batch"=>603,"gemm"=>604,
    "trsm"=>605,"lu"=>606,"potri"=>607,"qr"=>608)
abspath(PROGRAM_FILE)==@__FILE__() &&
    level2_study_main(ARGS;builders=CHANGED_BUILDERS,seeds=CHANGED_SEEDS,prefix="fast-changes")
