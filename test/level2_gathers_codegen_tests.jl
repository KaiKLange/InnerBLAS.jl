# Check the intended scalar loads for strided lanes and tails in GEMV, GER,
# the column form of SYMV and batched kernels. Unordered atomic loads prevent
# LLVM from combining them into hardware gathers. These target-dependent
# checks require --codegen; timing observations are archived in
# bench/results/prose_harness_notes.md.

@testitem "Codegen: GEMV, GER, SYMV and batch kernels avoid gathers" tags = [:codegen, :other] begin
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
        # symv! and hemv!: the column form for unit-stride A, unit and strided
        # x, both triangles. Complex types keep plain loads in the rows left
        # of the groups and in the sums of fewer columns than the lanes, which
        # measured the same as unordered loads, and are not checked.
        if T <: Real
            salg = IB.default_algorithm(IB.symv!, zeros(T, 1, 1), zeros(T, 1), zeros(T, 1))
            SW, SU = typeof(salg).parameters
            for uplo in (IB.Upper, IB.Lower), herm in (Val{false}, Val{true}),
                X in (IB.Contiguous{T}, IB.Strided{T})

                check("symv columns $uplo $herm $X", T, IB.symv_columns!,
                      (Val{SW}, Val{SU}, U, uplo, herm, Type{T}, A, X, IB.Contiguous{T},
                       Int))
            end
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
