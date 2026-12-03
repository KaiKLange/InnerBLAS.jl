# Seeded differential checks on random shapes, layouts, flags and scalars.
#
# A case is a number: its operands, flags and scalars come from a generator
# seeded with `fuzz_seed()` and the case, so the seed and the case that a
# failure prints reproduce it. The seed is the environment variable
# `INNERBLAS_FUZZ_SEED`, which the weekly job sets to the number of its run;
# without it the seed is fixed.
#
# Each call is compared with an oracle computed by the caller in a wider or
# exact type, with the componentwise bound of the product, and is checked for
# what it must leave alone: the operands that it reads, the storage around a
# written view and the triangle that it does not reference. A reproducible
# algorithm must give the same bits when the call is repeated. A workspace has
# exactly the queried size and random contents.
@testsetup module FuzzCases
using InnerBLAS, LinearAlgebra, StableRNGs, Test
const IB = InnerBLAS

export fuzz_seed, fuzz_rng, fuzz_type, fuzz_size, fuzz_scalar, fuzz_vector, fuzz_matrix
export Operand, with_values, initial, wide, absolute, converted, op, triangle, expand
export triangular, unread_if_zero, real_diagonal, unread_triangle, dominant_triangle
export product_oracle, outside_bound, fuzz_call, fuzz_report, VECTOR_LAYOUTS, MATRIX_LAYOUTS

fuzz_seed() = parse(Int, get(ENV, "INNERBLAS_FUZZ_SEED", "20261203"))

"""
    fuzz_rng(stream, case)

The generator of case `case` of the item with the stream number `stream`.
"""
fuzz_rng(stream::Integer, case::Integer) =
    StableRNG(fuzz_seed() + 1_000_003 * stream + 7919 * case)

const BLAS_TYPES = (Float64, Float32, ComplexF64, ComplexF32)

"""
    fuzz_type(rng; other = 0.1)

A BLAS element type, or with probability `other` one of `Float16` and `Int`,
which take the generic paths.
"""
fuzz_type(rng; other=0.1) =
    rand(rng) < other ? rand(rng, (Float16, Int)) : rand(rng, BLAS_TYPES)

# The type of the oracle: wider than the element type, or exact.
wide(::Type{T}) where {T<:Union{Float16,Float32,Float64}} = Float64
wide(::Type{Complex{T}}) where {T} = Complex{wide(T)}
wide(::Type{T}) where {T<:Integer} = BigInt
wide(A::AbstractArray) = wide(eltype(A)).(A)
absolute(A::AbstractArray) = Float64.(abs.(A))

"""
    fuzz_size(rng, T; large = 0.03)

A dimension: 0 and 1, small values, the neighbours of the unroll widths and
block edges, and with probability `large` an order beyond one cache block.
Types outside BLAS get small dimensions, since their paths are scalar loops.
"""
function fuzz_size(rng, ::Type{T}; large=0.03) where {T}
    T in BLAS_TYPES || return rand(rng, (0, 1, 2, 3, 5, 8, 13, 17, 24, 33))
    r = rand(rng)
    r < 0.05 && return 0
    r < 0.10 && return 1
    r < 0.50 && return rand(rng, 0:26)
    r < 0.80 && return rand(rng, (31, 32, 33, 47, 48, 49, 63, 64, 65, 71, 72, 73, 95, 96,
                                  97, 127, 128, 129))
    r < 1 - large && return rand(rng, 1:160)
    return rand(rng, (255, 256, 257, 300, 383, 385))
end

"""
    fuzz_scalar(rng, T; real_only = false)

A finite scalar for arrays of element type `T`: zero, one and minus one with
the probabilities at which their special paths matter, a real number of
another type, or a value of `T` (of `real(T)` with `real_only`).
"""
function fuzz_scalar(rng, ::Type{T}; real_only=false) where {T}
    R = real(T)
    R <: Integer && return rand(rng, (0, 1, -1, 2, -3))
    r = rand(rng)
    r < 0.14 && return 0
    r < 0.24 && return 1
    r < 0.32 && return -1
    r < 0.36 && return zero(R)
    r < 0.44 && return Float64(R(randn(rng)))
    return T <: Complex && !real_only ? T(randn(rng), randn(rng)) : R(randn(rng))
