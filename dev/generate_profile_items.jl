# Regenerate literal ReTestItems entries after changing tuning tables.
using InnerBLAS
include(joinpath(@__DIR__, "..", "test", "support", "profile_catalogue.jl"))
write(joinpath(@__DIR__, "..", "test", "profile_edges_tests.jl"), ProfileCatalogue.test_source())
