; Function Signature: gemv_kernel!(InnerBLAS.Vectorized{8, 1}, InnerBLAS.UnitStride, InnerBLAS.NoTrans, Base.Complex{Float64}, Array{Base.Complex{Float64}, 2}, Array{Base.Complex{Float64}, 1}, Base.Complex{Float64}, Array{Base.Complex{Float64}, 1}, Int64, Int64, Nothing)
; Function Attrs: noinline
define void @"julia_gemv_kernel!_4991"(ptr nocapture noundef nonnull readonly align 8 dereferenceable(16) %"\CE\B1::Complex", ptr noundef nonnull align 8 dereferenceable(32) %"A::Array", ptr noundef nonnull align 8 dereferenceable(24) %"x::Array", ptr nocapture noundef nonnull readonly align 8 dereferenceable(16) %"\CE\B2::Complex", ptr noundef nonnull align 8 dereferenceable(24) %"y::Array", i64 signext %"m::Int64", i64 signext %"n::Int64") #0 {
top:
  %0 = icmp sgt i64 %"m::Int64", 4611686018427387903
  br i1 %0, label %L4, label %L6

L4:                                               ; preds = %top
  call void @j_throw_vectorized_length_5156(ptr nonnull @"jl_sym#gemv!#5157.jit", i64 signext %"m::Int64") #10
  unreachable

L6:                                               ; preds = %top
  %1 = icmp sgt i64 %"n::Int64", 4611686018427387903
  br i1 %1, label %L9, label %L11

L9:                                               ; preds = %L6
  call void @j_throw_vectorized_length_5156(ptr nonnull @"jl_sym#gemv!#5157.jit", i64 signext %"n::Int64") #10
  unreachable

L11:                                              ; preds = %L6
  %2 = load ptr, ptr %"A::Array", align 8
  %"A::Array.size_ptr" = getelementptr inbounds i8, ptr %"A::Array", i64 16
  %"A::Array.size.sroa.0.0.copyload" = load i64, ptr %"A::Array.size_ptr", align 8
  %3 = shl i64 %"m::Int64", 4
  %4 = mul i64 %3, %"n::Int64"
  %5 = icmp slt i64 %4, 1048576
  br i1 %5, label %L580, label %L23

L23:                                              ; preds = %L11
  %"\CE\B2::Complex.unbox" = load double, ptr %"\CE\B2::Complex", align 8
  %6 = fcmp une double %"\CE\B2::Complex.unbox", 0.000000e+00
  %"\CE\B2::Complex.im_ptr" = getelementptr inbounds i8, ptr %"\CE\B2::Complex", i64 8
  %"\CE\B2::Complex.im_ptr.unbox" = load double, ptr %"\CE\B2::Complex.im_ptr", align 8
  %7 = fcmp une double %"\CE\B2::Complex.im_ptr.unbox", 0.000000e+00
  %.not303 = or i1 %6, %7
  br i1 %.not303, label %L580, label %L29

L29:                                              ; preds = %L23
  %8 = load ptr, ptr %"x::Array", align 8
  %9 = load ptr, ptr %"y::Array", align 8
  %.not340 = icmp slt i64 %"m::Int64", 8
  br i1 %.not340, label %L57.preheader, label %L43.lr.ph

L43.lr.ph:                                        ; preds = %L29
  %invariant.gep = getelementptr i8, ptr %9, i64 -16
  br label %L43

L57.preheader:                                    ; preds = %L43, %L29
  %value_phi.lcssa = phi i64 [ 1, %L29 ], [ %12, %L43 ]
  %10 = add i64 %value_phi.lcssa, 7
  %.not304342 = icmp sgt i64 %10, %"m::Int64"
  br i1 %.not304342, label %L75, label %L62.lr.ph

L62.lr.ph:                                        ; preds = %L57.preheader
  %invariant.gep369 = getelementptr i8, ptr %9, i64 -16
  br label %L62

L43:                                              ; preds = %L43, %L43.lr.ph
  %value_phi341 = phi i64 [ 1, %L43.lr.ph ], [ %12, %L43 ]
  %11 = shl i64 %value_phi341, 4
  %gep = getelementptr i8, ptr %invariant.gep, i64 %11
  store <16 x double> zeroinitializer, ptr %gep, align 8
  %12 = add i64 %value_phi341, 8
  %13 = add i64 %value_phi341, 15
  %.not = icmp sgt i64 %13, %"m::Int64"
  br i1 %.not, label %L57.preheader, label %L43

L62:                                              ; preds = %L62, %L62.lr.ph
  %value_phi1343 = phi i64 [ %value_phi.lcssa, %L62.lr.ph ], [ %15, %L62 ]
  %14 = shl i64 %value_phi1343, 4
  %gep370 = getelementptr i8, ptr %invariant.gep369, i64 %14
  store <16 x double> zeroinitializer, ptr %gep370, align 8
  %15 = add i64 %value_phi1343, 8
  %16 = add i64 %value_phi1343, 15
  %.not304 = icmp sgt i64 %16, %"m::Int64"
  br i1 %.not304, label %L75, label %L62

L75:                                              ; preds = %L62, %L57.preheader
  %value_phi1.lcssa = phi i64 [ %value_phi.lcssa, %L57.preheader ], [ %15, %L62 ]
  %17 = add nsw i64 %"m::Int64", 1
  %18 = sub i64 %17, %value_phi1.lcssa
  %19 = icmp slt i64 %18, 4
  br i1 %19, label %L91, label %L79

L79:                                              ; preds = %L75
  %20 = shl i64 %value_phi1.lcssa, 4
  %21 = getelementptr i8, ptr %9, i64 %20
  %22 = getelementptr i8, ptr %21, i64 -16
  store <8 x double> zeroinitializer, ptr %22, align 8
  %23 = add i64 %value_phi1.lcssa, 4
  %24 = sub i64 %"m::Int64", %value_phi1.lcssa
  %.pre383 = add i64 %24, -3
  br label %L91

L91:                                              ; preds = %L79, %L75
  %.pre-phi = phi i64 [ %18, %L75 ], [ %.pre383, %L79 ]
  %value_phi2 = phi i64 [ %value_phi1.lcssa, %L75 ], [ %23, %L79 ]
  %25 = icmp slt i64 %.pre-phi, 2
  br i1 %25, label %L108, label %L96

L96:                                              ; preds = %L91
  %26 = shl i64 %value_phi2, 4
  %27 = getelementptr i8, ptr %9, i64 %26
  %28 = getelementptr i8, ptr %27, i64 -16
  store <4 x double> zeroinitializer, ptr %28, align 8
  %29 = add i64 %value_phi2, 2
  br label %L108

L108:                                             ; preds = %L96, %L91
  %value_phi3 = phi i64 [ %29, %L96 ], [ %value_phi2, %L91 ]
  %30 = sub i64 %"m::Int64", %value_phi3
  %31 = icmp ugt i64 %30, 9223372036854775806
  br i1 %31, label %L119, label %L113

L113:                                             ; preds = %L108
  %pointerset_idx = shl i64 %value_phi3, 4
  %32 = getelementptr i8, ptr %9, i64 %pointerset_idx
  %pointerset_ptr = getelementptr i8, ptr %32, i64 -16
  call void @llvm.memset.p0.i64(ptr noundef nonnull align 1 dereferenceable(16) %pointerset_ptr, i8 0, i64 16, i1 false)
  br label %L119

L119:                                             ; preds = %L113, %L108
  %.not305350 = icmp slt i64 %"n::Int64", 1
  br i1 %.not305350, label %L246.preheader, label %L125.lr.ph

