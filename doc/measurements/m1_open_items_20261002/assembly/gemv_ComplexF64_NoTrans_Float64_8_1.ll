; Function Signature: gemv_kernel!(InnerBLAS.Vectorized{8, 1}, InnerBLAS.UnitStride, InnerBLAS.NoTrans, Float64, Array{Base.Complex{Float64}, 2}, Array{Base.Complex{Float64}, 1}, Float64, Array{Base.Complex{Float64}, 1}, Int64, Int64, Nothing)
; Function Attrs: noinline
define void @"julia_gemv_kernel!_4406"(double %"\CE\B1::Float64", ptr noundef nonnull align 8 dereferenceable(32) %"A::Array", ptr noundef nonnull align 8 dereferenceable(24) %"x::Array", double %"\CE\B2::Float64", ptr noundef nonnull align 8 dereferenceable(24) %"y::Array", i64 signext %"m::Int64", i64 signext %"n::Int64") #0 {
top:
  %0 = icmp sgt i64 %"m::Int64", 4611686018427387903
  br i1 %0, label %L4, label %L6

L4:                                               ; preds = %top
  call void @j_throw_vectorized_length_4559(ptr nonnull @"jl_sym#gemv!#4560.jit", i64 signext %"m::Int64") #10
  unreachable

L6:                                               ; preds = %top
  %1 = icmp sgt i64 %"n::Int64", 4611686018427387903
  br i1 %1, label %L9, label %L11

L9:                                               ; preds = %L6
  call void @j_throw_vectorized_length_4559(ptr nonnull @"jl_sym#gemv!#4560.jit", i64 signext %"n::Int64") #10
  unreachable

L11:                                              ; preds = %L6
  %2 = load ptr, ptr %"A::Array", align 8
  %"A::Array.size_ptr" = getelementptr inbounds i8, ptr %"A::Array", i64 16
  %"A::Array.size.sroa.0.0.copyload" = load i64, ptr %"A::Array.size_ptr", align 8
  %3 = shl i64 %"m::Int64", 4
  %4 = mul i64 %3, %"n::Int64"
  %5 = icmp slt i64 %4, 1048576
  %6 = fcmp une double %"\CE\B2::Float64", 0.000000e+00
  %or.cond = select i1 %5, i1 true, i1 %6
  %7 = load ptr, ptr %"x::Array", align 8
  %8 = load ptr, ptr %"y::Array", align 8
  %.not261302 = icmp slt i64 %"m::Int64", 8
  br i1 %or.cond, label %L537, label %L25

L25:                                              ; preds = %L11
  br i1 %.not261302, label %L53.preheader, label %L39.lr.ph

L39.lr.ph:                                        ; preds = %L25
  %invariant.gep = getelementptr i8, ptr %8, i64 -16
  br label %L39

L53.preheader:                                    ; preds = %L39, %L25
  %value_phi.lcssa = phi i64 [ 1, %L25 ], [ %11, %L39 ]
  %9 = add i64 %value_phi.lcssa, 7
  %.not252278 = icmp sgt i64 %9, %"m::Int64"
  br i1 %.not252278, label %L71, label %L58.lr.ph

L58.lr.ph:                                        ; preds = %L53.preheader
  %invariant.gep305 = getelementptr i8, ptr %8, i64 -16
  br label %L58

L39:                                              ; preds = %L39, %L39.lr.ph
  %value_phi277 = phi i64 [ 1, %L39.lr.ph ], [ %11, %L39 ]
  %10 = shl i64 %value_phi277, 4
  %gep = getelementptr i8, ptr %invariant.gep, i64 %10
  store <16 x double> zeroinitializer, ptr %gep, align 8
  %11 = add i64 %value_phi277, 8
  %12 = add i64 %value_phi277, 15
  %.not = icmp sgt i64 %12, %"m::Int64"
  br i1 %.not, label %L53.preheader, label %L39

L58:                                              ; preds = %L58, %L58.lr.ph
  %value_phi1279 = phi i64 [ %value_phi.lcssa, %L58.lr.ph ], [ %14, %L58 ]
  %13 = shl i64 %value_phi1279, 4
  %gep306 = getelementptr i8, ptr %invariant.gep305, i64 %13
  store <16 x double> zeroinitializer, ptr %gep306, align 8
  %14 = add i64 %value_phi1279, 8
  %15 = add i64 %value_phi1279, 15
  %.not252 = icmp sgt i64 %15, %"m::Int64"
  br i1 %.not252, label %L71, label %L58

L71:                                              ; preds = %L58, %L53.preheader
  %value_phi1.lcssa = phi i64 [ %value_phi.lcssa, %L53.preheader ], [ %14, %L58 ]
  %16 = add nsw i64 %"m::Int64", 1
  %17 = sub i64 %16, %value_phi1.lcssa
  %18 = icmp slt i64 %17, 4
  br i1 %18, label %L87, label %L75

L75:                                              ; preds = %L71
  %19 = shl i64 %value_phi1.lcssa, 4
  %20 = getelementptr i8, ptr %8, i64 %19
  %21 = getelementptr i8, ptr %20, i64 -16
  store <8 x double> zeroinitializer, ptr %21, align 8
  %22 = add i64 %value_phi1.lcssa, 4
  %23 = sub i64 %"m::Int64", %value_phi1.lcssa
  %.pre319 = add i64 %23, -3
  br label %L87

L87:                                              ; preds = %L75, %L71
  %.pre-phi = phi i64 [ %17, %L71 ], [ %.pre319, %L75 ]
  %value_phi2 = phi i64 [ %value_phi1.lcssa, %L71 ], [ %22, %L75 ]
  %24 = icmp slt i64 %.pre-phi, 2
  br i1 %24, label %L104, label %L92

L92:                                              ; preds = %L87
  %25 = shl i64 %value_phi2, 4
  %26 = getelementptr i8, ptr %8, i64 %25
  %27 = getelementptr i8, ptr %26, i64 -16
  store <4 x double> zeroinitializer, ptr %27, align 8
  %28 = add i64 %value_phi2, 2
  br label %L104

