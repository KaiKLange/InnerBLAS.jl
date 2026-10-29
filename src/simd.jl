# Vector primitives shared by the optimized kernels (doc/design.md,
# section 3). The vector width `W` is a type parameter of every primitive;
# widths are powers of two. SIMD.jl emits LLVM vector operations, and LLVM
# splits a vector wider than the hardware's into the vectors it has without
# changing any lane's arithmetic, so every width can be compiled and tested on
# any machine. The primitives use lane-wise operations and explicit shuffles
# only: a reduction with a reassociation flag, such as SIMD.jl's `sum`, has no
# fixed order, and none is used.

include("simd/shuffles.jl")
include("simd/addresses.jl")
include("simd/realigned.jl")
include("simd/loads.jl")
include("simd/matrices.jl")
include("simd/block_access.jl")
include("simd/reductions.jl")
include("simd/arithmetic.jl")
include("simd/loops.jl")
