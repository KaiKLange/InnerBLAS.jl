# Reproduce selected review findings at source 7bc89ed (Julia 1.13).
# Run from the repository root:
# julia --startup-file=no --project=. doc/reviews/verify_2026-10-12.jl
# These assertions describe defects in that source, not desired kernel behavior.
# The workspace probe stays inside an owned parent buffer at every address.
using InnerBLAS
using LinearAlgebra

const IB = InnerBLAS
BLAS.set_num_threads(1)

function check_nrm2()
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        W, U = typeof(IB.default_algorithm(IB.nrm2, ones(T, 1))).parameters
        sequential = IB.Nrm2Sequential{W,U}()
        ordinary = IB.Vectorized{W,U}()
        for strided in (false, true), kind in (:zero, :short_zero, :tiny_and_zero)
            x = ones(T, kind == :short_zero ? 16W * U + 1 : 17W * U)
            x[1] = zero(T)
            kind == :tiny_and_zero && (x[2] = T(nextfloat(zero(real(T)))))
            v = strided ? view(repeat(x; inner=2), 1:2:(2length(x))) : x
            err = nothing
            result = nothing
            try
                result = IB.nrm2(v, sequential)
            catch e
                err = e
            end
            if kind == :zero
                @assert err isa MethodError && err.f === IB.nrm2_sequential_medium
            else
                @assert err === nothing
                @assert isequal(result, IB.nrm2(v, ordinary))
            end
            println("nrm2 ", T, " strided=", strided, " case=", kind,
                    " outcome=", err === nothing ? "success" : "MethodError")
        end
    end
end

function check_workspace()
    n = 64
    A, B, C = ones(n, n), ones(n, n), zeros(n, n)
    alg = IB.Packed{8,1,6,1}(64, 64, 64)
    required = IB.gemm_workspace_size(Float64, n, n, n, alg)
    storage = fill(0xa5, required + 256)
    ws = view(storage, Base.IdentityUnitRange(129:(128 + required)))
    @assert Base.has_offset_axes(ws)
    @assert IB.check_workspace(:gemm!, ws, required) === nothing
    GC.@preserve storage ws begin
        @assert pointer(ws, 1) == pointer(storage)
    end
    IB.gemm!('N', 'N', 1.0, A, B, 0.0, C, ws, alg)
    changed = count(!=(0xa5), storage[1:128])
    @assert changed > 0
    @assert all(==(0xa5), storage[(end - 127):end])
    @assert C == A * B
    println("workspace: changed ", changed, " of 128 bytes before view")
end

function check_default_arithmetic()
    a, b, c = Float16(244), Int8(126), reinterpret(Float16, 0x9138)
    y = [c]
    IB.axpy!(a, [b], y)
    expected = Float16(fma(Float64(a), Float64(b), Float64(c)))
    @assert Float64(y[1]) == 30752.0 && Float64(expected) == 30736.0
    println("default mixed axpy: ", Float64(y[1]), " versus ", Float64(expected))

    eta = nextfloat(Float16(0))
    c, s, _ = IB.rotg(complex(Float16(0), eta), complex(127eta, 255eta))
    error = abs(Float64(c)^2 + abs2(ComplexF64(s)) - 1)
    @assert error > 0.2
    println("default ComplexF16 rotg normalization error: ", error)

    y = Bool[false, true]
    err = try
        IB.axpy!(true, Bool[true, true], y)
        nothing
    catch e
        e
    end
    @assert err isa InexactError && y == Bool[true, true]
    println("default Bool axpy: partial write before InexactError")
end

function check_docs_and_algebra()
    for name in (:rotg, :geru!, :gerc!)
        @assert !Docs.hasdoc(IB, name)
    end
    println("missing doc bindings: ", Docs.undocumented_names(IB))
    x, y = 1 + im, 1 - im
    symmetric = x * y + y * x
    hermitian = x * conj(y) + y * conj(x)
    @assert symmetric == 4 && hermitian == 0
    println("rank-2 formula counterexample: symmetric=4, Hermitian=0")
end

println("Julia ", VERSION, "; architecture ", Sys.ARCH, "; CPU ", Sys.CPU_NAME)
check_nrm2()
check_workspace()
check_default_arithmetic()
check_docs_and_algebra()
println("Selected review observations reproduced")
