# Calibrated reduction and alignment experiments, one type and part per process.
# JULIA_IMAGE_THREADS=1 julia -t1 --project=bench bench/level1_study.jl reductions Float64
# Parts: reductions, norms (held-out NRM2 candidates), iamax (comparison forms), peeling, batch.
# Optional third argument: seconds per variant
# per pass (default 0.02). Three shuffled passes follow compilation and validation.
# Records use the full harness calibration and retain rejected runs.
include("harness.jl")
using Random: Xoshiro, shuffle
const IB = InnerBLAS

module AlignmentInputs
using Random
include("alignment_inputs.jl")
end

# Restore mutable operands before each sample, outside the measured interval.
# A finite batch bounds the update of axpy_dot! and gives the result a use.
@noinline study_call(f::F) where {F} = f()
function study_loop(f::F, count) where {F}
    for _ in 1:count
        Base.donotdelete(study_call(f))
    end
end
function study_time(f::F, reset::S; seconds=0.02) where {F,S}
    reset()
    study_loop(f, 8)
    reset()
    t = @elapsed study_loop(f, 64)
    count = clamp(round(Int, 2e-4 / max(t / 64, 1e-9)), 1, 4096)
    times = Float64[]
    elapsed = 0.0
    while elapsed < seconds || length(times) < 7
        reset()
        t = @elapsed study_loop(f, count)
        push!(times, t / count)
        elapsed += t
    end
    reset()
    allocated = @allocated study_call(f)
    return (; seconds_min=minimum(times), seconds_median=median(times),
            samples=length(times), batch=count, allocated_bytes=allocated)
end

function reduction_function(op, alg, x, y)
    op === :dotc && return () -> IB.dotc(x, y, alg)
    op === :dotu && return () -> IB.dotu(x, y, alg)
    op === :asum && return () -> IB.asum(x, alg)
    op === :nrm2 && return () -> IB.nrm2(x, alg)
    op === :iamax && return () -> IB.iamax(x, alg)
    error("unsupported reduction $op")
end

function check_reduction(op, alg, x, y)
    f = reduction_function(op, alg, x, y)
    R = real(eltype(x))
    S = R === Float32 ? Float64 : BigFloat
    Q = eltype(x) <: Complex ? Complex{S} : S
    xx, yy = Q.(x), Q.(y)
    reference = reduction_function(op, IB.Reference(), xx, yy)()
    actual = f()
    if op === :iamax
        @assert actual == IB.iamax(x, IB.Reference())
    else
        kernel = getfield(IB, op)
        d = IB.rounding_depth(kernel, alg, eltype(x), length(x))
        mu = IB.underflow_weight(kernel, alg, eltype(x), length(x))
        du = S(d) * S(eps(R)) / 2
        @assert du < 1
        gamma = du / (1 - du)
        scale = op in (:dotc, :dotu) ? sum(abs.(xx) .* abs.(yy)) : abs(reference)
        factor = op in (:dotc, :dotu) && eltype(x) <: Complex ? sqrt(S(2)) : one(S)
        bound = factor * gamma * scale + (1 + gamma) / 2 * S(mu) * S(nextfloat(zero(R)))
        @assert abs(actual - reference) <= bound
    end
    return nothing
end

