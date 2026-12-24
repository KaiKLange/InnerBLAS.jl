# Runs a suite for every backend, one Julia process per backend, one process at
# a time, twice with the backend order reversed, and collects the records
# (bench/README.md, section 2.2). A process that fails does not stop the
# others; its status is reported at the end.
#
# Usage: julia --project=bench bench/compare.jl <suite> [options]
#
# Options:
#   --backends=innerblas,openblas   backends, in the order of the first pass:
#                                   innerblas, innerblas-fast, innerblas-plain,
#                                   innerblas-tuned, innerblas-profile,
#                                   openblas, mkl (x86
#                                   only), aocl (x86 Linux), armpl (ARMPL_LIB),
#                                   blis
#   --callers=1                     caller counts, each a separate set of runs
#   --passes=2                      1 or 2; the second pass reverses the order
#   --eltypes, --quick, --seconds, --rounds, --busy-seconds, --input-seed,
#   --order-seed, --out, --lambda, --drift, --no-workspace, --case-shard
#                                   passed to bench/run.jl
#
# Each process runs with as many Julia threads as its caller count, with
# OPENBLAS_NUM_THREADS=1, OMP_NUM_THREADS=1 (AOCL, ArmPL), BLIS_NUM_THREADS=1
# and MKL_THREADING_LAYER=SEQUENTIAL, which makes MKL start no threads in the
# process that loads it. The innerblas-tuned and innerblas-profile processes
# measure the tuned profile of each element type before their calibration.
# The innerblas-plain process times the tiles of gemm! of each element type
# there, as its first call without an algorithm does.

include("common.jl")

const DEFAULTS = Dict{String,Any}(
    "backends" => ["innerblas", "openblas"], "callers" => ["1"], "passes" => 2,
    "eltypes" => ["Float64"], "quick" => false, "seconds" => 0.1, "rounds" => 30,
    "busy-seconds" => 0.03, "input-seed" => 1, "order-seed" => 2, "case-shard" => "1/1", "out" => MEASUREMENT_DIR, "lambda" => 6.0,
    "drift" => 0.05, "no-workspace" => false)

const PASSED_ON = ("eltypes", "quick", "seconds", "rounds", "busy-seconds", "input-seed",
                   "order-seed", "out", "lambda", "drift", "no-workspace", "case-shard")

function option_args(opts)
    args = String[]
    for key in PASSED_ON
        v = opts[key]
        if v isa Bool
            v && push!(args, "--$key")
        elseif v isa AbstractVector
            push!(args, "--$key=$(join(v, ','))")
        else
            push!(args, "--$key=$v")
        end
    end
    return args
end

# Run a command, echo its output and return (success, record path).
function run_and_collect(cmd::Cmd)
    path = ""
    process = open(cmd; read=true)
    for line in eachline(process)
        println(line)
        startswith(line, "record: ") && (path = strip(line[9:end]))
    end
    wait(process)
    return (success(process), path)
end

# Keep the parent's compilation settings, including existing-cache-only runs.
comparison_julia() = `$(Base.julia_cmd()) --startup-file=no`

function main(args)
    opts = parse_args(args, ["suite"], DEFAULTS)
    opts["passes"] in (1, 2) || error("--passes must be 1 or 2")
    compare_id = string(uuid4())
    run_jl = joinpath(@__DIR__, "run.jl")
    julia = comparison_julia()
    results = Tuple{String,Int,Int,Bool,String}[]
    for c in parse.(Int, opts["callers"]), pass in 1:opts["passes"]
        order = pass == 1 ? opts["backends"] : reverse(opts["backends"])
        for (position, backend) in enumerate(order)
            cmd = `$julia --project=$(@__DIR__) -t $c $run_jl $(opts["suite"]) $backend $c
                   --compare-id=$compare_id --pass=$pass --position=$position
                   $(option_args(opts))`
            cmd = addenv(cmd, "OPENBLAS_NUM_THREADS" => "1",
                         "MKL_THREADING_LAYER" => "SEQUENTIAL", "OMP_NUM_THREADS" => "1",
                         "BLIS_NUM_THREADS" => "1")
            println("== $(opts["suite"]) $backend, $c caller(s), " *
                    "pass $pass, position $position")
            ok, path = run_and_collect(ignorestatus(cmd))
            push!(results, (backend, c, pass, ok, path))
        end
    end
    println("\ncompare_id $compare_id")
    for (backend, c, pass, ok, path) in results
        println(rpad(backend, 11), " callers $c pass $pass  ", ok ? "ok    " : "FAILED",
                "  ", path)
    end
    isempty(results) && error("no comparisons ran")
    all(r -> r[4] && !isempty(r[5]), results) || exit(1)
    return results
end

abspath(PROGRAM_FILE) == @__FILE__() && main(ARGS)