end

# The value with which a kernel computes: a real scalar stays real.
converted(s, ::Type{T}) where {T} =
    wide(T)(s isa Complex ? convert(T, s) : convert(real(T), s))

values_of(rng, ::Type{T}, dims...) where {T<:Integer} = rand(rng, T(-9):T(9), dims...)
values_of(rng, ::Type{T}, dims...) where {T} = randn(rng, T, dims...)

const VECTOR_LAYOUTS = (:dense, :offset, :step, :reverse, :reverse_step)
const MATRIX_LAYOUTS = (:dense, :offset, :row_step, :column_step, :reverse, :both_steps)

"""
    Operand(array, parent)

An array argument of a call, the storage that it lies in and the contents of
that storage before the call.
"""
struct Operand{A,P}
    array::A
    parent::P
    saved::P
end
Operand(array, parent) = Operand(array, parent, copy(parent))
restore!(o::Operand) = (copyto!(o.parent, o.saved); o)
# The operand with its current contents as the contents before the call.
with_values(o::Operand) = Operand(o.array, o.parent)
# The values of the argument before the call.
function initial(o::Operand)
    o.array === o.parent && return copy(o.saved)
    return Array(view(o.saved, parentindices(o.array)...))
end

"""
    fuzz_vector(rng, T, n, layout)

An operand of `n` elements of type `T` in one of `VECTOR_LAYOUTS`.
"""
function fuzz_vector(rng, ::Type{T}, n::Integer, layout::Symbol) where {T}
    if layout === :dense
        parent = values_of(rng, T, n)
        return Operand(parent, parent)
    elseif layout === :offset
        parent = values_of(rng, T, n + 5)
        return Operand(view(parent, 3:(n + 2)), parent)
    elseif layout === :step
        parent = values_of(rng, T, 3n + 2)
        return Operand(view(parent, 2:3:(3n + 1)), parent)
    elseif layout === :reverse
        parent = values_of(rng, T, n + 1)
        return Operand(view(parent, n:-1:1), parent)
    else
        parent = values_of(rng, T, 2n + 1)
        return Operand(view(parent, (2n):-2:1), parent)
    end
end

"""
    fuzz_matrix(rng, T, m, n, layout)

An operand of `m × n` elements of type `T` in one of `MATRIX_LAYOUTS`.
"""
function fuzz_matrix(rng, ::Type{T}, m::Integer, n::Integer, layout::Symbol) where {T}
    if layout === :dense
        parent = values_of(rng, T, m, n)
        return Operand(parent, parent)
    elseif layout === :offset
        parent = values_of(rng, T, m + 3, n + 4)
        return Operand(view(parent, 2:(m + 1), 3:(n + 2)), parent)
    elseif layout === :row_step
        parent = values_of(rng, T, 2m, n)
        return Operand(view(parent, 1:2:(2m - 1), 1:n), parent)
    elseif layout === :column_step
        parent = values_of(rng, T, m + 1, 3n)
        return Operand(view(parent, 1:m, 2:3:(3n - 1)), parent)
    elseif layout === :reverse
        parent = values_of(rng, T, m, n)
        return Operand(view(parent, m:-1:1, n:-1:1), parent)
    else
        parent = values_of(rng, T, 2m + 1, 2n)
        return Operand(view(parent, (2m):-2:1, 1:2:(2n - 1)), parent)
    end
end

op(M, trans::AbstractChar) =
    trans == 'N' ? M : trans == 'T' ? transpose(M) : adjoint(M)

# The elements of the triangle `uplo` of a matrix of order `n`.
triangle(n::Integer, upper::Bool) = [upper ? i <= j : i >= j for i in 1:n, j in 1:n]

