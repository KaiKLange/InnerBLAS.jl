@testitem "measurement source fingerprints" begin
    include(joinpath(@__DIR__, "..", "bench", "common.jl"))
    if Sys.which("git") === nothing
        @test_skip false # Fingerprint fixtures require the optional git executable.
    else
        mktempdir() do root
            git(args...) = run(pipeline(`git -C $root $args`; stdout=devnull))
            git("init", "-q")
            write(joinpath(root, "tracked.bin"), UInt8[0, 1, 2])
            write(joinpath(root, ".gitignore"), "ignored.jl\n")
            git("add", ".")
            hooks = mkpath(joinpath(root, ".git", "disabled-hooks"))
            git("-c", "user.name=InnerBLAS tests", "-c", "user.email=tests@example.invalid",
                "-c", "commit.gpgsign=false", "-c", "core.hooksPath=$hooks",
                "commit", "-qm", "Test fixture")
            clean = git_state(root)
            @test !clean.dirty && isempty(clean.diff_hash)

            path = joinpath(root, Sys.iswindows() ? "new kernel.jl" : "new kernel\n.jl")
            write(path, "kernel() = 1\n")
            first = git_state(root)
            @test first.dirty && !isempty(first.diff_hash)
            @test first.commit == clean.commit
            @test git_state(root) == first
            write(path, "kernel() = 2\n")
            second = git_state(root)
            @test second.diff_hash != first.diff_hash
            renamed = joinpath(root, "renamed.jl")
            mv(path, renamed)
            @test git_state(root).diff_hash != second.diff_hash
            rm(renamed)
            @test git_state(root) == clean

            if Sys.iswindows()
                @test_skip false # Symlink creation can require Windows privileges.
            else
                link = joinpath(root, "link.jl")
                symlink("tracked.bin", link)
                linked = git_state(root)
                rm(link)
                symlink("missing.jl", link)
                dangling = git_state(root)
                @test dangling.diff_hash != linked.diff_hash
                rm(link)
                write(link, "missing.jl")
                @test git_state(root).diff_hash != dangling.diff_hash
                rm(link)
                @test git_state(root) == clean
            end

            write(joinpath(root, "ignored.jl"), "ignored() = 1\n")
            @test git_state(root) == clean
            # Generated records do not change the fingerprint; a source file next
            # to them in another directory does.
            mkpath(joinpath(root, "doc", "measurements"))
            write(joinpath(root, "doc", "measurements", "level1_x.toml"), "suite = 1\n")
            @test git_state(root) == clean
            write(joinpath(root, "doc", "notes.md"), "notes\n")
            @test git_state(root).dirty
            rm(joinpath(root, "doc", "notes.md"))
            @test git_state(root; exclude=()).dirty
            write(joinpath(root, "tracked.bin"), UInt8[0, 3, 4])
            binary = git_state(root)
            @test binary.dirty && !isempty(binary.diff_hash)
            write(joinpath(root, "tracked.bin"), UInt8[0, 5, 6])
            @test git_state(root).diff_hash != binary.diff_hash
        end
    end
end