L125.lr.ph:                                       ; preds = %L119
  %invariant.gep371 = getelementptr i8, ptr %9, i64 -16
  br label %L125

L246.preheader:                                   ; preds = %L244, %L119
  %value_phi4.lcssa = phi i64 [ 1, %L119 ], [ %66, %L244 ]
  %.not308358 = icmp sgt i64 %value_phi4.lcssa, %"n::Int64"
  br i1 %.not308358, label %L371.preheader, label %L249.lr.ph

L249.lr.ph:                                       ; preds = %L246.preheader
  %invariant.gep373 = getelementptr i8, ptr %9, i64 -16
  br label %L249

L125:                                             ; preds = %L244, %L125.lr.ph
  %value_phi4351 = phi i64 [ 1, %L125.lr.ph ], [ %66, %L244 ]
  %33 = getelementptr [2 x double], ptr %8, i64 %value_phi4351
  %34 = getelementptr [2 x double], ptr %33, i64 -1
  %pointerref.sroa.0.0.copyload = load double, ptr %34, align 1
  %35 = insertelement <8 x double> poison, double %pointerref.sroa.0.0.copyload, i64 0
  %res.i = shufflevector <8 x double> %35, <8 x double> poison, <8 x i32> zeroinitializer
  %pointerref6.sroa.1.0..sroa_idx = getelementptr [2 x double], ptr %33, i64 -1, i64 1
  %pointerref6.sroa.1.0.copyload = load double, ptr %pointerref6.sroa.1.0..sroa_idx, align 1
  %36 = insertelement <8 x double> poison, double %pointerref6.sroa.1.0.copyload, i64 0
  %res.i215 = shufflevector <8 x double> %36, <8 x double> poison, <8 x i32> zeroinitializer
  br i1 %.not340, label %L181.preheader, label %L140.lr.ph

L140.lr.ph:                                       ; preds = %L125
  %37 = add i64 %value_phi4351, 1152921504606846975
  %38 = mul i64 %37, %"A::Array.size.sroa.0.0.copyload"
  %39 = add i64 %38, 1152921504606846975
  br label %L140

L181.preheader:                                   ; preds = %L140, %L125
  %value_phi7.lcssa = phi i64 [ 1, %L125 ], [ %52, %L140 ]
  %.not307348 = icmp sgt i64 %value_phi7.lcssa, %"m::Int64"
  br i1 %.not307348, label %L244, label %L238.lr.ph

L238.lr.ph:                                       ; preds = %L181.preheader
  %40 = add i64 %value_phi4351, 1152921504606846975
  %41 = mul i64 %40, %"A::Array.size.sroa.0.0.copyload"
  %42 = add i64 %41, 1152921504606846975
  br label %L238

L140:                                             ; preds = %L140, %L140.lr.ph
  %value_phi7346 = phi i64 [ 1, %L140.lr.ph ], [ %52, %L140 ]
  %43 = shl i64 %value_phi7346, 4
  %gep372 = getelementptr i8, ptr %invariant.gep371, i64 %43
  %res.i216 = load <16 x double>, ptr %gep372, align 8
  %res.i217 = shufflevector <16 x double> %res.i216, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i218 = shufflevector <16 x double> %res.i216, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %44 = add i64 %39, %value_phi7346
  %45 = shl i64 %44, 4
  %46 = getelementptr i8, ptr %2, i64 %45
  %res.i219 = load <16 x double>, ptr %46, align 8
  %res.i220 = shufflevector <16 x double> %res.i219, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i221 = shufflevector <16 x double> %res.i219, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %47 = fneg <8 x double> %res.i221
  %48 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i220, <8 x double> %res.i, <8 x double> %res.i217)
  %49 = call <8 x double> @llvm.fma.v8f64(<8 x double> %47, <8 x double> %res.i215, <8 x double> %48)
  %50 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i220, <8 x double> %res.i215, <8 x double> %res.i218)
  %51 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i221, <8 x double> %res.i, <8 x double> %50)
  %res.i222 = shufflevector <8 x double> %49, <8 x double> %51, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  store <16 x double> %res.i222, ptr %gep372, align 8
  %52 = add i64 %value_phi7346, 8
  %53 = add i64 %value_phi7346, 15
  %.not306 = icmp sgt i64 %53, %"m::Int64"
  br i1 %.not306, label %L181.preheader, label %L140

L238:                                             ; preds = %L238, %L238.lr.ph
  %value_phi8349 = phi i64 [ %value_phi7.lcssa, %L238.lr.ph ], [ %65, %L238 ]
  %54 = getelementptr [2 x double], ptr %9, i64 %value_phi8349
  %pointerref10.sroa.3.0..sroa_idx = getelementptr [2 x double], ptr %54, i64 -1, i64 1
  %pointerref10.sroa.3.0.copyload = load double, ptr %pointerref10.sroa.3.0..sroa_idx, align 1
  %55 = add i64 %42, %value_phi8349
  %56 = shl i64 %55, 4
  %57 = getelementptr i8, ptr %2, i64 %56
  %pointerref11.sroa.0.0.copyload = load double, ptr %57, align 1
  %pointerref11.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %57, i64 8
  %pointerref11.sroa.5.0.copyload = load double, ptr %pointerref11.sroa.5.0..sroa_idx, align 1
  %pointerref13.sroa.0.0.copyload = load double, ptr %34, align 1
  %pointerref13.sroa.5.0.copyload = load double, ptr %pointerref6.sroa.1.0..sroa_idx, align 1
  %58 = fneg double %pointerref11.sroa.5.0.copyload
  %59 = getelementptr [2 x double], ptr %54, i64 -1
  %pointerref10.sroa.0.0.copyload = load double, ptr %59, align 1
  %60 = call double @llvm.fma.f64(double %pointerref11.sroa.0.0.copyload, double %pointerref13.sroa.0.0.copyload, double %pointerref10.sroa.0.0.copyload)
  %61 = call double @llvm.fma.f64(double %58, double %pointerref13.sroa.5.0.copyload, double %60)
  %62 = call double @llvm.fma.f64(double %pointerref11.sroa.0.0.copyload, double %pointerref13.sroa.5.0.copyload, double %pointerref10.sroa.3.0.copyload)
  %63 = call double @llvm.fma.f64(double %pointerref11.sroa.5.0.copyload, double %pointerref13.sroa.0.0.copyload, double %62)
  %pointerset_idx22 = shl i64 %value_phi8349, 4
  %64 = getelementptr i8, ptr %9, i64 %pointerset_idx22
  %pointerset_ptr24 = getelementptr i8, ptr %64, i64 -16
  store double %61, ptr %pointerset_ptr24, align 1
  %"new::Complex.sroa.2.0.pointerset_ptr24.sroa_idx" = getelementptr i8, ptr %64, i64 -8
  store double %63, ptr %"new::Complex.sroa.2.0.pointerset_ptr24.sroa_idx", align 1
  %65 = add i64 %value_phi8349, 1
  %.not307 = icmp sgt i64 %65, %"m::Int64"
  br i1 %.not307, label %L244, label %L238

L244:                                             ; preds = %L238, %L181.preheader
  %66 = add i64 %value_phi4351, 1
  %.not305 = icmp sgt i64 %66, %"n::Int64"
  br i1 %.not305, label %L246.preheader, label %L125

L371.preheader:                                   ; preds = %L368, %L246.preheader
  br i1 %.not340, label %L408.preheader, label %L376.lr.ph

