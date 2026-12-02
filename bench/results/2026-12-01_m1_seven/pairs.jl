# Run in a clean checkout of the measured package. Each caller owns its operands.
using InnerBLAS, LinearAlgebra, Random, Statistics, SHA, TOML
const IB = InnerBLAS
module Calibration
include(joinpath(pwd(), "bench", "harness.jl"))
end
const H = Calibration
const types = (Float32, Float64, ComplexF32, ComplexF64)

# Reset before every call, outside its timer. A batch amortizes the caller barrier.
@noinline function sample(run::F, reset::G, reps) where {F,G}
    ns = UInt64(0)
    for i in 1:reps
        reset()
        start = time_ns()
        Base.donotdelete(run())
        ns += time_ns() - start
    end
    return ns/reps
end
function elapsed(fixtures, arm, reps)
    length(fixtures) == 1 && return sample(fixtures[1].arms[arm], fixtures[1].reset, reps)
    times = zeros(length(fixtures))
    ready = Threads.Atomic{Int}(0)
    Threads.@threads :static for i in eachindex(fixtures)
        fixture = fixtures[i]
        Threads.atomic_add!(ready, 1)
        while ready[] < length(times)
            GC.safepoint()
        end
        times[i] = sample(fixture.arms[arm], fixture.reset, reps)
    end
    return maximum(times)
end

alloc(run::F) where {F} = @allocated run()
function preflight(c)
    return map(c.arms) do run
        c.reset()
        run()
        c.check()
        c.reset()
        bytes = alloc(run)
        iszero(bytes) || error("warm kernel allocated $bytes bytes")
        return bytes
    end
end

