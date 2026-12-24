include("common.jl")

function rank_pair_case(f::F, ::Type{T}, n, k, uplo, pad, α::S, β=1.0) where {F,T,S}
    rng = Xoshiro(61021 + 17n + 41k + 53pad)
    # Keep the same array types for padded and dense cases.
    A = view(randn(rng, T, n + pad, k), 1:n, :)
    B = view(randn(rng, T, n + pad, k), 1:n, :)
    C = view(zeros(T, n + pad, n), 1:n, :)
    C0 = randn(rng, T, n, n)
    if f === IB.her2k!
        for j in 1:n
            C0[j, j] = real(C0[j, j])
        end
    end
    iszero(β) && fill!(C0, T(NaN))
    d = IB.default_algorithm(f, A, B, C)
    fast = IB.Fast()
    base = zeros(UInt8, IB.gemmt_workspace_size(T, n, k, d))
    ws = zeros(UInt8, IB.gemmt_workspace_size(T, n, k, fast))
    control() = f(uplo, 'N', α, A, B, β, C, base, d)
    candidate() = f(uplo, 'N', α, A, B, β, C, ws, fast)
    label = "$(nameof(f))/$T/$uplo/$n/$k/$pad/$α/$β"
    copyto!(C, C0)
    control()
    copyto!(C, C0)
    bytes = @allocated control()
    @assert bytes == 0 (label, bytes)
    # compare checks the full matrix and Fast allocations. One update per reset.
    compare(label, control, candidate, C, C0; reps=1)
end

for (f, T, α) in ((IB.syr2k!, Float64, -1.0), (IB.syr2k!, ComplexF64, -0.75 + 0.25im),
                  (IB.her2k!, ComplexF64, -0.75 + 0.25im))
    for n in (64, 256), k in (1, 2, 3, 4, 5, 8, 9, 16)
        rank_pair_case(f, T, n, k, 'L', 0, α)
    end
    for (n, k, pad) in ((31, 2, 0), (32, 2, 0), (33, 2, 3), (127, 3, 1),
                         (128, 4, 0), (257, 5, 3), (513, 2, 3), (513, 8, 0))
        rank_pair_case(f, T, n, k, 'U', pad, α)
    end
    for n in (32, 128, 129, 257, 513, 1024), k in 2:4
        rank_pair_case(f, T, n, k, 'L', 1, α)
    end
    for β in (0.0, -0.5)
        rank_pair_case(f, T, 129, 2, 'L', 1, α, β)
    end
end

# The existing one-column HER2K selection covers orders 32 through 1024.
for n in (31, 32, 33, 1024, 1025)
    rank_pair_case(IB.her2k!, ComplexF64, n, 1, 'L', 0, -1.0)
end
for k in (2, 4, 8)
    rank_pair_case(IB.her2k!, ComplexF64, 256, k, 'L', 0, -1.0)
    rank_pair_case(IB.her2k!, Float64, 256, k, 'L', 0, -1.0)
end
