# Time the packed against the unpacked left solve of `trsm!` on this host, and
# compare the choice of the table `TRSM_THRESHOLDS` with the faster of the two.
#
#   julia --project=bench bench/trsm_left_thresholds.jl Float64 [--profile=default]
#       [--orders=64,96,...] [--columns=8,12,...] [--pad=8] [--rounds=5]
#       [--seconds=2e-3] [--quick] [--out=file.tsv] [--from=a.tsv,b.tsv]
#
# For `op(A) = A` and for `op(A)` transposed (conjugated for a complex type),
# the script times the left `BySize` algorithm of the profile's `trsm!` forced
# to its packed driver and forced to its unpacked driver on a lower triangle
# of each order and a `B` of each column count, in alternating rounds, and
# keeps the least time of each. Every call restores `B` first; the least time
# of the restoring copy alone is subtracted. `A` and `B` are the leading rows
# of parents with `--pad` more rows, so that the distance of the columns is
# not a power of two of bytes; with the default grid and pad the columns start
# at multiples of 64 bytes.
#
# A Float32 solve that takes the row form (`TRSM_LEFT_ROWS`) does not pack with
# any threshold, and neither does a Float64 solve of `TRSM_PROFILE_ROWS` by an
# algorithm with the first `:avx512` tile on x86-64: both forced algorithms run
# the same code there, and the summary leaves these cases out. The summary of
# a file takes the row forms of the machine that summarizes.
#
# The summary gives, for the orders up to the `kc` of the packed algorithm
# (the thresholds `size`) and for those above it (the thresholds `large`),
# the range of packed time / unpacked time over the cases that the table
# packs and over those that it does not, and the largest ratio of the time
# of the table's choice to the lesser time. For the orders above `kc` it
# also gives the range of the ratio and the cases that the table packs by
# the column count of `B`, on which the thresholds `large` mostly depend.
# The thresholds change the speed only.
#
# With `--from`, the script times nothing: it reads the cases from files that
# `--out` wrote for this type and profile, with the least time of each case
# over the files, and decides each case by the table of this source. The
# files must have one header: the host, the Julia version, the source, the
# type, the profile and the algorithms of one measurement, so that the least
# times compare runs of one program on one machine.
#
# `--profile` names a register file of `GEMM_TILES` or `default`. `--quick`
# takes a short grid, for a smoke test. With `--out`, the times go to a
# tab-separated file with a header of `#` lines: the host, the Julia version,
# the type, the profile, the hash of the source, the algorithms and the
# options. With `--from`, the host, the Julia version and `source` are those
# of the measurements, and the header adds `table_source`, the hash of the
# source whose table decides the cases, and `replay_host`.
include("fit_thresholds.jl")

const LEFT_ORDERS = [64, 96, 128, 192, 256, 384, 512, 768, 1024, 1536, 2048]
const LEFT_COLUMNS = [8, 12, 16, 24, 32, 48, 64, 96, 128, 192, 256, 384, 512, 768, 1024]

# `alg` with the thresholds of both flags of `op(A)` of `trsm!` set to `t`,
# without the stride, alignment and large-order conditions.
function with_trsm(alg::IB.BySize, t::IB.PackThreshold)
    s = IB.TrsmThreshold(t)
    return IB.with_fields(alg; trsm=s, trsm_transposed=s)
end

# Copy the first `m` rows of the columns of the parent `P0` into those of `P`.
@noinline function restore_columns!(P::Matrix, P0::Matrix, m::Int, n::Int)
    ld = size(P, 1)
    for j in 1:n
        copyto!(P, (j - 1) * ld + 1, P0, (j - 1) * ld + 1, m)
    end
    return nothing
end
@noinline function run_restore(reps, P, P0, m, n)
    for _ in 1:reps
        restore_columns!(P, P0, m, n)
    end
    return nothing
end
@noinline function run_left(reps, trans, A, B, P, P0, ws, alg)
    m, n = size(B)
    for _ in 1:reps
        restore_columns!(P, P0, m, n)
        IB.trsm!('L', 'L', trans, 'N', 0.75, A, B, ws, alg)
    end
    return nothing
