; Function Signature: vdot(Base.Val{8}, Base.Val{2}, InnerBLAS.UnitStride, InnerBLAS.ConjTrans, Array{Base.Complex{Float64}, 1}, Array{Base.Complex{Float64}, 1}, Int64)
define void @julia_vdot_5325(ptr noalias nocapture noundef nonnull sret([2 x double]) align 8 dereferenceable(16) %sret_return, ptr noundef nonnull align 8 dereferenceable(24) %"x::Array", ptr noundef nonnull align 8 dereferenceable(24) %"y::Array", i64 signext %"n::Int64") #0 {
top:
  %.not118 = icmp slt i64 %"n::Int64", 16
  br i1 %.not118, label %L122, label %L120.lr.ph

L120.lr.ph:                                       ; preds = %top
  %0 = load ptr, ptr %"x::Array", align 8
  %invariant.gep = getelementptr i8, ptr %0, i64 -16
  %1 = load ptr, ptr %"y::Array", align 8
  %invariant.gep134 = getelementptr i8, ptr %1, i64 -16
  %invariant.gep136 = getelementptr i8, ptr %0, i64 112
  %invariant.gep138 = getelementptr i8, ptr %1, i64 112
  br label %L120

L120:                                             ; preds = %L120, %L120.lr.ph
  %value_phi20123 = phi i64 [ 1, %L120.lr.ph ], [ %13, %L120 ]
  %value_phi18122 = phi <8 x double> [ zeroinitializer, %L120.lr.ph ], [ %9, %L120 ]
  %value_phi16121 = phi <8 x double> [ zeroinitializer, %L120.lr.ph ], [ %4, %L120 ]
  %value_phi8120 = phi <8 x double> [ zeroinitializer, %L120.lr.ph ], [ %12, %L120 ]
  %value_phi6119 = phi <8 x double> [ zeroinitializer, %L120.lr.ph ], [ %7, %L120 ]
  %2 = shl i64 %value_phi20123, 4
  %gep = getelementptr i8, ptr %invariant.gep, i64 %2
  %res.i = load <16 x double>, ptr %gep, align 8
  %res.i80 = shufflevector <16 x double> %res.i, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i81 = shufflevector <16 x double> %res.i, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %gep135 = getelementptr i8, ptr %invariant.gep134, i64 %2
  %res.i82 = load <16 x double>, ptr %gep135, align 8
  %res.i83 = shufflevector <16 x double> %res.i82, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i84 = shufflevector <16 x double> %res.i82, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %3 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i80, <8 x double> %res.i83, <8 x double> %value_phi16121)
  %4 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i81, <8 x double> %res.i84, <8 x double> %3)
  %5 = fneg <8 x double> %res.i81
  %6 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i80, <8 x double> %res.i84, <8 x double> %value_phi6119)
  %7 = call <8 x double> @llvm.fma.v8f64(<8 x double> %5, <8 x double> %res.i83, <8 x double> %6)
  %gep137 = getelementptr i8, ptr %invariant.gep136, i64 %2
  %res.i85 = load <16 x double>, ptr %gep137, align 8
  %res.i86 = shufflevector <16 x double> %res.i85, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i87 = shufflevector <16 x double> %res.i85, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %gep139 = getelementptr i8, ptr %invariant.gep138, i64 %2
  %res.i88 = load <16 x double>, ptr %gep139, align 8
  %res.i89 = shufflevector <16 x double> %res.i88, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i90 = shufflevector <16 x double> %res.i88, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %8 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i86, <8 x double> %res.i89, <8 x double> %value_phi18122)
  %9 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i87, <8 x double> %res.i90, <8 x double> %8)
  %10 = fneg <8 x double> %res.i87
  %11 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i86, <8 x double> %res.i90, <8 x double> %value_phi8120)
  %12 = call <8 x double> @llvm.fma.v8f64(<8 x double> %10, <8 x double> %res.i89, <8 x double> %11)
  %13 = add i64 %value_phi20123, 16
  %14 = add i64 %value_phi20123, 31
  %.not = icmp sgt i64 %14, %"n::Int64"
  br i1 %.not, label %L122, label %L120

L122:                                             ; preds = %L120, %top
  %value_phi6.lcssa = phi <8 x double> [ zeroinitializer, %top ], [ %7, %L120 ]
  %value_phi8.lcssa = phi <8 x double> [ zeroinitializer, %top ], [ %12, %L120 ]
  %value_phi16.lcssa = phi <8 x double> [ zeroinitializer, %top ], [ %4, %L120 ]
  %value_phi18.lcssa = phi <8 x double> [ zeroinitializer, %top ], [ %9, %L120 ]
  %value_phi20.lcssa = phi i64 [ 1, %top ], [ %13, %L120 ]
  %15 = add i64 %value_phi20.lcssa, 7
  %.not115 = icmp sgt i64 %15, %"n::Int64"
  br i1 %.not115, label %pass, label %L127

L127:                                             ; preds = %L122
  %16 = load ptr, ptr %"x::Array", align 8
  %17 = shl i64 %value_phi20.lcssa, 4
  %18 = getelementptr i8, ptr %16, i64 %17
  %19 = getelementptr i8, ptr %18, i64 -16
  %res.i91 = load <16 x double>, ptr %19, align 8
  %res.i92 = shufflevector <16 x double> %res.i91, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i93 = shufflevector <16 x double> %res.i91, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %20 = load ptr, ptr %"y::Array", align 8
  %21 = getelementptr i8, ptr %20, i64 %17
  %22 = getelementptr i8, ptr %21, i64 -16
  %res.i94 = load <16 x double>, ptr %22, align 8
  %res.i95 = shufflevector <16 x double> %res.i94, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i96 = shufflevector <16 x double> %res.i94, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %23 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i92, <8 x double> %res.i95, <8 x double> %value_phi16.lcssa)
  %24 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i93, <8 x double> %res.i96, <8 x double> %23)
  %25 = fneg <8 x double> %res.i93
  %26 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i92, <8 x double> %res.i96, <8 x double> %value_phi6.lcssa)
  %27 = call <8 x double> @llvm.fma.v8f64(<8 x double> %25, <8 x double> %res.i95, <8 x double> %26)
  br label %pass

