# Focused paired regression measurements. Run through run.sh from this directory.
# Every process loads a package image of one partition. Shapes and random inputs
# are identical across revisions. Calls use one Julia thread and one BLAS thread.
using InnerBLAS, Chairmarks, LinearAlgebra, Random, Statistics, TOML, Dates
const IB = InnerBLAS
const ROOT = dirname(dirname(pathof(IB)))
include(joinpath(ROOT, "bench", "common.jl"))
BLAS.set_num_threads(1)
check_measurement_settings()
const MODES = ("default", "workspace", "neon", "openblas", "packed")
const SECONDS = 0.012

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

function functions_for(::Type{T}, kernel, flags, m, n, k, rng) where {T}
    R = real(T)
    if kernel == "gemm"
        ta, tb = flags
        A = randn(rng, T, ta == 'N' ? (m, k) : (k, m))
        B = randn(rng, T, tb == 'N' ? (k, n) : (n, k))
        C0 = fill(T(NaN), m, n)
        alg = IB.default_algorithm(IB.gemm!, A, B, C0)
        neon = IB.gemm_profile(T, :neon).bysize
        ws = zeros(UInt8, IB.gemm_workspace_size(T, m, n, k, alg))
        wp = zeros(UInt8, IB.gemm_workspace_size(T, m, n, k, alg.packed))
        f = (C -> IB.gemm!(ta, tb, R(0.7), A, B, zero(R), C, alg),
             C -> IB.gemm!(ta, tb, R(0.7), A, B, zero(R), C, ws, alg),
             C -> IB.gemm!(ta, tb, R(0.7), A, B, zero(R), C, neon),
             C -> BLAS.gemm!(ta, tb, T(0.7), A, B, zero(T), C),
             C -> IB.gemm!(ta, tb, R(0.7), A, B, zero(R), C, wp, alg.packed))
        return f, C0, (alg, alg, neon, nothing, alg.packed)
    elseif kernel == "syrk"
        trans = only(flags)
        A = randn(rng, T, trans == 'N' ? (m, k) : (k, m))
        C0 = zeros(T, m, m)
        alg = IB.default_algorithm(IB.syrk!, A, C0)
        neon = IB.gemm_profile(T, :neon).bysize
        ws = zeros(UInt8, IB.syrk_workspace_size(T, m, k, alg))
        wp = zeros(UInt8, IB.syrk_workspace_size(T, m, k, alg.packed))
        f = T <: Complex ?
            (C -> IB.herk!('L', trans, R(0.7), A, zero(R), C, alg),
             C -> IB.herk!('L', trans, R(0.7), A, zero(R), C, ws, alg),
             C -> IB.herk!('L', trans, R(0.7), A, zero(R), C, neon),
             C -> BLAS.herk!('L', trans, R(0.7), A, zero(R), C),
             C -> IB.herk!('L', trans, R(0.7), A, zero(R), C, wp, alg.packed)) :
            (C -> IB.syrk!('L', trans, R(0.7), A, zero(R), C, alg),
             C -> IB.syrk!('L', trans, R(0.7), A, zero(R), C, ws, alg),
             C -> IB.syrk!('L', trans, R(0.7), A, zero(R), C, neon),
             C -> BLAS.syrk!('L', trans, R(0.7), A, zero(R), C),
             C -> IB.syrk!('L', trans, R(0.7), A, zero(R), C, wp, alg.packed))
        return f, C0, (alg, alg, neon, nothing, alg.packed)
    else
        side, trans = flags
        order = side == 'L' ? m : n
        A = Matrix(LowerTriangular(randn(rng, T, order, order) ./ max(order, 1)))
        for i in 1:order; A[i, i] = R(2); end
        C0 = randn(rng, T, m, n)
        alg = IB.default_algorithm(IB.trsm!, A, C0)
        neon = IB.gemm_profile(T, :neon).trsm
        ws = zeros(UInt8, IB.trsm_workspace_size(T, side, m, n, alg))
        pk = IB.Sided(alg.left.packed, alg.right.packed)
        wp = zeros(UInt8, IB.trsm_workspace_size(T, side, m, n, pk))
        f = (C -> IB.trsm!(side, 'L', trans, 'N', R(0.7), A, C, alg),
             C -> IB.trsm!(side, 'L', trans, 'N', R(0.7), A, C, ws, alg),
             C -> IB.trsm!(side, 'L', trans, 'N', R(0.7), A, C, neon),
             C -> BLAS.trsm!(side, 'L', trans, 'N', T(0.7), A, C),
             C -> IB.trsm!(side, 'L', trans, 'N', R(0.7), A, C, wp, pk))
        return f, C0, (alg, alg, neon, nothing, pk)
    end