"""
    expand(A, upper, hermitian)

The symmetric or Hermitian matrix whose triangle `upper` is that of `A`. The
diagonal of a Hermitian matrix is the real part of the stored one.
"""
function expand(A::AbstractMatrix, upper::Bool, hermitian::Bool)
    n = size(A, 1)
    S = similar(A)
    for j in 1:n, i in 1:n
        stored = upper ? i <= j : i >= j
        S[i, j] = stored ? A[i, j] : hermitian ? conj(A[j, i]) : A[j, i]
        hermitian && i == j && (S[i, j] = real(A[i, j]))
    end
    return S
end

"""
    triangular(A, upper, unit)

The triangular matrix that a kernel reads from the triangle `upper` of `A`.
"""
function triangular(A::AbstractMatrix, upper::Bool, unit::Bool)
    n = size(A, 1)
    S = zeros(eltype(A), n, n)
    for j in 1:n, i in 1:n
        (upper ? i < j : i > j) && (S[i, j] = A[i, j])
        i == j && (S[i, j] = unit ? one(eltype(A)) : A[i, j])
    end
    return S
end

"""
    unread_if_zero(C, β, T)

The output operand `C` filled with NaN when `β` is zero for a floating-point
`T`, since the call must then not read it.
"""
function unread_if_zero(C::Operand, β, ::Type{T}) where {T}
    (real(T) <: AbstractFloat && converted(β, T) == 0) || return C
    fill!(C.array, NaN)
    return with_values(C)
end

# The operand with the imaginary parts of its diagonal set to zero, as the
# Hermitian kernels expect of a stored matrix.
function real_diagonal(A::Operand)
    eltype(A.array) <: Complex || return A
    for j in 1:min(size(A.array)...)
        A.array[j, j] = real(A.array[j, j])
    end
    return with_values(A)
end

"""
    unread_triangle(A, upper; unit = false)

The operand with NaN in the triangle that a kernel reading the triangle
`upper` must not read, and on the diagonal with `unit`. Integer operands stay
as they are.
"""
function unread_triangle(A::Operand, upper::Bool; unit::Bool=false)
    real(eltype(A.array)) <: AbstractFloat || return A
    n = size(A.array, 1)
    for j in 1:n, i in 1:n
        ((upper ? i > j : i < j) || (unit && i == j)) && (A.array[i, j] = NaN)
    end
    return with_values(A)
end

"""
    dominant_triangle(A)

The operand scaled to a diagonally dominant matrix in both triangles, so that
the solution of a triangular system with it does not grow with the order.
"""
function dominant_triangle(A::Operand)
    n = size(A.array, 1)
    T = eltype(A.array)
    for j in 1:n, i in 1:n
        A.array[i, j] = i == j ? T(2) + A.array[i, j] / 4 : A.array[i, j] / n
    end
    return with_values(A)
end

"""
    product_oracle(α, P, bound, β, C, T)

The expected `α*P + β*C` and its componentwise bound for the output operand
`C`, from the product `P` in the wide type and the product `bound` of the
absolute values. A zero `β` does not read `C`.
"""
function product_oracle(α, P, bound, β, C::Operand, ::Type{T}) where {T}
    a, b = converted(α, T), converted(β, T)
    C0 = b == 0 ? zero(P) : wide(initial(C))
    return ((a .* P .+ b .* C0,),
            (Float64(abs(a)) .* bound .+ Float64(abs(b)) .* absolute(C0),))
end

const FAILURES = String[]
const CALLS = Ref(0)

function failed(kind::AbstractString, description::AbstractString)
    push!(FAILURES, string(kind, ": ", description))
    length(FAILURES) <= 20 && println("fuzz failure, seed ", fuzz_seed(), ": ", kind, ": ",
                                      description)
    return nothing
end

# The first element of `out` outside the bound, or `nothing`. `depth` counts
# the rounded operations of an element; integers are exact.
function outside_bound(out, expected, bound, ::Type{T}, depth::Integer, mask) where {T}
    R = real(T)
    for i in eachindex(out)
        mask === nothing || mask[i] || continue
        if R <: Integer
            out[i] == expected[i] || return (i, out[i], expected[i])
        else
            err = Float64(abs(out[i] - expected[i]))
            tol = 16 * (depth + 2) * Float64(eps(R)) * bound[i] +
                  4 * (depth + 2) * Float64(floatmin(R))
            err <= tol || return (i, err, tol)
        end
    end
    return nothing
