using Test, InnerBLAS
include("guard_pages.jl")
using .GuardPages
const IB = InnerBLAS

function check_vector(x::AbstractVector{T}) where {T}
    for i in eachindex(x)
        x[i] = T((i % 7 - 3) / 8)
    end
    expected = collect(x)
    for f in (IB.dotc, IB.dotu)
        @test isequal(f(x, x), f(expected, expected))
    end
    for f in (IB.asum, IB.iamax, IB.nrm2)
        @test isequal(f(x), f(expected))
    end
    out = similar(expected)
    IB.copy!(out, x)
    @test isequal(out, expected)
    IB.scal!(T(2), x)
    IB.scal!(T(2), expected)
    @test isequal(collect(x), expected)
    IB.axpy!(T(0.5), out, x)
    IB.axpy!(T(0.5), out, expected)
    @test isequal(collect(x), expected)
    IB.axpby!(T(0.5), out, T(0.25), x)
    IB.axpby!(T(0.5), out, T(0.25), expected)
    @test isequal(collect(x), expected)
    outref = copy(out)
    IB.rot!(x, out, real(T)(0.5), T(0.5))
    IB.rot!(expected, outref, real(T)(0.5), T(0.5))
    @test isequal(collect(x), expected) && isequal(out, outref)
    IB.swap!(x, out)
    IB.swap!(expected, outref)
    @test isequal(collect(x), expected) && isequal(out, outref)
    IB.copy!(x, out)
    @test isequal(collect(x), out)
    IB.fill!(x, T(0.25))
    @test all(==(T(0.25)), x)
end

@testset "guard pages: matrix operand boundaries" begin
    for T in (Float32, Float64, ComplexF32, ComplexF64),
        n in (0, 1, 3, 7, 8, 9, 15, 16, 17, 31, 32, 33), edge in (:start, :end)
        m = n + 1
        with_guarded_vector(T, m * n; edge) do storage
            # A reshape of the stepped view can select GenericLayout. Wrap
            # the mapped address directly to exercise the pointer fast path.
            A = unsafe_wrap(Matrix{T}, pointer(storage), (m, n); own=false)
            @test IB.layout(A) isa IB.UnitStride
            for i in eachindex(A)
                A[i] = T((i % 5 - 2) / 8)
            end
            reference = copy(A)
            for trans in ('N', 'T', 'C')
                rows, cols = trans == 'N' ? (m, n) : (n, m)
                x = fill(T(0.5), cols)
                y, expected = zeros(T, rows), zeros(T, rows)
                IB.gemv!(trans, 0.5, A, x, 0.0, y)
                IB.gemv!(trans, 0.5, reference, x, 0.0, expected)
                @test isequal(y, expected)
                for step in (2, -2)
                    xo, yo = fill(T(0.5), 2cols + 2), zeros(T, 2rows + 2)
                    xi = cols == 0 ? (1:2:0) : step == 2 ? (2:2:2cols) : (2cols:-2:2)
                    yi = rows == 0 ? (1:2:0) : step == 2 ? (2:2:2rows) : (2rows:-2:2)
                    xv, yv = view(xo, xi), view(yo, yi)
                    IB.gemv!(trans, 0.5, A, xv, 0.0, yv)
                    @test isequal(yv, expected)
                end
            end
            for f in (IB.ger!, IB.geru!, IB.gerc!)
                x, y = fill(T(0.5), m), fill(T(0.25), n)
                f(0.5, x, y, A)
                f(0.5, x, y, reference)
                @test isequal(A, reference)
            end
        end
    end
end

function check_workspace(call, initial, bytes)
    expected = call(copy(initial), zeros(UInt8, bytes))
    for edge in (:start, :end)
        with_guarded_vector(UInt8, bytes; edge) do ws
            @test isequal(call(copy(initial), ws), expected)
        end
    end
end

