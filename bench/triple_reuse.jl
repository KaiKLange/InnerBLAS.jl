# Repeated Vᵀ*A*U or Vᴴ*A*U with fixed outer matrices and varying A.
# julia +1.13 -t1 --project=bench bench/triple_reuse.jl Float64 T
module TripleReuseCalibration
include("harness.jl")
end
using InnerBLAS, LinearAlgebra, Random
const IB = InnerBLAS
const RC = TripleReuseCalibration

function reuse_call!(::Val{:packed}, c, A)
    IB.gemm3!('R', c.trans, 'N', 1, c.V, A, c.U, 0, c.C, c.ws3, c.alg)
    return nothing
end
function reuse_call!(::Val{:fast}, c, A)
    IB.gemm3!('R', c.trans, 'N', 1, c.V, A, c.U, 0, c.C, c.wsf, IB.Fast())
    return nothing
end
function reuse_call!(::Val{:right}, c, A)
    IB.gemm!('N', 1, A, c.PU, 0, c.Y, c.wsr)
    IB.gemm!(c.trans, 'N', 1, c.V, c.Y, 0, c.C, c.ws2, c.alg)
    return nothing
end
# Dense benchmark prototype: persistent left micro-panels, existing GEMM tiles.
# It deliberately has no public contract or general-layout entry point.
function reuse_left_pack!(buffers, V::AbstractMatrix{T}, trans,
                          alg::IB.Packed{W,R}) where {T,W,R}
    index = 0
    for pc in 1:alg.kc:size(V,1), ic in 1:alg.mc:size(V,2)
        index += 1
        buffer = buffers[index]
        GC.@preserve buffer V begin
            a = Ptr{T}(first(IB.workspace_buffers(buffer)))
            IB.pack_a!(Val(W*R), IB.op_flag(trans,T), V, a, ic, pc,
                min(alg.mc,size(V,2)-ic+1), min(alg.kc,size(V,1)-pc+1))
        end
    end
    return nothing
end
function reuse_left_product!(c, alg::IB.Packed{W,R,NR,KU}) where {W,R,NR,KU}
    T = eltype(c.C)
    buffers, Y, C, ws = c.leftbuffers, c.Y, c.C, c.ws2
    oneT = IB.tile_scalar(T,IB.driver_scalar(alg,T,one(real(T))))
    zeroT = IB.tile_scalar(T,IB.driver_scalar(alg,T,zero(real(T))))
    GC.@preserve buffers Y C ws begin
        b = Ptr{T}(first(IB.workspace_buffers(ws)))
        out = IB.ColumnPanel{T}(IB.first_address(C),stride(C,2))
        for jc in 1:alg.nc:c.n
            nb = min(alg.nc,c.n-jc+1)
            index = 0
            for pc in 1:alg.kc:c.m
                kb = min(alg.kc,c.m-pc+1)
                IB.pack_b!(Val(NR),IB.NoTrans(),Y,b,pc,jc,kb,nb)
                for ic in 1:alg.mc:c.n
                    index += 1
                    a = Ptr{T}(first(IB.workspace_buffers(buffers[index])))
                    IB.gemm_macro!(Val(W),Val(R),Val(NR),Val(KU),kb,oneT,a,b,
                        pc==1 ? zeroT : oneT,out,ic,jc,min(alg.mc,c.n-ic+1),nb)
                end
            end
        end
    end
    return nothing
end
function reuse_call!(::Val{:both}, c, A)
    IB.gemm!('N',1,A,c.PU,0,c.Y,c.wsr)
    reuse_left_product!(c,c.alg)
    return nothing
end
function reuse_left_pack_time(c)
    best = Inf
    for _ in 1:9
        best = min(best,@elapsed reuse_left_pack!(c.leftbuffers,c.V,c.trans,c.alg))
    end
    return best
end
function reuse_time!(variant, c)
    best = Inf
    for _ in 1:9
        t = @elapsed for A in c.As
            reuse_call!(variant, c, A)
        end
        best = min(best, t / length(c.As))
    end
    return best
end
reuse_allocations(v, c) = @allocated reuse_call!(v, c, first(c.As))
function reuse_pack_time(c)
    best = Inf
    for _ in 1:9
        t = @elapsed IB.pack_b('N', c.U, c.buffer, c.alg)
        best = min(best, t)
    end
    return best
