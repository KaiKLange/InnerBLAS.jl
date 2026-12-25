# The printed form of an algorithm is a call of its constructors, so that
# `eval(Meta.parse(repr(alg))) == alg` in a scope that names `InnerBLAS`: a
# record or a source file can hold the algorithm of a result. The types below
# have constructors with keywords or one type parameter, which the default
# form of a struct, its fields in order, does not call.
function Base.show(io::IO, alg::Fast)
    print(io, Fast, "(")
    alg.profile === nothing || show(io, alg.profile)
    print(io, "; qr_crossover=", alg.qr_crossover, ", trmm_pack_order=", alg.trmm_pack_order,
          ", trmm_pack_columns=", alg.trmm_pack_columns, ", gemv_batch_rows=",
          alg.gemv_batch_rows, ", gemm_dots_max=", alg.gemm_dots_max, ")")
end
function Base.show(io::IO, alg::Unpacked)
    show(io, typeof(alg))
    print(io, "(row_span=", alg.row_span, ", column_span=", alg.column_span, ")")
end
function Base.show(io::IO, alg::Widened{F}) where {F}
    print(io, Widened, "{", F, "}(")
    show(io, alg.inner)
    print(io, ")")
end
function Base.show(io::IO, t::TrsmThreshold)
    print(io, TrsmThreshold, "(")
    show(io, t.size)
    print(io, ", ", t.span, ", ")
    show(io, t.aliased)
    print(io, ", ")
    show(io, t.unaligned)
    print(io, "; large=")
    show(io, t.large)
    print(io, ", near=")
    show(io, t.near)
    print(io, ")")
end
# The fields of `BySize` that its constructors take as keywords, with the
# values of a call without them.
const BYSIZE_KEYWORDS = (triangle_blocks=PackedBlocks(), symmetric_blocks=PackedBlocks(),
                         left_blocks=PackedBlocks(), triangle_orders=1:0,
                         a_copy=GEMM_NO_COPY)
# The thresholds as positional arguments and the keyword fields that differ
# from `BYSIZE_KEYWORDS` as keywords.
function Base.show(io::IO, alg::BySize)
    print(io, BySize, "(")
    separator = ""
    for name in fieldnames(BySize)
        value = getfield(alg, name)
        if haskey(BYSIZE_KEYWORDS, name)
            value === BYSIZE_KEYWORDS[name] && continue
            print(io, separator == ", " ? "; " : ", ", name, "=")
            separator = ""
        else
            print(io, separator)
            separator = ", "
        end
        show(io, value)
    end
    print(io, ")")
end
function Base.show(io::IO, alg::Sided)
    print(io, Sided, "(")
    show(io, alg.left)
    print(io, ", ")
    show(io, alg.right)
    print(io, ")")
end
function Base.show(io::IO, alg::Blocked)
    print(io, Blocked, "(", alg.nb, ", ")
    show(io, alg.update)
    print(io, ", ")
    show(io, alg.solve)
    print(io, ", ")
    show(io, alg.panel)
    print(io, "; crossover=", alg.crossover, ")")
end
