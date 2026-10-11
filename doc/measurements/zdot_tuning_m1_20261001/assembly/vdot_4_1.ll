; Function Signature: vdot(Base.Val{4}, Base.Val{1}, InnerBLAS.UnitStride, InnerBLAS.ConjTrans, Array{Base.Complex{Float64}, 1}, Array{Base.Complex{Float64}, 1}, Int64)
define void @julia_vdot_4425(ptr noalias nocapture noundef nonnull sret([2 x double]) align 8 dereferenceable(16) %sret_return, ptr noundef nonnull align 8 dereferenceable(24) %"x::Array", ptr noundef nonnull align 8 dereferenceable(24) %"y::Array", i64 signext %"n::Int64") #0 {
guard_exit86:
  br label %L7

L7:                                               ; preds = %guard_exit91, %guard_exit86
  %.unbox = phi <4 x double> [ zeroinitializer, %guard_exit86 ], [ %30, %guard_exit91 ]
  %.unbox4 = phi <4 x double> [ zeroinitializer, %guard_exit86 ], [ %33, %guard_exit91 ]
  %value_phi = phi i64 [ 1, %guard_exit86 ], [ %34, %guard_exit91 ]
  %0 = add i64 %value_phi, 3
  %.not.not = icmp sgt i64 %0, %"n::Int64"
  br i1 %.not.not, label %pass, label %guard_exit91

L234:                                             ; preds = %L234.lr.ph, %L234
  %value_phi22180 = phi i64 [ %21, %L234.lr.ph ], [ %8, %L234 ]
  %value_phi19179 = phi double [ 0.000000e+00, %L234.lr.ph ], [ %7, %L234 ]
  %value_phi18178 = phi double [ 0.000000e+00, %L234.lr.ph ], [ %5, %L234 ]
  %memoryref_offset = shl i64 %value_phi22180, 4
  %1 = getelementptr i8, ptr %memoryref_data, i64 %memoryref_offset
  %memoryref_data24 = getelementptr i8, ptr %1, i64 -16
  %.sroa.0146.0.copyload = load double, ptr %memoryref_data24, align 8
  %.sroa.5147.0.memoryref_data24.sroa_idx = getelementptr i8, ptr %1, i64 -8
  %.sroa.5147.0.copyload = load double, ptr %.sroa.5147.0.memoryref_data24.sroa_idx, align 8
  %2 = fneg double %.sroa.5147.0.copyload
  %3 = getelementptr i8, ptr %memoryref_data27, i64 %memoryref_offset
  %memoryref_data35 = getelementptr i8, ptr %3, i64 -16
  %.sroa.0.0.copyload = load double, ptr %memoryref_data35, align 8
  %.sroa.5.0.memoryref_data35.sroa_idx = getelementptr i8, ptr %3, i64 -8
  %.sroa.5.0.copyload = load double, ptr %.sroa.5.0.memoryref_data35.sroa_idx, align 8
  %4 = call double @llvm.fma.f64(double %.sroa.0146.0.copyload, double %.sroa.0.0.copyload, double %value_phi18178)
  %5 = call double @llvm.fma.f64(double %.sroa.5147.0.copyload, double %.sroa.5.0.copyload, double %4)
  %6 = call double @llvm.fma.f64(double %.sroa.0146.0.copyload, double %.sroa.5.0.copyload, double %value_phi19179)
  %7 = call double @llvm.fma.f64(double %2, double %.sroa.0.0.copyload, double %6)
  %8 = add i64 %value_phi22180, 1
  %.not176 = icmp sgt i64 %8, %"n::Int64"
  br i1 %.not176, label %L236, label %L234

L236:                                             ; preds = %pass, %L234
  %value_phi18.lcssa = phi double [ 0.000000e+00, %pass ], [ %5, %L234 ]
  %value_phi19.lcssa = phi double [ 0.000000e+00, %pass ], [ %7, %L234 ]
  %res.i171 = shufflevector <4 x double> %.unbox4, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i172 = shufflevector <4 x double> %.unbox4, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %9 = fadd <2 x double> %res.i171, %res.i172
  %res.i173 = shufflevector <2 x double> %9, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i174 = shufflevector <2 x double> %9, <2 x double> poison, <1 x i32> <i32 1>
  %10 = fadd <1 x double> %res.i173, %res.i174
  %11 = extractelement <1 x double> %10, i64 0
  %res.i167 = shufflevector <4 x double> %.unbox, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i168 = shufflevector <4 x double> %.unbox, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %12 = fadd <2 x double> %res.i167, %res.i168
  %res.i169 = shufflevector <2 x double> %12, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i170 = shufflevector <2 x double> %12, <2 x double> poison, <1 x i32> <i32 1>
  %13 = fadd <1 x double> %res.i169, %res.i170
  %14 = extractelement <1 x double> %13, i64 0
  %15 = fadd double %14, %value_phi18.lcssa
  %16 = fadd double %11, %value_phi19.lcssa
  store double %15, ptr %sret_return, align 8
  %"new::Complex.sroa.2.0.sret_return.sroa_idx" = getelementptr inbounds i8, ptr %sret_return, i64 8
  store double %16, ptr %"new::Complex.sroa.2.0.sret_return.sroa_idx", align 8
  ret void

pass:                                             ; preds = %L7
  %17 = add nsw i64 %"n::Int64", 1
  %18 = sub i64 %17, %value_phi
  %19 = sdiv i64 %18, 4
  %20 = shl nsw i64 %19, 2
  %21 = add i64 %20, %value_phi
  %.not176177 = icmp sgt i64 %21, %"n::Int64"
  br i1 %.not176177, label %L236, label %L234.lr.ph

L234.lr.ph:                                       ; preds = %pass
  %memoryref_data = load ptr, ptr %"x::Array", align 8
  %memoryref_data27 = load ptr, ptr %"y::Array", align 8
  br label %L234

guard_exit91:                                     ; preds = %L7
  %22 = load ptr, ptr %"x::Array", align 8
  %23 = shl i64 %value_phi, 4
  %24 = getelementptr i8, ptr %22, i64 %23
  %25 = getelementptr i8, ptr %24, i64 -16
  %res.i = load <8 x double>, ptr %25, align 8
  %res.i156 = shufflevector <8 x double> %res.i, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i157 = shufflevector <8 x double> %res.i, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %26 = load ptr, ptr %"y::Array", align 8
  %27 = getelementptr i8, ptr %26, i64 %23
  %28 = getelementptr i8, ptr %27, i64 -16
  %res.i158 = load <8 x double>, ptr %28, align 8
  %res.i159 = shufflevector <8 x double> %res.i158, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i160 = shufflevector <8 x double> %res.i158, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %29 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i156, <4 x double> %res.i159, <4 x double> %.unbox)
  %30 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i157, <4 x double> %res.i160, <4 x double> %29)
  %31 = fneg <4 x double> %res.i157
  %32 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i156, <4 x double> %res.i160, <4 x double> %.unbox4)
  %33 = call <4 x double> @llvm.fma.v4f64(<4 x double> %31, <4 x double> %res.i159, <4 x double> %32)
  %34 = add i64 %value_phi, 4
  br label %L7
}
