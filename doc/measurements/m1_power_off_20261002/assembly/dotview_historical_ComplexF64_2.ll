; Function Signature: vdot(Base.Val{8}, Base.Val{2}, Historical.InnerBLAS.UnitStride, Historical.InnerBLAS.ConjTrans, Base.SubArray{Base.Complex{Float64}, 1, Array{Base.Complex{Float64}, 1}, Tuple{Base.UnitRange{Int64}}, true}, Base.SubArray{Base.Complex{Float64}, 1, Array{Base.Complex{Float64}, 1}, Tuple{Base.UnitRange{Int64}}, true}, Int64)
define void @julia_vdot_6633(ptr noalias nocapture noundef nonnull sret([2 x double]) align 8 dereferenceable(16) %sret_return, ptr nocapture noundef nonnull readonly align 8 dereferenceable(40) %"x::SubArray", ptr nocapture readonly %.roots.x, ptr nocapture noundef nonnull readonly align 8 dereferenceable(40) %"y::SubArray", ptr nocapture readonly %.roots.y, i64 signext %"n::Int64") #0 {
guard_exit139:
  %0 = load ptr, ptr %.roots.x, align 8
  %1 = load ptr, ptr %.roots.y, align 8
  %2 = getelementptr inbounds i8, ptr %"x::SubArray", i64 24
  %.unbox = load i64, ptr %2, align 8
  %3 = getelementptr inbounds i8, ptr %"y::SubArray", i64 24
  %.unbox5 = load i64, ptr %3, align 8
  br label %L11

L11:                                              ; preds = %guard_exit144, %guard_exit139
  %.unbox7 = phi <8 x double> [ zeroinitializer, %guard_exit139 ], [ %44, %guard_exit144 ]
  %"[2]_ptr.unbox" = phi <8 x double> [ zeroinitializer, %guard_exit139 ], [ %58, %guard_exit144 ]
  %.unbox9 = phi <8 x double> [ zeroinitializer, %guard_exit139 ], [ %47, %guard_exit144 ]
  %"[2]_ptr11.unbox" = phi <8 x double> [ zeroinitializer, %guard_exit139 ], [ %61, %guard_exit144 ]
  %value_phi = phi i64 [ 1, %guard_exit139 ], [ %62, %guard_exit144 ]
  %4 = add i64 %value_phi, 15
  %.not.not = icmp sgt i64 %4, %"n::Int64"
  br i1 %.not.not, label %L138, label %guard_exit144

L138:                                             ; preds = %L11
  %5 = add i64 %value_phi, 7
  %.not300 = icmp sgt i64 %5, %"n::Int64"
  br i1 %.not300, label %pass, label %guard_pass198

L412:                                             ; preds = %L412.lr.ph, %L412
  %value_phi44306 = phi i64 [ %32, %L412.lr.ph ], [ %15, %L412 ]
  %value_phi41305 = phi double [ 0.000000e+00, %L412.lr.ph ], [ %14, %L412 ]
  %value_phi40304 = phi double [ 0.000000e+00, %L412.lr.ph ], [ %12, %L412 ]
  %6 = add i64 %.unbox, %value_phi44306
  %memoryref_offset = shl i64 %6, 4
  %7 = getelementptr i8, ptr %memoryref_data, i64 %memoryref_offset
  %memoryref_data49 = getelementptr i8, ptr %7, i64 -16
  %.sroa.0251.0.copyload = load double, ptr %memoryref_data49, align 8
  %.sroa.5252.0.memoryref_data49.sroa_idx = getelementptr i8, ptr %7, i64 -8
  %.sroa.5252.0.copyload = load double, ptr %.sroa.5252.0.memoryref_data49.sroa_idx, align 8
  %8 = fneg double %.sroa.5252.0.copyload
  %9 = add i64 %.unbox5, %value_phi44306
  %memoryref_offset60 = shl i64 %9, 4
  %10 = getelementptr i8, ptr %memoryref_data58, i64 %memoryref_offset60
  %memoryref_data66 = getelementptr i8, ptr %10, i64 -16
  %.sroa.0.0.copyload = load double, ptr %memoryref_data66, align 8
  %.sroa.5.0.memoryref_data66.sroa_idx = getelementptr i8, ptr %10, i64 -8
  %.sroa.5.0.copyload = load double, ptr %.sroa.5.0.memoryref_data66.sroa_idx, align 8
  %11 = call double @llvm.fma.f64(double %.sroa.0251.0.copyload, double %.sroa.0.0.copyload, double %value_phi40304)
  %12 = call double @llvm.fma.f64(double %.sroa.5252.0.copyload, double %.sroa.5.0.copyload, double %11)
  %13 = call double @llvm.fma.f64(double %.sroa.0251.0.copyload, double %.sroa.5.0.copyload, double %value_phi41305)
  %14 = call double @llvm.fma.f64(double %8, double %.sroa.0.0.copyload, double %13)
  %15 = add i64 %value_phi44306, 1
  %.not302 = icmp sgt i64 %15, %"n::Int64"
  br i1 %.not302, label %L414, label %L412

