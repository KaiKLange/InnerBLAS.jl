# The chains and the region of each kernel from its flags and arrays.
function triple_chains(::typeof(IB.gemm3!), flags, arrays)
    _, tV, tU = map(c -> uppercase(value(c)), flags)
    V, A, U = arrays
    fs = (ChainFactor(tV, :plain, V), ChainFactor('N', :plain, A), ChainFactor(tU, :plain, U))
    return ((:alpha, fs),), Region(true, false, false)
end
function triple_chains(::typeof(IB.gemmw!), flags, arrays)
    tA, tB = map(c -> uppercase(value(c)), flags)
    A, d, B = arrays
    fs = (ChainFactor(tA, :plain, A), ChainFactor('N', :diag, d), ChainFactor(tB, :plain, B))
    return ((:alpha, fs),), Region(true, false, false)
end
function weighted_chains(herm::Bool, flags, arrays)
    u, t = map(c -> uppercase(value(c)), flags)
    A, d = arrays
    tt = herm ? 'C' : 'T'
    D = ChainFactor('N', :diag, d)
    fs = t == 'N' ? (ChainFactor('N', :plain, A), D, ChainFactor(tt, :plain, A)) :
         (ChainFactor(tt, :plain, A), D, ChainFactor('N', :plain, A))
    return ((:alpha, fs),), Region(false, u == 'L', herm)
end
triple_chains(::typeof(IB.syrkw!), flags, arrays) = weighted_chains(false, flags, arrays)
triple_chains(::typeof(IB.herkw!), flags, arrays) = weighted_chains(true, flags, arrays)
function congruence_chains(herm::Bool, flags, arrays)
    uC, t, uA = map(c -> uppercase(value(c)), flags)
    A, U = arrays
    tt = herm ? 'C' : 'T'
    Â = ChainFactor('N', herm ? :herm : :sym, A, uA == 'L')
    fs = t == 'N' ? (ChainFactor('N', :plain, U), Â, ChainFactor(tt, :plain, U)) :
         (ChainFactor(tt, :plain, U), Â, ChainFactor('N', :plain, U))
    return ((:alpha, fs),), Region(false, uC == 'L', herm)
end
triple_chains(::typeof(IB.sycong!), flags, arrays) = congruence_chains(false, flags, arrays)
triple_chains(::typeof(IB.hecong!), flags, arrays) = congruence_chains(true, flags, arrays)
function paired_chains(herm::Bool, flags, arrays)
    uC, t, uA = map(c -> uppercase(value(c)), flags)
    A, U, V = arrays
    tt = herm ? 'C' : 'T'
    Â = ChainFactor('N', herm ? :herm : :sym, A, uA == 'L')
    P(x) = ChainFactor('N', :plain, x)
    Q(x) = ChainFactor(tt, :plain, x)
    c1, c2 = t == 'N' ? ((P(V), Â, Q(U)), (P(U), Â, Q(V))) : ((Q(V), Â, P(U)), (Q(U), Â, P(V)))
    return ((:alpha, c1), (herm ? :conj : :alpha, c2)), Region(false, uC == 'L', herm)
end
triple_chains(::typeof(IB.sy2cong!), flags, arrays) = paired_chains(false, flags, arrays)
triple_chains(::typeof(IB.he2cong!), flags, arrays) = paired_chains(true, flags, arrays)
function triple_chains(::typeof(IB.pocong!), flags, arrays)
    uC, uF = map(c -> uppercase(value(c)), flags)
    F, U = arrays
    lower = uF == 'L'
    # Uᴴ A⁻¹ U with A⁻¹ = F⁻ᴴ F⁻¹ ('L') or F⁻¹ F⁻ᴴ ('U').
    i1, i2 = lower ? ('C', 'N') : ('N', 'C')
    fs = (ChainFactor('C', :plain, U), ChainFactor(i1, :invtri, F, lower),
          ChainFactor(i2, :invtri, F, lower), ChainFactor('N', :plain, U))
    return ((:alpha, fs),), Region(false, uC == 'L', true)
end

# sygst! and hegst!: the triangle of A becomes the congruence of the matrix
# of its triangle by the factor in B, with no scalars.
function reduction_chains(herm::Bool, itype::Int, u::Char, A, B)
    lower = u == 'L'
    tt = herm ? 'C' : 'T'
    Â = ChainFactor('N', herm ? :herm : :sym, A, lower)
    if itype == 1
        # inv(L) A inv(L)ᴴ or inv(U)ᴴ A inv(U).
        fs = lower ? (ChainFactor('N', :invtri, B, true), Â, ChainFactor(tt, :invtri, B, true)) :
             (ChainFactor(tt, :invtri, B, false), Â, ChainFactor('N', :invtri, B, false))
    else
        # Lᴴ A L or U A Uᴴ.
        fs = lower ? (ChainFactor(tt, :tri, B, true), Â, ChainFactor('N', :tri, B, true)) :
             (ChainFactor('N', :tri, B, false), Â, ChainFactor(tt, :tri, B, false))
    end
    return ((:alpha, fs),), Region(false, lower, herm)
end
