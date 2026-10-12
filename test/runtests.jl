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
# "gemv" or "SIMD". Without arguments every item runs. CI partitions the full
# suite with complementary name filters.
if isempty(ARGS)
    ReTestItems.runtests(InnerBLAS; nworkers=0)
else
    ReTestItems.runtests(InnerBLAS; nworkers=0, name=Regex(join(ARGS, "|")))
end
