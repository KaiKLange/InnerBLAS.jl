; Function Signature: gemv_kernel!(InnerBLAS.Vectorized{16, 1}, InnerBLAS.UnitStride, InnerBLAS.Trans, Float32, Array{Base.Complex{Float32}, 2}, Array{Base.Complex{Float32}, 1}, Float32, Array{Base.Complex{Float32}, 1}, Int64, Int64, Nothing)
; Function Attrs: noinline
define void @"julia_gemv_kernel!_8749"(float %"\CE\B1::Float32", ptr noundef nonnull align 8 dereferenceable(32) %"A::Array", ptr noundef nonnull align 8 dereferenceable(24) %"x::Array", float %"\CE\B2::Float32", ptr noundef nonnull align 8 dereferenceable(24) %"y::Array", i64 signext %"m::Int64", i64 signext %"n::Int64") #0 {
top:
  %0 = icmp sgt i64 %"m::Int64", 4611686018427387903
  br i1 %0, label %L4, label %L6

L4:                                               ; preds = %top
  call void @j_throw_vectorized_length_8821(ptr nonnull @"jl_sym#gemv!#8822.jit", i64 signext %"m::Int64") #8
  unreachable

L6:                                               ; preds = %top
  %1 = icmp sgt i64 %"n::Int64", 4611686018427387903
  br i1 %1, label %L9, label %L11

L9:                                               ; preds = %L6
  call void @j_throw_vectorized_length_8821(ptr nonnull @"jl_sym#gemv!#8822.jit", i64 signext %"n::Int64") #8
  unreachable

L11:                                              ; preds = %L6
  %2 = load ptr, ptr %"A::Array", align 8
  %"A::Array.size_ptr" = getelementptr inbounds i8, ptr %"A::Array", i64 16
  %"A::Array.size.sroa.0.0.copyload" = load i64, ptr %"A::Array.size_ptr", align 8
  %3 = load ptr, ptr %"x::Array", align 8
  %4 = load ptr, ptr %"y::Array", align 8
  %.not424 = icmp slt i64 %"m::Int64", 1
  br i1 %.not424, label %L878.preheader, label %L32.lr.ph

L32.lr.ph:                                        ; preds = %L11
  %.not407412 = icmp slt i64 %"n::Int64", 16
  %invariant.gep = getelementptr i8, ptr %3, i64 -8
  %5 = fcmp une float %"\CE\B2::Float32", 0.000000e+00
  %6 = insertelement <2 x float> poison, float %"\CE\B1::Float32", i64 0
  %7 = shufflevector <2 x float> %6, <2 x float> poison, <2 x i32> zeroinitializer
  %8 = insertelement <2 x float> poison, float %"\CE\B2::Float32", i64 0
  %9 = shufflevector <2 x float> %8, <2 x float> poison, <2 x i32> zeroinitializer
  br label %L32

L878.preheader:                                   ; preds = %L870, %L11
  %value_phi.lcssa = phi i64 [ 1, %L11 ], [ %66, %L870 ]
  %.not409440 = icmp sgt i64 %value_phi.lcssa, %"m::Int64"
  br i1 %.not409440, label %L1728, label %L881.lr.ph

L881.lr.ph:                                       ; preds = %L878.preheader
  %.not410427 = icmp slt i64 %"n::Int64", 16
  %invariant.gep442 = getelementptr i8, ptr %3, i64 -8
  %10 = fcmp une float %"\CE\B2::Float32", 0.000000e+00
  %11 = insertelement <2 x float> poison, float %"\CE\B1::Float32", i64 0
  %12 = shufflevector <2 x float> %11, <2 x float> poison, <2 x i32> zeroinitializer
  %13 = insertelement <2 x float> poison, float %"\CE\B2::Float32", i64 0
  %14 = shufflevector <2 x float> %13, <2 x float> poison, <2 x i32> zeroinitializer
  br label %L881

L32:                                              ; preds = %L870, %L32.lr.ph
  %value_phi425 = phi i64 [ 1, %L32.lr.ph ], [ %66, %L870 ]
  br i1 %.not407412, label %L76, label %L45.lr.ph

L45.lr.ph:                                        ; preds = %L32
  %15 = add i64 %value_phi425, 2305843009213693951
  %16 = mul i64 %15, %"A::Array.size.sroa.0.0.copyload"
  %17 = add i64 %16, 2305843009213693951
  br label %L45

