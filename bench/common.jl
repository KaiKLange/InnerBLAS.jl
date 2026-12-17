# Shared benchmark settings and measurement records (bench/README.md,
# section 1.5 and rule 1). Each TOML record contains run metadata at the top
# level and one `[[rows]]` table per case.

import InnerBLAS

include("records.jl")
include("cli.jl")
include("barrier.jl")

"""
    check_measurement_settings()

Check compilation settings and require round-to-nearest with gradual
underflow on the calling thread and the default thread pool.
"""
function check_measurement_settings()
    check_compiler_settings()
    InnerBLAS.check_environment(threads=true)
    return nothing
end
