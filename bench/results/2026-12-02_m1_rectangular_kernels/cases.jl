# Case construction and independent inputs for the M1 follow-up.
include(joinpath(pwd(),"bench","matrix_callers.jl"))

struct LUProbe{Mode} <: Backend end
backend_name(::LUProbe{Mode}) where {Mode} = string(Mode)
# The benchmark type changes only panel selection. Both alternatives enter
# through public getrf!, run its array and algorithm checks, and return info.
struct ForcedPanel{Vector,Alg} <: IB.Algorithm
    blocked::Alg
end
ForcedPanel(vector::Val{V}, alg) where {V} = ForcedPanel{V,typeof(alg)}(alg)
IB.check_getrf_algorithm(a::ForcedPanel,A::AbstractMatrix) = IB.check_getrf_algorithm(a.blocked,A)
IB.needs_workspace(a::ForcedPanel,v::Val) = IB.needs_workspace(a.blocked,v)
function IB.getrf_kernel!(a::ForcedPanel{Vector}, A::AbstractMatrix, piv::AbstractVector,
                          m::Int,n::Int,ws::Nothing) where {Vector}
    k = min(m,n)
    @assert k <= a.blocked.nb
    info = IB.getrf_block_panel!(A,piv,m,n,1,k,0,Vector)
    if k < n
        IB.compose_unit_trsm!(view(A,1:k,1:k),view(A,1:k,k+1:n),ws,a.blocked.solve)
    end
    return info
end
function call!(::LUProbe{Mode}, c::Case{GetrfKernel,T}, o) where {Mode,T<:Number}
    A,p = o.A,o.ipiv
    if Mode === :fast
        _, _, info = IB.getrf!(A,p)
    elseif Mode === :reference
        _, _, info = IB.getrf!(A,p,IB.Reference())
    else
        _, _, info = IB.getrf!(A,p,ForcedPanel(Val(Mode === :vector),IB.default_getrf(T)))
    end
    info == 0 || error("singular LU fixture")
    return A,p
end
function depth_weight(::LUProbe{Mode}, op::Symbol, ::Type{T}, alpha, m::Int,n::Int; β=0) where {Mode,T}
    alg = Mode === :reference ? IB.Reference() : IB.default_getrf(T)
    return (IB.rounding_depth(IB.getrf!,alg,T,m,n),Float64(IB.underflow_weight(IB.getrf!,alg,T,m,n)),true)
end

struct RowKernel <: Backend end
backend_name(::RowKernel) = "rows"
function call!(::RowKernel, c::Case{SymvKernel,Float32}, o)
    alg = IB.default_gemv(Float32)
    IB.symv_kernel!(alg,IB.layout(o.A,o.x,o.y),IB.uplo_flag(c.kernel.uplo),Val(false),
                           Float32(c.alpha),o.A,o.x,Float32(c.beta),o.y,c.n,o.ws)
    return o.y
end
depth_weight(::RowKernel, op::Symbol, ::Type{T}, alpha, dims::Integer...; β=0) where T =
    depth_weight(FocusVariant("default",IB.default_gemv(T),true),op,T,alpha,dims...;β)

struct AppleSYMV <: LibraryBackend end
backend_name(::AppleSYMV) = "accelerate"
const APPLE_BLAS = "/System/Library/Frameworks/Accelerate.framework/Versions/A/Frameworks/vecLib.framework/Versions/A/libBLAS.dylib"
function call!(::AppleSYMV, c::Case{SymvKernel,Float32}, o)
    # Use the same ILP64 entry as the November 28 Accelerate study.
    @assert stride(o.A,1)==1
    ccall(("ssymv\$NEWLAPACK\$ILP64",APPLE_BLAS), Cvoid,
          (Ref{UInt8},Ref{Int64},Ref{Float32},Ptr{Float32},Ref{Int64},Ptr{Float32},
           Ref{Int64},Ref{Float32},Ptr{Float32},Ref{Int64}),
          UInt8(c.kernel.uplo),c.n,c.alpha,o.A,stride(o.A,2),o.x,1,c.beta,o.y,1)
    return o.y
end

function neon_candidate(T, trans, rule)
    a = IB.gemm_profile(T,:neon).bysize
    t = IB.PackThreshold(rule...)
    alg = IB.BySize(a.unpacked,a.packed,trans=='N' ? t : a.a_columns,
                    trans=='T' ? t : a.a_rows,a.both,a.trsm,a.trsm_transposed,
                    a.rank_k,a.rank_k_transposed,a.rank_k_small,a.strides)
    return FocusVariant("candidate",alg,true)
end