L45:                                              ; preds = %L45, %L45.lr.ph
  %value_phi5415 = phi <16 x float> [ zeroinitializer, %L45.lr.ph ], [ %24, %L45 ]
  %value_phi2414 = phi <16 x float> [ zeroinitializer, %L45.lr.ph ], [ %26, %L45 ]
  %value_phi1413 = phi i64 [ 1, %L45.lr.ph ], [ %27, %L45 ]
  %18 = shl i64 %value_phi1413, 3
  %gep = getelementptr i8, ptr %invariant.gep, i64 %18
  %res.i = load <32 x float>, ptr %gep, align 4
  %res.i364 = shufflevector <32 x float> %res.i, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i365 = shufflevector <32 x float> %res.i, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %19 = add i64 %17, %value_phi1413
  %20 = shl i64 %19, 3
  %21 = getelementptr i8, ptr %2, i64 %20
  %res.i366 = load <32 x float>, ptr %21, align 4
  %res.i367 = shufflevector <32 x float> %res.i366, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i368 = shufflevector <32 x float> %res.i366, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %22 = fneg <16 x float> %res.i368
  %23 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i367, <16 x float> %res.i364, <16 x float> %value_phi5415)
  %24 = call <16 x float> @llvm.fma.v16f32(<16 x float> %22, <16 x float> %res.i365, <16 x float> %23)
  %25 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i367, <16 x float> %res.i365, <16 x float> %value_phi2414)
  %26 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i368, <16 x float> %res.i364, <16 x float> %25)
  %27 = add i64 %value_phi1413, 16
  %28 = add i64 %value_phi1413, 31
  %.not407 = icmp sgt i64 %28, %"n::Int64"
  br i1 %.not407, label %L76, label %L45

L76:                                              ; preds = %L45, %L32
  %value_phi1.lcssa = phi i64 [ 1, %L32 ], [ %27, %L45 ]
  %value_phi2.lcssa = phi <16 x float> [ zeroinitializer, %L32 ], [ %26, %L45 ]
  %value_phi5.lcssa = phi <16 x float> [ zeroinitializer, %L32 ], [ %24, %L45 ]
  %res.i369 = shufflevector <16 x float> %value_phi5.lcssa, <16 x float> poison, <8 x i32> <i32 0, i32 1, i32 2, i32 3, i32 4, i32 5, i32 6, i32 7>
  %res.i370 = shufflevector <16 x float> %value_phi5.lcssa, <16 x float> poison, <8 x i32> <i32 8, i32 9, i32 10, i32 11, i32 12, i32 13, i32 14, i32 15>
  %29 = fadd <8 x float> %res.i369, %res.i370
  %res.i371 = shufflevector <8 x float> %29, <8 x float> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i372 = shufflevector <8 x float> %29, <8 x float> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %30 = fadd <4 x float> %res.i371, %res.i372
  %res.i373 = shufflevector <4 x float> %30, <4 x float> poison, <2 x i32> <i32 0, i32 1>
  %res.i374 = shufflevector <4 x float> %30, <4 x float> poison, <2 x i32> <i32 2, i32 3>
  %31 = fadd <2 x float> %res.i373, %res.i374
  %res.i375 = shufflevector <2 x float> %31, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i376 = shufflevector <2 x float> %31, <2 x float> poison, <1 x i32> <i32 1>
  %32 = fadd <1 x float> %res.i375, %res.i376
  %res.i377 = shufflevector <16 x float> %value_phi2.lcssa, <16 x float> poison, <8 x i32> <i32 0, i32 1, i32 2, i32 3, i32 4, i32 5, i32 6, i32 7>
  %res.i378 = shufflevector <16 x float> %value_phi2.lcssa, <16 x float> poison, <8 x i32> <i32 8, i32 9, i32 10, i32 11, i32 12, i32 13, i32 14, i32 15>
  %33 = fadd <8 x float> %res.i377, %res.i378
  %res.i379 = shufflevector <8 x float> %33, <8 x float> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i380 = shufflevector <8 x float> %33, <8 x float> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %34 = fadd <4 x float> %res.i379, %res.i380
  %res.i381 = shufflevector <4 x float> %34, <4 x float> poison, <2 x i32> <i32 0, i32 1>
  %res.i382 = shufflevector <4 x float> %34, <4 x float> poison, <2 x i32> <i32 2, i32 3>
  %35 = fadd <2 x float> %res.i381, %res.i382
  %res.i383 = shufflevector <2 x float> %35, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i384 = shufflevector <2 x float> %35, <2 x float> poison, <1 x i32> <i32 1>
  %36 = fadd <1 x float> %res.i383, %res.i384
  %.not408418 = icmp sgt i64 %value_phi1.lcssa, %"n::Int64"
  br i1 %.not408418, label %L622, label %L620.lr.ph

