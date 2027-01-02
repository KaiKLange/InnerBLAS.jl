# The specializations of the product drivers and tiles, counted in a fresh
# process after a fixed workload: the scalars reach the drivers in one
# canonical form per element type, so that one compiled driver and one
# compiled tile serve the four pairs of real and complex α and β. A lost
# `driver_scalar` or `ScalarParts` canonicalization multiplies the
# specializations and fails this item.

@testitem "specializations: product drivers and tiles take canonical scalars" tags = [:other] begin
    # The child runs every flag of gemm!, syrk!, herk! and trsm! with both
    # scalar kinds, with and without packing, for the four BLAS element
    # types, then lists the specializations of the drivers and tiles with
    # the types of their scalar arguments.
    script = """
    using InnerBLAS
    const IB = InnerBLAS
    include(joinpath($(repr(@__DIR__)), "..", "bench", "budget_specializations.jl"))
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        A = ones(T, 9, 9); C = ones(T, 9, 9); P = ones(T, 64, 64); Q = ones(T, 64, 64)
        ws = zeros(UInt8, IB.gemm_workspace_size(T, 64, 64, 64))
        wsr = zeros(UInt8, IB.syrk_workspace_size(T, 64, 64))
        sided = IB.default_algorithm(IB.trsm!, P, Q)
        packs = IB.Sided(sided.left.packed, sided.right.packed)
        wst = zeros(UInt8, max(IB.trsm_workspace_size(T, 'L', 64, 64, packs),
                               IB.trsm_workspace_size(T, 'R', 64, 64, packs)))
        # Exercise the pass of 8 columns on all three layouts even when
        # the package image omits the wide tile, as on AArch64.
        if T <: Real
            wide = IB.gemm_profile(T, :avx512).unpacked
            k = 9
            for m in (64 ÷ sizeof(T), 64 ÷ sizeof(T) - 1)
                X, Y, Z = ones(T, m, k), ones(T, k, 8), zeros(T, m, 8)
                GC.@preserve X Y Z begin
                    x, y, z = IB.canonical_matrix(X), IB.canonical_matrix(Y), IB.canonical_matrix(Z)
                    for (a, b, c) in ((X, Y, Z), (x, Y, Z), (x, y, z))
                        IB.gemm_unpacked_blocks!(wide, k, IB.UnitStride(), IB.NoTrans(),
                                                 IB.NoTrans(), one(T), a, b, zero(T), c, m, 8, k)
                    end
                end
            end
        end
        # Exercise the wide short-row driver on both layouts even when
        # the host does not select the x86-64 schedule.
        if T === Float32
            short = IB.short_row_tile(wide, T)
            m, n, k = 1025, 8, 4
            X, Y, Z = ones(T, k, m), ones(T, k, n), zeros(T, m, n)
            IB.gemm_unpacked_blocks!(short, k, IB.UnitStride(), IB.Trans(), IB.NoTrans(),
                                     one(T), X, Y, zero(T), Z, m, n, k)
            GC.@preserve X Y Z begin
                x, y, z = IB.canonical_matrix(X), IB.canonical_matrix(Y), IB.canonical_matrix(Z)
                IB.gemm_unpacked_blocks!(short, k, IB.UnitStride(), IB.Trans(), IB.NoTrans(),
                                         one(T), x, y, zero(T), z, m, n, k)
            end
        end
        scalars = T <: Complex ? (one(real(T)), T(1, 1)) : (one(T),)
        for α in scalars, β in scalars
            for ta in ('N', 'T', 'C'), tb in ('N', 'T', 'C')
                IB.gemm!(ta, tb, α, A, A, β, C)
                IB.gemm!(ta, tb, α, P, P, β, Q, ws)
            end
            for uplo in ('U', 'L'), trans in ('N', 'T')
                IB.syrk!(uplo, trans, α, A, β, C)
                IB.syrk!(uplo, trans, α, P, β, Q, wsr)
            end
            if α isa Real && β isa Real
                for uplo in ('U', 'L'), trans in ('N', 'C')
                    IB.herk!(uplo, trans, α, A, β, C)
                    IB.herk!(uplo, trans, α, P, β, Q, wsr)
                end
            end
            for side in ('L', 'R'), uplo in ('U', 'L'), trans in ('N', 'T', 'C'),
                diag in ('U', 'N')

                IB.trsm!(side, uplo, trans, diag, α, A, C)
                IB.trsm!(side, uplo, trans, diag, α, P, Q, wst, packs)
            end
        end
    end
    names = (:gemm_unpacked_blocks!, :gemm_kernel!, :rank_k_blocks!, :rank_k_packed!,
             :gemm_tile!, :gemm_tile_edge!, :gemm_tile_lanes!, :gemm_tile_store!,
             :gemm_few_rows!)
    function wide_short_rows(name, params)
        if name === :gemm_unpacked_blocks!
            return params[2] === IB.Unpacked{16,4,6,2,4} &&
                   params[5] === IB.Trans && params[6] === IB.NoTrans
        end
        return name in (:gemm_tile!, :gemm_tile_lanes!) &&
               params[6] === IB.RowPanel{Float32,4} &&
               params[2] <: (IB.RegisterTile{W,R,N,2} where {W,R,N})
    end
    for mi in budget_specializations(InnerBLAS)
        mi.def isa Method && mi.def.name in names || continue
        params = mi.specTypes.parameters
        # Only the Packed method of gemm_kernel!, which the drivers reach
        # with canonical scalars; the other methods take the entry scalars.
        mi.def.name === :gemm_kernel! && !(params[2] <: IB.Packed) && continue
        scalars = [string(p) for p in params[2:end]
                   if p <: Union{AbstractFloat,Complex,IB.ScalarParts}]
        prefix = wide_short_rows(mi.def.name, params) ? "short " : ""
        println(prefix, mi.def.name, '\\t', join(scalars, ','))
        # The pass of 8 columns for outputs of few rows and the tiles of
        # one vector by 8 columns of a real type, which only the pass runs.
        if mi.def.name === :gemm_few_rows! ||
           any(p -> p <: Union{IB.RegisterTile{8,1,8,1},IB.RegisterTile{16,1,8,1}}, params) &&
           any(p -> p <: IB.ColumnPanel{<:Real}, params)
            println("pass\\t", mi.def.name, '\\t', join(params[2:end], ' '))
        end
    end
    """
    opts = Base.JLOptions()
    if opts.code_coverage != 0
        @info "skipped: code coverage changes the specializations"
        @test_skip false
    else
        cmd = `$(Base.julia_cmd()) --startup-file=no --project=$(Base.active_project())
               -e $script`
        lines = filter(!isempty, split(read(cmd, String), '\n'))
        passes = filter(startswith("pass\t"), lines)
        filter!(!startswith("pass\t"), lines)
        @test !isempty(lines)
        counts = Dict{String,Int}()
        bad = String[]
        for line in lines
            name, scalars = split(line, '\t')
            counts[name] = get(counts, name, 0) + 1
            types = split(scalars, ',')
            # The real type of each scalar argument, and its form.
            reals = unique(replace.(types, r"^InnerBLAS\.ScalarParts\{(.*)\}$" => s"\1",
                                    "ComplexF32" => "Float32", "ComplexF64" => "Float64"))
            forms = [startswith(t, "InnerBLAS.ScalarParts") ? :parts :
                     startswith(t, "Complex") ? :complex : :real for t in types]
            canonical = if name == "gemm_tile_store!"
                # The store splits the kinds: its scalars are the parts or
                # the real or complex scalar of one real type.
                length(reals) == 1
            else
                # The drivers and the other tiles take two scalars of one
                # form: the real type for a real element type, or its parts.
                length(types) == 2 && length(reals) == 1 && allequal(forms) &&
                forms[1] in (:real, :parts)
            end
            canonical || push!(bad, line)
        end
        @test isempty(bad)
        isempty(bad) || println("specializations with other scalars:\n", join(bad, '\n'))
        # Upper bounds on the counts after the workload on Julia 1.13 (the
        # measured counts): a lost canonicalization multiplies them. The
        # drivers count the views of the factorization workloads beside
        # the matrices: the trailing updates of potrf! on the lower and the
        # upper triangle of the four types for the rank-k drivers, and
        # those of getrf! for the product drivers, which also count the
        # symmetric views of the symm! and hemm! workload on either side, the
        # dense matrices in the workspace of its small orders on either side,
        # for the unpacked driver the copies of a transposed op(A) of the
        # workload's products, and the two products of each block of the
        # blocked geqrf!, on views of
        # A and on a matrix in the workspace, for each of its two panels. The
        # rank-k drivers, the masked tiles and their stores also count the
        # nine flag pairs of gemmt! in the package image, which syr2k! and
        # her2k! share, and the tiles count the symmetric panels of the
        # unpacked symm! and hemm! on either side. The bounded Float32 and
        # Float64 NEON right-TRSM and Fast left-transposed TRMM image calls
        # add 28 unpacked and 16 packed driver instances; their register tiles
        # reuse the existing specializations. The narrow tiles of several
        # vectors with A by columns (`narrow_vectors`) add 16 tiles and 8
        # stores for the real types and 32 tiles and 56 stores for the
        # complex types. The image calls of the compositions for Float32 and
        # Float64 run the drivers on canonical matrices (`CanonicalMatrix`),
        # the type of their operands and of the matrices in their byte
        # workspace, with one instance per element type and flags for all of
        # them. The Level 3 entries run views and matrices in a workspace on
        # the same type (`runs_canonical`), so that the views of the
        # factorizations and of the workload share these instances. The wide
        # tile of gemm! without an algorithm (`PLAIN_WIDE_TILE`) adds, for the
        # forms of gemm! in the image, 56 unpacked and 52 packed driver
        # instances, 434 tiles, 336 edges, 90 lane tiles and 880 stores. The
        # image call of `gemmw!` for Float64 with a workspace adds 8 packed
        # driver instances on its weighted operand, one per pair of flags
        # and flag of the weighted operand; its tiles are those of gemm!.
        # The pass of 8 columns for outputs of few rows (`gemm_few_rows!`),
        # which the forms of the wide tile with `op(A) = A` and `op(B) = B`
        # hold for Float32 and Float64, adds 2 tiles, 2 edges and 4 stores.
        # The pass has no bound here: its counts are exact below.
        bounds = Dict("gemm_unpacked_blocks!" => 128, "gemm_kernel!" => 152,
                      "rank_k_blocks!" => 46, "rank_k_packed!" => 50, "gemm_tile!" => 758,
                      "gemm_tile_edge!" => 542, "gemm_tile_lanes!" => 442,
                      "gemm_tile_store!" => 1608)
        for (name, bound) in bounds
            @test haskey(counts, name)
            @test get(counts, name, 0) <= bound
        end
        # Four-step Float32 row loads on the wide tile share the stores
        # above. The two drivers share 4, 2 and 1 vectors at widths 1:6
        # and 8, 4, 2 and 1 rows at widths 1 and 6. Only the full tile
        # and one vector need lane stores.
        @test get(counts, "short gemm_unpacked_blocks!", 0) == 2
        @test 0 < get(counts, "short gemm_tile!", 0) <= 3 * 6 + 4 * 2
        @test get(counts, "short gemm_tile_lanes!", 0) <= 2
        # Each real type has one instance per layout of the pass. All
        # three layouts share one whole tile and one masked tile.
        @test get(counts, "gemm_few_rows!", 0) == 6
        for (T, W) in (("Float32", 16), ("Float64", 8))
            tile = "pass\tgemm_few_rows!\tInnerBLAS.Unpacked{$W, 3, 8, 1, $W} "
            @test count(l -> startswith(l, tile) && occursin("{$T", l), passes) == 3
            for name in ("gemm_tile!", "gemm_tile_edge!")
                head = "pass\t$name\tInnerBLAS.RegisterTile{$W, 1, 8, 1} "
                @test count(l -> startswith(l, head) &&
                                 count("InnerBLAS.ColumnPanel{$T}", l) == 3, passes) == 1
            end
        end
        println("specializations after the workload: ",
                join(("$k $(counts[k])" for k in sort!(collect(keys(counts)))), ", "))
    end
end
