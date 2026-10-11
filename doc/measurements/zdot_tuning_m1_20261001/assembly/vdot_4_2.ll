; Function Signature: vdot(Base.Val{4}, Base.Val{2}, InnerBLAS.UnitStride, InnerBLAS.ConjTrans, Array{Base.Complex{Float64}, 1}, Array{Base.Complex{Float64}, 1}, Int64)
define void @julia_vdot_4495(ptr noalias nocapture noundef nonnull sret([2 x double]) align 8 dereferenceable(16) %sret_return, ptr noundef nonnull align 8 dereferenceable(24) %"x::Array", ptr noundef nonnull align 8 dereferenceable(24) %"y::Array", i64 signext %"n::Int64") #0 {
guard_exit119:
  br label %L11

L11:                                              ; preds = %guard_exit124, %guard_exit119
  %.unbox = phi <4 x double> [ zeroinitializer, %guard_exit119 ], [ %33, %guard_exit124 ]
  %"[2]_ptr.unbox" = phi <4 x double> [ zeroinitializer, %guard_exit119 ], [ %40, %guard_exit124 ]
  %.unbox6 = phi <4 x double> [ zeroinitializer, %guard_exit119 ], [ %36, %guard_exit124 ]
  %"[2]_ptr8.unbox" = phi <4 x double> [ zeroinitializer, %guard_exit119 ], [ %43, %guard_exit124 ]
  %value_phi = phi i64 [ 1, %guard_exit119 ], [ %44, %guard_exit124 ]
  %0 = add i64 %value_phi, 7
  %.not.not = icmp sgt i64 %0, %"n::Int64"
  br i1 %.not.not, label %L126, label %guard_exit124

L126:                                             ; preds = %L11
  %1 = add i64 %value_phi, 3
  %.not276 = icmp sgt i64 %1, %"n::Int64"
  br i1 %.not276, label %pass, label %guard_pass178

L336:                                             ; preds = %L336.lr.ph, %L336
  %value_phi35282 = phi i64 [ %24, %L336.lr.ph ], [ %9, %L336 ]
  %value_phi32281 = phi double [ 0.000000e+00, %L336.lr.ph ], [ %8, %L336 ]
  %value_phi31280 = phi double [ 0.000000e+00, %L336.lr.ph ], [ %6, %L336 ]
  %memoryref_offset = shl i64 %value_phi35282, 4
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
  %5 = call double @llvm.fma.f64(double %.sroa.0231.0.copyload, double %.sroa.0.0.copyload, double %value_phi31280)
  %6 = call double @llvm.fma.f64(double %.sroa.5232.0.copyload, double %.sroa.5.0.copyload, double %5)
  %7 = call double @llvm.fma.f64(double %.sroa.0231.0.copyload, double %.sroa.5.0.copyload, double %value_phi32281)
  %8 = call double @llvm.fma.f64(double %3, double %.sroa.0.0.copyload, double %7)
  %9 = add i64 %value_phi35282, 1
  %.not278 = icmp sgt i64 %9, %"n::Int64"
  br i1 %.not278, label %L338, label %L336

L338:                                             ; preds = %pass, %L336
  %value_phi31.lcssa = phi double [ 0.000000e+00, %pass ], [ %6, %L336 ]
  %value_phi32.lcssa = phi double [ 0.000000e+00, %pass ], [ %8, %L336 ]
  %10 = fadd <4 x double> %.sroa.0240.0, %"[2]_ptr8.unbox"
  %res.i272 = shufflevector <4 x double> %10, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i273 = shufflevector <4 x double> %10, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %11 = fadd <2 x double> %res.i272, %res.i273
  %res.i274 = shufflevector <2 x double> %11, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i275 = shufflevector <2 x double> %11, <2 x double> poison, <1 x i32> <i32 1>
  %12 = fadd <1 x double> %res.i274, %res.i275
  %13 = extractelement <1 x double> %12, i64 0
  %14 = fadd <4 x double> %.sroa.0243.0, %"[2]_ptr.unbox"
  %res.i268 = shufflevector <4 x double> %14, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i269 = shufflevector <4 x double> %14, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %15 = fadd <2 x double> %res.i268, %res.i269
  %res.i270 = shufflevector <2 x double> %15, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i271 = shufflevector <2 x double> %15, <2 x double> poison, <1 x i32> <i32 1>
  %16 = fadd <1 x double> %res.i270, %res.i271
  %17 = extractelement <1 x double> %16, i64 0
  %18 = fadd double %17, %value_phi31.lcssa
  %19 = fadd double %13, %value_phi32.lcssa
  store double %18, ptr %sret_return, align 8
  %"new::Complex.sroa.2.0.sret_return.sroa_idx" = getelementptr inbounds i8, ptr %sret_return, i64 8
  store double %19, ptr %"new::Complex.sroa.2.0.sret_return.sroa_idx", align 8
  ret void

