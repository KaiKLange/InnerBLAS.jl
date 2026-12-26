# The native code of the right path of `trmm!` in the package image of a
# tree, for ComplexF64 of order 64 with `op(A) = A`:
#
#     julia --project=bench trmm_right_code.jl OUT
#
# For the default `Vectorized` and the `BySize` of the `:avx512` profile it
# writes the instructions of `trmm_right!`, `trmm_arrays!` and
# `trmm_checked!` on the operands of a call, and for `Fast()` and `Fast` with
# the profile those of `trmm_checked!` and `trmm!`, to `OUT/<name>.s`, with
# addresses, labels and comments removed, and prints the number of
# instruction lines, the calls and a hash of each. It then prints the
# address of the compiled `trmm_right!` of the default algorithm modulo
# 4096 and modulo 64 for `op(A) = A` and for a transposed `op(A)`. Equal
# hashes in two trees with different addresses show a kernel that moved in
# the image without a change of its code.
using InnerBLAS, InteractiveUtils
const IB = InnerBLAS
const OUT = mkpath(ARGS[1])
const T = ComplexF64
A, B = randn(T, 64, 64), randn(T, 64, 64)
p = IB.gemm_profile(T, :avx512)
a, b = IB.canonical_matrix(A), IB.canonical_matrix(B)
ws = zeros(UInt8, 64)
# The entry takes the architecture as an argument from the tree of the rule
# by the tile on.
const ARCH = hasmethod(IB.trmm_arrays!,
                       Tuple{IB.Algorithm,Bool,Bool,IB.OpFlag,Bool,Float64,AbstractMatrix,
                             AbstractMatrix,Int,Int,Nothing,Type{T},Symbol})
function dump(name, f, types)
    io = IOBuffer()
    code_native(io, f, types; debuginfo=:none)
    s = replace(String(take!(io)), r"_[0-9]+\b" => "_N", r"0x[0-9a-fA-F]+" => "0xX",
                r";.*" => "", r"#.*" => "")
    lines = filter(l -> !isempty(strip(l)) && !startswith(strip(l), "."), split(s, '\n'))
    calls = filter(l -> occursin(r"\bcall", l), lines)
    write(joinpath(OUT, name * ".s"), join(lines, '\n'), '\n')
    println(name, ": ", length(lines), " instruction lines, ", length(calls), " calls, hash ",
            string(hash(join(lines, '\n')); base=16))
    return nothing
end
fa = IB.NoTrans()
for (label, alg) in (("vectorized", IB.default_triangular(T)), ("bysize", p.bysize))
    println("== ", label, " ", typeof(alg))
    dump("right_$label", IB.trmm_right!,
         Tuple{typeof(alg),Bool,typeof(fa),Bool,Float64,typeof(a),typeof(b),Int,Int})
    base = (typeof(alg), Bool, Bool, typeof(fa), Bool, Float64, typeof(a), typeof(b), Int, Int,
            typeof(ws), Type{T})
    dump("arrays_$label", IB.trmm_arrays!, ARCH ? Tuple{base...,Symbol} : Tuple{base...})
    entry = (Bool, Bool, typeof(fa), Bool, Float64, typeof(A), typeof(B), typeof(ws), typeof(alg))
    dump("checked_$label", IB.trmm_checked!, ARCH ? Tuple{entry...,Val{:x86_64}} : Tuple{entry...})
end
for (label, alg) in (("fast", IB.Fast()), ("fast_profile", IB.Fast(p)))
    entry = (Bool, Bool, typeof(fa), Bool, Float64, typeof(A), typeof(B), typeof(ws), typeof(alg))
    dump("checked_$label", IB.trmm_checked!, ARCH ? Tuple{entry...,Val{:x86_64}} : Tuple{entry...})
    dump("public_$label", IB.trmm!,
         Tuple{Char,Char,Char,Char,Float64,typeof(A),typeof(B),typeof(ws),typeof(alg)})
end
IB.trmm!('R', 'L', 'N', 'N', 0.7, A, copy(B), ws, IB.Fast())
IB.trmm!('R', 'L', 'T', 'N', 0.7, A, copy(B), ws, IB.Fast())
for flag in (IB.NoTrans(), IB.Trans())
    mi = Base.method_instance(IB.trmm_right!,
                              Tuple{IB.Vectorized{8,2},Bool,typeof(flag),Bool,Float64,typeof(a),
                                    typeof(b),Int,Int})
    address = UInt(mi.cache.specptr)
    println("address of trmm_right! with ", typeof(flag), ": ", address % 4096, " modulo 4096, ",
            address % 64, " modulo 64")
end
println("# end")
