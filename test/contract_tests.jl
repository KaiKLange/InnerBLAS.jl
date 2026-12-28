# The cross-cutting items generated from the kernel contract table
# (`KernelContracts`): rules that hold for every public kernel, and a
# meta-test that fails when a public kernel has no entry.

@testitem "contracts: every public kernel has an entry" tags = [:contracts] setup = [
    KernelContracts,
] begin
    const IB = InnerBLAS
    queries = (:default_algorithm, :default_width, :narrow_width, :rounding_depth,
               :underflow_weight, :storage_roundings, :gemv_workspace_size,
               :gemv_batch_workspace_size, :gemm_workspace_size, :gemm_profile,
               :measure_gemm_profile, :measure_structured_profile,
               :syrk_workspace_size, :trsm_workspace_size,
               :trmm_workspace_size, :trsv_workspace_size,
               :symv_workspace_size, :syr_workspace_size, :potrf_workspace_size, :getrf_workspace_size, :trtri_workspace_size, :potri_workspace_size, :potrs_workspace_size,
               :getrs_workspace_size,
               :geqrf_workspace_size, :vectorized_geqrf, :blocked_geqrf, :symm_workspace_size,
               :gemmt_workspace_size, :tuned_profile, :check_environment, :gemm_tiles,
               :task_workspace,
               :trsm_left_tile, :gemm_row_block_bytes, :gemm_thresholds, :trsm_thresholds,
               :packed_blocks, :triangle_orders, :pack_b, :packed_b_size, :pack_triangle,
               :packed_triangle_size,
               :sycong_workspace_size, :sy2cong_workspace_size, :gemmw_workspace_size,
               :syrkw_workspace_size,
               :pocong_workspace_size, :gemm3_workspace_size, :gemm3_order,
               :hegst_workspace_size, :gemm_pullback_workspace_size,
               :trsm_pullback_workspace_size, :symm_pullback_workspace_size,
               :syrk_pullback_workspace_size, :trmm_pullback_workspace_size,
               :potrf_pullback_workspace_size, :potrs_pullback_workspace_size,
               :getrf_pullback_workspace_size, :getrs_pullback_workspace_size,
               :trtri_pullback_workspace_size, :potri_pullback_workspace_size,
               :geqrf_pullback_workspace_size)
    # Forms that forward to a kernel of the table with the bits of its flag
    # form, tested with that kernel.
    wrappers = (:congruence!,)
    # A workspace query under the name of another kernel of its family is a
    # second binding of the query of the list.
    second_name(n) = nameof(getfield(IB, n)) !== n
    @test all(n -> nameof(getfield(IB, n)) in queries,
              filter(n -> getfield(IB, n) isa Function && second_name(n), names(IB)))
    public = filter(n -> getfield(IB, n) isa Function && !second_name(n) && !(n in queries) &&
                         !(n in wrappers), names(IB))
    @test Set(public) == Set(c.name for c in CONTRACTS)
    @test allunique(c.name for c in CONTRACTS)
    # Every public kernel has a docstring.
    for c in CONTRACTS
        @test Base.Docs.hasdoc(Base.Docs.Binding(IB, c.name))
    end

    # Check the README against the local Documenter sources, even before
    # the reference site for a new kernel has been published.
    root = joinpath(@__DIR__, "..")
    readme = readlines(joinpath(root, "README.md"))
    pages = joinpath(root, "doc", "src", "reference")
    reference = "https://kaiklange.github.io/InnerBLAS.jl/dev/reference/"
    targets = Dict{String,String}()
    for page in readdir(pages)
        endswith(page, ".md") || continue
        url = reference * first(splitext(page)) * "/#InnerBLAS."
        text = read(joinpath(pages, page), String)
        for block in eachmatch(r"```@docs\r?\n(.*?)```"s, text)
            for name in split(block[1], r"\r?\n"; keepempty=false)
                targets[name] = url * name
            end
        end
    end
    for name in string.([public; wrappers...])
        @test any(line -> occursin("[`$name`][$name]", line), readme)
        @test "[$name]: $(targets[name])" in readme
    end
end

@testitem "contracts: abstract and union element types are rejected before any write" tags = [:contracts] setup = [
    KernelContracts, TestUtils,
] begin
    const IB = InnerBLAS
    for c in array_contracts(), E in (Real, Union{Float32,Float64}, Number)
        a = c.arrays(Float64)
        for key in keys(a)
            # One array of an abstract or union element type, with the
            # others concrete: the entry rejects it before any write. An
            # integer array, the pivots, takes its values as floats, which
            # every element type here holds.
            wide = Array{E}(float.(a[key]))
            before = c.output === nothing ? nothing : copy(a[c.output])
            @test_throws ArgumentError call_with(c, a, key, wide)
            c.output === nothing || @test bits_equal(a[c.output], before)
            @test wide == a[key]
        end
    end
