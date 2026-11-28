# Compile the loops of a kernel's default algorithm for one element type and
# write their LLVM IR and assembly to dev/asm/ (bench/README.md, section
# 1.6). Summarize each innermost loop:
# vector FMAs, vector loads and stores, stack accesses and scalar arithmetic.
# Stack accesses may indicate spills; scalar arithmetic may indicate missed
# vectorization. Inspect the listing to interpret these heuristic counts.
#
# Usage: julia --project=. dev/asm.jl [--outdir=DIR] [--normalize] <kernel> <eltype>
# Example: julia --project=. dev/asm.jl dotc Float64
#
# `<kernel>` is a public kernel, an internal listing of `INTERNAL_KERNELS` or
# `all`, and `<eltype>` is one of the four BLAS element types or `all`.
# `--outdir` selects the directory of the listings, and `--normalize` removes
# the names and addresses that differ between sessions (`normalize_listing`),
# so that the listings of two checkouts written to two directories compare
# with `diff -r`.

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
    kernel in INTERNAL_KERNELS && return internal_code(kernel, T)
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
        return (IB.vdot, (params(alg(x, x))..., lay, flag, Type{T}, V, V, Int))
    kernel == "dotu" &&
        return (IB.vdot, (params(alg(x, x))..., lay, IB.Trans, Type{T}, V, V, Int))
    kernel == "asum" && return (IB.vasum, (params(alg(x))..., lay, Type{T}, V, Int))
    # iamax runs `viamax_search` from `iamax_search_length` on, and `viamax`
    # with U = 1 below it.
    kernel == "iamax" &&
        return (IB.viamax_search,
                (params(alg(x))..., lay, Type{T}, V, Int, Int, typeof(IB.IAMAX_FORM)))
    # The schedule argument selects the method that holds the loops.
    kernel == "nrm2" &&
        return (IB.vnrm2, (params(alg(x))..., lay, Type{T}, V, Int, Val{false}, IB.NormResult))
    # sumsq: the loops of nrm2, which return the sums of squares.
    kernel == "sumsq" &&
        return (IB.vnrm2, (params(alg(x))..., lay, Type{T}, V, Int, Val{false}, IB.NormSums))
    # axpy_dot!: the loop of dotc with the update of y, for a z that is not y.
    kernel == "axpy_dot!" &&
        return (IB.axpy_dot_loop!, (params(alg(x, x, x))..., lay, Val{false}, flag, T,
                                    IB.Contiguous{T}, IB.Contiguous{T}, IB.Contiguous{T}, Int))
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
                (alg(A, x, x), lay, lay, lay, IB.NoTrans, T, Matrix{T}, V, T, V, Int, Int,
                 Nothing, Type{T}))
    end
    # gemm!, and gemmt! with op(A) = A and op(B) = B: the register tile of the
    # default algorithm with B by columns, which holds the loop.
    if kernel in ("gemm!", "gemmt!")
        A = zeros(T, 1, 1)
        # The default BySize algorithm: its unpacked tile.
        W, R, NR, KU, KB = tile_params(alg(A, A, A).parameters[1])
        return (IB.gemm_tile!, tile_types(IB.RegisterTile{W,R,NR,KU}, T, IB.ColumnPanel{T}))
    end
    # syrk! and herk! with op(A) = A: the register tile of gemm!'s default,
    # with the second factor read from the rows of A, conjugated for herk!.
    if kernel in ("syrk!", "herk!", "syr2k!", "her2k!")
        A = zeros(T, 1, 1)
        W, R, NR, KU, KB = tile_params((kernel in ("syrk!", "herk!") ? alg(A, A) :
                                        alg(A, A, A)).parameters[1])
        fb = kernel in ("herk!", "her2k!") ? IB.ConjTrans() : IB.Trans()
        form = typeof(IB.tile_product(T, IB.NoTrans(), fb, Val(false)))
        return (IB.gemm_tile!,
                tile_types(IB.RegisterTile{W,R,NR,KU}, T, IB.RowPanel{T,1}, form))
    end
    # trsm! on the left with op(A) = A lower triangular: the tile of the left
    # side of the default, which subtracts the solved rows and then solves its
    # own.
    # potrf!: the scalar panel of the diagonal block, which the reference
    # and the blocked kernels share; the blocked kernel composes herk! and
    # trsm!, listed under their names.
    kernel == "potrf!" && return (IB.potrf_panel!, (IB.Lower, Matrix{T}, Int, Int))
    kernel == "getrf!" &&
        return (IB.getrf_panel!, (Matrix{T}, Vector{Int}, Int, Int, Int, Int, Int))
    # trtri!: the unblocked inverse of a diagonal block with the triangular
    # algorithm of the default; the blocked kernel composes trmm! and trsm!,
    # listed under their names.
    if kernel == "trtri!"
        A = zeros(T, 1, 1)
        P = typeof(IB.default_algorithm(IB.trmm!, A, A))
        return (IB.trtri_kernel!, (P, Bool, Bool, Matrix{T}, Int, Nothing))
    end
    # potri!: the reference product of a diagonal block; the inverse is
    # listed under trtri! and the composed kernels under their names.
    kernel == "potri!" &&
        return (IB.lauum_kernel!, (IB.Reference, Bool, Matrix{T}, Int, Nothing))
    # potrs! and getrs!: the entries that compose the solves, listed under
    # trsm!, and for getrs! the interchanges of the rows of B.
    kernel == "potrs!" &&
        return (IB.potrs_checked!, (IB.Upper, Matrix{T}, Matrix{T}, Nothing,
                                    typeof(IB.default_algorithm(IB.trsm!, zeros(T, 1, 1),
                                                                zeros(T, 1, 1)))))
    kernel == "getrs!" && return (IB.swap_pivot_rows!, (Matrix{T}, Vector{Int}, UnitRange{Int}))
    # geqrf!: the scalar reference, which the composed kernel reproduces;
    # the composed kernels are listed under their names.
    kernel == "geqrf!" && return (IB.geqrf_reference!, (Matrix{T}, Vector{T}, Int, Int))
    if kernel == "trsm!"
        A = zeros(T, 1, 1)
        W, R, NR, KU, KB = tile_params(alg(A, A).parameters[1].parameters[1])
        S = T <: Real ? T : IB.ScalarParts{real(T)}
        P = IB.ColumnPanel{T}
        return (IB.trsm_tile_left!,
                (IB.RegisterTile{W,R,NR,KU}, IB.TileProduct{false,false,false}, Bool, Bool,
                 Int, S, P, IB.StridedPanel{T}, P, P, Int))
    end
    # trmm!: the loop of the columns of B over the trmv! kernel, side 'L'.
    if kernel == "trmm!"
        A = zeros(T, 1, 1)
        return (IB.trmm_left!, (alg(A, A), Bool, IB.NoTrans, Bool, T, Matrix{T}, Matrix{T},
                                Int, Int))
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
    # The symmetric and Hermitian rank-one updates: the loop over the columns
    # of the triangle, which calls the column update of ger!.
    if kernel in ("syr!", "her!")
        A = zeros(T, 1, 1)
        herm = Val{kernel == "her!" && T <: Complex}
        S = kernel == "her!" ? real(T) : T
        return (IB.syr_layout_kernel!,
                (alg(x, A), lay, lay, IB.Lower, herm, S, V, Matrix{T}, Int))
    end
    # The symmetric and Hermitian products: the loops of the columns of the
    # triangle, inlined into the method specialized on the layouts.
    # symm! and hemm!: the structured packer of A on the symmetric view,
    # the stored and the mirrored regions by vectors and the diagonal steps
    # through the view; the tiles are those of gemm!.
    if kernel in ("symm!", "hemm!")
        herm = kernel == "hemm!" && T <: Complex
        S = IB.SymmetricView{T,herm,Matrix{T}}
        MR = T <: Real ? IB.default_width(T) : IB.narrow_width(T)
        return (IB.pack_a!, (Val{MR}, IB.NoTrans, S, Ptr{T}, Int, Int, Int, Int))
    end
    if kernel in ("symv!", "hemv!")
        A = zeros(T, 1, 1)
        herm = Val{kernel == "hemv!" && T <: Complex}
        return (IB.symv_layout_kernel!,
                (alg(A, x, x), lay, lay, lay, IB.Upper, herm, T, Matrix{T}, V, T, V, Int,
                 Nothing, Type{T}))
    end
    if kernel in ("syr2!", "her2!")
        A = zeros(T, 1, 1)
        herm = Val{kernel == "her2!" && T <: Complex}
        return (IB.syr2_layout_kernel!,
                (alg(x, x, A), lay, lay, lay, IB.Lower, herm, T, V, V, Matrix{T}, Int))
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

