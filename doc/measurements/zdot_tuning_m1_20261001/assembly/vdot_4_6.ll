; Function Signature: vdot(Base.Val{4}, Base.Val{6}, InnerBLAS.UnitStride, InnerBLAS.ConjTrans, Array{Base.Complex{Float64}, 1}, Array{Base.Complex{Float64}, 1}, Int64)
define void @julia_vdot_4779(ptr noalias nocapture noundef nonnull sret([2 x double]) align 8 dereferenceable(16) %sret_return, ptr noundef nonnull align 8 dereferenceable(24) %"x::Array", ptr noundef nonnull align 8 dereferenceable(24) %"y::Array", i64 signext %"n::Int64") #0 {
guard_exit259:
  br label %L27

L27:                                              ; preds = %guard_exit264, %guard_exit259
  %.unbox = phi <4 x double> [ zeroinitializer, %guard_exit259 ], [ %45, %guard_exit264 ]
  %"[2]_ptr.unbox" = phi <4 x double> [ zeroinitializer, %guard_exit259 ], [ %52, %guard_exit264 ]
  %"[3]_ptr.unbox" = phi <4 x double> [ zeroinitializer, %guard_exit259 ], [ %59, %guard_exit264 ]
  %"[4]_ptr.unbox" = phi <4 x double> [ zeroinitializer, %guard_exit259 ], [ %66, %guard_exit264 ]
  %"[5]_ptr.unbox" = phi <4 x double> [ zeroinitializer, %guard_exit259 ], [ %73, %guard_exit264 ]
  %"[6]_ptr.unbox" = phi <4 x double> [ zeroinitializer, %guard_exit259 ], [ %80, %guard_exit264 ]
  %.unbox14 = phi <4 x double> [ zeroinitializer, %guard_exit259 ], [ %48, %guard_exit264 ]
  %"[2]_ptr16.unbox" = phi <4 x double> [ zeroinitializer, %guard_exit259 ], [ %55, %guard_exit264 ]
  %"[3]_ptr21.unbox" = phi <4 x double> [ zeroinitializer, %guard_exit259 ], [ %62, %guard_exit264 ]
  %"[4]_ptr26.unbox" = phi <4 x double> [ zeroinitializer, %guard_exit259 ], [ %69, %guard_exit264 ]
  %"[5]_ptr31.unbox" = phi <4 x double> [ zeroinitializer, %guard_exit259 ], [ %76, %guard_exit264 ]
  %"[6]_ptr36.unbox" = phi <4 x double> [ zeroinitializer, %guard_exit259 ], [ %83, %guard_exit264 ]
  %value_phi = phi i64 [ 1, %guard_exit259 ], [ %84, %guard_exit264 ]
  %0 = add i64 %value_phi, 23
  %.not.not = icmp sgt i64 %0, %"n::Int64"
  br i1 %.not.not, label %L346, label %guard_exit264

L346:                                             ; preds = %L27
  %1 = add i64 %value_phi, 3
  %.not696 = icmp sgt i64 %1, %"n::Int64"
  br i1 %.not696, label %L388, label %guard_pass398

L388:                                             ; preds = %guard_pass398, %L346
  %.sroa.0612.0 = phi <4 x double> [ %96, %guard_pass398 ], [ %.unbox14, %L346 ]
  %.sroa.0615.0 = phi <4 x double> [ %93, %guard_pass398 ], [ %.unbox, %L346 ]
  %2 = add i64 %value_phi, 7
  %.not697 = icmp sgt i64 %2, %"n::Int64"
  br i1 %.not697, label %L433, label %guard_pass418

L433:                                             ; preds = %guard_pass418, %L388
  %.sroa.0606.0 = phi <4 x double> [ %108, %guard_pass418 ], [ %"[2]_ptr16.unbox", %L388 ]
  %.sroa.0609.0 = phi <4 x double> [ %105, %guard_pass418 ], [ %"[2]_ptr.unbox", %L388 ]
  %3 = add i64 %value_phi, 11
  %.not698 = icmp sgt i64 %3, %"n::Int64"
  br i1 %.not698, label %L478, label %guard_pass438

L478:                                             ; preds = %guard_pass438, %L433
  %.sroa.0600.0 = phi <4 x double> [ %120, %guard_pass438 ], [ %"[3]_ptr21.unbox", %L433 ]
  %.sroa.0603.0 = phi <4 x double> [ %117, %guard_pass438 ], [ %"[3]_ptr.unbox", %L433 ]
  %4 = add i64 %value_phi, 15
  %.not699 = icmp sgt i64 %4, %"n::Int64"
  br i1 %.not699, label %L523, label %guard_pass458