end

# Each array of a call compiles the entry point for one more view type, which
# is nearly all the time of these items: the default suite shifts one array of
# every kernel, its position rotating over the kernels so that every position
# occurs, and the sweep shifts every array of every kernel.
@testitem "contracts: offset axes are rejected before any write" tags = [:contracts] setup = [
    KernelContracts, TestUtils,
] begin
    const IB = InnerBLAS
    positions = Set{Int}()
    for (i, c) in enumerate(array_contracts())
        a = c.arrays(Float64)
        p = mod1(i, length(a))
        push!(positions, p)
        @test offset_axes_rejected(c, a, keys(a)[p])
    end
    @test issubset(1:3, positions)
end

@testitem "contracts: offset axes of every array are rejected before any write" tags = [:sweep, :contracts] setup = [
    KernelContracts, TestUtils,
] begin
    const IB = InnerBLAS
    for c in array_contracts()
        a = c.arrays(Float64)
        for key in keys(a)
            @test offset_axes_rejected(c, a, key)
        end
    end
end

@testitem "contracts: the default algorithm has the documented family" tags = [:contracts] setup = [
    KernelContracts,
] begin
    const IB = InnerBLAS
    for c in CONTRACTS
        for T in (Float32, Float64, ComplexF32, ComplexF64)
            @test default(c, c.arrays(T)) isa c.family
        end
        # Other element types take the reference, and so do mixed types.
        c.name === :rotg && continue
        for T in (Float16, BigFloat, Int)
            @test default(c, c.arrays(T)) === IB.Reference()
        end
        # Mixed element types of the numeric arrays; an integer array,
        # the pivots, is not one of them.
        a = c.arrays(Float64)
        numeric = [k for k in keys(a) if !(eltype(a[k]) <: Integer)]
        length(numeric) >= 2 || continue
        k = first(numeric)
        mixed = merge(a, NamedTuple{(k,)}((Float32.(a[k]),)))
        @test default(c, mixed) === IB.Reference()
    end
end

@testitem "contracts: the default algorithm from element types alone" tags = [:contracts] setup = [
    KernelContracts,
] begin
    const IB = InnerBLAS
    for c in CONTRACTS
        c.name === :rotg && continue
        f = getfield(IB, c.name)
        for T in (Float32, Float64, ComplexF32, ComplexF64, Float16, BigFloat, Int)
            @test IB.default_algorithm(f, T) === default(c, c.arrays(T))
        end
    end
    # One type per array argument, in the order of the kernel's arguments.
    @test IB.default_algorithm(IB.gemv!, Float64, Float64, Float64) ===
          IB.default_algorithm(IB.gemv!, Float64)
    @test IB.default_algorithm(IB.gemv!, Float64, Float32, Float64) === IB.Reference()
    @test IB.default_algorithm(IB.getrf!, Float64, Int) === IB.default_algorithm(IB.getrf!, Float64)
    @test IB.default_algorithm(IB.getrs!, ComplexF32, Int, ComplexF32) ===
          IB.default_algorithm(IB.getrs!, ComplexF32)
    @test IB.default_algorithm(IB.ger!, Float32, Float32, Float64) === IB.Reference()
    @test_throws ArgumentError IB.default_algorithm(IB.gemm!, Float64, Float64)
    @test IB.default_algorithm(IB.rotg, Float64) === IB.Reference()
    @test IB.default_algorithm(IB.congruence!, ComplexF32) ===
          IB.default_algorithm(IB.sycong!, ComplexF32)
    @test_throws ArgumentError IB.default_algorithm(sin, Float64)
    @test_throws ArgumentError IB.rounding_depth(sin, IB.Reference(), Float64, 3)
    @test_throws ArgumentError IB.rounding_depth(IB.asum, IB.Reference(), Float64, 3, 4)
    # The profile of the defaults.
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        p = IB.gemm_profile(T, :default)
        @test p.register_file === :default
        @test p.bysize === IB.default_algorithm(IB.gemm!, T)
        @test p.trsm === IB.default_algorithm(IB.trsm!, T)
        @test p.unpacked === p.bysize.unpacked && p.packed === p.bysize.packed
    end
    @test IB.gemm_profile(BigFloat, :default).bysize === IB.Reference()
end

# Float64 in the default suite; the second element type compiles every entry
# point again and runs with the sweeps.
@testitem "contracts: a workspace smaller than the query is rejected before any write" tags = [:contracts] setup = [
    KernelContracts,
] begin
    check_small_workspace(Float64)
end

@testitem "contracts: a workspace smaller than the query is rejected before any write, ComplexF32" tags = [:sweep, :contracts] setup = [
    KernelContracts,
] begin
    check_small_workspace(ComplexF32)
end

