# The instruction counts of the main loop of every case of `tile_cases` in
# dev/asm.jl for the four BLAS element types on this host: the stack
# allowances of the codegen item "Codegen: tiles, packers and triangular
# kernels" come from the `stack` column. The main loop is the innermost loop
# with the most instructions of the case's kind. Run from the repository
# root with `julia --project=. doc/measurements/<this directory>/inspect.jl`,
# which prints the table and the host.
include(joinpath(pwd(), "dev", "asm.jl"))
println("julia ", VERSION, " ", Sys.CPU_NAME, " ", Sys.ARCH)
println(rpad("type", 11), rpad("case", 26), rpad("key", 13), " fma   ld   st stack  sfp  ins")
dir = mktempdir()
for T in (Float32, Float64, ComplexF32, ComplexF64), (name, f, args, key) in tile_cases(T)
    loops = inspect_code(f, args; name, outdir=dir)
    if isempty(loops)
        println(rpad(string(T), 11), rpad(name, 26), "no loops")
        continue
    end
    main = argmax(l -> getproperty(l, key), loops)
    println(rpad(string(T), 11), rpad(name, 26), rpad(string(key), 13), lpad(main.vector_fma, 4),
            lpad(main.vector_load, 5), lpad(main.vector_store, 5), lpad(main.stack, 6),
            lpad(main.scalar_fp, 5), lpad(main.instructions, 5))
end
