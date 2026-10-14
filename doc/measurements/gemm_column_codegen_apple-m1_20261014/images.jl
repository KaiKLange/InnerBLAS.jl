using TOML, SHA
const ROOT = normpath(joinpath(@__DIR__, "..", "..", ".."))
const PATCH = joinpath(@__DIR__, "columns.patch")
const EXPECTED = TOML.parsefile(joinpath(@__DIR__, "baseline.toml"))["baseline_tile_sha256"]
# Run after applying columns.patch. Each child builds its own package cache;
# dependencies remain available from the parent depots.
for label in ("baseline", "columns")
    mktempdir() do dir
        cp(joinpath(ROOT, "src"), joinpath(dir, "src"))
        for file in ("Project.toml", "Manifest.toml")
            cp(joinpath(ROOT, file), joinpath(dir, file))
        end
        if label == "baseline"
            run(pipeline(Cmd(`patch --batch -R -p1 -i $PATCH`; dir); stdout=devnull))
            @assert bytes2hex(sha256(read(joinpath(dir, "src/level3/gemm/tile.jl")))) == EXPECTED
        end
        output = joinpath(@__DIR__, "image_" * label * ".toml")
        code = """
        using TOML, SHA
        elapsed = @elapsed Base.compilecache(Base.identify_package("InnerBLAS"))
        using InnerBLAS
        origin = Base.pkgorigins[Base.PkgId(InnerBLAS)]
        cache = origin.cachepath
        native = Base.ocachefile_from_cachefile(cache)
        result = Dict("julia" => string(VERSION), "cpu" => Sys.CPU_NAME,
            "precompile_seconds" => elapsed, "ji_bytes" => filesize(cache),
            "native_bytes" => filesize(native), "requested_image_threads" => 1,
            "observed_image_threads" => "unknown", "bounds_check" => Int(Base.JLOptions().check_bounds),
            "tile_sha256" => bytes2hex(sha256(read($(repr(joinpath(dir, "src/level3/gemm/tile.jl")))))),
            "manifest_sha256" => bytes2hex(sha256(read($(repr(joinpath(dir, "Manifest.toml")))))),
            "script_sha256" => $(repr(bytes2hex(sha256(read(@__FILE__))))))
        open($(repr(output)), "w") do io; TOML.print(io, result; sorted=true); end
        """
        cmd = `$(Base.julia_cmd()) --startup-file=no --check-bounds=auto --project=$dir -e $code`
        depot = joinpath(dir, "depot")
        run(addenv(cmd, "JULIA_DEPOT_PATH" => join([depot; DEPOT_PATH], ':'),
                   "JULIA_IMAGE_THREADS" => "1", "JULIA_NUM_THREADS" => "1",
                   "OPENBLAS_NUM_THREADS" => "1"))
    end
end
