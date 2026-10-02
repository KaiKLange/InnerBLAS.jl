; Function Signature: gemv_kernel!(InnerBLAS.Vectorized{8, 4}, InnerBLAS.UnitStride, InnerBLAS.ConjTrans, Base.Complex{Float64}, Array{Base.Complex{Float64}, 2}, Array{Base.Complex{Float64}, 1}, Base.Complex{Float64}, Array{Base.Complex{Float64}, 1}, Int64, Int64, Nothing)
; Function Attrs: noinline
define void @"julia_gemv_kernel!_7516"(ptr nocapture noundef nonnull readonly align 8 dereferenceable(16) %"\CE\B1::Complex", ptr noundef nonnull align 8 dereferenceable(32) %"A::Array", ptr noundef nonnull align 8 dereferenceable(24) %"x::Array", ptr nocapture noundef nonnull readonly align 8 dereferenceable(16) %"\CE\B2::Complex", ptr noundef nonnull align 8 dereferenceable(24) %"y::Array", i64 signext %"m::Int64", i64 signext %"n::Int64") #0 {
top:
  %0 = icmp sgt i64 %"m::Int64", 4611686018427387903
  br i1 %0, label %L4, label %L6

L4:                                               ; preds = %top
  call void @j_throw_vectorized_length_7655(ptr nonnull @"jl_sym#gemv!#7656.jit", i64 signext %"m::Int64") #9
  unreachable

L6:                                               ; preds = %top
  %1 = icmp sgt i64 %"n::Int64", 4611686018427387903
  br i1 %1, label %L9, label %L11

L9:                                               ; preds = %L6
  call void @j_throw_vectorized_length_7655(ptr nonnull @"jl_sym#gemv!#7656.jit", i64 signext %"n::Int64") #9
  unreachable

L11:                                              ; preds = %L6
  %2 = load ptr, ptr %"A::Array", align 8
  %"A::Array.size_ptr" = getelementptr inbounds i8, ptr %"A::Array", i64 16
  %"A::Array.size.sroa.0.0.copyload" = load i64, ptr %"A::Array.size_ptr", align 8
  %3 = load ptr, ptr %"x::Array", align 8
  %4 = load ptr, ptr %"y::Array", align 8
  %.not322 = icmp slt i64 %"m::Int64", 4
  br i1 %.not322, label %L643.preheader, label %L32.lr.ph

L32.lr.ph:                                        ; preds = %L11
  %.not282294 = icmp slt i64 %"n::Int64", 8
  %invariant.gep = getelementptr i8, ptr %3, i64 -16
  %"\CE\B2::Complex.unbox" = load double, ptr %"\CE\B2::Complex", align 8
  %5 = fcmp une double %"\CE\B2::Complex.unbox", 0.000000e+00
  %"\CE\B2::Complex.im_ptr" = getelementptr inbounds i8, ptr %"\CE\B2::Complex", i64 8
  %"\CE\B2::Complex.im_ptr.unbox" = load double, ptr %"\CE\B2::Complex.im_ptr", align 8
  %6 = fcmp une double %"\CE\B2::Complex.im_ptr.unbox", 0.000000e+00
  %.not286 = or i1 %5, %6
  %7 = fneg double %"\CE\B2::Complex.im_ptr.unbox"
  %"\CE\B1::Complex.im_ptr" = getelementptr inbounds i8, ptr %"\CE\B1::Complex", i64 8
  %"\CE\B1::Complex.im_ptr.unbox" = load double, ptr %"\CE\B1::Complex.im_ptr", align 8
  %8 = fneg double %"\CE\B1::Complex.im_ptr.unbox"
  %"\CE\B1::Complex.unbox" = load double, ptr %"\CE\B1::Complex", align 8
  br label %L32

L643.preheader:                                   ; preds = %L641, %L11
  %value_phi.lcssa = phi i64 [ 1, %L11 ], [ %.pre-phi, %L641 ]
  %.not288338 = icmp sgt i64 %value_phi.lcssa, %"m::Int64"
  br i1 %.not288338, label %L876, label %L646.lr.ph

L646.lr.ph:                                       ; preds = %L643.preheader
  %.not289325 = icmp slt i64 %"n::Int64", 8
  %invariant.gep340 = getelementptr i8, ptr %3, i64 -16
  %"\CE\B2::Complex.unbox166" = load double, ptr %"\CE\B2::Complex", align 8
  %9 = fcmp une double %"\CE\B2::Complex.unbox166", 0.000000e+00
  %"\CE\B2::Complex.im_ptr167" = getelementptr inbounds i8, ptr %"\CE\B2::Complex", i64 8
  %"\CE\B2::Complex.im_ptr167.unbox" = load double, ptr %"\CE\B2::Complex.im_ptr167", align 8
  %10 = fcmp une double %"\CE\B2::Complex.im_ptr167.unbox", 0.000000e+00
  %.not293 = or i1 %9, %10
  %11 = fneg double %"\CE\B2::Complex.im_ptr167.unbox"
  %"\CE\B1::Complex.im_ptr170" = getelementptr inbounds i8, ptr %"\CE\B1::Complex", i64 8
  %"\CE\B1::Complex.im_ptr170.unbox" = load double, ptr %"\CE\B1::Complex.im_ptr170", align 8
  %12 = fneg double %"\CE\B1::Complex.im_ptr170.unbox"
  %"\CE\B1::Complex.unbox172" = load double, ptr %"\CE\B1::Complex", align 8
  br label %L646

L32:                                              ; preds = %L641, %L32.lr.ph
  %value_phi323 = phi i64 [ 1, %L32.lr.ph ], [ %.pre-phi, %L641 ]
  br i1 %.not282294, label %L157, label %L69.lr.ph

