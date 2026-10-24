# Focused single-caller comparison. Run with --project=bench, normal bounds
# checks, JULIA_IMAGE_THREADS=1 and one Julia thread. Uses the full calibration
# and numerical/allocation checks of run.jl. No kernel parameters are changed.
include("run.jl")

function focus_cases()
    list = Case[]
    for T in (Float64, ComplexF64)
        for n in (32, 128, 512), (ta, tb) in (('N', 'N'), ('T', 'N'), ('N', 'T'), ('T', 'T'))
            push!(list, Case(GemmKernel(ta, tb, n), T, n, n; beta=0.5))
        end
        for (m, n, k) in ((8, 8, 2048), (32, 32, 2048))
            push!(list, Case(GemmKernel('N', 'N', k), T, m, n; beta=0.5))
        end
        for n in (128, 512)
            for trans in ('N', 'T')
                push!(list, Case(GemvKernel(trans), T, n, n; beta=0.5))
            end
            for uplo in ('L', 'U')
                push!(list, Case(SymvKernel(T <: Complex, uplo), T, n, n; beta=0.5))
                push!(list, Case(PotrfKernel(uplo), T, n, n))
            end
            push!(list, Case(GeqrfKernel(), T, n, n))
            push!(list, Case(SyrkKernel(T <: Complex, 'L', 'N', n), T, n, n; beta=0.5))
            for trans in ('N', 'T')
                push!(list, Case(TrmmKernel('L', 'L', trans, 'N'), T, n, n))
            end
        end
    end
    return list
end

function focus_main()
    check_measurement_settings()
    BLAS.set_num_threads(1)
    source = measurement_source_state()
    opts = merge(DEFAULTS, Dict("seconds" => 0.08))
    list = focus_cases()
    rows = Dict{String,Any}[]
    buffers = calibration_buffers(; callers=1)
    println("Full calibration before measurements"); flush(stdout)
    before = calibrate(; callers=[1], buffers)
    machine = Machine(before)
    prepare_backend!(OpenBLASBackend(), machine.peak["Float64"][1])
    header = record_header(; suite="m1-focus", backend="paired", backend_version="see rows",
        backend_config=backend_config(OpenBLASBackend()), callers=1, t_min=machine.t_min,
        input_seed=1, order_seed=2, calibration_before=before, source_state=source,
        extra=Dict("complete" => false, "disturbed" => true, "seconds_budget" => 0.08,
                   "quick" => false, "passes" => 3, "power_note" => "inspect calibration power metadata"))
    path = record_path("m1-focus", "paired", 1, header["run_id"])
    println("Record: ", path); flush(stdout)
    try
        for pass in 1:3
            order = shuffle(StableRNG(2 + pass), collect(eachindex(list)))
            for index in order
                c = list[index]
                backends = isodd(index + pass) ? (InnerBLASBackend(), OpenBLASBackend()) :
                                                (OpenBLASBackend(), InnerBLASBackend())
                for b in backends
                    started = time()
                    row = try
                        run_case(b, c, index, machine, opts, 1, before["cache_line"])
                    catch err
                        err isa InterruptException && rethrow()
                        error_row(c, index, err)
                    end
                    row["backend"] = backend_name(b)
                    row["pass"] = pass
                    row["whole_case_seconds"] = time() - started
                    push!(rows, row)
                    println("pass=", pass, " case=", index, " ", backend_name(b), " ",
                        kernel_name(c), " ", eltype_of(c), " ", c.m, "x", c.n,
                        " us=", get(row, "seconds_median", NaN) * 1e6,
                        " check=", get(row, "check_passed", false),
                        " alloc=", get(row, "allocated", true),
                        " error=", get(row, "error", "")); flush(stdout)
                end
            end
        end
        println("Full calibration after measurements"); flush(stdout)
        after = calibrate(; callers=[1], buffers)
        drift = calibration_drift(before, after)
        header["calibration_after"] = after
        header["calibration_drift"] = drift
        header["source_changed"] = git_state() != source
        header["disturbed"] = !(drift <= 0.05) || header["source_changed"]
        header["complete"] = true
    finally
        write_record(path, header, rows)
        println("Saved ", path); flush(stdout)
    end
end

abspath(PROGRAM_FILE) == @__FILE__() && focus_main()