L414:                                             ; preds = %pass, %L412
  %value_phi40.lcssa = phi double [ 0.000000e+00, %pass ], [ %12, %L412 ]
  %value_phi41.lcssa = phi double [ 0.000000e+00, %pass ], [ %14, %L412 ]
  %16 = fadd <8 x double> %.sroa.0260.0, %"[2]_ptr11.unbox"
  %res.i294 = shufflevector <8 x double> %16, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i295 = shufflevector <8 x double> %16, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %17 = fadd <4 x double> %res.i294, %res.i295
  %res.i296 = shufflevector <4 x double> %17, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i297 = shufflevector <4 x double> %17, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %18 = fadd <2 x double> %res.i296, %res.i297
  %res.i298 = shufflevector <2 x double> %18, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i299 = shufflevector <2 x double> %18, <2 x double> poison, <1 x i32> <i32 1>
  %19 = fadd <1 x double> %res.i298, %res.i299
  %20 = extractelement <1 x double> %19, i64 0
  %21 = fadd <8 x double> %.sroa.0263.0, %"[2]_ptr.unbox"
  %res.i288 = shufflevector <8 x double> %21, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i289 = shufflevector <8 x double> %21, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %22 = fadd <4 x double> %res.i288, %res.i289
  %res.i290 = shufflevector <4 x double> %22, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i291 = shufflevector <4 x double> %22, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %23 = fadd <2 x double> %res.i290, %res.i291
  %res.i292 = shufflevector <2 x double> %23, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i293 = shufflevector <2 x double> %23, <2 x double> poison, <1 x i32> <i32 1>
  %24 = fadd <1 x double> %res.i292, %res.i293
  %25 = extractelement <1 x double> %24, i64 0
  %26 = fadd double %25, %value_phi40.lcssa
  %27 = fadd double %20, %value_phi41.lcssa
  store double %26, ptr %sret_return, align 8
  %"new::Complex.sroa.2.0.sret_return.sroa_idx" = getelementptr inbounds i8, ptr %sret_return, i64 8
  store double %27, ptr %"new::Complex.sroa.2.0.sret_return.sroa_idx", align 8
  ret void

pass:                                             ; preds = %guard_pass198, %L138
  %.sroa.0260.0 = phi <8 x double> [ %77, %guard_pass198 ], [ %.unbox9, %L138 ]
  %.sroa.0263.0 = phi <8 x double> [ %74, %guard_pass198 ], [ %.unbox7, %L138 ]
  %28 = add nsw i64 %"n::Int64", 1
  %29 = sub i64 %28, %value_phi
  %30 = sdiv i64 %29, 8
  %31 = shl nsw i64 %30, 3
  %32 = add i64 %31, %value_phi
  %.not302303 = icmp sgt i64 %32, %"n::Int64"
  br i1 %.not302303, label %L414, label %L412.lr.ph

L412.lr.ph:                                       ; preds = %pass
  %memoryref_data = load ptr, ptr %0, align 8
  %memoryref_data58 = load ptr, ptr %1, align 8
  br label %L412

