; Function Signature: vdot(Base.Val{2}, Base.Val{6}, InnerBLAS.UnitStride, InnerBLAS.ConjTrans, Array{Base.Complex{Float64}, 1}, Array{Base.Complex{Float64}, 1}, Int64)
define void @julia_vdot_5669(ptr noalias nocapture noundef nonnull sret([2 x double]) align 8 dereferenceable(16) %sret_return, ptr noundef nonnull align 8 dereferenceable(24) %"x::Array", ptr noundef nonnull align 8 dereferenceable(24) %"y::Array", i64 signext %"n::Int64") #0 {
guard_exit259:
  br label %L27

L27:                                              ; preds = %guard_exit264, %guard_exit259
  %.unbox = phi <2 x double> [ zeroinitializer, %guard_exit259 ], [ %43, %guard_exit264 ]
  %"[2]_ptr.unbox" = phi <2 x double> [ zeroinitializer, %guard_exit259 ], [ %50, %guard_exit264 ]
  %"[3]_ptr.unbox" = phi <2 x double> [ zeroinitializer, %guard_exit259 ], [ %57, %guard_exit264 ]
  %"[4]_ptr.unbox" = phi <2 x double> [ zeroinitializer, %guard_exit259 ], [ %64, %guard_exit264 ]
  %"[5]_ptr.unbox" = phi <2 x double> [ zeroinitializer, %guard_exit259 ], [ %71, %guard_exit264 ]
  %"[6]_ptr.unbox" = phi <2 x double> [ zeroinitializer, %guard_exit259 ], [ %78, %guard_exit264 ]
  %.unbox14 = phi <2 x double> [ zeroinitializer, %guard_exit259 ], [ %46, %guard_exit264 ]
  %"[2]_ptr16.unbox" = phi <2 x double> [ zeroinitializer, %guard_exit259 ], [ %53, %guard_exit264 ]
  %"[3]_ptr21.unbox" = phi <2 x double> [ zeroinitializer, %guard_exit259 ], [ %60, %guard_exit264 ]
  %"[4]_ptr26.unbox" = phi <2 x double> [ zeroinitializer, %guard_exit259 ], [ %67, %guard_exit264 ]
  %"[5]_ptr31.unbox" = phi <2 x double> [ zeroinitializer, %guard_exit259 ], [ %74, %guard_exit264 ]
  %"[6]_ptr36.unbox" = phi <2 x double> [ zeroinitializer, %guard_exit259 ], [ %81, %guard_exit264 ]
  %value_phi = phi i64 [ 1, %guard_exit259 ], [ %82, %guard_exit264 ]
  %0 = add i64 %value_phi, 11
  %.not.not = icmp sgt i64 %0, %"n::Int64"
  br i1 %.not.not, label %L346, label %guard_exit264

L346:                                             ; preds = %L27
  %1 = add i64 %value_phi, 1
  %.not692 = icmp sgt i64 %1, %"n::Int64"
  br i1 %.not692, label %L388, label %guard_pass398

L388:                                             ; preds = %guard_pass398, %L346
  %.sroa.0612.0 = phi <2 x double> [ %94, %guard_pass398 ], [ %.unbox14, %L346 ]
  %.sroa.0615.0 = phi <2 x double> [ %91, %guard_pass398 ], [ %.unbox, %L346 ]
  %2 = add i64 %value_phi, 3
  %.not693 = icmp sgt i64 %2, %"n::Int64"
  br i1 %.not693, label %L433, label %guard_pass418

L433:                                             ; preds = %guard_pass418, %L388
  %.sroa.0606.0 = phi <2 x double> [ %106, %guard_pass418 ], [ %"[2]_ptr16.unbox", %L388 ]
  %.sroa.0609.0 = phi <2 x double> [ %103, %guard_pass418 ], [ %"[2]_ptr.unbox", %L388 ]
  %3 = add i64 %value_phi, 5
  %.not694 = icmp sgt i64 %3, %"n::Int64"
  br i1 %.not694, label %L478, label %guard_pass438

L478:                                             ; preds = %guard_pass438, %L433
  %.sroa.0600.0 = phi <2 x double> [ %118, %guard_pass438 ], [ %"[3]_ptr21.unbox", %L433 ]
  %.sroa.0603.0 = phi <2 x double> [ %115, %guard_pass438 ], [ %"[3]_ptr.unbox", %L433 ]
  %4 = add i64 %value_phi, 7
  %.not695 = icmp sgt i64 %4, %"n::Int64"
  br i1 %.not695, label %L523, label %guard_pass458

