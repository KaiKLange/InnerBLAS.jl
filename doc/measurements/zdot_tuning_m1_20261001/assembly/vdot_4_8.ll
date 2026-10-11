; Function Signature: vdot(Base.Val{4}, Base.Val{8}, InnerBLAS.UnitStride, InnerBLAS.ConjTrans, Array{Base.Complex{Float64}, 1}, Array{Base.Complex{Float64}, 1}, Int64)
define void @julia_vdot_5029(ptr noalias nocapture noundef nonnull sret([2 x double]) align 8 dereferenceable(16) %sret_return, ptr noundef nonnull align 8 dereferenceable(24) %"x::Array", ptr noundef nonnull align 8 dereferenceable(24) %"y::Array", i64 signext %"n::Int64") #0 {
guard_exit329:
  %0 = alloca [32 x i64], align 16
  %1 = alloca [32 x i64], align 16
  %"[2]_ptr20" = getelementptr inbounds i8, ptr %0, i64 32
  %"[2]_ptr" = getelementptr inbounds i8, ptr %1, i64 32
  %"[3]_ptr25" = getelementptr inbounds i8, ptr %0, i64 64
  %"[3]_ptr" = getelementptr inbounds i8, ptr %1, i64 64
  %"[4]_ptr30" = getelementptr inbounds i8, ptr %0, i64 96
  %"[4]_ptr" = getelementptr inbounds i8, ptr %1, i64 96
  %"[5]_ptr35" = getelementptr inbounds i8, ptr %0, i64 128
  %"[5]_ptr" = getelementptr inbounds i8, ptr %1, i64 128
  %"[6]_ptr40" = getelementptr inbounds i8, ptr %0, i64 160
  %"[6]_ptr" = getelementptr inbounds i8, ptr %1, i64 160
  %"[7]_ptr45" = getelementptr inbounds i8, ptr %0, i64 192
  %"[7]_ptr" = getelementptr inbounds i8, ptr %1, i64 192
  %"[8]_ptr50" = getelementptr inbounds i8, ptr %0, i64 224
  %"[8]_ptr" = getelementptr inbounds i8, ptr %1, i64 224
  br label %L35

