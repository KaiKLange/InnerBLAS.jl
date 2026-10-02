; Function Signature: gemv_kernel!(InnerBLAS.Vectorized{8, 4}, InnerBLAS.UnitStride, InnerBLAS.Trans, Float64, Array{Base.Complex{Float64}, 2}, Array{Base.Complex{Float64}, 1}, Float64, Array{Base.Complex{Float64}, 1}, Int64, Int64, Nothing)
; Function Attrs: noinline
define void @"julia_gemv_kernel!_7234"(double %"\CE\B1::Float64", ptr noundef nonnull align 8 dereferenceable(32) %"A::Array", ptr noundef nonnull align 8 dereferenceable(24) %"x::Array", double %"\CE\B2::Float64", ptr noundef nonnull align 8 dereferenceable(24) %"y::Array", i64 signext %"m::Int64", i64 signext %"n::Int64") #0 {
top:
  %0 = icmp sgt i64 %"m::Int64", 4611686018427387903
  br i1 %0, label %L4, label %L6

L4:                                               ; preds = %top
  call void @j_throw_vectorized_length_7373(ptr nonnull @"jl_sym#gemv!#7374.jit", i64 signext %"m::Int64") #10
  unreachable

L6:                                               ; preds = %top
  %1 = icmp sgt i64 %"n::Int64", 4611686018427387903
  br i1 %1, label %L9, label %L11

L9:                                               ; preds = %L6
  call void @j_throw_vectorized_length_7373(ptr nonnull @"jl_sym#gemv!#7374.jit", i64 signext %"n::Int64") #10
  unreachable

L11:                                              ; preds = %L6
  %2 = load ptr, ptr %"A::Array", align 8
  %"A::Array.size_ptr" = getelementptr inbounds i8, ptr %"A::Array", i64 16
  %"A::Array.size.sroa.0.0.copyload" = load i64, ptr %"A::Array.size_ptr", align 8
  %3 = load ptr, ptr %"x::Array", align 8
  %4 = load ptr, ptr %"y::Array", align 8
  %.not286 = icmp slt i64 %"m::Int64", 4
  br i1 %.not286, label %L595.preheader, label %L32.lr.ph

L32.lr.ph:                                        ; preds = %L11
  %.not252258 = icmp slt i64 %"n::Int64", 8
  %invariant.gep = getelementptr i8, ptr %3, i64 -16
  %5 = fcmp une double %"\CE\B2::Float64", 0.000000e+00
  br label %L32

L595.preheader:                                   ; preds = %L593, %L11
  %value_phi.lcssa = phi i64 [ 1, %L11 ], [ %.pre-phi, %L593 ]
  %.not255302 = icmp sgt i64 %value_phi.lcssa, %"m::Int64"
  br i1 %.not255302, label %L783, label %L598.lr.ph

L598.lr.ph:                                       ; preds = %L595.preheader
  %.not256289 = icmp slt i64 %"n::Int64", 8
  %invariant.gep304 = getelementptr i8, ptr %3, i64 -16
  %6 = fcmp une double %"\CE\B2::Float64", 0.000000e+00
  br i1 %.not256289, label %L598.lr.ph.split.us, label %L598

L598.lr.ph.split.us:                              ; preds = %L598.lr.ph
  br i1 %6, label %L598.us.us, label %L598.us

L598.us.us:                                       ; preds = %L744.us.us, %L598.lr.ph.split.us
  %value_phi127303.us.us = phi i64 [ %35, %L744.us.us ], [ %value_phi.lcssa, %L598.lr.ph.split.us ]
  %.not257296.us.us = icmp slt i64 %"n::Int64", 1
  br i1 %.not257296.us.us, label %L744.us.us, label %L742.lr.ph.us.us

L742.us.us:                                       ; preds = %L742.lr.ph.us.us, %L742.us.us
  %value_phi139299.us.us = phi i64 [ 1, %L742.lr.ph.us.us ], [ %22, %L742.us.us ]
  %7 = phi <2 x double> [ zeroinitializer, %L742.lr.ph.us.us ], [ %21, %L742.us.us ]
  %8 = getelementptr [2 x double], ptr %3, i64 %value_phi139299.us.us
  %9 = getelementptr [2 x double], ptr %8, i64 -1
  %10 = add i64 %38, %value_phi139299.us.us
  %11 = shl i64 %10, 4
  %12 = getelementptr i8, ptr %2, i64 %11
  %pointerref142.sroa.0.0.copyload.us.us = load double, ptr %12, align 1
  %pointerref142.sroa.5.0..sroa_idx.us.us = getelementptr inbounds i8, ptr %12, i64 8
  %pointerref142.sroa.5.0.copyload.us.us = load double, ptr %pointerref142.sroa.5.0..sroa_idx.us.us, align 1
  %13 = fneg double %pointerref142.sroa.5.0.copyload.us.us
  %14 = load <2 x double>, ptr %9, align 1
  %15 = shufflevector <2 x double> %14, <2 x double> poison, <2 x i32> <i32 1, i32 0>
  %16 = insertelement <2 x double> poison, double %pointerref142.sroa.0.0.copyload.us.us, i64 0
  %17 = shufflevector <2 x double> %16, <2 x double> poison, <2 x i32> zeroinitializer
  %18 = call <2 x double> @llvm.fma.v2f64(<2 x double> %17, <2 x double> %14, <2 x double> %7)
  %19 = insertelement <2 x double> poison, double %13, i64 0
  %20 = insertelement <2 x double> %19, double %pointerref142.sroa.5.0.copyload.us.us, i64 1
  %21 = call <2 x double> @llvm.fma.v2f64(<2 x double> %20, <2 x double> %15, <2 x double> %18)
  %22 = add i64 %value_phi139299.us.us, 1
  %.not257.us.us = icmp sgt i64 %22, %"n::Int64"
  br i1 %.not257.us.us, label %L744.us.us, label %L742.us.us