L376.lr.ph:                                       ; preds = %L371.preheader
  %invariant.gep375 = getelementptr i8, ptr %9, i64 -16
  %67 = load <1 x double>, ptr %"\CE\B1::Complex", align 8
  %res.i235 = shufflevector <1 x double> %67, <1 x double> poison, <8 x i32> zeroinitializer
  %"\CE\B1::Complex.im_ptr" = getelementptr inbounds i8, ptr %"\CE\B1::Complex", i64 8
  %68 = load <1 x double>, ptr %"\CE\B1::Complex.im_ptr", align 8
  %res.i236 = shufflevector <1 x double> %68, <1 x double> poison, <8 x i32> zeroinitializer
  %69 = fneg <8 x double> %res.i236
  br label %L376

L249:                                             ; preds = %L368, %L249.lr.ph
  %value_phi34359 = phi i64 [ %value_phi4.lcssa, %L249.lr.ph ], [ %103, %L368 ]
  %70 = getelementptr [2 x double], ptr %8, i64 %value_phi34359
  %71 = getelementptr [2 x double], ptr %70, i64 -1
  %pointerref36.sroa.0.0.copyload = load double, ptr %71, align 1
  %72 = insertelement <8 x double> poison, double %pointerref36.sroa.0.0.copyload, i64 0
  %res.i223 = shufflevector <8 x double> %72, <8 x double> poison, <8 x i32> zeroinitializer
  %pointerref38.sroa.1.0..sroa_idx = getelementptr [2 x double], ptr %70, i64 -1, i64 1
  %pointerref38.sroa.1.0.copyload = load double, ptr %pointerref38.sroa.1.0..sroa_idx, align 1
  %73 = insertelement <8 x double> poison, double %pointerref38.sroa.1.0.copyload, i64 0
  %res.i224 = shufflevector <8 x double> %73, <8 x double> poison, <8 x i32> zeroinitializer
  br i1 %.not340, label %L305.preheader, label %L264.lr.ph

L264.lr.ph:                                       ; preds = %L249
  %74 = add i64 %value_phi34359, 1152921504606846975
  %75 = mul i64 %74, %"A::Array.size.sroa.0.0.copyload"
  %76 = add i64 %75, 1152921504606846975
  br label %L264

L305.preheader:                                   ; preds = %L264, %L249
  %value_phi39.lcssa = phi i64 [ 1, %L249 ], [ %89, %L264 ]
  %.not310356 = icmp sgt i64 %value_phi39.lcssa, %"m::Int64"
  br i1 %.not310356, label %L368, label %L362.lr.ph

L362.lr.ph:                                       ; preds = %L305.preheader
  %77 = add i64 %value_phi34359, 1152921504606846975
  %78 = mul i64 %77, %"A::Array.size.sroa.0.0.copyload"
  %79 = add i64 %78, 1152921504606846975
  br label %L362

L264:                                             ; preds = %L264, %L264.lr.ph
  %value_phi39354 = phi i64 [ 1, %L264.lr.ph ], [ %89, %L264 ]
  %80 = shl i64 %value_phi39354, 4
  %gep374 = getelementptr i8, ptr %invariant.gep373, i64 %80
  %res.i225 = load <16 x double>, ptr %gep374, align 8
  %res.i226 = shufflevector <16 x double> %res.i225, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i227 = shufflevector <16 x double> %res.i225, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %81 = add i64 %76, %value_phi39354
  %82 = shl i64 %81, 4
  %83 = getelementptr i8, ptr %2, i64 %82
  %res.i228 = load <16 x double>, ptr %83, align 8
  %res.i229 = shufflevector <16 x double> %res.i228, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i230 = shufflevector <16 x double> %res.i228, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %84 = fneg <8 x double> %res.i230
  %85 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i229, <8 x double> %res.i223, <8 x double> %res.i226)
  %86 = call <8 x double> @llvm.fma.v8f64(<8 x double> %84, <8 x double> %res.i224, <8 x double> %85)
  %87 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i229, <8 x double> %res.i224, <8 x double> %res.i227)
  %88 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i230, <8 x double> %res.i223, <8 x double> %87)
  %res.i231 = shufflevector <8 x double> %86, <8 x double> %88, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  store <16 x double> %res.i231, ptr %gep374, align 8
  %89 = add i64 %value_phi39354, 8
  %90 = add i64 %value_phi39354, 15
  %.not309 = icmp sgt i64 %90, %"m::Int64"
  br i1 %.not309, label %L305.preheader, label %L264

L362:                                             ; preds = %L362, %L362.lr.ph
  %value_phi40357 = phi i64 [ %value_phi39.lcssa, %L362.lr.ph ], [ %102, %L362 ]
  %91 = getelementptr [2 x double], ptr %9, i64 %value_phi40357
  %pointerref42.sroa.3.0..sroa_idx = getelementptr [2 x double], ptr %91, i64 -1, i64 1
  %pointerref42.sroa.3.0.copyload = load double, ptr %pointerref42.sroa.3.0..sroa_idx, align 1
  %92 = add i64 %79, %value_phi40357
  %93 = shl i64 %92, 4
  %94 = getelementptr i8, ptr %2, i64 %93
  %pointerref43.sroa.0.0.copyload = load double, ptr %94, align 1
  %pointerref43.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %94, i64 8
  %pointerref43.sroa.5.0.copyload = load double, ptr %pointerref43.sroa.5.0..sroa_idx, align 1
  %pointerref45.sroa.0.0.copyload = load double, ptr %71, align 1
  %pointerref45.sroa.5.0.copyload = load double, ptr %pointerref38.sroa.1.0..sroa_idx, align 1
  %95 = fneg double %pointerref43.sroa.5.0.copyload
  %96 = getelementptr [2 x double], ptr %91, i64 -1
  %pointerref42.sroa.0.0.copyload = load double, ptr %96, align 1
  %97 = call double @llvm.fma.f64(double %pointerref43.sroa.0.0.copyload, double %pointerref45.sroa.0.0.copyload, double %pointerref42.sroa.0.0.copyload)
  %98 = call double @llvm.fma.f64(double %95, double %pointerref45.sroa.5.0.copyload, double %97)
  %99 = call double @llvm.fma.f64(double %pointerref43.sroa.0.0.copyload, double %pointerref45.sroa.5.0.copyload, double %pointerref42.sroa.3.0.copyload)
  %100 = call double @llvm.fma.f64(double %pointerref43.sroa.5.0.copyload, double %pointerref45.sroa.0.0.copyload, double %99)
  %pointerset_idx55 = shl i64 %value_phi40357, 4
  %101 = getelementptr i8, ptr %9, i64 %pointerset_idx55
  %pointerset_ptr57 = getelementptr i8, ptr %101, i64 -16
  store double %98, ptr %pointerset_ptr57, align 1
  %"new::Complex54.sroa.2.0.pointerset_ptr57.sroa_idx" = getelementptr i8, ptr %101, i64 -8
  store double %100, ptr %"new::Complex54.sroa.2.0.pointerset_ptr57.sroa_idx", align 1
  %102 = add i64 %value_phi40357, 1
  %.not310 = icmp sgt i64 %102, %"m::Int64"
  br i1 %.not310, label %L368, label %L362

L368:                                             ; preds = %L362, %L305.preheader
  %103 = add i64 %value_phi34359, 1
  %.not308 = icmp sgt i64 %103, %"n::Int64"
  br i1 %.not308, label %L371.preheader, label %L249

