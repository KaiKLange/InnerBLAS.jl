; Function Signature: vdot(Base.Val{8}, Base.Val{2}, InnerBLAS.UnitStride, InnerBLAS.ConjTrans, Array{Base.Complex{Float64}, 1}, Array{Base.Complex{Float64}, 1}, Int64)
define void @julia_vdot_3814(ptr noalias nocapture noundef nonnull sret([2 x double]) align 8 dereferenceable(16) %sret_return, ptr noundef nonnull align 8 dereferenceable(24) %"x::Array", ptr noundef nonnull align 8 dereferenceable(24) %"y::Array", i64 signext %"n::Int64") #0 {
guard_exit119:
  br label %L11

L11:                                              ; preds = %guard_exit124, %guard_exit119
  %.unbox = phi <8 x double> [ zeroinitializer, %guard_exit119 ], [ %35, %guard_exit124 ]
  %"[2]_ptr.unbox" = phi <8 x double> [ zeroinitializer, %guard_exit119 ], [ %42, %guard_exit124 ]
  %.unbox6 = phi <8 x double> [ zeroinitializer, %guard_exit119 ], [ %38, %guard_exit124 ]
  %"[2]_ptr8.unbox" = phi <8 x double> [ zeroinitializer, %guard_exit119 ], [ %45, %guard_exit124 ]
  %value_phi = phi i64 [ 1, %guard_exit119 ], [ %46, %guard_exit124 ]
  %0 = add i64 %value_phi, 15
  %.not.not = icmp sgt i64 %0, %"n::Int64"
  br i1 %.not.not, label %L126, label %guard_exit124

L126:                                             ; preds = %L11
  %1 = add i64 %value_phi, 7
  %.not280 = icmp sgt i64 %1, %"n::Int64"
  br i1 %.not280, label %pass, label %guard_pass178

L344:                                             ; preds = %L344.lr.ph, %L344
  %value_phi35286 = phi i64 [ %26, %L344.lr.ph ], [ %9, %L344 ]
  %value_phi32285 = phi double [ 0.000000e+00, %L344.lr.ph ], [ %8, %L344 ]
  %value_phi31284 = phi double [ 0.000000e+00, %L344.lr.ph ], [ %6, %L344 ]
  %memoryref_offset = shl i64 %value_phi35286, 4
  %2 = getelementptr i8, ptr %memoryref_data, i64 %memoryref_offset
  %memoryref_data37 = getelementptr i8, ptr %2, i64 -16
  %.sroa.0231.0.copyload = load double, ptr %memoryref_data37, align 8
  %.sroa.5232.0.memoryref_data37.sroa_idx = getelementptr i8, ptr %2, i64 -8
  %.sroa.5232.0.copyload = load double, ptr %.sroa.5232.0.memoryref_data37.sroa_idx, align 8
  %3 = fneg double %.sroa.5232.0.copyload
  %4 = getelementptr i8, ptr %memoryref_data40, i64 %memoryref_offset
  %memoryref_data48 = getelementptr i8, ptr %4, i64 -16
  %.sroa.0.0.copyload = load double, ptr %memoryref_data48, align 8
  %.sroa.5.0.memoryref_data48.sroa_idx = getelementptr i8, ptr %4, i64 -8
  %.sroa.5.0.copyload = load double, ptr %.sroa.5.0.memoryref_data48.sroa_idx, align 8
  %5 = call double @llvm.fma.f64(double %.sroa.0231.0.copyload, double %.sroa.0.0.copyload, double %value_phi31284)
  %6 = call double @llvm.fma.f64(double %.sroa.5232.0.copyload, double %.sroa.5.0.copyload, double %5)
  %7 = call double @llvm.fma.f64(double %.sroa.0231.0.copyload, double %.sroa.5.0.copyload, double %value_phi32285)
  %8 = call double @llvm.fma.f64(double %3, double %.sroa.0.0.copyload, double %7)
  %9 = add i64 %value_phi35286, 1
  %.not282 = icmp sgt i64 %9, %"n::Int64"
  br i1 %.not282, label %L346, label %L344

L346:                                             ; preds = %pass, %L344
  %value_phi31.lcssa = phi double [ 0.000000e+00, %pass ], [ %6, %L344 ]
  %value_phi32.lcssa = phi double [ 0.000000e+00, %pass ], [ %8, %L344 ]
  %10 = fadd <8 x double> %.sroa.0240.0, %"[2]_ptr8.unbox"
  %res.i274 = shufflevector <8 x double> %10, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i275 = shufflevector <8 x double> %10, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %11 = fadd <4 x double> %res.i274, %res.i275
  %res.i276 = shufflevector <4 x double> %11, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i277 = shufflevector <4 x double> %11, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %12 = fadd <2 x double> %res.i276, %res.i277
  %res.i278 = shufflevector <2 x double> %12, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i279 = shufflevector <2 x double> %12, <2 x double> poison, <1 x i32> <i32 1>
  %13 = fadd <1 x double> %res.i278, %res.i279
  %14 = extractelement <1 x double> %13, i64 0
  %15 = fadd <8 x double> %.sroa.0243.0, %"[2]_ptr.unbox"
  %res.i268 = shufflevector <8 x double> %15, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i269 = shufflevector <8 x double> %15, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %16 = fadd <4 x double> %res.i268, %res.i269
  %res.i270 = shufflevector <4 x double> %16, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i271 = shufflevector <4 x double> %16, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %17 = fadd <2 x double> %res.i270, %res.i271
  %res.i272 = shufflevector <2 x double> %17, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i273 = shufflevector <2 x double> %17, <2 x double> poison, <1 x i32> <i32 1>
  %18 = fadd <1 x double> %res.i272, %res.i273
  %19 = extractelement <1 x double> %18, i64 0
  %20 = fadd double %19, %value_phi31.lcssa
  %21 = fadd double %14, %value_phi32.lcssa
  store double %20, ptr %sret_return, align 8
  %"new::Complex.sroa.2.0.sret_return.sroa_idx" = getelementptr inbounds i8, ptr %sret_return, i64 8
  store double %21, ptr %"new::Complex.sroa.2.0.sret_return.sroa_idx", align 8
  ret void

