# A bounded baseline; the full level2 suite includes larger and tall matrices.
# Strided and generic vectors are repeated at orders 7 and 127, and GEMV takes
# the odd stored shapes 64 × 7, 64 × 15 and 127 × 33.
Base.include(@__MODULE__, joinpath(@__DIR__, "..", "level2_cases.jl"))
function cases(; quick::Bool=false, eltypes=[Float64])
    square = quick ? [0, 7] : [0, 7, 32, 127, 512]
    tall = quick ? [(31, 4)] : [(257, 7), (1024, 16)]
    layout_orders = quick ? [7] : [7, 127]
    odd = quick ? [(64, 7)] : [(64, 7), (64, 15), (127, 33)]
    return level2_cases(eltypes, square, tall; layout_orders, odd)
end
