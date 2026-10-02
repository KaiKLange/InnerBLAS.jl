; Function Signature: vdot(Base.Val{8}, Base.Val{1}, Historical.InnerBLAS.UnitStride, Historical.InnerBLAS.ConjTrans, Base.SubArray{Base.Complex{Float64}, 1, Array{Base.Complex{Float64}, 1}, Tuple{Base.UnitRange{Int64}}, true}, Base.SubArray{Base.Complex{Float64}, 1, Array{Base.Complex{Float64}, 1}, Tuple{Base.UnitRange{Int64}}, true}, Int64)
define void @julia_vdot_6512(ptr noalias nocapture noundef nonnull sret([2 x double]) align 8 dereferenceable(16) %sret_return, ptr nocapture noundef nonnull readonly align 8 dereferenceable(40) %"x::SubArray", ptr nocapture readonly %.roots.x, ptr nocapture noundef nonnull readonly align 8 dereferenceable(40) %"y::SubArray", ptr nocapture readonly %.roots.y, i64 signext %"n::Int64") #0 {
guard_exit102:
  %0 = load ptr, ptr %.roots.x, align 8
  %1 = load ptr, ptr %.roots.y, align 8
  %2 = getelementptr inbounds i8, ptr %"x::SubArray", i64 24
  %.unbox = load i64, ptr %2, align 8
  %3 = getelementptr inbounds i8, ptr %"y::SubArray", i64 24
  %.unbox3 = load i64, ptr %3, align 8
  br label %L7

L7:                                               ; preds = %guard_exit107, %guard_exit102
  %.unbox5 = phi <8 x double> [ zeroinitializer, %guard_exit102 ], [ %41, %guard_exit107 ]
  %.unbox7 = phi <8 x double> [ zeroinitializer, %guard_exit102 ], [ %44, %guard_exit107 ]
  %value_phi = phi i64 [ 1, %guard_exit102 ], [ %45, %guard_exit107 ]
  %4 = add i64 %value_phi, 7
  %.not.not = icmp sgt i64 %4, %"n::Int64"
  br i1 %.not.not, label %pass, label %guard_exit107

L298:                                             ; preds = %L298.lr.ph, %L298
  %value_phi27200 = phi i64 [ %29, %L298.lr.ph ], [ %14, %L298 ]
  %value_phi24199 = phi double [ 0.000000e+00, %L298.lr.ph ], [ %13, %L298 ]
  %value_phi23198 = phi double [ 0.000000e+00, %L298.lr.ph ], [ %11, %L298 ]
  %5 = add i64 %.unbox, %value_phi27200
  %memoryref_offset = shl i64 %5, 4
  %6 = getelementptr i8, ptr %memoryref_data, i64 %memoryref_offset
  %memoryref_data32 = getelementptr i8, ptr %6, i64 -16
  %.sroa.0162.0.copyload = load double, ptr %memoryref_data32, align 8
  %.sroa.5163.0.memoryref_data32.sroa_idx = getelementptr i8, ptr %6, i64 -8
  %.sroa.5163.0.copyload = load double, ptr %.sroa.5163.0.memoryref_data32.sroa_idx, align 8
  %7 = fneg double %.sroa.5163.0.copyload
  %8 = add i64 %.unbox3, %value_phi27200
  %memoryref_offset43 = shl i64 %8, 4
  %9 = getelementptr i8, ptr %memoryref_data41, i64 %memoryref_offset43
  %memoryref_data49 = getelementptr i8, ptr %9, i64 -16
  %.sroa.0.0.copyload = load double, ptr %memoryref_data49, align 8
  %.sroa.5.0.memoryref_data49.sroa_idx = getelementptr i8, ptr %9, i64 -8
  %.sroa.5.0.copyload = load double, ptr %.sroa.5.0.memoryref_data49.sroa_idx, align 8
  %10 = call double @llvm.fma.f64(double %.sroa.0162.0.copyload, double %.sroa.0.0.copyload, double %value_phi23198)
  %11 = call double @llvm.fma.f64(double %.sroa.5163.0.copyload, double %.sroa.5.0.copyload, double %10)
  %12 = call double @llvm.fma.f64(double %.sroa.0162.0.copyload, double %.sroa.5.0.copyload, double %value_phi24199)
  %13 = call double @llvm.fma.f64(double %7, double %.sroa.0.0.copyload, double %12)
  %14 = add i64 %value_phi27200, 1
  %.not196 = icmp sgt i64 %14, %"n::Int64"
  br i1 %.not196, label %L300, label %L298

