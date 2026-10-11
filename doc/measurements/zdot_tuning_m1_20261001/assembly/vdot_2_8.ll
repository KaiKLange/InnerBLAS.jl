; Function Signature: vdot(Base.Val{2}, Base.Val{8}, InnerBLAS.UnitStride, InnerBLAS.ConjTrans, Array{Base.Complex{Float64}, 1}, Array{Base.Complex{Float64}, 1}, Int64)
define void @julia_vdot_5907(ptr noalias nocapture noundef nonnull sret([2 x double]) align 8 dereferenceable(16) %sret_return, ptr noundef nonnull align 8 dereferenceable(24) %"x::Array", ptr noundef nonnull align 8 dereferenceable(24) %"y::Array", i64 signext %"n::Int64") #0 {
guard_exit329:
  %0 = alloca [16 x i64], align 16
  %1 = alloca [16 x i64], align 16
  %"[2]_ptr20" = getelementptr inbounds i8, ptr %0, i64 16
  %"[2]_ptr" = getelementptr inbounds i8, ptr %1, i64 16
  %"[3]_ptr25" = getelementptr inbounds i8, ptr %0, i64 32
  %"[3]_ptr" = getelementptr inbounds i8, ptr %1, i64 32
  %"[4]_ptr30" = getelementptr inbounds i8, ptr %0, i64 48
  %"[4]_ptr" = getelementptr inbounds i8, ptr %1, i64 48
  %"[5]_ptr35" = getelementptr inbounds i8, ptr %0, i64 64
  %"[5]_ptr" = getelementptr inbounds i8, ptr %1, i64 64
  %"[6]_ptr40" = getelementptr inbounds i8, ptr %0, i64 80
  %"[6]_ptr" = getelementptr inbounds i8, ptr %1, i64 80
  %"[7]_ptr45" = getelementptr inbounds i8, ptr %0, i64 96
  %"[7]_ptr" = getelementptr inbounds i8, ptr %1, i64 96
  %"[8]_ptr50" = getelementptr inbounds i8, ptr %0, i64 112
  %"[8]_ptr" = getelementptr inbounds i8, ptr %1, i64 112
  br label %L35

