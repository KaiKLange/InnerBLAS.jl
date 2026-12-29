@testitem "measurement source fingerprints" tags = [:other] begin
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

@testitem "assembly instruction counts" tags = [:other] begin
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
    @test counts.integer_fma == 0
    @test counts.half_convert == 0

    # Integer multiply-adds and half-precision conversions: a conversion
    # between single and double precision is not one.
    x86_int = ["\tvpmulld (%rdi), %zmm1, %zmm2", "\tvpmaddwd %zmm0, %zmm1, %zmm2",
               "\tvpdpwssd %zmm0, %zmm1, %zmm2", "\tvpaddd %zmm0, %zmm1, %zmm2",
               "\tvcvtph2ps (%rdi), %zmm0", "\tvcvtps2ph \$4, %zmm0, (%rsi)",
               "\tvcvtps2pd %ymm0, %zmm1"]
    counts = summarize(x86_int, eachindex(x86_int))
    @test counts.integer_fma == 3
    @test counts.half_convert == 2
    @test counts.vector_fma == 0
    arm_int = ["\tmla v0.4s, v1.4s, v2.4s", "\tfmla v0.4s, v1.4s, v2.4s",
               "\tsmlal2 v0.4s, v1.8h, v2.8h", "\tsdot v0.4s, v1.16b, v2.16b",
               "\tmul v0.4s, v1.4s, v2.4s", "\tfmul v0.4s, v1.4s, v2.4s", "\tmla.4s v0, v1, v2",
               "\tfcvtl v0.4s, v1.4h", "\tfcvtl2 v0.4s, v1.8h", "\tfcvtn v0.4h, v1.4s",
               "\tfcvtl v0.2d, v1.2s", "\tfcvtl.4s v0, v1", "\tfcvtn.2s v0, v1",
               "\tfcvt h0, s1", "\tfcvt d0, s1"]
    counts = summarize(arm_int, eachindex(arm_int))
    @test counts.integer_fma == 5
    @test counts.half_convert == 5
    @test counts.vector_fma == 1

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
    # for every public kernel except the scalar rotg, the queries and the
    # packing of reusable operands, whose loops are the packers of the
    # internal listings, and the batches, which run the kernels of the single
    # calls, and the congruences and weighted products, which run the kernels
    # of symm!, gemm! and gemmt!. A workspace query under the name of another
    # kernel of its family is the function of the family's query.
    public_kernels = filter(n -> n !== :rotg && getfield(InnerBLAS, n) isa Function &&
                                 nameof(getfield(InnerBLAS, n)) === n &&
                                 !(n in (:default_algorithm, :default_width,
                                         :narrow_width, :rounding_depth,
                                         :underflow_weight, :storage_roundings,
                                         :gemv_workspace_size, :gemv_batch_workspace_size,
                                         :gemm_workspace_size, :gemm_profile,
                                         :task_workspace,
                                         :measure_gemm_profile, :measure_structured_profile,
                                         :syrk_workspace_size, :trsm_workspace_size,
                                         :trmm_workspace_size, :trsv_workspace_size,
                                         :gemmt_workspace_size,
                                         :symv_workspace_size, :syr_workspace_size,
                                         :potrf_workspace_size,
                                         :getrf_workspace_size, :geqrf_workspace_size,
                                         :trtri_workspace_size, :potri_workspace_size,
                                         :potrs_workspace_size, :getrs_workspace_size,
                                         :vectorized_geqrf, :blocked_geqrf, :symm_workspace_size,
                                         :tuned_profile, :check_environment, :gemm_tiles,
                                         :trsm_left_tile, :gemm_row_block_bytes,
                                         :gemm_thresholds, :trsm_thresholds, :packed_blocks,
                                         :triangle_orders, :pack_b,
                                         :packed_b_size, :pack_triangle,
                                         :packed_triangle_size, :ger_batch!, :gerc_batch!,
                                         :trsv_batch!, :gemv_batch!, :nrm2_batch!,
                                         :sycong!, :hecong!, :congruence!,
                                         :sycong_workspace_size,
                                         :gemmw!, :syrkw!, :herkw!, :gemmw_workspace_size,
                                         :syrkw_workspace_size, :pocong!,
                                         :pocong_workspace_size, :sy2cong!, :he2cong!,
                                         :sy2cong_workspace_size, :gemm3!,
                                         :gemm3_order, :gemm3_workspace_size, :sygst!,
                                         :hegst!, :hegst_workspace_size, :gemm_pullback_a!,
                                         :gemm_pullback_b!, :gemm_pullback_workspace_size,
                                         :trsm_pullback!, :trsm_pullback_workspace_size,
                                         :symm_pullback_a!, :hemm_pullback_a!,
                                         :symm_pullback_b!, :hemm_pullback_b!,
                                         :symm_pullback_workspace_size, :syrk_pullback!,
                                         :herk_pullback!, :syrk_pullback_workspace_size,
                                         :trmm_pullback!, :trmm_pullback_workspace_size,
                                         :potrf_pullback!, :potrf_pullback_workspace_size,
                                         :potrs_pullback!, :potrs_pullback_workspace_size,
                                         :getrf_pullback!, :getrf_pullback_workspace_size,
                                         :getrs_pullback!, :getrs_pullback_workspace_size,
                                         :trtri_pullback!, :trtri_pullback_workspace_size,
                                         :potri_pullback!, :potri_pullback_workspace_size,
                                         :geqrf_pullback!,
                                         :geqrf_pullback_workspace_size)),
                            names(InnerBLAS))
    @test Set(KERNELS) == Set(string.(public_kernels))
    # A `Type{T}` argument, the compute type of a loop, is a singleton type
    # with one instance, which `isconcretetype` does not count as concrete.
    concrete(t) = isconcretetype(t) || (t isa DataType && t <: Type &&
                                        isconcretetype(first(t.parameters)))
    for kernel in KERNELS, T in (Float32, ComplexF64)
        f, argtypes = kernel_code(kernel, T)
        @test hasmethod(f, Tuple{argtypes...})
        @test all(concrete, argtypes)
        streamed = streaming_code(kernel, T)
        @test (streamed === nothing) == !(kernel in ("copy!", "fill!"))
        streamed === nothing || @test hasmethod(streamed[1], Tuple{streamed[2]...})
    end
    # The internal register tile of the matrix product, for real types.
    for kernel in INTERNAL_KERNELS, T in (Float32, ComplexF64)
        f, argtypes = kernel_code(kernel, T)
        @test hasmethod(f, Tuple{argtypes...})
        @test all(concrete, argtypes)
    end
    # The tiles, packers and triangular kernels of the codegen checks.
    for T in (Float32, ComplexF64), (name, f, argtypes, key) in tile_cases(T)
        @test hasmethod(f, Tuple{argtypes...})
        @test all(concrete, argtypes)
        @test key in (:vector_fma, :vector_store)
        @test startswith(name, r"pack_") == (key === :vector_store)
    end
    @test length(tile_cases(ComplexF64)) == length(tile_cases(Float64)) + 1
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

    # The normalizer removes the session's serial numbers and addresses and
    # keeps the block labels and the SSA names.
    listing = """
    \t.globl\tjulia_vdot_3972                 # -- Begin function julia_vdot_3972
    julia_vdot_3972:                        # @julia_vdot_3972
    "_julia_copy_kernel!_939883":          ; @"julia_copy_kernel!_939883"
    \tadrp\tx0, _jfptr_vdot_5482@GOTPAGE
    \tbl\t_j_realigned_dot_3977
    \tmovabsq\t\$j_realigned_dot_3977, %rax
    \tmovabsq\t\$"j_#gemm_tile_store!##0_3662", %r14
    \t.size\t"julia_gemm_tile!_3612", .Lfunc_end0-"julia_gemm_tile!_3612"
    \t.type\t".L+Core.Float64#3974",@object  # @"+Core.Float64#3974"
    \t.quad\t".L+Core.Float64#3974.jit"
    .set ".L+Core.Float64#3974.jit", 125766764167008
    define void @"julia_gemm_tile!_3463"(i64 signext %"kc::Int64")
      %"b::ColumnPanel.unbox104" = load ptr, ptr %"b::ColumnPanel", align 8
      %"new::#gemm_tile_store!##0#gemm_tile_store!##1142" = call @"j_#gemm_tile_store!##0_3515"
    .LBB0_21:
    \tjne\t.LBB0_21
    """
    expected = """
    \t.globl\tjulia_vdot # -- Begin function julia_vdot
    julia_vdot: # @julia_vdot
    "_julia_copy_kernel!": ; @"julia_copy_kernel!"
    \tadrp\tx0, _jfptr_vdot@GOTPAGE
    \tbl\t_j_realigned_dot
    \tmovabsq\t\$j_realigned_dot, %rax
    \tmovabsq\t\$"j_#gemm_tile_store!##", %r14
    \t.size\t"julia_gemm_tile!", .Lfunc_end0-"julia_gemm_tile!"
    \t.type\t".L+Core.Float64",@object # @"+Core.Float64"
    \t.quad\t".L+Core.Float64.jit"
    .set ".L+Core.Float64.jit", <address>
    define void @"julia_gemm_tile!"(i64 signext %"kc::Int64")
      %"b::ColumnPanel.unbox104" = load ptr, ptr %"b::ColumnPanel", align 8
      %"new::#gemm_tile_store!###gemm_tile_store!##" = call @"j_#gemm_tile_store!##"
    .LBB0_21:
    \tjne\t.LBB0_21
    """
    @test normalize_listing(listing) == expected
    @test normalize_listing(expected) == expected

    # The command line takes an output directory and the normalizer, and the
    # streaming variant of copy! is a second listing.
    mktempdir() do outdir
        loops = redirect_stdout(devnull) do
            main(["--outdir=$outdir", "--normalize", "copy!", "Float32"])
        end
        @test !isempty(loops)
        @test isfile(joinpath(outdir, "copy!_Float32.s"))
        @test isfile(joinpath(outdir, "copy!_Float32_streaming.ll"))
        assembly = read(joinpath(outdir, "copy!_Float32.s"), String)
        @test !occursin(r"julia_copy_kernel!_\d", assembly)
        @test occursin("julia_copy_kernel!", assembly)
        @test_throws ErrorException main(["--width=3", "copy!", "Float32"])
        @test_throws ErrorException main(["copy!"])
    end
