# The cross-cutting items generated from the kernel contract table
# (`KernelContracts`): rules that hold for every public kernel, and a
# meta-test that fails when a public kernel has no entry.

@testitem "contracts: every public kernel has an entry and the planned ones none" setup = [
    KernelContracts,
] begin
    const IB = InnerBLAS
    queries = (:default_algorithm, :default_width, :narrow_width, :rounding_depth,
               :underflow_weight, :gemv_workspace_size, :gemm_workspace_size, :gemm_profile,
               :measure_gemm_profile, :syrk_workspace_size, :trsm_workspace_size,
               :trmm_workspace_size, :trsv_workspace_size,
               :symv_workspace_size, :potrf_workspace_size, :getrf_workspace_size, :trtri_workspace_size, :potri_workspace_size, :potrs_workspace_size,
               :getrs_workspace_size,
               :geqrf_workspace_size, :vectorized_geqrf, :blocked_geqrf, :symm_workspace_size,
               :gemmt_workspace_size, :tuned_profile, :check_environment, :gemm_tiles,
               :trsm_left_tile, :gemm_row_block_bytes, :gemm_thresholds, :trsm_thresholds,
               :pack_b, :packed_b_size, :pack_triangle, :packed_triangle_size,
               :sycong_workspace_size, :gemmw_workspace_size, :syrkw_workspace_size,
               :pocong_workspace_size, :gemm3_workspace_size, :gemm3_order,
               :hegst_workspace_size, :gemm_pullback_workspace_size,
               :trsm_pullback_workspace_size, :symm_pullback_workspace_size,
               :syrk_pullback_workspace_size, :trmm_pullback_workspace_size,
               :potrf_pullback_workspace_size, :potrs_pullback_workspace_size,
               :getrf_pullback_workspace_size, :getrs_pullback_workspace_size,
               :trtri_pullback_workspace_size, :potri_pullback_workspace_size,
               :geqrf_pullback_workspace_size)
    public = filter(n -> getfield(IB, n) isa Function && !(n in queries), names(IB))
    @test Set(public) == Set(c.name for c in CONTRACTS)
    @test allunique(c.name for c in CONTRACTS)
    # Every public kernel has a docstring.
    for c in CONTRACTS
        @test Base.Docs.hasdoc(Base.Docs.Binding(IB, c.name))
    end
    # The planned kernels are not public, and their predicates exist where
    # they name one.
    for p in PLANNED
        @test !(p.name in names(IB)) && !isdefined(IB, p.name)
        p.predicate === :none || @test isdefined(IB, p.predicate)
        @test !isempty(p.decisions) && !isempty(p.contract)
    end
    @test allunique(p.name for p in PLANNED)
end

@testitem "contracts: abstract and union element types are rejected before any write" setup = [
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

@testitem "contracts: offset axes are rejected before any write" setup = [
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

@testitem "contracts: the default algorithm has the documented family" setup = [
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

@testitem "contracts: the default algorithm from element types alone" setup = [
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

@testitem "contracts: a workspace smaller than the query is rejected before any write" setup = [
    KernelContracts, TestUtils,
] begin
    const IB = InnerBLAS
    for c in CONTRACTS, T in (Float64, ComplexF32)
        c.workspace === nothing && continue
        a = c.arrays(T)
        bytes = c.workspace(T, a)
        @test bytes >= 0
        if bytes > 0
            before = copy(a[c.output])
            @test_throws ArgumentError c.callws(a, zeros(UInt8, bytes - 1))
            @test bits_equal(a[c.output], before)
        end
        # The call with the queried workspace gives the bits of the call
        # without one.
        expected = c.call(c.arrays(T), nothing)
        @test bits_equal(c.callws(a, zeros(UInt8, bytes)), expected)
    end
end

@testitem "contracts: the support predicates of the families" begin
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
