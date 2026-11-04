# Compare the default Cholesky panel with an explicit four-column panel.
# Usage: julia -t1 --project=bench bench/cholesky_panels.jl Float64 L [full]
# The element type is Float32, Float64, ComplexF32 or ComplexF64.
# Quick calibration (or full with the third argument) brackets three shuffled
# passes. Copies are outside each
# timed factorization; all policies use nb=64, the same update and solve.
module CholeskyCalibration
include("harness.jl")
end
using InnerBLAS, LinearAlgebra, Random, Statistics
const IB = InnerBLAS
const CC = CholeskyCalibration

@noinline function cholesky_call!(A, ws, u, alg)
    _, info = IB.potrf!(u, A, ws, alg)
    info == 0 || error("positive definite fixture failed")
    return nothing
end
function cholesky_time!(A, S, ws, u, alg)
    best = Inf
    for _ in 1:21
        copyto!(A, S)
        best = min(best, @elapsed cholesky_call!(A, ws, u, alg))
    end
    return best
end
cholesky_allocations(A, ws, u, alg) = @allocated cholesky_call!(A, ws, u, alg)
function cholesky_case(T, u, n, rng)
    X = randn(rng, T, n, n)
    S = X * X' + n * I
    default = IB.default_potrf(T)
    candidate = IB.Blocked(default.nb, default.update, default.solve, IB.Vectorized{4,1}())
    expected = copy(S)
    IB.potrf!(u, expected, zeros(UInt8, IB.potrf_workspace_size(T, n, default)), default)
    cases = []
    for (name, alg) in (("default", default), ("panel4", candidate))
        A = copy(S)
        ws = zeros(UInt8, IB.potrf_workspace_size(T, n, alg))
        Base.invokelatest(cholesky_call!, A, ws, u, alg)
        @assert isequal(A, expected)
        copyto!(A, S)
        @assert Base.invokelatest(cholesky_allocations, A, ws, u, alg) == 0
        Base.invokelatest(cholesky_time!, A, S, ws, u, alg)
        push!(cases, (; name, A, S, ws, u, alg, n))
    end
    return cases
end
function cholesky_panels_main(args)
    types = Dict(string(T) => T for T in (Float32, Float64, ComplexF32, ComplexF64))
    haskey(types, args[1]) || error("expected one of $(join(sort(collect(keys(types))), ", "))")
    T = types[args[1]]
    u = only(args[2]); u in ('L', 'U') || error("expected L or U")
    quick = !(length(args) >= 3 && args[3] == "full")
    BLAS.set_num_threads(1)
    CC.check_measurement_settings()
    source = CC.measurement_source_state()
    rng = Xoshiro(19)
    cases = reduce(vcat, [Base.invokelatest(cholesky_case, T, u, n, rng)
                         for n in (16, 31, 32, 63, 64, 65, 128, 256, 512)])
    buffers = Base.invokelatest(CC.calibration_buffers; callers=1, quick)
    before = Base.invokelatest(CC.calibrate; callers=[1], quick, buffers)
    rows = Dict{String,Any}[]
    for pass in 1:3, c in shuffle(rng, cases)
        seconds = Base.invokelatest(cholesky_time!, c.A, c.S, c.ws, c.u, c.alg)
        push!(rows, Dict("n"=>c.n, "variant"=>c.name, "pass"=>pass,
                        "seconds_minimum"=>seconds, "allocated_bytes"=>0,
                        "factor_bits_equal"=>true))
        println("$T $u n=$(c.n) $(c.name) pass=$pass us=$(1e6*seconds)");flush(stdout)
    end
    after = Base.invokelatest(CC.calibrate; callers=[1], quick, buffers)
    drift = CC.calibration_drift(before, after)
    suite = "cholesky-panels-$T-$u"
    header = CC.record_header(; suite, backend="innerblas", backend_version="",
        backend_config="nb64 default versus Vectorized{4,1} panel", callers=1,
        t_min=before["t_min"], input_seed=19, order_seed=19,
        calibration_before=before, calibration_after=after, source_state=source,
        extra=Dict("quick"=>quick, "calibration_drift"=>drift,
                   "disturbed"=>drift>0.05 || CC.git_state()!=source,
                   "source_changed"=>CC.git_state()!=source, "complete"=>true))
    path = CC.record_path(suite, "innerblas", 1, header["run_id"])
    CC.write_record(path, header, rows)
    println("Record: $path drift=$drift");flush(stdout)
end
abspath(PROGRAM_FILE) == @__FILE__() && cholesky_panels_main(ARGS)