L69.lr.ph:                                        ; preds = %L32
  %13 = add i64 %value_phi323, 1152921504606846975
  %14 = mul i64 %13, %"A::Array.size.sroa.0.0.copyload"
  %15 = add i64 %14, 1152921504606846975
  %16 = mul i64 %value_phi323, %"A::Array.size.sroa.0.0.copyload"
  %17 = add i64 %16, 1152921504606846975
  %18 = add nuw nsw i64 %value_phi323, 1
  %19 = mul i64 %18, %"A::Array.size.sroa.0.0.copyload"
  %20 = add i64 %19, 1152921504606846975
  %21 = add nuw nsw i64 %value_phi323, 2
  %22 = mul i64 %21, %"A::Array.size.sroa.0.0.copyload"
  %23 = add i64 %22, 1152921504606846975
  br label %L69

L69:                                              ; preds = %L69, %L69.lr.ph
  %value_phi20303 = phi <8 x double> [ zeroinitializer, %L69.lr.ph ], [ %53, %L69 ]
  %value_phi18302 = phi <8 x double> [ zeroinitializer, %L69.lr.ph ], [ %45, %L69 ]
  %value_phi16301 = phi <8 x double> [ zeroinitializer, %L69.lr.ph ], [ %37, %L69 ]
  %value_phi14300 = phi <8 x double> [ zeroinitializer, %L69.lr.ph ], [ %29, %L69 ]
  %value_phi8299 = phi <8 x double> [ zeroinitializer, %L69.lr.ph ], [ %56, %L69 ]
  %value_phi6298 = phi <8 x double> [ zeroinitializer, %L69.lr.ph ], [ %48, %L69 ]
  %value_phi4297 = phi <8 x double> [ zeroinitializer, %L69.lr.ph ], [ %40, %L69 ]
  %value_phi2296 = phi <8 x double> [ zeroinitializer, %L69.lr.ph ], [ %32, %L69 ]
  %value_phi1295 = phi i64 [ 1, %L69.lr.ph ], [ %57, %L69 ]
  %24 = shl i64 %value_phi1295, 4
  %gep = getelementptr i8, ptr %invariant.gep, i64 %24
  %res.i = load <16 x double>, ptr %gep, align 8
  %res.i202 = shufflevector <16 x double> %res.i, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i203 = shufflevector <16 x double> %res.i, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %25 = add i64 %15, %value_phi1295
  %26 = shl i64 %25, 4
  %27 = getelementptr i8, ptr %2, i64 %26
  %res.i204 = load <16 x double>, ptr %27, align 8
  %res.i205 = shufflevector <16 x double> %res.i204, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i206 = shufflevector <16 x double> %res.i204, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %28 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i205, <8 x double> %res.i202, <8 x double> %value_phi14300)
  %29 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i206, <8 x double> %res.i203, <8 x double> %28)
  %30 = fneg <8 x double> %res.i206
  %31 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i205, <8 x double> %res.i203, <8 x double> %value_phi2296)
  %32 = call <8 x double> @llvm.fma.v8f64(<8 x double> %30, <8 x double> %res.i202, <8 x double> %31)
  %33 = add i64 %17, %value_phi1295
  %34 = shl i64 %33, 4
  %35 = getelementptr i8, ptr %2, i64 %34
  %res.i207 = load <16 x double>, ptr %35, align 8
  %res.i208 = shufflevector <16 x double> %res.i207, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i209 = shufflevector <16 x double> %res.i207, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %36 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i208, <8 x double> %res.i202, <8 x double> %value_phi16301)
  %37 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i209, <8 x double> %res.i203, <8 x double> %36)
  %38 = fneg <8 x double> %res.i209
  %39 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i208, <8 x double> %res.i203, <8 x double> %value_phi4297)
  %40 = call <8 x double> @llvm.fma.v8f64(<8 x double> %38, <8 x double> %res.i202, <8 x double> %39)
  %41 = add i64 %20, %value_phi1295
  %42 = shl i64 %41, 4
  %43 = getelementptr i8, ptr %2, i64 %42
  %res.i210 = load <16 x double>, ptr %43, align 8
  %res.i211 = shufflevector <16 x double> %res.i210, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i212 = shufflevector <16 x double> %res.i210, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %44 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i211, <8 x double> %res.i202, <8 x double> %value_phi18302)
  %45 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i212, <8 x double> %res.i203, <8 x double> %44)
  %46 = fneg <8 x double> %res.i212
  %47 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i211, <8 x double> %res.i203, <8 x double> %value_phi6298)
  %48 = call <8 x double> @llvm.fma.v8f64(<8 x double> %46, <8 x double> %res.i202, <8 x double> %47)
  %49 = add i64 %23, %value_phi1295
  %50 = shl i64 %49, 4
  %51 = getelementptr i8, ptr %2, i64 %50
  %res.i213 = load <16 x double>, ptr %51, align 8
  %res.i214 = shufflevector <16 x double> %res.i213, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i215 = shufflevector <16 x double> %res.i213, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %52 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i214, <8 x double> %res.i202, <8 x double> %value_phi20303)
  %53 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i215, <8 x double> %res.i203, <8 x double> %52)
  %54 = fneg <8 x double> %res.i215
  %55 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i214, <8 x double> %res.i203, <8 x double> %value_phi8299)
  %56 = call <8 x double> @llvm.fma.v8f64(<8 x double> %54, <8 x double> %res.i202, <8 x double> %55)
  %57 = add i64 %value_phi1295, 8
  %58 = add i64 %value_phi1295, 15
  %.not282 = icmp sgt i64 %58, %"n::Int64"
  br i1 %.not282, label %L157, label %L69

