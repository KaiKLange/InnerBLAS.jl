@testitem "dot: explicit realigned widths, offsets and guard pages" tags = [:other, :guard] begin
    if Sys.islinux() || Sys.isapple()
        # Pointer boundary failures stay in the subprocess.
        script = joinpath(@__DIR__, "support", "realigned_dot_checks.jl")
        project = dirname(Base.active_project())
        cmd = `$(Base.julia_cmd()) --startup-file=no --check-bounds=yes --project=$project $script`
        @test success(pipeline(cmd; stdout=stdout, stderr=stderr))
    else
        @test_skip "guard pages require Linux or macOS"
    end
end
