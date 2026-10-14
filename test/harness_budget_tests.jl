@testsetup module BudgetHarness
include(joinpath(@__DIR__, "..", "bench", "budget.jl"))
include(joinpath(@__DIR__, "..", "bench", "budget_specializations.jl"))
module Fixture
struct Token{T}
    value::T
end
struct Callable end
(c::Callable)(x) = x + 1
make_closure(value) = i -> value + i
const alias = make_closure
end
end

@testitem "harness: budget workload selection" setup = [BudgetHarness] begin
    const B = BudgetHarness
    opts = B.parse_args(["--eltypes=Float64", "--kernels=^dot\$", "--repeats=1"],
                        String[], B.DEFAULTS)
    @test opts["eltypes"] == ["Float64"]
    @test first.(B.budget_calls(opts)) == ("dot",)
    @test_throws ErrorException B.budget_calls(merge(opts, Dict("kernels" => "no such kernel")))
    @test_throws ErrorException B.budget_calls(merge(opts, Dict("repeats" => 0)))
    @test_throws ErrorException B.budget_calls(merge(opts, Dict("image-threads" => 0)))
    @test_throws ErrorException B.parse_args(["--eltypes="], String[], B.DEFAULTS)
    mktempdir() do depot
        cache = joinpath(depot, "compiled", "v$(VERSION.major).$(VERSION.minor)", "InnerBLAS")
        mkpath(joinpath(cache, "image.dSYM"))
        write(joinpath(cache, "image.dSYM", "debug"), zeros(UInt8, 100))
        write(joinpath(cache, "image.ji"), zeros(UInt8, 7))
        write(joinpath(cache, "image.dylib"), zeros(UInt8, 11))
        @test B.image_bytes(depot) == Dict(".ji" => 7, ".dylib" => 11)
    end
end

@testitem "harness: budget first-call boundaries" setup = [BudgetHarness] begin
    const B = BudgetHarness
    cases = B.matrix_budget_calls()
    @test length(unique(first.(B.CALLS))) == length(B.CALLS)
    @test length(cases) == 20
    for case in cases
        name, call, setup = case
        code = B.budget_first_call_code("Float64", case)
        @test Meta.parseall(code) isa Expr
        @test occursin("t1 = @elapsed " * call, code)
        if occursin("Tuned cold", name)
            @test !occursin("tuned_profile", setup)
            @test !occursin("workspace_size", setup)
        end
    end
end

@testitem "harness: budget counts callable and external specializations" setup = [BudgetHarness] begin
    const B = BudgetHarness
    const F = B.Fixture
    token = Base.invokelatest(F.Token, 3)
    callable = F.Callable()
    closure = Base.invokelatest(F.make_closure, 4)
    @test Base.invokelatest(callable, 2) == 3
    @test Base.invokelatest(Base.ntuple, closure, Val(2)) == (5, 6)
    instances = B.budget_specializations(F)
    for method in (which(F.Token, (Int,)), which(callable, (Int,)), which(closure, (Int,)))
        @test any(mi -> mi.def === method, instances)
    end
    @test any(mi -> mi.def.module === Base && mi.def.name === :ntuple, instances)
    @test B.budget_signature_owned(Tuple{Vector{typeof(token)}}, F)
    @test B.budget_signature_owned(Tuple{Vararg{typeof(token)}}, F)
    @test !B.budget_signature_owned(Tuple{typeof(identity),Int}, F)
    counts = B.budget_specialization_counts(F)
    @test counts["count"] == length(instances)
    @test counts["defined_in_package"] > 0
    @test counts["external_with_package_signature"] > 0
    @test counts["count"] == counts["defined_in_package"] + counts["external_with_package_signature"]
    @test 0 <= counts["with_code_instance"] <= counts["count"]
    @test B.budget_ir_payload("αabc") == ("compressed", 5)
    @test B.budget_ir_payload(UInt8[0, 1, 255]) == ("compressed", 3)
    @test B.budget_ir_payload(nothing) == ("absent", 0)
    @test B.budget_ir_payload(Ref(1)) == ("unknown", 0)
    @test B.budget_ir_payload(first(code_lowered(identity, (Int,)))) == ("uncompressed", 0)
    ir = B.budget_inferred_code(F)
    @test ir["code_instances"] == sum(values(ir["payload_states"]))
    @test ir["code_instances"] == sum(r["code_instances"] for r in ir["method_groups"])
    @test 0 <= ir["unique_compressed_payloads"] <= ir["payload_states"]["compressed"]
    @test 0 <= ir["unique_compressed_bytes"] <= sum(r["compressed_reference_bytes"] for r in ir["method_groups"])
    @test ir["scope"] == "retained_code_instance_inferred_payloads_v1"
    @test ir["julia_version"] == string(VERSION)
end

@testitem "harness: package image section metadata" setup = [BudgetHarness] begin
    const B = BudgetHarness
    macho = "Segment __TEXT: 128\n\tSection __text: 96\nSegment __DATA: 64\n\tSection __bss: 32 (zerofill)\n"
    sysv = "section size addr\n.text 96 4096\n.bss 32 8192\nTotal 128\n"
    @test B.parse_image_sections(macho, :mach_o) ==
          [Dict("section"=>"__TEXT/__text", "bytes"=>96), Dict("section"=>"__DATA/__bss", "bytes"=>32)]
    @test B.parse_image_sections(sysv, :sysv) ==
          [Dict("section"=>".text", "bytes"=>96), Dict("section"=>".bss", "bytes"=>32)]
    @test isempty(B.parse_image_sections(macho * macho, :mach_o))
    @test isempty(B.parse_image_sections("unrecognized", :sysv))
    @test_throws ArgumentError B.parse_image_sections(sysv, :other)
    mktempdir() do depot
        dir = joinpath(depot, "compiled", "v$(VERSION.major).$(VERSION.minor)", "InnerBLAS")
        mkpath(joinpath(dir, "ignored.dSYM"))
        write(joinpath(dir, "image.dylib"), "fixture")
        write(joinpath(dir, "image.ji"), "fixture")
        observed = only(B.image_sections(depot; find_tool=_ -> "size", read_output=_ -> macho, format=:mach_o))
        @test observed["status"] == "observed"
        @test length(observed["sections"]) == 2
        unknown = only(B.image_sections(depot; find_tool=_ -> nothing))
        @test unknown["status"] == "unknown" && !haskey(unknown, "sections")
        failed = only(B.image_sections(depot; find_tool=_ -> "size", read_output=_ -> error("failure")))
        @test failed["status"] == "unknown" && failed["reason"] == "size tool failed"
    end
end
