# Exact-bit alternatives for the no-workspace SYMV/HEMV row blocks.
# julia -t1 --project=bench bench/symv_focus.jl rows Float32 0.01
include("level2_study.jl")

# The element M[i, j] of the dense symmetric or Hermitian (`herm`) matrix from
# the stored triangle, the diagonal of a Hermitian one its real part with a
# zero imaginary part: the elements that the sums take, which the
# measurement scripts read one at a time (bench/symv_focus.jl).
@inline function dense_element(upper::Bool, herm, a::IB.ColumnAddress{T}, i::Int,
                               j::Int) where {T}
    if i == j
        d = @inbounds(a[i, i])
        return IB.is_herm(herm) ? T(complex(real(d), zero(real(d)))) : d
    end
    (i < j) == upper && return @inbounds(a[i, j])
    e = @inbounds(a[j, i])
    return IB.is_herm(herm) ? conj(e) : e
end


@inline function scalar_row_store!(accs::NTuple{V,Any}, alpha, beta, y, r) where {V}
    W = IB.lanes_of(first(accs))
    for v in 1:V, l in 1:W
        i = r + (v - 1) * W + l - 1
        @inbounds y[i] = IB.finish(alpha, beta, IB.lane(accs[v], l), IB.ElementLoad(y, i))
    end
    return nothing
end

# The original production driver, retained for comparisons after a change
# to the final stores or the remainder. Arithmetic in the full blocks is
# shared with the production driver.
@noinline function scalar_row_baseline!(::Val{W}, upper, herm, alpha,
                                        A::AbstractMatrix{T}, x, beta, y, n) where {W,T}
    a = IB.ColumnAddress(A)
    V = IB.symv_row_vectors(T)
    GC.@preserve A begin
        r = 1
        while r + V * W - 1 <= n
            scalar_row_store!(IB.symv_block_sums(Val(W), Val(V), upper, herm, a, x, n, r),
                              alpha, beta, y, r)
            r += V * W
        end
        while r + W - 1 <= n
            scalar_row_store!(IB.symv_block_sums(Val(W), Val(1), upper, herm, a, x, n, r),
                              alpha, beta, y, r)
            r += W
        end
        @inbounds for i in r:n
            s = zero(T)
            for j in 1:n
                s = IB.fma_dot(s, dense_element(upper, herm, a, i, j), x[j])
            end
            y[i] = IB.finish(alpha, beta, s, IB.ElementLoad(y, i))
        end
    end
    return y
end

@inline function row_store!(accs::NTuple{V,Any}, alpha, beta, y, r) where {V}
    W = IB.lanes_of(first(accs))
    lay = IB.layout(y)
    for v in 1:V
        acc = accs[v]
        if acc isa IB.Vec
            IB.store_block!(lay, Val(W), alpha, beta, y, r + (v - 1) * W, acc)
        else
            IB.store_block!(lay, Val(W), alpha, beta, y, r + (v - 1) * W, acc...)
        end
    end
    return nothing
end

@inline function row_tail!(::Val{W}, upper, herm, alpha, a, x, beta, y, n, r) where {W}
    if r + W - 1 <= n
        row_store!(IB.symv_block_sums(Val(W), Val(1), upper, herm, a, x, n, r),
                   alpha, beta, y, r)
        r += W
    end
    W > 1 && row_tail!(Val(W ÷ 2), upper, herm, alpha, a, x, beta, y, n, r)
    return nothing
end

@noinline function row_candidate!(::Val{W}, ::Val{V}, ::Val{TAIL}, upper, herm, alpha,
                                  A::AbstractMatrix{T}, x, beta, y, n) where {W,V,TAIL,T}
    a = IB.ColumnAddress(A)
    GC.@preserve A begin
        r = 1
        while r + V * W - 1 <= n
            row_store!(IB.symv_block_sums(Val(W), Val(V), upper, herm, a, x, n, r),
                       alpha, beta, y, r)
            r += V * W
        end
        while r + W - 1 <= n
            row_store!(IB.symv_block_sums(Val(W), Val(1), upper, herm, a, x, n, r),
                       alpha, beta, y, r)
            r += W
        end
        if TAIL
            row_tail!(Val(W ÷ 2), upper, herm, alpha, a, x, beta, y, n, r)
        else
            @inbounds for i in r:n
                s = zero(T)
                for j in 1:n
                    s = IB.fma_dot(s, dense_element(upper, herm, a, i, j), x[j])
                end
                y[i] = IB.finish(alpha, beta, s, IB.ElementLoad(y, i))
            end
        end
    end
    return y
end

function row_trials(T; sizes=(31, 64, 127, 128, 255, 256, 513))
    list = []
    rng = Xoshiro(902)
    W = IB.default_width(T)
    width = Val(W)
    narrow = Val(min(W, 4))
    for n in sizes, uplo in ('U', 'L'), herm in (T <: Complex ? (false, true) : (false,))
        c = Case(SymvKernel(herm, uplo), T, n, n; alpha=0.7, beta=-0.3)
        o = make_operands(c, rng)
        f = herm ? IB.hemv! : IB.symv!
        alg = IB.default_algorithm(f, T)
        h = Val(herm)
        expected = f(uplo, c.alpha, o.A, o.x, c.beta, copy(o.y), alg)
        variants = (("default", () -> scalar_row_baseline!(width, uplo == 'U', herm,
                        c.alpha, o.A, o.x, c.beta, o.y, n)),
                    ("current", () -> begin
                        IB.symv_row_blocks!(alg, uplo == 'U', h, c.alpha,
                                            o.A, o.x, c.beta, o.y, n)
                        o.y
                    end),
                    ("vector-store", () -> row_candidate!(width, Val(4), Val(false),
                        uplo == 'U', herm, c.alpha, o.A, o.x, c.beta, o.y, n)),
                    ("vector-tail", () -> row_candidate!(width, Val(4), Val(true),
                        uplo == 'U', herm, c.alpha, o.A, o.x, c.beta, o.y, n)),
                    ("narrow-rows", () -> row_candidate!(narrow, Val(4), Val(true),
                        uplo == 'U', herm, c.alpha, o.A, o.x, c.beta, o.y, n)))
        for (name, run) in variants
            reset = () -> restore!(c, o)
            reset()
            @assert reinterpret(UInt8, run()) == reinterpret(UInt8, expected)
            push!(list, trial(c, o, name, run; reset,
                             extra=Dict("workspace"=>false, "exact_bits"=>true)))
        end
    end
    return list
end

abspath(PROGRAM_FILE) == @__FILE__() &&
    level2_study_main(ARGS; builders=Dict("rows"=>row_trials), seeds=Dict("rows"=>902),
                      prefix="symv-focus")
