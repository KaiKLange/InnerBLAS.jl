# The update `C = C*x + x` of 18 columns of a matrix by vectors of eight
# Float64 lanes with a masked last vector, in the orders of a tile store:
# column by column, with the stores of a column after the loads of the next
# one, and with every load of a tile before its first store. A masked store
# covers the bytes of its whole vector, which reach into the next column,
# and the load of that column waits for it.
# Prints the time per column in ns, the least of seven batches.
using SIMD
const V = Vec{8,Float64}
@inline lane_mask(rows) = Vec{8,Int}((1, 2, 3, 4, 5, 6, 7, 8)) <= rows
# Two vectors per column, the second masked to `rows` lanes, column by column.
@noinline function by_column!(C::Matrix{Float64}, n::Int, x::V, rows::Int)
    m = size(C, 1)
    mask = lane_mask(rows)
    for j in 1:n
        p = pointer(C, (j - 1) * m + 1)
        vstore(muladd(vload(V, p), x, x), p)
        vstore(muladd(vload(V, p + 64, mask), x, x), p + 64, mask)
    end
end
# The same in groups of six columns, as a tile: twelve loads, then twelve stores.
@noinline function loads_first!(C::Matrix{Float64}, n::Int, x::V, rows::Int)
    m = size(C, 1)
    mask = lane_mask(rows)
    for g in 0:6:n-6
        p = pointer(C, g * m + 1)
        whole = ntuple(i -> muladd(vload(V, p + 8m * (i - 1)), x, x), Val(6))
        last = ntuple(i -> muladd(vload(V, p + 8m * (i - 1) + 64, mask), x, x), Val(6))
        for i in 1:6
            vstore(whole[i], p + 8m * (i - 1))
            vstore(last[i], p + 8m * (i - 1) + 64, mask)
        end
    end
end
# The same in groups of six columns: the stores of a column follow the loads
# of the next one.
@noinline function next_loads_first!(C::Matrix{Float64}, n::Int, x::V, rows::Int)
    m = size(C, 1)
    mask = lane_mask(rows)
    for g in 0:6:n-6
        p = pointer(C, g * m + 1)
        whole = muladd(vload(V, p), x, x)
        last = muladd(vload(V, p + 64, mask), x, x)
        for i in 2:6
            q = p + 8m * (i - 1)
            next_whole = muladd(vload(V, q), x, x)
            next_last = muladd(vload(V, q + 64, mask), x, x)
            vstore(whole, q - 8m)
            vstore(last, q - 8m + 64, mask)
            whole, last = next_whole, next_last
        end
        vstore(whole, p + 40m)
        vstore(last, p + 40m + 64, mask)
    end
end
# One masked vector per column of fewer rows than lanes, column by column.
@noinline function one_vector!(C::Matrix{Float64}, n::Int, x::V, rows::Int)
    m = size(C, 1)
    mask = lane_mask(m)
    for j in 1:n
        p = pointer(C, (j - 1) * m + 1)
        vstore(muladd(vload(V, p, mask), x, x), p, mask)
    end
end
# The same in groups of six columns: six loads, then six stores.
@noinline function one_vector_first!(C::Matrix{Float64}, n::Int, x::V, rows::Int)
    m = size(C, 1)
    mask = lane_mask(m)
    for g in 0:6:n-6
        p = pointer(C, g * m + 1)
        values = ntuple(i -> muladd(vload(V, p + 8m * (i - 1), mask), x, x), Val(6))
        for i in 1:6
            vstore(values[i], p + 8m * (i - 1), mask)
        end
    end
end
# 18 columns of a matrix of 24, which keeps the masked lanes inside the array.
function per_column(f!, m)
    C = rand(m, 24)
    x = V(1e-9)
    f!(C, 18, x, m - 8)
    least = Inf
    for _ in 1:7
        start = time_ns()
        for _ in 1:20_000
            f!(C, 18, x, m - 8)
        end
        least = min(least, (time_ns() - start) / 20_000)
    end
    return round(least / 18; digits=2)
end
println("vectors,rows,order,ns_per_column")
for m in (9, 12, 15)
    println("2,", m, ",column by column,", per_column(by_column!, m))
    println("2,", m, ",next loads first,", per_column(next_loads_first!, m))
    println("2,", m, ",loads first,", per_column(loads_first!, m))
end
for m in (3, 5, 7)
    println("1,", m, ",column by column,", per_column(one_vector!, m))
    println("1,", m, ",loads first,", per_column(one_vector_first!, m))
end
