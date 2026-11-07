@testitem "test metadata: domains, allocation and AD coverage" tags = [:other] begin
    include("support/test_selection.jl")
    function has_call(ex, names)
        ex isa Expr || return false
        direct = ex.head in (:call, :macrocall) && first(ex.args) in names
        return direct || any(arg -> has_call(arg, names), ex.args)
    end
    function imports_ad(ex)
        ex isa Expr || return false
        if ex.head in (:using, :import)
            return any(name -> occursin(Regex("\\b$name\\b"), string(ex)),
                       ("Enzyme", "EnzymeCore", "EnzymeTestUtils"))
        end
        return any(imports_ad, ex.args)
    end
    for file in filter(endswith("_tests.jl"), readdir(@__DIR__))
        code = Meta.parseall(read(joinpath(@__DIR__, file), String); filename=file)
        for ex in code.args
            ex isa Expr && ex.head === :macrocall && ex.args[1] === Symbol("@testitem") || continue
            name = ex.args[3]
            @test name isa String
            options = filter(a -> a isa Expr && a.head === :(=) && a.args[1] === :tags, ex.args)
            @test length(options) == 1
            length(options) == 1 || error("missing tags: $file: $name")
            tags = [q.value for q in only(options).args[2].args]
            @test length(intersect(tags, TestSelection.DOMAINS)) == 1
            @test !(:sweep in tags && :codegen in tags)
            if has_call(ex.args[end], (:allocations, :check_allocs, Symbol("@allocated")))
                @test :allocation in tags
            end
            if :ad in tags
                @test !isempty(intersect(tags, (:enzyme, :enzyme_factorizations)))
            end
            imports_ad(ex.args[end]) && @test :ad in tags
        end
    end
    workflow = read(joinpath(@__DIR__, "..", ".github", "workflows", "CI.yml"), String)
    for domain in TestSelection.DOMAINS
        @test count("          - $domain\n", workflow) == 2
    end
    @test !occursin("matrix.group.filter", workflow)
    @test occursin("--tag=allocation", workflow)
    @test TestSelection.selected([:other, :allocation], :default, :other, :allocation)
    @test !TestSelection.selected([:sweep, :other], :default, nothing, nothing)
    @test TestSelection.selected([:sweep, :other], :sweep, nothing, nothing)
    @test !TestSelection.selected([:enzyme, :ad], :default, :other, nothing)
end
