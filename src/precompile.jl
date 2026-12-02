# The package image is built with one image thread, whatever the environment
# holds: Julia reads `JULIA_IMAGE_THREADS` when it writes the image, after this
# file has run in the process that precompiles the package. On Julia 1.13 the
# image then has one partition. An image of several keeps a copy of every
# inlined `llvmcall` body of SIMD.jl, takes three times the memory to build,
# and has code that depends on the number of threads of the machine that built
# it (doc/design.md, section 2; bench/results/2026-11-26_image_size.md). A
# system image that includes the package is not incremental and keeps the
# setting of its builder.
if ccall(:jl_generating_output, Cint, ()) == 1 && Base.JLOptions().incremental != 0
    ENV["JULIA_IMAGE_THREADS"] = "1"
end

using Preferences: @load_preference

function precompile_element_types(names)
    supported = (Float32, Float64, ComplexF32, ComplexF64)
    isnothing(names) && return supported
    names isa AbstractVector && all(name -> name in string.(supported), names) ||
        throw(ArgumentError("precompile_types must be a list of Float32, Float64, ComplexF32 or ComplexF64 names"))
    return filter(T -> string(T) in names, supported)
end

const PRECOMPILE_TYPES = precompile_element_types(@load_preference("precompile_types"))

# Only declared core calls enter the package image. Build scopes are ordinary
# package-owned modules (required by incremental compilation); their mutable
# fixture bindings are cleared before the image is saved. Kernel calls run at
# top level, without a wrapper specialized on the entire workload.
@setup_workload begin
    include("precompile/workloads.jl")
    for T in PRECOMPILE_TYPES
        body = Expr(:block,
                    :(const InnerBLAS = $(@__MODULE__)),
                    :(const PrecompileTools = $(parentmodule(var"@compile_workload"))),
                    :(const T = $T))
        for call in CompilationWorkloads.queries()
            ex = Meta.parse(call)
            push!(body.args, :(PrecompileTools.@compile_workload $ex))
        end
        push!(body.args, Meta.parseall(CompilationWorkloads.core_setup()))
        for call in (CompilationWorkloads.core_calls(T)..., CompilationWorkloads.zero_calls()...)
            prep, actual = CompilationWorkloads.prepared_call(call)
            isempty(prep) || push!(body.args, Meta.parseall(prep))
            ex = Meta.parse(actual)
            push!(body.args, :(PrecompileTools.@compile_workload $ex))
        end
        push!(body.args, quote
            for name in names(@__MODULE__; all=true, imported=false)
                isconst(@__MODULE__,name) && continue
                Core.eval(@__MODULE__,Expr(:(=),name,nothing))
            end
        end)
        Core.eval(@__MODULE__,Expr(:module,true,Symbol("Precompile",T),body))
    end
end
