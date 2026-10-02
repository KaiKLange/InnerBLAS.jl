; Function Signature: gemv_kernel!(InnerBLAS.Vectorized{16, 1}, InnerBLAS.UnitStride, InnerBLAS.NoTrans, Base.Complex{Float32}, Array{Base.Complex{Float32}, 2}, Array{Base.Complex{Float32}, 1}, Base.Complex{Float32}, Array{Base.Complex{Float32}, 1}, Int64, Int64, Nothing)
; Function Attrs: noinline
define void @"julia_gemv_kernel!_9045"(ptr nocapture noundef nonnull readonly align 4 dereferenceable(8) %"\CE\B1::Complex", ptr noundef nonnull align 8 dereferenceable(32) %"A::Array", ptr noundef nonnull align 8 dereferenceable(24) %"x::Array", ptr nocapture noundef nonnull readonly align 4 dereferenceable(8) %"\CE\B2::Complex", ptr noundef nonnull align 8 dereferenceable(24) %"y::Array", i64 signext %"m::Int64", i64 signext %"n::Int64") #0 {
top:
  %0 = icmp sgt i64 %"m::Int64", 4611686018427387903
  br i1 %0, label %L4, label %L6

L4:                                               ; preds = %top
  call void @j_throw_vectorized_length_9244(ptr nonnull @"jl_sym#gemv!#9245.jit", i64 signext %"m::Int64") #8
  unreachable

L6:                                               ; preds = %top
  %1 = icmp sgt i64 %"n::Int64", 4611686018427387903
  br i1 %1, label %L9, label %L11

L9:                                               ; preds = %L6
  call void @j_throw_vectorized_length_9244(ptr nonnull @"jl_sym#gemv!#9245.jit", i64 signext %"n::Int64") #8
  unreachable

L11:                                              ; preds = %L6
  %2 = load ptr, ptr %"A::Array", align 8
  %"A::Array.size_ptr" = getelementptr inbounds i8, ptr %"A::Array", i64 16
  %"A::Array.size.sroa.0.0.copyload" = load i64, ptr %"A::Array.size_ptr", align 8
  %3 = shl i64 %"m::Int64", 3
  %4 = mul i64 %3, %"n::Int64"
  %5 = icmp slt i64 %4, 1048576
  br i1 %5, label %L1942, label %L23

L23:                                              ; preds = %L11
  %"\CE\B2::Complex.unbox" = load float, ptr %"\CE\B2::Complex", align 4
  %6 = fcmp une float %"\CE\B2::Complex.unbox", 0.000000e+00
  %"\CE\B2::Complex.im_ptr" = getelementptr inbounds i8, ptr %"\CE\B2::Complex", i64 4
  %"\CE\B2::Complex.im_ptr.unbox" = load float, ptr %"\CE\B2::Complex.im_ptr", align 4
  %7 = fcmp une float %"\CE\B2::Complex.im_ptr.unbox", 0.000000e+00
  %.not651 = or i1 %6, %7
  br i1 %.not651, label %L1942, label %L29

L29:                                              ; preds = %L23
  %8 = load ptr, ptr %"x::Array", align 8
  %9 = load ptr, ptr %"y::Array", align 8
  %.not695 = icmp slt i64 %"m::Int64", 16
  br i1 %.not695, label %L57.preheader, label %L43.lr.ph

L43.lr.ph:                                        ; preds = %L29
  %invariant.gep = getelementptr i8, ptr %9, i64 -8
  br label %L43

L57.preheader:                                    ; preds = %L43, %L29
  %value_phi.lcssa = phi i64 [ 1, %L29 ], [ %12, %L43 ]
  %10 = add i64 %value_phi.lcssa, 15
  %.not652697 = icmp sgt i64 %10, %"m::Int64"
  br i1 %.not652697, label %L75, label %L62.lr.ph

L62.lr.ph:                                        ; preds = %L57.preheader
  %invariant.gep724 = getelementptr i8, ptr %9, i64 -8
  br label %L62

L43:                                              ; preds = %L43, %L43.lr.ph
  %value_phi696 = phi i64 [ 1, %L43.lr.ph ], [ %12, %L43 ]
  %11 = shl i64 %value_phi696, 3
  %gep = getelementptr i8, ptr %invariant.gep, i64 %11
  store <32 x float> zeroinitializer, ptr %gep, align 4
  %12 = add i64 %value_phi696, 16
  %13 = add i64 %value_phi696, 31
  %.not = icmp sgt i64 %13, %"m::Int64"
  br i1 %.not, label %L57.preheader, label %L43

L62:                                              ; preds = %L62, %L62.lr.ph
  %value_phi1698 = phi i64 [ %value_phi.lcssa, %L62.lr.ph ], [ %15, %L62 ]
  %14 = shl i64 %value_phi1698, 3
  %gep725 = getelementptr i8, ptr %invariant.gep724, i64 %14
  store <32 x float> zeroinitializer, ptr %gep725, align 4
  %15 = add i64 %value_phi1698, 16
  %16 = add i64 %value_phi1698, 31
  %.not652 = icmp sgt i64 %16, %"m::Int64"
  br i1 %.not652, label %L75, label %L62

L75:                                              ; preds = %L62, %L57.preheader
  %value_phi1.lcssa = phi i64 [ %value_phi.lcssa, %L57.preheader ], [ %15, %L62 ]
  %17 = add nsw i64 %"m::Int64", 1
  %18 = sub i64 %17, %value_phi1.lcssa
  %19 = icmp slt i64 %18, 8
  br i1 %19, label %L91, label %L79

L79:                                              ; preds = %L75
  %20 = shl i64 %value_phi1.lcssa, 3
  %21 = getelementptr i8, ptr %9, i64 %20
  %22 = getelementptr i8, ptr %21, i64 -8
  store <16 x float> zeroinitializer, ptr %22, align 4
  %23 = add i64 %value_phi1.lcssa, 8
  %24 = sub i64 %"m::Int64", %value_phi1.lcssa
  %.pre738 = add i64 %24, -7
  br label %L91

L91:                                              ; preds = %L79, %L75
  %.pre-phi = phi i64 [ %18, %L75 ], [ %.pre738, %L79 ]
  %value_phi2 = phi i64 [ %value_phi1.lcssa, %L75 ], [ %23, %L79 ]
  %25 = icmp slt i64 %.pre-phi, 4
  br i1 %25, label %L108, label %L96

L96:                                              ; preds = %L91
  %26 = shl i64 %value_phi2, 3
  %27 = getelementptr i8, ptr %9, i64 %26
  %28 = getelementptr i8, ptr %27, i64 -8
  store <8 x float> zeroinitializer, ptr %28, align 4
  %29 = add i64 %value_phi2, 4
  %30 = sub i64 %"m::Int64", %value_phi2
  %.pre740 = add i64 %30, -3
  br label %L108

L108:                                             ; preds = %L96, %L91
  %.pre-phi741 = phi i64 [ %.pre-phi, %L91 ], [ %.pre740, %L96 ]
  %value_phi3 = phi i64 [ %value_phi2, %L91 ], [ %29, %L96 ]
  %31 = icmp slt i64 %.pre-phi741, 2
  br i1 %31, label %L125, label %L113

L113:                                             ; preds = %L108
  %32 = shl i64 %value_phi3, 3
  %33 = getelementptr i8, ptr %9, i64 %32
  %34 = getelementptr i8, ptr %33, i64 -8
  store <4 x float> zeroinitializer, ptr %34, align 4
  %35 = add i64 %value_phi3, 2
  br label %L125

L125:                                             ; preds = %L113, %L108
  %value_phi4 = phi i64 [ %35, %L113 ], [ %value_phi3, %L108 ]
  %36 = sub i64 %"m::Int64", %value_phi4
  %37 = icmp ugt i64 %36, 9223372036854775806
  br i1 %37, label %L137, label %L130

L130:                                             ; preds = %L125
  %pointerset_idx = shl i64 %value_phi4, 3
  %38 = getelementptr i8, ptr %9, i64 %pointerset_idx
  %pointerset_ptr = getelementptr i8, ptr %38, i64 -8
  store i64 0, ptr %pointerset_ptr, align 1
  br label %L137

L137:                                             ; preds = %L130, %L125
  %.not653705 = icmp slt i64 %"n::Int64", 1
  br i1 %.not653705, label %L700.preheader, label %L143.lr.ph

L143.lr.ph:                                       ; preds = %L137
  %invariant.gep726 = getelementptr i8, ptr %9, i64 -8
  br label %L143

L700.preheader:                                   ; preds = %L698, %L137
  %value_phi5.lcssa = phi i64 [ 1, %L137 ], [ %72, %L698 ]
  %.not656713 = icmp sgt i64 %value_phi5.lcssa, %"n::Int64"
  br i1 %.not656713, label %L1261.preheader, label %L703.lr.ph

L703.lr.ph:                                       ; preds = %L700.preheader
  %invariant.gep728 = getelementptr i8, ptr %9, i64 -8
  br label %L703