function reduction_cases(T;
                         kernels=T <: Complex ? (:dotc, :dotu, :asum, :nrm2, :iamax) :
                                                (:dotc, :asum, :nrm2, :iamax),
                         lengths=(1, 3, 7, 8, 9, 15, 16, 17, 31, 32, 33, 63, 64, 65,
                                  127, 257, 1024, 8192, 65536),
                         parameters=((16, 1), (16, 2), (16, 4), (32, 1), (32, 2),
                                     (32, 4), (64, 1), (64, 2), (64, 4)))
    rng = Xoshiro(301)
    list = []
    for op in kernels, n in lengths, stride in (1, 2)
        x = view(randn(rng, T, stride * n + 1), 2:stride:(stride * n + 1))
        y = view(randn(rng, T, stride * n + 1), 2:stride:(stride * n + 1))
        default = IB.default_algorithm(getfield(IB, op), T)
        algorithms = [("default", default), ("fast", IB.Fast())]
        for (bytes, unroll) in parameters
            alg = IB.Vectorized{max(1, bytes ÷ sizeof(T)),unroll}()
            alg == default || push!(algorithms, ("v$(bytes)u$(unroll)", alg))
        end
        if op === :nrm2
            W, U = typeof(default).parameters
            push!(algorithms, ("sequential", IB.Nrm2Sequential{W,U}()))
        end
        for (name, alg) in algorithms
            f = reduction_function(op, alg, x, y)
            fields = Dict{String,Any}("kernel"=>string(op), "n"=>n, "stride"=>stride,
                "offset"=>1, "variant"=>name, "algorithm"=>string(alg))
            push!(list, (; fields, f, reset=()->nothing,
                validate=()->check_reduction(op, alg, x, y)))
        end
    end
    return list
end

# Keep the public kernel's width, traversal and chunk size fixed. The form
# changes only the implementation of the lane maxima and NaN detection.
function iamax_with_form(x::AbstractVector{T}, ::IB.Vectorized{W,U}, form) where {T,W,U}
    n = length(x)
    lay = IB.layout(x)
    GC.@preserve x begin
        y = lay isa IB.NonUnitStride ? IB.Strided(x) : x
        if n < IB.iamax_search_length(T)
            chunk = IB.iamax_chunk(Val(W), Val(1), real(T))
            return IB.viamax(Val(W), Val(1), lay, T, y, n, chunk, form)
        end
        chunk = IB.iamax_chunk(Val(W), Val(U), real(T))
        return IB.viamax_search(Val(W), Val(U), lay, T, y, n, chunk, form)
    end
end

function iamax_form_cases(T, part="iamax")
    rng = Xoshiro(305)
    threshold = IB.iamax_search_length(T)
    lengths = sort!(unique!([2 .^ (4:13); 17; 31; threshold-1; threshold+1; 8191]))
    list = []
    for n in lengths, stride in (1, 2)
        x = view(randn(rng, T, stride*n), 1:stride:stride*n)
        # Draw every vector before filtering so a split run uses the same
        # inputs as the full grid on either side of the search threshold.
        part == "iamax-short" && n >= threshold && continue
        part == "iamax-search" && n < threshold && continue
        alg = IB.default_algorithm(IB.iamax, x)
        expected = IB.iamax(x, IB.Reference())
        for (name, form) in (("baseline-select", Val(:select)), ("maximum", Val(:maximum)))
            f = () -> iamax_with_form(x, alg, form)
            fields = Dict{String,Any}("kernel"=>"iamax", "n"=>n, "stride"=>stride,
                "offset"=>0, "variant"=>name, "algorithm"=>string(alg))
            validate = () -> (@assert f() == expected)
            push!(list, (; fields, f, reset=()->nothing, validate))
        end
    end
    return list
end

norm_confirmation_cases(T) = reduction_cases(T; kernels=(:nrm2,),
    lengths=(2, 4, 6, 10, 12, 20, 24, 28, 40, 48, 96, 192, 512, 4096, 32768),
    parameters=((16, 4), (32, 1)))

