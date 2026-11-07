# Hardware gathers in the GEMV, GER and batch kernels. The kernels load the
# lanes of strided operands and the scalar tails one element at a time with
# unordered atomic loads, which LLVM does not combine into a gather: with
# the microcode mitigation of gather data sampling, a gather took about 30
# cycles on a Xeon W-2145. Opt-in with --codegen, as the other native-code
# checks.

@testitem "Codegen: GEMV, GER and batch kernels avoid gathers" tags = [:codegen, :other] begin
    using InteractiveUtils
    const IB = InnerBLAS
    gathers(f, types) =
        count(l -> occursin(r"\bvp?gather", l),
              split(sprint(io -> code_native(io, f, types; debuginfo=:none)), '\n'))
    # The instances that may keep gathers, by kernel name and element type,
    # each with the reason. None are listed.
    allowed = Dict{Tuple{String,DataType},Int}()
    check(name, T, f, types) =
        @test (name, gathers(f, types)) == (name, get(allowed, (name, T), 0))
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        V = Vector{T}
        S = typeof(view(zeros(T, 4), 1:2:3))
        M = Matrix{T}
        U, N = IB.UnitStride, IB.NonUnitStride
        alg = IB.default_algorithm(IB.gemv!, zeros(T, 1, 1), zeros(T, 1), zeros(T, 1))
        W, R = typeof(alg).parameters
        flags = T <: Complex ? (IB.NoTrans, IB.Trans, IB.ConjTrans) : (IB.NoTrans, IB.Trans)
        scalars = T <: Complex ? (real(T), T) : (T,)
        # gemv!: the layouts that `gemv_kernel!` passes for unit-stride A and
        # each combination of unit and strided x and y: the common layout,
        # then for 'N' that of A and y, for 'T' and 'C' that of x.
        for flag in flags, α in scalars, (X, Y) in ((V, V), (S, V), (V, S), (S, S))
            vlay = X === V && Y === V ? U : N
            lay = flag === IB.NoTrans ? (Y === V ? U : N) : (X === V ? U : N)
            check("gemv $flag $X $Y", T, IB.gemv_layout_kernel!,
                  (typeof(alg), U, vlay, lay, flag, α, M, X, α, Y, Int, Int, Nothing,
                   Type{T}))
        end
        # The rows after the blocks of 'N' in one pass, out of line, for unit
        # and strided y.
        A = IB.GemvMatrix{U,IB.ColumnAddress{T}}
        for α in scalars, (lay, Y) in ((U, IB.Contiguous{T}), (N, IB.Strided{T}))
            check("gemv rest $lay", T, IB.gemv_n_rest_call!,
                  (Val{W}, Val{R - 1}, lay, Type{T}, α, A, IB.Contiguous{T}, α, Y, Int, Int,
                   Int))
        end
        # gemv! with Fast: the 'T' and 'C' forms with a head, x by its own
        # layout and y by the common one.
        for flag in flags[2:end], α in scalars, (xlay, X) in ((U, V), (N, S)),
            (lay, Y) in ((U, V), (N, S))

            check("peeled gemv $flag $X $Y", T, IB.peeled_gemv_t!,
                  (Val{W}, Val{R}, xlay, xlay === U && lay === U ? U : N, flag, α, M, X, α,
                   Y, Int, Int, Int))
        end
        # gemv_batch!: two columns per pass.
        C = typeof(view(zeros(T, 2, 2), :, 1))
        for flag in flags, α in scalars
            check("gemv pair $flag", T, IB.gemv_pair_kernel!,
                  (Val{W}, Val{R}, Type{T}, flag, α, M, C, C, α, C, C, Int, Int))
        end
        # ger! and gerc!: unit-stride A with unit, strided and generic x and y.
        galg = IB.default_algorithm(IB.ger!, zeros(T, 1), zeros(T, 1), zeros(T, 1, 1))
        G = typeof(view(zeros(T, 4), [1, 2]))
        for conj_y in (false, true), α in scalars, (xlay, X) in ((U, V), (N, S)),
            Y in (V, S, G)
            check("ger $conj_y $X $Y", T, IB.ger_layout_kernel!,
                  (typeof(galg), U, xlay, Val{conj_y}, α, X, Y, M, Int, Int))
        end
    end
end
