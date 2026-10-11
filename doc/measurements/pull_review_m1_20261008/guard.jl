# Reads and writes outside the arrays, on this machine.
#
# Usage: julia --project=bench -t 1 guard.jl [types [kernels]]
#
# `types` and `kernels` are comma-separated lists, by default all four BLAS
# types and gemm,syrk,trsm; the progress and count files carry them in their
# names when given.
#
# Each operand, and the workspace, is mapped between two inaccessible pages,
# its first element right after the first one (`start`) or its last element
# right before the second one (`end`). A load or store outside an array then
# stops the process with a memory fault. The cases are the paths of the
# reviewed commits with their neighbours: gemm! products of up to 8 columns,
# syrk! and herk! triangles of up to two tiles, and trsm! with up to 33
# columns, with the default algorithm with and without a workspace and the
# unpacked algorithms of the :neon and :avx512 profiles, for every pair of
# flags. Before each call the case is written to guard_progress.txt, so that
# its last line names the call of a fault. Writes guard.csv, the calls per
# kernel and type.
using InnerBLAS, Random, LinearAlgebra, Printf
const NEW = InnerBLAS
const PAGE = Int(ccall(:getpagesize, Cint, ()))
const PROT_NONE = Cint(0)
const PROT_RW = Cint(3)
const MAP_PRIVATE_ANON = Cint(0x0002 | 0x1000)  # MAP_PRIVATE | MAP_ANON on macOS
const MAPPED = Tuple{Ptr{Cvoid},Int}[]

function guarded(::Type{T}, dims::Int...; at::Symbol) where {T}
    bytes = prod(dims; init=1) * sizeof(T)
    np = max(cld(bytes, PAGE), 1)
    total = (np + 2) * PAGE
    p = ccall(:mmap, Ptr{Cvoid}, (Ptr{Cvoid}, Csize_t, Cint, Cint, Cint, Int64), C_NULL,
              total, PROT_RW, MAP_PRIVATE_ANON, -1, 0)
    p == Ptr{Cvoid}(typemax(UInt)) && error("mmap failed")
    push!(MAPPED, (p, total))
    ccall(:mprotect, Cint, (Ptr{Cvoid}, Csize_t, Cint), p, PAGE, PROT_NONE) == 0 ||
        error("mprotect failed")
    ccall(:mprotect, Cint, (Ptr{Cvoid}, Csize_t, Cint), p + (np + 1) * PAGE, PAGE,
          PROT_NONE) == 0 || error("mprotect failed")
    q = at === :start ? p + PAGE : p + (np + 1) * PAGE - bytes
    return unsafe_wrap(Array, Ptr{T}(q), dims; own=false)
end
function release!()
    for (p, total) in MAPPED
        ccall(:munmap, Cint, (Ptr{Cvoid}, Csize_t), p, total)
    end
    empty!(MAPPED)
end
function filled(rng, ::Type{T}, dims::Int...; at) where {T}
    X = guarded(T, dims...; at)
    randn!(rng, X)
    return X
end
function copied(X0; at)
    X = guarded(eltype(X0), size(X0)...; at)
    copyto!(X, X0)
    return X
end

const TYPENAMES = length(ARGS) >= 1 ? split(ARGS[1], ',') :
                  ["Float64", "Float32", "ComplexF64", "ComplexF32"]
const KERNELS = length(ARGS) >= 2 ? split(ARGS[2], ',') : ["gemm", "syrk", "trsm"]
const SUFFIX = isempty(ARGS) ? "" : "_" * join(ARGS, "_")
const PROGRESS = open(joinpath(@__DIR__, "guard_progress$(SUFFIX).txt"), "w")
const COUNTS = Dict{Tuple{String,String},Int}()
function note(kernel, T, args...)
    println(PROGRESS, join((kernel, T, args...), ','))
    flush(PROGRESS)
    COUNTS[(kernel, string(T))] = get(COUNTS, (kernel, string(T)), 0) + 1
end
scalar(T, x, y) = T <: Complex ? T(x, y) : T(x)
const PLACES = (:start, :end)

