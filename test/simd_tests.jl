# Tests of the vector primitives (doc/design.md, section 3) for the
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

@testitem "SIMD: loads, stores and gathers" tags = [:other] setup = [SIMDCases, TestUtils] begin
    using Random, StableRNGs, SIMD
    const IB = InnerBLAS
    rng = StableRNG(80)
    for (T, widths) in WIDTHS, W in widths
        x = test_randn(rng, T, 3W + 1)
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

@testitem "SIMD: loads and stores convert the lanes to the compute type" tags = [:other] setup = [
    SIMDCases, TestUtils,
] begin
    using Random, StableRNGs, SIMD
    const IB = InnerBLAS
    rng = StableRNG(81)
    # A load of a vector of another lane type than the array converts each
    # lane as the scalar conversion does; a store converts back, with the
    # rounding of the scalar conversion. With the same type the lanes are
    # the loaded ones.
    for (T, F) in ((Float16, Float32), (Float16, Float64), (Int8, Float32), (Int32, Float64),
                   (Float32, Float64), (Float64, Float64)),
        W in (2, 4, 8)
        x = T <: AbstractFloat ? test_randn(rng, T, 3W + 1) : rand(rng, T, 3W + 1)
        xs = view(x, 1:2:length(x))
        @test IB.lanes(Vec{W,F}, IB.load_vec(Vec{W,T}, x, 1)) isa Vec{W,F}
        @test Tuple(IB.load_vec(Vec{W,F}, x, 2)) === Tuple(F.(x[2:(W + 1)]))
        @test Tuple(IB.gather_vec(Vec{W,F}, xs, 2)) === Tuple(F.(xs[2:(W + 1)]))
        @test Tuple(IB.vget(IB.UnitStride(), Vec{W,F}, x, 1)) === Tuple(F.(x[1:W]))
        GC.@preserve x begin
            @test Tuple(IB.gather_vec(Vec{W,F}, IB.Strided(xs), 1)) === Tuple(F.(xs[1:W]))
            @test Tuple(IB.vget(IB.UnitStride(), Vec{W,F}, IB.Contiguous(x), 2)) ===
                  Tuple(F.(x[2:(W + 1)]))
        end
        T <: AbstractFloat && GC.@preserve x begin
            @test Tuple(IB.gather_vec(Vec{W,F}, IB.StrideTwo{T,true}(pointer(x, 1)), 1)) ===
                  Tuple(F.(x[1:2:(2W - 1)]))
        end
        # The store rounds to the element type of a floating-point array; no
        # kernel stores into an integer array through a vector.
        v = Vec{W,F}(ntuple(k -> F(x[k]) + F(1 // 3), Val(W)))
        if T <: AbstractFloat
            z = zeros(T, W + 1)
            IB.store_vec!(z, 2, v)
            @test Tuple(z[2:(W + 1)]) === T.(Tuple(v)) && iszero(z[1])
        end
        C = Complex{T}
        c = C.(x[1:(2W + 1)], x[2:(2W + 2)])
        cs = view(c, 1:2:length(c))
        re, im = IB.load_split(Vec{W,F}, c, 2)
        @test Tuple(re) === Tuple(F.(real.(c[2:(W + 1)]))) &&
              Tuple(im) === Tuple(F.(imag.(c[2:(W + 1)])))
        re, im = IB.gather_split(Vec{W,F}, cs, 1)
        @test Tuple(re) === Tuple(F.(real.(cs[1:W]))) && Tuple(im) === Tuple(F.(imag.(cs[1:W])))
        GC.@preserve c begin
            re, im = IB.gather_split(Vec{W,F}, IB.Strided(cs), 1)
            @test Tuple(re) === Tuple(F.(real.(cs[1:W]))) &&
                  Tuple(im) === Tuple(F.(imag.(cs[1:W])))
        end
        if T <: AbstractFloat
            w = zeros(C, W + 1)
            IB.store_split!(w, 2, v, -v)
            @test Tuple(w[2:(W + 1)]) === C.(T.(Tuple(v)), T.(Tuple(-v))) && iszero(w[1])
        end
    end
end

@testitem "SIMD: strided vectors with unaligned components" tags = [:other] setup = [TestUtils] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(82)
    # A reinterpretation of bytes from an odd offset is strided, but its
    # components are not aligned. It takes the generic layout, which reads and
    # writes it through its indexing, at unit stride and at stride 2, and
    # every kernel gives the bits of a contiguous copy.
    for T in (Float32, Float64, ComplexF32, ComplexF64), s in (1, 2), n in (1, 7, 40, 301)
        function unaligned(n)
            bytes = zeros(UInt8, s * n * sizeof(T) + 1)
            v = view(reinterpret(T, view(bytes, 2:length(bytes))), 1:s:(s * n))
            copyto!(v, test_randn(rng, T, n))
            return v
        end
        x = unaligned(n)
        y = unaligned(n)
        @test stride(x, 1) == s && !IB.components_aligned(x)
        @test IB.layout(x) === IB.GenericLayout() && IB.layout(x, y) === IB.GenericLayout()
        xc, yc = collect(x), collect(y)
        d(f) = IB.default_algorithm(f, T)
        @test bits_equal(IB.dotc(x, y, d(IB.dotc)), IB.dotc(xc, yc, d(IB.dotc)))
        @test bits_equal(IB.asum(x, d(IB.asum)), IB.asum(xc, d(IB.asum)))
        @test bits_equal(IB.nrm2(x, d(IB.nrm2)), IB.nrm2(xc, d(IB.nrm2)))
        @test IB.iamax(x, d(IB.iamax)) == IB.iamax(xc, d(IB.iamax))
        # The updates write to unaligned views.
        a = T <: Complex ? T(0.5, -1) : T(0.5)
        yu = copyto!(unaligned(n), yc)
        @test bits_equal(collect(IB.axpy!(a, x, yu, d(IB.axpy!))), IB.axpy!(a, xc, copy(yc), d(IB.axpy!)))
        yu = copyto!(unaligned(n), yc)
        @test bits_equal(collect(IB.axpby!(a, x, -a, yu, d(IB.axpby!))), IB.axpby!(a, xc, -a, copy(yc), d(IB.axpby!)))
        xu = copyto!(unaligned(n), xc)
        @test bits_equal(collect(IB.scal!(a, xu, d(IB.scal!))), IB.scal!(a, copy(xc), d(IB.scal!)))
        @test bits_equal(collect(IB.copy!(unaligned(n), x)), xc)
        xu = copyto!(unaligned(n), xc)
        yu = copyto!(unaligned(n), yc)
        xr, yr = IB.rot!(copy(xc), copy(yc), 0.6, 0.8, d(IB.rot!))
        IB.rot!(xu, yu, 0.6, 0.8, d(IB.rot!))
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

@testitem "SIMD: strided addresses, and allocation" tags = [:other, :allocation] setup = [SIMDCases, TestUtils] begin
    using Random, StableRNGs, SIMD, InteractiveUtils
    using AllocCheck: check_allocs
    const IB = InnerBLAS
    rng = StableRNG(81)
    # Strides 2, 3 and -1: element i of the address is element i of the view,
    # and the lanes of a vector equal those loaded through the view.
    for T in (Float32, Float64, ComplexF32, ComplexF64), r in (1:2:40, 2:3:40, 20:-1:1)
        R = real(T)
        p = test_randn(rng, T, 40)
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
    x = test_randn(rng, Float64, 9)
    @test IB.address(IB.UnitStride(), x) isa IB.Contiguous{Float64}
    @test IB.address(IB.GenericLayout(), x) === x
    # Elementwise kernels at a non-unit stride take one element per step.
    alg = IB.Vectorized{8,2}()
    @test IB.element_loop(IB.UnitStride(), alg) === alg
    @test IB.element_loop(IB.NonUnitStride(), alg) === IB.Vectorized{1,4}()
    @test IB.element_loop(IB.GenericLayout(), alg) === IB.Vectorized{1,4}()
    @test isempty(check_allocs(IB.gather_vec,
                               Tuple{Type{Vec{8,Float64}},IB.Strided{Float64},Int}))
end

@testitem "SIMD: horizontal and accumulator reductions" tags = [:other] setup = [SIMDCases, TestUtils] begin
    using Random, StableRNGs, SIMD
    const IB = InnerBLAS
    rng = StableRNG(81)
    for (T, widths) in WIDTHS, W in widths, _ in 1:200
        # Magnitudes that differ widely, so that the order of the additions
        # changes the result.
        lanes = test_randn(rng, T, W) .* T(2) .^ rand(rng, -30:30, W)
        v = Vec{W,T}(Tuple(lanes))
        @test IB.hsum(v) === tree_reference(lanes)
    end
    # The combined tree of several vectors has the bits of `hsum` of each.
    for (T, widths) in WIDTHS, W in widths, N in 1:21
        vs = ntuple(_ -> Vec{W,T}(Tuple(test_randn(rng, T, W) .* T(2) .^ rand(rng, -30:30, W))),
                    N)
        @test all(map(===, IB.hsums(vs), map(IB.hsum, vs)))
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
        vals = test_randn(rng, Float64, n) .* 2.0 .^ rand(rng, -40:40, n)
        @test IB.tree_sum(Tuple(vals)) === split_tree(vals)
        vs = Tuple(Vec{2,Float64}((v, -v / 3)) for v in vals)
        @test Tuple(IB.tree_sum(vs)) == Tuple(split_tree(collect(vs)))
    end
end

@testitem "SIMD: split complex data" tags = [:other] setup = [TestUtils, SIMDCases] begin
    using Random, StableRNGs, SIMD
    const IB = InnerBLAS
    rng = StableRNG(82)
    for (R, widths) in WIDTHS, W in widths
        x = test_randn(rng, Complex{R}, 2W + 1)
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
            a = test_randn(rng, Complex{R}, W)
            b = test_randn(rng, Complex{R}, W)
            s0 = test_randn(rng, Complex{R}, W)
            sr, si = IB.split_fma(Val(conj_a), Vec{W,R}(Tuple(real.(s0))),
                                  Vec{W,R}(Tuple(imag.(s0))), Vec{W,R}(Tuple(real.(a))),
                                  Vec{W,R}(Tuple(imag.(a))), Vec{W,R}(Tuple(real.(b))),
                                  Vec{W,R}(Tuple(imag.(b))))
            expected = fma_dot_written.(s0, conj_a ? conj.(a) : a, b)
            @test all(k -> complex(sr[k], si[k]) === expected[k], 1:W)
        end
    end
end

@testitem "SIMD: interleaved complex arithmetic" tags = [:other] setup = [SIMDCases, TestUtils] begin
    using Random, StableRNGs, SIMD
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(83)
    for (R, widths) in WIDTHS, W in widths
        C = Complex{R}
        special = C[complex(R(-0.0), R(0.0)), complex(R(0.0), R(-0.0)),
                    complex(nextfloat(zero(R)), -nextfloat(zero(R))),
                    complex(R(Inf), one(R)), complex(one(R), R(-Inf)),
                    complex(R(NaN), one(R)), complex(one(R), R(NaN))]
        scalars = (R(0.7), C(0.3, -1.1), C(0.7, 0.0), C(0.7, -0.0),
                   C(-0.0, 0.0))
        for offset in 0:length(special)
            x = test_randn(rng, C, W)
            y = test_randn(rng, C, W)
            if offset > 0
                x .= [special[mod1(i + offset, length(special))] for i in 1:W]
                y .= reverse(x)
            end
            xv = IB.rget(IB.UnitStride(), Val(W), x, 1)
            yv = IB.rget(IB.UnitStride(), Val(W), y, 1)
            for α in scalars
                scaled = collect(reinterpret(C, collect(Tuple(IB.raw_scale(α, xv)))))
                updated = collect(reinterpret(C, collect(Tuple(IB.raw_axpy(α, xv, yv)))))
                @test bits_equal(scaled, scale_written.(α, x); nan_bits=false)
                @test bits_equal(updated, fma_axpy_written.(α, x, y); nan_bits=false)
            end
        end
    end
end

@testitem "SIMD: generated shuffles carry an inline hint" tags = [:other] begin
    using SIMD: Vec
    const IB = InnerBLAS
    # The shuffles are generated, so the hint is in each generated body; the
    # loops depend on them being inlined into the vector code.
    for R in (Float32, Float64), N in (2, 4, 8, 16)
        V = Vec{N,R}
        for (f, types) in ((IB.deinterleave, (V,)), (IB.interleave, (V, V)),
                           (IB.swap_components, (V,)), (IB.split_halves, (V,)),
                           (IB.concat2, (V, V)))
            @test only(code_lowered(f, types)).inlining == 1
        end
    end
end

@testitem "SIMD: tails of halving width" tags = [:other] begin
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

@testitem "SIMD: elementwise loops and raw components" tags = [:other] setup = [TestUtils] begin
    using Random, StableRNGs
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
    rng = StableRNG(55)
    for T in (Float32, ComplexF64), w in (1, 2, 4)
        x = test_randn(rng, T, 9)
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

@testitem "SIMD: primitive loop accuracy and allocation" tags = [:other, :allocation] setup = [SIMDCases, TestUtils] begin
    using Random, StableRNGs, SIMD
    using AllocCheck: check_allocs
    const IB = InnerBLAS
    rng = StableRNG(83)
    # Within 2n u of the sum of absolute products, a loose bound of a sum
    # of 10W products in any order.
    close_to(s, exact, terms) = abs(s - exact) <= length(terms) * eps(real(typeof(s))) *
                                                  sum(abs, terms)
    for (T, W) in ((Float64, 2), (Float64, 4), (Float64, 8), (Float32, 16))
        x = test_randn(rng, T, 10W)
        y = test_randn(rng, T, 10W)
        @test close_to(primitive_dot(Val(W), x, y), sum(big.(x) .* y), x .* y)
        cx = test_randn(rng, Complex{T}, 10W)
        cy = test_randn(rng, Complex{T}, 10W)
        @test close_to(primitive_dotc(Val(W), cx, cy), sum(conj.(big.(cx)) .* cy),
                       conj.(cx) .* cy)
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

@testitem "SIMD: default width" tags = [:other] begin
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

@testitem "SIMD: stride-two loads touch only operand elements" tags = [:other] begin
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

@testitem "SIMD: the tile stores convert to the storage type" tags = [:other] setup = [SIMDCases, TestUtils] begin
    using Random, StableRNGs, SIMD
    const IB = InnerBLAS
    rng = StableRNG(83)
    # The stores of the register tiles into C take the register type of the
    # accumulators and round once into the element type of C: the masked
    # column stores of `gemm!`, its element and masked row stores, and the
    # stores of the `trsm!` tiles.
    U = IB.UnitStride()
    for (T, F) in ((Float16, Float32), (Float32, Float32), (Float32, Float64)), W in (4, 8)
        α, β = F(0.75), F(-0.5)
        acc = Vec{W,F}(ntuple(k -> F(k) / 3, Val(W)))
        y = test_randn(rng, T, W + 1)
        yw = F.(y)
        expected = collect(T.(IB.fma_axpy.(α, Tuple(acc), IB.scale.(β, yw[2:(W + 1)]))))
        for rows in (1, W - 1, W)
            y1 = copy(y)
            GC.@preserve y1 IB.store_rows!(U, Val(W), α, β, IB.Contiguous(y1), 2, rows, acc)
            @test bits_equal(y1[2:(rows + 1)], expected[1:rows]) &&
                  bits_equal(y1[(rows + 2):end], y[(rows + 2):end]) && y1[1] == y[1]
            y1 = copy(y)
            GC.@preserve y1 IB.store_rows!(U, Val(W), α, β, IB.Contiguous(y1), 2, (2, rows),
                                           acc)
            @test bits_equal(y1[3:(rows + 1)], expected[2:rows]) && y1[2] == y[2]
            y1 = copy(y)
            GC.@preserve y1 begin
                p = pointer(y1, 2)
                IB.store_masked!(α, β, p, IB.lane_mask(Val(W), rows), acc)
            end
            @test bits_equal(y1[2:(rows + 1)], expected[1:rows])
            # The element store takes lane `rows` of the accumulator at the
            # element the pointer addresses.
            y1 = copy(y)
            GC.@preserve y1 IB.element_store!(α, β, pointer(y1, 2), acc, rows)
            @test bits_equal(y1[2], T(IB.fma_axpy(α, acc[rows], IB.scale(β, yw[2]))))
            y1 = copy(y)
            GC.@preserve y1 IB.trsm_store!(Vec{W,F}, IB.ColumnPanel{T}(pointer(y1, 2), W), 1, 1,
                                           acc, rows)
            @test bits_equal(y1[2:(rows + 1)], collect(T.(Tuple(acc))[1:rows]))
        end
        # Complex: the parts of the accumulators, interleaved into C.
        C = Complex{T}
        c = test_randn(rng, C, W + 1)
        cw = Complex{F}.(c)
        sr, si = acc, -acc
        exp_c = collect(C.(IB.fma_axpy.(α, complex.(Tuple(sr), Tuple(si)),
                                        IB.scale.(β, cw[2:(W + 1)]))))
        for rows in (1, W - 1, W)
            c1 = copy(c)
            GC.@preserve c1 IB.store_rows!(U, Val(W), α, β, IB.Contiguous(c1), 2, rows, sr, si)
            @test bits_equal(c1[2:(rows + 1)], exp_c[1:rows]) && c1[1] == c[1]
            c1 = copy(c)
            GC.@preserve c1 IB.trsm_store!(Vec{W,F}, IB.ColumnPanel{C}(pointer(c1, 2), W), 1, 1,
                                           (sr, si), rows)
            @test bits_equal(c1[2:(rows + 1)], collect(C.(complex.(Tuple(sr), Tuple(si)))[1:rows]))
        end
    end
end
