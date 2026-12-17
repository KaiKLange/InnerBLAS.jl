# Calibrated Level 2 experiments. One part and element type per process.
# julia -t1 --project=bench bench/level2_study.jl gemv Float64
include("harness.jl")
const IB = InnerBLAS
include("alignment_inputs.jl")
include("level2_prototypes.jl")

# A conservative classical validation envelope for experimental associations.
# At most eight roundings per term plus scaling, tails and final combination.
# Public algorithms still retain their own tighter accuracy queries.
struct StudyBound <: Backend end
function depth_weight(::StudyBound, op::Symbol, ::Type{T}, alpha, dims::Integer...;
                      β=0) where {T}
    d = 8 * max(1, sum(dims)) + 16
    return (d, Float64(d) * (1 + abs(alpha)), true)
end

function trial(c, o, name, f; reset=()->restore!(c, o), extra=Dict{String,Any}(),
               backend=StudyBound())
    fields = merge(case_fields(c), Dict{String,Any}("variant"=>name), extra)
    check = () -> begin
        reset()
        result = snapshot(f())
        r = check_results(backend, c, o, [result])
        @assert r.passed "$(fields): numerical check failed, ratio=$(r.ratio)"
        return check_fields(r)
    end
    return (; fields, f, reset, check)
end

function gemv_trials(T; shapes=((31,7), (128,32), (512,16), (2048,64)))
    list = []
    rng = Xoshiro(501)
    for (inner, outputs) in shapes, trans in (T <: Complex ? ('T','C') : ('T',)), sy in (1,2)
        c = Case(GemvKernel(trans), T, outputs, inner; alpha=0.7, beta=-0.3)
        o0 = make_operands(c, rng)
        y = strided_vector(rng,T,outputs,sy,0)
        o = merge(o0,(;y,y0=copy(y)))
        ex = Dict{String,Any}("y_stride"=>sy,"x_stride"=>1)
        for (name, alg) in (("default",IB.default_algorithm(IB.gemv!,T)),
                            ("fast",IB.Fast()),
                            ("columns2",IB.Vectorized{IB.default_width(T),2}()),
                            ("columns8",IB.Vectorized{IB.default_width(T),8}()))
            f = ()->IB.gemv!(trans,c.alpha,o.A,o.x,c.beta,o.y,alg)
            push!(list,trial(c,o,name,f;extra=merge(ex,Dict("algorithm"=>string(alg)))))
        end
        for u in (2,4)
            alg=IB.Vectorized{IB.default_width(T),u}()
            f=()->dot_columns!(trans,c.alpha,o.A,o.x,c.beta,o.y,alg)
            push!(list,trial(c,o,"dot-accumulators$u",f;extra=merge(ex,Dict("algorithm"=>string(alg)))))
        end
    end
    return list
end

function symv_trials(T; sizes=(31,128,512))
    list=[]; rng=Xoshiro(502)
    for n in sizes, uplo in ('U','L'), herm in (T <: Complex ? (false,true) : (false,)), beta in (0.0,-0.3)
        c=Case(SymvKernel(herm,uplo),T,n,n;alpha=0.7,beta)
        o=make_operands(c,rng)
        f=herm ? IB.hemv! : IB.symv!
        default = IB.default_algorithm(f,T)
        for workspace in (false,true)
            name = workspace ? "default-workspace" : "default-no-workspace"
            run = workspace ? ()->f(uplo,c.alpha,o.A,o.x,c.beta,o.y,o.ws,default) :
                              ()->f(uplo,c.alpha,o.A,o.x,c.beta,o.y,default)
            push!(list,trial(c,o,name,run;extra=Dict("algorithm"=>string(default),"workspace"=>workspace)))
        end
        for w in unique((2,4,8,IB.default_width(T))), workspace in (false,true)
            alg=IB.Vectorized{w,4}()
            name="width$w-"*(workspace ? "workspace" : "no-workspace")
            run=workspace ? ()->f(uplo,c.alpha,o.A,o.x,c.beta,o.y,o.ws,alg) :
                            ()->f(uplo,c.alpha,o.A,o.x,c.beta,o.y,alg)
            push!(list,trial(c,o,name,run;extra=Dict("algorithm"=>string(alg),"workspace"=>workspace)))
        end
        for w in (2,4)
            width = Val(w)
            run=()->lane_symv!(uplo,herm,c.alpha,o.A,o.x,c.beta,o.y,width)
            push!(list,trial(c,o,"lane-reduction$w",run;extra=Dict("workspace"=>false)))
        end
    end
    return list
end