end

same_bits(a, b) = size(a) == size(b) && all(isequal(x, y) for (x, y) in zip(a, b))

"""
    fuzz_call(call, operands, written, T, depth; kernel, description, oracle,
              query = nothing, needs_workspace = false, masks = nothing,
              check = nothing)

Run `call(arrays, tail)` with `Reference()`, without an algorithm, with
`Fast()` and with `default_algorithm(kernel, T)`, each without a workspace
and, when `query(tail...)` gives its size, with one, and record every
violation. `arrays` are the arrays of `operands`, and `tail` the workspace
and the algorithm to append to the arguments. `written` holds the indices of
the operands that the call writes.

`oracle()` returns the expected values and the componentwise bounds of the
written operands, in the order of `written`; `depth` is the number of rounded
operations of one element. `masks` holds for each written operand the
elements that the call may write, or `nothing` for all of them. `check(outs)`
returns `nothing` or a message, in place of the comparison with the oracle
when `oracle` is `nothing`.
"""
function fuzz_call(call, operands::Tuple, written::Tuple, ::Type{T}, depth::Integer;
                   kernel, description::AbstractString, oracle=nothing, query=nothing,
                   needs_workspace::Bool=false, masks=nothing, check=nothing) where {T}
    expected = oracle === nothing ? nothing : oracle()
    workspaces = query === nothing ? (false,) : needs_workspace ? (true,) : (false, true)
    for alg in (IB.Reference(), nothing, IB.Fast(), IB.default_algorithm(kernel, T)),
        supplied in workspaces

        text = string(description, " alg=", alg === nothing ? "none" : alg, " ws=", supplied)
        foreach(restore!, operands)
        tail = alg === nothing ? () : (alg,)
        bytes = supplied ? query(tail...) : 0
        outs = try
            arrays = map(o -> o.array, operands)
            call(arrays, supplied ? (rand(UInt8, bytes), tail...) : tail)
            map(j -> Array(operands[j].array), written)
        catch err
            failed("raised", text * ": " * first(sprint(showerror, err), 300))
            continue
        end
        CALLS[] += 1
        for (j, o) in enumerate(operands)
            if j in written
                if o.array !== o.parent
                    rest = copy(o.parent)
                    view(rest, parentindices(o.array)...) .= initial(o)
                    same_bits(rest, o.saved) || failed("wrote outside the view", text)
                end
            else
                same_bits(o.parent, o.saved) || failed("changed operand $j", text)
            end
        end
        for (q, j) in enumerate(written)
            mask = masks === nothing ? nothing : masks[q]
            if mask !== nothing
                before = initial(operands[j])
                all(mask[i] || isequal(outs[q][i], before[i]) for i in eachindex(mask)) ||
                    failed("wrote outside the triangle", text)
            end
            expected === nothing && continue
            found = outside_bound(outs[q], expected[1][q], expected[2][q], T, depth, mask)
            found === nothing ||
                failed("value", string(text, " output ", q, " index ", found[1], ": ",
                                       found[2], " against ", found[3]))
        end
        if check !== nothing
            message = check(outs)
            message === nothing || failed("check", text * ": " * message)
        end
        if alg isa IB.Algorithm && !(alg isa IB.Fast)
            foreach(restore!, operands)
            arrays = map(o -> o.array, operands)
            call(arrays, supplied ? (rand(UInt8, bytes), alg) : (alg,))
            again = map(j -> Array(operands[j].array), written)
            all(same_bits(a, b) for (a, b) in zip(outs, again)) ||
                failed("a repeated call gave other bits", text)
        end
    end
    foreach(restore!, operands)
    return nothing
end

"""
    fuzz_report(name)

Print the number of calls of the item and test that none failed.
"""
function fuzz_report(name::AbstractString)
    println(name, ": seed ", fuzz_seed(), ", ", CALLS[], " calls, ", length(FAILURES),
            " failures")
    @test isempty(FAILURES)
    empty!(FAILURES)
    CALLS[] = 0
    return nothing
end

end