L744.us.us:                                       ; preds = %L742.us.us, %L598.us.us
  %23 = phi <2 x double> [ zeroinitializer, %L598.us.us ], [ %21, %L742.us.us ]
  %24 = fadd <2 x double> %23, zeroinitializer
  %25 = getelementptr [2 x double], ptr %4, i64 %value_phi127303.us.us
  %26 = getelementptr [2 x double], ptr %25, i64 -1
  %pointerset_idx163.us.us = shl i64 %value_phi127303.us.us, 4
  %27 = getelementptr i8, ptr %4, i64 %pointerset_idx163.us.us
  %pointerset_ptr165.us.us = getelementptr i8, ptr %27, i64 -16
  %28 = load <2 x double>, ptr %26, align 1
  %29 = insertelement <2 x double> poison, double %"\CE\B2::Float64", i64 0
  %30 = shufflevector <2 x double> %29, <2 x double> poison, <2 x i32> zeroinitializer
  %31 = fmul <2 x double> %28, %30
  %32 = insertelement <2 x double> poison, double %"\CE\B1::Float64", i64 0
  %33 = shufflevector <2 x double> %32, <2 x double> poison, <2 x i32> zeroinitializer
  %34 = call <2 x double> @llvm.fma.v2f64(<2 x double> %33, <2 x double> %24, <2 x double> %31)
  store <2 x double> %34, ptr %pointerset_ptr165.us.us, align 1
  %35 = add i64 %value_phi127303.us.us, 1
  %.not255.us.us = icmp sgt i64 %35, %"m::Int64"
  br i1 %.not255.us.us, label %L783, label %L598.us.us

L742.lr.ph.us.us:                                 ; preds = %L598.us.us
  %36 = add i64 %value_phi127303.us.us, 1152921504606846975
  %37 = mul i64 %36, %"A::Array.size.sroa.0.0.copyload"
  %38 = add i64 %37, 1152921504606846975
  br label %L742.us.us

L598.us:                                          ; preds = %L744.us, %L598.lr.ph.split.us
  %value_phi127303.us = phi i64 [ %61, %L744.us ], [ %value_phi.lcssa, %L598.lr.ph.split.us ]
  %.not257296.us = icmp slt i64 %"n::Int64", 1
  br i1 %.not257296.us, label %L744.us, label %L742.lr.ph.us

L742.us:                                          ; preds = %L742.lr.ph.us, %L742.us
  %value_phi139299.us = phi i64 [ 1, %L742.lr.ph.us ], [ %54, %L742.us ]
  %39 = phi <2 x double> [ zeroinitializer, %L742.lr.ph.us ], [ %53, %L742.us ]
  %40 = getelementptr [2 x double], ptr %3, i64 %value_phi139299.us
  %41 = getelementptr [2 x double], ptr %40, i64 -1
  %42 = add i64 %64, %value_phi139299.us
  %43 = shl i64 %42, 4
  %44 = getelementptr i8, ptr %2, i64 %43
  %pointerref142.sroa.0.0.copyload.us = load double, ptr %44, align 1
  %pointerref142.sroa.5.0..sroa_idx.us = getelementptr inbounds i8, ptr %44, i64 8
  %pointerref142.sroa.5.0.copyload.us = load double, ptr %pointerref142.sroa.5.0..sroa_idx.us, align 1
  %45 = fneg double %pointerref142.sroa.5.0.copyload.us
  %46 = load <2 x double>, ptr %41, align 1
  %47 = shufflevector <2 x double> %46, <2 x double> poison, <2 x i32> <i32 1, i32 0>
  %48 = insertelement <2 x double> poison, double %pointerref142.sroa.0.0.copyload.us, i64 0
  %49 = shufflevector <2 x double> %48, <2 x double> poison, <2 x i32> zeroinitializer
  %50 = call <2 x double> @llvm.fma.v2f64(<2 x double> %49, <2 x double> %46, <2 x double> %39)
  %51 = insertelement <2 x double> poison, double %45, i64 0
  %52 = insertelement <2 x double> %51, double %pointerref142.sroa.5.0.copyload.us, i64 1
  %53 = call <2 x double> @llvm.fma.v2f64(<2 x double> %52, <2 x double> %47, <2 x double> %50)
  %54 = add i64 %value_phi139299.us, 1
  %.not257.us = icmp sgt i64 %54, %"n::Int64"
  br i1 %.not257.us, label %L744.us, label %L742.us

L744.us:                                          ; preds = %L742.us, %L598.us
  %55 = phi <2 x double> [ zeroinitializer, %L598.us ], [ %53, %L742.us ]
  %56 = fadd <2 x double> %55, zeroinitializer
  %pointerset_idx163.us = shl i64 %value_phi127303.us, 4
  %57 = getelementptr i8, ptr %4, i64 %pointerset_idx163.us
  %pointerset_ptr165.us = getelementptr i8, ptr %57, i64 -16
  %58 = insertelement <2 x double> poison, double %"\CE\B1::Float64", i64 0
  %59 = shufflevector <2 x double> %58, <2 x double> poison, <2 x i32> zeroinitializer
  %60 = fmul <2 x double> %56, %59
  store <2 x double> %60, ptr %pointerset_ptr165.us, align 1
  %61 = add i64 %value_phi127303.us, 1
  %.not255.us = icmp sgt i64 %61, %"m::Int64"
  br i1 %.not255.us, label %L783, label %L598.us

L742.lr.ph.us:                                    ; preds = %L598.us
  %62 = add i64 %value_phi127303.us, 1152921504606846975
  %63 = mul i64 %62, %"A::Array.size.sroa.0.0.copyload"
  %64 = add i64 %63, 1152921504606846975
  br label %L742.us

L32:                                              ; preds = %L593, %L32.lr.ph
  %value_phi287 = phi i64 [ 1, %L32.lr.ph ], [ %.pre-phi, %L593 ]
  br i1 %.not252258, label %L157, label %L69.lr.ph

