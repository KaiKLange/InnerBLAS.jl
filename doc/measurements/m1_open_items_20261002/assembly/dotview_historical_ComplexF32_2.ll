; Function Signature: vdot(Base.Val{16}, Base.Val{2}, Historical.InnerBLAS.UnitStride, Historical.InnerBLAS.ConjTrans, Base.SubArray{Base.Complex{Float32}, 1, Array{Base.Complex{Float32}, 1}, Tuple{Base.UnitRange{Int64}}, true}, Base.SubArray{Base.Complex{Float32}, 1, Array{Base.Complex{Float32}, 1}, Tuple{Base.UnitRange{Int64}}, true}, Int64)
define [2 x float] @julia_vdot_7093(ptr nocapture noundef nonnull readonly align 8 dereferenceable(40) %"x::SubArray", ptr nocapture readonly %.roots.x, ptr nocapture noundef nonnull readonly align 8 dereferenceable(40) %"y::SubArray", ptr nocapture readonly %.roots.y, i64 signext %"n::Int64") #0 {
guard_exit233:
  %0 = load ptr, ptr %.roots.x, align 8
  %1 = load ptr, ptr %.roots.y, align 8
  %2 = getelementptr inbounds i8, ptr %"x::SubArray", i64 24
  %.unbox = load i64, ptr %2, align 8
  %3 = getelementptr inbounds i8, ptr %"y::SubArray", i64 24
  %.unbox5 = load i64, ptr %3, align 8
  br label %L11

L11:                                              ; preds = %guard_exit238, %guard_exit233
  %.unbox7 = phi <16 x float> [ zeroinitializer, %guard_exit233 ], [ %46, %guard_exit238 ]
  %"[2]_ptr.unbox" = phi <16 x float> [ zeroinitializer, %guard_exit233 ], [ %60, %guard_exit238 ]
  %.unbox9 = phi <16 x float> [ zeroinitializer, %guard_exit233 ], [ %49, %guard_exit238 ]
  %"[2]_ptr11.unbox" = phi <16 x float> [ zeroinitializer, %guard_exit233 ], [ %63, %guard_exit238 ]
  %value_phi = phi i64 [ 1, %guard_exit233 ], [ %64, %guard_exit238 ]
  %4 = add i64 %value_phi, 31
  %.not.not = icmp sgt i64 %4, %"n::Int64"
  br i1 %.not.not, label %L138, label %guard_exit238

L138:                                             ; preds = %L11
  %5 = add i64 %value_phi, 15
  %.not398 = icmp sgt i64 %5, %"n::Int64"
  br i1 %.not398, label %pass, label %guard_pass292

L856:                                             ; preds = %L856.lr.ph, %L856
  %value_phi44404 = phi i64 [ %34, %L856.lr.ph ], [ %15, %L856 ]
  %value_phi41403 = phi float [ 0.000000e+00, %L856.lr.ph ], [ %14, %L856 ]
  %value_phi40402 = phi float [ 0.000000e+00, %L856.lr.ph ], [ %12, %L856 ]
  %6 = add i64 %.unbox, %value_phi44404
  %memoryref_offset = shl i64 %6, 3
  %7 = getelementptr i8, ptr %memoryref_data, i64 %memoryref_offset
  %memoryref_data49 = getelementptr i8, ptr %7, i64 -8
  %.sroa.0345.0.copyload = load float, ptr %memoryref_data49, align 4
  %.sroa.5346.0.memoryref_data49.sroa_idx = getelementptr i8, ptr %7, i64 -4
  %.sroa.5346.0.copyload = load float, ptr %.sroa.5346.0.memoryref_data49.sroa_idx, align 4
  %8 = fneg float %.sroa.5346.0.copyload
  %9 = add i64 %.unbox5, %value_phi44404
  %memoryref_offset60 = shl i64 %9, 3
  %10 = getelementptr i8, ptr %memoryref_data58, i64 %memoryref_offset60
  %memoryref_data66 = getelementptr i8, ptr %10, i64 -8
  %.sroa.0.0.copyload = load float, ptr %memoryref_data66, align 4
  %.sroa.5.0.memoryref_data66.sroa_idx = getelementptr i8, ptr %10, i64 -4
  %.sroa.5.0.copyload = load float, ptr %.sroa.5.0.memoryref_data66.sroa_idx, align 4
  %11 = call float @llvm.fma.f32(float %.sroa.0345.0.copyload, float %.sroa.0.0.copyload, float %value_phi40402)
  %12 = call float @llvm.fma.f32(float %.sroa.5346.0.copyload, float %.sroa.5.0.copyload, float %11)
  %13 = call float @llvm.fma.f32(float %.sroa.0345.0.copyload, float %.sroa.5.0.copyload, float %value_phi41403)
  %14 = call float @llvm.fma.f32(float %8, float %.sroa.0.0.copyload, float %13)
  %15 = add i64 %value_phi44404, 1
  %.not400 = icmp sgt i64 %15, %"n::Int64"
  br i1 %.not400, label %L858, label %L856

