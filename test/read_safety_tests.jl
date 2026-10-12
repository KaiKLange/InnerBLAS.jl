@testitem "guard pages: operand reads stay within storage" begin
    if Sys.islinux() || Sys.isapple()
        # A pointer overread terminates the child; it cannot corrupt the runner.
        script = joinpath(@__DIR__, "support", "guard_page_checks.jl")
        project = dirname(Base.active_project())
        cmd = `$(Base.julia_cmd()) --startup-file=no --check-bounds=yes --project=$project $script`
        @test success(pipeline(cmd; stdout=stdout, stderr=stderr))
    else
        @test_skip "guard pages require Linux or macOS"
    end
end
