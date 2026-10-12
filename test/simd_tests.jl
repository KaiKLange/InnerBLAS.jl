# Tests of the vector primitives (implementation plan, section 3.3) for the
# widths W = 2, 4 and 8, and 16 for Float32, on every machine: LLVM splits a
# vector wider than the hardware's without changing any lane's arithmetic.

@testsetup module SIMDCases
using InnerBLAS: InnerBLAS, load_vec, load_split, split_fma, hsum
using SIMD: Vec
export WIDTHS, tree_reference, primitive_dot, primitive_dotc

# The widths under test for each real type.
const WIDTHS = ((Float32, (2, 4, 8, 16)), (Float64, (2, 4, 8)))

# The balanced tree of `hsum`, on a plain vector: add the halves lane by lane
# until one element remains.
function tree_reference(v::Vector)
    length(v) == 1 && return v[1]
    h = length(v) ÷ 2
    return tree_reference(v[1:h] .+ v[(h + 1):end])
end

# A reduction built from the primitives, for the code inspection: one vector
# accumulator over full vectors, then the horizontal sum.
function primitive_dot(::Val{W}, x::Vector{T}, y::Vector{T}) where {W,T}
    acc = zero(Vec{W,T})
    i = 1
    while i + W - 1 <= length(x)
        acc = fma(load_vec(Vec{W,T}, x, i), load_vec(Vec{W,T}, y, i), acc)
        i += W
    end
    return hsum(acc)
end

# The same for complex data with the split multiply-add.
function primitive_dotc(::Val{W}, x::Vector{Complex{R}}, y::Vector{Complex{R}}) where {W,R}
    sr = zero(Vec{W,R})
    si = zero(Vec{W,R})
    i = 1
    while i + W - 1 <= length(x)
        ar, ai = load_split(Vec{W,R}, x, i)
        br, bi = load_split(Vec{W,R}, y, i)
        sr, si = split_fma(Val(true), sr, si, ar, ai, br, bi)
        i += W
    end
    return complex(hsum(sr), hsum(si))
end
end

@testitem "SIMD: loads, stores and gathers" setup = [SIMDCases] begin
    using Random, SIMD
    const IB = InnerBLAS
    rng = Xoshiro(80)
    for (T, widths) in WIDTHS, W in widths
        x = randn(rng, T, 3W + 1)
        @test Tuple(IB.load_vec(Vec{W,T}, x, 2)) == Tuple(x[2:(W + 1)])
        # An offset view does not start on an aligned address.
        v = view(x, 2:length(x))
        @test Tuple(IB.load_vec(Vec{W,T}, v, 1)) == Tuple(x[2:(W + 1)])
        z = zeros(T, 3W + 1)
        IB.store_vec!(view(z, 2:length(z)), W + 1, IB.load_vec(Vec{W,T}, x, 1))
        @test z[(W + 2):(2W + 1)] == x[1:W] && count(!iszero, z) == W
        # Gathers read through the view's indexing, so they apply the stride.
        s = view(x, 1:2:length(x))
        @test Tuple(IB.gather_vec(Vec{W,T}, s, 2)) == Tuple(s[2:(W + 1)])
    end
end

