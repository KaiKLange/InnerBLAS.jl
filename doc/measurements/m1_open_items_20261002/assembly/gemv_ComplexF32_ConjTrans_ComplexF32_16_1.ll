; Function Signature: gemv_kernel!(InnerBLAS.Vectorized{16, 1}, InnerBLAS.UnitStride, InnerBLAS.ConjTrans, Base.Complex{Float32}, Array{Base.Complex{Float32}, 2}, Array{Base.Complex{Float32}, 1}, Base.Complex{Float32}, Array{Base.Complex{Float32}, 1}, Int64, Int64, Nothing)
; Function Attrs: noinline
define void @"julia_gemv_kernel!_8897"(ptr nocapture noundef nonnull readonly align 4 dereferenceable(8) %"\CE\B1::Complex", ptr noundef nonnull align 8 dereferenceable(32) %"A::Array", ptr noundef nonnull align 8 dereferenceable(24) %"x::Array", ptr nocapture noundef nonnull readonly align 4 dereferenceable(8) %"\CE\B2::Complex", ptr noundef nonnull align 8 dereferenceable(24) %"y::Array", i64 signext %"m::Int64", i64 signext %"n::Int64") #0 {
top:
  %0 = icmp sgt i64 %"m::Int64", 4611686018427387903
  br i1 %0, label %L4, label %L6

L4:                                               ; preds = %top
  call void @j_throw_vectorized_length_8969(ptr nonnull @"jl_sym#gemv!#8970.jit", i64 signext %"m::Int64") #7
  unreachable

L6:                                               ; preds = %top
  %1 = icmp sgt i64 %"n::Int64", 4611686018427387903
  br i1 %1, label %L9, label %L11

L9:                                               ; preds = %L6
  call void @j_throw_vectorized_length_8969(ptr nonnull @"jl_sym#gemv!#8970.jit", i64 signext %"n::Int64") #7
  unreachable

L11:                                              ; preds = %L6
  %2 = load ptr, ptr %"A::Array", align 8
  %"A::Array.size_ptr" = getelementptr inbounds i8, ptr %"A::Array", i64 16
  %"A::Array.size.sroa.0.0.copyload" = load i64, ptr %"A::Array.size_ptr", align 8
  %3 = load ptr, ptr %"x::Array", align 8
  %4 = load ptr, ptr %"y::Array", align 8
  %.not658 = icmp slt i64 %"m::Int64", 1
  br i1 %.not658, label %L1359.preheader, label %L32.lr.ph

L32.lr.ph:                                        ; preds = %L11
  %.not635646 = icmp slt i64 %"n::Int64", 16
  %invariant.gep = getelementptr i8, ptr %3, i64 -8
  %"\CE\B2::Complex.unbox" = load float, ptr %"\CE\B2::Complex", align 4
  %5 = fcmp une float %"\CE\B2::Complex.unbox", 0.000000e+00
  %"\CE\B2::Complex.im_ptr" = getelementptr inbounds i8, ptr %"\CE\B2::Complex", i64 4
  %"\CE\B2::Complex.im_ptr.unbox" = load float, ptr %"\CE\B2::Complex.im_ptr", align 4
  %6 = fcmp une float %"\CE\B2::Complex.im_ptr.unbox", 0.000000e+00
  %.not639 = or i1 %5, %6
  %7 = fneg float %"\CE\B2::Complex.im_ptr.unbox"
  %"\CE\B1::Complex.im_ptr" = getelementptr inbounds i8, ptr %"\CE\B1::Complex", i64 4
  %"\CE\B1::Complex.im_ptr.unbox" = load float, ptr %"\CE\B1::Complex.im_ptr", align 4
  %8 = fneg float %"\CE\B1::Complex.im_ptr.unbox"
  %"\CE\B1::Complex.unbox" = load float, ptr %"\CE\B1::Complex", align 4
  br label %L32