L408.preheader:                                   ; preds = %L376, %L371.preheader
  %value_phi67.lcssa = phi i64 [ 1, %L371.preheader ], [ %113, %L376 ]
  %104 = add i64 %value_phi67.lcssa, 7
  %.not312363 = icmp sgt i64 %104, %"m::Int64"
  br i1 %.not312363, label %L444, label %L413.lr.ph

L413.lr.ph:                                       ; preds = %L408.preheader
  %invariant.gep377 = getelementptr i8, ptr %9, i64 -16
  %105 = load <1 x double>, ptr %"\CE\B1::Complex", align 8
  %res.i241 = shufflevector <1 x double> %105, <1 x double> poison, <8 x i32> zeroinitializer
  %"\CE\B1::Complex.im_ptr70" = getelementptr inbounds i8, ptr %"\CE\B1::Complex", i64 8
  %106 = load <1 x double>, ptr %"\CE\B1::Complex.im_ptr70", align 8
  %res.i242 = shufflevector <1 x double> %106, <1 x double> poison, <8 x i32> zeroinitializer
  %107 = fneg <8 x double> %res.i242
  br label %L413

L376:                                             ; preds = %L376, %L376.lr.ph
  %value_phi67361 = phi i64 [ 1, %L376.lr.ph ], [ %113, %L376 ]
  %108 = shl i64 %value_phi67361, 4
  %gep376 = getelementptr i8, ptr %invariant.gep375, i64 %108
  %res.i232 = load <16 x double>, ptr %gep376, align 8
  %res.i233 = shufflevector <16 x double> %res.i232, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i234 = shufflevector <16 x double> %res.i232, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %109 = fmul <8 x double> %res.i234, %69
  %110 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i235, <8 x double> %res.i233, <8 x double> %109)
  %111 = fmul <8 x double> %res.i233, %res.i236
  %112 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i235, <8 x double> %res.i234, <8 x double> %111)
  %res.i237 = shufflevector <8 x double> %110, <8 x double> %112, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  store <16 x double> %res.i237, ptr %gep376, align 8
  %113 = add i64 %value_phi67361, 8
  %114 = add i64 %value_phi67361, 15
  %.not311 = icmp sgt i64 %114, %"m::Int64"
  br i1 %.not311, label %L408.preheader, label %L376

L413:                                             ; preds = %L413, %L413.lr.ph
  %value_phi68364 = phi i64 [ %value_phi67.lcssa, %L413.lr.ph ], [ %120, %L413 ]
  %115 = shl i64 %value_phi68364, 4
  %gep378 = getelementptr i8, ptr %invariant.gep377, i64 %115
  %res.i238 = load <16 x double>, ptr %gep378, align 8
  %res.i239 = shufflevector <16 x double> %res.i238, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i240 = shufflevector <16 x double> %res.i238, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %116 = fmul <8 x double> %res.i240, %107
  %117 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i241, <8 x double> %res.i239, <8 x double> %116)
  %118 = fmul <8 x double> %res.i239, %res.i242
  %119 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i241, <8 x double> %res.i240, <8 x double> %118)
  %res.i243 = shufflevector <8 x double> %117, <8 x double> %119, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  store <16 x double> %res.i243, ptr %gep378, align 8
  %120 = add i64 %value_phi68364, 8
  %121 = add i64 %value_phi68364, 15
  %.not312 = icmp sgt i64 %121, %"m::Int64"
  br i1 %.not312, label %L444, label %L413

L444:                                             ; preds = %L413, %L408.preheader
  %value_phi68.lcssa = phi i64 [ %value_phi67.lcssa, %L408.preheader ], [ %120, %L413 ]
  %122 = sub i64 %17, %value_phi68.lcssa
  %123 = icmp slt i64 %122, 4
  br i1 %123, label %L478, label %L448

L448:                                             ; preds = %L444
  %124 = shl i64 %value_phi68.lcssa, 4
  %125 = getelementptr i8, ptr %9, i64 %124
  %126 = getelementptr i8, ptr %125, i64 -16
  %res.i244 = load <8 x double>, ptr %126, align 8
  %res.i245 = shufflevector <8 x double> %res.i244, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i246 = shufflevector <8 x double> %res.i244, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %127 = load <1 x double>, ptr %"\CE\B1::Complex", align 8
  %res.i247 = shufflevector <1 x double> %127, <1 x double> poison, <4 x i32> zeroinitializer
  %"\CE\B1::Complex.im_ptr72" = getelementptr inbounds i8, ptr %"\CE\B1::Complex", i64 8
  %128 = load <1 x double>, ptr %"\CE\B1::Complex.im_ptr72", align 8
  %res.i248 = shufflevector <1 x double> %128, <1 x double> poison, <4 x i32> zeroinitializer
  %129 = fneg <4 x double> %res.i248
  %130 = fmul <4 x double> %res.i246, %129
  %131 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i247, <4 x double> %res.i245, <4 x double> %130)
  %132 = fmul <4 x double> %res.i245, %res.i248
  %133 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i247, <4 x double> %res.i246, <4 x double> %132)
  %res.i249 = shufflevector <4 x double> %131, <4 x double> %133, <8 x i32> <i32 0, i32 4, i32 1, i32 5, i32 2, i32 6, i32 3, i32 7>
  store <8 x double> %res.i249, ptr %126, align 8
  %134 = add i64 %value_phi68.lcssa, 4
  %135 = sub i64 %"m::Int64", %value_phi68.lcssa
  %.pre385 = add i64 %135, -3
  br label %L478

L478:                                             ; preds = %L448, %L444
  %.pre-phi386 = phi i64 [ %122, %L444 ], [ %.pre385, %L448 ]
  %value_phi73 = phi i64 [ %value_phi68.lcssa, %L444 ], [ %134, %L448 ]
  %136 = icmp slt i64 %.pre-phi386, 2
  br i1 %136, label %L513, label %L483

L483:                                             ; preds = %L478
  %137 = shl i64 %value_phi73, 4
  %138 = getelementptr i8, ptr %9, i64 %137
  %139 = getelementptr i8, ptr %138, i64 -16
  %res.i250 = load <4 x double>, ptr %139, align 8
  %res.i251 = shufflevector <4 x double> %res.i250, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i252 = shufflevector <4 x double> %res.i250, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %140 = load <2 x double>, ptr %"\CE\B1::Complex", align 8
  %res.i253 = shufflevector <2 x double> %140, <2 x double> poison, <2 x i32> zeroinitializer
  %bc = bitcast <2 x double> %140 to <2 x i64>
  %141 = extractelement <2 x i64> %bc, i64 1
  %142 = bitcast i64 %141 to <1 x double>
  %res.i254 = shufflevector <1 x double> %142, <1 x double> poison, <2 x i32> zeroinitializer
  %143 = fneg <2 x double> %res.i254
  %144 = fmul <2 x double> %res.i252, %143
  %145 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i253, <2 x double> %res.i251, <2 x double> %144)
  %146 = fmul <2 x double> %res.i251, %res.i254
  %147 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i253, <2 x double> %res.i252, <2 x double> %146)
  %res.i255 = shufflevector <2 x double> %145, <2 x double> %147, <4 x i32> <i32 0, i32 2, i32 1, i32 3>
  store <4 x double> %res.i255, ptr %139, align 8
  %148 = add i64 %value_phi73, 2
  br label %L513

L513:                                             ; preds = %L483, %L478
  %value_phi76 = phi i64 [ %148, %L483 ], [ %value_phi73, %L478 ]
  %149 = sub i64 %"m::Int64", %value_phi76
  %150 = icmp ugt i64 %149, 9223372036854775806
  br i1 %150, label %L1061, label %L566

