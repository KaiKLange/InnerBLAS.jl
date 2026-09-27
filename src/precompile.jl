# The precompile workload: the package image holds the compiled public kernels
# for the four BLAS element types on `Vector` and `Matrix` arguments, with
# scalars of the types that the entry points convert to (`real(T)`, and `T` for
# complex data), in the character and wrapper forms of `gemv!`. A first call
# with these argument types then runs without compiling. Other argument types,
# such as views, compile on their first call as usual. The workload can be
# disabled with the preference `precompile_workload = false` of
# PrecompileTools.

@setup_workload begin
    types = (Float32, Float64, ComplexF32, ComplexF64)
    @compile_workload begin
        for T in types
            x = ones(T, 4)
            y = ones(T, 4)
            A = ones(T, 4, 4)
            scalars = T <: Complex ? (one(real(T)), one(T)) : (one(T),)
            dotc(x, y)
            dotu(x, y)
            dot(x, y)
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
            end
        end
    end
end