L1359.preheader:                                  ; preds = %L1351, %L11
  %value_phi.lcssa = phi i64 [ 1, %L11 ], [ %64, %L1351 ]
  %.not640674 = icmp sgt i64 %value_phi.lcssa, %"m::Int64"
  br i1 %.not640674, label %L2690, label %L1362.lr.ph

L1362.lr.ph:                                      ; preds = %L1359.preheader
  %.not641661 = icmp slt i64 %"n::Int64", 16
  %invariant.gep676 = getelementptr i8, ptr %3, i64 -8
  %"\CE\B2::Complex.unbox414" = load float, ptr %"\CE\B2::Complex", align 4
  %9 = fcmp une float %"\CE\B2::Complex.unbox414", 0.000000e+00
  %"\CE\B2::Complex.im_ptr415" = getelementptr inbounds i8, ptr %"\CE\B2::Complex", i64 4
  %"\CE\B2::Complex.im_ptr415.unbox" = load float, ptr %"\CE\B2::Complex.im_ptr415", align 4
  %10 = fcmp une float %"\CE\B2::Complex.im_ptr415.unbox", 0.000000e+00
  %.not645 = or i1 %9, %10
  %11 = fneg float %"\CE\B2::Complex.im_ptr415.unbox"
  %"\CE\B1::Complex.im_ptr418" = getelementptr inbounds i8, ptr %"\CE\B1::Complex", i64 4
  %"\CE\B1::Complex.im_ptr418.unbox" = load float, ptr %"\CE\B1::Complex.im_ptr418", align 4
  %12 = fneg float %"\CE\B1::Complex.im_ptr418.unbox"
  %"\CE\B1::Complex.unbox420" = load float, ptr %"\CE\B1::Complex", align 4
  br label %L1362

L32:                                              ; preds = %L1351, %L32.lr.ph
  %value_phi659 = phi i64 [ 1, %L32.lr.ph ], [ %64, %L1351 ]
  br i1 %.not635646, label %L76, label %L45.lr.ph

L45.lr.ph:                                        ; preds = %L32
  %13 = add i64 %value_phi659, 2305843009213693951
  %14 = mul i64 %13, %"A::Array.size.sroa.0.0.copyload"
  %15 = add i64 %14, 2305843009213693951
  br label %L45

L45:                                              ; preds = %L45, %L45.lr.ph
  %value_phi5649 = phi <16 x float> [ zeroinitializer, %L45.lr.ph ], [ %21, %L45 ]
  %value_phi2648 = phi <16 x float> [ zeroinitializer, %L45.lr.ph ], [ %24, %L45 ]
  %value_phi1647 = phi i64 [ 1, %L45.lr.ph ], [ %25, %L45 ]
  %16 = shl i64 %value_phi1647, 3
  %gep = getelementptr i8, ptr %invariant.gep, i64 %16
  %res.i = load <32 x float>, ptr %gep, align 4
  %res.i592 = shufflevector <32 x float> %res.i, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i593 = shufflevector <32 x float> %res.i, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %17 = add i64 %15, %value_phi1647
  %18 = shl i64 %17, 3
  %19 = getelementptr i8, ptr %2, i64 %18
  %res.i594 = load <32 x float>, ptr %19, align 4
  %res.i595 = shufflevector <32 x float> %res.i594, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i596 = shufflevector <32 x float> %res.i594, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %20 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i595, <16 x float> %res.i592, <16 x float> %value_phi5649)
  %21 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i596, <16 x float> %res.i593, <16 x float> %20)
  %22 = fneg <16 x float> %res.i596
  %23 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i595, <16 x float> %res.i593, <16 x float> %value_phi2648)
  %24 = call <16 x float> @llvm.fma.v16f32(<16 x float> %22, <16 x float> %res.i592, <16 x float> %23)
  %25 = add i64 %value_phi1647, 16
  %26 = add i64 %value_phi1647, 31
  %.not635 = icmp sgt i64 %26, %"n::Int64"
  br i1 %.not635, label %L76, label %L45