L157:                                             ; preds = %L69, %L32
  %value_phi1.lcssa = phi i64 [ 1, %L32 ], [ %57, %L69 ]
  %value_phi2.lcssa = phi <8 x double> [ zeroinitializer, %L32 ], [ %32, %L69 ]
  %value_phi4.lcssa = phi <8 x double> [ zeroinitializer, %L32 ], [ %40, %L69 ]
  %value_phi6.lcssa = phi <8 x double> [ zeroinitializer, %L32 ], [ %48, %L69 ]
  %value_phi8.lcssa = phi <8 x double> [ zeroinitializer, %L32 ], [ %56, %L69 ]
  %value_phi14.lcssa = phi <8 x double> [ zeroinitializer, %L32 ], [ %29, %L69 ]
  %value_phi16.lcssa = phi <8 x double> [ zeroinitializer, %L32 ], [ %37, %L69 ]
  %value_phi18.lcssa = phi <8 x double> [ zeroinitializer, %L32 ], [ %45, %L69 ]
  %value_phi20.lcssa = phi <8 x double> [ zeroinitializer, %L32 ], [ %53, %L69 ]
  %res.i216 = shufflevector <8 x double> %value_phi14.lcssa, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i217 = shufflevector <8 x double> %value_phi14.lcssa, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %59 = fadd <4 x double> %res.i216, %res.i217
  %res.i218 = shufflevector <4 x double> %59, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i219 = shufflevector <4 x double> %59, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %60 = fadd <2 x double> %res.i218, %res.i219
  %res.i220 = shufflevector <2 x double> %60, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i221 = shufflevector <2 x double> %60, <2 x double> poison, <1 x i32> <i32 1>
  %61 = fadd <1 x double> %res.i220, %res.i221
  %62 = extractelement <1 x double> %61, i64 0
  %res.i222 = shufflevector <8 x double> %value_phi2.lcssa, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i223 = shufflevector <8 x double> %value_phi2.lcssa, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %63 = fadd <4 x double> %res.i222, %res.i223
  %res.i224 = shufflevector <4 x double> %63, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i225 = shufflevector <4 x double> %63, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %64 = fadd <2 x double> %res.i224, %res.i225
  %res.i226 = shufflevector <2 x double> %64, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i227 = shufflevector <2 x double> %64, <2 x double> poison, <1 x i32> <i32 1>
  %65 = fadd <1 x double> %res.i226, %res.i227
  %66 = extractelement <1 x double> %65, i64 0
  %res.i228 = shufflevector <8 x double> %value_phi16.lcssa, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i229 = shufflevector <8 x double> %value_phi16.lcssa, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %67 = fadd <4 x double> %res.i228, %res.i229
  %res.i230 = shufflevector <4 x double> %67, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i231 = shufflevector <4 x double> %67, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %68 = fadd <2 x double> %res.i230, %res.i231
  %res.i232 = shufflevector <2 x double> %68, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i233 = shufflevector <2 x double> %68, <2 x double> poison, <1 x i32> <i32 1>
  %69 = fadd <1 x double> %res.i232, %res.i233
  %70 = extractelement <1 x double> %69, i64 0
  %res.i234 = shufflevector <8 x double> %value_phi4.lcssa, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i235 = shufflevector <8 x double> %value_phi4.lcssa, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %71 = fadd <4 x double> %res.i234, %res.i235
  %res.i236 = shufflevector <4 x double> %71, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i237 = shufflevector <4 x double> %71, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %72 = fadd <2 x double> %res.i236, %res.i237
  %res.i238 = shufflevector <2 x double> %72, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i239 = shufflevector <2 x double> %72, <2 x double> poison, <1 x i32> <i32 1>
  %73 = fadd <1 x double> %res.i238, %res.i239
  %74 = extractelement <1 x double> %73, i64 0
  %res.i240 = shufflevector <8 x double> %value_phi18.lcssa, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i241 = shufflevector <8 x double> %value_phi18.lcssa, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %75 = fadd <4 x double> %res.i240, %res.i241
  %res.i242 = shufflevector <4 x double> %75, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i243 = shufflevector <4 x double> %75, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %76 = fadd <2 x double> %res.i242, %res.i243
  %res.i244 = shufflevector <2 x double> %76, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i245 = shufflevector <2 x double> %76, <2 x double> poison, <1 x i32> <i32 1>
  %77 = fadd <1 x double> %res.i244, %res.i245
  %78 = extractelement <1 x double> %77, i64 0
  %res.i246 = shufflevector <8 x double> %value_phi6.lcssa, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i247 = shufflevector <8 x double> %value_phi6.lcssa, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %79 = fadd <4 x double> %res.i246, %res.i247
  %res.i248 = shufflevector <4 x double> %79, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i249 = shufflevector <4 x double> %79, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %80 = fadd <2 x double> %res.i248, %res.i249
  %res.i250 = shufflevector <2 x double> %80, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i251 = shufflevector <2 x double> %80, <2 x double> poison, <1 x i32> <i32 1>
  %81 = fadd <1 x double> %res.i250, %res.i251
  %82 = extractelement <1 x double> %81, i64 0
  %res.i252 = shufflevector <8 x double> %value_phi20.lcssa, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i253 = shufflevector <8 x double> %value_phi20.lcssa, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %83 = fadd <4 x double> %res.i252, %res.i253
  %res.i254 = shufflevector <4 x double> %83, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i255 = shufflevector <4 x double> %83, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %84 = fadd <2 x double> %res.i254, %res.i255
  %res.i256 = shufflevector <2 x double> %84, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i257 = shufflevector <2 x double> %84, <2 x double> poison, <1 x i32> <i32 1>
  %85 = fadd <1 x double> %res.i256, %res.i257
  %86 = extractelement <1 x double> %85, i64 0
  %res.i258 = shufflevector <8 x double> %value_phi8.lcssa, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i259 = shufflevector <8 x double> %value_phi8.lcssa, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %87 = fadd <4 x double> %res.i258, %res.i259
  %res.i260 = shufflevector <4 x double> %87, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i261 = shufflevector <4 x double> %87, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %88 = fadd <2 x double> %res.i260, %res.i261
  %res.i262 = shufflevector <2 x double> %88, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i263 = shufflevector <2 x double> %88, <2 x double> poison, <1 x i32> <i32 1>
  %89 = fadd <1 x double> %res.i262, %res.i263
  %90 = extractelement <1 x double> %89, i64 0
  %.not283312 = icmp sgt i64 %value_phi1.lcssa, %"n::Int64"
  br i1 %.not283312, label %L540.preheader, label %guard_exit201.lr.ph