L104:                                             ; preds = %L92, %L87
  %value_phi3 = phi i64 [ %28, %L92 ], [ %value_phi2, %L87 ]
  %29 = sub i64 %"m::Int64", %value_phi3
  %30 = icmp ugt i64 %29, 9223372036854775806
  br i1 %30, label %L115, label %L109

L109:                                             ; preds = %L104
  %pointerset_idx = shl i64 %value_phi3, 4
  %31 = getelementptr i8, ptr %8, i64 %pointerset_idx
  %pointerset_ptr = getelementptr i8, ptr %31, i64 -16
  call void @llvm.memset.p0.i64(ptr noundef nonnull align 1 dereferenceable(16) %pointerset_ptr, i8 0, i64 16, i1 false)
  br label %L115

L115:                                             ; preds = %L109, %L104
  %.not253286 = icmp slt i64 %"n::Int64", 1
  br i1 %.not253286, label %L242.preheader, label %L121.lr.ph

L121.lr.ph:                                       ; preds = %L115
  %invariant.gep307 = getelementptr i8, ptr %8, i64 -16
  br label %L121

L242.preheader:                                   ; preds = %L240, %L115
  %value_phi4.lcssa = phi i64 [ 1, %L115 ], [ %65, %L240 ]
  %.not256294 = icmp sgt i64 %value_phi4.lcssa, %"n::Int64"
  br i1 %.not256294, label %L367.preheader, label %L245.lr.ph

L245.lr.ph:                                       ; preds = %L242.preheader
  %invariant.gep309 = getelementptr i8, ptr %8, i64 -16
  br label %L245

L121:                                             ; preds = %L240, %L121.lr.ph
  %value_phi4287 = phi i64 [ 1, %L121.lr.ph ], [ %65, %L240 ]
  %32 = getelementptr [2 x double], ptr %7, i64 %value_phi4287
  %33 = getelementptr [2 x double], ptr %32, i64 -1
  %pointerref.sroa.0.0.copyload = load double, ptr %33, align 1
  %34 = insertelement <8 x double> poison, double %pointerref.sroa.0.0.copyload, i64 0
  %res.i = shufflevector <8 x double> %34, <8 x double> poison, <8 x i32> zeroinitializer
  %pointerref6.sroa.1.0..sroa_idx = getelementptr [2 x double], ptr %32, i64 -1, i64 1
  %pointerref6.sroa.1.0.copyload = load double, ptr %pointerref6.sroa.1.0..sroa_idx, align 1
  %35 = insertelement <8 x double> poison, double %pointerref6.sroa.1.0.copyload, i64 0
  %res.i165 = shufflevector <8 x double> %35, <8 x double> poison, <8 x i32> zeroinitializer
  br i1 %.not261302, label %L177.preheader, label %L136.lr.ph

L136.lr.ph:                                       ; preds = %L121
  %36 = add i64 %value_phi4287, 1152921504606846975
  %37 = mul i64 %36, %"A::Array.size.sroa.0.0.copyload"
  %38 = add i64 %37, 1152921504606846975
  br label %L136

L177.preheader:                                   ; preds = %L136, %L121
  %value_phi7.lcssa = phi i64 [ 1, %L121 ], [ %51, %L136 ]
  %.not255284 = icmp sgt i64 %value_phi7.lcssa, %"m::Int64"
  br i1 %.not255284, label %L240, label %L234.lr.ph

L234.lr.ph:                                       ; preds = %L177.preheader
  %39 = add i64 %value_phi4287, 1152921504606846975
  %40 = mul i64 %39, %"A::Array.size.sroa.0.0.copyload"
  %41 = add i64 %40, 1152921504606846975
  br label %L234

L136:                                             ; preds = %L136, %L136.lr.ph
  %value_phi7282 = phi i64 [ 1, %L136.lr.ph ], [ %51, %L136 ]
  %42 = shl i64 %value_phi7282, 4
  %gep308 = getelementptr i8, ptr %invariant.gep307, i64 %42
  %res.i166 = load <16 x double>, ptr %gep308, align 8
  %res.i167 = shufflevector <16 x double> %res.i166, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i168 = shufflevector <16 x double> %res.i166, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %43 = add i64 %38, %value_phi7282
  %44 = shl i64 %43, 4
  %45 = getelementptr i8, ptr %2, i64 %44
  %res.i169 = load <16 x double>, ptr %45, align 8
  %res.i170 = shufflevector <16 x double> %res.i169, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i171 = shufflevector <16 x double> %res.i169, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %46 = fneg <8 x double> %res.i171
  %47 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i170, <8 x double> %res.i, <8 x double> %res.i167)
  %48 = call <8 x double> @llvm.fma.v8f64(<8 x double> %46, <8 x double> %res.i165, <8 x double> %47)
  %49 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i170, <8 x double> %res.i165, <8 x double> %res.i168)
  %50 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i171, <8 x double> %res.i, <8 x double> %49)
  %res.i172 = shufflevector <8 x double> %48, <8 x double> %50, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  store <16 x double> %res.i172, ptr %gep308, align 8
  %51 = add i64 %value_phi7282, 8
  %52 = add i64 %value_phi7282, 15
  %.not254 = icmp sgt i64 %52, %"m::Int64"
  br i1 %.not254, label %L177.preheader, label %L136

