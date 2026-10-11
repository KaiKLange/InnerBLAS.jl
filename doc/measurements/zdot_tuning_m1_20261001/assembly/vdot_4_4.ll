; Function Signature: vdot(Base.Val{4}, Base.Val{4}, InnerBLAS.UnitStride, InnerBLAS.ConjTrans, Array{Base.Complex{Float64}, 1}, Array{Base.Complex{Float64}, 1}, Int64)
define void @julia_vdot_4601(ptr noalias nocapture noundef nonnull sret([2 x double]) align 8 dereferenceable(16) %sret_return, ptr noundef nonnull align 8 dereferenceable(24) %"x::Array", ptr noundef nonnull align 8 dereferenceable(24) %"y::Array", i64 signext %"n::Int64") #0 {
guard_exit189:
  br label %L19

L19:                                              ; preds = %guard_exit194, %guard_exit189
  %.unbox = phi <4 x double> [ zeroinitializer, %guard_exit189 ], [ %39, %guard_exit194 ]
  %"[2]_ptr.unbox" = phi <4 x double> [ zeroinitializer, %guard_exit189 ], [ %46, %guard_exit194 ]
  %"[3]_ptr.unbox" = phi <4 x double> [ zeroinitializer, %guard_exit189 ], [ %53, %guard_exit194 ]
  %"[4]_ptr.unbox" = phi <4 x double> [ zeroinitializer, %guard_exit189 ], [ %60, %guard_exit194 ]
  %.unbox10 = phi <4 x double> [ zeroinitializer, %guard_exit189 ], [ %42, %guard_exit194 ]
  %"[2]_ptr12.unbox" = phi <4 x double> [ zeroinitializer, %guard_exit189 ], [ %49, %guard_exit194 ]
  %"[3]_ptr17.unbox" = phi <4 x double> [ zeroinitializer, %guard_exit189 ], [ %56, %guard_exit194 ]
  %"[4]_ptr22.unbox" = phi <4 x double> [ zeroinitializer, %guard_exit189 ], [ %63, %guard_exit194 ]
  %value_phi = phi i64 [ 1, %guard_exit189 ], [ %64, %guard_exit194 ]
  %0 = add i64 %value_phi, 15
  %.not.not = icmp sgt i64 %0, %"n::Int64"
  br i1 %.not.not, label %L236, label %guard_exit194

L236:                                             ; preds = %L19
  %1 = add i64 %value_phi, 3
  %.not486 = icmp sgt i64 %1, %"n::Int64"
  br i1 %.not486, label %L278, label %guard_pass288

L278:                                             ; preds = %guard_pass288, %L236
  %.sroa.0426.0 = phi <4 x double> [ %76, %guard_pass288 ], [ %.unbox10, %L236 ]
  %.sroa.0429.0 = phi <4 x double> [ %73, %guard_pass288 ], [ %.unbox, %L236 ]
  %2 = add i64 %value_phi, 7
  %.not487 = icmp sgt i64 %2, %"n::Int64"
  br i1 %.not487, label %L323, label %guard_pass308

L323:                                             ; preds = %guard_pass308, %L278
  %.sroa.0420.0 = phi <4 x double> [ %88, %guard_pass308 ], [ %"[2]_ptr12.unbox", %L278 ]
  %.sroa.0423.0 = phi <4 x double> [ %85, %guard_pass308 ], [ %"[2]_ptr.unbox", %L278 ]
  %3 = add i64 %value_phi, 11
  %.not488 = icmp sgt i64 %3, %"n::Int64"
  br i1 %.not488, label %pass, label %guard_pass328

