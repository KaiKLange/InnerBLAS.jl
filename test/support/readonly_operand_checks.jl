using Test, InnerBLAS
include("guard_pages.jl")
using .GuardPages
# The kernel contract table, outside ReTestItems.
macro testsetup(definition)
    return esc(definition)
end
include(joinpath(@__DIR__, "..", "contracts_testsetup.jl"))
using .KernelContracts

# Every kernel of the contract table with the arrays that it only reads on
# read-only pages: a store to one of them, also one that the kernel would
# undo, raises a `ReadOnlyMemoryError`, which fails this process. The calls with the default algorithm, and
# with a workspace where the kernel takes one, give the bits of the calls on
# ordinary arrays. The call without an algorithm runs as well; `Fast` can
# select by the addresses, so its bits are not compared.

const TYPES = map(name -> getfield(Base, Symbol(name)), ARGS)

# `f` on the arrays `a` with those of `keys` read-only.
function with_readonly(f, a::NamedTuple, keys)
    isempty(keys) && return f(a)
    k = first(keys)
    return with_readonly_array(a[k]) do v
        with_readonly(f, merge(a, NamedTuple{(k,)}((v,))), Base.tail(keys))
    end
end

@testset "read-only pages: kernels write only their outputs, $T" for T in TYPES
    for c in array_contracts()
        a0 = c.arrays(T)
        alg = default(c, a0)
        readonly = Tuple(k for k in keys(a0) if !(k in written_keys(c, a0)))
        forms = Function[x -> call(c, x, alg)]
        c.workspace === nothing ||
            push!(forms, x -> call_ws(c, x, zeros(UInt8, c.workspace(T, alg)), alg))
        @testset "$(c.name)" begin
            for form in forms
                expected = deepcopy(a0)
                result = KernelContracts.snapshot(form(expected))
                own = deepcopy(a0)
                with_readonly(own, readonly) do x
                    @test same_bits(KernelContracts.snapshot(form(x)), result)
                    @test all(same_bits(x[k], expected[k]) for k in keys(x))
                end
            end
            with_readonly(x -> call(c, x), deepcopy(a0), readonly)
            @test true
        end
    end
end
