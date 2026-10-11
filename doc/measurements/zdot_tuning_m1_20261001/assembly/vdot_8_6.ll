; Function Signature: vdot(Base.Val{8}, Base.Val{6}, InnerBLAS.UnitStride, InnerBLAS.ConjTrans, Array{Base.Complex{Float64}, 1}, Array{Base.Complex{Float64}, 1}, Int64)
define void @julia_vdot_4161(ptr noalias nocapture noundef nonnull sret([2 x double]) align 8 dereferenceable(16) %sret_return, ptr noundef nonnull align 8 dereferenceable(24) %"x::Array", ptr noundef nonnull align 8 dereferenceable(24) %"y::Array", i64 signext %"n::Int64") #0 {
guard_exit259:
  br label %L27

L27:                                              ; preds = %guard_exit264, %guard_exit259
  %.unbox = phi <8 x double> [ zeroinitializer, %guard_exit259 ], [ %47, %guard_exit264 ]
  %"[2]_ptr.unbox" = phi <8 x double> [ zeroinitializer, %guard_exit259 ], [ %54, %guard_exit264 ]
  %"[3]_ptr.unbox" = phi <8 x double> [ zeroinitializer, %guard_exit259 ], [ %61, %guard_exit264 ]
  %"[4]_ptr.unbox" = phi <8 x double> [ zeroinitializer, %guard_exit259 ], [ %68, %guard_exit264 ]
  %"[5]_ptr.unbox" = phi <8 x double> [ zeroinitializer, %guard_exit259 ], [ %75, %guard_exit264 ]
  %"[6]_ptr.unbox" = phi <8 x double> [ zeroinitializer, %guard_exit259 ], [ %82, %guard_exit264 ]
  %.unbox14 = phi <8 x double> [ zeroinitializer, %guard_exit259 ], [ %50, %guard_exit264 ]
  %"[2]_ptr16.unbox" = phi <8 x double> [ zeroinitializer, %guard_exit259 ], [ %57, %guard_exit264 ]
  %"[3]_ptr21.unbox" = phi <8 x double> [ zeroinitializer, %guard_exit259 ], [ %64, %guard_exit264 ]
  %"[4]_ptr26.unbox" = phi <8 x double> [ zeroinitializer, %guard_exit259 ], [ %71, %guard_exit264 ]
  %"[5]_ptr31.unbox" = phi <8 x double> [ zeroinitializer, %guard_exit259 ], [ %78, %guard_exit264 ]
  %"[6]_ptr36.unbox" = phi <8 x double> [ zeroinitializer, %guard_exit259 ], [ %85, %guard_exit264 ]
  %value_phi = phi i64 [ 1, %guard_exit259 ], [ %86, %guard_exit264 ]
  %0 = add i64 %value_phi, 47
  %.not.not = icmp sgt i64 %0, %"n::Int64"
  br i1 %.not.not, label %L346, label %guard_exit264

L346:                                             ; preds = %L27
  %1 = add i64 %value_phi, 7
  %.not700 = icmp sgt i64 %1, %"n::Int64"
  br i1 %.not700, label %L388, label %guard_pass398

L388:                                             ; preds = %guard_pass398, %L346
  %.sroa.0612.0 = phi <8 x double> [ %98, %guard_pass398 ], [ %.unbox14, %L346 ]
  %.sroa.0615.0 = phi <8 x double> [ %95, %guard_pass398 ], [ %.unbox, %L346 ]
  %2 = add i64 %value_phi, 15
  %.not701 = icmp sgt i64 %2, %"n::Int64"
  br i1 %.not701, label %L433, label %guard_pass418

L433:                                             ; preds = %guard_pass418, %L388
  %.sroa.0606.0 = phi <8 x double> [ %110, %guard_pass418 ], [ %"[2]_ptr16.unbox", %L388 ]
  %.sroa.0609.0 = phi <8 x double> [ %107, %guard_pass418 ], [ %"[2]_ptr.unbox", %L388 ]
  %3 = add i64 %value_phi, 23
  %.not702 = icmp sgt i64 %3, %"n::Int64"
  br i1 %.not702, label %L478, label %guard_pass438