L76:                                              ; preds = %L45, %L32
  %value_phi1.lcssa = phi i64 [ 1, %L32 ], [ %25, %L45 ]
  %value_phi2.lcssa = phi <16 x float> [ zeroinitializer, %L32 ], [ %24, %L45 ]
  %value_phi5.lcssa = phi <16 x float> [ zeroinitializer, %L32 ], [ %21, %L45 ]
  %res.i597 = shufflevector <16 x float> %value_phi5.lcssa, <16 x float> poison, <8 x i32> <i32 0, i32 1, i32 2, i32 3, i32 4, i32 5, i32 6, i32 7>
  %res.i598 = shufflevector <16 x float> %value_phi5.lcssa, <16 x float> poison, <8 x i32> <i32 8, i32 9, i32 10, i32 11, i32 12, i32 13, i32 14, i32 15>
  %27 = fadd <8 x float> %res.i597, %res.i598
  %res.i599 = shufflevector <8 x float> %27, <8 x float> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i600 = shufflevector <8 x float> %27, <8 x float> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %28 = fadd <4 x float> %res.i599, %res.i600
  %res.i601 = shufflevector <4 x float> %28, <4 x float> poison, <2 x i32> <i32 0, i32 1>
  %res.i602 = shufflevector <4 x float> %28, <4 x float> poison, <2 x i32> <i32 2, i32 3>
  %29 = fadd <2 x float> %res.i601, %res.i602
  %res.i603 = shufflevector <2 x float> %29, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i604 = shufflevector <2 x float> %29, <2 x float> poison, <1 x i32> <i32 1>
  %30 = fadd <1 x float> %res.i603, %res.i604
  %31 = extractelement <1 x float> %30, i64 0
  %res.i605 = shufflevector <16 x float> %value_phi2.lcssa, <16 x float> poison, <8 x i32> <i32 0, i32 1, i32 2, i32 3, i32 4, i32 5, i32 6, i32 7>
  %res.i606 = shufflevector <16 x float> %value_phi2.lcssa, <16 x float> poison, <8 x i32> <i32 8, i32 9, i32 10, i32 11, i32 12, i32 13, i32 14, i32 15>
  %32 = fadd <8 x float> %res.i605, %res.i606
  %res.i607 = shufflevector <8 x float> %32, <8 x float> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i608 = shufflevector <8 x float> %32, <8 x float> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %33 = fadd <4 x float> %res.i607, %res.i608
  %res.i609 = shufflevector <4 x float> %33, <4 x float> poison, <2 x i32> <i32 0, i32 1>
  %res.i610 = shufflevector <4 x float> %33, <4 x float> poison, <2 x i32> <i32 2, i32 3>
  %34 = fadd <2 x float> %res.i609, %res.i610
  %res.i611 = shufflevector <2 x float> %34, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i612 = shufflevector <2 x float> %34, <2 x float> poison, <1 x i32> <i32 1>
  %35 = fadd <1 x float> %res.i611, %res.i612
  %36 = extractelement <1 x float> %35, i64 0
  %.not636652 = icmp sgt i64 %value_phi1.lcssa, %"n::Int64"
  br i1 %.not636652, label %L623, label %L621.lr.ph

L621.lr.ph:                                       ; preds = %L76
  %37 = add i64 %value_phi659, 2305843009213693951
  %38 = mul i64 %37, %"A::Array.size.sroa.0.0.copyload"
  %39 = add i64 %38, 2305843009213693951
  br label %L621

