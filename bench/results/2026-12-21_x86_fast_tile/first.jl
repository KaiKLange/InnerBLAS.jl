# The first three calls of a process for one form of the call, for Float64
# and then ComplexF32, on operands of order 100. Argument: the form, 1 to 6.
using InnerBLAS
const IB = InnerBLAS
const FORMS = ("without an algorithm; scalars of the element type",
               "without an algorithm; integer scalars",
               "Fast(); scalars of the element type",
               "Fast(); integer scalars",
               "Fast(); flags and integer scalars",
               "Fast(); flags; scalars of the element type; workspace")
function call!(form, A::Matrix{T}, B, C, ws) where {T}
    form == 1 && return IB.gemm!(one(T), A, B, zero(T), C)
    form == 2 && return IB.gemm!(1, A, B, 0, C)
    form == 3 && return IB.gemm!(one(T), A, B, zero(T), C, IB.Fast())
    form == 4 && return IB.gemm!(1, A, B, 0, C, IB.Fast())
    form == 5 && return IB.gemm!('N', 'N', 1, A, B, 0, C, IB.Fast())
    return IB.gemm!('N', 'N', one(T), A, B, zero(T), C, ws, IB.Fast())
end
function first_calls(form)
    for T in (Float64, ComplexF32)
        A, B, C = rand(T, 100, 100), rand(T, 100, 100), zeros(T, 100, 100)
        ws = zeros(UInt8, IB.gemm_workspace_size(T, 100, 100, 100, IB.Fast()))
        ms = [1000 * @elapsed(call!(form, A, B, C, ws)) for _ in 1:3]
        println(join((form, '"' * FORMS[form] * '"', T, round.(ms; digits=3)...,
                      IB.plain_tile_choice(T).state), ','))
    end
end
first_calls(parse(Int, ARGS[1]))
