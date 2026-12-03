# Call forms and layouts of the harness: level 2 cases with strided and
# generic vectors, level 3 cases without workspace, TRMM with workspace, the
# default GEQRF beside the blocked one, the TRSM suite and the placement mark
# of working sets near a cache capacity.

@testsetup module HarnessForms
const BENCH = joinpath(@__DIR__, "..", "bench")
include(joinpath(BENCH, "common.jl"))
include(joinpath(BENCH, "model.jl"))
include(joinpath(BENCH, "backends.jl"))
include(joinpath(BENCH, "kernels.jl"))
include(joinpath(BENCH, "check.jl"))
module Report
include(joinpath(@__DIR__, "..", "bench", "report.jl"))
end

# Load a suite file into its own module with the harness's case types.
function suite_cases(name; quick, eltypes)
    suite = Module()
    for symbol in names(@__MODULE__; all=true)
        (symbol === :Case || endswith(string(symbol), "Kernel")) || continue
        Core.eval(suite, :(const $symbol = $(getfield(@__MODULE__, symbol))))
    end
    Base.include(suite, joinpath(BENCH, "suites", name * ".jl"))
    make = Base.invokelatest(getfield, suite, :cases)
    return Base.invokelatest(make; quick, eltypes)
end
end

@testitem "harness: strided and generic level 2 vectors" tags = [:other] setup = [HarnessForms] begin
    using StableRNGs, LinearAlgebra
    const H = HarnessForms
    BLAS.set_num_threads(1)
    rng = StableRNG(5)
    for T in (Float32, ComplexF64), (step, offset, generic) in ((2, 1, false), (1, 0, true))
        layout = (; stride=step, offset, generic)
        cases = H.Case[]
        for trans in (T <: Complex ? ('N', 'C') : ('N', 'T')), beta in (0.0, -1.3)
            push!(cases, H.Case(H.GemvKernel(trans), T, 9, 7; alpha=0.7, beta, layout...))
        end
        push!(cases, H.Case(H.GerKernel(false), T, 9, 7; alpha=0.7, layout...))
        for uplo in ('U', 'L'), herm in (T <: Complex ? (false, true) : (false,))
            push!(cases, H.Case(H.SymvKernel(herm, uplo), T, 9, 9; alpha=0.7, beta=-1.3,
                                layout...))
            push!(cases, H.Case(H.SyrKernel(herm, uplo), T, 9, 9; alpha=0.7, layout...))
            push!(cases, H.Case(H.Syr2Kernel(herm, uplo), T, 9, 9; alpha=0.7, layout...))
        end
        for solve in (false, true)
            push!(cases, H.Case(H.TriangularVectorKernel(solve, 'L', 'N', 'N'), T, 9, 9;
                                layout...))
        end
        for c in cases
            for b in (H.InnerBLASBackend(), H.OpenBLASBackend())
                ops = H.make_operands(c, rng)
                # Every vector that the kernel receives has the case's layout.
                for key in (:x, :y)
                    haskey(ops, key) || continue
                    v = ops[key]
                    @test (v isa H.GenericVector) == generic
                    generic || @test stride(v, 1) == step
                end
                result = H.call!(b, c, H.restore!(c, ops))
                @test H.check(b, c, ops, result).passed
                # Batches copy the output with its layout.
                copied = H.with_output_copy(c, ops)
                if c.kernel isa Union{H.GemvKernel,H.SymvKernel}
                    @test typeof(copied.y) == typeof(ops.y)
                    @test !Base.mightalias(copied.y, ops.y)
                end
            end
            fields = H.case_fields(c)
            @test get(fields, "layout", "") == (generic ? "generic" : "")
            @test fields["stride"] == step && fields["offset"] == offset
            @test generic == occursin("generic", H.Report.case_label(fields))
        end
    end
    # Unit-stride cases at offset 0 draw the values of earlier records.
    c = H.Case(H.GemvKernel('N'), Float64, 5, 4)
    ops = H.make_operands(c, StableRNG(3))
    rng = StableRNG(3)
    A = H.stable_randn(rng, Float64, 5, 4)
    @test ops.A == A && ops.x == H.stable_randn(rng, Float64, 4) && ops.x isa Vector