const KERNELS = ("asum", "axpby!", "axpy!", "axpy_dot!", "copy!", "dot", "dotc", "dotu", "fill!",
                 "gemm!", "gemmt!", "gemv!", "geqrf!", "ger!", "gerc!", "geru!", "getrf!", "hemm!", "hemv!", "her!",
                 "her2!", "her2k!", "herk!", "symm!", "syr2k!", "trmm!",
                 "iamax", "nrm2", "potrf!", "potri!", "potrs!", "getrs!", "rot!", "scal!", "swap!", "symv!", "syr!", "syr2!",
                 "sumsq", "syrk!", "trmv!", "trsm!", "trsv!", "trtri!")

"""
    internal_code(name, T) -> (f, argtypes)

The internal functions whose code the public kernels share, for element
type `T`, named in `INTERNAL_KERNELS`:

- `gemm_unpacked_blocks`: the unpacked blocks driver of the default `BySize`.
- `gemm_packed`, `rank_k_packed`, `trsm_packed`: the `Packed` methods of
  `gemm_kernel!`, `rank_k_kernel!` (symmetric, lower) and `trsm_kernel!` (left
  side, as a `Val`) with the packed algorithm of each default.
- `pack_a_N`, `pack_a_T`, `pack_a_C`, `pack_b_N`, `pack_b_T`, `pack_b_C`: the
  packers for each flag, with the micro-panel sizes of the default packed
  `gemm!`.
- `gemm_tile_rows`: the default tile with `A` read by rows in blocks of the
  default's `KB` steps (`RowPanel{T,KB}`).
- `gemm_tile_transposed`: the default tile with `C` stored by rows
  (`RowPanel{T,1}`).
- `trsm_tile_transposed`: the left tile of the default `trsm!` with
  `transpose(A)` read as a `TransposedPanel`.
- `gemv_T`, `gemv_C`: `gemv_layout_kernel!` with `transpose(A)` and `A'`.
"""
function internal_code(name::AbstractString, ::Type{T}) where {T}
    IB = InnerBLAS
    V = Vector{T}
    M = Matrix{T}
    lay = IB.UnitStride
    S = T <: Real ? T : IB.ScalarParts{real(T)}
    A = zeros(T, 1, 1)
    x = zeros(T, 1)
    gemm = typeof(IB.default_algorithm(IB.gemm!, A, A, A))
    unpacked, packed = gemm.parameters
    W, R, NR, KU, KB = unpacked.parameters
    MR = R * W
    tile = IB.RegisterTile{W,R,NR,KU}
    plain = IB.TileProduct{false,false,false}
    P = IB.ColumnPanel{T}
    name == "gemm_unpacked_blocks" &&
        return (IB.gemm_unpacked_blocks!,
                (unpacked, Int, lay, IB.NoTrans, IB.NoTrans, S, M, M, S, M, Int, Int, Int))
    name == "gemm_packed" &&
        return (IB.gemm_kernel!,
                (packed, lay, IB.NoTrans, IB.NoTrans, S, M, M, S, M, Int, Int, Int,
                 Vector{UInt8}))
    if name == "rank_k_packed"
        rank_k = typeof(IB.default_algorithm(IB.syrk!, A, A)).parameters[2]
        return (IB.rank_k_kernel!,
                (rank_k, lay, Val{false}, IB.Lower, IB.NoTrans, IB.Trans, S, M, M, S, M, Int,
                 Int, Vector{UInt8}))
    end
    trsm = typeof(IB.default_algorithm(IB.trsm!, A, A)).parameters[1]
    if name == "trsm_packed"
        return (IB.trsm_kernel!,
                (trsm.parameters[2], lay, IB.TrsmFlags{Val{true}}, IB.NoTrans, T, M, M, Int,
                 Int, Vector{UInt8}))
    end
    flags = Dict("N" => IB.NoTrans, "T" => IB.Trans, "C" => IB.ConjTrans)
    m = match(r"^pack_([ab])_([NTC])$", name)
    if m !== nothing
        f = m.captures[1] == "a" ? IB.pack_a! : IB.pack_b!
        rows = m.captures[1] == "a" ? MR : NR
        return (f, (Val{rows}, flags[m.captures[2]], M, Ptr{T}, Int, Int, Int, Int))
    end
    name == "gemm_tile_rows" &&
        return (IB.gemm_tile!, (tile, plain, Int, S, IB.RowPanel{T,KB}, P, S, P))
    name == "gemm_tile_transposed" &&
        return (IB.gemm_tile!, (tile, plain, Int, S, P, P, S, IB.RowPanel{T,1}))
    if name == "trsm_tile_transposed"
        W, R, NR, KU, KB = trsm.parameters[1].parameters
        form = typeof(IB.tile_product(T, IB.Trans(), IB.NoTrans(), Val(false)))
        return (IB.trsm_tile_left!,
                (IB.RegisterTile{W,R,NR,KU}, form, Bool, Bool, Int, S, IB.TransposedPanel{T},
                 IB.StridedPanel{T}, IB.TransposedPanel{T}, P, Int))
    end
    m = match(r"^gemv_([TC])$", name)
    if m !== nothing
        alg = typeof(IB.default_algorithm(IB.gemv!, A, x, x))
        return (IB.gemv_layout_kernel!,
                (alg, lay, lay, lay, flags[m.captures[1]], T, M, V, T, V, Int, Int, Nothing,
                 Type{T}))
    end
    error("unknown internal listing $name")
