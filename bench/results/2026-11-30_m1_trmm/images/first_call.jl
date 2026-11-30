# Measure package loading and a full workspace call in a fresh process.
using LinearAlgebra, Random, SHA, TOML
using StableRNGs: StableRNG
include(joinpath(pwd(), "bench", "compilation_timing.jl"))
BLAS.set_num_threads(1)
Base.cumulative_compile_timing(true)
compilation_stamp()
t0 = compilation_stamp()
import InnerBLAS as IB
t1 = compilation_stamp()
load_seconds, load_compile_seconds = compilation_seconds(t0, t1)
@assert realpath(Base.pkgorigins[Base.PkgId(IB)].cachepath) == realpath(ARGS[1])
rng = StableRNG(2221)
A = randn(rng, Float32, 128, 128)
B0 = randn(rng, Float32, 128, 128)
B = copy(B0)
alpha = 0.7f0
alg = IB.Fast()
ws = Vector{UInt8}(undef, IB.trmm_workspace_size(Float32, 'L', 128, 128, alg))
t0 = compilation_stamp()
IB.trmm!('L','L','N','N',alpha,A,B,ws,alg)
t1 = compilation_stamp()
first_seconds, first_compile_seconds = compilation_seconds(t0, t1)
ref = IB.trmm!('L','L','N','N',alpha,A,copy(B0),IB.Reference())
@assert reinterpret(UInt32, vec(B)) == reinterpret(UInt32, vec(ref))

# Compile the measurement wrapper before testing warm allocation behavior.
allocated(A, B, ws, alg, alpha) = @allocated IB.trmm!('L','L','N','N',alpha,A,B,ws,alg)
allocated(A, copyto!(B,B0), ws, alg, alpha)
bytes = allocated(A, copyto!(B,B0), ws, alg, alpha)
@assert bytes == 0
include(joinpath(pwd(), "bench", "common.jl"))
@assert image_threads() == 1 && image_target() == Sys.CPU_NAME == "apple-m1"
TOML.print(stdout, Dict("source_sha256"=>file_hash(pathof(IB)), "image_threads"=>image_threads(),
    "cpu"=>Sys.CPU_NAME, "image_target"=>image_target(), "julia"=>string(VERSION),
    "load_seconds"=>load_seconds, "load_compile_seconds"=>load_compile_seconds,
    "first_seconds"=>first_seconds, "first_compile_seconds"=>first_compile_seconds,
    "workspace_bytes"=>length(ws), "allocated"=>bytes, "reference_bits"=>true,
    "output_sha256"=>bytes2hex(sha256(reinterpret(UInt8,vec(B))))))