L620.lr.ph:                                       ; preds = %L76
  %37 = add i64 %value_phi425, 2305843009213693951
  %38 = mul i64 %37, %"A::Array.size.sroa.0.0.copyload"
  %39 = add i64 %38, 2305843009213693951
  br label %L620

L620:                                             ; preds = %L620, %L620.lr.ph
  %value_phi12421 = phi i64 [ %value_phi1.lcssa, %L620.lr.ph ], [ %55, %L620 ]
  %40 = phi <2 x float> [ zeroinitializer, %L620.lr.ph ], [ %54, %L620 ]
  %41 = getelementptr [2 x float], ptr %3, i64 %value_phi12421
  %42 = getelementptr [2 x float], ptr %41, i64 -1
  %43 = add i64 %39, %value_phi12421
  %44 = shl i64 %43, 3
  %45 = getelementptr i8, ptr %2, i64 %44
  %pointerref13.sroa.0.0.copyload = load float, ptr %45, align 1
  %pointerref13.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %45, i64 4
  %pointerref13.sroa.5.0.copyload = load float, ptr %pointerref13.sroa.5.0..sroa_idx, align 1
  %46 = fneg float %pointerref13.sroa.5.0.copyload
  %47 = load <2 x float>, ptr %42, align 1
  %48 = shufflevector <2 x float> %47, <2 x float> poison, <2 x i32> <i32 1, i32 0>
  %49 = insertelement <2 x float> poison, float %pointerref13.sroa.0.0.copyload, i64 0
  %50 = shufflevector <2 x float> %49, <2 x float> poison, <2 x i32> zeroinitializer
  %51 = call <2 x float> @llvm.fma.v2f32(<2 x float> %50, <2 x float> %47, <2 x float> %40)
  %52 = insertelement <2 x float> poison, float %46, i64 0
  %53 = insertelement <2 x float> %52, float %pointerref13.sroa.5.0.copyload, i64 1
  %54 = call <2 x float> @llvm.fma.v2f32(<2 x float> %53, <2 x float> %48, <2 x float> %51)
  %55 = add i64 %value_phi12421, 1
  %.not408 = icmp sgt i64 %55, %"n::Int64"
  br i1 %.not408, label %L622, label %L620

L622:                                             ; preds = %L620, %L76
  %56 = phi <2 x float> [ zeroinitializer, %L76 ], [ %54, %L620 ]
  %57 = shufflevector <1 x float> %32, <1 x float> %36, <2 x i32> <i32 0, i32 1>
  %58 = fadd <2 x float> %57, %56
  br i1 %5, label %L627, label %L870

L627:                                             ; preds = %L622
  %59 = getelementptr [2 x float], ptr %4, i64 %value_phi425
  %60 = getelementptr [2 x float], ptr %59, i64 -1
  %61 = load <2 x float>, ptr %60, align 1
  %62 = fmul <2 x float> %61, %9
  br label %L870

L870:                                             ; preds = %L627, %L622
  %63 = phi <2 x float> [ %62, %L627 ], [ <float -0.000000e+00, float -0.000000e+00>, %L622 ]
  %64 = call <2 x float> @llvm.fma.v2f32(<2 x float> %7, <2 x float> %58, <2 x float> %63)
  %pointerset_idx = shl i64 %value_phi425, 3
  %65 = getelementptr i8, ptr %4, i64 %pointerset_idx
  %pointerset_ptr = getelementptr i8, ptr %65, i64 -8
  store <2 x float> %64, ptr %pointerset_ptr, align 1
  %66 = add i64 %value_phi425, 1
  %.not = icmp sgt i64 %66, %"m::Int64"
  br i1 %.not, label %L878.preheader, label %L32

L881:                                             ; preds = %L1719, %L881.lr.ph
  %value_phi177441 = phi i64 [ %value_phi.lcssa, %L881.lr.ph ], [ %118, %L1719 ]
  br i1 %.not410427, label %L925, label %L894.lr.ph