function study_cases(family)
    cases = []
    function add(case, arms, layouts=("dense",))
        for layout in layouts
            push!(cases,(;case,arms,layout))
        end
    end
    if family=="lu"
        arms=(LUProbe{:fast}(),LUProbe{:reference}(),LUProbe{:scalar}(),LUProbe{:vector}())
        for T in (Float32, Float64, ComplexF32, ComplexF64), (m,n) in
            ((2,3),(3,2),(4,5),(5,4),(5,6),(6,5),(7,8),(8,7),(8,9),(9,8),(9,12),(12,9),(12,16),(16,12),
             (16,20),(20,16),(16,24),(24,16))
            add(Case(GetrfKernel(),T,m,n),arms)
        end
    elseif family=="symv"
        alg=IB.default_gemv(Float32)
        arms=(FocusVariant("fast",IB.Fast(),true),RowKernel(),
              FocusVariant("fused",IB.fused_symv(alg,Float32),true),AppleSYMV())
        for u in ('U','L'), n in (29,30,31,32,33), beta in (0.0,-0.3)
            add(Case(SymvKernel(false,u),Float32,n,n;alpha=0.7,beta),arms,
                ("dense","aligned","shifted"))
        end
    elseif startswith(family,"right")
        padded = family=="right-pad"
        for T in (padded ? (Float64,) : (Float64,ComplexF64))
            portable=IB.gemm_profile(T,:default).trsm
            candidate=T===Float64 ? IB.gemm_profile(T,:neon).trsm : portable.right.unpacked
            arms=(FocusVariant("default",portable,true),FocusVariant("candidate",candidate,true))
            for order in (padded ? (255,) : (255,513)), trans in
                (T===Float64 ? ('N',) : ('N','T')), width in (7,16,48)
                add(Case(TrsmKernel('R','L',trans,'N'),T,width,order;alpha=0.75),arms,
                    padded ? ("padded",) : ("dense",))
            end
        end
    elseif family=="left"
        d = IB.gemm_profile(Float64,:default).trsm
        arms=(FocusVariant("default",d,true),FocusVariant("neon",IB.gemm_profile(Float64,:neon).trsm,true),
              FocusVariant("packed",d.left.packed,true),FocusVariant("unpacked",d.left.unpacked,true))
        for width in (8,32,96)
            add(Case(TrsmKernel('L','L','N','N'),Float64,384,width;alpha=0.75),arms)
        end
    elseif family=="gemm"
        for (T,trans,shapes,rule) in (
            (Float64,'N',[(95,159,139),(95,161,139),(127,161,129)],(0,0,0,56623104)),
            (Float32,'T',[(m,n,k) for (m,n) in ((129,24),(511,509))
                          for k in (11,15,16,17,31,63,79)],(96,12,16,110592)))
            arms=(FocusVariant("shipped",IB.gemm_profile(T,:neon).bysize,true),neon_candidate(T,trans,rule))
            for (m,n,k) in shapes
                add(Case(GemmKernel(trans,'N',k),T,m,n;alpha=0.7,beta=-0.3),arms,("dense","padded"))
            end
        end
    else
        error("unknown study $family")
    end
    return cases
end

function symv_matrix(A, layout)
    layout=="dense" && return A
    # Hold the leading dimension fixed at 64 across all orders. Choose the
    # first row from the actual address to control its offset within a cache line.
    n=size(A,1)
    parent=Matrix{Float32}(undef,64,n)
    first=1 + mod(-Int(UInt(pointer(parent)) % 64),64) ÷ sizeof(Float32) + (layout=="shifted")
    V=view(parent,first:first+n-1,:)
    @assert UInt(pointer(V)) % 64 == (layout=="shifted" ? 4 : 0)
    return copyto!(V,A)
end
function operands(b,s,index,seed)
    c=s.case
    if c.kernel isa GetrfKernel
        return make_operands(c,input_rng(seed,index))
    elseif c.kernel isa SymvKernel
        o=make_operands(c,input_rng(seed,index))
        A=symv_matrix(o.A,s.layout)
        for j in axes(A,2), i in axes(A,1)
            (c.kernel.uplo=='U' ? i>j : i<j) && (A[i,j]=NaN32)
        end
        iszero(c.beta) && (fill!(o.y0,NaN32); copyto!(o.y,o.y0))
        return merge(o,(;A))
    end
    o=variant_operands(b,c,index,seed)
    s.layout=="dense" && return o
    pad(A)=caller_matrix_view(A,1)
    c.kernel isa TrsmKernel && return merge(o,(; A=pad(o.A), B=pad(o.B)))
    return merge(o,(; A=pad(o.A), B=pad(o.B), y=pad(o.y)))
end

function gemm_route(b, c, o)
    T = eltype(o.A)
    fa, fb = IB.op_flag(c.kernel.transA,T), IB.op_flag(c.kernel.transB,T)
    m,n,k = c.m,c.n,c.kernel.k
    lay = IB.layout(o.A,o.B,o.y)
    alg,ws = b.alg,o.ws
    IB.copies_a(alg,lay,fa,fb,o.A,m,n,k,ws) && return "copy-A"
    packed = IB.packs(alg,fa,fb,m,n,k) ||
             IB.packs_strided(alg,ws,o.A,o.B,o.y,m,n,k) ||
             IB.packs_aliased(alg,ws,lay,fa,fb,o.A,o.B,m,n,k)
    return packed ? "packed" : "unpacked"
end

# Darwin clock IDs 12 and 16 measure CPU time for the process and calling thread.
cpu_clock(id) = ccall(:clock_gettime_nsec_np,UInt64,(Cint,),id)
function apple_thread_probe(uplo)
    c = Case(SymvKernel(false,uplo),Float32,31,31;alpha=0.7,beta=0.0)
    o = make_operands(c,input_rng(40177,1))
    b = AppleSYMV()
    call!(b,c,o)
    trials = []
    for _ in 1:3
        start,p,t = time_ns(),cpu_clock(12),cpu_clock(16)
        calls = 0
        while time_ns()-start < 250_000_000
            call!(b,c,o)
            calls += 1
        end
        caller,process = cpu_clock(16)-t,cpu_clock(12)-p
        push!(trials,Dict("caller_ns"=>Int(caller),"process_ns"=>Int(process),"calls"=>calls))
    end
    return trials
end