L621:                                             ; preds = %L621, %L621.lr.ph
  %value_phi12655 = phi i64 [ %value_phi1.lcssa, %L621.lr.ph ], [ %50, %L621 ]
  %value_phi9654 = phi float [ 0.000000e+00, %L621.lr.ph ], [ %49, %L621 ]
  %value_phi8653 = phi float [ 0.000000e+00, %L621.lr.ph ], [ %47, %L621 ]
  %40 = getelementptr [2 x float], ptr %3, i64 %value_phi12655
  %41 = getelementptr [2 x float], ptr %40, i64 -1
  %pointerref.sroa.0.0.copyload = load float, ptr %41, align 1
  %pointerref.sroa.5.0..sroa_idx = getelementptr [2 x float], ptr %40, i64 -1, i64 1
  %pointerref.sroa.5.0.copyload = load float, ptr %pointerref.sroa.5.0..sroa_idx, align 1
  %42 = add i64 %39, %value_phi12655
  %43 = shl i64 %42, 3
  %44 = getelementptr i8, ptr %2, i64 %43
  %pointerref13.sroa.0.0.copyload = load float, ptr %44, align 1
  %pointerref13.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %44, i64 4
  %pointerref13.sroa.5.0.copyload = load float, ptr %pointerref13.sroa.5.0..sroa_idx, align 1
  %45 = fneg float %pointerref13.sroa.5.0.copyload
  %46 = call float @llvm.fma.f32(float %pointerref13.sroa.0.0.copyload, float %pointerref.sroa.0.0.copyload, float %value_phi8653)
  %47 = call float @llvm.fma.f32(float %pointerref13.sroa.5.0.copyload, float %pointerref.sroa.5.0.copyload, float %46)
  %48 = call float @llvm.fma.f32(float %pointerref13.sroa.0.0.copyload, float %pointerref.sroa.5.0.copyload, float %value_phi9654)
  %49 = call float @llvm.fma.f32(float %45, float %pointerref.sroa.0.0.copyload, float %48)
  %50 = add i64 %value_phi12655, 1
  %.not636 = icmp sgt i64 %50, %"n::Int64"
  br i1 %.not636, label %L623, label %L621

L623:                                             ; preds = %L621, %L76
  %value_phi8.lcssa = phi float [ 0.000000e+00, %L76 ], [ %47, %L621 ]
  %value_phi9.lcssa = phi float [ 0.000000e+00, %L76 ], [ %49, %L621 ]
  %51 = fadd float %31, %value_phi8.lcssa
  %52 = fadd float %36, %value_phi9.lcssa
  br i1 %.not639, label %L761, label %L1351

L761:                                             ; preds = %L623
  %53 = getelementptr [2 x float], ptr %4, i64 %value_phi659
  %54 = getelementptr [2 x float], ptr %53, i64 -1
  %pointerref229.sroa.0.0.copyload = load float, ptr %54, align 1
  %pointerref229.sroa.4.0..sroa_idx = getelementptr [2 x float], ptr %53, i64 -1, i64 1
  %pointerref229.sroa.4.0.copyload = load float, ptr %pointerref229.sroa.4.0..sroa_idx, align 1
  %55 = fmul float %pointerref229.sroa.0.0.copyload, %"\CE\B2::Complex.unbox"
  %56 = call float @llvm.fma.f32(float %7, float %pointerref229.sroa.4.0.copyload, float %55)
  %57 = fmul float %pointerref229.sroa.4.0.copyload, %"\CE\B2::Complex.unbox"
  %58 = call float @llvm.fma.f32(float %"\CE\B2::Complex.im_ptr.unbox", float %pointerref229.sroa.0.0.copyload, float %57)
  br label %L1351

L1351:                                            ; preds = %L761, %L623
  %value_phi121 = phi float [ -0.000000e+00, %L623 ], [ %56, %L761 ]
  %value_phi122 = phi float [ -0.000000e+00, %L623 ], [ %58, %L761 ]
  %59 = call float @llvm.fma.f32(float %8, float %52, float %value_phi121)
  %60 = call float @llvm.fma.f32(float %"\CE\B1::Complex.unbox", float %51, float %59)
  %61 = call float @llvm.fma.f32(float %"\CE\B1::Complex.im_ptr.unbox", float %51, float %value_phi122)
  %62 = call float @llvm.fma.f32(float %"\CE\B1::Complex.unbox", float %52, float %61)
  %pointerset_idx = shl i64 %value_phi659, 3
  %63 = getelementptr i8, ptr %4, i64 %pointerset_idx
  %pointerset_ptr = getelementptr i8, ptr %63, i64 -8
  store float %60, ptr %pointerset_ptr, align 1
  %"new::Complex.sroa.2.0.pointerset_ptr.sroa_idx" = getelementptr i8, ptr %63, i64 -4
  store float %62, ptr %"new::Complex.sroa.2.0.pointerset_ptr.sroa_idx", align 1
  %64 = add i64 %value_phi659, 1
  %.not = icmp sgt i64 %64, %"m::Int64"
  br i1 %.not, label %L1359.preheader, label %L32

