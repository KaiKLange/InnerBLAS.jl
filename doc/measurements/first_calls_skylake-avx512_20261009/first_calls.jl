# The compile costs of the algorithms of the profiles: the time to
# precompile InnerBLAS, the size of its package image and the time to load
# it, and the time of the first and second call of `gemm!`, `syrk!` or
# `herk!`, and `trsm!` on each side with the algorithms of a profile, each in
# a fresh process. The package is precompiled in one partition into a
# temporary depot, so the user's compile cache is not changed.
#
# Usage, from the root of a clone at the commit to measure:
#
#     taskset -c 2 julia doc/measurements/first_calls_skylake-avx512_20261009/first_calls.jl > after.tsv

const ROOT = pwd()
const PROJECT = joinpath(ROOT, "bench")
const ELTYPES = ("Float32", "Float64", "ComplexF32", "ComplexF64")
const REGISTER_FILES = (":avx512", ":neon")
const N = 64

# The calls: a name and the call on the operands of `SETUP`, with `alg`.
const CALLS = (("gemm!", "IB.gemm!('N', 'N', α, A, B, β, C, ws, alg.bysize)"),
               ("syrk!/herk!", "(T <: Complex ? IB.herk! : IB.syrk!)('U', 'N', α, A, β, C, ws, alg.bysize)"),
               ("trsm! left", "IB.trsm!('L', 'L', 'N', 'N', α, L, B, ws, alg.trsm)"),
               ("trsm! right", "IB.trsm!('R', 'U', 'N', 'N', α, U, B, ws, alg.trsm)"))

const SETUP = "A = randn(T, $N, $N); B = randn(T, $N, $N); C = randn(T, $N, $N); " *
              "L = tril(A) + $N * I; U = triu(A) + $N * I; " *
              "α = real(T)(0.5); β = real(T)(0.25); " *
              "ws = zeros(UInt8, 1 << 22)"

function run_fresh(code, depot, env...)
    cmd = `$(Base.julia_cmd()) --startup-file=no --project=$PROJECT -e $code`
    return strip(read(addenv(cmd, "JULIA_DEPOT_PATH" => join([depot; DEPOT_PATH], ":"),
                             env...), String))
end

function main()
    commit = strip(read(`git -C $ROOT rev-parse --short HEAD`, String))
    println("commit\tquantity\teltype\tregister_file\tseconds_first\tseconds_second")
    mktempdir() do depot
        t = run_fresh("t = @elapsed Base.compilecache(Base.identify_package(\"InnerBLAS\")); " *
                      "print(t)", depot, "JULIA_IMAGE_THREADS" => "1")
        println("$commit\tprecompile\t\t\t$t\t")
        dir = joinpath(depot, "compiled", "v$(VERSION.major).$(VERSION.minor)", "InnerBLAS")
        bytes = sum(filesize, readdir(dir; join=true))
        println("$commit\timage_bytes\t\t\t$bytes\t")
        for _ in 1:3
            t = run_fresh("using LinearAlgebra; t = @elapsed (@eval using InnerBLAS); print(t)",
                          depot)
            println("$commit\tload\t\t\t$t\t")
        end
        for T in ELTYPES, rf in REGISTER_FILES, (name, call) in CALLS
            code = "using InnerBLAS, LinearAlgebra; const IB = InnerBLAS; T = $T; " *
                   "$SETUP; alg = IB.gemm_profile(T, $rf); " *
                   "t1 = @elapsed $call; t2 = @elapsed $call; print(t1, \" \", t2)"
            t1, t2 = split(run_fresh(code, depot))
            println("$commit\t$name\t$T\t$rf\t$t1\t$t2")
            flush(stdout)
        end
    end
end

main()
