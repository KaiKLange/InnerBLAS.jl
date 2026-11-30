# Validate the candidate's diagonal, row/column tails and untouched padding.
import InnerBLAS as IB
using StableRNGs: StableRNG
using Random: randn
using SHA: sha256
push!(LOAD_PATH, pwd())
module Candidate end
const patch = abspath(only(ARGS))
const temporary = mktempdir()
cp(joinpath(pwd(), "src"), joinpath(temporary, "src"))
cd(joinpath(temporary, "src")) do
    run(`patch -s -p1 -i $patch`)
end
Base.include(Candidate, joinpath(temporary, "src", "InnerBLAS.jl"))
const C = Candidate.InnerBLAS

function check(m, n, unit, exceptional, padded)
    rng = StableRNG(10_000m + n)
    A = randn(rng, Float32, m, m)
    for j in 1:m
        A[1:(j-1), j] .= NaN32
        unit && (A[j,j] = NaN32)
    end
    B = randn(rng, Float32, m, n)
    if exceptional
        B[:,1] .= -0.0f0
        B[1,2] = Inf32
        B[m,3] = NaN32
        A[2,1] = 0.0f0
    end
    diag = unit ? 'U' : 'N'
    ref = IB.trmm!('L','L','N',diag,-0.75f0,A,copy(B),IB.Reference())
    storage = fill(-123.0f0, m + 3, n + 2)
    output = padded ? view(storage, 2:(m+1), 2:(n+1)) : similar(B)
    copyto!(output, B)
    ws = Vector{UInt8}(undef, C.trmm_workspace_size(Float32,'L',m,n,C.Fast()))
    result = C.trmm!('L','L','N',diag,-0.75f0,A,output,ws,C.Fast())
    # isequal distinguishes signed zero and ignores arithmetic NaN payloads.
    @assert result === output && all(isequal.(ref, output))
    if padded
        @assert all(==(-123.0f0), storage[[1,m+2,m+3],:])
        @assert all(==(-123.0f0), storage[:,[1,n+2]])
    end
end

function main()
    count = 0
    for m in (65,127,128,129,255,256,257,383,384,385,511,512,513), n in (5,6,7,31,67)
        for unit in (false,true), exceptional in (false,true), padded in (false,true)
            check(m, n, unit, exceptional, padded)
            count += 1
        end
    end
    hash = bytes2hex(sha256(read(joinpath(temporary, "src/level3/trmm_packed.jl"))))
    println(count, " full-output reference comparisons passed; candidate SHA-256 ", hash)
end
main()