L35:                                              ; preds = %guard_exit334, %guard_exit329
  %.unbox = phi <4 x double> [ zeroinitializer, %guard_exit329 ], [ %53, %guard_exit334 ]
  %"[2]_ptr.unbox" = phi <4 x double> [ zeroinitializer, %guard_exit329 ], [ %60, %guard_exit334 ]
  %"[3]_ptr.unbox" = phi <4 x double> [ zeroinitializer, %guard_exit329 ], [ %67, %guard_exit334 ]
  %"[4]_ptr.unbox" = phi <4 x double> [ zeroinitializer, %guard_exit329 ], [ %74, %guard_exit334 ]
  %"[5]_ptr.unbox" = phi <4 x double> [ zeroinitializer, %guard_exit329 ], [ %81, %guard_exit334 ]
  %"[6]_ptr.unbox" = phi <4 x double> [ zeroinitializer, %guard_exit329 ], [ %88, %guard_exit334 ]
  %"[7]_ptr.unbox" = phi <4 x double> [ zeroinitializer, %guard_exit329 ], [ %95, %guard_exit334 ]
  %.sroa.0759.0.copyload760 = phi <4 x double> [ zeroinitializer, %guard_exit329 ], [ %102, %guard_exit334 ]
  %.unbox18 = phi <4 x double> [ zeroinitializer, %guard_exit329 ], [ %56, %guard_exit334 ]
  %"[2]_ptr20.unbox" = phi <4 x double> [ zeroinitializer, %guard_exit329 ], [ %63, %guard_exit334 ]
  %"[3]_ptr25.unbox" = phi <4 x double> [ zeroinitializer, %guard_exit329 ], [ %70, %guard_exit334 ]
  %"[4]_ptr30.unbox" = phi <4 x double> [ zeroinitializer, %guard_exit329 ], [ %77, %guard_exit334 ]
  %"[5]_ptr35.unbox" = phi <4 x double> [ zeroinitializer, %guard_exit329 ], [ %84, %guard_exit334 ]
  %"[6]_ptr40.unbox" = phi <4 x double> [ zeroinitializer, %guard_exit329 ], [ %91, %guard_exit334 ]
  %"[7]_ptr45.unbox" = phi <4 x double> [ zeroinitializer, %guard_exit329 ], [ %98, %guard_exit334 ]
  %.sroa.0756.0.copyload757 = phi <4 x double> [ zeroinitializer, %guard_exit329 ], [ %105, %guard_exit334 ]
  %value_phi = phi i64 [ 1, %guard_exit329 ], [ %106, %guard_exit334 ]
  store <4 x double> %.unbox18, ptr %0, align 16
  store <4 x double> %"[2]_ptr20.unbox", ptr %"[2]_ptr20", align 16
  store <4 x double> %"[3]_ptr25.unbox", ptr %"[3]_ptr25", align 16
  store <4 x double> %"[4]_ptr30.unbox", ptr %"[4]_ptr30", align 16
  store <4 x double> %"[5]_ptr35.unbox", ptr %"[5]_ptr35", align 16
  store <4 x double> %"[6]_ptr40.unbox", ptr %"[6]_ptr40", align 16
  store <4 x double> %"[7]_ptr45.unbox", ptr %"[7]_ptr45", align 16
  store <4 x double> %.sroa.0756.0.copyload757, ptr %"[8]_ptr50", align 16
  store <4 x double> %"[2]_ptr.unbox", ptr %"[2]_ptr", align 16
  store <4 x double> %"[3]_ptr.unbox", ptr %"[3]_ptr", align 16
  store <4 x double> %"[4]_ptr.unbox", ptr %"[4]_ptr", align 16
  store <4 x double> %"[5]_ptr.unbox", ptr %"[5]_ptr", align 16
  store <4 x double> %"[6]_ptr.unbox", ptr %"[6]_ptr", align 16
  store <4 x double> %"[7]_ptr.unbox", ptr %"[7]_ptr", align 16
  store <4 x double> %.sroa.0759.0.copyload760, ptr %"[8]_ptr", align 16
  %2 = add i64 %value_phi, 31
  %.not.not = icmp sgt i64 %2, %"n::Int64"
  br i1 %.not.not, label %L456, label %guard_exit334

L456:                                             ; preds = %L35
  %3 = add i64 %value_phi, 3
  %.not906 = icmp sgt i64 %3, %"n::Int64"
  br i1 %.not906, label %L498, label %guard_pass508

L498:                                             ; preds = %guard_pass508, %L456
  %.sroa.0798.0 = phi <4 x double> [ %118, %guard_pass508 ], [ %.unbox18, %L456 ]
  %.sroa.0801.0 = phi <4 x double> [ %115, %guard_pass508 ], [ %.unbox, %L456 ]
  %4 = add i64 %value_phi, 7
  %.not907 = icmp sgt i64 %4, %"n::Int64"
  br i1 %.not907, label %L543, label %guard_pass528

L543:                                             ; preds = %guard_pass528, %L498
  %.sroa.0792.0 = phi <4 x double> [ %130, %guard_pass528 ], [ %"[2]_ptr20.unbox", %L498 ]
  %.sroa.0795.0 = phi <4 x double> [ %127, %guard_pass528 ], [ %"[2]_ptr.unbox", %L498 ]
  %5 = add i64 %value_phi, 11
  %.not908 = icmp sgt i64 %5, %"n::Int64"
  br i1 %.not908, label %L588, label %guard_pass548

L588:                                             ; preds = %guard_pass548, %L543
  %.sroa.0786.0 = phi <4 x double> [ %142, %guard_pass548 ], [ %"[3]_ptr25.unbox", %L543 ]
  %.sroa.0789.0 = phi <4 x double> [ %139, %guard_pass548 ], [ %"[3]_ptr.unbox", %L543 ]
  %6 = add i64 %value_phi, 15
  %.not909 = icmp sgt i64 %6, %"n::Int64"
  br i1 %.not909, label %L633, label %guard_pass568

