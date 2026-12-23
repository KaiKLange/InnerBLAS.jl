include("common.jl")

# The left solve overwrites B. Restore it before every call, outside the timer.
function check_solve(label, control::F, candidate::G, B, B0, ref) where {F,G}
    copyto!(B, B0)
    control()
    @assert isequal(B, ref) label
    copyto!(B, B0)
    bytes = @allocated control()
    @assert bytes == 0 (label, :default, bytes)
    compare(label, control, candidate, B, B0)
end

function solve_case(::Type{T}, m, n, pad, uplo, trans, diag, no_ws) where {T}
    rng = Xoshiro(12817 + m + 17n + 41pad)
    R = real(T)
    α = R(0.7)
    A = view(randn(rng, T, m + pad, m), 1:m, :)
    A ./= R(2m)
    for j in 1:m
        # Alternate the two branches of complex division.
        A[j, j] += T <: Complex && iseven(j) ? T(0.125 + 1im) : one(T)
        diag == 'U' && (A[j, j] = T(NaN))
    end
    B0 = randn(rng, T, m, n)
    B = view(zeros(T, m + pad, n), 1:m, :)
    d = IB.default_algorithm(IB.trsm!, A, B)
    fast = IB.Fast()
    ref = IB.trsm!('L', uplo, trans, diag, α, A, copy(B0), IB.Reference())
    blas = BLAS.trsm!('L', uplo, trans, diag, T(α), Matrix(A), copy(B0))
    label = "$T/$m/$n/$pad/$uplo$trans$diag"
    @assert isapprox(ref, blas; rtol=8m * eps(R)) label
    wd = zeros(UInt8, IB.trsm_workspace_size(T, 'L', m, n, d))
    wf = zeros(UInt8, IB.trsm_workspace_size(T, 'L', m, n, fast))
    check_solve(label * "/ws",
                () -> IB.trsm!('L', uplo, trans, diag, α, A, B, wd, d),
                () -> IB.trsm!('L', uplo, trans, diag, α, A, B, wf, fast), B, B0, ref)
    if no_ws
        check_solve(label * "/no_ws",
                    () -> IB.trsm!('L', uplo, trans, diag, α, A, B, d),
                    () -> IB.trsm!('L', uplo, trans, diag, α, A, B, fast), B, B0, ref)
    end
end

for T in (Float64, ComplexF32)
    isempty(ARGS) || string(T) in ARGS || continue
    t = T <: Complex ? 'C' : 'T'
    for args in ((8, 256, 0, 'L', 'N', 'N', false),
                 (16, 512, 0, 'L', 'N', 'N', true),
                 (16, 1024, 0, 'L', 'N', 'N', false),
                 (32, 1024, 0, 'L', 'N', 'N', true),
                 (64, 2048, 0, 'L', 'N', 'N', false),
                 (15, 511, 3, 'U', 'N', 'N', false),
                 (17, 513, 1, 'L', t, 'N', true),
                 (33, 257, 3, 'U', 'T', 'U', false),
                 (63, 255, 0, 'U', t, 'N', false),
                 (65, 513, 3, 'L', 'N', 'N', false),
                 (16, 8, 0, 'L', 'N', 'N', false),
                 (16, 31, 0, 'L', 'N', 'N', false),
                 (16, 32, 0, 'L', 'N', 'N', false),
                 (16, 33, 0, 'L', 'N', 'N', false),
                 (128, 128, 0, 'L', t, 'N', true))
        solve_case(T, args...)
    end
end
