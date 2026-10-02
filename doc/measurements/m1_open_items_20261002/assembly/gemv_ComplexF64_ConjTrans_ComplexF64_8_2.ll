; Function Signature: gemv_kernel!(InnerBLAS.Vectorized{8, 2}, InnerBLAS.UnitStride, InnerBLAS.ConjTrans, Base.Complex{Float64}, Array{Base.Complex{Float64}, 2}, Array{Base.Complex{Float64}, 1}, Base.Complex{Float64}, Array{Base.Complex{Float64}, 1}, Int64, Int64, Nothing)
; Function Attrs: noinline
define void @"julia_gemv_kernel!_5985"(ptr nocapture noundef nonnull readonly align 8 dereferenceable(16) %"\CE\B1::Complex", ptr noundef nonnull align 8 dereferenceable(32) %"A::Array", ptr noundef nonnull align 8 dereferenceable(24) %"x::Array", ptr nocapture noundef nonnull readonly align 8 dereferenceable(16) %"\CE\B2::Complex", ptr noundef nonnull align 8 dereferenceable(24) %"y::Array", i64 signext %"m::Int64", i64 signext %"n::Int64") #0 {
top:
  %0 = icmp sgt i64 %"m::Int64", 4611686018427387903
  br i1 %0, label %L4, label %L6

L4:                                               ; preds = %top
  call void @j_throw_vectorized_length_6072(ptr nonnull @"jl_sym#gemv!#6073.jit", i64 signext %"m::Int64") #9
  unreachable

L6:                                               ; preds = %top
  %1 = icmp sgt i64 %"n::Int64", 4611686018427387903
  br i1 %1, label %L9, label %L11

L9:                                               ; preds = %L6
  call void @j_throw_vectorized_length_6072(ptr nonnull @"jl_sym#gemv!#6073.jit", i64 signext %"n::Int64") #9
  unreachable

L11:                                              ; preds = %L6
  %2 = load ptr, ptr %"A::Array", align 8
  %"A::Array.size_ptr" = getelementptr inbounds i8, ptr %"A::Array", i64 16
  %"A::Array.size.sroa.0.0.copyload" = load i64, ptr %"A::Array.size_ptr", align 8
  %3 = load ptr, ptr %"x::Array", align 8
  %4 = load ptr, ptr %"y::Array", align 8
  %.not228 = icmp slt i64 %"m::Int64", 2
  br i1 %.not228, label %L405.preheader, label %L32.lr.ph

L32.lr.ph:                                        ; preds = %L11
  %.not200212 = icmp slt i64 %"n::Int64", 8
  %invariant.gep = getelementptr i8, ptr %3, i64 -16
  %"\CE\B2::Complex.unbox" = load double, ptr %"\CE\B2::Complex", align 8
  %5 = fcmp une double %"\CE\B2::Complex.unbox", 0.000000e+00
  %"\CE\B2::Complex.im_ptr" = getelementptr inbounds i8, ptr %"\CE\B2::Complex", i64 8
  %"\CE\B2::Complex.im_ptr.unbox" = load double, ptr %"\CE\B2::Complex.im_ptr", align 8
  %6 = fcmp une double %"\CE\B2::Complex.im_ptr.unbox", 0.000000e+00
  %.not204 = or i1 %5, %6
  %7 = fneg double %"\CE\B2::Complex.im_ptr.unbox"
  %"\CE\B1::Complex.im_ptr" = getelementptr inbounds i8, ptr %"\CE\B1::Complex", i64 8
  %"\CE\B1::Complex.im_ptr.unbox" = load double, ptr %"\CE\B1::Complex.im_ptr", align 8
  %8 = fneg double %"\CE\B1::Complex.im_ptr.unbox"
  %"\CE\B1::Complex.unbox" = load double, ptr %"\CE\B1::Complex", align 8
  br label %L32

L405.preheader:                                   ; preds = %L403, %L11
  %value_phi.lcssa = phi i64 [ 1, %L11 ], [ %.pre-phi, %L403 ]
  %.not206244 = icmp sgt i64 %value_phi.lcssa, %"m::Int64"
  br i1 %.not206244, label %L638, label %L408.lr.ph