L633:                                             ; preds = %guard_pass568, %L588
  %.sroa.0780.0 = phi <4 x double> [ %154, %guard_pass568 ], [ %"[4]_ptr30.unbox", %L588 ]
  %.sroa.0783.0 = phi <4 x double> [ %151, %guard_pass568 ], [ %"[4]_ptr.unbox", %L588 ]
  %7 = add i64 %value_phi, 19
  %.not910 = icmp sgt i64 %7, %"n::Int64"
  br i1 %.not910, label %L678, label %guard_pass588

L678:                                             ; preds = %guard_pass588, %L633
  %.sroa.0774.0 = phi <4 x double> [ %166, %guard_pass588 ], [ %"[5]_ptr35.unbox", %L633 ]
  %.sroa.0777.0 = phi <4 x double> [ %163, %guard_pass588 ], [ %"[5]_ptr.unbox", %L633 ]
  %8 = add i64 %value_phi, 23
  %.not911 = icmp sgt i64 %8, %"n::Int64"
  br i1 %.not911, label %L723, label %guard_pass608

L723:                                             ; preds = %guard_pass608, %L678
  %.sroa.0768.0 = phi <4 x double> [ %178, %guard_pass608 ], [ %"[6]_ptr40.unbox", %L678 ]
  %.sroa.0771.0 = phi <4 x double> [ %175, %guard_pass608 ], [ %"[6]_ptr.unbox", %L678 ]
  %9 = add i64 %value_phi, 27
  %.not912 = icmp sgt i64 %9, %"n::Int64"
  br i1 %.not912, label %pass, label %guard_pass628

L960:                                             ; preds = %L960.lr.ph, %L960
  %value_phi125918 = phi i64 [ %44, %L960.lr.ph ], [ %17, %L960 ]
  %value_phi122917 = phi double [ 0.000000e+00, %L960.lr.ph ], [ %16, %L960 ]
  %value_phi121916 = phi double [ 0.000000e+00, %L960.lr.ph ], [ %14, %L960 ]
  %memoryref_offset = shl i64 %value_phi125918, 4
  %10 = getelementptr i8, ptr %memoryref_data, i64 %memoryref_offset
  %memoryref_data127 = getelementptr i8, ptr %10, i64 -16
  %.sroa.0753.0.copyload = load double, ptr %memoryref_data127, align 8
  %.sroa.5754.0.memoryref_data127.sroa_idx = getelementptr i8, ptr %10, i64 -8
  %.sroa.5754.0.copyload = load double, ptr %.sroa.5754.0.memoryref_data127.sroa_idx, align 8
  %11 = fneg double %.sroa.5754.0.copyload
  %12 = getelementptr i8, ptr %memoryref_data130, i64 %memoryref_offset
  %memoryref_data138 = getelementptr i8, ptr %12, i64 -16
  %.sroa.0.0.copyload = load double, ptr %memoryref_data138, align 8
  %.sroa.5.0.memoryref_data138.sroa_idx = getelementptr i8, ptr %12, i64 -8
  %.sroa.5.0.copyload = load double, ptr %.sroa.5.0.memoryref_data138.sroa_idx, align 8
  %13 = call double @llvm.fma.f64(double %.sroa.0753.0.copyload, double %.sroa.0.0.copyload, double %value_phi121916)
  %14 = call double @llvm.fma.f64(double %.sroa.5754.0.copyload, double %.sroa.5.0.copyload, double %13)
  %15 = call double @llvm.fma.f64(double %.sroa.0753.0.copyload, double %.sroa.5.0.copyload, double %value_phi122917)
  %16 = call double @llvm.fma.f64(double %11, double %.sroa.0.0.copyload, double %15)
  %17 = add i64 %value_phi125918, 1
  %.not914 = icmp sgt i64 %17, %"n::Int64"
  br i1 %.not914, label %L962, label %L960