function fixture(::Val{:batch}, rng, T, m, n, b, flag)
    A = flag == 'N' ? randn(rng,T,m,n) : randn(rng,T,n,m)
    X, Y = randn(rng,T,n,b), zeros(T,m,b)
    expected = (flag == 'N' ? A : flag == 'T' ? transpose(A) : A') * X
    sizes = (IB.gemv_workspace_size(T,m,n), IB.gemv_batch_workspace_size(T,m,n,b))
    arms = map(sizes) do size
        ws = zeros(UInt8,size)
        () -> (IB.gemv_batch!(flag,one(real(T)),A,X,zero(real(T)),Y,ws,IB.Fast()); nothing)
    end
    eligible = IB.batch_gemm_eligible(IB.default_algorithm(IB.gemv_batch!,T),IB.Fast(),T,IB.op_flag(flag,T),m,n,b)
    arms[1]()
    base = copy(Y)
    check = () -> (@assert isequal(Y,base) && norm(Y-expected) <= 8n*eps(real(T))*norm(expected))
    return (; arms, reset=()->nothing, check, detail="gemm=$eligible bytes=$(sizes[1]),$(sizes[2])")
end

function fixture(::Val{:qr}, rng, T, m, n, padding)
    A = iszero(padding) ? zeros(T,m,n) : view(zeros(T,m+padding,n),1:m,:)
    return qr_fixture(rng,A,padding)
end

function qr_fixture(rng,A::AbstractMatrix{T},padding) where {T}
    m,n = size(A)
    source = randn(rng,T,m,n)
    k = min(m,n)
    tau = zeros(T,k)
    arms = map((IB.vectorized_geqrf(T),IB.blocked_geqrf(T))) do alg
        ws = zeros(UInt8, IB.geqrf_workspace_size(T,m,n,alg))
        () -> (IB.geqrf!(A,tau,ws,alg); nothing)
    end
    function check()
        # Form the thin Q independently from the stored Householder vectors.
        Q = Matrix{T}(I,m,k)
        coeffs = zeros(T,k)
        for j in k:-1:1
            v = [one(T); A[j+1:end,j]]
            panel = view(Q,j:m,:)
            BLAS.gemv!('T',one(T),panel,v,zero(T),coeffs)
            BLAS.ger!(-tau[j],v,coeffs,panel)
        end
        @assert norm(Q*triu(A[1:k,:])-source) <= 12m*eps(T)*norm(source)
        @assert norm(Q'Q-I) <= 12m*eps(T)*sqrt(k)
        @assert all(iszero,view(parent(A),m+1:m+padding,:))
    end
    return (; arms, reset=()->copyto!(A,source), check, detail="lda=$(stride(A,2))")
end

function fixture(::Val{:tri}, rng, T, kernel, uplo, flag, n, step)
    f = kernel == :trsv ? IB.trsv! : IB.trmv!
    A = randn(rng,T,n,n) ./ real(T)(8sqrt(n))
    A[diagind(A)] .= 2
    initial = randn(rng,T,n)
    stride = abs(step)
    buf = zeros(T,stride*n)
    x = view(buf,step > 0 ? (1:stride:stride*n) : (1+(n-1)*stride:step:1))
    expected = copy(initial)
    (kernel == :trsv ? BLAS.trsv! : BLAS.trmv!)(uplo,flag,'N',A,expected)
    ws = zeros(UInt8, IB.trsv_workspace_size(T,n,IB.Fast()))
    base = () -> (f(uplo,flag,'N',A,x,IB.Fast()); nothing)
    function copied()
        if IB.fast_copy_order(f,T,n)
            f(uplo,flag,'N',A,x,ws,IB.Fast())
            return nothing
        end
        # Apply the same entry checks when forcing a copy below the policy cutoff.
        IB.check_arrays(nameof(f),A,x)
        IB.check_triangular_dims(nameof(f),A,x)
        IB.check_workspace(nameof(f),ws,IB.trsv_workspace_size(T,n,IB.Fast()))
        IB.check_result_type(nameof(f),T,x,:x)
        GC.@preserve ws begin
            offset = IB.aligned_offset(UInt(pointer(ws)),64)
            tmp = view(IB.workspace_matrix(T,ws,offset,n,1),:,1)
            copyto!(tmp,x)
            f(uplo,flag,'N',A,tmp,IB.Fast())
            copyto!(x,tmp)
        end
        return nothing
    end
    check = () -> (@assert norm(x-expected) <= 8n*eps(real(T))*norm(expected) && all(iszero(buf[i]) for i in eachindex(buf) if (i-1)%stride != 0))
    return (; arms=(base,copied), reset=()->copyto!(x,initial), check, detail="aligned copy versus direct")
end

function fixture(::Val{:small}, rng, T, kernel, side, order, width, step)
    f = kernel == :symm ? IB.symm! : IB.hemm!
    m,n = side == 'L' ? (order,width) : (width,order)
    mat(m,n) = step == 1 ? randn(rng,T,m,n) : view(randn(rng,T,m*step,n*step),1:step:m*step,1:step:n*step)
    A,B,C = mat(order,order), mat(m,n), mat(m,n)
    return small_fixture(f,side,A,B,C)
end

function small_fixture(f::F,side,A::AbstractMatrix{T},B,C) where {F,T}
    m,n = size(C)
    order = size(A,1)
    S = f === IB.symm! ? Symmetric(Matrix(A),:L) : Hermitian(Matrix(A),:L)
    expected = side == 'L' ? S*Matrix(B) : Matrix(B)*S
    a,b = one(real(T)),zero(real(T))
    base = () -> (IB.symm_checked!(nameof(f),Val(f===IB.hemm!),side=='L',IB.Lower(),a,A,B,b,C,nothing,IB.Fast()); nothing)
    alt = () -> (IB.with_task_workspace(f,IB.Fast(),T,(side,m,n),side,'L',a,A,B,b,C); nothing)
    check = () -> (@assert norm(C-expected) <= 8order*eps(real(T))*norm(expected))
    return (; arms=(base,alt), reset=()->nothing, check, detail="lower triangle")
end

narrow(::Type{Float32}) = Float16
narrow(::Type{Float64}) = Float32
narrow(::Type{ComplexF32}) = Float32
narrow(::Type{ComplexF64}) = ComplexF32
function fixture(::Val{:precision}, rng, T, kernel, n, step, mixed)
    R = real(T)
    S = mixed ? narrow(T) : T
    algs = (IB.Widened{R}(IB.Reference()),IB.Fast())
    x = view(randn(rng,S,2n),step>0 ? (1:2:2n) : (2n:-2:1))
    if kernel in (:asum,:nrm2)
        reduction = kernel == :asum ? IB.asum : IB.nrm2
        out = Ref(zero(R))
        scalar_reference = kernel == :asum ? sum(z -> abs(real(z))+abs(imag(z)),collect(x)) : norm(collect(x))
        arms = map(alg -> () -> (out[]=reduction(x,alg); nothing),algs)
        check = () -> (@assert isapprox(out[],scalar_reference; rtol=4n*eps(R)))
        return (; arms, reset=()->nothing, check, detail="reduction")
    end
    y0 = randn(rng,T,n)
    y = view(zeros(T,2n),1:2:2n)
    a,b = R(0.75),R(-0.25)
    if kernel == :axpby
        expected = a*T.(x)+b*y0
        ax = map(alg -> () -> (IB.axpby!(a,x,b,y,alg); nothing),algs)
        return (; arms=ax,reset=()->copyto!(y,y0),check=()->(@assert norm(y-expected)<=8eps(R)*norm(expected)),detail="beta=-0.25")
    end
    A = view(randn(rng,T,2n,n),1:2:2n,:)
    f = T <: Real ? IB.symv! : IB.hemv!
    M = T <: Real ? Symmetric(Matrix(A),:L) : Hermitian(Matrix(A),:L)
    reference = a*(M*T.(x))+b*y0
    mv = map(alg -> () -> (f('L',a,A,x,b,y,alg); nothing),algs)
    return (; arms=mv, reset=()->copyto!(y,y0), check=()->(@assert norm(y-reference)<=8n*eps(R)*norm(reference)), detail="beta=-0.25")
end

function grid(family)
    family == :qr && return [(Float64,m,n,pad) for (k,pad) in ((72,0),(96,0),(128,0),(192,0),(256,0),(384,0),(512,0),(80,3),(113,3),(161,3),(225,3),(321,3),(417,3),(513,3)) for (m,n) in ((k,k),(3k÷2,k),(k,3k÷2))]
    family == :batch && return [(T,m,n,b,f) for T in types for (m,n) in ((512,576),(576,512)) for b in (4,16) for f in (T <: Real ? "NT" : "NC")]
    family == :small && return [(T,f,s,k,w,d) for T in types for f in (T <: Real ? (:symm,) : (:symm,:hemm)) for s in "LR" for (k,w) in ((16,16),(32,7),(48,24),(63,31)) for d in (1,2)]
    family == :precision && return [(T,f,n,s,mix) for T in types for f in (:asum,:nrm2,:axpby,:matvec) for n in (f == :matvec ? (64,193) : (1023,8192)) for s in (2,-2) for mix in (f in (:asum,:nrm2) ? (false,) : (false,true))]
    return [(T,f,u,t,n,s) for T in types for f in (:trsv,:trmv) for n in (f == :trsv ? (79,94,95,96,112) : T == Float64 ? (160,192,193,224) : T == Float32 ? (448,510,511,544) : (95,193)) for u in "UL" for t in (T <: Real ? "T" : "TC") for s in (2,-2,5,-5)]
end

function main(family,seed,path; validate_only=false)
    BLAS.set_num_threads(1)
    H.check_measurement_settings()
    source = H.git_state()
    @assert !source.dirty && realpath(dirname(dirname(pathof(IB)))) == realpath(pwd())
    validate_only || @assert H.image_target() == Sys.CPU_NAME == "apple-m1"
    callers = Threads.nthreads()
    cases = grid(family)
    make(i) = [fixture(Val(family),Xoshiro(seed+100i+j),cases[i]...) for j in 1:callers]
    # Warm method specializations and caller scheduling before calibration.
    for i in eachindex(cases)
        xs = make(i)
        try
            foreach(preflight,xs)
        catch
            @error "Preflight failed" family case=cases[i]
            rethrow()
        end
        elapsed(xs,1,1)
        elapsed(xs,2,1)
    end
    validate_only && return println("Checked ",length(cases)," ",family," cases with ",callers," caller(s)")
    buffers = H.calibration_buffers(; callers)
    counts = collect(1:callers)
    GC.gc()
    before = H.calibrate(; callers=counts,buffers)
    rows = []
    order = Xoshiro(seed+79)
    for i in shuffle(order,collect(eachindex(cases)))
        xs = make(i)
        bytes = [collect(preflight(x)) for x in xs]
        reps = clamp(ceil(Int,300000/max(1,elapsed(xs,1,3))),1,2048)
        baseline_ns,candidate_ns,controls = Float64[],Float64[],Float64[]
        orders = shuffle(order,repeat([false,true],6))
        for reverse in orders
            a,b = reverse ? (2,1) : (1,2)
            first = elapsed(xs,a,reps)
            second = elapsed(xs,b,reps)
            push!(baseline_ns,reverse ? second : first)
            push!(candidate_ns,reverse ? first : second)
            c = elapsed(xs,1,reps)
            push!(controls,elapsed(xs,1,reps)/c)
        end
        push!(rows,Dict("case"=>join(cases[i],"/"),"detail"=>xs[1].detail,"reps"=>reps,"candidate_first"=>orders,"allocated_bytes"=>bytes,"oracle_passed"=>true,"baseline_ns"=>baseline_ns,"candidate_ns"=>candidate_ns,"controls"=>controls))
    end
    after = H.calibrate(; callers=counts,buffers)
    @assert H.git_state() == source && BLAS.get_num_threads()==1
    cache = Base.pkgorigins[Base.PkgId(IB)].cachepath
    open(path,"w") do io
        TOML.print(io,Dict("family"=>string(family),"seed"=>seed,"callers"=>callers,"revision"=>source.commit,
            "julia"=>string(VERSION),"target"=>H.image_target(),"script_sha256"=>H.file_hash(@__FILE__),
            "image_sha256"=>H.file_hash(Base.ocachefile_from_cachefile(cache)),
            "calibration_before"=>before,"calibration_after"=>after,"calibration_drift"=>H.calibration_drift(before,after),"rows"=>rows))
    end
end
for family in split(ARGS[1], ',')
    main(Symbol(family),parse(Int,ARGS[2]),ARGS[3]; validate_only=ARGS[3]=="check")
end
