# Run one archived study against the package image of a private tree.
# Arguments: backend (openblas or mkl), study file, then the study's own.
backend = popfirst!(ARGS)
file = popfirst!(ARGS)
backend == "mkl" && @eval using MKL
using InnerBLAS
let p = Base.pkgorigins[Base.PkgId(InnerBLAS)].cachepath
    targets = [x.name for x in Base.parse_image_targets(Base.parse_cache_header(p)[6])]
    println(stderr, "source ", pathof(InnerBLAS), " image ", p, " targets ", targets,
            " revision ", strip(read(joinpath(dirname(dirname(pathof(InnerBLAS))), "REVISION"), String)))
end
include(file)
# The December 19 study starts itself only as the program file.
basename(file) == "study.jl" && basename(dirname(file)) == "2026-12-19_m1_projection" && study(ARGS[1], parse(Int, ARGS[2]))