L1362:                                            ; preds = %L2681, %L1362.lr.ph
  %value_phi289675 = phi i64 [ %value_phi.lcssa, %L1362.lr.ph ], [ %116, %L2681 ]
  br i1 %.not641661, label %L1406, label %L1375.lr.ph

L1375.lr.ph:                                      ; preds = %L1362
  %65 = add i64 %value_phi289675, 2305843009213693951
  %66 = mul i64 %65, %"A::Array.size.sroa.0.0.copyload"
  %67 = add i64 %66, 2305843009213693951
  br label %L1375

L1375:                                            ; preds = %L1375, %L1375.lr.ph
  %value_phi294664 = phi <16 x float> [ zeroinitializer, %L1375.lr.ph ], [ %73, %L1375 ]
  %value_phi291663 = phi <16 x float> [ zeroinitializer, %L1375.lr.ph ], [ %76, %L1375 ]
  %value_phi290662 = phi i64 [ 1, %L1375.lr.ph ], [ %77, %L1375 ]
  %68 = shl i64 %value_phi290662, 3
  %gep677 = getelementptr i8, ptr %invariant.gep676, i64 %68
  %res.i613 = load <32 x float>, ptr %gep677, align 4
  %res.i614 = shufflevector <32 x float> %res.i613, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i615 = shufflevector <32 x float> %res.i613, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %69 = add i64 %67, %value_phi290662
  %70 = shl i64 %69, 3
  %71 = getelementptr i8, ptr %2, i64 %70
  %res.i616 = load <32 x float>, ptr %71, align 4
  %res.i617 = shufflevector <32 x float> %res.i616, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i618 = shufflevector <32 x float> %res.i616, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %72 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i617, <16 x float> %res.i614, <16 x float> %value_phi294664)
  %73 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i618, <16 x float> %res.i615, <16 x float> %72)
  %74 = fneg <16 x float> %res.i618
  %75 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i617, <16 x float> %res.i615, <16 x float> %value_phi291663)
  %76 = call <16 x float> @llvm.fma.v16f32(<16 x float> %74, <16 x float> %res.i614, <16 x float> %75)
  %77 = add i64 %value_phi290662, 16
  %78 = add i64 %value_phi290662, 31
  %.not641 = icmp sgt i64 %78, %"n::Int64"
  br i1 %.not641, label %L1406, label %L1375