L544:                                             ; preds = %L544.lr.ph, %L544
  %value_phi65494 = phi i64 [ %30, %L544.lr.ph ], [ %11, %L544 ]
  %value_phi62493 = phi double [ 0.000000e+00, %L544.lr.ph ], [ %10, %L544 ]
  %value_phi61492 = phi double [ 0.000000e+00, %L544.lr.ph ], [ %8, %L544 ]
  %memoryref_offset = shl i64 %value_phi65494, 4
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
  %7 = call double @llvm.fma.f64(double %.sroa.0405.0.copyload, double %.sroa.0.0.copyload, double %value_phi61492)
  %8 = call double @llvm.fma.f64(double %.sroa.5406.0.copyload, double %.sroa.5.0.copyload, double %7)
  %9 = call double @llvm.fma.f64(double %.sroa.0405.0.copyload, double %.sroa.5.0.copyload, double %value_phi62493)
  %10 = call double @llvm.fma.f64(double %5, double %.sroa.0.0.copyload, double %9)
  %11 = add i64 %value_phi65494, 1
  %.not490 = icmp sgt i64 %11, %"n::Int64"
  br i1 %.not490, label %L546, label %L544

L546:                                             ; preds = %pass, %L544
  %value_phi61.lcssa = phi double [ 0.000000e+00, %pass ], [ %8, %L544 ]
  %value_phi62.lcssa = phi double [ 0.000000e+00, %pass ], [ %10, %L544 ]
  %12 = fadd <4 x double> %.sroa.0426.0, %.sroa.0420.0
  %13 = fadd <4 x double> %.sroa.0414.0, %"[4]_ptr22.unbox"
  %14 = fadd <4 x double> %12, %13
  %res.i482 = shufflevector <4 x double> %14, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i483 = shufflevector <4 x double> %14, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %15 = fadd <2 x double> %res.i482, %res.i483
  %res.i484 = shufflevector <2 x double> %15, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i485 = shufflevector <2 x double> %15, <2 x double> poison, <1 x i32> <i32 1>
  %16 = fadd <1 x double> %res.i484, %res.i485
  %17 = extractelement <1 x double> %16, i64 0
  %18 = fadd <4 x double> %.sroa.0429.0, %.sroa.0423.0
  %19 = fadd <4 x double> %.sroa.0417.0, %"[4]_ptr.unbox"
  %20 = fadd <4 x double> %18, %19
  %res.i478 = shufflevector <4 x double> %20, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i479 = shufflevector <4 x double> %20, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %21 = fadd <2 x double> %res.i478, %res.i479
  %res.i480 = shufflevector <2 x double> %21, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i481 = shufflevector <2 x double> %21, <2 x double> poison, <1 x i32> <i32 1>
  %22 = fadd <1 x double> %res.i480, %res.i481
  %23 = extractelement <1 x double> %22, i64 0
  %24 = fadd double %23, %value_phi61.lcssa
  %25 = fadd double %17, %value_phi62.lcssa
  store double %24, ptr %sret_return, align 8
  %"new::Complex.sroa.2.0.sret_return.sroa_idx" = getelementptr inbounds i8, ptr %sret_return, i64 8
  store double %25, ptr %"new::Complex.sroa.2.0.sret_return.sroa_idx", align 8
  ret void

pass:                                             ; preds = %guard_pass328, %L323
  %.sroa.0414.0 = phi <4 x double> [ %100, %guard_pass328 ], [ %"[3]_ptr17.unbox", %L323 ]
  %.sroa.0417.0 = phi <4 x double> [ %97, %guard_pass328 ], [ %"[3]_ptr.unbox", %L323 ]
  %26 = add nsw i64 %"n::Int64", 1
  %27 = sub i64 %26, %value_phi
  %28 = sdiv i64 %27, 4
  %29 = shl nsw i64 %28, 2
  %30 = add i64 %29, %value_phi
  %.not490491 = icmp sgt i64 %30, %"n::Int64"
  br i1 %.not490491, label %L546, label %L544.lr.ph

L544.lr.ph:                                       ; preds = %pass
  %memoryref_data = load ptr, ptr %"x::Array", align 8
  %memoryref_data70 = load ptr, ptr %"y::Array", align 8
  br label %L544

