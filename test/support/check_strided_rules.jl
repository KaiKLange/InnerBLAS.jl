using Enzyme
using EnzymeCore: EnzymeRules
using LinearAlgebra, StableRNGs
const IB = InnerBLAS
function check_strided_rules(; sweep)
    rng = StableRNG(5231)
    # A view of every second element in each dimension, inside a zero parent.
    function strided(v::AbstractVector)
        p = zeros(eltype(v), 2length(v) + 1)
        p[2:2:end] .= v
        return view(p, 2:2:2length(v))
    end
    function strided(M::AbstractMatrix)
        p = zeros(eltype(M), 2size(M, 1) + 1, 2size(M, 2) + 1)
        p[2:2:end, 2:2:end] .= M
        return view(p, 2:2:2size(M, 1), 2:2:2size(M, 2))
    end
    function padding_zero(v::SubArray)
        p = copy(parent(v))
        p[parentindices(v)...] .= 0
        return iszero(p)
    end
    function integration(mode, f, args)
        autodiff(mode, Const(f), Const, args...)
    end
    # Dense arrays exercise the same rule bodies without compiling a second
    # derivative of every call. The return value is unused in both modes.
    function dense_rule(mode, f, args)
        if mode === Forward
            config = EnzymeRules.FwdConfig{false,false,1,false,false}()
            EnzymeRules.forward(config, Const(f), Const, args...)
        else
            overwritten = ntuple(_ -> false, length(args) + 1)
            config = EnzymeRules.RevConfig{false,false,1,overwritten,false,false}()
            aug = EnzymeRules.augmented_primal(config, Const(f), Const, args...)
            EnzymeRules.reverse(config, Const(f), Const, aug.tape, args...)
        end
    end
    # The default tier checks layout and padding for every rule. Compile
    # the full Enzyme call for representative scalar, matrix and vector
    # results here and for the remaining signatures in the sweep.
    function agree(f, mk; dense_call=dense_rule)
        integrated = dense_call === integration || f === IB.gemm! || f === IB.hemv!
        sweep && integrated && return
        view_call = sweep || integrated ? integration : dense_rule
        for mode in (Forward, Reverse)
            dense, views = mk(copy), mk(strided)
            dense_call(mode, f, dense)
            view_call(mode, f, views)
            for (a, b) in zip(dense, views)
                b isa Duplicated || continue
                @test b.val ≈ a.val rtol = 1e-12
                @test b.dval ≈ a.dval rtol = 1e-12
                @test padding_zero(b.val) && padding_zero(b.dval)
            end
        end
    end
    D(w, M, dM) = Duplicated(w(M), w(dM))
    function operands(T, m, n)
        r(dims...) = test_randn(rng, T, dims...)
        return (; A=r(m, n), dA=r(m, n), x=r(n), dx=r(n), y=r(m), dy=r(m),
                L=tril(r(n, n)) + 4I, dL=r(n, n), B=r(m, n), dB=r(m, n), C=r(m, m),
                dC=r(m, m))
    end
    # The layouts of the rules do not depend on the element type, and each
    # kernel takes one type to bound the compilation time of the item.
    (; A, dA, x, dx, y, dy, L, dL, B, dB, C, dC) = operands(Float64, 5, 4)
    agree(IB.axpy!, w -> (Const(0.5), D(w, x, dx), D(w, L[:, 1], dL[:, 1])))
    # The scalar result is consumed by another differentiated operation.
    agree((x, y, s) -> (s[1] = IB.dot(x, y); nothing),
          w -> (D(w, x, dx), D(w, L[:, 1], dL[:, 1]), D(w, [0.0], [1.0]));
          dense_call=integration)
    agree(IB.gemv!, w -> (Const('T'), Const(0.5), D(w, A, dA), D(w, y, dy),
                          Const(0.25), D(w, x, dx)))
    agree(IB.gemm!, w -> (Const('N'), Const('T'), Const(0.5), D(w, A, dA), D(w, B, dB),
                          Const(0.25), D(w, C, dC)))
    agree(IB.trsm!, w -> (Const('R'), Const('L'), Const('T'), Const('N'), Const(0.5),
                          D(w, L, dL), D(w, B, dB)))
    F, ipiv = copy(L') + I, zeros(Int, 4)
    IB.getrf!(F, ipiv)
    agree(IB.getrs!, w -> (Const('T'), D(w, F, dL), Const(ipiv), D(w, copy(B'), copy(dB'))))
    (; A, dA, x, dx, y, dy, L, dL, B, dB, C, dC) = operands(ComplexF64, 5, 4)
    agree(IB.trsv!, w -> (Const('L'), Const('C'), Const('N'), D(w, L, dL), D(w, x, dx)))
    agree(IB.gerc!, w -> (Const(0.5 - 0.25im), D(w, y, dy), D(w, x, dx), D(w, A, dA)))
    # The reverse rule of hemv! passes x and its shadow as one-column views.
    agree(IB.hemv!, w -> (Const('L'), Const(0.5), D(w, L, dL), D(w, x, dx), Const(0.25),
                          D(w, L[:, 2], dL[:, 2])))
    agree(IB.herk!, w -> (Const('U'), Const('N'), Const(0.5), D(w, B, dB), Const(0.25),
                          D(w, C, dC)))
    # A widened solve on Float16 views forms its tangent in a Float32 copy.
    agree(IB.trsv!, w -> (Const('L'), Const('N'), Const('N'),
                          D(w, Float16[1 0; 1 1], Float16[0 0; -1 0]),
                          D(w, Float16[4, 4], Float16[4, 1]),
                          Const(IB.Widened{Float32}(IB.Reference()))))
end