end

"""
    tile_cases(T) -> Vector{Tuple{String,Function,Tuple,Symbol}}

The tiles, packers and triangular kernels of the codegen checks for element
type `T`, each with the function that holds its loops, its argument types and
the kind of instruction that its main loop is selected by: `:vector_fma` for
arithmetic and `:vector_store` for the packers. The tiles are those of the
default algorithms: the edge and lane tiles of `gemm!` with `B` by rows and
by columns and, for a complex type, with `A` packed in split parts; `A` read
by rows in blocks of the default's `KB` steps; `C` stored by rows; the left
and right tiles of `trsm!`, with `transpose(A)` on the left as a
`TransposedPanel`; the one-vector transposed tile of `trsv!`; the column
forms of `trsv!` and `trmv!` and the transposed `trmv!`; and the vector
loops of the packers for each flag.
"""
function tile_cases(::Type{T}) where {T}
    IB = InnerBLAS
    A = zeros(T, 1, 1)
    x = zeros(T, 1)
    S = T <: Real ? T : IB.ScalarParts{real(T)}
    gemm = typeof(IB.default_algorithm(IB.gemm!, A, A, A))
    W, R, NR, KU, KB = gemm.parameters[1].parameters
    MR = R * W
    tile = IB.RegisterTile{W,R,NR,KU}
    plain = IB.TileProduct{false,false,false}
    P = IB.ColumnPanel{T}
    B = IB.RowPanel{T,1}
    lanes = NTuple{NR,Tuple{Int,Int}}
    cases = Tuple{String,Function,Tuple,Symbol}[]
    add(name, f, args, key=:vector_fma) = push!(cases, (name, f, args, key))
    add("gemm_tile_edge", IB.gemm_tile_edge!, (tile, plain, Int, S, P, B, S, P, Int))
    add("gemm_tile_edge_columns", IB.gemm_tile_edge!, (tile, plain, Int, S, P, P, S, P, Int))
    add("gemm_tile_lanes", IB.gemm_tile_lanes!, (tile, plain, Int, S, P, B, S, P, lanes, Nothing))
    add("gemm_tile_lanes_columns", IB.gemm_tile_lanes!,
        (tile, plain, Int, S, P, P, S, P, lanes, Nothing))
    add("gemm_tile_lanes_rows", IB.gemm_tile_lanes!, (tile, plain, Int, S, P, B, S, P, lanes, Int))
    if T <: Complex
        split = IB.SplitPanel{real(T)}
        add("gemm_tile_edge_split", IB.gemm_tile_edge!, (tile, plain, Int, S, split, B, S, P, Int))
    end
    add("gemm_tile_rows", IB.gemm_tile!, (tile, plain, Int, S, IB.RowPanel{T,KB}, P, S, P))
    add("gemm_tile_transposed", IB.gemm_tile!, (tile, plain, Int, S, P, P, S, B))
    trsm = typeof(IB.default_algorithm(IB.trsm!, A, A))
    Wl, Rl, NRl, KUl = trsm.parameters[1].parameters[1].parameters[1:4]
    Wr, Rr, NRr, KUr = trsm.parameters[2].parameters[1].parameters[1:4]
    left = IB.RegisterTile{Wl,Rl,NRl,KUl}
    add("trsm_tile_left", IB.trsm_tile_left!,
        (left, plain, Bool, Bool, Int, S, P, IB.StridedPanel{T}, P, P, Int))
    transposed = typeof(IB.tile_product(T, IB.Trans(), IB.NoTrans(), Val(false)))
    add("trsm_tile_transposed", IB.trsm_tile_left!,
        (left, transposed, Bool, Bool, Int, S, IB.TransposedPanel{T}, IB.StridedPanel{T},
         IB.TransposedPanel{T}, P, Int))
    add("trsm_tile_right", IB.trsm_tile_right!,
        (IB.RegisterTile{Wr,Rr,NRr,KUr}, plain, Bool, Int, S, P, IB.StridedPanel{T},
         IB.StridedPanel{T}, P, Int))
    Wv = IB.default_width(T)
    for (flag, fn) in ((IB.Trans, "T"), (IB.ConjTrans, "C"))
        form = typeof(IB.tile_product(T, flag(), IB.NoTrans(), Val(false)))
        add("trsv_tile_" * fn, IB.trsm_tile_left!,
            (IB.RegisterTile{Wv,IB.TRANSPOSED_VECTORS,1,1}, form, Bool, Bool, Int, S,
             IB.TransposedPanel{T}, IB.StridedPanel{T}, IB.TransposedPanel{T}, P, Int))
    end
    alg = typeof(IB.default_algorithm(IB.trsv!, A, x))
    add("trsv_N", IB.trsv_kernel!,
        (alg, IB.UnitStride, IB.TrsmFlags{Val{true}}, IB.NoTrans, Matrix{T}, Vector{T}, Int))
    for (flag, fn) in ((IB.NoTrans, "N"), (IB.Trans, "T"), (IB.ConjTrans, "C"))
        add("trmv_" * fn, IB.trmv_kernel!,
            (alg, IB.UnitStride, Bool, Bool, flag, Matrix{T}, Vector{T}, Int))
    end
    for (flag, fn) in ((IB.NoTrans, "N"), (IB.Trans, "T"), (IB.ConjTrans, "C"))
        if T <: Real
            add("pack_a_vectors_" * fn, IB.pack_a_vectors!,
                (Val{MR}, flag, Matrix{T}, Ptr{T}, Int, Int, Int, Int), :vector_store)
        else
            add("pack_a_split_vectors_" * fn, IB.pack_a_split_vectors!,
                (Val{MR}, flag, Matrix{T}, Ptr{real(T)}, Int, Int, Int, Int), :vector_store)
        end
        add("pack_b_vectors_" * fn, IB.pack_b_vectors!,
            (Val{NR}, flag, Matrix{T}, Ptr{T}, Int, Int, Int, Int), :vector_store)
    end
    return cases
