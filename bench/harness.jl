# The measurement harness: record format, model, backends, cases, accuracy
# check, timing and calibration. The scripts in this directory include it.

include("common.jl")
# Capture the tree before loading kernel and backend code. A later edit marks
# the run disturbed rather than attributing loaded code to the edited tree.
const HARNESS_SOURCE_STATE = git_state()
include("model.jl")
include("backends.jl")
include("kernels.jl")
include("check.jl")
include("rounds.jl")
include("timing.jl")
include("calibration.jl")
