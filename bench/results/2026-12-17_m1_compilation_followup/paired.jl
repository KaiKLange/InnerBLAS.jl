# Compare explicit Split on identical buffers in one process. Materialize the
# old methods under private names. Both paths use the loaded arithmetic.
# Pass --public before the output prefix to include the character wrappers.
using InnerBLAS, LinearAlgebra, Random, SHA, TOML
const IB = InnerBLAS
module Cal
include(joinpath(pwd(), "bench", "harness.jl"))
end
BLAS.set_num_threads(1)
Cal.check_measurement_settings()
const public_call = length(ARGS) == 2 && first(ARGS) == "--public"
public_call && popfirst!(ARGS)
const prefix = only(ARGS)

function old_method(file, name)
    path = "16c97dd7:src/level3/congruence/" * file * ".jl"
    s = read(`git show $path`, String)
    # For sycong! and hecong! the last definition takes an explicit algorithm.
    i = first(findlast("function " * name * "(", s))
    return first(split(s[i:end], "\nend\n")) * "\nend\n"
end
old = old_method("driver", "congruence_kernel!") * old_method("entry", "congruence_update!")
@assert occursin("alg isa Split ? :split", old)
Base.include_string(IB, replace(old, "congruence_update!"=>"symbol_update!",
                               "congruence_kernel!"=>"symbol_driver!"), "symbol_driver.jl")
if public_call
    for name in ("sycong!", "hecong!")
        wrapper = old_method("entry", name)
        @assert occursin("alg::Algorithm", wrapper)
        Base.include_string(IB, replace(wrapper, "function $name"=>"function symbol_$name",
                                       "congruence_update!"=>"symbol_update!"), "symbol_entry.jl")
    end
end

function fixture(T, n, herm, trans)
    rng = Xoshiro(20261217 + n)
    A, U = randn(rng, T, n, n), randn(rng, T, n, n)
    C = zeros(T, n, n)
    alg = IB.Split(IB.Fast())
    ws = zeros(UInt8, IB.sycong_workspace_size(T, trans, n, n, alg))
    a, b = real(T)(0.75), zero(real(T))
    H = herm ? Hermitian(A, :U) : Symmetric(A, :U)
    V = herm ? adjoint(U) : transpose(U)
    ref = trans == 'N' ? a * U * H * V : a * V * H * U
    if public_call
        args = ('L', trans, 'U', a, A, U, b, C, ws, alg)
        return checked(args, C, ref, herm ? IB.symbol_hecong! : IB.symbol_sycong!,
                       herm ? IB.hecong! : IB.sycong!)
    end
    k = herm ? :hecong! : :sycong!
    args = (k, Val(herm), IB.Lower(), trans, IB.Upper(), a, A, U, b, C, ws, alg)
    return checked(args, C, ref, IB.symbol_update!, IB.congruence_update!)
end

function checked(args, C, ref, original::F, current::G) where {F,G}
    before = () -> original(args...)
    after = () -> current(args...)
    before()
    expected = copy(C)
    fill!(C, zero(eltype(C)))
    after()
    @assert reinterpret(UInt8, vec(C)) == reinterpret(UInt8, vec(expected))
    err = norm(LowerTriangular(C - ref)) / norm(LowerTriangular(ref))
    @assert err <= 12size(C, 1) * eps(real(eltype(C)))
    @assert (@allocated before()) == (@allocated after()) == 0
    return (; before, after, err, bits=bytes2hex(sha256(reinterpret(UInt8, vec(C)))))
end

function sample(run::F, n) where {F}
    start = time_ns()
    for _ in 1:n
        run()
    end
    return (time_ns() - start) / n
end

function measure()
    cases = [(T,n,h,op) for T in (Float64,ComplexF64) for n in (2,16,37,97)
             for h in (false,true) for op in ('N', h ? 'C' : 'T')]
    fs = [fixture(case...) for case in cases]
    buffers = Cal.calibration_buffers(;callers=1)
    Cal.calibrate(;buffers)
    reps = [clamp(ceil(Int, 300000 / min(sample(x.before, 5), sample(x.after, 5))),1,4096)
            for x in fs]
    rng = Xoshiro(417)
    cache = Base.pkgorigins[Base.PkgId(IB)].cachepath
    hash = bytes2hex(open(sha256, Base.ocachefile_from_cachefile(cache)))
    for attempt in 1:3
        old_ns = [Float64[] for _ in fs]
        new_ns = [Float64[] for _ in fs]
        GC.gc()
        before = Cal.calibrate(;buffers)
        for round in 1:16, i in randperm(rng, length(cases))
            x = fs[i]
            if isodd(round + i)
                push!(old_ns[i], sample(x.before, reps[i]))
                push!(new_ns[i], sample(x.after, reps[i]))
            else
                push!(new_ns[i], sample(x.after, reps[i]))
                push!(old_ns[i], sample(x.before, reps[i]))
            end
        end
        after = Cal.calibrate(;buffers)
        drift = Cal.calibration_drift(before,after)
        rows = [Dict("case"=>join(cases[i],"/"), "bits"=>x.bits, "error"=>x.err,
                     "old"=>old_ns[i], "new"=>new_ns[i]) for (i,x) in enumerate(fs)]
        file = prefix * "-$attempt.toml"
        @assert !isfile(file)
        open(file,"w") do io
            TOML.print(io,Dict("image"=>hash,"public"=>public_call,"before"=>before,"after"=>after,
                               "drift"=>drift,"rows"=>rows))
        end
        @show attempt drift
        drift <= 0.05 && break
    end
end
measure()
