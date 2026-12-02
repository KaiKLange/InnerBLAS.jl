@testitem "precompiled kernels run without compiling" tags = [:other] begin
    include(joinpath(@__DIR__, "..", "src", "precompile", "workloads.jl"))
    const CW = CompilationWorkloads
    lines = ["using InnerBLAS", "compiled = String[]", "Base.cumulative_compile_timing(true)"]
    function record_call!(lines, T, call)
        prep, actual = CW.prepared_call(call)
        isempty(prep) || push!(lines,prep)
        push!(lines,"t = Base.cumulative_compile_time_ns()[1]",actual,
              "Base.cumulative_compile_time_ns()[1] > t && " *
              "push!(compiled, $(repr("$T $call")))")
    end
    for T in InnerBLAS.PRECOMPILE_TYPES
        push!(lines,"T = $T")
        for call in CW.queries()
            record_call!(lines,T,call)
        end
        # Non-unit scalars and short dimensions test reuse beyond the values
        # of the build workload. Preparation is outside compile counters.
        push!(lines,CW.core_setup(;reuse=true))
        for call in (CW.core_calls(T)...,CW.zero_calls()...)
            record_call!(lines,T,call)
        end
    end
    # Build-only fixture arrays must not survive in the serialized modules.
    push!(lines, """
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        @assert isdefined(InnerBLAS, Symbol("Precompile", T)) == (T in InnerBLAS.PRECOMPILE_TYPES)
        T in InnerBLAS.PRECOMPILE_TYPES || continue
        scope = getfield(InnerBLAS, Symbol("Precompile", T))
        for name in names(scope; all=true, imported=false)
            isconst(scope, name) && continue
            @assert getfield(scope, name) === nothing
        end
    end
    """)
    push!(lines,"print(join(compiled,'\\n'))")
    opts = Base.JLOptions()
    if opts.code_coverage != 0 || opts.use_pkgimages == 0
        @info "skipped: code coverage or disabled package images prevent native code caching"
        @test_skip false
    else
        mktemp() do path, io
            write(io,join(lines,'\n'))
            close(io)
            cmd = `$(Base.julia_cmd()) --startup-file=no --project=$(Base.active_project()) $path`
            compiled = read(cmd,String)
            @test compiled == ""
            isempty(compiled) || println("calls that compiled:\n",compiled)
        end
    end
end

@testitem "package image element type preference" tags = [:other] begin
    select = InnerBLAS.precompile_element_types
    @test select(nothing) == (Float32, Float64, ComplexF32, ComplexF64)
    @test select(["ComplexF64", "Float32", "Float32"]) == (Float32, ComplexF64)
    @test select(["Float64"]) == (Float64,)
    @test select([]) == ()
    @test_throws ArgumentError select("Float64")
    @test_throws ArgumentError select(["Float64", "Float16"])
end
