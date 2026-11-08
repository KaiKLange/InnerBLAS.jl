# Public sycong! policies on dense Float64 or ComplexF64 arrays. Each process
# warms all variants, validates one update against dense BLAS products, checks
# allocations and the untouched triangle, then times three shuffled passes.
# Repeated timed updates use beta=0.5 and converge to a bounded fixed point.
# Usage: julia -t1 --project=bench bench/sycong_profiles.jl Float64 T [small|large] [sample]
#        [--profile=neon]
# Quick harness calibration brackets the timings; these are screening results,
# not evidence for changing portable defaults. The profile of `Fast(profile)` is
# that of the register file of --profile, by default the host's
# (`default_register_file`). The optional sample argument collects CPU samples
# for Fast() and Fast(profile).
module SycongCalibration
include("harness.jl")
end
include("congruence_small_routes.jl")
using LinearAlgebra, Profile
const SC = SycongCalibration

@noinline function sycong_profile_call(trans, A, U, C, ws, alg)
    IB.sycong!('L', trans, 'L', 0.75, A, U, 0.5, C, ws, alg)
    return nothing
end

sycong_profile_allocations(args::Tuple) = @allocated call_loop(sycong_profile_call, args, 1)

function sycong_profile_case(T, trans, m, n, rng; file::Symbol=:neon)
    A = randn(rng, T, m, m)
    U = randn(rng, T, trans == 'T' ? m : n, trans == 'T' ? n : m)
    C = randn(rng, T, n, n)
    M = Matrix(Symmetric(A, :L))
    V = trans == 'T' ? transpose(U) : U
    expected = 0.75 * V * M * transpose(V) + 0.5 * C
    scale = 0.75 * norm(U)^2 * norm(M) + 0.5 * norm(C)
    tolerance = 32 * max(m, n) * eps(real(T)) * scale
    policies = ("fast" => IB.Fast(), "fast-$file" => IB.Fast(IB.gemm_profile(T, file)),
                "composition" => IB.default_gemm(T),
                "split" => IB.Split(IB.default_gemm(T)))
    variants = []
    for (name, alg) in policies
        output = copy(C)
        ws = zeros(UInt8, IB.sycong_workspace_size(T, trans, m, n, alg))
        args = (trans, A, U, output, ws, alg)
        Base.invokelatest(sycong_profile_call, args...)
        error = norm(tril(output - expected))
        @assert error <= tolerance (T, trans, m, n, name, error, tolerance)
        @assert all(isequal(output[i, j], C[i, j]) for j in 1:n for i in 1:(j - 1))
        Base.invokelatest(call_loop, sycong_profile_call, args, 2)
        bytes = Base.invokelatest(sycong_profile_allocations, args)
        @assert bytes == 0 (name, bytes)
        push!(variants, (; name, args, error, tolerance, workspace=length(ws)))
    end
    return (; m, n, variants)
end

# Compile the profiling loop before enabling Julia's sampling timer.
function sycong_profile_work(jobs)
    for (args, calls) in jobs
        Base.invokelatest(call_loop, sycong_profile_call, args, calls)
    end
    return nothing
end

function sycong_profiles_main(args)
    file, args = SC.profile_option(args)
    T = Dict("Float64" => Float64, "ComplexF64" => ComplexF64)[args[1]]
    trans = only(args[2])
    trans in ('N', 'T') || error("expected N or T")
    group = length(args) >= 3 ? args[3] : "small"
    group in ("small", "large") || error("expected small or large")
    shapes = group == "small" ? [(16, 2), (32, 3), (32, 32), (48, 48), (64, 64)] :
                                [(128, 128), (256, 256), (512, 64), (512, 128)]
    BLAS.set_num_threads(1)
    SC.check_measurement_settings()
    source = SC.measurement_source_state()
    rng = Xoshiro(1)
    println("Warm and validate $T $trans $group"); flush(stdout)
    cases = [Base.invokelatest(sycong_profile_case, T, trans, m, n, rng; file)
             for (m, n) in shapes]
    println("Validated and warmed $(length(cases)) shapes, four policies each"); flush(stdout)
    buffers = Base.invokelatest(SC.calibration_buffers; callers=1, quick=true)
    before = Base.invokelatest(SC.calibrate; callers=[1], quick=true, buffers)
    rows = Dict{String,Any}[]
    for pass in 1:3, c in shuffle(rng, cases), v in shuffle(rng, c.variants)
        seconds = Base.invokelatest(call_time, sycong_profile_call, v.args)
        push!(rows, Dict("m" => c.m, "n" => c.n, "variant" => v.name,
            "pass" => pass, "seconds_minimum" => seconds, "workspace_bytes" => v.workspace,
            "error_norm" => v.error, "tolerance" => v.tolerance, "allocated_bytes" => 0))
        println("pass=$pass m=$(c.m) n=$(c.n) $(v.name) us=$(1e6 * seconds)"); flush(stdout)
    end
    after = Base.invokelatest(SC.calibrate; callers=[1], quick=true, buffers)
    drift = SC.calibration_drift(before, after)
    suite = "sycong-profiles-$T-$trans-$group"
    header = SC.record_header(; suite, backend="innerblas", backend_version="",
        backend_config="Fast, Fast($file), composition, split", callers=1,
        t_min=before["t_min"], input_seed=1, order_seed=1,
        calibration_before=before, calibration_after=after, source_state=source,
        extra=Dict("quick" => true, "calibration_drift" => drift,
            "disturbed" => drift > 0.05 || SC.git_state() != source,
            "source_changed" => SC.git_state() != source, "complete" => true,
            "element_type" => string(T), "transpose" => string(trans)))
    path = SC.record_path(suite, "innerblas", 1, header["run_id"])
    SC.write_record(path, header, rows)
    println("Record: $path; drift=$drift"); flush(stdout)
    if length(args) >= 4 && args[4] == "sample"
        for index in 1:2
            jobs = [(c.variants[index].args,
                     max(1, round(Int, 0.25 / Base.invokelatest(
                         call_time, sycong_profile_call, c.variants[index].args)))) for c in cases]
            Base.invokelatest(sycong_profile_work, jobs)
            Profile.clear()
            Profile.@profile Base.invokelatest(sycong_profile_work, jobs)
            open(path * ".$(cases[1].variants[index].name).profile.txt", "w") do io
                Profile.print(IOContext(io, :displaysize => (200, 240));
                              format=:flat, sortedby=:count, mincount=5)
            end
        end
    end
    return path
end

abspath(PROGRAM_FILE) == @__FILE__() && sycong_profiles_main(ARGS)
