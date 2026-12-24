# Harness checks use the standard library and InnerBLAS. They cover parsing,
# records, case ownership, performance models, accuracy checks and small
# calibration sweeps. End-to-end timing runs use the benchmark environment.

@testsetup module Harness
const BENCH = joinpath(@__DIR__, "..", "bench")
include(joinpath(BENCH, "common.jl"))
include(joinpath(BENCH, "model.jl"))
include(joinpath(BENCH, "backends.jl"))
include(joinpath(BENCH, "kernels.jl"))
include(joinpath(BENCH, "check.jl"))
include(joinpath(BENCH, "rounds.jl"))
include(joinpath(BENCH, "calibration.jl"))

# These backends differ only on one worker, so a main-thread check cannot
# detect their allocation or failure.
mutable struct AllocatingBackend <: Backend
    thread::Int
    saved::Vector{Float64}
end
function bl_dot(b::AllocatingBackend, conjugate::Bool, x, y)
    Threads.threadid() == b.thread && (b.saved = collect(x))
    return InnerBLAS.dotc(x, y)
end
# Counts the calls, and the calls whose output differs from the restored one.
mutable struct CountingBackend <: Backend
    @atomic calls::Int
    @atomic changed::Int
end
function call!(b::CountingBackend, c::Case{AxpyKernel}, ops)
    @atomic b.calls += 1
    ops.y == ops.y0 || (@atomic b.changed += 1)
    return bl_axpy!(InnerBLASBackend(), c.alpha, ops.x, ops.y)
end
struct FailingBackend <: Backend
    thread::Int
end
bl_gemv!(::FailingBackend, args...) = bl_gemv!(InnerBLASBackend(), args...)
bl_axpy!(::FailingBackend, args...) = bl_axpy!(InnerBLASBackend(), args...)
bl_nrm2(::FailingBackend, args...) = bl_nrm2(InnerBLASBackend(), args...)
function bl_dot(b::FailingBackend, conjugate::Bool, x, y)
    Threads.threadid() == b.thread && error("worker failed")
    return InnerBLAS.dotc(x, y)
end

# A calibration dictionary with round numbers: one cache level of 1 MiB shared
# by two callers, and memory.
function synthetic_calibration()
    fma = Dict{String,Any}("peak_gflops_per_caller" => Dict("1" => 10.0, "2" => 10.0))
    bw(x) = Dict("sum" => x, "copy" => x / 2, "update" => x / 3, "scale" => x / 3,
                 "fill" => x / 4)
    return Dict{String,Any}(
        "fma" => Dict("Float64" => fma, "Float32" => fma),
        "levels" => [Dict{String,Any}("name" => "L2", "bytes" => 2^20, "shared_by" => 2)],
        "level_bandwidth" => Dict("1" => Dict("L2" => bw(100.0), "memory" => bw(10.0)),
                                  "2" => Dict("L2" => bw(50.0), "memory" => bw(5.0))),
        # A sweep of the sum for one caller only: 100 GB/s up to 512 KiB, then
        # 10 GB/s from 8 MiB.
        "bandwidth" => Dict("1" => Dict("sum" => [[4096, 100.0], [2^19, 100.0],
                                                  [2^23, 10.0]])),
        "t_min" => 50e-9)
end
end

@testitem "harness: arguments and record names" tags = [:other] setup = [Harness] begin
    using .Harness
    d = Dict{String,Any}("quick" => false, "seconds" => 0.1, "rounds" => 30,
                         "eltypes" => ["Float64"], "out" => "x")
    p = Harness.parse_args(["level1", "--quick", "--seconds=0.5", "openblas",
                            "--eltypes=Float32,ComplexF64", "--rounds=3"],
                           ["suite", "backend"], d)
    @test p["suite"] == "level1" && p["backend"] == "openblas"
    @test p["quick"] === true && p["seconds"] == 0.5 && p["rounds"] === 3
    @test p["eltypes"] == ["Float32", "ComplexF64"] && p["out"] == "x"
    @test_throws ErrorException Harness.parse_args(["a", "--nope=1"], ["suite"], d)
    @test_throws ErrorException Harness.parse_args(String[], ["suite"], d)
    @test_throws ErrorException Harness.parse_args(["a", "--seconds"], ["suite"], d)
    path = Harness.record_path("level1", "openblas", 4, "0123456789abcdef"; dir="/tmp/r",
                               cpu="cpu", date=Harness.Date(2026, 9, 26))
    @test path == joinpath("/tmp/r", "level1_cpu_20260926_openblas_c4_01234567.toml")
    @test Harness.parse_size("48K") == 48 * 1024 && Harness.parse_size("30M") == 30 * 2^20
    @test Harness.cpu_list_length("0-3,8-11") == 8 && Harness.cpu_list_length("5") == 1
    # SMT siblings share a core: CPUs 0 and 8 are one core, 1 and 9 another.
    mktempdir() do root
        for (cpu, core) in ((0, 0), (1, 1), (8, 0), (9, 1))
            dir = mkpath(joinpath(root, "cpu$cpu", "topology"))
            write(joinpath(dir, "core_id"), "$core\n")
            write(joinpath(dir, "physical_package_id"), "0\n")
        end
        @test Harness.cores_in_cpu_list("0,8"; root) == 1
        @test Harness.cores_in_cpu_list("0-1,8-9"; root) == 2
        @test Harness.cores_in_cpu_list("0,5"; root) == 2
    end
    levels = Harness.cache_levels()
    @test all(l -> l["bytes"] > 0 && l["shared_by"] >= 1, levels)
    @test Harness.cache_line_bytes() in (32, 64, 128, 256)
    # The partitions of the loaded image, read from its header, when the
    # tests load InnerBLAS from a package image and `nm` can read its symbols.
    # The package builds its image with one image thread (src/precompile.jl):
    # one partition on Julia 1.13; Julia 1.14 divides the module by its size.
    threads = Harness.image_threads()
    origin = get(Base.pkgorigins, Base.PkgId(InnerBLAS), nothing)
    if origin !== nothing && origin.cachepath !== nothing && Sys.which("nm") !== nothing
        if VERSION < v"1.14-"
            @test threads == 1
        else
            @test 1 <= threads <= max(Sys.CPU_THREADS, 1024)
        end
    else
        @test threads == 0
    end
end

@testitem "harness: performance model" tags = [:other] setup = [Harness] begin
    using .Harness
    m = Harness.Machine(Harness.synthetic_calibration())
    @test m.peak["Float64"][1] == 1e10 && m.t_min == 50e-9
    @test Harness.holding_level(m, 2^20, 1) == "L2"
    @test Harness.holding_level(m, 2^20, 2) == "memory"
    @test Harness.holding_level(m, 2^19, 4) == "L2"
    # A read of 1 MiB from L2 at 100 GB/s with 2 Mflop at 10 GF/s: 10.5 µs vs 200 µs.
    r = Harness.roofline(m; flops=2e6, bytes=2^20, footprint=2^20, realtype="Float64",
                         kind="sum", callers=1)
    @test r.level == "L2" && r.t_roof ≈ 2e6 / 1e10
    @test Harness.performance_class(r.t_roof, r.intensity, r.ridge, m.t_min) == "compute"
    r = Harness.roofline(m; flops=1e3, bytes=2^20, footprint=2^20, realtype="Float64",
                         kind="update", callers=3)
    @test r.level == "memory" && r.bandwidth == 5e9 / 3 && r.peak == 1e10
    @test Harness.performance_class(r.t_roof, r.intensity, r.ridge, m.t_min) == "bandwidth"
    @test Harness.performance_class(1e-8, 1.0, 0.5, m.t_min) == "latency"
    # The sweep gives the bandwidth at the working-set size, interpolated in
    # the logarithm of the size: 2 MiB lies halfway between 512 KiB and 8 MiB.
    @test Harness.bandwidth_at(m, 1, "sum", 2^18) == 1e11
    @test Harness.bandwidth_at(m, 1, "sum", 2^21) ≈ 55e9
    @test Harness.bandwidth_at(m, 1, "sum", 2^30) == 1e10
    @test Harness.bandwidth_at(m, 1, "copy", 2^21) === nothing
    r = Harness.roofline(m; flops=0, bytes=2^21, footprint=2^21, realtype="Float64",
                         kind="sum", callers=1)
    @test r.level == "memory" && r.bandwidth ≈ 55e9
    # Without a sweep of the kind, the level's value.
    r = Harness.roofline(m; flops=0, bytes=2^21, footprint=2^21, realtype="Float64",
                         kind="copy", callers=1)
    @test r.bandwidth == 5e9
    u = eps(Float64) / 2
    @test Harness.check_flag(10, u) == "ok"
    @test Harness.check_flag(10, u; justified=false) == "diagnostic"
    @test Harness.check_flag(2^52, u) == "loose"
    @test Harness.check_flag(2^53, u) == "inconclusive"
    @test Harness.gamma_prob(100, u, 6.0) ≈ 6 * 10 * u rtol = 1e-6
    @test Harness.prob_failure(10, u, 6.0) ≈ 20 * exp(-18) rtol = 1e-6
    @test Harness.prob_failure(10^12, u, 1.0) == 1
    @test Harness.median([3, 1, 2]) == 2 && Harness.median([4, 1, 2, 3]) == 2.5
    @test Harness.median([1.0 4.0; 3.0 2.0]) == 2.5
    # Three callers at 10 µs and one at 1 ms per call: a synchronized round
    # lasts 1 ms per call, so at most 4000 calls per second complete.
    times = repeat([1e-5 1e-5 1e-5 1e-3], 5)
    s = Harness.rounds_summary(times)
    @test s.calls_per_second ≈ 4000 && s.slowest_median == 1e-3
    @test s.seconds_min == 1e-5 && s.seconds_median == 1e-5
    # The throughput is the median of the rounds' throughputs, not the
    # callers divided by the median slowest time: with an even number of
    # rounds the two differ.
    s = Harness.rounds_summary([1e-3 1e-3; 3e-3 3e-3])
    @test s.calls_per_second ≈ (2000 + 2000 / 3) / 2 && s.slowest_median == 2e-3
end