L69.lr.ph:                                        ; preds = %L32
  %65 = add i64 %value_phi287, 1152921504606846975
  %66 = mul i64 %65, %"A::Array.size.sroa.0.0.copyload"
  %67 = add i64 %66, 1152921504606846975
  %68 = mul i64 %value_phi287, %"A::Array.size.sroa.0.0.copyload"
  %69 = add i64 %68, 1152921504606846975
  %70 = add nuw nsw i64 %value_phi287, 1
  %71 = mul i64 %70, %"A::Array.size.sroa.0.0.copyload"
  %72 = add i64 %71, 1152921504606846975
  %73 = add nuw nsw i64 %value_phi287, 2
  %74 = mul i64 %73, %"A::Array.size.sroa.0.0.copyload"
  %75 = add i64 %74, 1152921504606846975
  br label %L69

L69:                                              ; preds = %L69, %L69.lr.ph
  %value_phi20267 = phi <8 x double> [ zeroinitializer, %L69.lr.ph ], [ %106, %L69 ]
  %value_phi18266 = phi <8 x double> [ zeroinitializer, %L69.lr.ph ], [ %98, %L69 ]
  %value_phi16265 = phi <8 x double> [ zeroinitializer, %L69.lr.ph ], [ %90, %L69 ]
  %value_phi14264 = phi <8 x double> [ zeroinitializer, %L69.lr.ph ], [ %82, %L69 ]
  %value_phi8263 = phi <8 x double> [ zeroinitializer, %L69.lr.ph ], [ %108, %L69 ]
  %value_phi6262 = phi <8 x double> [ zeroinitializer, %L69.lr.ph ], [ %100, %L69 ]
  %value_phi4261 = phi <8 x double> [ zeroinitializer, %L69.lr.ph ], [ %92, %L69 ]
  %value_phi2260 = phi <8 x double> [ zeroinitializer, %L69.lr.ph ], [ %84, %L69 ]
  %value_phi1259 = phi i64 [ 1, %L69.lr.ph ], [ %109, %L69 ]
  %76 = shl i64 %value_phi1259, 4
  %gep = getelementptr i8, ptr %invariant.gep, i64 %76
  %res.i = load <16 x double>, ptr %gep, align 8
  %res.i172 = shufflevector <16 x double> %res.i, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i173 = shufflevector <16 x double> %res.i, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %77 = add i64 %67, %value_phi1259
  %78 = shl i64 %77, 4
  %79 = getelementptr i8, ptr %2, i64 %78
  %res.i174 = load <16 x double>, ptr %79, align 8
  %res.i175 = shufflevector <16 x double> %res.i174, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i176 = shufflevector <16 x double> %res.i174, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %80 = fneg <8 x double> %res.i176
  %81 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i175, <8 x double> %res.i172, <8 x double> %value_phi14264)
  %82 = call <8 x double> @llvm.fma.v8f64(<8 x double> %80, <8 x double> %res.i173, <8 x double> %81)
  %83 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i175, <8 x double> %res.i173, <8 x double> %value_phi2260)
  %84 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i176, <8 x double> %res.i172, <8 x double> %83)
  %85 = add i64 %69, %value_phi1259
  %86 = shl i64 %85, 4
  %87 = getelementptr i8, ptr %2, i64 %86
  %res.i177 = load <16 x double>, ptr %87, align 8
  %res.i178 = shufflevector <16 x double> %res.i177, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i179 = shufflevector <16 x double> %res.i177, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %88 = fneg <8 x double> %res.i179
  %89 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i178, <8 x double> %res.i172, <8 x double> %value_phi16265)
  %90 = call <8 x double> @llvm.fma.v8f64(<8 x double> %88, <8 x double> %res.i173, <8 x double> %89)
  %91 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i178, <8 x double> %res.i173, <8 x double> %value_phi4261)
  %92 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i179, <8 x double> %res.i172, <8 x double> %91)
  %93 = add i64 %72, %value_phi1259
  %94 = shl i64 %93, 4
  %95 = getelementptr i8, ptr %2, i64 %94
  %res.i180 = load <16 x double>, ptr %95, align 8
  %res.i181 = shufflevector <16 x double> %res.i180, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i182 = shufflevector <16 x double> %res.i180, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %96 = fneg <8 x double> %res.i182
  %97 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i181, <8 x double> %res.i172, <8 x double> %value_phi18266)
  %98 = call <8 x double> @llvm.fma.v8f64(<8 x double> %96, <8 x double> %res.i173, <8 x double> %97)
  %99 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i181, <8 x double> %res.i173, <8 x double> %value_phi6262)
  %100 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i182, <8 x double> %res.i172, <8 x double> %99)
  %101 = add i64 %75, %value_phi1259
  %102 = shl i64 %101, 4
  %103 = getelementptr i8, ptr %2, i64 %102
  %res.i183 = load <16 x double>, ptr %103, align 8
  %res.i184 = shufflevector <16 x double> %res.i183, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i185 = shufflevector <16 x double> %res.i183, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %104 = fneg <8 x double> %res.i185
  %105 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i184, <8 x double> %res.i172, <8 x double> %value_phi20267)
  %106 = call <8 x double> @llvm.fma.v8f64(<8 x double> %104, <8 x double> %res.i173, <8 x double> %105)
  %107 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i184, <8 x double> %res.i173, <8 x double> %value_phi8263)
  %108 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i185, <8 x double> %res.i172, <8 x double> %107)
  %109 = add i64 %value_phi1259, 8
  %110 = add i64 %value_phi1259, 15
  %.not252 = icmp sgt i64 %110, %"n::Int64"
  br i1 %.not252, label %L157, label %L69