end

# A case: the flag of `op(A)`, the order of `A`, the columns of `B`, the rows of
# the parents, the seconds of the unpacked solve, of the packed solve and of
# the restoring copy (included in both), whether the table packs the case,
# and whether the solve takes the row form whatever the thresholds are.
struct LeftCase
    trans::Char
    order::Int
    columns::Int
    ld::Int
    unpacked::Float64
    packed::Float64
    restore::Float64
    table_packs::Bool
    row_form::Bool
end

# The seconds of the solve alone, at least a hundredth of the timed call.
net(c::LeftCase, t) = max(t - c.restore, t / 100)
ratio(c::LeftCase) = net(c, c.packed) / net(c, c.unpacked)
# The time of the table's choice over the lesser time.
loss(c::LeftCase) = c.table_packs ? max(ratio(c), 1.0) : max(1 / ratio(c), 1.0)

function left_row_form(alg::IB.BySize, ::Type{T}, trans::Char, m, n) where {T}
    flags = IB.TrsmFlags(Val(true), true, false)
    B = Matrix{T}(undef, 0, 0)
    return IB.left_row_form(flags, T, B, m, n) ||
           IB.profile_row_form(alg.packed, Val(Sys.ARCH), flags, IB.op_flag(trans, T), T, B, m,
                               n)
end

function time_left(T, alg::IB.BySize, trans::Char, orders, columns, pad, rounds, seconds)
    packed, unpacked = with_trsm(alg, ALWAYS), with_trsm(alg, NEVER)
    cases = LeftCase[]
    for m in orders, n in columns
        rng = Xoshiro(m + 10^4 * n)
        ld = m + pad
        # A row-diagonally dominant triangle, so that the solution stays
        # of the magnitude of `B`.
        PA = randn(rng, T, ld, m) ./ m
        for j in 1:m
            PA[j, j] = 2
        end
        P0 = randn(rng, T, ld, n)
        P = copy(P0)
        A, B = view(PA, 1:m, 1:m), view(P, 1:m, 1:n)
        ws = zeros(UInt8, IB.trsm_workspace_size(T, 'L', m, n, packed))
        t = least_times([r -> run_left(r, trans, A, B, P, P0, ws, unpacked),
                         r -> run_left(r, trans, A, B, P, P0, ws, packed),
                         r -> run_restore(r, P, P0, m, n)], rounds, seconds)
        decides = IB.trsm_packs(alg, T, true, trans != 'N', m, n,
                                IB.column_bytes(IB.layout(B), B),
                                IB.columns_aligned(IB.layout(B), B))
        push!(cases, LeftCase(trans, m, n, ld, t[1], t[2], t[3], decides,
                              left_row_form(alg, T, trans, m, n)))
    end
    return cases
end

# The summary of one group of cases: the counts and ranges of
# packed / unpacked over the cases that the table packs and over the others,
# and the largest loss with its case.
function summarize(cases)
    cases = filter(c -> !c.row_form, cases)
    range_of(cs) = isempty(cs) ? (NaN, NaN) : extrema(ratio, cs)
    packs, keeps = filter(c -> c.table_packs, cases), filter(c -> !c.table_packs, cases)
    worst = isempty(cases) ? nothing : cases[argmax(map(loss, cases))]
    return (; packed=length(packs), packed_range=range_of(packs), unpacked=length(keeps),
            unpacked_range=range_of(keeps), worst)
end

function print_summary(io, label, cases)
    s = summarize(cases)
    r(x) = isnan(x) ? "  -  " : lpad(string(round(x; digits=2)), 5)
    print(io, rpad(label, 28), "packs ", lpad(s.packed, 3), ": ", r(s.packed_range[1]), " to ",
          r(s.packed_range[2]), "   keeps ", lpad(s.unpacked, 3), ": ", r(s.unpacked_range[1]),
          " to ", r(s.unpacked_range[2]))
    w = s.worst
    w === nothing ||
        print(io, "   worst loss ", r(loss(w)), " at ", w.order, " × ", w.columns)
    println(io)
