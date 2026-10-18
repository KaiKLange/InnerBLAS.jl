# The package image covers default calls for all four BLAS element types on
# Vector and Matrix arguments, with real and complex scalar types. The workload
# includes character and wrapper forms, all valid matrix flags, workspace-size
# queries, and matrix products both with and without packing. GEMV includes its
# workspace form; TRSM includes the packed algorithm for each side. Real dot
# products also cover misaligned vector views at every lane offset.
#
# The small matrix order, 2 U W - 1, exercises the GEMV vector groups and tails.
# Matrices of order 64 exercise packed products. Other argument types and
# explicit profiles can compile on first use. The PrecompileTools preference
# `precompile_workload = false` disables this workload.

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
            wsr = zeros(UInt8, syrk_workspace_size(T, 64, 64))
            gemmt_workspace_size(T, 64, 64)
            wsv = zeros(UInt8, gemv_workspace_size(T, m, m))
            trsm_workspace_size(T, 'L', 64, 64)
            trsm_workspace_size(T, 'R', 64, 64)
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
                    gemv!(trans, α, A, x, β, y, wsv)
                end
                for β in scalars
                    gemv!(α, A, x, β, y)
                    gemv!(α, transpose(A), x, β, y)
                    gemv!(α, adjoint(A), x, β, y)
                    gemv!(α, A, x, β, y, wsv)
                    gemv!(α, transpose(A), x, β, y, wsv)
                    gemv!(α, adjoint(A), x, β, y, wsv)
                end
                ger!(α, x, y, A)
                geru!(α, x, y, A)
                gerc!(α, x, y, A)
                for uplo in ('U', 'L')
                    syr!(uplo, α, x, A)
                    α isa Real && her!(uplo, α, x, A)
                    syr2!(uplo, α, x, y, A)
                    her2!(uplo, α, x, y, A)
                    for β in scalars
                        symv!(uplo, α, A, x, β, y)
                        symv!(uplo, α, A, x, β, y, wsv)
                        hemv!(uplo, α, A, x, β, y)
                        hemv!(uplo, α, A, x, β, y, wsv)
                    end
                end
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
                    syrk!(uplo, trans, α, P, β, Q, wsr)
                end
                # A call of gemmt! with character flags compiles the drivers of
                # every pair of flags, as gemm! does.
                for β in scalars, uplo in ('U', 'L'), ta in ('N', 'T', 'C'),
                    tb in ('N', 'T', 'C')

                    gemmt!(uplo, ta, tb, α, A, A, β, C)
                    gemmt!(uplo, ta, tb, α, P, P, β, Q, wsr)
                end
                for β in scalars, uplo in ('U', 'L'), trans in ('N', 'T')
                    syr2k!(uplo, trans, α, A, A, β, C)
                    syr2k!(uplo, trans, α, P, P, β, Q, wsr)
                end
                for uplo in ('U', 'L'), trans in ('N', 'C')
                    her2k!(uplo, trans, α, A, A, one(real(T)), C)
                    her2k!(uplo, trans, α, P, P, one(real(T)), Q, wsr)
                end
                if α isa Real
                    for uplo in ('U', 'L'), trans in ('N', 'C')
                        herk!(uplo, trans, α, A, one(real(T)), C)
                        herk!(uplo, trans, α, P, one(real(T)), Q, wsr)
                    end
                end
                for uplo in ('U', 'L'), trans in ('N', 'T', 'C'), diag in ('U', 'N')
                    trsv!(uplo, trans, diag, A, x)
                    trmv!(uplo, trans, diag, A, x)
                end
                for side in ('L', 'R'), uplo in ('U', 'L'), trans in ('N', 'T', 'C'),
                    diag in ('U', 'N')

                    trsm!(side, uplo, trans, diag, α, A, C)
                    trmm!(side, uplo, trans, diag, α, A, C)
                    trsm!(side, uplo, trans, diag, α, P, Q, wst)
                    trsm!(side, uplo, trans, diag, α, P, Q, wst, packs)
                end
            end
            # The factorization of a positive definite matrix of order 96:
            # one full block of the default and a partial one, which compile
            # the composed kernels on views, with and without a workspace.
            S = ones(T, 96, 96)
            for i in 1:96
                S[i, i] = 97
            end
            wsp = zeros(UInt8, potrf_workspace_size(T, 96))
            for uplo in ('U', 'L')
                potrf!(uplo, copy(S))
                potrf!(uplo, copy(S), wsp)
                potrf!(uplo, copy(S), Reference())
            end
            ipiv = zeros(Int, 96)
            wsg = zeros(UInt8, getrf_workspace_size(T, 96, 96))
            getrf!(copy(S), ipiv)
            getrf!(copy(S), ipiv, wsg)
            getrf!(copy(S), ipiv, Reference())
            # The inverse of the triangles of the same matrix, with both
            # diagonals, and the inverse with the triangles as Cholesky
            # factors.
            wsi = zeros(UInt8, trtri_workspace_size(T, 96))
            for uplo in ('U', 'L'), diag in ('N', 'U')
                trtri!(uplo, diag, copy(S))
                trtri!(uplo, diag, copy(S), wsi)
                trtri!(uplo, diag, copy(S), Reference())
            end
            wso = zeros(UInt8, potri_workspace_size(T, 96))
            for uplo in ('U', 'L')
                potri!(uplo, copy(S))
                potri!(uplo, copy(S), wso)
                potri!(uplo, copy(S), Reference())
            end
            # The solves with these factors, for a matrix of right-hand
            # sides, with every flag of getrs!.
            Y = ones(T, 96, 64)
            wss = zeros(UInt8, potrs_workspace_size(T, 96, 64))
            for uplo in ('U', 'L')
                potrs!(uplo, S, copy(Y))
                potrs!(uplo, S, copy(Y), wss)
            end
            for trans in ('N', 'T', 'C')
                getrs!(trans, S, ipiv, copy(Y))
                getrs!(trans, S, ipiv, copy(Y), wss)
            end
            getrs_workspace_size(T, 96, 64)
            # The symmetric and Hermitian products: the drivers of gemm! on
            # the symmetric view, packed and unpacked, for both sides.
            for side in ('L', 'R'), uplo in ('U', 'L')
                for α in scalars
                    symm!(side, uplo, α, A, C, α, C)
                    symm!(side, uplo, α, P, Q, α, Q, ws)
                end
                hemm!(side, uplo, one(real(T)), A, C, one(real(T)), C)
                hemm!(side, uplo, one(real(T)), P, Q, one(real(T)), Q, ws)
            end
            tauv = zeros(T, 96)
            wsq = zeros(UInt8, geqrf_workspace_size(T, 96, 96))
            geqrf!(copy(S), tauv)
            geqrf!(copy(S), tauv, wsq)
            geqrf!(copy(S), tauv, Reference())
            wsf = zeros(UInt8, geqrf_workspace_size(T, 96, 96, vectorized_geqrf(T)))
            geqrf!(copy(S), tauv, wsf, vectorized_geqrf(T))
            # The blocks with the vectorized panel, the choice of the harness.
            fast = blocked_geqrf(T)
            wsb = zeros(UInt8, geqrf_workspace_size(T, 96, 96, fast))
            geqrf!(copy(S), tauv, wsb, fast)
        end
    end
end
