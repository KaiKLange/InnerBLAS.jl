include(joinpath(pwd(),"bench","matrix_callers.jl"))
using SHA
const SDK_BLAS="/System/Library/Frameworks/Accelerate.framework/Versions/A/Frameworks/vecLib.framework/Versions/A/libBLAS.dylib"
const SDK_SUFFIX=raw"$NEWLAPACK$ILP64"
struct AppleTriangle end
struct LibraryTriangle end

for (T,symbol) in ((Float32,"ssymv"),(Float64,"dsymv"),(ComplexF32,"chemv"),(ComplexF64,"zhemv"))
    fn=Symbol(symbol, SDK_SUFFIX)
    @eval function apple_triangle!(u,alpha,A::StridedMatrix{$T},x,beta,y)
        stride(A,1)==1 || error("matrix rows must have unit stride")
        ccall(($(QuoteNode(fn)),SDK_BLAS),Cvoid,
            (Ref{UInt8},Ref{Int64},Ref{$T},Ptr{$T},Ref{Int64},Ptr{$T},Ref{Int64},
             Ref{$T},Ptr{$T},Ref{Int64}),UInt8(u),size(A,1),$T(alpha),A,stride(A,2),
             x,stride(x,1),$T(beta),y,stride(y,1))
        return y
    end
end

function call!(b::FocusVariant{AppleTriangle},c::Case{SymvKernel},o)
    return apple_triangle!(c.kernel.uplo,c.alpha,o.A,o.x,c.beta,o.y)
end
function call!(b::FocusVariant{LibraryTriangle},c::Case{SymvKernel},o)
    T=eltype(o.y)
    f=c.kernel.herm ? BLAS.hemv! : BLAS.symv!
    return f(c.kernel.uplo,T(c.alpha),o.A,o.x,T(c.beta),o.y)
end
for alg in (AppleTriangle,LibraryTriangle)
    @eval function variant_operands(::FocusVariant{$alg},c,index,seed::Integer=1)
        return merge(make_operands(c,input_rng(seed,index)),(;ws=UInt8[]))
    end
    @eval function depth_weight(::FocusVariant{$alg},op::Symbol,::Type{T},alpha,dims::Integer...;β=0) where T
        return depth_weight(OpenBLASBackend(),op,T,alpha,dims...;β)
    end
end

function caller_operands(b::FocusVariant,c::Case{SymvKernel},index,layout,seed::Integer)
    o=variant_operands(b,c,index,seed)
    @assert layout in ("dense","padded")
    A=layout=="dense" ? o.A : caller_matrix_view(o.A,1)
    # A Hermitian product ignores the imaginary part of its diagonal.
    # Poison the unstored triangle to expose any incorrect read.
    for j in axes(A,2), i in axes(A,1)
        if c.kernel.uplo=='U' ? i>j : i<j
            A[i,j]=eltype(A)(NaN)
        end
    end
    if iszero(c.beta)
        fill!(o.y0,eltype(A)(NaN)); copyto!(o.y,o.y0)
    end
    return merge(o,(;A))
end

cpu_clock(id)=ccall(:clock_gettime_nsec_np,UInt64,(Cint,),id)
function probe(T,u,n)
    rng=StableRNG(1493)
    A=randn(rng,T,n,n); x=randn(rng,T,n); y=zeros(T,n)
    ref=T<:Complex ? Hermitian(A,u=='L' ? :L : :U)*x : Symmetric(A,u=='L' ? :L : :U)*x
    apply!()=apple_triangle!(u,1,A,x,0,y)
    apply!()
    @assert (@allocated apply!())==0 && isapprox(y,ref;rtol=20n*eps(real(T)))
    trials=Dict{String,Any}[]
    for pass in 1:3
        start=time_ns(); p=cpu_clock(12); t=cpu_clock(16); calls=0
        while time_ns()-start<500_000_000
            apply!(); calls+=1
        end
        caller=cpu_clock(16)-t; process=cpu_clock(12)-p
        @assert isapprox(y,ref;rtol=20n*eps(real(T)))
        push!(trials,Dict("pass"=>pass,"calls"=>calls,"caller_cpu_ns"=>caller,"process_cpu_ns"=>process))
    end
    return Dict("order"=>n,"uplo"=>string(u),"trials"=>trials)
end

function main()
    @assert Sys.isapple() && Sys.ARCH==:aarch64 && ENV["VECLIB_MAXIMUM_THREADS"]=="1"
    BLAS.set_num_threads(1)
    @assert BLAS.get_num_threads()==1 && occursin("openblas",lowercase(string(BLAS.get_config())))
    T=Dict(string(t)=>t for t in (Float32,Float64,ComplexF32,ComplexF64))[ARGS[3]]
    u=only(ARGS[4]); @assert u in ('L','U')
    checks=[probe(T,u,n) for n in (512,1024)]
    metadata=Dict("cpu_checks"=>checks,"veclib_threads"=>"1","library"=>SDK_BLAS,"suffix"=>SDK_SUFFIX,
                  "openblas"=>string(BLAS.get_config()),"probe_sha256"=>bytes2hex(sha256(read(@__FILE__))))
    open(joinpath(ENV["INNERBLAS_ACCELERATE_DIAGNOSTICS"],"symv-$T-$(ARGS[2])-$u.toml"),"w") do f
        TOML.print(f,metadata)
    end
    @assert all(r["process_cpu_ns"]<=1.01*r["caller_cpu_ns"] for c in checks for r in c["trials"])
    cases(t)=[Case(SymvKernel(t<:Complex,u),t,n,n;alpha=0.7,beta=beta)
              for n in (31,97,128,257,513), beta in (0.0,-0.3)]
    variants(t)=(FocusVariant("fast",IB.Fast(),true),FocusVariant("openblas",LibraryTriangle(),false),
                 FocusVariant("accelerate",AppleTriangle(),false))
    matrix_callers_main(ARGS[1:3];make_cases=cases,make_variants=variants,suite="m1-accelerate-triangle-repeat",
                        input_seed=1613,order_seed=1619,rounds=16,extra=Dict("accelerate_diagnostics"=>metadata))
end
main()
