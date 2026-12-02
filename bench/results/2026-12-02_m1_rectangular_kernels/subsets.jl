# Repeat a small group of solves or products with an identical baseline control.
include("cases.jl")
using TOML

function one_arm(b,s,idx,seed,ncallers,rounds)
    make = () -> operands(b,s,idx,seed)
    t = time_rounds(b,s.case,make,ncallers;rounds)
    @assert !t.allocated
    return t
end

function subset(family,seed,indices)
    callers = Threads.nthreads()
    BLAS.set_num_threads(1)
    check_measurement_settings()
    @assert image_target()==Sys.CPU_NAME=="apple-m1" && BLAS.get_num_threads()==1
    @assert realpath(dirname(dirname(pathof(IB))))==realpath(pwd())
    @assert IB.PRECOMPILE_TYPES==(Float32,Float64,ComplexF32,ComplexF64)
    source=measurement_source_state()
    @assert !source.dirty
    jobs=study_cases(family)
    rng=Xoshiro(seed+first(indices))
    rows=Dict{String,Any}[]
    results=Dict()
    for i in indices
        s=jobs[i]; c=s.case
        idx=family=="gemm" ? cld(i,2) : i
        for (j,b) in enumerate(s.arms)
            o=operands(b,s,idx,seed)
            t=one_arm(b,s,idx,seed,callers,2)
            check=check_results(b,c,o,t.results)
            @assert check.passed && 0<=check.ratio<=1 && check.results==callers
            row=merge(case_fields(c),check_fields(check),Dict("index"=>i,"arm"=>backend_name(b),
                "layout"=>s.layout,"input_index"=>idx,"allocated"=>t.allocated,
                "lda"=>stride(o.A,2),"workspace_bytes"=>length(o.ws),"batch"=>t.batch,
                "times"=>Float64[],"control_times"=>Float64[]))
            family=="gemm" && (row["route"]=gemm_route(b,c,o))
            push!(rows,row)
            results[i,j]=t.results
        end
    end
    cache=Base.pkgorigins[Base.PkgId(IB)].cachepath
    record=Dict{String,Any}("family"=>family,"seed"=>seed,"callers"=>callers,"rows"=>rows,
        "indices"=>collect(indices),"revision"=>source.commit,"source_diff"=>source.diff_hash,
        "target"=>image_target(),"image_threads"=>image_threads(),"julia"=>string(VERSION),
        "image_sha256"=>file_hash(Base.ocachefile_from_cachefile(cache)),
        "script_sha256"=>file_hash(@__FILE__),"cases_sha256"=>file_hash(joinpath(@__DIR__,"cases.jl")))
    buffers=calibration_buffers(;callers)
    cal()=calibrate(;callers=[callers],buffers)
    cal()
    GC.gc()
    record["before_trials"]=[cal() for _ in 1:3]
    # Each case gets eight three-arm passes. A second measurement of the first
    # algorithm estimates how much the timing changes at the same input.
    for pass in 1:8
        for i in shuffle(rng,collect(indices))
            s=jobs[i]; width=length(s.arms)
            idx=family=="gemm" ? cld(i,2) : i
            for arm in shuffle(rng,collect(0:width))
                j=max(arm,1)
                row=rows[(i-first(indices))*width+j]
                t=one_arm(s.arms[j],s,idx,seed,callers,7)
                @assert t.batch==row["batch"] && isequal(t.results,results[i,j])
                push!(row[arm==0 ? "control_times" : "times"],t.slowest_median)
            end
        end
    end
    # Each arm builds private operands outside the clock. Reclaim those
    # temporary fixture arrays at both calibration boundaries.
    GC.gc()
    record["after_trials"]=[cal() for _ in 1:3]
    # sample medians are aggregated and validated independently by the reader
    @assert git_state()==source
    return record
end

family,seed,lo,hi,path=ARGS
result=subset(family,parse(Int,seed),parse(Int,lo):parse(Int,hi))
open(io->TOML.print(io,result),path,"w")