function rank_trials(T; sizes=(31,128,512))
    list=[]; rng=Xoshiro(503)
    for n in sizes, uplo in ('U','L'), herm in (T <: Complex ? (false,true) : (false,))
        alpha=T <: Complex ? T(0.7-0.2im) : T(0.7)
        c=Case(Syr2Kernel(herm,uplo),T,n,n;alpha)
        o=make_operands(c,rng); f=herm ? IB.her2! : IB.syr2!
        alg=IB.default_algorithm(f,T)
        push!(list,trial(c,o,"default",()->f(uplo,c.alpha,o.x,o.y,o.A)))
        push!(list,trial(c,o,"fused",()->fused_rank2!(uplo,herm,c.alpha,o.x,o.y,o.A,alg)))
    end
    for (m,n) in ((31,7),(128,32),(1024,16)), conjugate in (T <: Complex ? (false,true) : (false,)), layout in ("dense","strided-y","generic-y")
        c=Case(GerKernel(conjugate),T,m,n;alpha=0.7)
        base=make_operands(c,rng)
        yy=strided_vector(rng,T,n,layout=="strided-y" ? 2 : 1,0)
        y=layout=="generic-y" ? StudyVector(yy) : yy
        o=merge(base,(;y))
        f=conjugate ? IB.gerc! : IB.ger!
        push!(list,trial(c,o,"default",()->f(c.alpha,o.x,o.y,o.A);extra=Dict("layout"=>layout)))
        # Copying outside the timed call isolates dispatch cost; this is not
        # a recommendation to allocate a copy at each public call.
        copy_y=copy(y)
        push!(list,trial(c,o,"prepared-contiguous-y",()->f(c.alpha,o.x,copy_y,o.A);extra=Dict("layout"=>layout)))
    end
    return list
end

function batch_trials(T; shapes=((31,17),(128,64),(512,128)), batches=(2,8,32))
    list=[]; rng=Xoshiro(504)
    for (m,k) in shapes, b in batches, trans in (T <: Complex ? ('N','T','C') : ('N','T'))
        c=Case(GemmKernel(trans,'N',k),T,m,b;alpha=0.7,beta=-0.3)
        o=make_operands(c,rng)
        gw=Vector{UInt8}(undef,IB.gemv_workspace_size(T,m,k))
        ex=Dict{String,Any}("batch_columns"=>b,"gemm_workspace_bytes"=>length(o.ws),"gemv_workspace_bytes"=>length(gw))
        push!(list,trial(c,o,"gemv-batch",()->IB.gemv_batch!(trans,c.alpha,o.A,o.B,c.beta,o.y,gw);extra=ex))
        push!(list,trial(c,o,"gemm",()->IB.gemm!(trans,'N',c.alpha,o.A,o.B,c.beta,o.y,o.ws);extra=ex))
        push!(list,trial(c,o,"gemm-fast",()->IB.gemm!(trans,'N',c.alpha,o.A,o.B,c.beta,o.y,o.ws,IB.Fast());extra=ex))
    end
    return list
end

# The reshaped view retains ownership of its aligned parent (no unsafe_wrap).
function aligned_matrix(rng,T,m,n,off)
    e=64÷sizeof(T); ld=e*cld(m+e,e)
    storage=placed(rng,T,ld*n,0)
    return view(reshape(storage,ld,n),off+1:off+m,:)
end
function peeling_trials(T; sizes=(64,256,1024))
    list=[]; rng=Xoshiro(505)
    trans=T <: Complex ? 'C' : 'T'
    for n in sizes, offset in unique([0;offsets(T)])
        for outputs in (4,32)
            c=Case(GemvKernel(trans),T,outputs,n;alpha=0.7,beta=-0.3)
            A=aligned_matrix(rng,T,n,outputs,offset)
            x=placed(rng,T,n,offset); y=randn(rng,T,outputs)
            o=(;A,x,y,y0=copy(y))
            for (name,alg) in (("default",IB.default_algorithm(IB.gemv!,T)),("fast",IB.Fast()))
                push!(list,trial(c,o,name,()->IB.gemv!(trans,c.alpha,A,x,c.beta,y,alg);extra=Dict("alignment_offset"=>offset)))
            end
        end
        for uplo in ('U','L'), diag in ('N','U')
            c=Case(TriangularVectorKernel(false,uplo,trans,diag),T,n,n)
            A=aligned_matrix(rng,T,n,n,offset); A ./=max(n,1)
            for j in 1:n
                A[j,j]=diag=='U' ? T(NaN) : T(2)
            end
            y=placed(rng,T,n,offset); o=(;A,y,y0=copy(y))
            for (name,alg) in (("default",IB.default_algorithm(IB.trmv!,T)),("fast",IB.Fast()))
                push!(list,trial(c,o,name,()->IB.trmv!(uplo,trans,diag,A,y,alg);extra=Dict("alignment_offset"=>offset)))
            end
        end
    end
    return list