L962:                                             ; preds = %pass, %L960
  %value_phi121.lcssa = phi double [ 0.000000e+00, %pass ], [ %14, %L960 ]
  %value_phi122.lcssa = phi double [ 0.000000e+00, %pass ], [ %16, %L960 ]
  %18 = fadd <4 x double> %.sroa.0798.0, %.sroa.0792.0
  %19 = fadd <4 x double> %.sroa.0786.0, %.sroa.0780.0
  %20 = fadd <4 x double> %18, %19
  %21 = fadd <4 x double> %.sroa.0774.0, %.sroa.0768.0
  %22 = fadd <4 x double> %.sroa.0762.0, %.sroa.0756.0.copyload757
  %23 = fadd <4 x double> %21, %22
  %24 = fadd <4 x double> %20, %23
  %res.i902 = shufflevector <4 x double> %24, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i903 = shufflevector <4 x double> %24, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %25 = fadd <2 x double> %res.i902, %res.i903
  %res.i904 = shufflevector <2 x double> %25, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i905 = shufflevector <2 x double> %25, <2 x double> poison, <1 x i32> <i32 1>
  %26 = fadd <1 x double> %res.i904, %res.i905
  %27 = extractelement <1 x double> %26, i64 0
  %28 = fadd <4 x double> %.sroa.0801.0, %.sroa.0795.0
  %29 = fadd <4 x double> %.sroa.0789.0, %.sroa.0783.0
  %30 = fadd <4 x double> %28, %29
  %31 = fadd <4 x double> %.sroa.0777.0, %.sroa.0771.0
  %32 = fadd <4 x double> %.sroa.0765.0, %.sroa.0759.0.copyload760
  %33 = fadd <4 x double> %31, %32
  %34 = fadd <4 x double> %30, %33
  %res.i898 = shufflevector <4 x double> %34, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i899 = shufflevector <4 x double> %34, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %35 = fadd <2 x double> %res.i898, %res.i899
  %res.i900 = shufflevector <2 x double> %35, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i901 = shufflevector <2 x double> %35, <2 x double> poison, <1 x i32> <i32 1>
  %36 = fadd <1 x double> %res.i900, %res.i901
  %37 = extractelement <1 x double> %36, i64 0
  %38 = fadd double %37, %value_phi121.lcssa
  %39 = fadd double %27, %value_phi122.lcssa
  store double %38, ptr %sret_return, align 8
  %"new::Complex.sroa.2.0.sret_return.sroa_idx" = getelementptr inbounds i8, ptr %sret_return, i64 8
  store double %39, ptr %"new::Complex.sroa.2.0.sret_return.sroa_idx", align 8
  ret void

pass:                                             ; preds = %guard_pass628, %L723
  %.sroa.0765.0 = phi <4 x double> [ %187, %guard_pass628 ], [ %"[7]_ptr.unbox", %L723 ]
  %.sroa.0762.0 = phi <4 x double> [ %190, %guard_pass628 ], [ %"[7]_ptr45.unbox", %L723 ]
  %40 = add nsw i64 %"n::Int64", 1
  %41 = sub i64 %40, %value_phi
  %42 = sdiv i64 %41, 4
  %43 = shl nsw i64 %42, 2
  %44 = add i64 %43, %value_phi
  %.not914915 = icmp sgt i64 %44, %"n::Int64"
  br i1 %.not914915, label %L962, label %L960.lr.ph

L960.lr.ph:                                       ; preds = %pass
  %memoryref_data = load ptr, ptr %"x::Array", align 8
  %memoryref_data130 = load ptr, ptr %"y::Array", align 8
  br label %L960