guard_exit144:                                    ; preds = %L11
  %33 = add i64 %.unbox, %value_phi
  %34 = load ptr, ptr %0, align 8
  %35 = shl i64 %33, 4
  %36 = getelementptr i8, ptr %34, i64 %35
  %37 = getelementptr i8, ptr %36, i64 -16
  %res.i = load <16 x double>, ptr %37, align 8
  %res.i265 = shufflevector <16 x double> %res.i, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i266 = shufflevector <16 x double> %res.i, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %38 = add i64 %.unbox5, %value_phi
  %39 = load ptr, ptr %1, align 8
  %40 = shl i64 %38, 4
  %41 = getelementptr i8, ptr %39, i64 %40
  %42 = getelementptr i8, ptr %41, i64 -16
  %res.i267 = load <16 x double>, ptr %42, align 8
  %res.i268 = shufflevector <16 x double> %res.i267, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i269 = shufflevector <16 x double> %res.i267, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %43 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i265, <8 x double> %res.i268, <8 x double> %.unbox7)
  %44 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i266, <8 x double> %res.i269, <8 x double> %43)
  %45 = fneg <8 x double> %res.i266
  %46 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i265, <8 x double> %res.i269, <8 x double> %.unbox9)
  %47 = call <8 x double> @llvm.fma.v8f64(<8 x double> %45, <8 x double> %res.i268, <8 x double> %46)
  %48 = add nuw nsw i64 %value_phi, 8
  %49 = add i64 %.unbox, %48
  %50 = shl i64 %49, 4
  %51 = getelementptr i8, ptr %34, i64 %50
  %52 = getelementptr i8, ptr %51, i64 -16
  %res.i270 = load <16 x double>, ptr %52, align 8
  %res.i271 = shufflevector <16 x double> %res.i270, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i272 = shufflevector <16 x double> %res.i270, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %53 = add i64 %.unbox5, %48
  %54 = shl i64 %53, 4
  %55 = getelementptr i8, ptr %39, i64 %54
  %56 = getelementptr i8, ptr %55, i64 -16
  %res.i273 = load <16 x double>, ptr %56, align 8
  %res.i274 = shufflevector <16 x double> %res.i273, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i275 = shufflevector <16 x double> %res.i273, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %57 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i271, <8 x double> %res.i274, <8 x double> %"[2]_ptr.unbox")
  %58 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i272, <8 x double> %res.i275, <8 x double> %57)
  %59 = fneg <8 x double> %res.i272
  %60 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i271, <8 x double> %res.i275, <8 x double> %"[2]_ptr11.unbox")
  %61 = call <8 x double> @llvm.fma.v8f64(<8 x double> %59, <8 x double> %res.i274, <8 x double> %60)
  %62 = add i64 %value_phi, 16
  br label %L11

guard_pass198:                                    ; preds = %L138
  %63 = add i64 %.unbox, %value_phi
  %64 = load ptr, ptr %0, align 8
  %65 = shl i64 %63, 4
  %66 = getelementptr i8, ptr %64, i64 %65
  %67 = getelementptr i8, ptr %66, i64 -16
  %res.i276 = load <16 x double>, ptr %67, align 8
  %res.i277 = shufflevector <16 x double> %res.i276, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i278 = shufflevector <16 x double> %res.i276, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %68 = add i64 %.unbox5, %value_phi
  %69 = load ptr, ptr %1, align 8
  %70 = shl i64 %68, 4
  %71 = getelementptr i8, ptr %69, i64 %70
  %72 = getelementptr i8, ptr %71, i64 -16
  %res.i279 = load <16 x double>, ptr %72, align 8
  %res.i280 = shufflevector <16 x double> %res.i279, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i281 = shufflevector <16 x double> %res.i279, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %73 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i277, <8 x double> %res.i280, <8 x double> %.unbox7)
  %74 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i278, <8 x double> %res.i281, <8 x double> %73)
  %75 = fneg <8 x double> %res.i278
  %76 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i277, <8 x double> %res.i281, <8 x double> %.unbox9)
  %77 = call <8 x double> @llvm.fma.v8f64(<8 x double> %75, <8 x double> %res.i280, <8 x double> %76)
  br label %pass
}
