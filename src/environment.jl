"""
    check_environment(; threads::Bool = false) -> nothing

Raise an `ErrorException` unless the calling thread rounds `Float32` and
`Float64` to nearest and keeps subnormal numbers, the floating-point
environment that the accuracy bounds and the reproducibility of the kernels
assume. Both settings are per-thread hardware state: `set_zero_subnormals`
sets flush-to-zero on the calling thread, and the rounding mode is read with
`rounding` and, on x86, from the MXCSR register of the vector instructions.
Julia starts every thread in this environment, and the kernels
neither check nor change it.

With `threads = true` the check also runs on each thread of the default
pool, in a `Threads.@threads :static` loop: this starts tasks, so call it
from the main task at setup, not from inside threaded code. The error names
the thread that differs. Without it the check reads only the calling
thread's state.
"""
function check_environment(; threads::Bool=false)
    check_thread_environment()
    threads && check_pool_environment()
    return nothing
end

function check_thread_environment()
    default_environment() || throw_environment(Threads.threadid())
    return nothing
end

function check_pool_environment()
    n = Threads.nthreads(:default)
    ids = zeros(Int, n)
    Threads.@threads :static for i in 1:n
        ids[i] = default_environment() ? 0 : Threads.threadid()
    end
    for id in ids
        id == 0 || throw_environment(id)
    end
    return nothing
end

default_environment() =
    !get_zero_subnormals() && rounding(Float32) == RoundNearest &&
    rounding(Float64) == RoundNearest && vector_rounding_nearest()

# Whether the vector instructions round to nearest. On x86 their rounding
# mode is the rounding-control field of MXCSR (bits 13 and 14), which foreign
# code can set directly and which `rounding` does not read there: it reports
# the mode of the x87 control word. Other architectures have one mode, which
# `rounding` reads.
@static if Sys.ARCH in (:x86_64, :i686)
    function vector_rounding_nearest()
        csr = Ref{UInt32}(0)
        GC.@preserve csr ccall("llvm.x86.sse.stmxcsr", llvmcall, Cvoid, (Ptr{UInt32},),
                               Base.unsafe_convert(Ptr{UInt32}, csr))
        return csr[] & 0x00006000 == 0
    end
else
    vector_rounding_nearest() = true
end

@noinline throw_environment(id::Int) =
    error("check_environment: thread $id flushes subnormals to zero or does not round " *
          "Float32 and Float64 to nearest; the kernels assume gradual underflow and " *
          "round-to-nearest")
