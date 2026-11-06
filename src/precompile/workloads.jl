# Call descriptions shared by package precompilation, reuse checks and budget probes.
# This module constructs source descriptions only; it does not load InnerBLAS,
# allocate kernel operands, inspect the CPU or measure profiles.
module CompilationWorkloads

const CATALOGUE_VERSION = "core_defaults_fast_triangular_views_copies_v5"
const ELEMENT_TYPES = (Float32, Float64, ComplexF32, ComplexF64)

function core_setup(; reuse=false)
    scalar = reuse ? "a = real(T)(0.75); b = T <: Complex ? T(0.5, -0.25) : T(-0.5)" :
                     "a = one(real(T)); b = one(T)"
    size = reuse ? "m = 8" : "m = 2 * U * W - 1"
    return """
    W, U = typeof(InnerBLAS.default_algorithm(InnerBLAS.gemv!, ones(T,0,0), ones(T,0), ones(T,0))).parameters
    $size
    x = ones(T,m); y = ones(T,m); A = ones(T,m,m); C = copy(A); B = copy(A)
    At = transpose(A); Ah = adjoint(A)
    P = ones(T,64,64); Q = copy(P); R = copy(P)
    $scalar
    z = zero(a)
    ws = zeros(UInt8,InnerBLAS.gemm_workspace_size(T,64,64,64))
    wsr = zeros(UInt8,InnerBLAS.syrk_workspace_size(T,64,64))
    wsv = zeros(UInt8,InnerBLAS.gemv_workspace_size(T,m,m))
    sided = InnerBLAS.default_algorithm(InnerBLAS.trsm!,P,Q)
    packs = InnerBLAS.Sided(sided.left.packed,sided.right.packed)
    wst = zeros(UInt8,max(InnerBLAS.trsm_workspace_size(T,'L',64,64,packs),InnerBLAS.trsm_workspace_size(T,'R',64,64,packs)))
    S = ones(T,96,96); for i in 1:96; S[i,i] = 97; end
    ipiv = collect(1:96); Y = ones(T,96,64); tauv = zeros(T,96)
    wsp = zeros(UInt8,InnerBLAS.potrf_workspace_size(T,96))
    wsg = zeros(UInt8,InnerBLAS.getrf_workspace_size(T,96,96))
    wsi = zeros(UInt8,InnerBLAS.trtri_workspace_size(T,96))
    wso = zeros(UInt8,InnerBLAS.potri_workspace_size(T,96))
    wss = zeros(UInt8,InnerBLAS.potrs_workspace_size(T,96,64))
    wsq = zeros(UInt8,InnerBLAS.geqrf_workspace_size(T,96,96))
    fastq = InnerBLAS.vectorized_geqrf(T); fastb = InnerBLAS.blocked_geqrf(T)
    wsf = zeros(UInt8,InnerBLAS.geqrf_workspace_size(T,96,96,fastq))
    wsb = zeros(UInt8,InnerBLAS.geqrf_workspace_size(T,96,96,fastb))
    F = ones(T,520,520); for i in 1:520; F[i,i] = 521; end
    G = ones(T,520,40); f = ones(T,520); s = ones(T,96)
    wsl = zeros(UInt8,InnerBLAS.trsm_workspace_size(T,'L',520,40,InnerBLAS.Fast()))
    wsy = zeros(UInt8,InnerBLAS.symv_workspace_size(T,m,InnerBLAS.Fast()))
    wsgf = zeros(UInt8,InnerBLAS.getrf_workspace_size(T,96,96,InnerBLAS.Fast()))
    wsof = zeros(UInt8,InnerBLAS.potri_workspace_size(T,96,InnerBLAS.Fast()))
    if T <: Real
        neon_trsm = InnerBLAS.gemm_profile(T,:neon).trsm
        H = ones(T,40,520)
        wsneon = zeros(UInt8,InnerBLAS.trsm_workspace_size(T,'R',40,520,neon_trsm))
        fast_trmm = InnerBLAS.Fast(trmm_pack_columns=32)
        wsm = zeros(UInt8,max(InnerBLAS.trmm_workspace_size(T,'L',520,40,fast_trmm),
                             InnerBLAS.trmm_workspace_size(T,'L',520,40,InnerBLAS.Fast())))
    end
    # Views as inner kernels of threaded code receive them: columns of a
    # matrix, a range of whole columns, and blocks.
    V = ones(T,64,4); xv = view(V,:,1); yv = view(V,:,2)
    Ac = view(ones(T,64,96),:,1:64)
    Pb = view(copy(S),3:66,5:68); Qb = view(copy(S),3:66,5:68); Rb = view(copy(S),3:66,5:68)
    SV = ones(T,100,100); SV[3:98,3:98] .= S; Sv = view(SV,3:98,3:98)
    GV = copy(SV); Gv = view(GV,3:98,3:98)
    wsm2 = zeros(UInt8,InnerBLAS.trmm_workspace_size(T,'L',64,64))
    # Rows of a matrix, the strided vectors of the BLAS, and the workspaces
    # into which syr! to her2!, trsv! and trmv! copy a strided vector.
    XR = ones(T,2,m); xr = view(XR,1,:); yr = view(XR,2,:)
    wsc = zeros(UInt8,InnerBLAS.syr_workspace_size(T,m))
    wsx = zeros(UInt8,InnerBLAS.trsv_workspace_size(T,m))
    big = ones(T,InnerBLAS.REALIGN_BYTES ÷ sizeof(T) + W)
    views = [view(big,(1+o):(InnerBLAS.REALIGN_BYTES ÷ sizeof(T)+o)) for o in 1:(W-1)]
    """