L523:                                             ; preds = %guard_pass458, %L478
  %.sroa.0594.0 = phi <4 x double> [ %132, %guard_pass458 ], [ %"[4]_ptr26.unbox", %L478 ]
  %.sroa.0597.0 = phi <4 x double> [ %129, %guard_pass458 ], [ %"[4]_ptr.unbox", %L478 ]
  %5 = add i64 %value_phi, 19
  %.not700 = icmp sgt i64 %5, %"n::Int64"
  br i1 %.not700, label %pass, label %guard_pass478

L752:                                             ; preds = %L752.lr.ph, %L752
  %value_phi95706 = phi i64 [ %36, %L752.lr.ph ], [ %13, %L752 ]
  %value_phi92705 = phi double [ 0.000000e+00, %L752.lr.ph ], [ %12, %L752 ]
  %value_phi91704 = phi double [ 0.000000e+00, %L752.lr.ph ], [ %10, %L752 ]
  %memoryref_offset = shl i64 %value_phi95706, 4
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
  %9 = call double @llvm.fma.f64(double %.sroa.0579.0.copyload, double %.sroa.0.0.copyload, double %value_phi91704)
  %10 = call double @llvm.fma.f64(double %.sroa.5580.0.copyload, double %.sroa.5.0.copyload, double %9)
  %11 = call double @llvm.fma.f64(double %.sroa.0579.0.copyload, double %.sroa.5.0.copyload, double %value_phi92705)
  %12 = call double @llvm.fma.f64(double %7, double %.sroa.0.0.copyload, double %11)
  %13 = add i64 %value_phi95706, 1
  %.not702 = icmp sgt i64 %13, %"n::Int64"
  br i1 %.not702, label %L754, label %L752

L754:                                             ; preds = %pass, %L752
  %value_phi91.lcssa = phi double [ 0.000000e+00, %pass ], [ %10, %L752 ]
  %value_phi92.lcssa = phi double [ 0.000000e+00, %pass ], [ %12, %L752 ]
  %14 = fadd <4 x double> %.sroa.0612.0, %.sroa.0606.0
  %15 = fadd <4 x double> %14, %.sroa.0600.0
  %16 = fadd <4 x double> %.sroa.0594.0, %.sroa.0588.0
  %17 = fadd <4 x double> %16, %"[6]_ptr36.unbox"
  %18 = fadd <4 x double> %15, %17
  %res.i692 = shufflevector <4 x double> %18, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i693 = shufflevector <4 x double> %18, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %19 = fadd <2 x double> %res.i692, %res.i693
  %res.i694 = shufflevector <2 x double> %19, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i695 = shufflevector <2 x double> %19, <2 x double> poison, <1 x i32> <i32 1>
  %20 = fadd <1 x double> %res.i694, %res.i695
  %21 = extractelement <1 x double> %20, i64 0
  %22 = fadd <4 x double> %.sroa.0615.0, %.sroa.0609.0
  %23 = fadd <4 x double> %22, %.sroa.0603.0
  %24 = fadd <4 x double> %.sroa.0597.0, %.sroa.0591.0
  %25 = fadd <4 x double> %24, %"[6]_ptr.unbox"
  %26 = fadd <4 x double> %23, %25
  %res.i688 = shufflevector <4 x double> %26, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i689 = shufflevector <4 x double> %26, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %27 = fadd <2 x double> %res.i688, %res.i689
  %res.i690 = shufflevector <2 x double> %27, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i691 = shufflevector <2 x double> %27, <2 x double> poison, <1 x i32> <i32 1>
  %28 = fadd <1 x double> %res.i690, %res.i691
  %29 = extractelement <1 x double> %28, i64 0
  %30 = fadd double %29, %value_phi91.lcssa
  %31 = fadd double %21, %value_phi92.lcssa
  store double %30, ptr %sret_return, align 8
  %"new::Complex.sroa.2.0.sret_return.sroa_idx" = getelementptr inbounds i8, ptr %sret_return, i64 8
  store double %31, ptr %"new::Complex.sroa.2.0.sret_return.sroa_idx", align 8
  ret void

