using Test, InnerBLAS
const IB = InnerBLAS

@testset "Tuned: fresh-process first calls" begin
    @test (@atomic IB.TUNED_PROFILES.f64().profile) === nothing
    # Concurrent first calls wait for one measurement and get the same profile.
    profiles = fetch.([Threads.@spawn IB.tuned_profile(Float64) for _ in 1:4])
    same_profile(p, q) = typeof(p) === typeof(q) &&
                         all(name -> getfield(p, name) === getfield(q, name),
                             fieldnames(typeof(p)))
    @test all(p -> same_profile(p, profiles[1]), profiles)
    @test same_profile(IB.tuned_profile(Float64), profiles[1])
    p = profiles[1]
    @test p.register_file === :measured
    @test p.packed isa IB.Packed && p.packed.kc == IB.PROFILE_KC
    @test p.bysize isa IB.BySize
    # The triangle orders are those of the threshold family when the measured
    # tile is the first tile of `:avx512`, and none with every other tile.
    family = IB.measured_threshold_file(nothing, :avx512)
    @test p.bysize.triangle_orders ===
          (IB.first_avx512_tile(p.unpacked, Float64) ? IB.triangle_orders(Float64, family) :
           (1:0))
    # The block rules of the products on a triangle and of the symmetric
    # products likewise; the rule of the left `trmm!` holds with every tile.
    entry = IB.packed_blocks(Float64, family)
    fitted_tile = IB.first_avx512_tile(p.packed, Float64)
    @test p.bysize.triangle_blocks === (fitted_tile ? entry.triangle : IB.PackedBlocks())
    @test p.bysize.symmetric_blocks === (fitted_tile ? entry.symmetric : IB.PackedBlocks())
    @test p.bysize.left_blocks === entry.left
    @test p.trsm isa IB.Sided &&
          (p.trsm.right.unpacked, p.trsm.right.packed) === (p.unpacked, p.packed)
    # Other element types: the reference kernel.
    @test IB.tuned_profile(BigFloat).bysize === IB.Reference()
    @test IB.tuned_algorithm(zeros(Float32, 1), zeros(Float64, 1)) === IB.Reference()
    @test IB.tuned_algorithm(zeros(1), zeros(1)) === p.bysize
end