L234:                                             ; preds = %L234, %L234.lr.ph
  %value_phi8285 = phi i64 [ %value_phi7.lcssa, %L234.lr.ph ], [ %64, %L234 ]
  %53 = getelementptr [2 x double], ptr %8, i64 %value_phi8285
  %pointerref10.sroa.3.0..sroa_idx = getelementptr [2 x double], ptr %53, i64 -1, i64 1
  %pointerref10.sroa.3.0.copyload = load double, ptr %pointerref10.sroa.3.0..sroa_idx, align 1
  %54 = add i64 %41, %value_phi8285
  %55 = shl i64 %54, 4
  %56 = getelementptr i8, ptr %2, i64 %55
  %pointerref11.sroa.0.0.copyload = load double, ptr %56, align 1
  %pointerref11.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %56, i64 8
  %pointerref11.sroa.5.0.copyload = load double, ptr %pointerref11.sroa.5.0..sroa_idx, align 1
  %pointerref13.sroa.0.0.copyload = load double, ptr %33, align 1
  %pointerref13.sroa.5.0.copyload = load double, ptr %pointerref6.sroa.1.0..sroa_idx, align 1
  %57 = fneg double %pointerref11.sroa.5.0.copyload
  %58 = getelementptr [2 x double], ptr %53, i64 -1
  %pointerref10.sroa.0.0.copyload = load double, ptr %58, align 1
  %59 = call double @llvm.fma.f64(double %pointerref11.sroa.0.0.copyload, double %pointerref13.sroa.0.0.copyload, double %pointerref10.sroa.0.0.copyload)
  %60 = call double @llvm.fma.f64(double %57, double %pointerref13.sroa.5.0.copyload, double %59)
  %61 = call double @llvm.fma.f64(double %pointerref11.sroa.0.0.copyload, double %pointerref13.sroa.5.0.copyload, double %pointerref10.sroa.3.0.copyload)
  %62 = call double @llvm.fma.f64(double %pointerref11.sroa.5.0.copyload, double %pointerref13.sroa.0.0.copyload, double %61)
  %pointerset_idx22 = shl i64 %value_phi8285, 4
  %63 = getelementptr i8, ptr %8, i64 %pointerset_idx22
  %pointerset_ptr24 = getelementptr i8, ptr %63, i64 -16
  store double %60, ptr %pointerset_ptr24, align 1
  %"new::Complex.sroa.2.0.pointerset_ptr24.sroa_idx" = getelementptr i8, ptr %63, i64 -8
  store double %62, ptr %"new::Complex.sroa.2.0.pointerset_ptr24.sroa_idx", align 1
  %64 = add i64 %value_phi8285, 1
  %.not255 = icmp sgt i64 %64, %"m::Int64"
  br i1 %.not255, label %L240, label %L234

L240:                                             ; preds = %L234, %L177.preheader
  %65 = add i64 %value_phi4287, 1
  %.not253 = icmp sgt i64 %65, %"n::Int64"
  br i1 %.not253, label %L242.preheader, label %L121

L367.preheader:                                   ; preds = %L364, %L242.preheader
  br i1 %.not261302, label %L399.preheader, label %L372.lr.ph

L372.lr.ph:                                       ; preds = %L367.preheader
  %invariant.gep311 = getelementptr i8, ptr %8, i64 -16
  %66 = insertelement <8 x double> poison, double %"\CE\B1::Float64", i64 0
  %res.i185 = shufflevector <8 x double> %66, <8 x double> poison, <8 x i32> zeroinitializer
  br label %L372

L245:                                             ; preds = %L364, %L245.lr.ph
  %value_phi34295 = phi i64 [ %value_phi4.lcssa, %L245.lr.ph ], [ %100, %L364 ]
  %67 = getelementptr [2 x double], ptr %7, i64 %value_phi34295
  %68 = getelementptr [2 x double], ptr %67, i64 -1
  %pointerref36.sroa.0.0.copyload = load double, ptr %68, align 1
  %69 = insertelement <8 x double> poison, double %pointerref36.sroa.0.0.copyload, i64 0
  %res.i173 = shufflevector <8 x double> %69, <8 x double> poison, <8 x i32> zeroinitializer
  %pointerref38.sroa.1.0..sroa_idx = getelementptr [2 x double], ptr %67, i64 -1, i64 1
  %pointerref38.sroa.1.0.copyload = load double, ptr %pointerref38.sroa.1.0..sroa_idx, align 1
  %70 = insertelement <8 x double> poison, double %pointerref38.sroa.1.0.copyload, i64 0
  %res.i174 = shufflevector <8 x double> %70, <8 x double> poison, <8 x i32> zeroinitializer
  br i1 %.not261302, label %L301.preheader, label %L260.lr.ph

L260.lr.ph:                                       ; preds = %L245
  %71 = add i64 %value_phi34295, 1152921504606846975
  %72 = mul i64 %71, %"A::Array.size.sroa.0.0.copyload"
  %73 = add i64 %72, 1152921504606846975
  br label %L260

L301.preheader:                                   ; preds = %L260, %L245
  %value_phi39.lcssa = phi i64 [ 1, %L245 ], [ %86, %L260 ]
  %.not258292 = icmp sgt i64 %value_phi39.lcssa, %"m::Int64"
  br i1 %.not258292, label %L364, label %L358.lr.ph

L358.lr.ph:                                       ; preds = %L301.preheader
  %74 = add i64 %value_phi34295, 1152921504606846975
  %75 = mul i64 %74, %"A::Array.size.sroa.0.0.copyload"
  %76 = add i64 %75, 1152921504606846975
  br label %L358

L260:                                             ; preds = %L260, %L260.lr.ph
  %value_phi39290 = phi i64 [ 1, %L260.lr.ph ], [ %86, %L260 ]
  %77 = shl i64 %value_phi39290, 4
  %gep310 = getelementptr i8, ptr %invariant.gep309, i64 %77
  %res.i175 = load <16 x double>, ptr %gep310, align 8
  %res.i176 = shufflevector <16 x double> %res.i175, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i177 = shufflevector <16 x double> %res.i175, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %78 = add i64 %73, %value_phi39290
  %79 = shl i64 %78, 4
  %80 = getelementptr i8, ptr %2, i64 %79
  %res.i178 = load <16 x double>, ptr %80, align 8
  %res.i179 = shufflevector <16 x double> %res.i178, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i180 = shufflevector <16 x double> %res.i178, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %81 = fneg <8 x double> %res.i180
  %82 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i179, <8 x double> %res.i173, <8 x double> %res.i176)
  %83 = call <8 x double> @llvm.fma.v8f64(<8 x double> %81, <8 x double> %res.i174, <8 x double> %82)
  %84 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i179, <8 x double> %res.i174, <8 x double> %res.i177)
  %85 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i180, <8 x double> %res.i173, <8 x double> %84)
  %res.i181 = shufflevector <8 x double> %83, <8 x double> %85, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  store <16 x double> %res.i181, ptr %gep310, align 8
  %86 = add i64 %value_phi39290, 8
  %87 = add i64 %value_phi39290, 15
  %.not257 = icmp sgt i64 %87, %"m::Int64"
  br i1 %.not257, label %L301.preheader, label %L260