end

# The ratios of the orders above `kc` by the column count of `B`.
function print_columns(io, cases)
    cases = filter(c -> !c.row_form, cases)
    for n in sort!(unique(c.columns for c in cases))
        cs = filter(c -> c.columns == n, cases)
        lo, hi = extrema(ratio, cs)
        println(io, "    ", lpad(n, 5), " columns: ", lpad(round(lo; digits=2), 5), " to ",
                lpad(round(hi; digits=2), 5), ", packs ", count(c -> c.table_packs, cs),
                " of ", length(cs))
    end
end

const LEFT_COLUMNS_HEADER = "trans\torder\tcolumns\tld\tunpacked_s\tpacked_s\trestore_s\ttable_packs\trow_form"

# The cases of the files that `--out` wrote, each with its least times over
# the files and the decision of the table of `alg`. A file holds every case
# once and the same cases for both flags of `op(A)`, as a sweep and a replay
# write them: a file that repeats a case, or one cut short, is rejected.
function read_left_cases(files, T, alg::IB.BySize)
    least = Dict{Tuple{Char,Int,Int,Int},NTuple{3,Float64}}()
    order = Tuple{Char,Int,Int,Int}[]
    flags = ("N", T <: Complex ? "C" : "T")
    for file in files
        lines = Iterators.dropwhile(startswith("# "), eachline(file))
        rows = Iterators.Stateful(lines)
        !isempty(rows) && popfirst!(rows) == LEFT_COLUMNS_HEADER ||
            throw(ArgumentError("invalid measurement header in $file"))
        isempty(rows) && throw(ArgumentError("no measurements in $file"))
        seen = Set{Tuple{Char,Int,Int,Int}}()
        for line in rows
            f = split(line, '\t')
            length(f) == 9 || throw(ArgumentError("expected nine measurement columns in $file"))
            f[1] in flags ||
                throw(ArgumentError("flag $(f[1]) of op(A) in $file is not one of $(join(flags, ", "))"))
            key = (only(f[1]), parse(Int, f[2]), parse(Int, f[3]), parse(Int, f[4]))
            # A positive order and column count, and a leading dimension of at
            # least the order.
            (key[2] > 0 && key[3] > 0 && key[4] >= key[2]) ||
                throw(ArgumentError("invalid dimensions in $file"))
            t = (parse(Float64, f[5]), parse(Float64, f[6]), parse(Float64, f[7]))
            all(v -> isfinite(v) && v > 0, t) || throw(ArgumentError("invalid timing in $file"))
            key in seen && throw(ArgumentError("repeated case in $file"))
            push!(seen, key)
            haskey(least, key) || push!(order, key)
            least[key] = min.(get(least, key, (Inf, Inf, Inf)), t)
        end
        shapes(flag) = Set(k[2:4] for k in seen if k[1] == only(flag))
        shapes(flags[1]) == shapes(flags[2]) ||
            throw(ArgumentError("the cases of the two flags of op(A) differ in $file"))
    end
    return map(order) do (trans, m, n, ld)
        bytes = ld * sizeof(T)
        LeftCase(trans, m, n, ld, least[(trans, m, n, ld)]...,
                 IB.trsm_packs(alg, T, true, trans != 'N', m, n, bytes, bytes % 64 == 0),
                 left_row_form(alg, T, trans, m, n))
    end
end

# The header of the measurements of the files that `--out` wrote: one host,
# Julia version, source, type, profile and pair of algorithms, which are
# those of `T`, `profile` and `alg`. The least times of a replay then compare
# runs of one program on one machine.
function left_measurement_header(files, T, profile, alg::IB.BySize)
    header = measurement_header(first(files))
    haskey(header, "source") || throw(ArgumentError("$(first(files)) has no source header"))
    all(f -> measurement_header(f) == header, files) ||
        throw(ArgumentError("incompatible measurement headers"))
    for (key, value) in ("type" => string(T), "profile" => profile,
                         "unpacked" => string(alg.unpacked), "packed" => string(alg.packed))
        header[key] == value ||
            throw(ArgumentError("the files were measured with another $key"))
    end
    return header