function peeling_cases(T; ops=(:asum, :nrm2, :dotc, :axpy_dot),
                       byte_sizes=(1024, 4096, 8192, 16384, 32768, 65536, 262144, 1048576))
    rng = Xoshiro(302)
    list = []
    for op in ops, bytes in byte_sizes,
        offset in unique([0; AlignmentInputs.offsets(T)])
        n = bytes ÷ sizeof(T)
        alpha = real(T)(1e-6)
        x, y, z = (AlignmentInputs.placed(rng, T, n, offset) for _ in 1:3)
        y0 = copy(y)
        for (name, alg) in (("default", IB.default_algorithm(op === :axpy_dot ? IB.axpy_dot! : getfield(IB,op), T)),
                            ("fast", IB.Fast()))
            f = op === :axpy_dot ? ()->IB.axpy_dot!(alpha, x, y, z, alg) :
                reduction_function(op, alg, x, y)
            reset = op === :axpy_dot ? ()->copyto!(y, y0) : ()->nothing
            validate = if op === :axpy_dot
                () -> begin
                    reset()
                    actual = f()
                    expected_y = copy(y0)
                    expected = IB.axpy_dot!(alpha, x, expected_y, z, IB.Reference())
                    @assert isequal(y, expected_y)
                    @assert isapprox(actual, expected; atol=32*n*eps(real(T))*sum(abs,expected_y)*maximum(abs,z))
                    reset()
                end
            else
                ()->check_reduction(op, alg, x, y)
            end
            fields = Dict{String,Any}("kernel"=>string(op), "n"=>n, "bytes"=>bytes,
                "offset"=>offset, "stride"=>1, "variant"=>name, "algorithm"=>string(alg))
            fields["alpha"] = op === :axpy_dot ? string(alpha) : ""
            fields["alpha_type"] = op === :axpy_dot ? string(typeof(alpha)) : ""
            push!(list, (; fields, f, reset, validate))
        end
    end
    return list
end

# Experimental gather across independent columns. Each lane has scaled sums
# and transfers after each real component. It is restricted to small batches;
# it does not define a public algorithm or change a default association.
function cross_batch!(r, X::AbstractMatrix{T}, ::Val{W}) where {T,W}
    IB.check_arrays(:nrm2_batch!, r, X)
    m, b = size(X)
    length(r) == b || throw(DimensionMismatch("output length must equal column count"))
    m <= 64 || throw(ArgumentError("cross-batch prototype requires at most 64 rows"))
    R = real(T)
    V = SIMD.Vec{W,R}
    tsml, tbig, ssml, sbig = IB.nrm2_constants(R)
    consts = (V(tsml), V(tbig), V(ssml), V(sbig))
    hl = V(IB.nrm2_lane_threshold(R, 1))
    depth = () -> 4 * m * (T <: Complex ? 2 : 1) + 4
    for j in 1:W:b
        sm = md = bg = zero(V)
        for i in 1:m, component in 1:(T <: Complex ? 2 : 1)
            v = V(ntuple(Val(W)) do lane
                k = j + lane - 1
                a = k <= b ? @inbounds(X[i,k]) : zero(T)
                abs(component == 1 ? real(a) : imag(a))
            end)
            sm, md, bg = IB.nrm2_update((sm,md,bg),v,consts)
            sm, ms, bg = IB.nrm2_lane_move(sm,(md,),bg,hl,V(inv(ssml)),V(sbig))
            md = ms[1]
        end
        for lane in 1:min(W,b-j+1)
            @inbounds r[j+lane-1] = IB.nrm2_combine(sm[lane],md[lane],bg[lane],ssml,sbig,depth)
        end
    end
    return r
end

function batch_cases(T)
    rng = Xoshiro(303)
    list = []
    for m in (1, 3, 8, 16, 32, 64), b in (4, 16, 64), stride in (1, 2)
        X = view(randn(rng,T,stride*m,b),1:stride:stride*m,:)
        r = zeros(real(T),b)
        for (name, f) in (("default", ()->IB.nrm2_batch!(r,X)),
                          ("fast", ()->IB.nrm2_batch!(r,X,IB.Fast())),
                          ("cross2", ()->cross_batch!(r,X,Val(2))),
                          ("cross4", ()->cross_batch!(r,X,Val(4))))
            validate = () -> begin
                reference = [IB.nrm2(view(X,:,j),IB.Reference()) for j in 1:b]
                @assert isapprox(f(), reference; rtol=32*m*eps(real(T)))
            end
            fields = Dict{String,Any}("kernel"=>"nrm2_batch!", "m"=>m,"n"=>b,
                "stride"=>stride,"variant"=>name)
            push!(list,(;fields,f,reset=()->nothing,validate))
        end
    end
    return list