L358:                                             ; preds = %L358, %L358.lr.ph
  %value_phi40293 = phi i64 [ %value_phi39.lcssa, %L358.lr.ph ], [ %99, %L358 ]
  %88 = getelementptr [2 x double], ptr %8, i64 %value_phi40293
  %pointerref42.sroa.3.0..sroa_idx = getelementptr [2 x double], ptr %88, i64 -1, i64 1
  %pointerref42.sroa.3.0.copyload = load double, ptr %pointerref42.sroa.3.0..sroa_idx, align 1
  %89 = add i64 %76, %value_phi40293
  %90 = shl i64 %89, 4
  %91 = getelementptr i8, ptr %2, i64 %90
  %pointerref43.sroa.0.0.copyload = load double, ptr %91, align 1
  %pointerref43.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %91, i64 8
  %pointerref43.sroa.5.0.copyload = load double, ptr %pointerref43.sroa.5.0..sroa_idx, align 1
  %pointerref45.sroa.0.0.copyload = load double, ptr %68, align 1
  %pointerref45.sroa.5.0.copyload = load double, ptr %pointerref38.sroa.1.0..sroa_idx, align 1
  %92 = fneg double %pointerref43.sroa.5.0.copyload
  %93 = getelementptr [2 x double], ptr %88, i64 -1
  %pointerref42.sroa.0.0.copyload = load double, ptr %93, align 1
  %94 = call double @llvm.fma.f64(double %pointerref43.sroa.0.0.copyload, double %pointerref45.sroa.0.0.copyload, double %pointerref42.sroa.0.0.copyload)
  %95 = call double @llvm.fma.f64(double %92, double %pointerref45.sroa.5.0.copyload, double %94)
  %96 = call double @llvm.fma.f64(double %pointerref43.sroa.0.0.copyload, double %pointerref45.sroa.5.0.copyload, double %pointerref42.sroa.3.0.copyload)
  %97 = call double @llvm.fma.f64(double %pointerref43.sroa.5.0.copyload, double %pointerref45.sroa.0.0.copyload, double %96)
  %pointerset_idx55 = shl i64 %value_phi40293, 4
  %98 = getelementptr i8, ptr %8, i64 %pointerset_idx55
  %pointerset_ptr57 = getelementptr i8, ptr %98, i64 -16
  store double %95, ptr %pointerset_ptr57, align 1
  %"new::Complex54.sroa.2.0.pointerset_ptr57.sroa_idx" = getelementptr i8, ptr %98, i64 -8
  store double %97, ptr %"new::Complex54.sroa.2.0.pointerset_ptr57.sroa_idx", align 1
  %99 = add i64 %value_phi40293, 1
  %.not258 = icmp sgt i64 %99, %"m::Int64"
  br i1 %.not258, label %L364, label %L358

L364:                                             ; preds = %L358, %L301.preheader
  %100 = add i64 %value_phi34295, 1
  %.not256 = icmp sgt i64 %100, %"n::Int64"
  br i1 %.not256, label %L367.preheader, label %L245

L399.preheader:                                   ; preds = %L372, %L367.preheader
  %value_phi67.lcssa = phi i64 [ 1, %L367.preheader ], [ %106, %L372 ]
  %101 = add i64 %value_phi67.lcssa, 7
  %.not260299 = icmp sgt i64 %101, %"m::Int64"
  br i1 %.not260299, label %L430, label %L404.lr.ph

L404.lr.ph:                                       ; preds = %L399.preheader
  %invariant.gep313 = getelementptr i8, ptr %8, i64 -16
  %102 = insertelement <8 x double> poison, double %"\CE\B1::Float64", i64 0
  %res.i191 = shufflevector <8 x double> %102, <8 x double> poison, <8 x i32> zeroinitializer
  br label %L404

L372:                                             ; preds = %L372, %L372.lr.ph
  %value_phi67297 = phi i64 [ 1, %L372.lr.ph ], [ %106, %L372 ]
  %103 = shl i64 %value_phi67297, 4
  %gep312 = getelementptr i8, ptr %invariant.gep311, i64 %103
  %res.i182 = load <16 x double>, ptr %gep312, align 8
  %res.i183 = shufflevector <16 x double> %res.i182, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i184 = shufflevector <16 x double> %res.i182, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %104 = fmul <8 x double> %res.i185, %res.i183
  %105 = fmul <8 x double> %res.i185, %res.i184
  %res.i187 = shufflevector <8 x double> %104, <8 x double> %105, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  store <16 x double> %res.i187, ptr %gep312, align 8
  %106 = add i64 %value_phi67297, 8
  %107 = add i64 %value_phi67297, 15
  %.not259 = icmp sgt i64 %107, %"m::Int64"
  br i1 %.not259, label %L399.preheader, label %L372

L404:                                             ; preds = %L404, %L404.lr.ph
  %value_phi68300 = phi i64 [ %value_phi67.lcssa, %L404.lr.ph ], [ %111, %L404 ]
  %108 = shl i64 %value_phi68300, 4
  %gep314 = getelementptr i8, ptr %invariant.gep313, i64 %108
  %res.i188 = load <16 x double>, ptr %gep314, align 8
  %res.i189 = shufflevector <16 x double> %res.i188, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i190 = shufflevector <16 x double> %res.i188, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %109 = fmul <8 x double> %res.i191, %res.i189
  %110 = fmul <8 x double> %res.i191, %res.i190
  %res.i193 = shufflevector <8 x double> %109, <8 x double> %110, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  store <16 x double> %res.i193, ptr %gep314, align 8
  %111 = add i64 %value_phi68300, 8
  %112 = add i64 %value_phi68300, 15
  %.not260 = icmp sgt i64 %112, %"m::Int64"
  br i1 %.not260, label %L430, label %L404

L430:                                             ; preds = %L404, %L399.preheader
  %value_phi68.lcssa = phi i64 [ %value_phi67.lcssa, %L399.preheader ], [ %111, %L404 ]
  %113 = sub i64 %16, %value_phi68.lcssa
  %114 = icmp slt i64 %113, 4
  br i1 %114, label %L459, label %L434

