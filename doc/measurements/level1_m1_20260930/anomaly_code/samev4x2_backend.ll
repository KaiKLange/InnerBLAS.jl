; Function Signature: bl_axpby!(Main.AlgorithmBackend{InnerBLAS.Vectorized{4, 2}}, Base.Complex{Float64}, Array{Base.Complex{Float64}, 1}, Base.Complex{Float64}, Array{Base.Complex{Float64}, 1})
define nonnull ptr @"julia_bl_axpby!_6358"(ptr nocapture noundef nonnull readonly align 8 dereferenceable(16) %"a::Complex", ptr noundef nonnull align 8 dereferenceable(24) %"x::Array", ptr nocapture noundef nonnull readonly align 8 dereferenceable(16) %"d::Complex", ptr noundef nonnull align 8 dereferenceable(24) %"y::Array") #0 {
top:
  %0 = call nonnull ptr @"j_axpby!_6360"(ptr nocapture nonnull readonly %"a::Complex", ptr nonnull %"x::Array", ptr nocapture nonnull readonly %"d::Complex", ptr nonnull %"y::Array")
  ret ptr %0
}