L143:                                             ; preds = %L698, %L143.lr.ph
  %value_phi5706 = phi i64 [ 1, %L143.lr.ph ], [ %72, %L698 ]
  %39 = getelementptr [2 x float], ptr %8, i64 %value_phi5706
  %40 = getelementptr [2 x float], ptr %39, i64 -1
  %pointerref.sroa.0.0.copyload = load float, ptr %40, align 1
  %41 = insertelement <16 x float> poison, float %pointerref.sroa.0.0.copyload, i64 0
  %res.i = shufflevector <16 x float> %41, <16 x float> poison, <16 x i32> zeroinitializer
  %pointerref7.sroa.1.0..sroa_idx = getelementptr [2 x float], ptr %39, i64 -1, i64 1
  %pointerref7.sroa.1.0.copyload = load float, ptr %pointerref7.sroa.1.0..sroa_idx, align 1
  %42 = insertelement <16 x float> poison, float %pointerref7.sroa.1.0.copyload, i64 0
  %res.i544 = shufflevector <16 x float> %42, <16 x float> poison, <16 x i32> zeroinitializer
  br i1 %.not695, label %L199.preheader, label %L158.lr.ph

L158.lr.ph:                                       ; preds = %L143
  %43 = add i64 %value_phi5706, 2305843009213693951
  %44 = mul i64 %43, %"A::Array.size.sroa.0.0.copyload"
  %45 = add i64 %44, 2305843009213693951
  br label %L158

L199.preheader:                                   ; preds = %L158, %L143
  %value_phi8.lcssa = phi i64 [ 1, %L143 ], [ %58, %L158 ]
  %.not655703 = icmp sgt i64 %value_phi8.lcssa, %"m::Int64"
  br i1 %.not655703, label %L698, label %L692.lr.ph

L692.lr.ph:                                       ; preds = %L199.preheader
  %46 = add i64 %value_phi5706, 2305843009213693951
  %47 = mul i64 %46, %"A::Array.size.sroa.0.0.copyload"
  %48 = add i64 %47, 2305843009213693951
  br label %L692

L158:                                             ; preds = %L158, %L158.lr.ph
  %value_phi8701 = phi i64 [ 1, %L158.lr.ph ], [ %58, %L158 ]
  %49 = shl i64 %value_phi8701, 3
  %gep727 = getelementptr i8, ptr %invariant.gep726, i64 %49
  %res.i545 = load <32 x float>, ptr %gep727, align 4
  %res.i546 = shufflevector <32 x float> %res.i545, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i547 = shufflevector <32 x float> %res.i545, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %50 = add i64 %45, %value_phi8701
  %51 = shl i64 %50, 3
  %52 = getelementptr i8, ptr %2, i64 %51
  %res.i548 = load <32 x float>, ptr %52, align 4
  %res.i549 = shufflevector <32 x float> %res.i548, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i550 = shufflevector <32 x float> %res.i548, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %53 = fneg <16 x float> %res.i550
  %54 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i549, <16 x float> %res.i, <16 x float> %res.i546)
  %55 = call <16 x float> @llvm.fma.v16f32(<16 x float> %53, <16 x float> %res.i544, <16 x float> %54)
  %56 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i549, <16 x float> %res.i544, <16 x float> %res.i547)
  %57 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i550, <16 x float> %res.i, <16 x float> %56)
  %res.i551 = shufflevector <16 x float> %55, <16 x float> %57, <32 x i32> <i32 0, i32 16, i32 1, i32 17, i32 2, i32 18, i32 3, i32 19, i32 4, i32 20, i32 5, i32 21, i32 6, i32 22, i32 7, i32 23, i32 8, i32 24, i32 9, i32 25, i32 10, i32 26, i32 11, i32 27, i32 12, i32 28, i32 13, i32 29, i32 14, i32 30, i32 15, i32 31>
  store <32 x float> %res.i551, ptr %gep727, align 4
  %58 = add i64 %value_phi8701, 16
  %59 = add i64 %value_phi8701, 31
  %.not654 = icmp sgt i64 %59, %"m::Int64"
  br i1 %.not654, label %L199.preheader, label %L158

L692:                                             ; preds = %L692, %L692.lr.ph
  %value_phi9704 = phi i64 [ %value_phi8.lcssa, %L692.lr.ph ], [ %71, %L692 ]
  %60 = getelementptr [2 x float], ptr %9, i64 %value_phi9704
  %pointerref11.sroa.6.0..sroa_idx = getelementptr [2 x float], ptr %60, i64 -1, i64 1
  %pointerref11.sroa.6.0.copyload = load float, ptr %pointerref11.sroa.6.0..sroa_idx, align 1
  %61 = add i64 %48, %value_phi9704
  %62 = shl i64 %61, 3
  %63 = getelementptr i8, ptr %2, i64 %62
  %pointerref12.sroa.0.0.copyload = load float, ptr %63, align 1
  %pointerref12.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %63, i64 4
  %pointerref12.sroa.5.0.copyload = load float, ptr %pointerref12.sroa.5.0..sroa_idx, align 1
  %pointerref14.sroa.0.0.copyload = load float, ptr %40, align 1
  %pointerref14.sroa.5.0.copyload = load float, ptr %pointerref7.sroa.1.0..sroa_idx, align 1
  %64 = fneg float %pointerref12.sroa.5.0.copyload
  %65 = getelementptr [2 x float], ptr %60, i64 -1
  %pointerref11.sroa.0.0.copyload = load float, ptr %65, align 1
  %66 = call float @llvm.fma.f32(float %pointerref12.sroa.0.0.copyload, float %pointerref14.sroa.0.0.copyload, float %pointerref11.sroa.0.0.copyload)
  %67 = call float @llvm.fma.f32(float %64, float %pointerref14.sroa.5.0.copyload, float %66)
  %68 = call float @llvm.fma.f32(float %pointerref12.sroa.0.0.copyload, float %pointerref14.sroa.5.0.copyload, float %pointerref11.sroa.6.0.copyload)
  %69 = call float @llvm.fma.f32(float %pointerref12.sroa.5.0.copyload, float %pointerref14.sroa.0.0.copyload, float %68)
  %pointerset_idx23 = shl i64 %value_phi9704, 3
  %70 = getelementptr i8, ptr %9, i64 %pointerset_idx23
  %pointerset_ptr25 = getelementptr i8, ptr %70, i64 -8
  store float %67, ptr %pointerset_ptr25, align 1
  %"new::Complex.sroa.2.0.pointerset_ptr25.sroa_idx" = getelementptr i8, ptr %70, i64 -4
  store float %69, ptr %"new::Complex.sroa.2.0.pointerset_ptr25.sroa_idx", align 1
  %71 = add i64 %value_phi9704, 1
  %.not655 = icmp sgt i64 %71, %"m::Int64"
  br i1 %.not655, label %L698, label %L692

L698:                                             ; preds = %L692, %L199.preheader
  %72 = add i64 %value_phi5706, 1
  %.not653 = icmp sgt i64 %72, %"n::Int64"
  br i1 %.not653, label %L700.preheader, label %L143

L1261.preheader:                                  ; preds = %L1258, %L700.preheader
  br i1 %.not695, label %L1298.preheader, label %L1266.lr.ph

L1266.lr.ph:                                      ; preds = %L1261.preheader
  %invariant.gep730 = getelementptr i8, ptr %9, i64 -8
  %73 = load <2 x float>, ptr %"\CE\B1::Complex", align 4
  %res.i564 = shufflevector <2 x float> %73, <2 x float> poison, <16 x i32> zeroinitializer
  %res.i565 = shufflevector <2 x float> %73, <2 x float> poison, <16 x i32> <i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1>
  %74 = fneg <16 x float> %res.i565
  br label %L1266

L703:                                             ; preds = %L1258, %L703.lr.ph
  %value_phi135714 = phi i64 [ %value_phi5.lcssa, %L703.lr.ph ], [ %108, %L1258 ]
  %75 = getelementptr [2 x float], ptr %8, i64 %value_phi135714
  %76 = getelementptr [2 x float], ptr %75, i64 -1
  %pointerref137.sroa.0.0.copyload = load float, ptr %76, align 1
  %77 = insertelement <16 x float> poison, float %pointerref137.sroa.0.0.copyload, i64 0
  %res.i552 = shufflevector <16 x float> %77, <16 x float> poison, <16 x i32> zeroinitializer
  %pointerref139.sroa.1.0..sroa_idx = getelementptr [2 x float], ptr %75, i64 -1, i64 1
  %pointerref139.sroa.1.0.copyload = load float, ptr %pointerref139.sroa.1.0..sroa_idx, align 1
  %78 = insertelement <16 x float> poison, float %pointerref139.sroa.1.0.copyload, i64 0
  %res.i553 = shufflevector <16 x float> %78, <16 x float> poison, <16 x i32> zeroinitializer
  br i1 %.not695, label %L759.preheader, label %L718.lr.ph

L718.lr.ph:                                       ; preds = %L703
  %79 = add i64 %value_phi135714, 2305843009213693951
  %80 = mul i64 %79, %"A::Array.size.sroa.0.0.copyload"
  %81 = add i64 %80, 2305843009213693951
  br label %L718

