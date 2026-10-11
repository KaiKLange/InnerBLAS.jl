; Function Signature: vdot(Base.Val{2}, Base.Val{4}, InnerBLAS.UnitStride, InnerBLAS.ConjTrans, Array{Base.Complex{Float64}, 1}, Array{Base.Complex{Float64}, 1}, Int64)
define void @julia_vdot_5503(ptr noalias nocapture noundef nonnull sret([2 x double]) align 8 dereferenceable(16) %sret_return, ptr noundef nonnull align 8 dereferenceable(24) %"x::Array", ptr noundef nonnull align 8 dereferenceable(24) %"y::Array", i64 signext %"n::Int64") #0 {
guard_exit189:
  br label %L19

L19:                                              ; preds = %guard_exit194, %guard_exit189
  %.unbox = phi <2 x double> [ zeroinitializer, %guard_exit189 ], [ %37, %guard_exit194 ]
  %"[2]_ptr.unbox" = phi <2 x double> [ zeroinitializer, %guard_exit189 ], [ %44, %guard_exit194 ]
  %"[3]_ptr.unbox" = phi <2 x double> [ zeroinitializer, %guard_exit189 ], [ %51, %guard_exit194 ]
  %"[4]_ptr.unbox" = phi <2 x double> [ zeroinitializer, %guard_exit189 ], [ %58, %guard_exit194 ]
  %.unbox10 = phi <2 x double> [ zeroinitializer, %guard_exit189 ], [ %40, %guard_exit194 ]
  %"[2]_ptr12.unbox" = phi <2 x double> [ zeroinitializer, %guard_exit189 ], [ %47, %guard_exit194 ]
  %"[3]_ptr17.unbox" = phi <2 x double> [ zeroinitializer, %guard_exit189 ], [ %54, %guard_exit194 ]
  %"[4]_ptr22.unbox" = phi <2 x double> [ zeroinitializer, %guard_exit189 ], [ %61, %guard_exit194 ]
  %value_phi = phi i64 [ 1, %guard_exit189 ], [ %62, %guard_exit194 ]
  %0 = add i64 %value_phi, 7
  %.not.not = icmp sgt i64 %0, %"n::Int64"
  br i1 %.not.not, label %L236, label %guard_exit194

L236:                                             ; preds = %L19
  %1 = add i64 %value_phi, 1
  %.not482 = icmp sgt i64 %1, %"n::Int64"
  br i1 %.not482, label %L278, label %guard_pass288

L278:                                             ; preds = %guard_pass288, %L236
  %.sroa.0426.0 = phi <2 x double> [ %74, %guard_pass288 ], [ %.unbox10, %L236 ]
  %.sroa.0429.0 = phi <2 x double> [ %71, %guard_pass288 ], [ %.unbox, %L236 ]
  %2 = add i64 %value_phi, 3
  %.not483 = icmp sgt i64 %2, %"n::Int64"
  br i1 %.not483, label %L323, label %guard_pass308

L323:                                             ; preds = %guard_pass308, %L278
  %.sroa.0420.0 = phi <2 x double> [ %86, %guard_pass308 ], [ %"[2]_ptr12.unbox", %L278 ]
  %.sroa.0423.0 = phi <2 x double> [ %83, %guard_pass308 ], [ %"[2]_ptr.unbox", %L278 ]
  %3 = add i64 %value_phi, 5
  %.not484 = icmp sgt i64 %3, %"n::Int64"
  br i1 %.not484, label %pass, label %guard_pass328