end

# Internal kernels that the command line also inspects: `gemm_tile`, the
# register tile of the matrix product (`kernel_code`), and the listings of
# `internal_code`.
const INTERNAL_KERNELS = ("gemm_tile", "gemm_unpacked_blocks", "gemm_packed", "rank_k_packed",
                          "trsm_packed", "pack_a_N", "pack_a_T", "pack_a_C", "pack_b_N",
                          "pack_b_T", "pack_b_C", "gemm_tile_rows", "gemm_tile_transposed",
                          "trsm_tile_transposed", "gemv_T", "gemv_C")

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
# AArch64) are counted apart from the other stores. An integer multiply-add is
# a vector integer multiply, multiply-accumulate or dot instruction (`mla`,
# `mls`, `smlal`, `sdot`; `vpmulld`, `vpmaddwd`, `vpdpwssd`), and a
# half-precision conversion converts between Float16 and a wider format
# (`fcvtl`, `fcvtn`, scalar `fcvt` with an `h` register; `vcvtph2ps`,
# `vcvtps2ph`).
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
    integer_fma=Regex(raw"\b([su]?ml[as]l?2?|[su]dot|mul)(\.\d+[bhsd])?\s+v\d|" *
                      raw"\bvp(mul(l[dq]|lw|hw|hrsw)|madd(wd|ubsw)|dp(wssds?|busds?))\b"),
    half_convert=Regex(raw"\bfcvtl2?(\.\d+s\s+v\d|\s+v\d+\.\d+s,\s*v\d+\.\d+h\b)|" *
                       raw"\bfcvtn2?(\.\d+h\s+v\d|\s+v\d+\.\d+h,\s*v\d+\.\d+s\b)|" *
                       raw"\bfcvt\s+(h\d+,\s*[sd]\d+|[sd]\d+,\s*h\d+)\b|" *
                       raw"\bvcvt(ph2ps|ps2ph)\w*\b"),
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
    normalize_listing(text) -> String

