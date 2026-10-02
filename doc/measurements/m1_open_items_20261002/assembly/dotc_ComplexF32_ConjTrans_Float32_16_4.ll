; Function Signature: vdot(Base.Val{16}, Base.Val{4}, InnerBLAS.UnitStride, InnerBLAS.ConjTrans, Array{Base.Complex{Float32}, 1}, Array{Base.Complex{Float32}, 1}, Int64)
define [2 x float] @julia_vdot_10889(ptr noundef nonnull align 8 dereferenceable(24) %"x::Array", ptr noundef nonnull align 8 dereferenceable(24) %"y::Array", i64 signext %"n::Int64") #0 {
top:
  %.not286 = icmp slt i64 %"n::Int64", 64
  br i1 %.not286, label %L234, label %L232.lr.ph

L232.lr.ph:                                       ; preds = %top
  %0 = load ptr, ptr %"x::Array", align 8
  %invariant.gep = getelementptr i8, ptr %0, i64 -8
  %1 = load ptr, ptr %"y::Array", align 8
  %invariant.gep310 = getelementptr i8, ptr %1, i64 -8
  %invariant.gep312 = getelementptr i8, ptr %0, i64 120
  %invariant.gep314 = getelementptr i8, ptr %1, i64 120
  %invariant.gep316 = getelementptr i8, ptr %0, i64 248
  %invariant.gep318 = getelementptr i8, ptr %1, i64 248
  %invariant.gep320 = getelementptr i8, ptr %0, i64 376
  %invariant.gep322 = getelementptr i8, ptr %1, i64 376
  br label %L232