L894.lr.ph:                                       ; preds = %L881
  %67 = add i64 %value_phi177441, 2305843009213693951
  %68 = mul i64 %67, %"A::Array.size.sroa.0.0.copyload"
  %69 = add i64 %68, 2305843009213693951
  br label %L894

L894:                                             ; preds = %L894, %L894.lr.ph
  %value_phi182430 = phi <16 x float> [ zeroinitializer, %L894.lr.ph ], [ %76, %L894 ]
  %value_phi179429 = phi <16 x float> [ zeroinitializer, %L894.lr.ph ], [ %78, %L894 ]
  %value_phi178428 = phi i64 [ 1, %L894.lr.ph ], [ %79, %L894 ]
  %70 = shl i64 %value_phi178428, 3
  %gep443 = getelementptr i8, ptr %invariant.gep442, i64 %70
  %res.i385 = load <32 x float>, ptr %gep443, align 4
  %res.i386 = shufflevector <32 x float> %res.i385, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i387 = shufflevector <32 x float> %res.i385, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %71 = add i64 %69, %value_phi178428
  %72 = shl i64 %71, 3
  %73 = getelementptr i8, ptr %2, i64 %72
  %res.i388 = load <32 x float>, ptr %73, align 4
  %res.i389 = shufflevector <32 x float> %res.i388, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i390 = shufflevector <32 x float> %res.i388, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %74 = fneg <16 x float> %res.i390
  %75 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i389, <16 x float> %res.i386, <16 x float> %value_phi182430)
  %76 = call <16 x float> @llvm.fma.v16f32(<16 x float> %74, <16 x float> %res.i387, <16 x float> %75)
  %77 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i389, <16 x float> %res.i387, <16 x float> %value_phi179429)
  %78 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i390, <16 x float> %res.i386, <16 x float> %77)
  %79 = add i64 %value_phi178428, 16
  %80 = add i64 %value_phi178428, 31
  %.not410 = icmp sgt i64 %80, %"n::Int64"
  br i1 %.not410, label %L925, label %L894

L925:                                             ; preds = %L894, %L881
  %value_phi178.lcssa = phi i64 [ 1, %L881 ], [ %79, %L894 ]
  %value_phi179.lcssa = phi <16 x float> [ zeroinitializer, %L881 ], [ %78, %L894 ]
  %value_phi182.lcssa = phi <16 x float> [ zeroinitializer, %L881 ], [ %76, %L894 ]
  %res.i391 = shufflevector <16 x float> %value_phi182.lcssa, <16 x float> poison, <8 x i32> <i32 0, i32 1, i32 2, i32 3, i32 4, i32 5, i32 6, i32 7>
  %res.i392 = shufflevector <16 x float> %value_phi182.lcssa, <16 x float> poison, <8 x i32> <i32 8, i32 9, i32 10, i32 11, i32 12, i32 13, i32 14, i32 15>
  %81 = fadd <8 x float> %res.i391, %res.i392
  %res.i393 = shufflevector <8 x float> %81, <8 x float> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i394 = shufflevector <8 x float> %81, <8 x float> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %82 = fadd <4 x float> %res.i393, %res.i394
  %res.i395 = shufflevector <4 x float> %82, <4 x float> poison, <2 x i32> <i32 0, i32 1>
  %res.i396 = shufflevector <4 x float> %82, <4 x float> poison, <2 x i32> <i32 2, i32 3>
  %83 = fadd <2 x float> %res.i395, %res.i396
  %res.i397 = shufflevector <2 x float> %83, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i398 = shufflevector <2 x float> %83, <2 x float> poison, <1 x i32> <i32 1>
  %84 = fadd <1 x float> %res.i397, %res.i398
  %res.i399 = shufflevector <16 x float> %value_phi179.lcssa, <16 x float> poison, <8 x i32> <i32 0, i32 1, i32 2, i32 3, i32 4, i32 5, i32 6, i32 7>
  %res.i400 = shufflevector <16 x float> %value_phi179.lcssa, <16 x float> poison, <8 x i32> <i32 8, i32 9, i32 10, i32 11, i32 12, i32 13, i32 14, i32 15>
  %85 = fadd <8 x float> %res.i399, %res.i400
  %res.i401 = shufflevector <8 x float> %85, <8 x float> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i402 = shufflevector <8 x float> %85, <8 x float> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %86 = fadd <4 x float> %res.i401, %res.i402
  %res.i403 = shufflevector <4 x float> %86, <4 x float> poison, <2 x i32> <i32 0, i32 1>
  %res.i404 = shufflevector <4 x float> %86, <4 x float> poison, <2 x i32> <i32 2, i32 3>
  %87 = fadd <2 x float> %res.i403, %res.i404
  %res.i405 = shufflevector <2 x float> %87, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i406 = shufflevector <2 x float> %87, <2 x float> poison, <1 x i32> <i32 1>
  %88 = fadd <1 x float> %res.i405, %res.i406
  %.not411434 = icmp sgt i64 %value_phi178.lcssa, %"n::Int64"
  br i1 %.not411434, label %L1471, label %L1469.lr.ph

