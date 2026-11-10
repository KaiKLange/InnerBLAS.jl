@testitem "layout of one array" tags = [:other] begin
    const IB = InnerBLAS
    x = ones(10)
    @test IB.layout(x) === IB.UnitStride()
    @test IB.layout(view(x, 2:9)) === IB.UnitStride()
    @test IB.layout(view(x, 1:2:9)) === IB.NonUnitStride()
    @test IB.layout(view(x, 10:-1:1)) === IB.NonUnitStride()
    @test IB.layout(ones(ComplexF32, 4)) === IB.UnitStride()
    @test IB.layout(big.(x)) === IB.GenericLayout()
    @test IB.layout(1:3) === IB.GenericLayout()
    @test IB.layout(collect(1:3)) === IB.GenericLayout()
    A = ones(6, 5)
    @test IB.layout(A) === IB.UnitStride()
    @test IB.layout(view(A, 2:4, 2:3)) === IB.UnitStride()
    @test IB.layout(view(A, 1:2:5, :)) === IB.NonUnitStride()
    @test IB.layout(transpose(A)) === IB.GenericLayout()
    # The same type with different strides: the layout is a run-time property.
    a = view(x, 1:1:9)
    b = view(x, 1:2:9)
    @test typeof(a) === typeof(b)
    @test IB.layout(a) !== IB.layout(b)
end

@testitem "common layout" tags = [:other] begin
    const IB = InnerBLAS
    x = ones(8)
    y = ones(8)
    A = ones(8, 8)
    @test IB.layout(x, y) === IB.UnitStride()
    @test IB.layout(A, x, y) === IB.UnitStride()
    @test IB.layout(x, view(y, 1:2:7)) === IB.NonUnitStride()
    @test IB.layout(view(A, 1:2:7, :), x, y) === IB.NonUnitStride()
    @test IB.layout(x, big.(y)) === IB.GenericLayout()
    @test IB.layout(x, Float32.(y)) === IB.GenericLayout()
    @test IB.layout(ones(ComplexF64, 8), y) === IB.GenericLayout()
    @test IB.layout(A, x, Float32.(y)) === IB.GenericLayout()
    @test IB.layout(A, x, big.(y)) === IB.GenericLayout()
end

@testitem "storage layout" tags = [:other] begin
    const IB = InnerBLAS
    # The storage layout of a strided array with primitive components does not
    # depend on the arithmetic of the element type; `layout` keeps its gate.
    for T in (Float16, Float32, Float64, Int8, Int32, UInt64, ComplexF16, ComplexF64,
              Complex{Int16})
        x = zeros(T, 10)
        @test IB.storage_layout(x) === IB.UnitStride()
        @test IB.storage_layout(view(x, 2:9)) === IB.UnitStride()
        @test IB.storage_layout(view(x, 1:2:9)) === IB.NonUnitStride()
        @test IB.storage_layout(view(x, 10:-1:1)) === IB.NonUnitStride()
        @test IB.storage_layout(zeros(T, 4, 3)) === IB.UnitStride()
        @test IB.storage_layout(view(zeros(T, 5, 3), 1:2:5, :)) === IB.NonUnitStride()
        @test IB.storage_layout(transpose(zeros(T, 4, 3))) === IB.GenericLayout()
        @test IB.layout(x) === (T <: IB.BlasFloat ? IB.UnitStride() : IB.GenericLayout())
    end
    @test IB.storage_layout(zeros(BigFloat, 4)) === IB.GenericLayout()
    @test IB.storage_layout(zeros(Rational{Int}, 4)) === IB.GenericLayout()
    @test IB.storage_layout(zeros(Bool, 4)) === IB.GenericLayout()
    @test IB.storage_layout(1:3) === IB.GenericLayout()
    @test IB.storage_layout(Union{Float32,Float64}[1.0f0]) === IB.GenericLayout()
    # Components at an odd byte offset are not aligned.
    bytes = zeros(UInt8, 65)
    odd = reinterpret(Float16, view(bytes, 2:65))
    @test IB.storage_layout(odd) === IB.GenericLayout()
    @test IB.storage_layout(reinterpret(Float16, view(bytes, 3:64))) === IB.UnitStride()