function guard_gemm(T)
    d = NEW.default_algorithm(NEW.gemm!, zeros(T, 0, 0), zeros(T, 0, 0), zeros(T, 0, 0))
    algs = (("default", d), ("neon", NEW.gemm_profile(T, :neon).unpacked),
            ("avx512", NEW.gemm_profile(T, :avx512).unpacked))
    letters = T <: Complex ? ('N', 'T', 'C') : ('N', 'T')
    rng = Xoshiro(40)
    α, β = scalar(T, 0.75, 0.25), scalar(T, -0.5, 0.125)
    for m in vcat(1:20, 31:33, 63:65), n in 1:8, k in (1, 3), ta in letters, tb in letters,
        at in PLACES

        A = ta == 'N' ? filled(rng, T, m, k; at) : filled(rng, T, k, m; at)
        B = tb == 'N' ? filled(rng, T, k, n; at) : filled(rng, T, n, k; at)
        for (name, alg) in algs
            C = filled(rng, T, m, n; at)
            note("gemm", T, name, ta, tb, m, n, k, at)
            NEW.gemm!(ta, tb, α, A, B, β, C, alg)
        end
        C = filled(rng, T, m, n; at)
        ws = guarded(UInt8, NEW.gemm_workspace_size(T, m, n, k, d); at)
        note("gemm", T, "default+ws", ta, tb, m, n, k, at)
        NEW.gemm!(ta, tb, α, A, B, β, C, ws, d)
        release!()
    end
end

function guard_rank_k(T, herm::Bool)
    d = NEW.default_algorithm(NEW.syrk!, zeros(T, 0, 0), zeros(T, 0, 0))
    algs = (("default", d), ("neon", NEW.gemm_profile(T, :neon).unpacked),
            ("avx512", NEW.gemm_profile(T, :avx512).unpacked))
    letters = herm ? ('N', 'C') : ('N', 'T')
    kern = herm ? NEW.herk! : NEW.syrk!
    name = herm ? "herk" : "syrk"
    rng = Xoshiro(41)
    α, β = herm ? (0.75, -0.5) : (scalar(T, 0.75, 0.25), scalar(T, -0.5, 0.125))
    for n in 1:33, k in (1, 3), uplo in ('L', 'U'), trans in letters, at in PLACES
        A = trans == 'N' ? filled(rng, T, n, k; at) : filled(rng, T, k, n; at)
        for (an, alg) in algs
            C = filled(rng, T, n, n; at)
            note(name, T, an, uplo, trans, n, n, k, at)
            kern(uplo, trans, α, A, β, C, alg)
        end
        C = filled(rng, T, n, n; at)
        ws = guarded(UInt8, NEW.syrk_workspace_size(T, n, k, d); at)
        note(name, T, "default+ws", uplo, trans, n, n, k, at)
        kern(uplo, trans, α, A, β, C, ws, d)
        release!()
    end
end

function guard_trsm(T)
    d = NEW.default_algorithm(NEW.trsm!, zeros(T, 0, 0), zeros(T, 0, 0))
    algs = (("default", d), ("neon", NEW.gemm_profile(T, :neon).trsm),
            ("avx512", NEW.gemm_profile(T, :avx512).trsm))
    letters = T <: Complex ? ('N', 'C') : ('N', 'T')
    rng = Xoshiro(42)
    α = scalar(T, 0.75, 0.25)
    for side in ('L', 'R'), uplo in ('L', 'U'), trans in letters, m in vcat(1:20, 33),
        n in vcat(1:20, 33), at in PLACES

        order = side == 'L' ? m : n
        A = copied(tri(rng, T, order, uplo); at)
        B0 = randn(rng, T, m, n)
        for (name, alg) in algs
            B = copied(B0; at)
            note("trsm", T, name, side, uplo, trans, m, n, at)
            NEW.trsm!(side, uplo, trans, 'N', α, A, B, alg)
        end
        B = copied(B0; at)
        ws = guarded(UInt8, NEW.trsm_workspace_size(T, side, m, n, d); at)
        note("trsm", T, "default+ws", side, uplo, trans, m, n, at)
        NEW.trsm!(side, uplo, trans, 'N', α, A, B, ws, d)
        release!()
    end
end

function tri(rng, T, k, uplo)
    A = randn(rng, T, k, k) ./ max(k, 1)
    for i in 1:k
        A[i, i] = 1 + rand(rng)
    end
    for j in 1:k, i in 1:k
        (uplo == 'U' ? i > j : i < j) && (A[i, j] = zero(T))
    end
    return A
end

for name in TYPENAMES
    T = Dict("Float64" => Float64, "Float32" => Float32, "ComplexF64" => ComplexF64,
             "ComplexF32" => ComplexF32)[name]
    t0 = time()
    "gemm" in KERNELS && guard_gemm(T)
    "syrk" in KERNELS && guard_rank_k(T, false)
    "syrk" in KERNELS && T <: Complex && guard_rank_k(T, true)
    "trsm" in KERNELS && guard_trsm(T)
    @printf("guard %s done in %.0f s\n", T, time() - t0)
    flush(stdout)
end
println(PROGRESS, "done")
close(PROGRESS)
open(joinpath(@__DIR__, "guard$(SUFFIX).csv"), "w") do io
    println(io, "kernel,T,calls")
    for ((kernel, T), c) in sort!(collect(COUNTS); by=first)
        println(io, join((kernel, T, c), ','))
    end
end
println("guard: ", sum(values(COUNTS)), " calls without a fault")