end

# Workspace queries are measured before fixture construction in the reuse test.
function queries()
    return ["InnerBLAS.$f($args)" for (f,args) in (
        ("gemv_workspace_size", "T,8,8"), ("gemm_workspace_size", "T,64,64,64"),
        ("syrk_workspace_size", "T,64,64"), ("gemmt_workspace_size", "T,64,64"),
        ("trtri_workspace_size", "T,96"), ("potri_workspace_size", "T,96"),
        ("potrs_workspace_size", "T,96,64"), ("getrs_workspace_size", "T,96,64"),
        ("trsm_workspace_size", "T,'L',64,64"), ("trsm_workspace_size", "T,'R',64,64"))]
end

function core_calls(T; fast=true)
    calls = String[]
    add(f,args) = push!(calls,"InnerBLAS.$f($args)")
    for f in ("dotc","dotu","dot"); add(f,"x,y"); end
    for f in ("nrm2","asum","iamax"); add(f,"x"); end
    add("copy!","y,x"); add("swap!","x,y"); add("rotg","b,b")
    scalars = T <: Complex ? ("a","b") : ("a",)
    for a in scalars
        add("fill!","x,$a"); add("scal!","$a,x"); add("axpy!","$a,x,y")
        add("rot!","x,y,a,$a")
        for b in scalars
            add("axpby!","$a,x,$b,y")
            for trans in ('N','T','C'), workspace in ("",",wsv")
                add("gemv!","'$trans',$a,A,x,$b,y$workspace")
            end
            for op in ("A","At","Ah"), workspace in ("",",wsv")
                add("gemv!","$a,$op,x,$b,y$workspace")
            end
        end
        for f in ("ger!","geru!","gerc!"); add(f,"$a,x,y,A"); end
        for u in ('U','L')
            add("syr!","'$u',$a,x,A")
            a == "a" && add("her!","'$u',$a,x,A")
            for f in ("syr2!","her2!"); add(f,"'$u',$a,x,y,A"); end
            # The workspace forms, on unit-stride vectors and on rows: with
            # rows, each first call compiled for 0.3 to 1.0 s.
            for (v,w) in (("x","y"),("xr","yr"))
                add("syr!","'$u',$a,$v,A,wsc")
                a == "a" && add("her!","'$u',$a,$v,A,wsc")
                for f in ("syr2!","her2!"); add(f,"'$u',$a,$v,$w,A,wsc"); end
            end
            for b in scalars, f in ("symv!","hemv!"), workspace in ("",",wsv")
                add(f,"'$u',$a,A,x,$b,y$workspace")
            end
        end
        for b in scalars, ta in ('N','T','C'), tb in ('N','T','C')
            add("gemm!","'$ta','$tb',$a,A,A,$b,C")
            add("gemm!","'$ta','$tb',$a,P,P,$b,Q,ws")
        end
        for b in scalars, (opA,opB) in (("A","A"),("At","A"),("A","At"),("Ah","Ah"))
            add("gemm!","$a,$opA,$opB,$b,C")
        end
        for b in scalars, u in ('U','L'), t in ('N','T')
            for (matrix,out,workspace) in (("A","C",""),("P","Q",",wsr"))
                add("syrk!","'$u','$t',$a,$matrix,$b,$out$workspace")
                add("syr2k!","'$u','$t',$a,$matrix,$matrix,$b,$out$workspace")
            end
        end
        for b in scalars, u in ('U','L'), ta in ('N','T','C'), tb in ('N','T','C')
            add("gemmt!","'$u','$ta','$tb',$a,A,A,$b,C")
            add("gemmt!","'$u','$ta','$tb',$a,P,P,$b,Q,wsr")
        end
        for u in ('U','L'), t in ('N','C')
            for (matrix,out,workspace) in (("A","C",""),("P","Q",",wsr"))
                add("her2k!","'$u','$t',$a,$matrix,$matrix,a,$out$workspace")
                a == "a" && add("herk!","'$u','$t',a,$matrix,a,$out$workspace")
            end
        end
        for u in ('U','L'), t in ('N','T','C'), d in ('U','N')
            for f in ("trsv!","trmv!")
                add(f,"'$u','$t','$d',A,x")
                # With a workspace, on a vector and on a row: with a row,
                # each first call compiled for 0.17 to 2.9 s.
                for v in ("x","xr"); add(f,"'$u','$t','$d',A,$v,wsx"); end
            end
            for side in ('L','R')
                for f in ("trsm!","trmm!"); add(f,"'$side','$u','$t','$d',$a,A,C"); end
                add("trsm!","'$side','$u','$t','$d',$a,P,Q,wst")
                add("trsm!","'$side','$u','$t','$d',$a,P,Q,wst,packs")
            end
        end
    end
    for u in ('U','L')
        for (f,w) in (("potrf!","wsp"),("potri!","wso"))
            for tail in ("",",$w",",InnerBLAS.Reference()")
                add(f,"'$u',copy(S)$tail")
            end
        end
        for d in ('N','U'), tail in ("",",wsi",",InnerBLAS.Reference()")
            add("trtri!","'$u','$d',copy(S)$tail")
        end
        for tail in ("",",wss"); add("potrs!","'$u',S,copy(Y)$tail"); end
        for side in ('L','R')
            for a in scalars
                add("symm!","'$side','$u',$a,A,B,$a,C")
                add("symm!","'$side','$u',$a,P,R,$a,Q,ws")
            end
            add("hemm!","'$side','$u',a,A,B,a,C")
            add("hemm!","'$side','$u',a,P,R,a,Q,ws")
        end
    end
    for tail in ("",",wsg",",InnerBLAS.Reference()")
        add("getrf!","copy(S),ipiv$tail")
    end
    for t in ('N','T','C'), tail in ("",",wss")
        add("getrs!","'$t',S,ipiv,copy(Y)$tail")
    end
    for tail in ("",",wsq",",InnerBLAS.Reference()",",wsf,fastq",",wsb,fastb")
        add("geqrf!","copy(S),tauv$tail")
    end
    # Default calls on views and the default trmm! with a workspace: without
    # these entries, each first call compiled for 0.06 to 1.4 s. Default
    # gemm! and trsm! on block views reuse the compiled drivers of matrices.
    add("gemv!","'N',a,P,xv,a,yv"); add("dotc","xv,yv")
    add("gemm!","'N','N',a,Ac,P,a,Q")
    add("syrk!","'L','N',a,Pb,a,Rb")
    add("potrf!","'L',Sv,wsp")
    for tail in ("",",wsg"); add("getrf!","Gv,ipiv$tail"); end
    add("trmm!","'L','L','N','N',a,P,Q,wsm2")
    # A bounded Fast entry set shares the existing default kernels. Profile
    # sweeps, additional precision types and differentiated callers remain optional.
    if fast
        for (f,args) in (("dotc","x,y"),("nrm2","x"),("axpy!","a,x,y"),
                         ("gemv!","'N',a,A,x,a,y"),("gemv!","'T',a,A,x,a,y"),
                         ("gemm!","'N','N',a,A,A,a,C"),
                         ("gemm!","'N','N',a,P,P,a,Q,ws"),
                         ("gemm!","'N','N',a,Pb,Qb,a,Rb"),
                         ("trsm!","'L','L','N','N',a,A,C"),
                         # The selections of Fast with their own kernels: the
                         # lanes of symv!, the blocks and narrow vectors of
                         # transposed trsv! and trmv!, the left trsm! blocks,
                         # the recursive LU and the copied adjoints of potri!.
                         ("symv!","'L',a,A,x,a,y,wsy"),
                         ("trsv!","'U','T','N',F,f"),("trsv!","'U','T','N',S,s"),
                         ("trmv!","'U','T','N',F,f"),("trmv!","'U','T','N',S,s"),
                         ("trsm!","'L','L','N','N',a,F,G,wsl"),
                         ("getrf!","copy(S),ipiv,wsgf"),("potri!","'L',copy(S),wsof"))
            add(f,"$args,InnerBLAS.Fast()")
        end
        if T <: Real
            # A bounded set of explicit choices measured by the M1 harness.
            # Parameters are caller inputs on every target; no target is queried.
            for trans in ('N','T')
                add("trsm!","'R','L','$trans','N',a,F,H,wsneon,neon_trsm")
            end
            for alg in ("InnerBLAS.Fast()", "fast_trmm")
                add("trmm!","'L','L','T','N',a,F,G,wsm,$alg")
            end
        end
    end
    if T <: Real
        for o in 1:(64 ÷ sizeof(T) - 1), f in ("dotc","dotu")
            add(f,"views[$o],views[$o]")
        end
    end
    return unique(calls)