L759.preheader:                                   ; preds = %L718, %L703
  %value_phi140.lcssa = phi i64 [ 1, %L703 ], [ %94, %L718 ]
  %.not658711 = icmp sgt i64 %value_phi140.lcssa, %"m::Int64"
  br i1 %.not658711, label %L1258, label %L1252.lr.ph

L1252.lr.ph:                                      ; preds = %L759.preheader
  %82 = add i64 %value_phi135714, 2305843009213693951
  %83 = mul i64 %82, %"A::Array.size.sroa.0.0.copyload"
  %84 = add i64 %83, 2305843009213693951
  br label %L1252

L718:                                             ; preds = %L718, %L718.lr.ph
  %value_phi140709 = phi i64 [ 1, %L718.lr.ph ], [ %94, %L718 ]
  %85 = shl i64 %value_phi140709, 3
  %gep729 = getelementptr i8, ptr %invariant.gep728, i64 %85
  %res.i554 = load <32 x float>, ptr %gep729, align 4
  %res.i555 = shufflevector <32 x float> %res.i554, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i556 = shufflevector <32 x float> %res.i554, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %86 = add i64 %81, %value_phi140709
  %87 = shl i64 %86, 3
  %88 = getelementptr i8, ptr %2, i64 %87
  %res.i557 = load <32 x float>, ptr %88, align 4
  %res.i558 = shufflevector <32 x float> %res.i557, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i559 = shufflevector <32 x float> %res.i557, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %89 = fneg <16 x float> %res.i559
  %90 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i558, <16 x float> %res.i552, <16 x float> %res.i555)
  %91 = call <16 x float> @llvm.fma.v16f32(<16 x float> %89, <16 x float> %res.i553, <16 x float> %90)
  %92 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i558, <16 x float> %res.i553, <16 x float> %res.i556)
  %93 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i559, <16 x float> %res.i552, <16 x float> %92)
  %res.i560 = shufflevector <16 x float> %91, <16 x float> %93, <32 x i32> <i32 0, i32 16, i32 1, i32 17, i32 2, i32 18, i32 3, i32 19, i32 4, i32 20, i32 5, i32 21, i32 6, i32 22, i32 7, i32 23, i32 8, i32 24, i32 9, i32 25, i32 10, i32 26, i32 11, i32 27, i32 12, i32 28, i32 13, i32 29, i32 14, i32 30, i32 15, i32 31>
  store <32 x float> %res.i560, ptr %gep729, align 4
  %94 = add i64 %value_phi140709, 16
  %95 = add i64 %value_phi140709, 31
  %.not657 = icmp sgt i64 %95, %"m::Int64"
  br i1 %.not657, label %L759.preheader, label %L718

L1252:                                            ; preds = %L1252, %L1252.lr.ph
  %value_phi141712 = phi i64 [ %value_phi140.lcssa, %L1252.lr.ph ], [ %107, %L1252 ]
  %96 = getelementptr [2 x float], ptr %9, i64 %value_phi141712
  %pointerref143.sroa.6.0..sroa_idx = getelementptr [2 x float], ptr %96, i64 -1, i64 1
  %pointerref143.sroa.6.0.copyload = load float, ptr %pointerref143.sroa.6.0..sroa_idx, align 1
  %97 = add i64 %84, %value_phi141712
  %98 = shl i64 %97, 3
  %99 = getelementptr i8, ptr %2, i64 %98
  %pointerref144.sroa.0.0.copyload = load float, ptr %99, align 1
  %pointerref144.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %99, i64 4
  %pointerref144.sroa.5.0.copyload = load float, ptr %pointerref144.sroa.5.0..sroa_idx, align 1
  %pointerref146.sroa.0.0.copyload = load float, ptr %76, align 1
  %pointerref146.sroa.5.0.copyload = load float, ptr %pointerref139.sroa.1.0..sroa_idx, align 1
  %100 = fneg float %pointerref144.sroa.5.0.copyload
  %101 = getelementptr [2 x float], ptr %96, i64 -1
  %pointerref143.sroa.0.0.copyload = load float, ptr %101, align 1
  %102 = call float @llvm.fma.f32(float %pointerref144.sroa.0.0.copyload, float %pointerref146.sroa.0.0.copyload, float %pointerref143.sroa.0.0.copyload)
  %103 = call float @llvm.fma.f32(float %100, float %pointerref146.sroa.5.0.copyload, float %102)
  %104 = call float @llvm.fma.f32(float %pointerref144.sroa.0.0.copyload, float %pointerref146.sroa.5.0.copyload, float %pointerref143.sroa.6.0.copyload)
  %105 = call float @llvm.fma.f32(float %pointerref144.sroa.5.0.copyload, float %pointerref146.sroa.0.0.copyload, float %104)
  %pointerset_idx156 = shl i64 %value_phi141712, 3
  %106 = getelementptr i8, ptr %9, i64 %pointerset_idx156
  %pointerset_ptr158 = getelementptr i8, ptr %106, i64 -8
  store float %103, ptr %pointerset_ptr158, align 1
  %"new::Complex155.sroa.2.0.pointerset_ptr158.sroa_idx" = getelementptr i8, ptr %106, i64 -4
  store float %105, ptr %"new::Complex155.sroa.2.0.pointerset_ptr158.sroa_idx", align 1
  %107 = add i64 %value_phi141712, 1
  %.not658 = icmp sgt i64 %107, %"m::Int64"
  br i1 %.not658, label %L1258, label %L1252

L1258:                                            ; preds = %L1252, %L759.preheader
  %108 = add i64 %value_phi135714, 1
  %.not656 = icmp sgt i64 %108, %"n::Int64"
  br i1 %.not656, label %L1261.preheader, label %L703

L1298.preheader:                                  ; preds = %L1266, %L1261.preheader
  %value_phi270.lcssa = phi i64 [ 1, %L1261.preheader ], [ %117, %L1266 ]
  %109 = add i64 %value_phi270.lcssa, 15
  %.not660718 = icmp sgt i64 %109, %"m::Int64"
  br i1 %.not660718, label %L1334, label %L1303.lr.ph

L1303.lr.ph:                                      ; preds = %L1298.preheader
  %invariant.gep732 = getelementptr i8, ptr %9, i64 -8
  %110 = load <2 x float>, ptr %"\CE\B1::Complex", align 4
  %res.i570 = shufflevector <2 x float> %110, <2 x float> poison, <16 x i32> zeroinitializer
  %res.i571 = shufflevector <2 x float> %110, <2 x float> poison, <16 x i32> <i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1>
  %111 = fneg <16 x float> %res.i571
  br label %L1303

L1266:                                            ; preds = %L1266, %L1266.lr.ph
  %value_phi270716 = phi i64 [ 1, %L1266.lr.ph ], [ %117, %L1266 ]
  %112 = shl i64 %value_phi270716, 3
  %gep731 = getelementptr i8, ptr %invariant.gep730, i64 %112
  %res.i561 = load <32 x float>, ptr %gep731, align 4
  %res.i562 = shufflevector <32 x float> %res.i561, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i563 = shufflevector <32 x float> %res.i561, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %113 = fmul <16 x float> %res.i563, %74
  %114 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i564, <16 x float> %res.i562, <16 x float> %113)
  %115 = fmul <16 x float> %res.i562, %res.i565
  %116 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i564, <16 x float> %res.i563, <16 x float> %115)
  %res.i566 = shufflevector <16 x float> %114, <16 x float> %116, <32 x i32> <i32 0, i32 16, i32 1, i32 17, i32 2, i32 18, i32 3, i32 19, i32 4, i32 20, i32 5, i32 21, i32 6, i32 22, i32 7, i32 23, i32 8, i32 24, i32 9, i32 25, i32 10, i32 26, i32 11, i32 27, i32 12, i32 28, i32 13, i32 29, i32 14, i32 30, i32 15, i32 31>
  store <32 x float> %res.i566, ptr %gep731, align 4
  %117 = add i64 %value_phi270716, 16
  %118 = add i64 %value_phi270716, 31
  %.not659 = icmp sgt i64 %118, %"m::Int64"
  br i1 %.not659, label %L1298.preheader, label %L1266

L1303:                                            ; preds = %L1303, %L1303.lr.ph
  %value_phi271719 = phi i64 [ %value_phi270.lcssa, %L1303.lr.ph ], [ %124, %L1303 ]
  %119 = shl i64 %value_phi271719, 3
  %gep733 = getelementptr i8, ptr %invariant.gep732, i64 %119
  %res.i567 = load <32 x float>, ptr %gep733, align 4
  %res.i568 = shufflevector <32 x float> %res.i567, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i569 = shufflevector <32 x float> %res.i567, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %120 = fmul <16 x float> %res.i569, %111
  %121 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i570, <16 x float> %res.i568, <16 x float> %120)
  %122 = fmul <16 x float> %res.i568, %res.i571
  %123 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i570, <16 x float> %res.i569, <16 x float> %122)
  %res.i572 = shufflevector <16 x float> %121, <16 x float> %123, <32 x i32> <i32 0, i32 16, i32 1, i32 17, i32 2, i32 18, i32 3, i32 19, i32 4, i32 20, i32 5, i32 21, i32 6, i32 22, i32 7, i32 23, i32 8, i32 24, i32 9, i32 25, i32 10, i32 26, i32 11, i32 27, i32 12, i32 28, i32 13, i32 29, i32 14, i32 30, i32 15, i32 31>
  store <32 x float> %res.i572, ptr %gep733, align 4
  %124 = add i64 %value_phi271719, 16
  %125 = add i64 %value_phi271719, 31
  %.not660 = icmp sgt i64 %125, %"m::Int64"
  br i1 %.not660, label %L1334, label %L1303

