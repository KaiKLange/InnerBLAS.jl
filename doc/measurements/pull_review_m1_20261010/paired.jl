# Interleaved same-process check: all three copies compile from source, so none
# receives a package-image advantage. Run only after the image-based sweep.
using Chairmarks, LinearAlgebra, Random, Statistics, TOML, SHA, Dates
BLAS.set_num_threads(1)
const SECONDS = 0.03
blas_callable(ta,tb,alpha,A,B,beta) = C -> BLAS.gemm!(ta,tb,alpha,A,B,beta,C)
module Preblocks end
module Before end
module After end
for (host, name) in ((Preblocks,"preblocks"),(Before,"before"),(After,"after"))
    Base.include(host, joinpath(ARGS[1], name, "src", "InnerBLAS.jl"))
    Core.eval(host, quote
        make(ta,tb,alpha,A,B,beta,alg) = C -> InnerBLAS.gemm!(ta,tb,alpha,A,B,beta,C,alg)
        make_ws(ta,tb,alpha,A,B,beta,alg,ws) = C -> InnerBLAS.gemm!(ta,tb,alpha,A,B,beta,C,ws,alg)
    end)
end
function timing(f, original)
    output = copy(original)
    f(output)
    pilot = minimum((@elapsed f(copyto!(output, original))) for _ in 1:3)
    batch = clamp(ceil(Int, 2e-6 / max(pilot, 1e-9)), 1, 64)
    copies = [copy(original) for _ in 1:batch]
    setup = () -> (foreach(c -> copyto!(c, original), copies); copies)
    run = cs -> (for c in cs; Base.donotdelete(f(c)); end)
    bm = Chairmarks.benchmark(nothing, setup, run, nothing; seconds=SECONDS, evals=1)
    return minimum(s.time for s in bm.samples) / batch,
           median(s.time for s in bm.samples) / batch,
           any(s -> s.allocs > 0 || s.bytes > 0, bm.samples), length(bm.samples), batch
end


function main()
    specs = [(ComplexF64,"CN",96,96,96,:default),
             (ComplexF32,"NN",9,24,96,:neon),
             (Float64,"TT",15,262,3,:workspace)]
    for T in (Float64,Float32), (m,n,k) in ((96,96,96),(64,64,256)), flags in ("NN","TN")
        push!(specs,(T,flags,m,n,k,:unpacked))
    end
    prepared = []
    for (index,(T,flags,m,n,k,mode)) in enumerate(specs)
        rng = Xoshiro(1700+index)
        ta,tb=flags
        A=randn(rng,T,ta=='N' ? (m,k) : (k,m))
        B=randn(rng,T,tb=='N' ? (k,n) : (n,k))
        C=fill(T(NaN),m,n)
        alpha = mode==:unpacked ? one(real(T)) : real(T)(0.7)
        fs=[]; labels=String[]; algs=String[]
        for (host,label) in ((Preblocks,"preblocks"),(Before,"before"),(After,"after"))
            M=host.InnerBLAS
            d=M.default_gemm(T)
            alg=mode==:neon ? M.gemm_profile(T,:neon).unpacked : mode==:workspace ? d : d.unpacked
            if mode==:workspace
                ws=zeros(UInt8,M.gemm_workspace_size(T,m,n,k,alg))
                f=host.make_ws(ta,tb,alpha,A,B,zero(real(T)),alg,ws)
            else
                f=host.make(ta,tb,alpha,A,B,zero(real(T)),alg)
            end
            push!(fs,f);push!(labels,label);push!(algs,repr(alg))
        end
        if mode==:workspace
            alg=After.InnerBLAS.default_gemm(T).packed
            ws=zeros(UInt8,After.InnerBLAS.gemm_workspace_size(T,m,n,k,alg))
            push!(fs,After.make_ws(ta,tb,alpha,A,B,zero(real(T)),alg,ws))
            push!(labels,"after_packed");push!(algs,repr(alg))
        end
        push!(fs,blas_callable(ta,tb,T(alpha),A,B,zero(T)))
        push!(labels,"openblas");push!(algs,"OpenBLAS")
        outputs=map(f->f(copy(C)),fs)
        @assert all(v->isapprox(v,outputs[end];rtol=64max(m,n,k)*eps(real(T)),atol=64max(m,n,k)*eps(real(T))),outputs)
        @assert all(v->isequal(v,outputs[1]),outputs[1:end-1])
        # Warm every timed wrapper before starting any recorded rounds.
        for f in fs; timing(f,C); end
        push!(prepared,(specs[index],alpha,C,fs,labels,algs))
    end
    open(ARGS[2],"w") do io
        println(io,"T\tflags\tm\tn\tk\tmode\talpha\timplementation\tround\tseconds_min\tallocated\tsamples\tbatch\talgorithm")
        for round in 1:6
            order=isodd(round) ? eachindex(prepared) : reverse(eachindex(prepared))
            for i in order
                (T,flags,m,n,k,mode),alpha,C,fs,labels,algs=prepared[i]
                js=isodd(round) ? eachindex(fs) : reverse(eachindex(fs))
                for j in js
                    lo,med,allocated,ns,batch=timing(fs[j],C)
                    @assert !allocated (T,flags,m,n,k,labels[j])
                    println(io,join((T,flags,m,n,k,mode,alpha,labels[j],round,lo,allocated,ns,batch,algs[j]),'\t'))
                end
            end
            flush(io)
            println("Completed paired round ",round);flush(stdout)
        end
    end
    open(replace(ARGS[2],".tsv"=>".toml"),"w") do io
        TOML.print(io,Dict("julia"=>string(VERSION),"cpu"=>Sys.CPU_NAME,
                          "finished_utc"=>string(now(UTC)),"julia_threads"=>Threads.nthreads(),
                          "blas_threads"=>BLAS.get_num_threads(),"blas"=>string(BLAS.get_config()),
                          "source_sha256"=>bytes2hex(sha256(read(@__FILE__))),
                          "code_mode"=>"all three modules compiled from source in one process",
                          "rounds"=>6,"seconds"=>SECONDS,"seed_base"=>1700))
    end
end
main()