L523:                                             ; preds = %guard_pass458, %L478
  %.sroa.0594.0 = phi <2 x double> [ %130, %guard_pass458 ], [ %"[4]_ptr26.unbox", %L478 ]
  %.sroa.0597.0 = phi <2 x double> [ %127, %guard_pass458 ], [ %"[4]_ptr.unbox", %L478 ]
  %5 = add i64 %value_phi, 9
  %.not696 = icmp sgt i64 %5, %"n::Int64"
  br i1 %.not696, label %pass, label %guard_pass478

L744:                                             ; preds = %L744.lr.ph, %L744
  %value_phi95702 = phi i64 [ %34, %L744.lr.ph ], [ %13, %L744 ]
  %value_phi92701 = phi double [ 0.000000e+00, %L744.lr.ph ], [ %12, %L744 ]
  %value_phi91700 = phi double [ 0.000000e+00, %L744.lr.ph ], [ %10, %L744 ]
  %memoryref_offset = shl i64 %value_phi95702, 4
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
  %9 = call double @llvm.fma.f64(double %.sroa.0579.0.copyload, double %.sroa.0.0.copyload, double %value_phi91700)
  %10 = call double @llvm.fma.f64(double %.sroa.5580.0.copyload, double %.sroa.5.0.copyload, double %9)
  %11 = call double @llvm.fma.f64(double %.sroa.0579.0.copyload, double %.sroa.5.0.copyload, double %value_phi92701)
  %12 = call double @llvm.fma.f64(double %7, double %.sroa.0.0.copyload, double %11)
  %13 = add i64 %value_phi95702, 1
  %.not698 = icmp sgt i64 %13, %"n::Int64"
  br i1 %.not698, label %L746, label %L744

L746:                                             ; preds = %pass, %L744
  %value_phi91.lcssa = phi double [ 0.000000e+00, %pass ], [ %10, %L744 ]
  %value_phi92.lcssa = phi double [ 0.000000e+00, %pass ], [ %12, %L744 ]
  %14 = fadd <2 x double> %.sroa.0612.0, %.sroa.0606.0
  %15 = fadd <2 x double> %14, %.sroa.0600.0
  %16 = fadd <2 x double> %.sroa.0594.0, %.sroa.0588.0
  %17 = fadd <2 x double> %16, %"[6]_ptr36.unbox"
  %18 = fadd <2 x double> %15, %17
  %res.i690 = shufflevector <2 x double> %18, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i691 = shufflevector <2 x double> %18, <2 x double> poison, <1 x i32> <i32 1>
  %19 = fadd <1 x double> %res.i690, %res.i691
  %20 = extractelement <1 x double> %19, i64 0
  %21 = fadd <2 x double> %.sroa.0615.0, %.sroa.0609.0
  %22 = fadd <2 x double> %21, %.sroa.0603.0
  %23 = fadd <2 x double> %.sroa.0597.0, %.sroa.0591.0
  %24 = fadd <2 x double> %23, %"[6]_ptr.unbox"
  %25 = fadd <2 x double> %22, %24
  %res.i688 = shufflevector <2 x double> %25, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i689 = shufflevector <2 x double> %25, <2 x double> poison, <1 x i32> <i32 1>
  %26 = fadd <1 x double> %res.i688, %res.i689
  %27 = extractelement <1 x double> %26, i64 0
  %28 = fadd double %27, %value_phi91.lcssa
  %29 = fadd double %20, %value_phi92.lcssa
  store double %28, ptr %sret_return, align 8
  %"new::Complex.sroa.2.0.sret_return.sroa_idx" = getelementptr inbounds i8, ptr %sret_return, i64 8
  store double %29, ptr %"new::Complex.sroa.2.0.sret_return.sroa_idx", align 8
  ret void

pass:                                             ; preds = %guard_pass478, %L523
  %.sroa.0588.0 = phi <2 x double> [ %142, %guard_pass478 ], [ %"[5]_ptr31.unbox", %L523 ]
  %.sroa.0591.0 = phi <2 x double> [ %139, %guard_pass478 ], [ %"[5]_ptr.unbox", %L523 ]
  %30 = add nsw i64 %"n::Int64", 1
  %31 = sub i64 %30, %value_phi
  %32 = sdiv i64 %31, 2
  %33 = shl nsw i64 %32, 1
  %34 = add i64 %33, %value_phi
  %.not698699 = icmp sgt i64 %34, %"n::Int64"
  br i1 %.not698699, label %L746, label %L744.lr.ph