guard_exit334:                                    ; preds = %L35
  %45 = load ptr, ptr %"x::Array", align 8
  %46 = shl i64 %value_phi, 4
  %47 = getelementptr i8, ptr %45, i64 %46
  %48 = getelementptr i8, ptr %47, i64 -16
  %res.i = load <8 x double>, ptr %48, align 8
  %res.i803 = shufflevector <8 x double> %res.i, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i804 = shufflevector <8 x double> %res.i, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %49 = load ptr, ptr %"y::Array", align 8
  %50 = getelementptr i8, ptr %49, i64 %46
  %51 = getelementptr i8, ptr %50, i64 -16
  %res.i805 = load <8 x double>, ptr %51, align 8
  %res.i806 = shufflevector <8 x double> %res.i805, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i807 = shufflevector <8 x double> %res.i805, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %52 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i803, <4 x double> %res.i806, <4 x double> %.unbox)
  %53 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i804, <4 x double> %res.i807, <4 x double> %52)
  %54 = fneg <4 x double> %res.i804
  %55 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i803, <4 x double> %res.i807, <4 x double> %.unbox18)
  %56 = call <4 x double> @llvm.fma.v4f64(<4 x double> %54, <4 x double> %res.i806, <4 x double> %55)
  %57 = getelementptr i8, ptr %47, i64 48
  %res.i808 = load <8 x double>, ptr %57, align 8
  %res.i809 = shufflevector <8 x double> %res.i808, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i810 = shufflevector <8 x double> %res.i808, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %58 = getelementptr i8, ptr %50, i64 48
  %res.i811 = load <8 x double>, ptr %58, align 8
  %res.i812 = shufflevector <8 x double> %res.i811, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i813 = shufflevector <8 x double> %res.i811, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %59 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i809, <4 x double> %res.i812, <4 x double> %"[2]_ptr.unbox")
  %60 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i810, <4 x double> %res.i813, <4 x double> %59)
  %61 = fneg <4 x double> %res.i810
  %62 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i809, <4 x double> %res.i813, <4 x double> %"[2]_ptr20.unbox")
  %63 = call <4 x double> @llvm.fma.v4f64(<4 x double> %61, <4 x double> %res.i812, <4 x double> %62)
  %64 = getelementptr i8, ptr %47, i64 112
  %res.i814 = load <8 x double>, ptr %64, align 8
  %res.i815 = shufflevector <8 x double> %res.i814, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i816 = shufflevector <8 x double> %res.i814, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %65 = getelementptr i8, ptr %50, i64 112
  %res.i817 = load <8 x double>, ptr %65, align 8
  %res.i818 = shufflevector <8 x double> %res.i817, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i819 = shufflevector <8 x double> %res.i817, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %66 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i815, <4 x double> %res.i818, <4 x double> %"[3]_ptr.unbox")
  %67 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i816, <4 x double> %res.i819, <4 x double> %66)
  %68 = fneg <4 x double> %res.i816
  %69 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i815, <4 x double> %res.i819, <4 x double> %"[3]_ptr25.unbox")
  %70 = call <4 x double> @llvm.fma.v4f64(<4 x double> %68, <4 x double> %res.i818, <4 x double> %69)
  %71 = getelementptr i8, ptr %47, i64 176
  %res.i820 = load <8 x double>, ptr %71, align 8
  %res.i821 = shufflevector <8 x double> %res.i820, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i822 = shufflevector <8 x double> %res.i820, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %72 = getelementptr i8, ptr %50, i64 176
  %res.i823 = load <8 x double>, ptr %72, align 8
  %res.i824 = shufflevector <8 x double> %res.i823, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i825 = shufflevector <8 x double> %res.i823, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %73 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i821, <4 x double> %res.i824, <4 x double> %"[4]_ptr.unbox")
  %74 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i822, <4 x double> %res.i825, <4 x double> %73)
  %75 = fneg <4 x double> %res.i822
  %76 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i821, <4 x double> %res.i825, <4 x double> %"[4]_ptr30.unbox")
  %77 = call <4 x double> @llvm.fma.v4f64(<4 x double> %75, <4 x double> %res.i824, <4 x double> %76)
  %78 = getelementptr i8, ptr %47, i64 240
  %res.i826 = load <8 x double>, ptr %78, align 8
  %res.i827 = shufflevector <8 x double> %res.i826, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i828 = shufflevector <8 x double> %res.i826, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %79 = getelementptr i8, ptr %50, i64 240
  %res.i829 = load <8 x double>, ptr %79, align 8
  %res.i830 = shufflevector <8 x double> %res.i829, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i831 = shufflevector <8 x double> %res.i829, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %80 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i827, <4 x double> %res.i830, <4 x double> %"[5]_ptr.unbox")
  %81 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i828, <4 x double> %res.i831, <4 x double> %80)
  %82 = fneg <4 x double> %res.i828
  %83 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i827, <4 x double> %res.i831, <4 x double> %"[5]_ptr35.unbox")
  %84 = call <4 x double> @llvm.fma.v4f64(<4 x double> %82, <4 x double> %res.i830, <4 x double> %83)
  %85 = getelementptr i8, ptr %47, i64 304
  %res.i832 = load <8 x double>, ptr %85, align 8
  %res.i833 = shufflevector <8 x double> %res.i832, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i834 = shufflevector <8 x double> %res.i832, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %86 = getelementptr i8, ptr %50, i64 304
  %res.i835 = load <8 x double>, ptr %86, align 8
  %res.i836 = shufflevector <8 x double> %res.i835, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i837 = shufflevector <8 x double> %res.i835, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %87 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i833, <4 x double> %res.i836, <4 x double> %"[6]_ptr.unbox")
  %88 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i834, <4 x double> %res.i837, <4 x double> %87)
  %89 = fneg <4 x double> %res.i834
  %90 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i833, <4 x double> %res.i837, <4 x double> %"[6]_ptr40.unbox")
  %91 = call <4 x double> @llvm.fma.v4f64(<4 x double> %89, <4 x double> %res.i836, <4 x double> %90)
  %92 = getelementptr i8, ptr %47, i64 368
  %res.i838 = load <8 x double>, ptr %92, align 8
  %res.i839 = shufflevector <8 x double> %res.i838, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i840 = shufflevector <8 x double> %res.i838, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %93 = getelementptr i8, ptr %50, i64 368
  %res.i841 = load <8 x double>, ptr %93, align 8
  %res.i842 = shufflevector <8 x double> %res.i841, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i843 = shufflevector <8 x double> %res.i841, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %94 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i839, <4 x double> %res.i842, <4 x double> %"[7]_ptr.unbox")
  %95 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i840, <4 x double> %res.i843, <4 x double> %94)
  %96 = fneg <4 x double> %res.i840
  %97 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i839, <4 x double> %res.i843, <4 x double> %"[7]_ptr45.unbox")
  %98 = call <4 x double> @llvm.fma.v4f64(<4 x double> %96, <4 x double> %res.i842, <4 x double> %97)
  %99 = getelementptr i8, ptr %47, i64 432
  %res.i844 = load <8 x double>, ptr %99, align 8
  %res.i845 = shufflevector <8 x double> %res.i844, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i846 = shufflevector <8 x double> %res.i844, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %100 = getelementptr i8, ptr %50, i64 432
  %res.i847 = load <8 x double>, ptr %100, align 8
  %res.i848 = shufflevector <8 x double> %res.i847, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i849 = shufflevector <8 x double> %res.i847, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %"[8]_ptr.unbox" = load <4 x double>, ptr %"[8]_ptr", align 16
  %101 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i845, <4 x double> %res.i848, <4 x double> %"[8]_ptr.unbox")
  %102 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i846, <4 x double> %res.i849, <4 x double> %101)
  %103 = fneg <4 x double> %res.i846
  %"[8]_ptr50.unbox" = load <4 x double>, ptr %"[8]_ptr50", align 16
  %104 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i845, <4 x double> %res.i849, <4 x double> %"[8]_ptr50.unbox")
  %105 = call <4 x double> @llvm.fma.v4f64(<4 x double> %103, <4 x double> %res.i848, <4 x double> %104)
  %106 = add i64 %value_phi, 32
  br label %L35