L478:                                             ; preds = %guard_pass438, %L433
  %.sroa.0600.0 = phi <8 x double> [ %122, %guard_pass438 ], [ %"[3]_ptr21.unbox", %L433 ]
  %.sroa.0603.0 = phi <8 x double> [ %119, %guard_pass438 ], [ %"[3]_ptr.unbox", %L433 ]
  %4 = add i64 %value_phi, 31
  %.not703 = icmp sgt i64 %4, %"n::Int64"
  br i1 %.not703, label %L523, label %guard_pass458

L523:                                             ; preds = %guard_pass458, %L478
  %.sroa.0594.0 = phi <8 x double> [ %134, %guard_pass458 ], [ %"[4]_ptr26.unbox", %L478 ]
  %.sroa.0597.0 = phi <8 x double> [ %131, %guard_pass458 ], [ %"[4]_ptr.unbox", %L478 ]
  %5 = add i64 %value_phi, 39
  %.not704 = icmp sgt i64 %5, %"n::Int64"
  br i1 %.not704, label %pass, label %guard_pass478

L760:                                             ; preds = %L760.lr.ph, %L760
  %value_phi95710 = phi i64 [ %38, %L760.lr.ph ], [ %13, %L760 ]
  %value_phi92709 = phi double [ 0.000000e+00, %L760.lr.ph ], [ %12, %L760 ]
  %value_phi91708 = phi double [ 0.000000e+00, %L760.lr.ph ], [ %10, %L760 ]
  %memoryref_offset = shl i64 %value_phi95710, 4
  %6 = getelementptr i8, ptr %memoryref_data, i64 %memoryref_offset
  %memoryref_data97 = getelementptr i8, ptr %6, i64 -16
  %.sroa.0579.0.copyload = load double, ptr %memoryref_data97, align 8
  %.sroa.5580.0.memoryref_data97.sroa_idx = getelementptr i8, ptr %6, i64 -8
  %.sroa.5580.0.copyload = load double, ptr %.sroa.5580.0.memoryref_data97.sroa_idx, align 8
  %7 = fneg double %.sroa.5580.0.copyload
  %8 = getelementptr i8, ptr %memoryref_data100, i64 %memoryref_offset
  %memoryref_data108 = getelementptr i8, ptr %8, i64 -16
  %.sroa.0.0.copyload = load double, ptr %memoryref_data108, align 8
  %.sroa.5.0.memoryref_data108.sroa_idx = getelementptr i8, ptr %8, i64 -8
  %.sroa.5.0.copyload = load double, ptr %.sroa.5.0.memoryref_data108.sroa_idx, align 8
  %9 = call double @llvm.fma.f64(double %.sroa.0579.0.copyload, double %.sroa.0.0.copyload, double %value_phi91708)
  %10 = call double @llvm.fma.f64(double %.sroa.5580.0.copyload, double %.sroa.5.0.copyload, double %9)
  %11 = call double @llvm.fma.f64(double %.sroa.0579.0.copyload, double %.sroa.5.0.copyload, double %value_phi92709)
  %12 = call double @llvm.fma.f64(double %7, double %.sroa.0.0.copyload, double %11)
  %13 = add i64 %value_phi95710, 1
  %.not706 = icmp sgt i64 %13, %"n::Int64"
  br i1 %.not706, label %L762, label %L760

