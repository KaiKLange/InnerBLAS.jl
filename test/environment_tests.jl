# The rounding mode of the vector instructions on x86 is the rounding-control
# field of MXCSR, which `rounding` does not report: `check_environment` reads
# the register.

@testitem "floating-point environment check: rounding mode of the vector instructions" tags = [:other] begin
    if Sys.ARCH in (:x86_64, :i686)
        function csr()
            r = Ref{UInt32}(0)
            GC.@preserve r ccall("llvm.x86.sse.stmxcsr", llvmcall, Cvoid, (Ptr{UInt32},),
                                 Base.unsafe_convert(Ptr{UInt32}, r))
            return r[]
        end
        function csr!(v::UInt32)
            r = Ref{UInt32}(v)
            GC.@preserve r ccall("llvm.x86.sse.ldmxcsr", llvmcall, Cvoid, (Ptr{UInt32},),
                                 Base.unsafe_convert(Ptr{UInt32}, r))
            return nothing
        end
        old = csr()
        raised = Bool[]
        try
            for mode in (0x00002000, 0x00004000, 0x00006000)
                csr!((old & ~UInt32(0x6000)) | mode)
                push!(raised, try
                          InnerBLAS.check_environment()
                          false
                      catch err
                          err isa ErrorException
                      end)
            end
        finally
            csr!(old)
        end
        @test raised == [true, true, true]
        @test InnerBLAS.check_environment() === nothing
    end
end