end

@testitem "canonical operands: address, strides and elements" tags = [:other] begin
    const IB = InnerBLAS
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        P = rand(T, 9, 8)
        for A in (rand(T, 5, 4), view(P, 2:6, 3:6), view(P, :, 2:5), view(P, 3:7, :),
                  view(P, Base.OneTo(4), 1:3), zeros(T, 0, 3), view(P, 1:0, 1:2))
            GC.@preserve A P begin
                a = IB.canonical_matrix(A)
                @test a isa IB.CanonicalMatrix{T}
                @test isbits(a)
                @test size(a) == size(A) && strides(a) == strides(A)
                @test stride(a, 1) == 1 && stride(a, 2) == stride(A, 2)
                @test pointer(a) == pointer(A)
                @test a == A
                @test IB.layout(a) === IB.layout(A) === IB.UnitStride()
                @test IB.canonical_matrix(a) === a
                isempty(A) && continue
                # A view by unit ranges or whole dimensions has the type
                # again; other views have the strides of the same view of
                # the operand.
                for (I, J) in ((2:size(A, 1), 1:1), (:, 2:size(A, 2)), (1:1, :), (:, :))
                    v = view(a, I, J)
                    @test v isa IB.CanonicalMatrix{T}
                    @test pointer(v) == pointer(view(A, I, J))
                    @test v == view(A, I, J) && strides(v) == strides(view(A, I, J))
                end
                @test_throws BoundsError view(a, 1:(size(A, 1) + 1), :)
                @test view(a, :, 1) == view(A, :, 1)
                rev = size(A, 1):-1:1
                @test strides(view(a, rev, :)) == strides(view(A, rev, :))
                @test pointer(view(a, 2:size(A, 1), 2:size(A, 2))) ==
                      pointer(view(A, 2:size(A, 1), 2:size(A, 2)))
                a[1, 1] = T(7)
                @test A[1, 1] == T(7)
            end
        end
        # The other arrays keep their types and paths.
        for A in (view(P, 1:2:7, :), view(P, :, 8:-1:1), transpose(P), big.(P), P[:, 1:1]')
            @test IB.canonical_matrix(A) === A
        end
        @test IB.canonical_matrix(Float16.(real.(P))) isa Matrix{Float16}
        @test only(Base.return_types(IB.layout, (IB.CanonicalMatrix{T},))) === IB.UnitStride
        # The workspace places its matrices at aligned addresses as canonical
        # matrices of leading dimension m.
        ws = zeros(UInt8, 4096)
        GC.@preserve ws begin
            off = IB.aligned_offset(UInt(pointer(ws)), 64)
            W = IB.workspace_matrix(T, ws, off, 3, 4)
            @test W isa IB.CanonicalMatrix{T}
            @test size(W) == (3, 4) && strides(W) == (1, 3)
            @test UInt(pointer(W)) == UInt(pointer(ws)) + off
            @test_throws BoundsError IB.workspace_matrix(T, ws, 4096 - 8, 3, 4)
            @test_throws ArgumentError IB.workspace_matrix(T, ws, off + 1, 3, 4)
        end
        @test IB.workspace_matrix(BigFloat, ws, 0, 2, 2) isa Matrix{BigFloat}
    end
end

@testitem "canonical operands: public Level 3 kernels" tags = [:other] begin
    # The Level 3 entries convert their operands to canonical matrices: a
    # Matrix, a view of one by unit ranges, a transposed or adjoint wrapper
    # and a matrix in a workspace give the same bits, with and without a
    # workspace, and the entries return the caller's output array.
    const IB = InnerBLAS
    using LinearAlgebra
    for T in (Float32, Float64, ComplexF32, ComplexF64), n in (0, 1, 3, 9, 17, 40)
        a = real(T)(0.75); b = T <: Complex ? T(0.5, -0.25) : T(-0.5)
        c = T <: Complex ? 'C' : 'T'
        A = rand(T, n, n); B = rand(T, n, n); C = rand(T, n, n)
        L = Matrix(I + tril(rand(T, n, n), -1) / 4)
        pad(X) = (P = rand(T, n + 3, n + 2); P[2:(n + 1), 2:(n + 1)] .= X;
                  view(P, 2:(n + 1), 2:(n + 1)))
        ws = zeros(UInt8, 1 << 21)
        # Plain matrices keep their driver; a view among the operands takes
        # the canonical one for all of them.
        @test !IB.runs_canonical(A, B, C) && !IB.runs_canonical(A, C)
        @test IB.runs_canonical(A, pad(B), C) && IB.runs_canonical(pad(A), C)
        @test !IB.runs_canonical(transpose(A), C) && !IB.runs_canonical(view(A, 1:2:n, :), C)
        calls = (
            (X, Y, Z, w...) -> IB.gemm!('N', c, a, X, Y, b, Z, w...),
            (X, Y, Z, w...) -> IB.gemm!('T', 'N', a, X, Y, b, Z, w...),
            (X, Y, Z, w...) -> IB.gemmt!('L', 'N', 'T', a, X, Y, b, Z, w...),
            (X, Y, Z, w...) -> IB.syrk!('U', 'T', a, X, real(b), Z, w...),
            (X, Y, Z, w...) -> IB.herk!('L', c, a, X, real(b), Z, w...),
            (X, Y, Z, w...) -> IB.syr2k!('L', 'N', a, X, Y, b, Z, w...),
            (X, Y, Z, w...) -> IB.symm!('R', 'U', a, X, Y, b, Z, w...),
            (X, Y, Z, w...) -> IB.hemm!('L', 'L', a, X, Y, b, Z, w...),
            (X, Y, Z, w...) -> IB.trmm!('L', 'L', 'N', 'N', a, X, Z, w...),
            (X, Y, Z, w...) -> IB.trmm!('R', 'U', c, 'U', a, X, Z, w...),
            (X, Y, Z, w...) -> IB.trsm!('L', 'L', 'N', 'U', a, X, Z, w...),
            (X, Y, Z, w...) -> IB.trsm!('R', 'L', c, 'N', a, X, Z, w...),
        )
        for (i, f) in enumerate(calls), w in ((), (ws,))
            X = i >= 9 ? L : A
            ref = copy(C)
            @test f(X, B, ref, w...) === ref
            Zv = pad(C)
            @test f(pad(X), pad(B), Zv, w...) === Zv
            @test isequal(Zv, ref)
            # Operands in a workspace, as the compositions pass them.
            own = zeros(UInt8, 3 * sizeof(T) * n * n + 256)
            GC.@preserve own begin
                off = IB.aligned_offset(UInt(pointer(own)), 64)
                Xw = IB.workspace_matrix(T, own, off, n, n)
                Yw = IB.workspace_matrix(T, own, off + 64 * cld(sizeof(T) * n * n, 64), n, n)
                Zw = IB.workspace_matrix(T, own, off + 128 * cld(sizeof(T) * n * n, 64), n, n)
                Xw .= X; Yw .= B; Zw .= C
                f(Xw, Yw, Zw, w...)
                @test isequal(Zw, ref)
            end
        end
        # The transposed and adjoint wrappers of the wrapper form.
        ref = copy(C)
        IB.gemm!('T', c, a, A, B, b, ref)
        Z = copy(C)
        IB.gemm!(a, transpose(pad(A)), c == 'C' ? adjoint(pad(B)) : transpose(pad(B)), b, Z)
        @test isequal(Z, ref)
    end
end
