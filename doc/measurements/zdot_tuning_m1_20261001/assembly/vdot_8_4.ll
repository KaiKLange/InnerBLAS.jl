; Function Signature: vdot(Base.Val{8}, Base.Val{4}, InnerBLAS.UnitStride, InnerBLAS.ConjTrans, Array{Base.Complex{Float64}, 1}, Array{Base.Complex{Float64}, 1}, Int64)
define void @julia_vdot_3971(ptr noalias nocapture noundef nonnull sret([2 x double]) align 8 dereferenceable(16) %sret_return, ptr noundef nonnull align 8 dereferenceable(24) %"x::Array", ptr noundef nonnull align 8 dereferenceable(24) %"y::Array", i64 signext %"n::Int64") #0 {
guard_exit189:
  br label %L19

L19:                                              ; preds = %guard_exit194, %guard_exit189
  %.unbox = phi <8 x double> [ zeroinitializer, %guard_exit189 ], [ %41, %guard_exit194 ]
  %"[2]_ptr.unbox" = phi <8 x double> [ zeroinitializer, %guard_exit189 ], [ %48, %guard_exit194 ]
  %"[3]_ptr.unbox" = phi <8 x double> [ zeroinitializer, %guard_exit189 ], [ %55, %guard_exit194 ]
  %"[4]_ptr.unbox" = phi <8 x double> [ zeroinitializer, %guard_exit189 ], [ %62, %guard_exit194 ]
  %.unbox10 = phi <8 x double> [ zeroinitializer, %guard_exit189 ], [ %44, %guard_exit194 ]
  %"[2]_ptr12.unbox" = phi <8 x double> [ zeroinitializer, %guard_exit189 ], [ %51, %guard_exit194 ]
  %"[3]_ptr17.unbox" = phi <8 x double> [ zeroinitializer, %guard_exit189 ], [ %58, %guard_exit194 ]
  %"[4]_ptr22.unbox" = phi <8 x double> [ zeroinitializer, %guard_exit189 ], [ %65, %guard_exit194 ]
  %value_phi = phi i64 [ 1, %guard_exit189 ], [ %66, %guard_exit194 ]
  %0 = add i64 %value_phi, 31
  %.not.not = icmp sgt i64 %0, %"n::Int64"
  br i1 %.not.not, label %L236, label %guard_exit194

L236:                                             ; preds = %L19
  %1 = add i64 %value_phi, 7
  %.not490 = icmp sgt i64 %1, %"n::Int64"
  br i1 %.not490, label %L278, label %guard_pass288

L278:                                             ; preds = %guard_pass288, %L236
  %.sroa.0426.0 = phi <8 x double> [ %78, %guard_pass288 ], [ %.unbox10, %L236 ]
  %.sroa.0429.0 = phi <8 x double> [ %75, %guard_pass288 ], [ %.unbox, %L236 ]
  %2 = add i64 %value_phi, 15
  %.not491 = icmp sgt i64 %2, %"n::Int64"
  br i1 %.not491, label %L323, label %guard_pass308

L323:                                             ; preds = %guard_pass308, %L278
  %.sroa.0420.0 = phi <8 x double> [ %90, %guard_pass308 ], [ %"[2]_ptr12.unbox", %L278 ]
  %.sroa.0423.0 = phi <8 x double> [ %87, %guard_pass308 ], [ %"[2]_ptr.unbox", %L278 ]
  %3 = add i64 %value_phi, 23
  %.not492 = icmp sgt i64 %3, %"n::Int64"
  br i1 %.not492, label %pass, label %guard_pass328

