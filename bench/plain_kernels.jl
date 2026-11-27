# Compare explicit wide-product and default profiles.
# Usage: julia --project=. bench/plain_kernels.jl <eltypes> <orders>
#
# `eltypes` and `orders` are comma-separated lists, for example
# `Float64,ComplexF32 16,64,256,1024`. For each order `n` the second
# dimension `k`, the columns of the other operand or of `B`, takes `n`,
# `n ÷ 4`, `4n` (up to 2048), 12 and 20. Each case runs with a workspace
# (`ws`) and without one (`task`), with `Fast()` and with the algorithm of
# the explicit wide tile. The rows are tab-separated: element
# type, case, mode, `n`, `k`, the time of `Fast()` in ns, the time of the
# wide tile in ns, and their ratio. Each time is the least of 5 batches of about 2 ms. Pin the
# process to one CPU (`taskset -c`).

using InnerBLAS
using LinearAlgebra
const IB = InnerBLAS

@noinline function batch(f::F, reps::Int) where {F}
    for _ in 1:reps
        f()
    end
end
function least(f::F) where {F}
    f()
    t = @elapsed f()
    reps = clamp(round(Int, 2e-3 / max(t, 1e-9)), 1, 100_000)
    return minimum(@elapsed(batch(f, reps)) for _ in 1:5) / reps
end

# The cases of one pair of dimensions: the name, the kernel with the
# dimensions of its rule, and the call with a tuple `w` that is empty or
# holds the workspace, and the algorithm `g`.
function cases(::Type{T}, n, k) where {T}
    A = rand(T, n, n) + n * I
    X = rand(T, n, n)
    S = Matrix{T}(X * X' + n * I)
    B0, R0 = rand(T, n, k), rand(T, k, n)
    B, R = copy(B0), copy(R0)
    K, K2, Kt = rand(T, n, k), rand(T, n, k), rand(T, k, n)
    C = rand(T, n, n)
    F = copy(S)
    IB.potrf!('U', F, IB.Fast())
    W = copy(A)
    tc = T <: Complex ? 'C' : 'T'
    a = one(real(T))
    c = Any[]
    add(name, f, dims, call) = push!(c, (name, f, dims, call))
    add("syrk N", IB.syrk!, (false, n, k), (w, g) -> IB.syrk!('U', 'N', a, K, a, C, w..., g))
    add("syrk T", IB.syrk!, (true, n, k), (w, g) -> IB.syrk!('U', 'T', a, Kt, a, C, w..., g))
    T <: Complex &&
        add("herk N", IB.herk!, (false, n, k), (w, g) -> IB.herk!('U', 'N', a, K, a, C, w..., g))
    add("syr2k N", IB.syr2k!, (false, n, k),
        (w, g) -> IB.syr2k!('U', 'N', a, K, K2, a, C, w..., g))
    add("gemmt NN", IB.gemmt!, (false, n, k),
        (w, g) -> IB.gemmt!('U', 'N', 'N', a, K, Kt, a, C, w..., g))
    add("symm L", IB.symm!, ('L', n, k), (w, g) -> IB.symm!('L', 'U', a, S, B0, a, B, w..., g))
    add("symm R", IB.symm!, ('R', k, n), (w, g) -> IB.symm!('R', 'U', a, S, R0, a, R, w..., g))
    for (name, side, t, P0, P) in (("LN", 'L', 'N', B0, B), ("LT", 'L', tc, B0, B),
                                   ("RN", 'R', 'N', R0, R), ("RT", 'R', tc, R0, R))
        dims = (side, t != 'N', size(P)...)
        add("trmm " * name, IB.trmm!, dims,
            (w, g) -> (copyto!(P, P0); IB.trmm!(side, 'U', t, 'N', a, A, P, w..., g)))
        add("trsm " * name, IB.trsm!, dims,
            (w, g) -> (copyto!(P, P0); IB.trsm!(side, 'U', t, 'N', a, A, P, w..., g)))
    end
    rectangular = copy(B0)
    rpivots, rtau = zeros(Int, min(n, k)), zeros(T, min(n, k))
    add("getrf", IB.getrf!, (n, k), (w, g) -> (copyto!(rectangular, B0); IB.getrf!(rectangular, rpivots, w..., g)))
    add("geqrf", IB.geqrf!, (n, k), (w, g) -> (copyto!(rectangular, B0); IB.geqrf!(rectangular, rtau, w..., g)))
    k == n || return c
    add("potrf U", IB.potrf!, (n,), (w, g) -> (copyto!(C, S); IB.potrf!('U', C, w..., g)))
    add("potrf L", IB.potrf!, (n,), (w, g) -> (copyto!(C, S); IB.potrf!('L', C, w..., g)))
    add("trtri U", IB.trtri!, (n,), (w, g) -> (copyto!(W, A); IB.trtri!('U', 'N', W, w..., g)))
    add("potri U", IB.potri!, (n,), (w, g) -> (copyto!(C, F); IB.potri!('U', C, w..., g)))
    FL = copy(S)
    IB.potrf!('L', FL, IB.Fast())
    add("trtri L", IB.trtri!, (n,), (w, g) -> (copyto!(W, A); IB.trtri!('L', 'N', W, w..., g)))
    add("potri L", IB.potri!, (n,), (w, g) -> (copyto!(C, FL); IB.potri!('L', C, w..., g)))
    return c
end

function main(args)
    types = eval.(Meta.parse.(split(args[1], ",")))
    orders = parse.(Int, split(args[2], ","))
    ws = zeros(UInt8, 1 << 28)
    println(join(("eltype", "case", "mode", "n", "k", "fast_ns", "wide_ns", "ratio"),
                 '\t'))
    for T in types
        p = IB.gemm_profile(T, :avx512)
        wide = IB.Fast(IB.GemmProfile(p.register_file, p.unpacked, p.packed, p.bysize, IB.default_trsm(T)))
        for n in orders, k in unique((n, max(1, n ÷ 4), 4n, 12, 20))
            (k == 4n && k > 2048) && continue
            for (name, f, dims, call) in cases(T, n, k), (mode, w) in (("ws", (ws,)), ("task", ()))
                fast = least(() -> call(w, IB.Fast()))
                other = least(() -> call(w, wide))
                println(join((T, name, mode, n, k, round(fast * 1e9; digits=1),
                              round(other * 1e9; digits=1), round(other / fast; digits=3)), '\t'))
                flush(stdout)
            end
        end
    end
end

abspath(PROGRAM_FILE) == @__FILE__() && main(ARGS)
