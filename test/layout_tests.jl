@testitem "layout of one array" begin
    const IB = InnerBLAS
    x = randn(10)
    @test IB.layout(x) === IB.UnitStride()
    @test IB.layout(view(x, 2:9)) === IB.UnitStride()
    @test IB.layout(view(x, 1:2:9)) === IB.NonUnitStride()
    @test IB.layout(view(x, 10:-1:1)) === IB.NonUnitStride()
    @test IB.layout(randn(ComplexF32, 4)) === IB.UnitStride()
    @test IB.layout(big.(x)) === IB.GenericLayout()
    @test IB.layout(1:3) === IB.GenericLayout()
    @test IB.layout(collect(1:3)) === IB.GenericLayout()
    A = randn(6, 5)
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

@testitem "common layout" begin
    const IB = InnerBLAS
    x = randn(8)
    y = randn(8)
    A = randn(8, 8)
    @test IB.layout(x, y) === IB.UnitStride()
    @test IB.layout(A, x, y) === IB.UnitStride()
    @test IB.layout(x, view(y, 1:2:7)) === IB.NonUnitStride()
    @test IB.layout(view(A, 1:2:7, :), x, y) === IB.NonUnitStride()
    @test IB.layout(x, big.(y)) === IB.GenericLayout()
    @test IB.layout(x, Float32.(y)) === IB.GenericLayout()
    @test IB.layout(randn(ComplexF64, 8), y) === IB.GenericLayout()
    @test IB.layout(A, x, Float32.(y)) === IB.GenericLayout()
    @test IB.layout(A, x, big.(y)) === IB.GenericLayout()
end