@testitem "contracts: the support predicates of the families" tags = [:contracts] begin
    const IB = InnerBLAS
    for T in (Float32, Float64, ComplexF32, ComplexF64, Float16, ComplexF16)
        @test IB.solve_supported(T) && IB.norm_supported(T) && IB.rotg_supported(T)
        @test IB.factorization_supported(T)
    end
    for T in (BigFloat, Complex{BigFloat})
        @test IB.solve_supported(T) && IB.norm_supported(T) && IB.rotg_supported(T)
        # Higher precisions wait for their contracts.
        @test !IB.factorization_supported(T)
    end
    for T in (Int, Int8, Complex{Int}, Rational{Int})
        @test !IB.solve_supported(T) && !IB.rotg_supported(T)
        @test IB.norm_supported(T) && !IB.factorization_supported(T)
    end
    @test !IB.factorization_supported(Union{Float32,Float64}) && !IB.factorization_supported(Real)
    @test_throws ArgumentError IB.throw_factorization_type(:potrf!, Int)
end

# Arrays that a kernel only reads may alias each other: every pair of read-only
# arrays of one type and size, the second replaced by the first, gives the bits
# of the call with a copy, also with the queried workspace. The written arrays
# are the output and those that the call changes.
@testitem "contracts: read-only arrays may alias each other" tags = [:contracts] setup = [
    KernelContracts,
] begin
    check_readonly_aliasing(Float64)
end

# The second element type compiles every entry point again and runs with the
# sweeps.
@testitem "contracts: read-only arrays may alias each other, ComplexF64" tags = [:sweep, :contracts] setup = [
    KernelContracts,
] begin
    check_readonly_aliasing(ComplexF64)
end

@testitem "contracts: read-only aliasing at tile and packed sizes" tags = [:contracts] setup = [TestUtils] begin
    using LinearAlgebra, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261102)
    for T in (Float64, ComplexF32, ComplexF64)
        n, p = 67, 133
        A, U, C = randn(rng, T, p, p), randn(rng, T, p, n), randn(rng, T, n, n)
        G, H = randn(rng, T, p, p), Matrix(Hermitian(randn(rng, T, p, p)))
        x = randn(rng, T, p)
        tc = T <: Complex ? 'C' : 'T'
        packed = IB.default_algorithm(IB.gemm!, T).packed
        for alg in (nothing, packed, IB.Fast())
            # These calls of Fast take no selection by address, so the copies
            # give its bits as well.
            algs = alg === nothing ? () : (alg,)
            for order in ('L', 'R')
                ws = zeros(UInt8, IB.gemm3_workspace_size(T, order, n, p, p, n, algs...))
                C1, C2 = copy(C), copy(C)
                IB.gemm3!(order, tc, 'N', 0.5, U, A, U, 0.25, C1, ws, algs...)
                IB.gemm3!(order, tc, 'N', 0.5, U, A, copy(U), 0.25, C2, ws, algs...)
                @test bits_equal(C1, C2)
            end
            ws = zeros(UInt8, IB.gemm_workspace_size(T, p, p, p, algs...))
            G1, G2 = copy(G), copy(G)
            IB.gemm!('N', tc, 0.5, A, A, 0.25, G1, ws, algs...)
            IB.gemm!('N', tc, 0.5, A, copy(A), 0.25, G2, ws, algs...)
            @test bits_equal(G1, G2)
            alg === packed && continue
            ws = zeros(UInt8, IB.syrk_workspace_size(T, p, p, algs...))
            rank_2k! = T <: Complex ? IB.her2k! : IB.syr2k!
            H1, H2 = copy(H), copy(H)
            rank_2k!('L', 'N', 0.5, A, A, 0.25, H1, ws, algs...)
            rank_2k!('L', 'N', 0.5, A, copy(A), 0.25, H2, ws, algs...)
            @test bits_equal(H1, H2)
            ws = zeros(UInt8, IB.symm_workspace_size(T, 'L', p, p, algs...))
            G1, G2 = copy(G), copy(G)
            IB.hemm!('L', 'U', 0.5, H, H, 0.25, G1, ws, algs...)
            IB.hemm!('L', 'U', 0.5, H, copy(H), 0.25, G2, ws, algs...)
            @test bits_equal(G1, G2)
            # x is a column of the matrix it multiplies.
            y1, y2 = copy(x), copy(x)
            IB.gemv!('N', 0.5, G, view(G, :, 3), 0.25, y1, algs...)
            IB.gemv!('N', 0.5, G, G[:, 3], 0.25, y2, algs...)
            @test bits_equal(y1, y2)
            G1, G2 = copy(G), copy(G)
            IB.gerc!(0.5, x, x, G1, algs...)
            IB.gerc!(0.5, x, copy(x), G2, algs...)
            @test bits_equal(G1, G2)
        end
        # The pair of bases of the two-sided congruence.
        sy2! = T <: Complex ? IB.he2cong! : IB.sy2cong!
        ws = zeros(UInt8, IB.sy2cong_workspace_size(T, tc, p, n))
        C1, C2 = copy(C), copy(C)
        sy2!('L', tc, 'U', 0.5, H, U, U, 0.25, C1, ws)
        sy2!('L', tc, 'U', 0.5, H, U, copy(U), 0.25, C2, ws)
        @test bits_equal(C1, C2)
    end
