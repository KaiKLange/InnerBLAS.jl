# Compile the loops of a kernel's default algorithm for one element type and
# write their LLVM IR and assembly to dev/asm/ (implementation plan, section
# 1.6). Summarize each innermost loop:
# vector FMAs, vector loads and stores, stack accesses and scalar arithmetic.
# Stack accesses may indicate spills; scalar arithmetic may indicate missed
# vectorization. Inspect the listing to interpret these heuristic counts.
#
# Usage: julia --project=. dev/asm.jl <kernel> <eltype>
# Example: julia --project=. dev/asm.jl dotc Float64

using InnerBLAS
using InteractiveUtils
using LinearAlgebra

# The argument types of `gemm_tile!` for the tile type `tile`, element type `T`
# and the panel type `B` of `B`: scalars of type `T` for a real type and
# `ScalarParts` for a complex one, and the form of the products, by default the
# plain one.
function tile_types(tile::Type, ::Type{T}, B::Type,
                    form::Type=InnerBLAS.TileProduct{false,false,false}) where {T}
    IB = InnerBLAS
    S = T <: Real ? T : IB.ScalarParts{real(T)}
    return (tile, form, Int, S, IB.ColumnPanel{T}, B, S, IB.ColumnPanel{T})
end

"""
    kernel_code(kernel, T) -> (f, argtypes)

The function that holds the loops of `kernel`'s default algorithm for
contiguous vectors and matrices of element type `T`, and its argument types.
The entry points check their arguments and call these functions without
inlining them, so the loops are in the listing of these functions. Scalars
have the type `T`; `rot!` takes a real `c`. `copy!` and `fill!` default to
`Streaming`, whose method holds only the loop with non-temporal stores, for
arrays of `DEFAULT_STREAMING_BYTES` and more; every shorter call runs the
`Vectorized` loop of `loop_algorithm`, a separate method, which this function
returns. `streaming_code` returns the other.
"""
function kernel_code(kernel::AbstractString, ::Type{T}) where {T}
    IB = InnerBLAS
    V = Vector{T}
    lay = IB.UnitStride
    # The register tile of the matrix product: one vector of 64 bytes of
    # elements by 6 columns, 384 bytes of accumulators (for a complex type,
    # 32-byte vectors of parts), with a packed B and the plain form of the
    # products.
    if kernel == "gemm_tile"
        tile = IB.RegisterTile{64 ÷ sizeof(T),1,6,1}
        return (IB.gemm_tile!, tile_types(tile, T, IB.RowPanel{T,1}))
    end
    f = getfield(IB, Symbol(kernel))
    alg(args...) = typeof(IB.default_algorithm(f, args...))
    params(A) = (Val{A.parameters[1]}, Val{A.parameters[2]})
    function tile_params(A)
        length(A.parameters) == 5 || error("expected W, R, NR, KU and KB for Unpacked")
        return Tuple(A.parameters)
    end
    x = zeros(T, 1)
    flag = T <: Complex ? IB.ConjTrans : IB.Trans
    kernel in ("dot", "dotc") &&
        return (IB.vdot, (params(alg(x, x))..., lay, flag, V, V, Int))
    kernel == "dotu" && return (IB.vdot, (params(alg(x, x))..., lay, IB.Trans, V, V, Int))
    kernel == "asum" && return (IB.vasum, (params(alg(x))..., lay, V, Int))
    # iamax runs `viamax_search` from `iamax_search_length` on, and `viamax`
    # with U = 1 below it.
    kernel == "iamax" && return (IB.viamax_search, (params(alg(x))..., lay, V, Int, Int))
    # The schedule argument selects the method that holds the loops.
    kernel == "nrm2" && return (IB.vnrm2, (params(alg(x))..., lay, V, Int, Val{false}))
    kernel == "axpy!" && return (IB.axpy_kernel!, (alg(x, x), lay, T, V, V, Int))
    kernel == "axpby!" && return (IB.axpby_kernel!, (alg(x, x), lay, T, V, T, V, Int))
    kernel == "scal!" && return (IB.scal_kernel!, (alg(x), lay, T, V, Int))
    loop(args...) = typeof(IB.loop_algorithm(IB.default_algorithm(f, args...)))
    kernel == "fill!" && return (IB.fill_kernel!, (loop(x), lay, T, V, Int))
    kernel == "copy!" && return (IB.copy_kernel!, (loop(x, x), lay, V, V, Int))
    kernel == "swap!" && return (IB.swap_kernel!, (alg(x, x), lay, V, V, Int))
    kernel == "rot!" && return (IB.rot_kernel!, (alg(x, x), lay, real(T), T, V, V, Int))
    # gemv! with op(A) = A: the loops of the blocks and of the column form,
    # inlined into the method specialized on matrix, vector and loop layouts.
    if kernel == "gemv!"
        A = zeros(T, 1, 1)
        return (IB.gemv_layout_kernel!,
                (alg(A, x, x), lay, lay, lay, IB.NoTrans, T, Matrix{T}, V, T, V, Int, Int, Nothing))
    end
    # gemm!: the register tile of the default algorithm with B by columns,
    # which holds the loop.
    if kernel == "gemm!"
        A = zeros(T, 1, 1)
        # The default BySize algorithm: its unpacked tile.
        W, R, NR, KU, KB = tile_params(alg(A, A, A).parameters[1])
        return (IB.gemm_tile!, tile_types(IB.RegisterTile{W,R,NR,KU}, T, IB.ColumnPanel{T}))
    end
    # syrk! and herk! with op(A) = A: the register tile of gemm!'s default,
    # with the second factor read from the rows of A, conjugated for herk!.
    if kernel in ("syrk!", "herk!")
        A = zeros(T, 1, 1)
        W, R, NR, KU, KB = tile_params(alg(A, A).parameters[1])
        fb = kernel == "herk!" ? IB.ConjTrans() : IB.Trans()
        form = typeof(IB.tile_product(T, IB.NoTrans(), fb, Val(false)))
        return (IB.gemm_tile!,
                tile_types(IB.RegisterTile{W,R,NR,KU}, T, IB.RowPanel{T,1}, form))
    end
    # trsm! on the left with op(A) = A lower triangular: the tile of the left
    # side of the default, which subtracts the solved rows and then solves its
    # own.
    if kernel == "trsm!"
        A = zeros(T, 1, 1)
        W, R, NR, KU, KB = tile_params(alg(A, A).parameters[1].parameters[1])
        S = T <: Real ? T : IB.ScalarParts{real(T)}
        P = IB.ColumnPanel{T}
        return (IB.trsm_tile_left!,
                (IB.RegisterTile{W,R,NR,KU}, IB.TileProduct{false,false,false}, Bool, Bool,
                 Int, S, P, IB.StridedPanel{T}, P, P, Int))
    end
    # trsv! and trmv! with op(A) = A: the column forms, inlined into the
    # kernel's method.
    if kernel == "trsv!"
        A = zeros(T, 1, 1)
        return (IB.trsv_kernel!, (alg(A, x), lay, IB.TrsmFlags{Val{true}}, IB.NoTrans, Matrix{T}, V, Int))
    end
    if kernel == "trmv!"
        A = zeros(T, 1, 1)
        return (IB.trmv_kernel!, (alg(A, x), lay, Bool, Bool, IB.NoTrans, Matrix{T}, V, Int))
    end
    # The rank-one updates share one kernel; gerc! conjugates y.
    if kernel in ("ger!", "geru!", "gerc!")
        A = zeros(T, 1, 1)
        conj = Val{kernel == "gerc!" && T <: Complex}
        return (IB.ger_kernel!,
                (alg(x, x, A), lay, conj, T, V, V, Matrix{T}, Int, Int))
    end
    error("unknown kernel $kernel; known: $(join((KERNELS..., INTERNAL_KERNELS...), ", "))")