L1334:                                            ; preds = %L1303, %L1298.preheader
  %value_phi271.lcssa = phi i64 [ %value_phi270.lcssa, %L1298.preheader ], [ %124, %L1303 ]
  %126 = sub i64 %17, %value_phi271.lcssa
  %127 = icmp slt i64 %126, 8
  br i1 %127, label %L1368, label %L1338

L1338:                                            ; preds = %L1334
  %128 = shl i64 %value_phi271.lcssa, 3
  %129 = getelementptr i8, ptr %9, i64 %128
  %130 = getelementptr i8, ptr %129, i64 -8
  %res.i573 = load <16 x float>, ptr %130, align 4
  %res.i574 = shufflevector <16 x float> %res.i573, <16 x float> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i575 = shufflevector <16 x float> %res.i573, <16 x float> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %131 = load <2 x float>, ptr %"\CE\B1::Complex", align 4
  %res.i576 = shufflevector <2 x float> %131, <2 x float> poison, <8 x i32> zeroinitializer
  %res.i577 = shufflevector <2 x float> %131, <2 x float> poison, <8 x i32> <i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1>
  %132 = fneg <8 x float> %res.i577
  %133 = fmul <8 x float> %res.i575, %132
  %134 = call <8 x float> @llvm.fma.v8f32(<8 x float> %res.i576, <8 x float> %res.i574, <8 x float> %133)
  %135 = fmul <8 x float> %res.i574, %res.i577
  %136 = call <8 x float> @llvm.fma.v8f32(<8 x float> %res.i576, <8 x float> %res.i575, <8 x float> %135)
  %res.i578 = shufflevector <8 x float> %134, <8 x float> %136, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  store <16 x float> %res.i578, ptr %130, align 4
  %137 = add i64 %value_phi271.lcssa, 8
  %138 = sub i64 %"m::Int64", %value_phi271.lcssa
  %.pre743 = add i64 %138, -7
  br label %L1368

L1368:                                            ; preds = %L1338, %L1334
  %.pre-phi744 = phi i64 [ %126, %L1334 ], [ %.pre743, %L1338 ]
  %value_phi276 = phi i64 [ %value_phi271.lcssa, %L1334 ], [ %137, %L1338 ]
  %139 = icmp slt i64 %.pre-phi744, 4
  br i1 %139, label %L1403, label %L1373

L1373:                                            ; preds = %L1368
  %140 = shl i64 %value_phi276, 3
  %141 = getelementptr i8, ptr %9, i64 %140
  %142 = getelementptr i8, ptr %141, i64 -8
  %res.i579 = load <8 x float>, ptr %142, align 4
  %res.i580 = shufflevector <8 x float> %res.i579, <8 x float> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i581 = shufflevector <8 x float> %res.i579, <8 x float> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %143 = load <2 x float>, ptr %"\CE\B1::Complex", align 4
  %res.i582 = shufflevector <2 x float> %143, <2 x float> poison, <4 x i32> zeroinitializer
  %res.i583 = shufflevector <2 x float> %143, <2 x float> poison, <4 x i32> <i32 1, i32 1, i32 1, i32 1>
  %144 = fneg <4 x float> %res.i583
  %145 = fmul <4 x float> %res.i581, %144
  %146 = call <4 x float> @llvm.fma.v4f32(<4 x float> %res.i582, <4 x float> %res.i580, <4 x float> %145)
  %147 = fmul <4 x float> %res.i580, %res.i583
  %148 = call <4 x float> @llvm.fma.v4f32(<4 x float> %res.i582, <4 x float> %res.i581, <4 x float> %147)
  %res.i584 = shufflevector <4 x float> %146, <4 x float> %148, <8 x i32> <i32 0, i32 4, i32 1, i32 5, i32 2, i32 6, i32 3, i32 7>
  store <8 x float> %res.i584, ptr %142, align 4
  %149 = add i64 %value_phi276, 4
  %150 = sub i64 %"m::Int64", %value_phi276
  %.pre746 = add i64 %150, -3
  br label %L1403

L1403:                                            ; preds = %L1373, %L1368
  %.pre-phi747 = phi i64 [ %.pre-phi744, %L1368 ], [ %.pre746, %L1373 ]
  %value_phi279 = phi i64 [ %value_phi276, %L1368 ], [ %149, %L1373 ]
  %151 = icmp slt i64 %.pre-phi747, 2
  br i1 %151, label %L1438, label %L1408

L1408:                                            ; preds = %L1403
  %152 = shl i64 %value_phi279, 3
  %153 = getelementptr i8, ptr %9, i64 %152
  %154 = getelementptr i8, ptr %153, i64 -8
  %res.i585 = load <4 x float>, ptr %154, align 4
  %res.i586 = shufflevector <4 x float> %res.i585, <4 x float> poison, <2 x i32> <i32 0, i32 2>
  %res.i587 = shufflevector <4 x float> %res.i585, <4 x float> poison, <2 x i32> <i32 1, i32 3>
  %155 = load <2 x float>, ptr %"\CE\B1::Complex", align 4
  %res.i588 = shufflevector <2 x float> %155, <2 x float> poison, <2 x i32> zeroinitializer
  %res.i589 = shufflevector <2 x float> %155, <2 x float> poison, <2 x i32> <i32 1, i32 1>
  %156 = fneg <2 x float> %res.i589
  %157 = fmul <2 x float> %res.i587, %156
  %158 = call <2 x float> @llvm.fma.v2f32(<2 x float> %res.i588, <2 x float> %res.i586, <2 x float> %157)
  %159 = fmul <2 x float> %res.i586, %res.i589
  %160 = call <2 x float> @llvm.fma.v2f32(<2 x float> %res.i588, <2 x float> %res.i587, <2 x float> %159)
  %res.i590 = shufflevector <2 x float> %158, <2 x float> %160, <4 x i32> <i32 0, i32 2, i32 1, i32 3>
  store <4 x float> %res.i590, ptr %154, align 4
  %161 = add i64 %value_phi279, 2
  br label %L1438

L1438:                                            ; preds = %L1408, %L1403
  %value_phi282 = phi i64 [ %161, %L1408 ], [ %value_phi279, %L1403 ]
  %162 = sub i64 %"m::Int64", %value_phi282
  %163 = icmp ugt i64 %162, 9223372036854775806
  br i1 %163, label %L2540, label %L1927

L1927:                                            ; preds = %L1438
  %164 = getelementptr [2 x float], ptr %9, i64 %value_phi282
  %165 = getelementptr [2 x float], ptr %164, i64 -1
  %"\CE\B1::Complex.im_ptr287" = getelementptr inbounds i8, ptr %"\CE\B1::Complex", i64 4
  %"\CE\B1::Complex.im_ptr287.unbox" = load float, ptr %"\CE\B1::Complex.im_ptr287", align 4
  %166 = fneg float %"\CE\B1::Complex.im_ptr287.unbox"
  %167 = load <2 x float>, ptr %"\CE\B1::Complex", align 4
  %pointerset_idx298 = shl i64 %value_phi282, 3
  %168 = getelementptr i8, ptr %9, i64 %pointerset_idx298
  %pointerset_ptr300 = getelementptr i8, ptr %168, i64 -8
  %169 = load <2 x float>, ptr %165, align 1
  %170 = insertelement <2 x float> poison, float %"\CE\B1::Complex.im_ptr287.unbox", i64 0
  %171 = insertelement <2 x float> %170, float %166, i64 1
  %172 = fmul <2 x float> %169, %171
  %173 = shufflevector <2 x float> %172, <2 x float> poison, <2 x i32> <i32 1, i32 0>
  %174 = shufflevector <2 x float> %167, <2 x float> poison, <2 x i32> zeroinitializer
  %175 = call <2 x float> @llvm.fma.v2f32(<2 x float> %174, <2 x float> %169, <2 x float> %173)
  store <2 x float> %175, ptr %pointerset_ptr300, align 1
  br label %L2540

L1942:                                            ; preds = %L23, %L11
  %176 = load ptr, ptr %"x::Array", align 8
  %177 = load ptr, ptr %"y::Array", align 8
  %.not661721 = icmp slt i64 %"m::Int64", 16
  br i1 %.not661721, label %L2070, label %L1958.lr.ph

