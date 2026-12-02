include("cases.jl")
using SHA, TOML

function measure(family, seed, validate_only)
    BLAS.set_num_threads(1)
    check_measurement_settings()
    @assert ENV["VECLIB_MAXIMUM_THREADS"] == "1"
    callers=Threads.nthreads()
    expected_callers=family=="right-four" ? 4 : family in ("right-pad","gemm") ? 2 : 1
    @assert callers==expected_callers && BLAS.get_num_threads()==1
    cache=Base.pkgorigins[Base.PkgId(IB)].cachepath
    @assert image_target()==Sys.CPU_NAME=="apple-m1"
    @assert IB.PRECOMPILE_TYPES==(Float32,Float64,ComplexF32,ComplexF64)
    @assert realpath(dirname(dirname(pathof(IB))))==realpath(pwd())
    source=measurement_source_state()
    jobs=study_cases(family)
    rows=Dict{String,Any}[]
    expected=Dict()
    indices=[Int[] for _ in jobs]
    for (i,s) in enumerate(jobs)
        c=s.case
        # Reuse the input within a shape when only layout changes.
        index = family=="symv" ? cld(i,3) : family=="gemm" ? cld(i,2) : i
        for b in s.arms
            fixture=()->operands(b,s,index,seed)
            o=fixture()
            t=time_rounds(b,c,fixture,callers;rounds=2)
            check=check_results(b,c,o,t.results)
            @assert check.passed && isfinite(check.ratio) && check.ratio <= 1 && !t.allocated (family,i,backend_name(b),check)
            row=merge(case_fields(c),check_fields(check),Dict("arm"=>backend_name(b),
                "index"=>i,"input_index"=>index,"layout"=>s.layout,"allocated"=>t.allocated,
                "lda"=>stride(o.A,2),"first_byte_mod64"=>Int(UInt(pointer(o.A))%64),
                "workspace_bytes"=>(b isa AppleSYMV || b isa LUProbe ? 0 : length(o.ws)),
                "batch"=>t.batch,"times"=>Float64[]))
            family=="gemm" && (row["route"]=gemm_route(b,c,o))
            push!(rows,row)
            push!(indices[i],length(rows))
            expected[i,backend_name(b)]=t.results
        end
        if family=="lu"
            @assert isequal(expected[i,"scalar"],expected[i,"vector"]) && isequal(expected[i,"scalar"],expected[i,"fast"])
        elseif family=="symv"
            @assert isequal(expected[i,"fast"],expected[i,"rows"])
        end
    end
    record=Dict{String,Any}("family"=>family,"seed"=>seed,"callers"=>callers,
        "image_sha256"=>file_hash(Base.ocachefile_from_cachefile(cache)), "julia"=>string(VERSION),
        "target"=>image_target(),"revision"=>source.commit,"source_diff"=>source.diff_hash,
        "script_sha256"=>file_hash(@__FILE__),"cases_sha256"=>file_hash(joinpath(@__DIR__,"cases.jl")),
        "validate_only"=>validate_only,"rows"=>rows)
    if family=="symv"
        record["accelerate_threads"]=Dict(string(u)=>apple_thread_probe(u) for u in ('U','L'))
    end
    if !validate_only
        @assert !source.dirty
        rng=Xoshiro(seed+61)
        buffers=calibration_buffers(;callers)
        calibrate(;callers=[callers],buffers)
        GC.gc()
        record["image_threads"]=image_threads()
        record["before"]=calibrate(;callers=[callers],buffers)
        record["timer_floor_s"]=Machine(record["before"]).t_min
        # Pair entire public calls within a pass. Reverse arm order on the
        # second pass of each pair to balance their positions.
        orders=[collect(eachindex(s.arms)) for s in jobs]
        for pass in 1:8
            for i in shuffle(rng,collect(eachindex(jobs)))
                s=jobs[i]; c=s.case
                isodd(pass) ? shuffle!(rng,orders[i]) : reverse!(orders[i])
                for j in orders[i]
                    b=s.arms[j]; row=rows[indices[i][j]]
                    fixture=()->operands(b,s,row["input_index"],seed)
                    t=time_rounds(b,c,fixture,callers;rounds=7)
                    @assert t.batch==row["batch"] && !t.allocated && isequal(t.results,expected[i,backend_name(b)]) (i,j,pass)
                    push!(row["times"],t.slowest_median)
                end
            end
        end
        record["after"]=calibrate(;callers=[callers],buffers)
        record["calibration_drift"]=calibration_drift(record["before"],record["after"])
    end
    @assert git_state()==source
    return record
end

record=measure(ARGS[1],parse(Int,ARGS[2]),ARGS[3]=="check")
open(io->TOML.print(io,record),ARGS[4],"w")
