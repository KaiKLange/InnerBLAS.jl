# Timing with repetitions for small cases. Reuses the fixture, the barrier,
# the calibration and the product methods of the December 19 projection study.
include(joinpath(@__DIR__, "..", "2026-12-19_m1_projection", "study.jl"))
function trialr!(f1, data, methods, order, times, barrier)
    try
        for r in axes(order, 2), i in @view(order[:, r])
            copyto!(data.C, data.initial)
            wait_barrier(barrier)
            t = time_ns()
            for _ in 1:data.reps
                f1(data, methods[i])
            end
            times[i, r] = (time_ns() - t) / 1000 / data.reps
        end
    catch
        abort_barrier!(barrier)
        rethrow()
    end
end
# `exact` lists the methods that must give the bits of `data.ref0`.
function measurer(f1, cases, methods, label, rng; exact=())
    callers = length(cases)
    for data in cases, method in methods
        copyto!(data.C, data.initial)
        f1(data, method)
        @assert isapprox(data.C, data.ref; rtol=data.tol) (label, method)
        method in exact && @assert isequal(data.C, data.ref0) (label, method)
        bytes = @allocated f1(data, method)
        @assert iszero(bytes) (label, method, bytes)
    end
    order = hcat([randperm(rng, length(methods)) for _ in 1:15]...)
    times = [zeros(size(order)) for _ in cases]
    barrier = SpinBarrier(callers)
    if callers == 1
        trialr!(f1, only(cases), methods, order, only(times), barrier)
    else
        Threads.@threads :static for i in 1:callers
            trialr!(f1, cases[i], methods, order, times[i], barrier)
        end
    end
    us = reduce((x, y) -> max.(x, y), times)[:, 5:end]
    for (i, method) in enumerate(methods)
        ratios = us[i, :] ./ us[1, :]
        row = (label..., callers, method, median(us[i, :]), quantile(ratios, 0.1),
               median(ratios), quantile(ratios, 0.9), count(<(1), ratios), us[i, :]...)
        println(join(row, ','))
    end
    flush(stdout)
end
header() = println("group,type,m,n,k,pad,flag,scalar,callers,method,us,p10,ratio,p90,wins,",
                   join(("us$i" for i in 1:11), ','))
