; Function Signature: vdot(Base.Val{16}, Base.Val{1}, InnerBLAS.UnitStride, InnerBLAS.ConjTrans, Array{Base.Complex{Float32}, 1}, Array{Base.Complex{Float32}, 1}, Int64)
define [2 x float] @julia_vdot_8284(ptr noundef nonnull align 8 dereferenceable(24) %"x::Array", ptr noundef nonnull align 8 dereferenceable(24) %"y::Array", i64 signext %"n::Int64") #0 {
top:
  %.not189 = icmp slt i64 %"n::Int64", 16
  br i1 %.not189, label %pass, label %L70.lr.ph

L70.lr.ph:                                        ; preds = %top
  %0 = load ptr, ptr %"x::Array", align 8
  %invariant.gep = getelementptr i8, ptr %0, i64 -8
  %1 = load ptr, ptr %"y::Array", align 8
  %invariant.gep201 = getelementptr i8, ptr %1, i64 -8
  br label %L70

L70:                                              ; preds = %L70, %L70.lr.ph
  %value_phi14192 = phi i64 [ 1, %L70.lr.ph ], [ %8, %L70 ]
  %value_phi12191 = phi <16 x float> [ zeroinitializer, %L70.lr.ph ], [ %4, %L70 ]
  %value_phi5190 = phi <16 x float> [ zeroinitializer, %L70.lr.ph ], [ %7, %L70 ]
  %2 = shl i64 %value_phi14192, 3
  %gep = getelementptr i8, ptr %invariant.gep, i64 %2
  %res.i = load <32 x float>, ptr %gep, align 4
  %res.i160 = shufflevector <32 x float> %res.i, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i161 = shufflevector <32 x float> %res.i, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %gep202 = getelementptr i8, ptr %invariant.gep201, i64 %2
  %res.i162 = load <32 x float>, ptr %gep202, align 4
  %res.i163 = shufflevector <32 x float> %res.i162, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i164 = shufflevector <32 x float> %res.i162, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %3 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i160, <16 x float> %res.i163, <16 x float> %value_phi12191)
  %4 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i161, <16 x float> %res.i164, <16 x float> %3)
  %5 = fneg <16 x float> %res.i161
  %6 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i160, <16 x float> %res.i164, <16 x float> %value_phi5190)
  %7 = call <16 x float> @llvm.fma.v16f32(<16 x float> %5, <16 x float> %res.i163, <16 x float> %6)
  %8 = add i64 %value_phi14192, 16
  %9 = add i64 %value_phi14192, 31
  %.not = icmp sgt i64 %9, %"n::Int64"
  br i1 %.not, label %pass, label %L70

L685:                                             ; preds = %L685.lr.ph, %L685
  %value_phi33198 = phi i64 [ %34, %L685.lr.ph ], [ %17, %L685 ]
  %value_phi30197 = phi float [ 0.000000e+00, %L685.lr.ph ], [ %16, %L685 ]
  %value_phi29196 = phi float [ 0.000000e+00, %L685.lr.ph ], [ %14, %L685 ]
  %memoryref_offset = shl i64 %value_phi33198, 3
  %10 = getelementptr i8, ptr %memoryref_data, i64 %memoryref_offset
  %memoryref_data35 = getelementptr i8, ptr %10, i64 -8
  %.sroa.0158.0.copyload = load float, ptr %memoryref_data35, align 4
  %.sroa.5159.0.memoryref_data35.sroa_idx = getelementptr i8, ptr %10, i64 -4
  %.sroa.5159.0.copyload = load float, ptr %.sroa.5159.0.memoryref_data35.sroa_idx, align 4
  %11 = fneg float %.sroa.5159.0.copyload
  %12 = getelementptr i8, ptr %memoryref_data38, i64 %memoryref_offset
  %memoryref_data46 = getelementptr i8, ptr %12, i64 -8
  %.sroa.0.0.copyload = load float, ptr %memoryref_data46, align 4
  %.sroa.5.0.memoryref_data46.sroa_idx = getelementptr i8, ptr %12, i64 -4
  %.sroa.5.0.copyload = load float, ptr %.sroa.5.0.memoryref_data46.sroa_idx, align 4
  %13 = call float @llvm.fma.f32(float %.sroa.0158.0.copyload, float %.sroa.0.0.copyload, float %value_phi29196)
  %14 = call float @llvm.fma.f32(float %.sroa.5159.0.copyload, float %.sroa.5.0.copyload, float %13)
  %15 = call float @llvm.fma.f32(float %.sroa.0158.0.copyload, float %.sroa.5.0.copyload, float %value_phi30197)
  %16 = call float @llvm.fma.f32(float %11, float %.sroa.0.0.copyload, float %15)
  %17 = add i64 %value_phi33198, 1
  %.not188 = icmp sgt i64 %17, %"n::Int64"
  br i1 %.not188, label %L687, label %L685

