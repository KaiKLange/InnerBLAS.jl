# Use the same kernels and matrix fixtures as the first-image comparison.
include(joinpath(pwd(), "bench/results/2026-12-02_m1_symv_remainder/measure.jl"))

function compare(seed, orders)
    BLAS.set_num_threads(1)
    check_measurement_settings()
    callers = Threads.nthreads()
    @assert callers in (1, 2) && BLAS.get_num_threads() == 1
    @assert image_target() == Sys.CPU_NAME == "apple-m1" && image_threads() == 1
    @assert IB.PRECOMPILE_TYPES == (Float32, Float64, ComplexF32, ComplexF64)
    @assert realpath(dirname(dirname(pathof(IB)))) == realpath(pwd())
    source = measurement_source_state()
    @assert !source.dirty
    cache = Base.pkgorigins[Base.PkgId(IB)].cachepath
    image = Base.ocachefile_from_cachefile(cache)
    @assert startswith(realpath(image), realpath(first(DEPOT_PATH)) * "/")
    digest = file_hash(image)
    @assert digest != "4177b72830dcbe32d63ac0f0960db9c0b35c8f22dd31720f7db6a6215d38a36f"
    stock = IB.default_gemv(Float32)
    @assert stock isa IB.Vectorized{16}
    fused = IB.fused_symv(stock, Float32)
    arms = (FocusVariant("fast", IB.Fast(), true), FocusVariant("end16", EndBlock{16}(), true),
            FocusVariant("fused", fused, true), FocusVariant("repeat", fused, true))
    cases = [(; case=Case(SymvKernel(false,'L'), Float32,n,n; alpha=0.7,beta), layout)
             for n in orders for beta in (0.0, -0.3) for layout in ("dense", "aligned", "shifted")]
    # Orders 29 through 33 occupied input indices 5 through 9 on image one.
    fixture(b, s) = operands(b, s, s.case.n - 24, seed)
    rows = Dict{String,Any}[]
    expected = Dict()
    for (i,s) in enumerate(cases), (j,b) in enumerate(arms)
        t = time_rounds(b,s.case,()->fixture(b,s),callers; rounds=2)
        o = fixture(b,s)
        check = check_results(b,s.case,o,t.results)
        @assert check.passed && 0 <= check.ratio <= 1 && check.results == callers && !t.allocated
        expected[i,j] = t.results
        if j in (2,4)
            baseline = expected[i,j-1]
            @assert all(reinterpret(UInt32,x) == reinterpret(UInt32,y) for (x,y) in zip(t.results,baseline))
        end
        push!(rows, merge(case_fields(s.case), check_fields(check),
              Dict("layout"=>s.layout, "arm"=>b.name, "lda"=>stride(o.A,2),
                   "input_index"=>s.case.n-24, "batch"=>t.batch, "allocated"=>t.allocated,
                   "times"=>Float64[])))
    end
    buffers = calibration_buffers(; callers)
    cal() = calibrate(; callers=[callers], buffers)
    cal()
    GC.gc()
    before = [cal() for _ in 1:3]
    rng = Xoshiro(seed)
    arm_order = [collect(eachindex(arms)) for _ in cases]
    for pass in 1:8
        for i in shuffle(rng,collect(eachindex(cases)))
            s = cases[i]
            isodd(pass) ? shuffle!(rng,arm_order[i]) : reverse!(arm_order[i])
            for j in arm_order[i]
                b = arms[j]
                t = time_rounds(b,s.case,()->fixture(b,s),callers; rounds=7)
                row = rows[(i-1)*length(arms)+j]
                @assert !t.allocated && t.batch == row["batch"] && isequal(t.results,expected[i,j])
                push!(row["times"],t.slowest_median)
            end
        end
    end
    GC.gc()
    after = [cal() for _ in 1:3]
    @assert git_state() == source
    return Dict("callers"=>callers, "seed"=>seed, "orders"=>orders, "julia"=>string(VERSION),
                "revision"=>source.commit, "target"=>image_target(), "image_threads"=>image_threads(),
                "image_sha256"=>digest, "script_sha256"=>file_hash(@__FILE__),
                "before"=>before, "after"=>after, "rows"=>rows)
end

seed, orders, path = ARGS
record = compare(parse(Int,seed), parse.(Int,split(orders,',')))
open(io->TOML.print(io,record),path,"w")