L552:                                             ; preds = %L552.lr.ph, %L552
  %value_phi65498 = phi i64 [ %32, %L552.lr.ph ], [ %11, %L552 ]
  %value_phi62497 = phi double [ 0.000000e+00, %L552.lr.ph ], [ %10, %L552 ]
  %value_phi61496 = phi double [ 0.000000e+00, %L552.lr.ph ], [ %8, %L552 ]
  %memoryref_offset = shl i64 %value_phi65498, 4
  %4 = getelementptr i8, ptr %memoryref_data, i64 %memoryref_offset
  %memoryref_data67 = getelementptr i8, ptr %4, i64 -16
  %.sroa.0405.0.copyload = load double, ptr %memoryref_data67, align 8
  %.sroa.5406.0.memoryref_data67.sroa_idx = getelementptr i8, ptr %4, i64 -8
  %.sroa.5406.0.copyload = load double, ptr %.sroa.5406.0.memoryref_data67.sroa_idx, align 8
  %5 = fneg double %.sroa.5406.0.copyload
  %6 = getelementptr i8, ptr %memoryref_data70, i64 %memoryref_offset
  %memoryref_data78 = getelementptr i8, ptr %6, i64 -16
  %.sroa.0.0.copyload = load double, ptr %memoryref_data78, align 8
  %.sroa.5.0.memoryref_data78.sroa_idx = getelementptr i8, ptr %6, i64 -8
  %.sroa.5.0.copyload = load double, ptr %.sroa.5.0.memoryref_data78.sroa_idx, align 8
  %7 = call double @llvm.fma.f64(double %.sroa.0405.0.copyload, double %.sroa.0.0.copyload, double %value_phi61496)
  %8 = call double @llvm.fma.f64(double %.sroa.5406.0.copyload, double %.sroa.5.0.copyload, double %7)
  %9 = call double @llvm.fma.f64(double %.sroa.0405.0.copyload, double %.sroa.5.0.copyload, double %value_phi62497)
  %10 = call double @llvm.fma.f64(double %5, double %.sroa.0.0.copyload, double %9)
  %11 = add i64 %value_phi65498, 1
  %.not494 = icmp sgt i64 %11, %"n::Int64"
  br i1 %.not494, label %L554, label %L552

L554:                                             ; preds = %pass, %L552
  %value_phi61.lcssa = phi double [ 0.000000e+00, %pass ], [ %8, %L552 ]
  %value_phi62.lcssa = phi double [ 0.000000e+00, %pass ], [ %10, %L552 ]
  %12 = fadd <8 x double> %.sroa.0426.0, %.sroa.0420.0
  %13 = fadd <8 x double> %.sroa.0414.0, %"[4]_ptr22.unbox"
  %14 = fadd <8 x double> %12, %13
  %res.i484 = shufflevector <8 x double> %14, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i485 = shufflevector <8 x double> %14, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %15 = fadd <4 x double> %res.i484, %res.i485
  %res.i486 = shufflevector <4 x double> %15, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i487 = shufflevector <4 x double> %15, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %16 = fadd <2 x double> %res.i486, %res.i487
  %res.i488 = shufflevector <2 x double> %16, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i489 = shufflevector <2 x double> %16, <2 x double> poison, <1 x i32> <i32 1>
  %17 = fadd <1 x double> %res.i488, %res.i489
  %18 = extractelement <1 x double> %17, i64 0
  %19 = fadd <8 x double> %.sroa.0429.0, %.sroa.0423.0
  %20 = fadd <8 x double> %.sroa.0417.0, %"[4]_ptr.unbox"
  %21 = fadd <8 x double> %19, %20
  %res.i478 = shufflevector <8 x double> %21, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i479 = shufflevector <8 x double> %21, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %22 = fadd <4 x double> %res.i478, %res.i479
  %res.i480 = shufflevector <4 x double> %22, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i481 = shufflevector <4 x double> %22, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %23 = fadd <2 x double> %res.i480, %res.i481
  %res.i482 = shufflevector <2 x double> %23, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i483 = shufflevector <2 x double> %23, <2 x double> poison, <1 x i32> <i32 1>
  %24 = fadd <1 x double> %res.i482, %res.i483
  %25 = extractelement <1 x double> %24, i64 0
  %26 = fadd double %25, %value_phi61.lcssa
  %27 = fadd double %18, %value_phi62.lcssa
  store double %26, ptr %sret_return, align 8
  %"new::Complex.sroa.2.0.sret_return.sroa_idx" = getelementptr inbounds i8, ptr %sret_return, i64 8
  store double %27, ptr %"new::Complex.sroa.2.0.sret_return.sroa_idx", align 8
  ret void

pass:                                             ; preds = %guard_pass328, %L323
  %.sroa.0414.0 = phi <8 x double> [ %102, %guard_pass328 ], [ %"[3]_ptr17.unbox", %L323 ]
  %.sroa.0417.0 = phi <8 x double> [ %99, %guard_pass328 ], [ %"[3]_ptr.unbox", %L323 ]
  %28 = add nsw i64 %"n::Int64", 1
  %29 = sub i64 %28, %value_phi
  %30 = sdiv i64 %29, 8
  %31 = shl nsw i64 %30, 3
  %32 = add i64 %31, %value_phi
  %.not494495 = icmp sgt i64 %32, %"n::Int64"
  br i1 %.not494495, label %L554, label %L552.lr.ph

