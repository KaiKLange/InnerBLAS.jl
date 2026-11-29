include(joinpath(pwd(),"bench","matrix_callers.jl"))
using Libdl, SHA

const ACCELERATE_BLAS = "/System/Library/Frameworks/Accelerate.framework/Versions/A/Frameworks/vecLib.framework/Versions/A/libBLAS.dylib"
const SDK_SUFFIX = raw"$NEWLAPACK$ILP64"

struct AccelerateGemm end
struct LibraryGemm end
for (T, prefix) in ((Float32,"s"),(Float64,"d"),(ComplexF32,"c"),(ComplexF64,"z"))
    symbol = Symbol(prefix, "gemm", SDK_SUFFIX)
    @eval function apple_product!(ta,tb,alpha,A::StridedMatrix{$T},B::StridedMatrix{$T},beta,C::StridedMatrix{$T})
        m,n = size(C)
        k = size(A,ta=='N' ? 2 : 1)
        stride(A,1)==stride(B,1)==stride(C,1)==1 || throw(ArgumentError("unit first stride required"))
        ccall(($(QuoteNode(symbol)),ACCELERATE_BLAS), Cvoid,
            (Ref{UInt8},Ref{UInt8},Ref{Int64},Ref{Int64},Ref{Int64},Ref{$T},Ptr{$T},
             Ref{Int64},Ptr{$T},Ref{Int64},Ref{$T},Ptr{$T},Ref{Int64}),
            UInt8(ta), UInt8(tb), m,n,k,$T(alpha),A,stride(A,2),B,stride(B,2),$T(beta),C,stride(C,2))
        return C
    end
end
function call!(::FocusVariant{AccelerateGemm},c::Case{GemmKernel},o)
    apple_product!(c.kernel.transA,c.kernel.transB,c.alpha,o.A,o.B,c.beta,o.y)
end
function call!(::FocusVariant{LibraryGemm},c::Case{GemmKernel},o)
    T=eltype(o.y)
    BLAS.gemm!(c.kernel.transA,c.kernel.transB,T(c.alpha),o.A,o.B,T(c.beta),o.y)
end
for Alg in (AccelerateGemm,LibraryGemm)
    @eval function variant_operands(::FocusVariant{$Alg},c,index,input_seed::Integer=1)
        return merge(make_operands(c,input_rng(input_seed,index)),(;ws=UInt8[]))
    end
    @eval function depth_weight(::FocusVariant{$Alg},op::Symbol,::Type{T},alpha,dims::Integer...;β=0) where T
        return depth_weight(OpenBLASBackend(),op,T,alpha,dims...;β)
    end
end

# These clock IDs are from the macOS SDK. Process CPU time includes library
# helper threads while the thread clock counts only the Julia caller.
cpu_clock(id) = ccall(:clock_gettime_nsec_np,UInt64,(Cint,),id)
function cpu_probe(T,ta,tb,n)
    A=randn(StableRNG(19),T,n,n)
    B=randn(StableRNG(37),T,n,n)
    C=similar(A)
    product!()=apple_product!(ta,tb,1,A,B,0,C)
    product!()
    op(a,t)=t=='N' ? a : t=='T' ? transpose(a) : adjoint(a)
    reference=op(A,ta)*op(B,tb)
    @assert isapprox(C,reference;rtol=20n*eps(real(T)))
    @assert (@allocated product!())==0
    trials=Dict{String,Any}[]
    for pass in 1:3
        start=time_ns(); proc=cpu_clock(12); thread=cpu_clock(16); calls=0
        while time_ns()-start<500_000_000
            product!()
            calls+=1
        end
        caller_ns=cpu_clock(16)-thread
        process_ns=cpu_clock(12)-proc
        @assert caller_ns>0 && process_ns>0 && isapprox(C,reference;rtol=20n*eps(real(T)))
        push!(trials,Dict("pass"=>pass,"calls"=>calls,"process_cpu_ns"=>process_ns,"caller_cpu_ns"=>caller_ns))
    end
    return Dict("n"=>n,"transA"=>string(ta),"transB"=>string(tb),"trials"=>trials)
end

