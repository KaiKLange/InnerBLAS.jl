; Function Signature: gemv_kernel!(InnerBLAS.Vectorized{8, 1}, InnerBLAS.UnitStride, InnerBLAS.ConjTrans, Base.Complex{Float64}, Array{Base.Complex{Float64}, 2}, Array{Base.Complex{Float64}, 1}, Base.Complex{Float64}, Array{Base.Complex{Float64}, 1}, Int64, Int64, Nothing)
; Function Attrs: noinline
define void @"julia_gemv_kernel!_4865"(ptr nocapture noundef nonnull readonly align 8 dereferenceable(16) %"\CE\B1::Complex", ptr noundef nonnull align 8 dereferenceable(32) %"A::Array", ptr noundef nonnull align 8 dereferenceable(24) %"x::Array", ptr nocapture noundef nonnull readonly align 8 dereferenceable(16) %"\CE\B2::Complex", ptr noundef nonnull align 8 dereferenceable(24) %"y::Array", i64 signext %"m::Int64", i64 signext %"n::Int64") #0 {
top:
  %0 = icmp sgt i64 %"m::Int64", 4611686018427387903
  br i1 %0, label %L4, label %L6

L4:                                               ; preds = %top
  call void @j_throw_vectorized_length_4926(ptr nonnull @"jl_sym#gemv!#4927.jit", i64 signext %"m::Int64") #7
  unreachable

L6:                                               ; preds = %top
  %1 = icmp sgt i64 %"n::Int64", 4611686018427387903
  br i1 %1, label %L9, label %L11

L9:                                               ; preds = %L6
  call void @j_throw_vectorized_length_4926(ptr nonnull @"jl_sym#gemv!#4927.jit", i64 signext %"n::Int64") #7
  unreachable

L11:                                              ; preds = %L6
  %2 = load ptr, ptr %"A::Array", align 8
  %"A::Array.size_ptr" = getelementptr inbounds i8, ptr %"A::Array", i64 16
  %"A::Array.size.sroa.0.0.copyload" = load i64, ptr %"A::Array.size_ptr", align 8
  %3 = load ptr, ptr %"x::Array", align 8
  %4 = load ptr, ptr %"y::Array", align 8
  %.not172 = icmp slt i64 %"m::Int64", 1
  br i1 %.not172, label %L261.preheader, label %L32.lr.ph

L32.lr.ph:                                        ; preds = %L11
  %.not149160 = icmp slt i64 %"n::Int64", 8
  %invariant.gep = getelementptr i8, ptr %3, i64 -16
  %"\CE\B2::Complex.unbox" = load double, ptr %"\CE\B2::Complex", align 8
  %5 = fcmp une double %"\CE\B2::Complex.unbox", 0.000000e+00
  %"\CE\B2::Complex.im_ptr" = getelementptr inbounds i8, ptr %"\CE\B2::Complex", i64 8
  %"\CE\B2::Complex.im_ptr.unbox" = load double, ptr %"\CE\B2::Complex.im_ptr", align 8
  %6 = fcmp une double %"\CE\B2::Complex.im_ptr.unbox", 0.000000e+00
  %.not153 = or i1 %5, %6
  %7 = fneg double %"\CE\B2::Complex.im_ptr.unbox"
  %"\CE\B1::Complex.im_ptr" = getelementptr inbounds i8, ptr %"\CE\B1::Complex", i64 8
  %"\CE\B1::Complex.im_ptr.unbox" = load double, ptr %"\CE\B1::Complex.im_ptr", align 8
  %8 = fneg double %"\CE\B1::Complex.im_ptr.unbox"
  %"\CE\B1::Complex.unbox" = load double, ptr %"\CE\B1::Complex", align 8
  br label %L32

L261.preheader:                                   ; preds = %L253, %L11
  %value_phi.lcssa = phi i64 [ 1, %L11 ], [ %62, %L253 ]
  %.not154188 = icmp sgt i64 %value_phi.lcssa, %"m::Int64"
  br i1 %.not154188, label %L494, label %L264.lr.ph