L434:                                             ; preds = %L430
  %115 = shl i64 %value_phi68.lcssa, 4
  %116 = getelementptr i8, ptr %8, i64 %115
  %117 = getelementptr i8, ptr %116, i64 -16
  %res.i194 = load <8 x double>, ptr %117, align 8
  %res.i195 = shufflevector <8 x double> %res.i194, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i196 = shufflevector <8 x double> %res.i194, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %118 = insertelement <4 x double> poison, double %"\CE\B1::Float64", i64 0
  %res.i197 = shufflevector <4 x double> %118, <4 x double> poison, <4 x i32> zeroinitializer
  %119 = fmul <4 x double> %res.i197, %res.i195
  %120 = fmul <4 x double> %res.i197, %res.i196
  %res.i199 = shufflevector <4 x double> %119, <4 x double> %120, <8 x i32> <i32 0, i32 4, i32 1, i32 5, i32 2, i32 6, i32 3, i32 7>
  store <8 x double> %res.i199, ptr %117, align 8
  %121 = add i64 %value_phi68.lcssa, 4
  %122 = sub i64 %"m::Int64", %value_phi68.lcssa
  %.pre321 = add i64 %122, -3
  br label %L459

L459:                                             ; preds = %L434, %L430
  %.pre-phi322 = phi i64 [ %113, %L430 ], [ %.pre321, %L434 ]
  %value_phi69 = phi i64 [ %value_phi68.lcssa, %L430 ], [ %121, %L434 ]
  %123 = icmp slt i64 %.pre-phi322, 2
  br i1 %123, label %L489, label %L464

L464:                                             ; preds = %L459
  %124 = shl i64 %value_phi69, 4
  %125 = getelementptr i8, ptr %8, i64 %124
  %126 = getelementptr i8, ptr %125, i64 -16
  %res.i200 = load <4 x double>, ptr %126, align 8
  %res.i201 = shufflevector <4 x double> %res.i200, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i202 = shufflevector <4 x double> %res.i200, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %127 = insertelement <2 x double> poison, double %"\CE\B1::Float64", i64 0
  %res.i203 = shufflevector <2 x double> %127, <2 x double> poison, <2 x i32> zeroinitializer
  %128 = fmul <2 x double> %res.i203, %res.i201
  %129 = fmul <2 x double> %res.i203, %res.i202
  %res.i205 = shufflevector <2 x double> %128, <2 x double> %129, <4 x i32> <i32 0, i32 2, i32 1, i32 3>
  store <4 x double> %res.i205, ptr %126, align 8
  %130 = add i64 %value_phi69, 2
  br label %L489

L489:                                             ; preds = %L464, %L459
  %value_phi70 = phi i64 [ %130, %L464 ], [ %value_phi69, %L459 ]
  %131 = sub i64 %"m::Int64", %value_phi70
  %132 = icmp ugt i64 %131, 9223372036854775806
  br i1 %132, label %L954, label %L523

L523:                                             ; preds = %L489
  %133 = getelementptr [2 x double], ptr %8, i64 %value_phi70
  %134 = getelementptr [2 x double], ptr %133, i64 -1
  %pointerset_idx78 = shl i64 %value_phi70, 4
  %135 = getelementptr i8, ptr %8, i64 %pointerset_idx78
  %pointerset_ptr80 = getelementptr i8, ptr %135, i64 -16
  %136 = load <2 x double>, ptr %134, align 1
  %137 = insertelement <2 x double> poison, double %"\CE\B1::Float64", i64 0
  %138 = shufflevector <2 x double> %137, <2 x double> poison, <2 x i32> zeroinitializer
  %139 = fmul <2 x double> %136, %138
  store <2 x double> %139, ptr %pointerset_ptr80, align 1
  br label %L954

L537:                                             ; preds = %L11
  br i1 %.not261302, label %L649, label %L553.lr.ph

L553.lr.ph:                                       ; preds = %L537
  %140 = icmp slt i64 %"n::Int64", 1
  %invariant.gep315 = getelementptr i8, ptr %8, i64 -16
  %141 = insertelement <8 x double> poison, double %"\CE\B2::Float64", i64 0
  %res.i217 = shufflevector <8 x double> %141, <8 x double> poison, <8 x i32> zeroinitializer
  %142 = insertelement <8 x double> poison, double %"\CE\B1::Float64", i64 0
  %res.i211 = shufflevector <8 x double> %142, <8 x double> poison, <8 x i32> zeroinitializer
  br label %L553

L553:                                             ; preds = %L630, %L553.lr.ph
  %value_phi88303 = phi i64 [ 1, %L553.lr.ph ], [ %164, %L630 ]
  br i1 %140, label %L609, label %L571.preheader

L571.preheader:                                   ; preds = %L553
  %143 = add i64 %value_phi88303, 1152921504606846975
  br label %L571

L571:                                             ; preds = %L571, %L571.preheader
  %value_phi93 = phi i64 [ %158, %L571 ], [ 1, %L571.preheader ]
  %value_phi95 = phi <8 x double> [ %157, %L571 ], [ zeroinitializer, %L571.preheader ]
  %value_phi96 = phi <8 x double> [ %155, %L571 ], [ zeroinitializer, %L571.preheader ]
  %144 = getelementptr [2 x double], ptr %7, i64 %value_phi93
  %145 = getelementptr [2 x double], ptr %144, i64 -1
  %pointerref98.sroa.0.0.copyload = load double, ptr %145, align 1
  %pointerref98.sroa.2.0..sroa_idx = getelementptr [2 x double], ptr %144, i64 -1, i64 1
  %pointerref98.sroa.2.0.copyload = load double, ptr %pointerref98.sroa.2.0..sroa_idx, align 1
  %146 = insertelement <8 x double> poison, double %pointerref98.sroa.0.0.copyload, i64 0
  %res.i206 = shufflevector <8 x double> %146, <8 x double> poison, <8 x i32> zeroinitializer
  %147 = insertelement <8 x double> poison, double %pointerref98.sroa.2.0.copyload, i64 0
  %res.i207 = shufflevector <8 x double> %147, <8 x double> poison, <8 x i32> zeroinitializer
  %148 = add nuw nsw i64 %value_phi93, 1152921504606846975
  %149 = mul i64 %148, %"A::Array.size.sroa.0.0.copyload"
  %150 = add i64 %143, %149
  %151 = shl i64 %150, 4
  %152 = getelementptr i8, ptr %2, i64 %151
  %res.i208 = load <16 x double>, ptr %152, align 8
  %res.i209 = shufflevector <16 x double> %res.i208, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i210 = shufflevector <16 x double> %res.i208, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %153 = fneg <8 x double> %res.i210
  %154 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i209, <8 x double> %res.i206, <8 x double> %value_phi96)
  %155 = call <8 x double> @llvm.fma.v8f64(<8 x double> %153, <8 x double> %res.i207, <8 x double> %154)
  %156 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i209, <8 x double> %res.i207, <8 x double> %value_phi95)
  %157 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i210, <8 x double> %res.i206, <8 x double> %156)
  %.not262.not = icmp eq i64 %value_phi93, %"n::Int64"
  %158 = add nuw nsw i64 %value_phi93, 1
  br i1 %.not262.not, label %L609, label %L571