L232:                                             ; preds = %L232, %L232.lr.ph
  %value_phi40295 = phi i64 [ 1, %L232.lr.ph ], [ %23, %L232 ]
  %value_phi38294 = phi <16 x float> [ zeroinitializer, %L232.lr.ph ], [ %19, %L232 ]
  %value_phi36293 = phi <16 x float> [ zeroinitializer, %L232.lr.ph ], [ %14, %L232 ]
  %value_phi34292 = phi <16 x float> [ zeroinitializer, %L232.lr.ph ], [ %9, %L232 ]
  %value_phi32291 = phi <16 x float> [ zeroinitializer, %L232.lr.ph ], [ %4, %L232 ]
  %value_phi18290 = phi <16 x float> [ zeroinitializer, %L232.lr.ph ], [ %22, %L232 ]
  %value_phi16289 = phi <16 x float> [ zeroinitializer, %L232.lr.ph ], [ %17, %L232 ]
  %value_phi14288 = phi <16 x float> [ zeroinitializer, %L232.lr.ph ], [ %12, %L232 ]
  %value_phi12287 = phi <16 x float> [ zeroinitializer, %L232.lr.ph ], [ %7, %L232 ]
  %2 = shl i64 %value_phi40295, 3
  %gep = getelementptr i8, ptr %invariant.gep, i64 %2
  %res.i = load <32 x float>, ptr %gep, align 4
  %res.i218 = shufflevector <32 x float> %res.i, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i219 = shufflevector <32 x float> %res.i, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %gep311 = getelementptr i8, ptr %invariant.gep310, i64 %2
  %res.i220 = load <32 x float>, ptr %gep311, align 4
  %res.i221 = shufflevector <32 x float> %res.i220, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i222 = shufflevector <32 x float> %res.i220, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %3 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i218, <16 x float> %res.i221, <16 x float> %value_phi32291)
  %4 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i219, <16 x float> %res.i222, <16 x float> %3)
  %5 = fneg <16 x float> %res.i219
  %6 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i218, <16 x float> %res.i222, <16 x float> %value_phi12287)
  %7 = call <16 x float> @llvm.fma.v16f32(<16 x float> %5, <16 x float> %res.i221, <16 x float> %6)
  %gep313 = getelementptr i8, ptr %invariant.gep312, i64 %2
  %res.i223 = load <32 x float>, ptr %gep313, align 4
  %res.i224 = shufflevector <32 x float> %res.i223, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i225 = shufflevector <32 x float> %res.i223, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %gep315 = getelementptr i8, ptr %invariant.gep314, i64 %2
  %res.i226 = load <32 x float>, ptr %gep315, align 4
  %res.i227 = shufflevector <32 x float> %res.i226, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i228 = shufflevector <32 x float> %res.i226, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %8 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i224, <16 x float> %res.i227, <16 x float> %value_phi34292)
  %9 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i225, <16 x float> %res.i228, <16 x float> %8)
  %10 = fneg <16 x float> %res.i225
  %11 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i224, <16 x float> %res.i228, <16 x float> %value_phi14288)
  %12 = call <16 x float> @llvm.fma.v16f32(<16 x float> %10, <16 x float> %res.i227, <16 x float> %11)
  %gep317 = getelementptr i8, ptr %invariant.gep316, i64 %2
  %res.i229 = load <32 x float>, ptr %gep317, align 4
  %res.i230 = shufflevector <32 x float> %res.i229, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i231 = shufflevector <32 x float> %res.i229, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %gep319 = getelementptr i8, ptr %invariant.gep318, i64 %2
  %res.i232 = load <32 x float>, ptr %gep319, align 4
  %res.i233 = shufflevector <32 x float> %res.i232, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i234 = shufflevector <32 x float> %res.i232, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %13 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i230, <16 x float> %res.i233, <16 x float> %value_phi36293)
  %14 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i231, <16 x float> %res.i234, <16 x float> %13)
  %15 = fneg <16 x float> %res.i231
  %16 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i230, <16 x float> %res.i234, <16 x float> %value_phi16289)
  %17 = call <16 x float> @llvm.fma.v16f32(<16 x float> %15, <16 x float> %res.i233, <16 x float> %16)
  %gep321 = getelementptr i8, ptr %invariant.gep320, i64 %2
  %res.i235 = load <32 x float>, ptr %gep321, align 4
  %res.i236 = shufflevector <32 x float> %res.i235, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i237 = shufflevector <32 x float> %res.i235, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %gep323 = getelementptr i8, ptr %invariant.gep322, i64 %2
  %res.i238 = load <32 x float>, ptr %gep323, align 4
  %res.i239 = shufflevector <32 x float> %res.i238, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i240 = shufflevector <32 x float> %res.i238, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %18 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i236, <16 x float> %res.i239, <16 x float> %value_phi38294)
  %19 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i237, <16 x float> %res.i240, <16 x float> %18)
  %20 = fneg <16 x float> %res.i237
  %21 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i236, <16 x float> %res.i240, <16 x float> %value_phi18290)
  %22 = call <16 x float> @llvm.fma.v16f32(<16 x float> %20, <16 x float> %res.i239, <16 x float> %21)
  %23 = add i64 %value_phi40295, 64
  %24 = add i64 %value_phi40295, 127
  %.not = icmp sgt i64 %24, %"n::Int64"
  br i1 %.not, label %L234, label %L232

L234:                                             ; preds = %L232, %top
  %value_phi12.lcssa = phi <16 x float> [ zeroinitializer, %top ], [ %7, %L232 ]
  %value_phi14.lcssa = phi <16 x float> [ zeroinitializer, %top ], [ %12, %L232 ]
  %value_phi16.lcssa = phi <16 x float> [ zeroinitializer, %top ], [ %17, %L232 ]
  %value_phi18.lcssa = phi <16 x float> [ zeroinitializer, %top ], [ %22, %L232 ]
  %value_phi32.lcssa = phi <16 x float> [ zeroinitializer, %top ], [ %4, %L232 ]
  %value_phi34.lcssa = phi <16 x float> [ zeroinitializer, %top ], [ %9, %L232 ]
  %value_phi36.lcssa = phi <16 x float> [ zeroinitializer, %top ], [ %14, %L232 ]
  %value_phi38.lcssa = phi <16 x float> [ zeroinitializer, %top ], [ %19, %L232 ]
  %value_phi40.lcssa = phi i64 [ 1, %top ], [ %23, %L232 ]
  %25 = add i64 %value_phi40.lcssa, 15
  %.not281 = icmp sgt i64 %25, %"n::Int64"
  br i1 %.not281, label %L275, label %L239

