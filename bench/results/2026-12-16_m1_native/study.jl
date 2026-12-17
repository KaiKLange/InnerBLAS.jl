using LinearAlgebra, Random, TOML
import InnerBLAS as IB
module H
include(joinpath(pwd(), "bench", "harness.jl"))
end
const source = H.measurement_source_state()
const callers = Threads.nthreads()
const key = :InnerBLAS_task_workspace

function validate(run::F, dest, expected, order) where F
    run()
    bytes = @allocated run()
    @assert bytes == 0
    ratio = norm(dest - expected) / (8order * eps(real(eltype(dest))) * norm(expected))
    @assert 0 <= ratio <= 1
    return Float64(ratio)
end

@noinline function batch(run::F, reps) where F
    start = time_ns()
    for _ in 1:reps
        Base.donotdelete(run())
    end
    return (time_ns() - start) / reps
end

function product(f::F, side, A::AbstractMatrix{T}, B, C) where {F,T}
    n = size(A, 1)
    dims = (side, size(C)...)
    a, b = one(real(T)), zero(real(T))
    fast = IB.Fast()
    S = f === IB.symm! ? Symmetric(Matrix(A), :L) : Hermitian(Matrix(A), :L)
    expected = side == 'L' ? S * Matrix(B) : Matrix(B) * S
    direct = () -> IB.symm_checked!(nameof(f), Val(f === IB.hemm!), side == 'L',
                                    IB.Lower(), a, A, B, b, C, nothing, fast)
    borrow = () -> IB.with_task_workspace(f, fast, T, dims, side, 'L', a, A, B, b, C)
    errors = [validate(run, C, expected, n) for run in (direct, borrow)]
    # Remove the buffer outside the timer. The next call creates and grows it.
    function growth()
        delete!(task_local_storage(), key)
        return batch(borrow, 1)
    end
    growth()
    delete!(task_local_storage(), key)
    bytes = @allocated borrow()
    @assert bytes > 0
    reps = clamp(ceil(Int, 80000 / batch(direct, 8)), 3, 1024)
    times = zeros(4, 12)
    for i in axes(times, 2)
        if isodd(i)
            times[1,i] = batch(direct, reps)
            times[2,i] = batch(borrow, reps)
        else
            times[2,i] = batch(borrow, reps)
            times[1,i] = batch(direct, reps)
        end
        times[3,i] = growth()
        times[4,i] = batch(direct, reps)
    end
    return Dict("ratio"=>maximum(errors), "bytes"=>bytes, "reps"=>reps,
                "times"=>collect.(eachrow(times)))
end

function products(seed, warm)
    rng = Xoshiro(seed)
    rows = Dict[]
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        for f in (T <: Real ? (IB.symm!,) : (IB.symm!, IB.hemm!)), step in (1, 2)
            shapes = [(s,k,w) for s in "LR" for k in (12,16,20,24,32,48,64)
                      for w in (max(2,k÷8),k÷4,3k÷8,k÷2,3k÷4,k,5k÷4,2k)]
            for (side,k,w) in shuffle!(rng, shapes)
                m,n = side == 'L' ? (k,w) : (w,k)
                mat(i,j) = step == 1 ? randn(rng,T,i,j) :
                    view(randn(rng,T,2i,2j),1:2:2i,1:2:2j)
                row = product(f, side, mat(k,k), mat(m,n), mat(m,n))
                row["case"] = join((T,nameof(f),side,k,w,step), "/")
                push!(rows, row)
                warm && break
            end
        end
    end
    return rows
end

function study(work, seed, path)
    BLAS.set_num_threads(1)
    H.check_measurement_settings()
    @assert !source.dirty && Sys.CPU_NAME == "apple-m1" && BLAS.get_num_threads() == 1
    @assert realpath(dirname(dirname(pathof(IB)))) == realpath(pwd())
    @assert H.image_target() == "apple-m1" && H.image_threads() == 1
    @assert IB.PRECOMPILE_TYPES == (Float32, Float64, ComplexF32, ComplexF64)
    cache = Base.pkgorigins[Base.PkgId(IB)].cachepath
    image = Base.ocachefile_from_cachefile(cache)
    @assert startswith(realpath(image), realpath(first(DEPOT_PATH)) * "/")
    digest = H.file_hash(image)
    work(seed, true)
    println("Warm checks passed")
    flush(stdout)
    GC.gc()
    rows = work(seed, false)
    before = after = []
    @assert source == H.git_state()
    record = Dict("callers"=>callers, "seed"=>seed, "revision"=>source.commit,
                  "julia"=>string(VERSION), "target"=>Sys.CPU_NAME, "image"=>H.image_target(),
                  "digest"=>digest, "settings"=>H.julia_settings(), "before"=>before, "after"=>after,
                  "script"=>H.file_hash(PROGRAM_FILE), "common"=>H.file_hash(@__FILE__),
                  "rows"=>rows)
    open(io -> TOML.print(io, record), path, "w")
end

if abspath(PROGRAM_FILE) == @__FILE__
    study(products, parse(Int, ARGS[1]), ARGS[2])
end
