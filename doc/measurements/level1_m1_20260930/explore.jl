# Exploratory level 1 measurements. Run from the repository root:
# julia --startup-file=no --project=bench -t 1 doc/measurements/level1_m1_20260930/explore.jl baseline
# Modes: baseline, sweep, streaming. Output is CSV plus a metadata TOML file.
# Uses the repository timing policies: restore updates outside timed calls.
using InnerBLAS, LinearAlgebra, StableRNGs, Random, TOML, Dates
const ROOT = normpath(joinpath(@__DIR__, "..", "..", ".."))
include(joinpath(ROOT, "bench", "harness.jl"))
const IB = InnerBLAS
BLAS.set_num_threads(1)
check_measurement_settings()

struct AlgorithmBackend{A} <: Backend
    alg::A
end
bl_dot(b::AlgorithmBackend, c::Bool, x, y) = c ? IB.dotc(x,y,b.alg) : IB.dotu(x,y,b.alg)
bl_axpy!(b::AlgorithmBackend,a,x,y) = IB.axpy!(a,x,y,b.alg)
bl_axpby!(b::AlgorithmBackend,a,x,d,y) = IB.axpby!(a,x,d,y,b.alg)
bl_scal!(b::AlgorithmBackend,a,y) = IB.scal!(a,y,b.alg)
bl_copy!(b::AlgorithmBackend,y,x) = IB.copy!(y,x,b.alg)
bl_swap!(b::AlgorithmBackend,x,y) = IB.swap!(x,y,b.alg)
bl_fill!(b::AlgorithmBackend,y,a) = IB.fill!(y,a,b.alg)
bl_asum(b::AlgorithmBackend,x) = IB.asum(x,b.alg)
bl_iamax(b::AlgorithmBackend,x) = IB.iamax(x,b.alg)
bl_nrm2(b::AlgorithmBackend,x) = IB.nrm2(x,b.alg)
bl_rot!(b::AlgorithmBackend,x,y,c,s) = IB.rot!(x,y,c,s,b.alg)

const KERNEL_LIST = [DotKernel(true), DotKernel(false), AsumKernel(), IamaxKernel(),
    Nrm2Kernel(), AxpyKernel(), AxpbyKernel(), ScalKernel(), RotKernel(),
    CopyKernel(), SwapKernel(), FillKernel()]

function makecase(k,T,n; stride=1, scalar="real")
    a = scalar == "complex" ? T(0.6,0.2) : real(T)(0.6)
    b = scalar == "complex" ? T(0.7,-0.3) : real(T)(0.8)
    k isa RotKernel && (a = real(T)(0.6))
    return Case(k,T,0,n; stride,alpha=a,beta=b)
end

function emit(io,mode,pass,label,c,t)
    scalar = c.alpha isa Complex || c.beta isa Complex ? "complex" : "real"
    println(io,join((mode,pass,label,kernel_name(c),eltype_of(c),c.n,c.stride,scalar,
        t.seconds_min*1e9,t.seconds_median*1e9,t.samples,t.policy,t.batch,t.allocated),','))
    flush(io)
end

function measure(io,mode,c,variants; seconds=0.015,passes=2)
    ops = make_operands(c,StableRNG(20260930+c.n))
    for pass in 1:passes
        order = isodd(pass) ? variants : reverse(variants)
        for (label,b) in order
            t = time_case(b,c,ops;seconds)
            emit(io,mode,pass,label,c,t)
        end
    end
end

function baseline(io)
    for T in (Float64,ComplexF64,Float32,ComplexF32), k in KERNEL_LIST
        k isa DotKernel && !k.conj && T <: Real && continue
        for n in (0,1,7,32,65,256,4096,65536,1048576)
            c = makecase(k,T,n)
            measure(io,"baseline",c,["default"=>InnerBLASBackend(),"openblas"=>OpenBLASBackend()])
        end
        if T <: Complex && k isa Union{AxpyKernel,AxpbyKernel,ScalKernel,RotKernel}
            for n in (32,256,4096,65536)
                measure(io,"baseline",makecase(k,T,n;scalar="complex"),
                    ["default"=>InnerBLASBackend(),"openblas"=>OpenBLASBackend()])
            end
        end
        for n in (32,4096,65536)
            measure(io,"baseline",makecase(k,T,n;stride=2),
                ["default"=>InnerBLASBackend(),"openblas"=>OpenBLASBackend()])
        end
        println("baseline ",T," ",nameof(typeof(k))); flush(stdout)
    end
end

function sweep(io)
    for T in (Float64,ComplexF64), k in KERNEL_LIST
        k isa DotKernel && !k.conj && continue
        scalar = T <: Complex && k isa Union{AxpyKernel,AxpbyKernel,ScalKernel,RotKernel} ? "complex" : "real"
        variants = Pair{String,Backend}["default"=>InnerBLASBackend()]
        for (W,U) in ((1,1),(2,2),(2,4),(2,8),(4,2),(4,3),(4,4),(4,8),(8,1),(8,2),(8,3),(8,4),(8,8),(16,2))
            push!(variants,"v$(W)x$(U)"=>AlgorithmBackend(IB.Vectorized{W,U}()))
        end
        for n in (32,4096,65536)
            measure(io,"sweep",makecase(k,T,n;scalar),variants;seconds=0.012)
        end
        println("sweep ",T," ",nameof(typeof(k))); flush(stdout)
    end
end

function streaming(io)
    for T in (Float64,ComplexF64), k in (CopyKernel(),FillKernel())
        W = IB.default_width(T)
        variants = Pair{String,Backend}["default"=>InnerBLASBackend(),
            "temporal"=>AlgorithmBackend(IB.Vectorized{W,2}()),
            "stream"=>AlgorithmBackend(IB.Streaming{W,2}(0)),
            "openblas"=>OpenBLASBackend()]
        for outbytes in (2^20,2^21,3*2^20,2^22,6*2^20,2^23,12*2^20,2^24,2^25)
            measure(io,"streaming",makecase(k,T,outbytes÷sizeof(T)),variants;seconds=0.08,passes=4)
        end
        println("streaming ",T," ",nameof(typeof(k))); flush(stdout)
    end
end

function main(mode)
    open(joinpath(@__DIR__,mode*"_metadata.toml"),"w") do io
        TOML.print(io,Dict("commit"=>strip(read(`git -C $ROOT rev-parse HEAD`,String)),
            "time_utc"=>string(now(UTC)),"julia"=>string(VERSION),"cpu"=>Sys.CPU_NAME,
            "blas"=>string(BLAS.get_config()),"blas_threads"=>BLAS.get_num_threads(),
            "julia_threads"=>Threads.nthreads(),"bounds"=>Int(Base.JLOptions().check_bounds),
            "seed"=>20260930,"mode"=>mode,"power_mode"=>power_mode(),
            "cache_levels"=>cache_levels(),"source_file"=>relpath(@__FILE__, joinpath(@__DIR__, "..", "..", ".."))))
    end
    open(joinpath(@__DIR__,mode*".csv"),"w") do io
        println(io,"mode,pass,variant,kernel,type,n,stride,scalar,min_ns,median_ns,samples,policy,batch,allocated")
        mode == "baseline" ? baseline(io) : mode == "sweep" ? sweep(io) :
            mode == "streaming" ? streaming(io) : error("unknown mode")
    end
end
abspath(PROGRAM_FILE) == @__FILE__() && main(first(ARGS))