L1469.lr.ph:                                      ; preds = %L925
  %89 = add i64 %value_phi177441, 2305843009213693951
  %90 = mul i64 %89, %"A::Array.size.sroa.0.0.copyload"
  %91 = add i64 %90, 2305843009213693951
  br label %L1469

L1469:                                            ; preds = %L1469, %L1469.lr.ph
  %value_phi189437 = phi i64 [ %value_phi178.lcssa, %L1469.lr.ph ], [ %107, %L1469 ]
  %92 = phi <2 x float> [ zeroinitializer, %L1469.lr.ph ], [ %106, %L1469 ]
  %93 = getelementptr [2 x float], ptr %3, i64 %value_phi189437
  %94 = getelementptr [2 x float], ptr %93, i64 -1
  %95 = add i64 %91, %value_phi189437
  %96 = shl i64 %95, 3
  %97 = getelementptr i8, ptr %2, i64 %96
  %pointerref192.sroa.0.0.copyload = load float, ptr %97, align 1
  %pointerref192.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %97, i64 4
  %pointerref192.sroa.5.0.copyload = load float, ptr %pointerref192.sroa.5.0..sroa_idx, align 1
  %98 = fneg float %pointerref192.sroa.5.0.copyload
  %99 = load <2 x float>, ptr %94, align 1
  %100 = shufflevector <2 x float> %99, <2 x float> poison, <2 x i32> <i32 1, i32 0>
  %101 = insertelement <2 x float> poison, float %pointerref192.sroa.0.0.copyload, i64 0
  %102 = shufflevector <2 x float> %101, <2 x float> poison, <2 x i32> zeroinitializer
  %103 = call <2 x float> @llvm.fma.v2f32(<2 x float> %102, <2 x float> %99, <2 x float> %92)
  %104 = insertelement <2 x float> poison, float %98, i64 0
  %105 = insertelement <2 x float> %104, float %pointerref192.sroa.5.0.copyload, i64 1
  %106 = call <2 x float> @llvm.fma.v2f32(<2 x float> %105, <2 x float> %100, <2 x float> %103)
  %107 = add i64 %value_phi189437, 1
  %.not411 = icmp sgt i64 %107, %"n::Int64"
  br i1 %.not411, label %L1471, label %L1469

L1471:                                            ; preds = %L1469, %L925
  %108 = phi <2 x float> [ zeroinitializer, %L925 ], [ %106, %L1469 ]
  %109 = shufflevector <1 x float> %84, <1 x float> %88, <2 x i32> <i32 0, i32 1>
  %110 = fadd <2 x float> %109, %108
  br i1 %10, label %L1476, label %L1719

L1476:                                            ; preds = %L1471
  %111 = getelementptr [2 x float], ptr %4, i64 %value_phi177441
  %112 = getelementptr [2 x float], ptr %111, i64 -1
  %113 = load <2 x float>, ptr %112, align 1
  %114 = fmul <2 x float> %113, %14
  br label %L1719

L1719:                                            ; preds = %L1476, %L1471
  %115 = phi <2 x float> [ %114, %L1476 ], [ <float -0.000000e+00, float -0.000000e+00>, %L1471 ]
  %116 = call <2 x float> @llvm.fma.v2f32(<2 x float> %12, <2 x float> %110, <2 x float> %115)
  %pointerset_idx309 = shl i64 %value_phi177441, 3
  %117 = getelementptr i8, ptr %4, i64 %pointerset_idx309
  %pointerset_ptr311 = getelementptr i8, ptr %117, i64 -8
  store <2 x float> %116, ptr %pointerset_ptr311, align 1
  %118 = add i64 %value_phi177441, 1
  %.not409 = icmp sgt i64 %118, %"m::Int64"
  br i1 %.not409, label %L1728, label %L881

L1728:                                            ; preds = %L1719, %L878.preheader
  ret void
}
