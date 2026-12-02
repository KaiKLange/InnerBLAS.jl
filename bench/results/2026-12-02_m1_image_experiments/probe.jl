using LinearAlgebra, Random, Statistics, SHA, TOML

const project_root = realpath(joinpath(dirname(Base.active_project()), ".."))
const time_load = @elapsed @eval using InnerBLAS
const IB = InnerBLAS
const revision = readchomp(`git -C $project_root rev-parse HEAD`)
const patch = read(`git -C $project_root diff HEAD`)
const cache = Base.pkgorigins[Base.PkgId(IB)].cachepath
const image_path = Base.ocachefile_from_cachefile(cache)
const target = only(Base.parse_image_targets(Base.parse_cache_header(cache)[6])).name
@assert realpath(dirname(dirname(pathof(IB)))) == project_root && target == Sys.CPU_NAME == "apple-m1"
BLAS.set_num_threads(1)
const mode, variant, parameter, outfile = ARGS
@assert patch == (variant == "base" ? UInt8[] : read(joinpath(@__DIR__,variant*".patch")))
const types = (Float32,Float64,ComplexF32,ComplexF64)

function identity_record()
    return Dict{String,Any}("revision"=>revision, "patch_sha256"=>bytes2hex(sha256(patch)),
        "image_sha256"=>bytes2hex(open(sha256,image_path)), "image_bytes"=>filesize(image_path),
        "cache_bytes"=>filesize(cache), "julia"=>string(VERSION), "target"=>target,
        "script_sha256"=>bytes2hex(open(sha256,@__FILE__)), "load_s"=>time_load,
        "variant"=>variant, "mode"=>mode, "parameter"=>parameter)
end

function triangular(rng,T,m,n,upper,route)
    A = randn(rng,T,m,m) ./ real(T)(8sqrt(m))
    A[diagind(A)] .= 2
    B = randn(rng,T,m,n)
    C = copy(B)
    # Transpose avoids the stored-A column driver. Use both substitution directions.
    f = T <: Real ? 'T' : 'C'
    alpha = real(T)(0.75)
    expected = BLAS.trsm!('L',upper,f,'N',T(alpha),A,copy(B))
    alg = route == :six ? IB.Unpacked{32 ÷ sizeof(real(T)),1,6,1}() : IB.Fast()
    run = () -> (IB.trsm!('L',upper,f,'N',alpha,A,C,alg); nothing)
    return (;run,reset=()->copyto!(C,B),C,expected,k=m)
end

function product(rng,T,m,n,ta,route)
    k = 129
    tb = T <: Real ? 'N' : 'C'
    A = randn(rng,T,ta == 'N' ? (m,k) : (k,m))
    B = randn(rng,T,tb == 'N' ? (k,n) : (n,k))
    initial = randn(rng,T,m,n)
    C = copy(initial)
    a,b = real(T)(0.75),real(T)(-0.25)
    expected = BLAS.gemm!(ta,tb,T(a),A,B,T(b),copy(initial))
    alg = route == :dots ? IB.Vectorized{32 ÷ sizeof(real(T)),4}() : IB.Fast()
    run = () -> (IB.gemm!(ta,tb,a,A,B,b,C,alg); nothing)
    return (;run,reset=()->copyto!(C,initial),C,expected,k)
end

function sample(f,reps)
    elapsed = UInt64(0)
    for _ in 1:reps
        f.reset()
        t = time_ns()
        f.run()
        elapsed += time_ns()-t
    end
    return elapsed/reps
end

function check(f)
    f.reset()
    f.run()
    @assert norm(f.C-f.expected) <= 8*f.k*eps(real(eltype(f.C)))*norm(f.expected)
    digest = bytes2hex(sha256(reinterpret(UInt8,vec(f.C))))
    f.reset()
    bytes = @allocated f.run()
    @assert bytes == 0
    return digest
end

if mode == "cold"
    include(joinpath(project_root,"bench","compilation_timing.jl"))
    const T = only(filter(t->string(t)==parameter,types))
    const A = randn(Xoshiro(122),T,64,64)
    const B = Matrix{T}(I,64,64)
    const C = zeros(T,64,64)
    const a,b = one(real(T)),zero(real(T))
    const call = :(IB.gemm!('N','N',a,A,B,b,C))
    function timed(ex)
        t = compilation_stamp()
        Core.eval(Main,ex)
        return collect(compilation_seconds(t,compilation_stamp()))
    end
    Base.cumulative_compile_timing(true)
    timed(:(nothing))
    first_call,second_call = timed(call),timed(call)
    @assert C == A && second_call[2] == 0
    record = merge(identity_record(),Dict("first_s"=>first_call,"second_s"=>second_call))
else
    @eval module Cal
        include(joinpath(Main.project_root,"bench","harness.jl"))
    end
    function measure()
        Cal.check_measurement_settings()
        seed = parse(Int,parameter)
        rng = Xoshiro(seed)
        cases = mode == "split" ?
            [(T,m,n,u,r) for T in types for m in (37,97) for n in (3,5,6,7,9,11)
             for u in "UL" for r in (:six,:fast)] :
            [(T,m,n,t,r) for T in types for (m,n) in ((3,3),(4,5),(6,7),(7,9),(8,10))
             for t in "NT" for r in (:dots,:fast)]
        make = mode == "split" ? triangular : product
        fixtures = [make(Xoshiro(seed+i),x...) for (i,x) in enumerate(cases)]
        digests = map(check,fixtures)
        reps = [clamp(ceil(Int,150000/max(1,sample(f,8))),1,2048) for f in fixtures]
        buffers = Cal.calibration_buffers(;callers=1)
        Cal.calibrate(;buffers)
        GC.gc()
        before = Cal.calibrate(;buffers)
        samples = [Float64[] for _ in cases]
        for _ in 1:9
            for i in randperm(rng,length(cases))
                push!(samples[i],sample(fixtures[i],reps[i]))
            end
        end
        after = Cal.calibrate(;buffers)
        rows = [Dict("case"=>join(cases[i],"/"),"bits"=>digests[i],"ns"=>samples[i],
                     "reps"=>reps[i]) for i in eachindex(cases)]
        return merge(identity_record(),Dict("before"=>before,"after"=>after,
                    "calibration_drift"=>Cal.calibration_drift(before,after),"rows"=>rows))
    end
    record = measure()
end
@assert read(`git -C $project_root diff HEAD`) == patch
open(io -> TOML.print(io,record),outfile,"w")
