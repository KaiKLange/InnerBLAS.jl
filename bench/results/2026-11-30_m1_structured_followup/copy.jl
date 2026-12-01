# Run from the repository root. Keep this file with the records it generated.
include(joinpath(pwd(), "bench", "level1_study.jl"))
using SHA

function copied_triangular!(kernel, uplo, flag, A, x, ws)
    T = eltype(x)
    n = length(x)
    IB.check_workspace(nameof(kernel), ws, IB.trsv_workspace_size(T, n, IB.Fast()))
    GC.@preserve ws begin
        offset = IB.aligned_offset(UInt(pointer(ws)), 64)
        tmp = view(IB.workspace_matrix(T, ws, offset, n, 1), :, 1)
        copyto!(tmp, x)
        kernel(uplo, flag, 'N', A, tmp, IB.Fast())
        copyto!(x, tmp)
    end
    return x
end

function triangular_cases(T)
    seed = parse(Int,ARGS[3])
    rng = Xoshiro(seed)
    cases = []
    for uplo in ('U','L'), n in (47, 95, 193, 511), stride in (2, 5)
        A = randn(rng, T, n, n) ./ (4096n)
        A[diagind(A)] .= one(T)
        x0 = ldexp(one(real(T)),parse(Int,ARGS[5])) .* randn(rng, T, n)
        parent_x = zeros(T, stride*n)
        x = view(parent_x, 1:stride:stride*n)
        ws = zeros(UInt8, IB.trsv_workspace_size(T, n, IB.Fast()))
        for kernel in (IB.trmv!, IB.trsv!), flag in (T <: Complex ? ('T','C') : ('T',))
            expected = copy(x0)
            reference = kernel === IB.trmv! ? BLAS.trmv! : BLAS.trsv!
            reference(uplo, flag, 'N', A, expected)
            reset = () -> copyto!(x, x0)
            for (name, run) in (("fast", () -> kernel(uplo, flag, 'N', A, x, ws, IB.Fast())),
                                ("aligned-copy", () -> copied_triangular!(kernel, uplo, flag, A, x, ws)))
                valid = function ()
                    reset()
                    run()
                    @assert norm(x - expected, Inf) <= 8n * eps(real(T)) * norm(x0, Inf)
                    @assert all(iszero(parent_x[i]) for i in eachindex(parent_x) if (i-1)%stride != 0)
                end
                push!(cases, (; name, run, reset, valid, n, kernel=string(nameof(kernel)), stride, flag=string(uplo,flag,"-e",ARGS[5])))
            end
        end
    end
    return cases
end

function plan_main(part, type_name, seed)
    T = Dict(string(t)=>t for t in (Float32,Float64,ComplexF32,ComplexF64))[type_name]
    BLAS.set_num_threads(1)
    occursin("openblas", lowercase(string(BLAS.get_config()))) || error("OpenBLAS required")
    check_measurement_settings()
    source = measurement_source_state()
    @assert !source.dirty && image_target()==Sys.CPU_NAME=="apple-m1" && image_threads()==1
    cases = triangular_cases(T)
    for c in cases
        c.valid()
        @assert study_time(c.run, c.reset; seconds=0.0001).allocated_bytes == 0
    end
    buffers = calibration_buffers(; callers=1)
    calibrate(; callers=[1], buffers)
    GC.gc()
    before = calibrate(; callers=[1], buffers)
    rng = Xoshiro(seed+19)
    rows = Dict{String,Any}[]
    for pass in 1:3, i in shuffle(rng, eachindex(cases))
        c = cases[i]
        result = study_time(c.run, c.reset; seconds=0.004)
        @assert result.allocated_bytes == 0
        row = Dict{String,Any}(string(k)=>v for (k,v) in pairs(result))
        merge!(row, Dict("eltype"=>type_name,"pass"=>pass,"kernel"=>c.kernel,"n"=>c.n,
                         "stride"=>c.stride,"trans"=>c.flag,"variant"=>c.name,
                         "check_passed"=>true,"allocated"=>false))
        push!(rows, row)
    end
    after = calibrate(; callers=[1], buffers)
    drift = calibration_drift(before, after)
    changed = git_state() != source
    suite = "m1-heldout-$part-$type_name-$(ARGS[4])-$(ARGS[5])"
    header = record_header(; suite, backend="study",backend_version=string(pkgversion(IB)),
        backend_config=string(BLAS.get_config()),callers=1,t_min=before["t_min"],
        input_seed=seed, order_seed=seed+19, calibration_before=before, calibration_after=after,
        source_state=source,extra=Dict("script_sha256"=>bytes2hex(sha256(read(@__FILE__))),
        "complete"=>true,"source_changed"=>changed,"disturbed"=>changed || drift>0.05,
        "quick"=>false,"calibration_drift"=>drift))
    path = ARGS[6]
    write_record(path, header, rows)
    println("Record: $path drift=$drift")
end
plan_main(ARGS[1], ARGS[2], parse(Int, ARGS[3]))
