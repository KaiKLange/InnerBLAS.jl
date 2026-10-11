# Follow-up of selected broad-sweep results, with concrete forced-packed closures.
# Every process loads a package image of one partition. Shapes and random inputs
# are identical across revisions. Calls use one Julia thread and one BLAS thread.
using InnerBLAS, Chairmarks, LinearAlgebra, Random, Statistics, TOML, Dates
const IB = InnerBLAS
const ROOT = dirname(dirname(pathof(IB)))
include(joinpath(ROOT, "bench", "common.jl"))
BLAS.set_num_threads(1)
check_measurement_settings()
const MODES = ("default", "workspace", "neon", "openblas", "packed")
const SECONDS = 0.05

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

# Argument-bound closures keep the forced packed algorithm and workspace concrete.
packed_gemm(ta,tb,alpha,A,B,beta,ws,alg) = C -> IB.gemm!(ta,tb,alpha,A,B,beta,C,ws,alg)
packed_syrk(trans,alpha,A,beta,ws,alg) = C -> IB.syrk!('L',trans,alpha,A,beta,C,ws,alg)
packed_herk(trans,alpha,A,beta,ws,alg) = C -> IB.herk!('L',trans,alpha,A,beta,C,ws,alg)
packed_trsm(side,trans,alpha,A,ws,alg) = C -> IB.trsm!(side,'L',trans,'N',alpha,A,C,ws,alg)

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
             packed_gemm(ta, tb, R(0.7), A, B, zero(R), wp, alg.packed))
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
             packed_herk(trans, R(0.7), A, zero(R), wp, alg.packed)) :
            (C -> IB.syrk!('L', trans, R(0.7), A, zero(R), C, alg),
             C -> IB.syrk!('L', trans, R(0.7), A, zero(R), C, ws, alg),
             C -> IB.syrk!('L', trans, R(0.7), A, zero(R), C, neon),
             C -> BLAS.syrk!('L', trans, R(0.7), A, zero(R), C),
             packed_syrk(trans, R(0.7), A, zero(R), wp, alg.packed))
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
             packed_trsm(side, trans, R(0.7), A, wp, pk))
        return f, C0, (alg, alg, neon, nothing, pk)
    end
end

# The three reported cases, their controls, and real NN/TN comparisons.
function cases()
    result = [(ComplexF64,"gemm","CN",96,96,96),
              (ComplexF64,"gemm","CN",32,24,96),
              (ComplexF64,"syrk","C",5,5,96),
              (ComplexF32,"gemm","NN",9,24,96),
              (ComplexF32,"gemm","NN",12,8,96),
              (ComplexF32,"gemm","NN",16,24,96),
              (Float64,"gemm","TT",15,262,3),
              (Float64,"gemm","TT",16,262,3),
              (Float64,"gemm","TT",15,505,3)]
    for T in (Float64,Float32), (m,n,k) in ((96,96,96),(64,64,256),(33,24,96)),
        flags in ("NN","TN")
        push!(result,(T,"gemm",flags,m,n,k))
    end
    return result
end

function main()
    revision, pass, out = ARGS
    image_threads() == 1 || error("expected a package image of one partition")
    allcases = cases()
    order = randperm(Xoshiro(19), length(allcases))
    if revision == "preblocks"
        filter!(i -> allcases[i][1] <: Real && allcases[i][3] in ("NN", "TN"), order)
    end
    parse(Int, pass) == 2 && reverse!(order)
    meta = Dict("revision"=>revision, "pass"=>pass, "julia"=>string(VERSION),
                "settings"=>julia_settings(), "image_threads"=>image_threads(),
                "cpu"=>Sys.CPU_NAME, "os"=>string(Sys.KERNEL), "started"=>string(now(UTC)),
                "blas_threads"=>BLAS.get_num_threads(), "blas"=>string(BLAS.get_config()),
                "power"=>power_mode(), "input_seed"=>17, "order_seed"=>19,
                "seconds_per_measurement"=>SECONDS, "cases"=>length(order), "alpha"=>0.7, "beta"=>0.0,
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
