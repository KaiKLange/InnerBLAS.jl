# Reference kernel of `nrm2`.
#
# Evaluation: the LAPACK 3.10 algorithm (Anderson 2017), in one pass for
# i = 1, ..., n over the real components. Components above `t_big` are scaled
# by `s_big` and their squares added to `a_big`, components below `t_sml` are
# scaled by `s_sml` and added to `a_sml`, the others are added unscaled to
# `a_med`, each with `a = fma(v, v, a)`. The accumulators are then combined as in
# LAPACK's `dnrm2`. The thresholds and scale factors are powers of two computed
# from the precision and exponent range of the real type (theory, section
# "The Euclidean norm").

function nrm2_kernel(::Reference, ::Layout, x::AbstractVector)
    throw(ErrorException("InnerBLAS.nrm2: the Reference kernel has no implementation"))
end
