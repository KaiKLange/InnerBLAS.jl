; Function Signature: vdot(Base.Val{8}, Base.Val{1}, InnerBLAS.UnitStride, InnerBLAS.ConjTrans, Base.SubArray{Base.Complex{Float64}, 1, Array{Base.Complex{Float64}, 1}, Tuple{Base.UnitRange{Int64}}, true}, Base.SubArray{Base.Complex{Float64}, 1, Array{Base.Complex{Float64}, 1}, Tuple{Base.UnitRange{Int64}}, true}, Int64)
define void @julia_vdot_6773(ptr noalias nocapture noundef nonnull sret([2 x double]) align 8 dereferenceable(16) %sret_return, ptr nocapture noundef nonnull readonly align 8 dereferenceable(40) %"x::SubArray", ptr nocapture readonly %.roots.x, ptr nocapture noundef nonnull readonly align 8 dereferenceable(40) %"y::SubArray", ptr nocapture readonly %.roots.y, i64 signext %"n::Int64") #0 {
top:
  %0 = load ptr, ptr %.roots.x, align 8
  %1 = load ptr, ptr %.roots.y, align 8
  %.not107 = icmp slt i64 %"n::Int64", 8
  br i1 %.not107, label %pass, label %L76.lr.ph

L76.lr.ph:                                        ; preds = %top
  %2 = getelementptr inbounds i8, ptr %"x::SubArray", i64 24
  %.unbox = load i64, ptr %2, align 8
  %3 = getelementptr inbounds i8, ptr %"y::SubArray", i64 24
  %.unbox15 = load i64, ptr %3, align 8
  %4 = load ptr, ptr %0, align 8
  %invariant.gep = getelementptr i8, ptr %4, i64 -16
  %5 = load ptr, ptr %1, align 8
  %invariant.gep119 = getelementptr i8, ptr %5, i64 -16
  br label %L76

L76:                                              ; preds = %L76, %L76.lr.ph
  %value_phi14110 = phi i64 [ 1, %L76.lr.ph ], [ %15, %L76 ]
  %value_phi12109 = phi <8 x double> [ zeroinitializer, %L76.lr.ph ], [ %11, %L76 ]
  %value_phi5108 = phi <8 x double> [ zeroinitializer, %L76.lr.ph ], [ %14, %L76 ]
  %6 = add i64 %.unbox, %value_phi14110
  %7 = shl i64 %6, 4
  %gep = getelementptr i8, ptr %invariant.gep, i64 %7
  %res.i = load <16 x double>, ptr %gep, align 8
  %res.i82 = shufflevector <16 x double> %res.i, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i83 = shufflevector <16 x double> %res.i, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %8 = add i64 %.unbox15, %value_phi14110
  %9 = shl i64 %8, 4
  %gep120 = getelementptr i8, ptr %invariant.gep119, i64 %9
  %res.i84 = load <16 x double>, ptr %gep120, align 8
  %res.i85 = shufflevector <16 x double> %res.i84, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i86 = shufflevector <16 x double> %res.i84, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %10 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i82, <8 x double> %res.i85, <8 x double> %value_phi12109)
  %11 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i83, <8 x double> %res.i86, <8 x double> %10)
  %12 = fneg <8 x double> %res.i83
  %13 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i82, <8 x double> %res.i86, <8 x double> %value_phi5108)
  %14 = call <8 x double> @llvm.fma.v8f64(<8 x double> %12, <8 x double> %res.i85, <8 x double> %13)
  %15 = add i64 %value_phi14110, 8
  %16 = add i64 %value_phi14110, 15
  %.not = icmp sgt i64 %16, %"n::Int64"
  br i1 %.not, label %pass, label %L76