end
function reuse_case(T, trans, m, n, rng)
    alg = IB.default_gemm(T).packed
    U, V = randn(rng, T, m, n), randn(rng, T, m, n)
    As = [randn(rng, T, m, m) for _ in 1:8]
    buffer = zeros(UInt8, IB.packed_b_size(T, m, n, alg))
    PU = IB.pack_b('N', U, buffer, alg)
    W,R = typeof(alg).parameters[1:2]
    leftbuffers = [zeros(UInt8, cld(min(alg.mc,n-ic+1),W*R)*W*R*
        min(alg.kc,m-pc+1)*sizeof(T)+63)
        for pc in 1:alg.kc:m for ic in 1:alg.mc:n]
    Base.invokelatest(reuse_left_pack!,leftbuffers,V,trans,alg)
    c = (; U, V, As, PU, buffer, leftbuffers, alg, trans, m, n,
        C=zeros(T,n,n), Y=zeros(T,m,n),
        ws3=zeros(UInt8, IB.gemm3_workspace_size(T,'R',n,m,m,n,alg)),
        wsf=zeros(UInt8, IB.gemm3_workspace_size(T,'R',n,m,m,n,IB.Fast())),
        wsr=zeros(UInt8, IB.gemm_workspace_size(PU,m)),
        ws2=zeros(UInt8, IB.gemm_workspace_size(T,n,n,m,alg)))
    for A in As
        reference = (trans == 'T' ? transpose(V) : adjoint(V)) * (A * U)
        Base.invokelatest(reuse_call!, Val(:packed), c, A)
        expected = copy(c.C)
        for v in (:packed, :right, :both, :fast)
            Base.invokelatest(reuse_call!, Val(v), c, A)
            @assert isapprox(c.C, reference; rtol=100*m*eps(real(T)))
            v in (:right,:both) && @assert isequal(c.C, expected)
        end
    end
    for v in (:packed, :right, :both, :fast)
        @assert Base.invokelatest(reuse_allocations, Val(v), c) == 0
        Base.invokelatest(reuse_time!, Val(v), c)
    end
    return c
end
function triple_reuse_main(args)
    T = Dict("Float64"=>Float64,"ComplexF64"=>ComplexF64)[args[1]]
    trans = only(args[2]); trans in ('T','C') || error("expected T or C")
    BLAS.set_num_threads(1)
    RC.check_measurement_settings()
    source = RC.measurement_source_state()
    rng = Xoshiro(73)
    cases = [Base.invokelatest(reuse_case,T,trans,m,n,rng)
             for (m,n) in ((32,16),(128,32),(256,64),(256,128))]
    buffers = Base.invokelatest(RC.calibration_buffers; callers=1,quick=false)
    before = Base.invokelatest(RC.calibrate; callers=[1],quick=false,buffers)
    rows = Dict{String,Any}[]
    for pass in 1:3, (i,v) in shuffle(rng,[(i,v) for i in eachindex(cases) for v in (:packed,:right,:both,:fast)])
        c = cases[i]
        seconds = Base.invokelatest(reuse_time!,Val(v),c)
        push!(rows,Dict("m"=>c.m,"n"=>c.n,"variant"=>string(v),"pass"=>pass,
            "seconds"=>seconds,"right_pack_seconds"=>Base.invokelatest(reuse_pack_time,c),
            "left_pack_seconds"=>Base.invokelatest(reuse_left_pack_time,c),
            "persistent_bytes"=>length(c.buffer)+sum(length,c.leftbuffers),"allocated_bytes"=>0))
        println("$T $trans $(c.m)x$(c.n) $v $(1e6*seconds) us");flush(stdout)
    end
    after = Base.invokelatest(RC.calibrate; callers=[1],quick=false,buffers)
    drift = RC.calibration_drift(before,after)
    suite = "triple-reuse-$T-$trans"
    header = RC.record_header(;suite,backend="innerblas",backend_version="",
        backend_config="right-associated fixed V and U; eight changing A",callers=1,
        t_min=before["t_min"],input_seed=73,order_seed=73,
        calibration_before=before,calibration_after=after,source_state=source,
        extra=Dict("calibration_drift"=>drift,"disturbed"=>drift>0.05 || RC.git_state()!=source,
            "source_changed"=>RC.git_state()!=source,"complete"=>true))
    path = RC.record_path(suite,"innerblas",1,header["run_id"])
    RC.write_record(path,header,rows)
    println("Record: $path drift=$drift")
end
abspath(PROGRAM_FILE) == @__FILE__() && triple_reuse_main(ARGS)