L264.lr.ph:                                       ; preds = %L261.preheader
  %.not155175 = icmp slt i64 %"n::Int64", 8
  %invariant.gep190 = getelementptr i8, ptr %3, i64 -16
  %"\CE\B2::Complex.unbox80" = load double, ptr %"\CE\B2::Complex", align 8
  %9 = fcmp une double %"\CE\B2::Complex.unbox80", 0.000000e+00
  %"\CE\B2::Complex.im_ptr81" = getelementptr inbounds i8, ptr %"\CE\B2::Complex", i64 8
  %"\CE\B2::Complex.im_ptr81.unbox" = load double, ptr %"\CE\B2::Complex.im_ptr81", align 8
  %10 = fcmp une double %"\CE\B2::Complex.im_ptr81.unbox", 0.000000e+00
  %.not159 = or i1 %9, %10
  %11 = fneg double %"\CE\B2::Complex.im_ptr81.unbox"
  %"\CE\B1::Complex.im_ptr84" = getelementptr inbounds i8, ptr %"\CE\B1::Complex", i64 8
  %"\CE\B1::Complex.im_ptr84.unbox" = load double, ptr %"\CE\B1::Complex.im_ptr84", align 8
  %12 = fneg double %"\CE\B1::Complex.im_ptr84.unbox"
  %"\CE\B1::Complex.unbox86" = load double, ptr %"\CE\B1::Complex", align 8
  br label %L264

L32:                                              ; preds = %L253, %L32.lr.ph
  %value_phi173 = phi i64 [ 1, %L32.lr.ph ], [ %62, %L253 ]
  br i1 %.not149160, label %L76, label %L45.lr.ph

L45.lr.ph:                                        ; preds = %L32
  %13 = add i64 %value_phi173, 1152921504606846975
  %14 = mul i64 %13, %"A::Array.size.sroa.0.0.copyload"
  %15 = add i64 %14, 1152921504606846975
  br label %L45

L45:                                              ; preds = %L45, %L45.lr.ph
  %value_phi5163 = phi <8 x double> [ zeroinitializer, %L45.lr.ph ], [ %21, %L45 ]
  %value_phi2162 = phi <8 x double> [ zeroinitializer, %L45.lr.ph ], [ %24, %L45 ]
  %value_phi1161 = phi i64 [ 1, %L45.lr.ph ], [ %25, %L45 ]
  %16 = shl i64 %value_phi1161, 4
  %gep = getelementptr i8, ptr %invariant.gep, i64 %16
  %res.i = load <16 x double>, ptr %gep, align 8
  %res.i114 = shufflevector <16 x double> %res.i, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i115 = shufflevector <16 x double> %res.i, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %17 = add i64 %15, %value_phi1161
  %18 = shl i64 %17, 4
  %19 = getelementptr i8, ptr %2, i64 %18
  %res.i116 = load <16 x double>, ptr %19, align 8
  %res.i117 = shufflevector <16 x double> %res.i116, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i118 = shufflevector <16 x double> %res.i116, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %20 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i117, <8 x double> %res.i114, <8 x double> %value_phi5163)
  %21 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i118, <8 x double> %res.i115, <8 x double> %20)
  %22 = fneg <8 x double> %res.i118
  %23 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i117, <8 x double> %res.i115, <8 x double> %value_phi2162)
  %24 = call <8 x double> @llvm.fma.v8f64(<8 x double> %22, <8 x double> %res.i114, <8 x double> %23)
  %25 = add i64 %value_phi1161, 8
  %26 = add i64 %value_phi1161, 15
  %.not149 = icmp sgt i64 %26, %"n::Int64"
  br i1 %.not149, label %L76, label %L45