guard_exit194:                                    ; preds = %L19
  %31 = load ptr, ptr %"x::Array", align 8
  %32 = shl i64 %value_phi, 4
  %33 = getelementptr i8, ptr %31, i64 %32
  %34 = getelementptr i8, ptr %33, i64 -16
  %res.i = load <8 x double>, ptr %34, align 8
  %res.i431 = shufflevector <8 x double> %res.i, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i432 = shufflevector <8 x double> %res.i, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %35 = load ptr, ptr %"y::Array", align 8
  %36 = getelementptr i8, ptr %35, i64 %32
  %37 = getelementptr i8, ptr %36, i64 -16
  %res.i433 = load <8 x double>, ptr %37, align 8
  %res.i434 = shufflevector <8 x double> %res.i433, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i435 = shufflevector <8 x double> %res.i433, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %38 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i431, <4 x double> %res.i434, <4 x double> %.unbox)
  %39 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i432, <4 x double> %res.i435, <4 x double> %38)
  %40 = fneg <4 x double> %res.i432
  %41 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i431, <4 x double> %res.i435, <4 x double> %.unbox10)
  %42 = call <4 x double> @llvm.fma.v4f64(<4 x double> %40, <4 x double> %res.i434, <4 x double> %41)
  %43 = getelementptr i8, ptr %33, i64 48
  %res.i436 = load <8 x double>, ptr %43, align 8
  %res.i437 = shufflevector <8 x double> %res.i436, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i438 = shufflevector <8 x double> %res.i436, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %44 = getelementptr i8, ptr %36, i64 48
  %res.i439 = load <8 x double>, ptr %44, align 8
  %res.i440 = shufflevector <8 x double> %res.i439, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i441 = shufflevector <8 x double> %res.i439, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %45 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i437, <4 x double> %res.i440, <4 x double> %"[2]_ptr.unbox")
  %46 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i438, <4 x double> %res.i441, <4 x double> %45)
  %47 = fneg <4 x double> %res.i438
  %48 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i437, <4 x double> %res.i441, <4 x double> %"[2]_ptr12.unbox")
  %49 = call <4 x double> @llvm.fma.v4f64(<4 x double> %47, <4 x double> %res.i440, <4 x double> %48)
  %50 = getelementptr i8, ptr %33, i64 112
  %res.i442 = load <8 x double>, ptr %50, align 8
  %res.i443 = shufflevector <8 x double> %res.i442, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i444 = shufflevector <8 x double> %res.i442, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %51 = getelementptr i8, ptr %36, i64 112
  %res.i445 = load <8 x double>, ptr %51, align 8
  %res.i446 = shufflevector <8 x double> %res.i445, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i447 = shufflevector <8 x double> %res.i445, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %52 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i443, <4 x double> %res.i446, <4 x double> %"[3]_ptr.unbox")
  %53 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i444, <4 x double> %res.i447, <4 x double> %52)
  %54 = fneg <4 x double> %res.i444
  %55 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i443, <4 x double> %res.i447, <4 x double> %"[3]_ptr17.unbox")
  %56 = call <4 x double> @llvm.fma.v4f64(<4 x double> %54, <4 x double> %res.i446, <4 x double> %55)
  %57 = getelementptr i8, ptr %33, i64 176
  %res.i448 = load <8 x double>, ptr %57, align 8
  %res.i449 = shufflevector <8 x double> %res.i448, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i450 = shufflevector <8 x double> %res.i448, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %58 = getelementptr i8, ptr %36, i64 176
  %res.i451 = load <8 x double>, ptr %58, align 8
  %res.i452 = shufflevector <8 x double> %res.i451, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i453 = shufflevector <8 x double> %res.i451, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %59 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i449, <4 x double> %res.i452, <4 x double> %"[4]_ptr.unbox")
  %60 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i450, <4 x double> %res.i453, <4 x double> %59)
  %61 = fneg <4 x double> %res.i450
  %62 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i449, <4 x double> %res.i453, <4 x double> %"[4]_ptr22.unbox")
  %63 = call <4 x double> @llvm.fma.v4f64(<4 x double> %61, <4 x double> %res.i452, <4 x double> %62)
  %64 = add i64 %value_phi, 16
  br label %L19

