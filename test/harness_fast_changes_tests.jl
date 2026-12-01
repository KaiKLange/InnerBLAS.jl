@testsetup module FastChangesHarness
include(joinpath(@__DIR__, "..", "bench", "fast_changes.jl"))
end

@testitem "harness: changed Fast studies validate outputs and allocate nothing" tags = [:sweep, :other, :allocation] setup = [FastChangesHarness] begin
    const H=FastChangesHarness
    for T in (Float32,Float64,ComplexF32,ComplexF64)
        groups=(H.changed_symv(T;sizes=(7,)),
                H.changed_triangular(T;sizes=(65,),strides=(1,)),
                H.changed_batch(T;shapes=((17,17),),batches=(4,)),
                H.changed_gemm(T;shapes=((3,2,256),)),
                H.changed_trsm(T;shapes=((512,32),)),
                H.changed_lu(T;shapes=((17,17),)),
                H.changed_potri(T;sizes=(17,)),
                H.changed_qr(T;shapes=((512,7),)))
        for group in groups, c in group
            @test c.check()["check_passed"]
            @test H.trial_allocated(c)==0
        end
    end
end