end

@testitem "output hashes" tags = [:other] begin
    using SHA
    include(joinpath(@__DIR__, "..", "dev", "hash_outputs.jl"))
    # Every NaN hashes as one value; other bits, including the sign of zero,
    # are kept.
    hash_of(x) = (ctx = SHA256_CTX(); feed!(ctx, x); bytes2hex(digest!(ctx)))
    nan1 = reinterpret(Float64, 0x7ff8000000000001)
    nan2 = reinterpret(Float64, 0xfff8000000000002)
    @test hash_of([nan1, 1.0]) == hash_of([nan2, 1.0])
    @test hash_of([ComplexF32(nan1, 0)]) == hash_of([ComplexF32(nan2, 0)])
    @test hash_of([0.0]) != hash_of([-0.0])
    # Check every BFloat16 encoding against scalar classification in Float32.
    words = collect(typemin(UInt16):typemax(UInt16))
    values = reinterpret(Core.BFloat16, words)
    expected = copy(words)
    for i in eachindex(values)
        if isnan(Float32(values[i]))
            expected[i] = reinterpret(UInt16, Core.BFloat16(NaN))
        end
    end
    @test hash_of(reshape(values, 256, 256)) == bytes2hex(sha256(reinterpret(UInt8, expected)))
    @test words == collect(typemin(UInt16):typemax(UInt16))
    @test hash_of([1.0f0]) != hash_of([1.0])
    @test hash_of((1, 2.0)) == hash_of((1, 2.0))
    @test hash_of(3) == hash_of([3])
    # A case that raises is recorded with its exception.
    @test startswith(case_hash((x,) -> error("no"), (1,)), "error:ErrorException:no")
    # A selection of cases runs, and two runs give the same lines.
    mktempdir() do dir
        patterns = ["^rotg_", "^dot_Float64_default_finite_contiguous_n7\$",
                    "^gemm!_ComplexF32_packed_TC_ac_b0_finite_contiguous_m5_"]
        first = joinpath(dir, "first.tsv")
        second = joinpath(dir, "second.tsv")
        redirect_stderr(devnull) do
            main([first, patterns...])
            main([second, patterns...])
        end
        lines = readlines(first)
        @test lines == readlines(second)
        @test length(lines) == 16 + 1 + 1 + 1
        @test all(l -> occursin(r"^\S+\t[0-9a-f]{64}$", l), lines[1:(end - 1)])
        @test !any(l -> occursin("error:", l), lines)
        aggregate = bytes2hex(sha256(join(lines[1:(end - 1)] .* "\n")))
        @test lines[end] == "all\t$aggregate\t18 cases"
        @test_throws ErrorException main([first, patterns...]; source=(; commit="example"))
        @test readlines(first) == lines
        if Sys.which("git") !== nothing && ispath(joinpath(@__DIR__, "..", ".git"))
            source = DigestSource.git_state()
            io = IOBuffer()
            redirect_stderr(devnull) do
                write_digest(io, cases[1:1], source)
            end
            stale = merge(source, (; commit="different source"))
            @test_throws ErrorException write_digest(IOBuffer(), cases[1:1], stale)
            row, footer = split(chomp(String(take!(io))), '\n')
            tree = source.dirty ? source.diff_hash : "clean"
            @test split(footer, '\t') == ["all", bytes2hex(sha256(row * "\n")),
                                           source.commit, tree, "1 cases"]
        end
        # The cases of a profile of another register file, of the large
        # orders and of the half storage types run without errors.
        extra = joinpath(dir, "extra.tsv")
        redirect_stderr(devnull) do
            main([extra, "^gemm!_Float64_avx2_packed_NN_ar_br_finite_contiguous_m33_",
                  "^axpy!_BFloat16_w32ref_t_ar_finite_contiguous_n(7|33)\$",
                  "^gemv!_Float16_w32vec_t_N_ar_br_finite_contiguous_contiguous_m33_",
                  "^gemm!_Float32_packed_NN_ar_br_finite_contiguous_m300_"])
        end
        lines = readlines(extra)
        @test length(lines) == 5 + 1
        @test !any(l -> occursin("error:", l), lines)
        # The hash of the outputs changes with the output.
        @test hash_of(run_rotg(1.0, 2.0)) != hash_of(run_rotg(2.0, 1.0))
    end
    # The coverage check rejects a grid in which one kernel and element type
    # lacks an input kind or a layout.
    empty!(cases)
    level3_cases!()
    @test check_coverage() === nothing
    filter!(c -> !(startswith(c[1], "herk!_ComplexF32_") && occursin("_nan_", c[1])), cases)
    @test_throws ErrorException check_coverage()
    empty!(cases)