guard_pass288:                                    ; preds = %L236
  %65 = load ptr, ptr %"x::Array", align 8
  %66 = shl i64 %value_phi, 4
  %67 = getelementptr i8, ptr %65, i64 %66
  %68 = getelementptr i8, ptr %67, i64 -16
  %res.i454 = load <8 x double>, ptr %68, align 8
  %res.i455 = shufflevector <8 x double> %res.i454, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i456 = shufflevector <8 x double> %res.i454, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %69 = load ptr, ptr %"y::Array", align 8
  %70 = getelementptr i8, ptr %69, i64 %66
  %71 = getelementptr i8, ptr %70, i64 -16
  %res.i457 = load <8 x double>, ptr %71, align 8
  %res.i458 = shufflevector <8 x double> %res.i457, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i459 = shufflevector <8 x double> %res.i457, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %72 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i455, <4 x double> %res.i458, <4 x double> %.unbox)
  %73 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i456, <4 x double> %res.i459, <4 x double> %72)
  %74 = fneg <4 x double> %res.i456
  %75 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i455, <4 x double> %res.i459, <4 x double> %.unbox10)
  %76 = call <4 x double> @llvm.fma.v4f64(<4 x double> %74, <4 x double> %res.i458, <4 x double> %75)
  br label %L278

guard_pass308:                                    ; preds = %L278
  %77 = load ptr, ptr %"x::Array", align 8
  %78 = shl i64 %value_phi, 4
  %79 = getelementptr i8, ptr %77, i64 %78
  %80 = getelementptr i8, ptr %79, i64 48
  %res.i460 = load <8 x double>, ptr %80, align 8
  %res.i461 = shufflevector <8 x double> %res.i460, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i462 = shufflevector <8 x double> %res.i460, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %81 = load ptr, ptr %"y::Array", align 8
  %82 = getelementptr i8, ptr %81, i64 %78
  %83 = getelementptr i8, ptr %82, i64 48
  %res.i463 = load <8 x double>, ptr %83, align 8
  %res.i464 = shufflevector <8 x double> %res.i463, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i465 = shufflevector <8 x double> %res.i463, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %84 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i461, <4 x double> %res.i464, <4 x double> %"[2]_ptr.unbox")
  %85 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i462, <4 x double> %res.i465, <4 x double> %84)
  %86 = fneg <4 x double> %res.i462
  %87 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i461, <4 x double> %res.i465, <4 x double> %"[2]_ptr12.unbox")
  %88 = call <4 x double> @llvm.fma.v4f64(<4 x double> %86, <4 x double> %res.i464, <4 x double> %87)
  br label %L323

guard_pass328:                                    ; preds = %L323
  %89 = load ptr, ptr %"x::Array", align 8
  %90 = shl i64 %value_phi, 4
  %91 = getelementptr i8, ptr %89, i64 %90
  %92 = getelementptr i8, ptr %91, i64 112
  %res.i466 = load <8 x double>, ptr %92, align 8
  %res.i467 = shufflevector <8 x double> %res.i466, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i468 = shufflevector <8 x double> %res.i466, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %93 = load ptr, ptr %"y::Array", align 8
  %94 = getelementptr i8, ptr %93, i64 %90
  %95 = getelementptr i8, ptr %94, i64 112
  %res.i469 = load <8 x double>, ptr %95, align 8
  %res.i470 = shufflevector <8 x double> %res.i469, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i471 = shufflevector <8 x double> %res.i469, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %96 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i467, <4 x double> %res.i470, <4 x double> %"[3]_ptr.unbox")
  %97 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i468, <4 x double> %res.i471, <4 x double> %96)
  %98 = fneg <4 x double> %res.i468
  %99 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i467, <4 x double> %res.i471, <4 x double> %"[3]_ptr17.unbox")
  %100 = call <4 x double> @llvm.fma.v4f64(<4 x double> %98, <4 x double> %res.i470, <4 x double> %99)
  br label %pass
}