L297:                                             ; preds = %L297.lr.ph, %L297
  %value_phi37116 = phi i64 [ %41, %L297.lr.ph ], [ %26, %L297 ]
  %value_phi34115 = phi double [ 0.000000e+00, %L297.lr.ph ], [ %25, %L297 ]
  %value_phi33114 = phi double [ 0.000000e+00, %L297.lr.ph ], [ %23, %L297 ]
  %17 = add i64 %.unbox39, %value_phi37116
  %memoryref_offset = shl i64 %17, 4
  %18 = getelementptr i8, ptr %memoryref_data, i64 %memoryref_offset
  %memoryref_data41 = getelementptr i8, ptr %18, i64 -16
  %.sroa.080.0.copyload = load double, ptr %memoryref_data41, align 8
  %.sroa.581.0.memoryref_data41.sroa_idx = getelementptr i8, ptr %18, i64 -8
  %.sroa.581.0.copyload = load double, ptr %.sroa.581.0.memoryref_data41.sroa_idx, align 8
  %19 = fneg double %.sroa.581.0.copyload
  %20 = add i64 %.unbox45, %value_phi37116
  %memoryref_offset52 = shl i64 %20, 4
  %21 = getelementptr i8, ptr %memoryref_data50, i64 %memoryref_offset52
  %memoryref_data58 = getelementptr i8, ptr %21, i64 -16
  %.sroa.0.0.copyload = load double, ptr %memoryref_data58, align 8
  %.sroa.5.0.memoryref_data58.sroa_idx = getelementptr i8, ptr %21, i64 -8
  %.sroa.5.0.copyload = load double, ptr %.sroa.5.0.memoryref_data58.sroa_idx, align 8
  %22 = call double @llvm.fma.f64(double %.sroa.080.0.copyload, double %.sroa.0.0.copyload, double %value_phi33114)
  %23 = call double @llvm.fma.f64(double %.sroa.581.0.copyload, double %.sroa.5.0.copyload, double %22)
  %24 = call double @llvm.fma.f64(double %.sroa.080.0.copyload, double %.sroa.5.0.copyload, double %value_phi34115)
  %25 = call double @llvm.fma.f64(double %19, double %.sroa.0.0.copyload, double %24)
  %26 = add i64 %value_phi37116, 1
  %.not106 = icmp sgt i64 %26, %"n::Int64"
  br i1 %.not106, label %L299, label %L297

L299:                                             ; preds = %pass, %L297
  %value_phi33.lcssa = phi double [ 0.000000e+00, %pass ], [ %23, %L297 ]
  %value_phi34.lcssa = phi double [ 0.000000e+00, %pass ], [ %25, %L297 ]
  %res.i99 = shufflevector <8 x double> %value_phi5.lcssa, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i100 = shufflevector <8 x double> %value_phi5.lcssa, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %27 = fadd <4 x double> %res.i99, %res.i100
  %res.i101 = shufflevector <4 x double> %27, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i102 = shufflevector <4 x double> %27, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %28 = fadd <2 x double> %res.i101, %res.i102
  %res.i103 = shufflevector <2 x double> %28, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i104 = shufflevector <2 x double> %28, <2 x double> poison, <1 x i32> <i32 1>
  %29 = fadd <1 x double> %res.i103, %res.i104
  %30 = extractelement <1 x double> %29, i64 0
  %res.i93 = shufflevector <8 x double> %value_phi12.lcssa, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i94 = shufflevector <8 x double> %value_phi12.lcssa, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %31 = fadd <4 x double> %res.i93, %res.i94
  %res.i95 = shufflevector <4 x double> %31, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i96 = shufflevector <4 x double> %31, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %32 = fadd <2 x double> %res.i95, %res.i96
  %res.i97 = shufflevector <2 x double> %32, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i98 = shufflevector <2 x double> %32, <2 x double> poison, <1 x i32> <i32 1>
  %33 = fadd <1 x double> %res.i97, %res.i98
  %34 = extractelement <1 x double> %33, i64 0
  %35 = fadd double %34, %value_phi33.lcssa
  %36 = fadd double %30, %value_phi34.lcssa
  store double %35, ptr %sret_return, align 8
  %"new::Complex.sroa.2.0.sret_return.sroa_idx" = getelementptr inbounds i8, ptr %sret_return, i64 8
  store double %36, ptr %"new::Complex.sroa.2.0.sret_return.sroa_idx", align 8
  ret void

pass:                                             ; preds = %L76, %top
  %value_phi5.lcssa = phi <8 x double> [ zeroinitializer, %top ], [ %14, %L76 ]
  %value_phi12.lcssa = phi <8 x double> [ zeroinitializer, %top ], [ %11, %L76 ]
  %value_phi14.lcssa = phi i64 [ 1, %top ], [ %15, %L76 ]
  %37 = add nsw i64 %"n::Int64", 1
  %38 = sub i64 %37, %value_phi14.lcssa
  %39 = sdiv i64 %38, 8
  %40 = shl nsw i64 %39, 3
  %41 = add i64 %40, %value_phi14.lcssa
  %.not106113 = icmp sgt i64 %41, %"n::Int64"
  br i1 %.not106113, label %L299, label %L297.lr.ph

L297.lr.ph:                                       ; preds = %pass
  %42 = getelementptr inbounds i8, ptr %"x::SubArray", i64 24
  %.unbox39 = load i64, ptr %42, align 8
  %memoryref_data = load ptr, ptr %0, align 8
  %43 = getelementptr inbounds i8, ptr %"y::SubArray", i64 24
  %.unbox45 = load i64, ptr %43, align 8
  %memoryref_data50 = load ptr, ptr %1, align 8
  br label %L297
}