end

# Existing zero-scalar paths must reuse the same compiled entry signatures.
zero_calls() = ["InnerBLAS.$f($args)" for (f,args) in (
    ("scal!","z,x"),("axpby!","a,x,z,y"),("axpby!","z,x,b,y"),
    ("gemv!","'N',z,A,x,b,y"),("gemm!","'N','N',z,A,A,b,C"))]

# Keep fixture copies outside the measured/compiled kernel calls.
function prepared_call(call)
    prep = String[]
    for (source,target) in (("S","factor_input"),("Y","rhs_input"))
        if occursin("copy($source)",call)
            push!(prep,"$target = copy($source)")
            call = replace(call,"copy($source)"=>target)
        end
    end
    return (join(prep,"; "),call)
end

# Optional diagnostic probes. These never run during package loading.
# The first calls: a name and the call on the operands of `SETUP`.
const SMALL_CALLS = (("dotc", "InnerBLAS.dotc(x, y)"), ("dotu", "InnerBLAS.dotu(x, y)"),
               ("dot", "InnerBLAS.dot(x, y)"), ("axpy!", "InnerBLAS.axpy!(α, x, y)"),
               ("axpby!", "InnerBLAS.axpby!(α, x, β, y)"),
               ("scal!", "InnerBLAS.scal!(α, x)"),
               ("copy!", "InnerBLAS.copy!(y, x)"), ("swap!", "InnerBLAS.swap!(x, y)"),
               ("fill!", "InnerBLAS.fill!(x, α)"), ("asum", "InnerBLAS.asum(x)"),
               ("iamax", "InnerBLAS.iamax(x)"), ("nrm2", "InnerBLAS.nrm2(x)"),
               ("rot!", "InnerBLAS.rot!(x, y, α, β)"),
               ("gemv! character", "InnerBLAS.gemv!('N', α, A, x, β, y)"),
               ("gemv! wrapper", "InnerBLAS.gemv!(α, transpose(A), x, β, y)"),
               ("ger!", "InnerBLAS.ger!(α, x, y, A)"),
               ("gerc!", "InnerBLAS.gerc!(α, x, y, A)"),
               ("gemm! character", "InnerBLAS.gemm!('N', 'T', α, A, A, β, C)"),
               ("gemm! wrapper", "InnerBLAS.gemm!(α, transpose(A), A, β, C)"),
               ("trsm!", "InnerBLAS.trsm!('L', 'L', 'N', 'N', α, A, C)"))

