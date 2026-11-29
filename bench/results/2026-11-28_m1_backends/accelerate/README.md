# Isolated Apple Accelerate DGEMM on the M1

At orders 512 and 1,024, the calling thread accounted for more than
99.999% of process CPU time in all 24 half-second DGEMM windows. This
held both with `VECLIB_MAXIMUM_THREADS=1` and with that variable unset.
The observations apply to normal and transposed left operands, a normal
right operand, and this macOS 14.4.1 library.

Four fresh single-caller processes called Apple's ILP64 CBLAS interface
directly. Each process recorded the resolved library path and symbol.
Before the three timing windows for each transpose flag, the probe checked
667 entries against exact integer arithmetic. All 5,336 checks passed.
The process clock includes CPU time from helper threads. The calling-thread
clock excludes it. Neither clock counts work performed by an accelerator.
The comparison measures CPU participation and supplies no calibrated
throughput result.

From source revision `e6662cf`, use the Apple command-line developer tools
and run `python3 accelerate_threads.py OUTPUT_DIRECTORY` from this report.
The driver compiles with the installed macOS SDK and launches each process
with its recorded environment. Run `python3 verify.py` here to verify the
source and CSV hashes, loaded symbol, sample coverage and CPU observations.