guard_exit201.lr.ph:                              ; preds = %L157
  %91 = add i64 %value_phi323, 1152921504606846975
  %92 = mul i64 %91, %"A::Array.size.sroa.0.0.copyload"
  %93 = add i64 %92, 1152921504606846975
  %94 = mul i64 %value_phi323, %"A::Array.size.sroa.0.0.copyload"
  %95 = add i64 %94, 1152921504606846975
  %96 = add nuw nsw i64 %value_phi323, 1
  %97 = mul i64 %96, %"A::Array.size.sroa.0.0.copyload"
  %98 = add i64 %97, 1152921504606846975
  %99 = add nuw nsw i64 %value_phi323, 2
  %100 = mul i64 %99, %"A::Array.size.sroa.0.0.copyload"
  %101 = add i64 %100, 1152921504606846975
  br label %guard_exit201

L540.preheader:                                   ; preds = %guard_exit201, %L157
  %.sroa.0365.0 = phi double [ 0.000000e+00, %L157 ], [ %236, %guard_exit201 ]
  %.sroa.4.0 = phi double [ 0.000000e+00, %L157 ], [ %238, %guard_exit201 ]
  %.sroa.8366.0 = phi double [ 0.000000e+00, %L157 ], [ %244, %guard_exit201 ]
  %.sroa.12367.0 = phi double [ 0.000000e+00, %L157 ], [ %246, %guard_exit201 ]
  %.sroa.16.0 = phi double [ 0.000000e+00, %L157 ], [ %252, %guard_exit201 ]
  %.sroa.20.0 = phi double [ 0.000000e+00, %L157 ], [ %254, %guard_exit201 ]
  %.sroa.24.0 = phi double [ 0.000000e+00, %L157 ], [ %260, %guard_exit201 ]
  %.sroa.28.0 = phi double [ 0.000000e+00, %L157 ], [ %262, %guard_exit201 ]
  br i1 %.not286, label %L540.preheader.split.us, label %L540.preheader.split

L540.preheader.split.us:                          ; preds = %L540.preheader
  %102 = getelementptr [2 x double], ptr %4, i64 %value_phi323
  %103 = fadd double %62, %.sroa.0365.0
  %104 = fadd double %66, %.sroa.4.0
  %105 = getelementptr [2 x double], ptr %102, i64 -1
  %pointerref125.sroa.0.0.copyload.us = load double, ptr %105, align 1
  %pointerref125.sroa.4.0..sroa_idx.us = getelementptr [2 x double], ptr %102, i64 -1, i64 1
  %pointerref125.sroa.4.0.copyload.us = load double, ptr %pointerref125.sroa.4.0..sroa_idx.us, align 1
  %106 = fmul double %pointerref125.sroa.0.0.copyload.us, %"\CE\B2::Complex.unbox"
  %107 = call double @llvm.fma.f64(double %7, double %pointerref125.sroa.4.0.copyload.us, double %106)
  %108 = fmul double %pointerref125.sroa.4.0.copyload.us, %"\CE\B2::Complex.unbox"
  %109 = call double @llvm.fma.f64(double %"\CE\B2::Complex.im_ptr.unbox", double %pointerref125.sroa.0.0.copyload.us, double %108)
  %110 = call double @llvm.fma.f64(double %8, double %104, double %107)
  %111 = call double @llvm.fma.f64(double %"\CE\B1::Complex.unbox", double %103, double %110)
  %112 = call double @llvm.fma.f64(double %"\CE\B1::Complex.im_ptr.unbox", double %103, double %109)
  %113 = call double @llvm.fma.f64(double %"\CE\B1::Complex.unbox", double %104, double %112)
  %114 = shl i64 %value_phi323, 4
  %115 = getelementptr i8, ptr %4, i64 %114
  %pointerset_ptr.us = getelementptr i8, ptr %115, i64 -16
  store double %111, ptr %pointerset_ptr.us, align 1
  %"new::Complex117.sroa.2.0.pointerset_ptr.sroa_idx.us" = getelementptr i8, ptr %115, i64 -8
  store double %113, ptr %"new::Complex117.sroa.2.0.pointerset_ptr.sroa_idx.us", align 1
  %116 = fadd double %70, %.sroa.8366.0
  %117 = fadd double %74, %.sroa.12367.0
  %pointerref125.sroa.0.0.copyload.us.1 = load double, ptr %102, align 1
  %pointerref125.sroa.4.0..sroa_idx.us.1 = getelementptr [2 x double], ptr %4, i64 %value_phi323, i64 1
  %pointerref125.sroa.4.0.copyload.us.1 = load double, ptr %pointerref125.sroa.4.0..sroa_idx.us.1, align 1
  %118 = fmul double %pointerref125.sroa.0.0.copyload.us.1, %"\CE\B2::Complex.unbox"
  %119 = call double @llvm.fma.f64(double %7, double %pointerref125.sroa.4.0.copyload.us.1, double %118)
  %120 = fmul double %pointerref125.sroa.4.0.copyload.us.1, %"\CE\B2::Complex.unbox"
  %121 = call double @llvm.fma.f64(double %"\CE\B2::Complex.im_ptr.unbox", double %pointerref125.sroa.0.0.copyload.us.1, double %120)
  %122 = call double @llvm.fma.f64(double %8, double %117, double %119)
  %123 = call double @llvm.fma.f64(double %"\CE\B1::Complex.unbox", double %116, double %122)
  %124 = call double @llvm.fma.f64(double %"\CE\B1::Complex.im_ptr.unbox", double %116, double %121)
  %125 = call double @llvm.fma.f64(double %"\CE\B1::Complex.unbox", double %117, double %124)
  store double %123, ptr %115, align 1
  %"new::Complex117.sroa.2.0.pointerset_ptr.sroa_idx.us.1" = getelementptr i8, ptr %115, i64 8
  store double %125, ptr %"new::Complex117.sroa.2.0.pointerset_ptr.sroa_idx.us.1", align 1
  %126 = fadd double %78, %.sroa.16.0
  %127 = fadd double %82, %.sroa.20.0
  %128 = getelementptr [2 x double], ptr %102, i64 1
  %pointerref125.sroa.0.0.copyload.us.2 = load double, ptr %128, align 1
  %pointerref125.sroa.4.0..sroa_idx.us.2 = getelementptr [2 x double], ptr %102, i64 1, i64 1
  %pointerref125.sroa.4.0.copyload.us.2 = load double, ptr %pointerref125.sroa.4.0..sroa_idx.us.2, align 1
  %129 = fmul double %pointerref125.sroa.0.0.copyload.us.2, %"\CE\B2::Complex.unbox"
  %130 = call double @llvm.fma.f64(double %7, double %pointerref125.sroa.4.0.copyload.us.2, double %129)
  %131 = fmul double %pointerref125.sroa.4.0.copyload.us.2, %"\CE\B2::Complex.unbox"
  %132 = call double @llvm.fma.f64(double %"\CE\B2::Complex.im_ptr.unbox", double %pointerref125.sroa.0.0.copyload.us.2, double %131)
  %133 = call double @llvm.fma.f64(double %8, double %127, double %130)
  %134 = call double @llvm.fma.f64(double %"\CE\B1::Complex.unbox", double %126, double %133)
  %135 = call double @llvm.fma.f64(double %"\CE\B1::Complex.im_ptr.unbox", double %126, double %132)
  %136 = call double @llvm.fma.f64(double %"\CE\B1::Complex.unbox", double %127, double %135)
  %pointerset_ptr.us.2 = getelementptr i8, ptr %115, i64 16
  store double %134, ptr %pointerset_ptr.us.2, align 1
  %"new::Complex117.sroa.2.0.pointerset_ptr.sroa_idx.us.2" = getelementptr i8, ptr %115, i64 24
  store double %136, ptr %"new::Complex117.sroa.2.0.pointerset_ptr.sroa_idx.us.2", align 1
  %137 = fadd double %86, %.sroa.24.0
  %138 = fadd double %90, %.sroa.28.0
  %139 = getelementptr [2 x double], ptr %102, i64 2
  %pointerref125.sroa.0.0.copyload.us.3 = load double, ptr %139, align 1
  %pointerref125.sroa.4.0..sroa_idx.us.3 = getelementptr [2 x double], ptr %102, i64 2, i64 1
  %pointerref125.sroa.4.0.copyload.us.3 = load double, ptr %pointerref125.sroa.4.0..sroa_idx.us.3, align 1
  %140 = fmul double %pointerref125.sroa.0.0.copyload.us.3, %"\CE\B2::Complex.unbox"
  %141 = call double @llvm.fma.f64(double %7, double %pointerref125.sroa.4.0.copyload.us.3, double %140)
  %142 = fmul double %pointerref125.sroa.4.0.copyload.us.3, %"\CE\B2::Complex.unbox"
  %143 = call double @llvm.fma.f64(double %"\CE\B2::Complex.im_ptr.unbox", double %pointerref125.sroa.0.0.copyload.us.3, double %142)
  %144 = call double @llvm.fma.f64(double %8, double %138, double %141)
  %145 = call double @llvm.fma.f64(double %"\CE\B1::Complex.unbox", double %137, double %144)
  %146 = call double @llvm.fma.f64(double %"\CE\B1::Complex.im_ptr.unbox", double %137, double %143)
  %147 = call double @llvm.fma.f64(double %"\CE\B1::Complex.unbox", double %138, double %146)
  %148 = add i64 %value_phi323, 4
  %pointerset_idx.us.3 = shl i64 %148, 4
  %149 = getelementptr i8, ptr %4, i64 %pointerset_idx.us.3
  %pointerset_ptr.us.3 = getelementptr i8, ptr %149, i64 -32
  store double %145, ptr %pointerset_ptr.us.3, align 1
  %"new::Complex117.sroa.2.0.pointerset_ptr.sroa_idx.us.3" = getelementptr i8, ptr %149, i64 -24
  store double %147, ptr %"new::Complex117.sroa.2.0.pointerset_ptr.sroa_idx.us.3", align 1
  br label %L641

