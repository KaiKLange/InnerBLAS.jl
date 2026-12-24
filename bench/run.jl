# Runs one suite of bench/suites/ against one backend in this process, with a
# given number of concurrent callers, and writes a record (bench/README.md,
# sections 1.3 to 1.5 and 1.9).
#
# Usage: julia --project=bench -t <threads> bench/run.jl <suite> <backend> <callers>
#        [options]
#
# Options:
#   --eltypes=Float64,ComplexF64   element types (default Float64)
#   --case-shard=i/n              run one of n disjoint subsets of the suite
#   --quick                        smallest sizes, one sample, reduced calibration
#   --seconds=0.1                  Chairmarks time budget per case
#   --rounds=30                    rounds per case with several callers
#   --busy-seconds=0.03            untimed work of each caller before those rounds
#   --input-seed=1 --order-seed=2  seeds of the inputs and of the case order
#   --compare-id= --pass=1 --position=1   set by bench/compare.jl
#   --out=doc/measurements         directory of the record
#   --lambda=6.0                   parameter of the probabilistic diagnostic
#   --drift=0.05                   calibration drift that marks a run disturbed
#   --no-workspace                 call InnerBLAS kernels without their workspace
#
# With one caller, independent cases are timed with Chairmarks. With c > 1 callers, each
# of c Julia threads runs the case on its own operands in synchronized rounds,
# and the case is also timed in rounds with one caller, for the throughput per
# caller relative to one caller; the composed workload instead divides its
# chunks among persistent callers, with barriers and fixed-order reductions
# inside each timed round. Composed allocation checks use a one-caller call.
# The process exits with status 1 if a check fails, a
# timed call allocates or the measurement of a case raises an error; the record
# is written in any case, and the row of a case that raised an error holds the
# error text in place of its measurements.

include("harness.jl")
using Random: shuffle
using StableRNGs

const DEFAULTS = Dict{String,Any}(
    "eltypes" => ["Float64"], "quick" => false, "seconds" => 0.1, "rounds" => 30,
    "busy-seconds" => 0.03, "input-seed" => 1, "order-seed" => 2, "compare-id" => "", "pass" => 1, "position" => 1,
    "case-shard" => "1/1", "out" => MEASUREMENT_DIR, "lambda" => 6.0, "drift" => 0.05, "no-workspace" => false)

const ELTYPES = Dict("Float16" => Float16, "Float32" => Float32, "Float64" => Float64,
                     "ComplexF16" => ComplexF16, "ComplexF32" => ComplexF32,
                     "ComplexF64" => ComplexF64)

function parse_eltype(name::AbstractString)
    haskey(ELTYPES, name) || error("unknown element type $name; known: " *
                                   join(sort!(collect(keys(ELTYPES))), ", "))
    return ELTYPES[name]
end

# Inputs depend only on the input seed and the case's position in the suite,
# so every backend and every pass receives the same numbers.
input_rng(seed::Integer, index::Integer) =
    StableRNG(Base.Checked.checked_add(Base.Checked.checked_mul(seed, 1_000_003), index))

# Keep original suite indices and the relative order of the full shuffle so
# split runs generate the same operands and compare the same cases.
function case_order(count::Int, seed::Int, shard)
    i, n = shard
    n <= count || throw(ArgumentError("more case shards than suite cases"))
    order = shuffle(StableRNG(seed), collect(1:count))
    n == 1 || filter!(index -> mod1(index, n) == i, order)
    return order
end

