using InnerBLAS
using LinearAlgebra: BLAS
using ReTestItems
using InteractiveUtils: versioninfo

# Native-code checks depend on the compiler and target, even when they pass.
versioninfo()
println("CPU name: ", Sys.CPU_NAME)
include("support/fp_environment.jl")
using .FPEnvironment: assert_fp_environment

# Fix the reference library to one thread so its reduction order does not
# depend on the Julia caller count. Worker initialization repeats this setting.
# Concurrency items need multiple Julia threads; each kernel still runs on its
# calling thread. RETESTITEMS_LOGS=eager prints logs for passing items as well
# as failures, including the recorded error-to-bound ratios.
BLAS.set_num_threads(1)
assert_fp_environment()

# --load-only stops here. Pkg.test has then built the package images of
# InnerBLAS and of the test dependencies for the flags of this process, and
# this process has loaded InnerBLAS. A CI job uses it to build the images
# that the test jobs of the run load.
include("support/test_selection.jl")
if TestSelection.load_only(ARGS)
    println("Loaded InnerBLAS from ", Base.pkgorigins[Base.PkgId(InnerBLAS)].cachepath)
    exit(0)
end

# Name arguments are regular expressions combined with OR. Domain tags
# (--group=products) and optional tags (--tag=allocation) further restrict the
# selected tier: default, --sweep, or --codegen. Sweeps compile every tuning
# candidate, profile and extended layout case; codegen checks depend on target.
# --shard=k/n keeps the items of the selection whose names fall in the shard k
# of n by a hash of the name, so that n jobs run every item once.
#
# --workers=N uses N independent processes, each with two threads unless
# RETESTITEMS_NWORKER_THREADS overrides it. More workers consume more memory.
# The default of zero runs serially in this process and is suitable for
# profiling test costs. Children inherit bounds checks and use one BLAS thread;
# ReTestItems can restart them at RETESTITEMS_MEMORY_THRESHOLD.
# --isolate-profiles instead gives each selected profile item a fresh process.
# Pkg.test supplies the test dependencies to both parent and child processes.
if "--isolate-profiles" in ARGS
    "--sweep" in ARGS || error("--isolate-profiles requires --sweep")
    include(joinpath(@__DIR__, "..", "dev", "run_profile_sweeps.jl"))
    exit(main(filter(a -> a ∉ ("--sweep", "--isolate-profiles"), ARGS)))
end

codegen = "--codegen" in ARGS
sweep = "--sweep" in ARGS
group = codegen ? :codegen : sweep ? :sweep : :default
function selection_option(prefix)
    values = filter(startswith(prefix), ARGS)
    length(values) <= 1 || error("$prefix may appear only once")
    return isempty(values) ? nothing : Symbol(last(split(only(values), '=')))
end
domain = selection_option("--group=")
domain === nothing || domain in TestSelection.DOMAINS || error("unknown test group: $domain")
required_tag = selection_option("--tag=")
shard_values = filter(startswith("--shard="), ARGS)
length(shard_values) <= 1 || error("--shard= may appear only once")
shard = TestSelection.parse_shard(isempty(shard_values) ? nothing :
                                  last(split(only(shard_values), '=')))
worker_args = filter(startswith("--workers="), ARGS)
nworkers = isempty(worker_args) ? 0 : parse(Int, last(split(last(worker_args), '=')))
nworkers >= 0 || throw(ArgumentError("--workers must be nonnegative, got $nworkers"))
patterns = TestSelection.name_patterns(ARGS)
name_filter = isempty(patterns) ? nothing : Regex(join(patterns, "|"))
check_bounds = Base.JLOptions().check_bounds
worker_init = quote
    using LinearAlgebra: BLAS
    BLAS.set_num_threads(1)
    Base.JLOptions().check_bounds == $check_bounds ||
        error("the worker's bounds-check setting differs from the test process")
end
# The duration and the peak resident memory of this process, printed for the
# CI logs, include compiling the test code and the kernel specializations
# that the package image does not hold; with workers, the memory is that of
# this process only.
worker_options = nworkers == 0 ? (;) : (; worker_init_expr=worker_init)
seconds = @elapsed ReTestItems.runtests(InnerBLAS; nworkers, worker_options...,
                                        name=name_filter) do item
    return TestSelection.selected(item.tags, group, domain, required_tag) &&
           TestSelection.in_shard(item.name, shard)
end
println("Test run: ", round(seconds / 60; digits=1), " min with ", nworkers,
        " workers; peak resident memory: ", Sys.maxrss() ÷ 2^20, " MiB")