guard_pass508:                                    ; preds = %L456
  %107 = load ptr, ptr %"x::Array", align 8
  %108 = shl i64 %value_phi, 4
  %109 = getelementptr i8, ptr %107, i64 %108
  %110 = getelementptr i8, ptr %109, i64 -16
  %res.i850 = load <8 x double>, ptr %110, align 8
  %res.i851 = shufflevector <8 x double> %res.i850, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i852 = shufflevector <8 x double> %res.i850, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %111 = load ptr, ptr %"y::Array", align 8
  %112 = getelementptr i8, ptr %111, i64 %108
  %113 = getelementptr i8, ptr %112, i64 -16
  %res.i853 = load <8 x double>, ptr %113, align 8
  %res.i854 = shufflevector <8 x double> %res.i853, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i855 = shufflevector <8 x double> %res.i853, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %114 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i851, <4 x double> %res.i854, <4 x double> %.unbox)
  %115 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i852, <4 x double> %res.i855, <4 x double> %114)
  %116 = fneg <4 x double> %res.i852
  %117 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i851, <4 x double> %res.i855, <4 x double> %.unbox18)
  %118 = call <4 x double> @llvm.fma.v4f64(<4 x double> %116, <4 x double> %res.i854, <4 x double> %117)
  br label %L498