L157:                                             ; preds = %L69, %L32
  %value_phi1.lcssa = phi i64 [ 1, %L32 ], [ %109, %L69 ]
  %value_phi2.lcssa = phi <8 x double> [ zeroinitializer, %L32 ], [ %84, %L69 ]
  %value_phi4.lcssa = phi <8 x double> [ zeroinitializer, %L32 ], [ %92, %L69 ]
  %value_phi6.lcssa = phi <8 x double> [ zeroinitializer, %L32 ], [ %100, %L69 ]
  %value_phi8.lcssa = phi <8 x double> [ zeroinitializer, %L32 ], [ %108, %L69 ]
  %value_phi14.lcssa = phi <8 x double> [ zeroinitializer, %L32 ], [ %82, %L69 ]
  %value_phi16.lcssa = phi <8 x double> [ zeroinitializer, %L32 ], [ %90, %L69 ]
  %value_phi18.lcssa = phi <8 x double> [ zeroinitializer, %L32 ], [ %98, %L69 ]
  %value_phi20.lcssa = phi <8 x double> [ zeroinitializer, %L32 ], [ %106, %L69 ]
  %res.i186 = shufflevector <8 x double> %value_phi14.lcssa, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i187 = shufflevector <8 x double> %value_phi14.lcssa, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %111 = fadd <4 x double> %res.i186, %res.i187
  %res.i188 = shufflevector <4 x double> %111, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i189 = shufflevector <4 x double> %111, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %112 = fadd <2 x double> %res.i188, %res.i189
  %res.i190 = shufflevector <2 x double> %112, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i191 = shufflevector <2 x double> %112, <2 x double> poison, <1 x i32> <i32 1>
  %113 = fadd <1 x double> %res.i190, %res.i191
  %114 = extractelement <1 x double> %113, i64 0
  %res.i192 = shufflevector <8 x double> %value_phi2.lcssa, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i193 = shufflevector <8 x double> %value_phi2.lcssa, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %115 = fadd <4 x double> %res.i192, %res.i193
  %res.i194 = shufflevector <4 x double> %115, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i195 = shufflevector <4 x double> %115, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %116 = fadd <2 x double> %res.i194, %res.i195
  %res.i196 = shufflevector <2 x double> %116, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i197 = shufflevector <2 x double> %116, <2 x double> poison, <1 x i32> <i32 1>
  %117 = fadd <1 x double> %res.i196, %res.i197
  %118 = extractelement <1 x double> %117, i64 0
  %res.i198 = shufflevector <8 x double> %value_phi16.lcssa, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i199 = shufflevector <8 x double> %value_phi16.lcssa, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %119 = fadd <4 x double> %res.i198, %res.i199
  %res.i200 = shufflevector <4 x double> %119, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i201 = shufflevector <4 x double> %119, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %120 = fadd <2 x double> %res.i200, %res.i201
  %res.i202 = shufflevector <2 x double> %120, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i203 = shufflevector <2 x double> %120, <2 x double> poison, <1 x i32> <i32 1>
  %121 = fadd <1 x double> %res.i202, %res.i203
  %122 = extractelement <1 x double> %121, i64 0
  %res.i204 = shufflevector <8 x double> %value_phi4.lcssa, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i205 = shufflevector <8 x double> %value_phi4.lcssa, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %123 = fadd <4 x double> %res.i204, %res.i205
  %res.i206 = shufflevector <4 x double> %123, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i207 = shufflevector <4 x double> %123, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %124 = fadd <2 x double> %res.i206, %res.i207
  %res.i208 = shufflevector <2 x double> %124, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i209 = shufflevector <2 x double> %124, <2 x double> poison, <1 x i32> <i32 1>
  %125 = fadd <1 x double> %res.i208, %res.i209
  %126 = extractelement <1 x double> %125, i64 0
  %res.i210 = shufflevector <8 x double> %value_phi18.lcssa, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i211 = shufflevector <8 x double> %value_phi18.lcssa, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %127 = fadd <4 x double> %res.i210, %res.i211
  %res.i212 = shufflevector <4 x double> %127, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i213 = shufflevector <4 x double> %127, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %128 = fadd <2 x double> %res.i212, %res.i213
  %res.i214 = shufflevector <2 x double> %128, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i215 = shufflevector <2 x double> %128, <2 x double> poison, <1 x i32> <i32 1>
  %129 = fadd <1 x double> %res.i214, %res.i215
  %130 = extractelement <1 x double> %129, i64 0
  %res.i216 = shufflevector <8 x double> %value_phi6.lcssa, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i217 = shufflevector <8 x double> %value_phi6.lcssa, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %131 = fadd <4 x double> %res.i216, %res.i217
  %res.i218 = shufflevector <4 x double> %131, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i219 = shufflevector <4 x double> %131, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %132 = fadd <2 x double> %res.i218, %res.i219
  %res.i220 = shufflevector <2 x double> %132, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i221 = shufflevector <2 x double> %132, <2 x double> poison, <1 x i32> <i32 1>
  %133 = fadd <1 x double> %res.i220, %res.i221
  %134 = extractelement <1 x double> %133, i64 0
  %res.i222 = shufflevector <8 x double> %value_phi20.lcssa, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i223 = shufflevector <8 x double> %value_phi20.lcssa, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %135 = fadd <4 x double> %res.i222, %res.i223
  %res.i224 = shufflevector <4 x double> %135, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i225 = shufflevector <4 x double> %135, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %136 = fadd <2 x double> %res.i224, %res.i225
  %res.i226 = shufflevector <2 x double> %136, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i227 = shufflevector <2 x double> %136, <2 x double> poison, <1 x i32> <i32 1>
  %137 = fadd <1 x double> %res.i226, %res.i227
  %138 = extractelement <1 x double> %137, i64 0
  %res.i228 = shufflevector <8 x double> %value_phi8.lcssa, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i229 = shufflevector <8 x double> %value_phi8.lcssa, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %139 = fadd <4 x double> %res.i228, %res.i229
  %res.i230 = shufflevector <4 x double> %139, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i231 = shufflevector <4 x double> %139, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %140 = fadd <2 x double> %res.i230, %res.i231
  %res.i232 = shufflevector <2 x double> %140, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i233 = shufflevector <2 x double> %140, <2 x double> poison, <1 x i32> <i32 1>
  %141 = fadd <1 x double> %res.i232, %res.i233
  %142 = extractelement <1 x double> %141, i64 0
  %.not253276 = icmp sgt i64 %value_phi1.lcssa, %"n::Int64"
  br i1 %.not253276, label %L536.preheader, label %guard_exit171.lr.ph