end

# The items below apply one rule of section 1 of the design to every entry
# of the table, with Float64 in the default suite. A second element type
# compiles every entry point again and runs with the sweeps.

# AllocCheck compiles each call apart from the package image, which is the
# time of these items.
@testitem "contracts: the default algorithm with a workspace allocates nothing" tags = [:contracts, :allocation] setup = [
    KernelContracts,
] begin
    check_allocations(Float64)
end

@testitem "contracts: the default algorithm with a workspace allocates nothing, Float32" tags = [:sweep, :contracts, :allocation] setup = [
    KernelContracts,
] begin
    check_allocations(Float32)
end

@testitem "contracts: the default algorithm with a workspace allocates nothing, ComplexF32" tags = [:sweep, :contracts, :allocation] setup = [
    KernelContracts,
] begin
    check_allocations(ComplexF32)
end

@testitem "contracts: the default algorithm with a workspace allocates nothing, ComplexF64" tags = [:sweep, :contracts, :allocation] setup = [
    KernelContracts,
] begin
    check_allocations(ComplexF64)
end

# A code-generation check on dense arrays, as the items of `entry_tests.jl`:
# the entry point of each form of the call, without an algorithm, with the
# default algorithm, and with a workspace and the default algorithm, sets up
# no GC frame, so that a small call pays for none. The forms below set one
# up, because they pass views to kernels that are compiled out of line, and
# a view holds a reference to its array, which the caller keeps in a frame:
# the batch kernels pass the columns of the batch, and the compositions and
# the QR pullback the part of the workspace after their intermediates.
# Coverage instrumentation can itself introduce GC frames.
@testitem "contracts: entry points set up no GC frame" skip=(Base.JLOptions().code_coverage != 0) tags = [:contracts] setup = [
    KernelContracts,
] begin
    frames = Dict(:ger_batch! => [:plain, :algorithm], :gerc_batch! => [:plain, :algorithm],
                  :trsv_batch! => [:algorithm], :nrm2_batch! => [:plain, :algorithm],
                  :pocong! => [:algorithm], :gemm3! => [:algorithm], :gemmw! => [:algorithm],
                  :geqrf_pullback! => [:algorithm])
    for T in (Float64, ComplexF32), c in CONTRACTS
        @testset "$(c.name) $T" begin
            @test issubset(gc_frames(c, T), get(frames, c.name, Symbol[]))
        end
    end
end

@testitem "contracts: concurrent calls give the bits of the call alone" tags = [:contracts] setup = [
    KernelContracts,
] begin
    check_concurrent_calls(Float64)
end

@testitem "contracts: concurrent calls give the bits of the call alone, ComplexF32" tags = [:sweep, :contracts] setup = [
    KernelContracts,
] begin
    check_concurrent_calls(ComplexF32)
end

@testitem "contracts: exceptional values take the classes of the reference" tags = [:contracts] setup = [
    KernelContracts,
] begin
    check_exceptional_values(Float64)
end

@testitem "contracts: exceptional values take the classes of the reference, ComplexF64" tags = [:sweep, :contracts] setup = [
    KernelContracts,
] begin
    check_exceptional_values(ComplexF64)
end

@testitem "contracts: scalars of other types give the bits of the converted scalars" tags = [:contracts] setup = [
    KernelContracts,
] begin
    check_scalar_conversion(Float64)
end

@testitem "contracts: scalars of other types give the bits of the converted scalars, ComplexF32" tags = [:sweep, :contracts] setup = [
    KernelContracts,
] begin
    check_scalar_conversion(ComplexF32)
end

@testitem "contracts: a call without an algorithm runs Fast, and a pullback its default" tags = [:contracts] setup = [
    KernelContracts,
] begin
    check_plain_calls(Float64)
end

@testitem "contracts: a call without an algorithm runs Fast, and a pullback its default, ComplexF64" tags = [:sweep, :contracts] setup = [
    KernelContracts,
] begin
    check_plain_calls(ComplexF64)
end