@testitem "harness: cases and counts" tags = [:other] setup = [Harness] begin
    using .Harness, Random, StableRNGs
    rng = StableRNG(70)
    c = Harness.Case(Harness.DotKernel(true), ComplexF64, 0, 5; stride=2, offset=1)
    ops = Harness.make_operands(c, rng)
    @test length(ops.x) == 5 && stride(ops.x, 1) == 2 && parentindices(ops.x)[1][1] == 2
    @test Harness.kernel_name(c) == "dotc" && !Harness.reads_output(c)
    k = Harness.counts(c; line=64)
    @test k.flops == 40 && k.bytes == 160 && k.modeled_bytes == 320 && k.kind == "sum"
    @test Harness.case_fields(c)["eltype"] == "ComplexF64"
    a = Harness.Case(Harness.AxpyKernel(), Float32, 0, 4; alpha=0.5)
    @test a.alpha === 0.5f0 && Harness.reads_output(a)
    ops = Harness.make_operands(a, rng)
    y = copy(ops.y)
    ops.y .= 0
    Harness.restore!(a, ops)
    @test ops.y == y
    v = view(zeros(9), 2:2:8)
    w = Harness.layout_copy(v)
    @test parentindices(w) == parentindices(v) && parent(w) !== parent(v)
    s = Harness.Case(Harness.SwapKernel(), ComplexF32, 0, 6; stride=2)
    ops = Harness.make_operands(s, rng)
    @test Harness.kernel_name(s) == "swap!" && Harness.reads_output(s)
    @test Harness.counts(s).bytes == 4 * 6 * 8 && Harness.counts(s).flops == 0
    Harness.call!(Harness.InnerBLASBackend(), s, ops)
    Harness.restore!(s, ops)
    @test ops.x == ops.x0 && ops.y == ops.y0
    copies = Harness.with_output_copy(s, ops)
    @test parent(copies.x) !== parent(ops.x) && parent(copies.y) !== parent(ops.y)
    # A copy of a stride-2 view copies its parent: 11 elements for 6.
    @test length(parent(ops.x)) == 11
    @test Harness.output_bytes(s, ops) == 2 * 11 * sizeof(ComplexF32)
    r = Harness.Case(Harness.RotKernel(), ComplexF64, 0, 5; stride=2, alpha=0.6,
                     beta=0.48 - 0.64im)
    ops = Harness.make_operands(r, rng)
    @test Harness.kernel_name(r) == "rot!" && Harness.reads_output(r)
    @test Harness.counts(r).bytes == 4 * 5 * 16 && Harness.counts(r).flops == 20 * 5
    Harness.call!(Harness.InnerBLASBackend(), r, ops)
    @test ops.x != ops.x0
    Harness.restore!(r, ops)
    @test ops.x == ops.x0 && ops.y == ops.y0
    @test Harness.output_bytes(r, ops) == 2 * 9 * sizeof(ComplexF64)
    a = Harness.Case(Harness.AxpyKernel(), Float64, 0, 7)
    @test Harness.output_bytes(a, Harness.make_operands(a, rng)) == 7 * 8
    # The flops of iamax: one addition per complex key, none for a real one.
    @test Harness.counts(Harness.Case(Harness.IamaxKernel(), Float64, 0, 10)).flops == 0
    @test Harness.counts(Harness.Case(Harness.IamaxKernel(), ComplexF32, 0, 10)).flops == 10
    @test Harness.counts(Harness.Case(Harness.AsumKernel(), ComplexF32, 0, 10)).flops == 20
    # Complex data with real or complex scalars, counted as for scal! and rot!.
    flops(k, T; kw...) = Harness.counts(Harness.Case(k, T, 0, 10; kw...)).flops
    @test flops(Harness.AxpyKernel(), ComplexF64; alpha=2.0) == 40
    @test flops(Harness.AxpyKernel(), ComplexF64; alpha=2.0 + 1im) == 80
    @test flops(Harness.AxpyKernel(), Float64; alpha=2.0) == 20
    @test flops(Harness.AxpbyKernel(), ComplexF64; alpha=2.0, beta=0.5) == 60
    @test flops(Harness.AxpbyKernel(), ComplexF64; alpha=2.0im, beta=0.5) == 100
    @test flops(Harness.AxpbyKernel(), ComplexF64; alpha=2.0im, beta=0.5im) == 140
    ab = Harness.Case(Harness.AxpbyKernel(), Float64, 0, 4; alpha=0.5, beta=0.0)
    @test !Harness.reads_output(ab) && Harness.counts(ab).bytes == 2 * 4 * 8
    # With β = 0 the operation is y = αx: one product and one term per element.
    @test Harness.counts(ab).flops == 4 && Harness.counts(ab).terms == 4
    @test flops(Harness.AxpbyKernel(), ComplexF64; alpha=2.0im, beta=0.0) == 60
    g = Harness.Case(Harness.GemvKernel('T'), Float64, 3, 7; alpha=0.7, beta=0.0)
    ops = Harness.make_operands(g, rng)
    @test size(ops.A) == (7, 3) && length(ops.x) == 7 && length(ops.y) == 3
    @test !Harness.reads_output(g)
    @test Harness.counts(g).bytes == (21 + 7 + 3) * 8
    r = Harness.Case(Harness.GerKernel(false), Float64, 3, 7; alpha=0.7)
    ops = Harness.make_operands(r, rng)
    @test size(ops.A) == (3, 7) && Harness.reads_output(r)
    @test Harness.counts(r).bytes == (2 * 21 + 3 + 7) * 8 && Harness.counts(r).flops == 42
    # A product: C is m × n, op(A) m × k; the workspace of the default packs a
    # product of 64 rows and columns.
    p = Harness.Case(Harness.GemmKernel('T', 'N', 5), Float64, 3, 7; alpha=0.7, beta=0.5)
    ops = Harness.make_operands(p, rng)
    @test size(ops.A) == (5, 3) && size(ops.B) == (5, 7) && size(ops.y) == (3, 7)
    @test Harness.kernel_name(p) == "gemm!" && Harness.reads_output(p)
    @test Harness.counts(p).flops == 2 * 3 * 7 * 5
    @test Harness.counts(p).bytes == (15 + 35 + 2 * 21) * 8
    @test Harness.case_fields(p)["k"] == 5 && Harness.case_fields(p)["transA"] == "T"
    big = Harness.Case(Harness.GemmKernel('N', 'N', 64), ComplexF32, 64, 64)
    @test length(Harness.make_operands(big, rng).ws) ==
          InnerBLAS.gemm_workspace_size(ComplexF32, 64, 64, 64) > 0
    @test !Harness.reads_output(big) && Harness.counts(big).flops == 8 * 64^3
    # The gemm suite: every pair of flags, with conjugation for complex types.
    suite = Module()
    Core.eval(suite, :(const Case = $(Harness.Case); const GemmKernel = $(Harness.GemmKernel)))
    Base.include(suite, joinpath(Harness.BENCH, "suites", "gemm.jl"))
    list = Base.invokelatest(suite.cases; quick=true, eltypes=[Float64, ComplexF32])
    @test all(c -> c.kernel isa Harness.GemmKernel, list)
    @test length(unique((Harness.eltype_of(c), c.kernel.transA, c.kernel.transB)
                        for c in list)) == 4 + 9
    # A rank-k update: C is n × n, op(A) n × k; herk! of a complex type
    # starts from a real diagonal.
    u = Harness.Case(Harness.SyrkKernel(true, 'U', 'C', 5), ComplexF64, 3, 3; beta=0.5)
    ops = Harness.make_operands(u, rng)
    @test size(ops.A) == (5, 3) && size(ops.y) == (3, 3)
    @test all(i -> iszero(imag(ops.y[i, i])), 1:3)
    @test Harness.kernel_name(u) == "herk!" && Harness.reads_output(u)
    @test Harness.counts(u).flops == 8 * 6 * 5 && Harness.counts(u).bytes == (15 + 12) * 16
    @test Harness.case_fields(u)["uplo"] == "U" && Harness.case_fields(u)["k"] == 5
    # The product of one triangle: C is n × n, op(A) n × k and op(B) k × n.
    g = Harness.Case(Harness.GemmtKernel('L', 'T', 'N', 5), Float64, 3, 3; beta=0.5)
    ops = Harness.make_operands(g, rng)
    @test size(ops.A) == (5, 3) && size(ops.B) == (5, 3) && size(ops.y) == (3, 3)
    @test Harness.kernel_name(g) == "gemmt!" && Harness.reads_output(g)
    @test Harness.counts(g).flops == 2 * 6 * 5 && Harness.counts(g).bytes == (30 + 12) * 8
    @test Harness.case_fields(g)["transA"] == "T" && Harness.case_fields(g)["k"] == 5
    for backend in (Harness.InnerBLASBackend(), Harness.OpenBLASBackend()),
        (ta, tb, uplo) in (('N', 'N', 'U'), ('T', 'C', 'L'), ('C', 'T', 'U'))

        c = Harness.Case(Harness.GemmtKernel(uplo, ta, tb, 9), ComplexF64, 12, 12;
                         alpha=0.5 + 0.25im, beta=-1.0)
        ops = Harness.make_operands(c, rng)
        @test Harness.check(backend, c, ops, Harness.call!(backend, c, ops)).passed
    end
    # The rank-2k update, against the library with its stated conjugations.
    for backend in (Harness.InnerBLASBackend(), Harness.OpenBLASBackend()),
        (herm, trans, T) in ((false, 'N', Float64), (false, 'T', ComplexF32),
                             (true, 'N', ComplexF64), (true, 'C', ComplexF64))

        c = Harness.Case(Harness.Syr2kKernel(herm, 'U', trans, 7), T, 10, 10;
                         alpha=T <: Complex ? 0.5 + 0.25im : 0.5, beta=-1.0)
        ops = Harness.make_operands(c, rng)
        @test Harness.check(backend, c, ops, Harness.call!(backend, c, ops)).passed
    end
    # The triangular inverse: the residual on both triangles, a result with a
    # changed element of the other triangle fails, and so does a wrong
    # element of the stored one.
    t = Harness.Case(Harness.TrtriKernel('L', 'N'), Float64, 9, 9)
    @test Harness.kernel_name(t) == "trtri!" && Harness.reads_output(t)
    @test Harness.case_fields(t)["uplo"] == "L" && Harness.case_fields(t)["diag"] == "N"
    @test Harness.counts(t).flops == 2 * 9^3 ÷ 6
    for backend in (Harness.InnerBLASBackend(), Harness.OpenBLASBackend()),
        (uplo, diag, T) in (('U', 'N', Float64), ('L', 'U', ComplexF32), ('L', 'N', ComplexF64))

        c = Harness.Case(Harness.TrtriKernel(uplo, diag), T, 70, 70)
        ops = Harness.make_operands(c, rng)
        r = Harness.call!(backend, c, ops)
        @test Harness.check(backend, c, ops, r).passed
        bad = copy(r)
        bad[uplo == 'U' ? 70 : 1, uplo == 'U' ? 1 : 70] += 1
        @test !Harness.check(backend, c, ops, bad).passed
        bad = copy(r)
        bad[uplo == 'U' ? 1 : 70, uplo == 'U' ? 70 : 1] *= 2
        @test !Harness.check(backend, c, ops, bad).passed
    end
    # The inverse from a Cholesky factor: both steps on both triangles, and
    # a wrong element of the stored triangle fails.
    for backend in (Harness.InnerBLASBackend(), Harness.OpenBLASBackend()),
        (uplo, T) in (('U', Float64), ('L', ComplexF32), ('U', ComplexF64))

        c = Harness.Case(Harness.PotriKernel(uplo), T, 70, 70)
        @test Harness.kernel_name(c) == "potri!"
        ops = Harness.make_operands(c, rng)
        r = Harness.call!(backend, c, ops)
        @test Harness.check(backend, c, ops, r).passed
        bad = copy(r)
        bad[1, 1] *= 2
        @test !Harness.check(backend, c, ops, bad).passed
    end
    # A profile whose trtri! takes a workspace that the default does not:
    # the check of the inverse sizes the workspace of that step for it.
    let T = ComplexF64, n = 256
        profile = InnerBLAS.gemm_profile(T, :avx512)
        backend = Harness.InnerBLASBackend{:tuned}((; ComplexF64=profile))
        c = Harness.Case(Harness.PotriKernel('U'), T, n, n)
        ops = Harness.backend_operands(backend, c, Harness.make_operands(c, rng))
        @test InnerBLAS.trtri_workspace_size(T, n, InnerBLAS.Fast(profile)) > length(ops.wst)
        @test Harness.check(backend, c, ops, Harness.call!(backend, c, ops)).passed
    end
    # The solves with a factorization: the residual against the factors for
    # every flag, and a wrong element of the solution fails.
    for backend in (Harness.InnerBLASBackend(), Harness.OpenBLASBackend()),
        (kernel, T) in ((Harness.PotrsKernel('U'), Float64), (Harness.PotrsKernel('L'), ComplexF32),
                        (Harness.GetrsKernel('N'), Float64), (Harness.GetrsKernel('T'), ComplexF64),
                        (Harness.GetrsKernel('C'), ComplexF32))

        c = Harness.Case(kernel, T, 70, 5)
        ops = Harness.make_operands(c, rng)
        r = Harness.call!(backend, c, ops)
        @test Harness.check(backend, c, ops, r).passed
        bad = copy(r)
        bad[1, 1] += 1
        @test !Harness.check(backend, c, ops, bad).passed
    end
    # A solution that underflows to zero: the factor 2^500 and the
    # right-hand side 2^-100 give 2^-1100, whose correctly rounded value is
    # zero; the residual 2^-100 is within the underflow term, which scales
    # with the factors. A wrong nonzero solution fails.
    for uplo in ('U', 'L')
        c = Harness.Case(Harness.PotrsKernel(uplo), Float64, 1, 1)
        ops = (; A=fill(2.0^500, 1, 1), B=fill(2.0^-100, 1, 1), B0=fill(2.0^-100, 1, 1),
               ws=UInt8[])
        r = Harness.call!(Harness.InnerBLASBackend(), c, ops)
        @test r == zeros(1, 1)
        @test Harness.check(Harness.InnerBLASBackend(), c, ops, r).passed
        @test !Harness.check(Harness.InnerBLASBackend(), c, ops, fill(1e-300, 1, 1)).passed
    end
    suite = Module()
    Core.eval(suite, :(const Case = $(Harness.Case); const SyrkKernel = $(Harness.SyrkKernel);
                       const GemmtKernel = $(Harness.GemmtKernel);
                       const Syr2kKernel = $(Harness.Syr2kKernel)))
    Base.include(suite, joinpath(Harness.BENCH, "suites", "syrk.jl"))
    list = Base.invokelatest(suite.cases; quick=true, eltypes=[Float64, ComplexF32])
    rank_k = filter(c -> c.kernel isa Harness.SyrkKernel, list)
    @test length(unique((Harness.kernel_name(c), Harness.eltype_of(c), c.kernel.trans)
                        for c in rank_k)) == 2 + 4
    @test length(unique((Harness.kernel_name(c), Harness.eltype_of(c), c.kernel.trans)
                        for c in list if c.kernel isa Harness.Syr2kKernel)) == 2 + 4
    products = filter(c -> c.kernel isa Harness.GemmtKernel, list)
    @test length(unique((Harness.eltype_of(c), c.kernel.transA, c.kernel.transB)
                        for c in products)) == 4 + 9
    comp = Harness.Case(Harness.ComposedKernel(4), Float64, 16, 3)
    ops = Harness.make_operands(comp, rng; callers=2)
    @test size(ops.H) == (3, 4) && ops.callers == 2
    @test_throws ErrorException Harness.make_operands(
        Harness.Case(Harness.ComposedKernel(5), Float64, 16, 3), rng)
