# Compare the packed left TRMM with op(A) transposed and the default with the
# same workspace over orders and numbers of columns, for both triangles of the
# real types: the evidence for the packing rule of `Fast` (src/fast.jl). Uses
# the full calibration, restoration, validation and record protocol of
# m1_variants.jl. Run sequentially with other benchmarks, as bench/README.md
# describes, with --project=bench and --check-bounds=auto.
include("m1_variants.jl")

function trmm_pack_cases()
    list = Tuple{Case,Vector{FocusVariant}}[]
    for T in (Float32, Float64), uplo in ('U', 'L'), m in (16, 32, 64, 128, 256, 512, 1024),
        n in (4, 16, 32, 64, 128, 512)

        push!(list, (Case(TrmmKernel('L', uplo, 'T', 'N'), T, m, n), FocusVariant[
            FocusVariant("default-workspace", IB.default_algorithm(IB.trmm!, T), true),
            FocusVariant("packed", IB.gemm_profile(T, :default).packed, true),
            FocusVariant("fast", IB.Fast(), true)]))
    end
    return list
end

abspath(PROGRAM_FILE) == @__FILE__() &&
    variants_main(trmm_pack_cases(); suite="trmm-pack", prewarm=true)