end

function study_main(args)
    part, name = args[1:2]
    T = Dict("Float32"=>Float32,"Float64"=>Float64,
        "ComplexF32"=>ComplexF32,"ComplexF64"=>ComplexF64)[name]
    seconds = length(args) > 2 ? parse(Float64,args[3]) : 0.02
    isfinite(seconds) && seconds > 0 || error("seconds must be positive and finite")
    check_measurement_settings()
    BLAS.set_num_threads(1)
    source = measurement_source_state()
    list = part == "reductions" ? reduction_cases(T) :
        part == "norms" ? norm_confirmation_cases(T) :
        part in ("iamax", "iamax-short", "iamax-search") ? iamax_form_cases(T, part) :
        part == "peeling" ? peeling_cases(T) :
        part == "batch" ? batch_cases(T) : error("unknown Level 1 study part: $part")
    println("Validate and compile $(length(list)) variants"); flush(stdout)
    preparation_start = time_ns()
    for c in list
        c.reset()
        first_call = @timed study_call(c.f)
        c.fields["first_call_seconds"] = first_call.time
        c.fields["first_call_compile_seconds"] = first_call.compile_time
        c.reset()
        c.validate()
        result = study_time(c.f,c.reset; seconds=0.0001)
        @assert result.allocated_bytes == 0
    end
    preparation_seconds = (time_ns() - preparation_start) / 1e9
    println("Full calibration before study"); flush(stdout)
    buffers = calibration_buffers(; callers=1)
    before = calibrate(; callers=[1],buffers)
    suite = "level1-$part-$name"
    header = record_header(;suite,backend="innerblas",backend_version=string(pkgversion(IB)),
        backend_config="explicit study variants",callers=1,t_min=before["t_min"],
        input_seed=Dict("reductions"=>301, "norms"=>301, "peeling"=>302,
                        "batch"=>303, "iamax"=>305, "iamax-short"=>305, "iamax-search"=>305)[part], order_seed=304,
        calibration_before=before,source_state=source,
        extra=Dict("complete"=>false,"disturbed"=>true,"seconds_budget"=>seconds,
            "passes"=>3,"prewarmed"=>true,"eltype"=>name,"quick"=>false,
            "preparation_seconds"=>preparation_seconds))
    path = record_path(suite,"innerblas",1,header["run_id"])
    rows = Dict{String,Any}[]
    try
        rng = Xoshiro(304)
        for pass in 1:3
            for index in shuffle(rng,collect(eachindex(list)))
                c = list[index]
                result = study_time(c.f,c.reset;seconds)
                @assert result.allocated_bytes == 0
                row = merge(copy(c.fields),Dict{String,Any}(string(k)=>v for (k,v) in pairs(result)))
                merge!(row,Dict("pass"=>pass,"input_index"=>index,"eltype"=>name,"check_passed"=>true))
                push!(rows,row)
            end
            println("Completed pass $pass"); flush(stdout)
        end
        println("Full calibration after study"); flush(stdout)
        after = calibrate(;callers=[1],buffers)
        drift = calibration_drift(before,after)
        merge!(header,Dict("calibration_after"=>after,"calibration_drift"=>drift,
            "source_changed"=>git_state()!=source,"disturbed"=>drift>0.05 || git_state()!=source,
            "complete"=>true))
    finally
        write_record(path,header,rows)
        println("Record: $path drift=$(get(header,"calibration_drift",Inf))"); flush(stdout)
    end
end
abspath(PROGRAM_FILE) == @__FILE__() && study_main(ARGS)