L35:                                              ; preds = %guard_exit334, %guard_exit329
  %.unbox = phi <2 x double> [ zeroinitializer, %guard_exit329 ], [ %51, %guard_exit334 ]
  %"[2]_ptr.unbox" = phi <2 x double> [ zeroinitializer, %guard_exit329 ], [ %58, %guard_exit334 ]
  %"[3]_ptr.unbox" = phi <2 x double> [ zeroinitializer, %guard_exit329 ], [ %65, %guard_exit334 ]
  %"[4]_ptr.unbox" = phi <2 x double> [ zeroinitializer, %guard_exit329 ], [ %72, %guard_exit334 ]
  %"[5]_ptr.unbox" = phi <2 x double> [ zeroinitializer, %guard_exit329 ], [ %79, %guard_exit334 ]
  %"[6]_ptr.unbox" = phi <2 x double> [ zeroinitializer, %guard_exit329 ], [ %86, %guard_exit334 ]
  %"[7]_ptr.unbox" = phi <2 x double> [ zeroinitializer, %guard_exit329 ], [ %93, %guard_exit334 ]
  %.sroa.0759.0.copyload760 = phi <2 x double> [ zeroinitializer, %guard_exit329 ], [ %100, %guard_exit334 ]
  %.unbox18 = phi <2 x double> [ zeroinitializer, %guard_exit329 ], [ %54, %guard_exit334 ]
  %"[2]_ptr20.unbox" = phi <2 x double> [ zeroinitializer, %guard_exit329 ], [ %61, %guard_exit334 ]
  %"[3]_ptr25.unbox" = phi <2 x double> [ zeroinitializer, %guard_exit329 ], [ %68, %guard_exit334 ]
  %"[4]_ptr30.unbox" = phi <2 x double> [ zeroinitializer, %guard_exit329 ], [ %75, %guard_exit334 ]
  %"[5]_ptr35.unbox" = phi <2 x double> [ zeroinitializer, %guard_exit329 ], [ %82, %guard_exit334 ]
  %"[6]_ptr40.unbox" = phi <2 x double> [ zeroinitializer, %guard_exit329 ], [ %89, %guard_exit334 ]
  %"[7]_ptr45.unbox" = phi <2 x double> [ zeroinitializer, %guard_exit329 ], [ %96, %guard_exit334 ]
  %.sroa.0756.0.copyload757 = phi <2 x double> [ zeroinitializer, %guard_exit329 ], [ %103, %guard_exit334 ]
  %value_phi = phi i64 [ 1, %guard_exit329 ], [ %104, %guard_exit334 ]
  store <2 x double> %.unbox18, ptr %0, align 16
  store <2 x double> %"[2]_ptr20.unbox", ptr %"[2]_ptr20", align 16
  store <2 x double> %"[3]_ptr25.unbox", ptr %"[3]_ptr25", align 16
  store <2 x double> %"[4]_ptr30.unbox", ptr %"[4]_ptr30", align 16
  store <2 x double> %"[5]_ptr35.unbox", ptr %"[5]_ptr35", align 16
  store <2 x double> %"[6]_ptr40.unbox", ptr %"[6]_ptr40", align 16
  store <2 x double> %"[7]_ptr45.unbox", ptr %"[7]_ptr45", align 16
  store <2 x double> %.sroa.0756.0.copyload757, ptr %"[8]_ptr50", align 16
  store <2 x double> %"[2]_ptr.unbox", ptr %"[2]_ptr", align 16
  store <2 x double> %"[3]_ptr.unbox", ptr %"[3]_ptr", align 16
  store <2 x double> %"[4]_ptr.unbox", ptr %"[4]_ptr", align 16
  store <2 x double> %"[5]_ptr.unbox", ptr %"[5]_ptr", align 16
  store <2 x double> %"[6]_ptr.unbox", ptr %"[6]_ptr", align 16
  store <2 x double> %"[7]_ptr.unbox", ptr %"[7]_ptr", align 16
  store <2 x double> %.sroa.0759.0.copyload760, ptr %"[8]_ptr", align 16
  %2 = add i64 %value_phi, 15
  %.not.not = icmp sgt i64 %2, %"n::Int64"
  br i1 %.not.not, label %L456, label %guard_exit334

L456:                                             ; preds = %L35
  %3 = add i64 %value_phi, 1
  %.not902 = icmp sgt i64 %3, %"n::Int64"
  br i1 %.not902, label %L498, label %guard_pass508

L498:                                             ; preds = %guard_pass508, %L456
  %.sroa.0798.0 = phi <2 x double> [ %116, %guard_pass508 ], [ %.unbox18, %L456 ]
  %.sroa.0801.0 = phi <2 x double> [ %113, %guard_pass508 ], [ %.unbox, %L456 ]
  %4 = add i64 %value_phi, 3
  %.not903 = icmp sgt i64 %4, %"n::Int64"
  br i1 %.not903, label %L543, label %guard_pass528

L543:                                             ; preds = %guard_pass528, %L498
  %.sroa.0792.0 = phi <2 x double> [ %128, %guard_pass528 ], [ %"[2]_ptr20.unbox", %L498 ]
  %.sroa.0795.0 = phi <2 x double> [ %125, %guard_pass528 ], [ %"[2]_ptr.unbox", %L498 ]
  %5 = add i64 %value_phi, 5
  %.not904 = icmp sgt i64 %5, %"n::Int64"
  br i1 %.not904, label %L588, label %guard_pass548

L588:                                             ; preds = %guard_pass548, %L543
  %.sroa.0786.0 = phi <2 x double> [ %140, %guard_pass548 ], [ %"[3]_ptr25.unbox", %L543 ]
  %.sroa.0789.0 = phi <2 x double> [ %137, %guard_pass548 ], [ %"[3]_ptr.unbox", %L543 ]
  %6 = add i64 %value_phi, 7
  %.not905 = icmp sgt i64 %6, %"n::Int64"
  br i1 %.not905, label %L633, label %guard_pass568

