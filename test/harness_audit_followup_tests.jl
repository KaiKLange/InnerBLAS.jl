@testsetup module AuditFollowup
include(joinpath(@__DIR__,"..","bench","audit_followup.jl"))
end

@testitem "harness: audit followups validate layouts and restore outputs" tags = [:other, :allocation] setup=[AuditFollowup] begin
    const H=AuditFollowup
    H.BLAS.set_num_threads(1)
    for T in (Float64,ComplexF32)
        pairs=[H.audit_routes(T;shapes=((7,5,256),),layouts=((2,1,0),(1,2,3)));
               H.audit_symv(T;sizes=(7,),strides=(1,2));
               H.audit_trsm(T;orders=(9,),widths=(3,),strides=(1,2))]
        @test allunique(p.label for p in pairs)
        for p in pairs,t in p.trials
            @testset "$(p.label) $(t.fields["variant"])" begin
            @test t.check()["check_passed"]
            @test H.trial_allocated(t)==0
            @test t.check()["check_passed"]
            end
        end
    end
end

@testitem "harness: audit batch boundaries restore valid outputs" tags = [:other, :allocation] setup = [AuditFollowup] begin
    const H = AuditFollowup
    pairs = H.audit_batches(Float32)
    @test length(pairs) == 24
    @test allunique(p.label for p in pairs)
    for p in pairs, t in p.trials
        @test t.check()["check_passed"]
        @test H.trial_allocated(t) == 0
    end
end

@testitem "harness: audit routes accept an explicit cutoff" tags = [:other, :allocation] setup = [AuditFollowup] begin
    const H = AuditFollowup
    policy = H.IB.Fast(gemm_dots_max=16)
    pairs = H.audit_routes(ComplexF32; shapes=((7,5,256),(16,17,513)),
                          layouts=((1,2,0),), policy)
    for p in pairs, t in p.trials
        @test t.check()["check_passed"]
        @test H.trial_allocated(t) == 0
    end
end
