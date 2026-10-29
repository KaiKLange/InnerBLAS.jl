# Capture both clocks outside the expression under test. An @elapsed wrapper
# starts its wall timer after compilation of the top-level wrapper itself.
compilation_stamp() = (time_ns(), Base.cumulative_compile_time_ns()[1])
function compilation_seconds(start, stop)
    return ((stop[1] - start[1]) / 1e9, (stop[2] - start[2]) / 1e9)
end