L633:                                             ; preds = %guard_pass568, %L588
  %.sroa.0780.0 = phi <2 x double> [ %152, %guard_pass568 ], [ %"[4]_ptr30.unbox", %L588 ]
  %.sroa.0783.0 = phi <2 x double> [ %149, %guard_pass568 ], [ %"[4]_ptr.unbox", %L588 ]
  %7 = add i64 %value_phi, 9
  %.not906 = icmp sgt i64 %7, %"n::Int64"
  br i1 %.not906, label %L678, label %guard_pass588

L678:                                             ; preds = %guard_pass588, %L633
  %.sroa.0774.0 = phi <2 x double> [ %164, %guard_pass588 ], [ %"[5]_ptr35.unbox", %L633 ]
  %.sroa.0777.0 = phi <2 x double> [ %161, %guard_pass588 ], [ %"[5]_ptr.unbox", %L633 ]
  %8 = add i64 %value_phi, 11
  %.not907 = icmp sgt i64 %8, %"n::Int64"
  br i1 %.not907, label %L723, label %guard_pass608

L723:                                             ; preds = %guard_pass608, %L678
  %.sroa.0768.0 = phi <2 x double> [ %176, %guard_pass608 ], [ %"[6]_ptr40.unbox", %L678 ]
  %.sroa.0771.0 = phi <2 x double> [ %173, %guard_pass608 ], [ %"[6]_ptr.unbox", %L678 ]
  %9 = add i64 %value_phi, 13
  %.not908 = icmp sgt i64 %9, %"n::Int64"
  br i1 %.not908, label %pass, label %guard_pass628

L952:                                             ; preds = %L952.lr.ph, %L952
  %value_phi125914 = phi i64 [ %42, %L952.lr.ph ], [ %17, %L952 ]
  %value_phi122913 = phi double [ 0.000000e+00, %L952.lr.ph ], [ %16, %L952 ]
  %value_phi121912 = phi double [ 0.000000e+00, %L952.lr.ph ], [ %14, %L952 ]
  %memoryref_offset = shl i64 %value_phi125914, 4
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
  %13 = call double @llvm.fma.f64(double %.sroa.0753.0.copyload, double %.sroa.0.0.copyload, double %value_phi121912)
  %14 = call double @llvm.fma.f64(double %.sroa.5754.0.copyload, double %.sroa.5.0.copyload, double %13)
  %15 = call double @llvm.fma.f64(double %.sroa.0753.0.copyload, double %.sroa.5.0.copyload, double %value_phi122913)
  %16 = call double @llvm.fma.f64(double %11, double %.sroa.0.0.copyload, double %15)
  %17 = add i64 %value_phi125914, 1
  %.not910 = icmp sgt i64 %17, %"n::Int64"
  br i1 %.not910, label %L954, label %L952

