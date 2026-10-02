; Function Signature: vdot(Base.Val{16}, Base.Val{1}, InnerBLAS.UnitStride, InnerBLAS.ConjTrans, Base.SubArray{Base.Complex{Float32}, 1, Array{Base.Complex{Float32}, 1}, Tuple{Base.UnitRange{Int64}}, true}, Base.SubArray{Base.Complex{Float32}, 1, Array{Base.Complex{Float32}, 1}, Tuple{Base.UnitRange{Int64}}, true}, Int64)
define [2 x float] @julia_vdot_7223(ptr nocapture noundef nonnull readonly align 8 dereferenceable(40) %"x::SubArray", ptr nocapture readonly %.roots.x, ptr nocapture noundef nonnull readonly align 8 dereferenceable(40) %"y::SubArray", ptr nocapture readonly %.roots.y, i64 signext %"n::Int64") #0 {
top:
  %0 = load ptr, ptr %.roots.x, align 8
  %1 = load ptr, ptr %.roots.y, align 8
  %.not205 = icmp slt i64 %"n::Int64", 16
  br i1 %.not205, label %pass, label %L76.lr.ph

L76.lr.ph:                                        ; preds = %top
  %2 = getelementptr inbounds i8, ptr %"x::SubArray", i64 24
  %.unbox = load i64, ptr %2, align 8
  %3 = getelementptr inbounds i8, ptr %"y::SubArray", i64 24
  %.unbox15 = load i64, ptr %3, align 8
  %4 = load ptr, ptr %0, align 8
  %invariant.gep = getelementptr i8, ptr %4, i64 -8
  %5 = load ptr, ptr %1, align 8
  %invariant.gep217 = getelementptr i8, ptr %5, i64 -8
  br label %L76

L76:                                              ; preds = %L76, %L76.lr.ph
  %value_phi14208 = phi i64 [ 1, %L76.lr.ph ], [ %15, %L76 ]
  %value_phi12207 = phi <16 x float> [ zeroinitializer, %L76.lr.ph ], [ %11, %L76 ]
  %value_phi5206 = phi <16 x float> [ zeroinitializer, %L76.lr.ph ], [ %14, %L76 ]
  %6 = add i64 %.unbox, %value_phi14208
  %7 = shl i64 %6, 3
  %gep = getelementptr i8, ptr %invariant.gep, i64 %7
  %res.i = load <32 x float>, ptr %gep, align 4
  %res.i176 = shufflevector <32 x float> %res.i, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i177 = shufflevector <32 x float> %res.i, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %8 = add i64 %.unbox15, %value_phi14208
  %9 = shl i64 %8, 3
  %gep218 = getelementptr i8, ptr %invariant.gep217, i64 %9
  %res.i178 = load <32 x float>, ptr %gep218, align 4
  %res.i179 = shufflevector <32 x float> %res.i178, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i180 = shufflevector <32 x float> %res.i178, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %10 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i176, <16 x float> %res.i179, <16 x float> %value_phi12207)
  %11 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i177, <16 x float> %res.i180, <16 x float> %10)
  %12 = fneg <16 x float> %res.i177
  %13 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i176, <16 x float> %res.i180, <16 x float> %value_phi5206)
  %14 = call <16 x float> @llvm.fma.v16f32(<16 x float> %12, <16 x float> %res.i179, <16 x float> %13)
  %15 = add i64 %value_phi14208, 16
  %16 = add i64 %value_phi14208, 31
  %.not = icmp sgt i64 %16, %"n::Int64"
  br i1 %.not, label %pass, label %L76

L741:                                             ; preds = %L741.lr.ph, %L741
  %value_phi37214 = phi i64 [ %43, %L741.lr.ph ], [ %26, %L741 ]
  %value_phi34213 = phi float [ 0.000000e+00, %L741.lr.ph ], [ %25, %L741 ]
  %value_phi33212 = phi float [ 0.000000e+00, %L741.lr.ph ], [ %23, %L741 ]
  %17 = add i64 %.unbox39, %value_phi37214
  %memoryref_offset = shl i64 %17, 3
  %18 = getelementptr i8, ptr %memoryref_data, i64 %memoryref_offset
  %memoryref_data41 = getelementptr i8, ptr %18, i64 -8
  %.sroa.0174.0.copyload = load float, ptr %memoryref_data41, align 4
  %.sroa.5175.0.memoryref_data41.sroa_idx = getelementptr i8, ptr %18, i64 -4
  %.sroa.5175.0.copyload = load float, ptr %.sroa.5175.0.memoryref_data41.sroa_idx, align 4
  %19 = fneg float %.sroa.5175.0.copyload
  %20 = add i64 %.unbox45, %value_phi37214
  %memoryref_offset52 = shl i64 %20, 3
  %21 = getelementptr i8, ptr %memoryref_data50, i64 %memoryref_offset52
  %memoryref_data58 = getelementptr i8, ptr %21, i64 -8
  %.sroa.0.0.copyload = load float, ptr %memoryref_data58, align 4
  %.sroa.5.0.memoryref_data58.sroa_idx = getelementptr i8, ptr %21, i64 -4
  %.sroa.5.0.copyload = load float, ptr %.sroa.5.0.memoryref_data58.sroa_idx, align 4
  %22 = call float @llvm.fma.f32(float %.sroa.0174.0.copyload, float %.sroa.0.0.copyload, float %value_phi33212)
  %23 = call float @llvm.fma.f32(float %.sroa.5175.0.copyload, float %.sroa.5.0.copyload, float %22)
  %24 = call float @llvm.fma.f32(float %.sroa.0174.0.copyload, float %.sroa.5.0.copyload, float %value_phi34213)
  %25 = call float @llvm.fma.f32(float %19, float %.sroa.0.0.copyload, float %24)
  %26 = add i64 %value_phi37214, 1
  %.not204 = icmp sgt i64 %26, %"n::Int64"
  br i1 %.not204, label %L743, label %L741

