using InnerBLAS, LinearAlgebra, Random
const IB = InnerBLAS
BLAS.set_num_threads(1)
Core.eval(IB, Meta.parseall(read(joinpath(@__DIR__, "baseline_driver.jl"), String)))
function batch(f)
    elapsed = @elapsed for _ in 1:500
        f()
    end
    return elapsed / 500
end
function compare(::Type{T}) where {T}
    rng = MersenneTwister(913)
    A = randn(rng, T, 17, 17) + 30I
    B0 = randn(rng, T, 17, 9)
    B = copy(B0)
    alg = IB.Unpacked{32 ÷ sizeof(real(T)),1,6,1,4}()
    flags = IB.TrsmFlags(true, false, false)
    lay = IB.layout(A, B)
    alpha = real(T)(0.75)
    before() = (copyto!(B, B0); IB.measurement_baseline_trsm!(alg, lay, flags,
                  IB.NoTrans(), alpha, A, B, 17, 9))
    after() = (copyto!(B, B0); IB.trsm_kernel!(alg, lay, flags,
                 IB.NoTrans(), alpha, A, B, 17, 9))
    before(); expected = copy(B); after()
    @assert reinterpret(UInt8, vec(B)) == reinterpret(UInt8, vec(expected))
    @assert @allocated(before()) == 0
    @assert @allocated(after()) == 0
    batch(before); batch(after)
    old, new = Float64[], Float64[]
    for r in 1:30
        if isodd(r)
            a, b = batch(before), batch(after)
        else
            b, a = batch(after), batch(before)
        end
        push!(old, a); push!(new, b)
        println("pair\t", T, '\t', r, '\t', a, '\t', b)
    end
    println("median_ratio\t", T, '\t', sort(new ./ old)[15])
end
compare(Float64)
compare(ComplexF64)