L609:                                             ; preds = %L571, %L553
  %value_phi102 = phi <8 x double> [ zeroinitializer, %L553 ], [ %157, %L571 ]
  %value_phi103 = phi <8 x double> [ zeroinitializer, %L553 ], [ %155, %L571 ]
  %159 = shl i64 %value_phi88303, 4
  br i1 %6, label %L616, label %L630

L616:                                             ; preds = %L609
  %gep316 = getelementptr i8, ptr %invariant.gep315, i64 %159
  %res.i214 = load <16 x double>, ptr %gep316, align 8
  %res.i215 = shufflevector <16 x double> %res.i214, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i216 = shufflevector <16 x double> %res.i214, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %160 = fmul <8 x double> %res.i217, %res.i215
  %161 = fmul <8 x double> %res.i217, %res.i216
  br label %L630

L630:                                             ; preds = %L616, %L609
  %value_phi104 = phi <8 x double> [ %160, %L616 ], [ <double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00>, %L609 ]
  %value_phi105 = phi <8 x double> [ %161, %L616 ], [ <double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00>, %L609 ]
  %162 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i211, <8 x double> %value_phi103, <8 x double> %value_phi104)
  %163 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i211, <8 x double> %value_phi102, <8 x double> %value_phi105)
  %res.i213 = shufflevector <8 x double> %162, <8 x double> %163, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  %gep318 = getelementptr i8, ptr %invariant.gep315, i64 %159
  store <16 x double> %res.i213, ptr %gep318, align 8
  %164 = add i64 %value_phi88303, 8
  %165 = add i64 %value_phi88303, 15
  %.not261 = icmp sgt i64 %165, %"m::Int64"
  br i1 %.not261, label %L649, label %L553

L649:                                             ; preds = %L630, %L537
  %value_phi88.lcssa = phi i64 [ 1, %L537 ], [ %164, %L630 ]
  %166 = add i64 %value_phi88.lcssa, 3
  %.not263 = icmp sgt i64 %166, %"m::Int64"
  br i1 %.not263, label %L748, label %L653

L653:                                             ; preds = %L649
  %".n::Int64162" = call i64 @llvm.smax.i64(i64 %"n::Int64", i64 0)
  %167 = icmp slt i64 %"n::Int64", 1
  br i1 %167, label %L709, label %L671.preheader

L671.preheader:                                   ; preds = %L653
  %168 = add i64 %value_phi88.lcssa, 1152921504606846975
  br label %L671

L671:                                             ; preds = %L671, %L671.preheader
  %value_phi110 = phi i64 [ %183, %L671 ], [ 1, %L671.preheader ]
  %value_phi112 = phi <4 x double> [ %182, %L671 ], [ zeroinitializer, %L671.preheader ]
  %value_phi113 = phi <4 x double> [ %180, %L671 ], [ zeroinitializer, %L671.preheader ]
  %169 = getelementptr [2 x double], ptr %7, i64 %value_phi110
  %170 = getelementptr [2 x double], ptr %169, i64 -1
  %pointerref115.sroa.0.0.copyload = load double, ptr %170, align 1
  %pointerref115.sroa.2.0..sroa_idx = getelementptr [2 x double], ptr %169, i64 -1, i64 1
  %pointerref115.sroa.2.0.copyload = load double, ptr %pointerref115.sroa.2.0..sroa_idx, align 1
  %171 = insertelement <4 x double> poison, double %pointerref115.sroa.0.0.copyload, i64 0
  %res.i219 = shufflevector <4 x double> %171, <4 x double> poison, <4 x i32> zeroinitializer
  %172 = insertelement <4 x double> poison, double %pointerref115.sroa.2.0.copyload, i64 0
  %res.i220 = shufflevector <4 x double> %172, <4 x double> poison, <4 x i32> zeroinitializer
  %173 = add nuw i64 %value_phi110, 1152921504606846975
  %174 = mul i64 %173, %"A::Array.size.sroa.0.0.copyload"
  %175 = add i64 %168, %174
  %176 = shl i64 %175, 4
  %177 = getelementptr i8, ptr %2, i64 %176
  %res.i221 = load <8 x double>, ptr %177, align 8
  %res.i222 = shufflevector <8 x double> %res.i221, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i223 = shufflevector <8 x double> %res.i221, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %178 = fneg <4 x double> %res.i223
  %179 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i222, <4 x double> %res.i219, <4 x double> %value_phi113)
  %180 = call <4 x double> @llvm.fma.v4f64(<4 x double> %178, <4 x double> %res.i220, <4 x double> %179)
  %181 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i222, <4 x double> %res.i220, <4 x double> %value_phi112)
  %182 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i223, <4 x double> %res.i219, <4 x double> %181)
  %.not264.not = icmp eq i64 %value_phi110, %".n::Int64162"
  %183 = add nuw i64 %value_phi110, 1
  br i1 %.not264.not, label %L709, label %L671

L709:                                             ; preds = %L671, %L653
  %value_phi119 = phi <4 x double> [ zeroinitializer, %L653 ], [ %182, %L671 ]
  %value_phi120 = phi <4 x double> [ zeroinitializer, %L653 ], [ %180, %L671 ]
  %184 = shl i64 %value_phi88.lcssa, 4
  br i1 %6, label %L716, label %L730

