# Count the serialized inferred-IR strings reached from code instances in this image.
using InnerBLAS, Libdl, SHA, TOML
function census()
    cache = Base.pkgorigins[Base.PkgId(InnerBLAS)].cachepath
    lib = Base.ocachefile_from_cachefile(cache)
    arm = first(split(basename(only(ARGS)), "-"))
    root = realpath(dirname(dirname(pathof(InnerBLAS))))
    @assert root == realpath(dirname(dirname(Base.active_project())))
    revision = readchomp(`git -C $root rev-parse HEAD`)
    patch = read(`git -C $root diff HEAD`)
    @assert patch == (arm == "base" ? UInt8[] : read(joinpath(@__DIR__, arm * ".patch")))
    target = only(Base.parse_image_targets(Base.parse_cache_header(cache)[6])).name
    @assert target == Sys.CPU_NAME == "apple-m1"
    handle = dlopen(lib)
    lo = UInt(dlsym(handle,:jl_system_image_data))
    bytes = unsafe_load(Ptr{Csize_t}(dlsym(handle,:jl_system_image_size)))
    @assert 0 < bytes <= filesize(lib)
    total = trsm = gemm_dots = 0
    widths = Dict{String,Int}()
    Base.visit(Core.methodtable) do method
        for mi in Base.specializations(method)
            mi === nothing && continue
            isdefined(mi,:cache) || continue
            ci = mi.cache
            while true
                address = UInt(ccall(:jl_value_ptr,Ptr{Cvoid},(Any,),ci))
                if lo <= address < lo + bytes && ci.inferred isa String
                    n = sizeof(ci.inferred)
                    total += n
                    file = string(method.file)
                    if endswith(file,"/level3/trsm/tile.jl")
                        trsm += n
                        if method.name in (:trsm_solve_left!,:trsm_tile_accumulate,:trsm_tile_sum)
                            width = Base.unwrap_unionall(mi.specTypes).parameters[4]
                            if width isa DataType && width <: Val
                                k = string(only(width.parameters))
                                widths[k] = get(widths,k,0) + n
                            end
                        end
                    elseif endswith(file,"/level3/gemm/dots.jl")
                        gemm_dots += n
                    end
                end
                isdefined(ci,:next) || break
                ci = ci.next
            end
        end
    end
    bundle = lib * ".dSYM"
    debug_bytes = sum(filesize(joinpath(dir,file)) for (dir,_,files) in walkdir(bundle) for file in files)
    return Dict("debug_bundle_bytes"=>debug_bytes, "variant"=>arm, "revision"=>revision, "target"=>target, "julia"=>string(VERSION),
                "patch_sha256"=>bytes2hex(sha256(patch)), "script_sha256"=>bytes2hex(open(sha256,@__FILE__)),
                "image_sha256"=>bytes2hex(open(sha256,lib)), "library_bytes"=>filesize(lib),
                "cache_bytes"=>filesize(cache), "serialized_image_bytes"=>Int(bytes),
                "inferred_string_bytes"=>total,"trsm_tile_bytes"=>trsm,
                "gemm_dots_bytes"=>gemm_dots,"three_trsm_methods_by_width"=>widths)
end
open(io -> TOML.print(io,census()),only(ARGS),"w")
