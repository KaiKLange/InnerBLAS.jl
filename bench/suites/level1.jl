# Suite of level 1 kernels (bench/README.md, section 2.4): every n from 0
# to 64, then powers of two from 128 to 2^24, each with 2^k - 1 and 2^k + 1;
# unit stride, stride 2, and a unit-stride view offset by one element. The
# kernels are dot (dotc and dotu for complex types), axpy!, axpby!, scal!,
# copy!, swap!, fill!, asum, iamax, nrm2 and rot!.
#
# A suite file defines `cases(; quick, eltypes)`, the cases to measure. With
# `quick`, only the smallest sizes run, for smoke runs.

Base.include(@__MODULE__, joinpath(@__DIR__, "..", "level1_cases.jl"))

function cases(; quick::Bool=false, eltypes=[Float64])
    sizes = quick ? [0, 1, 7, 64] :
            [collect(0:64); [2^k + d for k in 7:24 for d in (-1, 0, 1)]]
    layouts = quick ? [(1, 0), (2, 0)] : [(1, 0), (2, 0), (1, 1)]
    return level1_cases(eltypes, sizes, layouts)
end
