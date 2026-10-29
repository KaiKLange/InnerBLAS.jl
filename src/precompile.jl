# Only declared core calls enter the package image. Build scopes are ordinary
# package-owned modules (required by incremental compilation); their mutable
# fixture bindings are cleared before the image is saved. Kernel calls run at
# top level, without a wrapper specialized on the entire workload.
@setup_workload begin
    include("precompile/workloads.jl")
    for T in CompilationWorkloads.ELEMENT_TYPES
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
