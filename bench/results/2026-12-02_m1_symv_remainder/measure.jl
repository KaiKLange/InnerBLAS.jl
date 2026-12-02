include(joinpath(pwd(),"bench/results/2026-12-02_m1_rectangular_kernels/cases.jl"))

# Probe the public Float32 SYMV entry with its usual scalar, alias and workspace
# checks. Only the last row block changes. The supported fixtures have a dense
# output and unit-stride columns in A.
struct EndBlock{W} <: IB.Algorithm end
IB.loop_algorithm(::EndBlock) = IB.default_gemv(Float32)
IB.check_algorithm(kernel::Symbol, ::EndBlock, arrays::AbstractArray...) =
    IB.check_algorithm(kernel, IB.default_gemv(Float32), arrays...)

function IB.symv_kernel!(::EndBlock{W}, lay::IB.Layout, uplo::IB.UpLo, herm::Val,
                         alpha::Float32, A::AbstractMatrix{Float32}, x::Vector{Float32},
                         beta::Float32, y::Vector{Float32}, n::Int,
                         ws::Union{IB.Workspace,Nothing}) where W
    @assert uplo isa IB.Lower && stride(A,1)==1 && n < 64
    alg = IB.default_gemv(Float32)
    if n < W || n % W == 0
        return IB.symv_row_blocks!(alg,false,herm,alpha,A,x,beta,y,n)
    end
    first = n-W+1
    a = IB.ColumnAddress(A)
    GC.@preserve A x y begin
        # The last W rows read stored lower columns up to their own diagonal
        # block. The origin may be unaligned with respect to the first row.
        acc = zero(IB.Vec{W,Float32})
        @inbounds for j in 1:first-1
            acc = IB.symv_step(acc,IB.column_load(Val(W),a,first,j),x[j])
        end
        acc = IB.symv_diagonal_steps(Val(W),false,false,a,x,acc,first)
        # Finish before writing any prefix so beta sees the original y even
        # in overlapping lanes. With beta zero, finish skips the load.
        last = IB.finish(alpha,beta,acc,IB.LayoutLoad(IB.UnitStride(),y,first))
        r = 1
        while r+15 <= n
            sums = IB.symv_block_sums(Val(16),Val(1),false,false,a,x,n,r)
            IB.symv_block_store!(sums,alpha,beta,y,r)
            r += 16
        end
        if W==8 && r+7<=n
            sums = IB.symv_block_sums(Val(8),Val(1),false,false,a,x,n,r)
            IB.symv_block_store!(sums,alpha,beta,y,r)
        end
        IB.yput!(IB.UnitStride(),y,first,last)
    end
    return nothing
end

function exercise(seed)
    BLAS.set_num_threads(1)
    check_measurement_settings()
    @assert Threads.nthreads()==BLAS.get_num_threads()==1
    source=measurement_source_state()
    @assert !source.dirty && image_target()==Sys.CPU_NAME=="apple-m1"
    @assert realpath(dirname(dirname(pathof(IB))))==realpath(pwd())
    alg=IB.default_gemv(Float32)
    @assert alg isa IB.Vectorized{16}
    arms=(FocusVariant("fast",IB.Fast(),true),FocusVariant("rows",alg,true),
          FocusVariant("fused",IB.fused_symv(alg,Float32),true),
          FocusVariant("end8",EndBlock{8}(),true),FocusVariant("end16",EndBlock{16}(),true))
    cases=[(;case=Case(SymvKernel(false,'L'),Float32,n,n;alpha=0.7,beta),layout)
           for n in (24,25,27,28,29,30,31,32,33,35,39) for beta in (0.0,-0.3)
           for layout in ("dense","aligned","shifted")]
    rows=Dict{String,Any}[]
    expected=Dict()
    for (i,s) in enumerate(cases), (j,b) in enumerate(arms)
        # Same A and x for all layouts and beta values of an order.
        make=()->operands(b,s,cld(i,6),seed)
        t=time_rounds(b,s.case,make,1;rounds=2)
        check=check_results(b,s.case,make(),t.results)
        @assert check.passed && 0<=check.ratio<=1 && !t.allocated
        expected[i,j]=t.results
        j in (2,4,5) && @assert reinterpret(UInt32,only(t.results))==reinterpret(UInt32,only(expected[i,1]))
        push!(rows,merge(case_fields(s.case),check_fields(check),Dict("index"=>i,"layout"=>s.layout,
            "arm"=>b.name,"batch"=>t.batch,"allocated"=>t.allocated,"times"=>Float64[])))
    end
    image=Base.ocachefile_from_cachefile(Base.pkgorigins[Base.PkgId(IB)].cachepath)
    buffers=calibration_buffers(;callers=1)
    cal()=calibrate(;callers=[1],buffers)
    cal()
    GC.gc()
    before=cal()
    rng=Xoshiro(seed)
    orders=[collect(eachindex(arms)) for _ in cases]
    for pass in 1:8
        for i in shuffle(rng,collect(eachindex(cases)))
            s=cases[i]
            isodd(pass) ? shuffle!(rng,orders[i]) : reverse!(orders[i])
            for j in orders[i]
                b=arms[j]
                t=time_rounds(b,s.case,()->operands(b,s,cld(i,6),seed),1;rounds=7)
                row=rows[(i-1)*length(arms)+j]
                @assert !t.allocated && t.batch==row["batch"] && isequal(t.results,expected[i,j])
                push!(row["times"],t.slowest_median)
            end
        end
    end
    GC.gc()
    after=cal()
    @assert git_state()==source
    return Dict("seed"=>seed,"revision"=>source.commit,"julia"=>string(VERSION),
                "target"=>image_target(),"image_sha256"=>file_hash(image),
                "script_sha256"=>file_hash(@__FILE__),"before"=>before,"after"=>after,
                "calibration_drift"=>calibration_drift(before,after),"rows"=>rows)
end

if abspath(PROGRAM_FILE)==@__FILE__()
    record=exercise(parse(Int,ARGS[1]))
    open(io->TOML.print(io,record),ARGS[2],"w")
end