L566:                                             ; preds = %L513
  %151 = getelementptr [2 x double], ptr %9, i64 %value_phi76
  %152 = getelementptr [2 x double], ptr %151, i64 -1
  %"\CE\B1::Complex.im_ptr81" = getelementptr inbounds i8, ptr %"\CE\B1::Complex", i64 8
  %"\CE\B1::Complex.im_ptr81.unbox" = load double, ptr %"\CE\B1::Complex.im_ptr81", align 8
  %153 = fneg double %"\CE\B1::Complex.im_ptr81.unbox"
  %154 = load <2 x double>, ptr %"\CE\B1::Complex", align 8
  %pointerset_idx92 = shl i64 %value_phi76, 4
  %155 = getelementptr i8, ptr %9, i64 %pointerset_idx92
  %pointerset_ptr94 = getelementptr i8, ptr %155, i64 -16
  %156 = load <2 x double>, ptr %152, align 1
  %157 = insertelement <2 x double> poison, double %"\CE\B1::Complex.im_ptr81.unbox", i64 0
  %158 = insertelement <2 x double> %157, double %153, i64 1
  %159 = fmul <2 x double> %156, %158
  %160 = shufflevector <2 x double> %159, <2 x double> poison, <2 x i32> <i32 1, i32 0>
  %161 = shufflevector <2 x double> %154, <2 x double> poison, <2 x i32> zeroinitializer
  %162 = call <2 x double> @llvm.fma.v2f64(<2 x double> %161, <2 x double> %156, <2 x double> %160)
  store <2 x double> %162, ptr %pointerset_ptr94, align 1
  br label %L1061

L580:                                             ; preds = %L23, %L11
  %163 = load ptr, ptr %"x::Array", align 8
  %164 = load ptr, ptr %"y::Array", align 8
  %.not313366 = icmp slt i64 %"m::Int64", 8
  br i1 %.not313366, label %L708, label %L596.lr.ph

L596.lr.ph:                                       ; preds = %L580
  %".n::Int64" = call i64 @llvm.smax.i64(i64 %"n::Int64", i64 0)
  %165 = icmp slt i64 %"n::Int64", 1
  %"\CE\B2::Complex.unbox125" = load double, ptr %"\CE\B2::Complex", align 8
  %166 = fcmp une double %"\CE\B2::Complex.unbox125", 0.000000e+00
  %"\CE\B2::Complex.im_ptr126" = getelementptr inbounds i8, ptr %"\CE\B2::Complex", i64 8
  %"\CE\B2::Complex.im_ptr126.unbox" = load double, ptr %"\CE\B2::Complex.im_ptr126", align 8
  %167 = fcmp une double %"\CE\B2::Complex.im_ptr126.unbox", 0.000000e+00
  %.not317 = or i1 %166, %167
  %invariant.gep379 = getelementptr i8, ptr %164, i64 -16
  %168 = insertelement <8 x double> poison, double %"\CE\B2::Complex.unbox125", i64 0
  %res.i267 = shufflevector <8 x double> %168, <8 x double> poison, <8 x i32> zeroinitializer
  %169 = insertelement <8 x double> poison, double %"\CE\B2::Complex.im_ptr126.unbox", i64 0
  %res.i268 = shufflevector <8 x double> %169, <8 x double> poison, <8 x i32> zeroinitializer
  %170 = fneg <8 x double> %res.i268
  %171 = load <1 x double>, ptr %"\CE\B1::Complex", align 8
  %res.i261 = shufflevector <1 x double> %171, <1 x double> poison, <8 x i32> zeroinitializer
  %"\CE\B1::Complex.im_ptr130" = getelementptr inbounds i8, ptr %"\CE\B1::Complex", i64 8
  %172 = load <1 x double>, ptr %"\CE\B1::Complex.im_ptr130", align 8
  %res.i262 = shufflevector <1 x double> %172, <1 x double> poison, <8 x i32> zeroinitializer
  %173 = fneg <8 x double> %res.i262
  br label %L596

L596:                                             ; preds = %L684, %L596.lr.ph
  %value_phi107367 = phi i64 [ 1, %L596.lr.ph ], [ %199, %L684 ]
  br i1 %165, label %L652, label %L614.preheader

L614.preheader:                                   ; preds = %L596
  %174 = add i64 %value_phi107367, 1152921504606846975
  br label %L614

L614:                                             ; preds = %L614, %L614.preheader
  %value_phi112 = phi i64 [ %189, %L614 ], [ 1, %L614.preheader ]
  %value_phi114 = phi <8 x double> [ %188, %L614 ], [ zeroinitializer, %L614.preheader ]
  %value_phi115 = phi <8 x double> [ %186, %L614 ], [ zeroinitializer, %L614.preheader ]
  %175 = getelementptr [2 x double], ptr %163, i64 %value_phi112
  %176 = getelementptr [2 x double], ptr %175, i64 -1
  %pointerref117.sroa.0.0.copyload = load double, ptr %176, align 1
  %pointerref117.sroa.2.0..sroa_idx = getelementptr [2 x double], ptr %175, i64 -1, i64 1
  %pointerref117.sroa.2.0.copyload = load double, ptr %pointerref117.sroa.2.0..sroa_idx, align 1
  %177 = insertelement <8 x double> poison, double %pointerref117.sroa.0.0.copyload, i64 0
  %res.i256 = shufflevector <8 x double> %177, <8 x double> poison, <8 x i32> zeroinitializer
  %178 = insertelement <8 x double> poison, double %pointerref117.sroa.2.0.copyload, i64 0
  %res.i257 = shufflevector <8 x double> %178, <8 x double> poison, <8 x i32> zeroinitializer
  %179 = add nuw i64 %value_phi112, 1152921504606846975
  %180 = mul i64 %179, %"A::Array.size.sroa.0.0.copyload"
  %181 = add i64 %174, %180
  %182 = shl i64 %181, 4
  %183 = getelementptr i8, ptr %2, i64 %182
  %res.i258 = load <16 x double>, ptr %183, align 8
  %res.i259 = shufflevector <16 x double> %res.i258, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i260 = shufflevector <16 x double> %res.i258, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %184 = fneg <8 x double> %res.i260
  %185 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i259, <8 x double> %res.i256, <8 x double> %value_phi115)
  %186 = call <8 x double> @llvm.fma.v8f64(<8 x double> %184, <8 x double> %res.i257, <8 x double> %185)
  %187 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i259, <8 x double> %res.i257, <8 x double> %value_phi114)
  %188 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i260, <8 x double> %res.i256, <8 x double> %187)
  %.not314.not = icmp eq i64 %value_phi112, %".n::Int64"
  %189 = add nuw i64 %value_phi112, 1
  br i1 %.not314.not, label %L652, label %L614

L652:                                             ; preds = %L614, %L596
  %value_phi121 = phi <8 x double> [ zeroinitializer, %L596 ], [ %188, %L614 ]
  %value_phi123 = phi <8 x double> [ zeroinitializer, %L596 ], [ %186, %L614 ]
  %190 = shl i64 %value_phi107367, 4
  br i1 %.not317, label %L665, label %L684