L552.lr.ph:                                       ; preds = %pass
  %memoryref_data = load ptr, ptr %"x::Array", align 8
  %memoryref_data70 = load ptr, ptr %"y::Array", align 8
  br label %L552

guard_exit194:                                    ; preds = %L19
  %33 = load ptr, ptr %"x::Array", align 8
  %34 = shl i64 %value_phi, 4
  %35 = getelementptr i8, ptr %33, i64 %34
  %36 = getelementptr i8, ptr %35, i64 -16
  %res.i = load <16 x double>, ptr %36, align 8
  %res.i431 = shufflevector <16 x double> %res.i, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i432 = shufflevector <16 x double> %res.i, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %37 = load ptr, ptr %"y::Array", align 8
  %38 = getelementptr i8, ptr %37, i64 %34
  %39 = getelementptr i8, ptr %38, i64 -16
  %res.i433 = load <16 x double>, ptr %39, align 8
  %res.i434 = shufflevector <16 x double> %res.i433, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i435 = shufflevector <16 x double> %res.i433, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %40 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i431, <8 x double> %res.i434, <8 x double> %.unbox)
  %41 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i432, <8 x double> %res.i435, <8 x double> %40)
  %42 = fneg <8 x double> %res.i432
  %43 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i431, <8 x double> %res.i435, <8 x double> %.unbox10)
  %44 = call <8 x double> @llvm.fma.v8f64(<8 x double> %42, <8 x double> %res.i434, <8 x double> %43)
  %45 = getelementptr i8, ptr %35, i64 112
  %res.i436 = load <16 x double>, ptr %45, align 8
  %res.i437 = shufflevector <16 x double> %res.i436, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i438 = shufflevector <16 x double> %res.i436, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %46 = getelementptr i8, ptr %38, i64 112
  %res.i439 = load <16 x double>, ptr %46, align 8
  %res.i440 = shufflevector <16 x double> %res.i439, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i441 = shufflevector <16 x double> %res.i439, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %47 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i437, <8 x double> %res.i440, <8 x double> %"[2]_ptr.unbox")
  %48 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i438, <8 x double> %res.i441, <8 x double> %47)
  %49 = fneg <8 x double> %res.i438
  %50 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i437, <8 x double> %res.i441, <8 x double> %"[2]_ptr12.unbox")
  %51 = call <8 x double> @llvm.fma.v8f64(<8 x double> %49, <8 x double> %res.i440, <8 x double> %50)
  %52 = getelementptr i8, ptr %35, i64 240
  %res.i442 = load <16 x double>, ptr %52, align 8
  %res.i443 = shufflevector <16 x double> %res.i442, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i444 = shufflevector <16 x double> %res.i442, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %53 = getelementptr i8, ptr %38, i64 240
  %res.i445 = load <16 x double>, ptr %53, align 8
  %res.i446 = shufflevector <16 x double> %res.i445, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i447 = shufflevector <16 x double> %res.i445, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %54 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i443, <8 x double> %res.i446, <8 x double> %"[3]_ptr.unbox")
  %55 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i444, <8 x double> %res.i447, <8 x double> %54)
  %56 = fneg <8 x double> %res.i444
  %57 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i443, <8 x double> %res.i447, <8 x double> %"[3]_ptr17.unbox")
  %58 = call <8 x double> @llvm.fma.v8f64(<8 x double> %56, <8 x double> %res.i446, <8 x double> %57)
  %59 = getelementptr i8, ptr %35, i64 368
  %res.i448 = load <16 x double>, ptr %59, align 8
  %res.i449 = shufflevector <16 x double> %res.i448, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i450 = shufflevector <16 x double> %res.i448, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %60 = getelementptr i8, ptr %38, i64 368
  %res.i451 = load <16 x double>, ptr %60, align 8
  %res.i452 = shufflevector <16 x double> %res.i451, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i453 = shufflevector <16 x double> %res.i451, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %61 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i449, <8 x double> %res.i452, <8 x double> %"[4]_ptr.unbox")
  %62 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i450, <8 x double> %res.i453, <8 x double> %61)
  %63 = fneg <8 x double> %res.i450
  %64 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i449, <8 x double> %res.i453, <8 x double> %"[4]_ptr22.unbox")
  %65 = call <8 x double> @llvm.fma.v8f64(<8 x double> %63, <8 x double> %res.i452, <8 x double> %64)
  %66 = add i64 %value_phi, 32
  br label %L19

