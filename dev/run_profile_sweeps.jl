# Run each selected sweep item in a fresh process, serially. Run it through
# Pkg.test(test_args=["--sweep", "--isolate-profiles", <patterns>...]). The
# children load the active project, and the package project does not list the
# test dependencies (ReTestItems, StableRNGs); the environment that Pkg.test
# prepares does. With --list, which starts no child, the script also runs
# directly in the package project.
include(joinpath(@__DIR__, "..", "test", "support", "profile_catalogue.jl"))

function sweep_options(args)
    timeout = 900.0
    list = false
    logdir = joinpath(tempdir(), "innerblas-profile-sweeps")
    patterns = Regex[]
    for arg in args
        if arg == "--list"
            list = true
        elseif startswith(arg, "--timeout=")
            timeout = parse(Float64, split(arg, '='; limit=2)[2])
            isfinite(timeout) && timeout > 0 || error("timeout must be finite and positive")
        elseif startswith(arg, "--log-dir=")
            logdir = abspath(split(arg, '='; limit=2)[2])
            isempty(split(arg, '='; limit=2)[2]) && error("log directory must not be empty")
        elseif startswith(arg, "--")
            error("unknown option: $arg")
        else
            push!(patterns, Regex(arg))
        end
    end
    names = [c.name for c in ProfileCatalogue.cases()
             if isempty(patterns) || any(p -> occursin(p, c.name), patterns)]
    isempty(names) && error("no profile sweep items match")
    return (; timeout, list, logdir, names)
end

function run_bounded(command, logpath, timeout)
    open(logpath, "w") do io
        process = run(pipeline(command; stdout=io, stderr=io); wait=false)
        try
            timedwait(() -> process_exited(process), timeout; pollint=0.1) == :timed_out &&
                return :timeout
            wait(process)
            return success(process) ? :passed : :failed
        finally
            # Also reap the child if the parent is interrupted.
            if process_running(process)
                kill(process)
                if timedwait(() -> process_exited(process), 5; pollint=0.1) == :timed_out
                    kill(process, Base.SIGKILL)
                end
                wait(process)
            end
        end
    end
end

function main(args=ARGS)
    opts = sweep_options(args)
    if opts.list
        foreach(println, opts.names)
        return 0
    end
    mkpath(opts.logdir)
    runner = joinpath(@__DIR__, "..", "test", "runtests.jl")
    project = dirname(Base.active_project())
    for (i, name) in enumerate(opts.names)
        logpath = joinpath(opts.logdir, replace(name, r"[^A-Za-z0-9_-]" => "_") * ".log")
        println("[$i/$(length(opts.names))] $name → $logpath")
        flush(stdout)
        pattern = "^\\Q" * name * "\\E\$"
        # A single compiler/test thread limits per-process memory. Base.julia_cmd
        # carries the CPU target and compiler/bounds flags, but not the heap hint.
        hint = Base.JLOptions().heap_size_hint
        memory = iszero(hint) ? String[] : ["--heap-size-hint=$hint"]
        command = `$(Base.julia_cmd()) --startup-file=no --threads=1 $memory --project=$project $runner --sweep $pattern`
        status = run_bounded(command, logpath, opts.timeout)
        println("$status: $name")
        flush(stdout)
        status == :passed || return 1
    end
    return 0
end

abspath(PROGRAM_FILE) == (@__FILE__) && exit(main())