end

@testitem "harness: concurrent timing checks every worker" tags = [:other, :allocation] setup = [Harness] begin
    using .Harness, Random, StableRNGs
    c = Harness.Case(Harness.DotKernel(true), Float64, 0, 8)
    make = () -> Harness.make_operands(c, StableRNG(17))
    @test_throws ArgumentError Harness.time_rounds(Harness.InnerBLASBackend(), c, make, 0)
    @test_throws ArgumentError Harness.time_rounds(Harness.InnerBLASBackend(), c, make, 1;
                                                  rounds=0)
    if Threads.nthreads() >= 2
        workers = zeros(Int, 2)
        Threads.@threads :static for w in 1:2
            workers[w] = Threads.threadid()
        end
        normal = Harness.time_rounds(Harness.InnerBLASBackend(), c, make, 2;
                                      rounds=2, seconds_per_round=1e-6)
        @test !normal.allocated && length(normal.results) == 2
        @test normal.results[1] == normal.results[2]
        backend = Harness.AllocatingBackend(workers[2], Float64[])
        allocating = Harness.time_rounds(backend, c, make, 2;
                                          rounds=2, seconds_per_round=1e-6)
        @test allocating.allocated
        @test length(backend.saved) == 8
        @test_throws ErrorException("worker failed") Harness.time_rounds(
            Harness.FailingBackend(workers[2]), c, make, 2; rounds=2)
    else
        @test_skip false  # concurrent callers need at least two threads
    end
end

@testitem "harness: busy period before the timed rounds" tags = [:other] setup = [Harness] begin
    using .Harness, StableRNGs
    H = Harness
    c = H.Case(H.AxpyKernel(), Float64, 0, 8)
    make = () -> H.make_operands(c, StableRNG(29))
    @test H.reads_output(c)
    nb = H.protocol_batch(c, make())
    for bad in (-0.01, NaN, Inf, 3600.5, 2e10, 1e300)
        @test_throws ArgumentError H.time_rounds(H.InnerBLASBackend(), c, make, 1;
                                                 rounds=2, busy_seconds=bad)
    end
    reference = H.time_rounds(H.InnerBLASBackend(), c, make, 1; rounds=2, busy_seconds=0)
    for callers in unique((1, min(2, Threads.nthreads())))
        # Without a busy period each caller makes the warm-up round, the
        # timed rounds, two calls of the allocation check and the result call.
        b = H.CountingBackend(0, 0)
        direct = H.time_rounds(b, c, make, callers; rounds=2, busy_seconds=0)
        @test (@atomic b.calls) == callers * (3 * nb + 3) && (@atomic b.changed) == 0
        @test direct.batch == nb && !direct.allocated
        # The busy period adds untimed rounds on restored operands and
        # changes neither the batch nor the results.
        b = H.CountingBackend(0, 0)
        seconds = @elapsed busy = H.time_rounds(b, c, make, callers; rounds=2,
                                                busy_seconds=0.02)
        @test seconds >= 0.02
        @test (@atomic b.calls) > callers * (3 * nb + 3) && (@atomic b.changed) == 0
        @test ((@atomic b.calls) - callers * 3) % nb == 0
        @test busy.batch == nb && !busy.allocated && length(busy.results) == callers
        @test all(isequal(first(reference.results)), busy.results)
        @test all(isequal(first(reference.results)), direct.results)
    end
    # The default has a busy period.
    b = H.CountingBackend(0, 0)
    H.time_rounds(b, c, make, 1; rounds=2)
    @test (@atomic b.calls) > 3 * nb + 3 && (@atomic b.changed) == 0
end

