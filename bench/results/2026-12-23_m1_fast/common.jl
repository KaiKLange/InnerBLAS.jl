using InnerBLAS, LinearAlgebra, Random
const IB = InnerBLAS
BLAS.set_num_threads(1)
println("# Julia ", VERSION, ", ", Sys.CPU_NAME, ", ", Threads.nthreads(), " Julia threads, 1 caller")
middle(x) = sort(x)[cld(length(x), 2)]

# Alternate the order on the same input and output addresses. Restore the
# destination before each timed call. The default is one call per sample.
function sample!(f::F, C, C0, reps) where {F}
    copyto!(C, C0)
    t = time_ns()
    for _ in 1:reps
        f()
    end
    return (time_ns() - t) / reps
end

function compare(label, control::F, candidate::G, C, C0; reps=1, tol=nothing) where {F,G}
    copyto!(C, C0)
    control()
    ref = copy(C)
    copyto!(C, C0)
    candidate()
    @assert (tol === nothing ? isequal(C, ref) : isapprox(C, ref; rtol=tol)) label
    copyto!(C, C0)
    bytes = @allocated candidate()
    @assert bytes == 0 (label, bytes)
    a, b = zeros(21), zeros(21)
    sample!(control, C, C0, reps)
    sample!(candidate, C, C0, reps)
    for i in eachindex(a)
        if isodd(i)
            a[i] = sample!(control, C, C0, reps)
            b[i] = sample!(candidate, C, C0, reps)
        else
            b[i] = sample!(candidate, C, C0, reps)
            a[i] = sample!(control, C, C0, reps)
        end
    end
    println(join((label, middle(a), middle(b), round(middle(b ./ a); digits=4),
                  count(b .< a), bytes), ","))
    flush(stdout)
end
println("case,control_ns,candidate_ns,paired_ratio,wins,bytes")