L332:                                             ; preds = %L332.lr.ph, %L332
  %value_phi47131 = phi i64 [ %52, %L332.lr.ph ], [ %35, %L332 ]
  %value_phi44130 = phi double [ 0.000000e+00, %L332.lr.ph ], [ %34, %L332 ]
  %value_phi43129 = phi double [ 0.000000e+00, %L332.lr.ph ], [ %32, %L332 ]
  %memoryref_offset = shl i64 %value_phi47131, 4
  %28 = getelementptr i8, ptr %memoryref_data, i64 %memoryref_offset
  %memoryref_data49 = getelementptr i8, ptr %28, i64 -16
  %.sroa.078.0.copyload = load double, ptr %memoryref_data49, align 8
  %.sroa.579.0.memoryref_data49.sroa_idx = getelementptr i8, ptr %28, i64 -8
  %.sroa.579.0.copyload = load double, ptr %.sroa.579.0.memoryref_data49.sroa_idx, align 8
  %29 = fneg double %.sroa.579.0.copyload
  %30 = getelementptr i8, ptr %memoryref_data52, i64 %memoryref_offset
  %memoryref_data60 = getelementptr i8, ptr %30, i64 -16
  %.sroa.0.0.copyload = load double, ptr %memoryref_data60, align 8
  %.sroa.5.0.memoryref_data60.sroa_idx = getelementptr i8, ptr %30, i64 -8
  %.sroa.5.0.copyload = load double, ptr %.sroa.5.0.memoryref_data60.sroa_idx, align 8
  %31 = call double @llvm.fma.f64(double %.sroa.078.0.copyload, double %.sroa.0.0.copyload, double %value_phi43129)
  %32 = call double @llvm.fma.f64(double %.sroa.579.0.copyload, double %.sroa.5.0.copyload, double %31)
  %33 = call double @llvm.fma.f64(double %.sroa.078.0.copyload, double %.sroa.5.0.copyload, double %value_phi44130)
  %34 = call double @llvm.fma.f64(double %29, double %.sroa.0.0.copyload, double %33)
  %35 = add i64 %value_phi47131, 1
  %.not117 = icmp sgt i64 %35, %"n::Int64"
  br i1 %.not117, label %L334, label %L332

L334:                                             ; preds = %pass, %L332
  %value_phi43.lcssa = phi double [ 0.000000e+00, %pass ], [ %32, %L332 ]
  %value_phi44.lcssa = phi double [ 0.000000e+00, %pass ], [ %34, %L332 ]
  %36 = fadd <8 x double> %value_phi38, %value_phi8.lcssa
  %res.i109 = shufflevector <8 x double> %36, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i110 = shufflevector <8 x double> %36, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %37 = fadd <4 x double> %res.i109, %res.i110
  %res.i111 = shufflevector <4 x double> %37, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i112 = shufflevector <4 x double> %37, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %38 = fadd <2 x double> %res.i111, %res.i112
  %res.i113 = shufflevector <2 x double> %38, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i114 = shufflevector <2 x double> %38, <2 x double> poison, <1 x i32> <i32 1>
  %39 = fadd <1 x double> %res.i113, %res.i114
  %40 = extractelement <1 x double> %39, i64 0
  %41 = fadd <8 x double> %value_phi37, %value_phi18.lcssa
  %res.i103 = shufflevector <8 x double> %41, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i104 = shufflevector <8 x double> %41, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %42 = fadd <4 x double> %res.i103, %res.i104
  %res.i105 = shufflevector <4 x double> %42, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i106 = shufflevector <4 x double> %42, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %43 = fadd <2 x double> %res.i105, %res.i106
  %res.i107 = shufflevector <2 x double> %43, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i108 = shufflevector <2 x double> %43, <2 x double> poison, <1 x i32> <i32 1>
  %44 = fadd <1 x double> %res.i107, %res.i108
  %45 = extractelement <1 x double> %44, i64 0
  %46 = fadd double %45, %value_phi43.lcssa
  %47 = fadd double %40, %value_phi44.lcssa
  store double %46, ptr %sret_return, align 8
  %"new::Complex.sroa.2.0.sret_return.sroa_idx" = getelementptr inbounds i8, ptr %sret_return, i64 8
  store double %47, ptr %"new::Complex.sroa.2.0.sret_return.sroa_idx", align 8
  ret void

pass:                                             ; preds = %L127, %L122
  %value_phi37 = phi <8 x double> [ %24, %L127 ], [ %value_phi16.lcssa, %L122 ]
  %value_phi38 = phi <8 x double> [ %27, %L127 ], [ %value_phi6.lcssa, %L122 ]
  %48 = add nsw i64 %"n::Int64", 1
  %49 = sub i64 %48, %value_phi20.lcssa
  %50 = sdiv i64 %49, 8
  %51 = shl nsw i64 %50, 3
  %52 = add i64 %51, %value_phi20.lcssa
  %.not117128 = icmp sgt i64 %52, %"n::Int64"
  br i1 %.not117128, label %L334, label %L332.lr.ph

L332.lr.ph:                                       ; preds = %pass
  %memoryref_data = load ptr, ptr %"x::Array", align 8
  %memoryref_data52 = load ptr, ptr %"y::Array", align 8
  br label %L332
}
