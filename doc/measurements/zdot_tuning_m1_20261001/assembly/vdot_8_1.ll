; Function Signature: vdot(Base.Val{8}, Base.Val{1}, InnerBLAS.UnitStride, InnerBLAS.ConjTrans, Array{Base.Complex{Float64}, 1}, Array{Base.Complex{Float64}, 1}, Int64)
define void @julia_vdot_3592(ptr noalias nocapture noundef nonnull sret([2 x double]) align 8 dereferenceable(16) %sret_return, ptr noundef nonnull align 8 dereferenceable(24) %"x::Array", ptr noundef nonnull align 8 dereferenceable(24) %"y::Array", i64 signext %"n::Int64") #0 {
guard_exit86:
  br label %L7

L7:                                               ; preds = %guard_exit91, %guard_exit86
  %.unbox = phi <8 x double> [ zeroinitializer, %guard_exit86 ], [ %32, %guard_exit91 ]
  %.unbox4 = phi <8 x double> [ zeroinitializer, %guard_exit86 ], [ %35, %guard_exit91 ]
  %value_phi = phi i64 [ 1, %guard_exit86 ], [ %36, %guard_exit91 ]
  %0 = add i64 %value_phi, 7
  %.not.not = icmp sgt i64 %0, %"n::Int64"
  br i1 %.not.not, label %pass, label %guard_exit91

L242:                                             ; preds = %L242.lr.ph, %L242
  %value_phi22184 = phi i64 [ %23, %L242.lr.ph ], [ %8, %L242 ]
  %value_phi19183 = phi double [ 0.000000e+00, %L242.lr.ph ], [ %7, %L242 ]
  %value_phi18182 = phi double [ 0.000000e+00, %L242.lr.ph ], [ %5, %L242 ]
  %memoryref_offset = shl i64 %value_phi22184, 4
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
  %4 = call double @llvm.fma.f64(double %.sroa.0146.0.copyload, double %.sroa.0.0.copyload, double %value_phi18182)
  %5 = call double @llvm.fma.f64(double %.sroa.5147.0.copyload, double %.sroa.5.0.copyload, double %4)
  %6 = call double @llvm.fma.f64(double %.sroa.0146.0.copyload, double %.sroa.5.0.copyload, double %value_phi19183)
  %7 = call double @llvm.fma.f64(double %2, double %.sroa.0.0.copyload, double %6)
  %8 = add i64 %value_phi22184, 1
  %.not180 = icmp sgt i64 %8, %"n::Int64"
  br i1 %.not180, label %L244, label %L242

L244:                                             ; preds = %pass, %L242
  %value_phi18.lcssa = phi double [ 0.000000e+00, %pass ], [ %5, %L242 ]
  %value_phi19.lcssa = phi double [ 0.000000e+00, %pass ], [ %7, %L242 ]
  %res.i173 = shufflevector <8 x double> %.unbox4, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i174 = shufflevector <8 x double> %.unbox4, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %9 = fadd <4 x double> %res.i173, %res.i174
  %res.i175 = shufflevector <4 x double> %9, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i176 = shufflevector <4 x double> %9, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %10 = fadd <2 x double> %res.i175, %res.i176
  %res.i177 = shufflevector <2 x double> %10, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i178 = shufflevector <2 x double> %10, <2 x double> poison, <1 x i32> <i32 1>
  %11 = fadd <1 x double> %res.i177, %res.i178
  %12 = extractelement <1 x double> %11, i64 0
  %res.i167 = shufflevector <8 x double> %.unbox, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i168 = shufflevector <8 x double> %.unbox, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %13 = fadd <4 x double> %res.i167, %res.i168
  %res.i169 = shufflevector <4 x double> %13, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i170 = shufflevector <4 x double> %13, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %14 = fadd <2 x double> %res.i169, %res.i170
  %res.i171 = shufflevector <2 x double> %14, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i172 = shufflevector <2 x double> %14, <2 x double> poison, <1 x i32> <i32 1>
  %15 = fadd <1 x double> %res.i171, %res.i172
  %16 = extractelement <1 x double> %15, i64 0
  %17 = fadd double %16, %value_phi18.lcssa
  %18 = fadd double %12, %value_phi19.lcssa
  store double %17, ptr %sret_return, align 8
  %"new::Complex.sroa.2.0.sret_return.sroa_idx" = getelementptr inbounds i8, ptr %sret_return, i64 8
  store double %18, ptr %"new::Complex.sroa.2.0.sret_return.sroa_idx", align 8
  ret void

pass:                                             ; preds = %L7
  %19 = add nsw i64 %"n::Int64", 1
  %20 = sub i64 %19, %value_phi
  %21 = sdiv i64 %20, 8
  %22 = shl nsw i64 %21, 3
  %23 = add i64 %22, %value_phi
  %.not180181 = icmp sgt i64 %23, %"n::Int64"
  br i1 %.not180181, label %L244, label %L242.lr.ph

L242.lr.ph:                                       ; preds = %pass
  %memoryref_data = load ptr, ptr %"x::Array", align 8
  %memoryref_data27 = load ptr, ptr %"y::Array", align 8
  br label %L242

guard_exit91:                                     ; preds = %L7
  %24 = load ptr, ptr %"x::Array", align 8
  %25 = shl i64 %value_phi, 4
  %26 = getelementptr i8, ptr %24, i64 %25
  %27 = getelementptr i8, ptr %26, i64 -16
  %res.i = load <16 x double>, ptr %27, align 8
  %res.i156 = shufflevector <16 x double> %res.i, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i157 = shufflevector <16 x double> %res.i, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %28 = load ptr, ptr %"y::Array", align 8
  %29 = getelementptr i8, ptr %28, i64 %25
  %30 = getelementptr i8, ptr %29, i64 -16
  %res.i158 = load <16 x double>, ptr %30, align 8
  %res.i159 = shufflevector <16 x double> %res.i158, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i160 = shufflevector <16 x double> %res.i158, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %31 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i156, <8 x double> %res.i159, <8 x double> %.unbox)
  %32 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i157, <8 x double> %res.i160, <8 x double> %31)
  %33 = fneg <8 x double> %res.i157
  %34 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i156, <8 x double> %res.i160, <8 x double> %.unbox4)
  %35 = call <8 x double> @llvm.fma.v8f64(<8 x double> %33, <8 x double> %res.i159, <8 x double> %34)
  %36 = add i64 %value_phi, 8
  br label %L7
}
