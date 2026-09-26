@testitem "workspace length check" setup = [TestUtils] begin
    const IB = InnerBLAS
    ws = zeros(UInt8, 16)
    @test IB.check_workspace(:k, ws, 16) === nothing
    @test IB.check_workspace(:k, view(ws, 2:16), 15) === nothing
    @test IB.check_workspace(:k, view(ws, 1:1:16), 16) === nothing
    @test IB.check_workspace(:k, view(ws, 2:1:16), 15) === nothing
    @test_throws ArgumentError IB.check_workspace(:k, view(ws, 1:2:16), 8)
    @test_throws ArgumentError IB.check_workspace(:k, view(ws, 16:-1:1), 16)
    @test isempty(allocations(IB.check_workspace, Symbol, typeof(view(ws, 1:1:16)), Int))
    err = try
        IB.check_workspace(:gemm!, view(ws, 1:15), 16)
    catch e
        e
    end
    @test err isa ArgumentError
    @test occursin("15 bytes", err.msg) && occursin("16 are required", err.msg)
    g = GuardedBuffer(32; offset=5)
    @test IB.check_workspace(:k, workspace_view(g), 32) === nothing
end

@testitem "alignment" begin
    const IB = InnerBLAS
    @test IB.aligned_offset(UInt(0), 128) == 0
    @test IB.aligned_offset(UInt(1), 128) == 127
    @test IB.aligned_offset(UInt(127), 128) == 1
    @test IB.aligned_offset(UInt(128), 128) == 0
    @test IB.aligned_offset(UInt(0x1003), 16) == 13
    @test all(p -> (p + IB.aligned_offset(p, 64)) % 64 == 0, UInt.(0:200))
    @test_throws ArgumentError IB.aligned_offset(UInt(0), 48)
end