L540.preheader.split:                             ; preds = %L540.preheader
  %150 = fadd double %62, %.sroa.0365.0
  %151 = fadd double %66, %.sroa.4.0
  %152 = fmul double %151, %8
  %153 = call double @llvm.fma.f64(double %"\CE\B1::Complex.unbox", double %150, double %152)
  %154 = fmul double %"\CE\B1::Complex.im_ptr.unbox", %150
  %155 = call double @llvm.fma.f64(double %"\CE\B1::Complex.unbox", double %151, double %154)
  %156 = shl i64 %value_phi323, 4
  %157 = getelementptr i8, ptr %4, i64 %156
  %pointerset_ptr = getelementptr i8, ptr %157, i64 -16
  store double %153, ptr %pointerset_ptr, align 1
  %"new::Complex117.sroa.2.0.pointerset_ptr.sroa_idx" = getelementptr i8, ptr %157, i64 -8
  store double %155, ptr %"new::Complex117.sroa.2.0.pointerset_ptr.sroa_idx", align 1
  %158 = fadd double %70, %.sroa.8366.0
  %159 = fadd double %74, %.sroa.12367.0
  %160 = fmul double %159, %8
  %161 = call double @llvm.fma.f64(double %"\CE\B1::Complex.unbox", double %158, double %160)
  %162 = fmul double %"\CE\B1::Complex.im_ptr.unbox", %158
  %163 = call double @llvm.fma.f64(double %"\CE\B1::Complex.unbox", double %159, double %162)
  store double %161, ptr %157, align 1
  %"new::Complex117.sroa.2.0.pointerset_ptr.sroa_idx.1" = getelementptr i8, ptr %157, i64 8
  store double %163, ptr %"new::Complex117.sroa.2.0.pointerset_ptr.sroa_idx.1", align 1
  %164 = fadd double %78, %.sroa.16.0
  %165 = fadd double %82, %.sroa.20.0
  %166 = fmul double %165, %8
  %167 = call double @llvm.fma.f64(double %"\CE\B1::Complex.unbox", double %164, double %166)
  %168 = fmul double %"\CE\B1::Complex.im_ptr.unbox", %164
  %169 = call double @llvm.fma.f64(double %"\CE\B1::Complex.unbox", double %165, double %168)
  %pointerset_ptr.2 = getelementptr i8, ptr %157, i64 16
  store double %167, ptr %pointerset_ptr.2, align 1
  %"new::Complex117.sroa.2.0.pointerset_ptr.sroa_idx.2" = getelementptr i8, ptr %157, i64 24
  store double %169, ptr %"new::Complex117.sroa.2.0.pointerset_ptr.sroa_idx.2", align 1
  %170 = fadd double %86, %.sroa.24.0
  %171 = fadd double %90, %.sroa.28.0
  %172 = fmul double %171, %8
  %173 = call double @llvm.fma.f64(double %"\CE\B1::Complex.unbox", double %170, double %172)
  %174 = fmul double %"\CE\B1::Complex.im_ptr.unbox", %170
  %175 = call double @llvm.fma.f64(double %"\CE\B1::Complex.unbox", double %171, double %174)
  %176 = add i64 %value_phi323, 4
  %pointerset_idx.3 = shl i64 %176, 4
  %177 = getelementptr i8, ptr %4, i64 %pointerset_idx.3
  %pointerset_ptr.3 = getelementptr i8, ptr %177, i64 -32
  store double %173, ptr %pointerset_ptr.3, align 1
  %"new::Complex117.sroa.2.0.pointerset_ptr.sroa_idx.3" = getelementptr i8, ptr %177, i64 -24
  store double %175, ptr %"new::Complex117.sroa.2.0.pointerset_ptr.sroa_idx.3", align 1
  br label %L641

