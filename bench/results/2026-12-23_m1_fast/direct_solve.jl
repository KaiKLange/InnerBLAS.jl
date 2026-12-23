include("common.jl")
function trial(::Type{T}, m, n, u, t) where {T}
    rng = Xoshiro(12891 + m + 9n)
    A = randn(rng, T, m, m) ./ (2m)
    A[diagind(A)] .+= one(T)
    B0 = randn(rng, T, m, n)
    B = similar(B0)
    alpha = real(T)(0.7)
    fa = IB.op_flag(t, T)
    flags = IB.TrsmFlags(true, IB.op_lower(u == 'U', fa), false)
    tile = IB.default_trsm(T).left.unpacked
    function solve(rows)
        GC.@preserve A B begin
            pa, pb = IB.first_address(A), IB.first_address(B)
            if rows
                IB.trsm_left_rows!(flags, fa, alpha, pa, m, pb, m, m, n)
            else
                regular(tile, flags, fa, alpha, pa, pb, m, n)
            end
        end
    end
    compare("$T/$m/$n/$u$t", () -> solve(false), () -> solve(true), B, B0)
end
function regular(::IB.Unpacked{W,R,N,K}, flags, fa, a, pa::Ptr{T}, pb, m, n) where {W,R,N,K,T}
    IB.trsm_left!(Val(W), Val(R), Val(N), Val(K), flags.forward,
                  IB.tile_product(T, fa, IB.NoTrans(), Val(false)), false, fa,
                  IB.tile_scalar(T, a), pa, m, pb, m, m, n)
end
for T in (Float64, ComplexF32), m in (8, 16), n in (32, 127, 256, 513, 1024, 2048),
    (u,t) in (('L','N'), ('U', T <: Complex ? 'C' : 'T'))
    trial(T, m, n, u, t)
end