end

"""
    streaming_code(kernel, T) -> (f, argtypes) or nothing

For `copy!` and `fill!`, the method of their default `Streaming` algorithm,
which holds the loop with non-temporal stores; `nothing` for other kernels.
"""
function streaming_code(kernel::AbstractString, ::Type{T}) where {T}
    IB = InnerBLAS
    V = Vector{T}
    x = zeros(T, 1)
    kernel == "fill!" &&
        return (IB.fill_kernel!, (typeof(IB.default_algorithm(IB.fill!, x)), IB.UnitStride,
                                  T, V, Int))
    kernel == "copy!" &&
        return (IB.copy_kernel!, (typeof(IB.default_algorithm(IB.copy!, x, x)),
                                  IB.UnitStride, V, V, Int))
    return nothing
end

const KERNELS = ("asum", "axpby!", "axpy!", "copy!", "dot", "dotc", "dotu", "fill!",
                 "gemm!", "gemv!", "ger!", "gerc!", "geru!", "herk!", "iamax", "nrm2",
                 "rot!", "scal!", "swap!", "syrk!", "trmv!", "trsm!", "trsv!")

# Internal kernels that the command line also inspects.
const INTERNAL_KERNELS = ("gemm_tile",)

const ELTYPES = Dict("Float32" => Float32, "Float64" => Float64,
                     "ComplexF32" => ComplexF32, "ComplexF64" => ComplexF64)

