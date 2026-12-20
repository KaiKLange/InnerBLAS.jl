# Products with one inner step: the default schedule, the Fast call, the
# plain call, OpenBLAS and the stream kernel of `gemm!` with vectors of 32
# and 64 bytes per component and one, two or four columns per pass.
# Arguments: seed, callers, row counts, column counts (tuples), and
# optionally `public`, which leaves out the direct kernel calls so that the
# script also runs on a tree without the stream kernel.
include(joinpath(@__DIR__, "common.jl"))

function stream!(x, ::Val{BYTES}, ::Val{G}) where {BYTES,G}
    (; A, B, C, s) = x
    T = eltype(A)
    GC.@preserve A B C begin
        IB.gemm_outer!(Val(BYTES ÷ sizeof(real(T))), Val(G), -s, IB.ColumnAddress(A),
                       IB.ColumnAddress(B), s, IB.ColumnAddress(C), size(A, 1), size(C, 2),
                       false, T <: Complex)
    end
    return nothing
end
function call!(x, method)
    (; A, B, C, ws, g, flag, s) = x
    if method === :default
        IB.gemm!('N', flag, -s, A, B, s, C, ws, g)
    elseif method === :plain
        IB.gemm!('N', flag, -s, A, B, s, C, ws)
    elseif method === :s32g1
        stream!(x, Val(32), Val(1))
    elseif method === :s32g4
        stream!(x, Val(32), Val(4))
    elseif method === :s64g1
        stream!(x, Val(64), Val(1))
    elseif method === :s64g2
        stream!(x, Val(64), Val(2))
    elseif method === :s64g4
        stream!(x, Val(64), Val(4))
    else
        product!(x, method)
    end
    return nothing
end
function streams(seed, callers, ms, ns, shapes)
    rng = Xoshiro(seed)
    println(stderr, (VERSION, Sys.CPU_NAME, BLAS.get_config(), BLAS.get_num_threads(),
                     Threads.nthreads(), "stream", seed, callers))
    header()
    # The first plain call without a workspace times the two tiles.
    for T in (Float64, ComplexF64, Float32, ComplexF32)
        A = rand(T, 128, 128)
        IB.gemm!(1, A, A, 0, similar(A))
        println(stderr, T, " plain tile state ", IB.plain_tile_choice(T).state)
    end
    calibration("warmup")
    for T in (Float64, ComplexF64, Float32, ComplexF32), m in ms, n in ns,
        pad in (m >= 1024 && n == 16 ? (0, 3) : (0,))
        cases = map(1:callers) do _
            x = fixture(rng, T, m, n, 1, pad, 'C', one(T))
            ref0 = copy(x.initial)
            IB.gemm!('N', 'C', -one(T), x.A, x.B, one(T), ref0, IB.Reference())
            # The plain call sizes its workspace for both of its tiles.
            ws = zeros(UInt8, max(length(x.ws), IB.gemm_workspace_size(T, m, n, 1)))
            (; x..., ws, reps=max(1, 30_000 ÷ (m * n)), ref0)
        end
        kernels = shapes ? [:s32g1, :s32g4, :s64g1, :s64g2, :s64g4] : Symbol[]
        measurer((x, method) -> call!(x, method === :control ? :default : method), cases,
                 [:default, :control, :fast, :plain, :open, kernels...],
                 ("stream", T, m, n, 1, pad, 'C', T), rng; exact=kernels)
    end
    calibration("after")
end
tuple_argument(s) = Tuple(parse.(Int, split(strip(s, ['(', ')']), ','; keepempty=false)))
streams(parse(Int, ARGS[1]), parse(Int, ARGS[2]), tuple_argument(ARGS[3]),
        tuple_argument(ARGS[4]), !(length(ARGS) > 4 && ARGS[5] == "public"))
