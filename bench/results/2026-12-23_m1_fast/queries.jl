include("common.jl")
# Pass the dimensions through a non-inlined call and consume each result.
# The adjacent row counts also check both sides of a cutoff.
@noinline function query(f::F, ::Type{T}, m, n) where {F,T}
    f === IB.trsm_workspace_size && return f(T, 'L', m, n)
    return f(T, m, n)
end
function batch(f::F, ::Type{T}, m, n) where {F,T}
    s = 0
    for i in 1:20000
        x = query(f, T, m + (i & 1), n)
        Base.donotdelete(x)
        s += x
    end
    return s
end
function measure(f::F, ::Type{T}, m, n) where {F,T}
    expect = sum(query(f, T, i, n) for i in m:(m+1))
    @assert batch(f, T, m, n) == 10000expect
    bytes = @allocated batch(f, T, m, n)
    @assert bytes == 0
    times = Float64[]
    for i in 1:21
        t = time_ns()
        batch(f, T, m, n)
        push!(times, (time_ns() - t)/20000)
    end
    println(join(("$f/$T/$m/$n", middle(times), expect, bytes), ","))
end
println("query,ns,bytes_for_two_sizes,allocated")
for T in (Float64, ComplexF32, Float32, ComplexF64),
    f in (IB.trsm_workspace_size, IB.potrs_workspace_size, IB.getrs_workspace_size),
    (m, n) in ((4, 1), (16, 8), (31, 32), (64, 128), (512, 64))
    measure(f, T, m, n)
end