L954:                                             ; preds = %pass, %L952
  %value_phi121.lcssa = phi double [ 0.000000e+00, %pass ], [ %14, %L952 ]
  %value_phi122.lcssa = phi double [ 0.000000e+00, %pass ], [ %16, %L952 ]
  %18 = fadd <2 x double> %.sroa.0798.0, %.sroa.0792.0
  %19 = fadd <2 x double> %.sroa.0786.0, %.sroa.0780.0
  %20 = fadd <2 x double> %18, %19
  %21 = fadd <2 x double> %.sroa.0774.0, %.sroa.0768.0
  %22 = fadd <2 x double> %.sroa.0762.0, %.sroa.0756.0.copyload757
  %23 = fadd <2 x double> %21, %22
  %24 = fadd <2 x double> %20, %23
  %res.i900 = shufflevector <2 x double> %24, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i901 = shufflevector <2 x double> %24, <2 x double> poison, <1 x i32> <i32 1>
  %25 = fadd <1 x double> %res.i900, %res.i901
  %26 = extractelement <1 x double> %25, i64 0
  %27 = fadd <2 x double> %.sroa.0801.0, %.sroa.0795.0
  %28 = fadd <2 x double> %.sroa.0789.0, %.sroa.0783.0
  %29 = fadd <2 x double> %27, %28
  %30 = fadd <2 x double> %.sroa.0777.0, %.sroa.0771.0
  %31 = fadd <2 x double> %.sroa.0765.0, %.sroa.0759.0.copyload760
  %32 = fadd <2 x double> %30, %31
  %33 = fadd <2 x double> %29, %32
  %res.i898 = shufflevector <2 x double> %33, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i899 = shufflevector <2 x double> %33, <2 x double> poison, <1 x i32> <i32 1>
  %34 = fadd <1 x double> %res.i898, %res.i899
  %35 = extractelement <1 x double> %34, i64 0
  %36 = fadd double %35, %value_phi121.lcssa
  %37 = fadd double %26, %value_phi122.lcssa
  store double %36, ptr %sret_return, align 8
  %"new::Complex.sroa.2.0.sret_return.sroa_idx" = getelementptr inbounds i8, ptr %sret_return, i64 8
  store double %37, ptr %"new::Complex.sroa.2.0.sret_return.sroa_idx", align 8
  ret void

pass:                                             ; preds = %guard_pass628, %L723
  %.sroa.0765.0 = phi <2 x double> [ %185, %guard_pass628 ], [ %"[7]_ptr.unbox", %L723 ]
  %.sroa.0762.0 = phi <2 x double> [ %188, %guard_pass628 ], [ %"[7]_ptr45.unbox", %L723 ]
  %38 = add nsw i64 %"n::Int64", 1
  %39 = sub i64 %38, %value_phi
  %40 = sdiv i64 %39, 2
  %41 = shl nsw i64 %40, 1
  %42 = add i64 %41, %value_phi
  %.not910911 = icmp sgt i64 %42, %"n::Int64"
  br i1 %.not910911, label %L954, label %L952.lr.ph

L952.lr.ph:                                       ; preds = %pass
  %memoryref_data = load ptr, ptr %"x::Array", align 8
  %memoryref_data130 = load ptr, ptr %"y::Array", align 8
  br label %L952

