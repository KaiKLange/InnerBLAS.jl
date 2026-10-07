# The precompile workload: the package image holds the compiled public kernels
# for the four BLAS element types on `Vector` and `Matrix` arguments, with
# scalars of the types that the entry points convert to (`real(T)`, and `T` for
# complex data), in the character and wrapper forms of `gemv!` and `gemm!`,
# every pair of flags of `gemm!`, and of `gemm!` with a workspace on matrices
# of 64 rows and columns, which take its packed driver, and `syrk!` and `herk!`
# for both triangles and flags, without a workspace and with one on the
# matrices of 64 rows and columns, and `trsm!` for every side, triangle, flag
# and diagonal, without a workspace and with one on the matrices of 64 rows
# and columns, also with the packed algorithms of its default as a `Sided`,
# and `trsv!` and `trmv!` for every triangle, flag and diagonal. The matrix
# has `2 U W - 1` rows and columns, which run the block of `U` vectors of
# the vectorized `gemv!`, every smaller block and every vector width after
# it, and a group of `U` columns and single columns. A first call with these
# argument types then runs without compiling, as does a call of the real
# `dot` on a misaligned view of a `Vector` of `REALIGN_BYTES` and more.
# Other argument types,
# such as views, compile on their first call as usual. The workload can be
# disabled with the preference `precompile_workload = false` of
# PrecompileTools.

@setup_workload begin
    types = (Float32, Float64, ComplexF32, ComplexF64)
    @compile_workload begin
        for T in types
            W, U = typeof(default_algorithm(gemv!, ones(T, 0, 0), ones(T, 0),
                                            ones(T, 0))).parameters
            m = 2 * U * W - 1
            x = ones(T, m)
            y = ones(T, m)
            A = ones(T, m, m)
            C = ones(T, m, m)
            P = ones(T, 64, 64)
            Q = ones(T, 64, 64)
            ws = zeros(UInt8, gemm_workspace_size(T, 64, 64, 64))
            # The packed algorithms of the default of trsm! for each side,
            # which the default takes for large problems, as a `Sided`, which
            # compiles the drivers of each side for its algorithm only.
            sided = default_algorithm(trsm!, P, Q)
            packs = Sided(sided.left.packed, sided.right.packed)
            wst = zeros(UInt8, max(trsm_workspace_size(T, 'L', 64, 64, packs),
                                   trsm_workspace_size(T, 'R', 64, 64, packs)))
            scalars = T <: Complex ? (one(real(T)), one(T)) : (one(T),)
            dotc(x, y)
            dotu(x, y)
            dot(x, y)
            # Misaligned real operands of REALIGN_BYTES and more at every
            # lane offset: the realigned loops of dot.
            if T <: Real
                big = ones(T, REALIGN_BYTES ÷ sizeof(T) + W)
                for o in 1:(W - 1)
                    v = view(big, (1 + o):(REALIGN_BYTES ÷ sizeof(T) + o))
                    dotc(v, v)
                    dotu(v, v)
                end
            end
            nrm2(x)
            asum(x)
            iamax(x)
            copy!(y, x)
            swap!(x, y)
            rotg(x[1], y[1])
            for α in scalars
                fill!(x, α)
                scal!(α, x)
                axpy!(α, x, y)
                rot!(x, y, one(real(T)), α)
                for β in scalars
                    axpby!(α, x, β, y)
                end
                for β in scalars, trans in ('N', 'T', 'C')
                    gemv!(trans, α, A, x, β, y)
                end
                for β in scalars
                    gemv!(α, A, x, β, y)
                    gemv!(α, transpose(A), x, β, y)
                    gemv!(α, adjoint(A), x, β, y)
                end
                ger!(α, x, y, A)
                gerc!(α, x, y, A)
                for β in scalars, ta in ('N', 'T', 'C'), tb in ('N', 'T', 'C')
                    gemm!(ta, tb, α, A, A, β, C)
                end
                pairs = ((A, A), (transpose(A), A), (A, transpose(A)),
                         (adjoint(A), adjoint(A)))
                for β in scalars, (opA, opB) in pairs
                    gemm!(α, opA, opB, β, C)
                end
                # With a workspace, a product of 64 rows and columns takes
                # the packed driver.
                for β in scalars, ta in ('N', 'T', 'C'), tb in ('N', 'T', 'C')
                    gemm!(ta, tb, α, P, P, β, Q, ws)
                end
                for β in scalars, uplo in ('U', 'L'), trans in ('N', 'T')
                    syrk!(uplo, trans, α, A, β, C)
                    syrk!(uplo, trans, α, P, β, Q, ws)
                end
                if α isa Real
                    for uplo in ('U', 'L'), trans in ('N', 'C')
                        herk!(uplo, trans, α, A, one(real(T)), C)
                        herk!(uplo, trans, α, P, one(real(T)), Q, ws)
                    end
                end
                for uplo in ('U', 'L'), trans in ('N', 'T', 'C'), diag in ('U', 'N')
                    trsv!(uplo, trans, diag, A, x)
                    trmv!(uplo, trans, diag, A, x)
                end
                for side in ('L', 'R'), uplo in ('U', 'L'), trans in ('N', 'T', 'C'),
                    diag in ('U', 'N')

                    trsm!(side, uplo, trans, diag, α, A, C)
                    trsm!(side, uplo, trans, diag, α, P, Q, wst)
                    trsm!(side, uplo, trans, diag, α, P, Q, wst, packs)
                end
            end
        end
    end
end
