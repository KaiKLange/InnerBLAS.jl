using InnerBLAS
const IB = InnerBLAS
for T in (Float32, Float64, ComplexF32, ComplexF64), file in keys(IB.GEMM_TILES)
    p = IB.gemm_profile(T, file)
    println("profile\t", T, '\t', file, '\t', typeof(p.unpacked), '\t', p.bysize === IB.default_gemm(T))
end
run_measurement() = IB.measure_gemm_profile(ComplexF64; register_files=(:avx2,), rounds=2)
r = @timed Base.invokelatest(run_measurement)
println("chooser\t", r.time, '\t', r.compile_time, '\t', r.bytes, '\t', typeof(r.value[1].unpacked))
steps = Set{Int}()
for method in methods(IB.run_tile), mi in Base.specializations(method)
    mi isa Core.MethodInstance || continue
    sig = mi.specTypes
    sig isa DataType && length(sig.parameters) == 2 || continue
    case = sig.parameters[2]
    case isa DataType && case <: IB.TileCase || continue
    p = case.parameters
    p[1] === ComplexF64 && p[3] > 0 || continue
    isdefined(mi, :cache) && mi.cache isa Core.CodeInstance || continue
    push!(steps, p[3])
end
println("row_candidate_steps\t", join(sort!(collect(steps)), ','))