pass:                                             ; preds = %guard_pass478, %L523
  %.sroa.0588.0 = phi <4 x double> [ %144, %guard_pass478 ], [ %"[5]_ptr31.unbox", %L523 ]
  %.sroa.0591.0 = phi <4 x double> [ %141, %guard_pass478 ], [ %"[5]_ptr.unbox", %L523 ]
  %32 = add nsw i64 %"n::Int64", 1
  %33 = sub i64 %32, %value_phi
  %34 = sdiv i64 %33, 4
  %35 = shl nsw i64 %34, 2
  %36 = add i64 %35, %value_phi
  %.not702703 = icmp sgt i64 %36, %"n::Int64"
  br i1 %.not702703, label %L754, label %L752.lr.ph

L752.lr.ph:                                       ; preds = %pass
  %memoryref_data = load ptr, ptr %"x::Array", align 8
  %memoryref_data100 = load ptr, ptr %"y::Array", align 8
  br label %L752

guard_exit264:                                    ; preds = %L27
  %37 = load ptr, ptr %"x::Array", align 8
  %38 = shl i64 %value_phi, 4
  %39 = getelementptr i8, ptr %37, i64 %38
  %40 = getelementptr i8, ptr %39, i64 -16
  %res.i = load <8 x double>, ptr %40, align 8
  %res.i617 = shufflevector <8 x double> %res.i, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i618 = shufflevector <8 x double> %res.i, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %41 = load ptr, ptr %"y::Array", align 8
  %42 = getelementptr i8, ptr %41, i64 %38
  %43 = getelementptr i8, ptr %42, i64 -16
  %res.i619 = load <8 x double>, ptr %43, align 8
  %res.i620 = shufflevector <8 x double> %res.i619, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i621 = shufflevector <8 x double> %res.i619, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %44 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i617, <4 x double> %res.i620, <4 x double> %.unbox)
  %45 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i618, <4 x double> %res.i621, <4 x double> %44)
  %46 = fneg <4 x double> %res.i618
  %47 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i617, <4 x double> %res.i621, <4 x double> %.unbox14)
  %48 = call <4 x double> @llvm.fma.v4f64(<4 x double> %46, <4 x double> %res.i620, <4 x double> %47)
  %49 = getelementptr i8, ptr %39, i64 48
  %res.i622 = load <8 x double>, ptr %49, align 8
  %res.i623 = shufflevector <8 x double> %res.i622, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i624 = shufflevector <8 x double> %res.i622, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %50 = getelementptr i8, ptr %42, i64 48
  %res.i625 = load <8 x double>, ptr %50, align 8
  %res.i626 = shufflevector <8 x double> %res.i625, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i627 = shufflevector <8 x double> %res.i625, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %51 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i623, <4 x double> %res.i626, <4 x double> %"[2]_ptr.unbox")
  %52 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i624, <4 x double> %res.i627, <4 x double> %51)
  %53 = fneg <4 x double> %res.i624
  %54 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i623, <4 x double> %res.i627, <4 x double> %"[2]_ptr16.unbox")
  %55 = call <4 x double> @llvm.fma.v4f64(<4 x double> %53, <4 x double> %res.i626, <4 x double> %54)
  %56 = getelementptr i8, ptr %39, i64 112
  %res.i628 = load <8 x double>, ptr %56, align 8
  %res.i629 = shufflevector <8 x double> %res.i628, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i630 = shufflevector <8 x double> %res.i628, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %57 = getelementptr i8, ptr %42, i64 112
  %res.i631 = load <8 x double>, ptr %57, align 8
  %res.i632 = shufflevector <8 x double> %res.i631, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i633 = shufflevector <8 x double> %res.i631, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %58 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i629, <4 x double> %res.i632, <4 x double> %"[3]_ptr.unbox")
  %59 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i630, <4 x double> %res.i633, <4 x double> %58)
  %60 = fneg <4 x double> %res.i630
  %61 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i629, <4 x double> %res.i633, <4 x double> %"[3]_ptr21.unbox")
  %62 = call <4 x double> @llvm.fma.v4f64(<4 x double> %60, <4 x double> %res.i632, <4 x double> %61)
  %63 = getelementptr i8, ptr %39, i64 176
  %res.i634 = load <8 x double>, ptr %63, align 8
  %res.i635 = shufflevector <8 x double> %res.i634, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i636 = shufflevector <8 x double> %res.i634, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %64 = getelementptr i8, ptr %42, i64 176
  %res.i637 = load <8 x double>, ptr %64, align 8
  %res.i638 = shufflevector <8 x double> %res.i637, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i639 = shufflevector <8 x double> %res.i637, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %65 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i635, <4 x double> %res.i638, <4 x double> %"[4]_ptr.unbox")
  %66 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i636, <4 x double> %res.i639, <4 x double> %65)
  %67 = fneg <4 x double> %res.i636
  %68 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i635, <4 x double> %res.i639, <4 x double> %"[4]_ptr26.unbox")
  %69 = call <4 x double> @llvm.fma.v4f64(<4 x double> %67, <4 x double> %res.i638, <4 x double> %68)
  %70 = getelementptr i8, ptr %39, i64 240
  %res.i640 = load <8 x double>, ptr %70, align 8
  %res.i641 = shufflevector <8 x double> %res.i640, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i642 = shufflevector <8 x double> %res.i640, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %71 = getelementptr i8, ptr %42, i64 240
  %res.i643 = load <8 x double>, ptr %71, align 8
  %res.i644 = shufflevector <8 x double> %res.i643, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i645 = shufflevector <8 x double> %res.i643, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %72 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i641, <4 x double> %res.i644, <4 x double> %"[5]_ptr.unbox")
  %73 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i642, <4 x double> %res.i645, <4 x double> %72)
  %74 = fneg <4 x double> %res.i642
  %75 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i641, <4 x double> %res.i645, <4 x double> %"[5]_ptr31.unbox")
  %76 = call <4 x double> @llvm.fma.v4f64(<4 x double> %74, <4 x double> %res.i644, <4 x double> %75)
  %77 = getelementptr i8, ptr %39, i64 304
  %res.i646 = load <8 x double>, ptr %77, align 8
  %res.i647 = shufflevector <8 x double> %res.i646, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i648 = shufflevector <8 x double> %res.i646, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %78 = getelementptr i8, ptr %42, i64 304
  %res.i649 = load <8 x double>, ptr %78, align 8
  %res.i650 = shufflevector <8 x double> %res.i649, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i651 = shufflevector <8 x double> %res.i649, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %79 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i647, <4 x double> %res.i650, <4 x double> %"[6]_ptr.unbox")
  %80 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i648, <4 x double> %res.i651, <4 x double> %79)
  %81 = fneg <4 x double> %res.i648
  %82 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i647, <4 x double> %res.i651, <4 x double> %"[6]_ptr36.unbox")
  %83 = call <4 x double> @llvm.fma.v4f64(<4 x double> %81, <4 x double> %res.i650, <4 x double> %82)
  %84 = add i64 %value_phi, 24
  br label %L27