# The operand catalogue: operands that are reinterpretations of a real or
# complex array, a `Memory`, views with the step -1 and, for the arrays that
# a call only reads, views with the step 0 give the bits of the call on
# `Array`s. Each kind compiles an entry point again, about 5 s per kernel
# with bounds checks: the default suite takes every third kernel with one
# kind, rotating over the kinds, and every array of the call of that kind;
# the sweeps take every kernel and kind, also for one array at a time beside
# `Array`s, ComplexF64, for which a reinterpretation has unit stride, and
# AllocCheck on the operands of every kind for Float64 and on the
# reinterpretations for ComplexF64. The catalogue of ComplexF32 and
# AllocCheck on the other kinds for ComplexF64 passed on 2026-11-20 and are
# not items: they took 111 of the 425 minutes of the sweeps.
@testitem "contracts: operand catalogue" tags = [:contracts] setup = [KernelContracts] begin
    kinds(i) = i % 3 == 1 ? (OPERAND_KINDS[mod1(cld(i, 3), length(OPERAND_KINDS))],) : ()
    check_operands(Float64, kinds)
end

# One kind and element type per item: an item of every kind compiles for
# longer than the limit of 30 minutes of an item.
@testitem "contracts: operand catalogue, reinterpreted, every array" tags = [:sweep, :contracts] setup = [
    KernelContracts,
] begin
    check_operands(Float64, _ -> (:reinterpreted,); each=true)
end

@testitem "contracts: operand catalogue, memory, every array" tags = [:sweep, :contracts] setup = [
    KernelContracts,
] begin
    check_operands(Float64, _ -> (:memory,); each=true)
end

@testitem "contracts: operand catalogue, reversed, every array" tags = [:sweep, :contracts] setup = [
    KernelContracts,
] begin
    check_operands(Float64, _ -> (:reversed,); each=true)
end

@testitem "contracts: operand catalogue, zero stride, every array" tags = [:sweep, :contracts] setup = [
    KernelContracts,
] begin
    check_operands(Float64, _ -> (:zero_stride,); each=true)
end

@testitem "contracts: operand catalogue, reinterpreted, ComplexF64" tags = [:sweep, :contracts] setup = [
    KernelContracts,
] begin
    check_operands(ComplexF64, _ -> (:reinterpreted,))
end

@testitem "contracts: operand catalogue, memory, ComplexF64" tags = [:sweep, :contracts] setup = [
    KernelContracts,
] begin
    check_operands(ComplexF64, _ -> (:memory,))
end

@testitem "contracts: operand catalogue, reversed, ComplexF64" tags = [:sweep, :contracts] setup = [
    KernelContracts,
] begin
    check_operands(ComplexF64, _ -> (:reversed,))
end

@testitem "contracts: operand catalogue, zero stride, ComplexF64" tags = [:sweep, :contracts] setup = [
    KernelContracts,
] begin
    check_operands(ComplexF64, _ -> (:zero_stride,))
end

# AllocCheck on the operands of one kind per item, which bounds the memory
# of the compilation.
@testitem "contracts: operand catalogue, allocation, reinterpreted" tags = [:sweep, :contracts, :allocation] setup = [
    KernelContracts,
] begin
    check_operand_allocations(Float64, _ -> (:reinterpreted,))
end

@testitem "contracts: operand catalogue, allocation, memory" tags = [:sweep, :contracts, :allocation] setup = [
    KernelContracts,
] begin
    check_operand_allocations(Float64, _ -> (:memory,))
end

@testitem "contracts: operand catalogue, allocation, reversed" tags = [:sweep, :contracts, :allocation] setup = [
    KernelContracts,
] begin
    check_operand_allocations(Float64, _ -> (:reversed,))
end

@testitem "contracts: operand catalogue, allocation, zero stride" tags = [:sweep, :contracts, :allocation] setup = [
    KernelContracts,
] begin
    check_operand_allocations(Float64, _ -> (:zero_stride,))
end

@testitem "contracts: operand catalogue, allocation, reinterpreted ComplexF64" tags = [:sweep, :contracts, :allocation] setup = [
    KernelContracts,
] begin
    check_operand_allocations(ComplexF64, _ -> (:reinterpreted,))
end

# The arrays that a call only reads lie on read-only pages in a subprocess,
# which a store to one of them fails with a `ReadOnlyMemoryError`.
@testitem "contracts: kernels do not write the arrays that they read" tags = [:contracts, :guard] begin
    if Sys.islinux() || Sys.isapple()
        script = joinpath(@__DIR__, "support", "readonly_operand_checks.jl")
        project = dirname(Base.active_project())
        cmd = `$(Base.julia_cmd()) --startup-file=no --project=$project $script Float64`
        @test success(pipeline(cmd; stdout=stdout, stderr=stderr))
    else
        @test_skip "guard pages require Linux or macOS"
    end
end

@testitem "contracts: kernels do not write the arrays that they read, other types" tags = [:sweep, :contracts, :guard] begin
    if Sys.islinux() || Sys.isapple()
        script = joinpath(@__DIR__, "support", "readonly_operand_checks.jl")
        project = dirname(Base.active_project())
        cmd = `$(Base.julia_cmd()) --startup-file=no --project=$project $script Float32 ComplexF32 ComplexF64`
        @test success(pipeline(cmd; stdout=stdout, stderr=stderr))
    else
        @test_skip "guard pages require Linux or macOS"
    end