end

function write_left_cases(io, cases)
    println(io, LEFT_COLUMNS_HEADER)
    for c in cases
        println(io, join((c.trans, c.order, c.columns, c.ld, c.unpacked, c.packed, c.restore,
                          c.table_packs, c.row_form), '\t'))
    end
end

function trsm_left_thresholds_main(args)
    opts = parse_args(args, ["type"], Dict{String,Any}(
        "profile"=>"default", "orders"=>string.(LEFT_ORDERS),
        "columns"=>string.(LEFT_COLUMNS), "pad"=>8, "rounds"=>5, "seconds"=>2e-3,
        "quick"=>false, "out"=>"", "from"=>String[]))
    T = Dict("Float32"=>Float32, "Float64"=>Float64, "ComplexF32"=>ComplexF32,
             "ComplexF64"=>ComplexF64)[opts["type"]]
    BLAS.set_num_threads(1)
    orders = opts["quick"] ? [64, 384] : parse.(Int, opts["orders"])
    columns = opts["quick"] ? [8, 64] : parse.(Int, opts["columns"])
    (all(>(0), orders) && all(>(0), columns) && opts["pad"] >= 0) ||
        throw(ArgumentError("orders and columns must be positive and the pad nonnegative"))
    # A table holds every case once.
    (allunique(orders) && allunique(columns)) ||
        throw(ArgumentError("orders and columns must not repeat a value"))
    alg = IB.gemm_profile(T, Symbol(opts["profile"])).trsm.left
    files, dest = opts["from"], opts["out"]
    any(f -> ispath(dest) && Base.Filesystem.samefile(f, dest), files) &&
        throw(ArgumentError("output refers to an input measurement"))
    timed = isempty(files)
    measured = timed ? nothing : left_measurement_header(files, T, opts["profile"], alg)
    readback = read_left_cases(files, T, alg)
    timed || !isempty(readback) || throw(ArgumentError("input contains no measurements"))
    out = IOBuffer()
    # The host, the Julia version and the source of the measurements; a
    # replay adds the source of the table that decides them and its host.
    header = Pair{String,Any}[
        "host" => timed ? machine_identity() : measured["host"],
        "julia" => timed ? VERSION : measured["julia"],
        "type" => T, "profile" => opts["profile"],
        "source" => timed ? fit_source() : measured["source"],
        "unpacked" => alg.unpacked, "packed" => alg.packed, "options" => opts]
    timed || push!(header, "table_source" => fit_source(), "replay_host" => machine_identity())
    for (k, v) in header
        println(out, "# ", k, " = ", v)
        println("# ", k, " = ", v)
    end
    kc = alg.packed.kc
    all_cases = LeftCase[]
    for trans in ('N', T <: Complex ? 'C' : 'T')
        cases = isempty(files) ? time_left(T, alg, trans, orders, columns, opts["pad"],
                                           opts["rounds"], opts["seconds"]) :
                filter(c -> c.trans == trans, readback)
        append!(all_cases, cases)
        print_summary(stdout, "$T $trans order <= $kc", filter(c -> c.order <= kc, cases))
        print_summary(stdout, "$T $trans order > $kc", filter(c -> c.order > kc, cases))
        print_columns(stdout, filter(c -> c.order > kc, cases))
        flush(stdout)
    end
    write_left_cases(out, all_cases)
    if !isempty(dest)
        mktemp(dirname(abspath(dest))) do tmp, io
            write(io, take!(out))
            close(io)
            Base.Filesystem.rename(tmp, dest)
        end
    end
    return all_cases
end

abspath(PROGRAM_FILE) == @__FILE__() && trsm_left_thresholds_main(ARGS)