L408.lr.ph:                                       ; preds = %L405.preheader
  %.not207231 = icmp slt i64 %"n::Int64", 8
  %invariant.gep246 = getelementptr i8, ptr %3, i64 -16
  %"\CE\B2::Complex.unbox114" = load double, ptr %"\CE\B2::Complex", align 8
  %9 = fcmp une double %"\CE\B2::Complex.unbox114", 0.000000e+00
  %"\CE\B2::Complex.im_ptr115" = getelementptr inbounds i8, ptr %"\CE\B2::Complex", i64 8
  %"\CE\B2::Complex.im_ptr115.unbox" = load double, ptr %"\CE\B2::Complex.im_ptr115", align 8
  %10 = fcmp une double %"\CE\B2::Complex.im_ptr115.unbox", 0.000000e+00
  %.not211 = or i1 %9, %10
  %11 = fneg double %"\CE\B2::Complex.im_ptr115.unbox"
  %"\CE\B1::Complex.im_ptr118" = getelementptr inbounds i8, ptr %"\CE\B1::Complex", i64 8
  %"\CE\B1::Complex.im_ptr118.unbox" = load double, ptr %"\CE\B1::Complex.im_ptr118", align 8
  %12 = fneg double %"\CE\B1::Complex.im_ptr118.unbox"
  %"\CE\B1::Complex.unbox120" = load double, ptr %"\CE\B1::Complex", align 8
  br label %L408

L32:                                              ; preds = %L403, %L32.lr.ph
  %value_phi229 = phi i64 [ 1, %L32.lr.ph ], [ %.pre-phi, %L403 ]
  br i1 %.not200212, label %L103, label %L53.lr.ph

L53.lr.ph:                                        ; preds = %L32
  %13 = add i64 %value_phi229, 1152921504606846975
  %14 = mul i64 %13, %"A::Array.size.sroa.0.0.copyload"
  %15 = add i64 %14, 1152921504606846975
  %16 = mul i64 %value_phi229, %"A::Array.size.sroa.0.0.copyload"
  %17 = add i64 %16, 1152921504606846975
  br label %L53

L53:                                              ; preds = %L53, %L53.lr.ph
  %value_phi10217 = phi <8 x double> [ zeroinitializer, %L53.lr.ph ], [ %31, %L53 ]
  %value_phi8216 = phi <8 x double> [ zeroinitializer, %L53.lr.ph ], [ %23, %L53 ]
  %value_phi4215 = phi <8 x double> [ zeroinitializer, %L53.lr.ph ], [ %34, %L53 ]
  %value_phi2214 = phi <8 x double> [ zeroinitializer, %L53.lr.ph ], [ %26, %L53 ]
  %value_phi1213 = phi i64 [ 1, %L53.lr.ph ], [ %35, %L53 ]
  %18 = shl i64 %value_phi1213, 4
  %gep = getelementptr i8, ptr %invariant.gep, i64 %18
  %res.i = load <16 x double>, ptr %gep, align 8
  %res.i150 = shufflevector <16 x double> %res.i, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i151 = shufflevector <16 x double> %res.i, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %19 = add i64 %15, %value_phi1213
  %20 = shl i64 %19, 4
  %21 = getelementptr i8, ptr %2, i64 %20
  %res.i152 = load <16 x double>, ptr %21, align 8
  %res.i153 = shufflevector <16 x double> %res.i152, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i154 = shufflevector <16 x double> %res.i152, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %22 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i153, <8 x double> %res.i150, <8 x double> %value_phi8216)
  %23 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i154, <8 x double> %res.i151, <8 x double> %22)
  %24 = fneg <8 x double> %res.i154
  %25 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i153, <8 x double> %res.i151, <8 x double> %value_phi2214)
  %26 = call <8 x double> @llvm.fma.v8f64(<8 x double> %24, <8 x double> %res.i150, <8 x double> %25)
  %27 = add i64 %17, %value_phi1213
  %28 = shl i64 %27, 4
  %29 = getelementptr i8, ptr %2, i64 %28
  %res.i155 = load <16 x double>, ptr %29, align 8
  %res.i156 = shufflevector <16 x double> %res.i155, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i157 = shufflevector <16 x double> %res.i155, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %30 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i156, <8 x double> %res.i150, <8 x double> %value_phi10217)
  %31 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i157, <8 x double> %res.i151, <8 x double> %30)
  %32 = fneg <8 x double> %res.i157
  %33 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i156, <8 x double> %res.i151, <8 x double> %value_phi4215)
  %34 = call <8 x double> @llvm.fma.v8f64(<8 x double> %32, <8 x double> %res.i150, <8 x double> %33)
  %35 = add i64 %value_phi1213, 8
  %36 = add i64 %value_phi1213, 15
  %.not200 = icmp sgt i64 %36, %"n::Int64"
  br i1 %.not200, label %L103, label %L53