@testset "guard pages: workspace boundaries" begin
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        m, n, k = 7, 5, 9
        packed = IB.Packed{4,1,3,1}(8, 4, 6)
        A, B, C = fill(T(0.5), m, k), fill(T(0.25), k, n), zeros(T, m, n)
        check_workspace((out, ws) -> IB.gemm!('N', 'N', 0.5, A, B, -0.25,
                                               out, ws, packed),
                        C, IB.gemm_workspace_size(T, m, n, k, packed))
        for f in (IB.syrk!, IB.herk!)
            check_workspace((out, ws) -> f('L', 'N', 0.5, A, -0.25, out, ws, packed),
                            zeros(T, m, m), IB.syrk_workspace_size(T, m, k, packed))
        end
        for side in ('L', 'R')
            order = side == 'L' ? m : n
            triangle = fill(T(0.125), order, order)
            for i in 1:order
                triangle[i, i] = T(2)
            end
            check_workspace((out, ws) -> IB.trsm!(side, 'L', 'N', 'N', 0.5,
                                                  triangle, out, ws, packed),
                            fill(T(0.5), m, n),
                            IB.trsm_workspace_size(T, side, m, n, packed))
        end
        stream = IB.Streaming{4,2}(0)
        x = fill(T(0.5), k)
        check_workspace((out, ws) -> IB.gemv!('N', 0.5, A, x, -0.25, out, ws, stream),
                        zeros(T, m), IB.gemv_workspace_size(T, m, k, stream))
    end
end

@testset "guard pages: vector boundaries" begin
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        algorithms = [IB.default_algorithm(f, zeros(T, 1))
                      for f in (IB.asum, IB.iamax, IB.nrm2)]
        push!(algorithms, IB.default_algorithm(IB.dotc, zeros(T, 1), zeros(T, 1)))
        limit = 3maximum(prod(typeof(a).parameters[1:2]) for a in algorithms)
        for step in (1, -1, 2, -2, 3, -3), edge in (:start, :end), n in 0:limit
            with_guarded_vector(check_vector, T, n; step, edge)
        end
        # Lengths around the realignment threshold, including misaligned ends.
        large = IB.REALIGN_BYTES ÷ sizeof(T)
        for n in (large - 1, large, large + 1, large + 7), edge in (:start, :end)
            with_guarded_vector(check_vector, T, n; edge)
        end
    end
end

@testset "guard pages: rank-update triangles" begin
    for T in (Float32, Float64, ComplexF32, ComplexF64),
        n in (0, 1, 3, 4, 5, 7, 8, 9, 15, 16, 17, 31, 32, 33), edge in (:start, :end),
        trans in ('N', T <: Complex ? 'C' : 'T')
        k = 9
        dims = trans == 'N' ? (n, k) : (k, n)
        with_guarded_vector(T, n * k; edge) do storage
            A = unsafe_wrap(Matrix{T}, pointer(storage), dims; own=false)
            for i in eachindex(A)
                A[i] = T((i % 7 - 3) / 8)
            end
            with_guarded_vector(T, n * n; edge) do output
                C = unsafe_wrap(Matrix{T}, pointer(output), (n, n); own=false)
                for uplo in ('L', 'U'), alg in
                    (IB.Unpacked{4,2,5,2}(), IB.Packed{4,2,5,2}(11, 5, 13),
                     IB.Packed{4,4,6,2}(19, 5, 13))
                    fill!(C, T(NaN))
                    expected = fill(T(NaN), n, n)
                    # The reference follows the explicit kc=5 blocks for Packed.
                    step = alg isa IB.Packed ? 5 : k
                    for start in 1:step:k
                        stop = min(start + step - 1, k)
                        block = trans == 'N' ? view(A, :, start:stop) : view(A, start:stop, :)
                        IB.herk!(uplo, trans, 0.5, block, start == 1 ? 0.0 : 1.0,
                                 expected, IB.Reference())
                    end
                    bytes = IB.syrk_workspace_size(T, n, k, alg)
                    with_guarded_vector(UInt8, bytes; edge) do ws
                        IB.herk!(uplo, trans, 0.5, A, 0.0, C, ws, alg)
                        @test isequal(C, expected)
                    end
                end
            end
        end
    end
end
