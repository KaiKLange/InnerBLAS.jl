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

# The push and weekly CI jobs split the suite into groups by name filters
# (.github/workflows/CI.yml). Each item must fall in exactly one group, or a
# job runs it twice or no job runs it. The Enzyme rules of the Cholesky and
# LU factorizations and of the triple products in enzyme_tests.jl compile for
# about half the time of all Enzyme items, so they form a group of their own
# to keep each job within its time limit.
@testitem "test items: the CI groups select every item once" begin
    dir = @__DIR__
    names = Tuple{String,String}[]
    computed = String[]
    for file in sort(filter(endswith("_tests.jl"), readdir(dir)))
        code = Meta.parseall(read(joinpath(dir, file), String); filename=file)
        for ex in code.args
            (ex isa Expr && ex.head === :macrocall && ex.args[1] === Symbol("@testitem")) ||
                continue
            name = ex.args[3]
            name isa String ? push!(names, (file, name)) : push!(computed, file)
        end
    end
    # A computed name cannot be checked here.
    @test isempty(computed)
    workflow = read(joinpath(dir, "..", ".github", "workflows", "CI.yml"), String)
    jobs = split(workflow, r"^  (?=[\w-]+:\s*$)"m)
    matrices = Vector{Vector{Tuple{String,Regex}}}()
    for job in jobs
        entries = [(String(m[1]), Regex(m[2]))
                   for m in eachmatch(r"- \{name: ([\w-]+), filter: '([^']*)'\}", job)]
        isempty(entries) || push!(matrices, entries)
    end
    # The push job and the weekly job.
    @test length(matrices) == 2
    @test all(m -> first.(m) == first.(matrices[1]) &&
                   [r.pattern for (_, r) in m] == [r.pattern for (_, r) in matrices[1]],
              matrices)
    groups = matrices[1]
    group_of(name) = [g for (g, r) in groups if occursin(r, name)]
    @test isempty([(f, n) for (f, n) in names if length(group_of(n)) != 1])
    # The Enzyme groups select exactly the Enzyme items, split as stated above.
    heavy(f, n) = f == "enzyme_tests.jl" && occursin(r"potrf!|triple", n)
    expected(f, n) = !startswith(n, "Enzyme rules") ? nothing :
                     heavy(f, n) ? "enzyme-factorizations" : "enzyme"
    misplaced = [(n, group_of(n)) for (f, n) in names
                 if (expected(f, n) === nothing ?
                     !isempty(intersect(group_of(n), ["enzyme", "enzyme-factorizations"])) :
                     group_of(n) != [expected(f, n)])]
    @test isempty(misplaced)
    @test count(((f, n),) -> heavy(f, n), names) >= 9
end