end

# The register budget of design section 3 for the register tiles: the
# accumulators of a tile, `R` vectors of `W` lanes of the real type by `NR`
# columns, and twice that for a complex type, whose parts take a vector
# each, take at most three quarters of the register file: 384 of the 512
# bytes of AVX2 (16 registers of 32 bytes) and of NEON (32 of 16 bytes),
# which is also the budget of the defaults, and 1536 of the 2048 bytes of
# AVX-512 (32 of 64 bytes). The check covers every tile of the tables,
# of the profiles and of the default algorithm of every kernel. The one
# exception is the right `trsm!` tile of the complex NEON profiles, 2
# vectors by 4 columns, 512 bytes.
@testitem "contracts: register tiles meet the register budget" tags = [:contracts] setup = [
    KernelContracts,
] begin
    const IB = InnerBLAS
    budgets = (default=384, avx2=384, neon=384, avx512=1536)
    exceptions = Dict((:neon, ComplexF32) => [(8, 2, 4)], (:neon, ComplexF64) => [(4, 2, 4)])
    tiles!(out, ::Union{IB.Unpacked{W,R,NR},IB.Packed{W,R,NR}}) where {W,R,NR} =
        push!(out, (W, R, NR))
    tiles!(out, x::Union{IB.Algorithm,IB.GemmProfile}) =
        (foreach(i -> tiles!(out, getfield(x, i)), 1:nfields(x)); out)
    tiles!(out, x) = out
    bytes(T, (W, R, NR)) = W * sizeof(real(T)) * R * NR * (T <: Complex ? 2 : 1)
    table(T, (vector_bytes, R, NR)) = (vector_bytes ÷ sizeof(real(T)), R, NR)
    types = (Float32, Float64, ComplexF32, ComplexF64)
    for T in types
        part = T <: Complex ? :complex : :real
        @testset "defaults $T" begin
            found = unique(mapreduce(c -> tiles!(Any[], default(c, c.arrays(T))), vcat, CONTRACTS))
            push!(found, table(T, IB.BUDGET_TILES[part]), table(T, IB.TRSM_RIGHT_TILES[part]))
            T <: Complex && push!(found, table(T, IB.TRSM_RIGHT_TILES.complex_packed))
            @test length(found) >= 2
            @test all(t -> bytes(T, t) <= budgets.default, found)
        end
        for file in keys(budgets)
            @testset "$file $T" begin
                found = unique(tiles!(Any[], IB.gemm_profile(T, file)))
                if file !== :default
                    append!(found, map(t -> table(T, t), IB.GEMM_TILES[file][part]))
                    push!(found, table(T, IB.TRSM_LEFT_TILES[file][part]))
                end
                over = filter(t -> bytes(T, t) > budgets[file], unique(found))
                @test over == get(exceptions, (file, T), [])
            end
        end
    end
    # The check sees a tile over the budget.
    @test bytes(Float64, (8, 2, 6)) == 768 && bytes(ComplexF32, (8, 1, 6)) == 384
    @test tiles!(Any[], IB.Blocked(64, IB.default_gemm(Float64), IB.default_trsm(Float64),
                                   IB.Reference())) != []
end

# An array that a call writes must have elements of its own: the kernels
# write the elements of an output in an order that the algorithm and the
# layout decide, so a view with the step 0 has no result to define.
@testitem "contracts: a written array whose elements share memory is rejected" tags = [:contracts] setup = [
    KernelContracts,
] begin
    check_shared_outputs(Float64)
end

# The test is of the elements that the written array selects: a view of one
# element along the dimension with the step 0 has elements of its own.
@testitem "contracts: a written range is rejected before any store" tags = [:contracts] setup = [
    KernelContracts,
] begin
    check_read_only_outputs(Float64)
    const IB = InnerBLAS
    # Wrappers of a range, and an integer range.
    @test_throws ArgumentError IB.scal!(2, 1:4)
    @test_throws ArgumentError IB.axpy!(2.0, ones(4), view(1.0:8.0, 1:2:8))
    @test_throws ArgumentError IB.gemv!('N', 1.0, ones(2, 2), ones(2), 0.0,
                                        vec(transpose(1.0:2.0)))
    @test_throws ArgumentError IB.copy!(1.0:3.0, ones(3))
    # A range that a kernel only reads is an operand like any other.
    @test IB.dot(1.0:4.0, ones(4)) == 10
end

