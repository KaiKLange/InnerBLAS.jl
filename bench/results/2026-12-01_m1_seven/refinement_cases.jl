function grid(family::Symbol)
    family === :tri_refine && return triangular_refinement()
    family === :qr_refine || return invoke(grid,Tuple{Any},family)
    # The first set fills the gap between the original square gains and the
    # padded order-113 tie. The second compares the actual Fast tail policy.
    orders = ((:schedule, ((69,3),(73,0),(79,3),(83,0),(89,3),(95,0),(99,3),
                           (105,0),(109,3),(113,0),(117,3),(121,0),(125,3),(129,0))),
              (:cutoff80, ((65,0),(71,3),(77,0),(80,3),(81,3),(95,0),(97,3),
                           (111,3),(113,0),(129,3),(193,0),(257,3),(513,3))))
    return [(Float64,m,n,pad,kind) for (kind,sizes) in orders for (k,pad) in sizes
            for (m,n) in ((k,k),(3k÷2,k),(k,3k÷2))]
end

function fixture(::Val{:qr_refine},rng,T,m,n,padding,kind)
    kind === :schedule && return fixture(Val(:qr),rng,T,m,n,padding)
    A = padding == 0 ? zeros(T,m,n) : view(zeros(T,m+padding,n),1:m,:)
    return cutoff_case(rng,A)
end

function cutoff_case(rng,A::AbstractMatrix{T}) where {T}
    m,n = size(A)
    k = min(m,n)
    source = randn(rng,T,m,n)
    tau = zeros(T,k)
    arms = map((IB.Fast(),IB.Fast(qr_crossover=80))) do alg
        ws = zeros(UInt8,IB.geqrf_workspace_size(T,m,n,alg))
        () -> (IB.geqrf!(A,tau,ws,alg); nothing)
    end
    function check()
        # Julia's QR wrapper interprets the returned vectors and coefficients.
        factors = LinearAlgebra.QR(Matrix(A),tau)
        Q = Matrix(factors.Q)
        @assert norm(Q*factors.R-source) <= 12m*eps(T)*norm(source)
        @assert norm(Q'Q-I) <= 12m*eps(T)*sqrt(k)
        @assert all(iszero,view(parent(A),m+1:size(parent(A),1),:))
    end
    return (; arms, reset=()->copyto!(A,source), check, detail="Fast crossover 80 versus 64")
end

function triangular_refinement()
    orders(T,f) = f === :trsv ? (47,55,63,71,79,87,94) :
                  T === Float32 ? (95,193,255,256,321,383,447,510) :
                  T === Float64 ? (95,115,127,143,159,175,192) : (63,95,127,193,257)
    return [(T,f,u,t,n,s,kind) for T in types for f in (:trsv,:trmv)
            for n in orders(T,f) for u in "UL" for t in (T <: Real ? "T" : "TC")
            for s in (2,-5) for kind in (f === :trmv ? (:workspace,:forced) : (:forced,))]
end

function fixture(::Val{:tri_refine},rng,T,kernel,uplo,flag,n,step,kind)
    f = kernel === :trsv ? IB.trsv! : IB.trmv!
    A = randn(rng,T,n,n) ./ real(T)(8sqrt(n))
    A[diagind(A)] .= 2
    initial = randn(rng,T,n)
    dist = abs(step)
    buf = zeros(T,dist*n)
    x = view(buf,step > 0 ? (1:dist:dist*n) : (1+(n-1)*dist:step:1))
    expected = copy(initial)
    (kernel === :trsv ? BLAS.trsv! : BLAS.trmv!)(uplo,flag,'N',A,expected)
    ws = zeros(UInt8,IB.trsv_workspace_size(T,n,IB.Fast()))
    direct = () -> (f(uplo,flag,'N',A,x,IB.Fast()); nothing)
    supplied = () -> (f(uplo,flag,'N',A,x,ws,IB.Fast()); nothing)
    function forced()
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
    check = () -> (@assert norm(x-expected) <= 8n*eps(real(T))*norm(expected) &&
                    all(iszero(buf[i]) for i in eachindex(buf) if (i-1)%dist != 0))
    arms = kind === :workspace ? (direct,supplied) : (supplied,forced)
    detail = kind === :workspace ? "public workspace versus direct" : "forced copy versus public workspace"
    return (; arms,reset=()->copyto!(x,initial),check,detail)
end