# Instruction patterns for AArch64 and x86-64 (AT&T syntax). AArch64 NEON
# instructions appear in two syntaxes: `fmla v0.2d, v1.2d, v2.2d` and, from the
# Apple toolchain, `fmla.2d v0, v1, v2`. On x86-64 a vector load is a move or
# broadcast from memory, or the memory source operand that an arithmetic
# instruction takes in place of a register, such as
# `vandpd -32(%rdx,%rcx,8), %ymm6, %ymm8`, also with an AVX-512 embedded
# broadcast such as `{1to8}`; a store is a move of a vector
# register to memory, including the integer forms `vmovdqu64` that AVX-512
# uses for copies. Non-temporal stores (`vmovntps`, `vmovntdq`; `stnp` on
# AArch64) are counted apart from the other stores.
const PATTERNS = (
    vector_fma=r"\bfml[as](\.\d+[sdh])?\s+v\d+|\bvf(n)?m(add|sub)\w*p[sdh]\b",
    scalar_fp=Regex(raw"\bf(add|sub|mul|div|madd|msub|nmadd|nmsub|sqrt)\s+[sdh]\d|" *
                    raw"\bv?(add|sub|mul|div|sqrt)s[sd]\b|\bvf(n)?m(add|sub)\w*s[sd]\b"),
    vector_load=Regex(raw"\b(ld[rp]|ldur)\s+q\d|\bld[1-4]r?(\.\w+)?\s+(\{|v\d)|" *
                      raw"\bvmov(dq[ua](8|16|32|64)?|[ua]p[sdh]|ddup)\s+-?\w*\(|" *
                      raw"\bvbroadcasts[sd]\s+-?\w*\(|" *
                      raw"\bv[a-z0-9]*p[sdh]\s+-?\w*" *
                      raw"\(%r[a-z0-9]+(,%r[a-z0-9]+(,[1248])?)?\)(\{1to\d+\})?,"),
    vector_store=Regex(raw"\b(st[rp]|stur)\s+q\d|\bst[1-4](\.\w+)?\s+(\{|v\d)|" *
                       raw"\bvmov(dq[ua](8|16|32|64)?|[ua]p[sdh])" *
                       raw"\s+%[xyz]mm\d+,\s*-?\w*\("),
    stream_store=r"\bstnp\s+q\d|\bvmovnt(dq|p[sd])\s+%[xyz]mm\d+,\s*-?\w*\(",
    stack=r"\[sp\b|\[x29\b|\(%rsp\)|\(%rbp\)",
)

is_instruction(line) = occursin(r"^\s+[a-z]", line) && !occursin(r"^\s*[.;#]", line)