@testitem "contracts: a written view of a view with the step 0 is tested by its own elements" tags = [:contracts] begin
    const IB = InnerBLAS
    M = reshape(collect(1.0:12.0), 3, 4)
    rows = view(M, StepRangeLen(2, 0, 3), :)       # three times row 2
    columns = view(M, :, StepRangeLen(3, 0, 4))    # four times column 3
    @test IB.shares_elements(rows) && IB.shares_elements(columns)
    @test !IB.shares_elements(view(rows, 2:2, :))
    @test !IB.shares_elements(view(rows, 2, :))
    @test !IB.shares_elements(view(rows, 3:3, 2:3))
    @test IB.shares_elements(view(rows, 2:3, :))
    @test IB.shares_elements(view(rows, 1:2:3, 2))
    @test !IB.shares_elements(view(rows, 1:0, :))
    @test !IB.shares_elements(view(columns, :, 4))
    @test IB.shares_elements(view(columns, 1, :))
    @test IB.shares_elements(view(view(columns, 2:3, :), :, 1:2))
    @test !IB.shares_elements(view(view(columns, 2:3, 2:2), :, 1))
    @test IB.shares_elements(view(view(M, :, 2:3), StepRangeLen(1, 0, 2), :))
    @test !IB.shares_elements(view(M, StepRangeLen(1, 0, 1), :))
    @test !IB.shares_elements(view(M, 3:-1:1, 1:2:3))
    before = copy(M)
    for c in (transpose(rows), adjoint(rows), PermutedDimsArray(rows, (2, 1)), view(M, [1, 1], :))
        @test_throws ArgumentError IB.gemm!('N', 'N', 1., ones(size(c, 1), 1),
                                            ones(1, size(c, 2)), 0., c, IB.Reference())
        @test M == before
    end
    ydistinct = view(vec(rows), 1:3:length(rows))
    IB.axpy!(1., ones(length(ydistinct)), ydistinct, IB.Reference())
    @test ydistinct == before[2, :] .+ 1
    copyto!(M, before)
    # Reinterpreting each selected cell changes its value type but keeps its address.
    IB.fill!(reinterpret(Int64, ydistinct), reinterpret(Int64, -2.0))
    expected = copy(before)
    expected[2, :] .= -2.0
    @test M == expected
    duplicate = reinterpret(Int64, view(vec(rows), 1:4))
    @test_throws ArgumentError IB.fill!(duplicate, Int64(0))
    @test M == expected
    copyto!(M, before)
    # A linear index, a reshape and a reinterpretation.
    repeated = view(collect(1.0:4.0), StepRangeLen(2, 0, 4))
    @test IB.shares_elements(reshape(repeated, 2, 2))
    @test IB.shares_elements(view(reshape(repeated, 2, 2), :, 1))
    @test !IB.shares_elements(view(reshape(repeated, 2, 2), 1:1, 2))
    @test IB.shares_elements(view(rows, 1:2))
    @test !IB.shares_elements(view(rows, 5:5))
    @test IB.shares_elements(reinterpret(Int64, repeated))
    @test !IB.shares_elements(reshape(view(M, :, 2), 3, 1))

    # The kernels write such a view and reject the one that repeats.
    x = [1.0, 2.0, 3.0, 4.0]
    y = view(rows, 2:2, :)
    IB.axpy!(2.0, x, vec(y))
    @test M[2, :] == [2, 5, 8, 11] .+ 2 .* x
    @test M[[1, 3], :] == [1 4 7 10; 3 6 9 12]
    C = view(rows, 3:3, 1:2)
    IB.gemm!('N', 'N', 1.0, [1.0 2.0], [1.0 0.0; 0.0 1.0], 0.0, C)
    @test M[2, 1:2] == [1.0, 2.0]
    @test_throws ArgumentError IB.axpy!(2.0, [1.0, 2.0], view(rows, 1:2, 1))
    @test_throws ArgumentError IB.gemm!('N', 'N', 1.0, ones(2, 1), ones(1, 4), 0.0,
                                        view(rows, 1:2, :))
end

@testitem "contracts: a written array whose elements share memory is rejected, ComplexF64" tags = [:sweep, :contracts] setup = [
    KernelContracts,
] begin
    check_shared_outputs(ComplexF64)
end