L103:                                             ; preds = %L53, %L32
  %value_phi1.lcssa = phi i64 [ 1, %L32 ], [ %35, %L53 ]
  %value_phi2.lcssa = phi <8 x double> [ zeroinitializer, %L32 ], [ %26, %L53 ]
  %value_phi4.lcssa = phi <8 x double> [ zeroinitializer, %L32 ], [ %34, %L53 ]
  %value_phi8.lcssa = phi <8 x double> [ zeroinitializer, %L32 ], [ %23, %L53 ]
  %value_phi10.lcssa = phi <8 x double> [ zeroinitializer, %L32 ], [ %31, %L53 ]
  %res.i158 = shufflevector <8 x double> %value_phi8.lcssa, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i159 = shufflevector <8 x double> %value_phi8.lcssa, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %37 = fadd <4 x double> %res.i158, %res.i159
  %res.i160 = shufflevector <4 x double> %37, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i161 = shufflevector <4 x double> %37, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %38 = fadd <2 x double> %res.i160, %res.i161
  %res.i162 = shufflevector <2 x double> %38, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i163 = shufflevector <2 x double> %38, <2 x double> poison, <1 x i32> <i32 1>
  %39 = fadd <1 x double> %res.i162, %res.i163
  %40 = extractelement <1 x double> %39, i64 0
  %res.i164 = shufflevector <8 x double> %value_phi2.lcssa, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i165 = shufflevector <8 x double> %value_phi2.lcssa, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %41 = fadd <4 x double> %res.i164, %res.i165
  %res.i166 = shufflevector <4 x double> %41, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i167 = shufflevector <4 x double> %41, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %42 = fadd <2 x double> %res.i166, %res.i167
  %res.i168 = shufflevector <2 x double> %42, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i169 = shufflevector <2 x double> %42, <2 x double> poison, <1 x i32> <i32 1>
  %43 = fadd <1 x double> %res.i168, %res.i169
  %44 = extractelement <1 x double> %43, i64 0
  %res.i170 = shufflevector <8 x double> %value_phi10.lcssa, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i171 = shufflevector <8 x double> %value_phi10.lcssa, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %45 = fadd <4 x double> %res.i170, %res.i171
  %res.i172 = shufflevector <4 x double> %45, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i173 = shufflevector <4 x double> %45, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %46 = fadd <2 x double> %res.i172, %res.i173
  %res.i174 = shufflevector <2 x double> %46, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i175 = shufflevector <2 x double> %46, <2 x double> poison, <1 x i32> <i32 1>
  %47 = fadd <1 x double> %res.i174, %res.i175
  %48 = extractelement <1 x double> %47, i64 0
  %res.i176 = shufflevector <8 x double> %value_phi4.lcssa, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i177 = shufflevector <8 x double> %value_phi4.lcssa, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %49 = fadd <4 x double> %res.i176, %res.i177
  %res.i178 = shufflevector <4 x double> %49, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i179 = shufflevector <4 x double> %49, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %50 = fadd <2 x double> %res.i178, %res.i179
  %res.i180 = shufflevector <2 x double> %50, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i181 = shufflevector <2 x double> %50, <2 x double> poison, <1 x i32> <i32 1>
  %51 = fadd <1 x double> %res.i180, %res.i181
  %52 = extractelement <1 x double> %51, i64 0
  %.not201222 = icmp sgt i64 %value_phi1.lcssa, %"n::Int64"
  br i1 %.not201222, label %L302.preheader, label %guard_exit149.lr.ph