@testitem "harness: backends and accuracy checks" tags = [:other] setup = [Harness] begin
    using .Harness, Random, StableRNGs, LinearAlgebra
    BLAS.set_num_threads(1)
    rng = StableRNG(71)
    cases = Harness.Case[]
    # Float32 has a Float64 and ComplexF64 a BigFloat reference.
    for T in (Float32, ComplexF64)
        α = T <: Complex ? T(0.7 - 0.3im) : 0.7
        for (stride, offset) in ((1, 0), (2, 1)), n in (0, 9)
            push!(cases, Harness.Case(Harness.DotKernel(true), T, 0, n; stride, offset))
            push!(cases, Harness.Case(Harness.DotKernel(false), T, 0, n; stride, offset))
            push!(cases, Harness.Case(Harness.AxpyKernel(), T, 0, n; stride, offset,
                                      alpha=α))
            for β in (zero(T), T(-1.3))
                push!(cases, Harness.Case(Harness.AxpbyKernel(), T, 0, n; stride, offset,
                                          alpha=α, beta=β))
            end
            push!(cases, Harness.Case(Harness.ScalKernel(), T, 0, n; stride, offset,
                                      alpha=α))
            push!(cases, Harness.Case(Harness.CopyKernel(), T, 0, n; stride, offset))
            push!(cases, Harness.Case(Harness.SwapKernel(), T, 0, n; stride, offset))
            push!(cases, Harness.Case(Harness.FillKernel(), T, 0, n; stride, offset,
                                      alpha=α))
            push!(cases, Harness.Case(Harness.AsumKernel(), T, 0, n; stride, offset))
            push!(cases, Harness.Case(Harness.IamaxKernel(), T, 0, n; stride, offset))
            push!(cases, Harness.Case(Harness.Nrm2Kernel(), T, 0, n; stride, offset))
            for sn in (0.8, T <: Complex ? T(0.48 - 0.64im) : -0.8)
                push!(cases, Harness.Case(Harness.RotKernel(), T, 0, n; stride, offset,
                                          alpha=0.6, beta=sn))
            end
        end
        for trans in ('N', 'C'), beta in (0.0, -1.3)
            push!(cases, Harness.Case(Harness.GemvKernel(trans), T, 5, 7; alpha=0.7, beta))
        end
        push!(cases, Harness.Case(Harness.GerKernel(false), T, 5, 7; alpha=0.7))
        push!(cases, Harness.Case(Harness.ComposedKernel(8), T, 32, 3))
        # Products as stored and conjugated, small, and large enough to pack
        # with more rows and columns than the check samples, and k > 256.
        for (ta, tb) in (('N', 'N'), ('C', 'T')), beta in (0.0, -1.3)
            push!(cases, Harness.Case(Harness.GemmKernel(ta, tb, 6), T, 5, 7; alpha=α,
                                      beta))
        end
        push!(cases, Harness.Case(Harness.GemmKernel('N', 'C', 300), T, 70, 65; alpha=α,
                                  beta=0.5))
        # Rank-k updates, small and large enough to pack, with k > 256.
        for (herm, trans) in ((false, 'N'), (false, 'T'), (true, 'C')), uplo in ('L', 'U')
            a = herm ? real(T)(0.7) : α
            push!(cases, Harness.Case(Harness.SyrkKernel(herm, uplo, trans, 6), T, 5, 5;
                                      alpha=a, beta=0.0))
            push!(cases, Harness.Case(Harness.SyrkKernel(herm, uplo, trans, 300), T, 70, 70;
                                      alpha=a, beta=-1.3))
        end
    end
    for b in (Harness.InnerBLASBackend(), Harness.OpenBLASBackend()), c in cases
        ops = Harness.make_operands(c, rng)
        result = Harness.call!(b, c, Harness.restore!(c, ops))
        r = Harness.check(b, c, ops, result)
        @test r.passed
        @test r.ratio <= 1
        @test r.flag == "ok"
    end
    # A wrong result fails the check.
    c = Harness.Case(Harness.DotKernel(true), Float64, 0, 20)
    ops = Harness.make_operands(c, rng)
    b = Harness.InnerBLASBackend()
    wrong = Harness.call!(b, c, ops) * (1 + 1e-12)
    r = Harness.check(b, c, ops, wrong)
    @test !r.passed && r.ratio > 1
    # Every result of a set is checked: a worker that returns zeros fails.
    c = Harness.Case(Harness.GemvKernel('N'), Float64, 6, 5; alpha=0.7, beta=1.0)
    ops = Harness.make_operands(c, rng)
    good = collect(Harness.call!(b, c, Harness.restore!(c, ops)))
    r = Harness.check_results(b, c, ops, [good, copy(good)])
    @test r.passed && r.results == 2
    r = Harness.check_results(b, c, ops, [good, zeros(6)])
    @test !r.passed && r.ratio > 1
    c = Harness.Case(Harness.Nrm2Kernel(), Float64, 0, 9)
    ops = Harness.make_operands(c, rng)
    good = Harness.call!(b, c, ops)
    @test !Harness.check_results(b, c, ops, [good, 0.0]).passed
    @test Harness.check_results(b, c, ops, [good, good]).passed
    # The composed workload with two callers gives the same bits as with one.
    if Threads.nthreads() >= 2
        c = Harness.Case(Harness.ComposedKernel(8), Float64, 64, 4)
        one = Harness.make_operands(c, StableRNG(72); callers=1)
        two = Harness.make_operands(c, StableRNG(72); callers=2)
        r1 = Harness.call!(b, c, one)
        r2 = Harness.call!(b, c, two)
        @test r1 == r2 && one.y == two.y
    else
        @test_skip false  # the composed workload with two callers needs two threads
    end
    # A wrong element of a product fails the check, also where the check
    # samples: in the last row and column.
    c = Harness.Case(Harness.GemmKernel('N', 'N', 9), Float64, 40, 30; alpha=0.7, beta=1.0)
    ops = Harness.make_operands(c, rng)
    good = collect(Harness.call!(b, c, Harness.restore!(c, ops)))
    @test Harness.check_results(b, c, ops, [good]).passed
    bad = copy(good)
    bad[end, end] *= 1 + 1e-12
    @test !Harness.check_results(b, c, ops, [good, bad]).passed
    @test Harness.check_lines(5) == 1:5 && length(Harness.check_lines(1000)) == 24
    @test extrema(Harness.check_lines(1000)) == (1, 1000)
    @test Harness.depth_weight(Harness.OpenBLASBackend(), :gemm!, Float64, 1.0,
                               3, 4, 5)[1] == 7
    @test Harness.depth_weight(Harness.OpenBLASBackend(), :syrk!, Float64, 1.0, 3, 5)[1] == 7
    # A wrong element of the triangle fails the check of a rank-k update.
    c = Harness.Case(Harness.SyrkKernel(false, 'L', 'N', 9), Float64, 40, 40; beta=1.0)
    ops = Harness.make_operands(c, rng)
    good = collect(Harness.call!(b, c, Harness.restore!(c, ops)))
    @test Harness.check_results(b, c, ops, [good]).passed
    bad = copy(good)
    bad[end, 1] *= 1 + 1e-12
    @test !Harness.check_results(b, c, ops, [good, bad]).passed
    # Depths of the adapters.
    @test Harness.depth_weight(Harness.OpenBLASBackend(), :gemv!, ComplexF64, 1.0,
                               3, 5)[1] == 13
    @test Harness.depth_weight(Harness.OpenBLASBackend(), :dotc, Float64, 1.0, 5)[1] == 7
    # The default of gemv! is Vectorized{8,4}: the depth of its dot of 5
    # elements with one accumulator, 8, plus the store.
    @test Harness.depth_weight(Harness.InnerBLASBackend(), :gemv!, Float64, 1.0,
                               3, 5)[1] == 9
    # InnerBLAS's bounds use the depth of its default algorithm.
    @test Harness.innerblas_algorithm(:dotc, Float64) === InnerBLAS.Vectorized{8,4}()
    @test Harness.depth_weight(Harness.InnerBLASBackend(), :dotc, Float64, 1.0,
                               1000)[1] == 38
    # nrm2 states the same assumed depth as test/nrm2_tests.jl, 4m + 2.
    openblas = Harness.OpenBLASBackend()
    @test Harness.depth_weight(openblas, :nrm2, Float64, 1.0, 5) == (22, 1.0, true)
    @test Harness.depth_weight(openblas, :nrm2, ComplexF32, 1.0, 5)[1] == 42
    @test Harness.depth_weight(Harness.OpenBLASBackend(), :asum, ComplexF64, 1.0,
                               5)[1] == 10
    @test Harness.depth_weight(Harness.InnerBLASBackend(), :axpby!, ComplexF64, 1.0, 5;
                               β=2.0im)[1:2] ==
          (4, InnerBLAS.underflow_weight(InnerBLAS.axpby!, InnerBLAS.Reference(),
                                         ComplexF64, 1.0, 2.0im, 5))
    # rot! uses k = 2 for OpenBLAS and the kernel's own depth for InnerBLAS.
    @test Harness.depth_weight(openblas, :rot!, Float64, 0.6, 5; β=0.8)[1] == 4
    @test Harness.depth_weight(openblas, :rot!, ComplexF64, 0.6, 5; β=0.8im)[1] == 7
    # MKL takes the calls and bounds of every library behind LinearAlgebra.BLAS,
    # and its configuration names the CPU model.
    mkl = Harness.backend_from_name("mkl")
    @test mkl === Harness.MKLBackend() && Harness.backend_name(mkl) == "mkl"
    @test mkl isa Harness.LibraryBackend && openblas isa Harness.LibraryBackend
    for (op, T, dims) in ((:gemv!, ComplexF64, (3, 5)), (:nrm2, Float32, (5,)),
                          (:axpby!, Float64, (5,)))
        @test Harness.depth_weight(mkl, op, T, 0.7, dims...; β=0.5) ==
              Harness.depth_weight(openblas, op, T, 0.7, dims...; β=0.5)
    end
    @test occursin("CPU $(strip(Sys.cpu_info()[1].model))", Harness.backend_config(mkl))
    @test Harness.depth_weight(Harness.InnerBLASBackend(), :rot!, ComplexF64, 0.6, 5;
                               β=0.8im)[1] == 3
    c = Harness.Case(Harness.RotKernel(), Float64, 0, 6; alpha=0.6, beta=0.8)
    ops = Harness.make_operands(c, rng)
    good = map(collect, Harness.call!(b, c, Harness.restore!(c, ops)))
    @test Harness.check_results(b, c, ops, [good]).passed
    @test !Harness.check_results(b, c, ops, [(good[2], good[1])]).passed
    @test_throws DimensionMismatch Harness.check_results(b, c, ops, [good[1]])
    # A wrong copy, exchange or index fails the exact check.
    for (k, wrong) in ((Harness.CopyKernel(), ops -> zeros(5)),
                       (Harness.SwapKernel(), ops -> (collect(ops.x0), collect(ops.y0))),
                       (Harness.IamaxKernel(), ops -> 0))
        c = Harness.Case(k, Float64, 0, 5)
        ops = Harness.make_operands(c, rng)
        r = Harness.call!(b, c, Harness.restore!(c, ops))
        good = r isa Tuple ? map(collect, r) : r isa AbstractArray ? collect(r) : r
        @test Harness.check_results(b, c, ops, [good]).passed
        r = Harness.check_results(b, c, ops, [good, wrong(ops)])
        @test !r.passed && r.results == 2
    end
    # Missing or extra entries cannot pass an accuracy check. This also
    # covers fill!, whose elementwise check is true for an empty vector.
    for k in (Harness.AxpyKernel(), Harness.AxpbyKernel(), Harness.ScalKernel(),
              Harness.CopyKernel(), Harness.FillKernel(), Harness.GemvKernel('N'))
        c = Harness.Case(k, Float64, 5, 5)
        ops = Harness.make_operands(c, rng)
        good = collect(Harness.call!(b, c, Harness.restore!(c, ops)))
        @test_throws DimensionMismatch Harness.check_results(b, c, ops, [Float64[]])
        @test_throws DimensionMismatch Harness.check_results(b, c, ops, [[good; 0.0]])
        @test_throws ArgumentError Harness.check_results(b, c, ops, Any[])
    end
    # Copies and fills preserve signed zero and accept a copied NaN.
    c = Harness.Case(Harness.FillKernel(), Float64, 0, 3; alpha=-0.0)
    ops = Harness.make_operands(c, rng)
    @test !Harness.check_results(b, c, ops, [zeros(3)]).passed
    c = Harness.Case(Harness.FillKernel(), Float64, 0, 3; alpha=NaN)
    @test Harness.check_results(b, c, ops, [fill(NaN, 3)]).passed
end

@testsetup module Report
include(joinpath(@__DIR__, "..", "bench", "report.jl"))

# A minimal record of dot cases, one per element of `seconds`, with n = 8, 9, ...
function record(; compare_id="", run_id="r", backend="innerblas", pass=1, callers=1,
                seconds=1e-6, commit="abc")
    rows = [Dict{String,Any}("kernel" => "dot", "eltype" => "Float64", "m" => 0,
                             "n" => 7 + i, "stride" => 1, "offset" => 0, "beta" => "0.0",
                             "seconds_min" => t, "class" => "latency", "level" => "L1",
                             "check_passed" => true, "allocated" => false,
                             "check_flag" => "ok")
            for (i, t) in enumerate(seconds)]
    return Dict{String,Any}("suite" => "level1", "cpu" => "cpu",
                            "innerblas_commit" => commit, "innerblas_diff_hash" => "",
                            "input_seed" => 1,
                            "compare_id" => compare_id, "run_id" => run_id,
                            "backend" => backend, "pass" => pass, "callers" => callers,
                            "drift_threshold" => 0.05, "rows" => rows)
end
ratios(records) = time_ratios(only(values(tables(records))).cases, "openblas")
end