pass:                                             ; preds = %guard_pass178, %L126
  %.sroa.0240.0 = phi <8 x double> [ %58, %guard_pass178 ], [ %.unbox6, %L126 ]
  %.sroa.0243.0 = phi <8 x double> [ %55, %guard_pass178 ], [ %.unbox, %L126 ]
  %22 = add nsw i64 %"n::Int64", 1
  %23 = sub i64 %22, %value_phi
  %24 = sdiv i64 %23, 8
  %25 = shl nsw i64 %24, 3
  %26 = add i64 %25, %value_phi
  %.not282283 = icmp sgt i64 %26, %"n::Int64"
  br i1 %.not282283, label %L346, label %L344.lr.ph

L344.lr.ph:                                       ; preds = %pass
  %memoryref_data = load ptr, ptr %"x::Array", align 8
  %memoryref_data40 = load ptr, ptr %"y::Array", align 8
  br label %L344

guard_exit124:                                    ; preds = %L11
  %27 = load ptr, ptr %"x::Array", align 8
  %28 = shl i64 %value_phi, 4
  %29 = getelementptr i8, ptr %27, i64 %28
  %30 = getelementptr i8, ptr %29, i64 -16
  %res.i = load <16 x double>, ptr %30, align 8
  %res.i245 = shufflevector <16 x double> %res.i, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i246 = shufflevector <16 x double> %res.i, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %31 = load ptr, ptr %"y::Array", align 8
  %32 = getelementptr i8, ptr %31, i64 %28
  %33 = getelementptr i8, ptr %32, i64 -16
  %res.i247 = load <16 x double>, ptr %33, align 8
  %res.i248 = shufflevector <16 x double> %res.i247, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i249 = shufflevector <16 x double> %res.i247, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %34 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i245, <8 x double> %res.i248, <8 x double> %.unbox)
  %35 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i246, <8 x double> %res.i249, <8 x double> %34)
  %36 = fneg <8 x double> %res.i246
  %37 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i245, <8 x double> %res.i249, <8 x double> %.unbox6)
  %38 = call <8 x double> @llvm.fma.v8f64(<8 x double> %36, <8 x double> %res.i248, <8 x double> %37)
  %39 = getelementptr i8, ptr %29, i64 112
  %res.i250 = load <16 x double>, ptr %39, align 8
  %res.i251 = shufflevector <16 x double> %res.i250, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i252 = shufflevector <16 x double> %res.i250, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %40 = getelementptr i8, ptr %32, i64 112
  %res.i253 = load <16 x double>, ptr %40, align 8
  %res.i254 = shufflevector <16 x double> %res.i253, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i255 = shufflevector <16 x double> %res.i253, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %41 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i251, <8 x double> %res.i254, <8 x double> %"[2]_ptr.unbox")
  %42 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i252, <8 x double> %res.i255, <8 x double> %41)
  %43 = fneg <8 x double> %res.i252
  %44 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i251, <8 x double> %res.i255, <8 x double> %"[2]_ptr8.unbox")
  %45 = call <8 x double> @llvm.fma.v8f64(<8 x double> %43, <8 x double> %res.i254, <8 x double> %44)
  %46 = add i64 %value_phi, 16
  br label %L11

guard_pass178:                                    ; preds = %L126
  %47 = load ptr, ptr %"x::Array", align 8
  %48 = shl i64 %value_phi, 4
  %49 = getelementptr i8, ptr %47, i64 %48
  %50 = getelementptr i8, ptr %49, i64 -16
  %res.i256 = load <16 x double>, ptr %50, align 8
  %res.i257 = shufflevector <16 x double> %res.i256, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i258 = shufflevector <16 x double> %res.i256, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %51 = load ptr, ptr %"y::Array", align 8
  %52 = getelementptr i8, ptr %51, i64 %48
  %53 = getelementptr i8, ptr %52, i64 -16
  %res.i259 = load <16 x double>, ptr %53, align 8
  %res.i260 = shufflevector <16 x double> %res.i259, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i261 = shufflevector <16 x double> %res.i259, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %54 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i257, <8 x double> %res.i260, <8 x double> %.unbox)
  %55 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i258, <8 x double> %res.i261, <8 x double> %54)
  %56 = fneg <8 x double> %res.i258
  %57 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i257, <8 x double> %res.i261, <8 x double> %.unbox6)
  %58 = call <8 x double> @llvm.fma.v8f64(<8 x double> %56, <8 x double> %res.i260, <8 x double> %57)
  br label %pass
}