guard_pass528:                                    ; preds = %L498
  %119 = load ptr, ptr %"x::Array", align 8
  %120 = shl i64 %value_phi, 4
  %121 = getelementptr i8, ptr %119, i64 %120
  %122 = getelementptr i8, ptr %121, i64 48
  %res.i856 = load <8 x double>, ptr %122, align 8
  %res.i857 = shufflevector <8 x double> %res.i856, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i858 = shufflevector <8 x double> %res.i856, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %123 = load ptr, ptr %"y::Array", align 8
  %124 = getelementptr i8, ptr %123, i64 %120
  %125 = getelementptr i8, ptr %124, i64 48
  %res.i859 = load <8 x double>, ptr %125, align 8
  %res.i860 = shufflevector <8 x double> %res.i859, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i861 = shufflevector <8 x double> %res.i859, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %126 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i857, <4 x double> %res.i860, <4 x double> %"[2]_ptr.unbox")
  %127 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i858, <4 x double> %res.i861, <4 x double> %126)
  %128 = fneg <4 x double> %res.i858
  %129 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i857, <4 x double> %res.i861, <4 x double> %"[2]_ptr20.unbox")
  %130 = call <4 x double> @llvm.fma.v4f64(<4 x double> %128, <4 x double> %res.i860, <4 x double> %129)
  br label %L543

guard_pass548:                                    ; preds = %L543
  %131 = load ptr, ptr %"x::Array", align 8
  %132 = shl i64 %value_phi, 4
  %133 = getelementptr i8, ptr %131, i64 %132
  %134 = getelementptr i8, ptr %133, i64 112
  %res.i862 = load <8 x double>, ptr %134, align 8
  %res.i863 = shufflevector <8 x double> %res.i862, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i864 = shufflevector <8 x double> %res.i862, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %135 = load ptr, ptr %"y::Array", align 8
  %136 = getelementptr i8, ptr %135, i64 %132
  %137 = getelementptr i8, ptr %136, i64 112
  %res.i865 = load <8 x double>, ptr %137, align 8
  %res.i866 = shufflevector <8 x double> %res.i865, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i867 = shufflevector <8 x double> %res.i865, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %138 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i863, <4 x double> %res.i866, <4 x double> %"[3]_ptr.unbox")
  %139 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i864, <4 x double> %res.i867, <4 x double> %138)
  %140 = fneg <4 x double> %res.i864
  %141 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i863, <4 x double> %res.i867, <4 x double> %"[3]_ptr25.unbox")
  %142 = call <4 x double> @llvm.fma.v4f64(<4 x double> %140, <4 x double> %res.i866, <4 x double> %141)
  br label %L588

guard_pass568:                                    ; preds = %L588
  %143 = load ptr, ptr %"x::Array", align 8
  %144 = shl i64 %value_phi, 4
  %145 = getelementptr i8, ptr %143, i64 %144
  %146 = getelementptr i8, ptr %145, i64 176
  %res.i868 = load <8 x double>, ptr %146, align 8
  %res.i869 = shufflevector <8 x double> %res.i868, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i870 = shufflevector <8 x double> %res.i868, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %147 = load ptr, ptr %"y::Array", align 8
  %148 = getelementptr i8, ptr %147, i64 %144
  %149 = getelementptr i8, ptr %148, i64 176
  %res.i871 = load <8 x double>, ptr %149, align 8
  %res.i872 = shufflevector <8 x double> %res.i871, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i873 = shufflevector <8 x double> %res.i871, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %150 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i869, <4 x double> %res.i872, <4 x double> %"[4]_ptr.unbox")
  %151 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i870, <4 x double> %res.i873, <4 x double> %150)
  %152 = fneg <4 x double> %res.i870
  %153 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i869, <4 x double> %res.i873, <4 x double> %"[4]_ptr30.unbox")
  %154 = call <4 x double> @llvm.fma.v4f64(<4 x double> %152, <4 x double> %res.i872, <4 x double> %153)
  br label %L633