@testitem "SIMD: strided vectors with unaligned components" setup = [TestUtils] begin
    using Random
    const IB = InnerBLAS
    rng = Xoshiro(82)
    # A reinterpretation of bytes from an odd offset is strided, but its
    # components are not aligned. It takes the generic layout, which reads and
    # writes it through its indexing, at unit stride and at stride 2, and
    # every kernel gives the bits of a contiguous copy.
    for T in (Float32, Float64, ComplexF32, ComplexF64), s in (1, 2), n in (1, 7, 40, 301)
        function unaligned(n)
            bytes = zeros(UInt8, s * n * sizeof(T) + 1)
            v = view(reinterpret(T, view(bytes, 2:length(bytes))), 1:s:(s * n))
            copyto!(v, randn(rng, T, n))
            return v
        end
        x = unaligned(n)
        y = unaligned(n)
        @test stride(x, 1) == s && !IB.components_aligned(x)
        @test IB.layout(x) === IB.GenericLayout() && IB.layout(x, y) === IB.GenericLayout()
        xc, yc = collect(x), collect(y)
        @test bits_equal(IB.dotc(x, y), IB.dotc(xc, yc))
        @test bits_equal(IB.asum(x), IB.asum(xc))
        @test bits_equal(IB.nrm2(x), IB.nrm2(xc))
        @test IB.iamax(x) == IB.iamax(xc)
        # The updates write to unaligned views.
        a = T <: Complex ? T(0.5, -1) : T(0.5)
        yu = copyto!(unaligned(n), yc)
        @test bits_equal(collect(IB.axpy!(a, x, yu)), IB.axpy!(a, xc, copy(yc)))
        yu = copyto!(unaligned(n), yc)
        @test bits_equal(collect(IB.axpby!(a, x, -a, yu)), IB.axpby!(a, xc, -a, copy(yc)))
        xu = copyto!(unaligned(n), xc)
        @test bits_equal(collect(IB.scal!(a, xu)), IB.scal!(a, copy(xc)))
        @test bits_equal(collect(IB.copy!(unaligned(n), x)), xc)
        xu = copyto!(unaligned(n), xc)
        yu = copyto!(unaligned(n), yc)
        xr, yr = IB.rot!(copy(xc), copy(yc), 0.6, 0.8)
        IB.rot!(xu, yu, 0.6, 0.8)
        @test bits_equal(collect(xu), xr) && bits_equal(collect(yu), yr)
    end
    # Arrays and views of them are aligned, including empty views and a
    # matrix view whose first element is not the first of its parent.
    @test IB.components_aligned(view(zeros(8), 1:2:8))
    @test IB.components_aligned(view(zeros(ComplexF32, 8), 3:2))
    @test IB.layout(view(zeros(4, 4), 2:3, 2:4)) === IB.UnitStride()
    bytes = zeros(UInt8, 8 * 16 + 4)
    A = reshape(reinterpret(Float64, view(bytes, 5:(8 * 16 + 4))), 4, 4)
    @test IB.layout(A) === IB.GenericLayout()
end

@testitem "SIMD: strided addresses" setup = [SIMDCases] begin
    using Random, SIMD, InteractiveUtils
    using AllocCheck: check_allocs
    const IB = InnerBLAS
    rng = Xoshiro(81)
    # Strides 2, 3 and -1: element i of the address is element i of the view,
    # and the lanes of a vector equal those loaded through the view.
    for T in (Float32, Float64, ComplexF32, ComplexF64), r in (1:2:40, 2:3:40, 20:-1:1)
        R = real(T)
        p = randn(rng, T, 40)
        v = view(p, r)
        a = IB.Strided(v)
        @test IB.address(IB.NonUnitStride(), v) === a
        @test a.s == step(r)
        GC.@preserve p begin
            @test all(i -> a[i] === v[i], eachindex(v))
            for W in (2, 4)
                if T <: Real
                    @test IB.gather_vec(Vec{W,T}, a, 3) === IB.gather_vec(Vec{W,T}, v, 3)
                else
                    @test IB.gather_split(Vec{W,R}, a, 3) ===
                          IB.gather_split(Vec{W,R}, v, 3)
                end
                @test IB.gather_raw(Val(W), a, 3) === IB.gather_raw(Val(W), v, 3)
            end
            a[4] = T(7)
        end
        @test v[4] == T(7)
    end
    x = randn(rng, 9)
    @test IB.address(IB.UnitStride(), x) isa IB.Contiguous{Float64}
    @test IB.address(IB.GenericLayout(), x) === x
    # Elementwise kernels at a non-unit stride take one element per step.
    alg = IB.Vectorized{8,2}()
    @test IB.element_loop(IB.UnitStride(), alg) === alg
    @test IB.element_loop(IB.NonUnitStride(), alg) === IB.Vectorized{1,4}()
    @test IB.element_loop(IB.GenericLayout(), alg) === IB.Vectorized{1,4}()
    @test isempty(check_allocs(IB.gather_vec,
                               Tuple{Type{Vec{8,Float64}},IB.Strided{Float64},Int}))
    # The strided reductions load their lanes one at a time: no gather
    # instruction, whose index computation made them slower on x86.
    s = view(x, 1:2:9)
    for (f, args) in ((IB.vdot, (Val{8}, Val{4}, IB.NonUnitStride, IB.Trans,
                                 IB.Strided{Float64}, IB.Strided{Float64}, Int)),
                      (IB.vnrm2, (Val{8}, Val{1}, IB.NonUnitStride, IB.Strided{Float64},
                                  Int, Val{false})),
                      (IB.vasum, (Val{8}, Val{1}, IB.NonUnitStride,
                                  IB.Strided{ComplexF64}, Int)))
        code = sprint(io -> code_native(io, f, args; debuginfo=:none))
        @test !occursin("gather", code)
    end
