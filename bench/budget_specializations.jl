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

# Compressed inferred-code payloads are only one part of retained compiler data.
# Do not recursively size CodeInfo: its references reach shared compiler graphs.
function budget_ir_payload(@nospecialize(ir))
    ir isa String && return ("compressed", ncodeunits(ir))
    ir isa Vector{UInt8} && return ("compressed", sizeof(ir))
    ir === nothing && return ("absent", 0)
    ir isa Core.CodeInfo && return ("uncompressed", 0)
    return ("unknown", 0)
end

function budget_inferred_code(owner::Module)
    instances = budget_specializations(owner)
    seen = Base.IdSet{Core.CodeInstance}()
    payloads = Base.IdSet{Any}()
    groups = Dict{String,Dict{String,Any}}()
    states = Dict(k => 0 for k in ("compressed", "absent", "uncompressed", "unknown"))
    bytes = 0
    for mi in instances
        name = string(mi.def.module, ".", mi.def.name)
        row = get!(groups, name) do
            Dict{String,Any}("name" => name, "code_instances" => 0,
                            "compressed_reference_bytes" => 0)
        end
        isdefined(mi, :cache) || continue
        ci = mi.cache
        while ci isa Core.CodeInstance && !(ci in seen)
            push!(seen, ci)
            row["code_instances"] += 1
            ir = isdefined(ci, :inferred) ? ci.inferred : nothing
            kind, size = isdefined(ci, :inferred) ? budget_ir_payload(ir) : ("unknown", 0)
            states[kind] += 1
            if kind == "compressed"
                row["compressed_reference_bytes"] += size
                if !(ir in payloads)
                    push!(payloads, ir)
                    bytes += size
                end
            end
            isdefined(ci, :next) || break
            ci = ci.next
        end
    end
    rows = sort!(collect(values(groups)); by=r -> (-r["compressed_reference_bytes"], r["name"]))
    return Dict{String,Any}("scope" => "retained_code_instance_inferred_payloads_v1",
        "julia_version" => string(VERSION), "code_instances" => length(seen),
        "payload_states" => states, "unique_compressed_payloads" => length(payloads),
        "unique_compressed_bytes" => bytes, "method_groups" => rows,
        "limits" => "Excludes method source, object headers, references, compiler caches, native code and unreachable instances. Method-group bytes count references and may share payloads; they are not additive unique bytes or an image-size decomposition.")
end