guard_exit334:                                    ; preds = %L35
  %43 = load ptr, ptr %"x::Array", align 8
  %44 = shl i64 %value_phi, 4
  %45 = getelementptr i8, ptr %43, i64 %44
  %46 = getelementptr i8, ptr %45, i64 -16
  %res.i = load <4 x double>, ptr %46, align 8
  %res.i803 = shufflevector <4 x double> %res.i, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i804 = shufflevector <4 x double> %res.i, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %47 = load ptr, ptr %"y::Array", align 8
  %48 = getelementptr i8, ptr %47, i64 %44
  %49 = getelementptr i8, ptr %48, i64 -16
  %res.i805 = load <4 x double>, ptr %49, align 8
  %res.i806 = shufflevector <4 x double> %res.i805, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i807 = shufflevector <4 x double> %res.i805, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %50 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i803, <2 x double> %res.i806, <2 x double> %.unbox)
  %51 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i804, <2 x double> %res.i807, <2 x double> %50)
  %52 = fneg <2 x double> %res.i804
  %53 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i803, <2 x double> %res.i807, <2 x double> %.unbox18)
  %54 = call <2 x double> @llvm.fma.v2f64(<2 x double> %52, <2 x double> %res.i806, <2 x double> %53)
  %55 = getelementptr i8, ptr %45, i64 16
  %res.i808 = load <4 x double>, ptr %55, align 8
  %res.i809 = shufflevector <4 x double> %res.i808, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i810 = shufflevector <4 x double> %res.i808, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %56 = getelementptr i8, ptr %48, i64 16
  %res.i811 = load <4 x double>, ptr %56, align 8
  %res.i812 = shufflevector <4 x double> %res.i811, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i813 = shufflevector <4 x double> %res.i811, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %57 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i809, <2 x double> %res.i812, <2 x double> %"[2]_ptr.unbox")
  %58 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i810, <2 x double> %res.i813, <2 x double> %57)
  %59 = fneg <2 x double> %res.i810
  %60 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i809, <2 x double> %res.i813, <2 x double> %"[2]_ptr20.unbox")
  %61 = call <2 x double> @llvm.fma.v2f64(<2 x double> %59, <2 x double> %res.i812, <2 x double> %60)
  %62 = getelementptr i8, ptr %45, i64 48
  %res.i814 = load <4 x double>, ptr %62, align 8
  %res.i815 = shufflevector <4 x double> %res.i814, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i816 = shufflevector <4 x double> %res.i814, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %63 = getelementptr i8, ptr %48, i64 48
  %res.i817 = load <4 x double>, ptr %63, align 8
  %res.i818 = shufflevector <4 x double> %res.i817, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i819 = shufflevector <4 x double> %res.i817, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %64 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i815, <2 x double> %res.i818, <2 x double> %"[3]_ptr.unbox")
  %65 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i816, <2 x double> %res.i819, <2 x double> %64)
  %66 = fneg <2 x double> %res.i816
  %67 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i815, <2 x double> %res.i819, <2 x double> %"[3]_ptr25.unbox")
  %68 = call <2 x double> @llvm.fma.v2f64(<2 x double> %66, <2 x double> %res.i818, <2 x double> %67)
  %69 = getelementptr i8, ptr %45, i64 80
  %res.i820 = load <4 x double>, ptr %69, align 8
  %res.i821 = shufflevector <4 x double> %res.i820, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i822 = shufflevector <4 x double> %res.i820, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %70 = getelementptr i8, ptr %48, i64 80
  %res.i823 = load <4 x double>, ptr %70, align 8
  %res.i824 = shufflevector <4 x double> %res.i823, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i825 = shufflevector <4 x double> %res.i823, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %71 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i821, <2 x double> %res.i824, <2 x double> %"[4]_ptr.unbox")
  %72 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i822, <2 x double> %res.i825, <2 x double> %71)
  %73 = fneg <2 x double> %res.i822
  %74 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i821, <2 x double> %res.i825, <2 x double> %"[4]_ptr30.unbox")
  %75 = call <2 x double> @llvm.fma.v2f64(<2 x double> %73, <2 x double> %res.i824, <2 x double> %74)
  %76 = getelementptr i8, ptr %45, i64 112
  %res.i826 = load <4 x double>, ptr %76, align 8
  %res.i827 = shufflevector <4 x double> %res.i826, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i828 = shufflevector <4 x double> %res.i826, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %77 = getelementptr i8, ptr %48, i64 112
  %res.i829 = load <4 x double>, ptr %77, align 8
  %res.i830 = shufflevector <4 x double> %res.i829, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i831 = shufflevector <4 x double> %res.i829, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %78 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i827, <2 x double> %res.i830, <2 x double> %"[5]_ptr.unbox")
  %79 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i828, <2 x double> %res.i831, <2 x double> %78)
  %80 = fneg <2 x double> %res.i828
  %81 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i827, <2 x double> %res.i831, <2 x double> %"[5]_ptr35.unbox")
  %82 = call <2 x double> @llvm.fma.v2f64(<2 x double> %80, <2 x double> %res.i830, <2 x double> %81)
  %83 = getelementptr i8, ptr %45, i64 144
  %res.i832 = load <4 x double>, ptr %83, align 8
  %res.i833 = shufflevector <4 x double> %res.i832, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i834 = shufflevector <4 x double> %res.i832, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %84 = getelementptr i8, ptr %48, i64 144
  %res.i835 = load <4 x double>, ptr %84, align 8
  %res.i836 = shufflevector <4 x double> %res.i835, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i837 = shufflevector <4 x double> %res.i835, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %85 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i833, <2 x double> %res.i836, <2 x double> %"[6]_ptr.unbox")
  %86 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i834, <2 x double> %res.i837, <2 x double> %85)
  %87 = fneg <2 x double> %res.i834
  %88 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i833, <2 x double> %res.i837, <2 x double> %"[6]_ptr40.unbox")
  %89 = call <2 x double> @llvm.fma.v2f64(<2 x double> %87, <2 x double> %res.i836, <2 x double> %88)
  %90 = getelementptr i8, ptr %45, i64 176
  %res.i838 = load <4 x double>, ptr %90, align 8
  %res.i839 = shufflevector <4 x double> %res.i838, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i840 = shufflevector <4 x double> %res.i838, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %91 = getelementptr i8, ptr %48, i64 176
  %res.i841 = load <4 x double>, ptr %91, align 8
  %res.i842 = shufflevector <4 x double> %res.i841, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i843 = shufflevector <4 x double> %res.i841, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %92 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i839, <2 x double> %res.i842, <2 x double> %"[7]_ptr.unbox")
  %93 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i840, <2 x double> %res.i843, <2 x double> %92)
  %94 = fneg <2 x double> %res.i840
  %95 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i839, <2 x double> %res.i843, <2 x double> %"[7]_ptr45.unbox")
  %96 = call <2 x double> @llvm.fma.v2f64(<2 x double> %94, <2 x double> %res.i842, <2 x double> %95)
  %97 = getelementptr i8, ptr %45, i64 208
  %res.i844 = load <4 x double>, ptr %97, align 8
  %res.i845 = shufflevector <4 x double> %res.i844, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i846 = shufflevector <4 x double> %res.i844, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %98 = getelementptr i8, ptr %48, i64 208
  %res.i847 = load <4 x double>, ptr %98, align 8
  %res.i848 = shufflevector <4 x double> %res.i847, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i849 = shufflevector <4 x double> %res.i847, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %"[8]_ptr.unbox" = load <2 x double>, ptr %"[8]_ptr", align 16
  %99 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i845, <2 x double> %res.i848, <2 x double> %"[8]_ptr.unbox")
  %100 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i846, <2 x double> %res.i849, <2 x double> %99)
  %101 = fneg <2 x double> %res.i846
  %"[8]_ptr50.unbox" = load <2 x double>, ptr %"[8]_ptr50", align 16
  %102 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i845, <2 x double> %res.i849, <2 x double> %"[8]_ptr50.unbox")
  %103 = call <2 x double> @llvm.fma.v2f64(<2 x double> %101, <2 x double> %res.i848, <2 x double> %102)
  %104 = add i64 %value_phi, 16
  br label %L35

