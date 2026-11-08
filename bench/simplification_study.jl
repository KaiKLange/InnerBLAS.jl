# Calibrated evidence for optional setup APIs. Each invocation uses one type.
# julia --project=bench -t1 bench/simplification_study.jl triangle Float64 0.03
# julia --project=bench -t1 bench/simplification_study.jl row_shapes ComplexF32 0.03
#   [--profile=neon]
include("level2_study.jl")

function triangle_persistent_call(side, trans, A, outputs, ws, p, buffer)
    return () -> begin
        # Packing is timed; allocation of caller-owned buffers is not.
        PA = IB.pack_triangle(side, 'L', trans, 'N', A, buffer, p)
        for B in outputs
            IB.trsm!(one(real(eltype(A))), PA, B, ws)
        end
        nothing
    end
end
function triangle_flag_call(side, trans, A, outputs, ws, alg)
    return () -> begin
        for B in outputs
            IB.trsm!(side, 'L', trans, 'N', one(real(eltype(A))), A, B, ws, alg)
        end
        nothing
    end
end

function triangle_reuse_trial(::Type{T}, side, k, columns, trans, count, variant, rng; fixture=nothing) where {T}
    p = (side == 'L' ? IB.default_trsm(T).left : IB.default_trsm(T).right).packed
    m, n = side == 'L' ? (k, columns) : (columns, k)
    if fixture === nothing
        A = Matrix(LowerTriangular(randn(rng, T, k, k) / max(k, 1) + T(2) * I))
        originals = [randn(rng, T, m, n) for _ in 1:count]
        outputs = copy.(originals)
        buffer = zeros(UInt8, IB.packed_triangle_size(T, side, k, p))
        packed = IB.pack_triangle(side, 'L', trans, 'N', A, buffer, p)
        expected = [BLAS.trsm!(side, 'L', trans, 'N', one(T), A, copy(B)) for B in originals]
        fixture = (; A, originals, outputs, buffer, packed, expected)
    end
    A, buffer, packed = fixture.A, fixture.buffer, fixture.packed
    originals, outputs = fixture.originals[1:count], fixture.outputs[1:count]
    expected = fixture.expected[1:count]
    alg = variant === :fast ? IB.Fast() : p
    ws = zeros(UInt8, variant === :persistent ? IB.trsm_workspace_size(packed, columns) :
                      IB.trsm_workspace_size(T, side, m, n, alg))
    reset = () -> foreach(copyto!, outputs, originals)
    run = variant === :persistent ? triangle_persistent_call(side, trans, A, outputs, ws, p, buffer) :
                                    triangle_flag_call(side, trans, A, outputs, ws, alg)
    check = () -> begin
        reset(); run()
        @assert all(isapprox(B, E; rtol=32k*eps(real(T)), atol=32k*eps(real(T)))
                    for (B, E) in zip(outputs, expected))
        Dict("check_passed" => true)
    end
    fields = Dict{String,Any}("kernel"=>"trsm!", "eltype"=>string(T), "side"=>string(side),
        "trans"=>string(trans), "order"=>k, "columns"=>columns, "reuses"=>count,
        "variant"=>string(variant), "persistent_bytes"=>variant === :persistent ? length(buffer) : 0,
        "workspace_bytes"=>length(ws), "packing_included"=>true)
    return (; fields, f=run, reset, check, fixture)
end

function triangle_reuse_trials(T; shapes=((64, 7), (256, 16), (512, 48)), counts=(1, 2, 4, 8, 16))
    list = []
    for side in ('L', 'R'), (k, columns) in shapes, trans in ('N', 'T')
        rng = Xoshiro(711 + k + columns + Int(side) + Int(trans))
        fixture = triangle_reuse_trial(T, side, k, columns, trans, maximum(counts),
                                       :packed, rng).fixture
        for count in counts, variant in (:packed, :fast, :persistent)
            push!(list, triangle_reuse_trial(T, side, k, columns, trans, count, variant,
                                            rng; fixture))
        end
    end
    return list
end

function row_shape_trials(T; heldout=((33, 9, 129), (65, 19, 259), (129, 35, 511)),
                          file::Symbol=:neon)
    training = [(31, 7, 127, 3.0), (63, 17, 257, 1.0), (127, 33, 513, 1.0)]
    plain = @timed IB.measure_gemm_profile(T; register_files=(file,), rounds=7)
    weighted = @timed IB.measure_gemm_profile(T; register_files=(file,), rounds=7,
                                            row_shapes=training)
    profiles = (("portable", IB.default_gemm(T).unpacked, 0.0),
                (string(file), IB.gemm_profile(T, file).unpacked, 0.0),
                ("micro_panel", plain.value[1].unpacked, plain.time),
                ("weighted_shapes", weighted.value[1].unpacked, weighted.time))
    list = []
    for (m, n, k) in heldout
        c = Case(GemmKernel('T', 'N', k), T, m, n; alpha=1, beta=0)
        o = make_operands(c, Xoshiro(712 + m + n + k))
        for (name, alg, setup_seconds) in profiles
            f = () -> IB.gemm!('T', 'N', c.alpha, o.A, o.B, c.beta, o.y, alg)
            push!(list, trial(c, o, name, f; extra=Dict{String,Any}(
                "algorithm"=>string(alg), "profile_setup_seconds"=>setup_seconds,
                "training_shapes"=>[collect(s) for s in training], "held_out"=>true)))
        end
    end
    return list
end

if abspath(PROGRAM_FILE) == @__FILE__()
    # --profile=<register file> names the profile of the row-shape study,
    # by default the host's (`default_register_file`).
    file, args = profile_option(ARGS)
    level2_study_main(args; builders=Dict("triangle"=>triangle_reuse_trials,
                                        "row_shapes"=>T -> row_shape_trials(T; file)),
                     seeds=Dict("triangle"=>711, "row_shapes"=>712), prefix="simplification")
end
