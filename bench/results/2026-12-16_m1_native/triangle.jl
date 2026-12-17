include("study.jl")

# Preserve the entry checks when moving the copy ahead of algorithm selection.
function force_copy(f::F, u, op, A::Matrix{T}, x, ws) where {F,T}
    IB.check_arrays(nameof(f), A, x)
    n = IB.check_triangular_dims(nameof(f), A, x)
    IB.check_workspace(nameof(f), ws, IB.trsv_workspace_size(T, n, IB.Fast()))
    IB.check_result_type(nameof(f), T, x, :x)
    GC.@preserve ws begin
        offset = IB.aligned_offset(UInt(pointer(ws)), 64)
        tmp = view(IB.workspace_matrix(T, ws, offset, n, 1), :, 1)
        copyto!(tmp, x)
        f(u, op, 'N', A, tmp, IB.Fast())
        copyto!(x, tmp)
    end
    return x
end

@noinline function elapsed(run::F, x, initial, reps) where F
    total = UInt64(0)
    for _ in 1:reps
        copyto!(x, initial)
        start = time_ns()
        Base.donotdelete(run())
        total += time_ns() - start
    end
    return total / reps
end

function compare(rng, f::F, ::Type{T}, n, u, op, step) where {F,T}
    A = randn(rng,T,n,n) ./ real(T)(8sqrt(n))
    A[diagind(A)] .= 2
    initial = randn(rng,T,n)
    expected = copy(initial)
    (f === IB.trmv! ? BLAS.trmv! : BLAS.trsv!)(u, op, 'N', A, expected)
    buf = zeros(T, abs(step)*n)
    x = view(buf, range(step > 0 ? 1 : 1-(n-1)*step; step, length=n))
    ws = zeros(UInt8, IB.trsv_workspace_size(T,n,IB.Fast()))
    supplied = () -> f(u,op,'N',A,x,ws,IB.Fast())
    arms = (() -> f(u,op,'N',A,x,IB.Fast()), supplied,
            () -> force_copy(f,u,op,A,x,ws), supplied)
    errors = map(arms) do run
        copyto!(x,initial)
        run()
        copyto!(x,initial)
        @assert (@allocated run()) == 0
        @assert all(iszero(buf[i]) for i in eachindex(buf) if (i-1)%abs(step) != 0)
        r = norm(x-expected)/(8n*eps(real(T))*norm(expected))
        @assert 0 <= r <= 1
        return Float64(r)
    end
    reps = clamp(ceil(Int, 60000/elapsed(supplied,x,initial,5)), 2, 256)
    times = zeros(4,10)
    order = collect(1:4)
    for i in axes(times,2)
        isodd(i) ? shuffle!(rng,order) : reverse!(order)
        for j in order
            times[j,i] = elapsed(arms[j], x, initial, reps)
        end
    end
    return Dict("case"=>join((nameof(f),T,n,u,op,step),"/"),"ratio"=>maximum(errors),
                "times"=>collect.(eachrow(times)), "reps"=>reps)
end

function triangle(seed, warm)
    rng = Xoshiro(seed)
    rows = Dict[]
    for T in (Float32,Float64,ComplexF32,ComplexF64), f in (IB.trmv!,IB.trsv!)
        orders = f === IB.trsv! ? (79,85,86,87,88,89,90,91,92,93,94,95,96) :
                 T === Float32 ? (240,255,256,257,271,288,319,320,383,384,447,448,510,511) :
                 T === Float64 ? (127,128,142,143,144,145,151,159,160,175,176,191,192,193) :
                 (63,95,127,143,159,192,193,256,321,511)
        flags = T <: Real ? "T" : "TC"
        grid = [(n,u,op,s) for n in orders for u in "LU" for op in flags for s in (2,-2,3,-3)]
        for args in shuffle!(rng,grid)
            push!(rows, compare(rng,f,T,args...))
            warm && break
        end
    end
    return rows
end
study(triangle, parse(Int, ARGS[1]), ARGS[2])