@testitem "contracts: indexed outputs detect duplicates without allocation" tags = [:contracts, :allocation] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    function check_indices(indices)
        y = view(zeros(length(indices)), indices)
        expected = !allunique(indices)
        @test IB.shares_elements(y) == expected
        @test (@allocated IB.shares_elements(y)) == 0
        if y isa AbstractVector && !expected
            x = ones(length(y))
            IB.axpy!(1, x, y, IB.Reference())
            @test (@allocated IB.axpy!(1, x, y, IB.Reference())) == 0
            @test all(==(2), y)
        end
    end
    for indices in ([1, 2, 3, 4], [4, 3, 2, 1], [3, 1, 4, 2], [4, 3, 3, 1],
                    [4, 1, 3, 4], [1 4; 2 3], [1 4; 2 1])
        check_indices(indices)
    end
    indices = randperm(StableRNG(1832), 70_000)
    check_indices(indices)
    indices[end] = first(indices)
    check_indices(indices)
    extreme = repeat([typemax(Int), typemin(Int)], 40)
    @test IB.repeats_index(extreme)

    indices32 = Int32.(randperm(StableRNG(1833), 8192))
    @test !IB.repeats_index(indices32)
    indices32[1] = last(indices32)
    @test IB.repeats_index(indices32)

    # Sparse indices in no order take a bounded number of passes: the search
    # of 50,000 indices spread over 10^12 values took seconds with one
    # window of consecutive values per pass, and takes milliseconds.
    rng = StableRNG(1834)
    for n in (64, 1000, 1025, 50_000)
        sparse = unique(rand(rng, 1:10^12, n))
        @test !IB.repeats_index(sparse)
        @test (@allocated IB.repeats_index(sparse)) == 0
        n == 50_000 && @test (@elapsed IB.repeats_index(sparse)) < 2
        sparse[end ÷ 2] = sparse[end]
        @test IB.repeats_index(sparse)
    end
    # A dense block, sparse values beyond it, and the extreme values.
    mixed = shuffle!(rng, vcat(1:40_000, unique(rand(rng, 10^6:10^12, 3000)),
                               [typemax(Int), typemin(Int), -1]))
    @test !IB.repeats_index(mixed)
    @test IB.repeats_index(push!(mixed, -1))
    for T in (Int8, UInt8, Int16, UInt64)
        wide = T === UInt64 ? unique(rand(rng, T, 3000)) :
               collect(typemin(T):typemax(T))[1:min(end, 3000)]
        shuffle!(rng, wide)
        @test !IB.repeats_index(wide)
        @test IB.repeats_index(push!(copy(wide), wide[7]))
    end
    # The table on its own, for both scratch sizes and the key of an empty slot.
    for words in (512, 4096), T in (Int64, UInt64)
        scratch = zeros(UInt64, words)
        values = shuffle!(rng, push!(unique(rand(rng, T, 5000)), -1 % T))
        unique!(values)
        GC.@preserve scratch begin
            @test !IB.repeats_in_table(pointer(scratch), words, values, typemin(T),
                                       length(values))
            push!(values, -1 % T)
            @test IB.repeats_in_table(pointer(scratch), words, values, typemin(T),
                                      length(values))
        end
    end
end

@testitem "contracts: algorithm families accept or explicitly reject each kernel" tags = [:contracts, :sweep] setup = [
    KernelContracts, TestUtils,
] begin
    using InteractiveUtils: subtypes
    const IB = InnerBLAS
    pin_tuned_profiles!()
    T = Float64
    gemm = IB.default_algorithm(IB.gemm!, T)
    inverse = IB.default_algorithm(IB.potri!, zeros(T, 0, 0))
    algorithms = (IB.Reference(), IB.Fast(), IB.Tuned(), IB.Widened{T}(IB.Reference()),
                  IB.Checked(), IB.Saturating(), IB.Vectorized{4,1}(), IB.Streaming{4,1}(64),
                  IB.Nrm2Sequential{4,1}(), gemm, gemm.packed, gemm.unpacked,
                  IB.Sided(gemm, gemm), IB.Split(gemm), IB.vectorized_geqrf(T), inverse,
                  IB.Masked{4,1}(), IB.Interleaved{4,1}(), IB.Peeled{4,1}(),
                  IB.BlockedTrsv{4,1}(), IB.FusedSymv{4,2}(),
                  IB.TransposedLauum(inverse), IB.UnblockedInverse(inverse))
    families = Set(t for t in subtypes(IB.Algorithm) if parentmodule(t) === IB)
    @test Set(Base.typename(typeof(a)).wrapper for a in algorithms) == families
    agrees(x, y) = isequal(x, y)
    agrees(x::Number, y::Number) = x ≈ y
    agrees(x::AbstractArray, y::AbstractArray) = x ≈ y
    agrees(x::Tuple, y::Tuple) = length(x) == length(y) && all(map(agrees, x, y))
    agrees(x::IB.SumOfSquares, y::IB.SumOfSquares) = IB.nrm2(x) ≈ IB.nrm2(y)
    ws = KernelContracts.scratch()
    for c in CONTRACTS
        original = c.arrays(T)
        oracle = deepcopy(original)
        result = call(c, oracle)
        @testset "$(c.name) $(nameof(typeof(alg)))" for alg in algorithms
            a = deepcopy(original)
            # A workspace lets a supported packed or blocked method execute.
            # Unsupported combinations must report the error before writing.
            try
                got = if c.workspace === nothing
                    call(c, a, alg)
                else
                    call_ws(c, a, ws, alg)
                end
                @test agrees(got, result)
                @test agrees(values(a), values(oracle))
            catch e
                @test e isa ArgumentError
                @test isequal(a, original)
            end
        end
    end
end