L641:                                             ; preds = %L540.preheader.split, %L540.preheader.split.us
  %.pre-phi = phi i64 [ %148, %L540.preheader.split.us ], [ %176, %L540.preheader.split ]
  %178 = add i64 %.pre-phi, 3
  %.not = icmp sgt i64 %178, %"m::Int64"
  br i1 %.not, label %L643.preheader, label %L32

L646:                                             ; preds = %L867, %L646.lr.ph
  %value_phi137339 = phi i64 [ %value_phi.lcssa, %L646.lr.ph ], [ %228, %L867 ]
  br i1 %.not289325, label %L690, label %L659.lr.ph

L659.lr.ph:                                       ; preds = %L646
  %179 = add i64 %value_phi137339, 1152921504606846975
  %180 = mul i64 %179, %"A::Array.size.sroa.0.0.copyload"
  %181 = add i64 %180, 1152921504606846975
  br label %L659

L659:                                             ; preds = %L659, %L659.lr.ph
  %value_phi142328 = phi <8 x double> [ zeroinitializer, %L659.lr.ph ], [ %187, %L659 ]
  %value_phi139327 = phi <8 x double> [ zeroinitializer, %L659.lr.ph ], [ %190, %L659 ]
  %value_phi138326 = phi i64 [ 1, %L659.lr.ph ], [ %191, %L659 ]
  %182 = shl i64 %value_phi138326, 4
  %gep341 = getelementptr i8, ptr %invariant.gep340, i64 %182
  %res.i264 = load <16 x double>, ptr %gep341, align 8
  %res.i265 = shufflevector <16 x double> %res.i264, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i266 = shufflevector <16 x double> %res.i264, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %183 = add i64 %181, %value_phi138326
  %184 = shl i64 %183, 4
  %185 = getelementptr i8, ptr %2, i64 %184
  %res.i267 = load <16 x double>, ptr %185, align 8
  %res.i268 = shufflevector <16 x double> %res.i267, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i269 = shufflevector <16 x double> %res.i267, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %186 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i268, <8 x double> %res.i265, <8 x double> %value_phi142328)
  %187 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i269, <8 x double> %res.i266, <8 x double> %186)
  %188 = fneg <8 x double> %res.i269
  %189 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i268, <8 x double> %res.i266, <8 x double> %value_phi139327)
  %190 = call <8 x double> @llvm.fma.v8f64(<8 x double> %188, <8 x double> %res.i265, <8 x double> %189)
  %191 = add i64 %value_phi138326, 8
  %192 = add i64 %value_phi138326, 15
  %.not289 = icmp sgt i64 %192, %"n::Int64"
  br i1 %.not289, label %L690, label %L659

L690:                                             ; preds = %L659, %L646
  %value_phi138.lcssa = phi i64 [ 1, %L646 ], [ %191, %L659 ]
  %value_phi139.lcssa = phi <8 x double> [ zeroinitializer, %L646 ], [ %190, %L659 ]
  %value_phi142.lcssa = phi <8 x double> [ zeroinitializer, %L646 ], [ %187, %L659 ]
  %res.i270 = shufflevector <8 x double> %value_phi142.lcssa, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i271 = shufflevector <8 x double> %value_phi142.lcssa, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %193 = fadd <4 x double> %res.i270, %res.i271
  %res.i272 = shufflevector <4 x double> %193, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i273 = shufflevector <4 x double> %193, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %194 = fadd <2 x double> %res.i272, %res.i273
  %res.i274 = shufflevector <2 x double> %194, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i275 = shufflevector <2 x double> %194, <2 x double> poison, <1 x i32> <i32 1>
  %195 = fadd <1 x double> %res.i274, %res.i275
  %196 = extractelement <1 x double> %195, i64 0
  %res.i276 = shufflevector <8 x double> %value_phi139.lcssa, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i277 = shufflevector <8 x double> %value_phi139.lcssa, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %197 = fadd <4 x double> %res.i276, %res.i277
  %res.i278 = shufflevector <4 x double> %197, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i279 = shufflevector <4 x double> %197, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %198 = fadd <2 x double> %res.i278, %res.i279
  %res.i280 = shufflevector <2 x double> %198, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i281 = shufflevector <2 x double> %198, <2 x double> poison, <1 x i32> <i32 1>
  %199 = fadd <1 x double> %res.i280, %res.i281
  %200 = extractelement <1 x double> %199, i64 0
  %.not290332 = icmp sgt i64 %value_phi138.lcssa, %"n::Int64"
  br i1 %.not290332, label %L793, label %L791.lr.ph

