# Retained instances reachable from Julia's method table. This counts package
# methods (including constructors and closures) and external methods whose
# specialized signatures contain package-owned types. It is not a native-code
# census: external instances with only ordinary scalar/array types cannot be
# attributed to one package by their signatures.
function budget_module_owned(mod::Module, owner::Module)
    while true
        mod === owner && return true
        parent = parentmodule(mod)
        parent === mod && return false
        mod = parent
    end
end

function budget_signature_owned(@nospecialize(t), owner::Module, seen=Base.IdSet{Any}())
    t in seen && return false
    push!(seen, t)
    if t isa DataType
        budget_module_owned(t.name.module, owner) && return true
        return any(p -> budget_signature_owned(p, owner, seen), t.parameters)
    elseif t isa UnionAll
        return budget_signature_owned(t.var, owner, seen) ||
               budget_signature_owned(t.body, owner, seen)
    elseif t isa Union
        return budget_signature_owned(t.a, owner, seen) ||
               budget_signature_owned(t.b, owner, seen)
    elseif t isa TypeVar
        return budget_signature_owned(t.lb, owner, seen) ||
               budget_signature_owned(t.ub, owner, seen)
    elseif Base.isvarargtype(t)
        return isdefined(t, :T) && budget_signature_owned(t.T, owner, seen)
    end
    return false
end

function budget_specializations(owner::Module)
    instances = Base.IdSet{Core.MethodInstance}()
    # Julia 1.13's global table includes callable types and anonymous functions
    # without globally bound Function values. Inspect each instance once.
    Base.visit(Core.methodtable) do method
        method isa Method || return
        owned = budget_module_owned(method.module, owner)
        for mi in Base.specializations(method)
            mi isa Core.MethodInstance || continue
            (owned || budget_signature_owned(mi.specTypes, owner)) && push!(instances, mi)
        end
    end
    return instances
end

function budget_specialization_counts(owner::Module)
    instances = budget_specializations(owner)
    owned = count(mi -> budget_module_owned(mi.def.module, owner), instances)
    cached = count(mi -> isdefined(mi, :cache) && mi.cache isa Core.CodeInstance, instances)
    return Dict{String,Any}("count" => length(instances),
        "defined_in_package" => owned,
        "external_with_package_signature" => length(instances) - owned,
        "with_code_instance" => cached,
        "scope" => "global_method_table_package_methods_and_signatures_v1")
end
