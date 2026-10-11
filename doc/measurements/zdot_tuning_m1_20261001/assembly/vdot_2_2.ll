; Function Signature: vdot(Base.Val{2}, Base.Val{2}, InnerBLAS.UnitStride, InnerBLAS.ConjTrans, Array{Base.Complex{Float64}, 1}, Array{Base.Complex{Float64}, 1}, Int64)
define void @julia_vdot_5409(ptr noalias nocapture noundef nonnull sret([2 x double]) align 8 dereferenceable(16) %sret_return, ptr noundef nonnull align 8 dereferenceable(24) %"x::Array", ptr noundef nonnull align 8 dereferenceable(24) %"y::Array", i64 signext %"n::Int64") #0 {
guard_exit119:
  br label %L11

L11:                                              ; preds = %guard_exit124, %guard_exit119
  %.unbox = phi <2 x double> [ zeroinitializer, %guard_exit119 ], [ %31, %guard_exit124 ]
  %"[2]_ptr.unbox" = phi <2 x double> [ zeroinitializer, %guard_exit119 ], [ %38, %guard_exit124 ]
  %.unbox6 = phi <2 x double> [ zeroinitializer, %guard_exit119 ], [ %34, %guard_exit124 ]
  %"[2]_ptr8.unbox" = phi <2 x double> [ zeroinitializer, %guard_exit119 ], [ %41, %guard_exit124 ]
  %value_phi = phi i64 [ 1, %guard_exit119 ], [ %42, %guard_exit124 ]
  %0 = add i64 %value_phi, 3
  %.not.not = icmp sgt i64 %0, %"n::Int64"
  br i1 %.not.not, label %L126, label %guard_exit124

L126:                                             ; preds = %L11
  %1 = add i64 %value_phi, 1
  %.not272 = icmp sgt i64 %1, %"n::Int64"
  br i1 %.not272, label %pass, label %guard_pass178

L328:                                             ; preds = %L328.lr.ph, %L328
  %value_phi35278 = phi i64 [ %22, %L328.lr.ph ], [ %9, %L328 ]
  %value_phi32277 = phi double [ 0.000000e+00, %L328.lr.ph ], [ %8, %L328 ]
  %value_phi31276 = phi double [ 0.000000e+00, %L328.lr.ph ], [ %6, %L328 ]
  %memoryref_offset = shl i64 %value_phi35278, 4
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
  %5 = call double @llvm.fma.f64(double %.sroa.0231.0.copyload, double %.sroa.0.0.copyload, double %value_phi31276)
  %6 = call double @llvm.fma.f64(double %.sroa.5232.0.copyload, double %.sroa.5.0.copyload, double %5)
  %7 = call double @llvm.fma.f64(double %.sroa.0231.0.copyload, double %.sroa.5.0.copyload, double %value_phi32277)
  %8 = call double @llvm.fma.f64(double %3, double %.sroa.0.0.copyload, double %7)
  %9 = add i64 %value_phi35278, 1
  %.not274 = icmp sgt i64 %9, %"n::Int64"
  br i1 %.not274, label %L330, label %L328

L330:                                             ; preds = %pass, %L328
  %value_phi31.lcssa = phi double [ 0.000000e+00, %pass ], [ %6, %L328 ]
  %value_phi32.lcssa = phi double [ 0.000000e+00, %pass ], [ %8, %L328 ]
  %10 = fadd <2 x double> %.sroa.0240.0, %"[2]_ptr8.unbox"
  %res.i270 = shufflevector <2 x double> %10, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i271 = shufflevector <2 x double> %10, <2 x double> poison, <1 x i32> <i32 1>
  %11 = fadd <1 x double> %res.i270, %res.i271
  %12 = extractelement <1 x double> %11, i64 0
  %13 = fadd <2 x double> %.sroa.0243.0, %"[2]_ptr.unbox"
  %res.i268 = shufflevector <2 x double> %13, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i269 = shufflevector <2 x double> %13, <2 x double> poison, <1 x i32> <i32 1>
  %14 = fadd <1 x double> %res.i268, %res.i269
  %15 = extractelement <1 x double> %14, i64 0
  %16 = fadd double %15, %value_phi31.lcssa
  %17 = fadd double %12, %value_phi32.lcssa
  store double %16, ptr %sret_return, align 8
  %"new::Complex.sroa.2.0.sret_return.sroa_idx" = getelementptr inbounds i8, ptr %sret_return, i64 8
  store double %17, ptr %"new::Complex.sroa.2.0.sret_return.sroa_idx", align 8
  ret void

