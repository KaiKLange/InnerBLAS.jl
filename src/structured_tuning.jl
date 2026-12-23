# Measure the complete structured call, including packing and triangle edges.
# The closure holds one concrete algorithm and its workspace. Dispatch on
# its type takes place outside the timer.
struct StructuredTrial{F}
    run::F
    reps::Int
end

@noinline function tile_seconds(trial::StructuredTrial)
    start = time_ns()
    for _ in 1:trial.reps
        trial.run()
    end
    return (time_ns() - start) * 1e-9 / trial.reps
end

function structured_trial(f::F, A, B, C, p::GemmProfile) where {F}
    T = eltype(A)
    alg = Fast(p)
    dense = f isa SymmKernel
    bytes = dense ? symm_workspace_size(T, 'L', size(C)..., alg) :
                    syrk_workspace_size(T, size(A)..., alg)
    ws = zeros(UInt8, bytes)
    run = dense ? (() -> f('L', 'L', 1, A, B, 0, C, ws, alg)) :
                  (() -> f('L', 'N', 1, A, 0, C, ws, alg))
    trial = StructuredTrial(run, 1)
    tile_seconds(trial)
    once = tile_seconds(trial)
    reps = clamp(ceil(Int, TIMING_SECONDS / max(once, 1e-9)), 1, 10^6)
    return StructuredTrial(run, reps)
end

"""
    measure_structured_profile(f, T, m, n; register_files=(:default, :neon, :avx512),
                               rounds=7) -> (profile, seconds)

Time complete complex BLAS products at setup. For `symm!` or `hemm!` the
lower triangle of an order-`m` matrix multiplies an `m × n` matrix on the
left. For `syrk!` or `herk!` an untransposed `m × n` matrix updates the
lower triangle of an order-`m` output. Both dimensions and `rounds` must
be positive. Cases reuse dense arrays, a queried workspace per profile,
and real scalars one and zero. The first call can compile every candidate.

Return the first profile within 3% (`PROFILE_MARGIN`) of the fastest
and pairs of register-file names and best times in seconds. Pass
`Fast(profile)` to repeated calls of the measured operation. The choice
is local to the caller. Other shapes, flags, strides and caller counts
can favor different profiles.
"""
function measure_structured_profile(f::Union{SymmKernel,typeof(syrk!),typeof(herk!)},
                                    ::Type{T}, m::Integer, n::Integer;
                                    register_files=(:default, :neon, :avx512),
                                    rounds::Integer=7) where {T}
    T in (ComplexF32, ComplexF64) ||
        throw(ArgumentError("measure_structured_profile requires ComplexF32 or ComplexF64"))
    1 <= m <= typemax(Int) && 1 <= n <= typemax(Int) && rounds >= 1 ||
        throw(ArgumentError("measure_structured_profile requires positive dimensions and rounds"))
    register_files isa Union{Tuple,AbstractVector} && !isempty(register_files) &&
        all(file -> file isa Symbol && file in (:default, keys(GEMM_TILES)...), register_files) ||
        throw(ArgumentError("register_files must be a nonempty tuple or vector of profile names"))
    files = unique(collect(register_files))
    profiles = [gemm_profile(T, file) for file in files]
    rows, cols = Int(m), Int(n)
    dense = f isa SymmKernel
    matrix(r, c) = [T(mod(i + 3j, 17) / 17, mod(5i + j, 19) / 19) for i in 1:r, j in 1:c]
    A = matrix(rows, dense ? rows : cols)
    B = dense ? matrix(rows, cols) : nothing
    C = zeros(T, rows, dense ? cols : rows)
    cases = [structured_trial(f, A, B, C, p) for p in profiles]
    seconds = fastest_cases(cases, rounds)
    return profiles[within_margin(seconds)], files .=> seconds
end