L743:                                             ; preds = %pass, %L741
  %value_phi33.lcssa = phi float [ 0.000000e+00, %pass ], [ %23, %L741 ]
  %value_phi34.lcssa = phi float [ 0.000000e+00, %pass ], [ %25, %L741 ]
  %res.i195 = shufflevector <16 x float> %value_phi5.lcssa, <16 x float> poison, <8 x i32> <i32 0, i32 1, i32 2, i32 3, i32 4, i32 5, i32 6, i32 7>
  %res.i196 = shufflevector <16 x float> %value_phi5.lcssa, <16 x float> poison, <8 x i32> <i32 8, i32 9, i32 10, i32 11, i32 12, i32 13, i32 14, i32 15>
  %27 = fadd <8 x float> %res.i195, %res.i196
  %res.i197 = shufflevector <8 x float> %27, <8 x float> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i198 = shufflevector <8 x float> %27, <8 x float> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %28 = fadd <4 x float> %res.i197, %res.i198
  %res.i199 = shufflevector <4 x float> %28, <4 x float> poison, <2 x i32> <i32 0, i32 1>
  %res.i200 = shufflevector <4 x float> %28, <4 x float> poison, <2 x i32> <i32 2, i32 3>
  %29 = fadd <2 x float> %res.i199, %res.i200
  %res.i201 = shufflevector <2 x float> %29, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i202 = shufflevector <2 x float> %29, <2 x float> poison, <1 x i32> <i32 1>
  %30 = fadd <1 x float> %res.i201, %res.i202
  %31 = extractelement <1 x float> %30, i64 0
  %res.i187 = shufflevector <16 x float> %value_phi12.lcssa, <16 x float> poison, <8 x i32> <i32 0, i32 1, i32 2, i32 3, i32 4, i32 5, i32 6, i32 7>
  %res.i188 = shufflevector <16 x float> %value_phi12.lcssa, <16 x float> poison, <8 x i32> <i32 8, i32 9, i32 10, i32 11, i32 12, i32 13, i32 14, i32 15>
  %32 = fadd <8 x float> %res.i187, %res.i188
  %res.i189 = shufflevector <8 x float> %32, <8 x float> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i190 = shufflevector <8 x float> %32, <8 x float> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %33 = fadd <4 x float> %res.i189, %res.i190
  %res.i191 = shufflevector <4 x float> %33, <4 x float> poison, <2 x i32> <i32 0, i32 1>
  %res.i192 = shufflevector <4 x float> %33, <4 x float> poison, <2 x i32> <i32 2, i32 3>
  %34 = fadd <2 x float> %res.i191, %res.i192
  %res.i193 = shufflevector <2 x float> %34, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i194 = shufflevector <2 x float> %34, <2 x float> poison, <1 x i32> <i32 1>
  %35 = fadd <1 x float> %res.i193, %res.i194
  %36 = extractelement <1 x float> %35, i64 0
  %37 = fadd float %36, %value_phi33.lcssa
  %38 = fadd float %31, %value_phi34.lcssa
  %"new::Complex.unbox.fca.0.insert" = insertvalue [2 x float] zeroinitializer, float %37, 0
  %"new::Complex.unbox.fca.1.insert" = insertvalue [2 x float] %"new::Complex.unbox.fca.0.insert", float %38, 1
  ret [2 x float] %"new::Complex.unbox.fca.1.insert"

pass:                                             ; preds = %L76, %top
  %value_phi5.lcssa = phi <16 x float> [ zeroinitializer, %top ], [ %14, %L76 ]
  %value_phi12.lcssa = phi <16 x float> [ zeroinitializer, %top ], [ %11, %L76 ]
  %value_phi14.lcssa = phi i64 [ 1, %top ], [ %15, %L76 ]
  %39 = add nsw i64 %"n::Int64", 1
  %40 = sub i64 %39, %value_phi14.lcssa
  %41 = sdiv i64 %40, 16
  %42 = shl nsw i64 %41, 4
  %43 = add i64 %42, %value_phi14.lcssa
  %.not204211 = icmp sgt i64 %43, %"n::Int64"
  br i1 %.not204211, label %L743, label %L741.lr.ph

L741.lr.ph:                                       ; preds = %pass
  %44 = getelementptr inbounds i8, ptr %"x::SubArray", i64 24
  %.unbox39 = load i64, ptr %44, align 8
  %memoryref_data = load ptr, ptr %0, align 8
  %45 = getelementptr inbounds i8, ptr %"y::SubArray", i64 24
  %.unbox45 = load i64, ptr %45, align 8
  %memoryref_data50 = load ptr, ptr %1, align 8
  br label %L741
}