guard_pass398:                                    ; preds = %L346
  %85 = load ptr, ptr %"x::Array", align 8
  %86 = shl i64 %value_phi, 4
  %87 = getelementptr i8, ptr %85, i64 %86
  %88 = getelementptr i8, ptr %87, i64 -16
  %res.i652 = load <8 x double>, ptr %88, align 8
  %res.i653 = shufflevector <8 x double> %res.i652, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i654 = shufflevector <8 x double> %res.i652, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %89 = load ptr, ptr %"y::Array", align 8
  %90 = getelementptr i8, ptr %89, i64 %86
  %91 = getelementptr i8, ptr %90, i64 -16
  %res.i655 = load <8 x double>, ptr %91, align 8
  %res.i656 = shufflevector <8 x double> %res.i655, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i657 = shufflevector <8 x double> %res.i655, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %92 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i653, <4 x double> %res.i656, <4 x double> %.unbox)
  %93 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i654, <4 x double> %res.i657, <4 x double> %92)
  %94 = fneg <4 x double> %res.i654
  %95 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i653, <4 x double> %res.i657, <4 x double> %.unbox14)
  %96 = call <4 x double> @llvm.fma.v4f64(<4 x double> %94, <4 x double> %res.i656, <4 x double> %95)
  br label %L388

guard_pass418:                                    ; preds = %L388
  %97 = load ptr, ptr %"x::Array", align 8
  %98 = shl i64 %value_phi, 4
  %99 = getelementptr i8, ptr %97, i64 %98
  %100 = getelementptr i8, ptr %99, i64 48
  %res.i658 = load <8 x double>, ptr %100, align 8
  %res.i659 = shufflevector <8 x double> %res.i658, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i660 = shufflevector <8 x double> %res.i658, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %101 = load ptr, ptr %"y::Array", align 8
  %102 = getelementptr i8, ptr %101, i64 %98
  %103 = getelementptr i8, ptr %102, i64 48
  %res.i661 = load <8 x double>, ptr %103, align 8
  %res.i662 = shufflevector <8 x double> %res.i661, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i663 = shufflevector <8 x double> %res.i661, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %104 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i659, <4 x double> %res.i662, <4 x double> %"[2]_ptr.unbox")
  %105 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i660, <4 x double> %res.i663, <4 x double> %104)
  %106 = fneg <4 x double> %res.i660
  %107 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i659, <4 x double> %res.i663, <4 x double> %"[2]_ptr16.unbox")
  %108 = call <4 x double> @llvm.fma.v4f64(<4 x double> %106, <4 x double> %res.i662, <4 x double> %107)
  br label %L433