end

@testitem "SIMD: horizontal and accumulator reductions" setup = [SIMDCases] begin
    using Random, SIMD
    const IB = InnerBLAS
    rng = Xoshiro(81)
    for (T, widths) in WIDTHS, W in widths, _ in 1:200
        # Magnitudes that differ widely, so that the order of the additions
        # changes the result.
        lanes = randn(rng, T, W) .* T(2) .^ rand(rng, -30:30, W)
        v = Vec{W,T}(Tuple(lanes))
        @test IB.hsum(v) === tree_reference(lanes)
    end
    a, b, c, d = (1.0, 1e-16, -1.0, 1e-16)
    @test IB.hsum(Vec{4,Float64}((a, b, c, d))) === (a + c) + (b + d)
    @test IB.hsum(Vec{1,Float64}((3.0,))) === 3.0
    lo, hi = IB.split_halves(Vec{4,Float64}((1.0, 2.0, 3.0, 4.0)))
    @test Tuple(lo) == (1.0, 2.0) && Tuple(hi) == (3.0, 4.0)
    @test IB.tree_sum((1.0, 1e-16, -1.0, 1e-16)) === (1.0 + 1e-16) + (-1.0 + 1e-16)
    @test IB.tree_sum((5.0,)) === 5.0
    # The tree splits into the first ceil(n/2) and the last floor(n/2). Values
    # of widely different magnitudes make every other order give other bits.
    function split_tree(v)
        length(v) == 1 && return v[1]
        h = cld(length(v), 2)
        return split_tree(v[1:h]) + split_tree(v[(h + 1):end])
    end
    @test IB.tree_sum((1.0, 1e-16, -1.0)) === (1.0 + 1e-16) + -1.0
    for n in 1:9, _ in 1:20
        vals = randn(rng, n) .* 2.0 .^ rand(rng, -40:40, n)
        @test IB.tree_sum(Tuple(vals)) === split_tree(vals)
        vs = Tuple(Vec{2,Float64}((v, -v / 3)) for v in vals)
        @test Tuple(IB.tree_sum(vs)) == Tuple(split_tree(collect(vs)))
    end
end

@testitem "SIMD: split complex data" setup = [TestUtils, SIMDCases] begin
    using Random, SIMD
    const IB = InnerBLAS
    rng = Xoshiro(82)
    for (R, widths) in WIDTHS, W in widths
        x = randn(rng, Complex{R}, 2W + 1)
        re, im = IB.load_split(Vec{W,R}, x, 2)
        @test Tuple(re) == Tuple(real.(x[2:(W + 1)])) &&
              Tuple(im) == Tuple(imag.(x[2:(W + 1)]))
        @test Tuple(IB.interleave(re, im)) ==
              Tuple(reinterpret(R, x[2:(W + 1)]))
        z = zeros(Complex{R}, 2W + 1)
        IB.store_split!(z, 3, re, im)
        @test z[3:(W + 2)] == x[2:(W + 1)] && count(!iszero, z) == W
        s = view(x, 1:2:length(x))
        gr, gi = IB.gather_split(Vec{W,R}, s, 1)
        @test Tuple(gr) == Tuple(real.(s[1:W])) && Tuple(gi) == Tuple(imag.(s[1:W]))
        # Each lane of the split multiply-add has the bits of the reference
        # kernel's update, conjugated and not.
        for conj_a in (false, true), _ in 1:50
            a = randn(rng, Complex{R}, W)
            b = randn(rng, Complex{R}, W)
            s0 = randn(rng, Complex{R}, W)
            sr, si = IB.split_fma(Val(conj_a), Vec{W,R}(Tuple(real.(s0))),
                                  Vec{W,R}(Tuple(imag.(s0))), Vec{W,R}(Tuple(real.(a))),
                                  Vec{W,R}(Tuple(imag.(a))), Vec{W,R}(Tuple(real.(b))),
                                  Vec{W,R}(Tuple(imag.(b))))
            expected = fma_dot_written.(s0, conj_a ? conj.(a) : a, b)
            @test all(k -> complex(sr[k], si[k]) === expected[k], 1:W)
        end
    end
