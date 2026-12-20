# Thin outputs of tall products: the Fast call with a workspace against the
# default tiles without packing (`direct`) and with packing (`packed`).
# Arguments: seed, callers, flag of B, then tuples of type names, row counts,
# column counts, inner dimensions and paddings.
include(joinpath(@__DIR__, "common.jl"))

function thin(seed, callers, flag, types, ms, ns, ks, pads)
    rng = Xoshiro(seed)
    println(stderr, (VERSION, Sys.CPU_NAME, BLAS.get_config(), BLAS.get_num_threads(),
                     Threads.nthreads(), "thin", seed, callers, flag))
    header()
    calibration("warmup")
    for T in types, m in ms, n in ns, k in ks, pad in pads
        cases = map(1:callers) do _
            x = fixture(rng, T, m, n, k, pad, flag, one(T))
            (; x..., reps=max(1, 200_000 ÷ (m * n * k)))
        end
        measurer(product!, cases, [:fast, :control, :direct, :packed, :open],
                 ("thin", T, m, n, k, pad, flag, T), rng)
    end
    calibration("after")
end
tuple_argument(s) = Tuple(split(strip(s, ['(', ')']), ','; keepempty=false))
integers(s) = parse.(Int, tuple_argument(s))
thin(parse(Int, ARGS[1]), parse(Int, ARGS[2]), only(ARGS[3]),
     map(name -> getfield(Base, Symbol(name)), tuple_argument(ARGS[4])), integers(ARGS[5]),
     integers(ARGS[6]), integers(ARGS[7]), integers(ARGS[8]))