guard_exit149.lr.ph:                              ; preds = %L103
  %53 = add i64 %value_phi229, 1152921504606846975
  %54 = mul i64 %53, %"A::Array.size.sroa.0.0.copyload"
  %55 = add i64 %54, 1152921504606846975
  %56 = mul i64 %value_phi229, %"A::Array.size.sroa.0.0.copyload"
  %57 = add i64 %56, 1152921504606846975
  br label %guard_exit149

L302.preheader:                                   ; preds = %guard_exit149, %L103
  %.sroa.0259.0 = phi double [ 0.000000e+00, %L103 ], [ %158, %guard_exit149 ]
  %.sroa.4.0 = phi double [ 0.000000e+00, %L103 ], [ %160, %guard_exit149 ]
  %.sroa.8260.0 = phi double [ 0.000000e+00, %L103 ], [ %166, %guard_exit149 ]
  %.sroa.12.0 = phi double [ 0.000000e+00, %L103 ], [ %168, %guard_exit149 ]
  br i1 %.not204, label %L302.preheader.split.us, label %L302.preheader.split

L302.preheader.split.us:                          ; preds = %L302.preheader
  %58 = getelementptr [2 x double], ptr %4, i64 %value_phi229
  %59 = fadd double %40, %.sroa.0259.0
  %60 = fadd double %44, %.sroa.4.0
  %61 = getelementptr [2 x double], ptr %58, i64 -1
  %pointerref73.sroa.0.0.copyload.us = load double, ptr %61, align 1
  %pointerref73.sroa.4.0..sroa_idx.us = getelementptr [2 x double], ptr %58, i64 -1, i64 1
  %pointerref73.sroa.4.0.copyload.us = load double, ptr %pointerref73.sroa.4.0..sroa_idx.us, align 1
  %62 = fmul double %pointerref73.sroa.0.0.copyload.us, %"\CE\B2::Complex.unbox"
  %63 = call double @llvm.fma.f64(double %7, double %pointerref73.sroa.4.0.copyload.us, double %62)
  %64 = fmul double %pointerref73.sroa.4.0.copyload.us, %"\CE\B2::Complex.unbox"
  %65 = call double @llvm.fma.f64(double %"\CE\B2::Complex.im_ptr.unbox", double %pointerref73.sroa.0.0.copyload.us, double %64)
  %66 = call double @llvm.fma.f64(double %8, double %60, double %63)
  %67 = call double @llvm.fma.f64(double %"\CE\B1::Complex.unbox", double %59, double %66)
  %68 = call double @llvm.fma.f64(double %"\CE\B1::Complex.im_ptr.unbox", double %59, double %65)
  %69 = call double @llvm.fma.f64(double %"\CE\B1::Complex.unbox", double %60, double %68)
  %70 = shl i64 %value_phi229, 4
  %71 = getelementptr i8, ptr %4, i64 %70
  %pointerset_ptr.us = getelementptr i8, ptr %71, i64 -16
  store double %67, ptr %pointerset_ptr.us, align 1
  %"new::Complex65.sroa.2.0.pointerset_ptr.sroa_idx.us" = getelementptr i8, ptr %71, i64 -8
  store double %69, ptr %"new::Complex65.sroa.2.0.pointerset_ptr.sroa_idx.us", align 1
  %72 = fadd double %48, %.sroa.8260.0
  %73 = fadd double %52, %.sroa.12.0
  %pointerref73.sroa.0.0.copyload.us.1 = load double, ptr %58, align 1
  %pointerref73.sroa.4.0..sroa_idx.us.1 = getelementptr [2 x double], ptr %4, i64 %value_phi229, i64 1
  %pointerref73.sroa.4.0.copyload.us.1 = load double, ptr %pointerref73.sroa.4.0..sroa_idx.us.1, align 1
  %74 = fmul double %pointerref73.sroa.0.0.copyload.us.1, %"\CE\B2::Complex.unbox"
  %75 = call double @llvm.fma.f64(double %7, double %pointerref73.sroa.4.0.copyload.us.1, double %74)
  %76 = fmul double %pointerref73.sroa.4.0.copyload.us.1, %"\CE\B2::Complex.unbox"
  %77 = call double @llvm.fma.f64(double %"\CE\B2::Complex.im_ptr.unbox", double %pointerref73.sroa.0.0.copyload.us.1, double %76)
  %78 = call double @llvm.fma.f64(double %8, double %73, double %75)
  %79 = call double @llvm.fma.f64(double %"\CE\B1::Complex.unbox", double %72, double %78)
  %80 = call double @llvm.fma.f64(double %"\CE\B1::Complex.im_ptr.unbox", double %72, double %77)
  %81 = call double @llvm.fma.f64(double %"\CE\B1::Complex.unbox", double %73, double %80)
  %82 = add i64 %value_phi229, 2
  %pointerset_idx.us.1 = shl i64 %82, 4
  %83 = getelementptr i8, ptr %4, i64 %pointerset_idx.us.1
  %pointerset_ptr.us.1 = getelementptr i8, ptr %83, i64 -32
  store double %79, ptr %pointerset_ptr.us.1, align 1
  %"new::Complex65.sroa.2.0.pointerset_ptr.sroa_idx.us.1" = getelementptr i8, ptr %83, i64 -24
  store double %81, ptr %"new::Complex65.sroa.2.0.pointerset_ptr.sroa_idx.us.1", align 1
  br label %L403