L1958.lr.ph:                                      ; preds = %L1942
  %".n::Int64" = call i64 @llvm.smax.i64(i64 %"n::Int64", i64 0)
  %178 = icmp slt i64 %"n::Int64", 1
  %"\CE\B2::Complex.unbox427" = load float, ptr %"\CE\B2::Complex", align 4
  %179 = fcmp une float %"\CE\B2::Complex.unbox427", 0.000000e+00
  %"\CE\B2::Complex.im_ptr428" = getelementptr inbounds i8, ptr %"\CE\B2::Complex", i64 4
  %"\CE\B2::Complex.im_ptr428.unbox" = load float, ptr %"\CE\B2::Complex.im_ptr428", align 4
  %180 = fcmp une float %"\CE\B2::Complex.im_ptr428.unbox", 0.000000e+00
  %.not665 = or i1 %179, %180
  %invariant.gep734 = getelementptr i8, ptr %177, i64 -8
  %181 = insertelement <16 x float> poison, float %"\CE\B2::Complex.unbox427", i64 0
  %res.i602 = shufflevector <16 x float> %181, <16 x float> poison, <16 x i32> zeroinitializer
  %182 = insertelement <16 x float> poison, float %"\CE\B2::Complex.im_ptr428.unbox", i64 0
  %res.i603 = shufflevector <16 x float> %182, <16 x float> poison, <16 x i32> zeroinitializer
  %183 = fneg <16 x float> %res.i603
  %184 = load <2 x float>, ptr %"\CE\B1::Complex", align 4
  %res.i596 = shufflevector <2 x float> %184, <2 x float> poison, <16 x i32> zeroinitializer
  %res.i597 = shufflevector <2 x float> %184, <2 x float> poison, <16 x i32> <i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1>
  %185 = fneg <16 x float> %res.i597
  br label %L1958

L1958:                                            ; preds = %L2046, %L1958.lr.ph
  %value_phi409722 = phi i64 [ 1, %L1958.lr.ph ], [ %211, %L2046 ]
  br i1 %178, label %L2014, label %L1976.preheader

L1976.preheader:                                  ; preds = %L1958
  %186 = add i64 %value_phi409722, 2305843009213693951
  br label %L1976

L1976:                                            ; preds = %L1976, %L1976.preheader
  %value_phi414 = phi i64 [ %201, %L1976 ], [ 1, %L1976.preheader ]
  %value_phi416 = phi <16 x float> [ %200, %L1976 ], [ zeroinitializer, %L1976.preheader ]
  %value_phi417 = phi <16 x float> [ %198, %L1976 ], [ zeroinitializer, %L1976.preheader ]
  %187 = getelementptr [2 x float], ptr %176, i64 %value_phi414
  %188 = getelementptr [2 x float], ptr %187, i64 -1
  %pointerref419.sroa.0.0.copyload = load float, ptr %188, align 1
  %pointerref419.sroa.2.0..sroa_idx = getelementptr [2 x float], ptr %187, i64 -1, i64 1
  %pointerref419.sroa.2.0.copyload = load float, ptr %pointerref419.sroa.2.0..sroa_idx, align 1
  %189 = insertelement <16 x float> poison, float %pointerref419.sroa.0.0.copyload, i64 0
  %res.i591 = shufflevector <16 x float> %189, <16 x float> poison, <16 x i32> zeroinitializer
  %190 = insertelement <16 x float> poison, float %pointerref419.sroa.2.0.copyload, i64 0
  %res.i592 = shufflevector <16 x float> %190, <16 x float> poison, <16 x i32> zeroinitializer
  %191 = add nuw i64 %value_phi414, 2305843009213693951
  %192 = mul i64 %191, %"A::Array.size.sroa.0.0.copyload"
  %193 = add i64 %186, %192
  %194 = shl i64 %193, 3
  %195 = getelementptr i8, ptr %2, i64 %194
  %res.i593 = load <32 x float>, ptr %195, align 4
  %res.i594 = shufflevector <32 x float> %res.i593, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i595 = shufflevector <32 x float> %res.i593, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %196 = fneg <16 x float> %res.i595
  %197 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i594, <16 x float> %res.i591, <16 x float> %value_phi417)
  %198 = call <16 x float> @llvm.fma.v16f32(<16 x float> %196, <16 x float> %res.i592, <16 x float> %197)
  %199 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i594, <16 x float> %res.i592, <16 x float> %value_phi416)
  %200 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i595, <16 x float> %res.i591, <16 x float> %199)
  %.not662.not = icmp eq i64 %value_phi414, %".n::Int64"
  %201 = add nuw i64 %value_phi414, 1
  br i1 %.not662.not, label %L2014, label %L1976

L2014:                                            ; preds = %L1976, %L1958
  %value_phi423 = phi <16 x float> [ zeroinitializer, %L1958 ], [ %200, %L1976 ]
  %value_phi425 = phi <16 x float> [ zeroinitializer, %L1958 ], [ %198, %L1976 ]
  %202 = shl i64 %value_phi409722, 3
  br i1 %.not665, label %L2027, label %L2046

L2027:                                            ; preds = %L2014
  %gep735 = getelementptr i8, ptr %invariant.gep734, i64 %202
  %res.i599 = load <32 x float>, ptr %gep735, align 4
  %res.i600 = shufflevector <32 x float> %res.i599, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i601 = shufflevector <32 x float> %res.i599, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %203 = fmul <16 x float> %res.i600, %res.i602
  %204 = call <16 x float> @llvm.fma.v16f32(<16 x float> %183, <16 x float> %res.i601, <16 x float> %203)
  %205 = fmul <16 x float> %res.i601, %res.i602
  %206 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i603, <16 x float> %res.i600, <16 x float> %205)
  br label %L2046

L2046:                                            ; preds = %L2027, %L2014
  %value_phi429 = phi <16 x float> [ %204, %L2027 ], [ <float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00>, %L2014 ]
  %value_phi430 = phi <16 x float> [ %206, %L2027 ], [ <float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00>, %L2014 ]
  %207 = call <16 x float> @llvm.fma.v16f32(<16 x float> %185, <16 x float> %value_phi423, <16 x float> %value_phi429)
  %208 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i596, <16 x float> %value_phi425, <16 x float> %207)
  %209 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i597, <16 x float> %value_phi425, <16 x float> %value_phi430)
  %210 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i596, <16 x float> %value_phi423, <16 x float> %209)
  %res.i598 = shufflevector <16 x float> %208, <16 x float> %210, <32 x i32> <i32 0, i32 16, i32 1, i32 17, i32 2, i32 18, i32 3, i32 19, i32 4, i32 20, i32 5, i32 21, i32 6, i32 22, i32 7, i32 23, i32 8, i32 24, i32 9, i32 25, i32 10, i32 26, i32 11, i32 27, i32 12, i32 28, i32 13, i32 29, i32 14, i32 30, i32 15, i32 31>
  %gep737 = getelementptr i8, ptr %invariant.gep734, i64 %202
  store <32 x float> %res.i598, ptr %gep737, align 4
  %211 = add i64 %value_phi409722, 16
  %212 = add i64 %value_phi409722, 31
  %.not661 = icmp sgt i64 %212, %"m::Int64"
  br i1 %.not661, label %L2070, label %L1958

L2070:                                            ; preds = %L2046, %L1942
  %value_phi409.lcssa = phi i64 [ 1, %L1942 ], [ %211, %L2046 ]
  %213 = add i64 %value_phi409.lcssa, 7
  %.not666 = icmp sgt i64 %213, %"m::Int64"
  br i1 %.not666, label %L2185, label %L2074

L2074:                                            ; preds = %L2070
  %".n::Int64540" = call i64 @llvm.smax.i64(i64 %"n::Int64", i64 0)
  %214 = icmp slt i64 %"n::Int64", 1
  br i1 %214, label %L2130, label %L2092.preheader

L2092.preheader:                                  ; preds = %L2074
  %215 = add i64 %value_phi409.lcssa, 2305843009213693951
  br label %L2092

L2092:                                            ; preds = %L2092, %L2092.preheader
  %value_phi439 = phi i64 [ %230, %L2092 ], [ 1, %L2092.preheader ]
  %value_phi441 = phi <8 x float> [ %229, %L2092 ], [ zeroinitializer, %L2092.preheader ]
  %value_phi442 = phi <8 x float> [ %227, %L2092 ], [ zeroinitializer, %L2092.preheader ]
  %216 = getelementptr [2 x float], ptr %176, i64 %value_phi439
  %217 = getelementptr [2 x float], ptr %216, i64 -1
  %pointerref444.sroa.0.0.copyload = load float, ptr %217, align 1
  %pointerref444.sroa.2.0..sroa_idx = getelementptr [2 x float], ptr %216, i64 -1, i64 1
  %pointerref444.sroa.2.0.copyload = load float, ptr %pointerref444.sroa.2.0..sroa_idx, align 1
  %218 = insertelement <8 x float> poison, float %pointerref444.sroa.0.0.copyload, i64 0
  %res.i604 = shufflevector <8 x float> %218, <8 x float> poison, <8 x i32> zeroinitializer
  %219 = insertelement <8 x float> poison, float %pointerref444.sroa.2.0.copyload, i64 0
  %res.i605 = shufflevector <8 x float> %219, <8 x float> poison, <8 x i32> zeroinitializer
  %220 = add nuw i64 %value_phi439, 2305843009213693951
  %221 = mul i64 %220, %"A::Array.size.sroa.0.0.copyload"
  %222 = add i64 %215, %221
  %223 = shl i64 %222, 3
  %224 = getelementptr i8, ptr %2, i64 %223
  %res.i606 = load <16 x float>, ptr %224, align 4
  %res.i607 = shufflevector <16 x float> %res.i606, <16 x float> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i608 = shufflevector <16 x float> %res.i606, <16 x float> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %225 = fneg <8 x float> %res.i608
  %226 = call <8 x float> @llvm.fma.v8f32(<8 x float> %res.i607, <8 x float> %res.i604, <8 x float> %value_phi442)
  %227 = call <8 x float> @llvm.fma.v8f32(<8 x float> %225, <8 x float> %res.i605, <8 x float> %226)
  %228 = call <8 x float> @llvm.fma.v8f32(<8 x float> %res.i607, <8 x float> %res.i605, <8 x float> %value_phi441)
  %229 = call <8 x float> @llvm.fma.v8f32(<8 x float> %res.i608, <8 x float> %res.i604, <8 x float> %228)
  %.not667.not = icmp eq i64 %value_phi439, %".n::Int64540"
  %230 = add nuw i64 %value_phi439, 1
  br i1 %.not667.not, label %L2130, label %L2092