@testitem "assembly instruction counts" begin
    include(joinpath(@__DIR__, "..", "dev", "asm.jl"))
    # Loads: a move from memory, and the memory source operand of an
    # arithmetic instruction; stores include the integer moves of AVX-512.
    x86 = [
        "\tvmovupd (%rdi), %ymm0",
        "\tvandpd -160(%rdx,%rcx,8), %ymm6, %ymm8",
        "\tvfmadd231pd 32(%rdx), %ymm3, %ymm4",
        "\tvmovupd %ymm0, 32(%rsi)",
        "\tvmovdqu64 %zmm0, -128(%rsi)",
        "\tvmovsd 8(%rsp), %xmm0",
        "\tvaddpd %ymm4, %ymm8, %ymm4",
        "\tvmovntps %zmm0, -128(%rsi,%r8,8)",
        "\tvmovntdq %zmm2, 64(%r8)",
        "\tvfmadd231pd -8(%r10,%r14,8){1to8}, %zmm8, %zmm7",
        "\tvbroadcastsd 8(%rax), %zmm1",
        "\tvmovddup (%rax), %xmm0",
    ]
    counts = summarize(x86, eachindex(x86))
    @test counts.vector_load == 6
    @test counts.vector_store == 2
    @test counts.stream_store == 2
    @test counts.vector_fma == 2
    @test counts.stack == 1

    arm = ["\tldr q0, [x0]", "\tstr q0, [x1]", "\tldr d0, [sp, #8]",
           "\tstnp q0, q1, [x1, #32]", "\tldur q1, [x0, #-16]",
           "\tld1r { v0.2d }, [x8]", "\tstur q0, [x1, #-16]"]
    counts = summarize(arm, eachindex(arm))
    @test counts.vector_load == 3
    @test counts.vector_store == 2
    @test counts.stream_store == 1
    @test counts.stack == 1

    # Loops come from LLVM's comments: a return block placed before the loop,
    # to which the loop exits with a branch, is not a loop.
    listing = [".LBB0_2:                                # %ret",
               "\tvaddsd\t%xmm1, %xmm0, %xmm0",
               "\tretq",
               ".LBB0_3:                                # %loop",
               "        # =>This Inner Loop Header: Depth=1",
               "\tvfmadd231pd\t(%rdi,%rax,8), %zmm1, %zmm0",
               "\tcmpq\t%rcx, %rax",
               "\tjge\t.LBB0_2",
               "# %bb.4:        #   in Loop: Header=BB0_3 Depth=1",
               "\taddq\t\$8, %rax",
               "\tjmp\t.LBB0_3",
               ".LBB0_5:",
               "\tretq"]
    @test innermost_loops(listing) == [4:11]
    # Apple's listings introduce the comment of an anonymous block with `;`:
    # the exit block after the loop is not part of it.
    apple = ["LBB0_3:                                 ; =>This Inner Loop Header: Depth=1",
             "\tfmla.2d\tv0, v1, v2",
             "\tsubs\tx8, x8, #1",
             "\tb.ne\tLBB0_3",
             "; %bb.4:",
             "\tmov\tx9, x10",
             "LBB0_5:",
             "\tret"]
    @test innermost_loops(apple) == [1:4]
    @test length(innermost_loops(filter(l -> !occursin("Loop", l), listing))) == 2

    # The command line inspects the function that holds each kernel's loops,
    # for every public kernel except the scalar rotg.
    public_kernels = filter(n -> n !== :rotg && getfield(InnerBLAS, n) isa Function &&
                                 !(n in (:default_algorithm, :default_width,
                                         :narrow_width, :rounding_depth,
                                         :underflow_weight, :gemv_workspace_size,
                                         :gemm_workspace_size, :gemm_profile,
                                         :measure_gemm_profile,
                                         :syrk_workspace_size, :trsm_workspace_size,
                                         :tuned_profile)),
                            names(InnerBLAS))
    @test Set(KERNELS) == Set(string.(public_kernels))
    for kernel in KERNELS, T in (Float32, ComplexF64)
        f, argtypes = kernel_code(kernel, T)
        @test hasmethod(f, Tuple{argtypes...})
        @test all(isconcretetype, argtypes)
        streamed = streaming_code(kernel, T)
        @test (streamed === nothing) == !(kernel in ("copy!", "fill!"))
        streamed === nothing || @test hasmethod(streamed[1], Tuple{streamed[2]...})
    end
    # The internal register tile of the matrix product, for real types.
    for kernel in INTERNAL_KERNELS, T in (Float32, ComplexF64)
        f, argtypes = kernel_code(kernel, T)
        @test hasmethod(f, Tuple{argtypes...})
        @test all(isconcretetype, argtypes)
    end
    # copy! and fill! of every length below the streaming threshold run the
    # Vectorized loop, which kernel_code returns.
    @test kernel_code("copy!", Float64)[2][1] <: InnerBLAS.Vectorized
    @test streaming_code("copy!", Float64)[2][1] <: InnerBLAS.Streaming

    mktempdir() do outdir
        f, argtypes = kernel_code("dotc", Float64)
        @test !isempty(inspect_code(f, argtypes; name="dotc", outdir))
        inspect_code(x -> x + 1.0, (Float64,); name="scalar", outdir)
        @test isfile(joinpath(outdir, "scalar.ll"))
        assembly = read(joinpath(outdir, "scalar.s"), String)
        @test !isempty(assembly)
        if Sys.ARCH in (:x86_64, :i686)
            @test occursin("%xmm", assembly)
            @test !occursin(".intel_syntax", assembly)
        end
    end
end
