@testitem "Aqua" begin
    using Aqua
    Aqua.test_all(InnerBLAS)
    @test isempty(Docs.undocumented_names(InnerBLAS))
end
