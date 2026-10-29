# The weekly CI job with automatic bounds checks selects the items whose
# names contain "allocat" (.github/workflows/CI.yml), so every item that
# checks allocation must say so in its name.

@testitem "test items: every item that checks allocation names it" begin
    dir = @__DIR__
    unnamed = String[]
    for file in sort(filter(endswith("_tests.jl"), readdir(dir)))
        code = Meta.parseall(read(joinpath(dir, file), String); filename=file)
        for ex in code.args
            (ex isa Expr && ex.head === :macrocall && ex.args[1] === Symbol("@testitem")) ||
                continue
            name = ex.args[3]
            checks = occursin(r"\b(allocations|check_allocs)\(", string(ex.args[end]))
            checks && !occursin("allocat", name) && push!(unnamed, "$file: $name")
        end
    end
    @test isempty(unnamed)
end