L302.preheader.split:                             ; preds = %L302.preheader
  %84 = fadd double %40, %.sroa.0259.0
  %85 = fadd double %44, %.sroa.4.0
  %86 = fmul double %85, %8
  %87 = call double @llvm.fma.f64(double %"\CE\B1::Complex.unbox", double %84, double %86)
  %88 = fmul double %"\CE\B1::Complex.im_ptr.unbox", %84
  %89 = call double @llvm.fma.f64(double %"\CE\B1::Complex.unbox", double %85, double %88)
  %90 = shl i64 %value_phi229, 4
  %91 = getelementptr i8, ptr %4, i64 %90
  %pointerset_ptr = getelementptr i8, ptr %91, i64 -16
  store double %87, ptr %pointerset_ptr, align 1
  %"new::Complex65.sroa.2.0.pointerset_ptr.sroa_idx" = getelementptr i8, ptr %91, i64 -8
  store double %89, ptr %"new::Complex65.sroa.2.0.pointerset_ptr.sroa_idx", align 1
  %92 = fadd double %48, %.sroa.8260.0
  %93 = fadd double %52, %.sroa.12.0
  %94 = fmul double %93, %8
  %95 = call double @llvm.fma.f64(double %"\CE\B1::Complex.unbox", double %92, double %94)
  %96 = fmul double %"\CE\B1::Complex.im_ptr.unbox", %92
  %97 = call double @llvm.fma.f64(double %"\CE\B1::Complex.unbox", double %93, double %96)
  %98 = add i64 %value_phi229, 2
  %pointerset_idx.1 = shl i64 %98, 4
  %99 = getelementptr i8, ptr %4, i64 %pointerset_idx.1
  %pointerset_ptr.1 = getelementptr i8, ptr %99, i64 -32
  store double %95, ptr %pointerset_ptr.1, align 1
  %"new::Complex65.sroa.2.0.pointerset_ptr.sroa_idx.1" = getelementptr i8, ptr %99, i64 -24
  store double %97, ptr %"new::Complex65.sroa.2.0.pointerset_ptr.sroa_idx.1", align 1
  br label %L403

L403:                                             ; preds = %L302.preheader.split, %L302.preheader.split.us
  %.pre-phi = phi i64 [ %82, %L302.preheader.split.us ], [ %98, %L302.preheader.split ]
  %100 = add i64 %.pre-phi, 1
  %.not = icmp sgt i64 %100, %"m::Int64"
  br i1 %.not, label %L405.preheader, label %L32

L408:                                             ; preds = %L629, %L408.lr.ph
  %value_phi85245 = phi i64 [ %value_phi.lcssa, %L408.lr.ph ], [ %150, %L629 ]
  br i1 %.not207231, label %L452, label %L421.lr.ph

L421.lr.ph:                                       ; preds = %L408
  %101 = add i64 %value_phi85245, 1152921504606846975
  %102 = mul i64 %101, %"A::Array.size.sroa.0.0.copyload"
  %103 = add i64 %102, 1152921504606846975
  br label %L421