"""
    innermost_loops(lines) -> Vector{UnitRange{Int}}

Line ranges of loops that contain no other loop. The ranges come from the
comments with which LLVM marks the blocks of a loop in the listing: a block
whose comments say `=>This Inner Loop Header` heads an innermost loop, and a
block marked `in Loop: Header=H` belongs to the innermost loop headed by `H`.
A block starts at a label or at a `%bb.N:` comment, introduced by `#` (x86),
`//` (AArch64 on Linux) or `;` (Apple), and ends before the next block. A listing without these comments falls back to branches to a label
that appears earlier in the listing, which also counts the exit branch to a
return block placed before the loop.
"""
function innermost_loops(lines::Vector{<:AbstractString})
    any(l -> occursin("Loop Header", l), lines) || return backward_branch_loops(lines)
    # Blocks: (name, first line, last line, loop header or nothing, inner).
    starts = Int[]
    names = String[]
    for (i, line) in enumerate(lines)
        m = match(r"^\.?L?(\w+):", line)
        b = match(r"^\s*(#|//|;)\s*%(bb\.\d+):", line)
        if m !== nothing
            push!(starts, i)
            push!(names, m.captures[1])
        elseif b !== nothing
            push!(starts, i)
            push!(names, b.captures[2])
        end
    end
    ranges = Dict{String,Vector{UnitRange{Int}}}()
    inner = Set{String}()
    for (k, first) in enumerate(starts)
        last = k == length(starts) ? length(lines) : starts[k + 1] - 1
        # The block's comments, on its label and before its first instruction.
        header = nothing
        for i in first:last
            i > first && is_instruction(lines[i]) && break
            if occursin("This Inner Loop Header", lines[i])
                header = names[k]
                push!(inner, header)
            elseif (m = match(r"in Loop: Header=(\w+)", lines[i])) !== nothing
                header = m.captures[1]
            end
        end
        header === nothing || push!(get!(ranges, header, UnitRange{Int}[]), first:last)
    end
    loops = [minimum(first, r):maximum(last, r) for (h, r) in ranges if h in inner]
    return sort!(loops; by=first)
end

function backward_branch_loops(lines::Vector{<:AbstractString})
    labels = Dict{String,Int}()
    loops = UnitRange{Int}[]
    for (i, line) in enumerate(lines)
        m = match(r"^([.\w$]+):", line)
        if m !== nothing
            labels[m.captures[1]] = i
            continue
        end
        is_instruction(line) || continue
        for (name, start) in labels
            if occursin(Regex("\\b(b|j|cbn?z|tbn?z)[\\w.]*\\s+.*\\Q" * name *
                              "\\E\\s*(;.*)?\$"), line)
                push!(loops, start:i)
            end
        end
    end
    return filter(l -> !any(o -> o != l && issubset(o, l), loops), unique(loops))
end

function summarize(lines::Vector{<:AbstractString}, range)
    body = filter(is_instruction, lines[range])
    counts = map(p -> count(l -> occursin(p, l), body), PATTERNS)
    return (; instructions=length(body), counts...)
end

"""
    inspect_code(f, argtypes; name, outdir) -> Vector

Write the LLVM IR and native code of `f` for `argtypes` to `outdir` and return
the summary of each innermost loop.
"""
function inspect_code(f, argtypes::Tuple; name::AbstractString,
                      outdir::AbstractString=joinpath(@__DIR__, "asm"))
    mkpath(outdir)
    llvm = sprint(io -> code_llvm(io, f, argtypes; debuginfo=:none))
    native = sprint(io -> code_native(io, f, argtypes; debuginfo=:none, syntax=:att))
    write(joinpath(outdir, "$name.ll"), llvm)
    write(joinpath(outdir, "$name.s"), native)
    lines = split(native, '\n')
    return [(; lines=r, summarize(lines, r)...) for r in innermost_loops(lines)]
end

function main(args)
    length(args) == 2 || error("usage: julia --project=. dev/asm.jl <kernel> <eltype>")
    kernel, tname = args
    known = (KERNELS..., INTERNAL_KERNELS...)
    kernel in known || error("unknown kernel $kernel; known: $(join(known, ", "))")
    haskey(ELTYPES, tname) ||
        error("unknown element type $tname; known: " *
              "$(join(sort!(collect(keys(ELTYPES))), ", "))")
    T = ELTYPES[tname]
    codes = [("$(kernel)_$(tname)", kernel_code(kernel, T))]
    streamed = streaming_code(kernel, T)
    streamed === nothing || push!(codes, ("$(kernel)_$(tname)_streaming", streamed))
    loops = []
    for (name, (f, argtypes)) in codes
        found = inspect_code(f, argtypes; name)
        println("$(nameof(f))($(join(argtypes, ", "))): $(length(found)) innermost loop(s)")
        for l in found
            println("  lines $(l.lines): $(l.instructions) instructions, ",
                    "$(l.vector_fma) vector FMA, $(l.vector_load) vector loads, ",
                    "$(l.vector_store) vector stores, ",
                    "$(l.stream_store) non-temporal stores, ",
                    "$(l.stack) stack accesses, $(l.scalar_fp) scalar floating-point")
        end
        append!(loops, found)
    end
    return loops
end

abspath(PROGRAM_FILE) == @__FILE__() && main(ARGS)
