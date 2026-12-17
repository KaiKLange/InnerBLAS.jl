include("study.jl")
using EnzymeCore: EnzymeRules, Const, Duplicated
const E = Base.get_extension(IB, :InnerBLASEnzymeCoreExt)

# Install private controls from the measured source. The two reverse rules
# differ from production only in the helper used for the triangle sum.
let src = read("ext/enzyme/symv.jl", String)
    generic = split(split(src, "# Two copies keep")[2], "# The cotangent of")[1]
    body = "function triangle_sum_product" * split(generic,"function triangle_sum_product")[2]
    loop = "for (f, fm, fa, fb, fr, fr2, herm)" * split(src, "for (f, fm, fa, fb, fr, fr2, herm)")[2]
    header = first(split(loop, "        function EnzymeRules.forward"))
    reverse = join([m.match for m in eachmatch(r"        function EnzymeRules.reverse\(config::Rev1, ::Const\{typeof\(IB\.\$fr2?\).*?\n        end"s, loop)], "\n")
    @assert count("function EnzymeRules.reverse", reverse) == 2
    code = replace(body * header * reverse * "\n    end\nend\n",
                   "EnzymeRules.reverse" => "previous_reverse",
                   "triangle_sum_product" => "previous_product")
    Base.include_string(E, code, "control.jl")
end

function cycle(rev::F, f::G, config, args) where {F,G}
    aug = EnzymeRules.augmented_primal(config, Const(f), Const, args...)
    return rev(config, Const(f), Const, aug.tape, args...)
end

function compare(rng, f::F, ::Type{T}, n, u, save) where {F,T}
    herm = f === IB.her! || f === IB.her2!
    two = f === IB.syr2! || f === IB.her2!
    a = two && T <: Complex ? 0.5 + 0.25im : 0.5
    x, y = randn(rng,T,n), randn(rng,T,n)
    X, Y = Duplicated(x,zeros(T,n)), Duplicated(y,zeros(T,n))
    S = randn(rng,T,n,n)
    C = u == 'L' ? tril(S) : triu(S)
    herm && (C[diagind(C)] .= real.(diag(C)))
    for j in 1:n, i in 1:n
        (u == 'L' ? i < j : i > j) && (S[i,j] = T(NaN))
    end
    M = C + (herm ? C' : transpose(C))
    op(v) = herm ? v : conj(v)
    dx = conj(a) * M * op(two ? y : x)
    dy = (herm ? a : conj(a)) * M * op(x)
    A = Duplicated(zeros(T,n,n),S)
    args = two ? (Const(u),Const(a),X,Y,A) : (Const(u),Const(a),X,A)
    overwritten = ntuple(i -> save && (i == 4 || (two && i == 5)), length(args)+1)
    cfg = EnzymeRules.RevConfig{false,false,1,overwritten,false,false}()
    return measure(f,cfg,args,X,Y,A,dx,dy,two,rng,join((nameof(f),T,n,u,save),"/"))
end

function measure(f::F,cfg::C,args::B,X,Y,A,dx,dy,two,rng,label) where {F,C,B}
    old = () -> cycle(E.previous_reverse,f,cfg,args)
    new = () -> cycle(EnzymeRules.reverse,f,cfg,args)
    arms = (old,new,old)
    relative(x, target) = norm(x-target)/(8length(x)*eps(Float64)*norm(target))
    errors = map(arms) do run
        fill!(X.dval,0)
        fill!(Y.dval,0)
        run()
        r = max(relative(X.dval,dx), two ? relative(Y.dval,dy) : 0.0)
        @assert 0 <= r <= 1
        r
    end
    bytes = [@allocated(old()), @allocated(new())]
    @assert 0 < bytes[2] < bytes[1]
    reps = clamp(ceil(Int, 80000/batch(old,5)), 2, 256)
    times = zeros(3,10)
    order = collect(1:3)
    for i in axes(times,2)
        isodd(i) ? shuffle!(rng,order) : reverse!(order)
        for j in order
            fill!(A.val,0)
            fill!(X.dval,0)
            fill!(Y.dval,0)
            times[j,i] = batch(arms[j],reps)
        end
    end
    return Dict("case"=>label, "ratio"=>maximum(errors), "bytes"=>bytes,
                "times"=>collect.(eachrow(times)), "reps"=>reps)
end

function pull(seed,warm)
    rng = Xoshiro(seed)
    rows = Dict[]
    for T in (Float64,ComplexF64)
        ops = T === Float64 ? (IB.syr!,IB.syr2!) : (IB.syr!,IB.syr2!,IB.her!,IB.her2!)
        orders = warm ? (16,96) : (1,4,8,16,24,31,32,33,48,64,65,80,96,128,192,256,384,512)
        grid = [(f,n,u,save) for f in ops for n in orders for u in "LU" for save in (true,false)]
        for (f,n,u,save) in shuffle!(rng,grid)
            push!(rows,compare(rng,f,T,n,u,save))
        end
    end
    return rows
end
study(pull,parse(Int,ARGS[1]),ARGS[2])
