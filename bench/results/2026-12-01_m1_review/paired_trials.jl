module StudyCalibration
include(joinpath(pwd(), "bench", "harness.jl"))
end

using SHA
function record_trials(make_rows, file, script)
    h = StudyCalibration
    h.check_measurement_settings()
    source = h.git_state()
    @assert !source.dirty
    buffers = h.calibration_buffers(; callers=1)
    before = h.calibrate(; callers=[1], buffers)
    rows = make_rows()
    after = h.calibrate(; callers=[1], buffers)
    @assert h.git_state() == source
    open(file, "w") do io
        TOML.print(io, Dict("revision"=>source.commit, "cpu"=>Sys.CPU_NAME, "julia"=>string(VERSION),
            "image_target"=>h.image_target(), "blas_threads"=>BLAS.get_num_threads(),
            "script_sha256"=>bytes2hex(open(sha256, script)),
            "timing_sha256"=>bytes2hex(open(sha256, @__FILE__)),
            "calibration_before"=>before, "calibration_after"=>after,
            "calibration_drift"=>h.calibration_drift(before,after),
            "rows"=>[Dict(string(k)=>v for (k,v) in pairs(r)) for r in rows]))
    end
end

allocated(f::F, args::A) where {F,A} = @allocated f(args...)
function interval(f::F, args::A, count) where {F,A}
    t = time_ns()
    for _ in 1:count
        f(args...)
    end
    return (time_ns()-t)*1e-9/count
end
function paired_trials(rng, baseline, candidate, args)
    reps = max(1, ceil(Int, 0.002/interval(baseline,args,8)))
    rows, controls = Float64[], Float64[]
    for first in shuffle(rng,repeat([true,false],12))
        if first
            a,b = interval(baseline,args,reps),interval(candidate,args,reps)
        else
            b,a = interval(candidate,args,reps),interval(baseline,args,reps)
        end
        push!(rows,b/a)
        c = interval(baseline,args,reps)
        push!(controls, interval(baseline,args,reps)/c)
    end
    return (; reps, ratios=rows, controls)
end
