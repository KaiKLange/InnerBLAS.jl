function image_identity(candidate)
    file = joinpath(dirname(pathof(IB)), "level3", "trmm_packed.jl")
    digest = file_hash(file)
    expected = candidate ? "d635e632fe06508333b608c2f143eea1c94f90a70a183009f26b966fb4e3c883" :
                           file_hash(joinpath(pwd(), "src", "level3", "trmm_packed.jl"))
    @assert digest == expected
    src = realpath(dirname(pathof(IB)))
    @assert src == realpath(joinpath(dirname(dirname(Base.active_project())), "src"))
    @assert image_target() == Sys.CPU_NAME == "apple-m1" && image_threads() == 1
    cache = Base.pkgorigins[Base.PkgId(IB)].cachepath
    if candidate
        @assert startswith(realpath(cache), realpath(first(DEPOT_PATH)) * "/")
        # Apart from the archived diagonal patch, every loaded kernel and
        # extension must come from the same sources as the stock comparator.
        for family in ("src", "ext"), (dir, _, files) in walkdir(joinpath(pwd(),family)), name in files
            path = joinpath(dir,name)
            other = joinpath(dirname(src),relpath(path,pwd()))
            realpath(other) == realpath(file) || @assert file_hash(path) == file_hash(other)
        end
    end
    return Dict("trmm_packed_sha256"=>digest, "native_image_sha256"=>file_hash(Base.ocachefile_from_cachefile(cache)),
                "candidate_image"=>candidate)
end
