# Check the same case construction as the placement study in a separate process.
using InnerBLAS, Random, StableRNGs, LinearAlgebra, TOML, SHA
BLAS.set_num_threads(1)

function check_case(digest, f::F, args::A) where {F,A}
    output = args[end-2]
    original = copy(output)
    expected = copy(output)
    ordinary = args[1:end-3]
    f(ordinary..., expected, InnerBLAS.Reference())
    f(args...)
    copyto!(output, original)
    bytes = @allocated f(args...)
    bytes == 0 || error("$f allocated $bytes bytes")
    tolerance = 16 * size(output, 1) * eps(real(eltype(output)))
    isapprox(output, expected; rtol=tolerance, atol=tolerance*norm(original)) ||
        error("$f disagrees with the reference at order $(size(output,1))")
    SHA.update!(digest, reinterpret(UInt8, vec(output)))
    copyto!(output, original)
    return nothing
end

function check_cases(cases)
    digest = SHA.SHA2_256_CTX()
    for (label, f, args, _) in cases
        try
            check_case(digest, f, args)
        catch
            @error "Placement case failed" label
            rethrow()
        end
    end
    return (cases=length(cases), outputs_sha256=bytes2hex(SHA.digest!(digest)))
end

# Preserve the generated operands, flags, addresses and algorithms. Replace only
# the timing loop so the validation process cannot affect the measured process.
path = joinpath(pwd(),"bench","placement.jl")
source = read(path, String)
anchor = "    order = shuffle(rng, collect(eachindex(cases)))"
count(anchor, source) == 1 || error("placement case construction changed")
include_string(Main, replace(source, anchor => "    return GC.@preserve slab check_cases(cases)"), path)
types = (Float32,Float64,ComplexF32,ComplexF64)
orders = length(ARGS) == 2 && ARGS[2] == "smoke" ? (2,) : (2,4,8,16,32,64,128)
checked = time_cases(InnerBLAS, StableRNG(1), Random.shuffle, "", 0.003, 1; types, orders)
open(ARGS[1], "w") do io
    TOML.print(io, Dict("cases"=>checked.cases, "outputs_sha256"=>checked.outputs_sha256, "validated"=>true, "seed"=>1, "orders"=>collect(orders),
        "image"=>Base.pkgorigins[Base.PkgId(InnerBLAS)].cachepath))
end