L858:                                             ; preds = %pass, %L856
  %value_phi40.lcssa = phi float [ 0.000000e+00, %pass ], [ %12, %L856 ]
  %value_phi41.lcssa = phi float [ 0.000000e+00, %pass ], [ %14, %L856 ]
  %16 = fadd <16 x float> %.sroa.0354.0, %"[2]_ptr11.unbox"
  %res.i390 = shufflevector <16 x float> %16, <16 x float> poison, <8 x i32> <i32 0, i32 1, i32 2, i32 3, i32 4, i32 5, i32 6, i32 7>
  %res.i391 = shufflevector <16 x float> %16, <16 x float> poison, <8 x i32> <i32 8, i32 9, i32 10, i32 11, i32 12, i32 13, i32 14, i32 15>
  %17 = fadd <8 x float> %res.i390, %res.i391
  %res.i392 = shufflevector <8 x float> %17, <8 x float> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i393 = shufflevector <8 x float> %17, <8 x float> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %18 = fadd <4 x float> %res.i392, %res.i393
  %res.i394 = shufflevector <4 x float> %18, <4 x float> poison, <2 x i32> <i32 0, i32 1>
  %res.i395 = shufflevector <4 x float> %18, <4 x float> poison, <2 x i32> <i32 2, i32 3>
  %19 = fadd <2 x float> %res.i394, %res.i395
  %res.i396 = shufflevector <2 x float> %19, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i397 = shufflevector <2 x float> %19, <2 x float> poison, <1 x i32> <i32 1>
  %20 = fadd <1 x float> %res.i396, %res.i397
  %21 = extractelement <1 x float> %20, i64 0
  %22 = fadd <16 x float> %.sroa.0357.0, %"[2]_ptr.unbox"
  %res.i382 = shufflevector <16 x float> %22, <16 x float> poison, <8 x i32> <i32 0, i32 1, i32 2, i32 3, i32 4, i32 5, i32 6, i32 7>
  %res.i383 = shufflevector <16 x float> %22, <16 x float> poison, <8 x i32> <i32 8, i32 9, i32 10, i32 11, i32 12, i32 13, i32 14, i32 15>
  %23 = fadd <8 x float> %res.i382, %res.i383
  %res.i384 = shufflevector <8 x float> %23, <8 x float> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i385 = shufflevector <8 x float> %23, <8 x float> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %24 = fadd <4 x float> %res.i384, %res.i385
  %res.i386 = shufflevector <4 x float> %24, <4 x float> poison, <2 x i32> <i32 0, i32 1>
  %res.i387 = shufflevector <4 x float> %24, <4 x float> poison, <2 x i32> <i32 2, i32 3>
  %25 = fadd <2 x float> %res.i386, %res.i387
  %res.i388 = shufflevector <2 x float> %25, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i389 = shufflevector <2 x float> %25, <2 x float> poison, <1 x i32> <i32 1>
  %26 = fadd <1 x float> %res.i388, %res.i389
  %27 = extractelement <1 x float> %26, i64 0
  %28 = fadd float %27, %value_phi40.lcssa
  %29 = fadd float %21, %value_phi41.lcssa
  %"new::Complex.unbox.fca.0.insert" = insertvalue [2 x float] zeroinitializer, float %28, 0
  %"new::Complex.unbox.fca.1.insert" = insertvalue [2 x float] %"new::Complex.unbox.fca.0.insert", float %29, 1
  ret [2 x float] %"new::Complex.unbox.fca.1.insert"

pass:                                             ; preds = %guard_pass292, %L138
  %.sroa.0354.0 = phi <16 x float> [ %79, %guard_pass292 ], [ %.unbox9, %L138 ]
  %.sroa.0357.0 = phi <16 x float> [ %76, %guard_pass292 ], [ %.unbox7, %L138 ]
  %30 = add nsw i64 %"n::Int64", 1
  %31 = sub i64 %30, %value_phi
  %32 = sdiv i64 %31, 16
  %33 = shl nsw i64 %32, 4
  %34 = add i64 %33, %value_phi
  %.not400401 = icmp sgt i64 %34, %"n::Int64"
  br i1 %.not400401, label %L858, label %L856.lr.ph

