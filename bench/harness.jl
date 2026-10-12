# The measurement harness: record format, model, backends, cases, accuracy
# check, timing and calibration. The scripts in this directory include it.

include("common.jl")
# Capture the tree before loading kernel and backend code. A later edit marks
# the run disturbed rather than attributing loaded code to the edited tree.
const HARNESS_SOURCE_STATE = try
    git_state()
catch err
    err isa Union{Base.IOError,Base.ProcessFailedException} || rethrow()
    nothing
end

# Loading helpers for tests does not require Git. A benchmark still requires
# the source identity captured before its kernel and backend code was loaded.
function measurement_source_state()
    HARNESS_SOURCE_STATE === nothing &&
        error("measurement requires Git and a readable checkout when the harness loads")
    return HARNESS_SOURCE_STATE
end
include("model.jl")
include("backends.jl")
include("kernels.jl")
include("check.jl")
include("rounds.jl")
include("timing.jl")
include("calibration.jl")
