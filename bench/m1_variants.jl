# Compare explicit public algorithms on identical seeded inputs. The harness
# supplies input restoration, calibration, numerical and allocation checks.
include("run.jl")
const IB = InnerBLAS

struct FocusVariant{A} <: Backend
    name::String
    alg::A
    workspace::Bool
end
backend_name(b::FocusVariant) = b.name
function depth_weight(b::FocusVariant, op::Symbol, ::Type{T}, alpha, dims::Integer...;
                      β=0) where {T}
    f = getfield(IB, op)
    d = IB.rounding_depth(f, b.alg, T, dims...)
    u = op === :geqrf! ? IB.underflow_weight(f, b.alg, T, dims...) :
                         IB.underflow_weight(f, b.alg, T, alpha, dims...)
    return (d, Float64(u), true)
end
function call!(b::FocusVariant, c::Case{GemmKernel}, o)
    k = c.kernel
    # Wrapper entry points specialize only the requested operation pair.
    k.transA == 'N' && return focus_gemm_b!(o.A, b, c, o)
    k.transA == 'C' && return focus_gemm_b!(adjoint(o.A), b, c, o)
    return focus_gemm_b!(transpose(o.A), b, c, o)
end

# Resolve one wrapper at a time: merging three wrappers of both operands
# exceeds inference's small-union limit and boxes the scalar/algorithm arguments.
@noinline function focus_gemm_b!(A::AbstractMatrix, b::FocusVariant, c::Case{GemmKernel}, o)
    k = c.kernel
    k.transB == 'N' && return IB.gemm!(c.alpha, A, o.B, c.beta, o.y, o.ws, b.alg)
    k.transB == 'C' && return IB.gemm!(c.alpha, A, adjoint(o.B), c.beta, o.y, o.ws, b.alg)
    return IB.gemm!(c.alpha, A, transpose(o.B), c.beta, o.y, o.ws, b.alg)
end
function call!(b::FocusVariant, c::Case{SymvKernel}, o)
    f = c.kernel.herm ? IB.hemv! : IB.symv!
    return b.workspace ? f(c.kernel.uplo, c.alpha, o.A, o.x, c.beta, o.y, o.ws, b.alg) :
                         f(c.kernel.uplo, c.alpha, o.A, o.x, c.beta, o.y, b.alg)
end
function call!(b::FocusVariant, c::Case{TrmmKernel}, o)
    k = c.kernel
    return b.workspace ? IB.trmm!(k.side, k.uplo, k.trans, k.diag, c.alpha, o.A, o.B, o.ws, b.alg) :
                         IB.trmm!(k.side, k.uplo, k.trans, k.diag, c.alpha, o.A, o.B, b.alg)
end
function call!(b::FocusVariant, c::Case{TrsmKernel}, o)
    k = c.kernel
    return IB.trsm!(k.side, k.uplo, k.trans, k.diag, c.alpha, o.A, o.B, o.ws, b.alg)
end
call!(b::FocusVariant, c::Case{GeqrfKernel}, o) = IB.geqrf!(o.A, o.tau, o.ws, b.alg)

function call!(b::FocusVariant, c::Case{SyrkKernel}, o)
    k = c.kernel
    update! = k.herm ? IB.herk! : IB.syrk!
    if b.workspace
        return update!(k.uplo, k.trans, c.alpha, o.A, c.beta, o.y, o.ws, b.alg)
    end
    return update!(k.uplo, k.trans, c.alpha, o.A, c.beta, o.y, b.alg)
end

function variant_operands(b::FocusVariant, c, index, input_seed::Integer=1)
    o = make_operands(c, input_rng(input_seed, index))
    T = eltype_of(c)
    k = c.kernel
    bytes = k isa GemmKernel ? IB.gemm_workspace_size(T, c.m, c.n, k.k, b.alg) :
            k isa SyrkKernel ? IB.syrk_workspace_size(T, c.n, k.k, b.alg) :
            k isa SymvKernel ? IB.symv_workspace_size(T, c.n, b.alg) :
            k isa TrsmKernel ? IB.trsm_workspace_size(T, k.side, c.m, c.n, b.alg) :
            k isa TrmmKernel ? IB.trmm_workspace_size(T, k.side, c.m, c.n, b.alg) :
            IB.geqrf_workspace_size(T, c.m, c.n, b.alg)
    return merge(o, (; ws=Vector{UInt8}(undef, bytes)))
end