guard_exit171.lr.ph:                              ; preds = %L157
  %143 = add i64 %value_phi287, 1152921504606846975
  %144 = mul i64 %143, %"A::Array.size.sroa.0.0.copyload"
  %145 = add i64 %144, 1152921504606846975
  %146 = mul i64 %value_phi287, %"A::Array.size.sroa.0.0.copyload"
  %147 = add i64 %146, 1152921504606846975
  %148 = add nuw nsw i64 %value_phi287, 1
  %149 = mul i64 %148, %"A::Array.size.sroa.0.0.copyload"
  %150 = add i64 %149, 1152921504606846975
  %151 = add nuw nsw i64 %value_phi287, 2
  %152 = mul i64 %151, %"A::Array.size.sroa.0.0.copyload"
  %153 = add i64 %152, 1152921504606846975
  br label %guard_exit171

L536.preheader:                                   ; preds = %guard_exit171, %L157
  %.sroa.0329.0 = phi double [ 0.000000e+00, %L157 ], [ %265, %guard_exit171 ]
  %.sroa.4.0 = phi double [ 0.000000e+00, %L157 ], [ %267, %guard_exit171 ]
  %.sroa.8330.0 = phi double [ 0.000000e+00, %L157 ], [ %273, %guard_exit171 ]
  %.sroa.12331.0 = phi double [ 0.000000e+00, %L157 ], [ %275, %guard_exit171 ]
  %.sroa.16.0 = phi double [ 0.000000e+00, %L157 ], [ %281, %guard_exit171 ]
  %.sroa.20.0 = phi double [ 0.000000e+00, %L157 ], [ %283, %guard_exit171 ]
  %.sroa.24.0 = phi double [ 0.000000e+00, %L157 ], [ %289, %guard_exit171 ]
  %.sroa.28.0 = phi double [ 0.000000e+00, %L157 ], [ %291, %guard_exit171 ]
  br i1 %5, label %L536.preheader.split.us, label %L536.preheader.split

L536.preheader.split.us:                          ; preds = %L536.preheader
  %154 = getelementptr [2 x double], ptr %4, i64 %value_phi287
  %155 = fadd double %114, %.sroa.0329.0
  %156 = fadd double %118, %.sroa.4.0
  %157 = getelementptr [2 x double], ptr %154, i64 -1
  %pointerref126.sroa.0.0.copyload.us = load double, ptr %157, align 1
  %pointerref126.sroa.2.0..sroa_idx.us = getelementptr [2 x double], ptr %154, i64 -1, i64 1
  %pointerref126.sroa.2.0.copyload.us = load double, ptr %pointerref126.sroa.2.0..sroa_idx.us, align 1
  %158 = fmul double %pointerref126.sroa.0.0.copyload.us, %"\CE\B2::Float64"
  %159 = fmul double %pointerref126.sroa.2.0.copyload.us, %"\CE\B2::Float64"
  %160 = call double @llvm.fma.f64(double %"\CE\B1::Float64", double %155, double %158)
  %161 = call double @llvm.fma.f64(double %"\CE\B1::Float64", double %156, double %159)
  %162 = shl i64 %value_phi287, 4
  %163 = getelementptr i8, ptr %4, i64 %162
  %pointerset_ptr.us = getelementptr i8, ptr %163, i64 -16
  store double %160, ptr %pointerset_ptr.us, align 1
  %"new::Complex121.sroa.2.0.pointerset_ptr.sroa_idx.us" = getelementptr i8, ptr %163, i64 -8
  store double %161, ptr %"new::Complex121.sroa.2.0.pointerset_ptr.sroa_idx.us", align 1
  %164 = fadd double %122, %.sroa.8330.0
  %165 = fadd double %126, %.sroa.12331.0
  %pointerref126.sroa.0.0.copyload.us.1 = load double, ptr %154, align 1
  %pointerref126.sroa.2.0..sroa_idx.us.1 = getelementptr [2 x double], ptr %4, i64 %value_phi287, i64 1
  %pointerref126.sroa.2.0.copyload.us.1 = load double, ptr %pointerref126.sroa.2.0..sroa_idx.us.1, align 1
  %166 = fmul double %pointerref126.sroa.0.0.copyload.us.1, %"\CE\B2::Float64"
  %167 = fmul double %pointerref126.sroa.2.0.copyload.us.1, %"\CE\B2::Float64"
  %168 = call double @llvm.fma.f64(double %"\CE\B1::Float64", double %164, double %166)
  %169 = call double @llvm.fma.f64(double %"\CE\B1::Float64", double %165, double %167)
  store double %168, ptr %163, align 1
  %"new::Complex121.sroa.2.0.pointerset_ptr.sroa_idx.us.1" = getelementptr i8, ptr %163, i64 8
  store double %169, ptr %"new::Complex121.sroa.2.0.pointerset_ptr.sroa_idx.us.1", align 1
  %170 = fadd double %130, %.sroa.16.0
  %171 = fadd double %134, %.sroa.20.0
  %172 = getelementptr [2 x double], ptr %154, i64 1
  %pointerref126.sroa.0.0.copyload.us.2 = load double, ptr %172, align 1
  %pointerref126.sroa.2.0..sroa_idx.us.2 = getelementptr [2 x double], ptr %154, i64 1, i64 1
  %pointerref126.sroa.2.0.copyload.us.2 = load double, ptr %pointerref126.sroa.2.0..sroa_idx.us.2, align 1
  %173 = fmul double %pointerref126.sroa.0.0.copyload.us.2, %"\CE\B2::Float64"
  %174 = fmul double %pointerref126.sroa.2.0.copyload.us.2, %"\CE\B2::Float64"
  %175 = call double @llvm.fma.f64(double %"\CE\B1::Float64", double %170, double %173)
  %176 = call double @llvm.fma.f64(double %"\CE\B1::Float64", double %171, double %174)
  %pointerset_ptr.us.2 = getelementptr i8, ptr %163, i64 16
  store double %175, ptr %pointerset_ptr.us.2, align 1
  %"new::Complex121.sroa.2.0.pointerset_ptr.sroa_idx.us.2" = getelementptr i8, ptr %163, i64 24
  store double %176, ptr %"new::Complex121.sroa.2.0.pointerset_ptr.sroa_idx.us.2", align 1
  %177 = fadd double %138, %.sroa.24.0
  %178 = fadd double %142, %.sroa.28.0
  %179 = getelementptr [2 x double], ptr %154, i64 2
  %pointerref126.sroa.0.0.copyload.us.3 = load double, ptr %179, align 1
  %pointerref126.sroa.2.0..sroa_idx.us.3 = getelementptr [2 x double], ptr %154, i64 2, i64 1
  %pointerref126.sroa.2.0.copyload.us.3 = load double, ptr %pointerref126.sroa.2.0..sroa_idx.us.3, align 1
  %180 = fmul double %pointerref126.sroa.0.0.copyload.us.3, %"\CE\B2::Float64"
  %181 = fmul double %pointerref126.sroa.2.0.copyload.us.3, %"\CE\B2::Float64"
  %182 = call double @llvm.fma.f64(double %"\CE\B1::Float64", double %177, double %180)
  %183 = call double @llvm.fma.f64(double %"\CE\B1::Float64", double %178, double %181)
  %184 = add i64 %value_phi287, 4
  %pointerset_idx.us.3 = shl i64 %184, 4
  %185 = getelementptr i8, ptr %4, i64 %pointerset_idx.us.3
  %pointerset_ptr.us.3 = getelementptr i8, ptr %185, i64 -32
  store double %182, ptr %pointerset_ptr.us.3, align 1
  %"new::Complex121.sroa.2.0.pointerset_ptr.sroa_idx.us.3" = getelementptr i8, ptr %185, i64 -24
  store double %183, ptr %"new::Complex121.sroa.2.0.pointerset_ptr.sroa_idx.us.3", align 1
  br label %L593