end

@testitem "SIMD: interleaved complex arithmetic" setup = [SIMDCases, TestUtils] begin
    using Random, SIMD
    const IB = InnerBLAS
    assert_fp_environment()
    rng = Xoshiro(83)
    for (R, widths) in WIDTHS, W in widths
        C = Complex{R}
        special = C[complex(R(-0.0), R(0.0)), complex(R(0.0), R(-0.0)),
                    complex(nextfloat(zero(R)), -nextfloat(zero(R))),
                    complex(R(Inf), one(R)), complex(one(R), R(-Inf)),
                    complex(R(NaN), one(R)), complex(one(R), R(NaN))]
        scalars = (R(0.7), C(0.3, -1.1), C(0.7, 0.0), C(0.7, -0.0),
                   C(-0.0, 0.0))
        for offset in 0:length(special)
            x = randn(rng, C, W)
            y = randn(rng, C, W)
            if offset > 0
                x .= [special[mod1(i + offset, length(special))] for i in 1:W]
                y .= reverse(x)
            end
            xv = IB.rget(IB.UnitStride(), Val(W), x, 1)
            yv = IB.rget(IB.UnitStride(), Val(W), y, 1)
            for α in scalars
                scaled = collect(reinterpret(C, collect(Tuple(IB.raw_scale(α, xv)))))
                updated = collect(reinterpret(C, collect(Tuple(IB.raw_axpy(α, xv, yv)))))
                @test bits_equal(scaled, IB.scale.(α, x); nan_bits=false)
                @test bits_equal(updated, IB.fma_axpy.(α, x, y); nan_bits=false)
            end
        end
    end
end

@testitem "SIMD: tails of halving width" begin
    const IB = InnerBLAS
    width(::Val{w}) where {w} = w
    for W in (2, 4, 8, 16), start in (1, 5), r in 0:(W - 1)
        steps = Tuple{Int,Int}[]
        IB.foreach_tail((v, i) -> push!(steps, (width(v), i)), Val(W), start, start + r - 1)
        widths = first.(steps)
        @test sum(widths; init=0) == r
        @test issorted(widths; rev=true) && allunique(widths) && all(ispow2, widths)
        @test all(w -> w < W, widths)
        # The steps cover the tail in order, without gaps.
        @test last.(steps) == start .+ cumsum([0; widths[1:(end - 1)]])[1:length(steps)]
    end
end

@testitem "SIMD: elementwise loops and raw components" begin
    using Random
    const IB = InnerBLAS
    width(::Val{w}) where {w} = w
    # foreach_vector passes every index to exactly one call, in order, with
    # full vectors first.
    for (W, U) in ((1, 1), (2, 1), (4, 3), (8, 2)), n in 0:(3 * U * W + W)
        steps = Tuple{Int,Int}[]
        IB.foreach_vector((v, i) -> push!(steps, (width(v), i)), IB.Vectorized{W,U}(), n)
        covered = reduce(vcat, [collect(i:(i + w - 1)) for (w, i) in steps]; init=Int[])
        @test covered == 1:n
        full = count(s -> s[1] == W, steps)
        @test full == n ÷ W && all(s -> s[1] == W, steps[1:full])
    end
    # rget reads the components of w elements unchanged, in storage order, for
    # every layout, and rput! stores them to a unit-stride array; raw_fill
    # repeats one element.
    rng = Xoshiro(55)
    for T in (Float32, ComplexF64), w in (1, 2, 4)
        x = randn(rng, T, 9)
        x[3] = T <: Complex ? complex(-0.0, NaN) : T(NaN)
        V = IB.raw_type(Val(w), T)
        @test V === (T <: Complex ? IB.Vec{2w,real(T)} : IB.Vec{w,T})
        stored = collect(reinterpret(real(T), x[2:(w + 1)]))
        for (lay, v) in ((IB.UnitStride(), x), (IB.NonUnitStride(), view(x, 1:1:9)),
                         (IB.GenericLayout(), x))
            r = IB.rget(lay, Val(w), v, 2)
            @test isequal(collect(Tuple(r)), stored)
            y = zeros(T, 9)
            IB.rput!(IB.UnitStride(), y, 5, r)
            @test isequal(y[5:(w + 4)], x[2:(w + 1)]) && all(iszero, y[1:4])
        end
        a = T <: Complex ? T(1.5, -2) : T(1.5)
        @test collect(Tuple(IB.raw_fill(Val(w), a))) ==
              collect(reinterpret(real(T), fill(a, w)))
    end
