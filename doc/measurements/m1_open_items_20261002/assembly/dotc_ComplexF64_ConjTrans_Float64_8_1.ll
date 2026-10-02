; Function Signature: vdot(Base.Val{8}, Base.Val{1}, InnerBLAS.UnitStride, InnerBLAS.ConjTrans, Array{Base.Complex{Float64}, 1}, Array{Base.Complex{Float64}, 1}, Int64)
define void @julia_vdot_3837(ptr noalias nocapture noundef nonnull sret([2 x double]) align 8 dereferenceable(16) %sret_return, ptr noundef nonnull align 8 dereferenceable(24) %"x::Array", ptr noundef nonnull align 8 dereferenceable(24) %"y::Array", i64 signext %"n::Int64") #0 {
top:
  %.not91 = icmp slt i64 %"n::Int64", 8
  br i1 %.not91, label %pass, label %L70.lr.ph

L70.lr.ph:                                        ; preds = %top
  %0 = load ptr, ptr %"x::Array", align 8
  %invariant.gep = getelementptr i8, ptr %0, i64 -16
  %1 = load ptr, ptr %"y::Array", align 8
  %invariant.gep103 = getelementptr i8, ptr %1, i64 -16
  br label %L70

L70:                                              ; preds = %L70, %L70.lr.ph
  %value_phi1494 = phi i64 [ 1, %L70.lr.ph ], [ %8, %L70 ]
  %value_phi1293 = phi <8 x double> [ zeroinitializer, %L70.lr.ph ], [ %4, %L70 ]
  %value_phi592 = phi <8 x double> [ zeroinitializer, %L70.lr.ph ], [ %7, %L70 ]
  %2 = shl i64 %value_phi1494, 4
  %gep = getelementptr i8, ptr %invariant.gep, i64 %2
  %res.i = load <16 x double>, ptr %gep, align 8
  %res.i66 = shufflevector <16 x double> %res.i, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i67 = shufflevector <16 x double> %res.i, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %gep104 = getelementptr i8, ptr %invariant.gep103, i64 %2
  %res.i68 = load <16 x double>, ptr %gep104, align 8
  %res.i69 = shufflevector <16 x double> %res.i68, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i70 = shufflevector <16 x double> %res.i68, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %3 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i66, <8 x double> %res.i69, <8 x double> %value_phi1293)
  %4 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i67, <8 x double> %res.i70, <8 x double> %3)
  %5 = fneg <8 x double> %res.i67
  %6 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i66, <8 x double> %res.i70, <8 x double> %value_phi592)
  %7 = call <8 x double> @llvm.fma.v8f64(<8 x double> %5, <8 x double> %res.i69, <8 x double> %6)
  %8 = add i64 %value_phi1494, 8
  %9 = add i64 %value_phi1494, 15
  %.not = icmp sgt i64 %9, %"n::Int64"
  br i1 %.not, label %pass, label %L70

L241:                                             ; preds = %L241.lr.ph, %L241
  %value_phi33100 = phi i64 [ %32, %L241.lr.ph ], [ %17, %L241 ]
  %value_phi3099 = phi double [ 0.000000e+00, %L241.lr.ph ], [ %16, %L241 ]
  %value_phi2998 = phi double [ 0.000000e+00, %L241.lr.ph ], [ %14, %L241 ]
  %memoryref_offset = shl i64 %value_phi33100, 4
  %10 = getelementptr i8, ptr %memoryref_data, i64 %memoryref_offset
  %memoryref_data35 = getelementptr i8, ptr %10, i64 -16
  %.sroa.064.0.copyload = load double, ptr %memoryref_data35, align 8
  %.sroa.565.0.memoryref_data35.sroa_idx = getelementptr i8, ptr %10, i64 -8
  %.sroa.565.0.copyload = load double, ptr %.sroa.565.0.memoryref_data35.sroa_idx, align 8
  %11 = fneg double %.sroa.565.0.copyload
  %12 = getelementptr i8, ptr %memoryref_data38, i64 %memoryref_offset
  %memoryref_data46 = getelementptr i8, ptr %12, i64 -16
  %.sroa.0.0.copyload = load double, ptr %memoryref_data46, align 8
  %.sroa.5.0.memoryref_data46.sroa_idx = getelementptr i8, ptr %12, i64 -8
  %.sroa.5.0.copyload = load double, ptr %.sroa.5.0.memoryref_data46.sroa_idx, align 8
  %13 = call double @llvm.fma.f64(double %.sroa.064.0.copyload, double %.sroa.0.0.copyload, double %value_phi2998)
  %14 = call double @llvm.fma.f64(double %.sroa.565.0.copyload, double %.sroa.5.0.copyload, double %13)
  %15 = call double @llvm.fma.f64(double %.sroa.064.0.copyload, double %.sroa.5.0.copyload, double %value_phi3099)
  %16 = call double @llvm.fma.f64(double %11, double %.sroa.0.0.copyload, double %15)
  %17 = add i64 %value_phi33100, 1
  %.not90 = icmp sgt i64 %17, %"n::Int64"
  br i1 %.not90, label %L243, label %L241

