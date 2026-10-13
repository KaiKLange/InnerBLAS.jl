# Julia 1.13 diagnostic: timing fields are internal and cover retained instances only.
using InnerBLAS, LinearAlgebra
const IB = InnerBLAS
BLAS.set_num_threads(1)
# Retained code for global function instances, not a complete module census.
function instances()
    result = IdDict{Core.CodeInstance,Symbol}()
    for mod in (InnerBLAS, Base), name in names(mod; all=true)
        isdefined(mod, name) || continue
        f = getfield(mod, name)
        f isa Function || continue
        for method in methods(f)
            method.module in (InnerBLAS, Base) || continue
            for mi in Base.specializations(method)
                mi isa Core.MethodInstance || continue
                isdefined(mi, :cache) || continue
                ci = mi.cache
                while ci isa Core.CodeInstance
                    result[ci] = method.name
                    isdefined(ci, :next) || break
                    ci = ci.next
                end
            end
        end
    end
    return result
end
# Snapshot and reporting compile before the measured operation.
seconds(x::UInt16) = Float64(reinterpret(Float16, x))
seconds(x::AbstractFloat) = Float64(x)
function report(before, after)
    sums = Dict{Symbol,Tuple{Int,Float64,Float64}}()
    for (ci, name) in after
        haskey(before, ci) && continue
        n, infer, llvm = get(sums, name, (0, 0.0, 0.0))
        sums[name] = (n + 1, infer + seconds(ci.time_infer_self),
                     llvm + seconds(ci.time_compile))
    end
    for (name, row) in sort!(collect(sums); by=p -> -p.second[2])
        println(name, '\t', join(row, '\t'))
    end
end
report(instances(), instances())
T = getfield(Base, Symbol(ARGS[1]))
alg = IB.gemm_profile(T, :avx512).unpacked
A = fill(T(0.125), 65, 65)
C = similar(A)
# A zero beta avoids reading uninitialized C.
form = length(ARGS) == 1 ? "TT" : ARGS[2]
a = form[1] == 'T' ? transpose(A) : A
b = form[2] == 'T' ? transpose(A) : A
before = instances()
timing = @timed IB.gemm!(T(0.75), a, b, zero(T), C, alg)
after = instances()
println("first\t", T, '\t', form, '\t', timing.time, '\t', timing.compile_time, '\t', timing.bytes)
report(before, after)