end

@testitem "SIMD: primitive loops vectorize and allocate nothing" setup = [SIMDCases] begin
    using Random, SIMD
    using AllocCheck: check_allocs
    include(joinpath(@__DIR__, "..", "dev", "asm.jl"))
    const IB = InnerBLAS
    rng = Xoshiro(83)
    # Within 2n u of the sum of absolute products, a loose bound of a sum
    # of 10W products in any order.
    close_to(s, exact, terms) = abs(s - exact) <= length(terms) * eps(real(typeof(s))) *
                                                  sum(abs, terms)
    for (T, W) in ((Float64, 2), (Float64, 4), (Float64, 8), (Float32, 16))
        x = randn(rng, T, 10W)
        y = randn(rng, T, 10W)
        @test close_to(primitive_dot(Val(W), x, y), sum(big.(x) .* y), x .* y)
        cx = randn(rng, Complex{T}, 10W)
        cy = randn(rng, Complex{T}, 10W)
        @test close_to(primitive_dotc(Val(W), cx, cy), sum(conj.(big.(cx)) .* cy),
                       conj.(cx) .* cy)
        mktempdir() do dir
            for (f, args) in ((primitive_dot, (Val{W}, Vector{T}, Vector{T})),
                              (primitive_dotc,
                               (Val{W}, Vector{Complex{T}}, Vector{Complex{T}})))
                loops = inspect_code(f, args; name="loop", outdir=dir)
                @test !isempty(loops)
                # The innermost loop does its arithmetic in vector FMAs only
                # and keeps its values in registers.
                @test all(l -> l.vector_fma > 0 && l.scalar_fp == 0 && l.stack == 0, loops)
            end
        end
        # Allocation is checked at the widest vector of each type.
        W in (8, 16) || continue
        @test isempty(check_allocs(IB.hsum, Tuple{Vec{W,T}}))
        @test isempty(check_allocs(primitive_dot, Tuple{Val{W},Vector{T},Vector{T}}))
        @test isempty(check_allocs(primitive_dotc,
                                   Tuple{Val{W},Vector{Complex{T}},Vector{Complex{T}}}))
        @test isempty(check_allocs(IB.gather_vec,
                                   Tuple{Type{Vec{W,T}},typeof(view(x, 1:2:9)),Int}))
    end
end

@testitem "SIMD: default width" begin
    const IB = InnerBLAS
    @test IB.DEFAULT_VECTOR_BYTES == 64
    @test IB.default_width(Float64) == 8 && IB.default_width(ComplexF64) == 8
    @test IB.default_width(Float32) == 16 && IB.default_width(ComplexF32) == 16
    @test IB.narrow_width(Float64) == 4 && IB.narrow_width(ComplexF32) == 8
    # The width is a constant of the type, so a kernel's default algorithm is
    # inferred without a run-time value.
    @test Base.return_types(IB.default_width, (Type{Float64},)) == [Int]
    width_of(::Type{T}) where {T} = Val(IB.default_width(T))
    @test (@inferred width_of(Float32)) === Val(16)
    @test (@inferred width_of(ComplexF64)) === Val(8)
end

@testitem "SIMD: stride-two loads touch only operand elements" begin
    using InteractiveUtils, SIMD
    const IB = InnerBLAS
    load_lanes(p::Ptr{T}, ::Val{W}, ::Val{F}) where {T,W,F} =
        IB.gather_vec(Vec{W,T}, IB.StrideTwo{T,F}(p), 1)
    for T in (Float32, Float64), W in (2, 4, 8, 16), forward in (true, false)
        ir = sprint(io -> code_llvm(io, load_lanes,
                    Tuple{Ptr{T},Val{W},Val{forward}}; debuginfo=:none))
        # Atomic scalar loads cannot widen across neighboring storage.
        @test count("load atomic ", ir) == W
        @test !occursin(r"load(?: atomic)? <", ir)
        data = T.(1:(2W))
        start = forward ? 1 : 2W - 1
        lanes = GC.@preserve data load_lanes(pointer(data, start), Val(W), Val(forward))
        @test Tuple(lanes) == ntuple(k -> data[start + (forward ? 2 : -2) * (k - 1)], W)
    end
end