L300:                                             ; preds = %pass, %L298
  %value_phi23.lcssa = phi double [ 0.000000e+00, %pass ], [ %11, %L298 ]
  %value_phi24.lcssa = phi double [ 0.000000e+00, %pass ], [ %13, %L298 ]
  %res.i189 = shufflevector <8 x double> %.unbox7, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i190 = shufflevector <8 x double> %.unbox7, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %15 = fadd <4 x double> %res.i189, %res.i190
  %res.i191 = shufflevector <4 x double> %15, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i192 = shufflevector <4 x double> %15, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %16 = fadd <2 x double> %res.i191, %res.i192
  %res.i193 = shufflevector <2 x double> %16, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i194 = shufflevector <2 x double> %16, <2 x double> poison, <1 x i32> <i32 1>
  %17 = fadd <1 x double> %res.i193, %res.i194
  %18 = extractelement <1 x double> %17, i64 0
  %res.i183 = shufflevector <8 x double> %.unbox5, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i184 = shufflevector <8 x double> %.unbox5, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %19 = fadd <4 x double> %res.i183, %res.i184
  %res.i185 = shufflevector <4 x double> %19, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i186 = shufflevector <4 x double> %19, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %20 = fadd <2 x double> %res.i185, %res.i186
  %res.i187 = shufflevector <2 x double> %20, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i188 = shufflevector <2 x double> %20, <2 x double> poison, <1 x i32> <i32 1>
  %21 = fadd <1 x double> %res.i187, %res.i188
  %22 = extractelement <1 x double> %21, i64 0
  %23 = fadd double %22, %value_phi23.lcssa
  %24 = fadd double %18, %value_phi24.lcssa
  store double %23, ptr %sret_return, align 8
  %"new::Complex.sroa.2.0.sret_return.sroa_idx" = getelementptr inbounds i8, ptr %sret_return, i64 8
  store double %24, ptr %"new::Complex.sroa.2.0.sret_return.sroa_idx", align 8
  ret void

pass:                                             ; preds = %L7
  %25 = add nsw i64 %"n::Int64", 1
  %26 = sub i64 %25, %value_phi
  %27 = sdiv i64 %26, 8
  %28 = shl nsw i64 %27, 3
  %29 = add i64 %28, %value_phi
  %.not196197 = icmp sgt i64 %29, %"n::Int64"
  br i1 %.not196197, label %L300, label %L298.lr.ph

L298.lr.ph:                                       ; preds = %pass
  %memoryref_data = load ptr, ptr %0, align 8
  %memoryref_data41 = load ptr, ptr %1, align 8
  br label %L298

guard_exit107:                                    ; preds = %L7
  %30 = add i64 %.unbox, %value_phi
  %31 = load ptr, ptr %0, align 8
  %32 = shl i64 %30, 4
  %33 = getelementptr i8, ptr %31, i64 %32
  %34 = getelementptr i8, ptr %33, i64 -16
  %res.i = load <16 x double>, ptr %34, align 8
  %res.i172 = shufflevector <16 x double> %res.i, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i173 = shufflevector <16 x double> %res.i, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %35 = add i64 %.unbox3, %value_phi
  %36 = load ptr, ptr %1, align 8
  %37 = shl i64 %35, 4
  %38 = getelementptr i8, ptr %36, i64 %37
  %39 = getelementptr i8, ptr %38, i64 -16
  %res.i174 = load <16 x double>, ptr %39, align 8
  %res.i175 = shufflevector <16 x double> %res.i174, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i176 = shufflevector <16 x double> %res.i174, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %40 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i172, <8 x double> %res.i175, <8 x double> %.unbox5)
  %41 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i173, <8 x double> %res.i176, <8 x double> %40)
  %42 = fneg <8 x double> %res.i173
  %43 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i172, <8 x double> %res.i176, <8 x double> %.unbox7)
  %44 = call <8 x double> @llvm.fma.v8f64(<8 x double> %42, <8 x double> %res.i175, <8 x double> %43)
  %45 = add i64 %value_phi, 8
  br label %L7
}
