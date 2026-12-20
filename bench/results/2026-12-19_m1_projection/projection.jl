# A rank-one probe for these contiguous columns only. Keep GEMM's two
# complex FMAs in their original order and apply both scalars at the store.
function outer!(A, B, C, s)
    T = eltype(C)
    w = 64 ÷ sizeof(T)
    V = Vec{w, real(T)}
    lay = IB.UnitStride()
    m, n = size(C)
    @assert size(A) == (m, 1) && size(B) == (n, 1) && m % w == 0
    @assert all(x -> stride(x, 1) == 1, (A, B, C))
    x = view(A, :, 1)
    for j in 1:n
        y = view(C, :, j)
        b = conj(B[j, 1])
        for i in 1:w:m
            if T <: Complex
                ar, ai = IB.load_split(V, x, i)
                sr, si = IB.split_fma(Val(false), zero(V), zero(V), ar, ai, V(real(b)), V(imag(b)))
                IB.store_block!(lay, Val(w), -s, s, y, i, sr, si)
            else
                a = IB.rget(lay, Val(w), x, i)
                IB.store_block!(lay, Val(w), -s, s, y, i, fma(a, V(b), zero(V)))
            end
        end
    end
    return nothing
end

function check_outer(T, rng)
    A = randn(rng, T, 64, 1)
    B = randn(rng, T, 16, 1)
    C = randn(rng, T, 64, 16)
    if T <: Complex
        f = floatmax(real(T))
        A[1] = complex(f, -f)
        B[1] = complex(1, -2)
        C[2, 1] = complex(Inf, 2)
    end
    for s in (one(T), one(real(T)))
        ref = copy(C)
        IB.gemm!('N', 'C', -s, A, B, s, ref, IB.Reference())
        tmp = copy(C)
        outer!(A, B, tmp, s)
        @assert isequal(tmp, ref)
    end
end

function project_panel!(x, A, method)
    (; F, C, indices, ws, g) = x
    k = size(A, 2)
    B = view(F, :, 1:k)
    @inbounds for p in 1:k, j in eachindex(indices)
        B[j, p] = A[indices[j], p]
    end
    s = one(eltype(C))
    if method == :native
        mul!(C, A, adjoint(B), -s, s)
    elseif method == :bysize || (method == :main_only && k == 1) ||
           (method == :tail_only && k == 32)
        IB.gemm!('N', 'C', -s, A, B, s, C, ws, g)
    elseif method in (:exact, :padded, :mixed) && k == 32
        packed16!(A, B, C, ws, g.packed, method != :padded)
    elseif method in (:outer, :both, :mixed) && k == 1
        outer!(A, B, C, s)
    elseif method in (:direct, :both) || (method == :panels && k == 32)
        IB.gemm!('N', 'C', -s, A, B, s, C, g.unpacked)
    else
        IB.gemm!('N', 'C', -s, A, B, s, C, ws, IB.Fast())
    end
    return nothing
end

function bridge!(x)
    copyto!(view(x.bridge, :, 1:1), view(x.left, :, 33:33))
    copyto!(view(x.bridge, :, 2:32), view(x.right, :, 1:31))
end

function projection!(x, method)
    # The output is a matrix view of the residual. Include the reset in time.
    copyto!(x.C, x.initial)
    project_panel!(x, view(x.left, :, 1:32), method)
    method == :cached || bridge!(x)
    project_panel!(x, view(x.bridge, :, 1:32), method)
    project_panel!(x, view(x.right, :, 32:32), method)
    return nothing
end

function projection_case(rng, T, d)
    m = d^2
    left = randn(rng, T, m, 64)
    right = randn(rng, T, m, 32)
    for j in 1:2:31
        w = reshape(view(right, :, j), d, d)
        copyto!(reshape(view(right, :, j + 1), d, d), adjoint(w))
    end
    bridge = similar(right)
    indices = [r + (s - 1) * d for s in 1:4 for r in 1:4]
    initial = randn(rng, T, m, 16)
    C = similar(initial)
    F = Matrix{T}(undef, 16, 32)
    g = IB.default_gemm(T)
    ws = Vector{UInt8}(undef, maximum(k -> IB.gemm_workspace_size(T, m, 16, k, IB.Fast()), (1, 32)))
    W = hcat(view(left, :, 1:33), right)
    ref = initial - W * adjoint(W[indices, :])
    x = (; left, right, bridge, indices, initial, C, F, g, ws, ref, tol=8 * 65 * eps(real(T)))
    bridge!(x)
    projection!(x, :fast)
    baseline = copy(C)
    for method in (:direct, :panels, :outer, :both, :cached, :padded, :exact, :mixed)
        projection!(x, method)
        @assert isequal(C, baseline)
    end
    return x
end

function projection_grid(rng)
    methods = [:fast, :control, :native, :panels, :direct, :outer, :both, :cached, :padded, :exact, :mixed]
    for T in (Float64, ComplexF64)
        check_outer(T, rng)
        for d in (64, 128), callers in 1:2
            cases = [projection_case(rng, T, d) for _ in 1:callers]
            measure(projection!, cases, methods, ("projection", T, d^2, 16, 65, 0, 'C', T), rng)
        end
    end
end