function run_case(b::Backend, c::Case, index::Integer, m::Machine, opts, callers::Integer,
                  line::Integer)
    T = eltype_of(c)
    # LinearAlgebra.BLAS has no Float16 kernels; the error is recorded for the
    # case, as every error of a backend call is.
    b isa LibraryBackend && real(T) === Float16 &&
        error("$(backend_name(b)) has no $T kernels; run Float16 cases on the innerblas backend")
    seed = opts["input-seed"]
    quick = opts["quick"]
    row = case_fields(c)
    row["input_index"] = index
    row["protocol_version"] = 2
    op = algorithm_op(row["kernel"])
    row["algorithm"] = b isa InnerBLASBackend && op !== nothing ?
                       algorithm_label(case_algorithm(c, b)) : ""
    composed = c.kernel isa ComposedKernel
    worker_results = Any[]
    ops = backend_operands(b, c,
                           make_operands(c, input_rng(seed, index); callers=composed ? callers : 1))
    busy_seconds = opts["busy-seconds"]
    if composed
        rounds = quick ? 3 : opts["rounds"]
        timing = time_composed_rounds(b, c, ops; rounds, busy_seconds)
        merge!(row, Dict{String,Any}(
            "seconds_min" => timing.seconds_min, "seconds_median" => timing.seconds_median,
            "samples" => timing.samples, "policy" => "composed-rounds", "evals" => 1,
            "batch" => 1, "ring_copies" => 0, "cache" => "warm",
            "busy_seconds" => busy_seconds,
            "allocated" => timing.allocated,
            "allocation_scope" => "one-caller workload, excluding worker orchestration"))
        merge!(row, clock_fields(timing.seconds_min, m.clock_tick))
        if callers > 1
            ops1 = backend_operands(b, c, make_operands(c, input_rng(seed, index); callers=1))
            single = time_composed_rounds(b, c, ops1; rounds, busy_seconds)
            row["seconds_min_one_caller"] = single.seconds_min
            row["speedup"] = single.seconds_min / timing.seconds_min
        end
    elseif callers == 1
        timing = time_case(b, c, ops; seconds=opts["seconds"], quick)
        merge!(row, timing_fields(timing))
        merge!(row, clock_fields(timing.seconds_min * timing.batch * timing.evals,
                                 m.clock_tick))
        row["allocated"] = timing.allocated || allocated_bytes(b, c, ops) > 0

    else
        rounds = quick ? 3 : opts["rounds"]
        make = () -> backend_operands(b, c, make_operands(c, input_rng(seed, index)))
        single = time_rounds(b, c, make, 1; rounds, busy_seconds)
        many = time_rounds(b, c, make, callers; rounds, busy_seconds)
        merge!(row, Dict{String,Any}(
            "seconds_min" => many.seconds_min, "seconds_median" => many.seconds_median,
            "samples" => rounds * callers, "policy" => "rounds", "evals" => 1,
            "batch" => many.batch, "ring_copies" => 0, "cache" => "warm",
            "busy_seconds" => busy_seconds,
            "seconds_median_one_caller" => single.seconds_median,
            "seconds_slowest_median" => many.slowest_median,
            "seconds_slowest_min" => many.slowest_min,
            "per_caller_relative" => single.seconds_median / many.slowest_median,
            "aggregate_calls_per_second" => many.calls_per_second))
        row["allocated"] = single.allocated || many.allocated
        merge!(row, clock_fields(many.seconds_min * many.batch, m.clock_tick))
        worker_results = [single.results; many.results]
    end
    # Check the composed workers' final outputs directly. Independent cases
    # also make a restored call and check every caller's saved result.
    result = composed ? timing.result : snapshot(call!(b, c, restore!(c, ops)))
    results = [Any[result]; worker_results]
    merge!(row, check_fields(check_results(b, c, ops, results; λ=opts["lambda"])))
    # The model. The composed workload divides its work among the callers. The
    # batch and rounds policies call the kernel on copies of its output, which
    # enlarge the working set of the timed calls beyond one copy of the
    # operands; the holding level is that of the timed footprint.
    k = counts(c; line)
    share = composed ? callers : 1
    copies = reads_output(c) && row["policy"] in ("batch", "rounds") ? row["batch"] : 1
    timed_footprint = k.footprint / share + (copies - 1) * output_bytes(c, ops)
    # Float16 arithmetic runs in Float32 or Float64 (doc/design.md, section 2),
    # so a Float16 case takes the Float32 peak.
    realtype = real(T) === Float16 ? "Float32" : string(real(T))
    rf = roofline(m; flops=k.flops / share, bytes=k.bytes / share,
                  footprint=timed_footprint, realtype, kind=k.kind, callers)
    t = row_seconds(row)
    class = performance_class(rf.t_roof, rf.intensity, rf.ridge, m.t_min)
    # A time of zero is below the timer's resolution, as a single evaluation of
    # a tiny case can be; its rates are then undefined and recorded as NaN.
    rate(x) = t > 0 ? x / t : NaN
    merge!(row, Dict{String,Any}(
        "flops" => k.flops, "useful_bytes" => k.bytes, "footprint_bytes" => k.footprint,
        "timed_footprint_bytes" => timed_footprint,
        "gflops" => rate(k.flops) / 1e9, "useful_gbytes_per_second" => rate(k.bytes) / 1e9,
        "class" => class, "level" => rf.level, "bandwidth_kind" => k.kind,
        "t_roof" => rf.t_roof, "roofline_fraction" => rate(rf.t_roof)))
    k.modeled_bytes != k.bytes && (row["modeled_gbytes"] = k.modeled_bytes / 1e9)
    placement_sensitive(m, class, timed_footprint, callers) &&
        (row["placement_sensitive"] = true)
    return row
