# Native-code quality depends on the selected CPU target and compiler.
# Run these opt-in checks without forced bounds checks; see bench/README.md,
# section 1.6.

@testitem "Codegen: realigned dot loops" tags = [:codegen, :other] begin
    const IB = InnerBLAS
    include(joinpath(@__DIR__, "..", "dev", "asm.jl"))
    for T in (Float64, Float32)
        W, U = typeof(IB.default_algorithm(IB.dotc, zeros(T, 1), zeros(T, 1))).parameters
        Rx = IB.Realigned{T,1}
        mktempdir() do dir
            loops = inspect_code(IB.vdot,
                                 (Val{W}, Val{U}, IB.UnitStride, IB.Trans, Type{T}, Rx, Rx, Int);
                                 name="dot_realigned", outdir=dir)
            main = argmax(l -> l.vector_fma, loops)
            @test main.vector_fma > 0 && main.stack == 0 && main.scalar_fp == 0
        end
    end
end

@testitem "Codegen: default kernels vectorize" tags = [:codegen, :other] begin
    using LinearAlgebra
    include(joinpath(@__DIR__, "..", "dev", "asm.jl"))
    const IB = InnerBLAS
    # The groups of medium lanes of nrm2 over x, with their results reduced,
    # keeping the smallest values (`nonzero = Val(false)`) or the smallest
    # nonzero ones.
    function medium_group(nonzero::Val, ::Val{W}, ::Val{U}, x::Vector{T}) where {W,U,T}
        V = IB.raw_type(Val(W), T)
        tsml = V(IB.nrm2_constants(real(T))[1])
        ms, hi, lo, _ = IB.nrm2_medium_group(nonzero, Val(W), ntuple(_ -> zero(V), Val(U)),
                                             IB.UnitStride(), x, 1, length(x), tsml)
        return IB.hsum(IB.tree_sum(ms)) + IB.hmax(hi) + reduced(lo)
    end
    # Inline the reduction so `lo` stays a value rather than a by-reference argument.
    @inline reduced(lo::IB.Vec{<:Any,<:Integer}) = IB.hsum(lo)
    @inline reduced(lo::IB.Vec) = IB.hmin(lo)
    # The column form of gemv! on the addresses of its arrays.
    function column_form(::Val{W}, ::Val{U}, α, A::Matrix, x::Vector, y::Vector) where {W,U}
        lay = IB.UnitStride()
        m, n = size(A)
        GC.@preserve A x y IB.gemv_n_columns!(Val(W), Val(U), lay, eltype(A), α,
                                              IB.ColumnAddress(A), IB.Contiguous(x),
                                              IB.Contiguous(y), m, n)
        return nothing
    end
    # The rows of a group of columns of ger! on the addresses of its arrays.
    function ger_group_rows(alg, α, ts::NTuple{G,T}, x::Vector{T},
                            A::Matrix{T}) where {G,T}
        GC.@preserve x A begin
            a = IB.ColumnAddress(A)
            cols = ntuple(@inline(g -> IB.Contiguous{T}(pointer(a, 1, g))), Val(G))
            IB.ger_group_rows!(alg, IB.UnitStride(), T, α, ts, IB.Contiguous(x), cols,
                               size(A, 1))
        end
        return nothing
    end
    # One column of ger! per pass, the form of long columns whose offsets
    # differ, on the addresses of its arrays.
    function ger_column(alg, α, t::T, x::Vector{T}, A::Matrix{T}) where {T}
        GC.@preserve x A IB.ger_column!(alg, IB.UnitStride(), IB.UnitStride(), T, α, t,
                                        IB.Contiguous(x), IB.Contiguous(A), size(A, 1))
        return nothing
    end
    # The main loops of the defaults on unit-stride vectors: vector FMAs, no
    # scalar arithmetic, and no register spills. The main loop is the
    # innermost loop with the most instructions of the kind `key`. A failure
    # prints the loop with the CPU name, so that the listing of a CI runner
    # can be read from its log.
    # `stack` is the number of stack accesses that the loop may have: the
    # defaults that timings chose over the register budget keep a few with
    # the 16 registers of AVX2 and the 128-bit registers of NEON, and are
    # faster still. The allowances were measured on the CPUs of `recorded`
    # (the x86 ones on skylake-avx512, the AArch64 ones on apple-m1). On
    # another CPU the scheduler and the spills differ, so the stack count is
    # printed when it exceeds the allowance, for inspection, and does not fail.
    recorded = Sys.CPU_NAME in ("skylake-avx512", "apple-m1")
    function main_loop_ok(loops, key, name, dir; stack::Int=0)
        if isempty(loops)
            println("No inner loop found for $name on $(Sys.CPU_NAME):\n",
                    read(joinpath(dir, "$name.s"), String))
            return false
        end
        main = argmax(l -> getproperty(l, key), loops)
        ok = getproperty(main, key) > 0 && main.scalar_fp == 0 &&
             (!recorded || main.stack <= stack)
        if !ok || main.stack > stack
            listing = split(read(joinpath(dir, "$name.s"), String), '\n')
            println("$name on $(Sys.CPU_NAME): $main\n", join(listing[main.lines], '\n'))
        end
        return ok
    end
    mktempdir() do dir
        for T in (Float32, Float64, ComplexF32, ComplexF64)
            flag = T <: Complex ? IB.ConjTrans : IB.Trans
            W, U = typeof(IB.default_algorithm(IB.dotc, zeros(T, 1),
                                               zeros(T, 1))).parameters
            # Every kernel takes the length as its last argument.
            loops = inspect_code(IB.vdot, (Val{W}, Val{U}, IB.UnitStride, flag, Type{T},
                                           Vector{T}, Vector{T}, Int); name="dot", outdir=dir)
            # The ComplexF64 default, two complex accumulators, keeps 2 stack
            # accesses with AVX2 code (zdot_tuning_skylake-avx512_20261001).
            @test main_loop_ok(loops, :vector_fma, "dot", dir;
                               stack=T === ComplexF64 ? 2 : 0)
            alg = IB.default_algorithm(IB.axpy!, zeros(T, 1), zeros(T, 1))
            loops = inspect_code(IB.axpy_kernel!, (typeof(alg), IB.UnitStride, T, Vector{T},
                                                   Vector{T}, Int); name="axpy", outdir=dir)
            @test main_loop_ok(loops, :vector_fma, "axpy", dir)
            # The reductions asum and iamax: vector loads, no scalar arithmetic.
            # iamax runs its loop over vectors with U = 1 for short vectors and
            # its search loop with the default U for longer ones.
            for (f, g, extra, u1) in ((IB.asum, IB.vasum, (), false),
                                      (IB.iamax, IB.viamax, (Int, typeof(IB.IAMAX_FORM)), true),
                                      (IB.iamax, IB.viamax_search, (Int, typeof(IB.IAMAX_FORM)), false))
                W, U = typeof(IB.default_algorithm(f, zeros(T, 1))).parameters
                U = u1 ? 1 : U
                name = string(nameof(g))
                loops = inspect_code(g, (Val{W}, Val{U}, IB.UnitStride, Type{T}, Vector{T},
                                         Int, extra...); name, outdir=dir)
                @test main_loop_ok(loops, :vector_load, name, dir)
            end
            # The main loop of nrm2 is the loop of groups of medium lanes. The
            # loop that classifies every vector runs only for groups with a
            # small, large or not finite component, and is not checked: with
            # the 16 vector registers of AVX2 it keeps some values on the stack.
            # The group is inspected inlined into a caller, as in the kernel;
            # returned from a function of its own, its accumulators would be
            # stored to the return value in the loop.
            W, U = typeof(IB.default_algorithm(IB.nrm2, zeros(T, 1))).parameters
            for nonzero in (Val{false}, Val{true})
                loops = inspect_code(medium_group, (nonzero, Val{W}, Val{U}, Vector{T});
                                     name="nrm2", outdir=dir)
                # NEON allowances use the M1 measurements. They are inspection
                # thresholds, not measured spill counts for every AArch64 CPU;
                # other CPUs report counts (`recorded`).
                stack = Sys.ARCH === :aarch64 ?
                        (nonzero === Val{true} ? 5 : 3) : 0
                @test main_loop_ok(loops, :vector_fma, "nrm2", dir; stack)
            end
            alg_rot = IB.default_algorithm(IB.rot!, zeros(T, 1), zeros(T, 1))
            for s in (real(T)(0.5), T(0.5))
                loops = inspect_code(IB.rot_kernel!,
                                     (typeof(alg_rot), IB.UnitStride, real(T), typeof(s),
                                      Vector{T}, Vector{T}, Int);
                                     name="rot", outdir=dir)
                @test main_loop_ok(loops, :vector_fma, "rot", dir)
            end
            # The kernels without arithmetic: vector loads and stores only.
            # The defaults of copy! and fill! are Streaming, whose main loop
            # uses non-temporal stores; it calls the Vectorized kernel for
            # outputs that it does not stream.
            stream = IB.default_algorithm(IB.copy!, zeros(T, 1), zeros(T, 1))
            @test stream isa IB.Streaming
            alg = IB.loop_algorithm(stream)
            for (f, args) in ((IB.copy_kernel!, (Vector{T}, Vector{T})),
                              (IB.swap_kernel!, (Vector{T}, Vector{T})),
                              (IB.fill_kernel!, (T, Vector{T})))
                name = string(nameof(f))
                loops = inspect_code(f, (typeof(alg), IB.UnitStride, args..., Int); name,
                                     outdir=dir)
                @test main_loop_ok(loops, :vector_store, name, dir)
                f === IB.swap_kernel! && continue
                loops = inspect_code(f, (typeof(stream), IB.UnitStride, args..., Int); name,
                                     outdir=dir)
                @test main_loop_ok(loops, :stream_store, name, dir)
            end
            # gemv!: the blocks and the column form of 'N' and the groups of
            # 'T', inlined into the kernel, where the addresses are values;
            # the column form, chosen by the size at run time, through a
            # caller that makes the addresses, as the kernel does.
            alg_gemv = IB.default_algorithm(IB.gemv!, zeros(T, 1, 1), zeros(T, 1),
                                            zeros(T, 1))
            W, U = typeof(alg_gemv).parameters
            for α in (real(T)(0.5), T(0.5)), flag in (IB.NoTrans, IB.Trans)
                loops = inspect_code(IB.gemv_layout_kernel!,
                                     (typeof(alg_gemv), IB.UnitStride, IB.UnitStride,
                                      IB.UnitStride, flag, typeof(α),
                                      Matrix{T}, Vector{T}, typeof(α), Vector{T}, Int, Int,
                                      Nothing, Type{T}); name="gemv", outdir=dir)
                # The complex 'T' form with two columns per group keeps up to
                # 6 stack accesses with AVX2 code (m1_open_items_20261002).
                stack = T <: Complex && flag === IB.Trans ? 6 : 0
                @test main_loop_ok(loops, :vector_fma, "gemv", dir; stack)
                loops = inspect_code(column_form, (Val{W}, Val{U}, typeof(α), Matrix{T},
                                                   Vector{T}, Vector{T});
                                     name="gemv_columns", outdir=dir)
                @test main_loop_ok(loops, :vector_fma, "gemv_columns", dir)
            end
            # ger!: the loop over the rows of a group of columns and the loop
            # down one column, each through a caller that makes the addresses,
            # as the kernel does. In the kernel, the loop over groups of
            # columns shorter than a vector has more FMAs with 512-bit vectors
            # than the loop over rows. That loop is not checked: it runs the
            # narrower steps of each group, the last one scalar, and with
            # 512-bit vectors it reloads column addresses from the stack.
            alg_ger = IB.default_algorithm(IB.ger!, zeros(T, 1), zeros(T, 1),
                                           zeros(T, 1, 1))
            G = IB.ger_group(T)
            for α in (real(T)(0.5), T(0.5))
                loops = inspect_code(ger_group_rows,
                                     (typeof(alg_ger), typeof(α), NTuple{G,T}, Vector{T},
                                      Matrix{T}); name="ger", outdir=dir)
                @test main_loop_ok(loops, :vector_fma, "ger", dir)
                loops = inspect_code(ger_column,
                                     (typeof(alg_ger), typeof(α), T, Vector{T}, Matrix{T});
                                     name="ger_column", outdir=dir)
                @test main_loop_ok(loops, :vector_fma, "ger_column", dir)
            end
            # The register tile of the matrix product with 384 bytes of
            # accumulators, the register budget: R = 1 vector of 64 bytes of
            # elements by NR = 6 columns, for a complex type 32-byte vectors
            # of parts, with B by rows and by columns, and for a complex type
            # the plain form and the form with both conjugations and swapped
            # factors. Larger tiles need more than the 16 registers of AVX2
            # and are not checked.
            tile = IB.RegisterTile{64 ÷ sizeof(T),1,6,1}
            S = T <: Real ? T : IB.ScalarParts{real(T)}
            forms = T <: Real ? (IB.TileProduct{false,false,false},) :
                    (IB.TileProduct{false,false,false}, IB.TileProduct{true,true,true})
            for B in (IB.RowPanel{T,1}, IB.ColumnPanel{T}), form in forms
                loops = inspect_code(IB.gemm_tile!,
                                     (tile, form, Int, S, IB.ColumnPanel{T}, B, S,
                                      IB.ColumnPanel{T}); name="gemm_tile", outdir=dir)
                @test main_loop_ok(loops, :vector_fma, "gemm_tile", dir)
            end
            # The complex tile of the packed driver: A packed with separate
            # parts, B packed by rows, the plain form.
            if T <: Complex
                loops = inspect_code(IB.gemm_tile!,
                                     (tile, forms[1], Int, S, IB.SplitPanel{real(T)},
                                      IB.RowPanel{T,1}, S, IB.ColumnPanel{T});
                                     name="gemm_tile_split", outdir=dir)
                @test main_loop_ok(loops, :vector_fma, "gemm_tile_split", dir)
            end
            # axpby! has its own default width.
            alg_axpby = IB.default_algorithm(IB.axpby!, zeros(T, 1), zeros(T, 1))
            for α in (real(T)(0.5), T(0.5))
                loops = inspect_code(IB.scal_kernel!,
                                     (typeof(alg), IB.UnitStride, typeof(α), Vector{T},
                                      Int); name="scal", outdir=dir)
                @test main_loop_ok(loops, :vector_store, "scal", dir)
                for β in (real(T)(0.5), T(0.5))
                    loops = inspect_code(IB.axpby_kernel!,
                                         (typeof(alg_axpby), IB.UnitStride, typeof(α),
                                          Vector{T}, typeof(β), Vector{T}, Int);
                                         name="axpby", outdir=dir)
                    @test main_loop_ok(loops, :vector_fma, "axpby", dir)
                end
            end
        end
    end
