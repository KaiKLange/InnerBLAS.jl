; Function Signature: kwcall(NamedTuple{(:seconds,), Tuple{Float64}}, typeof(Main.time_case), Main.AlgorithmBackend{InnerBLAS.Vectorized{4, 2}}, Main.Case{Main.AxpbyKernel, Base.Complex{Float64}, Base.Complex{Float64}, Base.Complex{Float64}}, NamedTuple{(:x, :y, :y0), Tuple{Array{Base.Complex{Float64}, 1}, Array{Base.Complex{Float64}, 1}, Array{Base.Complex{Float64}, 1}}})
define void @julia_time_case_6373(ptr noalias nocapture noundef nonnull sret({ double, double, i64, ptr, i64, i64, i8 }) align 8 dereferenceable(56) %sret_return, ptr noalias nocapture noundef nonnull align 8 dereferenceable(8) %return_roots, ptr nocapture noundef nonnull readonly align 8 dereferenceable(8) %"#2::NamedTuple", ptr nocapture noundef nonnull readonly align 8 dereferenceable(64) %"c::Case", ptr nocapture noundef nonnull readonly align 8 dereferenceable(24) %"ops::NamedTuple") #0 {
top:
  %sret_box = alloca [7 x i64], align 8
  %0 = alloca ptr, align 8
  store i64 0, ptr %0, align 8
  %"#2::NamedTuple.unbox" = load double, ptr %"#2::NamedTuple", align 8
  call void @"j_#time_case#152_6376"(ptr noalias nocapture noundef nonnull sret({ double, double, i64, ptr, i64, i64, i8 }) align 8 %sret_box, ptr noalias nocapture noundef nonnull %0, double %"#2::NamedTuple.unbox", i8 zeroext 0, ptr nocapture nonnull readonly %"c::Case", ptr nocapture nonnull readonly %"ops::NamedTuple")
  %1 = load ptr, ptr %0, align 8
  call void @llvm.memcpy.p0.p0.i64(ptr noundef nonnull align 8 dereferenceable(56) %sret_return, ptr noundef nonnull align 8 dereferenceable(56) %sret_box, i64 56, i1 false)
  store ptr %1, ptr %return_roots, align 8
  ret void
}