L421:                                             ; preds = %L421, %L421.lr.ph
  %value_phi90234 = phi <8 x double> [ zeroinitializer, %L421.lr.ph ], [ %109, %L421 ]
  %value_phi87233 = phi <8 x double> [ zeroinitializer, %L421.lr.ph ], [ %112, %L421 ]
  %value_phi86232 = phi i64 [ 1, %L421.lr.ph ], [ %113, %L421 ]
  %104 = shl i64 %value_phi86232, 4
  %gep247 = getelementptr i8, ptr %invariant.gep246, i64 %104
  %res.i182 = load <16 x double>, ptr %gep247, align 8
  %res.i183 = shufflevector <16 x double> %res.i182, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i184 = shufflevector <16 x double> %res.i182, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %105 = add i64 %103, %value_phi86232
  %106 = shl i64 %105, 4
  %107 = getelementptr i8, ptr %2, i64 %106
  %res.i185 = load <16 x double>, ptr %107, align 8
  %res.i186 = shufflevector <16 x double> %res.i185, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i187 = shufflevector <16 x double> %res.i185, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %108 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i186, <8 x double> %res.i183, <8 x double> %value_phi90234)
  %109 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i187, <8 x double> %res.i184, <8 x double> %108)
  %110 = fneg <8 x double> %res.i187
  %111 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i186, <8 x double> %res.i184, <8 x double> %value_phi87233)
  %112 = call <8 x double> @llvm.fma.v8f64(<8 x double> %110, <8 x double> %res.i183, <8 x double> %111)
  %113 = add i64 %value_phi86232, 8
  %114 = add i64 %value_phi86232, 15
  %.not207 = icmp sgt i64 %114, %"n::Int64"
  br i1 %.not207, label %L452, label %L421

L452:                                             ; preds = %L421, %L408
  %value_phi86.lcssa = phi i64 [ 1, %L408 ], [ %113, %L421 ]
  %value_phi87.lcssa = phi <8 x double> [ zeroinitializer, %L408 ], [ %112, %L421 ]
  %value_phi90.lcssa = phi <8 x double> [ zeroinitializer, %L408 ], [ %109, %L421 ]
  %res.i188 = shufflevector <8 x double> %value_phi90.lcssa, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i189 = shufflevector <8 x double> %value_phi90.lcssa, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %115 = fadd <4 x double> %res.i188, %res.i189
  %res.i190 = shufflevector <4 x double> %115, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i191 = shufflevector <4 x double> %115, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %116 = fadd <2 x double> %res.i190, %res.i191
  %res.i192 = shufflevector <2 x double> %116, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i193 = shufflevector <2 x double> %116, <2 x double> poison, <1 x i32> <i32 1>
  %117 = fadd <1 x double> %res.i192, %res.i193
  %118 = extractelement <1 x double> %117, i64 0
  %res.i194 = shufflevector <8 x double> %value_phi87.lcssa, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i195 = shufflevector <8 x double> %value_phi87.lcssa, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %119 = fadd <4 x double> %res.i194, %res.i195
  %res.i196 = shufflevector <4 x double> %119, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i197 = shufflevector <4 x double> %119, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %120 = fadd <2 x double> %res.i196, %res.i197
  %res.i198 = shufflevector <2 x double> %120, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i199 = shufflevector <2 x double> %120, <2 x double> poison, <1 x i32> <i32 1>
  %121 = fadd <1 x double> %res.i198, %res.i199
  %122 = extractelement <1 x double> %121, i64 0
  %.not208238 = icmp sgt i64 %value_phi86.lcssa, %"n::Int64"
  br i1 %.not208238, label %L555, label %L553.lr.ph

L553.lr.ph:                                       ; preds = %L452
  %123 = add i64 %value_phi85245, 1152921504606846975
  %124 = mul i64 %123, %"A::Array.size.sroa.0.0.copyload"
  %125 = add i64 %124, 1152921504606846975
  br label %L553