guard_pass288:                                    ; preds = %L236
  %67 = load ptr, ptr %"x::Array", align 8
  %68 = shl i64 %value_phi, 4
  %69 = getelementptr i8, ptr %67, i64 %68
  %70 = getelementptr i8, ptr %69, i64 -16
  %res.i454 = load <16 x double>, ptr %70, align 8
  %res.i455 = shufflevector <16 x double> %res.i454, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i456 = shufflevector <16 x double> %res.i454, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %71 = load ptr, ptr %"y::Array", align 8
  %72 = getelementptr i8, ptr %71, i64 %68
  %73 = getelementptr i8, ptr %72, i64 -16
  %res.i457 = load <16 x double>, ptr %73, align 8
  %res.i458 = shufflevector <16 x double> %res.i457, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i459 = shufflevector <16 x double> %res.i457, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %74 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i455, <8 x double> %res.i458, <8 x double> %.unbox)
  %75 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i456, <8 x double> %res.i459, <8 x double> %74)
  %76 = fneg <8 x double> %res.i456
  %77 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i455, <8 x double> %res.i459, <8 x double> %.unbox10)
  %78 = call <8 x double> @llvm.fma.v8f64(<8 x double> %76, <8 x double> %res.i458, <8 x double> %77)
  br label %L278

guard_pass308:                                    ; preds = %L278
  %79 = load ptr, ptr %"x::Array", align 8
  %80 = shl i64 %value_phi, 4
  %81 = getelementptr i8, ptr %79, i64 %80
  %82 = getelementptr i8, ptr %81, i64 112
  %res.i460 = load <16 x double>, ptr %82, align 8
  %res.i461 = shufflevector <16 x double> %res.i460, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i462 = shufflevector <16 x double> %res.i460, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %83 = load ptr, ptr %"y::Array", align 8
  %84 = getelementptr i8, ptr %83, i64 %80
  %85 = getelementptr i8, ptr %84, i64 112
  %res.i463 = load <16 x double>, ptr %85, align 8
  %res.i464 = shufflevector <16 x double> %res.i463, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i465 = shufflevector <16 x double> %res.i463, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %86 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i461, <8 x double> %res.i464, <8 x double> %"[2]_ptr.unbox")
  %87 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i462, <8 x double> %res.i465, <8 x double> %86)
  %88 = fneg <8 x double> %res.i462
  %89 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i461, <8 x double> %res.i465, <8 x double> %"[2]_ptr12.unbox")
  %90 = call <8 x double> @llvm.fma.v8f64(<8 x double> %88, <8 x double> %res.i464, <8 x double> %89)
  br label %L323

guard_pass328:                                    ; preds = %L323
  %91 = load ptr, ptr %"x::Array", align 8
  %92 = shl i64 %value_phi, 4
  %93 = getelementptr i8, ptr %91, i64 %92
  %94 = getelementptr i8, ptr %93, i64 240
  %res.i466 = load <16 x double>, ptr %94, align 8
  %res.i467 = shufflevector <16 x double> %res.i466, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i468 = shufflevector <16 x double> %res.i466, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %95 = load ptr, ptr %"y::Array", align 8
  %96 = getelementptr i8, ptr %95, i64 %92
  %97 = getelementptr i8, ptr %96, i64 240
  %res.i469 = load <16 x double>, ptr %97, align 8
  %res.i470 = shufflevector <16 x double> %res.i469, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i471 = shufflevector <16 x double> %res.i469, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %98 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i467, <8 x double> %res.i470, <8 x double> %"[3]_ptr.unbox")
  %99 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i468, <8 x double> %res.i471, <8 x double> %98)
  %100 = fneg <8 x double> %res.i468
  %101 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i467, <8 x double> %res.i471, <8 x double> %"[3]_ptr17.unbox")
  %102 = call <8 x double> @llvm.fma.v8f64(<8 x double> %100, <8 x double> %res.i470, <8 x double> %101)
  br label %pass
}