L762:                                             ; preds = %pass, %L760
  %value_phi91.lcssa = phi double [ 0.000000e+00, %pass ], [ %10, %L760 ]
  %value_phi92.lcssa = phi double [ 0.000000e+00, %pass ], [ %12, %L760 ]
  %14 = fadd <8 x double> %.sroa.0612.0, %.sroa.0606.0
  %15 = fadd <8 x double> %14, %.sroa.0600.0
  %16 = fadd <8 x double> %.sroa.0594.0, %.sroa.0588.0
  %17 = fadd <8 x double> %16, %"[6]_ptr36.unbox"
  %18 = fadd <8 x double> %15, %17
  %res.i694 = shufflevector <8 x double> %18, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i695 = shufflevector <8 x double> %18, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %19 = fadd <4 x double> %res.i694, %res.i695
  %res.i696 = shufflevector <4 x double> %19, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i697 = shufflevector <4 x double> %19, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %20 = fadd <2 x double> %res.i696, %res.i697
  %res.i698 = shufflevector <2 x double> %20, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i699 = shufflevector <2 x double> %20, <2 x double> poison, <1 x i32> <i32 1>
  %21 = fadd <1 x double> %res.i698, %res.i699
  %22 = extractelement <1 x double> %21, i64 0
  %23 = fadd <8 x double> %.sroa.0615.0, %.sroa.0609.0
  %24 = fadd <8 x double> %23, %.sroa.0603.0
  %25 = fadd <8 x double> %.sroa.0597.0, %.sroa.0591.0
  %26 = fadd <8 x double> %25, %"[6]_ptr.unbox"
  %27 = fadd <8 x double> %24, %26
  %res.i688 = shufflevector <8 x double> %27, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i689 = shufflevector <8 x double> %27, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %28 = fadd <4 x double> %res.i688, %res.i689
  %res.i690 = shufflevector <4 x double> %28, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i691 = shufflevector <4 x double> %28, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %29 = fadd <2 x double> %res.i690, %res.i691
  %res.i692 = shufflevector <2 x double> %29, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i693 = shufflevector <2 x double> %29, <2 x double> poison, <1 x i32> <i32 1>
  %30 = fadd <1 x double> %res.i692, %res.i693
  %31 = extractelement <1 x double> %30, i64 0
  %32 = fadd double %31, %value_phi91.lcssa
  %33 = fadd double %22, %value_phi92.lcssa
  store double %32, ptr %sret_return, align 8
  %"new::Complex.sroa.2.0.sret_return.sroa_idx" = getelementptr inbounds i8, ptr %sret_return, i64 8
  store double %33, ptr %"new::Complex.sroa.2.0.sret_return.sroa_idx", align 8
  ret void

pass:                                             ; preds = %guard_pass478, %L523
  %.sroa.0588.0 = phi <8 x double> [ %146, %guard_pass478 ], [ %"[5]_ptr31.unbox", %L523 ]
  %.sroa.0591.0 = phi <8 x double> [ %143, %guard_pass478 ], [ %"[5]_ptr.unbox", %L523 ]
  %34 = add nsw i64 %"n::Int64", 1
  %35 = sub i64 %34, %value_phi
  %36 = sdiv i64 %35, 8
  %37 = shl nsw i64 %36, 3
  %38 = add i64 %37, %value_phi
  %.not706707 = icmp sgt i64 %38, %"n::Int64"
  br i1 %.not706707, label %L762, label %L760.lr.ph

L760.lr.ph:                                       ; preds = %pass
  %memoryref_data = load ptr, ptr %"x::Array", align 8
  %memoryref_data100 = load ptr, ptr %"y::Array", align 8
  br label %L760