end

# Links between the Markdown documents of the repository that Documenter does
# not check, and the index of the measurement reports.
@testitem "documentation: local links and the report index" tags = [:other] begin
    root = normpath(joinpath(@__DIR__, ".."))
    function local_links(file)
        # Brackets inside fenced code are code.
        text = replace(read(file, String), r"```.*?```"s => "")
        links = String[]
        for m in eachmatch(r"\]\(([^)\s]+)\)", text)
            target = first(split(m[1], '#'))
            (isempty(target) || startswith(target, r"https?:|mailto:|@")) && continue
            push!(links, target)
        end
        return links
    end
    files = [joinpath(root, "README.md"), joinpath(root, "CLAUDE.md"),
             joinpath(root, "NEWS.md"),
             joinpath(root, "bench", "README.md"),
             joinpath(root, "bench", "results", "README.md"),
             joinpath(root, "doc", "design.md"),
             joinpath(root, "doc", "implementation_plan.md")]
    for (dir, _, names) in walkdir(joinpath(root, "doc", "src")), name in names
        endswith(name, ".md") && push!(files, joinpath(dir, name))
    end
    for file in files
        broken = filter(t -> !ispath(normpath(joinpath(dirname(file), t))), local_links(file))
        @test isempty(broken) || (println(relpath(file, root), ": ", broken); false)
    end
    # The reports of the records: their local links resolve to files that
    # `main` holds, so none of them names a data file, which is on the
    # branch `records`; a link to that branch names a path under
    # bench/results, which the branch holds where the repository has it.
    results = joinpath(root, "bench", "results")
    data = r"\.(gz|csv|json|tsv|txt|log|s|route)$"
    patterns = filter(l -> !isempty(l) && !startswith(l, '#'),
                      strip.(readlines(joinpath(results, ".gitignore"))))
    @test !isempty(patterns) && all(p -> occursin(data, replace(p, "*" => "x")), patterns)
    address = "https://github.com/KaiKLange/InnerBLAS.jl/"
    held = try
        refs = ("refs/heads/records", "refs/remotes/origin/records")
        i = findfirst(r -> success(pipeline(`git -C $root rev-parse -q --verify $r`;
                                            stdout=devnull, stderr=devnull)), refs)
        i === nothing ? nothing :
        Set(readlines(`git -C $root ls-tree -r --name-only $(refs[i])`))
    catch
        nothing
    end
    # The branch also holds the built theory, to which the README links.
    function records_links(file)
        text = replace(read(file, String), r"```.*?```"s => "")
        paths = String[]
        for m in eachmatch(r"\]\((https?:[^)\s]+)\)", text)
            startswith(m[1], address * "blob/records/") ||
                startswith(m[1], address * "tree/records/") || continue
            push!(paths, first(split(replace(m[1], r"^.*?/records/" => ""), '#')))
        end
        return paths
    end
    on_branch(path) = held === nothing || path in held || any(startswith(path * "/"), held)
    for (dir, _, names) in walkdir(results), name in names
        endswith(name, ".md") || continue
        file = joinpath(dir, name)
        broken = filter(local_links(file)) do t
            return occursin(data, t) || !ispath(normpath(joinpath(dirname(file), t)))
        end
        @test isempty(broken) || (println(relpath(file, root), ": ", broken); false)
        for path in records_links(file)
            @test startswith(path, "bench/results/")
            @test on_branch(path) || (println(relpath(file, root), ": ", path); false)
        end
    end
    @test "doc/theory/theory.pdf" in records_links(joinpath(root, "README.md"))
    for file in files, path in records_links(file)
        @test path == "doc/theory/theory.pdf" || startswith(path, "bench/results/")
        @test on_branch(path) || (println(relpath(file, root), ": ", path); false)
    end
    # Every report directory is listed in the index of the reports.
    index = read(joinpath(results, "README.md"), String)
    for name in readdir(results)
        isfile(joinpath(results, name, "README.md")) || continue
        @test occursin("($name/README.md)", index)
    end
end