L553:                                             ; preds = %L553, %L553.lr.ph
  %value_phi97241 = phi i64 [ %value_phi86.lcssa, %L553.lr.ph ], [ %136, %L553 ]
  %value_phi94240 = phi double [ 0.000000e+00, %L553.lr.ph ], [ %135, %L553 ]
  %value_phi93239 = phi double [ 0.000000e+00, %L553.lr.ph ], [ %133, %L553 ]
  %126 = getelementptr [2 x double], ptr %3, i64 %value_phi97241
  %127 = getelementptr [2 x double], ptr %126, i64 -1
  %pointerref99.sroa.0.0.copyload = load double, ptr %127, align 1
  %pointerref99.sroa.5.0..sroa_idx = getelementptr [2 x double], ptr %126, i64 -1, i64 1
  %pointerref99.sroa.5.0.copyload = load double, ptr %pointerref99.sroa.5.0..sroa_idx, align 1
  %128 = add i64 %125, %value_phi97241
  %129 = shl i64 %128, 4
  %130 = getelementptr i8, ptr %2, i64 %129
  %pointerref100.sroa.0.0.copyload = load double, ptr %130, align 1
  %pointerref100.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %130, i64 8
  %pointerref100.sroa.5.0.copyload = load double, ptr %pointerref100.sroa.5.0..sroa_idx, align 1
  %131 = fneg double %pointerref100.sroa.5.0.copyload
  %132 = call double @llvm.fma.f64(double %pointerref100.sroa.0.0.copyload, double %pointerref99.sroa.0.0.copyload, double %value_phi93239)
  %133 = call double @llvm.fma.f64(double %pointerref100.sroa.5.0.copyload, double %pointerref99.sroa.5.0.copyload, double %132)
  %134 = call double @llvm.fma.f64(double %pointerref100.sroa.0.0.copyload, double %pointerref99.sroa.5.0.copyload, double %value_phi94240)
  %135 = call double @llvm.fma.f64(double %131, double %pointerref99.sroa.0.0.copyload, double %134)
  %136 = add i64 %value_phi97241, 1
  %.not208 = icmp sgt i64 %136, %"n::Int64"
  br i1 %.not208, label %L555, label %L553

L555:                                             ; preds = %L553, %L452
  %value_phi93.lcssa = phi double [ 0.000000e+00, %L452 ], [ %133, %L553 ]
  %value_phi94.lcssa = phi double [ 0.000000e+00, %L452 ], [ %135, %L553 ]
  %137 = fadd double %118, %value_phi93.lcssa
  %138 = fadd double %122, %value_phi94.lcssa
  br i1 %.not211, label %L584, label %L629

L584:                                             ; preds = %L555
  %139 = getelementptr [2 x double], ptr %4, i64 %value_phi85245
  %140 = getelementptr [2 x double], ptr %139, i64 -1
  %pointerref134.sroa.0.0.copyload = load double, ptr %140, align 1
  %pointerref134.sroa.4.0..sroa_idx = getelementptr [2 x double], ptr %139, i64 -1, i64 1
  %pointerref134.sroa.4.0.copyload = load double, ptr %pointerref134.sroa.4.0..sroa_idx, align 1
  %141 = fmul double %pointerref134.sroa.0.0.copyload, %"\CE\B2::Complex.unbox114"
  %142 = call double @llvm.fma.f64(double %11, double %pointerref134.sroa.4.0.copyload, double %141)
  %143 = fmul double %pointerref134.sroa.4.0.copyload, %"\CE\B2::Complex.unbox114"
  %144 = call double @llvm.fma.f64(double %"\CE\B2::Complex.im_ptr115.unbox", double %pointerref134.sroa.0.0.copyload, double %143)
  br label %L629

L629:                                             ; preds = %L584, %L555
  %value_phi116 = phi double [ -0.000000e+00, %L555 ], [ %142, %L584 ]
  %value_phi117 = phi double [ -0.000000e+00, %L555 ], [ %144, %L584 ]
  %145 = call double @llvm.fma.f64(double %12, double %138, double %value_phi116)
  %146 = call double @llvm.fma.f64(double %"\CE\B1::Complex.unbox120", double %137, double %145)
  %147 = call double @llvm.fma.f64(double %"\CE\B1::Complex.im_ptr118.unbox", double %137, double %value_phi117)
  %148 = call double @llvm.fma.f64(double %"\CE\B1::Complex.unbox120", double %138, double %147)
  %pointerset_idx127 = shl i64 %value_phi85245, 4
  %149 = getelementptr i8, ptr %4, i64 %pointerset_idx127
  %pointerset_ptr129 = getelementptr i8, ptr %149, i64 -16
  store double %146, ptr %pointerset_ptr129, align 1
  %"new::Complex126.sroa.2.0.pointerset_ptr129.sroa_idx" = getelementptr i8, ptr %149, i64 -8
  store double %148, ptr %"new::Complex126.sroa.2.0.pointerset_ptr129.sroa_idx", align 1
  %150 = add i64 %value_phi85245, 1
  %.not206 = icmp sgt i64 %150, %"m::Int64"
  br i1 %.not206, label %L638, label %L408

