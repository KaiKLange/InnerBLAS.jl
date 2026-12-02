# Each process warms exactly one stage before the first public weighted product.
using InnerBLAS, LinearAlgebra, TOML, SHA
const IB = InnerBLAS
include(joinpath(pwd(),"bench","compilation_timing.jl"))
const A = Matrix{Float64}(I,16,16)
const d = collect(1.0:16.0)
const C = zeros(16,16)
const ws = zeros(UInt8,IB.gemmw_workspace_size(Float64,16,16,16))
const alg = IB.fast_tiles(IB.Fast(),IB.default_algorithm(IB.gemmw!,A,d,A,C),Float64)
const W, rest = IB.workspace_buffer(Float64,ws,16,16)
const a = IB.canonical_matrix(A)
const c = IB.canonical_matrix(C)
const scalar = ARGS[2] == "integer" ? 1 : 1.0
const beta = zero(scalar)
const call = :(IB.gemmw!('N','N',scalar,A,d,A,beta,C,ws))
const stages = Dict("cold"=>:(nothing),
    "copy"=>:(IB.weighted_copy!(W,d,IB.NoTrans(),a,16,16)),
    "gemm"=>:(IB.gemm!('N','N',1.0,a,W,0.0,c,rest,alg)),
    "resolved"=>:(IB.gemmw!('N','N',1.0,A,d,A,0.0,C,ws,alg)),
    "precompile"=> :(@assert precompile(IB.gemmw!,(Char,Char,Float64,Matrix{Float64},Vector{Float64},
                    Matrix{Float64},Float64,Matrix{Float64},Vector{UInt8}))))
fill!(W,1)
BLAS.set_num_threads(1)
function measure(ex)
    start = compilation_stamp()
    Core.eval(Main,ex)
    return collect(compilation_seconds(start,compilation_stamp()))
end
Base.cumulative_compile_timing(true)
measure(:(nothing))
stage = measure(stages[ARGS[1]])
first_call = if get(ENV,"INNERBLAS_TRACE_WEIGHTED","") == "1"
    Base.@trace_compile measure(call)
else
    measure(call)
end
warm = measure(call)
function warm_batch(alpha,beta,A,d,C,ws)
    start = time_ns()
    for _ in 1:256
        IB.gemmw!('N','N',alpha,A,d,A,beta,C,ws)
    end
    return (time_ns()-start)/256
end
warm_batch(scalar,beta,A,d,C,ws)
batch_alloc(alpha,beta,A,d,C,ws) = @allocated warm_batch(alpha,beta,A,d,C,ws)
bytes = batch_alloc(scalar,beta,A,d,C,ws)
@assert iszero(bytes)
warm_ns = [warm_batch(scalar,beta,A,d,C,ws) for _ in 1:11]
@assert C == Diagonal(d)
cache = Base.pkgorigins[Base.PkgId(IB)].cachepath
image = Base.ocachefile_from_cachefile(cache)
target = only(Base.parse_image_targets(Base.parse_cache_header(cache)[6])).name
@assert target == Sys.CPU_NAME && realpath(dirname(dirname(pathof(IB)))) == realpath(pwd())
revision = readchomp(`git rev-parse HEAD`)
# An experimental image may carry exactly the recorded workload patch.
patch = get(ENV,"INNERBLAS_WORKLOAD_PATCH","")
change = read(`git diff --no-ext-diff HEAD`)
@assert isempty(readchomp(`git ls-files --others --exclude-standard`))
@assert isempty(patch) ? isempty(change) : change == read(patch)
open(ARGS[3],"w") do io
    TOML.print(io,Dict("stage"=>ARGS[1],"scalar"=>string(typeof(scalar)),"stage_seconds"=>stage,
        "first_seconds"=>first_call,"warm_seconds"=>warm,"revision"=>revision,"julia"=>string(VERSION),
        "target"=>target,"image_sha256"=>bytes2hex(open(sha256,image)),
        "warm_batch_ns"=>warm_ns,"allocated_bytes"=>bytes,"source_diff_sha256"=>bytes2hex(sha256(change)),"image_bytes"=>filesize(image),"script_sha256"=>bytes2hex(open(sha256,@__FILE__))))
end
