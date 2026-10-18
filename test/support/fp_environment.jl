module FPEnvironment

using InnerBLAS: InnerBLAS

export assert_fp_environment

"""
    assert_fp_environment()

Raise an error unless the calling thread and every thread of the default pool
round `Float32` and `Float64` to nearest and use gradual underflow, the
environment that the accuracy bounds and the reproducibility checks assume:
`InnerBLAS.check_environment(threads = true)`.
"""
assert_fp_environment() = InnerBLAS.check_environment(threads=true)

end