`text`, an LLVM IR or assembly listing, without the parts that differ between
sessions of the same code: the serial number that ends a `julia_`, `jfptr_` or
`j_` symbol, the serial number of a global such as `+Core.Float64#3974` (and
its `.jit` alias), the numbers after `##` in the names of closures, which hold
both a closure index and a session counter, the address that a `.set`
directive assigns, and the spaces that align a comment to a column, which
depend on the length of the name before it. Block labels, constant-pool
labels and the SSA names of the IR are numbered by the code itself and stay.
Two listings of the same code from two sessions or two checkouts normalize
to the same text.
"""
function normalize_listing(text::AbstractString)
    # Mach-O prefixes external symbols with an underscore. A relocation
    # suffix such as @GOTPAGE follows the symbol and belongs to the operand.
    out = replace(text, r"\b(_?(?:julia|jfptr|j)_[^\s\"]*?)_\d+(?=[\"@\s,:()]|$)"m => s"\1")
    out = replace(out, r"(?<=[^#])#\d+(?=\"|\.jit)" => "")
    out = replace(out, r"##\d+" => "##")
    out = replace(out, r"^(\s*\.set\s+.*,\s*)\d+\s*$"m => s"\1<address>")
    return replace(out, r"(?<=\S)[ \t]{2,}(?=[#;])" => " ")
end

"""
    inspect_code(f, argtypes; name, outdir, normalize=false) -> Vector