L665:                                             ; preds = %L652
  %gep380 = getelementptr i8, ptr %invariant.gep379, i64 %190
  %res.i264 = load <16 x double>, ptr %gep380, align 8
  %res.i265 = shufflevector <16 x double> %res.i264, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i266 = shufflevector <16 x double> %res.i264, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %191 = fmul <8 x double> %res.i265, %res.i267
  %192 = call <8 x double> @llvm.fma.v8f64(<8 x double> %170, <8 x double> %res.i266, <8 x double> %191)
  %193 = fmul <8 x double> %res.i266, %res.i267
  %194 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i268, <8 x double> %res.i265, <8 x double> %193)
  br label %L684

L684:                                             ; preds = %L665, %L652
  %value_phi127 = phi <8 x double> [ %192, %L665 ], [ <double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00>, %L652 ]
  %value_phi128 = phi <8 x double> [ %194, %L665 ], [ <double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00>, %L652 ]
  %195 = call <8 x double> @llvm.fma.v8f64(<8 x double> %173, <8 x double> %value_phi121, <8 x double> %value_phi127)
  %196 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i261, <8 x double> %value_phi123, <8 x double> %195)
  %197 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i262, <8 x double> %value_phi123, <8 x double> %value_phi128)
  %198 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i261, <8 x double> %value_phi121, <8 x double> %197)
  %res.i263 = shufflevector <8 x double> %196, <8 x double> %198, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  %gep382 = getelementptr i8, ptr %invariant.gep379, i64 %190
  store <16 x double> %res.i263, ptr %gep382, align 8
  %199 = add i64 %value_phi107367, 8
  %200 = add i64 %value_phi107367, 15
  %.not313 = icmp sgt i64 %200, %"m::Int64"
  br i1 %.not313, label %L708, label %L596

L708:                                             ; preds = %L684, %L580
  %value_phi107.lcssa = phi i64 [ 1, %L580 ], [ %199, %L684 ]
  %201 = add i64 %value_phi107.lcssa, 3
  %.not318 = icmp sgt i64 %201, %"m::Int64"
  br i1 %.not318, label %L823, label %L712

L712:                                             ; preds = %L708
  %".n::Int64212" = call i64 @llvm.smax.i64(i64 %"n::Int64", i64 0)
  %202 = icmp slt i64 %"n::Int64", 1
  br i1 %202, label %L768, label %L730.preheader

L730.preheader:                                   ; preds = %L712
  %203 = add i64 %value_phi107.lcssa, 1152921504606846975
  br label %L730

L730:                                             ; preds = %L730, %L730.preheader
  %value_phi137 = phi i64 [ %218, %L730 ], [ 1, %L730.preheader ]
  %value_phi139 = phi <4 x double> [ %217, %L730 ], [ zeroinitializer, %L730.preheader ]
  %value_phi140 = phi <4 x double> [ %215, %L730 ], [ zeroinitializer, %L730.preheader ]
  %204 = getelementptr [2 x double], ptr %163, i64 %value_phi137
  %205 = getelementptr [2 x double], ptr %204, i64 -1
  %pointerref142.sroa.0.0.copyload = load double, ptr %205, align 1
  %pointerref142.sroa.2.0..sroa_idx = getelementptr [2 x double], ptr %204, i64 -1, i64 1
  %pointerref142.sroa.2.0.copyload = load double, ptr %pointerref142.sroa.2.0..sroa_idx, align 1
  %206 = insertelement <4 x double> poison, double %pointerref142.sroa.0.0.copyload, i64 0
  %res.i269 = shufflevector <4 x double> %206, <4 x double> poison, <4 x i32> zeroinitializer
  %207 = insertelement <4 x double> poison, double %pointerref142.sroa.2.0.copyload, i64 0
  %res.i270 = shufflevector <4 x double> %207, <4 x double> poison, <4 x i32> zeroinitializer
  %208 = add nuw i64 %value_phi137, 1152921504606846975
  %209 = mul i64 %208, %"A::Array.size.sroa.0.0.copyload"
  %210 = add i64 %203, %209
  %211 = shl i64 %210, 4
  %212 = getelementptr i8, ptr %2, i64 %211
  %res.i271 = load <8 x double>, ptr %212, align 8
  %res.i272 = shufflevector <8 x double> %res.i271, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i273 = shufflevector <8 x double> %res.i271, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %213 = fneg <4 x double> %res.i273
  %214 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i272, <4 x double> %res.i269, <4 x double> %value_phi140)
  %215 = call <4 x double> @llvm.fma.v4f64(<4 x double> %213, <4 x double> %res.i270, <4 x double> %214)
  %216 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i272, <4 x double> %res.i270, <4 x double> %value_phi139)
  %217 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i273, <4 x double> %res.i269, <4 x double> %216)
  %.not319.not = icmp eq i64 %value_phi137, %".n::Int64212"
  %218 = add nuw i64 %value_phi137, 1
  br i1 %.not319.not, label %L768, label %L730

L768:                                             ; preds = %L730, %L712
  %value_phi146 = phi <4 x double> [ zeroinitializer, %L712 ], [ %217, %L730 ]
  %value_phi148 = phi <4 x double> [ zeroinitializer, %L712 ], [ %215, %L730 ]
  %"\CE\B2::Complex.unbox150" = load double, ptr %"\CE\B2::Complex", align 8
  %219 = fcmp une double %"\CE\B2::Complex.unbox150", 0.000000e+00
  %"\CE\B2::Complex.im_ptr151" = getelementptr inbounds i8, ptr %"\CE\B2::Complex", i64 8
  %"\CE\B2::Complex.im_ptr151.unbox" = load double, ptr %"\CE\B2::Complex.im_ptr151", align 8
  %220 = fcmp une double %"\CE\B2::Complex.im_ptr151.unbox", 0.000000e+00
  %.not322 = or i1 %219, %220
  %221 = shl i64 %value_phi107.lcssa, 4
  br i1 %.not322, label %L781, label %L800

L781:                                             ; preds = %L768
  %222 = getelementptr i8, ptr %164, i64 %221
  %223 = getelementptr i8, ptr %222, i64 -16
  %res.i297 = load <8 x double>, ptr %223, align 8
  %res.i298 = shufflevector <8 x double> %res.i297, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i299 = shufflevector <8 x double> %res.i297, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %224 = insertelement <4 x double> poison, double %"\CE\B2::Complex.unbox150", i64 0
  %res.i300 = shufflevector <4 x double> %224, <4 x double> poison, <4 x i32> zeroinitializer
  %225 = insertelement <4 x double> poison, double %"\CE\B2::Complex.im_ptr151.unbox", i64 0
  %res.i301 = shufflevector <4 x double> %225, <4 x double> poison, <4 x i32> zeroinitializer
  %226 = fneg <4 x double> %res.i301
  %227 = fmul <4 x double> %res.i298, %res.i300
  %228 = call <4 x double> @llvm.fma.v4f64(<4 x double> %226, <4 x double> %res.i299, <4 x double> %227)
  %229 = fmul <4 x double> %res.i299, %res.i300
  %230 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i301, <4 x double> %res.i298, <4 x double> %229)
  br label %L800