end

@testitem "Codegen: tiles, packers and triangular kernels" tags = [:codegen, :other] begin
    include(joinpath(@__DIR__, "..", "dev", "asm.jl"))
    const IB = InnerBLAS
    # Check vector arithmetic/stores and bound stack traffic in each main
    # loop. The allowances are compiler/target baselines, not register-budget
    # guarantees: register transposes, row addresses and complex shuffles can
    # spill. The allowances were measured on skylake-avx512; other CPUs,
    # including other x86 CPUs, report counts without borrowing its limits.
    # Listing provenance and timings are in bench/results/prose_harness_notes.md.
    allowances = Dict((:x86_64, Float32, "trsm_tile_transposed") => 13,
                      (:x86_64, Float32, "trsv_tile_T") => 13,
                      (:x86_64, Float32, "trsv_tile_C") => 13,
                      (:x86_64, Float64, "trsm_tile_transposed") => 3,
                      (:x86_64, Float64, "trsv_tile_T") => 4,
                      (:x86_64, Float64, "trsv_tile_C") => 4,
                      (:x86_64, ComplexF32, "gemm_tile_rows") => 2,
                      (:x86_64, ComplexF32, "trsm_tile_transposed") => 35,
                      (:x86_64, ComplexF32, "trsv_tile_T") => 125,
                      (:x86_64, ComplexF32, "trsv_tile_C") => 125,
                      (:x86_64, ComplexF32, "pack_b_vectors_N") => 36,
                      (:x86_64, ComplexF32, "pack_a_split_vectors_T") => 46,
                      (:x86_64, ComplexF32, "pack_a_split_vectors_C") => 16,
                      (:x86_64, ComplexF64, "trsm_tile_transposed") => 1,
                      (:x86_64, ComplexF64, "trsv_tile_T") => 5,
                      (:x86_64, ComplexF64, "trsv_tile_C") => 5)
    recorded = Sys.CPU_NAME == "skylake-avx512"
    mktempdir() do dir
        for T in (Float32, Float64, ComplexF32, ComplexF64),
            (name, f, args, key) in tile_cases(T)

            loops = inspect_code(f, args; name, outdir=dir)
            @test !isempty(loops)
            isempty(loops) && continue
            main = argmax(l -> getproperty(l, key), loops)
            stack = get(allowances, (Sys.ARCH, T, name), 0)
            ok = getproperty(main, key) > 0 && main.scalar_fp == 0 &&
                 (!recorded || main.stack <= stack)
            if !ok || !recorded
                println("$name $T on $(Sys.CPU_NAME): $main")
            end
            if !ok
                listing = split(read(joinpath(dir, "$name.s"), String), '\n')
                println(join(listing[main.lines], '\n'))
            end
            @test ok
            # The TRSM tiles inline their helpers: Julia can compile a
            # closure, such as the complex division of `divide_parts`, as a
            # function of its own, which the tile then calls once per vector.
            if startswith(name, "trsm_tile")
                listing = split(read(joinpath(dir, "$name.s"), String), '\n')
                # A short tile can call the specialization with one fewer
                # row vector before entering its arithmetic loops.
                calls = String[]
                for (i, line) in pairs(listing)
                    occursin(r"^\s+(callq?|bl|blr)\b", line) || continue
                    if occursin(string("_", nameof(f), "_"), line) &&
                       all(loop -> i ∉ loop.lines, loops)
                        continue
                    end
                    push!(calls, line)
                end
                isempty(calls) || println("$name $T on $(Sys.CPU_NAME): ", join(calls, '\n'))
                @test isempty(calls)
            end
        end
    end
