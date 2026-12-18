@testitem "records script: literal paths under bench/results and concurrent archives" tags = [:other] begin
    script = joinpath(@__DIR__, "..", "dev", "records.sh")
    patterns = joinpath(@__DIR__, "..", "bench", "results", ".gitignore")
    git, sh = Sys.which("git"), Sys.which("sh")
    @test git !== nothing && sh !== nothing
    mktempdir() do dir
        repo = joinpath(dir, "repo")
        results = joinpath(repo, "bench", "results")
        foreach(mkpath, (joinpath(repo, "dev"), joinpath(results, "one"),
                         joinpath(results, "two"), joinpath(repo, "doc")))
        cp(script, joinpath(repo, "dev", "records.sh"))
        cp(patterns, joinpath(results, ".gitignore"))
        write(joinpath(results, "one", "a.tsv"), "a\n")
        write(joinpath(results, "two", "b.tsv"), "b\n")
        write(joinpath(repo, "doc", "c.tsv"), "c\n")
        # A repository of its own, without the configuration of the user.
        env = Dict("PATH" => ENV["PATH"], "HOME" => dir, "GIT_CONFIG_NOSYSTEM" => "1",
                   "GIT_CONFIG_GLOBAL" => joinpath(dir, "none"),
                   "GIT_AUTHOR_NAME" => "t", "GIT_AUTHOR_EMAIL" => "t@example.org",
                   "GIT_COMMITTER_NAME" => "t", "GIT_COMMITTER_EMAIL" => "t@example.org")
        g(args...) = chomp(read(setenv(Cmd(`$git $args`; dir=repo), env), String))
        # The exit status and the standard output of the script.
        function records(args...; path=ENV["PATH"], extra...)
            e = merge(env, Dict("PATH" => path), Dict(string(k) => v for (k, v) in extra))
            out = IOBuffer()
            cmd = setenv(Cmd(`$sh dev/records.sh $args`; dir=repo), e)
            p = run(pipeline(ignorestatus(cmd); stdout=out, stderr=devnull))
            return p.exitcode, String(take!(out))
        end
        g("init", "-q", "-b", "main")
        g("add", "dev/records.sh", "bench/results/.gitignore")
        g("commit", "-q", "-m", "start")
        empty_tree = chomp(read(pipeline(setenv(Cmd(`$git mktree`; dir=repo), env);
                                         stdin=devnull), String))
        start = g("commit-tree", empty_tree, "-m", "records")
        g("update-ref", "refs/heads/records", start)
        held() = split(g("ls-tree", "-r", "--name-only", "refs/heads/records"), '\n';
                       keepempty=false)

        # A path leaves bench/results neither by a parent component nor by
        # a pattern.
        for path in ("bench/results/../../doc", "bench/results/..", "bench/results/one/../../..",
                     "doc", "bench/resultsx")
            for command in (("status",), ("fetch",), ("archive", "message"))
                @test first(records(command..., path)) == 1
            end
        end
        @test g("rev-parse", "refs/heads/records") == start
        @test records("status", "bench/results/one") == (0, "A\tbench/results/one/a.tsv\n")
        @test records("status", "bench/results/*/a.tsv") == (0, "")
        @test records("status", "bench/results") ==
              (0, "A\tbench/results/one/a.tsv\nA\tbench/results/two/b.tsv\n")

        # An archive that another archive overtakes fails and leaves the
        # other commit on the branch. The stand-in for `git` moves the
        # branch once, before the commit of the first archive is made.
        @test first(records("archive", "two", "bench/results/two")) == 0
        other = g("rev-parse", "refs/heads/records")
        @test held() == ["bench/results/two/b.tsv"]
        g("update-ref", "refs/heads/records", start)
        bin = joinpath(dir, "bin")
        mkpath(bin)
        # Enumeration may fail after writing part of the list.
        write(joinpath(bin, "git"), """
            #!/bin/sh
            if [ "\$2" = ls-files ]; then
                printf 'bench/results/one/a.tsv\\000'
                exit 128
            fi
            exec "\$REAL_GIT" "\$@"
            """)
        chmod(joinpath(bin, "git"), 0o755)
        for cmd in (("archive", "partial"), ("status",))
            @test first(records(cmd..., "bench/results"; path=bin * ":" * ENV["PATH"],
                                REAL_GIT=git)) != 0
            @test g("rev-parse", "refs/heads/records") == start
        end
        write(joinpath(bin, "git"), """
            #!/bin/sh
            if [ "\$1" = commit-tree ] && [ ! -e "\$OVERTAKEN" ]; then
                : > "\$OVERTAKEN"
                "\$REAL_GIT" update-ref refs/heads/records "\$OTHER"
            fi
            exec "\$REAL_GIT" "\$@"
            """)
        chmod(joinpath(bin, "git"), 0o755)
        status, _ = records("archive", "one", "bench/results/one";
                            path=bin * ":" * ENV["PATH"], REAL_GIT=git, OTHER=other,
                            OVERTAKEN=joinpath(dir, "overtaken"))
        @test isfile(joinpath(dir, "overtaken"))
        @test status == 1
        @test g("rev-parse", "refs/heads/records") == other
        # The command run again adds its file to the other commit.
        @test first(records("archive", "one", "bench/results/one")) == 0
        @test held() == ["bench/results/one/a.tsv", "bench/results/two/b.tsv"]
        @test g("rev-parse", "refs/heads/records^") == other
        @test records("status", "bench/results") == (0, "")
        # The files come back under their paths.
        rm(joinpath(results, "one", "a.tsv"))
        @test first(records("fetch", "bench/results/one")) == 0
        @test read(joinpath(results, "one", "a.tsv"), String) == "a\n"
        # An archive that fails after writing whole entries is not extracted.
        # The stand-in writes the stream up to the end of the first file.
        write(joinpath(bin, "git"), """
            #!/bin/sh
            if [ "\$2" = archive ]; then
                "\$REAL_GIT" "\$@" | head -c "\$WHOLE"
                exit 128
            fi
            exec "\$REAL_GIT" "\$@"
            """)
        foreach(rm, (joinpath(results, "one", "a.tsv"), joinpath(results, "two", "b.tsv")))
        stream = read(setenv(Cmd(`$git archive refs/heads/records -- bench/results`; dir=repo),
                             env))
        # The first file ends at the block boundary after its content.
        first_end = 512 * cld(last(findfirst(codeunits("a\n"), stream)), 512)
        @test first_end < length(stream)
        @test first(records("fetch", "bench/results"; path=bin * ":" * ENV["PATH"],
                            REAL_GIT=git, WHOLE=string(first_end))) != 0
        @test !isfile(joinpath(results, "one", "a.tsv"))
        @test !isfile(joinpath(results, "two", "b.tsv"))
        @test first(records("fetch", "bench/results")) == 0
        @test read(joinpath(results, "two", "b.tsv"), String) == "b\n"
    end
end