L243:                                             ; preds = %pass, %L241
  %value_phi29.lcssa = phi double [ 0.000000e+00, %pass ], [ %14, %L241 ]
  %value_phi30.lcssa = phi double [ 0.000000e+00, %pass ], [ %16, %L241 ]
  %res.i83 = shufflevector <8 x double> %value_phi5.lcssa, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i84 = shufflevector <8 x double> %value_phi5.lcssa, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %18 = fadd <4 x double> %res.i83, %res.i84
  %res.i85 = shufflevector <4 x double> %18, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i86 = shufflevector <4 x double> %18, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %19 = fadd <2 x double> %res.i85, %res.i86
  %res.i87 = shufflevector <2 x double> %19, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i88 = shufflevector <2 x double> %19, <2 x double> poison, <1 x i32> <i32 1>
  %20 = fadd <1 x double> %res.i87, %res.i88
  %21 = extractelement <1 x double> %20, i64 0
  %res.i77 = shufflevector <8 x double> %value_phi12.lcssa, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i78 = shufflevector <8 x double> %value_phi12.lcssa, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %22 = fadd <4 x double> %res.i77, %res.i78
  %res.i79 = shufflevector <4 x double> %22, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i80 = shufflevector <4 x double> %22, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %23 = fadd <2 x double> %res.i79, %res.i80
  %res.i81 = shufflevector <2 x double> %23, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i82 = shufflevector <2 x double> %23, <2 x double> poison, <1 x i32> <i32 1>
  %24 = fadd <1 x double> %res.i81, %res.i82
  %25 = extractelement <1 x double> %24, i64 0
  %26 = fadd double %25, %value_phi29.lcssa
  %27 = fadd double %21, %value_phi30.lcssa
  store double %26, ptr %sret_return, align 8
  %"new::Complex.sroa.2.0.sret_return.sroa_idx" = getelementptr inbounds i8, ptr %sret_return, i64 8
  store double %27, ptr %"new::Complex.sroa.2.0.sret_return.sroa_idx", align 8
  ret void

pass:                                             ; preds = %L70, %top
  %value_phi5.lcssa = phi <8 x double> [ zeroinitializer, %top ], [ %7, %L70 ]
  %value_phi12.lcssa = phi <8 x double> [ zeroinitializer, %top ], [ %4, %L70 ]
  %value_phi14.lcssa = phi i64 [ 1, %top ], [ %8, %L70 ]
  %28 = add nsw i64 %"n::Int64", 1
  %29 = sub i64 %28, %value_phi14.lcssa
  %30 = sdiv i64 %29, 8
  %31 = shl nsw i64 %30, 3
  %32 = add i64 %31, %value_phi14.lcssa
  %.not9097 = icmp sgt i64 %32, %"n::Int64"
  br i1 %.not9097, label %L243, label %L241.lr.ph

L241.lr.ph:                                       ; preds = %pass
  %memoryref_data = load ptr, ptr %"x::Array", align 8
  %memoryref_data38 = load ptr, ptr %"y::Array", align 8
  br label %L241
}