end

function cases()
    rows = []
    for T in (Float64, ComplexF64, Float32, ComplexF32)
        tr = T <: Complex ? 'C' : 'T'
        for (m,n,k) in ((7,24,96), (8,24,96), (9,24,96), (15,24,96),
                        (16,24,96), (17,24,96), (31,24,96), (32,24,96),
                        (33,24,96), (96,96,96), (64,64,256), (256,256,64),
                        (12,8,96), (24,16,300), (5,3,17)),
            flags in ("NN", string(tr,'N'), string(tr,tr))
            push!(rows, (T,"gemm",flags,m,n,k))
        end
        for (n,k) in ((5,16), (5,96), (8,96), (9,96), (24,96), (32,300)),
            flags in ("N", string(tr))
            push!(rows, (T,"syrk",flags,n,n,k))
        end
        for (m,n) in ((32,5), (32,6), (32,7), (96,96)), flags in ("LN", "RN")
            push!(rows, (T,"trsm",flags,m,n,flags[1] == 'L' ? m : n))
        end
    end
    for (flags,m,n,k) in (("TN",7,114,9), ("TN",7,191,54), ("TN",7,35,330),
                          ("TT",15,262,3), ("TT",15,505,3), ("TT",11,37,63))
        push!(rows, (Float64,"gemm",flags,m,n,k))
    end
    push!(rows, (Float32,"gemm","TN",46,1,128))
    push!(rows, (Float32,"syrk","T",9,9,570))
    return rows
end

function main()
    revision, pass, out = ARGS
    image_threads() == 1 || error("expected a package image of one partition")
    allcases = cases()
    order = randperm(Xoshiro(19), length(allcases))
    parse(Int, pass) == 2 && reverse!(order)
    meta = Dict("revision"=>revision, "pass"=>pass, "julia"=>string(VERSION),
                "settings"=>julia_settings(), "image_threads"=>image_threads(),
                "cpu"=>Sys.CPU_NAME, "os"=>string(Sys.KERNEL), "started"=>string(now(UTC)),
                "blas_threads"=>BLAS.get_num_threads(), "blas"=>string(BLAS.get_config()),
                "power"=>power_mode(), "input_seed"=>17, "order_seed"=>19,
                "seconds_per_measurement"=>SECONDS, "cases"=>length(allcases),
                "benchmark_sha256"=>file_hash(@__FILE__),
                "manifest_sha256"=>file_hash(joinpath(ROOT,"bench","Manifest.toml")))
    algorithms = Dict{String,String}()
    open(out, "w") do io
        println(io,"case\tT\tkernel\tflags\tm\tn\tk\tmode\tround\tseconds_min\tseconds_median\tallocated\tsamples\tbatch\tcheck_passed\tbits_default")
        for index in order
            T, kernel, flags, m, n, k = allcases[index]
            fs, C0, algs = functions_for(T,kernel,flags,m,n,k,Xoshiro(17+index))
            values = map(f -> f(copy(C0)), fs)
            reference = values[4]
            checks = map(v -> isapprox(v,reference;rtol=64max(m,n,k)*eps(real(T)),
                                      atol=64max(m,n,k)*eps(real(T))), values)
            bits = map(v -> all(isequal.(v,values[1])), values)
            all(checks) || error("BLAS comparison failed for $(allcases[index])")
            all(bits[j] for j in (1,2,3,5)) || error("InnerBLAS variants disagree for $(allcases[index])")
            for j in (1,2,3,5); algorithms["$T/$kernel/$(MODES[j])"] = repr(algs[j]); end
            for round in 1:2
                modes = isodd(round + parse(Int,pass)) ? (1:5) : (5:-1:1)
                for j in modes
                    lo, med, allocated, ns, batch = timing(fs[j], C0)
                    println(io, join((index,T,kernel,flags,m,n,k,MODES[j],round,lo,med,
                                      allocated,ns,batch,checks[j],bits[j]),'\t'))
                end
            end
            flush(io)
            println("case ",index,"/",length(allcases)," ",T," ",kernel," ",flags," ",(m,n,k))
            flush(stdout)
        end
    end
    meta["finished"] = string(now(UTC))
    meta["algorithms"] = algorithms
    open(replace(out,".tsv"=>".toml"),"w") do io; TOML.print(io,meta); end
end
main()