L239:                                             ; preds = %L234
  %26 = load ptr, ptr %"x::Array", align 8
  %27 = shl i64 %value_phi40.lcssa, 3
  %28 = getelementptr i8, ptr %26, i64 %27
  %29 = getelementptr i8, ptr %28, i64 -8
  %res.i241 = load <32 x float>, ptr %29, align 4
  %res.i242 = shufflevector <32 x float> %res.i241, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i243 = shufflevector <32 x float> %res.i241, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %30 = load ptr, ptr %"y::Array", align 8
  %31 = getelementptr i8, ptr %30, i64 %27
  %32 = getelementptr i8, ptr %31, i64 -8
  %res.i244 = load <32 x float>, ptr %32, align 4
  %res.i245 = shufflevector <32 x float> %res.i244, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i246 = shufflevector <32 x float> %res.i244, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %33 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i242, <16 x float> %res.i245, <16 x float> %value_phi32.lcssa)
  %34 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i243, <16 x float> %res.i246, <16 x float> %33)
  %35 = fneg <16 x float> %res.i243
  %36 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i242, <16 x float> %res.i246, <16 x float> %value_phi12.lcssa)
  %37 = call <16 x float> @llvm.fma.v16f32(<16 x float> %35, <16 x float> %res.i245, <16 x float> %36)
  br label %L275

L275:                                             ; preds = %L239, %L234
  %value_phi73 = phi <16 x float> [ %34, %L239 ], [ %value_phi32.lcssa, %L234 ]
  %value_phi74 = phi <16 x float> [ %37, %L239 ], [ %value_phi12.lcssa, %L234 ]
  %38 = add i64 %value_phi40.lcssa, 31
  %.not282 = icmp sgt i64 %38, %"n::Int64"
  br i1 %.not282, label %L316, label %L280

L280:                                             ; preds = %L275
  %39 = load ptr, ptr %"x::Array", align 8
  %40 = shl i64 %value_phi40.lcssa, 3
  %41 = getelementptr i8, ptr %39, i64 %40
  %42 = getelementptr i8, ptr %41, i64 120
  %res.i247 = load <32 x float>, ptr %42, align 4
  %res.i248 = shufflevector <32 x float> %res.i247, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i249 = shufflevector <32 x float> %res.i247, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %43 = load ptr, ptr %"y::Array", align 8
  %44 = getelementptr i8, ptr %43, i64 %40
  %45 = getelementptr i8, ptr %44, i64 120
  %res.i250 = load <32 x float>, ptr %45, align 4
  %res.i251 = shufflevector <32 x float> %res.i250, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i252 = shufflevector <32 x float> %res.i250, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %46 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i248, <16 x float> %res.i251, <16 x float> %value_phi34.lcssa)
  %47 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i249, <16 x float> %res.i252, <16 x float> %46)
  %48 = fneg <16 x float> %res.i249
  %49 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i248, <16 x float> %res.i252, <16 x float> %value_phi14.lcssa)
  %50 = call <16 x float> @llvm.fma.v16f32(<16 x float> %48, <16 x float> %res.i251, <16 x float> %49)
  br label %L316

L316:                                             ; preds = %L280, %L275
  %value_phi77 = phi <16 x float> [ %47, %L280 ], [ %value_phi34.lcssa, %L275 ]
  %value_phi78 = phi <16 x float> [ %50, %L280 ], [ %value_phi14.lcssa, %L275 ]
  %51 = add i64 %value_phi40.lcssa, 47
  %.not283 = icmp sgt i64 %51, %"n::Int64"
  br i1 %.not283, label %pass, label %L321