L2130:                                            ; preds = %L2092, %L2074
  %value_phi448 = phi <8 x float> [ zeroinitializer, %L2074 ], [ %229, %L2092 ]
  %value_phi450 = phi <8 x float> [ zeroinitializer, %L2074 ], [ %227, %L2092 ]
  %"\CE\B2::Complex.unbox452" = load float, ptr %"\CE\B2::Complex", align 4
  %231 = fcmp une float %"\CE\B2::Complex.unbox452", 0.000000e+00
  %"\CE\B2::Complex.im_ptr453" = getelementptr inbounds i8, ptr %"\CE\B2::Complex", i64 4
  %"\CE\B2::Complex.im_ptr453.unbox" = load float, ptr %"\CE\B2::Complex.im_ptr453", align 4
  %232 = fcmp une float %"\CE\B2::Complex.im_ptr453.unbox", 0.000000e+00
  %.not670 = or i1 %231, %232
  %233 = shl i64 %value_phi409.lcssa, 3
  br i1 %.not670, label %L2143, label %L2162

L2143:                                            ; preds = %L2130
  %234 = getelementptr i8, ptr %177, i64 %233
  %235 = getelementptr i8, ptr %234, i64 -8
  %res.i645 = load <16 x float>, ptr %235, align 4
  %res.i646 = shufflevector <16 x float> %res.i645, <16 x float> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i647 = shufflevector <16 x float> %res.i645, <16 x float> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %236 = insertelement <8 x float> poison, float %"\CE\B2::Complex.unbox452", i64 0
  %res.i648 = shufflevector <8 x float> %236, <8 x float> poison, <8 x i32> zeroinitializer
  %237 = insertelement <8 x float> poison, float %"\CE\B2::Complex.im_ptr453.unbox", i64 0
  %res.i649 = shufflevector <8 x float> %237, <8 x float> poison, <8 x i32> zeroinitializer
  %238 = fneg <8 x float> %res.i649
  %239 = fmul <8 x float> %res.i646, %res.i648
  %240 = call <8 x float> @llvm.fma.v8f32(<8 x float> %238, <8 x float> %res.i647, <8 x float> %239)
  %241 = fmul <8 x float> %res.i647, %res.i648
  %242 = call <8 x float> @llvm.fma.v8f32(<8 x float> %res.i649, <8 x float> %res.i646, <8 x float> %241)
  br label %L2162

L2162:                                            ; preds = %L2143, %L2130
  %value_phi454 = phi <8 x float> [ %240, %L2143 ], [ <float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00>, %L2130 ]
  %value_phi455 = phi <8 x float> [ %242, %L2143 ], [ <float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00>, %L2130 ]
  %243 = load <2 x float>, ptr %"\CE\B1::Complex", align 4
  %res.i609 = shufflevector <2 x float> %243, <2 x float> poison, <8 x i32> zeroinitializer
  %res.i610 = shufflevector <2 x float> %243, <2 x float> poison, <8 x i32> <i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1>
  %244 = fneg <8 x float> %res.i610
  %245 = call <8 x float> @llvm.fma.v8f32(<8 x float> %244, <8 x float> %value_phi448, <8 x float> %value_phi454)
  %246 = call <8 x float> @llvm.fma.v8f32(<8 x float> %res.i609, <8 x float> %value_phi450, <8 x float> %245)
  %247 = call <8 x float> @llvm.fma.v8f32(<8 x float> %res.i610, <8 x float> %value_phi450, <8 x float> %value_phi455)
  %248 = call <8 x float> @llvm.fma.v8f32(<8 x float> %res.i609, <8 x float> %value_phi448, <8 x float> %247)
  %res.i611 = shufflevector <8 x float> %246, <8 x float> %248, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  %249 = getelementptr i8, ptr %177, i64 %233
  %250 = getelementptr i8, ptr %249, i64 -8
  store <16 x float> %res.i611, ptr %250, align 4
  %251 = add i64 %value_phi409.lcssa, 8
  br label %L2185

L2185:                                            ; preds = %L2162, %L2070
  %value_phi458 = phi i64 [ %251, %L2162 ], [ %value_phi409.lcssa, %L2070 ]
  %252 = add i64 %value_phi458, 3
  %.not671 = icmp sgt i64 %252, %"m::Int64"
  br i1 %.not671, label %L2301, label %L2190

L2190:                                            ; preds = %L2185
  %".n::Int64541" = call i64 @llvm.smax.i64(i64 %"n::Int64", i64 0)
  %253 = icmp slt i64 %"n::Int64", 1
  br i1 %253, label %L2246, label %L2208.preheader

L2208.preheader:                                  ; preds = %L2190
  %254 = add i64 %value_phi458, 2305843009213693951
  br label %L2208

L2208:                                            ; preds = %L2208, %L2208.preheader
  %value_phi463 = phi i64 [ %269, %L2208 ], [ 1, %L2208.preheader ]
  %value_phi465 = phi <4 x float> [ %268, %L2208 ], [ zeroinitializer, %L2208.preheader ]
  %value_phi466 = phi <4 x float> [ %266, %L2208 ], [ zeroinitializer, %L2208.preheader ]
  %255 = getelementptr [2 x float], ptr %176, i64 %value_phi463
  %256 = getelementptr [2 x float], ptr %255, i64 -1
  %pointerref468.sroa.0.0.copyload = load float, ptr %256, align 1
  %pointerref468.sroa.2.0..sroa_idx = getelementptr [2 x float], ptr %255, i64 -1, i64 1
  %pointerref468.sroa.2.0.copyload = load float, ptr %pointerref468.sroa.2.0..sroa_idx, align 1
  %257 = insertelement <4 x float> poison, float %pointerref468.sroa.0.0.copyload, i64 0
  %res.i612 = shufflevector <4 x float> %257, <4 x float> poison, <4 x i32> zeroinitializer
  %258 = insertelement <4 x float> poison, float %pointerref468.sroa.2.0.copyload, i64 0
  %res.i613 = shufflevector <4 x float> %258, <4 x float> poison, <4 x i32> zeroinitializer
  %259 = add nuw i64 %value_phi463, 2305843009213693951
  %260 = mul i64 %259, %"A::Array.size.sroa.0.0.copyload"
  %261 = add i64 %254, %260
  %262 = shl i64 %261, 3
  %263 = getelementptr i8, ptr %2, i64 %262
  %res.i614 = load <8 x float>, ptr %263, align 4
  %res.i615 = shufflevector <8 x float> %res.i614, <8 x float> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i616 = shufflevector <8 x float> %res.i614, <8 x float> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %264 = fneg <4 x float> %res.i616
  %265 = call <4 x float> @llvm.fma.v4f32(<4 x float> %res.i615, <4 x float> %res.i612, <4 x float> %value_phi466)
  %266 = call <4 x float> @llvm.fma.v4f32(<4 x float> %264, <4 x float> %res.i613, <4 x float> %265)
  %267 = call <4 x float> @llvm.fma.v4f32(<4 x float> %res.i615, <4 x float> %res.i613, <4 x float> %value_phi465)
  %268 = call <4 x float> @llvm.fma.v4f32(<4 x float> %res.i616, <4 x float> %res.i612, <4 x float> %267)
  %.not672.not = icmp eq i64 %value_phi463, %".n::Int64541"
  %269 = add nuw i64 %value_phi463, 1
  br i1 %.not672.not, label %L2246, label %L2208

