@testitem "precompiled kernels run without compiling" begin
    # A fresh process calls every kernel of the precompile workload once and
    # reads Julia's cumulative compile time around each call. The calls are
    # top-level statements, which the interpreter runs, so they add no code of
    # their own to compile; any compile time comes from the kernel.
    # `a` is the real scalar type of the workload and `b` its complex one,
    # `one(T)`, the same as `a` for a real `T`.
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
             "IB.gemm!('N', 'N', a, A, A, a, C)", "IB.gemm!('N', 'T', a, A, A, a, C)",
             "IB.gemm!('T', 'C', a, A, A, a, C)", "IB.gemm!('C', 'N', b, A, A, b, C)",
             "IB.gemm!(a, At, A, a, C)", "IB.gemm!(b, A, At, b, C)",
             "IB.gemm!(a, Ah, Ah, a, C)", "IB.gemm!('N', 'N', a, P, P, a, Q, ws)",
             "IB.gemm!('T', 'C', b, P, P, a, Q, ws)", "IB.gemm!('C', 'C', a, P, P, b, Q, ws)",
             "IB.trsm!('L', 'L', 'N', 'N', a, A, C)", "IB.trsm!('R', 'U', 'C', 'U', b, A, C)",
             "IB.trsm!('L', 'U', 'T', 'N', b, A, C)",
             "IB.trsm!('L', 'L', 'T', 'N', a, P, Q, wst)",
             "IB.trsm!('R', 'U', 'C', 'N', b, P, Q, wst, pk)",
             "IB.trsv!('L', 'N', 'N', A, x)", "IB.trsv!('U', 'C', 'U', A, x)",
             "IB.trmv!('U', 'N', 'N', A, x)", "IB.trmv!('L', 'T', 'U', A, x)"]
    lines = ["using InnerBLAS", "const IB = InnerBLAS", "compiled = String[]",
             "Base.cumulative_compile_timing(true)"]
    for T in ("Float32", "Float64", "ComplexF32", "ComplexF64")
        # The wrappers are made outside the measured calls: LinearAlgebra may
        # compile `adjoint` itself on its first use.
        push!(lines,
              "x = ones($T, 8); y = ones($T, 8); A = ones($T, 8, 8); a = one(real($T))",
              "b = one($T); At = transpose(A); Ah = adjoint(A); C = ones($T, 8, 8)",
              "P = ones($T, 64, 64); Q = ones($T, 64, 64)",
              "ws = zeros(UInt8, IB.gemm_workspace_size($T, 64, 64, 64))",
              "d = IB.default_algorithm(IB.trsm!, P, Q)",
              "pk = IB.Sided(d.left.packed, d.right.packed)",
              "wst = zeros(UInt8, max(IB.trsm_workspace_size($T, 'L', 64, 64, pk), " *
              "IB.trsm_workspace_size($T, 'R', 64, 64, pk)))")
        for call in calls
            push!(lines, "t = Base.cumulative_compile_time_ns()[1]",
                  "$call",
                  "Base.cumulative_compile_time_ns()[1] > t && " *
                  "push!(compiled, \"$T $(escape_string(call))\")")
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