L536:                                             ; preds = %L536.lr.ph, %L536
  %value_phi65490 = phi i64 [ %28, %L536.lr.ph ], [ %11, %L536 ]
  %value_phi62489 = phi double [ 0.000000e+00, %L536.lr.ph ], [ %10, %L536 ]
  %value_phi61488 = phi double [ 0.000000e+00, %L536.lr.ph ], [ %8, %L536 ]
  %memoryref_offset = shl i64 %value_phi65490, 4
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
  %7 = call double @llvm.fma.f64(double %.sroa.0405.0.copyload, double %.sroa.0.0.copyload, double %value_phi61488)
  %8 = call double @llvm.fma.f64(double %.sroa.5406.0.copyload, double %.sroa.5.0.copyload, double %7)
  %9 = call double @llvm.fma.f64(double %.sroa.0405.0.copyload, double %.sroa.5.0.copyload, double %value_phi62489)
  %10 = call double @llvm.fma.f64(double %5, double %.sroa.0.0.copyload, double %9)
  %11 = add i64 %value_phi65490, 1
  %.not486 = icmp sgt i64 %11, %"n::Int64"
  br i1 %.not486, label %L538, label %L536

L538:                                             ; preds = %pass, %L536
  %value_phi61.lcssa = phi double [ 0.000000e+00, %pass ], [ %8, %L536 ]
  %value_phi62.lcssa = phi double [ 0.000000e+00, %pass ], [ %10, %L536 ]
  %12 = fadd <2 x double> %.sroa.0426.0, %.sroa.0420.0
  %13 = fadd <2 x double> %.sroa.0414.0, %"[4]_ptr22.unbox"
  %14 = fadd <2 x double> %12, %13
  %res.i480 = shufflevector <2 x double> %14, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i481 = shufflevector <2 x double> %14, <2 x double> poison, <1 x i32> <i32 1>
  %15 = fadd <1 x double> %res.i480, %res.i481
  %16 = extractelement <1 x double> %15, i64 0
  %17 = fadd <2 x double> %.sroa.0429.0, %.sroa.0423.0
  %18 = fadd <2 x double> %.sroa.0417.0, %"[4]_ptr.unbox"
  %19 = fadd <2 x double> %17, %18
  %res.i478 = shufflevector <2 x double> %19, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i479 = shufflevector <2 x double> %19, <2 x double> poison, <1 x i32> <i32 1>
  %20 = fadd <1 x double> %res.i478, %res.i479
  %21 = extractelement <1 x double> %20, i64 0
  %22 = fadd double %21, %value_phi61.lcssa
  %23 = fadd double %16, %value_phi62.lcssa
  store double %22, ptr %sret_return, align 8
  %"new::Complex.sroa.2.0.sret_return.sroa_idx" = getelementptr inbounds i8, ptr %sret_return, i64 8
  store double %23, ptr %"new::Complex.sroa.2.0.sret_return.sroa_idx", align 8
  ret void

pass:                                             ; preds = %guard_pass328, %L323
  %.sroa.0414.0 = phi <2 x double> [ %98, %guard_pass328 ], [ %"[3]_ptr17.unbox", %L323 ]
  %.sroa.0417.0 = phi <2 x double> [ %95, %guard_pass328 ], [ %"[3]_ptr.unbox", %L323 ]
  %24 = add nsw i64 %"n::Int64", 1
  %25 = sub i64 %24, %value_phi
  %26 = sdiv i64 %25, 2
  %27 = shl nsw i64 %26, 1
  %28 = add i64 %27, %value_phi
  %.not486487 = icmp sgt i64 %28, %"n::Int64"
  br i1 %.not486487, label %L538, label %L536.lr.ph

L536.lr.ph:                                       ; preds = %pass
  %memoryref_data = load ptr, ptr %"x::Array", align 8
  %memoryref_data70 = load ptr, ptr %"y::Array", align 8
  br label %L536

