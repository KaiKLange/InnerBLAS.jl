using InnerBLAS
using LinearAlgebra: BLAS
using ReTestItems
using InteractiveUtils: versioninfo

# Native-code checks depend on the compiler and target, even when they pass.
versioninfo()
println("CPU name: ", Sys.CPU_NAME)
include("support/fp_environment.jl")
using .FPEnvironment: assert_fp_environment

# The kernels are compared with LinearAlgebra.BLAS as well as with their
# reference implementations run in higher precision. The BLAS thread count is
# fixed at one so that the library result is computed on one thread: a thread
# count changes how floating-point reductions associate. The items run in this
# process, so the setting here holds for all of them. The concurrency tests run
# their callers in parallel only when Julia starts with more than one thread.
# The accuracy tests log the largest ratio of error to bound per kernel and
# element type; ReTestItems prints the logs of an item that fails, and every
# item's logs with the environment variable RETESTITEMS_LOGS=eager.
BLAS.set_num_threads(1)
assert_fp_environment()

# Arguments select test items by name: each is a regular expression, and
# `Pkg.test(test_args=["gemv", "SIMD"])` runs the items whose names match
# "gemv" or "SIMD". Code-generation quality checks run only with --codegen;
# numerical, allocation and arithmetic-order checks run by default. The
# parameter sweeps, which repeat the checks of the default algorithms for
# every tuning candidate tile, shipped profile and remaining element type and
# spend most of their time compiling, run only with --sweep, as a weekly CI
# job does. Remaining arguments filter names in the selected group. CI
# partitions the suite with explicit domain tags (--group=products, for
# example). --tag=allocation selects allocation checks independently of names.
#
# `--workers=N` runs the items in N worker processes, which compile in
# parallel, of two threads each or the number in the environment variable
# RETESTITEMS_NWORKER_THREADS; the default, 0, runs them serially in this
# process, as a profile or a timing needs. Each worker compiles the
# specializations of its own items, so the memory of the run grows with N.
# A worker starts with the bounds-check setting of this process, which the
# initialization asserts, and with one BLAS thread. CI runs one worker per
# job with the thread count of the job, which ReTestItems restarts when the
# memory in use exceeds the fraction in RETESTITEMS_MEMORY_THRESHOLD.
# Pkg.test prepares the dependencies for both this parent and its children.
# Isolated profile items always run serially, one fresh process per item.
if "--isolate-profiles" in ARGS
    "--sweep" in ARGS || error("--isolate-profiles requires --sweep")
    include(joinpath(@__DIR__, "..", "dev", "run_profile_sweeps.jl"))
    exit(main(filter(a -> a ∉ ("--sweep", "--isolate-profiles"), ARGS)))
end

codegen = "--codegen" in ARGS
sweep = "--sweep" in ARGS
include("support/test_selection.jl")
group = codegen ? :codegen : sweep ? :sweep : :default
function selection_option(prefix)
    values = filter(startswith(prefix), ARGS)
    length(values) <= 1 || error("$prefix may appear only once")
    return isempty(values) ? nothing : Symbol(last(split(only(values), '=')))
end
domain = selection_option("--group=")
domain === nothing || domain in TestSelection.DOMAINS || error("unknown test group: $domain")
required_tag = selection_option("--tag=")
worker_args = filter(startswith("--workers="), ARGS)
nworkers = isempty(worker_args) ? 0 : parse(Int, last(split(last(worker_args), '=')))
nworkers >= 0 || throw(ArgumentError("--workers must be nonnegative, got $nworkers"))
patterns = filter(a -> a ∉ ("--codegen", "--sweep") &&
                      !any(p -> startswith(a, p), ("--workers=", "--group=", "--tag=")), ARGS)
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
    return TestSelection.selected(item.tags, group, domain, required_tag)
end
println("Test run: ", round(seconds / 60; digits=1), " min with ", nworkers,
        " workers; peak resident memory: ", Sys.maxrss() ÷ 2^20, " MiB")