const SETUP = "x = randn(T, 8); y = randn(T, 8); A = randn(T, 8, 8); " *
              "C = randn(T, 8, 8); α = real(T)(0.5); β = real(T)(0.25)"

# Preserve the small default workload; added matrix cases use order 64.
const MATRIX_SETUP = "x = fill(T(0.01), 64); y = copy(x); " *
    "A = fill(T(0.01), 64, 64); A[diagind(A)] .= T(2); C = copy(A); " *
    "α = real(T)(0.5); β = real(T)(0.25)"
const PROFILE_SETUP = "profile = InnerBLAS.gemm_profile(T, :neon); "

function matrix_budget_calls()
    cases = Tuple{String,String,String}[
        ("geru!", "InnerBLAS.geru!(α, x, y, A)", MATRIX_SETUP),
        ("trsv!", "InnerBLAS.trsv!('L', 'N', 'N', A, x)", MATRIX_SETUP),
        ("trmv!", "InnerBLAS.trmv!('L', 'N', 'N', A, x)", MATRIX_SETUP),
        ("gemv! workspace streaming", "InnerBLAS.gemv!('N', α, A, x, β, y, ws, alg)",
         MATRIX_SETUP * "; alg = InnerBLAS.Streaming{div(64, sizeof(T)),1}(0); " *
         "ws = Vector{UInt8}(undef, InnerBLAS.gemv_workspace_size(T, 64, 64, alg))"),
    ]
    for (kernel, args, sizecall) in (
        ("gemm!", "'N', 'N', α, A, A, β, C", "gemm_workspace_size(T, 64, 64, 64, alg)"),
        ("syrk!", "'L', 'N', α, A, β, C", "syrk_workspace_size(T, 64, 64, alg)"),
        ("herk!", "'L', 'N', α, A, β, C", "syrk_workspace_size(T, 64, 64, alg)"),
        ("trsm!", "'L', 'L', 'N', 'N', α, A, C", "trsm_workspace_size(T, 'L', 64, 64, alg)"),
    )
        push!(cases, ("$kernel default 64", "InnerBLAS.$kernel($args)", MATRIX_SETUP))
        field = kernel == "trsm!" ? "trsm" : "unpacked"
        push!(cases, ("$kernel profile neon", "InnerBLAS.$kernel($args, alg)",
                      MATRIX_SETUP * "; " * PROFILE_SETUP * "alg = profile.$field"))
        # Force packing at this size rather than relying on BySize thresholds.
        push!(cases, ("$kernel workspace neon packed", "InnerBLAS.$kernel($args, ws, alg)",
                      MATRIX_SETUP * "; " * PROFILE_SETUP * "alg = profile.packed; " *
                      "ws = Vector{UInt8}(undef, InnerBLAS.$sizecall)"))
        # Do not resolve a profile or query Tuned workspace sizes before timing.
        push!(cases, ("$kernel Tuned cold", "InnerBLAS.$kernel($args, alg)",
                      MATRIX_SETUP * "; alg = InnerBLAS.Tuned()"))
    end
    return Tuple(cases)