L716:                                             ; preds = %L709
  %185 = getelementptr i8, ptr %8, i64 %184
  %186 = getelementptr i8, ptr %185, i64 -16
  %res.i247 = load <8 x double>, ptr %186, align 8
  %res.i248 = shufflevector <8 x double> %res.i247, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i249 = shufflevector <8 x double> %res.i247, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %187 = insertelement <4 x double> poison, double %"\CE\B2::Float64", i64 0
  %res.i250 = shufflevector <4 x double> %187, <4 x double> poison, <4 x i32> zeroinitializer
  %188 = fmul <4 x double> %res.i250, %res.i248
  %189 = fmul <4 x double> %res.i250, %res.i249
  br label %L730

L730:                                             ; preds = %L716, %L709
  %value_phi121 = phi <4 x double> [ %188, %L716 ], [ <double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00>, %L709 ]
  %value_phi122 = phi <4 x double> [ %189, %L716 ], [ <double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00>, %L709 ]
  %190 = insertelement <4 x double> poison, double %"\CE\B1::Float64", i64 0
  %res.i224 = shufflevector <4 x double> %190, <4 x double> poison, <4 x i32> zeroinitializer
  %191 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i224, <4 x double> %value_phi120, <4 x double> %value_phi121)
  %192 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i224, <4 x double> %value_phi119, <4 x double> %value_phi122)
  %res.i226 = shufflevector <4 x double> %191, <4 x double> %192, <8 x i32> <i32 0, i32 4, i32 1, i32 5, i32 2, i32 6, i32 3, i32 7>
  %193 = getelementptr i8, ptr %8, i64 %184
  %194 = getelementptr i8, ptr %193, i64 -16
  store <8 x double> %res.i226, ptr %194, align 8
  %195 = add i64 %value_phi88.lcssa, 4
  br label %L748

L748:                                             ; preds = %L730, %L649
  %value_phi123 = phi i64 [ %195, %L730 ], [ %value_phi88.lcssa, %L649 ]
  %196 = add i64 %value_phi123, 1
  %.not265 = icmp sgt i64 %196, %"m::Int64"
  br i1 %.not265, label %L848, label %L753

L753:                                             ; preds = %L748
  %".n::Int64163" = call i64 @llvm.smax.i64(i64 %"n::Int64", i64 0)
  %197 = icmp slt i64 %"n::Int64", 1
  br i1 %197, label %L809, label %L771.preheader

L771.preheader:                                   ; preds = %L753
  %198 = add i64 %value_phi123, 1152921504606846975
  br label %L771

L771:                                             ; preds = %L771, %L771.preheader
  %value_phi128 = phi i64 [ %213, %L771 ], [ 1, %L771.preheader ]
  %value_phi130 = phi <2 x double> [ %212, %L771 ], [ zeroinitializer, %L771.preheader ]
  %value_phi131 = phi <2 x double> [ %210, %L771 ], [ zeroinitializer, %L771.preheader ]
  %199 = getelementptr [2 x double], ptr %7, i64 %value_phi128
  %200 = getelementptr [2 x double], ptr %199, i64 -1
  %pointerref133.sroa.0.0.copyload = load double, ptr %200, align 1
  %pointerref133.sroa.2.0..sroa_idx = getelementptr [2 x double], ptr %199, i64 -1, i64 1
  %pointerref133.sroa.2.0.copyload = load double, ptr %pointerref133.sroa.2.0..sroa_idx, align 1
  %201 = insertelement <2 x double> poison, double %pointerref133.sroa.0.0.copyload, i64 0
  %res.i227 = shufflevector <2 x double> %201, <2 x double> poison, <2 x i32> zeroinitializer
  %202 = insertelement <2 x double> poison, double %pointerref133.sroa.2.0.copyload, i64 0
  %res.i228 = shufflevector <2 x double> %202, <2 x double> poison, <2 x i32> zeroinitializer
  %203 = add nuw i64 %value_phi128, 1152921504606846975
  %204 = mul i64 %203, %"A::Array.size.sroa.0.0.copyload"
  %205 = add i64 %198, %204
  %206 = shl i64 %205, 4
  %207 = getelementptr i8, ptr %2, i64 %206
  %res.i229 = load <4 x double>, ptr %207, align 8
  %res.i230 = shufflevector <4 x double> %res.i229, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i231 = shufflevector <4 x double> %res.i229, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %208 = fneg <2 x double> %res.i231
  %209 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i230, <2 x double> %res.i227, <2 x double> %value_phi131)
  %210 = call <2 x double> @llvm.fma.v2f64(<2 x double> %208, <2 x double> %res.i228, <2 x double> %209)
  %211 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i230, <2 x double> %res.i228, <2 x double> %value_phi130)
  %212 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i231, <2 x double> %res.i227, <2 x double> %211)
  %.not266.not = icmp eq i64 %value_phi128, %".n::Int64163"
  %213 = add nuw i64 %value_phi128, 1
  br i1 %.not266.not, label %L809, label %L771

L809:                                             ; preds = %L771, %L753
  %value_phi137 = phi <2 x double> [ zeroinitializer, %L753 ], [ %212, %L771 ]
  %value_phi138 = phi <2 x double> [ zeroinitializer, %L753 ], [ %210, %L771 ]
  %214 = shl i64 %value_phi123, 4
  br i1 %6, label %L816, label %L830

L816:                                             ; preds = %L809
  %215 = getelementptr i8, ptr %8, i64 %214
  %216 = getelementptr i8, ptr %215, i64 -16
  %res.i242 = load <4 x double>, ptr %216, align 8
  %res.i243 = shufflevector <4 x double> %res.i242, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i244 = shufflevector <4 x double> %res.i242, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %217 = insertelement <2 x double> poison, double %"\CE\B2::Float64", i64 0
  %res.i245 = shufflevector <2 x double> %217, <2 x double> poison, <2 x i32> zeroinitializer
  %218 = fmul <2 x double> %res.i245, %res.i243
  %219 = fmul <2 x double> %res.i245, %res.i244
  br label %L830

