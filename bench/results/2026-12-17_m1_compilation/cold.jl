# One signature per fresh process. Time at top level, outside the compiled call.
using LinearAlgebra, Random, SHA, TOML
include(joinpath(pwd(), "bench", "compilation_timing.jl"))
BLAS.set_num_threads(1)
Base.cumulative_compile_timing(true)
compilation_stamp()
start = compilation_stamp()
using InnerBLAS
load_time = compilation_seconds(start, compilation_stamp())
load_peak = Sys.maxrss()
const IB = InnerBLAS
const op = ARGS[1]
const T = Dict(string(t)=>t for t in (Float32, Float64, ComplexF32, ComplexF64))[ARGS[2]]
const R = real(T)
const n = 37
const rng = Xoshiro(7729)
matrix() = randn(rng, T, n, n)
const A = matrix()
const B = matrix()
const C = zeros(T, n, n)
const a = R(0.75)
const z = zero(R)
const split_alg = IB.Split(IB.Fast())
const ws = zeros(UInt8, max(IB.sycong_workspace_size(T, 'T', n, n, split_alg),
                            IB.sycong_workspace_size(T, 'T', n, n)))
const stepped = view(matrix(), 1:2:n, 1:2:n)
const U = matrix()
const v = view(U, 1:size(stepped, 2), :)
const D = similar(v)
if op == "gemm"
    expr = :(IB.gemm!('N', 'N', a, A, B, z, C))
    expected = a * A * B
elseif op == "stepped"
    expr = :(IB.gemm!('N', 'N', a, stepped, v, z, D))
    expected = a * stepped * v
elseif op == "split"
    expr = :(IB.sycong!('L', 'T', 'U', a, A, B, z, C, ws, split_alg))
    expected = LowerTriangular(a * transpose(B) * Symmetric(A, :U) * B)
elseif op == "hecong"
    expr = :(IB.hecong!('L', 'C', 'U', a, A, B, z, C, ws))
    expected = LowerTriangular(a * B' * Hermitian(A, :U) * B)
else
    error("unknown operation")
end

function measure(ex)
    start = compilation_stamp()
    Core.eval(Main, ex)
    return collect(compilation_seconds(start, compilation_stamp()))
end
function trial()
    out = op == "stepped" ? D : C
    fill!(out, T(NaN))
    times = measure(expr)
    actual = op in ("split", "hecong") ? LowerTriangular(out) : out
    err = norm(actual - expected) / norm(expected)
    @assert err <= 12n * eps(R)
    return times, err
end
measure(:(nothing))
first_times, e1 = trial()
second_times, e2 = trial()
@assert second_times[2] == 0
# Compile a concrete caller separately, after both first-use measurements.
@eval run_kernel() = $expr
run_kernel()
allocated = @allocated run_kernel()
@assert allocated == 0
cache = Base.pkgorigins[Base.PkgId(IB)].cachepath
lib = Base.ocachefile_from_cachefile(cache)
@assert startswith(realpath(lib), realpath(first(DEPOT_PATH)) * "/")
TOML.print(stdout, Dict("load"=>collect(load_time), "load_peak"=>load_peak,
    "allocated"=>allocated, "first"=>first_times, "second"=>second_times, "error"=>max(e1,e2),
    "image_sha256"=>bytes2hex(open(sha256, lib)), "type"=>string(T), "operation"=>op))
