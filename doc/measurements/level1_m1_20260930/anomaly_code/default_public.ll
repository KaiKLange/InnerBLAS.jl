; Function Signature: axpby!(Base.Complex{Float64}, Array{Base.Complex{Float64}, 1}, Base.Complex{Float64}, Array{Base.Complex{Float64}, 1})
define nonnull ptr @"julia_axpby!_6157"(ptr nocapture noundef nonnull readonly align 8 dereferenceable(16) %"\CE\B1::Complex", ptr noundef nonnull align 8 dereferenceable(24) %"x::Array", ptr nocapture noundef nonnull readonly align 8 dereferenceable(16) %"\CE\B2::Complex", ptr noundef nonnull align 8 dereferenceable(24) %"y::Array") #0 {
top:
  %0 = call nonnull ptr @"j_axpby!_6159"(ptr nocapture nonnull readonly %"\CE\B1::Complex", ptr nonnull %"x::Array", ptr nocapture nonnull readonly %"\CE\B2::Complex", ptr nonnull %"y::Array")
  ret ptr %0
}