guard_exit194:                                    ; preds = %L19
  %29 = load ptr, ptr %"x::Array", align 8
  %30 = shl i64 %value_phi, 4
  %31 = getelementptr i8, ptr %29, i64 %30
  %32 = getelementptr i8, ptr %31, i64 -16
  %res.i = load <4 x double>, ptr %32, align 8
  %res.i431 = shufflevector <4 x double> %res.i, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i432 = shufflevector <4 x double> %res.i, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %33 = load ptr, ptr %"y::Array", align 8
  %34 = getelementptr i8, ptr %33, i64 %30
  %35 = getelementptr i8, ptr %34, i64 -16
  %res.i433 = load <4 x double>, ptr %35, align 8
  %res.i434 = shufflevector <4 x double> %res.i433, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i435 = shufflevector <4 x double> %res.i433, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %36 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i431, <2 x double> %res.i434, <2 x double> %.unbox)
  %37 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i432, <2 x double> %res.i435, <2 x double> %36)
  %38 = fneg <2 x double> %res.i432
  %39 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i431, <2 x double> %res.i435, <2 x double> %.unbox10)
  %40 = call <2 x double> @llvm.fma.v2f64(<2 x double> %38, <2 x double> %res.i434, <2 x double> %39)
  %41 = getelementptr i8, ptr %31, i64 16
  %res.i436 = load <4 x double>, ptr %41, align 8
  %res.i437 = shufflevector <4 x double> %res.i436, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i438 = shufflevector <4 x double> %res.i436, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %42 = getelementptr i8, ptr %34, i64 16
  %res.i439 = load <4 x double>, ptr %42, align 8
  %res.i440 = shufflevector <4 x double> %res.i439, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i441 = shufflevector <4 x double> %res.i439, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %43 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i437, <2 x double> %res.i440, <2 x double> %"[2]_ptr.unbox")
  %44 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i438, <2 x double> %res.i441, <2 x double> %43)
  %45 = fneg <2 x double> %res.i438
  %46 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i437, <2 x double> %res.i441, <2 x double> %"[2]_ptr12.unbox")
  %47 = call <2 x double> @llvm.fma.v2f64(<2 x double> %45, <2 x double> %res.i440, <2 x double> %46)
  %48 = getelementptr i8, ptr %31, i64 48
  %res.i442 = load <4 x double>, ptr %48, align 8
  %res.i443 = shufflevector <4 x double> %res.i442, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i444 = shufflevector <4 x double> %res.i442, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %49 = getelementptr i8, ptr %34, i64 48
  %res.i445 = load <4 x double>, ptr %49, align 8
  %res.i446 = shufflevector <4 x double> %res.i445, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i447 = shufflevector <4 x double> %res.i445, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %50 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i443, <2 x double> %res.i446, <2 x double> %"[3]_ptr.unbox")
  %51 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i444, <2 x double> %res.i447, <2 x double> %50)
  %52 = fneg <2 x double> %res.i444
  %53 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i443, <2 x double> %res.i447, <2 x double> %"[3]_ptr17.unbox")
  %54 = call <2 x double> @llvm.fma.v2f64(<2 x double> %52, <2 x double> %res.i446, <2 x double> %53)
  %55 = getelementptr i8, ptr %31, i64 80
  %res.i448 = load <4 x double>, ptr %55, align 8
  %res.i449 = shufflevector <4 x double> %res.i448, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i450 = shufflevector <4 x double> %res.i448, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %56 = getelementptr i8, ptr %34, i64 80
  %res.i451 = load <4 x double>, ptr %56, align 8
  %res.i452 = shufflevector <4 x double> %res.i451, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i453 = shufflevector <4 x double> %res.i451, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %57 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i449, <2 x double> %res.i452, <2 x double> %"[4]_ptr.unbox")
  %58 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i450, <2 x double> %res.i453, <2 x double> %57)
  %59 = fneg <2 x double> %res.i450
  %60 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i449, <2 x double> %res.i453, <2 x double> %"[4]_ptr22.unbox")
  %61 = call <2 x double> @llvm.fma.v2f64(<2 x double> %59, <2 x double> %res.i452, <2 x double> %60)
  %62 = add i64 %value_phi, 8
  br label %L19