L856.lr.ph:                                       ; preds = %pass
  %memoryref_data = load ptr, ptr %0, align 8
  %memoryref_data58 = load ptr, ptr %1, align 8
  br label %L856

guard_exit238:                                    ; preds = %L11
  %35 = add i64 %.unbox, %value_phi
  %36 = load ptr, ptr %0, align 8
  %37 = shl i64 %35, 3
  %38 = getelementptr i8, ptr %36, i64 %37
  %39 = getelementptr i8, ptr %38, i64 -8
  %res.i = load <32 x float>, ptr %39, align 4
  %res.i359 = shufflevector <32 x float> %res.i, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i360 = shufflevector <32 x float> %res.i, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %40 = add i64 %.unbox5, %value_phi
  %41 = load ptr, ptr %1, align 8
  %42 = shl i64 %40, 3
  %43 = getelementptr i8, ptr %41, i64 %42
  %44 = getelementptr i8, ptr %43, i64 -8
  %res.i361 = load <32 x float>, ptr %44, align 4
  %res.i362 = shufflevector <32 x float> %res.i361, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i363 = shufflevector <32 x float> %res.i361, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %45 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i359, <16 x float> %res.i362, <16 x float> %.unbox7)
  %46 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i360, <16 x float> %res.i363, <16 x float> %45)
  %47 = fneg <16 x float> %res.i360
  %48 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i359, <16 x float> %res.i363, <16 x float> %.unbox9)
  %49 = call <16 x float> @llvm.fma.v16f32(<16 x float> %47, <16 x float> %res.i362, <16 x float> %48)
  %50 = add nuw nsw i64 %value_phi, 16
  %51 = add i64 %.unbox, %50
  %52 = shl i64 %51, 3
  %53 = getelementptr i8, ptr %36, i64 %52
  %54 = getelementptr i8, ptr %53, i64 -8
  %res.i364 = load <32 x float>, ptr %54, align 4
  %res.i365 = shufflevector <32 x float> %res.i364, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i366 = shufflevector <32 x float> %res.i364, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %55 = add i64 %.unbox5, %50
  %56 = shl i64 %55, 3
  %57 = getelementptr i8, ptr %41, i64 %56
  %58 = getelementptr i8, ptr %57, i64 -8
  %res.i367 = load <32 x float>, ptr %58, align 4
  %res.i368 = shufflevector <32 x float> %res.i367, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i369 = shufflevector <32 x float> %res.i367, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %59 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i365, <16 x float> %res.i368, <16 x float> %"[2]_ptr.unbox")
  %60 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i366, <16 x float> %res.i369, <16 x float> %59)
  %61 = fneg <16 x float> %res.i366
  %62 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i365, <16 x float> %res.i369, <16 x float> %"[2]_ptr11.unbox")
  %63 = call <16 x float> @llvm.fma.v16f32(<16 x float> %61, <16 x float> %res.i368, <16 x float> %62)
  %64 = add i64 %value_phi, 32
  br label %L11

guard_pass292:                                    ; preds = %L138
  %65 = add i64 %.unbox, %value_phi
  %66 = load ptr, ptr %0, align 8
  %67 = shl i64 %65, 3
  %68 = getelementptr i8, ptr %66, i64 %67
  %69 = getelementptr i8, ptr %68, i64 -8
  %res.i370 = load <32 x float>, ptr %69, align 4
  %res.i371 = shufflevector <32 x float> %res.i370, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i372 = shufflevector <32 x float> %res.i370, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %70 = add i64 %.unbox5, %value_phi
  %71 = load ptr, ptr %1, align 8
  %72 = shl i64 %70, 3
  %73 = getelementptr i8, ptr %71, i64 %72
  %74 = getelementptr i8, ptr %73, i64 -8
  %res.i373 = load <32 x float>, ptr %74, align 4
  %res.i374 = shufflevector <32 x float> %res.i373, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i375 = shufflevector <32 x float> %res.i373, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %75 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i371, <16 x float> %res.i374, <16 x float> %.unbox7)
  %76 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i372, <16 x float> %res.i375, <16 x float> %75)
  %77 = fneg <16 x float> %res.i372
  %78 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i371, <16 x float> %res.i375, <16 x float> %.unbox9)
  %79 = call <16 x float> @llvm.fma.v16f32(<16 x float> %77, <16 x float> %res.i374, <16 x float> %78)
  br label %pass
}
