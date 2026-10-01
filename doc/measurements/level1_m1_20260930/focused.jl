# Focused comparisons with a common output-batch size for every variant.
# Usage: julia --startup-file=no --project=bench -t 1 path/to/focused.jl prototypes
# Other modes: consumer, finalists. Output sanity checks are outside timing.
include(joinpath(@__DIR__,"explore.jl"))
using InteractiveUtils
include(joinpath(@__DIR__,"proto_axpy.jl"))
include(joinpath(@__DIR__,"proto_nrm2.jl"))

struct GroupBackend{G} <: Backend end
bl_nrm2(::GroupBackend{32},x) = Nrm2GroupPrototypes.nrm2_group32(x)
bl_nrm2(::GroupBackend{64},x) = Nrm2GroupPrototypes.nrm2_group64(x)

function fixed_time(b,c,ops;seconds=0.04,consumer=false)
    nb = reads_output(c) ? clamp(8192 ÷ max(output_bytes(c,ops),1),1,32) : 1
    copies = reads_output(c) ? [with_output_copy(c,ops) for _ in 1:nb] : [ops]
    if consumer
        f = let b=b,c=c,ops=ops
            () -> (call!(b,c,ops); IB.asum(ops.y))
        end
        bm = Chairmarks.benchmark(nothing,nothing,f,nothing;seconds)
    elseif reads_output(c)
        setup = let c=c,copies=copies
            () -> (foreach(o->restore!(c,o),copies);copies)
        end
        f = let b=b,c=c,nb=nb
            cs -> run_round(b,c,cs,nb)
        end
        bm = Chairmarks.benchmark(nothing,setup,f,nothing;seconds,evals=1)
    else
        f = let b=b,c=c,ops=ops
            () -> call!(b,c,ops)
        end
        bm = Chairmarks.benchmark(nothing,nothing,f,nothing;seconds)
    end
    return summarize(bm,consumer ? "consume" : "fixed",nb)
end

equalbits(x::Number,y::Number) = isequal(x,y)
equalbits(x::AbstractArray,y::AbstractArray) = all(isequal(a,b) for (a,b) in zip(x,y))
equalbits(x::Tuple,y::Tuple) = all(equalbits(a,b) for (a,b) in zip(x,y))

function fixed_compare(io,checkio,mode,c,variants;profile="random",passes=4,seconds=0.04,consumer=false)
    ops = make_operands(c,StableRNG(20260930+c.n))
    if profile == "zeros"
        ops.x[1:16:end] .= zero(eltype(ops.x))
    elseif profile == "extremes"
        ops.x[1:511:end] .= eltype(ops.x)(1e-200)
        ops.x[2:997:end] .= eltype(ops.x)(1e200)
    elseif profile == "increasing"
        ops.x .= eltype(ops.x).(1:length(ops.x))
    elseif profile == "ties"
        ops.x[1:17:end] .= eltype(ops.x)(100)
    elseif profile == "nan"
        ops.x[end÷2] = eltype(ops.x)(NaN)
    end
    expected = snapshot(call!(InnerBLASBackend(),c,restore!(c,ops)))
    for (label,b) in variants
        got = snapshot(call!(b,c,restore!(c,ops)))
        println(checkio,join((mode,profile,label,kernel_name(c),eltype_of(c),c.n,equalbits(got,expected)),','))
    end
    flush(checkio)
    for pass in 1:passes
        for (label,b) in (isodd(pass) ? variants : reverse(variants))
            t = fixed_time(b,c,ops;seconds,consumer)
            emit(io,mode*"_"*profile,pass,label,c,t)
        end
    end
end

