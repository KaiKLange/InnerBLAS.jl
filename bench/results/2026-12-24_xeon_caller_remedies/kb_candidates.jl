# The choice of `measure_gemm_profile` in one process, and the times of the
# blocks of the rows of `A` on its panel of rows for the first tile of
# `:avx512`: every block that a register file or the default names, timed as
# the measurement times its candidates.
#
#     JULIA_EXCLUSIVE=1 julia -t 1 --project=bench kb_candidates.jl LABEL PROCESS >> OUT.csv
#
# A line holds the label, the process, the element type, the unpacked
# algorithm of the measured profile, a block in steps and its time per
# multiply-add of the panel in picoseconds.
using InnerBLAS
const IB = InnerBLAS

function candidates_main(args)
    label, process = args[1], args[2]
    for T in (Float32, Float64, ComplexF32)
        profile, _ = IB.measure_gemm_profile(T)
        chosen = replace(string(typeof(profile.unpacked)), "InnerBLAS." => "", ", " => " ")
        tile = first(IB.gemm_tiles(T, :avx512))
        steps = sort!(IB.profile_row_steps(T, tile, keys(IB.GEMM_TILES)))
        scores = IB.row_block_scores(T, tile, steps, nothing, 7)
        for (s, t) in zip(steps, scores)
            println(label, ',', process, ',', T, ',', chosen, ',', s, ',', round(1e12 * t; digits=2))
        end
    end
    return nothing
end

abspath(PROGRAM_FILE) == @__FILE__() && candidates_main(ARGS)
