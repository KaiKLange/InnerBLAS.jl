# Compare steady-state image code across fresh processes using identical dense inputs.
using InnerBLAS, LinearAlgebra, Random, Statistics, SHA, TOML

function batch(A, d, B, C, ws, alpha, reps)
    start = time_ns()
    for _ in 1:reps
        InnerBLAS.gemmw!('N','N',alpha,A,d,B,zero(alpha),C,ws)
    end
    return (time_ns()-start)/reps
end

function measure_case(A,d,B,C,ws,alpha,reps,expected)
    # Compile and heat the exact caller before checking allocation or timing it.
    batch(A,d,B,C,ws,alpha,reps)
    bytes = @allocated batch(A,d,B,C,ws,alpha,reps)
    @assert iszero(bytes)
    times = [batch(A,d,B,C,ws,alpha,reps) for _ in 1:21]
    n = size(A,1)
    @assert norm(C-expected) <= 8n*eps()*norm(A)*norm(d)*norm(B)
    return Dict("n"=>n,"scalar"=>string(typeof(alpha)),"warm_ns"=>times,
                "reps"=>reps,"allocated_bytes"=>bytes,"oracle_passed"=>true)
end

function main(seed, output)
    BLAS.set_num_threads(1)
    rng = Xoshiro(seed)
    cache = Base.pkgorigins[Base.PkgId(InnerBLAS)].cachepath
    image = Base.ocachefile_from_cachefile(cache)
    target = only(Base.parse_image_targets(Base.parse_cache_header(cache)[6])).name
    @assert target == Sys.CPU_NAME == "apple-m1"
    @assert realpath(dirname(dirname(pathof(InnerBLAS)))) == realpath(pwd())
    patch = get(ENV,"INNERBLAS_WORKLOAD_PATCH","")
    diff = read(`git diff --no-ext-diff HEAD`)
    @assert isempty(patch) ? isempty(diff) : diff == read(patch)
    @assert isempty(readchomp(`git ls-files --others --exclude-standard`))
    rows = []
    for n in (16,32)
        A, B, d = randn(rng,n,n), randn(rng,n,n), randn(rng,n)
        C = zeros(n,n)
        ws = zeros(UInt8,InnerBLAS.gemmw_workspace_size(Float64,n,n,n))
        expected = A*Diagonal(d)*B
        reps = n == 16 ? 4096 : 1024
        for alpha in (1,1.0)
            push!(rows,measure_case(A,d,B,C,ws,alpha,reps,expected))
        end
    end
    open(output,"w") do io
        TOML.print(io,Dict("seed"=>seed,"rows"=>rows,"target"=>target,"julia"=>string(VERSION),
                 "revision"=>readchomp(`git rev-parse HEAD`),
                 "script_sha256"=>bytes2hex(open(sha256,@__FILE__)),
                 "source_diff_sha256"=>bytes2hex(sha256(diff)),
                 "image_sha256"=>bytes2hex(open(sha256,image))))
    end
end

main(parse(Int,ARGS[1]),ARGS[2])
