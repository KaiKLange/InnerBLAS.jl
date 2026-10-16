# Disassemble the complex register-tile methods of the matrix product from
# the loaded package image and count, in each, the selections between two
# addresses. Step A2 of the refactoring plan; the pattern is the one that
# section 3.2 of the implementation plan describes: a `β == 0` start that
# chooses between a loaded value and a composite constant can compile, in a
# partitioned image, to a select between the address of the constant and the
# address of the operand, followed by one load.
#
# Usage, from a checkout whose package image was built with a stated
# `JULIA_IMAGE_THREADS`:
#
#     julia --project=. doc/measurements/gemm_store_image_skylake-avx512_20261015/image_stores.jl [out.tsv]
#
# The script needs `nm` and `objdump` (GNU binutils). It writes one line per
# specialization of `gemm_tile!`, `gemm_tile_edge!` and `gemm_tile_lanes!`
# with a complex output panel that the image holds: the signature, the image
# symbol, its size in bytes, the number of conditional moves, and the number
# of conditional moves that select a register which an address computation
# relative to the instruction pointer (`lea ...(%rip)` on x86-64, `adrp` on
# AArch64) defined within the twelve preceding instructions. The last count
# is the number of address selections. A summary line gives the image, its
# partition count and the totals.

using InnerBLAS
const Libdl = Base.Libc.Libdl

# The image of InnerBLAS in this process and its partition count, read from
# the header that Julia writes into the image (as `image_threads` of
# `bench/records.jl`).
function image_and_threads()
    id = Base.identify_package("InnerBLAS")
    cache = Base.pkgorigins[id].cachepath
    image = Base.ocachefile_from_cachefile(cache)
    handle = Libdl.dlopen(image, Libdl.RTLD_NOLOAD)
    addresses = Dict{String,UInt}()
    for line in eachline(`nm $image`)
        fields = split(line)
        length(fields) == 3 || continue
        name = lstrip(fields[3], '_')
        name in ("jl_image_pointers", "jl_image_header") &&
            (addresses[name] = parse(UInt, fields[1]; base=16))
    end
    base = UInt(Libdl.dlsym(handle, :jl_image_pointers)) - addresses["jl_image_pointers"]
    version, threads = unsafe_load(Ptr{NTuple{4,UInt32}}(base + addresses["jl_image_header"]))
    version == 1 || error("unknown image header version $version")
    return image, Int(threads), base
end

# The code symbols of the image: (file address, size, name), sorted.
function code_symbols(image)
    syms = Tuple{UInt,UInt,String}[]
    for line in eachline(`nm -S --defined-only $image`)
        f = split(line)
        length(f) == 4 && f[3] in ("t", "T") &&
            push!(syms, (parse(UInt, f[1]; base=16), parse(UInt, f[2]; base=16), f[4]))
    end
    return sort!(syms)
end

# The specializations of the tile methods with a complex output panel whose
# code is in the image, with the symbol that holds it.
function tile_specializations(base, syms)
    starts = first.(syms)
    found = Tuple{String,String,UInt,UInt}[]
    families = Set{Tuple{Function,DataType}}()
    for f in (InnerBLAS.gemm_tile!, InnerBLAS.gemm_tile_edge!, InnerBLAS.gemm_tile_lanes!)
        for m in methods(f), mi in Base.specializations(m)
            sig = mi.specTypes
            # The output panel C is the eighth argument of every tile method;
            # the edge and lane methods take further arguments after it, so
            # its position is counted from the front.
            c = sig.parameters[9]
            c <: Union{InnerBLAS.ColumnPanel{<:Complex},InnerBLAS.RowPanel{<:Complex}} ||
                continue
            ci = isdefined(mi, :cache) ? mi.cache : nothing
            while ci !== nothing
                p = ci.specptr != C_NULL ? UInt(ci.specptr) : UInt(ci.invoke)
                a = p - base
                i = searchsortedlast(starts, a)
                if p != 0 && i >= 1 && a == syms[i][1]
                    push!(found, (string(sig), syms[i][3], syms[i][1], syms[i][2]))
                    push!(families, (f, first(c.parameters)))
                    break
                end
                ci = isdefined(ci, :next) ? ci.next : nothing
            end
        end
        # Each tile method has code for both complex element types in the
        # image; a position error above would leave a method out silently.
        for T in (ComplexF32, ComplexF64)
            (f, T) in families || error("no specialization of $f with a $T output in the image")
        end
    end
    return unique(found)
end

# The instructions of the symbol at `start` of `size` bytes: mnemonic and
# operands, without addresses and comments.
function instructions(image, start, size)
    lines = readlines(`objdump -d --no-show-raw-insn --start-address=$start
                       --stop-address=$(start + size) $image`)
    out = String[]
    for line in lines
        m = match(r"^\s*[0-9a-f]+:\s+(\S+)\s*(.*?)\s*(#.*|//.*)?$", line)
        m === nothing && continue
        push!(out, strip(m.captures[1] * " " * something(m.captures[2], "")))
    end
    return out
end

# The registers that an instruction writes (AT&T: the last operand; AArch64:
# the first), as plain names.
function written(ins)
    parts = split(ins, limit=2)
    length(parts) == 2 || return String[]
    ops = [strip(o) for o in split(parts[2], ',')]
    reg = occursin(r"^(adrp|csel|add|sub|mov|ldr)", parts[1]) ? ops[1] : ops[end]
    m = match(r"%?([a-z][a-z0-9]*)", reg)
    return m === nothing ? String[] : [m.captures[1]]
end

# Count the conditional moves and those that select a register defined by an
# address computation within the preceding `window` instructions.
function address_selections(ins; window::Int=12)
    cmovs = selections = 0
    for (i, line) in enumerate(ins)
        occursin(r"^(cmov|csel)", line) || continue
        cmovs += 1
        regs = Set(m.captures[1] for m in eachmatch(r"%?\b([a-z][a-z0-9]*)\b", line))
        for j in max(1, i - window):(i - 1)
            prev = ins[j]
            occursin(r"^(lea\s.*\(%rip\)|adrp\s)", prev) || continue
            if !isempty(intersect(Set(written(prev)), regs))
                selections += 1
                break
            end
        end
    end
    return cmovs, selections
end

function main(args)
    out = isempty(args) ? stdout : open(args[1], "w")
    image, threads, base = image_and_threads()
    syms = code_symbols(image)
    specs = tile_specializations(base, syms)
    total_cmov = total_sel = 0
    println(out, "signature\tsymbol\tbytes\tcmov\taddress_selections")
    for (sig, name, start, size) in specs
        cmovs, sels = address_selections(instructions(image, start, size))
        total_cmov += cmovs
        total_sel += sels
        println(out, sig, '\t', name, '\t', size, '\t', cmovs, '\t', sels)
    end
    println(out, "# image=", basename(image), " partitions=", threads,
            " specializations=", length(specs), " cmov=", total_cmov,
            " address_selections=", total_sel, " cpu=", Sys.CPU_NAME,
            " julia=", VERSION)
    out === stdout || close(out)
    return nothing
end

main(ARGS)
