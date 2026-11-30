# Cold call of the shipped algorithms in separate processes, with setup outside the timer.
import InnerBLAS as IB
using Random, StableRNGs, SHA, TOML
include(joinpath(pwd(),"bench","compilation_timing.jl"))
mode = only(ARGS)
@assert mode in ("fast","packed")
rng = StableRNG(2393)
A = randn(rng, Float32, 128,128)
B0 = randn(rng, Float32, 128,128)
B = copy(B0)
p = IB.gemm_profile(Float32,:default).packed
alg = mode == "fast" ? IB.Fast() : IB.Packed{4,2,6,1}(p.mc,p.kc,p.nc)
ws = Vector{UInt8}(undef,IB.trmm_workspace_size(Float32,'L',128,128,alg))
Base.cumulative_compile_timing(true)
compilation_stamp()
start = compilation_stamp()
IB.trmm!('L','L','N','N',0.7f0,A,B,ws,alg)
stop = compilation_stamp()
elapsed, compiled = compilation_seconds(start,stop)
ref = IB.trmm!('L','L','N','N',0.7f0,A,copy(B0),IB.Reference())
@assert reinterpret(UInt32,vec(B)) == reinterpret(UInt32,vec(ref))
include(joinpath(pwd(),"bench","common.jl"))
source = git_state()
@assert !source.dirty && startswith(source.commit,"be3e22b6")
@assert image_target() == Sys.CPU_NAME == "apple-m1" && image_threads() == 1
TOML.print(stdout,Dict("mode"=>mode,"cpu"=>Sys.CPU_NAME,"source"=>source.commit,"julia"=>string(VERSION),
    "image_threads"=>image_threads(),"image_target"=>image_target(),"workspace_bytes"=>length(ws),
    "first_seconds"=>elapsed,"compiled_seconds"=>compiled,"reference_bits"=>true,
    "image_sha256"=>file_hash(Base.ocachefile_from_cachefile(Base.pkgorigins[Base.PkgId(IB)].cachepath)),
    "digest"=>bytes2hex(sha256(reinterpret(UInt8,vec(B))))))