@testitem "harness: report groups records by comparison" tags = [:other] setup = [Report] begin
    using .Report
    rec = Report.record
    fixtures = Report.TOML.parsefile(joinpath(@__DIR__, "fixtures", "comparison_checks.toml"))
    for case in fixtures["case"]
        inner = rec(; seconds=[2e-6])
        row = only(inner["rows"])
        delete!(row, "check_passed")
        delete!(row, "allocated")
        merge!(row, case["row"])
        @test Report.valid_result(row) == case["valid"]
        result = Report.ratios([inner, rec(; backend="openblas", seconds=[1e-6])])
        @test isempty(result.excluded) == case["valid"]
    end
    left = rec(; backend="innerblas", seconds=[2e-6])
    right = rec(; backend="openblas", seconds=[1e-6])
    left["case_shard"] = "1/2"
    right["case_shard"] = "2/2"
    @test_throws ErrorException Report.group_records([left, right])
    right["case_shard"] = "1/2"
    @test length(Report.group_records([left, right])) == 1
    # Two comparisons with time ratios 2 and 0.5 stay separate.
    records = [rec(; compare_id="A", backend="innerblas", seconds=2e-6),
               rec(; compare_id="A", backend="openblas", seconds=1e-6),
               rec(; compare_id="B", backend="innerblas", seconds=1e-6),
               rec(; compare_id="B", backend="openblas", seconds=2e-6)]
    groups = Report.group_records(records)
    @test first.(groups) == ["A", "B"]
    @test [only(Report.ratios(rs).ratios["latency"]) for (_, rs) in groups] == [2.0, 0.5]
    # A time below the timer resolution does not enter the ratios: with
    # ratios 2 and 0/1, the mean is 2 and one pair is excluded.
    r = Report.ratios([rec(; seconds=[2e-6, 0.0]),
                       rec(; backend="openblas", seconds=[1e-6, 1e-6])])
    @test r.ratios["latency"] == [2.0] && r.excluded == Dict("unresolved" => 1)
    r = Report.ratios([rec(; seconds=[1e-6]), rec(; backend="openblas", seconds=[NaN])])
    @test isempty(r.ratios) && r.excluded["unresolved"] == 1
    @test occursin("1 with a time below", Report.excluded_note(r.excluded))
    # A failed or allocating result does not enter the ratios: a wrong result
    # at 1 ns against a correct one at 1 µs is not a speedup.
    fast_wrong = rec(; seconds=[1e-9, 2e-6, 3e-6])
    fast_wrong["rows"][1]["check_passed"] = false
    fast_wrong["rows"][2]["allocated"] = true
    r = Report.ratios([fast_wrong, rec(; backend="openblas", seconds=[1e-6, 1e-6, 1e-6])])
    @test r.ratios["latency"] == [3.0] && r.excluded == Dict("failed" => 2)
    # A check that passes without a justified, defined bound does not certify
    # a result, which then does not enter the ratios either.
    for flag in ("inconclusive", "diagnostic")
        other = rec(; backend="openblas", seconds=[1e-6, 1e-6])
        other["rows"][1]["check_flag"] = flag
        r = Report.ratios([rec(; seconds=[2e-6, 3e-6]), other])
        @test r.ratios["latency"] == [3.0] && r.excluded == Dict("uncertified" => 1)
    end
    loose = rec(; backend="openblas", seconds=[1e-6])
    loose["rows"][1]["check_flag"] = "loose"
    @test Report.ratios([rec(; seconds=[2e-6]), loose]).ratios["latency"] == [2.0]
    slow = rec(; backend="openblas", seconds=[1e-6])
    slow["rows"][1]["check_passed"] = false
    @test Report.ratios([rec(; seconds=[1e-6]), slow]).excluded == Dict("failed" => 1)
    @test Report.excluded_note(Dict("failed" => 2, "unresolved" => 1)) ==
          " Excluded pairs: 2 with a failed check or an allocating call, 1 with a time " *
          "below the timer resolution."
    # A disturbed record or a different timing protocol excludes the pair,
    # and the note names every reason that `time_ratios` can return.
    disturbed = rec(; backend="openblas", seconds=[1e-6])
    disturbed["disturbed"] = true
    r = Report.ratios([rec(; seconds=[2e-6]), disturbed])
    @test isempty(r.ratios) && r.excluded == Dict("disturbed" => 1)
    @test Report.excluded_note(r.excluded) == " Excluded pairs: 1 with a disturbed record."
    other_policy = rec(; backend="openblas", seconds=[1e-6])
    other_policy["rows"][1]["policy"] = "rounds"
    r = Report.ratios([rec(; seconds=[2e-6]), other_policy])
    @test isempty(r.ratios) && r.excluded == Dict("protocol" => 1)
    @test Report.excluded_note(r.excluded) ==
          " Excluded pairs: 1 with different timing protocols."
    # Rounds with and without a busy period are different protocols; a row
    # without the field ran without one.
    busy = rec(; backend="openblas", seconds=[1e-6])
    busy["rows"][1]["busy_seconds"] = 0.03
    r = Report.ratios([rec(; seconds=[2e-6]), busy])
    @test isempty(r.ratios) && r.excluded == Dict("protocol" => 1)
    busy["rows"][1]["busy_seconds"] = 0
    @test Report.ratios([rec(; seconds=[2e-6]), busy]).ratios["latency"] == [2.0]
    # A run outside a comparison forms its own group.
    solo = [rec(; run_id="x"), rec(; run_id="y", backend="openblas")]
    @test first.(Report.group_records(solo)) == ["x", "y"]
    # Ambiguous or incompatible records are rejected.
    @test_throws ErrorException Report.group_records([rec(; compare_id="A"),
                                                      rec(; compare_id="A")])
    @test_throws ErrorException Report.group_records([rec(; compare_id="A"),
                                                      rec(; compare_id="A",
                                                          backend="openblas",
                                                          commit="def")])
    @test length(Report.group_records([rec(; compare_id="A"),
                                       rec(; compare_id="A", pass=2)])) == 1
    a, b = rec(; compare_id="A"), rec(; compare_id="A", backend="openblas")
    a["julia"] = "1.12.0"
    b["julia"] = "1.12.1"
    @test_throws ErrorException Report.group_records([a, b])
    # Images of different partition counts can hold different code.
    a, b = rec(; compare_id="A"), rec(; compare_id="A", backend="openblas")
    a["image_threads"] = 1
    b["image_threads"] = 8
    @test_throws ErrorException Report.group_records([a, b])
    b["image_threads"] = 1
    @test length(Report.group_records([a, b])) == 1
    a, b = rec(; compare_id="A"), rec(; compare_id="A", backend="openblas")
    a["settings"] = Dict("opt_level" => 2, "threads" => 1)
    b["settings"] = Dict("opt_level" => 3, "threads" => 1)
    @test_throws ErrorException Report.group_records([a, b])
    # Scalars identify cases; duplicated cases and mismatched input seeds
    # must not silently overwrite or pair rows.
    r = rec(; seconds=[1e-6, 2e-6])
    r["rows"][2] = merge(copy(r["rows"][1]), Dict("alpha" => "2.0"))
    r["rows"][1]["alpha"] = "1.0"
    @test length(only(values(Report.tables([r]))).cases) == 2
    push!(r["rows"], copy(r["rows"][1]))
    @test_throws ErrorException Report.tables([r])
    a, b = rec(), rec(; backend="openblas")
    a["rows"][1]["input_index"] = 1
    b["rows"][1]["input_index"] = 2
    @test_throws ErrorException Report.tables([a, b])
    label = merge(copy(a["rows"][1]), Dict("kernel" => "axpby!", "stride" => 2,
                                          "offset" => 1, "alpha" => "0.5"))
    @test Report.case_label(label) == "n=8 stride 2 offset 1 α=0.5 β=0.0"
    # A time below the timer's resolution has undefined rates.
    row = merge(rec()["rows"][1], Dict{String,Any}(
        "seconds_min" => 0.0, "roofline_fraction" => NaN, "gflops" => NaN,
        "useful_gbytes_per_second" => NaN, "check_passed" => true, "allocated" => false,
        "check_flag" => "ok"))
    @test Report.headline(row) == "below timer resolution"
    row["seconds_min"] = 2e-7
    row["class"] = "bandwidth"
    row["useful_gbytes_per_second"] = 1.5
    @test Report.headline(row) == "1.5 GB/s –"
    # A suite with a traffic model adds the modeled traffic.
    row["modeled_gbytes"] = 6e-7
    @test Report.headline(row) == "1.5 GB/s – modeled 3.0 GB/s"
end

@testitem "harness: the cases of every suite have distinct keys and labels" tags = [:other] setup = [
    Harness, Report,
] begin
    const H = Harness
    # A report table holds the rows of one kernel and element type: the
    # fields that a case records must tell its cases apart, or the table
    # rejects them as duplicates.
    for file in readdir(joinpath(H.BENCH, "suites"))
        suite = Module()
        for symbol in names(H; all=true)
            (symbol === :Case || endswith(string(symbol), "Kernel")) || continue
            Core.eval(suite, :(const $symbol = $(getfield(H, symbol))))
        end
        Base.include(suite, joinpath(H.BENCH, "suites", file))
        make_cases = Base.invokelatest(getfield, suite, :cases)
        for quick in (true, false)
            rows = [H.case_fields(c) for c in Base.invokelatest(make_cases; quick,
                                                                 eltypes=[Float64, ComplexF64])]
            groups = Dict{Tuple{String,String},Vector{Dict{String,Any}}}()
            for r in rows
                push!(get!(groups, (r["kernel"], r["eltype"]), Dict{String,Any}[]), r)
            end
            for group in values(groups)
                @test allunique(Report.case_key.(group))
                @test allunique(Report.case_label.(group))
            end
        end
    end
    # The useful bytes of trmm! read the triangle once, so the intensity of
    # a square product grows with its order, as that of gemm! does.
    intensity(n) = (k = H.counts(H.Case(H.TrmmKernel('L', 'U', 'N', 'N'), Float64, n, n));
                    k.flops / k.bytes)
    @test intensity(512) > 4 * intensity(64)
    k = H.counts(H.Case(H.TrmmKernel('R', 'L', 'T', 'U'), Float64, 3, 5))
    @test k.bytes == (15 + 2 * 15) * 8
end