end

@testitem "harness: level 3 calls with and without workspace" tags = [:other, :allocation] setup = [HarnessForms] begin
    using StableRNGs, LinearAlgebra
    const H = HarnessForms
    BLAS.set_num_threads(1)
    for T in (Float64, ComplexF32)
        cases = [H.Case(H.GemmKernel('T', 'N', 70), T, 65, 66; alpha=1.0, beta=0.5),
                 H.Case(H.SyrkKernel(false, 'L', 'N', 70), T, 66, 66; alpha=1.0, beta=0.5),
                 H.Case(H.SymmKernel(false, 'L', 'U'), T, 70, 9; alpha=1.0, beta=0.5),
                 H.Case(H.TrsmKernel('L', 'L', 'N', 'N'), T, 70, 9; alpha=0.7),
                 H.Case(H.PotrfKernel('L'), T, 70, 70), H.Case(H.GetrfKernel(), T, 70, 70),
                 H.Case(H.GeqrfKernel(), T, 70, 40), H.Case(H.GeqrfKernel(false), T, 70, 40),
                 H.Case(H.GemvKernel('N'), T, 9, 7; alpha=0.7, beta=-1.3)]
        for side in ('L', 'R'), trans in ('N', 'T')
            push!(cases, H.Case(H.TrmmKernel(side, 'U', trans, 'N'), T, 70, 66; alpha=0.7))
        end
        for c in cases, b in (H.InnerBLASBackend(), H.OpenBLASBackend())
            d = H.without_workspace(c)
            # Blocked QR requires a workspace, so its case takes the default form.
            kernel = c.kernel isa H.GeqrfKernel ? H.GeqrfKernel(false) : c.kernel
            @test c.workspace && !d.workspace && d.kernel == kernel && d.alpha == c.alpha
            @test H.case_fields(d)["workspace"] == "none" &&
                  !haskey(H.case_fields(c), "workspace")
            @test H.Report.case_key(H.case_fields(c)) != H.Report.case_key(H.case_fields(d))
            @test occursin(" no workspace", H.Report.case_label(H.case_fields(d)))
            for x in (c, d)
                ops = H.make_operands(x, StableRNG(7))
                @test H.case_workspace(x, ops) === (x.workspace ? ops.ws : nothing)
                result = H.call!(b, x, H.restore!(x, ops))
                @test H.check(b, x, ops, result).passed
            end
        end
    end
    # The two GEQRF forms record their own algorithm and identity.
    blocked = H.Case(H.GeqrfKernel(), Float64, 8, 8)
    default = H.Case(H.GeqrfKernel(false), Float64, 8, 8)
    @test H.case_algorithm(blocked) == InnerBLAS.blocked_geqrf(Float64)
    @test H.case_algorithm(default) ==
          InnerBLAS.default_algorithm(InnerBLAS.geqrf!, zeros(8, 8), zeros(8))
    @test !haskey(H.case_fields(blocked), "form") && H.case_fields(default)["form"] == "default"
    @test endswith(H.Report.case_label(H.case_fields(default)), " default")
    # The timed calls of both forms allocate nothing, so their rows are kept.
    timed_bytes(b, c, ops) = @allocated H.call!(b, c, H.restore!(c, ops))
    for c in (blocked, default), b in (H.InnerBLASBackend(), H.OpenBLASBackend())
        ops = H.make_operands(c, StableRNG(3))
        timed_bytes(b, c, ops)
        @test timed_bytes(b, c, ops) == 0
    end
    # The TRMM case carries the workspace of the default algorithm.
    c = H.Case(H.TrmmKernel('L', 'L', 'N', 'N'), Float64, 200, 8)
    @test length(H.make_operands(c, StableRNG(1)).ws) ==
          InnerBLAS.trmm_workspace_size(Float64, 'L', 200, 8)
