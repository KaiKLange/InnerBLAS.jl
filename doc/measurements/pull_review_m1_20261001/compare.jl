# Run --project=bench -t 1 compare.jl BASELINE_SOURCE_DIR [label].
# BASELINE_SOURCE_DIR contains src/ from git archive 0c345db src.
using InnerBLAS, Chairmarks, Random, Statistics, Printf, TOML, Dates, LinearAlgebra
const ROOT = normpath(joinpath(@__DIR__, "..", "..", ".."))
push!(LOAD_PATH, ROOT)
module Before
    include(joinpath(ARGS[1], "src", "InnerBLAS.jl"))
end
const OLD = Before.InnerBLAS
const NEW = InnerBLAS
BLAS.set_num_threads(1)

function operand(rng, T, n, stride, offset)
    len = max(1, (n - 1) * abs(stride) + 1)
    buf = rand(rng, T, len + 16)
    first = findfirst(j -> UInt(pointer(buf, j)) % 64 == offset, 1:16)
    lo = stride < 0 ? first + len - 1 : first
    return view(buf, lo:stride:(lo + (n - 1) * stride))
end

result(f, ::Val{:dotc}, x,y) = f(x,y)
result(f, ::Val{:asum}, x,y) = f(x)
result(f, ::Val{:iamax}, x,y) = f(x)
result(f, ::Val{:nrm2}, x,y) = f(x)
result(f, ::Val{:axpy!}, x,y) = (f(0.5,x,y); y)
result(f, ::Val{:axpby!}, x,y) = (f(0.5,x,0.5,y); y)
result(f, ::Val{:scal!}, x,y) = (f(0.5,y); y)
result(f, ::Val{:copy!}, x,y) = (f(y,x); y)
result(f, ::Val{:fill!}, x,y) = (f(y,0.5); y)
result(f, ::Val{:rot!}, x,y) = (f(x,y,0.6,0.8); (x,y))

same(a::Number,b::Number) = isequal(a,b)
same(a::AbstractArray,b::AbstractArray) = all(isequal.(a,b))
same(a::Tuple,b::Tuple) = all(same(x,y) for (x,y) in zip(a,b))

function timecase(f,kind::Val{k},x,y;seconds=0.012,reps=1) where {k}
    if k in (:dotc,:asum,:iamax,:nrm2)
        fn = () -> result(f,kind,x,y)
        bm = Chairmarks.benchmark(nothing,nothing,fn,nothing;seconds)
        return (minimum(s.time for s in bm.samples),median(s.time for s in bm.samples),any(s.allocs>0 for s in bm.samples))
    end
    # Fixed-size batch, identical setup and timing policy for both revisions.
    count = clamp(8192 ÷ max(sizeof(eltype(x))*length(x),1),1,32)
    # Preserve the exact pointer offset and stride of y in each output copy.
    rng = Xoshiro(99)
    copies = [(operand(rng,eltype(x),length(x),stride(x,1),Int(UInt(pointer(x))%64)),
               operand(rng,eltype(y),length(y),stride(y,1),Int(UInt(pointer(y))%64))) for _ in 1:count]
    setup = () -> (foreach(p -> (copyto!(p[1],x); copyto!(p[2],y)),copies); copies)
    fn = cs -> (for _ in 1:reps, (a,b) in cs; Base.donotdelete(result(f,kind,a,b)); end)
    bm = Chairmarks.benchmark(nothing,setup,fn,nothing;seconds,evals=1)
    return (minimum(s.time for s in bm.samples)/(count*reps),median(s.time for s in bm.samples)/(count*reps),any(s.allocs>0 for s in bm.samples))
end

function measure(io,checks,k,T,n,stride,offset,profile)
    rng = Xoshiro(17+n)
    x=operand(rng,T,n,stride,offset); y=operand(rng,T,n,stride,offset)
    profile == "increasing" && (x .= T.(1:n))
    profile == "small" && (x .*= sqrt(floatmin(real(T))))
    old=getfield(OLD,k); new=getfield(NEW,k)
    # Compare results outside timing, retaining in-place outputs explicitly.
    xc=operand(rng,T,n,stride,offset); yc=operand(rng,T,n,stride,offset)
    copyto!(xc,x); copyto!(yc,y)
    a=deepcopy(result(old,Val(k),xc,yc))
    copyto!(xc,x); copyto!(yc,y)
    b=result(new,Val(k),xc,yc)
    println(checks,join((k,T,n,stride,offset,profile,same(a,b)),',')); flush(checks)
    for round in 1:4
        variants = isodd(round) ? (("old",old),("new",new)) : (("new",new),("old",old))
        for (label,f) in variants
            mn,md,alloc = timecase(f,Val(k),x,y)
            println(io,join((k,T,n,stride,offset,profile,round,label,mn*1e9,md*1e9,alloc),','));flush(io)
        end
    end
end

function main()
    label=length(ARGS)>1 ? ARGS[2] : "compare"
    open(joinpath(@__DIR__,label*"_checks.csv"),"w") do checks
      println(checks,"kernel,type,n,stride,offset,profile,bits_match")
      open(joinpath(@__DIR__,label*".csv"),"w") do io
        println(io,"kernel,type,n,stride,offset,profile,round,version,min_ns,median_ns,allocated")
        for T in (Float64,ComplexF64,Float32,ComplexF32), k in (:dotc,:asum,:iamax,:nrm2), n in (7,16,32,100,4096,65536)
            measure(io,checks,k,T,n,1,0,"random")
        end
        println("contiguous reductions complete");flush(stdout)
        for T in (Float64,ComplexF64,Float32,ComplexF32), stride in (2,-2), k in (:dotc,:asum,:nrm2), n in (32,4096)
            measure(io,checks,k,T,n,stride,0,"random")
        end
        println("strided reductions complete");flush(stdout)
        for T in (Float64,ComplexF64), n in (512,4096,65536), (k,p) in ((:iamax,"increasing"),(:nrm2,"small"))
            measure(io,checks,k,T,n,1,0,p)
        end
        for T in (Float64,ComplexF64), k in (:axpy!,:axpby!,:scal!,:copy!,:fill!,:rot!), n in (32,512,4096,65536), offset in (0,sizeof(T))
            measure(io,checks,k,T,n,1,offset,"random")
        end
        println("elementwise kernels complete");flush(stdout)
      end
    end
    open(joinpath(@__DIR__,label*"_metadata.toml"),"w") do io
        TOML.print(io,Dict("baseline"=>"f4b705217ad73de04e0e66b5aeb503e823ea41dd",
        "current"=>strip(read(`git -C $ROOT rev-parse HEAD`,String)),"cpu"=>Sys.CPU_NAME,
        "julia"=>string(VERSION),"time_utc"=>string(now(UTC)),"rounds"=>4,
        "threads"=>Threads.nthreads(),"blas_threads"=>BLAS.get_num_threads(),
        "power"=>read(`pmset -g custom`,String),"pinning"=>"none"))
    end
end
abspath(PROGRAM_FILE) == @__FILE__() && main()