L800:                                             ; preds = %L781, %L768
  %value_phi152 = phi <4 x double> [ %228, %L781 ], [ <double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00>, %L768 ]
  %value_phi153 = phi <4 x double> [ %230, %L781 ], [ <double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00>, %L768 ]
  %231 = load <1 x double>, ptr %"\CE\B1::Complex", align 8
  %res.i274 = shufflevector <1 x double> %231, <1 x double> poison, <4 x i32> zeroinitializer
  %"\CE\B1::Complex.im_ptr155" = getelementptr inbounds i8, ptr %"\CE\B1::Complex", i64 8
  %232 = load <1 x double>, ptr %"\CE\B1::Complex.im_ptr155", align 8
  %res.i275 = shufflevector <1 x double> %232, <1 x double> poison, <4 x i32> zeroinitializer
  %233 = fneg <4 x double> %res.i275
  %234 = call <4 x double> @llvm.fma.v4f64(<4 x double> %233, <4 x double> %value_phi146, <4 x double> %value_phi152)
  %235 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i274, <4 x double> %value_phi148, <4 x double> %234)
  %236 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i275, <4 x double> %value_phi148, <4 x double> %value_phi153)
  %237 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i274, <4 x double> %value_phi146, <4 x double> %236)
  %res.i276 = shufflevector <4 x double> %235, <4 x double> %237, <8 x i32> <i32 0, i32 4, i32 1, i32 5, i32 2, i32 6, i32 3, i32 7>
  %238 = getelementptr i8, ptr %164, i64 %221
  %239 = getelementptr i8, ptr %238, i64 -16
  store <8 x double> %res.i276, ptr %239, align 8
  %240 = add i64 %value_phi107.lcssa, 4
  br label %L823

L823:                                             ; preds = %L800, %L708
  %value_phi156 = phi i64 [ %240, %L800 ], [ %value_phi107.lcssa, %L708 ]
  %241 = add i64 %value_phi156, 1
  %.not323 = icmp sgt i64 %241, %"m::Int64"
  br i1 %.not323, label %L939, label %L828

L828:                                             ; preds = %L823
  %".n::Int64213" = call i64 @llvm.smax.i64(i64 %"n::Int64", i64 0)
  %242 = icmp slt i64 %"n::Int64", 1
  br i1 %242, label %L884, label %L846.preheader

L846.preheader:                                   ; preds = %L828
  %243 = add i64 %value_phi156, 1152921504606846975
  br label %L846

L846:                                             ; preds = %L846, %L846.preheader
  %value_phi161 = phi i64 [ %258, %L846 ], [ 1, %L846.preheader ]
  %value_phi163 = phi <2 x double> [ %257, %L846 ], [ zeroinitializer, %L846.preheader ]
  %value_phi164 = phi <2 x double> [ %255, %L846 ], [ zeroinitializer, %L846.preheader ]
  %244 = getelementptr [2 x double], ptr %163, i64 %value_phi161
  %245 = getelementptr [2 x double], ptr %244, i64 -1
  %pointerref166.sroa.0.0.copyload = load double, ptr %245, align 1
  %pointerref166.sroa.2.0..sroa_idx = getelementptr [2 x double], ptr %244, i64 -1, i64 1
  %pointerref166.sroa.2.0.copyload = load double, ptr %pointerref166.sroa.2.0..sroa_idx, align 1
  %246 = insertelement <2 x double> poison, double %pointerref166.sroa.0.0.copyload, i64 0
  %res.i277 = shufflevector <2 x double> %246, <2 x double> poison, <2 x i32> zeroinitializer
  %247 = insertelement <2 x double> poison, double %pointerref166.sroa.2.0.copyload, i64 0
  %res.i278 = shufflevector <2 x double> %247, <2 x double> poison, <2 x i32> zeroinitializer
  %248 = add nuw i64 %value_phi161, 1152921504606846975
  %249 = mul i64 %248, %"A::Array.size.sroa.0.0.copyload"
  %250 = add i64 %243, %249
  %251 = shl i64 %250, 4
  %252 = getelementptr i8, ptr %2, i64 %251
  %res.i279 = load <4 x double>, ptr %252, align 8
  %res.i280 = shufflevector <4 x double> %res.i279, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i281 = shufflevector <4 x double> %res.i279, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %253 = fneg <2 x double> %res.i281
  %254 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i280, <2 x double> %res.i277, <2 x double> %value_phi164)
  %255 = call <2 x double> @llvm.fma.v2f64(<2 x double> %253, <2 x double> %res.i278, <2 x double> %254)
  %256 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i280, <2 x double> %res.i278, <2 x double> %value_phi163)
  %257 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i281, <2 x double> %res.i277, <2 x double> %256)
  %.not324.not = icmp eq i64 %value_phi161, %".n::Int64213"
  %258 = add nuw i64 %value_phi161, 1
  br i1 %.not324.not, label %L884, label %L846

L884:                                             ; preds = %L846, %L828
  %value_phi170 = phi <2 x double> [ zeroinitializer, %L828 ], [ %257, %L846 ]
  %value_phi172 = phi <2 x double> [ zeroinitializer, %L828 ], [ %255, %L846 ]
  %"\CE\B2::Complex.unbox174" = load double, ptr %"\CE\B2::Complex", align 8
  %259 = fcmp une double %"\CE\B2::Complex.unbox174", 0.000000e+00
  %"\CE\B2::Complex.im_ptr175" = getelementptr inbounds i8, ptr %"\CE\B2::Complex", i64 8
  %"\CE\B2::Complex.im_ptr175.unbox" = load double, ptr %"\CE\B2::Complex.im_ptr175", align 8
  %260 = fcmp une double %"\CE\B2::Complex.im_ptr175.unbox", 0.000000e+00
  %.not327 = or i1 %259, %260
  %261 = shl i64 %value_phi156, 4
  br i1 %.not327, label %L897, label %L916

L897:                                             ; preds = %L884
  %262 = getelementptr i8, ptr %164, i64 %261
  %263 = getelementptr i8, ptr %262, i64 -16
  %res.i292 = load <4 x double>, ptr %263, align 8
  %res.i293 = shufflevector <4 x double> %res.i292, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i294 = shufflevector <4 x double> %res.i292, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %264 = insertelement <2 x double> poison, double %"\CE\B2::Complex.unbox174", i64 0
  %res.i295 = shufflevector <2 x double> %264, <2 x double> poison, <2 x i32> zeroinitializer
  %265 = insertelement <2 x double> poison, double %"\CE\B2::Complex.im_ptr175.unbox", i64 0
  %res.i296 = shufflevector <2 x double> %265, <2 x double> poison, <2 x i32> zeroinitializer
  %266 = fneg <2 x double> %res.i296
  %267 = fmul <2 x double> %res.i293, %res.i295
  %268 = call <2 x double> @llvm.fma.v2f64(<2 x double> %266, <2 x double> %res.i294, <2 x double> %267)
  %269 = fmul <2 x double> %res.i294, %res.i295
  %270 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i296, <2 x double> %res.i293, <2 x double> %269)
  br label %L916

L916:                                             ; preds = %L897, %L884
  %value_phi176 = phi <2 x double> [ %268, %L897 ], [ <double -0.000000e+00, double -0.000000e+00>, %L884 ]
  %value_phi177 = phi <2 x double> [ %270, %L897 ], [ <double -0.000000e+00, double -0.000000e+00>, %L884 ]
  %271 = load <2 x double>, ptr %"\CE\B1::Complex", align 8
  %res.i282 = shufflevector <2 x double> %271, <2 x double> poison, <2 x i32> zeroinitializer
  %bc1 = bitcast <2 x double> %271 to <2 x i64>
  %272 = extractelement <2 x i64> %bc1, i64 1
  %273 = bitcast i64 %272 to <1 x double>
  %res.i283 = shufflevector <1 x double> %273, <1 x double> poison, <2 x i32> zeroinitializer
  %274 = fneg <2 x double> %res.i283
  %275 = call <2 x double> @llvm.fma.v2f64(<2 x double> %274, <2 x double> %value_phi170, <2 x double> %value_phi176)
  %276 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i282, <2 x double> %value_phi172, <2 x double> %275)
  %277 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i283, <2 x double> %value_phi172, <2 x double> %value_phi177)
  %278 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i282, <2 x double> %value_phi170, <2 x double> %277)
  %res.i284 = shufflevector <2 x double> %276, <2 x double> %278, <4 x i32> <i32 0, i32 2, i32 1, i32 3>
  %279 = getelementptr i8, ptr %164, i64 %261
  %280 = getelementptr i8, ptr %279, i64 -16
  store <4 x double> %res.i284, ptr %280, align 8
  %281 = add i64 %value_phi156, 2
  br label %L939