L76:                                              ; preds = %L45, %L32
  %value_phi1.lcssa = phi i64 [ 1, %L32 ], [ %25, %L45 ]
  %value_phi2.lcssa = phi <8 x double> [ zeroinitializer, %L32 ], [ %24, %L45 ]
  %value_phi5.lcssa = phi <8 x double> [ zeroinitializer, %L32 ], [ %21, %L45 ]
  %res.i119 = shufflevector <8 x double> %value_phi5.lcssa, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i120 = shufflevector <8 x double> %value_phi5.lcssa, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %27 = fadd <4 x double> %res.i119, %res.i120
  %res.i121 = shufflevector <4 x double> %27, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i122 = shufflevector <4 x double> %27, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %28 = fadd <2 x double> %res.i121, %res.i122
  %res.i123 = shufflevector <2 x double> %28, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i124 = shufflevector <2 x double> %28, <2 x double> poison, <1 x i32> <i32 1>
  %29 = fadd <1 x double> %res.i123, %res.i124
  %30 = extractelement <1 x double> %29, i64 0
  %res.i125 = shufflevector <8 x double> %value_phi2.lcssa, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i126 = shufflevector <8 x double> %value_phi2.lcssa, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %31 = fadd <4 x double> %res.i125, %res.i126
  %res.i127 = shufflevector <4 x double> %31, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i128 = shufflevector <4 x double> %31, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %32 = fadd <2 x double> %res.i127, %res.i128
  %res.i129 = shufflevector <2 x double> %32, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i130 = shufflevector <2 x double> %32, <2 x double> poison, <1 x i32> <i32 1>
  %33 = fadd <1 x double> %res.i129, %res.i130
  %34 = extractelement <1 x double> %33, i64 0
  %.not150166 = icmp sgt i64 %value_phi1.lcssa, %"n::Int64"
  br i1 %.not150166, label %L179, label %L177.lr.ph

L177.lr.ph:                                       ; preds = %L76
  %35 = add i64 %value_phi173, 1152921504606846975
  %36 = mul i64 %35, %"A::Array.size.sroa.0.0.copyload"
  %37 = add i64 %36, 1152921504606846975
  br label %L177

L177:                                             ; preds = %L177, %L177.lr.ph
  %value_phi12169 = phi i64 [ %value_phi1.lcssa, %L177.lr.ph ], [ %48, %L177 ]
  %value_phi9168 = phi double [ 0.000000e+00, %L177.lr.ph ], [ %47, %L177 ]
  %value_phi8167 = phi double [ 0.000000e+00, %L177.lr.ph ], [ %45, %L177 ]
  %38 = getelementptr [2 x double], ptr %3, i64 %value_phi12169
  %39 = getelementptr [2 x double], ptr %38, i64 -1
  %pointerref.sroa.0.0.copyload = load double, ptr %39, align 1
  %pointerref.sroa.5.0..sroa_idx = getelementptr [2 x double], ptr %38, i64 -1, i64 1
  %pointerref.sroa.5.0.copyload = load double, ptr %pointerref.sroa.5.0..sroa_idx, align 1
  %40 = add i64 %37, %value_phi12169
  %41 = shl i64 %40, 4
  %42 = getelementptr i8, ptr %2, i64 %41
  %pointerref13.sroa.0.0.copyload = load double, ptr %42, align 1
  %pointerref13.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %42, i64 8
  %pointerref13.sroa.5.0.copyload = load double, ptr %pointerref13.sroa.5.0..sroa_idx, align 1
  %43 = fneg double %pointerref13.sroa.5.0.copyload
  %44 = call double @llvm.fma.f64(double %pointerref13.sroa.0.0.copyload, double %pointerref.sroa.0.0.copyload, double %value_phi8167)
  %45 = call double @llvm.fma.f64(double %pointerref13.sroa.5.0.copyload, double %pointerref.sroa.5.0.copyload, double %44)
  %46 = call double @llvm.fma.f64(double %pointerref13.sroa.0.0.copyload, double %pointerref.sroa.5.0.copyload, double %value_phi9168)
  %47 = call double @llvm.fma.f64(double %43, double %pointerref.sroa.0.0.copyload, double %46)
  %48 = add i64 %value_phi12169, 1
  %.not150 = icmp sgt i64 %48, %"n::Int64"
  br i1 %.not150, label %L179, label %L177

L179:                                             ; preds = %L177, %L76
  %value_phi8.lcssa = phi double [ 0.000000e+00, %L76 ], [ %45, %L177 ]
  %value_phi9.lcssa = phi double [ 0.000000e+00, %L76 ], [ %47, %L177 ]
  %49 = fadd double %30, %value_phi8.lcssa
  %50 = fadd double %34, %value_phi9.lcssa
  br i1 %.not153, label %L208, label %L253