L791.lr.ph:                                       ; preds = %L690
  %201 = add i64 %value_phi137339, 1152921504606846975
  %202 = mul i64 %201, %"A::Array.size.sroa.0.0.copyload"
  %203 = add i64 %202, 1152921504606846975
  br label %L791

L791:                                             ; preds = %L791, %L791.lr.ph
  %value_phi149335 = phi i64 [ %value_phi138.lcssa, %L791.lr.ph ], [ %214, %L791 ]
  %value_phi146334 = phi double [ 0.000000e+00, %L791.lr.ph ], [ %213, %L791 ]
  %value_phi145333 = phi double [ 0.000000e+00, %L791.lr.ph ], [ %211, %L791 ]
  %204 = getelementptr [2 x double], ptr %3, i64 %value_phi149335
  %205 = getelementptr [2 x double], ptr %204, i64 -1
  %pointerref151.sroa.0.0.copyload = load double, ptr %205, align 1
  %pointerref151.sroa.5.0..sroa_idx = getelementptr [2 x double], ptr %204, i64 -1, i64 1
  %pointerref151.sroa.5.0.copyload = load double, ptr %pointerref151.sroa.5.0..sroa_idx, align 1
  %206 = add i64 %203, %value_phi149335
  %207 = shl i64 %206, 4
  %208 = getelementptr i8, ptr %2, i64 %207
  %pointerref152.sroa.0.0.copyload = load double, ptr %208, align 1
  %pointerref152.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %208, i64 8
  %pointerref152.sroa.5.0.copyload = load double, ptr %pointerref152.sroa.5.0..sroa_idx, align 1
  %209 = fneg double %pointerref152.sroa.5.0.copyload
  %210 = call double @llvm.fma.f64(double %pointerref152.sroa.0.0.copyload, double %pointerref151.sroa.0.0.copyload, double %value_phi145333)
  %211 = call double @llvm.fma.f64(double %pointerref152.sroa.5.0.copyload, double %pointerref151.sroa.5.0.copyload, double %210)
  %212 = call double @llvm.fma.f64(double %pointerref152.sroa.0.0.copyload, double %pointerref151.sroa.5.0.copyload, double %value_phi146334)
  %213 = call double @llvm.fma.f64(double %209, double %pointerref151.sroa.0.0.copyload, double %212)
  %214 = add i64 %value_phi149335, 1
  %.not290 = icmp sgt i64 %214, %"n::Int64"
  br i1 %.not290, label %L793, label %L791

L793:                                             ; preds = %L791, %L690
  %value_phi145.lcssa = phi double [ 0.000000e+00, %L690 ], [ %211, %L791 ]
  %value_phi146.lcssa = phi double [ 0.000000e+00, %L690 ], [ %213, %L791 ]
  %215 = fadd double %196, %value_phi145.lcssa
  %216 = fadd double %200, %value_phi146.lcssa
  br i1 %.not293, label %L822, label %L867

L822:                                             ; preds = %L793
  %217 = getelementptr [2 x double], ptr %4, i64 %value_phi137339
  %218 = getelementptr [2 x double], ptr %217, i64 -1
  %pointerref186.sroa.0.0.copyload = load double, ptr %218, align 1
  %pointerref186.sroa.4.0..sroa_idx = getelementptr [2 x double], ptr %217, i64 -1, i64 1
  %pointerref186.sroa.4.0.copyload = load double, ptr %pointerref186.sroa.4.0..sroa_idx, align 1
  %219 = fmul double %pointerref186.sroa.0.0.copyload, %"\CE\B2::Complex.unbox166"
  %220 = call double @llvm.fma.f64(double %11, double %pointerref186.sroa.4.0.copyload, double %219)
  %221 = fmul double %pointerref186.sroa.4.0.copyload, %"\CE\B2::Complex.unbox166"
  %222 = call double @llvm.fma.f64(double %"\CE\B2::Complex.im_ptr167.unbox", double %pointerref186.sroa.0.0.copyload, double %221)
  br label %L867

L867:                                             ; preds = %L822, %L793
  %value_phi168 = phi double [ -0.000000e+00, %L793 ], [ %220, %L822 ]
  %value_phi169 = phi double [ -0.000000e+00, %L793 ], [ %222, %L822 ]
  %223 = call double @llvm.fma.f64(double %12, double %216, double %value_phi168)
  %224 = call double @llvm.fma.f64(double %"\CE\B1::Complex.unbox172", double %215, double %223)
  %225 = call double @llvm.fma.f64(double %"\CE\B1::Complex.im_ptr170.unbox", double %215, double %value_phi169)
  %226 = call double @llvm.fma.f64(double %"\CE\B1::Complex.unbox172", double %216, double %225)
  %pointerset_idx179 = shl i64 %value_phi137339, 4
  %227 = getelementptr i8, ptr %4, i64 %pointerset_idx179
  %pointerset_ptr181 = getelementptr i8, ptr %227, i64 -16
  store double %224, ptr %pointerset_ptr181, align 1
  %"new::Complex178.sroa.2.0.pointerset_ptr181.sroa_idx" = getelementptr i8, ptr %227, i64 -8
  store double %226, ptr %"new::Complex178.sroa.2.0.pointerset_ptr181.sroa_idx", align 1
  %228 = add i64 %value_phi137339, 1
  %.not288 = icmp sgt i64 %228, %"m::Int64"
  br i1 %.not288, label %L876, label %L646

L876:                                             ; preds = %L867, %L643.preheader
  ret void

