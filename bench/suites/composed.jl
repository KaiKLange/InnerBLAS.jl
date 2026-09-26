# Composed workloads (implementation plan, sections 2.4 and 3.2): the
# reduction/update sequence h = V'x, y = x - V h, dot(y, y) and nrm2(y) over
# row chunks of a generated n × k matrix V, with n in {1024, 16384}, k in
# {4, 16} and chunk lengths in {64, 256}. With several callers the chunks are
# divided among them; partial results are combined in chunk order.
#
# A suite file defines `cases(; quick, eltypes)`, the cases to measure. With
# `quick`, only the smallest case runs, for smoke runs.

function cases(; quick::Bool=false, eltypes=[Float64])
    shapes = quick ? [(1024, 4, 64)] :
             [(n, k, L) for n in (1024, 16384) for k in (4, 16) for L in (64, 256)]
    return Case[Case(ComposedKernel(L), T, n, k) for T in eltypes for (n, k, L) in shapes]
end
