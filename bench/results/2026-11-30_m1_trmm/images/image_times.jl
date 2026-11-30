# Warm runtime on the actual precompiled binary, including unchanged flag forms.
include(joinpath(pwd(), "bench", "matrix_callers.jl"))

function run_image(cache, callers, seed, path)
    @assert realpath(Base.pkgorigins[Base.PkgId(IB)].cachepath) == realpath(cache)
    check_measurement_settings()
    @assert image_threads() == 1 && image_target() == Sys.CPU_NAME == "apple-m1"
    @assert callers == Threads.nthreads()
    BLAS.set_num_threads(1)
    b = FocusVariant("fast", IB.Fast(), true)
    cases = [(Case(TrmmKernel('L', 'L', 'N', diag), Float32, m, n; alpha=0.7),layout)
             for (m,n) in ((65,7),(96,33),(127,95),(128,128),(129,131),(256,256),(512,512))
             for layout in ("dense","padded") for diag in ('N','U')]
    for (side,uplo,trans) in (('L','U','N'),('L','L','T'),('R','L','N'))
        push!(cases, (Case(TrmmKernel(side,uplo,trans,'N'),Float32,128,128; alpha=0.7),"dense"))
    end
    function arm(index)
        c,layout = cases[index]
        make() = caller_operands(b,c,index,layout,seed)
        t = time_rounds(b,c,make,callers; rounds=12)
        check = check_results(b,c,make(),t.results)
        @assert check.passed && !t.allocated
        return merge(case_fields(c),check_fields(check),Dict("seconds"=>t.slowest_median,
                     "layout"=>layout,"allocated"=>t.allocated,"batch"=>t.batch))
    end
    foreach(arm,eachindex(cases))
    GC.gc()
    buffers = calibration_buffers(;callers)
    before = calibrate(; callers=[callers],buffers)
    rows = Dict{String,Any}[]
    rng = StableRNG(2seed+1)
    for pass in 1:3, idx in shuffle(rng,collect(eachindex(cases)))
        push!(rows,merge(arm(idx),Dict("case"=>idx,"pass"=>pass)))
    end
    after = calibrate(; callers=[callers],buffers)
    drift = calibration_drift(before,after)
    open(path,"w") do io
        TOML.print(io,Dict("rows"=>rows,"seed"=>seed,"callers"=>callers,"image_threads"=>1,
            "cpu"=>Sys.CPU_NAME,"calibration_before"=>before,"calibration_after"=>after,
            "drift"=>drift,"t_min"=>before["t_min"]);sorted=true)
    end
end
run_image(ARGS[1],parse(Int,ARGS[2]),parse(Int,ARGS[3]),ARGS[4])