L208:                                             ; preds = %L179
  %51 = getelementptr [2 x double], ptr %4, i64 %value_phi173
  %52 = getelementptr [2 x double], ptr %51, i64 -1
  %pointerref39.sroa.0.0.copyload = load double, ptr %52, align 1
  %pointerref39.sroa.4.0..sroa_idx = getelementptr [2 x double], ptr %51, i64 -1, i64 1
  %pointerref39.sroa.4.0.copyload = load double, ptr %pointerref39.sroa.4.0..sroa_idx, align 1
  %53 = fmul double %pointerref39.sroa.0.0.copyload, %"\CE\B2::Complex.unbox"
  %54 = call double @llvm.fma.f64(double %7, double %pointerref39.sroa.4.0.copyload, double %53)
  %55 = fmul double %pointerref39.sroa.4.0.copyload, %"\CE\B2::Complex.unbox"
  %56 = call double @llvm.fma.f64(double %"\CE\B2::Complex.im_ptr.unbox", double %pointerref39.sroa.0.0.copyload, double %55)
  br label %L253

L253:                                             ; preds = %L208, %L179
  %value_phi27 = phi double [ -0.000000e+00, %L179 ], [ %54, %L208 ]
  %value_phi28 = phi double [ -0.000000e+00, %L179 ], [ %56, %L208 ]
  %57 = call double @llvm.fma.f64(double %8, double %50, double %value_phi27)
  %58 = call double @llvm.fma.f64(double %"\CE\B1::Complex.unbox", double %49, double %57)
  %59 = call double @llvm.fma.f64(double %"\CE\B1::Complex.im_ptr.unbox", double %49, double %value_phi28)
  %60 = call double @llvm.fma.f64(double %"\CE\B1::Complex.unbox", double %50, double %59)
  %pointerset_idx = shl i64 %value_phi173, 4
  %61 = getelementptr i8, ptr %4, i64 %pointerset_idx
  %pointerset_ptr = getelementptr i8, ptr %61, i64 -16
  store double %58, ptr %pointerset_ptr, align 1
  %"new::Complex.sroa.2.0.pointerset_ptr.sroa_idx" = getelementptr i8, ptr %61, i64 -8
  store double %60, ptr %"new::Complex.sroa.2.0.pointerset_ptr.sroa_idx", align 1
  %62 = add i64 %value_phi173, 1
  %.not = icmp sgt i64 %62, %"m::Int64"
  br i1 %.not, label %L261.preheader, label %L32

L264:                                             ; preds = %L485, %L264.lr.ph
  %value_phi51189 = phi i64 [ %value_phi.lcssa, %L264.lr.ph ], [ %112, %L485 ]
  br i1 %.not155175, label %L308, label %L277.lr.ph

L277.lr.ph:                                       ; preds = %L264
  %63 = add i64 %value_phi51189, 1152921504606846975
  %64 = mul i64 %63, %"A::Array.size.sroa.0.0.copyload"
  %65 = add i64 %64, 1152921504606846975
  br label %L277

L277:                                             ; preds = %L277, %L277.lr.ph
  %value_phi56178 = phi <8 x double> [ zeroinitializer, %L277.lr.ph ], [ %71, %L277 ]
  %value_phi53177 = phi <8 x double> [ zeroinitializer, %L277.lr.ph ], [ %74, %L277 ]
  %value_phi52176 = phi i64 [ 1, %L277.lr.ph ], [ %75, %L277 ]
  %66 = shl i64 %value_phi52176, 4
  %gep191 = getelementptr i8, ptr %invariant.gep190, i64 %66
  %res.i131 = load <16 x double>, ptr %gep191, align 8
  %res.i132 = shufflevector <16 x double> %res.i131, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i133 = shufflevector <16 x double> %res.i131, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %67 = add i64 %65, %value_phi52176
  %68 = shl i64 %67, 4
  %69 = getelementptr i8, ptr %2, i64 %68
  %res.i134 = load <16 x double>, ptr %69, align 8
  %res.i135 = shufflevector <16 x double> %res.i134, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i136 = shufflevector <16 x double> %res.i134, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %70 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i135, <8 x double> %res.i132, <8 x double> %value_phi56178)
  %71 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i136, <8 x double> %res.i133, <8 x double> %70)
  %72 = fneg <8 x double> %res.i136
  %73 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i135, <8 x double> %res.i133, <8 x double> %value_phi53177)
  %74 = call <8 x double> @llvm.fma.v8f64(<8 x double> %72, <8 x double> %res.i132, <8 x double> %73)
  %75 = add i64 %value_phi52176, 8
  %76 = add i64 %value_phi52176, 15
  %.not155 = icmp sgt i64 %76, %"n::Int64"
  br i1 %.not155, label %L308, label %L277

