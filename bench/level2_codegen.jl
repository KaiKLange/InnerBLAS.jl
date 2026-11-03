# Inspect the existing real SYMV column groups independently of row stores.
# julia --project=bench bench/level2_codegen.jl [output-directory]
module Level2Codegen
include(joinpath(@__DIR__, "..", "dev", "asm.jl"))
function inspect(outdir)
    IB = InnerBLAS
    for T in (Float32, Float64), width in (2, 4, 8), uplo in (IB.Upper(), IB.Lower())
        A = zeros(T, 32, 32)
        x, acc = zeros(T, 32), zeros(T, 32)
        lay = IB.UnitStride()
        GC.@preserve A x acc begin
            args = (Val(width), Val(4), lay, uplo, Val(false), T,
                    IB.GemvMatrix(lay, IB.matrix_address(lay, A)),
                    IB.address(lay, x), IB.address(lay, acc), 32)
            name = "symv-columns-$T-w$width-$(nameof(typeof(uplo)))"
            loops = inspect_code(IB.symv_columns!, map(a -> a isa Type ? Type{a} : typeof(a), args);
                                 name, outdir, normalize=true)
            for (index, loop) in enumerate(loops)
                println(name, " loop ", index, " ", loop)
            end
        end
    end
end
end
abspath(PROGRAM_FILE) == @__FILE__() && Level2Codegen.inspect(
    isempty(ARGS) ? joinpath(@__DIR__, "..", "dev", "asm", "level2") : ARGS[1])