L2246:                                            ; preds = %L2208, %L2190
  %value_phi472 = phi <4 x float> [ zeroinitializer, %L2190 ], [ %268, %L2208 ]
  %value_phi474 = phi <4 x float> [ zeroinitializer, %L2190 ], [ %266, %L2208 ]
  %"\CE\B2::Complex.unbox476" = load float, ptr %"\CE\B2::Complex", align 4
  %270 = fcmp une float %"\CE\B2::Complex.unbox476", 0.000000e+00
  %"\CE\B2::Complex.im_ptr477" = getelementptr inbounds i8, ptr %"\CE\B2::Complex", i64 4
  %"\CE\B2::Complex.im_ptr477.unbox" = load float, ptr %"\CE\B2::Complex.im_ptr477", align 4
  %271 = fcmp une float %"\CE\B2::Complex.im_ptr477.unbox", 0.000000e+00
  %.not675 = or i1 %270, %271
  %272 = shl i64 %value_phi458, 3
  br i1 %.not675, label %L2259, label %L2278

L2259:                                            ; preds = %L2246
  %273 = getelementptr i8, ptr %177, i64 %272
  %274 = getelementptr i8, ptr %273, i64 -8
  %res.i640 = load <8 x float>, ptr %274, align 4
  %res.i641 = shufflevector <8 x float> %res.i640, <8 x float> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i642 = shufflevector <8 x float> %res.i640, <8 x float> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %275 = insertelement <4 x float> poison, float %"\CE\B2::Complex.unbox476", i64 0
  %res.i643 = shufflevector <4 x float> %275, <4 x float> poison, <4 x i32> zeroinitializer
  %276 = insertelement <4 x float> poison, float %"\CE\B2::Complex.im_ptr477.unbox", i64 0
  %res.i644 = shufflevector <4 x float> %276, <4 x float> poison, <4 x i32> zeroinitializer
  %277 = fneg <4 x float> %res.i644
  %278 = fmul <4 x float> %res.i641, %res.i643
  %279 = call <4 x float> @llvm.fma.v4f32(<4 x float> %277, <4 x float> %res.i642, <4 x float> %278)
  %280 = fmul <4 x float> %res.i642, %res.i643
  %281 = call <4 x float> @llvm.fma.v4f32(<4 x float> %res.i644, <4 x float> %res.i641, <4 x float> %280)
  br label %L2278

L2278:                                            ; preds = %L2259, %L2246
  %value_phi478 = phi <4 x float> [ %279, %L2259 ], [ <float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00>, %L2246 ]
  %value_phi479 = phi <4 x float> [ %281, %L2259 ], [ <float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00>, %L2246 ]
  %282 = load <2 x float>, ptr %"\CE\B1::Complex", align 4
  %res.i617 = shufflevector <2 x float> %282, <2 x float> poison, <4 x i32> zeroinitializer
  %res.i618 = shufflevector <2 x float> %282, <2 x float> poison, <4 x i32> <i32 1, i32 1, i32 1, i32 1>
  %283 = fneg <4 x float> %res.i618
  %284 = call <4 x float> @llvm.fma.v4f32(<4 x float> %283, <4 x float> %value_phi472, <4 x float> %value_phi478)
  %285 = call <4 x float> @llvm.fma.v4f32(<4 x float> %res.i617, <4 x float> %value_phi474, <4 x float> %284)
  %286 = call <4 x float> @llvm.fma.v4f32(<4 x float> %res.i618, <4 x float> %value_phi474, <4 x float> %value_phi479)
  %287 = call <4 x float> @llvm.fma.v4f32(<4 x float> %res.i617, <4 x float> %value_phi472, <4 x float> %286)
  %res.i619 = shufflevector <4 x float> %285, <4 x float> %287, <8 x i32> <i32 0, i32 4, i32 1, i32 5, i32 2, i32 6, i32 3, i32 7>
  %288 = getelementptr i8, ptr %177, i64 %272
  %289 = getelementptr i8, ptr %288, i64 -8
  store <8 x float> %res.i619, ptr %289, align 4
  %290 = add i64 %value_phi458, 4
  br label %L2301

L2301:                                            ; preds = %L2278, %L2185
  %value_phi482 = phi i64 [ %290, %L2278 ], [ %value_phi458, %L2185 ]
  %291 = add i64 %value_phi482, 1
  %.not676 = icmp sgt i64 %291, %"m::Int64"
  br i1 %.not676, label %L2417, label %L2306

L2306:                                            ; preds = %L2301
  %".n::Int64542" = call i64 @llvm.smax.i64(i64 %"n::Int64", i64 0)
  %292 = icmp slt i64 %"n::Int64", 1
  br i1 %292, label %L2362, label %L2324.preheader

L2324.preheader:                                  ; preds = %L2306
  %293 = add i64 %value_phi482, 2305843009213693951
  br label %L2324

L2324:                                            ; preds = %L2324, %L2324.preheader
  %value_phi487 = phi i64 [ %308, %L2324 ], [ 1, %L2324.preheader ]
  %value_phi489 = phi <2 x float> [ %307, %L2324 ], [ zeroinitializer, %L2324.preheader ]
  %value_phi490 = phi <2 x float> [ %305, %L2324 ], [ zeroinitializer, %L2324.preheader ]
  %294 = getelementptr [2 x float], ptr %176, i64 %value_phi487
  %295 = getelementptr [2 x float], ptr %294, i64 -1
  %pointerref492.sroa.0.0.copyload = load float, ptr %295, align 1
  %pointerref492.sroa.2.0..sroa_idx = getelementptr [2 x float], ptr %294, i64 -1, i64 1
  %pointerref492.sroa.2.0.copyload = load float, ptr %pointerref492.sroa.2.0..sroa_idx, align 1
  %296 = insertelement <2 x float> poison, float %pointerref492.sroa.0.0.copyload, i64 0
  %res.i620 = shufflevector <2 x float> %296, <2 x float> poison, <2 x i32> zeroinitializer
  %297 = insertelement <2 x float> poison, float %pointerref492.sroa.2.0.copyload, i64 0
  %res.i621 = shufflevector <2 x float> %297, <2 x float> poison, <2 x i32> zeroinitializer
  %298 = add nuw i64 %value_phi487, 2305843009213693951
  %299 = mul i64 %298, %"A::Array.size.sroa.0.0.copyload"
  %300 = add i64 %293, %299
  %301 = shl i64 %300, 3
  %302 = getelementptr i8, ptr %2, i64 %301
  %res.i622 = load <4 x float>, ptr %302, align 4
  %res.i623 = shufflevector <4 x float> %res.i622, <4 x float> poison, <2 x i32> <i32 0, i32 2>
  %res.i624 = shufflevector <4 x float> %res.i622, <4 x float> poison, <2 x i32> <i32 1, i32 3>
  %303 = fneg <2 x float> %res.i624
  %304 = call <2 x float> @llvm.fma.v2f32(<2 x float> %res.i623, <2 x float> %res.i620, <2 x float> %value_phi490)
  %305 = call <2 x float> @llvm.fma.v2f32(<2 x float> %303, <2 x float> %res.i621, <2 x float> %304)
  %306 = call <2 x float> @llvm.fma.v2f32(<2 x float> %res.i623, <2 x float> %res.i621, <2 x float> %value_phi489)
  %307 = call <2 x float> @llvm.fma.v2f32(<2 x float> %res.i624, <2 x float> %res.i620, <2 x float> %306)
  %.not677.not = icmp eq i64 %value_phi487, %".n::Int64542"
  %308 = add nuw i64 %value_phi487, 1
  br i1 %.not677.not, label %L2362, label %L2324

L2362:                                            ; preds = %L2324, %L2306
  %value_phi496 = phi <2 x float> [ zeroinitializer, %L2306 ], [ %307, %L2324 ]
  %value_phi498 = phi <2 x float> [ zeroinitializer, %L2306 ], [ %305, %L2324 ]
  %"\CE\B2::Complex.unbox500" = load float, ptr %"\CE\B2::Complex", align 4
  %309 = fcmp une float %"\CE\B2::Complex.unbox500", 0.000000e+00
  %"\CE\B2::Complex.im_ptr501" = getelementptr inbounds i8, ptr %"\CE\B2::Complex", i64 4
  %"\CE\B2::Complex.im_ptr501.unbox" = load float, ptr %"\CE\B2::Complex.im_ptr501", align 4
  %310 = fcmp une float %"\CE\B2::Complex.im_ptr501.unbox", 0.000000e+00
  %.not680 = or i1 %309, %310
  %311 = shl i64 %value_phi482, 3
  br i1 %.not680, label %L2375, label %L2394

L2375:                                            ; preds = %L2362
  %312 = getelementptr i8, ptr %177, i64 %311
  %313 = getelementptr i8, ptr %312, i64 -8
  %res.i635 = load <4 x float>, ptr %313, align 4
  %res.i636 = shufflevector <4 x float> %res.i635, <4 x float> poison, <2 x i32> <i32 0, i32 2>
  %res.i637 = shufflevector <4 x float> %res.i635, <4 x float> poison, <2 x i32> <i32 1, i32 3>
  %314 = insertelement <2 x float> poison, float %"\CE\B2::Complex.unbox500", i64 0
  %res.i638 = shufflevector <2 x float> %314, <2 x float> poison, <2 x i32> zeroinitializer
  %315 = insertelement <2 x float> poison, float %"\CE\B2::Complex.im_ptr501.unbox", i64 0
  %res.i639 = shufflevector <2 x float> %315, <2 x float> poison, <2 x i32> zeroinitializer
  %316 = fneg <2 x float> %res.i639
  %317 = fmul <2 x float> %res.i636, %res.i638
  %318 = call <2 x float> @llvm.fma.v2f32(<2 x float> %316, <2 x float> %res.i637, <2 x float> %317)
  %319 = fmul <2 x float> %res.i637, %res.i638
  %320 = call <2 x float> @llvm.fma.v2f32(<2 x float> %res.i639, <2 x float> %res.i636, <2 x float> %319)
  br label %L2394