pass:                                             ; preds = %guard_pass178, %L126
  %.sroa.0240.0 = phi <2 x double> [ %54, %guard_pass178 ], [ %.unbox6, %L126 ]
  %.sroa.0243.0 = phi <2 x double> [ %51, %guard_pass178 ], [ %.unbox, %L126 ]
  %18 = add nsw i64 %"n::Int64", 1
  %19 = sub i64 %18, %value_phi
  %20 = sdiv i64 %19, 2
  %21 = shl nsw i64 %20, 1
  %22 = add i64 %21, %value_phi
  %.not274275 = icmp sgt i64 %22, %"n::Int64"
  br i1 %.not274275, label %L330, label %L328.lr.ph

L328.lr.ph:                                       ; preds = %pass
  %memoryref_data = load ptr, ptr %"x::Array", align 8
  %memoryref_data40 = load ptr, ptr %"y::Array", align 8
  br label %L328

guard_exit124:                                    ; preds = %L11
  %23 = load ptr, ptr %"x::Array", align 8
  %24 = shl i64 %value_phi, 4
  %25 = getelementptr i8, ptr %23, i64 %24
  %26 = getelementptr i8, ptr %25, i64 -16
  %res.i = load <4 x double>, ptr %26, align 8
  %res.i245 = shufflevector <4 x double> %res.i, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i246 = shufflevector <4 x double> %res.i, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %27 = load ptr, ptr %"y::Array", align 8
  %28 = getelementptr i8, ptr %27, i64 %24
  %29 = getelementptr i8, ptr %28, i64 -16
  %res.i247 = load <4 x double>, ptr %29, align 8
  %res.i248 = shufflevector <4 x double> %res.i247, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i249 = shufflevector <4 x double> %res.i247, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %30 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i245, <2 x double> %res.i248, <2 x double> %.unbox)
  %31 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i246, <2 x double> %res.i249, <2 x double> %30)
  %32 = fneg <2 x double> %res.i246
  %33 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i245, <2 x double> %res.i249, <2 x double> %.unbox6)
  %34 = call <2 x double> @llvm.fma.v2f64(<2 x double> %32, <2 x double> %res.i248, <2 x double> %33)
  %35 = getelementptr i8, ptr %25, i64 16
  %res.i250 = load <4 x double>, ptr %35, align 8
  %res.i251 = shufflevector <4 x double> %res.i250, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i252 = shufflevector <4 x double> %res.i250, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %36 = getelementptr i8, ptr %28, i64 16
  %res.i253 = load <4 x double>, ptr %36, align 8
  %res.i254 = shufflevector <4 x double> %res.i253, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i255 = shufflevector <4 x double> %res.i253, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %37 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i251, <2 x double> %res.i254, <2 x double> %"[2]_ptr.unbox")
  %38 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i252, <2 x double> %res.i255, <2 x double> %37)
  %39 = fneg <2 x double> %res.i252
  %40 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i251, <2 x double> %res.i255, <2 x double> %"[2]_ptr8.unbox")
  %41 = call <2 x double> @llvm.fma.v2f64(<2 x double> %39, <2 x double> %res.i254, <2 x double> %40)
  %42 = add i64 %value_phi, 4
  br label %L11

guard_pass178:                                    ; preds = %L126
  %43 = load ptr, ptr %"x::Array", align 8
  %44 = shl i64 %value_phi, 4
  %45 = getelementptr i8, ptr %43, i64 %44
  %46 = getelementptr i8, ptr %45, i64 -16
  %res.i256 = load <4 x double>, ptr %46, align 8
  %res.i257 = shufflevector <4 x double> %res.i256, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i258 = shufflevector <4 x double> %res.i256, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %47 = load ptr, ptr %"y::Array", align 8
  %48 = getelementptr i8, ptr %47, i64 %44
  %49 = getelementptr i8, ptr %48, i64 -16
  %res.i259 = load <4 x double>, ptr %49, align 8
  %res.i260 = shufflevector <4 x double> %res.i259, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i261 = shufflevector <4 x double> %res.i259, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %50 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i257, <2 x double> %res.i260, <2 x double> %.unbox)
  %51 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i258, <2 x double> %res.i261, <2 x double> %50)
  %52 = fneg <2 x double> %res.i258
  %53 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i257, <2 x double> %res.i261, <2 x double> %.unbox6)
  %54 = call <2 x double> @llvm.fma.v2f64(<2 x double> %52, <2 x double> %res.i260, <2 x double> %53)
  br label %pass
}
