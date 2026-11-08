# Explicit cache-block and packing-threshold sweep, one process at a time.
# julia -t2 --project=bench bench/tune_gemm.jl Float64 --callers=1,2 --quick
const GEMM_TUNER_LOAD_SECONDS = @elapsed include("matrix_callers.jl")

function sweep_positive_list(values, name)
    result = tryparse.(Int, values)
    all(x -> x !== nothing && x > 0, result) ||
        throw(ArgumentError("--$name needs positive Int values"))
    allunique(result) || throw(ArgumentError("--$name values must be unique"))
    isempty(result) && throw(ArgumentError("--$name must not be empty"))
    return Int[x for x in result]
end

function sweep_flags(values)
    flags = Tuple{Char,Char}[]
    for value in values
        parts = split(value, '/')
        length(parts) == 2 && all(x -> x in ("N", "T", "C"), parts) ||
            throw(ArgumentError("--flags needs pairs such as N/N,T/N,C/N"))
        pair = (only(parts[1]), only(parts[2]))
        pair in flags && throw(ArgumentError("--flags pairs must be unique"))
        push!(flags, pair)
    end
    isempty(flags) && throw(ArgumentError("--flags must not be empty"))
    return flags
end

function sweep_shapes(values)
    shapes = NTuple{3,Int}[]
    for value in values
        dims = split(value, 'x')
        length(dims) == 3 || throw(ArgumentError("--shapes needs m x n x k without spaces"))
        parsed = tryparse.(Int, dims)
        all(x -> x !== nothing && x > 0, parsed) ||
            throw(ArgumentError("--shapes needs positive Int dimensions"))
        shape = Tuple(Int[x for x in parsed])
        shape in shapes && throw(ArgumentError("--shapes must be unique"))
        push!(shapes, shape)
    end
    isempty(shapes) && throw(ArgumentError("--shapes must not be empty"))
    return shapes
end

function sweep_algorithm(base::IB.BySize, mc, kc, nc, threshold)
    p = typeof(base.packed)(mc, kc, nc)
    if threshold == "profile"
        return IB.BySize(base.unpacked, p, base.a_columns, base.a_rows, base.both,
                         base.trsm, base.trsm_transposed, base.rank_k, base.rank_k_transposed,
                         base.rank_k_small, base.strides)
    end
    work = if threshold == "packed"
        0
    elseif threshold == "unpacked"
        typemax(Int)
    elseif startswith(threshold, "work:")
        value = tryparse(Int, threshold[6:end])
        value !== nothing && value >= 0 ||
            throw(ArgumentError("work thresholds need a nonnegative Int"))
        value
    else
        throw(ArgumentError("threshold must be profile, packed, unpacked or work:N"))
    end
    t = IB.PackThreshold(0, 0, 0, work)
    return IB.BySize(base.unpacked, p, t, t, t, base.trsm, base.trsm_transposed, t, t)
end

function sweep_variants(T, opts)
    profile = Symbol(opts["profile"])
    profile in (:default, :avx2, :avx512, :neon) ||
        throw(ArgumentError("unknown register profile: $profile"))
    base = IB.gemm_profile(T, profile).bysize
    mc = sweep_positive_list(opts["mc"], "mc")
    kc = sweep_positive_list(opts["kc"], "kc")
    nc = sweep_positive_list(opts["nc"], "nc")
    thresholds = opts["thresholds"]
    !isempty(thresholds) && allunique(thresholds) ||
        throw(ArgumentError("--thresholds must be nonempty and unique"))
    variants = FocusVariant[FocusVariant("baseline-$profile", base, true)]
    for m in mc, k in kc, n in nc, threshold in thresholds
        alg = sweep_algorithm(base, m, k, n, threshold)
        name = "mc$m-kc$k-nc$n-$threshold"
        push!(variants, FocusVariant(name, alg, true))
    end
    return variants
end