guard_exit264:                                    ; preds = %L27
  %39 = load ptr, ptr %"x::Array", align 8
  %40 = shl i64 %value_phi, 4
  %41 = getelementptr i8, ptr %39, i64 %40
  %42 = getelementptr i8, ptr %41, i64 -16
  %res.i = load <16 x double>, ptr %42, align 8
  %res.i617 = shufflevector <16 x double> %res.i, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i618 = shufflevector <16 x double> %res.i, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %43 = load ptr, ptr %"y::Array", align 8
  %44 = getelementptr i8, ptr %43, i64 %40
  %45 = getelementptr i8, ptr %44, i64 -16
  %res.i619 = load <16 x double>, ptr %45, align 8
  %res.i620 = shufflevector <16 x double> %res.i619, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i621 = shufflevector <16 x double> %res.i619, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %46 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i617, <8 x double> %res.i620, <8 x double> %.unbox)
  %47 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i618, <8 x double> %res.i621, <8 x double> %46)
  %48 = fneg <8 x double> %res.i618
  %49 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i617, <8 x double> %res.i621, <8 x double> %.unbox14)
  %50 = call <8 x double> @llvm.fma.v8f64(<8 x double> %48, <8 x double> %res.i620, <8 x double> %49)
  %51 = getelementptr i8, ptr %41, i64 112
  %res.i622 = load <16 x double>, ptr %51, align 8
  %res.i623 = shufflevector <16 x double> %res.i622, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i624 = shufflevector <16 x double> %res.i622, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %52 = getelementptr i8, ptr %44, i64 112
  %res.i625 = load <16 x double>, ptr %52, align 8
  %res.i626 = shufflevector <16 x double> %res.i625, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i627 = shufflevector <16 x double> %res.i625, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %53 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i623, <8 x double> %res.i626, <8 x double> %"[2]_ptr.unbox")
  %54 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i624, <8 x double> %res.i627, <8 x double> %53)
  %55 = fneg <8 x double> %res.i624
  %56 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i623, <8 x double> %res.i627, <8 x double> %"[2]_ptr16.unbox")
  %57 = call <8 x double> @llvm.fma.v8f64(<8 x double> %55, <8 x double> %res.i626, <8 x double> %56)
  %58 = getelementptr i8, ptr %41, i64 240
  %res.i628 = load <16 x double>, ptr %58, align 8
  %res.i629 = shufflevector <16 x double> %res.i628, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i630 = shufflevector <16 x double> %res.i628, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %59 = getelementptr i8, ptr %44, i64 240
  %res.i631 = load <16 x double>, ptr %59, align 8
  %res.i632 = shufflevector <16 x double> %res.i631, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i633 = shufflevector <16 x double> %res.i631, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %60 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i629, <8 x double> %res.i632, <8 x double> %"[3]_ptr.unbox")
  %61 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i630, <8 x double> %res.i633, <8 x double> %60)
  %62 = fneg <8 x double> %res.i630
  %63 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i629, <8 x double> %res.i633, <8 x double> %"[3]_ptr21.unbox")
  %64 = call <8 x double> @llvm.fma.v8f64(<8 x double> %62, <8 x double> %res.i632, <8 x double> %63)
  %65 = getelementptr i8, ptr %41, i64 368
  %res.i634 = load <16 x double>, ptr %65, align 8
  %res.i635 = shufflevector <16 x double> %res.i634, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i636 = shufflevector <16 x double> %res.i634, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %66 = getelementptr i8, ptr %44, i64 368
  %res.i637 = load <16 x double>, ptr %66, align 8
  %res.i638 = shufflevector <16 x double> %res.i637, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i639 = shufflevector <16 x double> %res.i637, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %67 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i635, <8 x double> %res.i638, <8 x double> %"[4]_ptr.unbox")
  %68 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i636, <8 x double> %res.i639, <8 x double> %67)
  %69 = fneg <8 x double> %res.i636
  %70 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i635, <8 x double> %res.i639, <8 x double> %"[4]_ptr26.unbox")
  %71 = call <8 x double> @llvm.fma.v8f64(<8 x double> %69, <8 x double> %res.i638, <8 x double> %70)
  %72 = getelementptr i8, ptr %41, i64 496
  %res.i640 = load <16 x double>, ptr %72, align 8
  %res.i641 = shufflevector <16 x double> %res.i640, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i642 = shufflevector <16 x double> %res.i640, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %73 = getelementptr i8, ptr %44, i64 496
  %res.i643 = load <16 x double>, ptr %73, align 8
  %res.i644 = shufflevector <16 x double> %res.i643, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i645 = shufflevector <16 x double> %res.i643, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %74 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i641, <8 x double> %res.i644, <8 x double> %"[5]_ptr.unbox")
  %75 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i642, <8 x double> %res.i645, <8 x double> %74)
  %76 = fneg <8 x double> %res.i642
  %77 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i641, <8 x double> %res.i645, <8 x double> %"[5]_ptr31.unbox")
  %78 = call <8 x double> @llvm.fma.v8f64(<8 x double> %76, <8 x double> %res.i644, <8 x double> %77)
  %79 = getelementptr i8, ptr %41, i64 624
  %res.i646 = load <16 x double>, ptr %79, align 8
  %res.i647 = shufflevector <16 x double> %res.i646, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i648 = shufflevector <16 x double> %res.i646, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %80 = getelementptr i8, ptr %44, i64 624
  %res.i649 = load <16 x double>, ptr %80, align 8
  %res.i650 = shufflevector <16 x double> %res.i649, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i651 = shufflevector <16 x double> %res.i649, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %81 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i647, <8 x double> %res.i650, <8 x double> %"[6]_ptr.unbox")
  %82 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i648, <8 x double> %res.i651, <8 x double> %81)
  %83 = fneg <8 x double> %res.i648
  %84 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i647, <8 x double> %res.i651, <8 x double> %"[6]_ptr36.unbox")
  %85 = call <8 x double> @llvm.fma.v8f64(<8 x double> %83, <8 x double> %res.i650, <8 x double> %84)
  %86 = add i64 %value_phi, 48
  br label %L27

