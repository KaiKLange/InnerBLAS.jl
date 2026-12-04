module GuardPages

export with_guarded_vector, with_guarded_triangle, stored_element, with_readonly_array

"""
    with_guarded_vector(f, T, n; step=1, edge=:end, writable=true)

Call `f` with a strided vector whose storage begins or ends at an inaccessible
page. Only Linux and macOS are supported. The mapping is released when `f`
returns or throws; neither the vector nor its views may escape the callback.
The opposite edge can have page-rounding slack. This checks storage boundaries,
not reads of the unused elements between entries of a strided view. With
`writable=false`, the zero-filled storage is read-only during the callback,
so any attempted store raises a `ReadOnlyMemoryError`.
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

"""
    stored_element(uplo, unit, i, j) -> Bool

Return whether `(i, j)` belongs to the stored triangle. A unit diagonal is
implicit and excluded from accessible storage.
"""
stored_element(uplo::Char, unit::Bool, i::Int, j::Int) =
    (uplo == 'U' ? i < j : i > j) || (i == j && !unit)

"""
    with_guarded_triangle(f, values, uplo; unit=false, writable=true)

Call `f` with an `n × n` view whose stored elements, the triangle `uplo` of
`values` without the diagonal if `unit`, lie on accessible pages, and whose
other elements lie on inaccessible ones, so that a read of any of them
terminates the process and a write raises a `ReadOnlyMemoryError`. Column starts are two pages minus one element
apart, placing each triangle boundary on a page boundary. The column length
`n * sizeof(T)` must not exceed one page. With
`writable=false` the stored elements are read-only during the callback. The
callback may read only the stored elements (`stored_element`); the mapping
is released when it returns or throws.
"""
function with_guarded_triangle(f, values::AbstractMatrix{T}, uplo::Char; unit::Bool=false,
                               writable::Bool=true) where {T}
    (Sys.islinux() || Sys.isapple()) || error("guard pages require Linux or macOS")
    isbitstype(T) || error("guard-page elements must be isbits")
    n = square_order(values)
    page = Int(ccall(:getpagesize, Cint, ()))
    s = sizeof(T)
    n * s <= page && (2page) % s == 0 || error("the order $n is too large for a guarded triangle")
    # Column j starts at c1 + (j - 1) (2 page - s); the boundary between its
    # rows j - 1 + e and j + e is at B + 2 (j - 1) page, with e = 1 for the
    # stored diagonal of an upper triangle or the unstored one of a lower
    # triangle. The stored rows are the page before the boundary (upper) or
    # after it (lower), and the others the page on the other side.
    e = (uplo == 'U') != unit ? 1 : 0
    total = (2n + 4) * page
    flags = Cint(2 | (Sys.isapple() ? 0x1000 : 0x20))
    base = ccall(:mmap, Ptr{UInt8}, (Ptr{Cvoid}, Csize_t, Cint, Cint, Cint, Int64),
                 C_NULL, total, 0, flags, -1, 0)
    base == Ptr{UInt8}(typemax(UInt)) && error("guard-page mmap failed")
    try
        B = base + 2page
        stored_pages = [uplo == 'U' ? B + (2k - 1) * page : B + 2k * page for k in 0:(n - 1)]
        protect(prot) =
            for p in stored_pages
                ccall(:mprotect, Cint, (Ptr{Cvoid}, Csize_t, Cint), p, page, prot) == 0 ||
                    error("guard-page mprotect failed")
            end
        protect(3)
        c1 = B - e * s
        lda = (2page - s) ÷ s
        M = unsafe_wrap(Matrix{T}, Ptr{T}(c1), (lda, max(n, 1)); own=false)
        A = view(M, 1:n, 1:n)
        for j in 1:n, i in 1:n
            stored_element(uplo, unit, i, j) && (A[i, j] = values[i, j])
        end
        writable || protect(1)
        return f(A)
    finally
        ccall(:munmap, Cint, (Ptr{Cvoid}, Csize_t), base, total) == 0 ||
            error("guard-page munmap failed")
    end
end

"""
    with_readonly_array(f, values::Array)

Call `f` with an `Array` of the type, size and values of `values` whose
memory is read-only during the callback, so that a store to any element
raises a `ReadOnlyMemoryError`. Only Linux and macOS are supported. The mapping is
released when `f` returns or throws; the array must not escape the callback.
"""
function with_readonly_array(f, values::Array{T}) where {T}
    (Sys.islinux() || Sys.isapple()) || error("guard pages require Linux or macOS")
    isbitstype(T) || error("guard-page elements must be isbits")
    page = Int(ccall(:getpagesize, Cint, ()))
    total = cld(max(1, sizeof(values)), page) * page
    flags = Cint(2 | (Sys.isapple() ? 0x1000 : 0x20))
    base = ccall(:mmap, Ptr{UInt8}, (Ptr{Cvoid}, Csize_t, Cint, Cint, Cint, Int64),
                 C_NULL, total, 3, flags, -1, 0)
    base == Ptr{UInt8}(typemax(UInt)) && error("guard-page mmap failed")
    try
        A = unsafe_wrap(Array, Ptr{T}(base), size(values); own=false)
        copyto!(A, values)
        ccall(:mprotect, Cint, (Ptr{Cvoid}, Csize_t, Cint), base, total, 1) == 0 ||
            error("read-only mprotect failed")
        return f(A)
    finally
        ccall(:munmap, Cint, (Ptr{Cvoid}, Csize_t), base, total) == 0 ||
            error("guard-page munmap failed")
    end
end

function square_order(A::AbstractMatrix)
    size(A, 1) == size(A, 2) || throw(DimensionMismatch("the matrix is not square"))
    return size(A, 1)
end

end