function prototypes(io,checkio)
    for T in (ComplexF32,ComplexF64), scalar in ("real","complex"), n in (7,32,65,256,4096,65536)
        W = IB.default_width(T)
        variants = ["default"=>InnerBLASBackend(),
            "raw_default"=>AlgorithmBackend(RawAxpyPrototype.RawAxpy{W,2}()),
            "raw_narrow"=>AlgorithmBackend(RawAxpyPrototype.RawAxpy{W÷2,2}())]
        fixed_compare(io,checkio,"raw_axpy",makecase(AxpyKernel(),T,n;scalar),variants)
    end
    println("raw axpy complete");flush(stdout)
    for T in (Float64,ComplexF64), profile in ("random","zeros","extremes"), n in (32,4096,65536)
        variants = ["default"=>InnerBLASBackend(),"group32"=>GroupBackend{32}(),"group64"=>GroupBackend{64}()]
        fixed_compare(io,checkio,"nrm2_groups",makecase(Nrm2Kernel(),T,n),variants;profile)
    end
    println("nrm2 groups complete");flush(stdout)
    # Save the exact native code behind the split and raw complex axpy variants.
    for T in (ComplexF32,ComplexF64), A in (real(T),T)
        W=IB.default_width(T)
        for alg in (IB.Vectorized{W,2}(),RawAxpyPrototype.RawAxpy{W,2}())
            name = string(T,"_",A,"_",nameof(typeof(alg)))
            open(joinpath(@__DIR__,name*".s"),"w") do io
                code_native(io,IB.axpy_kernel!,Tuple{typeof(alg),IB.UnitStride,A,Vector{T},Vector{T},Int};debuginfo=:none)
            end
        end
    end
end

function consumer(io,checkio)
    for k in (CopyKernel(),FillKernel()), outbytes in (2^20,2^22,2^23,2^24,2^25)
        variants = ["default"=>InnerBLASBackend(),
            "temporal"=>AlgorithmBackend(IB.Vectorized{8,2}()),
            "stream"=>AlgorithmBackend(IB.Streaming{8,2}(0))]
        fixed_compare(io,checkio,"consumer",makecase(k,Float64,outbytes÷8),variants;seconds=0.06,consumer=true)
    end
end

function finalists(io,checkio)
    configs = ((DotKernel(true),Float64,((4,4),(8,4),(16,2))),
        (DotKernel(true),ComplexF64,((2,4),(4,3),(4,4),(8,1))),
        (AsumKernel(),Float64,((4,3),(8,3),(8,4),(16,2))),
        (IamaxKernel(),Float64,((2,4),(4,4),(8,2),(8,4))),
        (IamaxKernel(),ComplexF64,((2,4),(4,2),(4,4),(8,2))))
    for n in (32,4096,65536)
        vs = ["default"=>InnerBLASBackend(),"explicit_same"=>AlgorithmBackend(IB.Vectorized{4,2}())]
        fixed_compare(io,checkio,"axpby_same",makecase(AxpbyKernel(),ComplexF64,n;scalar="complex"),vs;passes=6,seconds=0.05)
    end
    for (k,T,params) in configs, n in (32,4096,65536,1048576)
        variants = Pair{String,Backend}["default"=>InnerBLASBackend(),"openblas"=>OpenBLASBackend()]
        for (W,U) in params
            push!(variants,"v$(W)x$(U)"=>AlgorithmBackend(IB.Vectorized{W,U}()))
        end
        fixed_compare(io,checkio,"finalists",makecase(k,T,n),variants;passes=6,seconds=0.05)
    end
end

function focus_main(mode)
    open(joinpath(@__DIR__,mode*"_checks.csv"),"w") do checkio
        println(checkio,"mode,profile,variant,kernel,type,n,bits_match_default")
        open(joinpath(@__DIR__,mode*".csv"),"w") do io
            println(io,"mode,pass,variant,kernel,type,n,stride,scalar,min_ns,median_ns,samples,policy,batch,allocated")
            mode == "prototypes" ? prototypes(io,checkio) : mode == "consumer" ? consumer(io,checkio) :
                mode == "finalists" ? finalists(io,checkio) : error("unknown mode")
        end
    end
end
abspath(PROGRAM_FILE) == @__FILE__() && focus_main(first(ARGS))