L939:                                             ; preds = %L916, %L823
  %value_phi180 = phi i64 [ %281, %L916 ], [ %value_phi156, %L823 ]
  %.not328 = icmp sgt i64 %value_phi180, %"m::Int64"
  br i1 %.not328, label %L1061, label %L944

L944:                                             ; preds = %L939
  %".n::Int64214" = call i64 @llvm.smax.i64(i64 %"n::Int64", i64 0)
  %282 = icmp slt i64 %"n::Int64", 1
  br i1 %282, label %L1000, label %L962.preheader

L962.preheader:                                   ; preds = %L944
  %283 = add i64 %value_phi180, 1152921504606846975
  br label %L962

L962:                                             ; preds = %L962, %L962.preheader
  %value_phi185 = phi i64 [ %298, %L962 ], [ 1, %L962.preheader ]
  %value_phi187 = phi <1 x double> [ %297, %L962 ], [ zeroinitializer, %L962.preheader ]
  %value_phi188 = phi <1 x double> [ %295, %L962 ], [ zeroinitializer, %L962.preheader ]
  %284 = getelementptr [2 x double], ptr %163, i64 %value_phi185
  %285 = getelementptr [2 x double], ptr %284, i64 -1
  %pointerref190.sroa.0.0.copyload = load double, ptr %285, align 1
  %pointerref190.sroa.2.0..sroa_idx = getelementptr [2 x double], ptr %284, i64 -1, i64 1
  %pointerref190.sroa.2.0.copyload = load double, ptr %pointerref190.sroa.2.0..sroa_idx, align 1
  %286 = insertelement <1 x double> poison, double %pointerref190.sroa.0.0.copyload, i64 0
  %287 = insertelement <1 x double> poison, double %pointerref190.sroa.2.0.copyload, i64 0
  %288 = add nuw i64 %value_phi185, 1152921504606846975
  %289 = mul i64 %288, %"A::Array.size.sroa.0.0.copyload"
  %290 = add i64 %283, %289
  %291 = shl i64 %290, 4
  %292 = getelementptr i8, ptr %2, i64 %291
  %res.i285 = load <2 x double>, ptr %292, align 8
  %res.i286 = shufflevector <2 x double> %res.i285, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i287 = shufflevector <2 x double> %res.i285, <2 x double> poison, <1 x i32> <i32 1>
  %293 = fneg <1 x double> %res.i287
  %294 = call <1 x double> @llvm.fma.v1f64(<1 x double> %res.i286, <1 x double> %286, <1 x double> %value_phi188)
  %295 = call <1 x double> @llvm.fma.v1f64(<1 x double> %293, <1 x double> %287, <1 x double> %294)
  %296 = call <1 x double> @llvm.fma.v1f64(<1 x double> %res.i286, <1 x double> %287, <1 x double> %value_phi187)
  %297 = call <1 x double> @llvm.fma.v1f64(<1 x double> %res.i287, <1 x double> %286, <1 x double> %296)
  %.not329.not = icmp eq i64 %value_phi185, %".n::Int64214"
  %298 = add nuw i64 %value_phi185, 1
  br i1 %.not329.not, label %L1000, label %L962

L1000:                                            ; preds = %L962, %L944
  %value_phi194 = phi <1 x double> [ zeroinitializer, %L944 ], [ %297, %L962 ]
  %value_phi196 = phi <1 x double> [ zeroinitializer, %L944 ], [ %295, %L962 ]
  %"\CE\B2::Complex.unbox198" = load double, ptr %"\CE\B2::Complex", align 8
  %299 = fcmp une double %"\CE\B2::Complex.unbox198", 0.000000e+00
  %"\CE\B2::Complex.im_ptr199" = getelementptr inbounds i8, ptr %"\CE\B2::Complex", i64 8
  %"\CE\B2::Complex.im_ptr199.unbox" = load double, ptr %"\CE\B2::Complex.im_ptr199", align 8
  %300 = fcmp une double %"\CE\B2::Complex.im_ptr199.unbox", 0.000000e+00
  %.not332 = or i1 %299, %300
  %301 = shl i64 %value_phi180, 4
  br i1 %.not332, label %L1013, label %L1032

L1013:                                            ; preds = %L1000
  %302 = getelementptr i8, ptr %164, i64 %301
  %303 = getelementptr i8, ptr %302, i64 -16
  %res.i289 = load <2 x double>, ptr %303, align 8
  %res.i290 = shufflevector <2 x double> %res.i289, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i291 = shufflevector <2 x double> %res.i289, <2 x double> poison, <1 x i32> <i32 1>
  %304 = insertelement <1 x double> poison, double %"\CE\B2::Complex.unbox198", i64 0
  %305 = insertelement <1 x double> poison, double %"\CE\B2::Complex.im_ptr199.unbox", i64 0
  %306 = fneg <1 x double> %305
  %307 = fmul <1 x double> %res.i290, %304
  %308 = call <1 x double> @llvm.fma.v1f64(<1 x double> %306, <1 x double> %res.i291, <1 x double> %307)
  %309 = fmul <1 x double> %res.i291, %304
  %310 = call <1 x double> @llvm.fma.v1f64(<1 x double> %305, <1 x double> %res.i290, <1 x double> %309)
  br label %L1032

L1032:                                            ; preds = %L1013, %L1000
  %value_phi200 = phi <1 x double> [ %308, %L1013 ], [ <double -0.000000e+00>, %L1000 ]
  %value_phi201 = phi <1 x double> [ %310, %L1013 ], [ <double -0.000000e+00>, %L1000 ]
  %311 = load <1 x double>, ptr %"\CE\B1::Complex", align 8
  %"\CE\B1::Complex.im_ptr203" = getelementptr inbounds i8, ptr %"\CE\B1::Complex", i64 8
  %312 = load <1 x double>, ptr %"\CE\B1::Complex.im_ptr203", align 8
  %313 = fneg <1 x double> %312
  %314 = call <1 x double> @llvm.fma.v1f64(<1 x double> %313, <1 x double> %value_phi194, <1 x double> %value_phi200)
  %315 = call <1 x double> @llvm.fma.v1f64(<1 x double> %311, <1 x double> %value_phi196, <1 x double> %314)
  %316 = call <1 x double> @llvm.fma.v1f64(<1 x double> %312, <1 x double> %value_phi196, <1 x double> %value_phi201)
  %317 = call <1 x double> @llvm.fma.v1f64(<1 x double> %311, <1 x double> %value_phi194, <1 x double> %316)
  %res.i288 = shufflevector <1 x double> %315, <1 x double> %317, <2 x i32> <i32 0, i32 1>
  %318 = getelementptr i8, ptr %164, i64 %301
  %319 = getelementptr i8, ptr %318, i64 -16
  store <2 x double> %res.i288, ptr %319, align 8
  br label %L1061

L1061:                                            ; preds = %L1032, %L939, %L566, %L513
  ret void
}