end

# Each timed sample makes exactly one call on restored operands. In-place
# solves and products never repeatedly consume an earlier sample's output.
@noinline trial_call(f::F) where {F}=f()
function trial_time(c;seconds=0.01)
    reset,run=c.reset,c.f
    setup=()->(reset();nothing)
    f=_->trial_call(run)
    bench=Chairmarks.benchmark(nothing,setup,f,nothing;evals=1,seconds)
    return timing_fields(summarize(bench,"restore",1))
end
function trial_allocated(c)
    reset,run=c.reset,c.f
    reset(); trial_call(run); reset()
    return @allocated trial_call(run)
end
function level2_study_main(args;
        builders=Dict("gemv"=>gemv_trials,"symv"=>symv_trials,"rank"=>rank_trials,
                      "batch"=>batch_trials,"peeling"=>peeling_trials),
        seeds=Dict("gemv"=>501,"symv"=>502,"rank"=>503,"batch"=>504,"peeling"=>505),
        prefix="level2")
    part=isempty(args) ? "gemv" : args[1]
    name=length(args)>1 ? args[2] : "Float64"
    T=Dict("Float32"=>Float32,"Float64"=>Float64,"ComplexF32"=>ComplexF32,"ComplexF64"=>ComplexF64)[name]
    seconds=length(args)>2 ? parse(Float64,args[3]) : 0.01
    isfinite(seconds) && seconds>0 || error("seconds must be positive and finite")
    haskey(builders,part) || error("unknown study part $part")
    check_measurement_settings(); BLAS.set_num_threads(1)
    source=measurement_source_state(); list=builders[part](T)
    println("Validate and compile $(length(list)) variants");flush(stdout)
    start=time_ns()
    for c in list
        if prefix == "level2"
            # Compare widths at fixed workspace and batch methods at fixed column count.
            base = if part == "symv"
                c.fields["workspace"] ? "default-workspace" : "default-no-workspace"
            elseif part == "batch"
                "gemv-batch"
            else
                "default"
            end
            c.fields["baseline"] = base
            c.fields["pair"] = base
        end
        c.reset(); first=@timed trial_call(c.f)
        c.fields["first_call_seconds"]=first.time
        c.fields["first_call_compile_seconds"]=first.compile_time
        merge!(c.fields,c.check())
        @assert trial_allocated(c)==0 "$(c.fields): allocated"
        trial_time(c;seconds=0.0001)
    end
    prep=(time_ns()-start)/1e9
    GC.gc()
    buffers=calibration_buffers(;callers=1)
    println("Full calibration before study");flush(stdout)
    before=calibrate(;callers=[1],buffers)
    suite="$prefix-$part-$name"
    header=record_header(;suite,backend="innerblas",backend_version=string(pkgversion(IB)),backend_config="explicit study variants",callers=1,t_min=before["t_min"],input_seed=seeds[part],order_seed=506,calibration_before=before,source_state=source,extra=Dict("complete"=>false,"disturbed"=>true,"prewarmed"=>true,"passes"=>3,"seconds_budget"=>seconds,"preparation_seconds"=>prep,"eltype"=>name,"study_part"=>part,"quick"=>false))
    path=record_path(suite,"innerblas",1,header["run_id"]); rows=Dict{String,Any}[]
    try
        rng=Xoshiro(506)
        for pass in 1:3
            for index in shuffle(rng,collect(eachindex(list)))
                c=list[index]; fields=trial_time(c;seconds)
                @assert !fields["allocated"]
                push!(rows,merge(copy(c.fields),fields,Dict("pass"=>pass,"input_index"=>index)))
            end
            println("Completed pass $pass");flush(stdout)
        end
        println("Full calibration after study");flush(stdout)
        after=calibrate(;callers=[1],buffers);drift=calibration_drift(before,after)
        merge!(header,Dict("calibration_after"=>after,"calibration_drift"=>drift,"source_changed"=>git_state()!=source,"disturbed"=>drift>0.05 || git_state()!=source,"complete"=>true))
    finally
        write_record(path,header,rows)
        println("Record: $path drift=$(get(header,"calibration_drift",Inf))");flush(stdout)
    end
end
abspath(PROGRAM_FILE)==@__FILE__() && level2_study_main(ARGS)
