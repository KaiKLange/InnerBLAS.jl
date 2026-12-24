# The time of a masked load and of a masked store of 16 `Float32` lanes whose
# mask has no lane, by the state of the page at its address: written,
# released to the system (`MADV_DONTNEED`), read (the zero page), written
# and marked as free (`MADV_FREE`, which leaves the pages in place and clears
# their accessed and dirty flags) and inaccessible (`PROT_NONE`). The mask is
# a run-time value, so the operation is executed. A time is the least of 300
# passes over 1024 addresses, 64 bytes apart, on 16 pages.
#
#     julia --project=bench padmask_micro.jl > OUT.csv
using InnerBLAS
const S = InnerBLAS.SIMD

@noinline function pass!(p::Ptr{Float32}, n::Int, mask::S.Vec{16,Bool}, v::S.Vec{16,Float32},
                         mode::Int)
    acc = v
    for i in 0:(n - 1)
        q = p + 64i
        if mode == 1
            acc += S.vload(S.Vec{16,Float32}, q, mask)
        elseif mode == 2
            S.vstore(acc, q, mask)
        else
            S.vstore(S.vload(S.Vec{16,Float32}, q, mask) + v, q, mask)
        end
    end
    return acc
end

function micro(p::Ptr{Float32}, state::String, lanes::Base.RefValue{Int})
    mask = S.Vec{16,Bool}(ntuple(i -> i <= lanes[], 16))
    v = S.Vec{16,Float32}(1.0f0)
    for (mode, name) in enumerate(("load", "store", "load and store"))
        best = typemax(UInt64)
        for _ in 1:300
            t0 = time_ns()
            Base.donotdelete(pass!(p, 1024, mask, v, mode))
            best = min(best, time_ns() - t0)
        end
        println(state, ',', name, ',', round(best / 1024; digits=2))
    end
end

function micro_main()
    bytes = 16 * 4096
    p = ccall(:mmap, Ptr{Cvoid}, (Ptr{Cvoid}, Csize_t, Cint, Cint, Cint, Int64), C_NULL, bytes, 3,
              0x22, -1, 0)
    p == Ptr{Cvoid}(-1) && error("mmap failed")
    ccall(:madvise, Cint, (Ptr{Cvoid}, Csize_t, Cint), p, bytes, 15)    # MADV_NOHUGEPAGE
    q = Ptr{Float32}(p)
    lanes = Ref(0)
    println("pages,operation,ns_per_vector")
    ccall(:memset, Ptr{Cvoid}, (Ptr{Cvoid}, Cint, Csize_t), p, 0, bytes)
    micro(q, "written", lanes)
    ccall(:madvise, Cint, (Ptr{Cvoid}, Csize_t, Cint), p, bytes, 4)     # MADV_DONTNEED
    micro(q, "released", lanes)
    s = 0
    for i in 0:15
        s += unsafe_load(Ptr{UInt8}(p + 4096i))
    end
    Base.donotdelete(s)
    micro(q, "read", lanes)
    ccall(:memset, Ptr{Cvoid}, (Ptr{Cvoid}, Cint, Csize_t), p, 0, bytes)
    ccall(:madvise, Cint, (Ptr{Cvoid}, Csize_t, Cint), p, bytes, 8)     # MADV_FREE
    micro(q, "marked free", lanes)
    ccall(:mprotect, Cint, (Ptr{Cvoid}, Csize_t, Cint), p, bytes, 0)
    micro(q, "inaccessible", lanes)
    return nothing
end

micro_main()