end

const LEGACY_PROBES = (map(case -> (case..., SETUP), SMALL_CALLS)..., matrix_budget_calls()...)


function core_probes()
    calls = core_calls(Float64)
    chosen = filter(c -> occursin("InnerBLAS.Fast()",c) && !occursin("wsm",c),calls)
    return Tuple(("core " * call,call,core_setup(;reuse=true)) for call in chosen)
end

function optional_probes()
    setup = "A=ones(T,8,8); B=copy(A); C=copy(A); x=ones(T,8); y=copy(x); " *
            "a=one(real(T)); b=zero(real(T))"
    return (
        ("precision widened gemv", "InnerBLAS.gemv!('N',a,A,x,b,y,alg)",
         setup * "; alg=InnerBLAS.Widened{Float64}(InnerBLAS.Fast())"),
        ("composition gemm3", "InnerBLAS.gemm3!('L','N','N',a,A,B,A,b,C,ws,alg)",
         setup * "; alg=InnerBLAS.Fast(); ws=zeros(UInt8,InnerBLAS.gemm3_workspace_size(T,'L',8,8,8,8,alg))"),
        ("profile resolution", "InnerBLAS.tuned_profile(T)", ""),
        ("prepared profile gemm", "InnerBLAS.gemm!('N','N',a,A,B,b,C,alg)",
         setup * "; alg=InnerBLAS.tuned_profile(T).bysize"),
    )
end

function triangular_choice_probes()
    return (
        ("explicit right trsm neon", "InnerBLAS.trsm!('R','L','N','N',a,A,B,ws,alg)",
         "A=fill(T(1/513),513,513); for i in 1:513; A[i,i]=2; end; B=ones(T,48,513); " *
         "a=real(T)(0.75); alg=InnerBLAS.gemm_profile(T,:neon).trsm; " *
         "ws=Vector{UInt8}(undef,InnerBLAS.trsm_workspace_size(T,'R',48,513,alg))"),
        ("explicit transposed trmm cap32", "InnerBLAS.trmm!('L','L','T','N',a,A,B,ws,alg)",
         "A=fill(T(1/384),384,384); B=ones(T,384,48); a=real(T)(0.75); " *
         "alg=InnerBLAS.Fast(trmm_pack_columns=32); " *
         "ws=Vector{UInt8}(undef,InnerBLAS.trmm_workspace_size(T,'L',384,48,alg))"),
    )
end

budget_probes() = (LEGACY_PROBES...,core_probes()...,optional_probes()...,triangular_choice_probes()...)

# Classify the cost without conflating first use of Tuned with a kernel call
# whose concrete profile was prepared before the timer.
probe_phase(name) = name == "profile resolution" ? "profile_resolution" :
    occursin("Tuned cold",name) ? "selection_and_kernel" : "kernel"

end