L321:                                             ; preds = %L316
  %52 = load ptr, ptr %"x::Array", align 8
  %53 = shl i64 %value_phi40.lcssa, 3
  %54 = getelementptr i8, ptr %52, i64 %53
  %55 = getelementptr i8, ptr %54, i64 248
  %res.i253 = load <32 x float>, ptr %55, align 4
  %res.i254 = shufflevector <32 x float> %res.i253, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i255 = shufflevector <32 x float> %res.i253, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %56 = load ptr, ptr %"y::Array", align 8
  %57 = getelementptr i8, ptr %56, i64 %53
  %58 = getelementptr i8, ptr %57, i64 248
  %res.i256 = load <32 x float>, ptr %58, align 4
  %res.i257 = shufflevector <32 x float> %res.i256, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i258 = shufflevector <32 x float> %res.i256, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %59 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i254, <16 x float> %res.i257, <16 x float> %value_phi36.lcssa)
  %60 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i255, <16 x float> %res.i258, <16 x float> %59)
  %61 = fneg <16 x float> %res.i255
  %62 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i254, <16 x float> %res.i258, <16 x float> %value_phi16.lcssa)
  %63 = call <16 x float> @llvm.fma.v16f32(<16 x float> %61, <16 x float> %res.i257, <16 x float> %62)
  br label %pass

L974:                                             ; preds = %L974.lr.ph, %L974
  %value_phi91307 = phi i64 [ %94, %L974.lr.ph ], [ %71, %L974 ]
  %value_phi88306 = phi float [ 0.000000e+00, %L974.lr.ph ], [ %70, %L974 ]
  %value_phi87305 = phi float [ 0.000000e+00, %L974.lr.ph ], [ %68, %L974 ]
  %memoryref_offset = shl i64 %value_phi91307, 3
  %64 = getelementptr i8, ptr %memoryref_data, i64 %memoryref_offset
  %memoryref_data93 = getelementptr i8, ptr %64, i64 -8
  %.sroa.0216.0.copyload = load float, ptr %memoryref_data93, align 4
  %.sroa.5217.0.memoryref_data93.sroa_idx = getelementptr i8, ptr %64, i64 -4
  %.sroa.5217.0.copyload = load float, ptr %.sroa.5217.0.memoryref_data93.sroa_idx, align 4
  %65 = fneg float %.sroa.5217.0.copyload
  %66 = getelementptr i8, ptr %memoryref_data96, i64 %memoryref_offset
  %memoryref_data104 = getelementptr i8, ptr %66, i64 -8
  %.sroa.0.0.copyload = load float, ptr %memoryref_data104, align 4
  %.sroa.5.0.memoryref_data104.sroa_idx = getelementptr i8, ptr %66, i64 -4
  %.sroa.5.0.copyload = load float, ptr %.sroa.5.0.memoryref_data104.sroa_idx, align 4
  %67 = call float @llvm.fma.f32(float %.sroa.0216.0.copyload, float %.sroa.0.0.copyload, float %value_phi87305)
  %68 = call float @llvm.fma.f32(float %.sroa.5217.0.copyload, float %.sroa.5.0.copyload, float %67)
  %69 = call float @llvm.fma.f32(float %.sroa.0216.0.copyload, float %.sroa.5.0.copyload, float %value_phi88306)
  %70 = call float @llvm.fma.f32(float %65, float %.sroa.0.0.copyload, float %69)
  %71 = add i64 %value_phi91307, 1
  %.not285 = icmp sgt i64 %71, %"n::Int64"
  br i1 %.not285, label %L976, label %L974

