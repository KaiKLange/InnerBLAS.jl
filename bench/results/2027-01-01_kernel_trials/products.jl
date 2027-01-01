using InnerBLAS, Random, LinearAlgebra
const IB = InnerBLAS
BLAS.set_num_threads(1)
function sample(f, count)
    t0 = time_ns()
    for _ in 1:count
        f()
    end
    return (time_ns()-t0)/count/1e3
end
mid(x) = sort(x)[(length(x)+1)÷2]
function compare(label, old, new, destination)
    old()
    gold = copy(destination)
    new()
    @assert reinterpret(UInt32, vec(gold)) == reinterpret(UInt32, vec(destination))
    @assert (@allocated old()) == (@allocated new()) == 0
    sample(old, 3); sample(new, 3)
    count = clamp(ceil(Int, 1800 / min(sample(old,5), sample(new,5))), 1, 10000)
    x, y = zeros(23), zeros(23)
    for i in eachindex(x)
        if isodd(i)
            x[i] = sample(old,count)
            y[i] = sample(new,count)
        else
            y[i] = sample(new,count)
            x[i] = sample(old,count)
        end
    end
    println(join((label, count, round(mid(x), digits=3), round(mid(y), digits=3),
            round(mid(y./x), digits=4), countwins(y,x)), ","))
    flush(stdout)
end
countwins(x,y) = sum(x .< y)
function batch(T,m,k,n,trans,seed)
    rng=Xoshiro(seed)
    A=trans=='N' ? randn(rng,T,m,k) : randn(rng,T,k,m)
    X=randn(rng,T,k,n)
    C=zeros(T,m,n)
    full=zeros(UInt8,IB.gemv_batch_workspace_size(T,m,k,n))
    column=zeros(UInt8,IB.gemv_workspace_size(T,m,k))
    run(ws) = IB.gemv_batch!(trans,one(T),A,X,zero(T),C,ws,IB.Fast())
    compare("batch-$T-$trans-$m-$k-$n-$seed", ()->run(full), ()->run(column), C)
end
function gemm(m,n,k,seed)
    rng=Xoshiro(seed)
    A=randn(rng,Float32,k,m)
    B=randn(rng,Float32,k,n)
    C=zeros(Float32,m,n)
    u=IB.default_gemm(Float32).unpacked
    @assert u isa IB.Unpacked{16,1,6,1,16}
    short=IB.Unpacked{16,1,6,1,4}(; row_span=u.row_span, column_span=u.column_span)
    run(alg)=IB.gemm!('T','N',1f0,A,B,0f0,C,alg)
    compare("fast-Float32-TN-$m-$n-$k-$seed", ()->IB.gemm!('T','N',1f0,A,B,0f0,C), ()->run(short), C)
end
# The first time is that of the public Fast call with full workspace
# (batch) or no workspace (GEMM). The second is a fixed control.
println("case,reps,fast_us,control_us,paired_ratio,control_wins_of_23")
for seed in (143,144)
    if "gemm" in ARGS
        for k in (4,8,12,16,24,32), n in (8,16)
            gemm(4096,n,k,seed)
        end
    end
    if "batch" in ARGS
        for T in (Float32,Float64), t in ('N','T'), b in (8,16,32),
            (m,k) in ((511,575),(512,576),(513,577),(576,512))
            batch(T,m,k,b,t,seed)
        end
    end
end

# A policy check on other hosts. Val(:x86_64) selects dispatch only.
function profile_product(T, m, n, k)
    rng = Xoshiro(145)
    A, B = randn(rng, T, k, m), randn(rng, T, k, n)
    C = zeros(T, m, n)
    alg = IB.Fast(IB.gemm_profile(T, :avx512))
    d = alg.profile.bysize
    u = d.unpacked
    control = T === Float32 ?
              IB.Unpacked{16,4,6,2,4}(; row_span=u.row_span, column_span=u.column_span) : u
    ws = zeros(UInt8, IB.gemm_workspace_size(T, m, n, k, alg))
    policy() = IB.gemm_checked!(IB.Trans(), IB.NoTrans(), one(T), A, B, zero(T), C, ws,
                                alg, Val(:x86_64))
    unpacked() = IB.gemm!('T', 'N', one(T), A, B, zero(T), C, control)
    compare("avx512-$T-TN-$m-$n-$k", policy, unpacked, C)
end

if "profile" in ARGS
    for T in (Float32, ComplexF32), k in (4, 8, 12, 16), n in (8, 16)
        profile_product(T, 4096, n, k)
    end
end
