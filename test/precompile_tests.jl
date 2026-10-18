@testitem "precompiled kernels run without compiling" begin
    # A fresh process calls every kernel of the precompile workload once and
    # reads Julia's cumulative compile time around each call. The calls are
    # top-level statements, which the interpreter runs, so they add no code of
    # their own to compile; any compile time comes from the kernel.
    # Non-unit scalars check reuse beyond the values used by the workload.
    calls = ["IB.dotc(x, y)", "IB.dotu(x, y)", "IB.dot(x, y)", "IB.nrm2(x)", "IB.asum(x)",
             "IB.iamax(x)", "IB.axpy!(a, x, y)", "IB.copy!(y, x)", "IB.swap!(x, y)",
             "IB.fill!(x, a)", "IB.scal!(a, x)", "IB.axpby!(a, x, a, y)",
             "IB.gemv!('N', a, A, x, a, y)", "IB.gemv!('T', a, A, x, a, y)",
             "IB.gemv!('C', a, A, x, a, y)", "IB.gemv!(a, At, x, a, y)",
             "IB.gemv!(a, Ah, x, a, y)",
             "IB.fill!(x, b)", "IB.scal!(b, x)", "IB.axpy!(b, x, y)",
             "IB.axpby!(b, x, b, y)", "IB.axpby!(a, x, b, y)",
             "IB.gemv!('N', b, A, x, b, y)", "IB.gemv!('T', b, A, x, a, y)",
             "IB.gemv!(b, Ah, x, b, y)", "IB.rot!(x, y, a, a)", "IB.rot!(x, y, a, b)",
             "IB.rotg(b, b)", "IB.ger!(a, x, y, A)", "IB.ger!(b, x, y, A)",
             "IB.gerc!(a, x, y, A)", "IB.gerc!(b, x, y, A)",
             "IB.syr!('U', a, x, A)", "IB.syr!('L', b, x, A)", "IB.her!('U', a, x, A)",
             "IB.syr2!('U', a, x, y, A)", "IB.syr2!('L', b, x, y, A)",
             "IB.her2!('U', a, x, y, A)", "IB.her2!('L', b, x, y, A)",
             "IB.symv!('U', a, A, x, a, y)", "IB.symv!('L', b, A, x, b, y, wsv)",
             "IB.hemv!('U', a, A, x, b, y)", "IB.hemv!('L', b, A, x, a, y, wsv)",
             "IB.symm!('L', 'U', a, A, C, a, C)", "IB.symm!('R', 'L', b, P, Q, b, Q, ws)",
             "IB.hemm!('L', 'L', a, A, C, a, C)", "IB.hemm!('R', 'U', a, P, Q, a, Q, ws)",
             "IB.gemm!('N', 'N', a, A, A, a, C)", "IB.gemm!('N', 'T', a, A, A, a, C)",
             "IB.gemm!('T', 'C', a, A, A, a, C)", "IB.gemm!('C', 'N', b, A, A, b, C)",
             "IB.gemm!(a, At, A, a, C)", "IB.gemm!(b, A, At, b, C)",
             "IB.gemm!(a, Ah, Ah, a, C)", "IB.gemm!('N', 'N', a, P, P, a, Q, ws)",
             "IB.gemm!('T', 'C', b, P, P, a, Q, ws)", "IB.gemm!('C', 'C', a, P, P, b, Q, ws)",
             "IB.trsm!('L', 'L', 'N', 'N', a, A, C)", "IB.trsm!('R', 'U', 'C', 'U', b, A, C)",
             "IB.trmm!('L', 'L', 'N', 'N', a, A, C)", "IB.trmm!('R', 'U', 'C', 'U', b, A, C)",
             "IB.trmm!('L', 'U', 'T', 'N', b, A, C)", "IB.trmm!('R', 'L', 'N', 'U', a, A, C)",
             "IB.trsm!('L', 'U', 'T', 'N', b, A, C)",
             "IB.trsm!('L', 'L', 'T', 'N', a, P, Q, wst)",
             "IB.trsm!('R', 'U', 'C', 'N', b, P, Q, wst, pk)",
             "IB.trsv!('L', 'N', 'N', A, x)", "IB.trsv!('U', 'C', 'U', A, x)",
             "IB.trmv!('U', 'N', 'N', A, x)", "IB.trmv!('L', 'T', 'U', A, x)",
             "IB.potrf!('L', copy(S))", "IB.potrf!('U', copy(S), wsp)",
             "IB.potrf!('L', copy(S), wsp)", "IB.potrf!('U', copy(S), IB.Reference())",
             "IB.getrf!(copy(S), ipiv)", "IB.getrf!(copy(S), ipiv, wsg)",
             "IB.getrf!(copy(S), ipiv, IB.Reference())",
             "IB.trtri!('U', 'N', copy(S))", "IB.trtri!('L', 'U', copy(S), wsi)",
             "IB.trtri!('L', 'N', copy(S), IB.Reference())",
             "IB.potri!('U', copy(S))", "IB.potri!('L', copy(S), wsi2)",
             "IB.potri!('U', copy(S), IB.Reference())",
             "IB.potrs!('L', S, copy(Q96))", "IB.potrs!('U', S, copy(Q96), wss)",
             "IB.getrs!('N', S, ipiv, copy(Q96))", "IB.getrs!('C', S, ipiv, copy(Q96), wss)",
             "IB.geqrf!(copy(S), tauv)", "IB.geqrf!(copy(S), tauv, wsq)",
             "IB.geqrf!(copy(S), tauv, IB.Reference())",
             "IB.geqrf!(copy(S), tauv, wsq, fastq)", "IB.geqrf!(copy(S), tauv, wsb, fastb)"]
    append!(calls, ["IB.scal!(z, x)", "IB.axpby!(a, x, z, y)",
                    "IB.axpby!(z, x, b, y)", "IB.gemv!('N', z, A, x, b, y)",
                    "IB.gemm!('N', 'N', z, A, A, b, C)",
                    "IB.geru!(a, x, y, A)", "IB.geru!(b, x, y, A)",
                    "IB.gemv!('T', a, A, x, b, y, wsv)",
                    "IB.gemv!('C', b, A, x, a, y, wsv)",
                    "IB.gemv!(b, Ah, x, b, y, wsv)",
                    "IB.syrk!('U', 'N', b, A, a, C)",
                    "IB.gemmt!('L', 'N', 'N', a, A, A, b, C)",
                    "IB.gemmt!('U', 'T', 'C', b, A, A, a, C)",
                    "IB.gemmt!('U', 'C', 'T', a, P, P, b, Q, wsr)",
                    "IB.gemmt!('L', 'T', 'T', b, P, P, a, Q, wsr)",
                    "IB.syr2k!('U', 'N', b, A, A, a, C)",
                    "IB.syr2k!('L', 'T', a, P, P, b, Q, wsr)",
                    "IB.her2k!('L', 'N', b, A, A, a, C)",
                    "IB.her2k!('U', 'C', a, P, P, a, Q, wsr)",
                    "IB.syrk!('L', 'T', a, P, b, Q, wsr)",
                    "IB.herk!('L', 'N', a, A, a, C)",
                    "IB.herk!('U', 'C', a, P, a, Q, wsr)"])
    function timed_call!(lines, T, call)
        push!(lines, "t = Base.cumulative_compile_time_ns()[1]", call,
              "Base.cumulative_compile_time_ns()[1] > t && " *
              "push!(compiled, \"$T $(escape_string(call))\")")
    end
    lines = ["using InnerBLAS", "const IB = InnerBLAS", "compiled = String[]",
             "Base.cumulative_compile_timing(true)"]
    for T in ("Float32", "Float64", "ComplexF32", "ComplexF64")
        for call in ("IB.gemv_workspace_size($T, 8, 8)",
                     "IB.gemm_workspace_size($T, 64, 64, 64)",
                     "IB.syrk_workspace_size($T, 64, 64)",
                     "IB.gemmt_workspace_size($T, 64, 64)",
                     "IB.trtri_workspace_size($T, 96)",
                     "IB.potri_workspace_size($T, 96)",
                     "IB.potrs_workspace_size($T, 96, 64)",
                     "IB.getrs_workspace_size($T, 96, 64)",
                     "IB.trsm_workspace_size($T, 'L', 64, 64)",
                     "IB.trsm_workspace_size($T, 'R', 64, 64)")
            timed_call!(lines, T, call)
        end
        # The wrappers are made outside the measured calls: LinearAlgebra may
        # compile `adjoint` itself on its first use.
        push!(lines,
              "x = ones($T, 8); y = ones($T, 8); A = ones($T, 8, 8); a = real($T)(0.75); z = zero(a)",
              "b = $T <: Complex ? $T(0.5, -0.25) : $T(-0.5); At = transpose(A); Ah = adjoint(A); C = ones($T, 8, 8)",
              "P = ones($T, 64, 64); Q = ones($T, 64, 64)",
              "wsv = zeros(UInt8, IB.gemv_workspace_size($T, 8, 8))",
              "wsr = zeros(UInt8, IB.syrk_workspace_size($T, 64, 64))",
              "S = ones($T, 96, 96); for i in 1:96; S[i, i] = 97; end",
              "wsp = zeros(UInt8, IB.potrf_workspace_size($T, 96))",
              "ipiv = zeros(Int, 96); wsg = zeros(UInt8, IB.getrf_workspace_size($T, 96, 96))",
              "wsi = zeros(UInt8, IB.trtri_workspace_size($T, 96))",
              "wsi2 = zeros(UInt8, IB.potri_workspace_size($T, 96))",
              "Q96 = ones($T, 96, 64); wss = zeros(UInt8, IB.potrs_workspace_size($T, 96, 64))",
              "tauv = zeros($T, 96); wsq = zeros(UInt8, IB.geqrf_workspace_size($T, 96, 96))",
              "fastq = IB.vectorized_geqrf($T)",
              "fastb = IB.blocked_geqrf($T)",
              "wsb = zeros(UInt8, IB.geqrf_workspace_size($T, 96, 96, fastb))",
              "ws = zeros(UInt8, IB.gemm_workspace_size($T, 64, 64, 64))",
              "d = IB.default_algorithm(IB.trsm!, P, Q)",
              "pk = IB.Sided(d.left.packed, d.right.packed)",
              "wst = zeros(UInt8, max(IB.trsm_workspace_size($T, 'L', 64, 64, pk), " *
              "IB.trsm_workspace_size($T, 'R', 64, 64, pk)))")
        for call in calls
            timed_call!(lines, T, call)
        end
        if T in ("Float32", "Float64")
            push!(lines, "big = ones($T, IB.REALIGN_BYTES ÷ sizeof($T) + 32)",
                  "v = view(big, 2:(IB.REALIGN_BYTES ÷ sizeof($T) + 1))")
            for call in ("IB.dotc(v, v)", "IB.dotu(v, v)")
                timed_call!(lines, T, call)
            end
        end
    end
    push!(lines, "print(join(compiled, '\\n'))")
    # Code coverage and disabled package images make Julia compile every call
    # instead of using the native code in the package image; the fresh process
    # inherits these options.
    opts = Base.JLOptions()
    if opts.code_coverage != 0 || opts.use_pkgimages == 0
        @info "skipped: code coverage or disabled package images prevent " *
              "native code caching"
        @test_skip false
    else
        cmd = `$(Base.julia_cmd()) --startup-file=no --project=$(Base.active_project())
               -e $(join(lines, '\n'))`
        compiled = read(cmd, String)
        @test compiled == ""
        isempty(compiled) || println("calls that compiled:\n", compiled)
    end
end