guard_pass508:                                    ; preds = %L456
  %105 = load ptr, ptr %"x::Array", align 8
  %106 = shl i64 %value_phi, 4
  %107 = getelementptr i8, ptr %105, i64 %106
  %108 = getelementptr i8, ptr %107, i64 -16
  %res.i850 = load <4 x double>, ptr %108, align 8
  %res.i851 = shufflevector <4 x double> %res.i850, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i852 = shufflevector <4 x double> %res.i850, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %109 = load ptr, ptr %"y::Array", align 8
  %110 = getelementptr i8, ptr %109, i64 %106
  %111 = getelementptr i8, ptr %110, i64 -16
  %res.i853 = load <4 x double>, ptr %111, align 8
  %res.i854 = shufflevector <4 x double> %res.i853, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i855 = shufflevector <4 x double> %res.i853, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %112 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i851, <2 x double> %res.i854, <2 x double> %.unbox)
  %113 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i852, <2 x double> %res.i855, <2 x double> %112)
  %114 = fneg <2 x double> %res.i852
  %115 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i851, <2 x double> %res.i855, <2 x double> %.unbox18)
  %116 = call <2 x double> @llvm.fma.v2f64(<2 x double> %114, <2 x double> %res.i854, <2 x double> %115)
  br label %L498