L687:                                             ; preds = %pass, %L685
  %value_phi29.lcssa = phi float [ 0.000000e+00, %pass ], [ %14, %L685 ]
  %value_phi30.lcssa = phi float [ 0.000000e+00, %pass ], [ %16, %L685 ]
  %res.i179 = shufflevector <16 x float> %value_phi5.lcssa, <16 x float> poison, <8 x i32> <i32 0, i32 1, i32 2, i32 3, i32 4, i32 5, i32 6, i32 7>
  %res.i180 = shufflevector <16 x float> %value_phi5.lcssa, <16 x float> poison, <8 x i32> <i32 8, i32 9, i32 10, i32 11, i32 12, i32 13, i32 14, i32 15>
  %18 = fadd <8 x float> %res.i179, %res.i180
  %res.i181 = shufflevector <8 x float> %18, <8 x float> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i182 = shufflevector <8 x float> %18, <8 x float> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %19 = fadd <4 x float> %res.i181, %res.i182
  %res.i183 = shufflevector <4 x float> %19, <4 x float> poison, <2 x i32> <i32 0, i32 1>
  %res.i184 = shufflevector <4 x float> %19, <4 x float> poison, <2 x i32> <i32 2, i32 3>
  %20 = fadd <2 x float> %res.i183, %res.i184
  %res.i185 = shufflevector <2 x float> %20, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i186 = shufflevector <2 x float> %20, <2 x float> poison, <1 x i32> <i32 1>
  %21 = fadd <1 x float> %res.i185, %res.i186
  %22 = extractelement <1 x float> %21, i64 0
  %res.i171 = shufflevector <16 x float> %value_phi12.lcssa, <16 x float> poison, <8 x i32> <i32 0, i32 1, i32 2, i32 3, i32 4, i32 5, i32 6, i32 7>
  %res.i172 = shufflevector <16 x float> %value_phi12.lcssa, <16 x float> poison, <8 x i32> <i32 8, i32 9, i32 10, i32 11, i32 12, i32 13, i32 14, i32 15>
  %23 = fadd <8 x float> %res.i171, %res.i172
  %res.i173 = shufflevector <8 x float> %23, <8 x float> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i174 = shufflevector <8 x float> %23, <8 x float> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %24 = fadd <4 x float> %res.i173, %res.i174
  %res.i175 = shufflevector <4 x float> %24, <4 x float> poison, <2 x i32> <i32 0, i32 1>
  %res.i176 = shufflevector <4 x float> %24, <4 x float> poison, <2 x i32> <i32 2, i32 3>
  %25 = fadd <2 x float> %res.i175, %res.i176
  %res.i177 = shufflevector <2 x float> %25, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i178 = shufflevector <2 x float> %25, <2 x float> poison, <1 x i32> <i32 1>
  %26 = fadd <1 x float> %res.i177, %res.i178
  %27 = extractelement <1 x float> %26, i64 0
  %28 = fadd float %27, %value_phi29.lcssa
  %29 = fadd float %22, %value_phi30.lcssa
  %"new::Complex.unbox.fca.0.insert" = insertvalue [2 x float] zeroinitializer, float %28, 0
  %"new::Complex.unbox.fca.1.insert" = insertvalue [2 x float] %"new::Complex.unbox.fca.0.insert", float %29, 1
  ret [2 x float] %"new::Complex.unbox.fca.1.insert"

pass:                                             ; preds = %L70, %top
  %value_phi5.lcssa = phi <16 x float> [ zeroinitializer, %top ], [ %7, %L70 ]
  %value_phi12.lcssa = phi <16 x float> [ zeroinitializer, %top ], [ %4, %L70 ]
  %value_phi14.lcssa = phi i64 [ 1, %top ], [ %8, %L70 ]
  %30 = add nsw i64 %"n::Int64", 1
  %31 = sub i64 %30, %value_phi14.lcssa
  %32 = sdiv i64 %31, 16
  %33 = shl nsw i64 %32, 4
  %34 = add i64 %33, %value_phi14.lcssa
  %.not188195 = icmp sgt i64 %34, %"n::Int64"
  br i1 %.not188195, label %L687, label %L685.lr.ph

L685.lr.ph:                                       ; preds = %pass
  %memoryref_data = load ptr, ptr %"x::Array", align 8
  %memoryref_data38 = load ptr, ptr %"y::Array", align 8
  br label %L685
}