guard_pass588:                                    ; preds = %L633
  %155 = load ptr, ptr %"x::Array", align 8
  %156 = shl i64 %value_phi, 4
  %157 = getelementptr i8, ptr %155, i64 %156
  %158 = getelementptr i8, ptr %157, i64 240
  %res.i874 = load <8 x double>, ptr %158, align 8
  %res.i875 = shufflevector <8 x double> %res.i874, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i876 = shufflevector <8 x double> %res.i874, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %159 = load ptr, ptr %"y::Array", align 8
  %160 = getelementptr i8, ptr %159, i64 %156
  %161 = getelementptr i8, ptr %160, i64 240
  %res.i877 = load <8 x double>, ptr %161, align 8
  %res.i878 = shufflevector <8 x double> %res.i877, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i879 = shufflevector <8 x double> %res.i877, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %162 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i875, <4 x double> %res.i878, <4 x double> %"[5]_ptr.unbox")
  %163 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i876, <4 x double> %res.i879, <4 x double> %162)
  %164 = fneg <4 x double> %res.i876
  %165 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i875, <4 x double> %res.i879, <4 x double> %"[5]_ptr35.unbox")
  %166 = call <4 x double> @llvm.fma.v4f64(<4 x double> %164, <4 x double> %res.i878, <4 x double> %165)
  br label %L678

guard_pass608:                                    ; preds = %L678
  %167 = load ptr, ptr %"x::Array", align 8
  %168 = shl i64 %value_phi, 4
  %169 = getelementptr i8, ptr %167, i64 %168
  %170 = getelementptr i8, ptr %169, i64 304
  %res.i880 = load <8 x double>, ptr %170, align 8
  %res.i881 = shufflevector <8 x double> %res.i880, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i882 = shufflevector <8 x double> %res.i880, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %171 = load ptr, ptr %"y::Array", align 8
  %172 = getelementptr i8, ptr %171, i64 %168
  %173 = getelementptr i8, ptr %172, i64 304
  %res.i883 = load <8 x double>, ptr %173, align 8
  %res.i884 = shufflevector <8 x double> %res.i883, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i885 = shufflevector <8 x double> %res.i883, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %174 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i881, <4 x double> %res.i884, <4 x double> %"[6]_ptr.unbox")
  %175 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i882, <4 x double> %res.i885, <4 x double> %174)
  %176 = fneg <4 x double> %res.i882
  %177 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i881, <4 x double> %res.i885, <4 x double> %"[6]_ptr40.unbox")
  %178 = call <4 x double> @llvm.fma.v4f64(<4 x double> %176, <4 x double> %res.i884, <4 x double> %177)
  br label %L723

guard_pass628:                                    ; preds = %L723
  %179 = load ptr, ptr %"x::Array", align 8
  %180 = shl i64 %value_phi, 4
  %181 = getelementptr i8, ptr %179, i64 %180
  %182 = getelementptr i8, ptr %181, i64 368
  %res.i886 = load <8 x double>, ptr %182, align 8
  %res.i887 = shufflevector <8 x double> %res.i886, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i888 = shufflevector <8 x double> %res.i886, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %183 = load ptr, ptr %"y::Array", align 8
  %184 = getelementptr i8, ptr %183, i64 %180
  %185 = getelementptr i8, ptr %184, i64 368
  %res.i889 = load <8 x double>, ptr %185, align 8
  %res.i890 = shufflevector <8 x double> %res.i889, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i891 = shufflevector <8 x double> %res.i889, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %186 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i887, <4 x double> %res.i890, <4 x double> %"[7]_ptr.unbox")
  %187 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i888, <4 x double> %res.i891, <4 x double> %186)
  %188 = fneg <4 x double> %res.i888
  %189 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i887, <4 x double> %res.i891, <4 x double> %"[7]_ptr45.unbox")
  %190 = call <4 x double> @llvm.fma.v4f64(<4 x double> %188, <4 x double> %res.i890, <4 x double> %189)
  br label %pass
}