L308:                                             ; preds = %L277, %L264
  %value_phi52.lcssa = phi i64 [ 1, %L264 ], [ %75, %L277 ]
  %value_phi53.lcssa = phi <8 x double> [ zeroinitializer, %L264 ], [ %74, %L277 ]
  %value_phi56.lcssa = phi <8 x double> [ zeroinitializer, %L264 ], [ %71, %L277 ]
  %res.i137 = shufflevector <8 x double> %value_phi56.lcssa, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i138 = shufflevector <8 x double> %value_phi56.lcssa, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %77 = fadd <4 x double> %res.i137, %res.i138
  %res.i139 = shufflevector <4 x double> %77, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i140 = shufflevector <4 x double> %77, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %78 = fadd <2 x double> %res.i139, %res.i140
  %res.i141 = shufflevector <2 x double> %78, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i142 = shufflevector <2 x double> %78, <2 x double> poison, <1 x i32> <i32 1>
  %79 = fadd <1 x double> %res.i141, %res.i142
  %80 = extractelement <1 x double> %79, i64 0
  %res.i143 = shufflevector <8 x double> %value_phi53.lcssa, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i144 = shufflevector <8 x double> %value_phi53.lcssa, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %81 = fadd <4 x double> %res.i143, %res.i144
  %res.i145 = shufflevector <4 x double> %81, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i146 = shufflevector <4 x double> %81, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %82 = fadd <2 x double> %res.i145, %res.i146
  %res.i147 = shufflevector <2 x double> %82, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i148 = shufflevector <2 x double> %82, <2 x double> poison, <1 x i32> <i32 1>
  %83 = fadd <1 x double> %res.i147, %res.i148
  %84 = extractelement <1 x double> %83, i64 0
  %.not156182 = icmp sgt i64 %value_phi52.lcssa, %"n::Int64"
  br i1 %.not156182, label %L411, label %L409.lr.ph

L409.lr.ph:                                       ; preds = %L308
  %85 = add i64 %value_phi51189, 1152921504606846975
  %86 = mul i64 %85, %"A::Array.size.sroa.0.0.copyload"
  %87 = add i64 %86, 1152921504606846975
  br label %L409

L409:                                             ; preds = %L409, %L409.lr.ph
  %value_phi63185 = phi i64 [ %value_phi52.lcssa, %L409.lr.ph ], [ %98, %L409 ]
  %value_phi60184 = phi double [ 0.000000e+00, %L409.lr.ph ], [ %97, %L409 ]
  %value_phi59183 = phi double [ 0.000000e+00, %L409.lr.ph ], [ %95, %L409 ]
  %88 = getelementptr [2 x double], ptr %3, i64 %value_phi63185
  %89 = getelementptr [2 x double], ptr %88, i64 -1
  %pointerref65.sroa.0.0.copyload = load double, ptr %89, align 1
  %pointerref65.sroa.5.0..sroa_idx = getelementptr [2 x double], ptr %88, i64 -1, i64 1
  %pointerref65.sroa.5.0.copyload = load double, ptr %pointerref65.sroa.5.0..sroa_idx, align 1
  %90 = add i64 %87, %value_phi63185
  %91 = shl i64 %90, 4
  %92 = getelementptr i8, ptr %2, i64 %91
  %pointerref66.sroa.0.0.copyload = load double, ptr %92, align 1
  %pointerref66.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %92, i64 8
  %pointerref66.sroa.5.0.copyload = load double, ptr %pointerref66.sroa.5.0..sroa_idx, align 1
  %93 = fneg double %pointerref66.sroa.5.0.copyload
  %94 = call double @llvm.fma.f64(double %pointerref66.sroa.0.0.copyload, double %pointerref65.sroa.0.0.copyload, double %value_phi59183)
  %95 = call double @llvm.fma.f64(double %pointerref66.sroa.5.0.copyload, double %pointerref65.sroa.5.0.copyload, double %94)
  %96 = call double @llvm.fma.f64(double %pointerref66.sroa.0.0.copyload, double %pointerref65.sroa.5.0.copyload, double %value_phi60184)
  %97 = call double @llvm.fma.f64(double %93, double %pointerref65.sroa.0.0.copyload, double %96)
  %98 = add i64 %value_phi63185, 1
  %.not156 = icmp sgt i64 %98, %"n::Int64"
  br i1 %.not156, label %L411, label %L409