# Clock each native caller separately so library helper CPU, if any, is
# visible in the process clock. Each thread owns its operands and output.
function concurrent_cpu_probe(T, ta, tb, n)
    Threads.nthreads() == 2 || error("two Julia callers required")
    function operands(i)
        rng = StableRNG(2003 + i)
        A, B = randn(rng,T,n,n), randn(rng,T,n,n)
        C = zeros(T,n,n)
        op(X,t) = t=='N' ? X : t=='T' ? transpose(X) : adjoint(X)
        return (; A,B,C,reference=op(A,ta)*op(B,tb))
    end
    data = [operands(i) for i in 1:2]
    for o in data
        apple_product!(ta,tb,1,o.A,o.B,0,o.C)
        @assert isapprox(o.C,o.reference;rtol=20n*eps(real(T)))
    end
    function window!()
        ready = Threads.Atomic{Int}(0)
        calls = zeros(Int,2)
        thread = zeros(UInt64,2)
        start = time_ns()
        proc = cpu_clock(12)
        Threads.@threads :static for i in 1:2
            o = data[i]
            Threads.atomic_add!(ready,1)
            while ready[] != 2
                GC.safepoint()
            end
            tick = cpu_clock(16)
            wall = time_ns()
            count = 0
            while time_ns()-wall < 500_000_000
                apple_product!(ta,tb,1,o.A,o.B,0,o.C)
                count += 1
            end
            thread[i] = cpu_clock(16)-tick
            calls[i] = count
        end
        process_ns = cpu_clock(12)-proc
        wall_ns = time_ns()-start
        return (;calls,thread,process_ns,wall_ns)
    end
    window!()
    trials = Dict{String,Any}[]
    for pass in 1:3
        w = window!()
        @assert all(>(0),w.calls) && all(o->isapprox(o.C,o.reference;rtol=20n*eps(real(T))),data)
        push!(trials,Dict("pass"=>pass,"calls"=>w.calls,"caller_thread_ns"=>w.thread,
            "caller_cpu_ns"=>sum(w.thread),"process_cpu_ns"=>w.process_ns,"wall_ns"=>w.wall_ns))
    end
    return Dict("n"=>n,"transA"=>string(ta),"transB"=>string(tb),"callers"=>2,"trials"=>trials)
end

function audit()
    Sys.isapple() && Sys.ARCH===:aarch64 || error("an Apple silicon host is required")
    get(ENV,"VECLIB_MAXIMUM_THREADS","")=="1" || error("launch with VECLIB_MAXIMUM_THREADS=1")
    BLAS.set_num_threads(1)
    BLAS.get_num_threads()==1 && occursin("openblas",lowercase(string(BLAS.get_config()))) || error("OpenBLAS control required")
    T=Dict("Float64"=>Float64,"Float32"=>Float32,"ComplexF32"=>ComplexF32,"ComplexF64"=>ComplexF64)[ARGS[3]]
    flags=T<:Complex ? (('N','N'),('T','N'),('C','C')) : (('N','N'),('T','N'))
    flag = parse(Int,ARGS[4])
    flags = (flags[flag],)
    checks=[concurrent_cpu_probe(T,ta,tb,n) for n in (512,1024) for (ta,tb) in flags]
    # One percent is a predeclared diagnostic limit for these half-second windows.
    # Preserve CPU measurements even if qualification fails before kernel timing.
    metadata=Dict("library"=>ACCELERATE_BLAS,"suffix"=>SDK_SUFFIX,"veclib_threads"=>"1",
                  "openblas"=>string(BLAS.get_config()),"cpu_checks"=>checks,
                  "probe_sha256"=>bytes2hex(sha256(read(@__FILE__))))
    open(joinpath(ENV["INNERBLAS_ACCELERATE_DIAGNOSTICS"],"cpu-c2-$(ARGS[3])-$(ARGS[2])-$(flag).toml"),"w") do f
        TOML.print(f,metadata)
    end
    all(r["process_cpu_ns"]<=1.01*r["caller_cpu_ns"] for c in checks for r in c["trials"]) ||
        error("process CPU exceeds caller CPU by more than one percent")
    cases(t)=[Case(GemmKernel(ta,tb,k),t,m,n;alpha=0.7,beta=-0.3)
              for (m,n,k) in ((31,31,31),(64,64,64),(129,33,79),(255,17,129),(128,128,128))
              for (ta,tb) in flags]
    variants(t)=(FocusVariant("fast",IB.Fast(),true),FocusVariant("openblas",LibraryGemm(),false),
                 FocusVariant("accelerate",AccelerateGemm(),false))
    matrix_callers_main(ARGS[1:3];input_seed=1423,order_seed=1427,make_cases=cases,make_variants=variants,suite="m1-accelerate-gemm-two-callers",rounds=16,
                        extra=Dict("accelerate_diagnostics"=>metadata))
end
audit()