end

@testitem "Codegen: strided reductions avoid gathers" tags = [:codegen, :other] begin
    using InteractiveUtils
    const IB = InnerBLAS
    # The strided reductions load their lanes one at a time: no gather
    # instruction, whose index computation made them slower on x86.
    for (f, args) in ((IB.vdot, (Val{8}, Val{4}, IB.NonUnitStride, IB.Trans, Type{Float64},
                                 IB.Strided{Float64}, IB.Strided{Float64}, Int)),
                      (IB.vnrm2, (Val{8}, Val{1}, IB.NonUnitStride, Type{Float64},
                                  IB.Strided{Float64}, Int, Val{false})),
                      (IB.vasum, (Val{8}, Val{1}, IB.NonUnitStride, Type{ComplexF64},
                                  IB.Strided{ComplexF64}, Int)))
        code = sprint(io -> code_native(io, f, args; debuginfo=:none))
        @test !occursin("gather", code)
    end
end

@testitem "Codegen: primitive loops vectorize" tags = [:codegen, :other] setup = [SIMDCases] begin
    include(joinpath(@__DIR__, "..", "dev", "asm.jl"))
    for (T, W) in ((Float64, 2), (Float64, 4), (Float64, 8), (Float32, 16))
        mktempdir() do dir
            for (f, args) in ((primitive_dot, (Val{W}, Vector{T}, Vector{T})),
                              (primitive_dotc,
                               (Val{W}, Vector{Complex{T}}, Vector{Complex{T}})))
                loops = inspect_code(f, args; name="loop", outdir=dir)
                @test !isempty(loops)
                # The innermost loop does its arithmetic in vector FMAs only
                # and keeps its values in registers.
                @test all(l -> l.vector_fma > 0 && l.scalar_fp == 0 && l.stack == 0, loops)
            end
        end
    end
end

@testitem "Codegen: tall Float64 update keeps its sums in registers" tags = [:codegen, :products] begin
    const IB = InnerBLAS
    include(joinpath(@__DIR__, "..", "dev", "asm.jl"))
    if Sys.ARCH === :aarch64
        P = IB.ColumnPanel{Float64}
        args = (P, IB.RowPanel{Float64,1}, P, Int, Int, Int, P)
        mktempdir() do dir
            loops = inspect_code(IB.gemm_tall_update!, args; name="tall_update", outdir=dir)
            # An out-of-line tuple closure moves the sums to the stack at
            # every step. Each 10×4 tile needs 20 two-lane vector FMAs.
            @test any(l -> l.vector_fma >= 20 && l.stack == 0, loops)
        end
    end
end