guard_pass528:                                    ; preds = %L498
  %117 = load ptr, ptr %"x::Array", align 8
  %118 = shl i64 %value_phi, 4
  %119 = getelementptr i8, ptr %117, i64 %118
  %120 = getelementptr i8, ptr %119, i64 16
  %res.i856 = load <4 x double>, ptr %120, align 8
  %res.i857 = shufflevector <4 x double> %res.i856, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i858 = shufflevector <4 x double> %res.i856, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %121 = load ptr, ptr %"y::Array", align 8
  %122 = getelementptr i8, ptr %121, i64 %118
  %123 = getelementptr i8, ptr %122, i64 16
  %res.i859 = load <4 x double>, ptr %123, align 8
  %res.i860 = shufflevector <4 x double> %res.i859, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i861 = shufflevector <4 x double> %res.i859, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %124 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i857, <2 x double> %res.i860, <2 x double> %"[2]_ptr.unbox")
  %125 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i858, <2 x double> %res.i861, <2 x double> %124)
  %126 = fneg <2 x double> %res.i858
  %127 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i857, <2 x double> %res.i861, <2 x double> %"[2]_ptr20.unbox")
  %128 = call <2 x double> @llvm.fma.v2f64(<2 x double> %126, <2 x double> %res.i860, <2 x double> %127)
  br label %L543

guard_pass548:                                    ; preds = %L543
  %129 = load ptr, ptr %"x::Array", align 8
  %130 = shl i64 %value_phi, 4
  %131 = getelementptr i8, ptr %129, i64 %130
  %132 = getelementptr i8, ptr %131, i64 48
  %res.i862 = load <4 x double>, ptr %132, align 8
  %res.i863 = shufflevector <4 x double> %res.i862, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i864 = shufflevector <4 x double> %res.i862, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %133 = load ptr, ptr %"y::Array", align 8
  %134 = getelementptr i8, ptr %133, i64 %130
  %135 = getelementptr i8, ptr %134, i64 48
  %res.i865 = load <4 x double>, ptr %135, align 8
  %res.i866 = shufflevector <4 x double> %res.i865, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i867 = shufflevector <4 x double> %res.i865, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %136 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i863, <2 x double> %res.i866, <2 x double> %"[3]_ptr.unbox")
  %137 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i864, <2 x double> %res.i867, <2 x double> %136)
  %138 = fneg <2 x double> %res.i864
  %139 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i863, <2 x double> %res.i867, <2 x double> %"[3]_ptr25.unbox")
  %140 = call <2 x double> @llvm.fma.v2f64(<2 x double> %138, <2 x double> %res.i866, <2 x double> %139)
  br label %L588

guard_pass568:                                    ; preds = %L588
  %141 = load ptr, ptr %"x::Array", align 8
  %142 = shl i64 %value_phi, 4
  %143 = getelementptr i8, ptr %141, i64 %142
  %144 = getelementptr i8, ptr %143, i64 80
  %res.i868 = load <4 x double>, ptr %144, align 8
  %res.i869 = shufflevector <4 x double> %res.i868, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i870 = shufflevector <4 x double> %res.i868, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %145 = load ptr, ptr %"y::Array", align 8
  %146 = getelementptr i8, ptr %145, i64 %142
  %147 = getelementptr i8, ptr %146, i64 80
  %res.i871 = load <4 x double>, ptr %147, align 8
  %res.i872 = shufflevector <4 x double> %res.i871, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i873 = shufflevector <4 x double> %res.i871, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %148 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i869, <2 x double> %res.i872, <2 x double> %"[4]_ptr.unbox")
  %149 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i870, <2 x double> %res.i873, <2 x double> %148)
  %150 = fneg <2 x double> %res.i870
  %151 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i869, <2 x double> %res.i873, <2 x double> %"[4]_ptr30.unbox")
  %152 = call <2 x double> @llvm.fma.v2f64(<2 x double> %150, <2 x double> %res.i872, <2 x double> %151)
  br label %L633

