@testitem "matrix diagnostics name the public caller and algorithm" tags = [:contracts] begin
    const IB = InnerBLAS
    function message(call, kind=ArgumentError)
        err = try
            call()
            nothing
        catch e
            e
        end
        @test err isa kind
        return err === nothing ? "" : sprint(showerror, err)
    end
    for parameters in ((0, 1, 6, 1), (8, 0, 6, 1), (8, 1, 0, 1), (8, 1, 6, 9),
                       (typemax(Int), 2, 6, 1))
        @test occursin("Unpacked{", message(() -> IB.Unpacked{parameters...}()))
        @test occursin("Packed{", message(() -> IB.Packed{parameters...}(8, 8, 8)))
        @test occursin("RegisterTile{", message(() -> IB.RegisterTile{parameters...}()))
    end
    limit = typemax(Int)
    huge = IB.Packed{1,1,1,1}(limit, limit, limit)
    for (name, call) in (("gemm_workspace_size", () -> IB.gemm_workspace_size(Float64, limit, limit, limit, huge)),
                         ("syrk_workspace_size", () -> IB.syrk_workspace_size(Float64, limit, limit, huge)),
                         ("trsm_workspace_size", () -> IB.trsm_workspace_size(Float64, 'L', limit, limit, huge)))
        text = message(call)
        @test occursin("$name:", text) && occursin("fit Int", text)
        name == "gemm_workspace_size" || @test !occursin("gemm_workspace_size", text)
    end
    @test occursin("syrk_workspace_size:", message(() -> IB.syrk_workspace_size(Float64, -1, 3)))
    @test occursin("trsm_workspace_size:", message(() -> IB.trsm_workspace_size(Float64, 'R', 3, -1)))
    text = message(() -> IB.check_vectorized_length(:gemm!, limit))
    @test occursin("gemm!:", text) && occursin("this algorithm", text) && !occursin("Vectorized", text)
    A, C = ones(2, 2), zeros(2, 2)
    for alg in (IB.Unpacked{4,1,2,1}(), IB.Packed{4,1,2,1}(4, 4, 4))
        text = message(() -> IB.gemm!('N', 'N', 1, Float32.(A), A, 0, C, alg))
        @test occursin("gemm!:", text) && occursin("this algorithm", text)
    end
    @test occursin("Packed needs a workspace", message(() -> IB.gemm!('N', 'N', 1, A, A, 0, C,
                                                                                      IB.Packed{4,1,2,1}(4, 4, 4))))
end

@testitem "TRSM workspace diagnostics preserve caller dimensions" tags = [:other] begin
    const IB = InnerBLAS
    function error_text(call)
        err = try
            call()
            nothing
        catch e
            e
        end
        @test err isa ArgumentError
        text = sprint(showerror, err)
        @test occursin("trsm_workspace_size:", text)
        @test !occursin("gemm_workspace_size", text)
        @test !occursin(r"\bk\s*=", text)
        return text
    end
    huge = IB.Packed{1,1,1,1}(typemax(Int), typemax(Int), typemax(Int))
    for side in ('L', 'R'), alg in (huge, IB.Sided(huge, huge))
        text = error_text(() -> IB.trsm_workspace_size(Float64, side,
                                                     typemax(Int), typemax(Int), alg))
        @test occursin("fit Int", text)
        for (m, n) in ((-1, 2), (3, -4))
            text = error_text(() -> IB.trsm_workspace_size(Float64, side, m, n, alg))
            @test occursin("side=$side, m=$m, n=$n", text)
        end
    end
    # The product buffers fit; the diagonal copy alone makes the total too large.
    n = one(Int) << (4sizeof(Int))
    alg = IB.Packed{1,1,1,1}(1, n, 1)
    @test IB.gemm_workspace_size(Float64, n, 1, n, alg) > 0
    text = error_text(() -> IB.trsm_workspace_size(Float64, 'L', n, 1, alg))
    @test occursin("side=L, m=$n, n=1", text)
end
