; Function Signature: call!(Main.AlgorithmBackend{InnerBLAS.Vectorized{4, 2}}, Main.Case{Main.AxpbyKernel, Base.Complex{Float64}, Base.Complex{Float64}, Base.Complex{Float64}}, NamedTuple{(:x, :y, :y0), Tuple{Array{Base.Complex{Float64}, 1}, Array{Base.Complex{Float64}, 1}, Array{Base.Complex{Float64}, 1}}})
define nonnull ptr @"julia_call!_6352"(ptr nocapture noundef nonnull readonly align 8 dereferenceable(64) %"c::Case", ptr nocapture noundef nonnull readonly align 8 dereferenceable(24) %"ops::NamedTuple") #0 {
top:
  %"c::Case.alpha_ptr" = getelementptr inbounds i8, ptr %"c::Case", i64 32
  %"ops::NamedTuple.x" = load atomic ptr, ptr %"ops::NamedTuple" unordered, align 8
  %"c::Case.beta_ptr" = getelementptr inbounds i8, ptr %"c::Case", i64 48
  %"ops::NamedTuple.y_ptr" = getelementptr inbounds i8, ptr %"ops::NamedTuple", i64 8
  %"ops::NamedTuple.y" = load atomic ptr, ptr %"ops::NamedTuple.y_ptr" unordered, align 8
  %0 = call nonnull ptr @"j_axpby!_6354"(ptr nocapture nonnull readonly %"c::Case.alpha_ptr", ptr nonnull %"ops::NamedTuple.x", ptr nocapture nonnull readonly %"c::Case.beta_ptr", ptr nonnull %"ops::NamedTuple.y")
  ret ptr %0
}