L2394:                                            ; preds = %L2375, %L2362
  %value_phi502 = phi <2 x float> [ %318, %L2375 ], [ <float -0.000000e+00, float -0.000000e+00>, %L2362 ]
  %value_phi503 = phi <2 x float> [ %320, %L2375 ], [ <float -0.000000e+00, float -0.000000e+00>, %L2362 ]
  %321 = load <2 x float>, ptr %"\CE\B1::Complex", align 4
  %res.i625 = shufflevector <2 x float> %321, <2 x float> poison, <2 x i32> zeroinitializer
  %res.i626 = shufflevector <2 x float> %321, <2 x float> poison, <2 x i32> <i32 1, i32 1>
  %322 = fneg <2 x float> %res.i626
  %323 = call <2 x float> @llvm.fma.v2f32(<2 x float> %322, <2 x float> %value_phi496, <2 x float> %value_phi502)
  %324 = call <2 x float> @llvm.fma.v2f32(<2 x float> %res.i625, <2 x float> %value_phi498, <2 x float> %323)
  %325 = call <2 x float> @llvm.fma.v2f32(<2 x float> %res.i626, <2 x float> %value_phi498, <2 x float> %value_phi503)
  %326 = call <2 x float> @llvm.fma.v2f32(<2 x float> %res.i625, <2 x float> %value_phi496, <2 x float> %325)
  %res.i627 = shufflevector <2 x float> %324, <2 x float> %326, <4 x i32> <i32 0, i32 2, i32 1, i32 3>
  %327 = getelementptr i8, ptr %177, i64 %311
  %328 = getelementptr i8, ptr %327, i64 -8
  store <4 x float> %res.i627, ptr %328, align 4
  %329 = add i64 %value_phi482, 2
  br label %L2417

L2417:                                            ; preds = %L2394, %L2301
  %value_phi506 = phi i64 [ %329, %L2394 ], [ %value_phi482, %L2301 ]
  %.not681 = icmp sgt i64 %value_phi506, %"m::Int64"
  br i1 %.not681, label %L2540, label %L2422

L2422:                                            ; preds = %L2417
  %".n::Int64543" = call i64 @llvm.smax.i64(i64 %"n::Int64", i64 0)
  %330 = icmp slt i64 %"n::Int64", 1
  br i1 %330, label %L2478, label %L2440.preheader

L2440.preheader:                                  ; preds = %L2422
  %331 = add i64 %value_phi506, 2305843009213693951
  br label %L2440

L2440:                                            ; preds = %L2440, %L2440.preheader
  %value_phi511 = phi i64 [ %346, %L2440 ], [ 1, %L2440.preheader ]
  %value_phi513 = phi <1 x float> [ %345, %L2440 ], [ zeroinitializer, %L2440.preheader ]
  %value_phi514 = phi <1 x float> [ %343, %L2440 ], [ zeroinitializer, %L2440.preheader ]
  %332 = getelementptr [2 x float], ptr %176, i64 %value_phi511
  %333 = getelementptr [2 x float], ptr %332, i64 -1
  %pointerref516.sroa.0.0.copyload = load float, ptr %333, align 1
  %pointerref516.sroa.2.0..sroa_idx = getelementptr [2 x float], ptr %332, i64 -1, i64 1
  %pointerref516.sroa.2.0.copyload = load float, ptr %pointerref516.sroa.2.0..sroa_idx, align 1
  %334 = insertelement <1 x float> poison, float %pointerref516.sroa.0.0.copyload, i64 0
  %335 = insertelement <1 x float> poison, float %pointerref516.sroa.2.0.copyload, i64 0
  %336 = add nuw i64 %value_phi511, 2305843009213693951
  %337 = mul i64 %336, %"A::Array.size.sroa.0.0.copyload"
  %338 = add i64 %331, %337
  %339 = shl i64 %338, 3
  %340 = getelementptr i8, ptr %2, i64 %339
  %res.i628 = load <2 x float>, ptr %340, align 4
  %res.i629 = shufflevector <2 x float> %res.i628, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i630 = shufflevector <2 x float> %res.i628, <2 x float> poison, <1 x i32> <i32 1>
  %341 = fneg <1 x float> %res.i630
  %342 = call <1 x float> @llvm.fma.v1f32(<1 x float> %res.i629, <1 x float> %334, <1 x float> %value_phi514)
  %343 = call <1 x float> @llvm.fma.v1f32(<1 x float> %341, <1 x float> %335, <1 x float> %342)
  %344 = call <1 x float> @llvm.fma.v1f32(<1 x float> %res.i629, <1 x float> %335, <1 x float> %value_phi513)
  %345 = call <1 x float> @llvm.fma.v1f32(<1 x float> %res.i630, <1 x float> %334, <1 x float> %344)
  %.not682.not = icmp eq i64 %value_phi511, %".n::Int64543"
  %346 = add nuw i64 %value_phi511, 1
  br i1 %.not682.not, label %L2478, label %L2440

L2478:                                            ; preds = %L2440, %L2422
  %value_phi520 = phi <1 x float> [ zeroinitializer, %L2422 ], [ %345, %L2440 ]
  %value_phi522 = phi <1 x float> [ zeroinitializer, %L2422 ], [ %343, %L2440 ]
  %"\CE\B2::Complex.unbox524" = load float, ptr %"\CE\B2::Complex", align 4
  %347 = fcmp une float %"\CE\B2::Complex.unbox524", 0.000000e+00
  %"\CE\B2::Complex.im_ptr525" = getelementptr inbounds i8, ptr %"\CE\B2::Complex", i64 4
  %"\CE\B2::Complex.im_ptr525.unbox" = load float, ptr %"\CE\B2::Complex.im_ptr525", align 4
  %348 = fcmp une float %"\CE\B2::Complex.im_ptr525.unbox", 0.000000e+00
  %.not685 = or i1 %347, %348
  %349 = shl i64 %value_phi506, 3
  br i1 %.not685, label %L2491, label %L2510

L2491:                                            ; preds = %L2478
  %350 = getelementptr i8, ptr %177, i64 %349
  %351 = getelementptr i8, ptr %350, i64 -8
  %res.i632 = load <2 x float>, ptr %351, align 4
  %res.i633 = shufflevector <2 x float> %res.i632, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i634 = shufflevector <2 x float> %res.i632, <2 x float> poison, <1 x i32> <i32 1>
  %352 = insertelement <1 x float> poison, float %"\CE\B2::Complex.unbox524", i64 0
  %353 = insertelement <1 x float> poison, float %"\CE\B2::Complex.im_ptr525.unbox", i64 0
  %354 = fneg <1 x float> %353
  %355 = fmul <1 x float> %res.i633, %352
  %356 = call <1 x float> @llvm.fma.v1f32(<1 x float> %354, <1 x float> %res.i634, <1 x float> %355)
  %357 = fmul <1 x float> %res.i634, %352
  %358 = call <1 x float> @llvm.fma.v1f32(<1 x float> %353, <1 x float> %res.i633, <1 x float> %357)
  br label %L2510

L2510:                                            ; preds = %L2491, %L2478
  %value_phi526 = phi <1 x float> [ %356, %L2491 ], [ <float -0.000000e+00>, %L2478 ]
  %value_phi527 = phi <1 x float> [ %358, %L2491 ], [ <float -0.000000e+00>, %L2478 ]
  %359 = load <2 x float>, ptr %"\CE\B1::Complex", align 4
  %360 = shufflevector <2 x float> %359, <2 x float> poison, <1 x i32> zeroinitializer
  %361 = shufflevector <2 x float> %359, <2 x float> poison, <1 x i32> <i32 1>
  %362 = fneg <1 x float> %361
  %363 = call <1 x float> @llvm.fma.v1f32(<1 x float> %362, <1 x float> %value_phi520, <1 x float> %value_phi526)
  %364 = call <1 x float> @llvm.fma.v1f32(<1 x float> %360, <1 x float> %value_phi522, <1 x float> %363)
  %365 = call <1 x float> @llvm.fma.v1f32(<1 x float> %361, <1 x float> %value_phi522, <1 x float> %value_phi527)
  %366 = call <1 x float> @llvm.fma.v1f32(<1 x float> %360, <1 x float> %value_phi520, <1 x float> %365)
  %res.i631 = shufflevector <1 x float> %364, <1 x float> %366, <2 x i32> <i32 0, i32 1>
  %367 = getelementptr i8, ptr %177, i64 %349
  %368 = getelementptr i8, ptr %367, i64 -8
  store <2 x float> %res.i631, ptr %368, align 4
  br label %L2540

L2540:                                            ; preds = %L2510, %L2417, %L1927, %L1438
  ret void
}
