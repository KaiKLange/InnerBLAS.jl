# Kernels of the form of `gemv!` with 'N' on Float64 columns that start at
# multiples of 64 bytes or not: y = A*x for 128 rows, in blocks of U vectors
# of W rows whose accumulators run over all columns, as `gemv_n_block!`.
# Each variant gives every element of y the same operations, so the same bits.
#
# - `split`: a load of W rows per vector at the address of the rows; for a
#   column that does not start at a multiple of 64 bytes, every load of 64
#   bytes spans two cache lines.
# - `shifted`: loads of the vectors at multiples of 64 bytes, U + 1 per
#   column, and a shuffle of two of them into the vector of the rows. The
#   offset of column j cycles by `ld mod W` elements per column, so in chunks
#   of W columns that start at an offset of 0 every shuffle is a constant.
# - `narrow`: vectors of 32 bytes, of which every other one spans two lines.
# - `prefetch`: `split` with a prefetch of the lines of the column D columns
#   ahead (`all`), or of its last line only (`last`).
#
# Usage: taskset -c 2 julia --project=bench <this file>

using SIMD, Chairmarks

@inline prefetch(p::Ptr) = ccall("llvm.prefetch.p0", llvmcall, Cvoid,
                                 (Ptr{Cvoid}, Int32, Int32, Int32), p, Int32(0), Int32(3),
                                 Int32(1))

@inline step(::Val{W}, ::Val{U}, q, xj, accs) where {W,U} =
    ntuple(r -> fma(vload(Vec{W,Float64}, q + (r - 1) * 8W), xj, accs[r]), Val(U))

@inline function split_block(::Val{W}, ::Val{U}, ::Val{D}, ::Val{L}, p, ld, x,
                             n) where {W,U,D,L}
    accs = ntuple(_ -> zero(Vec{W,Float64}), Val(U))
    @inbounds for j in 1:n
        q = p + (j - 1) * ld * 8
        if D > 0
            pf = q + D * ld * 8
            if L == :last
                prefetch(pf + U * W * 8)
            else
                for r in 0:U
                    prefetch(pf + r * 64)
                end
            end
        end
        accs = step(Val(W), Val(U), q, Vec{W,Float64}(x[j]), accs)
    end
    return accs
end

@inline shifted(a::Vec{8,Float64}, b::Vec{8,Float64}, ::Val{c}) where {c} =
    shufflevector(a, b, Val(ntuple(l -> c + l - 1, Val(8))))
@inline function shifted_column(::Val{U}, ::Val{c}, pa, xj, accs) where {U,c}
    c == 0 && return ntuple(r -> fma(vload(Vec{8,Float64}, pa + (r - 1) * 64), xj, accs[r]),
                            Val(U))
    vs = ntuple(r -> vload(Vec{8,Float64}, pa + (r - 1) * 64), Val(U + 1))
    return ntuple(r -> fma(shifted(vs[r], vs[r + 1], Val(c)), xj, accs[r]), Val(U))
end
@generated function shifted_chunk(::Val{U}, ::Val{s}, q, ld, x, j, accs) where {U,s}
    ex = Expr(:block)
    for t in 0:7
        push!(ex.args, quote
            pa = Ptr{Float64}(UInt(q + $t * ld * 8) & ~UInt(63))
            accs = shifted_column(Val($U), Val($(mod(t * s, 8))), pa,
                                  Vec{8,Float64}(@inbounds x[j + $t]), accs)
        end)
    end
    push!(ex.args, :(return accs))
    return ex
end
# The first column starts at a multiple of 64 bytes and n is a multiple of 8.
@inline function shifted_block(::Val{U}, ::Val{s}, p, ld, x, n) where {U,s}
    accs = ntuple(_ -> zero(Vec{8,Float64}), Val(U))
    for j in 1:8:n
        accs = shifted_chunk(Val(U), Val(s), p + (j - 1) * ld * 8, ld, x, j, accs)
    end
    return accs
end

function product!(y, A, x, block, ::Val{W}, ::Val{U}) where {W,U}
    p, ld, n = pointer(A), stride(A, 2), size(A, 2)
    for i in 1:(U * W):(length(y) - U * W + 1)
        accs = block(p + (i - 1) * 8, ld, x, n)
        for r in 1:U
            vstore(accs[r], pointer(y, i + (r - 1) * W))
        end
    end
    return y
end

# A matrix of ld × n Float64 whose first column starts at a multiple of 64 bytes.
function aligned_matrix(ld, n)
    buf = Vector{Float64}(undef, ld * n + 8)
    off = (64 - Int(UInt(pointer(buf)) % 64)) % 64 ÷ 8
    A = reshape(view(buf, (off + 1):(off + ld * n)), ld, n)
    A .= randn(ld, n)
    return A
end

function main()
    m = 128
    for ld in (159, 160), n in (8, 96, 400)
        A, x = aligned_matrix(ld, n), randn(n)
        s = Val(mod(ld, 8))
        variants = (("split U=2", Val(8), Val(2),
                     (p, ld, x, n) -> split_block(Val(8), Val(2), Val(0), Val(:all), p, ld, x, n)),
                    ("split U=4", Val(8), Val(4),
                     (p, ld, x, n) -> split_block(Val(8), Val(4), Val(0), Val(:all), p, ld, x, n)),
                    ("shifted U=4", Val(8), Val(4),
                     (p, ld, x, n) -> shifted_block(Val(4), s, p, ld, x, n)),
                    ("narrow U=8", Val(4), Val(8),
                     (p, ld, x, n) -> split_block(Val(4), Val(8), Val(0), Val(:all), p, ld, x, n)),
                    ("prefetch all D=4", Val(8), Val(4),
                     (p, ld, x, n) -> split_block(Val(8), Val(4), Val(4), Val(:all), p, ld, x, n)),
                    ("prefetch last D=4", Val(8), Val(4),
                     (p, ld, x, n) -> split_block(Val(8), Val(4), Val(4), Val(:last), p, ld, x, n)))
        reference = product!(zeros(m), A, x, variants[1][4], Val(8), Val(2))
        for (name, W, U, block) in variants
            y = zeros(m)
            product!(y, A, x, block, W, U) == reference || error("$name: other bits")
            t = minimum(_ -> (@b product!(y, A, x, block, W, U) seconds = 0.1).time, 1:3)
            println("ld = $ld\tn = $n\t$name\t", round(Int, 1e9 * t), " ns")
        end
    end
end

main()
