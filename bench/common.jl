# Shared benchmark settings and measurement records (implementation plan,
# section 1.5 and rule 4). Each TOML record contains run metadata at the top
# level and one `[[rows]]` table per case.

using Dates
using LinearAlgebra
using SHA
using TOML
using UUIDs
import InnerBLAS

include("records.jl")
include("cli.jl")
include("machine.jl")
include("barrier.jl")