L1406:                                            ; preds = %L1375, %L1362
  %value_phi290.lcssa = phi i64 [ 1, %L1362 ], [ %77, %L1375 ]
  %value_phi291.lcssa = phi <16 x float> [ zeroinitializer, %L1362 ], [ %76, %L1375 ]
  %value_phi294.lcssa = phi <16 x float> [ zeroinitializer, %L1362 ], [ %73, %L1375 ]
  %res.i619 = shufflevector <16 x float> %value_phi294.lcssa, <16 x float> poison, <8 x i32> <i32 0, i32 1, i32 2, i32 3, i32 4, i32 5, i32 6, i32 7>
  %res.i620 = shufflevector <16 x float> %value_phi294.lcssa, <16 x float> poison, <8 x i32> <i32 8, i32 9, i32 10, i32 11, i32 12, i32 13, i32 14, i32 15>
  %79 = fadd <8 x float> %res.i619, %res.i620
  %res.i621 = shufflevector <8 x float> %79, <8 x float> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i622 = shufflevector <8 x float> %79, <8 x float> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %80 = fadd <4 x float> %res.i621, %res.i622
  %res.i623 = shufflevector <4 x float> %80, <4 x float> poison, <2 x i32> <i32 0, i32 1>
  %res.i624 = shufflevector <4 x float> %80, <4 x float> poison, <2 x i32> <i32 2, i32 3>
  %81 = fadd <2 x float> %res.i623, %res.i624
  %res.i625 = shufflevector <2 x float> %81, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i626 = shufflevector <2 x float> %81, <2 x float> poison, <1 x i32> <i32 1>
  %82 = fadd <1 x float> %res.i625, %res.i626
  %83 = extractelement <1 x float> %82, i64 0
  %res.i627 = shufflevector <16 x float> %value_phi291.lcssa, <16 x float> poison, <8 x i32> <i32 0, i32 1, i32 2, i32 3, i32 4, i32 5, i32 6, i32 7>
  %res.i628 = shufflevector <16 x float> %value_phi291.lcssa, <16 x float> poison, <8 x i32> <i32 8, i32 9, i32 10, i32 11, i32 12, i32 13, i32 14, i32 15>
  %84 = fadd <8 x float> %res.i627, %res.i628
  %res.i629 = shufflevector <8 x float> %84, <8 x float> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i630 = shufflevector <8 x float> %84, <8 x float> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %85 = fadd <4 x float> %res.i629, %res.i630
  %res.i631 = shufflevector <4 x float> %85, <4 x float> poison, <2 x i32> <i32 0, i32 1>
  %res.i632 = shufflevector <4 x float> %85, <4 x float> poison, <2 x i32> <i32 2, i32 3>
  %86 = fadd <2 x float> %res.i631, %res.i632
  %res.i633 = shufflevector <2 x float> %86, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i634 = shufflevector <2 x float> %86, <2 x float> poison, <1 x i32> <i32 1>
  %87 = fadd <1 x float> %res.i633, %res.i634
  %88 = extractelement <1 x float> %87, i64 0
  %.not642668 = icmp sgt i64 %value_phi290.lcssa, %"n::Int64"
  br i1 %.not642668, label %L1953, label %L1951.lr.ph

L1951.lr.ph:                                      ; preds = %L1406
  %89 = add i64 %value_phi289675, 2305843009213693951
  %90 = mul i64 %89, %"A::Array.size.sroa.0.0.copyload"
  %91 = add i64 %90, 2305843009213693951
  br label %L1951

L1951:                                            ; preds = %L1951, %L1951.lr.ph
  %value_phi301671 = phi i64 [ %value_phi290.lcssa, %L1951.lr.ph ], [ %102, %L1951 ]
  %value_phi298670 = phi float [ 0.000000e+00, %L1951.lr.ph ], [ %101, %L1951 ]
  %value_phi297669 = phi float [ 0.000000e+00, %L1951.lr.ph ], [ %99, %L1951 ]
  %92 = getelementptr [2 x float], ptr %3, i64 %value_phi301671
  %93 = getelementptr [2 x float], ptr %92, i64 -1
  %pointerref303.sroa.0.0.copyload = load float, ptr %93, align 1
  %pointerref303.sroa.5.0..sroa_idx = getelementptr [2 x float], ptr %92, i64 -1, i64 1
  %pointerref303.sroa.5.0.copyload = load float, ptr %pointerref303.sroa.5.0..sroa_idx, align 1
  %94 = add i64 %91, %value_phi301671
  %95 = shl i64 %94, 3
  %96 = getelementptr i8, ptr %2, i64 %95
  %pointerref304.sroa.0.0.copyload = load float, ptr %96, align 1
  %pointerref304.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %96, i64 4
  %pointerref304.sroa.5.0.copyload = load float, ptr %pointerref304.sroa.5.0..sroa_idx, align 1
  %97 = fneg float %pointerref304.sroa.5.0.copyload
  %98 = call float @llvm.fma.f32(float %pointerref304.sroa.0.0.copyload, float %pointerref303.sroa.0.0.copyload, float %value_phi297669)
  %99 = call float @llvm.fma.f32(float %pointerref304.sroa.5.0.copyload, float %pointerref303.sroa.5.0.copyload, float %98)
  %100 = call float @llvm.fma.f32(float %pointerref304.sroa.0.0.copyload, float %pointerref303.sroa.5.0.copyload, float %value_phi298670)
  %101 = call float @llvm.fma.f32(float %97, float %pointerref303.sroa.0.0.copyload, float %100)
  %102 = add i64 %value_phi301671, 1
  %.not642 = icmp sgt i64 %102, %"n::Int64"
  br i1 %.not642, label %L1953, label %L1951