Write the LLVM IR and native code of `f` for `argtypes` to `outdir`, through
`normalize_listing` when `normalize` is set, and return the summary of each
innermost loop.
"""
function inspect_code(f, argtypes::Tuple; name::AbstractString,
                      outdir::AbstractString=joinpath(@__DIR__, "asm"),
                      normalize::Bool=false)
    mkpath(outdir)
    llvm = sprint(io -> code_llvm(io, f, argtypes; debuginfo=:none))
    native = sprint(io -> code_native(io, f, argtypes; debuginfo=:none, syntax=:att))
    if normalize
        llvm, native = normalize_listing(llvm), normalize_listing(native)
    end
    write(joinpath(outdir, "$name.ll"), llvm)
    write(joinpath(outdir, "$name.s"), native)
    lines = split(native, '\n')
    return [(; lines=r, summarize(lines, r)...) for r in innermost_loops(lines)]
end

function main(args)
    usage = "usage: julia --project=. dev/asm.jl [--outdir=DIR] [--normalize] <kernel> <eltype>"
    outdir = joinpath(@__DIR__, "asm")
    normalize = false
    positional = String[]
    for arg in args
        if startswith(arg, "--outdir=")
            outdir = arg[(length("--outdir=") + 1):end]
        elseif arg == "--normalize"
            normalize = true
        elseif startswith(arg, "--")
            error("unknown option $arg\n$usage")
        else
            push!(positional, arg)
        end
    end
    length(positional) == 2 || error(usage)
    kernel, tname = positional
    known = (KERNELS..., INTERNAL_KERNELS...)
    kernel == "all" || kernel in known ||
        error("unknown kernel $kernel; known: all, $(join(known, ", "))")
    tname == "all" || haskey(ELTYPES, tname) ||
        error("unknown element type $tname; known: all, " *
              "$(join(sort!(collect(keys(ELTYPES))), ", "))")
    kernels = kernel == "all" ? known : (kernel,)
    tnames = tname == "all" ? Tuple(sort!(collect(keys(ELTYPES)))) : (tname,)
    codes = []
    for kernel in kernels, tname in tnames
        T = ELTYPES[tname]
        push!(codes, ("$(kernel)_$(tname)", kernel_code(kernel, T)))
        streamed = streaming_code(kernel, T)
        streamed === nothing || push!(codes, ("$(kernel)_$(tname)_streaming", streamed))
    end
    loops = []
    for (name, (f, argtypes)) in codes
        found = inspect_code(f, argtypes; name, outdir, normalize)
        println("$(nameof(f))($(join(argtypes, ", "))): $(length(found)) innermost loop(s)")
        for l in found
            println("  lines $(l.lines): $(l.instructions) instructions, ",
                    "$(l.vector_fma) vector FMA, $(l.vector_load) vector loads, ",
                    "$(l.vector_store) vector stores, ",
                    "$(l.stream_store) non-temporal stores, ",
                    "$(l.stack) stack accesses, $(l.scalar_fp) scalar floating-point, ",
                    "$(l.integer_fma) integer multiply-add, ",
                    "$(l.half_convert) half-precision conversions")
        end
        append!(loops, found)
    end
    return loops
end

abspath(PROGRAM_FILE) == @__FILE__() && main(ARGS)
