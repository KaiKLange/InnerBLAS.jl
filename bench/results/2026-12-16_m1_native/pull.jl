include("study.jl")
using EnzymeCore
const E = Base.get_extension(IB, :InnerBLASEnzymeCoreExt)

function single(u, herm, A, v)
    T = eltype(v)
    w = Vector{T}(undef, length(v))
    R = real(T)
    f = herm ? IB.hemv! : IB.symv!
    f(u, one(R), A, v, zero(R), w)
    @inbounds for i in eachindex(w)
        d = herm ? real(A[i,i]) : A[i,i]
        w[i] += d * v[i]
    end
    return w
end

function compare(rng, ::Type{T}, n, u, herm, step) where T
    A = randn(rng,T,n,n)
    herm && E.real_diagonal!(A)
    for j in 1:n, i in 1:n
        (u == 'L' ? i < j : i > j) && (A[i,j] = T(NaN))
    end
    x = randn(rng,T,n*step)
    v = step == 1 ? x : view(x,1:step:length(x))
    C = u == 'L' ? tril(A) : triu(A)
    expected = (C + (herm ? C' : transpose(C))) * collect(v)
    old = () -> E.triangle_sum_product(u, herm, A, v)
    new = () -> single(u, herm, A, v)
    arms = (old, new, old)
    errors = map(arms) do run
        r = norm(run()-expected)/(8n*eps(real(T))*norm(expected))
        @assert 0 <= r <= 1
        Float64(r)
    end
    bytes = [@allocated(old()), @allocated(new())]
    @assert 0 < bytes[2] <= bytes[1]
    reps = clamp(ceil(Int, 50000/batch(old, 5)), 2, 256)
    times = zeros(3,10)
    order = collect(1:3)
    for i in axes(times,2)
        isodd(i) ? shuffle!(rng,order) : reverse!(order)
        for j in order
            times[j,i] = batch(arms[j], reps)
        end
    end
    return Dict("case"=>join((T,n,u,herm,step),"/"),"ratio"=>maximum(errors),
                "times"=>collect.(eachrow(times)), "bytes"=>bytes, "reps"=>reps)
end

function pull(seed, warm)
    rng = Xoshiro(seed)
    rows = Dict[]
    for T in (Float32,Float64,ComplexF32,ComplexF64)
        orders = warm ? (16,96) : (4,8,16,24,31,32,33,48,64,65,80,96,128,192,256,384,512)
        grid = [(n,u,h,s) for n in orders for u in "LU" for h in (false,true)
                for s in (1,2) if !h || T <: Complex]
        for args in shuffle!(rng,grid)
            push!(rows, compare(rng,T,args...))
        end
    end
    return rows
end
study(pull, parse(Int, ARGS[1]), ARGS[2])
