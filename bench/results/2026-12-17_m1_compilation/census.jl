# Julia 1.13, uncompressed package images. Inspect the loaded image before any probes.
using InnerBLAS, SHA, TOML
include(joinpath(pwd(), "bench", "common.jl"))
const DL = Base.Libc.Libdl

function census()
    cache = Base.pkgorigins[Base.PkgId(InnerBLAS)].cachepath
    lib = Base.ocachefile_from_cachefile(cache)
    @assert startswith(realpath(lib), realpath(first(DEPOT_PATH)) * "/")
    @assert image_threads() == 1 && image_target() == Sys.CPU_NAME == "apple-m1"
    handle = DL.dlopen(lib)
    lo = UInt(DL.dlsym(handle, :jl_system_image_data))
    bytes = unsafe_load(Ptr{Csize_t}(DL.dlsym(handle, :jl_system_image_size)))
    @assert 0 < bytes <= filesize(lib)
    address(x) = UInt(ccall(:jl_value_ptr, Ptr{Cvoid}, (Any,), x))
    in_image(x) = lo <= address(x) < lo + bytes

    # Count each serialized string once by address, even across specializations.
    # Group totals count references, so shared strings can appear more than once.
    seen = Set{UInt}()
    payloads = Dict{UInt,Int}()
    files = Dict{String,Int}()
    methods = Dict{String,Int}()
    counts = Dict{String,Int}()
    Base.visit(Core.methodtable) do m
        m isa Method || return
        for mi in Base.specializations(m)
            mi isa Core.MethodInstance && isdefined(mi, :cache) || continue
            ci = mi.cache
            while ci isa Core.CodeInstance && !(address(ci) in seen)
                if in_image(ci)
                    push!(seen, address(ci))
                    if isdefined(ci, :inferred) && ci.inferred isa String && in_image(ci.inferred)
                        ir = ci.inferred
                        payloads[address(ir)] = sizeof(ir)
                        file = string(m.file)
                        file = occursin("/InnerBLAS.jl/src/", file) ?
                            last(split(file, "/InnerBLAS.jl/src/")) : string(m.module)
                        name = string(m.module, ".", m.name)
                        files[file] = get(files, file, 0) + sizeof(ir)
                        methods[name] = get(methods, name, 0) + sizeof(ir)
                        counts[name] = get(counts, name, 0) + 1
                    end
                end
                isdefined(ci, :next) || break
                ci = ci.next
            end
        end
    end
    sections = read(`size -m $lib`, String)
    section(name) = parse(Int, only(match(Regex("Section " * name * ": +([0-9]+)"), sections).captures))
    bundle = lib * ".dSYM"
    debug = isdir(bundle) ? sum(filesize(joinpath(dir, f)) for
        (dir, _, names) in walkdir(bundle) for f in names) : 0
    return Dict("target"=>image_target(), "julia"=>string(VERSION), "threads"=>image_threads(),
        "source_tree"=>readchomp(`git rev-parse HEAD:src`), "coverage"=>string.(collect(InnerBLAS.PRECOMPILE_TYPES)),
        "image_sha256"=>file_hash(lib), "library"=>filesize(lib), "metadata"=>filesize(cache),
        "debug"=>debug, "text"=>section("__text"), "data"=>section("__data"),
        "serialized"=>Int(bytes), "code_instances"=>length(seen), "payloads"=>length(payloads),
        "ir_bytes"=>sum(values(payloads)), "reference_bytes"=>sum(values(files)),
        "by_file"=>files, "by_method"=>methods, "references"=>counts)
end

TOML.print(stdout, census(); sorted=true)
