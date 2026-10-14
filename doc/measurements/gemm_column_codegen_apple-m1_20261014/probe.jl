using Chairmarks, StableRNGs, Random, TOML, SHA, Dates, Statistics
const ROOT = normpath(joinpath(@__DIR__, "..", "..", ".."))
push!(LOAD_PATH, ROOT)
include(joinpath(ROOT, "bench", "machine.jl"))
include(joinpath(ROOT, "bench", "budget_specializations.jl"))
const LABEL = only(ARGS)
LABEL in ("baseline", "columns") || error("Expected baseline or columns")
# Both variants load source into an equally named module without a package image.
const IB = mktempdir() do dir
    cp(joinpath(ROOT, "src"), joinpath(dir, "src"))
    if LABEL != "baseline"
        run(pipeline(Cmd(Cmd(["patch", "--batch", "-p1", "-i", joinpath(@__DIR__, LABEL * ".patch")]); dir); stdout=devnull))
    end
    parent = Module(:Measured)
    Base.include(parent, joinpath(dir, "src", "InnerBLAS.jl"))
    Base.invokelatest(getproperty, parent, :InnerBLAS)
end
@noinline function product!(a, b, c0, c, alg)
    copyto!(c, c0)
    IB.gemm!(0.75, a, b, 0.25, c, alg)
end
allocated(args...) = @allocated product!(args...)
function main()
    rng = StableRNG(20261014)
    rows = Any[]; firsts = Any[]; before = load_snapshot()
    for T in (Float32, Float64, ComplexF32, ComplexF64), profile in (:neon, :avx512), form in ("NN", "NT", "TN", "TT")
        alg = IB.gemm_profile(T, profile).unpacked
        for n in (17, 65)
            draw() = T <: Real ? randn(rng, T, n, n) :
                reshape([complex(randn(rng, real(T)), randn(rng, real(T))) / sqrt(real(T)(2)) for _ in 1:n*n], n, n)
            A, B, C0 = (draw() for _ in 1:3)
            a = form[1] == 'T' ? transpose(A) : A
            b = form[2] == 'T' ? transpose(B) : B
            c = copy(C0)
            if n == 17
                first = @timed Base.invokelatest(IB.gemm!, 0.75, a, b, 0.25, c, alg)
                push!(firsts, Dict("type"=>string(T), "profile"=>string(profile), "form"=>form,
                    "seconds"=>first.time, "compile_seconds"=>first.compile_time, "bytes"=>first.bytes))
            end
            product!(a, b, C0, c, alg)
            reference = copy(C0)
            IB.gemm!(0.75, a, b, 0.25, reference, IB.Reference())
            @assert isapprox(c, reference; rtol=50n*eps(real(T)), atol=50n*eps(real(T)))
            @assert allocated(a, b, C0, c, alg) == 0
            times = Float64[]
            for _ in 1:5
                trial = @be product!($a, $b, $C0, $c, $alg) seconds=0.005
                push!(times, minimum(trial).time)
            end
            push!(rows, Dict("type"=>string(T), "profile"=>string(profile), "form"=>form,
                "n"=>n, "algorithm"=>string(alg), "seconds"=>times,
                "output_sha256"=>bytes2hex(sha256(reinterpret(UInt8, vec(c))))))
        end
    end
    after = load_snapshot()
    inventory = budget_inferred_code(IB)
    result = Dict("rows"=>rows, "first_calls"=>firsts, "inferred_code"=>inventory,
        "load_before"=>before, "load_after"=>after, "cpu"=>Sys.CPU_NAME,
        "julia"=>string(VERSION), "bounds_check"=>Int(Base.JLOptions().check_bounds),
        "script_sha256"=>bytes2hex(sha256(read(@__FILE__))),
        "baseline_tile_sha256"=>bytes2hex(sha256(read(joinpath(ROOT,"src/level3/gemm/tile.jl")))),
        "patch_sha256"=>LABEL=="baseline" ? "none" : bytes2hex(sha256(read(joinpath(@__DIR__,LABEL*".patch")))))
    open(joinpath(@__DIR__, LABEL * ".toml"), "w") do io
        TOML.print(io, result; sorted=true)
    end
    println(length(rows), " numerical and zero-allocation cases passed: ", LABEL)
end
main()
