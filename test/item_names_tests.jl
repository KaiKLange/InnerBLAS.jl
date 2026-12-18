@testitem "test metadata: domains, allocation and AD coverage" tags = [:other] begin
    include("support/test_selection.jl")
    @test TestSelection.load_only(["--load-only"])
    @test !TestSelection.load_only(["--sweep"])
    for arg in ("--sweeps", "--group=products", "--load-only", "gemm")
        @test_throws ArgumentError TestSelection.load_only([arg, "--load-only"])
    end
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
            if has_call(ex.args[end], (:allocations, :check_allocs, Symbol("@allocated"),
                                       :check_factor_allocations))
                @test :allocation in tags
            end
            if :ad in tags
                @test !isempty(intersect(tags, (:enzyme, :enzyme_factorizations)))
            end
            imports_ad(ex.args[end]) && @test :ad in tags
        end
    end
    @test TestSelection.selected([:other, :allocation], :default, :other, :allocation)
    @test !TestSelection.selected([:sweep, :other], :default, nothing, nothing)
    @test TestSelection.selected([:sweep, :other], :sweep, nothing, nothing)
    @test !TestSelection.selected([:enzyme, :ad], :default, :other, nothing)
    # Shards: every name falls in one shard of n, the same in every process.
    @test TestSelection.shard("gemm!: bits", 1) == 1
    @test TestSelection.shard("", 7) == 6 && TestSelection.shard("a", 1000) == 1000
    @test TestSelection.shard("gemm!: bits", 8) == 1
    @test TestSelection.shard("a", 1000, 0) != TestSelection.shard("a", 1000, 1)
    names = ["item $i" for i in 1:400]
    for n in (2, 5, 12)
        counts = [count(name -> TestSelection.in_shard(name, (k, n)), names) for k in 1:n]
        @test sum(counts) == 400 && all(>(400 ÷ (3n)), counts)
    end
    @test TestSelection.in_shard("any name", nothing)
    @test TestSelection.name_patterns(["--sweep", "--shard=2/3", "^gemv"]) == ["^gemv"]
    @test_throws ArgumentError TestSelection.name_patterns(["--sweeps"])
    @test TestSelection.parse_shard(nothing) === nothing
    @test TestSelection.parse_shard("3/12") == (3, 12)
    for bad in ("0/3", "4/3", "3", "a/b", "1/0", "-1/3")
        @test_throws ArgumentError TestSelection.parse_shard(bad)
    end
    @test_throws ArgumentError TestSelection.shard("x", 0)
end

@testitem "test metadata: the CI workflow partitions the domains and shares the images" tags = [:other] begin
    # dev/check_workflow.rb reads the workflow with a YAML loader and checks
    # the domain and sweep shards, the image caches and the load-only image
    # build. A host without Ruby leaves the check to the CI job that runs it
    # on every trigger.
    ruby = Sys.which("ruby")
    if ruby === nothing
        @test_skip "the workflow check requires Ruby"
    else
        script = joinpath(@__DIR__, "..", "dev", "check_workflow.rb")
        @test success(run(ignorestatus(`$ruby $script`)))
    end
end

@testitem "test metadata: shard loads from plain and coloured logs" tags = [:other] begin
    include(joinpath(@__DIR__, "..", "dev", "shard_loads.jl"))
    mktempdir() do dir
        log = joinpath(dir, "job.log")
        write(log, """
              Worker 7:  03:25:30 | maxrss  0.7% | DONE  ( 8/55) test item "plain item" 120.0 secs (99.6% compile)
              2026-12-02T10:00:00Z 10:00:00 | \e[39m\e[1mDONE \e[22m ( 1/67) test item "coloured item" 30.0 secs
              10:00:01 | START ( 2/67) test item "unfinished item" at test/a_tests.jl:1
              10:00:02 | DONE  ( 3/67) test item "short item" <0.1 secs
              """)
        minutes = item_minutes([log])
        @test minutes == Dict("plain item" => 2.0, "coloured item" => 0.5,
                              "short item" => 0.1 / 60)
        @test sum(shard_loads(minutes, 3)) ≈ sum(values(minutes))
    end
end