function sweep_cases(T, opts)
    shapes = sweep_shapes(opts["shapes"])
    flags = sweep_flags(opts["flags"])
    return [Case(GemmKernel(a, b, k), T, m, n; alpha=0.7, beta=-0.3)
            for (m, n, k) in shapes for (a, b) in flags]
end

function sweep_image_files()
    id = Base.identify_package("InnerBLAS")
    origin = get(Base.pkgorigins, id, nothing)
    cache = origin === nothing ? nothing : origin.cachepath
    cache === nothing && return Dict{String,Any}("available"=>false)
    native = Base.ocachefile_from_cachefile(cache)
    return Dict{String,Any}("available"=>true, "cache_bytes"=>filesize(cache),
        "native_bytes"=>isfile(native) ? filesize(native) : 0,
        "scope"=>"loaded_cache_and_native_image_excluding_debug_bundles")
end

function tune_gemm_options(args)
    opts = parse_args(args, ["type"], Dict{String,Any}(
        "profile"=>"default", "mc"=>["96", "192"], "kc"=>["128", "256"],
        "nc"=>["128", "256"], "thresholds"=>["profile", "packed", "unpacked"],
        "callers"=>["1"], "flags"=>["N/N", "T/N", "T/T"],
        "shapes"=>["31x31x31", "64x64x64", "127x129x257", "256x256x256",
                    "17x23x513", "512x32x256", "32x512x256",
                    "512x512x512", "1024x1024x1024"],
        "layout"=>"dense", "rounds"=>30, "study-passes"=>3, "seconds"=>2e-4,
        "quick"=>false, "dry-run"=>false))
    opts["type"] in ("Float32", "Float64", "ComplexF32", "ComplexF64") ||
        throw(ArgumentError("type must be Float32, Float64, ComplexF32 or ComplexF64"))
    opts["study-passes"] >= 1 || throw(ArgumentError("--study-passes must be positive"))
    opts["layout"] in ("dense", "padded", "strided-a", "strided-b", "strided-ab") ||
        throw(ArgumentError("unknown layout: $(opts["layout"])"))
    if opts["quick"]
        for (key, value) in (("mc", ["96"]), ("kc", ["128", "256"]), ("nc", ["128"]),
                             ("shapes", ["31x31x31", "127x129x257", "17x23x513"]))
            any(a -> startswith(a, "--$key="), args) || (opts[key] = value)
        end
    end
    return opts
end

function tune_gemm_main(args)
    opts = tune_gemm_options(args)
    T = getfield(Base, Symbol(opts["type"]))
    callers = sweep_positive_list(opts["callers"], "callers")
    maximum(callers) <= Threads.nthreads() ||
        throw(ArgumentError("caller counts need at least $(maximum(callers)) Julia threads"))
    variants = sweep_variants(T, opts)
    cases = sweep_cases(T, opts)
    if opts["dry-run"]
        println("$(length(cases)) cases, $(length(variants)) algorithms, callers=$callers")
        for b in variants
            println(b.name, ": ", b.alg)
        end
        return String[]
    end
    extra = Dict{String,Any}("cache_block_sweep"=>true, "profile"=>opts["profile"],
        "threshold_candidates"=>opts["thresholds"], "kc_changes_association"=>true,
        "load_seconds"=>GEMM_TUNER_LOAD_SECONDS, "loaded_image"=>sweep_image_files(),
        "compilation_scope"=>"first_call_and_worker_preparation_in_case_order")
    paths = String[]
    for count in callers
        path = matrix_callers_main([string(count), opts["layout"], opts["type"]];
            make_cases=_ -> cases, make_variants=_ -> variants, suite="gemm-cache-sweep",
            rounds=opts["rounds"], passes=opts["study-passes"],
            seconds_per_round=opts["seconds"], quick=opts["quick"], extra)
        push!(paths, path)
    end
    return paths
end

abspath(PROGRAM_FILE) == @__FILE__() && tune_gemm_main(ARGS)
