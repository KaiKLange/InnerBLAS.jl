# Qualitative phase attribution, separate from calibrated throughput timing.
# julia --project=bench bench/trsm_phase_profile.jl Float64 output.txt
include("audit_followup.jl")
using Profile

function sample_solve(t, seconds)
    reset,run=t.reset,t.f
    until=time_ns()+round(Int,seconds*1e9)
    while time_ns()<until
        reset();trial_call(run)
    end
    return nothing
end

function trsm_phase_profile_main(args)
    length(args)==2 || error("expected Float64|ComplexF64 and output path")
    T=Dict("Float64"=>Float64,"ComplexF64"=>ComplexF64)[args[1]]
    check_measurement_settings();BLAS.set_num_threads(1)
    source=measurement_source_state()
    pairs=audit_trsm(T;orders=(513,),widths=(7,48),strides=(1,))
    open(args[2],"w") do io
        println(io,"Source: ",source," Julia: ",VERSION," CPU: ",Sys.CPU_NAME)
        println(io,"Inclusive CPU samples; overlapping frames are not additive phase times.")
        println(io,"Each iteration restores B; restoration and loop overhead are included.")
        for p in pairs,t in p.trials
            @assert t.check()["check_passed"]
            @assert trial_allocated(t)==0
            sample_solve(t,0.01)
            Profile.clear()
            Profile.@profile sample_solve(t,0.5)
            println(io,"\n",p.label," ",t.fields["variant"])
            Profile.print(io;format=:flat,sortedby=:count,mincount=2,C=false)
            flush(io)
        end
    end
    git_state()==source || error("source changed during sampling")
end
abspath(PROGRAM_FILE)==@__FILE__() && trsm_phase_profile_main(ARGS)
