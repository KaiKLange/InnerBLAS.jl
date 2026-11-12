# The cross-cutting items generated from the kernel contract table
# (`KernelContracts`): rules that hold for every public kernel, and a
# meta-test that fails when a public kernel has no entry.

@testitem "contracts: every public kernel has an entry" tags = [:contracts] setup = [
    KernelContracts,
] begin
    const IB = InnerBLAS
    queries = (:default_algorithm, :default_width, :narrow_width, :rounding_depth,
               :underflow_weight, :storage_roundings, :gemv_workspace_size,
               :gemm_workspace_size, :gemm_profile,
               :measure_gemm_profile, :syrk_workspace_size, :trsm_workspace_size,
               :trmm_workspace_size, :trsv_workspace_size,
               :symv_workspace_size, :syr_workspace_size, :potrf_workspace_size, :getrf_workspace_size, :trtri_workspace_size, :potri_workspace_size, :potrs_workspace_size,
               :getrs_workspace_size,
               :geqrf_workspace_size, :vectorized_geqrf, :blocked_geqrf, :symm_workspace_size,
               :gemmt_workspace_size, :tuned_profile, :check_environment, :gemm_tiles,
               :task_workspace,
               :trsm_left_tile, :gemm_row_block_bytes, :gemm_thresholds, :trsm_thresholds,
               :pack_b, :packed_b_size, :pack_triangle, :packed_triangle_size,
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
    public = filter(n -> getfield(IB, n) isa Function && !(n in queries) && !(n in wrappers),
                    names(IB))
    @test Set(public) == Set(c.name for c in CONTRACTS)
    @test allunique(c.name for c in CONTRACTS)
    # Every public kernel has a docstring.
    for c in CONTRACTS
        @test Base.Docs.hasdoc(Base.Docs.Binding(IB, c.name))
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

@testitem "contracts: offset axes are rejected before any write" tags = [:contracts] setup = [
    KernelContracts, TestUtils,
] begin
    const IB = InnerBLAS
    for c in array_contracts()
        a = c.arrays(Float64)
        for key in keys(a)
            v = a[key]
            shifted = view(v, Base.IdentityUnitRange(2:size(v, 1)),
                           ntuple(_ -> Colon(), ndims(v) - 1)...)
            @test Base.has_offset_axes(shifted)
            before = c.output === nothing ? nothing : copy(a[c.output])
            @test_throws ArgumentError call_with(c, a, key, shifted)
            c.output === nothing || @test bits_equal(a[c.output], before)
        end
    end
end

@testitem "contracts: the default algorithm has the documented family" tags = [:contracts] setup = [
    KernelContracts,
] begin
    const IB = InnerBLAS
    for c in CONTRACTS
        for T in (Float32, Float64, ComplexF32, ComplexF64)
            @test c.default(c.arrays(T)) isa c.family
        end
        # Other element types take the reference, and so do mixed types.
        c.name === :rotg && continue
        for T in (Float16, BigFloat, Int)
            @test c.default(c.arrays(T)) === IB.Reference()
        end
        # Mixed element types of the numeric arrays; an integer array,
        # the pivots, is not one of them.
        a = c.arrays(Float64)
        numeric = [k for k in keys(a) if !(eltype(a[k]) <: Integer)]
        length(numeric) >= 2 || continue
        k = first(numeric)
        mixed = merge(a, NamedTuple{(k,)}((Float32.(a[k]),)))
        @test c.default(mixed) === IB.Reference()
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
            @test IB.default_algorithm(f, T) === c.default(c.arrays(T))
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
    @test_throws MethodError IB.default_algorithm(IB.rotg, Float64)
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

@testitem "contracts: a workspace smaller than the query is rejected before any write" tags = [:contracts] setup = [
    KernelContracts, TestUtils,
] begin
    const IB = InnerBLAS
    for c in CONTRACTS, T in (Float64, ComplexF32)
        c.workspace === nothing && continue
        a = c.arrays(T)
        alg = c.default(a)
        bytes = c.workspace(T, a, alg)
        @test bytes >= 0
        if bytes > 0
            before = copy(a[c.output])
            @test_throws ArgumentError c.callws(a, zeros(UInt8, bytes - 1), alg)
            @test bits_equal(a[c.output], before)
        end
        # The call with the queried workspace gives the bits of the call
        # without one.
        expected = c.call(c.arrays(T), alg)
        @test bits_equal(c.callws(a, zeros(UInt8, bytes), alg), expected)
    end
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
    KernelContracts, TestUtils,
] begin
    const IB = InnerBLAS
    same(x::Tuple, y::Tuple) = length(x) == length(y) && all(map(same, x, y))
    same(x::Union{Number,AbstractArray}, y::Union{Number,AbstractArray}) = bits_equal(x, y)
    same(x, y) = isequal(x, y)
    shared_with(a, k1, k2, value) = merge(a, NamedTuple{(k2,)}((value,)))
    covered = Set{Symbol}()
    for c in array_contracts(), T in (Float64, ComplexF64)
        a = c.arrays(T)
        b = deepcopy(a)
        c.call(b, nothing)
        written = [k for k in keys(a) if k === c.output || !same(a[k], b[k])]
        readonly = [k for k in keys(a) if !(k in written)]
        for k1 in readonly, k2 in readonly
            k1 === k2 && continue
            typeof(a[k1]) === typeof(a[k2]) && size(a[k1]) == size(a[k2]) || continue
            push!(covered, c.name)
            for usews in (false, c.workspace !== nothing)
                s = deepcopy(a)
                s = shared_with(s, k1, k2, s[k1])
                d = deepcopy(a)
                d = shared_with(d, k1, k2, copy(d[k1]))
                alg = c.default(a)
                go(x) = usews ? c.callws(x, zeros(UInt8, c.workspace(T, x, alg)), alg) :
                        c.call(x, alg)
                @test same(go(s), go(d))
                for k in written
                    @test same(s[k], d[k])
                end
                # The shared array is read only.
                @test same(s[k1], a[k1])
            end
        end
    end
    # The kernels whose read-only arrays the table builds with one type and size.
    @test issubset([:dot, :ger!, :gerc!, :syr2!, :her2!, :gemm!, :gemmt!, :syr2k!,
                    :her2k!, :symm!, :hemm!, :sycong!, :sy2cong!, :he2cong!, :gemm3!, :gemmw!],
                   covered)
end

# The same at sizes that take the tiles, the packed drivers and the split
# congruence, with the default, a packed algorithm and Fast with a workspace.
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