L976:                                             ; preds = %pass, %L974
  %value_phi87.lcssa = phi float [ 0.000000e+00, %pass ], [ %68, %L974 ]
  %value_phi88.lcssa = phi float [ 0.000000e+00, %pass ], [ %70, %L974 ]
  %72 = fadd <16 x float> %value_phi74, %value_phi78
  %73 = fadd <16 x float> %value_phi82, %value_phi18.lcssa
  %74 = fadd <16 x float> %72, %73
  %res.i273 = shufflevector <16 x float> %74, <16 x float> poison, <8 x i32> <i32 0, i32 1, i32 2, i32 3, i32 4, i32 5, i32 6, i32 7>
  %res.i274 = shufflevector <16 x float> %74, <16 x float> poison, <8 x i32> <i32 8, i32 9, i32 10, i32 11, i32 12, i32 13, i32 14, i32 15>
  %75 = fadd <8 x float> %res.i273, %res.i274
  %res.i275 = shufflevector <8 x float> %75, <8 x float> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i276 = shufflevector <8 x float> %75, <8 x float> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %76 = fadd <4 x float> %res.i275, %res.i276
  %res.i277 = shufflevector <4 x float> %76, <4 x float> poison, <2 x i32> <i32 0, i32 1>
  %res.i278 = shufflevector <4 x float> %76, <4 x float> poison, <2 x i32> <i32 2, i32 3>
  %77 = fadd <2 x float> %res.i277, %res.i278
  %res.i279 = shufflevector <2 x float> %77, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i280 = shufflevector <2 x float> %77, <2 x float> poison, <1 x i32> <i32 1>
  %78 = fadd <1 x float> %res.i279, %res.i280
  %79 = extractelement <1 x float> %78, i64 0
  %80 = fadd <16 x float> %value_phi73, %value_phi77
  %81 = fadd <16 x float> %value_phi81, %value_phi38.lcssa
  %82 = fadd <16 x float> %80, %81
  %res.i265 = shufflevector <16 x float> %82, <16 x float> poison, <8 x i32> <i32 0, i32 1, i32 2, i32 3, i32 4, i32 5, i32 6, i32 7>
  %res.i266 = shufflevector <16 x float> %82, <16 x float> poison, <8 x i32> <i32 8, i32 9, i32 10, i32 11, i32 12, i32 13, i32 14, i32 15>
  %83 = fadd <8 x float> %res.i265, %res.i266
  %res.i267 = shufflevector <8 x float> %83, <8 x float> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i268 = shufflevector <8 x float> %83, <8 x float> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %84 = fadd <4 x float> %res.i267, %res.i268
  %res.i269 = shufflevector <4 x float> %84, <4 x float> poison, <2 x i32> <i32 0, i32 1>
  %res.i270 = shufflevector <4 x float> %84, <4 x float> poison, <2 x i32> <i32 2, i32 3>
  %85 = fadd <2 x float> %res.i269, %res.i270
  %res.i271 = shufflevector <2 x float> %85, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i272 = shufflevector <2 x float> %85, <2 x float> poison, <1 x i32> <i32 1>
  %86 = fadd <1 x float> %res.i271, %res.i272
  %87 = extractelement <1 x float> %86, i64 0
  %88 = fadd float %87, %value_phi87.lcssa
  %89 = fadd float %79, %value_phi88.lcssa
  %"new::Complex.unbox.fca.0.insert" = insertvalue [2 x float] zeroinitializer, float %88, 0
  %"new::Complex.unbox.fca.1.insert" = insertvalue [2 x float] %"new::Complex.unbox.fca.0.insert", float %89, 1
  ret [2 x float] %"new::Complex.unbox.fca.1.insert"

pass:                                             ; preds = %L321, %L316
  %value_phi81 = phi <16 x float> [ %60, %L321 ], [ %value_phi36.lcssa, %L316 ]
  %value_phi82 = phi <16 x float> [ %63, %L321 ], [ %value_phi16.lcssa, %L316 ]
  %90 = add nsw i64 %"n::Int64", 1
  %91 = sub i64 %90, %value_phi40.lcssa
  %92 = sdiv i64 %91, 16
  %93 = shl nsw i64 %92, 4
  %94 = add i64 %93, %value_phi40.lcssa
  %.not285304 = icmp sgt i64 %94, %"n::Int64"
  br i1 %.not285304, label %L976, label %L974.lr.ph

L974.lr.ph:                                       ; preds = %pass
  %memoryref_data = load ptr, ptr %"x::Array", align 8
  %memoryref_data96 = load ptr, ptr %"y::Array", align 8
  br label %L974
}