L744.lr.ph:                                       ; preds = %pass
  %memoryref_data = load ptr, ptr %"x::Array", align 8
  %memoryref_data100 = load ptr, ptr %"y::Array", align 8
  br label %L744

guard_exit264:                                    ; preds = %L27
  %35 = load ptr, ptr %"x::Array", align 8
  %36 = shl i64 %value_phi, 4
  %37 = getelementptr i8, ptr %35, i64 %36
  %38 = getelementptr i8, ptr %37, i64 -16
  %res.i = load <4 x double>, ptr %38, align 8
  %res.i617 = shufflevector <4 x double> %res.i, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i618 = shufflevector <4 x double> %res.i, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %39 = load ptr, ptr %"y::Array", align 8
  %40 = getelementptr i8, ptr %39, i64 %36
  %41 = getelementptr i8, ptr %40, i64 -16
  %res.i619 = load <4 x double>, ptr %41, align 8
  %res.i620 = shufflevector <4 x double> %res.i619, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i621 = shufflevector <4 x double> %res.i619, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %42 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i617, <2 x double> %res.i620, <2 x double> %.unbox)
  %43 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i618, <2 x double> %res.i621, <2 x double> %42)
  %44 = fneg <2 x double> %res.i618
  %45 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i617, <2 x double> %res.i621, <2 x double> %.unbox14)
  %46 = call <2 x double> @llvm.fma.v2f64(<2 x double> %44, <2 x double> %res.i620, <2 x double> %45)
  %47 = getelementptr i8, ptr %37, i64 16
  %res.i622 = load <4 x double>, ptr %47, align 8
  %res.i623 = shufflevector <4 x double> %res.i622, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i624 = shufflevector <4 x double> %res.i622, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %48 = getelementptr i8, ptr %40, i64 16
  %res.i625 = load <4 x double>, ptr %48, align 8
  %res.i626 = shufflevector <4 x double> %res.i625, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i627 = shufflevector <4 x double> %res.i625, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %49 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i623, <2 x double> %res.i626, <2 x double> %"[2]_ptr.unbox")
  %50 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i624, <2 x double> %res.i627, <2 x double> %49)
  %51 = fneg <2 x double> %res.i624
  %52 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i623, <2 x double> %res.i627, <2 x double> %"[2]_ptr16.unbox")
  %53 = call <2 x double> @llvm.fma.v2f64(<2 x double> %51, <2 x double> %res.i626, <2 x double> %52)
  %54 = getelementptr i8, ptr %37, i64 48
  %res.i628 = load <4 x double>, ptr %54, align 8
  %res.i629 = shufflevector <4 x double> %res.i628, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i630 = shufflevector <4 x double> %res.i628, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %55 = getelementptr i8, ptr %40, i64 48
  %res.i631 = load <4 x double>, ptr %55, align 8
  %res.i632 = shufflevector <4 x double> %res.i631, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i633 = shufflevector <4 x double> %res.i631, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %56 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i629, <2 x double> %res.i632, <2 x double> %"[3]_ptr.unbox")
  %57 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i630, <2 x double> %res.i633, <2 x double> %56)
  %58 = fneg <2 x double> %res.i630
  %59 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i629, <2 x double> %res.i633, <2 x double> %"[3]_ptr21.unbox")
  %60 = call <2 x double> @llvm.fma.v2f64(<2 x double> %58, <2 x double> %res.i632, <2 x double> %59)
  %61 = getelementptr i8, ptr %37, i64 80
  %res.i634 = load <4 x double>, ptr %61, align 8
  %res.i635 = shufflevector <4 x double> %res.i634, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i636 = shufflevector <4 x double> %res.i634, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %62 = getelementptr i8, ptr %40, i64 80
  %res.i637 = load <4 x double>, ptr %62, align 8
  %res.i638 = shufflevector <4 x double> %res.i637, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i639 = shufflevector <4 x double> %res.i637, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %63 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i635, <2 x double> %res.i638, <2 x double> %"[4]_ptr.unbox")
  %64 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i636, <2 x double> %res.i639, <2 x double> %63)
  %65 = fneg <2 x double> %res.i636
  %66 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i635, <2 x double> %res.i639, <2 x double> %"[4]_ptr26.unbox")
  %67 = call <2 x double> @llvm.fma.v2f64(<2 x double> %65, <2 x double> %res.i638, <2 x double> %66)
  %68 = getelementptr i8, ptr %37, i64 112
  %res.i640 = load <4 x double>, ptr %68, align 8
  %res.i641 = shufflevector <4 x double> %res.i640, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i642 = shufflevector <4 x double> %res.i640, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %69 = getelementptr i8, ptr %40, i64 112
  %res.i643 = load <4 x double>, ptr %69, align 8
  %res.i644 = shufflevector <4 x double> %res.i643, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i645 = shufflevector <4 x double> %res.i643, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %70 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i641, <2 x double> %res.i644, <2 x double> %"[5]_ptr.unbox")
  %71 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i642, <2 x double> %res.i645, <2 x double> %70)
  %72 = fneg <2 x double> %res.i642
  %73 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i641, <2 x double> %res.i645, <2 x double> %"[5]_ptr31.unbox")
  %74 = call <2 x double> @llvm.fma.v2f64(<2 x double> %72, <2 x double> %res.i644, <2 x double> %73)
  %75 = getelementptr i8, ptr %37, i64 144
  %res.i646 = load <4 x double>, ptr %75, align 8
  %res.i647 = shufflevector <4 x double> %res.i646, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i648 = shufflevector <4 x double> %res.i646, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %76 = getelementptr i8, ptr %40, i64 144
  %res.i649 = load <4 x double>, ptr %76, align 8
  %res.i650 = shufflevector <4 x double> %res.i649, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i651 = shufflevector <4 x double> %res.i649, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %77 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i647, <2 x double> %res.i650, <2 x double> %"[6]_ptr.unbox")
  %78 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i648, <2 x double> %res.i651, <2 x double> %77)
  %79 = fneg <2 x double> %res.i648
  %80 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i647, <2 x double> %res.i651, <2 x double> %"[6]_ptr36.unbox")
  %81 = call <2 x double> @llvm.fma.v2f64(<2 x double> %79, <2 x double> %res.i650, <2 x double> %80)
  %82 = add i64 %value_phi, 12
  br label %L27