L536.preheader.split:                             ; preds = %L536.preheader
  %186 = fadd double %114, %.sroa.0329.0
  %187 = fadd double %118, %.sroa.4.0
  %188 = fmul double %186, %"\CE\B1::Float64"
  %189 = fmul double %187, %"\CE\B1::Float64"
  %190 = shl i64 %value_phi287, 4
  %191 = getelementptr i8, ptr %4, i64 %190
  %pointerset_ptr = getelementptr i8, ptr %191, i64 -16
  store double %188, ptr %pointerset_ptr, align 1
  %"new::Complex121.sroa.2.0.pointerset_ptr.sroa_idx" = getelementptr i8, ptr %191, i64 -8
  store double %189, ptr %"new::Complex121.sroa.2.0.pointerset_ptr.sroa_idx", align 1
  %192 = fadd double %122, %.sroa.8330.0
  %193 = fadd double %126, %.sroa.12331.0
  %194 = fmul double %192, %"\CE\B1::Float64"
  %195 = fmul double %193, %"\CE\B1::Float64"
  store double %194, ptr %191, align 1
  %"new::Complex121.sroa.2.0.pointerset_ptr.sroa_idx.1" = getelementptr i8, ptr %191, i64 8
  store double %195, ptr %"new::Complex121.sroa.2.0.pointerset_ptr.sroa_idx.1", align 1
  %196 = fadd double %130, %.sroa.16.0
  %197 = fadd double %134, %.sroa.20.0
  %198 = fmul double %196, %"\CE\B1::Float64"
  %199 = fmul double %197, %"\CE\B1::Float64"
  %pointerset_ptr.2 = getelementptr i8, ptr %191, i64 16
  store double %198, ptr %pointerset_ptr.2, align 1
  %"new::Complex121.sroa.2.0.pointerset_ptr.sroa_idx.2" = getelementptr i8, ptr %191, i64 24
  store double %199, ptr %"new::Complex121.sroa.2.0.pointerset_ptr.sroa_idx.2", align 1
  %200 = fadd double %138, %.sroa.24.0
  %201 = fadd double %142, %.sroa.28.0
  %202 = fmul double %200, %"\CE\B1::Float64"
  %203 = fmul double %201, %"\CE\B1::Float64"
  %204 = add i64 %value_phi287, 4
  %pointerset_idx.3 = shl i64 %204, 4
  %205 = getelementptr i8, ptr %4, i64 %pointerset_idx.3
  %pointerset_ptr.3 = getelementptr i8, ptr %205, i64 -32
  store double %202, ptr %pointerset_ptr.3, align 1
  %"new::Complex121.sroa.2.0.pointerset_ptr.sroa_idx.3" = getelementptr i8, ptr %205, i64 -24
  store double %203, ptr %"new::Complex121.sroa.2.0.pointerset_ptr.sroa_idx.3", align 1
  br label %L593

L593:                                             ; preds = %L536.preheader.split, %L536.preheader.split.us
  %.pre-phi = phi i64 [ %184, %L536.preheader.split.us ], [ %204, %L536.preheader.split ]
  %206 = add i64 %.pre-phi, 3
  %.not = icmp sgt i64 %206, %"m::Int64"
  br i1 %.not, label %L595.preheader, label %L32

L598:                                             ; preds = %L774, %L598.lr.ph
  %value_phi127303 = phi i64 [ %257, %L774 ], [ %value_phi.lcssa, %L598.lr.ph ]
  %207 = add i64 %value_phi127303, 1152921504606846975
  %208 = mul i64 %207, %"A::Array.size.sroa.0.0.copyload"
  %209 = add i64 %208, 1152921504606846975
  br label %L611

L611:                                             ; preds = %L611, %L598
  %value_phi132292 = phi <8 x double> [ zeroinitializer, %L598 ], [ %216, %L611 ]
  %value_phi129291 = phi <8 x double> [ zeroinitializer, %L598 ], [ %218, %L611 ]
  %value_phi128290 = phi i64 [ 1, %L598 ], [ %219, %L611 ]
  %210 = shl i64 %value_phi128290, 4
  %gep305 = getelementptr i8, ptr %invariant.gep304, i64 %210
  %res.i234 = load <16 x double>, ptr %gep305, align 8
  %res.i235 = shufflevector <16 x double> %res.i234, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i236 = shufflevector <16 x double> %res.i234, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %211 = add i64 %209, %value_phi128290
  %212 = shl i64 %211, 4
  %213 = getelementptr i8, ptr %2, i64 %212
  %res.i237 = load <16 x double>, ptr %213, align 8
  %res.i238 = shufflevector <16 x double> %res.i237, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i239 = shufflevector <16 x double> %res.i237, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %214 = fneg <8 x double> %res.i239
  %215 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i238, <8 x double> %res.i235, <8 x double> %value_phi132292)
  %216 = call <8 x double> @llvm.fma.v8f64(<8 x double> %214, <8 x double> %res.i236, <8 x double> %215)
  %217 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i238, <8 x double> %res.i236, <8 x double> %value_phi129291)
  %218 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i239, <8 x double> %res.i235, <8 x double> %217)
  %219 = add i64 %value_phi128290, 8
  %220 = add i64 %value_phi128290, 15
  %.not256 = icmp sgt i64 %220, %"n::Int64"
  br i1 %.not256, label %L600.L642_crit_edge, label %L611

