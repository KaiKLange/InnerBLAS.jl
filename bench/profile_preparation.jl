# Caller-owned setup for the explicit triangular choices measured by the M1
# harness. Include this file before application setup, prepare each caller's
# exact arrays and flags, then pass its returned algorithm and workspace.
# No host detection or process cache is used.
#
# Usage: julia --project=bench bench/profile_preparation.jl Float64 neon output.toml
using InnerBLAS
using TOML

function warm_triangular!(kernel, side, uplo, trans, diag, alpha, A, B, ws, alg)
    saved = copy(B)
    try
        kernel(side, uplo, trans, diag, alpha, A, B, ws, alg)
    finally
        copyto!(B, saved)
    end
    return (; alg, ws)
end

"""
    prepare_trsm!(side, uplo, trans, diag, alpha, A, B; register_file)

Resolve the named register file, allocate an exclusive workspace and warm the
exact TRSM entry on `A` and `B`. Restore `B` before returning `(alg, ws)`,
including when the warm call raises. Preparation allocates and compiles;
call it before latency-sensitive work, once for each concurrent caller.

The caller chooses `register_file` from measurements of its workload and the
code target it runs. In the bounded M1 measurements, `:neon` improves real
right solves. Other element types, flags and layouts require their own timings.
"""
function prepare_trsm!(side, uplo, trans, diag, alpha, A, B; register_file::Symbol)
    T = promote_type(eltype(A), eltype(B))
    alg = InnerBLAS.gemm_profile(T, register_file).trsm
    ws = Vector{UInt8}(undef, InnerBLAS.trsm_workspace_size(T, side, size(B)..., alg))
    return warm_triangular!(InnerBLAS.trsm!, side, uplo, trans, diag, alpha, A, B, ws, alg)
end

"""
    prepare_trmm!(side, uplo, trans, diag, alpha, A, B; policy=Fast(trmm_pack_columns=32))

Allocate an exclusive workspace and warm the exact TRMM entry using
the supplied `Fast` policy. Restore `B` before returning
`(alg, ws)`, including when the warm call raises. Preparation allocates and
compiles; run it once per caller before latency-sensitive work.

The M1 measurements favor `trmm_pack_columns=32` for real left-transposed products
with unit row strides. The value remains an explicit caller choice.
"""
function prepare_trmm!(side, uplo, trans, diag, alpha, A, B;
                       policy::InnerBLAS.Fast=InnerBLAS.Fast(trmm_pack_columns=32))
    T = promote_type(eltype(A), eltype(B))
    alg = policy
    ws = Vector{UInt8}(undef, InnerBLAS.trmm_workspace_size(T, side, size(B)..., alg))
    return warm_triangular!(InnerBLAS.trmm!, side, uplo, trans, diag, alpha, A, B, ws, alg)
end

function profile_preparation_main(args)
    length(args) == 3 || error("expected a real BLAS element type, register file and output TOML path")
    args[1] in ("Float32", "Float64") || error("expected Float32 or Float64")
    T = args[1] == "Float32" ? Float32 : Float64
    register_file = Symbol(args[2])
    check_measurement_settings()
    source = git_state()
    rows = Dict{String,Any}[]
    for kernel in ("trsm", "trmm")
        code = profile_preparation_code(T, register_file, kernel)
        cmd = `$(Base.julia_cmd()) --startup-file=no --project=$(@__DIR__) -e $code`
        push!(rows, TOML.parse(read(cmd, String)))
    end
    git_state() == source || error("source changed during preparation probes")
    open(args[3], "w") do io
        TOML.print(io, Dict("eltype" => string(T), "register_file" => string(register_file),
                            "julia" => string(VERSION), "settings" => julia_settings(),
                            "source" => Dict(string(k) => v for (k, v) in pairs(source)),
                            "image_target" => image_target(), "rows" => rows))
    end
    return rows
end

function profile_preparation_code(::Type{T}, register_file, kernel) where {T}
    kernel in ("trsm", "trmm") || error("expected trsm or trmm")
    solve = kernel == "trsm"
    order = solve ? 513 : 384
    m, n = solve ? (48, order) : (order, 48)
    side, trans = solve ? ('R', 'N') : ('L', 'T')
    prepare = solve ? "prepare_trsm!('$side','L','$trans','N',alpha,A,B; register_file=$(repr(register_file)))" :
                      "prepare_trmm!('$side','L','$trans','N',alpha,A,B; policy=InnerBLAS.Fast(trmm_pack_columns=32))"
    call = "InnerBLAS.$(kernel)!('$side','L','$trans','N',alpha,A,B,ws,alg)"
    # Calls remain at top level: compiling a timing wrapper can compile its
    # callees before the first clock stamp and hide their cost.
    return """
    using InnerBLAS, Random, TOML
    include($(repr(@__FILE__)))
    include($(repr(joinpath(@__DIR__, "compilation_timing.jl"))))
    rng = Random.MersenneTwister(0)
    T = $T
    alpha = real(T)(0.75)
    A = randn(rng,T,$order,$order)/$order
    for i in 1:$order; A[i,i] = 2; end
    B = randn(rng,T,$m,$n)
    B0 = copy(B)
    Base.cumulative_compile_timing(true)
    compilation_stamp()
    start = compilation_stamp()
    prepared = $prepare
    alg, ws = prepared.alg, prepared.ws
    setup_wall, setup_compile = compilation_seconds(start, compilation_stamp())
    @assert isequal(B,B0)
    start = compilation_stamp()
    $call
    first_wall, first_compile = compilation_seconds(start, compilation_stamp())
    copyto!(B,B0)
    start = compilation_stamp()
    $call
    second_wall, second_compile = compilation_seconds(start, compilation_stamp())
    TOML.print(stdout, Dict("kernel"=>"$(kernel)!", "seconds_setup"=>setup_wall,
        "compile_seconds_setup"=>setup_compile, "seconds_first"=>first_wall,
        "compile_seconds_first"=>first_compile, "seconds_second"=>second_wall,
        "compile_seconds_second"=>second_compile, "workspace_bytes"=>length(ws)))
    """
end

if abspath(PROGRAM_FILE) == @__FILE__()
    include("common.jl")
    profile_preparation_main(ARGS)
end