guard_pass398:                                    ; preds = %L346
  %87 = load ptr, ptr %"x::Array", align 8
  %88 = shl i64 %value_phi, 4
  %89 = getelementptr i8, ptr %87, i64 %88
  %90 = getelementptr i8, ptr %89, i64 -16
  %res.i652 = load <16 x double>, ptr %90, align 8
  %res.i653 = shufflevector <16 x double> %res.i652, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i654 = shufflevector <16 x double> %res.i652, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %91 = load ptr, ptr %"y::Array", align 8
  %92 = getelementptr i8, ptr %91, i64 %88
  %93 = getelementptr i8, ptr %92, i64 -16
  %res.i655 = load <16 x double>, ptr %93, align 8
  %res.i656 = shufflevector <16 x double> %res.i655, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i657 = shufflevector <16 x double> %res.i655, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %94 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i653, <8 x double> %res.i656, <8 x double> %.unbox)
  %95 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i654, <8 x double> %res.i657, <8 x double> %94)
  %96 = fneg <8 x double> %res.i654
  %97 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i653, <8 x double> %res.i657, <8 x double> %.unbox14)
  %98 = call <8 x double> @llvm.fma.v8f64(<8 x double> %96, <8 x double> %res.i656, <8 x double> %97)
  br label %L388

guard_pass418:                                    ; preds = %L388
  %99 = load ptr, ptr %"x::Array", align 8
  %100 = shl i64 %value_phi, 4
  %101 = getelementptr i8, ptr %99, i64 %100
  %102 = getelementptr i8, ptr %101, i64 112
  %res.i658 = load <16 x double>, ptr %102, align 8
  %res.i659 = shufflevector <16 x double> %res.i658, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i660 = shufflevector <16 x double> %res.i658, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %103 = load ptr, ptr %"y::Array", align 8
  %104 = getelementptr i8, ptr %103, i64 %100
  %105 = getelementptr i8, ptr %104, i64 112
  %res.i661 = load <16 x double>, ptr %105, align 8
  %res.i662 = shufflevector <16 x double> %res.i661, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i663 = shufflevector <16 x double> %res.i661, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %106 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i659, <8 x double> %res.i662, <8 x double> %"[2]_ptr.unbox")
  %107 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i660, <8 x double> %res.i663, <8 x double> %106)
  %108 = fneg <8 x double> %res.i660
  %109 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i659, <8 x double> %res.i663, <8 x double> %"[2]_ptr16.unbox")
  %110 = call <8 x double> @llvm.fma.v8f64(<8 x double> %108, <8 x double> %res.i662, <8 x double> %109)
  br label %L433

