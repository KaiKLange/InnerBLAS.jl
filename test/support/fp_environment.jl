module FPEnvironment

export assert_fp_environment

# Floating-point environment.

"""
    assert_fp_environment()

Raise an error unless every thread of the default pool, and the calling thread,
rounds `Float32` and `Float64` to nearest and uses gradual underflow. Both are
per-thread hardware state: flush-to-zero is set by `set_zero_subnormals`, and
the rounding mode can be changed with `Base.Rounding.setrounding_raw`. The
accuracy bounds and the reproducibility checks assume the default of both.
"""
function assert_fp_environment()
    ok = zeros(Bool, Threads.nthreads())
    Threads.@threads :static for i in 1:Threads.nthreads()
        ok[i] = _default_fp_environment()
    end
    if !all(ok) || !_default_fp_environment()
        error("a thread flushes subnormals to zero or does not round to nearest; " *
              "the tests require the default floating-point environment")
    end
    return nothing
end

_default_fp_environment() =
    !get_zero_subnormals() && rounding(Float64) == RoundNearest &&
    rounding(Float32) == RoundNearest

end
