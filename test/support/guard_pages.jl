module GuardPages

export with_guarded_vector

"""
    with_guarded_vector(f, T, n; step=1, edge=:end, writable=true)

Call `f` with a strided vector whose storage begins or ends at an inaccessible
page. Only Linux and macOS are supported. The mapping is released when `f`
returns or throws; neither the vector nor its views may escape the callback.
The opposite edge can have page-rounding slack. This checks storage boundaries,
not reads of the unused elements between entries of a strided view. With
`writable=false`, the zero-filled storage is read-only during the callback,
so any attempted store terminates the subprocess.
"""
function with_guarded_vector(f, ::Type{T}, n::Int; step::Int=1,
                             edge::Symbol=:end, writable::Bool=true) where {T}
    (Sys.islinux() || Sys.isapple()) || error("guard pages require Linux or macOS")
    isbitstype(T) || error("guard-page elements must be isbits")
    n >= 0 && step != 0 || error("invalid guarded-vector dimensions")
    edge in (:start, :end) || error("invalid guarded-vector edge")
    page = Int(ccall(:getpagesize, Cint, ()))
    span = n == 0 ? 0 : 1 + (n - 1) * abs(step)
    bytes = span * sizeof(T)
    accessible = cld(max(1, bytes), page) * page
    total = accessible + 2page
    # MAP_PRIVATE | MAP_ANONYMOUS, with no access until mprotect below.
    flags = Cint(2 | (Sys.isapple() ? 0x1000 : 0x20))
    base = ccall(:mmap, Ptr{UInt8},
                 (Ptr{Cvoid}, Csize_t, Cint, Cint, Cint, Int64),
                 C_NULL, total, 0, flags, -1, 0)
    base == Ptr{UInt8}(typemax(UInt)) && error("guard-page mmap failed")
    try
        middle = base + page
        ccall(:mprotect, Cint, (Ptr{Cvoid}, Csize_t, Cint),
              middle, accessible, 3) == 0 || error("guard-page mprotect failed")
        offset = edge === :start ? 0 : accessible - bytes
        storage = unsafe_wrap(Vector{T}, Ptr{T}(middle + offset), span; own=false)
        fill!(storage, zero(T))
        if !writable
            ccall(:mprotect, Cint, (Ptr{Cvoid}, Csize_t, Cint),
                  middle, accessible, 1) == 0 || error("read-only mprotect failed")
        end
        indices = n == 0 ? (1:1:0) : step > 0 ? (1:step:span) : (span:step:1)
        return f(view(storage, indices))
    finally
        ccall(:munmap, Cint, (Ptr{Cvoid}, Csize_t), base, total) == 0 ||
            error("guard-page munmap failed")
    end
end

end
