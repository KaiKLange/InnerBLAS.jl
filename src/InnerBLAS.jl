"""
    InnerBLAS

Dense linear-algebra kernels for use inside threaded code. Every kernel runs on
the calling thread only, allocates nothing, and takes any workspace it needs
from the caller. No kernel reads or writes global state, so a kernel's cost and
result do not depend on what other threads are doing.
"""
module InnerBLAS

end