guard_pass588:                                    ; preds = %L633
  %153 = load ptr, ptr %"x::Array", align 8
  %154 = shl i64 %value_phi, 4
  %155 = getelementptr i8, ptr %153, i64 %154
  %156 = getelementptr i8, ptr %155, i64 112
  %res.i874 = load <4 x double>, ptr %156, align 8
  %res.i875 = shufflevector <4 x double> %res.i874, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i876 = shufflevector <4 x double> %res.i874, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %157 = load ptr, ptr %"y::Array", align 8
  %158 = getelementptr i8, ptr %157, i64 %154
  %159 = getelementptr i8, ptr %158, i64 112
  %res.i877 = load <4 x double>, ptr %159, align 8
  %res.i878 = shufflevector <4 x double> %res.i877, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i879 = shufflevector <4 x double> %res.i877, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %160 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i875, <2 x double> %res.i878, <2 x double> %"[5]_ptr.unbox")
  %161 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i876, <2 x double> %res.i879, <2 x double> %160)
  %162 = fneg <2 x double> %res.i876
  %163 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i875, <2 x double> %res.i879, <2 x double> %"[5]_ptr35.unbox")
  %164 = call <2 x double> @llvm.fma.v2f64(<2 x double> %162, <2 x double> %res.i878, <2 x double> %163)
  br label %L678

guard_pass608:                                    ; preds = %L678
  %165 = load ptr, ptr %"x::Array", align 8
  %166 = shl i64 %value_phi, 4
  %167 = getelementptr i8, ptr %165, i64 %166
  %168 = getelementptr i8, ptr %167, i64 144
  %res.i880 = load <4 x double>, ptr %168, align 8
  %res.i881 = shufflevector <4 x double> %res.i880, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i882 = shufflevector <4 x double> %res.i880, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %169 = load ptr, ptr %"y::Array", align 8
  %170 = getelementptr i8, ptr %169, i64 %166
  %171 = getelementptr i8, ptr %170, i64 144
  %res.i883 = load <4 x double>, ptr %171, align 8
  %res.i884 = shufflevector <4 x double> %res.i883, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i885 = shufflevector <4 x double> %res.i883, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %172 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i881, <2 x double> %res.i884, <2 x double> %"[6]_ptr.unbox")
  %173 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i882, <2 x double> %res.i885, <2 x double> %172)
  %174 = fneg <2 x double> %res.i882
  %175 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i881, <2 x double> %res.i885, <2 x double> %"[6]_ptr40.unbox")
  %176 = call <2 x double> @llvm.fma.v2f64(<2 x double> %174, <2 x double> %res.i884, <2 x double> %175)
  br label %L723

guard_pass628:                                    ; preds = %L723
  %177 = load ptr, ptr %"x::Array", align 8
  %178 = shl i64 %value_phi, 4
  %179 = getelementptr i8, ptr %177, i64 %178
  %180 = getelementptr i8, ptr %179, i64 176
  %res.i886 = load <4 x double>, ptr %180, align 8
  %res.i887 = shufflevector <4 x double> %res.i886, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i888 = shufflevector <4 x double> %res.i886, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %181 = load ptr, ptr %"y::Array", align 8
  %182 = getelementptr i8, ptr %181, i64 %178
  %183 = getelementptr i8, ptr %182, i64 176
  %res.i889 = load <4 x double>, ptr %183, align 8
  %res.i890 = shufflevector <4 x double> %res.i889, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i891 = shufflevector <4 x double> %res.i889, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %184 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i887, <2 x double> %res.i890, <2 x double> %"[7]_ptr.unbox")
  %185 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i888, <2 x double> %res.i891, <2 x double> %184)
  %186 = fneg <2 x double> %res.i888
  %187 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i887, <2 x double> %res.i891, <2 x double> %"[7]_ptr45.unbox")
  %188 = call <2 x double> @llvm.fma.v2f64(<2 x double> %186, <2 x double> %res.i890, <2 x double> %187)
  br label %pass
}