function variant_cases(file::Symbol=:neon)
    list = Tuple{Case,Vector{FocusVariant}}[]
    name = string(file)
    for T in (Float64, ComplexF64)
        p = IB.gemm_profile(T, file)
        d = IB.gemm_profile(T, :default)
        variants = FocusVariant[FocusVariant("default", d.bysize, true),
            FocusVariant(name, p.bysize, true),
            FocusVariant("default-packed", d.packed, true),
            FocusVariant("$name-packed", p.packed, true),
            FocusVariant("default-unpacked", d.unpacked, true)]
        for n in (32, 128, 512), (ta, tb) in (('N', 'N'), ('T', 'T'))
            push!(list, (Case(GemmKernel(ta, tb, n), T, n, n; beta=0.5), variants))
        end
        for n in (8, 32)
            dots = FocusVariant("vectorized", IB.Vectorized(T; unroll=2), true)
            push!(list, (Case(GemmKernel('N', 'N', 2048), T, n, n; beta=0.5),
                         [variants; dots]))
        end
        for n in (128, 512)
            alg = IB.default_algorithm(IB.symv!, T)
            push!(list, (Case(SymvKernel(T <: Complex, 'L'), T, n, n; beta=0.5),
                FocusVariant[FocusVariant("workspace", alg, true),
                             FocusVariant("no-workspace", alg, false)]))
            alg = IB.default_algorithm(IB.trmm!, T)
            for trans in ('N', 'T')
                push!(list, (Case(TrmmKernel('L', 'L', trans, 'N'), T, n, n),
                    FocusVariant[FocusVariant("no-workspace", alg, false),
                                 FocusVariant("workspace", alg, true),
                                 FocusVariant("default-packed", d.packed, true),
                                 FocusVariant("$name-packed", p.packed, true)]))
            end
            blocked = IB.blocked_geqrf(T)
            push!(list, (Case(GeqrfKernel(), T, n, n),
                FocusVariant[FocusVariant("unblocked-default", IB.vectorized_geqrf(T), true),
                    FocusVariant("blocked", blocked, true),
                    FocusVariant("blocked-$name", IB.Blocked(blocked.nb, p.bysize,
                        blocked.solve, blocked.panel; crossover=blocked.crossover), true)]))
        end
    end
    return list
end

function variants_main(list=variant_cases(); suite="m1-variants", prewarm=false)
    check_measurement_settings()
    BLAS.set_num_threads(1)
    source = measurement_source_state()
    rows = Dict{String,Any}[]
    validations = Dict{Tuple{Int,String},Dict{String,Any}}()
    if prewarm
        println("Compile and warm each variant before calibration"); flush(stdout)
        for (index, (c, bs)) in enumerate(list), b in bs
            o = variant_operands(b, c, index)
            time_case(b, c, o; seconds=0.001)
        end
    end
    buffers = calibration_buffers(; callers=1)
    println("Full calibration before variants"); flush(stdout)
    before = calibrate(; callers=[1], buffers)
    header = record_header(; suite, backend="innerblas-variants",
        backend_version=backend_version(InnerBLASBackend()), backend_config="explicit algorithms",
        callers=1, t_min=Machine(before).t_min, input_seed=1, order_seed=12,
        calibration_before=before, source_state=source,
        extra=Dict("complete" => false, "disturbed" => true, "seconds_budget" => 0.08,
                   "quick" => false, "passes" => 3, "prewarmed" => prewarm))
    path = record_path(suite, "innerblas", 1, header["run_id"])
    println("Record: ", path); flush(stdout)
    try
        for pass in 1:3
            rng = StableRNG(12 + pass)
            for index in shuffle(rng, collect(eachindex(list)))
                c, bs = list[index]
                for b in shuffle(rng, bs)
                    row = case_fields(c)
                    merge!(row, Dict("input_index" => index, "pass" => pass,
                        "variant" => b.name, "algorithm" => string(b.alg),
                        "workspace" => b.workspace))
                    try
                        o = variant_operands(b, c, index)
                        merge!(row, timing_fields(time_case(b, c, o; seconds=0.08)))
                        row["allocated"] |= allocated_bytes(b, c, o) > 0
                        key = (index, b.name)
                        if !haskey(validations, key)
                            result = snapshot(call!(b, c, restore!(c, o)))
                            validations[key] = check_fields(check_results(b, c, o, [result]; λ=6.0))
                        end
                        merge!(row, validations[key])
                        row["validation_input_seed"] = 1
                        row["validation_reused"] = pass > 1
                    catch err
                        err isa InterruptException && rethrow()
                        row["error"] = sprint(showerror, err)
                    end
                    push!(rows, row)
                    println("pass=", pass, " case=", index, " ", b.name,
                        " us=", get(row, "seconds_median", NaN) * 1e6,
                        " check=", get(row, "check_passed", false),
                        " alloc=", get(row, "allocated", true),
                        " error=", get(row, "error", "")); flush(stdout)
                end
            end
        end
        println("Full calibration after variants"); flush(stdout)
        after = calibrate(; callers=[1], buffers)
        drift = calibration_drift(before, after)
        header["calibration_after"] = after
        header["calibration_drift"] = drift
        header["source_changed"] = git_state() != source
        header["disturbed"] = !(drift <= 0.05) || header["source_changed"]
        header["complete"] = true
    finally
        write_record(path, header, rows)
        println("Saved ", path); flush(stdout)
    end
end

# --profile=<register file> names the profile of the variants, by default the
# host's (`default_register_file`).
abspath(PROGRAM_FILE) == @__FILE__() &&
    variants_main(variant_cases(first(profile_option(ARGS))))
