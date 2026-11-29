include(joinpath(pwd(),"bench","matrix_callers.jl"))

function frozen_shapes(T)
    @assert T === ComplexF32
    shipped=IB.gemm_profile(T,:neon).bysize
    # Change a single orientation at a time through the operation flags.
    fitted=IB.BySize(shipped.unpacked,shipped.packed;
        a_columns=IB.PackThreshold(32,48,0,64000),
        a_rows=IB.PackThreshold(32,24,0,64000),
        both=IB.PackThreshold(48,24,0,0),shipped.trsm,shipped.trsm_transposed,
        shipped.rank_k,shipped.rank_k_transposed,shipped.rank_k_small,shipped.strides)
    return (FocusVariant("shipped",shipped,true),FocusVariant("frozen",fitted,true))
end

function fresh_shapes(T)
    # None of these matrices is on the fit grid. Include cases on both
    # sides of each new shape cutoff and very short inner dimensions.
    list=Case[]
    for (m,n,k) in ((31,49,47),(32,47,49),(33,49,39),(33,49,41),(65,63,63),
                    (129,257,17),(257,513,9))
        push!(list,Case(GemmKernel('N','N',k),T,m,n;alpha=0.7,beta=-0.3))
    end
    for (m,n,k) in ((31,25,89),(33,23,87),(33,25,77),(33,25,79),(47,25,67),
                    (49,25,65),(129,511,11))
        push!(list,Case(GemmKernel('T','N',k),T,m,n;alpha=0.7,beta=-0.3))
    end
    for (m,n,k) in ((23,49,65),(25,47,65),(25,49,65),(25,49,5),(129,31,65),
                    (127,49,257),(129,193,13),(129,513,11))
        push!(list,Case(GemmKernel('T','T',k),T,m,n;alpha=0.7,beta=-0.3))
    end
    return list
end

matrix_callers_main(ARGS;make_cases=fresh_shapes,make_variants=frozen_shapes,
                    suite="m1-complexf32-neon-heldout",rounds=16)
