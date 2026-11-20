@testitem "harness: placement timings and the acceptance rule for same-bits changes" tags = [:other] begin
    using StableRNGs, Random
    include(joinpath(@__DIR__, "..", "bench", "placement.jl"))
    limits = (family=1.02, group=1.05, case=1.2)
    # Two families of two groups at seven orders, 100 ns per call.
    orders = (2, 4, 8, 16, 32, 64, 128)
    base = Dict((k, "Float64", f, n) => 100.0 for k in ("gemm!", "trsm!") for f in ("NN", "TN")
                for n in orders)
    same = judge(base, copy(base), limits)
    @test same.accepted && same.cases == 28
    @test same.family == same.group == same.case == 1.0
    # One slower case is accepted below the limit of a case and rejected
    # beyond it; the family and the group stay within their limits.
    one = copy(base)
    one[("gemm!", "Float64", "NN", 8)] = 115.0
    j = judge(base, one, limits)
    @test j.accepted && j.case == 1.15 && j.group == 1.0 && 1 < j.family < limits.family
    one[("gemm!", "Float64", "NN", 8)] = 125.0
    j = judge(base, one, limits)
    @test !j.accepted && only(j.slow.cases)[1] == ("gemm!", "Float64", "NN", 8)
    @test isempty(j.slow.groups) && isempty(j.slow.families)
    # A ratio within 2 ns is not a difference of a case.
    small = Dict(k => 4.0 for k in keys(base))
    close = copy(small)
    close[("trsm!", "Float64", "NN", 2)] = 5.9
    j = judge(small, close, (family=1.1, group=1.1, case=1.2))
    @test j.accepted && j.case == 1.0 && j.family > 1.02
    # A group slower at most of its orders rejects by its median.
    group = copy(base)
    for n in orders[1:4]
        group[("trsm!", "Float64", "NN", n)] = 106.0
    end
    j = judge(base, group, limits)
    @test !j.accepted && only(j.slow.groups) == (("trsm!", "Float64", "NN"), 106.0 / 100.0)
    @test isempty(j.slow.cases) && isempty(j.slow.families)
    # A family slower in every case rejects by its geometric mean.
    family = Dict(k => (k[1] == "gemm!" ? 103.0 : 100.0) for k in keys(base))
    j = judge(base, family, limits)
    @test !j.accepted && only(j.slow.families)[1] == ("gemm!", "Float64")
    @test isempty(j.slow.groups) && j.family ≈ 1.03
    @test_throws ErrorException judge(base, Dict(first(base)), limits)
    # The limits exist for the numbers of builds that were measured.
    @test limits_for([["a"], ["b"]], [["c"], ["d"], ["e"]]) === LIMITS[2]
    @test limits_for(fill(["a"], 6), fill(["b"], 5)) === LIMITS[4]
    @test LIMITS[2].case > LIMITS[3].case > LIMITS[4].case > LIMITS[4].group >
          LIMITS[4].family > 1
    @test_throws ErrorException limits_for([["a"]], [["c"], ["d"]])
    @test parse_builds("a+b,c") == [["a", "b"], ["c"]]
    @test subsets(1:4, 2) == [[1, 2], [1, 3], [1, 4], [2, 3], [2, 4], [3, 4]]
    @test median([3, 1, 2]) == 2 && median([4, 1, 2, 3]) == 2.5
    mktempdir() do dir
        function build(name, scale)
            path = joinpath(dir, name)
            open(path, "w") do io
                println(io, "# tree=x")
                println(io, "kernel,eltype,flags,order,ns_min,ns_median")
                for (k, t) in base
                    println(io, join((k..., t * scale(k), t * scale(k) + 1), ','))
                end
            end
            return path
        end
        a = build("a.csv", k -> k[4] == 2 ? 1.21 : 1.0)
        b = build("b.csv", k -> k[4] == 4 ? 1.21 : 1.0)
        c = build("c.csv", k -> 1.0)
        @test read_timings(a)[("gemm!", "Float64", "NN", 2)].ns == 121.0
        # The smallest time over the processes of a build, and the geometric
        # mean over the builds.
        @test tree_times([[a, b]]) == base
        @test tree_times([[a], [c]])[("gemm!", "Float64", "NN", 2)] ≈ 110.0
        @test tree_times([[a], [c]])[("gemm!", "Float64", "NN", 4)] ≈ 100.0
        @test !judge(base, tree_times([[a]]), limits).accepted
        @test judge(base, tree_times([[a, b]]), limits).accepted
        @test judge(base, tree_times([[a], [c]]), limits).accepted
        # The largest ratios between sets of builds of one source.
        redirect_stdout(devnull) do
            @test null_splits([[c], [c], [c], [c]], 2) == (family=1.0, group=1.0, case=1.0)
            worst = null_splits([[a], [c], [c], [c]], 1)
            @test worst.case == 1.21 && worst.group == 1.0 && 1 < worst.family < 1.03
            @test null_splits([[a], [c], [c], [c]], 2).case ≈ 1.1
            @test null_splits([[a, b], [c], [c], [c]], 2).case == 1.0
        end
        @test_throws ErrorException null_splits([[c], [c], [c]], 2)
        # The padding is valid code at the head of the module.
        mkpath(joinpath(dir, "tree", "src"))
        source = joinpath(dir, "tree", "src", "InnerBLAS.jl")
        write(source, "\"\"\"\ndoc\n\"\"\"\nmodule InnerBLAS\nconst X = 1\nend\n")
        pad_tree(joinpath(dir, "tree"), 3)
        padded = read(source, String)
        @test count("x = x * ", padded) == 3
        @test_throws ErrorException pad_tree(joinpath(dir, "tree"), 3)
        m = Module()
        Core.eval(m, Meta.parseall(padded))
        @test Base.invokelatest(m.InnerBLAS.placement_pad, UInt64(1)) isa UInt64
        # The timed grid at one order and type, on operands at fixed offsets.
        out = joinpath(dir, "t.csv")
        time_cases(InnerBLAS, StableRNG(1), shuffle, out, 1e-6, 1; types=(Float64,),
                   orders=(4,))
        timings = read_timings(out)
        @test length(timings) == 4 + 6 + 4 + 2 * 16 + 4 + 4
        @test all(t -> 0 < t.ns <= t.ns_median < Inf, values(timings))
        @test occursin("# image=", read(out, String))
        slab = Slab(1 << 16)
        A, B = matrix!(slab, Float64, 4, 4), matrix!(slab, Float64, 4, 4)
        @test UInt(pointer(A)) % 4096 == 0 && UInt(pointer(B)) % 4096 == 192
        @test_throws ErrorException matrix!(slab, Float64, 1 << 10, 1 << 10)
    end
end
