module Nrm2Prototypes
import InnerBLAS
const IB=InnerBLAS
using InnerBLAS: Layout, VecLike, raw_type, nrm2_constants, nrm2_lane_threshold,
 nrm2_lane_block, nrm2_block_end, nrm2_medium_group, nrm2_has_small, nrm2_fold,
 nrm2_lane_move, rget_partial, nrm2_update, hsum, tree_sum, nrm2_combine,
 nrm2_tiny_lane, rounding_depth, nrm2, Vectorized

@noinline function recover(::Val{W},::Val{U},lay,x,sm,ms,bg,i,stop,last,consts) where {W,U}
    while i+U*W-1 <= stop
        sm,ms,bg,_=nrm2_fold(Val(W),sm,ms,bg,lay,x,i,typemax(Int),consts)
        i+=U*W
    end
    while nrm2_tiny_lane(ms) && i+U*W-1<=last
        next=min(last,i+16*U*W-1)
        clean=true
        while i+U*W-1<=next
            sm,ms,bg,ok=nrm2_fold(Val(W),sm,ms,bg,lay,x,i,typemax(Int),consts)
            clean &= ok
            i+=U*W
        end
        clean && break
    end
    return sm,ms,bg,i
end
@noinline group(args...) = nrm2_medium_group(args...)

@generated function sequential_medium(nonzero,::Val{W},ms::NTuple{U,V},hi,lo,lay,x,i,tsml) where {W,U,V}
    ops=Expr(:block)
    for k in 1:U
        push!(ops.args, :(v=abs(IB.rget(lay,Val(W),x,i+$(k-1)*W))))
        push!(ops.args, :(ms=Base.setindex(ms,fma(v,v,ms[$k]),$k)))
        push!(ops.args, :(hi=IB.select(>,hi,v)))
        push!(ops.args, :(lo=IB.low_update(nonzero,lo,(v,),tsml)))
    end
    push!(ops.args, :(return (ms,hi,lo)))
    return quote
        $(Expr(:meta,:inline))
        $ops
    end
end
@inline function paired_medium(nonzero,::Val{W},ms::NTuple{U,V},hi,lo,lay,x,i,tsml) where {W,U,V}
    pairs=ntuple(@inline(u->begin
        v=abs(IB.rget(lay,Val(W),x,i+(u-1)*W))
        (fma(v,v,ms[u]),v)
    end),Val(U))
    vs=map(last,pairs)
    return (map(first,pairs),IB.select(>,hi,IB.tree_select(>,vs)),IB.low_update(nonzero,lo,vs,tsml))
end
@inline function paired_group(nonzero,::Val{W},ms::Tuple{V,Vararg{V}},lay,x,i,stop,tsml::V) where {W,V}
    U=length(ms);hi=zero(V);lo=IB.low_start(nonzero,V)
    while i+U*W-1<=stop
        ms,hi,lo=paired_medium(nonzero,Val(W),ms,hi,lo,lay,x,i,tsml)
        i+=U*W
    end
    return ms,hi,lo,i
end
@inline function sequential_group(nonzero,::Val{W},ms::Tuple{V,Vararg{V}},lay,x,i,stop,tsml::V) where {W,V}
    U=length(ms);hi=zero(V);lo=IB.low_start(nonzero,V)
    while i+U*W-1<=stop
        ms,hi,lo=sequential_medium(nonzero,Val(W),ms,hi,lo,lay,x,i,tsml)
        i+=U*W
    end
    return ms,hi,lo,i
end

source=read(joinpath(dirname(pathof(IB)),"level1","nrm2_vectorized.jl"),String)
a=findfirst("function vnrm2(",source); b=findfirst("\n# The norm of 1 <=",source)
body=source[first(a):prevind(source,first(b))]
cold_start=findfirst("                if !medium\n",body)
cold_end=findnext("\n            end\n            sm, ms, bg = nrm2_lane_move",body,last(cold_start))
outlined=body[1:prevind(body,first(cold_start))]*"""
                if !medium
                    sm, ms, bg, i = recover(Val(W), Val(U), lay, x, sm, ms0, bg,
                                             i0, stop, last, consts)
                end
"""*body[first(cold_end):end]
inline_body=replace(body,"!nrm2_has_small(Val(W), lay, x, i0, stop, V(tsml))"=>"!(@inline nrm2_has_small(Val(W), lay, x, i0, stop, V(tsml)))")
for (name,code) in ((:paired,replace(body,"nrm2_medium_group("=>"paired_group(")),
                    (:seq,replace(body,"nrm2_medium_group("=>"sequential_group(")),
                    (:seq32,replace(body,"nrm2_medium_group("=>"sequential_group(","16 * U * W"=>"32 * U * W")),
                    (:seq64,replace(body,"nrm2_medium_group("=>"sequential_group(","16 * U * W"=>"64 * U * W")),
                    (:outline,outlined),(:group,replace(body,"nrm2_medium_group("=>"group(")),
                    (:inline_small,inline_body),
                    (:group32,replace(body,"16 * U * W"=>"32 * U * W")),
                    (:group64,replace(body,"16 * U * W"=>"64 * U * W")),
                    (:inline32,replace(inline_body,"16 * U * W"=>"32 * U * W")),
                    (:inline64,replace(inline_body,"16 * U * W"=>"64 * U * W")))
    include_string(@__MODULE__,replace(code,"function vnrm2("=>"function vnrm2_$(name)(";count=1),"nrm2_$(name)_prototype.jl")
end

function run(f::F,x::AbstractVector{T}) where {F,T}
    alg=IB.default_algorithm(IB.nrm2,x)
    W,U=typeof(alg).parameters
    IB.check_arrays(:nrm2,x);IB.check_algorithm(:nrm2,alg,x)
    n=IB.vector_length(x);n==0 && return zero(real(T))
    IB.check_vectorized(:nrm2,x);IB.check_vectorized_length(:nrm2,n)
    lay=IB.layout(x)
    if lay isa IB.NonUnitStride
        return GC.@preserve x f(Val(W),Val(U),lay,IB.Strided(x),n)
    end
    n<W && !(T<:Real && n==1) && return IB.nrm2_short(Val(W),Val(U),lay,x,n)
    return f(Val(W),Val(U),lay,x,n)
end
paired(x)=run(vnrm2_paired,x)
seq(x)=run(vnrm2_seq,x)
seq32(x)=run(vnrm2_seq32,x)
seq64(x)=run(vnrm2_seq64,x)
outline(x)=run(vnrm2_outline,x)
outlined_group(x)=run(vnrm2_group,x)
inline_small(x)=run(vnrm2_inline_small,x)
group32(x)=run(vnrm2_group32,x)
group64(x)=run(vnrm2_group64,x)
inline32(x)=run(vnrm2_inline32,x)
inline64(x)=run(vnrm2_inline64,x)
end