L600.L642_crit_edge:                              ; preds = %L611
  %res.i240 = shufflevector <8 x double> %216, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i241 = shufflevector <8 x double> %216, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %221 = fadd <4 x double> %res.i240, %res.i241
  %res.i242 = shufflevector <4 x double> %221, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i243 = shufflevector <4 x double> %221, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %222 = fadd <2 x double> %res.i242, %res.i243
  %res.i244 = shufflevector <2 x double> %222, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i245 = shufflevector <2 x double> %222, <2 x double> poison, <1 x i32> <i32 1>
  %223 = fadd <1 x double> %res.i244, %res.i245
  %res.i246 = shufflevector <8 x double> %218, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i247 = shufflevector <8 x double> %218, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %224 = fadd <4 x double> %res.i246, %res.i247
  %res.i248 = shufflevector <4 x double> %224, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i249 = shufflevector <4 x double> %224, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %225 = fadd <2 x double> %res.i248, %res.i249
  %res.i250 = shufflevector <2 x double> %225, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i251 = shufflevector <2 x double> %225, <2 x double> poison, <1 x i32> <i32 1>
  %226 = fadd <1 x double> %res.i250, %res.i251
  %.not257296 = icmp sgt i64 %219, %"n::Int64"
  br i1 %.not257296, label %L744, label %L742

L742:                                             ; preds = %L742, %L600.L642_crit_edge
  %value_phi139299 = phi i64 [ %242, %L742 ], [ %219, %L600.L642_crit_edge ]
  %227 = phi <2 x double> [ %241, %L742 ], [ zeroinitializer, %L600.L642_crit_edge ]
  %228 = getelementptr [2 x double], ptr %3, i64 %value_phi139299
  %229 = getelementptr [2 x double], ptr %228, i64 -1
  %230 = add i64 %209, %value_phi139299
  %231 = shl i64 %230, 4
  %232 = getelementptr i8, ptr %2, i64 %231
  %pointerref142.sroa.0.0.copyload = load double, ptr %232, align 1
  %pointerref142.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %232, i64 8
  %pointerref142.sroa.5.0.copyload = load double, ptr %pointerref142.sroa.5.0..sroa_idx, align 1
  %233 = fneg double %pointerref142.sroa.5.0.copyload
  %234 = load <2 x double>, ptr %229, align 1
  %235 = shufflevector <2 x double> %234, <2 x double> poison, <2 x i32> <i32 1, i32 0>
  %236 = insertelement <2 x double> poison, double %pointerref142.sroa.0.0.copyload, i64 0
  %237 = shufflevector <2 x double> %236, <2 x double> poison, <2 x i32> zeroinitializer
  %238 = call <2 x double> @llvm.fma.v2f64(<2 x double> %237, <2 x double> %234, <2 x double> %227)
  %239 = insertelement <2 x double> poison, double %233, i64 0
  %240 = insertelement <2 x double> %239, double %pointerref142.sroa.5.0.copyload, i64 1
  %241 = call <2 x double> @llvm.fma.v2f64(<2 x double> %240, <2 x double> %235, <2 x double> %238)
  %242 = add i64 %value_phi139299, 1
  %.not257 = icmp sgt i64 %242, %"n::Int64"
  br i1 %.not257, label %L744, label %L742

L744:                                             ; preds = %L742, %L600.L642_crit_edge
  %243 = phi <2 x double> [ zeroinitializer, %L600.L642_crit_edge ], [ %241, %L742 ]
  %244 = shufflevector <1 x double> %223, <1 x double> %226, <2 x i32> <i32 0, i32 1>
  %245 = fadd <2 x double> %244, %243
  br i1 %6, label %L749, label %L774

L749:                                             ; preds = %L744
  %246 = getelementptr [2 x double], ptr %4, i64 %value_phi127303
  %247 = getelementptr [2 x double], ptr %246, i64 -1
  %248 = load <2 x double>, ptr %247, align 1
  %249 = insertelement <2 x double> poison, double %"\CE\B2::Float64", i64 0
  %250 = shufflevector <2 x double> %249, <2 x double> poison, <2 x i32> zeroinitializer
  %251 = fmul <2 x double> %248, %250
  br label %L774

L774:                                             ; preds = %L749, %L744
  %252 = phi <2 x double> [ %251, %L749 ], [ <double -0.000000e+00, double -0.000000e+00>, %L744 ]
  %253 = insertelement <2 x double> poison, double %"\CE\B1::Float64", i64 0
  %254 = shufflevector <2 x double> %253, <2 x double> poison, <2 x i32> zeroinitializer
  %255 = call <2 x double> @llvm.fma.v2f64(<2 x double> %254, <2 x double> %245, <2 x double> %252)
  %pointerset_idx163 = shl i64 %value_phi127303, 4
  %256 = getelementptr i8, ptr %4, i64 %pointerset_idx163
  %pointerset_ptr165 = getelementptr i8, ptr %256, i64 -16
  store <2 x double> %255, ptr %pointerset_ptr165, align 1
  %257 = add i64 %value_phi127303, 1
  %.not255 = icmp sgt i64 %257, %"m::Int64"
  br i1 %.not255, label %L783, label %L598

L783:                                             ; preds = %L774, %L744.us, %L744.us.us, %L595.preheader
  ret void

