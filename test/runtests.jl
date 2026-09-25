using InnerBLAS
using LinearAlgebra: BLAS
using ReTestItems

# Every InnerBLAS kernel is single-threaded, and the reference results come from
# LinearAlgebra.BLAS. The BLAS thread count is fixed at one so that the reference
# is also single-threaded: a thread count changes how floating-point reductions
# associate, and a timing comparison against a multithreaded reference would
# compare different things. The items run in this process, so the setting here
# holds for all of them.
BLAS.set_num_threads(1)

ReTestItems.runtests(InnerBLAS; nworkers=0)