@testitem "harness: calibration" tags = [:other] setup = [Harness] begin
    using .Harness, SIMD
    # The ring is a single cycle through every node, one node per cache line.
    next = Harness.chase_ring(16 * 128, 128)
    @test length(next) == 16 * 16
    visited = Int[]
    i = 1
    for _ in 1:16
        push!(visited, i)
        i = next[i]
    end
    @test i == 1 && allunique(visited) && all(v -> (v - 1) % 16 == 0, visited)
    @test Harness.chase(next, 16) == 1
    # Per-level summaries of a synthetic sweep: L1 of 1 KiB, L2 of 8 KiB.
    levels = [Dict{String,Any}("name" => "L1", "bytes" => 1024, "shared_by" => 1),
              Dict{String,Any}("name" => "L2", "bytes" => 8192, "shared_by" => 2)]
    points = [[256.0, 1.0], [512.0, 1.2], [2048.0, 5.0], [4096.0, 6.0], [65536.0, 90.0]]
    v = Harness.level_values(points, levels, 1)
    @test v["L1"] == 1.1 && v["L2"] == 5.5 && v["memory"] == 90.0
    # With two callers the shared L2 holds half as much per caller.
    @test Harness.level_values(points, levels, 2)["L2"] == 5.0
    # The measurement functions run and return positive rates.
    a = Vec{2,Float64}(1 - 2.0^-10)
    b = Vec{2,Float64}(1e-3)
    @test isfinite(Harness.fma_chains(Val(3), a, b, 10))
    @test isfinite(Harness.split_chains(Val(2), b, b, 10))
    sc = Harness.split_calibration(Float64, 2; chains=1:2, vector_fmas=2^10)
    @test sc["peak_gflops"] > 0 && sc["chains_needed"] in (1, 2)
    ld = Harness.load_calibration(Float64, 2, sc["peak_gflops"])
    @test ld["vector_loads_per_second"] > 0 && ld["loads_per_fma"] > 0
    @test ld["method"] == "integer_sum_chain_sweep"
    @test ld["rate_scope"] == "achieved_source_vector_loads"
    @test ld["peak_verified"] === false
    @test ld["buffer_bytes"] == 8192 && ld["chains"] in (4, 8, 16)
    @test ld["vector_loads_per_second"] == maximum(r["vector_loads_per_second"] for r in ld["sweep"])
    for T in (Float32, Float64), W in (1, 2, 4, 8, 16), K in (4, 8, 16)
        U = T === Float32 ? UInt32 : UInt64
        x = T.(1:1024) ./ T(1024)
        expected = foldl(+, reinterpret(U, x); init=zero(U)) * U(3)
        @test Harness.integer_load_sum(Vec{W,T}, x, 3, Val(K)) === expected
    end
    for counts in ((), (0,), (-1,), (3,), (4096,))
        @test_throws ArgumentError Harness.load_calibration(Float64, 2, 1; chains=counts)
    end
    @test_throws ArgumentError Harness.load_calibration(Float64, 3, 1)
    @test_throws ArgumentError Harness.load_calibration(Float64, 2, NaN)
    @test_throws ArgumentError Harness.load_calibration(Int64, 2, 1)
    lat = Harness.latency_sweep([4096, 8192], 64; min_seconds=1e-4)
    @test length(lat) == 2 && all(p -> p[2] > 0, lat)
    # Without `quick` the sweep for a last level of 11 MiB ends at its bound,
    # 256 MiB, in steps of √2. With `quick` the bound is max(8 × last level,
    # 32 MiB), 88 MiB here, and the sweep, in steps of 2, ends at 64 MiB.
    l3 = [Dict{String,Any}("name" => "L3", "bytes" => 11 * 2^20, "shared_by" => 8)]
    sizes, max_bytes = Harness.calibration_sizes(; levels=l3)
    @test max_bytes == 256 * 2^20 && last(sizes) == max_bytes && length(sizes) == 33
    @test sizes[1:3] == [4096, 5793, 8192]
    sizes, max_bytes = Harness.calibration_sizes(; quick=true, levels=l3)
    @test max_bytes == 88 * 2^20 && last(sizes) == 64 * 2^20 && sizes[1:2] == [4096, 8192]
    sizes, max_bytes = Harness.calibration_sizes(; levels=[])
    @test last(sizes) == max_bytes == 256 * 2^20
end

@testitem "harness: the scale stream keeps its values normal" tags = [:other] setup = [Harness] begin
    # One calibration buffer serves every size, and its first elements take
    # about 10^6 passes of the scale stream; a factor 1/2 made them subnormal.
    a = collect(range(1.0, 2.0; length=64))
    a0 = copy(a)
    for _ in 1:2001
        Harness.stream_scale(a, 64)
    end
    @test a == -a0
end

@testitem "harness: GER batches own their outputs" tags = [:other] setup = [Harness] begin
    using Random, StableRNGs
    c = Harness.Case(Harness.GerKernel(false), Float64, 7, 5)
    ops = Harness.make_operands(c, StableRNG(905))
    batch = [Harness.with_output_copy(c, ops) for _ in 1:3]
    @test all(copy -> copy.x === ops.x && copy.y === ops.y, batch)
    @test Harness.output_bytes(c, ops) == 7 * 5 * sizeof(Float64)
    batch[1].A[1, 1] = Inf
    @test isfinite(ops.A[1, 1]) && isfinite(batch[2].A[1, 1])
    Harness.restore!(c, batch[1])
    @test batch[1].A == ops.A0
end

@testitem "harness: round headlines and unsampled cache levels" tags = [:other] setup = [Harness] begin
    times = [1.0 9.0; 4.0 5.0]
    s = Harness.rounds_summary(times)
    @test s.seconds_min == 1.0 && s.slowest_min == 5.0
    @test Harness.row_seconds(Dict("policy" => "rounds", "seconds_min" => 1.0,
                                   "seconds_slowest_min" => 5.0)) == 5.0
    @test isnan(Harness.row_seconds(Dict("policy" => "rounds", "seconds_min" => 1.0)))
    levels = [Dict("name" => "L2", "bytes" => 1024, "shared_by" => 1),
              Dict("name" => "L3", "bytes" => 1536, "shared_by" => 1)]
    v = Harness.level_values([[256.0, 100.0], [1200.0, 30.0]], levels, 1)
    @test v["L3"] == 30.0 && isnan(v["memory"])
    v = Harness.level_values([[256.0, 100.0]], levels, 1)
    @test isnan(v["L3"])
end

@testitem "harness: exact rank-k invariants and failed calibration" tags = [:other] setup = [Harness] begin
    using Random, StableRNGs
    rng = StableRNG(919)
    backend = Harness.InnerBLASBackend()
    for herm in (false, true), uplo in ('U', 'L')
        c = Harness.Case(Harness.SyrkKernel(herm, uplo, 'N', 3), ComplexF64, 4, 4)
        ops = Harness.make_operands(c, rng)
        good = copy(Harness.call!(backend, c, Harness.restore!(c, ops)))
        @test Harness.check_results(backend, c, ops, [good]).passed
        bad = copy(good)
        bad[uplo == 'L' ? CartesianIndex(1, 2) : CartesianIndex(2, 1)] += 1
        @test !Harness.check_results(backend, c, ops, [bad]).passed
        if herm
            bad = copy(good)
            bad[1, 1] += 1e-300im
            @test !Harness.check_results(backend, c, ops, [bad]).passed
        end
    end
    @test !Harness.finish(2^25, true, eps(Float32)/2, Inf, Inf, 1, 1).passed
    @test !Harness.finish(2, false, eps(Float64)/2, Inf, Inf, 1, 1).passed
    @test Harness.maximum_ratio(identity, [NaN, Inf]) == Inf
    before = Harness.synthetic_calibration()
    for T in keys(before["fma"])
        before["fma"][T]["peak_gflops"] = 10.0
    end
    after = deepcopy(before)
    after["fma"]["Float64"]["peak_gflops"] = NaN
    @test isinf(Harness.calibration_drift(before, after))
    after = deepcopy(before)
    after["level_bandwidth"]["2"]["memory"]["sum"] /= 2
    @test Harness.calibration_drift(before, after) == 0.5
    # The last cache level is not compared for a caller count at which both
    # calibrations report it unmeasured. The other terms still count.
    unmeasured = deepcopy(before)
    for kind in keys(unmeasured["level_bandwidth"]["2"]["L2"])
        unmeasured["level_bandwidth"]["2"]["L2"][kind] = NaN
    end
    after = deepcopy(unmeasured)
    @test Harness.calibration_drift(unmeasured, after) == 0
    after["level_bandwidth"]["1"]["L2"]["sum"] *= 0.75
    @test Harness.calibration_drift(unmeasured, after) == 0.25
    @test isinf(Harness.calibration_drift(before, unmeasured))
    @test isinf(Harness.calibration_drift(unmeasured, before))
    after = deepcopy(unmeasured)
    delete!(after["level_bandwidth"]["2"]["L2"], "sum")
    @test isinf(Harness.calibration_drift(unmeasured, after))
    # Memory is required: unmeasured in both calibrations is infinite drift.
    after = deepcopy(before)
    before["level_bandwidth"]["2"]["memory"]["sum"] = NaN
    after["level_bandwidth"]["2"]["memory"]["sum"] = NaN
    @test isinf(Harness.calibration_drift(before, after))
end

@testitem "harness: missing calibration readings in either snapshot" tags = [:other] setup = [Harness] begin
    using TOML
    fixture = TOML.parsefile(joinpath(@__DIR__, "fixtures", "calibration_drift.toml"))
    complete = fixture["calibration"]
    @test Harness.calibration_drift(complete, complete) == 0
    for path in fixture["missing"]
        partial = deepcopy(complete)
        delete!(foldl(getindex, path[1:(end - 1)]; init=partial), last(path))
        @test isinf(Harness.calibration_drift(complete, partial))
        @test isinf(Harness.calibration_drift(partial, complete))
    end
end

@testitem "harness: case-derived timing protocol" tags = [:other] setup = [Harness] begin
    using Random, StableRNGs
    for n in (0, 4, 100, 4096), k in (Harness.AxpyKernel(), Harness.GerKernel(false))
        c = Harness.Case(k, Float64, min(n, 7), n)
        ops = Harness.make_operands(c, StableRNG(920))
        batch = Harness.protocol_batch(c, ops)
        @test batch == Harness.protocol_batch(c, ops; seconds_per_round=1.0)
        bytes = Harness.counts(c).footprint
        @test bytes + (batch - 1) * Harness.output_bytes(c, ops) <= max(bytes, 16 * 2^10)
    end
end

@testitem "harness: invalid options and partial cache metadata" tags = [:other] setup = [Harness] begin
    lists = Dict{String,Any}("backends" => ["innerblas"], "callers" => ["1"])
    for arg in ("--backends=", "--callers=", "--callers=0", "--callers=1,01",
                "--backends=a,a", "--backends=a,,b")
        @test_throws ErrorException Harness.parse_args([arg], String[], lists)
    end
    defaults = Dict("seconds" => 0.1, "rounds" => 3, "eltypes" => ["Float64"],
                    "input-seed" => 1, "drift" => 0.05, "busy-seconds" => 0.03)
    @test Harness.parse_args(["--busy-seconds=0"], String[], defaults)["busy-seconds"] === 0.0
    for args in (["--seconds=0"], ["--seconds=NaN"], ["--rounds=0"],
                 ["--busy-seconds=-0.01"], ["--busy-seconds=NaN"], ["--busy-seconds=Inf"],
                 ["--busy-seconds=3601"], ["--busy-seconds=2e10"],
                 ["--eltypes="], ["--eltypes=Float64,Float64"],
                 ["--input-seed=-1"], ["--drift=-0.1"],
                 ["--seconds=0.1", "--seconds=0.2"])
        @test_throws ErrorException Harness.parse_args(args, String[], defaults)
    end
    mktempdir() do root
        dir = mkpath(joinpath(root, "index0"))
        write(joinpath(dir, "type"), "Data")
        @test isempty(Harness.linux_cache_levels(root))
    end
end