end

@testitem "harness: TRSM and extended level 2 suites" tags = [:other] setup = [HarnessForms] begin
    const H = HarnessForms
    types = [Float32, ComplexF64]
    for quick in (true, false)
        trsm = H.suite_cases("trsm"; quick, eltypes=types)
        @test all(c -> c.kernel isa H.TrsmKernel, trsm)
        for T in types
            selected = filter(c -> H.eltype_of(c) == T, trsm)
            @test any(c -> c.kernel.side == 'R', selected) && any(c -> c.m != c.n, selected)
            @test any(c -> c.kernel.trans == (T <: Complex ? 'C' : 'T'), selected)
        end
        for name in ("level2", "level2_focus")
            list = H.suite_cases(name; quick, eltypes=types)
            for T in types, K in (H.GemvKernel, H.GerKernel, H.SymvKernel, H.SyrKernel,
                                  H.Syr2Kernel, H.TriangularVectorKernel)
                selected = filter(c -> H.eltype_of(c) == T && c.kernel isa K, list)
                @test any(c -> c.generic, selected)
                @test any(c -> c.stride == 2, selected)
            end
            # A stored shape with an odd column count, used transposed.
            @test any(c -> c.kernel isa H.GemvKernel && c.kernel.trans == 'T' && c.n == 64 &&
                           c.m == 7, list)
        end
    end
end

@testitem "harness: working sets near a cache capacity" tags = [:other] setup = [HarnessForms] begin
    const H = HarnessForms
    levels = [Dict{String,Any}("name" => "L1", "bytes" => 2^15, "shared_by" => 1),
              Dict{String,Any}("name" => "L2", "bytes" => 2^20, "shared_by" => 1),
              Dict{String,Any}("name" => "L3", "bytes" => 2^23, "shared_by" => 8)]
    m = H.Machine(Dict{String,Dict{Int,Float64}}(), levels,
                  Dict{Int,Dict{String,Dict{String,Float64}}}(),
                  Dict{Int,Dict{String,Vector{Tuple{Float64,Float64}}}}(), 5e-8)
    bw = "bandwidth"
    @test !H.placement_sensitive(m, bw, 2^15, 1)
    @test !H.placement_sensitive(m, bw, 2^19, 1)
    @test H.placement_sensitive(m, bw, 2^20, 1) && H.placement_sensitive(m, bw, 2^20 + 16, 1)
    @test !H.placement_sensitive(m, bw, 2^21, 1)
    @test H.placement_sensitive(m, bw, 2^23, 1) && H.placement_sensitive(m, bw, 2^20, 8)
    # Compute-bound and latency-bound rows keep their ratios at every footprint.
    @test !H.placement_sensitive(m, "compute", 2^20, 1)
    @test !H.placement_sensitive(m, "latency", 2^20, 1)
    # The report marks such a row and leaves its pair out of the ratios.
    rows(t; flag=false) = [Dict{String,Any}(
        "kernel" => "dot", "eltype" => "Float64", "m" => 0, "n" => 8, "stride" => 1,
        "offset" => 0, "beta" => "0.0", "seconds_min" => t, "class" => "bandwidth",
        "level" => "L2", "check_passed" => true, "allocated" => false, "check_flag" => "ok",
        "input_index" => 1, (flag ? ("placement_sensitive" => true,) : ())...)]
    cases = Dict{Any,Dict{String,Any}}(
        1 => Dict("innerblas p1" => only(rows(2e-6; flag=true)),
                  "openblas p1" => only(rows(1e-6))))
    r = H.Report.time_ratios(cases, "openblas")
    @test isempty(r.ratios) && r.excluded == Dict("placement" => 1)
    @test occursin("near a cache capacity", H.Report.excluded_note(r.excluded))
    row = merge(only(rows(2e-6; flag=true)), Dict{String,Any}(
        "useful_gbytes_per_second" => 1.0, "roofline_fraction" => 0.5))
    @test endswith(H.Report.headline(row), "≈")
end
