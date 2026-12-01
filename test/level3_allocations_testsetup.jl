@testsetup module Level3AllocationCases
using AllocCheck: check_allocs
using InnerBLAS
using LinearAlgebra: Adjoint, Transpose
using Test

export DEFAULT_ALLOCATION_TYPES, SWEEP_ALLOCATION_TYPES
export check_gemm_allocations, check_gemmt_allocations, check_symm_allocations
export check_syrk_allocations, check_syr2k_allocations
export check_trmm_allocations, check_trsm_allocations

const IB = InnerBLAS
const Workspace = Vector{UInt8}
strided_rows_type(T) = typeof(view(zeros(T, 4, 4), 1:2:3, :))

# One real and one complex storage type in each tier. The default exercises
# both component precisions. Complex arrays also have signatures with real scalars.
const DEFAULT_ALLOCATION_TYPES = (Float32, ComplexF64)
const SWEEP_ALLOCATION_TYPES = (Float64, ComplexF32)

function check_signature(f, signature)
    @testset "$f $signature" begin
        @test isempty(check_allocs(f, signature))
    end
end

function check_gemm_allocations(types)
    for T in types
        M = Matrix{T}
        Ms = strided_rows_type(T)
        R = real(T)
        Default = typeof(IB.default_algorithm(IB.gemm!, T))
        check_signature(IB.gemm!, Tuple{Char, Char, T, M, M, T, M, Default})
        check_signature(IB.gemm!, Tuple{Char, Char, T, M, M, T, M, Workspace})
        check_signature(IB.gemm!, Tuple{Char, Char, R, Ms, M, R, M, Default})
        check_signature(IB.gemm!, Tuple{Char, Char, Int, M, M, Float64, Ms, IB.Reference})
        check_signature(IB.gemm!, Tuple{T, Transpose{T,M}, M, T, M, Default})
        check_signature(IB.gemm!, Tuple{R, M, Adjoint{T,M}, R, M, Workspace})
    end
end

function check_gemmt_allocations(types)
    for T in types
        M = Matrix{T}
        Default = typeof(IB.default_algorithm(IB.gemmt!, T))
        R = real(T)
        T <: Complex &&
            check_signature(IB.gemmt!, Tuple{Char, Char, Char, R, M, M, R, M, Default})
        check_signature(IB.gemmt!, Tuple{Char, Char, Char, T, M, M, T, M, Default})
        Ms = strided_rows_type(T)
        check_signature(IB.gemmt!, Tuple{Char, Char, Char, R, M, M, R, Ms, Default})
        check_signature(IB.gemmt!, Tuple{Char, Char, Char, T, M, M, T, M, Workspace})
        check_signature(IB.gemmt!, Tuple{Char, Char, Char, R, M, M, R, M, Workspace,
                                        IB.Packed{8,1,6,1}})
    end
end

function check_syrk_allocations(types)
    for T in types
        M = Matrix{T}
        Default = typeof(IB.default_algorithm(IB.syrk!, T))
        R = real(T)
        T <: Complex &&
            check_signature(IB.syrk!, Tuple{Char, Char, R, M, R, M, Default})
        check_signature(IB.syrk!, Tuple{Char, Char, T, M, T, M, Default})
        check_signature(IB.herk!, Tuple{Char, Char, R, M, R, M,
                                       typeof(IB.default_algorithm(IB.herk!, T))})
        Ms = strided_rows_type(T)
        check_signature(IB.syrk!, Tuple{Char, Char, R, M, R, Ms, Default})
        check_signature(IB.syrk!, Tuple{Char, Char, T, M, T, M, Workspace})
        check_signature(IB.herk!, Tuple{Char, Char, R, M, R, M, Workspace})
        check_signature(IB.syrk!, Tuple{Char, Char, R, M, R, M, Workspace, IB.Packed{8,1,6,1}})
    end
end

function check_syr2k_allocations(types)
    for T in types
        M = Matrix{T}
        R = real(T)
        check_signature(IB.syr2k!, Tuple{Char, Char, T, M, M, T, M,
                                        typeof(IB.default_algorithm(IB.syr2k!, T))})
        check_signature(IB.her2k!, Tuple{Char, Char, T, M, M, R, M,
                                        typeof(IB.default_algorithm(IB.her2k!, T))})
        check_signature(IB.syr2k!, Tuple{Char, Char, R, M, M, R, M, Workspace})
        check_signature(IB.her2k!, Tuple{Char, Char, T, M, M, R, M, Workspace, IB.Packed{8,1,6,1}})
    end
end

function check_symm_allocations(types)
    for T in types, f in (T <: Real ? (IB.symm!,) : (IB.symm!, IB.hemm!))
        M = Matrix{T}
        Default = typeof(IB.default_algorithm(f, T))
        check_signature(f, Tuple{Char, Char, T, M, M, T, M, Default})
        check_signature(f, Tuple{Char, Char, real(T), M, M, real(T), M, Workspace})
        check_signature(f, Tuple{Char, Char, T, M, M, T, M, IB.Reference})
        packed = IB.default_algorithm(IB.gemm!, T).packed
        check_signature(f, Tuple{Char, Char, T, M, M, T, M, Workspace, typeof(packed)})
        for Ms in (strided_rows_type(T), typeof(view(zeros(T, 4, 4), 4:-2:1, 1:2:4)))
            check_signature(f, Tuple{Char, Char, T, Ms, M, T, M, Workspace})
            check_signature(f, Tuple{Char, Char, T, Ms, M, T, M, Default})
        end
    end
end

function check_trmm_allocations(types)
    for T in types
        M = Matrix{T}
        Default = typeof(IB.default_algorithm(IB.trmm!, T))
        check_signature(IB.trmm!, Tuple{Char, Char, Char, Char, T, M, M, Default})
        T <: Complex &&
            check_signature(IB.trmm!, Tuple{Char, Char, Char, Char, real(T), M, M, Default})
        check_signature(IB.trmm!, Tuple{Char, Char, Char, Char, T, M, M, IB.Reference})
        Ms = strided_rows_type(T)
        check_signature(IB.trmm!, Tuple{Char, Char, Char, Char, T, M, Ms, Default})
    end
end

function check_trsm_allocations(types)
    for T in types
        M = Matrix{T}
        Default = typeof(IB.default_algorithm(IB.trsm!, T))
        R = real(T)
        T <: Complex &&
            check_signature(IB.trsm!, Tuple{Char, Char, Char, Char, R, M, M, Default})
        check_signature(IB.trsm!, Tuple{Char, Char, Char, Char, T, M, M, Default})
        Ms = strided_rows_type(T)
        check_signature(IB.trsm!, Tuple{Char, Char, Char, Char, R, M, Ms, Default})
        check_signature(IB.trsm!, Tuple{Char, Char, Char, Char, T, M, M, IB.Unpacked{4,2,3,1,4}})
        check_signature(IB.trsm!, Tuple{Char, Char, Char, Char, R, M, M, Workspace})
        check_signature(IB.trsm!, Tuple{Char, Char, Char, Char, T, M, Ms, Workspace})
        check_signature(IB.trsm!, Tuple{Char, Char, Char, Char, T, M, M, Workspace,
                                       IB.Packed{8,1,6,1}})
    end
end

end
