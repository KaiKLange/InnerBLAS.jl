# Public-entry, adjacent paired measurements with independent input/order seeds.
# julia --project=bench bench/audit_followup.jl routes|batch|symv|trsm TYPE [input_seed] [order_seed] [seconds] [dots_max]
#   [--profile=neon]: the profile of the trsm candidate, by default the host's register file
include("fast_selections.jl")

function audit_matrix(A, step, padding=0)
    step == 1 && padding == 0 && return copy(A)
    parent = zeros(eltype(A), step * size(A, 1) + padding, size(A, 2))
    out = view(parent, 1:step:step*size(A, 1), :)
    copyto!(out, A)
    return out
end

function audit_vector(x, step)
    parent = zeros(eltype(x), step * length(x))
    out = view(parent, 1:step:length(parent))
    copyto!(out, x)
    return out
end

function audit_gemm_trial(c::C,o::O,name,alg::G,trans) where {C,O,G}
    run=()->IB.gemm!(trans,'N',c.alpha,o.A,o.B,c.beta,o.y,o.ws,alg)
    return public_trial(c,o,name,alg,run)
end
function audit_trsm_trial(c::C,o::O,name,alg::G,trans) where {C,O,G}
    run=()->IB.trsm!('R','U',trans,'N',c.alpha,o.A,o.B,o.ws,alg)
    return public_trial(c,o,name,alg,run)
end

function audit_routes(T; seed=811, shapes=((7,5,256), (16,17,513), (31,32,1024)),
                      layouts=((1,1,0), (2,1,0), (1,2,0), (4,4,3)),
                      policy=IB.Fast(gemm_dots_max=0))
    pairs = []; rng = Xoshiro(seed)
    for (m,n,k) in shapes, (sa,sb,pad) in layouts,
        trans in (T <: Complex ? ('T','C') : ('T',))
        c = Case(GemmKernel(trans,'N',k), T, m,n; alpha=0.7,beta=-0.3)
        base = make_operands(c,rng)
        o = merge(base, (; A=audit_matrix(base.A,sa,pad), B=audit_matrix(base.B,sb,pad)))
        trials = []
        for (name,alg) in (("portable-fast",IB.Fast()), ("explicit-fast",policy))
            t = audit_gemm_trial(c,o,name,alg,trans)
            merge!(t.fields, Dict("a_strides"=>collect(strides(o.A)),
                "b_strides"=>collect(strides(o.B)), "input_seed"=>seed))
            push!(trials,t)
        end
        push!(pairs,(; label="gemm-$T-$m-$n-$k-$trans-$sa-$sb-$pad",trials))
    end
    return pairs
end

function audit_symv(T; seed=812, sizes=(31,128,513), strides=(1,2))
    pairs=[]; rng=Xoshiro(seed)
    for n in sizes, uplo in ('L','U'), beta in (0.0,-0.3), ws in (false,true), step in strides
        herm = T <: Complex
        c=Case(SymvKernel(herm,uplo),T,n,n;alpha=0.7,beta)
        base=make_operands(c,rng)
        y=audit_vector(base.y,step)
        o=merge(base,(; A=audit_matrix(base.A,1,3),x=audit_vector(base.x,step),y,y0=copy(y)))
        f=herm ? IB.hemv! : IB.symv!
        trials=[]
        for (name,alg) in (("default",IB.default_algorithm(f,T)),("fast",IB.Fast()))
            run=ws ? ()->f(uplo,c.alpha,o.A,o.x,c.beta,o.y,o.ws,alg) :
                     ()->f(uplo,c.alpha,o.A,o.x,c.beta,o.y,alg)
            t=public_trial(c,o,name,alg,run;workspace=ws)
            merge!(t.fields,Dict("x_stride"=>step,"y_stride"=>step,"input_seed"=>seed,
                "fast_fusion_eligible"=>step==1 && (beta==0 || ws)))
            push!(trials,t)
        end
        push!(pairs,(;label="symv-$T-$n-$uplo-$beta-$ws-$step",trials))
    end
    return pairs
end

function audit_trsm(T; seed=813, orders=(255,513), widths=(7,16,48), strides=(1,2),
                    file::Symbol=:neon)
    pairs=[]; rng=Xoshiro(seed)
    portable=IB.gemm_profile(T,:default).trsm
    candidate=IB.gemm_profile(T,file).trsm
    for n in orders, m in widths, step in strides, trans in (T <: Complex ? ('N','C') : ('N','T'))
        c=Case(TrsmKernel('R','U',trans,'N'),T,m,n;alpha=0.75)
        base=make_operands(c,rng)
        A=audit_matrix(base.A,step,3)
        bytes=max(IB.trsm_workspace_size(T,'R',m,n,portable),IB.trsm_workspace_size(T,'R',m,n,candidate))
        o=merge(base,(;A,ws=Vector{UInt8}(undef,bytes)))
        trials=[]
        for (name,alg) in (("default",portable), (string(file),candidate))
            t=audit_trsm_trial(c,o,name,alg,trans)
            t.fields["required_workspace_bytes"]=IB.trsm_workspace_size(T,'R',m,n,alg)
            t.fields["input_seed"]=seed
            push!(trials,t)
        end
        push!(pairs,(;label="trsm-$T-$n-$m-$trans-$step",trials))
    end
    return pairs
end

function audit_batches(T; seed=814)
    pairs = []
    for m in (63,64,65), k in (63,129), b in (4,8), workspace in (false,true)
        label = "batch-$T-$m-$k-$b-$workspace"
        push!(pairs, selection_pair(label,T,m,b,k,'T',IB.Fast(gemv_batch_rows=65);
                                    batch=true,workspace,seed))
    end
    return pairs
end

function audit_followup_main(args)
    file, args = profile_option(args)
    length(args)>=2 || error("expected routes|batch|symv|trsm and a BLAS element type")
    builders=Dict("routes"=>audit_routes,"batch"=>audit_batches,"symv"=>audit_symv,"trsm"=>audit_trsm)
    types=Dict("Float32"=>Float32,"Float64"=>Float64,"ComplexF32"=>ComplexF32,"ComplexF64"=>ComplexF64)
    part,name=args[1:2]
    haskey(builders,part) && haskey(types,name) || error("unknown study or element type")
    seed=length(args)>=3 ? parse(Int,args[3]) : 811
    order=length(args)>=4 ? args[4] : "821"
    seconds=length(args)>=5 ? args[5] : "0.003"
    isempty(cache_levels()) && error("cache discovery failed; run where OS metadata is available")
    pairs = if part == "routes" && length(args) >= 6
        audit_routes(types[name]; seed, policy=IB.Fast(gemm_dots_max=parse(Int,args[6])))
    elseif part == "trsm"
        audit_trsm(types[name]; seed, file)
    else
        builders[part](types[name]; seed)
    end
    return fast_selections_main([seconds,"30",order];pairs,suite="audit-$part-$name",input_seed=seed)
end
abspath(PROGRAM_FILE)==@__FILE__() && audit_followup_main(ARGS)