L830:                                             ; preds = %L816, %L809
  %value_phi139 = phi <2 x double> [ %218, %L816 ], [ <double -0.000000e+00, double -0.000000e+00>, %L809 ]
  %value_phi140 = phi <2 x double> [ %219, %L816 ], [ <double -0.000000e+00, double -0.000000e+00>, %L809 ]
  %220 = insertelement <2 x double> poison, double %"\CE\B1::Float64", i64 0
  %res.i232 = shufflevector <2 x double> %220, <2 x double> poison, <2 x i32> zeroinitializer
  %221 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i232, <2 x double> %value_phi138, <2 x double> %value_phi139)
  %222 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i232, <2 x double> %value_phi137, <2 x double> %value_phi140)
  %res.i234 = shufflevector <2 x double> %221, <2 x double> %222, <4 x i32> <i32 0, i32 2, i32 1, i32 3>
  %223 = getelementptr i8, ptr %8, i64 %214
  %224 = getelementptr i8, ptr %223, i64 -16
  store <4 x double> %res.i234, ptr %224, align 8
  %225 = add i64 %value_phi123, 2
  br label %L848

L848:                                             ; preds = %L830, %L748
  %value_phi141 = phi i64 [ %225, %L830 ], [ %value_phi123, %L748 ]
  %.not267 = icmp sgt i64 %value_phi141, %"m::Int64"
  br i1 %.not267, label %L954, label %L853

L853:                                             ; preds = %L848
  %".n::Int64164" = call i64 @llvm.smax.i64(i64 %"n::Int64", i64 0)
  %226 = icmp slt i64 %"n::Int64", 1
  br i1 %226, label %L909, label %L871.preheader

L871.preheader:                                   ; preds = %L853
  %227 = add i64 %value_phi141, 1152921504606846975
  br label %L871

L871:                                             ; preds = %L871, %L871.preheader
  %value_phi146 = phi i64 [ %242, %L871 ], [ 1, %L871.preheader ]
  %value_phi148 = phi <1 x double> [ %241, %L871 ], [ zeroinitializer, %L871.preheader ]
  %value_phi149 = phi <1 x double> [ %239, %L871 ], [ zeroinitializer, %L871.preheader ]
  %228 = getelementptr [2 x double], ptr %7, i64 %value_phi146
  %229 = getelementptr [2 x double], ptr %228, i64 -1
  %pointerref151.sroa.0.0.copyload = load double, ptr %229, align 1
  %pointerref151.sroa.2.0..sroa_idx = getelementptr [2 x double], ptr %228, i64 -1, i64 1
  %pointerref151.sroa.2.0.copyload = load double, ptr %pointerref151.sroa.2.0..sroa_idx, align 1
  %230 = insertelement <1 x double> poison, double %pointerref151.sroa.0.0.copyload, i64 0
  %231 = insertelement <1 x double> poison, double %pointerref151.sroa.2.0.copyload, i64 0
  %232 = add nuw i64 %value_phi146, 1152921504606846975
  %233 = mul i64 %232, %"A::Array.size.sroa.0.0.copyload"
  %234 = add i64 %227, %233
  %235 = shl i64 %234, 4
  %236 = getelementptr i8, ptr %2, i64 %235
  %res.i235 = load <2 x double>, ptr %236, align 8
  %res.i236 = shufflevector <2 x double> %res.i235, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i237 = shufflevector <2 x double> %res.i235, <2 x double> poison, <1 x i32> <i32 1>
  %237 = fneg <1 x double> %res.i237
  %238 = call <1 x double> @llvm.fma.v1f64(<1 x double> %res.i236, <1 x double> %230, <1 x double> %value_phi149)
  %239 = call <1 x double> @llvm.fma.v1f64(<1 x double> %237, <1 x double> %231, <1 x double> %238)
  %240 = call <1 x double> @llvm.fma.v1f64(<1 x double> %res.i236, <1 x double> %231, <1 x double> %value_phi148)
  %241 = call <1 x double> @llvm.fma.v1f64(<1 x double> %res.i237, <1 x double> %230, <1 x double> %240)
  %.not268.not = icmp eq i64 %value_phi146, %".n::Int64164"
  %242 = add nuw i64 %value_phi146, 1
  br i1 %.not268.not, label %L909, label %L871

L909:                                             ; preds = %L871, %L853
  %value_phi155 = phi <1 x double> [ zeroinitializer, %L853 ], [ %241, %L871 ]
  %value_phi156 = phi <1 x double> [ zeroinitializer, %L853 ], [ %239, %L871 ]
  %243 = shl i64 %value_phi141, 4
  br i1 %6, label %L916, label %L930

L916:                                             ; preds = %L909
  %244 = getelementptr i8, ptr %8, i64 %243
  %245 = getelementptr i8, ptr %244, i64 -16
  %res.i239 = load <2 x double>, ptr %245, align 8
  %res.i240 = shufflevector <2 x double> %res.i239, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i241 = shufflevector <2 x double> %res.i239, <2 x double> poison, <1 x i32> <i32 1>
  %246 = insertelement <1 x double> poison, double %"\CE\B2::Float64", i64 0
  %247 = fmul <1 x double> %246, %res.i240
  %248 = fmul <1 x double> %246, %res.i241
  br label %L930

L930:                                             ; preds = %L916, %L909
  %value_phi157 = phi <1 x double> [ %247, %L916 ], [ <double -0.000000e+00>, %L909 ]
  %value_phi158 = phi <1 x double> [ %248, %L916 ], [ <double -0.000000e+00>, %L909 ]
  %249 = insertelement <1 x double> poison, double %"\CE\B1::Float64", i64 0
  %250 = call <1 x double> @llvm.fma.v1f64(<1 x double> %249, <1 x double> %value_phi156, <1 x double> %value_phi157)
  %251 = call <1 x double> @llvm.fma.v1f64(<1 x double> %249, <1 x double> %value_phi155, <1 x double> %value_phi158)
  %res.i238 = shufflevector <1 x double> %250, <1 x double> %251, <2 x i32> <i32 0, i32 1>
  %252 = getelementptr i8, ptr %8, i64 %243
  %253 = getelementptr i8, ptr %252, i64 -16
  store <2 x double> %res.i238, ptr %253, align 8
  br label %L954

L954:                                             ; preds = %L930, %L848, %L523, %L489
  ret void
}