guard_exit201:                                    ; preds = %guard_exit201, %guard_exit201.lr.ph
  %value_phi37321 = phi i64 [ %value_phi1.lcssa, %guard_exit201.lr.ph ], [ %263, %guard_exit201 ]
  %value_phi36320 = phi double [ 0.000000e+00, %guard_exit201.lr.ph ], [ %262, %guard_exit201 ]
  %value_phi35319 = phi double [ 0.000000e+00, %guard_exit201.lr.ph ], [ %260, %guard_exit201 ]
  %value_phi34318 = phi double [ 0.000000e+00, %guard_exit201.lr.ph ], [ %254, %guard_exit201 ]
  %value_phi33317 = phi double [ 0.000000e+00, %guard_exit201.lr.ph ], [ %252, %guard_exit201 ]
  %value_phi32316 = phi double [ 0.000000e+00, %guard_exit201.lr.ph ], [ %246, %guard_exit201 ]
  %value_phi31315 = phi double [ 0.000000e+00, %guard_exit201.lr.ph ], [ %244, %guard_exit201 ]
  %value_phi30314 = phi double [ 0.000000e+00, %guard_exit201.lr.ph ], [ %238, %guard_exit201 ]
  %value_phi29313 = phi double [ 0.000000e+00, %guard_exit201.lr.ph ], [ %236, %guard_exit201 ]
  %229 = getelementptr [2 x double], ptr %3, i64 %value_phi37321
  %230 = getelementptr [2 x double], ptr %229, i64 -1
  %pointerref.sroa.0.0.copyload = load double, ptr %230, align 1
  %pointerref.sroa.17.0..sroa_idx = getelementptr [2 x double], ptr %229, i64 -1, i64 1
  %pointerref.sroa.17.0.copyload = load double, ptr %pointerref.sroa.17.0..sroa_idx, align 1
  %231 = add i64 %93, %value_phi37321
  %232 = shl i64 %231, 4
  %233 = getelementptr i8, ptr %2, i64 %232
  %pointerref38.sroa.0.0.copyload = load double, ptr %233, align 1
  %pointerref38.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %233, i64 8
  %pointerref38.sroa.5.0.copyload = load double, ptr %pointerref38.sroa.5.0..sroa_idx, align 1
  %234 = fneg double %pointerref38.sroa.5.0.copyload
  %235 = call double @llvm.fma.f64(double %pointerref38.sroa.0.0.copyload, double %pointerref.sroa.0.0.copyload, double %value_phi29313)
  %236 = call double @llvm.fma.f64(double %pointerref38.sroa.5.0.copyload, double %pointerref.sroa.17.0.copyload, double %235)
  %237 = call double @llvm.fma.f64(double %pointerref38.sroa.0.0.copyload, double %pointerref.sroa.17.0.copyload, double %value_phi30314)
  %238 = call double @llvm.fma.f64(double %234, double %pointerref.sroa.0.0.copyload, double %237)
  %239 = add i64 %95, %value_phi37321
  %240 = shl i64 %239, 4
  %241 = getelementptr i8, ptr %2, i64 %240
  %pointerref47.sroa.0.0.copyload = load double, ptr %241, align 1
  %pointerref47.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %241, i64 8
  %pointerref47.sroa.5.0.copyload = load double, ptr %pointerref47.sroa.5.0..sroa_idx, align 1
  %242 = fneg double %pointerref47.sroa.5.0.copyload
  %243 = call double @llvm.fma.f64(double %pointerref47.sroa.0.0.copyload, double %pointerref.sroa.0.0.copyload, double %value_phi31315)
  %244 = call double @llvm.fma.f64(double %pointerref47.sroa.5.0.copyload, double %pointerref.sroa.17.0.copyload, double %243)
  %245 = call double @llvm.fma.f64(double %pointerref47.sroa.0.0.copyload, double %pointerref.sroa.17.0.copyload, double %value_phi32316)
  %246 = call double @llvm.fma.f64(double %242, double %pointerref.sroa.0.0.copyload, double %245)
  %247 = add i64 %98, %value_phi37321
  %248 = shl i64 %247, 4
  %249 = getelementptr i8, ptr %2, i64 %248
  %pointerref58.sroa.0.0.copyload = load double, ptr %249, align 1
  %pointerref58.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %249, i64 8
  %pointerref58.sroa.5.0.copyload = load double, ptr %pointerref58.sroa.5.0..sroa_idx, align 1
  %250 = fneg double %pointerref58.sroa.5.0.copyload
  %251 = call double @llvm.fma.f64(double %pointerref58.sroa.0.0.copyload, double %pointerref.sroa.0.0.copyload, double %value_phi33317)
  %252 = call double @llvm.fma.f64(double %pointerref58.sroa.5.0.copyload, double %pointerref.sroa.17.0.copyload, double %251)
  %253 = call double @llvm.fma.f64(double %pointerref58.sroa.0.0.copyload, double %pointerref.sroa.17.0.copyload, double %value_phi34318)
  %254 = call double @llvm.fma.f64(double %250, double %pointerref.sroa.0.0.copyload, double %253)
  %255 = add i64 %101, %value_phi37321
  %256 = shl i64 %255, 4
  %257 = getelementptr i8, ptr %2, i64 %256
  %pointerref69.sroa.0.0.copyload = load double, ptr %257, align 1
  %pointerref69.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %257, i64 8
  %pointerref69.sroa.5.0.copyload = load double, ptr %pointerref69.sroa.5.0..sroa_idx, align 1
  %258 = fneg double %pointerref69.sroa.5.0.copyload
  %259 = call double @llvm.fma.f64(double %pointerref69.sroa.0.0.copyload, double %pointerref.sroa.0.0.copyload, double %value_phi35319)
  %260 = call double @llvm.fma.f64(double %pointerref69.sroa.5.0.copyload, double %pointerref.sroa.17.0.copyload, double %259)
  %261 = call double @llvm.fma.f64(double %pointerref69.sroa.0.0.copyload, double %pointerref.sroa.17.0.copyload, double %value_phi36320)
  %262 = call double @llvm.fma.f64(double %258, double %pointerref.sroa.0.0.copyload, double %261)
  %263 = add i64 %value_phi37321, 1
  %.not283 = icmp sgt i64 %263, %"n::Int64"
  br i1 %.not283, label %L540.preheader, label %guard_exit201
}
