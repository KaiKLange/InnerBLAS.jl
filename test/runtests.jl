using InnerBLAS
using LinearAlgebra: BLAS
using ReTestItems

# The kernels are compared with LinearAlgebra.BLAS as well as with their
# reference implementations run in higher precision. The BLAS thread count is
# fixed at one so that the library result is computed on one thread: a thread
# count changes how floating-point reductions associate. The items run in this
# process, so the setting here holds for all of them. The concurrency tests run
# their callers in parallel only when Julia starts with more than one thread.
BLAS.set_num_threads(1)

ReTestItems.runtests(InnerBLAS; nworkers=0)
