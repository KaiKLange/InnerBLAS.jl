; Function Signature: vdot(Base.Val{2}, Base.Val{1}, InnerBLAS.UnitStride, InnerBLAS.ConjTrans, Array{Base.Complex{Float64}, 1}, Array{Base.Complex{Float64}, 1}, Int64)
define void @julia_vdot_5351(ptr noalias nocapture noundef nonnull sret([2 x double]) align 8 dereferenceable(16) %sret_return, ptr noundef nonnull align 8 dereferenceable(24) %"x::Array", ptr noundef nonnull align 8 dereferenceable(24) %"y::Array", i64 signext %"n::Int64") #0 {
guard_exit86:
  br label %L7

L7:                                               ; preds = %guard_exit91, %guard_exit86
  %.unbox = phi <2 x double> [ zeroinitializer, %guard_exit86 ], [ %28, %guard_exit91 ]
  %.unbox4 = phi <2 x double> [ zeroinitializer, %guard_exit86 ], [ %31, %guard_exit91 ]
  %value_phi = phi i64 [ 1, %guard_exit86 ], [ %32, %guard_exit91 ]
  %0 = add i64 %value_phi, 1
  %.not.not = icmp sgt i64 %0, %"n::Int64"
  br i1 %.not.not, label %pass, label %guard_exit91

L226:                                             ; preds = %L226.lr.ph, %L226
  %value_phi22176 = phi i64 [ %19, %L226.lr.ph ], [ %8, %L226 ]
  %value_phi19175 = phi double [ 0.000000e+00, %L226.lr.ph ], [ %7, %L226 ]
  %value_phi18174 = phi double [ 0.000000e+00, %L226.lr.ph ], [ %5, %L226 ]
  %memoryref_offset = shl i64 %value_phi22176, 4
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
  %4 = call double @llvm.fma.f64(double %.sroa.0146.0.copyload, double %.sroa.0.0.copyload, double %value_phi18174)
  %5 = call double @llvm.fma.f64(double %.sroa.5147.0.copyload, double %.sroa.5.0.copyload, double %4)
  %6 = call double @llvm.fma.f64(double %.sroa.0146.0.copyload, double %.sroa.5.0.copyload, double %value_phi19175)
  %7 = call double @llvm.fma.f64(double %2, double %.sroa.0.0.copyload, double %6)
  %8 = add i64 %value_phi22176, 1
  %.not172 = icmp sgt i64 %8, %"n::Int64"
  br i1 %.not172, label %L228, label %L226

L228:                                             ; preds = %pass, %L226
  %value_phi18.lcssa = phi double [ 0.000000e+00, %pass ], [ %5, %L226 ]
  %value_phi19.lcssa = phi double [ 0.000000e+00, %pass ], [ %7, %L226 ]
  %res.i169 = shufflevector <2 x double> %.unbox4, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i170 = shufflevector <2 x double> %.unbox4, <2 x double> poison, <1 x i32> <i32 1>
  %9 = fadd <1 x double> %res.i169, %res.i170
  %10 = extractelement <1 x double> %9, i64 0
  %res.i167 = shufflevector <2 x double> %.unbox, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i168 = shufflevector <2 x double> %.unbox, <2 x double> poison, <1 x i32> <i32 1>
  %11 = fadd <1 x double> %res.i167, %res.i168
  %12 = extractelement <1 x double> %11, i64 0
  %13 = fadd double %12, %value_phi18.lcssa
  %14 = fadd double %10, %value_phi19.lcssa
  store double %13, ptr %sret_return, align 8
  %"new::Complex.sroa.2.0.sret_return.sroa_idx" = getelementptr inbounds i8, ptr %sret_return, i64 8
  store double %14, ptr %"new::Complex.sroa.2.0.sret_return.sroa_idx", align 8
  ret void

pass:                                             ; preds = %L7
  %15 = add nsw i64 %"n::Int64", 1
  %16 = sub i64 %15, %value_phi
  %17 = sdiv i64 %16, 2
  %18 = shl nsw i64 %17, 1
  %19 = add i64 %18, %value_phi
  %.not172173 = icmp sgt i64 %19, %"n::Int64"
  br i1 %.not172173, label %L228, label %L226.lr.ph

L226.lr.ph:                                       ; preds = %pass
  %memoryref_data = load ptr, ptr %"x::Array", align 8
  %memoryref_data27 = load ptr, ptr %"y::Array", align 8
  br label %L226

guard_exit91:                                     ; preds = %L7
  %20 = load ptr, ptr %"x::Array", align 8
  %21 = shl i64 %value_phi, 4
  %22 = getelementptr i8, ptr %20, i64 %21
  %23 = getelementptr i8, ptr %22, i64 -16
  %res.i = load <4 x double>, ptr %23, align 8
  %res.i156 = shufflevector <4 x double> %res.i, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i157 = shufflevector <4 x double> %res.i, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %24 = load ptr, ptr %"y::Array", align 8
  %25 = getelementptr i8, ptr %24, i64 %21
  %26 = getelementptr i8, ptr %25, i64 -16
  %res.i158 = load <4 x double>, ptr %26, align 8
  %res.i159 = shufflevector <4 x double> %res.i158, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i160 = shufflevector <4 x double> %res.i158, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %27 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i156, <2 x double> %res.i159, <2 x double> %.unbox)
  %28 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i157, <2 x double> %res.i160, <2 x double> %27)
  %29 = fneg <2 x double> %res.i157
  %30 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i156, <2 x double> %res.i160, <2 x double> %.unbox4)
  %31 = call <2 x double> @llvm.fma.v2f64(<2 x double> %29, <2 x double> %res.i159, <2 x double> %30)
  %32 = add i64 %value_phi, 2
  br label %L7
}