L1953:                                            ; preds = %L1951, %L1406
  %value_phi297.lcssa = phi float [ 0.000000e+00, %L1406 ], [ %99, %L1951 ]
  %value_phi298.lcssa = phi float [ 0.000000e+00, %L1406 ], [ %101, %L1951 ]
  %103 = fadd float %83, %value_phi297.lcssa
  %104 = fadd float %88, %value_phi298.lcssa
  br i1 %.not645, label %L2091, label %L2681

L2091:                                            ; preds = %L1953
  %105 = getelementptr [2 x float], ptr %4, i64 %value_phi289675
  %106 = getelementptr [2 x float], ptr %105, i64 -1
  %pointerref530.sroa.0.0.copyload = load float, ptr %106, align 1
  %pointerref530.sroa.4.0..sroa_idx = getelementptr [2 x float], ptr %105, i64 -1, i64 1
  %pointerref530.sroa.4.0.copyload = load float, ptr %pointerref530.sroa.4.0..sroa_idx, align 1
  %107 = fmul float %pointerref530.sroa.0.0.copyload, %"\CE\B2::Complex.unbox414"
  %108 = call float @llvm.fma.f32(float %11, float %pointerref530.sroa.4.0.copyload, float %107)
  %109 = fmul float %pointerref530.sroa.4.0.copyload, %"\CE\B2::Complex.unbox414"
  %110 = call float @llvm.fma.f32(float %"\CE\B2::Complex.im_ptr415.unbox", float %pointerref530.sroa.0.0.copyload, float %109)
  br label %L2681

L2681:                                            ; preds = %L2091, %L1953
  %value_phi416 = phi float [ -0.000000e+00, %L1953 ], [ %108, %L2091 ]
  %value_phi417 = phi float [ -0.000000e+00, %L1953 ], [ %110, %L2091 ]
  %111 = call float @llvm.fma.f32(float %12, float %104, float %value_phi416)
  %112 = call float @llvm.fma.f32(float %"\CE\B1::Complex.unbox420", float %103, float %111)
  %113 = call float @llvm.fma.f32(float %"\CE\B1::Complex.im_ptr418.unbox", float %103, float %value_phi417)
  %114 = call float @llvm.fma.f32(float %"\CE\B1::Complex.unbox420", float %104, float %113)
  %pointerset_idx427 = shl i64 %value_phi289675, 3
  %115 = getelementptr i8, ptr %4, i64 %pointerset_idx427
  %pointerset_ptr429 = getelementptr i8, ptr %115, i64 -8
  store float %112, ptr %pointerset_ptr429, align 1
  %"new::Complex426.sroa.2.0.pointerset_ptr429.sroa_idx" = getelementptr i8, ptr %115, i64 -4
  store float %114, ptr %"new::Complex426.sroa.2.0.pointerset_ptr429.sroa_idx", align 1
  %116 = add i64 %value_phi289675, 1
  %.not640 = icmp sgt i64 %116, %"m::Int64"
  br i1 %.not640, label %L2690, label %L1362

L2690:                                            ; preds = %L2681, %L1359.preheader
  ret void
}