L411:                                             ; preds = %L409, %L308
  %value_phi59.lcssa = phi double [ 0.000000e+00, %L308 ], [ %95, %L409 ]
  %value_phi60.lcssa = phi double [ 0.000000e+00, %L308 ], [ %97, %L409 ]
  %99 = fadd double %80, %value_phi59.lcssa
  %100 = fadd double %84, %value_phi60.lcssa
  br i1 %.not159, label %L440, label %L485

L440:                                             ; preds = %L411
  %101 = getelementptr [2 x double], ptr %4, i64 %value_phi51189
  %102 = getelementptr [2 x double], ptr %101, i64 -1
  %pointerref100.sroa.0.0.copyload = load double, ptr %102, align 1
  %pointerref100.sroa.4.0..sroa_idx = getelementptr [2 x double], ptr %101, i64 -1, i64 1
  %pointerref100.sroa.4.0.copyload = load double, ptr %pointerref100.sroa.4.0..sroa_idx, align 1
  %103 = fmul double %pointerref100.sroa.0.0.copyload, %"\CE\B2::Complex.unbox80"
  %104 = call double @llvm.fma.f64(double %11, double %pointerref100.sroa.4.0.copyload, double %103)
  %105 = fmul double %pointerref100.sroa.4.0.copyload, %"\CE\B2::Complex.unbox80"
  %106 = call double @llvm.fma.f64(double %"\CE\B2::Complex.im_ptr81.unbox", double %pointerref100.sroa.0.0.copyload, double %105)
  br label %L485

L485:                                             ; preds = %L440, %L411
  %value_phi82 = phi double [ -0.000000e+00, %L411 ], [ %104, %L440 ]
  %value_phi83 = phi double [ -0.000000e+00, %L411 ], [ %106, %L440 ]
  %107 = call double @llvm.fma.f64(double %12, double %100, double %value_phi82)
  %108 = call double @llvm.fma.f64(double %"\CE\B1::Complex.unbox86", double %99, double %107)
  %109 = call double @llvm.fma.f64(double %"\CE\B1::Complex.im_ptr84.unbox", double %99, double %value_phi83)
  %110 = call double @llvm.fma.f64(double %"\CE\B1::Complex.unbox86", double %100, double %109)
  %pointerset_idx93 = shl i64 %value_phi51189, 4
  %111 = getelementptr i8, ptr %4, i64 %pointerset_idx93
  %pointerset_ptr95 = getelementptr i8, ptr %111, i64 -16
  store double %108, ptr %pointerset_ptr95, align 1
  %"new::Complex92.sroa.2.0.pointerset_ptr95.sroa_idx" = getelementptr i8, ptr %111, i64 -8
  store double %110, ptr %"new::Complex92.sroa.2.0.pointerset_ptr95.sroa_idx", align 1
  %112 = add i64 %value_phi51189, 1
  %.not154 = icmp sgt i64 %112, %"m::Int64"
  br i1 %.not154, label %L494, label %L264

L494:                                             ; preds = %L485, %L261.preheader
  ret void
}