guard_pass438:                                    ; preds = %L433
  %109 = load ptr, ptr %"x::Array", align 8
  %110 = shl i64 %value_phi, 4
  %111 = getelementptr i8, ptr %109, i64 %110
  %112 = getelementptr i8, ptr %111, i64 112
  %res.i664 = load <8 x double>, ptr %112, align 8
  %res.i665 = shufflevector <8 x double> %res.i664, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i666 = shufflevector <8 x double> %res.i664, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %113 = load ptr, ptr %"y::Array", align 8
  %114 = getelementptr i8, ptr %113, i64 %110
  %115 = getelementptr i8, ptr %114, i64 112
  %res.i667 = load <8 x double>, ptr %115, align 8
  %res.i668 = shufflevector <8 x double> %res.i667, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i669 = shufflevector <8 x double> %res.i667, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %116 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i665, <4 x double> %res.i668, <4 x double> %"[3]_ptr.unbox")
  %117 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i666, <4 x double> %res.i669, <4 x double> %116)
  %118 = fneg <4 x double> %res.i666
  %119 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i665, <4 x double> %res.i669, <4 x double> %"[3]_ptr21.unbox")
  %120 = call <4 x double> @llvm.fma.v4f64(<4 x double> %118, <4 x double> %res.i668, <4 x double> %119)
  br label %L478

guard_pass458:                                    ; preds = %L478
  %121 = load ptr, ptr %"x::Array", align 8
  %122 = shl i64 %value_phi, 4
  %123 = getelementptr i8, ptr %121, i64 %122
  %124 = getelementptr i8, ptr %123, i64 176
  %res.i670 = load <8 x double>, ptr %124, align 8
  %res.i671 = shufflevector <8 x double> %res.i670, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i672 = shufflevector <8 x double> %res.i670, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %125 = load ptr, ptr %"y::Array", align 8
  %126 = getelementptr i8, ptr %125, i64 %122
  %127 = getelementptr i8, ptr %126, i64 176
  %res.i673 = load <8 x double>, ptr %127, align 8
  %res.i674 = shufflevector <8 x double> %res.i673, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i675 = shufflevector <8 x double> %res.i673, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %128 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i671, <4 x double> %res.i674, <4 x double> %"[4]_ptr.unbox")
  %129 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i672, <4 x double> %res.i675, <4 x double> %128)
  %130 = fneg <4 x double> %res.i672
  %131 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i671, <4 x double> %res.i675, <4 x double> %"[4]_ptr26.unbox")
  %132 = call <4 x double> @llvm.fma.v4f64(<4 x double> %130, <4 x double> %res.i674, <4 x double> %131)
  br label %L523

guard_pass478:                                    ; preds = %L523
  %133 = load ptr, ptr %"x::Array", align 8
  %134 = shl i64 %value_phi, 4
  %135 = getelementptr i8, ptr %133, i64 %134
  %136 = getelementptr i8, ptr %135, i64 240
  %res.i676 = load <8 x double>, ptr %136, align 8
  %res.i677 = shufflevector <8 x double> %res.i676, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i678 = shufflevector <8 x double> %res.i676, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %137 = load ptr, ptr %"y::Array", align 8
  %138 = getelementptr i8, ptr %137, i64 %134
  %139 = getelementptr i8, ptr %138, i64 240
  %res.i679 = load <8 x double>, ptr %139, align 8
  %res.i680 = shufflevector <8 x double> %res.i679, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i681 = shufflevector <8 x double> %res.i679, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %140 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i677, <4 x double> %res.i680, <4 x double> %"[5]_ptr.unbox")
  %141 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i678, <4 x double> %res.i681, <4 x double> %140)
  %142 = fneg <4 x double> %res.i678
  %143 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i677, <4 x double> %res.i681, <4 x double> %"[5]_ptr31.unbox")
  %144 = call <4 x double> @llvm.fma.v4f64(<4 x double> %142, <4 x double> %res.i680, <4 x double> %143)
  br label %pass
}