L638:                                             ; preds = %L629, %L405.preheader
  ret void

guard_exit149:                                    ; preds = %guard_exit149, %guard_exit149.lr.ph
  %value_phi19227 = phi i64 [ %value_phi1.lcssa, %guard_exit149.lr.ph ], [ %169, %guard_exit149 ]
  %value_phi18226 = phi double [ 0.000000e+00, %guard_exit149.lr.ph ], [ %168, %guard_exit149 ]
  %value_phi17225 = phi double [ 0.000000e+00, %guard_exit149.lr.ph ], [ %166, %guard_exit149 ]
  %value_phi16224 = phi double [ 0.000000e+00, %guard_exit149.lr.ph ], [ %160, %guard_exit149 ]
  %value_phi15223 = phi double [ 0.000000e+00, %guard_exit149.lr.ph ], [ %158, %guard_exit149 ]
  %151 = getelementptr [2 x double], ptr %3, i64 %value_phi19227
  %152 = getelementptr [2 x double], ptr %151, i64 -1
  %pointerref.sroa.0.0.copyload = load double, ptr %152, align 1
  %pointerref.sroa.9.0..sroa_idx = getelementptr [2 x double], ptr %151, i64 -1, i64 1
  %pointerref.sroa.9.0.copyload = load double, ptr %pointerref.sroa.9.0..sroa_idx, align 1
  %153 = add i64 %55, %value_phi19227
  %154 = shl i64 %153, 4
  %155 = getelementptr i8, ptr %2, i64 %154
  %pointerref20.sroa.0.0.copyload = load double, ptr %155, align 1
  %pointerref20.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %155, i64 8
  %pointerref20.sroa.5.0.copyload = load double, ptr %pointerref20.sroa.5.0..sroa_idx, align 1
  %156 = fneg double %pointerref20.sroa.5.0.copyload
  %157 = call double @llvm.fma.f64(double %pointerref20.sroa.0.0.copyload, double %pointerref.sroa.0.0.copyload, double %value_phi15223)
  %158 = call double @llvm.fma.f64(double %pointerref20.sroa.5.0.copyload, double %pointerref.sroa.9.0.copyload, double %157)
  %159 = call double @llvm.fma.f64(double %pointerref20.sroa.0.0.copyload, double %pointerref.sroa.9.0.copyload, double %value_phi16224)
  %160 = call double @llvm.fma.f64(double %156, double %pointerref.sroa.0.0.copyload, double %159)
  %161 = add i64 %57, %value_phi19227
  %162 = shl i64 %161, 4
  %163 = getelementptr i8, ptr %2, i64 %162
  %pointerref29.sroa.0.0.copyload = load double, ptr %163, align 1
  %pointerref29.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %163, i64 8
  %pointerref29.sroa.5.0.copyload = load double, ptr %pointerref29.sroa.5.0..sroa_idx, align 1
  %164 = fneg double %pointerref29.sroa.5.0.copyload
  %165 = call double @llvm.fma.f64(double %pointerref29.sroa.0.0.copyload, double %pointerref.sroa.0.0.copyload, double %value_phi17225)
  %166 = call double @llvm.fma.f64(double %pointerref29.sroa.5.0.copyload, double %pointerref.sroa.9.0.copyload, double %165)
  %167 = call double @llvm.fma.f64(double %pointerref29.sroa.0.0.copyload, double %pointerref.sroa.9.0.copyload, double %value_phi18226)
  %168 = call double @llvm.fma.f64(double %164, double %pointerref.sroa.0.0.copyload, double %167)
  %169 = add i64 %value_phi19227, 1
  %.not201 = icmp sgt i64 %169, %"n::Int64"
  br i1 %.not201, label %L302.preheader, label %guard_exit149
}