pass:                                             ; preds = %guard_pass178, %L126
  %.sroa.0240.0 = phi <4 x double> [ %56, %guard_pass178 ], [ %.unbox6, %L126 ]
  %.sroa.0243.0 = phi <4 x double> [ %53, %guard_pass178 ], [ %.unbox, %L126 ]
  %20 = add nsw i64 %"n::Int64", 1
  %21 = sub i64 %20, %value_phi
  %22 = sdiv i64 %21, 4
  %23 = shl nsw i64 %22, 2
  %24 = add i64 %23, %value_phi
  %.not278279 = icmp sgt i64 %24, %"n::Int64"
  br i1 %.not278279, label %L338, label %L336.lr.ph

L336.lr.ph:                                       ; preds = %pass
  %memoryref_data = load ptr, ptr %"x::Array", align 8
  %memoryref_data40 = load ptr, ptr %"y::Array", align 8
  br label %L336

guard_exit124:                                    ; preds = %L11
  %25 = load ptr, ptr %"x::Array", align 8
  %26 = shl i64 %value_phi, 4
  %27 = getelementptr i8, ptr %25, i64 %26
  %28 = getelementptr i8, ptr %27, i64 -16
  %res.i = load <8 x double>, ptr %28, align 8
  %res.i245 = shufflevector <8 x double> %res.i, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i246 = shufflevector <8 x double> %res.i, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %29 = load ptr, ptr %"y::Array", align 8
  %30 = getelementptr i8, ptr %29, i64 %26
  %31 = getelementptr i8, ptr %30, i64 -16
  %res.i247 = load <8 x double>, ptr %31, align 8
  %res.i248 = shufflevector <8 x double> %res.i247, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i249 = shufflevector <8 x double> %res.i247, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %32 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i245, <4 x double> %res.i248, <4 x double> %.unbox)
  %33 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i246, <4 x double> %res.i249, <4 x double> %32)
  %34 = fneg <4 x double> %res.i246
  %35 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i245, <4 x double> %res.i249, <4 x double> %.unbox6)
  %36 = call <4 x double> @llvm.fma.v4f64(<4 x double> %34, <4 x double> %res.i248, <4 x double> %35)
  %37 = getelementptr i8, ptr %27, i64 48
  %res.i250 = load <8 x double>, ptr %37, align 8
  %res.i251 = shufflevector <8 x double> %res.i250, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i252 = shufflevector <8 x double> %res.i250, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %38 = getelementptr i8, ptr %30, i64 48
  %res.i253 = load <8 x double>, ptr %38, align 8
  %res.i254 = shufflevector <8 x double> %res.i253, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i255 = shufflevector <8 x double> %res.i253, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %39 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i251, <4 x double> %res.i254, <4 x double> %"[2]_ptr.unbox")
  %40 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i252, <4 x double> %res.i255, <4 x double> %39)
  %41 = fneg <4 x double> %res.i252
  %42 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i251, <4 x double> %res.i255, <4 x double> %"[2]_ptr8.unbox")
  %43 = call <4 x double> @llvm.fma.v4f64(<4 x double> %41, <4 x double> %res.i254, <4 x double> %42)
  %44 = add i64 %value_phi, 8
  br label %L11

guard_pass178:                                    ; preds = %L126
  %45 = load ptr, ptr %"x::Array", align 8
  %46 = shl i64 %value_phi, 4
  %47 = getelementptr i8, ptr %45, i64 %46
  %48 = getelementptr i8, ptr %47, i64 -16
  %res.i256 = load <8 x double>, ptr %48, align 8
  %res.i257 = shufflevector <8 x double> %res.i256, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i258 = shufflevector <8 x double> %res.i256, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %49 = load ptr, ptr %"y::Array", align 8
  %50 = getelementptr i8, ptr %49, i64 %46
  %51 = getelementptr i8, ptr %50, i64 -16
  %res.i259 = load <8 x double>, ptr %51, align 8
  %res.i260 = shufflevector <8 x double> %res.i259, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i261 = shufflevector <8 x double> %res.i259, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %52 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i257, <4 x double> %res.i260, <4 x double> %.unbox)
  %53 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i258, <4 x double> %res.i261, <4 x double> %52)
  %54 = fneg <4 x double> %res.i258
  %55 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i257, <4 x double> %res.i261, <4 x double> %.unbox6)
  %56 = call <4 x double> @llvm.fma.v4f64(<4 x double> %54, <4 x double> %res.i260, <4 x double> %55)
  br label %pass
}
