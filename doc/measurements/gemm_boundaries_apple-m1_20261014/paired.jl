using Chairmarks, StableRNGs, Random, TOML, SHA, Dates, Statistics
const ROOT = normpath(joinpath(@__DIR__, "..", "..", ".."))
push!(LOAD_PATH, ROOT)
include(joinpath(ROOT, "bench", "machine.jl"))
const LABELS = ("baseline", "accumulator", "store")
const MODULES = map(LABELS) do label
    mktempdir() do dir
        cp(joinpath(ROOT, "src"), joinpath(dir, "src"))
        if label != "baseline"
            run(pipeline(Cmd(Cmd(["patch", "--batch", "-p1", "-i", joinpath(@__DIR__, label * ".patch")]); dir); stdout=devnull))
        end
        parent = Module(Symbol(label))
        Base.include(parent, joinpath(dir, "src", "InnerBLAS.jl"))
        Base.invokelatest(getproperty, parent, :InnerBLAS)
    end
end
@noinline function product!(kernel, a, b, c0, c, alg)
    copyto!(c, c0)
    kernel(0.75, a, b, 0.25, c, alg)
end
allocated(args...) = @allocated product!(args...)
function main()
    before = load_snapshot(); rng = StableRNG(915); rows = Any[]
    cases = ((ComplexF32,:avx512,"NN",17), (Float64,:neon,"TN",17),
        (ComplexF32,:neon,"TN",17), (Float32,:neon,"TN",17),
        (Float32,:neon,"TN",65), (ComplexF64,:neon,"NN",17),
        (ComplexF64,:avx512,"TT",65), (Float64,:neon,"NN",65))
    for (T, profile, form, n) in cases
        A, B, C0 = (randn(rng, T, n, n) for _ in 1:3)
        a = form[1]=='T' ? transpose(A) : A
        b = form[2]=='T' ? transpose(B) : B
        algs = map(m -> m.gemm_profile(T,profile).unpacked, MODULES)
        outputs = map(_ -> copy(C0), MODULES)
        for j in 1:3
            product!(MODULES[j].gemm!, a, b, C0, outputs[j], algs[j])
            @assert isequal(outputs[j], outputs[1])
            @assert allocated(MODULES[j].gemm!, a, b, C0, outputs[j], algs[j])==0
        end
        times = [Float64[] for _ in 1:3]
        for round in 1:7, j in (isodd(round) ? (1,2,3) : (3,2,1))
            kernel=MODULES[j].gemm!; c=outputs[j]; alg=algs[j]
            trial=@be product!($kernel,$a,$b,$C0,$c,$alg) seconds=0.01
            push!(times[j],minimum(trial).time)
        end
        push!(rows,Dict("type"=>string(T),"profile"=>string(profile),"form"=>form,"n"=>n,
            "seconds"=>Dict(LABELS[j]=>times[j] for j in 1:3)))
    end
    result=Dict("rows"=>rows,"load_before"=>before,"load_after"=>load_snapshot(),
        "julia"=>string(VERSION),"cpu"=>Sys.CPU_NAME,"script_sha256"=>bytes2hex(sha256(read(@__FILE__))),
        "baseline_tile_sha256"=>bytes2hex(sha256(read(joinpath(ROOT,"src/level3/gemm/tile.jl")))),
        "patch_sha256"=>Dict(l=>bytes2hex(sha256(read(joinpath(@__DIR__,l*".patch")))) for l in LABELS[2:3]))
    open(joinpath(@__DIR__,"paired.toml"),"w") do io; TOML.print(io,result;sorted=true);end
    println("24 bitwise and zero-allocation cases passed")
end
main()
