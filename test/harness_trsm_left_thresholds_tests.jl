@testsetup module TrsmLeftThresholdsHarness
include(joinpath(@__DIR__, "..", "bench", "trsm_left_thresholds.jl"))
end

@testitem "harness: left trsm! threshold sweep forces the drivers and scores the table" tags = [:other] setup = [TrsmLeftThresholdsHarness] begin
    const H = TrsmLeftThresholdsHarness
    const IB = InnerBLAS
    d = IB.gemm_profile(Float64, :default).trsm.left
    # The forced algorithms differ from the profile in the thresholds of
    # trsm! only, and decide every shape alike.
    for (t, packs) in ((H.NEVER, false), (H.ALWAYS, true))
        f = H.with_trsm(d, t)
        @test f.unpacked === d.unpacked && f.packed === d.packed
        @test f.a_columns === d.a_columns && f.strides === d.strides
        @test f.trsm === f.trsm_transposed === IB.TrsmThreshold(t)
        for (m, n) in ((64, 8), (384, 64), (2048, 8)), transposed in (false, true)
            @test IB.trsm_packs(f, Float64, true, transposed, m, n, 8 * (m + 8), true) == packs
        end
    end
    @test H.left_row_form(IB.gemm_profile(Float32, :default).trsm.left, Float32, 'N', 64, 32)
    @test !H.left_row_form(IB.gemm_profile(Float32, :default).trsm.left, Float32, 'N', 64, 8)
    @test !H.left_row_form(d, Float64, 'T', 64, 32)
    wide = IB.gemm_profile(Float64, :avx512).trsm.left
    @test H.left_row_form(wide, Float64, 'T', 96, 32) == (Sys.ARCH === :x86_64)
    @test !H.left_row_form(wide, Float64, 'N', 64, 32) && !H.left_row_form(wide, Float64, 'T', 95, 32)
    P0, P = reshape(collect(1.0:12.0), 4, 3), zeros(4, 3)
    H.restore_columns!(P, P0, 3, 2)
    @test P[1:3, 1:2] == P0[1:3, 1:2] && all(iszero, P[4, :]) && all(iszero, P[:, 3])
    # The ratios are those of the times without the restoring copy; the
    # cases of the row form are left out.
    case(n, u, p, packs; rows=false) = H.LeftCase('N', 64, n, 72, u, p, 0.5, packs, rows)
    cases = [case(8, 1.5, 2.5, false), case(64, 2.5, 1.5, true), case(32, 1.5, 3.5, true),
             case(16, 9.0, 1.0, false; rows=true)]
    s = H.summarize(cases)
    @test (s.packed, s.unpacked) == (2, 1)
    @test s.packed_range == (0.5, 3.0) && s.unpacked_range == (2.0, 2.0)
    @test s.worst === cases[3] && H.loss(cases[3]) == 3.0
    @test H.loss(cases[1]) == 1.0 && H.loss(cases[2]) == 1.0
    @test H.summarize(H.LeftCase[]).worst === nothing
    mktempdir() do dir
        out = joinpath(dir, "left.tsv")
        timed = redirect_stdout(devnull) do
            H.trsm_left_thresholds_main(["Float64", "--quick", "--rounds=1", "--seconds=1e-5",
                                         "--out=$out"])
        end
        @test length(timed) == 8
        @test all(c -> c.unpacked > 0 && c.packed > 0 && !c.row_form, timed)
        @test [c.trans for c in timed] == [fill('N', 4); fill('T', 4)]
        lines = filter(l -> !startswith(l, '#'), readlines(out))
        @test length(lines) == 9 && startswith(lines[1], "trans\torder\tcolumns")
        # A replay reads the saved times and decides by the current table.
        replay(T, files) = redirect_stdout(devnull) do
            H.trsm_left_thresholds_main([T, "--from=$files"])
        end
        again = replay("Float64", "$out,$out")
        @test again == timed
        @test_throws ArgumentError replay("Float32", out)
        # The files of a replay have one host, Julia version and source.
        text = read(out, String)
        for key in ("host", "julia", "source")
            other = joinpath(dir, "other_$key.tsv")
            changed = replace(text, Regex("^# $key = .*\$", "m") => "# $key = another")
            @test changed != text
            write(other, changed)
            @test_throws ArgumentError replay("Float64", "$out,$other")
            @test replay("Float64", other) == timed
            joined = joinpath(dir, "joined.tsv")
            write(joined, text * changed)
            @test_throws ArgumentError replay("Float64", joined)
        end
        for bad in (text * lines[1], replace(text, lines[1] => "transposed"))
            write(joinpath(dir, "header.tsv"), bad)
            @test_throws ArgumentError replay("Float64", joinpath(dir, "header.tsv"))
        end
        write(joinpath(dir, "bare.tsv"), replace(text, r"^# source = .*\n"m => ""))
        @test_throws ArgumentError replay("Float64", joinpath(dir, "bare.tsv"))
        # The output of a replay keeps the source of the measurements and
        # adds that of the table, and replays as the measurements do.
        scored = joinpath(dir, "scored.tsv")
        redirect_stdout(devnull) do
            H.trsm_left_thresholds_main(["Float64", "--from=$(joinpath(dir, "other_source.tsv"))",
                                         "--out=$scored"])
        end
        head = filter(l -> startswith(l, "# "), readlines(scored))
        @test "# source = another" in head
        @test "# table_source = $(H.fit_source())" in head
        @test count(startswith("# replay_host = "), head) == 1
        @test replay("Float64", scored) == timed
        @test_throws ArgumentError replay("Float64", "$out,$scored")
        # A row with a flag of another type, a dimension that is not
        # positive or a leading dimension below the order is rejected.
        row = findfirst(l -> startswith(l, "N\t64\t8\t72\t"), split(text, '\n'))
        @test row !== nothing
        for (old, new) in ("N\t64\t8\t72" => "C\t64\t8\t72", "N\t64\t8\t72" => "n\t64\t8\t72",
                           "N\t64\t8\t72" => "N\t0\t8\t72", "N\t64\t8\t72" => "N\t64\t0\t72",
                           "N\t64\t8\t72" => "N\t64\t8\t63", "N\t64\t8\t72" => "N\t64\tx\t72")
            bad = joinpath(dir, "bad.tsv")
            write(bad, replace(text, old => new; count=1))
            @test_throws ArgumentError replay("Float64", bad)
        end
        # A file holds every case once and the same cases for both flags:
        # a repeated row, appended rows of another table and a table cut at
        # the end of a line are rejected.
        rows = lines[2:end]
        cut = findlast(==('\n'), chomp(text))
        for bad in (text * rows[1] * "\n", text * join(rows, '\n') * "\n", text[1:cut],
                    replace(text, rows[1] * "\n" => ""), join(split(text, '\n')[1:end-5], '\n') * "\n")
            write(joinpath(dir, "bad.tsv"), bad)
            @test_throws ArgumentError replay("Float64", joinpath(dir, "bad.tsv"))
        end
        @test_throws ArgumentError H.trsm_left_thresholds_main(["Float64", "--from=$out",
                                                                "--out=$out"])
    end
    @test_throws ArgumentError H.trsm_left_thresholds_main(["Float64", "--orders=0"])
    @test_throws ArgumentError H.trsm_left_thresholds_main(["Float64", "--orders=64,64"])
    @test_throws ArgumentError H.trsm_left_thresholds_main(["Float64", "--columns=8,16,8"])
end