guard_exit171:                                    ; preds = %guard_exit171, %guard_exit171.lr.ph
  %value_phi37285 = phi i64 [ %value_phi1.lcssa, %guard_exit171.lr.ph ], [ %292, %guard_exit171 ]
  %value_phi36284 = phi double [ 0.000000e+00, %guard_exit171.lr.ph ], [ %291, %guard_exit171 ]
  %value_phi35283 = phi double [ 0.000000e+00, %guard_exit171.lr.ph ], [ %289, %guard_exit171 ]
  %value_phi34282 = phi double [ 0.000000e+00, %guard_exit171.lr.ph ], [ %283, %guard_exit171 ]
  %value_phi33281 = phi double [ 0.000000e+00, %guard_exit171.lr.ph ], [ %281, %guard_exit171 ]
  %value_phi32280 = phi double [ 0.000000e+00, %guard_exit171.lr.ph ], [ %275, %guard_exit171 ]
  %value_phi31279 = phi double [ 0.000000e+00, %guard_exit171.lr.ph ], [ %273, %guard_exit171 ]
  %value_phi30278 = phi double [ 0.000000e+00, %guard_exit171.lr.ph ], [ %267, %guard_exit171 ]
  %value_phi29277 = phi double [ 0.000000e+00, %guard_exit171.lr.ph ], [ %265, %guard_exit171 ]
  %258 = getelementptr [2 x double], ptr %3, i64 %value_phi37285
  %259 = getelementptr [2 x double], ptr %258, i64 -1
  %pointerref.sroa.0.0.copyload = load double, ptr %259, align 1
  %pointerref.sroa.17.0..sroa_idx = getelementptr [2 x double], ptr %258, i64 -1, i64 1
  %pointerref.sroa.17.0.copyload = load double, ptr %pointerref.sroa.17.0..sroa_idx, align 1
  %260 = add i64 %145, %value_phi37285
  %261 = shl i64 %260, 4
  %262 = getelementptr i8, ptr %2, i64 %261
  %pointerref38.sroa.0.0.copyload = load double, ptr %262, align 1
  %pointerref38.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %262, i64 8
  %pointerref38.sroa.5.0.copyload = load double, ptr %pointerref38.sroa.5.0..sroa_idx, align 1
  %263 = fneg double %pointerref38.sroa.5.0.copyload
  %264 = call double @llvm.fma.f64(double %pointerref38.sroa.0.0.copyload, double %pointerref.sroa.0.0.copyload, double %value_phi29277)
  %265 = call double @llvm.fma.f64(double %263, double %pointerref.sroa.17.0.copyload, double %264)
  %266 = call double @llvm.fma.f64(double %pointerref38.sroa.0.0.copyload, double %pointerref.sroa.17.0.copyload, double %value_phi30278)
  %267 = call double @llvm.fma.f64(double %pointerref38.sroa.5.0.copyload, double %pointerref.sroa.0.0.copyload, double %266)
  %268 = add i64 %147, %value_phi37285
  %269 = shl i64 %268, 4
  %270 = getelementptr i8, ptr %2, i64 %269
  %pointerref48.sroa.0.0.copyload = load double, ptr %270, align 1
  %pointerref48.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %270, i64 8
  %pointerref48.sroa.5.0.copyload = load double, ptr %pointerref48.sroa.5.0..sroa_idx, align 1
  %271 = fneg double %pointerref48.sroa.5.0.copyload
  %272 = call double @llvm.fma.f64(double %pointerref48.sroa.0.0.copyload, double %pointerref.sroa.0.0.copyload, double %value_phi31279)
  %273 = call double @llvm.fma.f64(double %271, double %pointerref.sroa.17.0.copyload, double %272)
  %274 = call double @llvm.fma.f64(double %pointerref48.sroa.0.0.copyload, double %pointerref.sroa.17.0.copyload, double %value_phi32280)
  %275 = call double @llvm.fma.f64(double %pointerref48.sroa.5.0.copyload, double %pointerref.sroa.0.0.copyload, double %274)
  %276 = add i64 %150, %value_phi37285
  %277 = shl i64 %276, 4
  %278 = getelementptr i8, ptr %2, i64 %277
  %pointerref60.sroa.0.0.copyload = load double, ptr %278, align 1
  %pointerref60.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %278, i64 8
  %pointerref60.sroa.5.0.copyload = load double, ptr %pointerref60.sroa.5.0..sroa_idx, align 1
  %279 = fneg double %pointerref60.sroa.5.0.copyload
  %280 = call double @llvm.fma.f64(double %pointerref60.sroa.0.0.copyload, double %pointerref.sroa.0.0.copyload, double %value_phi33281)
  %281 = call double @llvm.fma.f64(double %279, double %pointerref.sroa.17.0.copyload, double %280)
  %282 = call double @llvm.fma.f64(double %pointerref60.sroa.0.0.copyload, double %pointerref.sroa.17.0.copyload, double %value_phi34282)
  %283 = call double @llvm.fma.f64(double %pointerref60.sroa.5.0.copyload, double %pointerref.sroa.0.0.copyload, double %282)
  %284 = add i64 %153, %value_phi37285
  %285 = shl i64 %284, 4
  %286 = getelementptr i8, ptr %2, i64 %285
  %pointerref72.sroa.0.0.copyload = load double, ptr %286, align 1
  %pointerref72.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %286, i64 8
  %pointerref72.sroa.5.0.copyload = load double, ptr %pointerref72.sroa.5.0..sroa_idx, align 1
  %287 = fneg double %pointerref72.sroa.5.0.copyload
  %288 = call double @llvm.fma.f64(double %pointerref72.sroa.0.0.copyload, double %pointerref.sroa.0.0.copyload, double %value_phi35283)
  %289 = call double @llvm.fma.f64(double %287, double %pointerref.sroa.17.0.copyload, double %288)
  %290 = call double @llvm.fma.f64(double %pointerref72.sroa.0.0.copyload, double %pointerref.sroa.17.0.copyload, double %value_phi36284)
  %291 = call double @llvm.fma.f64(double %pointerref72.sroa.5.0.copyload, double %pointerref.sroa.0.0.copyload, double %290)
  %292 = add i64 %value_phi37285, 1
  %.not253 = icmp sgt i64 %292, %"n::Int64"
  br i1 %.not253, label %L536.preheader, label %guard_exit171
}
