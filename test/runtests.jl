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
# numerical, allocation and arithmetic-order checks run by default. Remaining
# arguments filter names in the selected group. CI partitions the correctness
# suite with complementary name filters.
codegen = "--codegen" in ARGS
patterns = filter(!=("--codegen"), ARGS)
name_filter = isempty(patterns) ? nothing : Regex(join(patterns, "|"))
# The items run serially in this process. Its duration and peak resident
# memory, printed for the CI logs, include compiling the test code and the
# kernel specializations that the package image does not hold.
seconds = @elapsed ReTestItems.runtests(InnerBLAS; nworkers=0, name=name_filter) do item
    return (:codegen in item.tags) == codegen
end
println("Test run: ", round(seconds / 60; digits=1), " min; peak resident memory: ",
        Sys.maxrss() ÷ 2^20, " MiB")