guard_pass398:                                    ; preds = %L346
  %83 = load ptr, ptr %"x::Array", align 8
  %84 = shl i64 %value_phi, 4
  %85 = getelementptr i8, ptr %83, i64 %84
  %86 = getelementptr i8, ptr %85, i64 -16
  %res.i652 = load <4 x double>, ptr %86, align 8
  %res.i653 = shufflevector <4 x double> %res.i652, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i654 = shufflevector <4 x double> %res.i652, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %87 = load ptr, ptr %"y::Array", align 8
  %88 = getelementptr i8, ptr %87, i64 %84
  %89 = getelementptr i8, ptr %88, i64 -16
  %res.i655 = load <4 x double>, ptr %89, align 8
  %res.i656 = shufflevector <4 x double> %res.i655, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i657 = shufflevector <4 x double> %res.i655, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %90 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i653, <2 x double> %res.i656, <2 x double> %.unbox)
  %91 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i654, <2 x double> %res.i657, <2 x double> %90)
  %92 = fneg <2 x double> %res.i654
  %93 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i653, <2 x double> %res.i657, <2 x double> %.unbox14)
  %94 = call <2 x double> @llvm.fma.v2f64(<2 x double> %92, <2 x double> %res.i656, <2 x double> %93)
  br label %L388

guard_pass418:                                    ; preds = %L388
  %95 = load ptr, ptr %"x::Array", align 8
  %96 = shl i64 %value_phi, 4
  %97 = getelementptr i8, ptr %95, i64 %96
  %98 = getelementptr i8, ptr %97, i64 16
  %res.i658 = load <4 x double>, ptr %98, align 8
  %res.i659 = shufflevector <4 x double> %res.i658, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i660 = shufflevector <4 x double> %res.i658, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %99 = load ptr, ptr %"y::Array", align 8
  %100 = getelementptr i8, ptr %99, i64 %96
  %101 = getelementptr i8, ptr %100, i64 16
  %res.i661 = load <4 x double>, ptr %101, align 8
  %res.i662 = shufflevector <4 x double> %res.i661, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i663 = shufflevector <4 x double> %res.i661, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %102 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i659, <2 x double> %res.i662, <2 x double> %"[2]_ptr.unbox")
  %103 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i660, <2 x double> %res.i663, <2 x double> %102)
  %104 = fneg <2 x double> %res.i660
  %105 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i659, <2 x double> %res.i663, <2 x double> %"[2]_ptr16.unbox")
  %106 = call <2 x double> @llvm.fma.v2f64(<2 x double> %104, <2 x double> %res.i662, <2 x double> %105)
  br label %L433