end

# The row of a case whose measurement raised an error: the case's identity,
# the error text, a failed check and no measurements, so that the record keeps
# the other cases and the report shows the failure.
function error_row(c::Case, index::Integer, err)
    row = case_fields(c)
    row["input_index"] = index
    row["error"] = join(split(sprint(showerror, err)), " ")
    merge!(row, Dict{String,Any}(
        "seconds_min" => NaN, "seconds_median" => NaN, "samples" => 0, "policy" => "none",
        "evals" => 0, "batch" => 0, "ring_copies" => 0, "cache" => "warm",
        "allocated" => false, "depth" => 0, "bound_justified" => false,
        "check_flag" => "error", "error_ratio" => NaN, "prob_error_ratio" => NaN,
        "prob_terms" => 0, "check_passed" => false, "checked_results" => 0, "flops" => NaN,
        "useful_bytes" => NaN, "footprint_bytes" => NaN, "timed_footprint_bytes" => NaN,
        "gflops" => NaN, "useful_gbytes_per_second" => NaN, "class" => "error",
        "level" => "", "bandwidth_kind" => "", "t_roof" => NaN, "roofline_fraction" => NaN))
    return row
end

function main(args)
    check_measurement_settings()
    opts = parse_args(args, ["suite", "backend", "callers"], DEFAULTS)
    source_at_start = measurement_source_state()
    suite = opts["suite"]
    callers = parse(Int, opts["callers"])
    callers >= 1 || error("callers must be at least 1")
    callers <= Threads.nthreads() ||
        error("$callers callers need at least $callers Julia threads; " *
              "start Julia with -t $callers")
    image_threads() == 1 ||
        @warn "The package image has $(image_threads()) partitions (0: unknown); " *
              "comparisons use images built with JULIA_IMAGE_THREADS=1 (bench/README.md, section 1.5)"
    file = joinpath(@__DIR__, "suites", "$suite.jl")
    isfile(file) || error("unknown suite $suite; see bench/suites/")
    include(file)
    eltypes = parse_eltype.(opts["eltypes"])
    suite_cases = Base.invokelatest(getglobal, @__MODULE__, :cases)
    list = Base.invokelatest(suite_cases; quick=opts["quick"], eltypes)
    isempty(list) && error("suite $suite selected no measurement cases")
    # Rows without a workspace state it, so they never pair with rows that
    # have one.
    opts["no-workspace"] && (list = without_workspace.(list))
    Base.Checked.checked_add(Base.Checked.checked_mul(opts["input-seed"], 1_000_003), length(list))
    shard = case_shard(opts["case-shard"])
    order = case_order(length(list), opts["order-seed"], shard)
    # A tuned backend measures its profiles here, before the calibration.
    backend = resolve_backend(backend_from_name(opts["backend"]), eltypes)
    counts_c = unique([1, callers])

    # The calibration measures the empty call of the library that
    # LinearAlgebra.BLAS forwards to, so a library backend such as MKL is
    # loaded first; prepare_backend! checks the forwarding after it.
    backend isa LibraryBackend && load_library(backend)
    println("calibrating ($(opts["quick"] ? "quick" : "full"), callers $(counts_c))")
    # The calibrations before and after the cases measure the same buffers.
    buffers = calibration_buffers(; callers=maximum(counts_c), quick=opts["quick"])
    before = calibrate(; callers=counts_c, quick=opts["quick"], buffers)
    for reason in power_warnings(before["power_mode"], before["machine_settings"])
        println("warning: $reason; qualify performance claims with the recorded settings")
    end
    machine = Machine(before)
    prepare_backend!(backend, machine.peak["Float64"][1])
    line = before["cache_line"]

    rows = Dict{String,Any}[]
    failures = 0
    header = record_header(; suite, backend=backend_name(backend),
                           backend_version=backend_version(backend),
                           backend_config=backend_config(backend), callers,
                           t_min=machine.t_min, input_seed=opts["input-seed"],
                           order_seed=opts["order-seed"], compare_id=opts["compare-id"],
                           pass=opts["pass"], position=opts["position"],
                           calibration_before=before, source_state=source_at_start,
                           extra=Dict{String,Any}(
                               "calibration_drift" => Inf,
                               "disturbed" => true,
                               "drift_threshold" => opts["drift"],
                               "quick" => opts["quick"],
                               "seconds_budget" => opts["seconds"],
                               "eltypes" => opts["eltypes"],
                               "check_lambda" => opts["lambda"],
                               "input_scheme" => "real-components-v1",
                               "complete" => false,
                               "failures" => 0))
    if last(shard) > 1
        header["case_shard"] = join(shard, '/')
        header["suite_case_count"] = length(list)
    end
    path = record_path(suite, backend_name(backend), callers, header["run_id"]; dir=opts["out"])
    try
        for (i, index) in enumerate(order)
            c = list[index]
            # An error in one case, such as a backend call that rejects its
            # arguments, fails that case and keeps the other rows.
            row = try
                run_case(backend, c, index, machine, opts, callers, line)
            catch err
                err isa InterruptException && rethrow()
                error_row(c, index, err)
            end
            failed = !valid_result(row)
            failures += failed
            push!(rows, row)
            status = haskey(row, "error") ? "  ERROR: $(row["error"])" :
                     failed ? "  FAILED" : ""
            shape = c.kernel isa GemmKernel ?
                    "$(c.kernel.transA)$(c.kernel.transB) $(c.m)×$(c.n)×$(c.kernel.k)" :
                    c.kernel isa Union{SyrkKernel,Syr2kKernel} ?
                    "$(c.kernel.uplo)$(c.kernel.trans) $(c.n)×$(c.kernel.k)" :
                    c.kernel isa GemmtKernel ?
                    "$(c.kernel.uplo)$(c.kernel.transA)$(c.kernel.transB) $(c.n)×$(c.kernel.k)" :
                    "m=$(c.m) n=$(c.n)"
            println(rpad("[$i/$(length(order))]", 12), rpad(row["kernel"], 9),
                    rpad(row["eltype"], 11), rpad(shape, 20),
                    rpad(string(round(1e9 * row_seconds(row); sigdigits=4), " ns"), 14),
                    rpad(row["class"], 10), "ratio ", round(row["error_ratio"]; sigdigits=3),
                    " ", row["check_flag"], status)
        end

        println("calibrating again")
        after = calibrate(; callers=counts_c, quick=opts["quick"], buffers)
        drift = calibration_drift(before, after)
        header["calibration_after"] = after
        header["calibration_drift"] = drift
        header["disturbed"] = !(drift <= opts["drift"])
        header["complete"] = true
        try
            source_at_end = git_state()
            header["source_changed"] = source_at_end != source_at_start
            header["source_end_commit"] = source_at_end.commit
            header["source_end_diff_hash"] = source_at_end.diff_hash
            header["disturbed"] |= header["source_changed"]
        catch err
            err isa InterruptException && rethrow()
            header["source_check_error"] = join(split(sprint(showerror, err)), " ")
            header["disturbed"] = true
        end
    catch err
        header["complete"] = false
        header["run_error"] = join(split(sprint(showerror, err)), " ")
        header["disturbed"] = true
        rethrow()
    finally
        header["failures"] = failures
        write_record(path, header, rows)
        println("record: ", path)
    end
    header["disturbed"] && println("the run is marked disturbed; inspect calibration and source metadata")
    failures > 0 && (println("$failures case(s) failed"); exit(1))
    return path
end

abspath(PROGRAM_FILE) == @__FILE__() && main(ARGS)
