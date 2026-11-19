@testitem "guard pages: operand reads stay within storage" tags = [:other, :guard] begin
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

@testitem "guard pages: quick paths do not write output" tags = [:other, :guard] begin
    if Sys.islinux() || Sys.isapple()
        script = joinpath(@__DIR__, "support", "no_write_checks.jl")
        project = dirname(Base.active_project())
        cmd = `$(Base.julia_cmd()) --startup-file=no --check-bounds=yes --project=$project $script`
        @test success(pipeline(cmd; stdout=stdout, stderr=stderr))
    else
        @test_skip "guard pages require Linux or macOS"
    end
end

@testitem "guard pages: kernels with a triangle use only its elements" tags = [:other, :guard] begin
    if Sys.islinux() || Sys.isapple()
        # The elements outside the triangle lie on inaccessible pages.
        script = joinpath(@__DIR__, "support", "triangle_guard_checks.jl")
        project = dirname(Base.active_project())
        cmd = `$(Base.julia_cmd()) --startup-file=no --check-bounds=yes --project=$project $script all`
        @test success(pipeline(cmd; stdout=stdout, stderr=stderr))
    else
        @test_skip "guard pages require Linux or macOS"
    end
end

@testitem "guard pages: congruences use only the elements of their triangles" tags = [:other, :guard] begin
    if Sys.islinux() || Sys.isapple()
        script = joinpath(@__DIR__, "support", "triangle_guard_checks.jl")
        project = dirname(Base.active_project())
        cmd = `$(Base.julia_cmd()) --startup-file=no --check-bounds=yes --project=$project $script congruence`
        @test success(pipeline(cmd; stdout=stdout, stderr=stderr))
    else
        @test_skip "guard pages require Linux or macOS"
    end
end

@testitem "guard pages: triangle sweep congruence" tags = [:sweep, :other, :guard] begin
    if Sys.islinux() || Sys.isapple()
        script = joinpath(@__DIR__, "support", "triangle_guard_checks.jl")
        project = dirname(Base.active_project())
        cmd = `$(Base.julia_cmd()) --startup-file=no --check-bounds=yes --project=$project $script congruence --sweep`
        @test success(pipeline(cmd; stdout=stdout, stderr=stderr))
    else
        @test_skip "guard pages require Linux or macOS"
    end
end

@testitem "guard pages: triangle sweep symv" tags = [:sweep, :other, :guard] begin
    if Sys.islinux() || Sys.isapple()
        script = joinpath(@__DIR__, "support", "triangle_guard_checks.jl")
        project = dirname(Base.active_project())
        cmd = `$(Base.julia_cmd()) --startup-file=no --check-bounds=yes --project=$project $script symv --sweep`
        @test success(pipeline(cmd; stdout=stdout, stderr=stderr))
    else
        @test_skip "guard pages require Linux or macOS"
    end
end

@testitem "guard pages: triangle sweep rank_updates" tags = [:sweep, :other, :guard] begin
    if Sys.islinux() || Sys.isapple()
        script = joinpath(@__DIR__, "support", "triangle_guard_checks.jl")
        project = dirname(Base.active_project())
        cmd = `$(Base.julia_cmd()) --startup-file=no --check-bounds=yes --project=$project $script rank_updates --sweep`
        @test success(pipeline(cmd; stdout=stdout, stderr=stderr))
    else
        @test_skip "guard pages require Linux or macOS"
    end
end

@testitem "guard pages: triangle sweep triangular_vectors" tags = [:sweep, :other, :guard] begin
    if Sys.islinux() || Sys.isapple()
        script = joinpath(@__DIR__, "support", "triangle_guard_checks.jl")
        project = dirname(Base.active_project())
        cmd = `$(Base.julia_cmd()) --startup-file=no --check-bounds=yes --project=$project $script triangular_vectors --sweep`
        @test success(pipeline(cmd; stdout=stdout, stderr=stderr))
    else
        @test_skip "guard pages require Linux or macOS"
    end
end

@testitem "guard pages: triangle sweep structured_products" tags = [:sweep, :other, :guard] begin
    if Sys.islinux() || Sys.isapple()
        script = joinpath(@__DIR__, "support", "triangle_guard_checks.jl")
        project = dirname(Base.active_project())
        cmd = `$(Base.julia_cmd()) --startup-file=no --check-bounds=yes --project=$project $script structured_products --sweep`
        @test success(pipeline(cmd; stdout=stdout, stderr=stderr))
    else
        @test_skip "guard pages require Linux or macOS"
    end
end

@testitem "guard pages: triangle sweep rank_products" tags = [:sweep, :other, :guard] begin
    if Sys.islinux() || Sys.isapple()
        script = joinpath(@__DIR__, "support", "triangle_guard_checks.jl")
        project = dirname(Base.active_project())
        cmd = `$(Base.julia_cmd()) --startup-file=no --check-bounds=yes --project=$project $script rank_products --sweep`
        @test success(pipeline(cmd; stdout=stdout, stderr=stderr))
    else
        @test_skip "guard pages require Linux or macOS"
    end
end

@testitem "guard pages: triangle sweep factors" tags = [:sweep, :other, :guard] begin
    if Sys.islinux() || Sys.isapple()
        script = joinpath(@__DIR__, "support", "triangle_guard_checks.jl")
        project = dirname(Base.active_project())
        cmd = `$(Base.julia_cmd()) --startup-file=no --check-bounds=yes --project=$project $script factors --sweep`
        @test success(pipeline(cmd; stdout=stdout, stderr=stderr))
    else
        @test_skip "guard pages require Linux or macOS"
    end
end

@testitem "guard pages: triangle sweep generalized" tags = [:sweep, :other, :guard] begin
    if Sys.islinux() || Sys.isapple()
        script = joinpath(@__DIR__, "support", "triangle_guard_checks.jl")
        project = dirname(Base.active_project())
        cmd = `$(Base.julia_cmd()) --startup-file=no --check-bounds=yes --project=$project $script generalized --sweep`
        @test success(pipeline(cmd; stdout=stdout, stderr=stderr))
    else
        @test_skip "guard pages require Linux or macOS"
    end
end