@testitem "harness: empty library GEMV and stable complex draws" tags = [:other] setup = [Harness] begin
    using Random, StableRNGs
    b = Harness.OpenBLASBackend()
    for trans in ('N', 'T'), beta in (0.0, 0.5, 1.0)
        A = trans == 'N' ? zeros(3, 0) : zeros(0, 3)
        y = beta == 0 ? fill(NaN, 3) : ones(3)
        Harness.bl_gemv!(b, trans, 1.0, A, Float64[], beta, y)
        @test y == fill(beta, 3)
    end
    seed = 921
    z = Harness.stable_randn(StableRNG(seed), ComplexF64, 3)
    rng = StableRNG(seed)
    expected = complex.(randn(rng, 3), randn(rng, 3)) ./ sqrt(2.0)
    @test z == expected
end

@testitem "harness: calibration preserves the initiating failure" tags = [:other] setup = [Harness] begin
    if Threads.nthreads() > 1
        @test_throws DivideError Harness.concurrent_fma_rate(Float64, 2, 0, 2;
                                                            vector_fmas=16)
    end
end

@testitem "harness: loaded code identity" tags = [:other] setup = [Harness] begin
    @test Harness.image_target() isa String
    @test haskey(Harness.julia_settings(), "julia_cpu_target")
    @test Harness.julia_settings()["startup_file"] isa Bool
    @test Harness.julia_settings()["interactive_threads"] == Threads.nthreads(:interactive)
    config = Harness.backend_config(Harness.OpenBLASBackend())
    @test occursin("core=", config)
    @test occursin("config=", config)
    @test occursin("MKL_ENABLE_INSTRUCTIONS=", Harness.backend_config(Harness.MKLBackend()))
end

@testitem "harness: product tile edges and off-grid projections" tags = [:other] setup = [Harness] begin
    using StableRNGs
    H = Harness
    n = 97
    @test all(i -> i in H.product_lines(n, 8), (8, 9, 48, 49, 96, 97))
    for (kernel, beta) in ((H.GemmKernel('C', 'T', 7), 0),
                           (H.GemmtKernel('U', 'T', 'C', 7), -0.25),
                           (H.SyrkKernel(true, 'L', 'C', 7), 0),
                           (H.Syr2kKernel(true, 'U', 'N', 7), -0.25),
                           (H.Syr2kKernel(false, 'L', 'T', 7), -0.25))
        m = kernel isa H.GemmKernel ? n - 8 : n
        alpha = kernel isa H.SyrkKernel ? 0.75 : 0.75 + 0.25im
        c = H.Case(kernel, ComplexF32, m, n; alpha, beta)
        b = H.InnerBLASBackend()
        ops = H.make_operands(c, StableRNG(3781))
        iszero(beta) && fill!(ops.y0, ComplexF32(NaN))
        good = copy(H.call!(b, c, H.restore!(c, ops)))
        @test H.check(b, c, ops, good).passed
        rows, cols = H.product_check_grid(c, ComplexF32)
        interior = setdiff(1:min(m,n), rows, cols)
        i, j = first(interior), last(interior)
        if !(kernel isa H.GemmKernel) && kernel.uplo == 'L'
            i, j = j, i
        end
        bad = copy(good)
        bad[i, j] += 10
        @test !H.check_results(b, c, ops, [good, bad]).passed
    end
end

@testitem "harness: probability terms count checked outputs" tags = [:other] setup = [Harness] begin
    using Random, StableRNGs
    H = Harness
    gemm = H.Case(H.GemmKernel('N', 'N', 2), Float32, 100, 90; alpha=0.7, beta=0.5)
    rankk = H.Case(H.SyrkKernel(false, 'L', 'N', 2), Float32, 100, 100; alpha=0.7, beta=0.5)
    rows, cols = H.product_check_grid(gemm, Float32)
    lines = union(H.product_check_grid(rankk, Float32)...)
    cases = ((H.Case(H.GerKernel(false), Float32, 3, 5; alpha=0.7), 30),
             (gemm, length(rows) * length(cols) * 3),
             (rankk, length(lines) * (length(lines) + 1) ÷ 2 * 3))
    b = H.InnerBLASBackend()
    for (c, terms) in cases
        ops = H.make_operands(c, StableRNG(519))
        result = H.call!(b, c, H.restore!(c, ops))
        r = H.check(b, c, ops, result)
        @test r.passed
        @test r.terms == terms
    end
end

@testitem "harness: small bandwidth sweeps and buffer limits" tags = [:other] setup = [Harness] begin
    const H = Harness
    sizes = [4096, 8192]
    for callers in unique((1, min(2, Threads.nthreads())))
        buffers = H.CalibrationBuffers(callers, maximum(sizes))
        @test length(buffers.storage) == callers
        @test all(i == j || buffers.storage[i] !== buffers.storage[j]
                  for i in 1:callers, j in 1:callers)
        sweep = H.bandwidth_sweep(sizes, callers; min_seconds=1e-4, buffers)
        @test Set(keys(sweep)) == Set(H.STREAM_KINDS)
        for points in values(sweep)
            @test first.(points) == sizes
            @test all(p -> isfinite(p[2]) && p[2] > 0, points)
        end
        @test_throws ArgumentError H.bandwidth_sweep([16384], callers; buffers)
        @test_throws ArgumentError H.bandwidth_sweep(sizes, callers + 1; buffers)
    end
    storage = ones(1024)
    GC.@preserve storage begin
        for kind in H.STREAM_KINDS
            run, moved = H.stream_pass(kind, H.stream_buffers(kind, storage), 4096)
            @test moved >= 65536
            @test isfinite(H.seconds_per_pass(run; min_seconds=1e-4))
        end
        @test_throws ArgumentError H.stream_pass("unknown", H.stream_buffers("sum", storage), 4096)
    end
end

@testitem "harness: every InnerBLAS case records its algorithm" tags = [:other] setup = [Harness] begin
    const H = Harness
    # Every kernel of every suite names an InnerBLAS function, whose default
    # algorithm the record states for each element type of the suites.
    types = [Float32, Float64, ComplexF32, ComplexF64]
    for name in ("level1", "level2", "gemm", "syrk", "symm", "triangular", "factorization",
                 "trsm")
        suite = Module()
        for symbol in (:Case, :GemvKernel, :GerKernel, :GemmKernel, :SyrkKernel, :GemmtKernel, :Syr2kKernel, :SymvKernel,
                       :SyrKernel, :Syr2Kernel, :PotrfKernel, :GetrfKernel, :GeqrfKernel, :TrtriKernel, :PotriKernel, :PotrsKernel,
                       :GetrsKernel, :TrsmKernel, :TriangularVectorKernel,
                       :TrmmKernel, :SymmKernel, :DotKernel, :AxpyKernel, :AxpbyKernel,
                       :ScalKernel, :CopyKernel, :SwapKernel, :FillKernel, :AsumKernel,
                       :IamaxKernel, :Nrm2Kernel, :RotKernel)
            isdefined(H, symbol) && Core.eval(suite, :(const $symbol = $(getfield(H, symbol))))
        end
        Base.include(suite, joinpath(H.BENCH, "suites", name * ".jl"))
        make_cases = Base.invokelatest(getfield, suite, :cases)
        for c in Base.invokelatest(make_cases; quick=true, eltypes=types)
            op = H.algorithm_op(H.kernel_name(c))
            @test op !== nothing
            alg = H.case_algorithm(c)
            @test alg isa InnerBLAS.Algorithm && !isempty(string(alg))
        end
    end
    @test H.algorithm_op("dot") === :dotc && H.algorithm_op("composed") === nothing
end

@testitem "harness: suite conjugation and product scalars" tags = [:other] setup = [Harness] begin
    using Random, StableRNGs, LinearAlgebra
    const H = Harness
    BLAS.set_num_threads(1)
    rng = StableRNG(819)
    for name in ("level2", "gemm", "syrk")
        suite = Module()
        for symbol in (:Case, :GemvKernel, :GerKernel, :GemmKernel, :SyrkKernel, :GemmtKernel, :Syr2kKernel, :SymvKernel,
                       :SyrKernel, :Syr2Kernel, :PotrfKernel, :GetrfKernel, :GeqrfKernel, :TrtriKernel, :PotriKernel, :PotrsKernel,
                       :GetrsKernel, :TriangularVectorKernel,
                       :TrmmKernel, :SymmKernel)
            Core.eval(suite, :(const $symbol = $(getfield(H, symbol))))
        end
        Base.include(suite, joinpath(H.BENCH, "suites", name * ".jl"))
        types = [Float32, Float64, ComplexF32, ComplexF64]
        make_cases = Base.invokelatest(getfield, suite, :cases)
        quick = Base.invokelatest(make_cases; quick=true, eltypes=types)
        full = Base.invokelatest(make_cases; eltypes=types)
        for T in types
            selected = filter(c -> H.eltype_of(c) == T, quick)
            if name == "level2"
                @test any(c -> c.kernel isa H.GerKernel && c.kernel.conj, selected) == (T <: Complex)
            else
                @test any(c -> iszero(c.beta), selected)
                @test any(c -> !isreal(c.alpha) && !isreal(c.beta), selected) == (T <: Complex)
                @test any(c -> c.n == 384 && iszero(c.beta) && H.eltype_of(c) == T, full)
                @test all(c -> !(c.kernel isa H.SyrkKernel && c.kernel.herm) ||
                          (c.alpha isa Real && c.beta isa Real), selected)
            end
        end
        # Execute the quick cases and one large orientation per type/scalar.
        additions = filter(quick) do c
            name == "level2" ? c.kernel isa H.GerKernel && c.kernel.conj :
                iszero(c.beta) || !isreal(c.alpha)
        end
        if name != "level2"
            append!(additions, filter(full) do c
                c.n == 384 && (iszero(c.beta) || !isreal(c.alpha)) &&
                    (c.kernel isa H.GemmKernel ?
                     c.kernel.transA == c.kernel.transB == 'N' :
                     c.kernel.uplo == 'L' && c.kernel.trans == 'N')
            end)
        end
        for c in additions, backend in (H.InnerBLASBackend(), H.OpenBLASBackend())
            ops = H.make_operands(c, rng)
            result = H.call!(backend, c, ops)
            @test H.check(backend, c, ops, result).passed
            fields = H.case_fields(c)
            @test haskey(fields, "alpha") && haskey(fields, "beta")
        end
    end
end