guard_pass438:                                    ; preds = %L433
  %111 = load ptr, ptr %"x::Array", align 8
  %112 = shl i64 %value_phi, 4
  %113 = getelementptr i8, ptr %111, i64 %112
  %114 = getelementptr i8, ptr %113, i64 240
  %res.i664 = load <16 x double>, ptr %114, align 8
  %res.i665 = shufflevector <16 x double> %res.i664, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i666 = shufflevector <16 x double> %res.i664, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %115 = load ptr, ptr %"y::Array", align 8
  %116 = getelementptr i8, ptr %115, i64 %112
  %117 = getelementptr i8, ptr %116, i64 240
  %res.i667 = load <16 x double>, ptr %117, align 8
  %res.i668 = shufflevector <16 x double> %res.i667, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i669 = shufflevector <16 x double> %res.i667, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %118 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i665, <8 x double> %res.i668, <8 x double> %"[3]_ptr.unbox")
  %119 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i666, <8 x double> %res.i669, <8 x double> %118)
  %120 = fneg <8 x double> %res.i666
  %121 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i665, <8 x double> %res.i669, <8 x double> %"[3]_ptr21.unbox")
  %122 = call <8 x double> @llvm.fma.v8f64(<8 x double> %120, <8 x double> %res.i668, <8 x double> %121)
  br label %L478

guard_pass458:                                    ; preds = %L478
  %123 = load ptr, ptr %"x::Array", align 8
  %124 = shl i64 %value_phi, 4
  %125 = getelementptr i8, ptr %123, i64 %124
  %126 = getelementptr i8, ptr %125, i64 368
  %res.i670 = load <16 x double>, ptr %126, align 8
  %res.i671 = shufflevector <16 x double> %res.i670, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i672 = shufflevector <16 x double> %res.i670, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %127 = load ptr, ptr %"y::Array", align 8
  %128 = getelementptr i8, ptr %127, i64 %124
  %129 = getelementptr i8, ptr %128, i64 368
  %res.i673 = load <16 x double>, ptr %129, align 8
  %res.i674 = shufflevector <16 x double> %res.i673, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i675 = shufflevector <16 x double> %res.i673, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %130 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i671, <8 x double> %res.i674, <8 x double> %"[4]_ptr.unbox")
  %131 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i672, <8 x double> %res.i675, <8 x double> %130)
  %132 = fneg <8 x double> %res.i672
  %133 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i671, <8 x double> %res.i675, <8 x double> %"[4]_ptr26.unbox")
  %134 = call <8 x double> @llvm.fma.v8f64(<8 x double> %132, <8 x double> %res.i674, <8 x double> %133)
  br label %L523

guard_pass478:                                    ; preds = %L523
  %135 = load ptr, ptr %"x::Array", align 8
  %136 = shl i64 %value_phi, 4
  %137 = getelementptr i8, ptr %135, i64 %136
  %138 = getelementptr i8, ptr %137, i64 496
  %res.i676 = load <16 x double>, ptr %138, align 8
  %res.i677 = shufflevector <16 x double> %res.i676, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i678 = shufflevector <16 x double> %res.i676, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %139 = load ptr, ptr %"y::Array", align 8
  %140 = getelementptr i8, ptr %139, i64 %136
  %141 = getelementptr i8, ptr %140, i64 496
  %res.i679 = load <16 x double>, ptr %141, align 8
  %res.i680 = shufflevector <16 x double> %res.i679, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i681 = shufflevector <16 x double> %res.i679, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %142 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i677, <8 x double> %res.i680, <8 x double> %"[5]_ptr.unbox")
  %143 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i678, <8 x double> %res.i681, <8 x double> %142)
  %144 = fneg <8 x double> %res.i678
  %145 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i677, <8 x double> %res.i681, <8 x double> %"[5]_ptr31.unbox")
  %146 = call <8 x double> @llvm.fma.v8f64(<8 x double> %144, <8 x double> %res.i680, <8 x double> %145)
  br label %pass
}