guard_pass438:                                    ; preds = %L433
  %107 = load ptr, ptr %"x::Array", align 8
  %108 = shl i64 %value_phi, 4
  %109 = getelementptr i8, ptr %107, i64 %108
  %110 = getelementptr i8, ptr %109, i64 48
  %res.i664 = load <4 x double>, ptr %110, align 8
  %res.i665 = shufflevector <4 x double> %res.i664, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i666 = shufflevector <4 x double> %res.i664, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %111 = load ptr, ptr %"y::Array", align 8
  %112 = getelementptr i8, ptr %111, i64 %108
  %113 = getelementptr i8, ptr %112, i64 48
  %res.i667 = load <4 x double>, ptr %113, align 8
  %res.i668 = shufflevector <4 x double> %res.i667, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i669 = shufflevector <4 x double> %res.i667, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %114 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i665, <2 x double> %res.i668, <2 x double> %"[3]_ptr.unbox")
  %115 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i666, <2 x double> %res.i669, <2 x double> %114)
  %116 = fneg <2 x double> %res.i666
  %117 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i665, <2 x double> %res.i669, <2 x double> %"[3]_ptr21.unbox")
  %118 = call <2 x double> @llvm.fma.v2f64(<2 x double> %116, <2 x double> %res.i668, <2 x double> %117)
  br label %L478

guard_pass458:                                    ; preds = %L478
  %119 = load ptr, ptr %"x::Array", align 8
  %120 = shl i64 %value_phi, 4
  %121 = getelementptr i8, ptr %119, i64 %120
  %122 = getelementptr i8, ptr %121, i64 80
  %res.i670 = load <4 x double>, ptr %122, align 8
  %res.i671 = shufflevector <4 x double> %res.i670, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i672 = shufflevector <4 x double> %res.i670, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %123 = load ptr, ptr %"y::Array", align 8
  %124 = getelementptr i8, ptr %123, i64 %120
  %125 = getelementptr i8, ptr %124, i64 80
  %res.i673 = load <4 x double>, ptr %125, align 8
  %res.i674 = shufflevector <4 x double> %res.i673, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i675 = shufflevector <4 x double> %res.i673, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %126 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i671, <2 x double> %res.i674, <2 x double> %"[4]_ptr.unbox")
  %127 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i672, <2 x double> %res.i675, <2 x double> %126)
  %128 = fneg <2 x double> %res.i672
  %129 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i671, <2 x double> %res.i675, <2 x double> %"[4]_ptr26.unbox")
  %130 = call <2 x double> @llvm.fma.v2f64(<2 x double> %128, <2 x double> %res.i674, <2 x double> %129)
  br label %L523

guard_pass478:                                    ; preds = %L523
  %131 = load ptr, ptr %"x::Array", align 8
  %132 = shl i64 %value_phi, 4
  %133 = getelementptr i8, ptr %131, i64 %132
  %134 = getelementptr i8, ptr %133, i64 112
  %res.i676 = load <4 x double>, ptr %134, align 8
  %res.i677 = shufflevector <4 x double> %res.i676, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i678 = shufflevector <4 x double> %res.i676, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %135 = load ptr, ptr %"y::Array", align 8
  %136 = getelementptr i8, ptr %135, i64 %132
  %137 = getelementptr i8, ptr %136, i64 112
  %res.i679 = load <4 x double>, ptr %137, align 8
  %res.i680 = shufflevector <4 x double> %res.i679, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i681 = shufflevector <4 x double> %res.i679, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %138 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i677, <2 x double> %res.i680, <2 x double> %"[5]_ptr.unbox")
  %139 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i678, <2 x double> %res.i681, <2 x double> %138)
  %140 = fneg <2 x double> %res.i678
  %141 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i677, <2 x double> %res.i681, <2 x double> %"[5]_ptr31.unbox")
  %142 = call <2 x double> @llvm.fma.v2f64(<2 x double> %140, <2 x double> %res.i680, <2 x double> %141)
  br label %pass
}