@testitem "harness: frequency policy metadata and warnings" tags = [:other] setup = [Harness] begin
    const H = Harness
    mktempdir() do root
        missing = H.cpufreq_settings(root)
        @test length(missing) == 7
        @test all(==("unknown"), values(missing))
        @test isempty(H.power_warnings("unknown", missing))
        @test length(H.power_warnings("low power", missing)) == 1
        fields = Dict("scaling_driver" => "intel_pstate", "scaling_governor" => "powersave",
                      "energy_performance_preference" => "balance_performance",
                      "scaling_min_freq" => "800000", "scaling_max_freq" => "4200000",
                      "cpuinfo_min_freq" => "800000", "cpuinfo_max_freq" => "4200000")
        for (field, value) in fields
            write(joinpath(root, field), value * "\n")
        end
        settings = H.cpufreq_settings(root)
        @test settings == fields
        for driver in ("intel_pstate", "amd-pstate-epp", "amd_pstate_epp")
            settings["scaling_driver"] = driver
            @test isempty(H.power_warnings("governor powersave", settings))
        end
        settings["scaling_driver"] = "acpi-cpufreq"
        @test length(H.power_warnings("governor powersave", settings)) == 1
        settings["scaling_governor"] = "performance"
        @test isempty(H.power_warnings("governor performance", settings))
        for epp in ("power", "balance_power")
            settings["energy_performance_preference"] = epp
            @test length(H.power_warnings("governor performance", settings)) == 1
        end
        settings["energy_performance_preference"] = "performance"
        settings["scaling_max_freq"] = "3200000"
        @test length(H.power_warnings("governor performance", settings)) == 1
        for value in ("unknown", "bad", "0", "-1", "9999999999999999999999999")
            settings["scaling_max_freq"] = value
            @test isempty(H.power_warnings("governor performance", settings))
        end
        write(joinpath(root, "scaling_governor"), "\n")
        @test H.cpufreq_settings(root)["scaling_governor"] == "unknown"
        @test H.TOML.parse(sprint(io -> H.TOML.print(io, settings))) == settings
    end
    @test haskey(H.machine_settings(), "energy_performance_preference")
end

@testitem "harness: load snapshots and machine identity" tags = [:other] setup = [Harness] begin
    const H = Harness
    snapshot = H.load_snapshot(; supported=true, read_load=() -> [0, 1, 2])
    @test snapshot["average_1_5_15_minutes"] == [0.0, 1.0, 2.0]
    @test H.DateTime(snapshot["time_utc"]) isa H.DateTime
    for read_load in (() -> error("unavailable"), () -> [NaN, 0, 0],
                      () -> [Inf, 0, 0], () -> [-1, 0, 0], () -> [0, 0])
        @test H.load_snapshot(; supported=true, read_load)["average_1_5_15_minutes"] == "unknown"
    end
    @test H.load_snapshot(; supported=false, read_load=() -> error("must not read"))[
        "average_1_5_15_minutes"] == "unknown"
    @test_throws InterruptException H.observed_setting(() -> throw(InterruptException()))
    mktempdir() do root
        @test H.linux_physical_cores(root) == "unknown"
        write(joinpath(root, "online"), "0-3")
        for (cpu, package, core) in ((0, 0, 0), (1, 0, 0), (2, 1, 0), (3, 1, 0))
            dir = joinpath(root, "cpu$cpu", "topology")
            mkpath(dir)
            write(joinpath(dir, "physical_package_id"), string(package))
            write(joinpath(dir, "core_id"), string(core))
        end
        @test H.linux_physical_cores(root) == 2
        write(joinpath(root, "cpu0", "topology", "core_id"), "-1")
        @test H.linux_physical_cores(root) == "unknown"
        rm(joinpath(root, "cpu0", "topology", "core_id"))
        @test H.linux_physical_cores(root) == "unknown"
    end
    identity = H.machine_identity()
    @test Set(["cpu_models", "logical_cpus", "physical_cores", "smt_control", "os_release",
               "cpus_allowed_list", "mems_allowed_list"]) ⊆ keys(identity)
    @test identity["logical_cpus"] == "unknown" || identity["logical_cpus"] > 0
    header = H.record_header(; suite="test", backend="innerblas", backend_version="test",
                             backend_config="", callers=1, t_min=0.0, input_seed=0, order_seed=0)
    @test haskey(header, "machine_identity")
    @test Set(keys(header["machine_identity"])) == Set(keys(identity))
    record = Dict("machine_identity" => identity, "load_before" => snapshot,
                  "load_after" => H.load_snapshot())
    @test H.TOML.parse(sprint(io -> H.TOML.print(io, record))) == record
end

@testitem "harness: shared reference types and scalar factors" tags = [:other] setup = [Harness, TestUtils] begin
    for T in (Float16, Float32, Float64, ComplexF32, ComplexF64)
        @test Harness.reference_type(T) === reference_type(T)
        for alpha in (0.5, 0.5 + 0.0im, 0.5 + 0.25im), beta in (0.0, 1.0 + 0.0im, 0.25im)
            @test Harness.complex_factor(T, alpha, beta) == complex_factor(T, alpha, beta)
        end
    end
    @test Harness.complex_factor(ComplexF64, 0.5 + 0.0im, 0.0im) == sqrt(big(2.0))
    @test residual_ratio([0.0, 1.0], [0.0, 2.0]) == 0.5
    @test residual_ratio([1.0], [0.0]) == Inf
    @test residual_ratio(Float64[], Float64[]) == 0.0
    # An empty reduction still applies beta once in the blocked reference.
    C = fill(2.0, 2, 3)
    @test blocked_reference('N', 'N', 1.0, zeros(2, 0), zeros(0, 3), -0.5, C, 4) == fill(-1.0, 2, 3)
end

@testitem "harness: persistent composed rounds" tags = [:other] setup = [Harness] begin
    using StableRNGs
    H = Harness
    b = H.InnerBLASBackend()
    for T in (Float32, Float64, ComplexF32, ComplexF64), n in (8, 64),
        callers in unique((1, min(2, Threads.nthreads()), min(4, Threads.nthreads())))
        c = H.Case(H.ComposedKernel(8), T, n, 3)
        ops = H.make_operands(c, StableRNG(97); callers)
        one = H.make_operands(c, StableRNG(97); callers=1)
        expected = H.call!(b, c, one)
        r = H.time_composed_rounds(b, c, ops; rounds=3)
        @test isequal(r.result, expected) && isequal(ops.y, one.y)
        @test isequal(ops.V, one.V) && isequal(ops.x, one.x)
        @test r.samples == 3 && 0 <= r.seconds_min <= r.seconds_median
        @test_throws ArgumentError H.time_composed_rounds(b, c, ops; rounds=0)
        # Warm-up rounds of the busy period leave the same outputs.
        for busy_seconds in (0, 0.005)
            seconds = @elapsed r = H.time_composed_rounds(b, c, ops; rounds=2, busy_seconds)
            @test seconds >= busy_seconds && r.samples == 2
            @test isequal(r.result, expected) && isequal(ops.y, one.y)
            @test isequal(ops.V, one.V) && isequal(ops.x, one.x)
        end
        for bad in (-1, NaN, Inf)
            @test_throws ArgumentError H.time_composed_rounds(b, c, ops; busy_seconds=bad)
        end
    end
    if Threads.nthreads() >= 2
        c = H.Case(H.ComposedKernel(8), Float64, 64, 3)
        ops = H.make_operands(c, StableRNG(98); callers=2)
        ids = zeros(Int, 2)
        Threads.@threads :static for w in 1:2
            ids[w] = Threads.threadid()
        end
        err = try
            H.time_composed_rounds(H.FailingBackend(ids[2]), c, ops; rounds=2)
            nothing
        catch error
            error
        end
        @test err isa ErrorException && occursin("worker failed", sprint(showerror, err))
        @test H.time_composed_rounds(b, c, ops; rounds=2).samples == 2
    end
end

@testitem "harness: stream kernels preserve outputs and tails" tags = [:other] setup = [Harness] begin
    const H = Harness
    x = Float64.(1:96)
    n = 64
    @test H.stream_sum(x, n) == sum(reinterpret(UInt64, x[1:n]))
    y = fill(-3.0, 96)
    H.stream_copy(y, x, n)
    @test y == vcat(x[1:n], fill(-3.0, 32))
    H.stream_update(y, x, n)
    @test y == vcat(1.5 .* x[1:n], fill(-3.0, 32))
    H.stream_scale(y, n)
    @test y == vcat(-1.5 .* x[1:n], fill(-3.0, 32))
    H.stream_fill(y, n)
    @test y == vcat(fill(0.25, n), fill(-3.0, 32))
end

@testitem "harness: real scaling of complex library operands" tags = [:other] setup = [Harness] begin
    const H = Harness
    backend = H.OpenBLASBackend()
    for T in (ComplexF32, ComplexF64), step in (1, 2, -1, -2), alpha in (0.0, -2.0)
        values = T[1 + 2im, -7 + 3im, 4 - 11im, 13 + 5im]
        parent = fill(T(17), 12)
        indices = step > 0 ? (2:step:(2 + 3step)) : (10:step:(10 + 3step))
        y = view(parent, indices)
        y .= values
        expected = copy(parent)
        a = real(T)(alpha)
        expected[indices] .= [T(a * real(v), a * imag(v)) for v in values]
        @test H.bl_scal!(backend, alpha, y) === y
        @test parent == expected
    end
    for T in (ComplexF32, ComplexF64)
        empty = T[]
        @test H.bl_scal!(backend, 2, empty) === empty
        y = T[1 + 2im, 3 - 4im]
        @test H.bl_scal!(backend, T(2 + 3im), y) ≈ T(2 + 3im) .* T[1 + 2im, 3 - 4im]
    end
end

@testitem "harness: unavailable cache discovery cannot qualify calibration" tags = [:other] setup = [Harness] begin
    denied(name) = (; value=nothing, error="Operation not permitted")
    metadata = Harness.apple_cache_metadata(; probe=denied)
    @test !metadata["complete"] && isempty(metadata["levels"])
    @test !metadata["cache_line_known"]
    @test all(==("Operation not permitted"), values(metadata["diagnostics"]))
    reported = Dict("hw.perflevel0.l1dcachesize" => 128 * 2^10,
                    "hw.perflevel0.l2cachesize" => 12 * 2^20,
                    "hw.perflevel0.cpusperl2" => 4, "hw.cachelinesize" => 128)
    probe(name) = (; value=reported[name], error="")
    metadata = Harness.apple_cache_metadata(; probe)
    @test metadata["complete"] && metadata["cache_line"] == 128
    before = Harness.synthetic_calibration()
    for v in values(before["fma"]); v["peak_gflops"] = 10.0; end
    after = deepcopy(before)
    @test Harness.calibration_drift(before, after) == 0
    after["levels"][1]["bytes"] *= 2
    @test isinf(Harness.calibration_drift(before, after))
    before["levels"] = []
    after = deepcopy(before)
    # Stable cache samples conceal changed DRAM in the all-size median.
    a = [[4096.0, 100.0], [8192.0, 100.0], [2.0^28, 10.0]]
    b = [[4096.0, 100.0], [8192.0, 100.0], [2.0^28, 5.0]]
    @test isnan(Harness.level_values(a, [], 1)["memory"])
    @test isnan(Harness.level_values(b, [], 1)["memory"])
    @test isinf(Harness.calibration_drift(before, after))
end

@testitem "harness: component precision for roundoff" tags = [:other] setup = [Report] begin
    for T in (Float16, Float32, Float64)
        @test Report.unit_roundoff(string(T)) == Float64(eps(T)) / 2
        @test Report.unit_roundoff(string(Complex{T})) == Float64(eps(T)) / 2
    end
end
