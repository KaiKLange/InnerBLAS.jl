; Function Signature: vdot(Base.Val{16}, Base.Val{1}, Historical.InnerBLAS.UnitStride, Historical.InnerBLAS.ConjTrans, Base.SubArray{Base.Complex{Float32}, 1, Array{Base.Complex{Float32}, 1}, Tuple{Base.UnitRange{Int64}}, true}, Base.SubArray{Base.Complex{Float32}, 1, Array{Base.Complex{Float32}, 1}, Tuple{Base.UnitRange{Int64}}, true}, Int64)
define [2 x float] @julia_vdot_6999(ptr nocapture noundef nonnull readonly align 8 dereferenceable(40) %"x::SubArray", ptr nocapture readonly %.roots.x, ptr nocapture noundef nonnull readonly align 8 dereferenceable(40) %"y::SubArray", ptr nocapture readonly %.roots.y, i64 signext %"n::Int64") #0 {
guard_exit196:
  %0 = load ptr, ptr %.roots.x, align 8
  %1 = load ptr, ptr %.roots.y, align 8
  %2 = getelementptr inbounds i8, ptr %"x::SubArray", i64 24
  %.unbox = load i64, ptr %2, align 8
  %3 = getelementptr inbounds i8, ptr %"y::SubArray", i64 24
  %.unbox3 = load i64, ptr %3, align 8
  br label %L7

L7:                                               ; preds = %guard_exit201, %guard_exit196
  %.unbox5 = phi <16 x float> [ zeroinitializer, %guard_exit196 ], [ %43, %guard_exit201 ]
  %.unbox7 = phi <16 x float> [ zeroinitializer, %guard_exit196 ], [ %46, %guard_exit201 ]
  %value_phi = phi i64 [ 1, %guard_exit196 ], [ %47, %guard_exit201 ]
  %4 = add i64 %value_phi, 15
  %.not.not = icmp sgt i64 %4, %"n::Int64"
  br i1 %.not.not, label %pass, label %guard_exit201

L742:                                             ; preds = %L742.lr.ph, %L742
  %value_phi27298 = phi i64 [ %31, %L742.lr.ph ], [ %14, %L742 ]
  %value_phi24297 = phi float [ 0.000000e+00, %L742.lr.ph ], [ %13, %L742 ]
  %value_phi23296 = phi float [ 0.000000e+00, %L742.lr.ph ], [ %11, %L742 ]
  %5 = add i64 %.unbox, %value_phi27298
  %memoryref_offset = shl i64 %5, 3
  %6 = getelementptr i8, ptr %memoryref_data, i64 %memoryref_offset
  %memoryref_data32 = getelementptr i8, ptr %6, i64 -8
  %.sroa.0256.0.copyload = load float, ptr %memoryref_data32, align 4
  %.sroa.5257.0.memoryref_data32.sroa_idx = getelementptr i8, ptr %6, i64 -4
  %.sroa.5257.0.copyload = load float, ptr %.sroa.5257.0.memoryref_data32.sroa_idx, align 4
  %7 = fneg float %.sroa.5257.0.copyload
  %8 = add i64 %.unbox3, %value_phi27298
  %memoryref_offset43 = shl i64 %8, 3
  %9 = getelementptr i8, ptr %memoryref_data41, i64 %memoryref_offset43
  %memoryref_data49 = getelementptr i8, ptr %9, i64 -8
  %.sroa.0.0.copyload = load float, ptr %memoryref_data49, align 4
  %.sroa.5.0.memoryref_data49.sroa_idx = getelementptr i8, ptr %9, i64 -4
  %.sroa.5.0.copyload = load float, ptr %.sroa.5.0.memoryref_data49.sroa_idx, align 4
  %10 = call float @llvm.fma.f32(float %.sroa.0256.0.copyload, float %.sroa.0.0.copyload, float %value_phi23296)
  %11 = call float @llvm.fma.f32(float %.sroa.5257.0.copyload, float %.sroa.5.0.copyload, float %10)
  %12 = call float @llvm.fma.f32(float %.sroa.0256.0.copyload, float %.sroa.5.0.copyload, float %value_phi24297)
  %13 = call float @llvm.fma.f32(float %7, float %.sroa.0.0.copyload, float %12)
  %14 = add i64 %value_phi27298, 1
  %.not294 = icmp sgt i64 %14, %"n::Int64"
  br i1 %.not294, label %L744, label %L742

