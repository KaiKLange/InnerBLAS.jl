using InnerBLAS, Chairmarks, StableRNGs, Random, TOML, SHA, Dates
const IB = InnerBLAS
const ROOT = normpath(joinpath(@__DIR__, "..", "..", ".."))
include(joinpath(ROOT, "bench", "machine.jl"))
@noinline function update!(kernel, uplo, flag, A, initial, C, ws, alg)
    copyto!(C, initial)
    if ws === nothing
        kernel(uplo, flag, real(eltype(A))(0.75), A, real(eltype(A))(0.25), C, alg)
    else
        kernel(uplo, flag, real(eltype(A))(0.75), A, real(eltype(A))(0.25), C, ws, alg)
    end
    return C
end
allocated(args...) = @allocated update!(args...)
function probe(label)
    rng = StableRNG(940)
    rows = Any[]
    before = load_snapshot()
    for T in (Float32, Float64, ComplexF32, ComplexF64), file in (:default, :neon, :avx512)
        profile = file == :default ? IB.default_algorithm(IB.syrk!, zeros(T,0,0), zeros(T,0,0)) :
                  IB.gemm_profile(T, file)
        small = file == :avx512 ? (3, 8, 17, 31, 32, 33, 63, 64) : 1:64
        shapes = [(n, 17) for n in small]
        append!(shapes, [(n, k) for n in (96, 192, 384) for k in (64, 256)])
        kernel = T <: Complex ? IB.herk! : IB.syrk!
        for (n,k) in shapes, uplo in ('L','U'), flag in ('N', T <: Complex ? 'C' : 'T')
            A = randn(rng, T, flag == 'N' ? (n,k) : (k,n))
            initial = randn(rng, T, n,n); C = similar(initial)
            ref = update!(kernel,uplo,flag,A,initial,similar(initial),nothing,IB.Reference())
            ws = zeros(UInt8, IB.syrk_workspace_size(T,n,k,profile.packed))
            times = Dict("packed" => Float64[], "unpacked" => Float64[])
            for (name,alg,workspace) in (("packed",profile.packed,ws),("unpacked",profile.unpacked,nothing))
                update!(kernel,uplo,flag,A,initial,C,workspace,alg)
                # k <= kc, so both algorithms have Reference's association.
                @assert isequal(C,ref)
                @assert allocated(kernel,uplo,flag,A,initial,C,workspace,alg) == 0
            end
            for r in 1:3
                choices = isodd(r) ? (("packed",profile.packed,ws),("unpacked",profile.unpacked,nothing)) :
                                    (("unpacked",profile.unpacked,nothing),("packed",profile.packed,ws))
                for (name,alg,workspace) in choices
                    t = @be update!($kernel,$uplo,$flag,$A,$initial,$C,$workspace,$alg) seconds=0.001 evals=16
                    push!(times[name], minimum(t).time)
                end
            end
            push!(rows, Dict("type"=>string(T),"file"=>string(file),"n"=>n,"k"=>k,
                "uplo"=>string(uplo),"flag"=>string(flag),"seconds"=>times))
        end
        println(T," ",file," complete");flush(stdout)
    end
    sources = Dict(f=>bytes2hex(sha256(read(joinpath(ROOT,f)))) for f in
        ("src/level3/syrk/packed.jl","src/level3/syrk/unpacked.jl",
         "src/level3/gemm/packed.jl","src/level3/gemm/unpacked.jl"))
    record = Dict("julia"=>string(VERSION),"cpu"=>Sys.CPU_NAME,"threads"=>Threads.nthreads(),
        "load_before"=>before,"load_after"=>load_snapshot(),"sources"=>sources,
        "script_sha256"=>bytes2hex(sha256(read(@__FILE__))),"rows"=>rows)
    open(joinpath(@__DIR__,label*".toml"),"w") do io;TOML.print(io,record;sorted=true);end
    println("Validated ",2length(rows)," algorithm cases")
end
probe(only(ARGS))
