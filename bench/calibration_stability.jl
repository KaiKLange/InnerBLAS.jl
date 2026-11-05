# Back-to-back full calibrations with reused storage and no candidate tuning.
# julia -t2 --project=bench bench/calibration_stability.jl
include("harness.jl")

function calibration_stability_main()
    check_measurement_settings()
    isempty(cache_levels()) && error("cache discovery failed")
    source=measurement_source_state()
    BLAS.set_num_threads(1)
    callers=collect(1:Threads.nthreads())
    buffers=calibration_buffers(;callers=maximum(callers))
    println("Calibration before");flush(stdout)
    before=calibrate(;callers,buffers)
    println("Calibration after");flush(stdout)
    after=calibrate(;callers,buffers)
    drift=calibration_drift(before,after)
    changed=git_state()!=source
    header=record_header(;suite="calibration-stability",backend="none",backend_version="",
        backend_config="back-to-back reused buffers",callers=maximum(callers),
        t_min=before["t_min"],input_seed=0,order_seed=0,calibration_before=before,
        source_state=source,extra=Dict("calibration_after"=>after,"calibration_drift"=>drift,
            "source_changed"=>changed,"complete"=>!changed,"disturbed"=>changed || drift>0.05))
    path=record_path("calibration-stability","none",maximum(callers),header["run_id"])
    write_record(path,header,Dict{String,Any}[])
    println("drift: ",drift," record: ",path)
    changed && error("source changed during calibration")
    return header
end
abspath(PROGRAM_FILE)==@__FILE__() && calibration_stability_main()
