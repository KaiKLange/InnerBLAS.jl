# Two conjugated outer products on a rectangle, or a conjugate pair on a triangle.
function outer_pair!(x, method)
    (; A, B, C, s, flag, ws) = x
    if method in (:fast, :control, :open, :bysize)
        return update!(x, method)
    end
    if method === :blocked
        # The two updates visit the same small group of output columns
        # before moving on. Each output still receives two distinct stores.
        for j in 1:4:size(C, 2)
            cols = j:min(j + 3, size(C, 2))
            for p in 1:2
                IB.gerc!(-s, view(A, :, p), view(B, cols, p), view(C, :, cols), IB.Fast())
            end
        end
        return nothing
    end
    for p in 1:2
        a, b = view(A, :, p), view(B, :, p)
        if method === :gerc
            IB.gerc!(-s, a, b, C, IB.Fast())
        elseif method === :default_ger
            IB.gerc!(-s, a, b, C, IB.default_algorithm(IB.gerc!, ComplexF64))
        elseif method === :w22
            IB.gerc!(-s, a, b, C, IB.Vectorized{2,2}())
        elseif method === :single
            IB.gemm!('N', flag, -s, view(A, :, p:p), view(B, :, p:p), s, C, ws, IB.Fast())
        else
            error("unknown strategy")
        end
    end
    return nothing
end

function rectangle(rng, callers, m, n, s)
    cases = [fixture(rng, ComplexF64, m, n, 2, 0, 'C', s) for _ in 1:callers]
    methods = [:fast, :control, :open, :bysize, :single, :gerc, :default_ger, :blocked, :w22]
    for x in cases
        for (candidate, baseline) in ((:fast, :bysize), (:blocked, :gerc), (:w22, :gerc),
                                      (:gerc, :default_ger))
            copyto!(x.C, x.initial)
            outer_pair!(x, baseline)
            expected = copy(x.C)
            copyto!(x.C, x.initial)
            outer_pair!(x, candidate)
            @assert isequal(x.C, expected)
        end
    end
    measure(outer_pair!, cases, methods, ("rectangle", ComplexF64, m, n, 2, 0, 'C', typeof(s)), rng)
end

function triangle!(x, method)
    (; A, B, C, a, b, uplo, α, ws) = x
    if method === :fast || method === :control
        IB.her2!(uplo, α, a, b, C, IB.Fast())
    elseif method === :default_her
        IB.her2!(uplo, α, a, b, C, IB.default_algorithm(IB.her2!, ComplexF64))
    elseif method === :her2k
        IB.her2k!(uplo, 'N', α, A, B, 1.0, C, ws, IB.Fast())
    elseif method === :default_her2k
        IB.her2k!(uplo, 'N', α, A, B, 1.0, C, ws, IB.default_gemm(ComplexF64))
    else
        BLAS.her2k!(uplo, 'N', ComplexF64(α), A, B, 1.0, C)
    end
    return nothing
end

function triangle(rng, callers, n, uplo, α)
    T = ComplexF64
    cases = map(1:callers) do _
        A, B, C = randn(rng, T, n, 1), randn(rng, T, n, 1), randn(rng, T, n, n)
        a, b = vec(A), vec(B)
        ws = zeros(UInt8, IB.gemmt_workspace_size(T, n, 1, IB.Fast()))
        initial = copy(C)
        ref = BLAS.her2k!(uplo, 'N', ComplexF64(α), A, B, 1.0, copy(C))
        (; A, B, C, a, b, uplo, α, ws, initial, ref, tol=32eps(Float64))
    end
    methods = [:fast, :control, :default_her, :her2k, :default_her2k, :open]
    for x in cases
        for (candidate, baseline) in ((:fast, :default_her), (:her2k, :default_her2k))
            copyto!(x.C, x.initial)
            triangle!(x, baseline)
            expected = copy(x.C)
            copyto!(x.C, x.initial)
            triangle!(x, candidate)
            @assert isequal(x.C, expected)
        end
    end
    measure(triangle!, cases, methods, ("triangle", T, n, n, 1, 0, uplo, typeof(α)), rng)
end
