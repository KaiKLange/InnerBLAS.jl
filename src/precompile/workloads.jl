# Call descriptions shared by package precompilation, reuse checks and budget probes.
# This module constructs source descriptions only; it does not load InnerBLAS,
# allocate kernel operands, inspect the CPU or measure profiles.
module CompilationWorkloads

const CATALOGUE_VERSION = "core_defaults_fast_triangular_views_copies_level1_compositions_v8"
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
    wsw = zeros(UInt8,1 << 24)
    if T <: Real
        neon_trsm = InnerBLAS.gemm_profile(T,:neon).trsm
        H = ones(T,40,520)
        wsneon = zeros(UInt8,InnerBLAS.trsm_workspace_size(T,'R',40,520,neon_trsm))
        fast_trmm = InnerBLAS.Fast(trmm_pack_columns=32)
        wsm = zeros(UInt8,max(InnerBLAS.trmm_workspace_size(T,'L',520,40,fast_trmm),
                             InnerBLAS.trmm_workspace_size(T,'L',520,40,InnerBLAS.Fast())))
        # One workspace for the compositions of order 64 and 96.
        wsk = zeros(UInt8,max(InnerBLAS.sycong_workspace_size(T,'T',64,64),
                              InnerBLAS.gemm3_workspace_size(T,'L',64,64,64,64),
                              InnerBLAS.hegst_workspace_size(T,1,96),
                              InnerBLAS.hegst_workspace_size(T,2,96),
                              InnerBLAS.potrf_pullback_workspace_size(T,96)))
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
    # Vectors of the length of the columns of Ac, parts of columns of a
    # matrix, and a third Vector of length m.
    x64 = ones(T,64); y64 = ones(T,64); xw = ones(T,m)
    U2 = ones(T,96,2); xu = view(U2,1:64,1); yu = view(U2,1:64,2)
    big = ones(T,InnerBLAS.REALIGN_BYTES ÷ sizeof(T) + W)
    views = [view(big,(1+o):(InnerBLAS.REALIGN_BYTES ÷ sizeof(T)+o)) for o in 1:(W-1)]
    """
end

# Keep workspace queries separate from fixture construction so callers can
# inspect or precompile the query without allocating kernel operands.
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
    # Compositions of real types, which call the Level 3 drivers on
    # matrices in their byte workspace: without these entries, the first
    # call of sycong! compiled for 30 s and the others for 4 to 12 s. The
    # complex compositions would add about 80 MB per type.
    if T <: Real
        add("sycong!","'L','T','L',a,P,Q,a,R,wsk")
        add("gemm3!","'L','N','N',a,P,Q,P,a,R,wsk")
        for itype in (1,2); add("sygst!","$itype,'L',copy(S),S,wsk"); end
        add("potrf_pullback!","'L',S,copy(S),wsk")
    end
    # Level 1 calls on columns and rows of a matrix, and on a row or a
    # column with a Vector: without these entries, each first call compiled
    # for 0.05 to 0.6 s. Views by step ranges compile their own strided
    # paths at the first call, in about 0.1 s each because they share the
    # kernels of rows; their entries would add 7.5 MB.
    for (v,w) in (("xv","yv"),("xr","yr"))
        add("dotc","$v,$w"); T <: Complex && add("dotu","$v,$w")
        for f in ("nrm2","asum","iamax"); add(f,v); end
        add("copy!","$w,$v")
        for a in scalars; add("axpy!","$a,$v,$w"); add("scal!","$a,$v"); end
    end
    add("dotc","xr,x"); add("copy!","xv,x64")
    for a in scalars; add("axpy!","$a,x,yr"); end
    add("sumsq","x")
    for a in scalars; add("axpy_dot!","$a,x,y,xw"); end
    # GEMV on a range of whole columns, with Vectors and parts of columns:
    # first calls of 0.4 to 0.8 s.
    for t in ('N','T'), u in ("x64","xu"), v in ("y64","yu"), a in scalars, b in scalars
        add("gemv!","'$t',$a,Ac,$u,$b,$v")
    end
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
                         # transposed trsv! and trmv!, the left trsm! blocks
                         # and the copied adjoints of potri!.
                         ("symv!","'L',a,A,x,a,y,wsy"),
                         ("trsv!","'U','T','N',F,f"),("trsv!","'U','T','N',S,s"),
                         ("trmv!","'U','T','N',F,f"),("trmv!","'U','T','N',S,s"),
                         ("trsm!","'L','L','N','N',a,F,G,wsl"),
                         ("getrf!","copy(S),ipiv,wsgf"),("potri!","'L',copy(S),wsof"))
            add(f,"$args,InnerBLAS.Fast()")
        end
        # The wide tile of gemm! without an algorithm (`PLAIN_WIDE_TILE`), in
        # the forms of those calls, and its timing: a process that selects
        # the tile compiles nothing on its first calls.
        wide(args) = push!(calls,"InnerBLAS.plain_wide(T)===nothing||InnerBLAS.gemm_wide!(T,$args)")
        for b in scalars, ta in ('N','T','C'), tb in ('N','T','C')
            wide("'$ta','$tb',a,A,A,$b,C")
            wide("'$ta','$tb',a,P,P,$b,Q,ws")
        end
        for b in scalars, (opA,opB) in (("A","A"),("At","A"),("A","At"),("Ah","Ah"))
            wide("a,$opA,$opB,$b,C")
        end
        add("measure_wide_tile","T")
        # The wide tile of the other Level 3 kernels without an algorithm
        # (`PLAIN_WIDE_ORDERS`), without and with a workspace.
        widek(f,args) = push!(calls,"InnerBLAS.plain_wide(T)===nothing||InnerBLAS.plain_wide!(InnerBLAS.$f,T,$args)")
        widei(f,args) = push!(calls,"InnerBLAS.plain_wide(T)===nothing||InnerBLAS.plain_wide_info(InnerBLAS.$f,T,$args)")
        tc = T <: Complex ? 'C' : 'T'
        for tail in ("",",wsw")
            for u in ('U','L')
                for t in ('N',tc)
                    s = t == 'N' ? 'N' : 'T'
                    widek("syrk!","'$u','$s',a,P,a,Q$tail")
                    widek("syr2k!","'$u','$s',a,P,R,a,Q$tail")
                    if T <: Complex
                        widek("herk!","'$u','$t',a,P,a,Q$tail")
                        widek("her2k!","'$u','$t',a,P,R,a,Q$tail")
                    end
                    widek("gemmt!","'$u','$t','N',a,P,R,a,Q$tail")
                    for side in ('L','R'), d in ('N','U')
                        widek("trmm!","'$side','$u','$t','$d',a,P,Q$tail")
                        widek("trsm!","'$side','$u','$t','$d',a,P,Q$tail")
                    end
                end
                for side in ('L','R')
                    widek("symm!","'$side','$u',a,P,R,a,Q$tail")
                    T <: Complex && widek("hemm!","'$side','$u',a,P,R,a,Q$tail")
                end
                widei("potrf!","'$u',copy(S)$tail"); widei("potri!","'$u',copy(S)$tail")
                widei("trtri!","'$u','N',copy(S)$tail")
            end
            widei("getrf!","copy(S),ipiv$tail"); widei("geqrf!","copy(S),tauv$tail")
        end
        # Fast Level 1 calls beyond those above, and Fast symv! and hemv!
        # without a workspace: first calls of 0.06 to 0.5 s.
        add("asum","x,InnerBLAS.Fast()"); add("dotc","xv,yv,InnerBLAS.Fast()")
        for f in ("symv!","hemv!"), b in scalars
            add(f,"'L',a,A,x,$b,y,InnerBLAS.Fast()")
        end
        if T <: Real
            # Precompile a bounded set of explicit policy choices. Parameters remain
            # caller inputs on every target; no target is queried.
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

# Reset fixtures outside the kernel call so setup is not part of its workload.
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

end
