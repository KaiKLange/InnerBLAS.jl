using LinearAlgebra, Random, SHA, TOML
using InnerBLAS
const IB = InnerBLAS
const T = Dict(string(t) => t for t in (Float32, Float64, ComplexF32, ComplexF64))[ARGS[2]]
const R = real(T)
const op = ARGS[1]
const rng = Xoshiro(7729)
const n = 37
const A = randn(rng,T,n,n) / R(8sqrt(n)) + Matrix{T}(I,n,n)
const B = randn(rng,T,n,9)
const P = Matrix(Hermitian(A*A' + I))
const C = copy(P)
const U = randn(rng,T,n,n) / R(sqrt(n))
BLAS.set_num_threads(1)
include(joinpath(dirname(dirname(pathof(IB))),"bench","compilation_timing.jl"))
# Set up all mutable operands outside the counters, including on the second call.
if op == "trsm"
    initial = copy(B)
    expr = :(IB.trsm!('L','L','N','N',one(R),A,B))
    restore() = copyto!(B,initial)
elseif op == "potrf"
    expr = :(IB.potrf!('L',C))
    restore() = copyto!(C,P)
elseif op == "hecong"
    const ws = zeros(UInt8,IB.sycong_workspace_size(T,'N',n,n))
    expr = :(IB.hecong!('L','N','L',one(R),P,U,zero(R),C,ws))
    restore() = copyto!(C,P)
else
    error("unknown probe: $op")
end
function first_use(expr)
    start = compilation_stamp()
    result = Core.eval(Main,expr)
    clocks = compilation_seconds(start,compilation_stamp())
    return result, collect(clocks)
end
function power_state()
    battery = first(split(read(`pmset -g batt`,String),'\n'))
    settings = read(`pmset -g live`,String)
    mode = match(r"(?m)^\s*lowpowermode\s+(\d+)\s*$",settings)
    return Dict("source"=>battery,"low_power"=>parse(Int,only(mode.captures)))
end
before_power = power_state()
Base.cumulative_compile_timing(true)
first_use(:(nothing))
restore()
first_result,first_time = first_use(expr)
op == "potrf" && (@assert last(first_result) == 0)
restore()
second_result,second_time = first_use(expr)
@assert second_time[2] == 0
if op == "trsm"
    err = norm(LowerTriangular(A)*B - initial) / norm(initial)
elseif op == "potrf"
    @assert last(second_result)==0
    L=LowerTriangular(C)
    err = norm(L*L' - P) / norm(P)
else
    expected = U*Hermitian(P,:L)*U'
    err = norm(Hermitian(C,:L)-expected) / norm(expected)
end
@assert err <= 12n*eps(R)
cache = Base.pkgorigins[Base.PkgId(IB)].cachepath
lib = Base.ocachefile_from_cachefile(cache)
target = only(Base.parse_image_targets(Base.parse_cache_header(cache)[6])).name
@assert target == Sys.CPU_NAME == "apple-m1"
after_power = power_state()
open(ARGS[3],"w") do io
    TOML.print(io,Dict("operation"=>op,"type"=>string(T),"coverage"=>string.(collect(IB.PRECOMPILE_TYPES)),
        "first_s"=>first_time,"second_s"=>second_time,"relative_error"=>err,"image_bytes"=>filesize(lib),
        "image_sha256"=>bytes2hex(open(sha256,lib)),"script_sha256"=>bytes2hex(open(sha256,@__FILE__)),
        "julia"=>string(VERSION),"target"=>target,"power_before"=>before_power,"power_after"=>after_power))
end
