# Run one operation, type and order per fresh process. Only A changes layout.
using InnerBLAS, LinearAlgebra, Random, SHA, TOML
include(joinpath(pwd(), "bench", "compilation_timing.jl"))
const IB = InnerBLAS
BLAS.set_num_threads(1)
IB.check_environment()
const op = ARGS[1]
const T = Dict("Float64"=>Float64, "ComplexF64"=>ComplexF64)[ARGS[2]]
const order = ARGS[3]
@assert op in ("gemm", "syrk", "gemmt") && order in ("rows", "both")
const n = 37
const rng = Xoshiro(7729)
const P = randn(rng, T, 2n, 2n)
const B = randn(rng, T, n, n)
const C = zeros(T, n, n)
const (a, z) = real(T)(0.75), zero(real(T))
const unit = view(P, 1:n, 1:n)
const rows = view(P, 1:2:2n, 1:n)
const both = view(P, 1:2:2n, 1:2:2n)
const same = view(P, 1:2:2n, 1:1:n)
const reverse_both = view(P, 2n:-2:1, 2n:-2:1)
@assert typeof(both) === typeof(same) === typeof(reverse_both)
@assert typeof(rows) !== typeof(both) && rows == same
@assert IB.runs_canonical(unit, C) && !IB.runs_canonical(both, C)

function timed(ex)
    start = compilation_stamp()
    Core.eval(Main, ex)
    return collect(compilation_seconds(start, compilation_stamp()))
end

# Use named globals in the expression to avoid compiling a closure before
# the first clock. Verify warmed allocations separately in a compiled caller.
function allocation(f)
    f()
    return @allocated f()
end

function trial(name)
    A = getfield(Main, name)
    X = Matrix(A)
    ref = a * X * (op == "syrk" ? transpose(X) : B)
    ex = if op == "gemm"
        :(IB.gemm!('N', 'N', a, $name, B, z, C))
    elseif op == "syrk"
        :(IB.syrk!('L', 'N', a, $name, z, C))
    else
        :(IB.gemmt!('L', 'N', 'N', a, $name, B, z, C))
    end
    times = Vector{Float64}[]
    err = 0.0
    for _ in 1:2
        fill!(C, T(NaN))
        push!(times, timed(ex))
        if op != "gemm"
            @assert all(isnan(C[i,j]) for j in 1:n for i in 1:j-1)
            e = norm(LowerTriangular(C - ref)) / norm(LowerTriangular(ref))
        else
            e = norm(C - ref) / norm(ref)
        end
        err = max(err, e)
    end
    @assert err <= 12n * eps(real(T)) && times[2][2] == 0
    alloc = Core.eval(Main, :(allocation(() -> $ex)))
    @assert alloc == 0
    return Dict("name"=>string(name), "strides"=>collect(strides(A)), "first"=>times[1],
                "second"=>times[2], "error"=>err, "allocated"=>alloc,
                "array_type"=>string(typeof(A)))
end

Base.cumulative_compile_timing(true)
timed(:(nothing))
names = order == "rows" ? [:unit, :rows, :both] : [:unit, :both, :rows]
data = map(trial, [names; :same; :reverse_both])
cache = Base.pkgorigins[Base.PkgId(IB)].cachepath
lib = Base.ocachefile_from_cachefile(cache)
@assert startswith(realpath(lib), realpath(first(DEPOT_PATH)) * "/")
TOML.print(stdout, Dict("operation"=>op, "type"=>string(T), "rows"=>data,
                         "image_sha256"=>bytes2hex(open(sha256, lib))))