L744:                                             ; preds = %pass, %L742
  %value_phi23.lcssa = phi float [ 0.000000e+00, %pass ], [ %11, %L742 ]
  %value_phi24.lcssa = phi float [ 0.000000e+00, %pass ], [ %13, %L742 ]
  %res.i285 = shufflevector <16 x float> %.unbox7, <16 x float> poison, <8 x i32> <i32 0, i32 1, i32 2, i32 3, i32 4, i32 5, i32 6, i32 7>
  %res.i286 = shufflevector <16 x float> %.unbox7, <16 x float> poison, <8 x i32> <i32 8, i32 9, i32 10, i32 11, i32 12, i32 13, i32 14, i32 15>
  %15 = fadd <8 x float> %res.i285, %res.i286
  %res.i287 = shufflevector <8 x float> %15, <8 x float> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i288 = shufflevector <8 x float> %15, <8 x float> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %16 = fadd <4 x float> %res.i287, %res.i288
  %res.i289 = shufflevector <4 x float> %16, <4 x float> poison, <2 x i32> <i32 0, i32 1>
  %res.i290 = shufflevector <4 x float> %16, <4 x float> poison, <2 x i32> <i32 2, i32 3>
  %17 = fadd <2 x float> %res.i289, %res.i290
  %res.i291 = shufflevector <2 x float> %17, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i292 = shufflevector <2 x float> %17, <2 x float> poison, <1 x i32> <i32 1>
  %18 = fadd <1 x float> %res.i291, %res.i292
  %19 = extractelement <1 x float> %18, i64 0
  %res.i277 = shufflevector <16 x float> %.unbox5, <16 x float> poison, <8 x i32> <i32 0, i32 1, i32 2, i32 3, i32 4, i32 5, i32 6, i32 7>
  %res.i278 = shufflevector <16 x float> %.unbox5, <16 x float> poison, <8 x i32> <i32 8, i32 9, i32 10, i32 11, i32 12, i32 13, i32 14, i32 15>
  %20 = fadd <8 x float> %res.i277, %res.i278
  %res.i279 = shufflevector <8 x float> %20, <8 x float> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i280 = shufflevector <8 x float> %20, <8 x float> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %21 = fadd <4 x float> %res.i279, %res.i280
  %res.i281 = shufflevector <4 x float> %21, <4 x float> poison, <2 x i32> <i32 0, i32 1>
  %res.i282 = shufflevector <4 x float> %21, <4 x float> poison, <2 x i32> <i32 2, i32 3>
  %22 = fadd <2 x float> %res.i281, %res.i282
  %res.i283 = shufflevector <2 x float> %22, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i284 = shufflevector <2 x float> %22, <2 x float> poison, <1 x i32> <i32 1>
  %23 = fadd <1 x float> %res.i283, %res.i284
  %24 = extractelement <1 x float> %23, i64 0
  %25 = fadd float %24, %value_phi23.lcssa
  %26 = fadd float %19, %value_phi24.lcssa
  %"new::Complex.unbox.fca.0.insert" = insertvalue [2 x float] zeroinitializer, float %25, 0
  %"new::Complex.unbox.fca.1.insert" = insertvalue [2 x float] %"new::Complex.unbox.fca.0.insert", float %26, 1
  ret [2 x float] %"new::Complex.unbox.fca.1.insert"

pass:                                             ; preds = %L7
  %27 = add nsw i64 %"n::Int64", 1
  %28 = sub i64 %27, %value_phi
  %29 = sdiv i64 %28, 16
  %30 = shl nsw i64 %29, 4
  %31 = add i64 %30, %value_phi
  %.not294295 = icmp sgt i64 %31, %"n::Int64"
  br i1 %.not294295, label %L744, label %L742.lr.ph

L742.lr.ph:                                       ; preds = %pass
  %memoryref_data = load ptr, ptr %0, align 8
  %memoryref_data41 = load ptr, ptr %1, align 8
  br label %L742

guard_exit201:                                    ; preds = %L7
  %32 = add i64 %.unbox, %value_phi
  %33 = load ptr, ptr %0, align 8
  %34 = shl i64 %32, 3
  %35 = getelementptr i8, ptr %33, i64 %34
  %36 = getelementptr i8, ptr %35, i64 -8
  %res.i = load <32 x float>, ptr %36, align 4
  %res.i266 = shufflevector <32 x float> %res.i, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i267 = shufflevector <32 x float> %res.i, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %37 = add i64 %.unbox3, %value_phi
  %38 = load ptr, ptr %1, align 8
  %39 = shl i64 %37, 3
  %40 = getelementptr i8, ptr %38, i64 %39
  %41 = getelementptr i8, ptr %40, i64 -8
  %res.i268 = load <32 x float>, ptr %41, align 4
  %res.i269 = shufflevector <32 x float> %res.i268, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i270 = shufflevector <32 x float> %res.i268, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %42 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i266, <16 x float> %res.i269, <16 x float> %.unbox5)
  %43 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i267, <16 x float> %res.i270, <16 x float> %42)
  %44 = fneg <16 x float> %res.i267
  %45 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i266, <16 x float> %res.i270, <16 x float> %.unbox7)
  %46 = call <16 x float> @llvm.fma.v16f32(<16 x float> %44, <16 x float> %res.i269, <16 x float> %45)
  %47 = add i64 %value_phi, 16
  br label %L7
}
