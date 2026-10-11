# Diagnose allocations in the measurement closures without running the sweep.
source = read(joinpath(@__DIR__, "benchmark.jl"), String)
include_string(Main, replace(source, "\nmain()\n" => "\n"), joinpath(@__DIR__, "benchmark.jl"))
using InteractiveUtils

function allocation_bytes(f, output)
    f(output)
    return minimum((@allocated f(output)) for _ in 1:5)
end

function direct_gemm(::Type{T}) where {T}
    A = ones(T, 32, 32)
    B = ones(T, 32, 32)
    C = zeros(T, 32, 32)
    alg = IB.default_algorithm(IB.gemm!, A, B, C).packed
    ws = zeros(UInt8, IB.gemm_workspace_size(T, 32, 32, 32, alg))
    f = C -> IB.gemm!('N', 'N', real(T)(0.7), A, B, zero(real(T)), C, ws, alg)
    println("direct packed gemm ", T, " bytes=", allocation_bytes(f, C))
end

function main_allocations()
    for T in (Float64, ComplexF64, Float32, ComplexF32),
        (kernel, flags) in (("gemm", "TN"), ("syrk", "N"), ("trsm", "LN"))
        fs, C, _ = functions_for(T, kernel, flags, 32, 32, 32, Xoshiro(1))
        for (mode, f) in zip(MODES, fs)
            bytes = "--quick" in ARGS ? "not timed" : allocation_bytes(f, C)
            println(T, ' ', kernel, ' ', mode, " bytes=", bytes,
                    " captured_types=", fieldtypes(typeof(f)))
        end
    end
    direct_gemm(Float64)
end
main_allocations()