guard_pass288:                                    ; preds = %L236
  %63 = load ptr, ptr %"x::Array", align 8
  %64 = shl i64 %value_phi, 4
  %65 = getelementptr i8, ptr %63, i64 %64
  %66 = getelementptr i8, ptr %65, i64 -16
  %res.i454 = load <4 x double>, ptr %66, align 8
  %res.i455 = shufflevector <4 x double> %res.i454, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i456 = shufflevector <4 x double> %res.i454, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %67 = load ptr, ptr %"y::Array", align 8
  %68 = getelementptr i8, ptr %67, i64 %64
  %69 = getelementptr i8, ptr %68, i64 -16
  %res.i457 = load <4 x double>, ptr %69, align 8
  %res.i458 = shufflevector <4 x double> %res.i457, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i459 = shufflevector <4 x double> %res.i457, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %70 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i455, <2 x double> %res.i458, <2 x double> %.unbox)
  %71 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i456, <2 x double> %res.i459, <2 x double> %70)
  %72 = fneg <2 x double> %res.i456
  %73 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i455, <2 x double> %res.i459, <2 x double> %.unbox10)
  %74 = call <2 x double> @llvm.fma.v2f64(<2 x double> %72, <2 x double> %res.i458, <2 x double> %73)
  br label %L278

guard_pass308:                                    ; preds = %L278
  %75 = load ptr, ptr %"x::Array", align 8
  %76 = shl i64 %value_phi, 4
  %77 = getelementptr i8, ptr %75, i64 %76
  %78 = getelementptr i8, ptr %77, i64 16
  %res.i460 = load <4 x double>, ptr %78, align 8
  %res.i461 = shufflevector <4 x double> %res.i460, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i462 = shufflevector <4 x double> %res.i460, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %79 = load ptr, ptr %"y::Array", align 8
  %80 = getelementptr i8, ptr %79, i64 %76
  %81 = getelementptr i8, ptr %80, i64 16
  %res.i463 = load <4 x double>, ptr %81, align 8
  %res.i464 = shufflevector <4 x double> %res.i463, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i465 = shufflevector <4 x double> %res.i463, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %82 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i461, <2 x double> %res.i464, <2 x double> %"[2]_ptr.unbox")
  %83 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i462, <2 x double> %res.i465, <2 x double> %82)
  %84 = fneg <2 x double> %res.i462
  %85 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i461, <2 x double> %res.i465, <2 x double> %"[2]_ptr12.unbox")
  %86 = call <2 x double> @llvm.fma.v2f64(<2 x double> %84, <2 x double> %res.i464, <2 x double> %85)
  br label %L323

guard_pass328:                                    ; preds = %L323
  %87 = load ptr, ptr %"x::Array", align 8
  %88 = shl i64 %value_phi, 4
  %89 = getelementptr i8, ptr %87, i64 %88
  %90 = getelementptr i8, ptr %89, i64 48
  %res.i466 = load <4 x double>, ptr %90, align 8
  %res.i467 = shufflevector <4 x double> %res.i466, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i468 = shufflevector <4 x double> %res.i466, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %91 = load ptr, ptr %"y::Array", align 8
  %92 = getelementptr i8, ptr %91, i64 %88
  %93 = getelementptr i8, ptr %92, i64 48
  %res.i469 = load <4 x double>, ptr %93, align 8
  %res.i470 = shufflevector <4 x double> %res.i469, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i471 = shufflevector <4 x double> %res.i469, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %94 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i467, <2 x double> %res.i470, <2 x double> %"[3]_ptr.unbox")
  %95 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i468, <2 x double> %res.i471, <2 x double> %94)
  %96 = fneg <2 x double> %res.i468
  %97 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i467, <2 x double> %res.i471, <2 x double> %"[3]_ptr17.unbox")
  %98 = call <2 x double> @llvm.fma.v2f64(<2 x double> %96, <2 x double> %res.i470, <2 x double> %97)
  br label %pass
}
