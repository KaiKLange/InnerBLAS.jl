; Function Signature: gemv_kernel!(InnerBLAS.Vectorized{16, 1}, InnerBLAS.UnitStride, InnerBLAS.NoTrans, Float32, Array{Base.Complex{Float32}, 2}, Array{Base.Complex{Float32}, 1}, Float32, Array{Base.Complex{Float32}, 1}, Int64, Int64, Nothing)
; Function Attrs: noinline
define void @"julia_gemv_kernel!_8374"(float %"\CE\B1::Float32", ptr noundef nonnull align 8 dereferenceable(32) %"A::Array", ptr noundef nonnull align 8 dereferenceable(24) %"x::Array", float %"\CE\B2::Float32", ptr noundef nonnull align 8 dereferenceable(24) %"y::Array", i64 signext %"m::Int64", i64 signext %"n::Int64") #0 {
top:
  %0 = icmp sgt i64 %"m::Int64", 4611686018427387903
  br i1 %0, label %L4, label %L6

L4:                                               ; preds = %top
  call void @j_throw_vectorized_length_8558(ptr nonnull @"jl_sym#gemv!#8559.jit", i64 signext %"m::Int64") #8
  unreachable

L6:                                               ; preds = %top
  %1 = icmp sgt i64 %"n::Int64", 4611686018427387903
  br i1 %1, label %L9, label %L11

L9:                                               ; preds = %L6
  call void @j_throw_vectorized_length_8558(ptr nonnull @"jl_sym#gemv!#8559.jit", i64 signext %"n::Int64") #8
  unreachable

L11:                                              ; preds = %L6
  %2 = load ptr, ptr %"A::Array", align 8
  %"A::Array.size_ptr" = getelementptr inbounds i8, ptr %"A::Array", i64 16
  %"A::Array.size.sroa.0.0.copyload" = load i64, ptr %"A::Array.size_ptr", align 8
  %3 = shl i64 %"m::Int64", 3
  %4 = mul i64 %3, %"n::Int64"
  %5 = icmp slt i64 %4, 1048576
  %6 = fcmp une float %"\CE\B2::Float32", 0.000000e+00
  %or.cond = select i1 %5, i1 true, i1 %6
  %7 = load ptr, ptr %"x::Array", align 8
  %8 = load ptr, ptr %"y::Array", align 8
  %.not551596 = icmp slt i64 %"m::Int64", 16
  br i1 %or.cond, label %L1676, label %L25

L25:                                              ; preds = %L11
  br i1 %.not551596, label %L53.preheader, label %L39.lr.ph

L39.lr.ph:                                        ; preds = %L25
  %invariant.gep = getelementptr i8, ptr %8, i64 -8
  br label %L39

L53.preheader:                                    ; preds = %L39, %L25
  %value_phi.lcssa = phi i64 [ 1, %L25 ], [ %11, %L39 ]
  %9 = add i64 %value_phi.lcssa, 15
  %.not542572 = icmp sgt i64 %9, %"m::Int64"
  br i1 %.not542572, label %L71, label %L58.lr.ph

L58.lr.ph:                                        ; preds = %L53.preheader
  %invariant.gep599 = getelementptr i8, ptr %8, i64 -8
  br label %L58

L39:                                              ; preds = %L39, %L39.lr.ph
  %value_phi571 = phi i64 [ 1, %L39.lr.ph ], [ %11, %L39 ]
  %10 = shl i64 %value_phi571, 3
  %gep = getelementptr i8, ptr %invariant.gep, i64 %10
  store <32 x float> zeroinitializer, ptr %gep, align 4
  %11 = add i64 %value_phi571, 16
  %12 = add i64 %value_phi571, 31
  %.not = icmp sgt i64 %12, %"m::Int64"
  br i1 %.not, label %L53.preheader, label %L39

L58:                                              ; preds = %L58, %L58.lr.ph
  %value_phi1573 = phi i64 [ %value_phi.lcssa, %L58.lr.ph ], [ %14, %L58 ]
  %13 = shl i64 %value_phi1573, 3
  %gep600 = getelementptr i8, ptr %invariant.gep599, i64 %13
  store <32 x float> zeroinitializer, ptr %gep600, align 4
  %14 = add i64 %value_phi1573, 16
  %15 = add i64 %value_phi1573, 31
  %.not542 = icmp sgt i64 %15, %"m::Int64"
  br i1 %.not542, label %L71, label %L58

L71:                                              ; preds = %L58, %L53.preheader
  %value_phi1.lcssa = phi i64 [ %value_phi.lcssa, %L53.preheader ], [ %14, %L58 ]
  %16 = add nsw i64 %"m::Int64", 1
  %17 = sub i64 %16, %value_phi1.lcssa
  %18 = icmp slt i64 %17, 8
  br i1 %18, label %L87, label %L75

L75:                                              ; preds = %L71
  %19 = shl i64 %value_phi1.lcssa, 3
  %20 = getelementptr i8, ptr %8, i64 %19
  %21 = getelementptr i8, ptr %20, i64 -8
  store <16 x float> zeroinitializer, ptr %21, align 4
  %22 = add i64 %value_phi1.lcssa, 8
  %23 = sub i64 %"m::Int64", %value_phi1.lcssa
  %.pre613 = add i64 %23, -7
  br label %L87

L87:                                              ; preds = %L75, %L71
  %.pre-phi = phi i64 [ %17, %L71 ], [ %.pre613, %L75 ]
  %value_phi2 = phi i64 [ %value_phi1.lcssa, %L71 ], [ %22, %L75 ]
  %24 = icmp slt i64 %.pre-phi, 4
  br i1 %24, label %L104, label %L92

L92:                                              ; preds = %L87
  %25 = shl i64 %value_phi2, 3
  %26 = getelementptr i8, ptr %8, i64 %25
  %27 = getelementptr i8, ptr %26, i64 -8
  store <8 x float> zeroinitializer, ptr %27, align 4
  %28 = add i64 %value_phi2, 4
  %29 = sub i64 %"m::Int64", %value_phi2
  %.pre615 = add i64 %29, -3
  br label %L104

L104:                                             ; preds = %L92, %L87
  %.pre-phi616 = phi i64 [ %.pre-phi, %L87 ], [ %.pre615, %L92 ]
  %value_phi3 = phi i64 [ %value_phi2, %L87 ], [ %28, %L92 ]
  %30 = icmp slt i64 %.pre-phi616, 2
  br i1 %30, label %L121, label %L109

L109:                                             ; preds = %L104
  %31 = shl i64 %value_phi3, 3
  %32 = getelementptr i8, ptr %8, i64 %31
  %33 = getelementptr i8, ptr %32, i64 -8
  store <4 x float> zeroinitializer, ptr %33, align 4
  %34 = add i64 %value_phi3, 2
  br label %L121

L121:                                             ; preds = %L109, %L104
  %value_phi4 = phi i64 [ %34, %L109 ], [ %value_phi3, %L104 ]
  %35 = sub i64 %"m::Int64", %value_phi4
  %36 = icmp ugt i64 %35, 9223372036854775806
  br i1 %36, label %L133, label %L126

L126:                                             ; preds = %L121
  %pointerset_idx = shl i64 %value_phi4, 3
  %37 = getelementptr i8, ptr %8, i64 %pointerset_idx
  %pointerset_ptr = getelementptr i8, ptr %37, i64 -8
  store i64 0, ptr %pointerset_ptr, align 1
  br label %L133

L133:                                             ; preds = %L126, %L121
  %.not543580 = icmp slt i64 %"n::Int64", 1
  br i1 %.not543580, label %L696.preheader, label %L139.lr.ph

L139.lr.ph:                                       ; preds = %L133
  %invariant.gep601 = getelementptr i8, ptr %8, i64 -8
  br label %L139

L696.preheader:                                   ; preds = %L694, %L133
  %value_phi5.lcssa = phi i64 [ 1, %L133 ], [ %71, %L694 ]
  %.not546588 = icmp sgt i64 %value_phi5.lcssa, %"n::Int64"
  br i1 %.not546588, label %L1257.preheader, label %L699.lr.ph

L699.lr.ph:                                       ; preds = %L696.preheader
  %invariant.gep603 = getelementptr i8, ptr %8, i64 -8
  br label %L699

L139:                                             ; preds = %L694, %L139.lr.ph
  %value_phi5581 = phi i64 [ 1, %L139.lr.ph ], [ %71, %L694 ]
  %38 = getelementptr [2 x float], ptr %7, i64 %value_phi5581
  %39 = getelementptr [2 x float], ptr %38, i64 -1
  %pointerref.sroa.0.0.copyload = load float, ptr %39, align 1
  %40 = insertelement <16 x float> poison, float %pointerref.sroa.0.0.copyload, i64 0
  %res.i = shufflevector <16 x float> %40, <16 x float> poison, <16 x i32> zeroinitializer
  %pointerref7.sroa.1.0..sroa_idx = getelementptr [2 x float], ptr %38, i64 -1, i64 1
  %pointerref7.sroa.1.0.copyload = load float, ptr %pointerref7.sroa.1.0..sroa_idx, align 1
  %41 = insertelement <16 x float> poison, float %pointerref7.sroa.1.0.copyload, i64 0
  %res.i436 = shufflevector <16 x float> %41, <16 x float> poison, <16 x i32> zeroinitializer
  br i1 %.not551596, label %L195.preheader, label %L154.lr.ph

L154.lr.ph:                                       ; preds = %L139
  %42 = add i64 %value_phi5581, 2305843009213693951
  %43 = mul i64 %42, %"A::Array.size.sroa.0.0.copyload"
  %44 = add i64 %43, 2305843009213693951
  br label %L154

L195.preheader:                                   ; preds = %L154, %L139
  %value_phi8.lcssa = phi i64 [ 1, %L139 ], [ %57, %L154 ]
  %.not545578 = icmp sgt i64 %value_phi8.lcssa, %"m::Int64"
  br i1 %.not545578, label %L694, label %L688.lr.ph

L688.lr.ph:                                       ; preds = %L195.preheader
  %45 = add i64 %value_phi5581, 2305843009213693951
  %46 = mul i64 %45, %"A::Array.size.sroa.0.0.copyload"
  %47 = add i64 %46, 2305843009213693951
  br label %L688

L154:                                             ; preds = %L154, %L154.lr.ph
  %value_phi8576 = phi i64 [ 1, %L154.lr.ph ], [ %57, %L154 ]
  %48 = shl i64 %value_phi8576, 3
  %gep602 = getelementptr i8, ptr %invariant.gep601, i64 %48
  %res.i437 = load <32 x float>, ptr %gep602, align 4
  %res.i438 = shufflevector <32 x float> %res.i437, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i439 = shufflevector <32 x float> %res.i437, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %49 = add i64 %44, %value_phi8576
  %50 = shl i64 %49, 3
  %51 = getelementptr i8, ptr %2, i64 %50
  %res.i440 = load <32 x float>, ptr %51, align 4
  %res.i441 = shufflevector <32 x float> %res.i440, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i442 = shufflevector <32 x float> %res.i440, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %52 = fneg <16 x float> %res.i442
  %53 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i441, <16 x float> %res.i, <16 x float> %res.i438)
  %54 = call <16 x float> @llvm.fma.v16f32(<16 x float> %52, <16 x float> %res.i436, <16 x float> %53)
  %55 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i441, <16 x float> %res.i436, <16 x float> %res.i439)
  %56 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i442, <16 x float> %res.i, <16 x float> %55)
  %res.i443 = shufflevector <16 x float> %54, <16 x float> %56, <32 x i32> <i32 0, i32 16, i32 1, i32 17, i32 2, i32 18, i32 3, i32 19, i32 4, i32 20, i32 5, i32 21, i32 6, i32 22, i32 7, i32 23, i32 8, i32 24, i32 9, i32 25, i32 10, i32 26, i32 11, i32 27, i32 12, i32 28, i32 13, i32 29, i32 14, i32 30, i32 15, i32 31>
  store <32 x float> %res.i443, ptr %gep602, align 4
  %57 = add i64 %value_phi8576, 16
  %58 = add i64 %value_phi8576, 31
  %.not544 = icmp sgt i64 %58, %"m::Int64"
  br i1 %.not544, label %L195.preheader, label %L154

L688:                                             ; preds = %L688, %L688.lr.ph
  %value_phi9579 = phi i64 [ %value_phi8.lcssa, %L688.lr.ph ], [ %70, %L688 ]
  %59 = getelementptr [2 x float], ptr %8, i64 %value_phi9579
  %pointerref11.sroa.6.0..sroa_idx = getelementptr [2 x float], ptr %59, i64 -1, i64 1
  %pointerref11.sroa.6.0.copyload = load float, ptr %pointerref11.sroa.6.0..sroa_idx, align 1
  %60 = add i64 %47, %value_phi9579
  %61 = shl i64 %60, 3
  %62 = getelementptr i8, ptr %2, i64 %61
  %pointerref12.sroa.0.0.copyload = load float, ptr %62, align 1
  %pointerref12.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %62, i64 4
  %pointerref12.sroa.5.0.copyload = load float, ptr %pointerref12.sroa.5.0..sroa_idx, align 1
  %pointerref14.sroa.0.0.copyload = load float, ptr %39, align 1
  %pointerref14.sroa.5.0.copyload = load float, ptr %pointerref7.sroa.1.0..sroa_idx, align 1
  %63 = fneg float %pointerref12.sroa.5.0.copyload
  %64 = getelementptr [2 x float], ptr %59, i64 -1
  %pointerref11.sroa.0.0.copyload = load float, ptr %64, align 1
  %65 = call float @llvm.fma.f32(float %pointerref12.sroa.0.0.copyload, float %pointerref14.sroa.0.0.copyload, float %pointerref11.sroa.0.0.copyload)
  %66 = call float @llvm.fma.f32(float %63, float %pointerref14.sroa.5.0.copyload, float %65)
  %67 = call float @llvm.fma.f32(float %pointerref12.sroa.0.0.copyload, float %pointerref14.sroa.5.0.copyload, float %pointerref11.sroa.6.0.copyload)
  %68 = call float @llvm.fma.f32(float %pointerref12.sroa.5.0.copyload, float %pointerref14.sroa.0.0.copyload, float %67)
  %pointerset_idx23 = shl i64 %value_phi9579, 3
  %69 = getelementptr i8, ptr %8, i64 %pointerset_idx23
  %pointerset_ptr25 = getelementptr i8, ptr %69, i64 -8
  store float %66, ptr %pointerset_ptr25, align 1
  %"new::Complex.sroa.2.0.pointerset_ptr25.sroa_idx" = getelementptr i8, ptr %69, i64 -4
  store float %68, ptr %"new::Complex.sroa.2.0.pointerset_ptr25.sroa_idx", align 1
  %70 = add i64 %value_phi9579, 1
  %.not545 = icmp sgt i64 %70, %"m::Int64"
  br i1 %.not545, label %L694, label %L688

L694:                                             ; preds = %L688, %L195.preheader
  %71 = add i64 %value_phi5581, 1
  %.not543 = icmp sgt i64 %71, %"n::Int64"
  br i1 %.not543, label %L696.preheader, label %L139

L1257.preheader:                                  ; preds = %L1254, %L696.preheader
  br i1 %.not551596, label %L1289.preheader, label %L1262.lr.ph

L1262.lr.ph:                                      ; preds = %L1257.preheader
  %invariant.gep605 = getelementptr i8, ptr %8, i64 -8
  %72 = insertelement <16 x float> poison, float %"\CE\B1::Float32", i64 0
  %res.i456 = shufflevector <16 x float> %72, <16 x float> poison, <16 x i32> zeroinitializer
  br label %L1262

L699:                                             ; preds = %L1254, %L699.lr.ph
  %value_phi135589 = phi i64 [ %value_phi5.lcssa, %L699.lr.ph ], [ %106, %L1254 ]
  %73 = getelementptr [2 x float], ptr %7, i64 %value_phi135589
  %74 = getelementptr [2 x float], ptr %73, i64 -1
  %pointerref137.sroa.0.0.copyload = load float, ptr %74, align 1
  %75 = insertelement <16 x float> poison, float %pointerref137.sroa.0.0.copyload, i64 0
  %res.i444 = shufflevector <16 x float> %75, <16 x float> poison, <16 x i32> zeroinitializer
  %pointerref139.sroa.1.0..sroa_idx = getelementptr [2 x float], ptr %73, i64 -1, i64 1
  %pointerref139.sroa.1.0.copyload = load float, ptr %pointerref139.sroa.1.0..sroa_idx, align 1
  %76 = insertelement <16 x float> poison, float %pointerref139.sroa.1.0.copyload, i64 0
  %res.i445 = shufflevector <16 x float> %76, <16 x float> poison, <16 x i32> zeroinitializer
  br i1 %.not551596, label %L755.preheader, label %L714.lr.ph

L714.lr.ph:                                       ; preds = %L699
  %77 = add i64 %value_phi135589, 2305843009213693951
  %78 = mul i64 %77, %"A::Array.size.sroa.0.0.copyload"
  %79 = add i64 %78, 2305843009213693951
  br label %L714

L755.preheader:                                   ; preds = %L714, %L699
  %value_phi140.lcssa = phi i64 [ 1, %L699 ], [ %92, %L714 ]
  %.not548586 = icmp sgt i64 %value_phi140.lcssa, %"m::Int64"
  br i1 %.not548586, label %L1254, label %L1248.lr.ph

L1248.lr.ph:                                      ; preds = %L755.preheader
  %80 = add i64 %value_phi135589, 2305843009213693951
  %81 = mul i64 %80, %"A::Array.size.sroa.0.0.copyload"
  %82 = add i64 %81, 2305843009213693951
  br label %L1248

L714:                                             ; preds = %L714, %L714.lr.ph
  %value_phi140584 = phi i64 [ 1, %L714.lr.ph ], [ %92, %L714 ]
  %83 = shl i64 %value_phi140584, 3
  %gep604 = getelementptr i8, ptr %invariant.gep603, i64 %83
  %res.i446 = load <32 x float>, ptr %gep604, align 4
  %res.i447 = shufflevector <32 x float> %res.i446, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i448 = shufflevector <32 x float> %res.i446, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %84 = add i64 %79, %value_phi140584
  %85 = shl i64 %84, 3
  %86 = getelementptr i8, ptr %2, i64 %85
  %res.i449 = load <32 x float>, ptr %86, align 4
  %res.i450 = shufflevector <32 x float> %res.i449, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i451 = shufflevector <32 x float> %res.i449, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %87 = fneg <16 x float> %res.i451
  %88 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i450, <16 x float> %res.i444, <16 x float> %res.i447)
  %89 = call <16 x float> @llvm.fma.v16f32(<16 x float> %87, <16 x float> %res.i445, <16 x float> %88)
  %90 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i450, <16 x float> %res.i445, <16 x float> %res.i448)
  %91 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i451, <16 x float> %res.i444, <16 x float> %90)
  %res.i452 = shufflevector <16 x float> %89, <16 x float> %91, <32 x i32> <i32 0, i32 16, i32 1, i32 17, i32 2, i32 18, i32 3, i32 19, i32 4, i32 20, i32 5, i32 21, i32 6, i32 22, i32 7, i32 23, i32 8, i32 24, i32 9, i32 25, i32 10, i32 26, i32 11, i32 27, i32 12, i32 28, i32 13, i32 29, i32 14, i32 30, i32 15, i32 31>
  store <32 x float> %res.i452, ptr %gep604, align 4
  %92 = add i64 %value_phi140584, 16
  %93 = add i64 %value_phi140584, 31
  %.not547 = icmp sgt i64 %93, %"m::Int64"
  br i1 %.not547, label %L755.preheader, label %L714

L1248:                                            ; preds = %L1248, %L1248.lr.ph
  %value_phi141587 = phi i64 [ %value_phi140.lcssa, %L1248.lr.ph ], [ %105, %L1248 ]
  %94 = getelementptr [2 x float], ptr %8, i64 %value_phi141587
  %pointerref143.sroa.6.0..sroa_idx = getelementptr [2 x float], ptr %94, i64 -1, i64 1
  %pointerref143.sroa.6.0.copyload = load float, ptr %pointerref143.sroa.6.0..sroa_idx, align 1
  %95 = add i64 %82, %value_phi141587
  %96 = shl i64 %95, 3
  %97 = getelementptr i8, ptr %2, i64 %96
  %pointerref144.sroa.0.0.copyload = load float, ptr %97, align 1
  %pointerref144.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %97, i64 4
  %pointerref144.sroa.5.0.copyload = load float, ptr %pointerref144.sroa.5.0..sroa_idx, align 1
  %pointerref146.sroa.0.0.copyload = load float, ptr %74, align 1
  %pointerref146.sroa.5.0.copyload = load float, ptr %pointerref139.sroa.1.0..sroa_idx, align 1
  %98 = fneg float %pointerref144.sroa.5.0.copyload
  %99 = getelementptr [2 x float], ptr %94, i64 -1
  %pointerref143.sroa.0.0.copyload = load float, ptr %99, align 1
  %100 = call float @llvm.fma.f32(float %pointerref144.sroa.0.0.copyload, float %pointerref146.sroa.0.0.copyload, float %pointerref143.sroa.0.0.copyload)
  %101 = call float @llvm.fma.f32(float %98, float %pointerref146.sroa.5.0.copyload, float %100)
  %102 = call float @llvm.fma.f32(float %pointerref144.sroa.0.0.copyload, float %pointerref146.sroa.5.0.copyload, float %pointerref143.sroa.6.0.copyload)
  %103 = call float @llvm.fma.f32(float %pointerref144.sroa.5.0.copyload, float %pointerref146.sroa.0.0.copyload, float %102)
  %pointerset_idx156 = shl i64 %value_phi141587, 3
  %104 = getelementptr i8, ptr %8, i64 %pointerset_idx156
  %pointerset_ptr158 = getelementptr i8, ptr %104, i64 -8
  store float %101, ptr %pointerset_ptr158, align 1
  %"new::Complex155.sroa.2.0.pointerset_ptr158.sroa_idx" = getelementptr i8, ptr %104, i64 -4
  store float %103, ptr %"new::Complex155.sroa.2.0.pointerset_ptr158.sroa_idx", align 1
  %105 = add i64 %value_phi141587, 1
  %.not548 = icmp sgt i64 %105, %"m::Int64"
  br i1 %.not548, label %L1254, label %L1248

L1254:                                            ; preds = %L1248, %L755.preheader
  %106 = add i64 %value_phi135589, 1
  %.not546 = icmp sgt i64 %106, %"n::Int64"
  br i1 %.not546, label %L1257.preheader, label %L699

L1289.preheader:                                  ; preds = %L1262, %L1257.preheader
  %value_phi270.lcssa = phi i64 [ 1, %L1257.preheader ], [ %112, %L1262 ]
  %107 = add i64 %value_phi270.lcssa, 15
  %.not550593 = icmp sgt i64 %107, %"m::Int64"
  br i1 %.not550593, label %L1320, label %L1294.lr.ph

L1294.lr.ph:                                      ; preds = %L1289.preheader
  %invariant.gep607 = getelementptr i8, ptr %8, i64 -8
  %108 = insertelement <16 x float> poison, float %"\CE\B1::Float32", i64 0
  %res.i462 = shufflevector <16 x float> %108, <16 x float> poison, <16 x i32> zeroinitializer
  br label %L1294

L1262:                                            ; preds = %L1262, %L1262.lr.ph
  %value_phi270591 = phi i64 [ 1, %L1262.lr.ph ], [ %112, %L1262 ]
  %109 = shl i64 %value_phi270591, 3
  %gep606 = getelementptr i8, ptr %invariant.gep605, i64 %109
  %res.i453 = load <32 x float>, ptr %gep606, align 4
  %res.i454 = shufflevector <32 x float> %res.i453, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i455 = shufflevector <32 x float> %res.i453, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %110 = fmul <16 x float> %res.i456, %res.i454
  %111 = fmul <16 x float> %res.i456, %res.i455
  %res.i458 = shufflevector <16 x float> %110, <16 x float> %111, <32 x i32> <i32 0, i32 16, i32 1, i32 17, i32 2, i32 18, i32 3, i32 19, i32 4, i32 20, i32 5, i32 21, i32 6, i32 22, i32 7, i32 23, i32 8, i32 24, i32 9, i32 25, i32 10, i32 26, i32 11, i32 27, i32 12, i32 28, i32 13, i32 29, i32 14, i32 30, i32 15, i32 31>
  store <32 x float> %res.i458, ptr %gep606, align 4
  %112 = add i64 %value_phi270591, 16
  %113 = add i64 %value_phi270591, 31
  %.not549 = icmp sgt i64 %113, %"m::Int64"
  br i1 %.not549, label %L1289.preheader, label %L1262

L1294:                                            ; preds = %L1294, %L1294.lr.ph
  %value_phi271594 = phi i64 [ %value_phi270.lcssa, %L1294.lr.ph ], [ %117, %L1294 ]
  %114 = shl i64 %value_phi271594, 3
  %gep608 = getelementptr i8, ptr %invariant.gep607, i64 %114
  %res.i459 = load <32 x float>, ptr %gep608, align 4
  %res.i460 = shufflevector <32 x float> %res.i459, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i461 = shufflevector <32 x float> %res.i459, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %115 = fmul <16 x float> %res.i462, %res.i460
  %116 = fmul <16 x float> %res.i462, %res.i461
  %res.i464 = shufflevector <16 x float> %115, <16 x float> %116, <32 x i32> <i32 0, i32 16, i32 1, i32 17, i32 2, i32 18, i32 3, i32 19, i32 4, i32 20, i32 5, i32 21, i32 6, i32 22, i32 7, i32 23, i32 8, i32 24, i32 9, i32 25, i32 10, i32 26, i32 11, i32 27, i32 12, i32 28, i32 13, i32 29, i32 14, i32 30, i32 15, i32 31>
  store <32 x float> %res.i464, ptr %gep608, align 4
  %117 = add i64 %value_phi271594, 16
  %118 = add i64 %value_phi271594, 31
  %.not550 = icmp sgt i64 %118, %"m::Int64"
  br i1 %.not550, label %L1320, label %L1294

L1320:                                            ; preds = %L1294, %L1289.preheader
  %value_phi271.lcssa = phi i64 [ %value_phi270.lcssa, %L1289.preheader ], [ %117, %L1294 ]
  %119 = sub i64 %16, %value_phi271.lcssa
  %120 = icmp slt i64 %119, 8
  br i1 %120, label %L1349, label %L1324

L1324:                                            ; preds = %L1320
  %121 = shl i64 %value_phi271.lcssa, 3
  %122 = getelementptr i8, ptr %8, i64 %121
  %123 = getelementptr i8, ptr %122, i64 -8
  %res.i465 = load <16 x float>, ptr %123, align 4
  %res.i466 = shufflevector <16 x float> %res.i465, <16 x float> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i467 = shufflevector <16 x float> %res.i465, <16 x float> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %124 = insertelement <8 x float> poison, float %"\CE\B1::Float32", i64 0
  %res.i468 = shufflevector <8 x float> %124, <8 x float> poison, <8 x i32> zeroinitializer
  %125 = fmul <8 x float> %res.i468, %res.i466
  %126 = fmul <8 x float> %res.i468, %res.i467
  %res.i470 = shufflevector <8 x float> %125, <8 x float> %126, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  store <16 x float> %res.i470, ptr %123, align 4
  %127 = add i64 %value_phi271.lcssa, 8
  %128 = sub i64 %"m::Int64", %value_phi271.lcssa
  %.pre618 = add i64 %128, -7
  br label %L1349

L1349:                                            ; preds = %L1324, %L1320
  %.pre-phi619 = phi i64 [ %119, %L1320 ], [ %.pre618, %L1324 ]
  %value_phi272 = phi i64 [ %value_phi271.lcssa, %L1320 ], [ %127, %L1324 ]
  %129 = icmp slt i64 %.pre-phi619, 4
  br i1 %129, label %L1379, label %L1354

L1354:                                            ; preds = %L1349
  %130 = shl i64 %value_phi272, 3
  %131 = getelementptr i8, ptr %8, i64 %130
  %132 = getelementptr i8, ptr %131, i64 -8
  %res.i471 = load <8 x float>, ptr %132, align 4
  %res.i472 = shufflevector <8 x float> %res.i471, <8 x float> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i473 = shufflevector <8 x float> %res.i471, <8 x float> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %133 = insertelement <4 x float> poison, float %"\CE\B1::Float32", i64 0
  %res.i474 = shufflevector <4 x float> %133, <4 x float> poison, <4 x i32> zeroinitializer
  %134 = fmul <4 x float> %res.i474, %res.i472
  %135 = fmul <4 x float> %res.i474, %res.i473
  %res.i476 = shufflevector <4 x float> %134, <4 x float> %135, <8 x i32> <i32 0, i32 4, i32 1, i32 5, i32 2, i32 6, i32 3, i32 7>
  store <8 x float> %res.i476, ptr %132, align 4
  %136 = add i64 %value_phi272, 4
  %137 = sub i64 %"m::Int64", %value_phi272
  %.pre621 = add i64 %137, -3
  br label %L1379

L1379:                                            ; preds = %L1354, %L1349
  %.pre-phi622 = phi i64 [ %.pre-phi619, %L1349 ], [ %.pre621, %L1354 ]
  %value_phi273 = phi i64 [ %value_phi272, %L1349 ], [ %136, %L1354 ]
  %138 = icmp slt i64 %.pre-phi622, 2
  br i1 %138, label %L1409, label %L1384

L1384:                                            ; preds = %L1379
  %139 = shl i64 %value_phi273, 3
  %140 = getelementptr i8, ptr %8, i64 %139
  %141 = getelementptr i8, ptr %140, i64 -8
  %res.i477 = load <4 x float>, ptr %141, align 4
  %res.i478 = shufflevector <4 x float> %res.i477, <4 x float> poison, <2 x i32> <i32 0, i32 2>
  %res.i479 = shufflevector <4 x float> %res.i477, <4 x float> poison, <2 x i32> <i32 1, i32 3>
  %142 = insertelement <2 x float> poison, float %"\CE\B1::Float32", i64 0
  %res.i480 = shufflevector <2 x float> %142, <2 x float> poison, <2 x i32> zeroinitializer
  %143 = fmul <2 x float> %res.i480, %res.i478
  %144 = fmul <2 x float> %res.i480, %res.i479
  %res.i482 = shufflevector <2 x float> %143, <2 x float> %144, <4 x i32> <i32 0, i32 2, i32 1, i32 3>
  store <4 x float> %res.i482, ptr %141, align 4
  %145 = add i64 %value_phi273, 2
  br label %L1409

L1409:                                            ; preds = %L1384, %L1379
  %value_phi274 = phi i64 [ %145, %L1384 ], [ %value_phi273, %L1379 ]
  %146 = sub i64 %"m::Int64", %value_phi274
  %147 = icmp ugt i64 %146, 9223372036854775806
  br i1 %147, label %L2194, label %L1661

L1661:                                            ; preds = %L1409
  %148 = getelementptr [2 x float], ptr %8, i64 %value_phi274
  %149 = getelementptr [2 x float], ptr %148, i64 -1
  %pointerset_idx282 = shl i64 %value_phi274, 3
  %150 = getelementptr i8, ptr %8, i64 %pointerset_idx282
  %pointerset_ptr284 = getelementptr i8, ptr %150, i64 -8
  %151 = load <2 x float>, ptr %149, align 1
  %152 = insertelement <2 x float> poison, float %"\CE\B1::Float32", i64 0
  %153 = shufflevector <2 x float> %152, <2 x float> poison, <2 x i32> zeroinitializer
  %154 = fmul <2 x float> %151, %153
  store <2 x float> %154, ptr %pointerset_ptr284, align 1
  br label %L2194

L1676:                                            ; preds = %L11
  br i1 %.not551596, label %L1788, label %L1692.lr.ph

L1692.lr.ph:                                      ; preds = %L1676
  %155 = icmp slt i64 %"n::Int64", 1
  %invariant.gep609 = getelementptr i8, ptr %8, i64 -8
  %156 = insertelement <16 x float> poison, float %"\CE\B2::Float32", i64 0
  %res.i494 = shufflevector <16 x float> %156, <16 x float> poison, <16 x i32> zeroinitializer
  %157 = insertelement <16 x float> poison, float %"\CE\B1::Float32", i64 0
  %res.i488 = shufflevector <16 x float> %157, <16 x float> poison, <16 x i32> zeroinitializer
  br label %L1692

L1692:                                            ; preds = %L1769, %L1692.lr.ph
  %value_phi340597 = phi i64 [ 1, %L1692.lr.ph ], [ %179, %L1769 ]
  br i1 %155, label %L1748, label %L1710.preheader

L1710.preheader:                                  ; preds = %L1692
  %158 = add i64 %value_phi340597, 2305843009213693951
  br label %L1710

L1710:                                            ; preds = %L1710, %L1710.preheader
  %value_phi345 = phi i64 [ %173, %L1710 ], [ 1, %L1710.preheader ]
  %value_phi347 = phi <16 x float> [ %172, %L1710 ], [ zeroinitializer, %L1710.preheader ]
  %value_phi348 = phi <16 x float> [ %170, %L1710 ], [ zeroinitializer, %L1710.preheader ]
  %159 = getelementptr [2 x float], ptr %7, i64 %value_phi345
  %160 = getelementptr [2 x float], ptr %159, i64 -1
  %pointerref350.sroa.0.0.copyload = load float, ptr %160, align 1
  %pointerref350.sroa.2.0..sroa_idx = getelementptr [2 x float], ptr %159, i64 -1, i64 1
  %pointerref350.sroa.2.0.copyload = load float, ptr %pointerref350.sroa.2.0..sroa_idx, align 1
  %161 = insertelement <16 x float> poison, float %pointerref350.sroa.0.0.copyload, i64 0
  %res.i483 = shufflevector <16 x float> %161, <16 x float> poison, <16 x i32> zeroinitializer
  %162 = insertelement <16 x float> poison, float %pointerref350.sroa.2.0.copyload, i64 0
  %res.i484 = shufflevector <16 x float> %162, <16 x float> poison, <16 x i32> zeroinitializer
  %163 = add nuw nsw i64 %value_phi345, 2305843009213693951
  %164 = mul i64 %163, %"A::Array.size.sroa.0.0.copyload"
  %165 = add i64 %158, %164
  %166 = shl i64 %165, 3
  %167 = getelementptr i8, ptr %2, i64 %166
  %res.i485 = load <32 x float>, ptr %167, align 4
  %res.i486 = shufflevector <32 x float> %res.i485, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i487 = shufflevector <32 x float> %res.i485, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %168 = fneg <16 x float> %res.i487
  %169 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i486, <16 x float> %res.i483, <16 x float> %value_phi348)
  %170 = call <16 x float> @llvm.fma.v16f32(<16 x float> %168, <16 x float> %res.i484, <16 x float> %169)
  %171 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i486, <16 x float> %res.i484, <16 x float> %value_phi347)
  %172 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i487, <16 x float> %res.i483, <16 x float> %171)
  %.not552.not = icmp eq i64 %value_phi345, %"n::Int64"
  %173 = add nuw nsw i64 %value_phi345, 1
  br i1 %.not552.not, label %L1748, label %L1710

L1748:                                            ; preds = %L1710, %L1692
  %value_phi354 = phi <16 x float> [ zeroinitializer, %L1692 ], [ %172, %L1710 ]
  %value_phi355 = phi <16 x float> [ zeroinitializer, %L1692 ], [ %170, %L1710 ]
  %174 = shl i64 %value_phi340597, 3
  br i1 %6, label %L1755, label %L1769

L1755:                                            ; preds = %L1748
  %gep610 = getelementptr i8, ptr %invariant.gep609, i64 %174
  %res.i491 = load <32 x float>, ptr %gep610, align 4
  %res.i492 = shufflevector <32 x float> %res.i491, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i493 = shufflevector <32 x float> %res.i491, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %175 = fmul <16 x float> %res.i494, %res.i492
  %176 = fmul <16 x float> %res.i494, %res.i493
  br label %L1769

L1769:                                            ; preds = %L1755, %L1748
  %value_phi356 = phi <16 x float> [ %175, %L1755 ], [ <float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00>, %L1748 ]
  %value_phi357 = phi <16 x float> [ %176, %L1755 ], [ <float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00>, %L1748 ]
  %177 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i488, <16 x float> %value_phi355, <16 x float> %value_phi356)
  %178 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i488, <16 x float> %value_phi354, <16 x float> %value_phi357)
  %res.i490 = shufflevector <16 x float> %177, <16 x float> %178, <32 x i32> <i32 0, i32 16, i32 1, i32 17, i32 2, i32 18, i32 3, i32 19, i32 4, i32 20, i32 5, i32 21, i32 6, i32 22, i32 7, i32 23, i32 8, i32 24, i32 9, i32 25, i32 10, i32 26, i32 11, i32 27, i32 12, i32 28, i32 13, i32 29, i32 14, i32 30, i32 15, i32 31>
  %gep612 = getelementptr i8, ptr %invariant.gep609, i64 %174
  store <32 x float> %res.i490, ptr %gep612, align 4
  %179 = add i64 %value_phi340597, 16
  %180 = add i64 %value_phi340597, 31
  %.not551 = icmp sgt i64 %180, %"m::Int64"
  br i1 %.not551, label %L1788, label %L1692

L1788:                                            ; preds = %L1769, %L1676
  %value_phi340.lcssa = phi i64 [ 1, %L1676 ], [ %179, %L1769 ]
  %181 = add i64 %value_phi340.lcssa, 7
  %.not553 = icmp sgt i64 %181, %"m::Int64"
  br i1 %.not553, label %L1887, label %L1792

L1792:                                            ; preds = %L1788
  %".n::Int64432" = call i64 @llvm.smax.i64(i64 %"n::Int64", i64 0)
  %182 = icmp slt i64 %"n::Int64", 1
  br i1 %182, label %L1848, label %L1810.preheader

L1810.preheader:                                  ; preds = %L1792
  %183 = add i64 %value_phi340.lcssa, 2305843009213693951
  br label %L1810

L1810:                                            ; preds = %L1810, %L1810.preheader
  %value_phi362 = phi i64 [ %198, %L1810 ], [ 1, %L1810.preheader ]
  %value_phi364 = phi <8 x float> [ %197, %L1810 ], [ zeroinitializer, %L1810.preheader ]
  %value_phi365 = phi <8 x float> [ %195, %L1810 ], [ zeroinitializer, %L1810.preheader ]
  %184 = getelementptr [2 x float], ptr %7, i64 %value_phi362
  %185 = getelementptr [2 x float], ptr %184, i64 -1
  %pointerref367.sroa.0.0.copyload = load float, ptr %185, align 1
  %pointerref367.sroa.2.0..sroa_idx = getelementptr [2 x float], ptr %184, i64 -1, i64 1
  %pointerref367.sroa.2.0.copyload = load float, ptr %pointerref367.sroa.2.0..sroa_idx, align 1
  %186 = insertelement <8 x float> poison, float %pointerref367.sroa.0.0.copyload, i64 0
  %res.i496 = shufflevector <8 x float> %186, <8 x float> poison, <8 x i32> zeroinitializer
  %187 = insertelement <8 x float> poison, float %pointerref367.sroa.2.0.copyload, i64 0
  %res.i497 = shufflevector <8 x float> %187, <8 x float> poison, <8 x i32> zeroinitializer
  %188 = add nuw i64 %value_phi362, 2305843009213693951
  %189 = mul i64 %188, %"A::Array.size.sroa.0.0.copyload"
  %190 = add i64 %183, %189
  %191 = shl i64 %190, 3
  %192 = getelementptr i8, ptr %2, i64 %191
  %res.i498 = load <16 x float>, ptr %192, align 4
  %res.i499 = shufflevector <16 x float> %res.i498, <16 x float> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i500 = shufflevector <16 x float> %res.i498, <16 x float> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %193 = fneg <8 x float> %res.i500
  %194 = call <8 x float> @llvm.fma.v8f32(<8 x float> %res.i499, <8 x float> %res.i496, <8 x float> %value_phi365)
  %195 = call <8 x float> @llvm.fma.v8f32(<8 x float> %193, <8 x float> %res.i497, <8 x float> %194)
  %196 = call <8 x float> @llvm.fma.v8f32(<8 x float> %res.i499, <8 x float> %res.i497, <8 x float> %value_phi364)
  %197 = call <8 x float> @llvm.fma.v8f32(<8 x float> %res.i500, <8 x float> %res.i496, <8 x float> %196)
  %.not554.not = icmp eq i64 %value_phi362, %".n::Int64432"
  %198 = add nuw i64 %value_phi362, 1
  br i1 %.not554.not, label %L1848, label %L1810

L1848:                                            ; preds = %L1810, %L1792
  %value_phi371 = phi <8 x float> [ zeroinitializer, %L1792 ], [ %197, %L1810 ]
  %value_phi372 = phi <8 x float> [ zeroinitializer, %L1792 ], [ %195, %L1810 ]
  %199 = shl i64 %value_phi340.lcssa, 3
  br i1 %6, label %L1855, label %L1869

L1855:                                            ; preds = %L1848
  %200 = getelementptr i8, ptr %8, i64 %199
  %201 = getelementptr i8, ptr %200, i64 -8
  %res.i537 = load <16 x float>, ptr %201, align 4
  %res.i538 = shufflevector <16 x float> %res.i537, <16 x float> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i539 = shufflevector <16 x float> %res.i537, <16 x float> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %202 = insertelement <8 x float> poison, float %"\CE\B2::Float32", i64 0
  %res.i540 = shufflevector <8 x float> %202, <8 x float> poison, <8 x i32> zeroinitializer
  %203 = fmul <8 x float> %res.i540, %res.i538
  %204 = fmul <8 x float> %res.i540, %res.i539
  br label %L1869

L1869:                                            ; preds = %L1855, %L1848
  %value_phi373 = phi <8 x float> [ %203, %L1855 ], [ <float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00>, %L1848 ]
  %value_phi374 = phi <8 x float> [ %204, %L1855 ], [ <float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00>, %L1848 ]
  %205 = insertelement <8 x float> poison, float %"\CE\B1::Float32", i64 0
  %res.i501 = shufflevector <8 x float> %205, <8 x float> poison, <8 x i32> zeroinitializer
  %206 = call <8 x float> @llvm.fma.v8f32(<8 x float> %res.i501, <8 x float> %value_phi372, <8 x float> %value_phi373)
  %207 = call <8 x float> @llvm.fma.v8f32(<8 x float> %res.i501, <8 x float> %value_phi371, <8 x float> %value_phi374)
  %res.i503 = shufflevector <8 x float> %206, <8 x float> %207, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  %208 = getelementptr i8, ptr %8, i64 %199
  %209 = getelementptr i8, ptr %208, i64 -8
  store <16 x float> %res.i503, ptr %209, align 4
  %210 = add i64 %value_phi340.lcssa, 8
  br label %L1887

L1887:                                            ; preds = %L1869, %L1788
  %value_phi375 = phi i64 [ %210, %L1869 ], [ %value_phi340.lcssa, %L1788 ]
  %211 = add i64 %value_phi375, 3
  %.not555 = icmp sgt i64 %211, %"m::Int64"
  br i1 %.not555, label %L1987, label %L1892

L1892:                                            ; preds = %L1887
  %".n::Int64433" = call i64 @llvm.smax.i64(i64 %"n::Int64", i64 0)
  %212 = icmp slt i64 %"n::Int64", 1
  br i1 %212, label %L1948, label %L1910.preheader

L1910.preheader:                                  ; preds = %L1892
  %213 = add i64 %value_phi375, 2305843009213693951
  br label %L1910

L1910:                                            ; preds = %L1910, %L1910.preheader
  %value_phi380 = phi i64 [ %228, %L1910 ], [ 1, %L1910.preheader ]
  %value_phi382 = phi <4 x float> [ %227, %L1910 ], [ zeroinitializer, %L1910.preheader ]
  %value_phi383 = phi <4 x float> [ %225, %L1910 ], [ zeroinitializer, %L1910.preheader ]
  %214 = getelementptr [2 x float], ptr %7, i64 %value_phi380
  %215 = getelementptr [2 x float], ptr %214, i64 -1
  %pointerref385.sroa.0.0.copyload = load float, ptr %215, align 1
  %pointerref385.sroa.2.0..sroa_idx = getelementptr [2 x float], ptr %214, i64 -1, i64 1
  %pointerref385.sroa.2.0.copyload = load float, ptr %pointerref385.sroa.2.0..sroa_idx, align 1
  %216 = insertelement <4 x float> poison, float %pointerref385.sroa.0.0.copyload, i64 0
  %res.i504 = shufflevector <4 x float> %216, <4 x float> poison, <4 x i32> zeroinitializer
  %217 = insertelement <4 x float> poison, float %pointerref385.sroa.2.0.copyload, i64 0
  %res.i505 = shufflevector <4 x float> %217, <4 x float> poison, <4 x i32> zeroinitializer
  %218 = add nuw i64 %value_phi380, 2305843009213693951
  %219 = mul i64 %218, %"A::Array.size.sroa.0.0.copyload"
  %220 = add i64 %213, %219
  %221 = shl i64 %220, 3
  %222 = getelementptr i8, ptr %2, i64 %221
  %res.i506 = load <8 x float>, ptr %222, align 4
  %res.i507 = shufflevector <8 x float> %res.i506, <8 x float> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i508 = shufflevector <8 x float> %res.i506, <8 x float> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %223 = fneg <4 x float> %res.i508
  %224 = call <4 x float> @llvm.fma.v4f32(<4 x float> %res.i507, <4 x float> %res.i504, <4 x float> %value_phi383)
  %225 = call <4 x float> @llvm.fma.v4f32(<4 x float> %223, <4 x float> %res.i505, <4 x float> %224)
  %226 = call <4 x float> @llvm.fma.v4f32(<4 x float> %res.i507, <4 x float> %res.i505, <4 x float> %value_phi382)
  %227 = call <4 x float> @llvm.fma.v4f32(<4 x float> %res.i508, <4 x float> %res.i504, <4 x float> %226)
  %.not556.not = icmp eq i64 %value_phi380, %".n::Int64433"
  %228 = add nuw i64 %value_phi380, 1
  br i1 %.not556.not, label %L1948, label %L1910

L1948:                                            ; preds = %L1910, %L1892
  %value_phi389 = phi <4 x float> [ zeroinitializer, %L1892 ], [ %227, %L1910 ]
  %value_phi390 = phi <4 x float> [ zeroinitializer, %L1892 ], [ %225, %L1910 ]
  %229 = shl i64 %value_phi375, 3
  br i1 %6, label %L1955, label %L1969

L1955:                                            ; preds = %L1948
  %230 = getelementptr i8, ptr %8, i64 %229
  %231 = getelementptr i8, ptr %230, i64 -8
  %res.i532 = load <8 x float>, ptr %231, align 4
  %res.i533 = shufflevector <8 x float> %res.i532, <8 x float> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i534 = shufflevector <8 x float> %res.i532, <8 x float> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %232 = insertelement <4 x float> poison, float %"\CE\B2::Float32", i64 0
  %res.i535 = shufflevector <4 x float> %232, <4 x float> poison, <4 x i32> zeroinitializer
  %233 = fmul <4 x float> %res.i535, %res.i533
  %234 = fmul <4 x float> %res.i535, %res.i534
  br label %L1969

L1969:                                            ; preds = %L1955, %L1948
  %value_phi391 = phi <4 x float> [ %233, %L1955 ], [ <float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00>, %L1948 ]
  %value_phi392 = phi <4 x float> [ %234, %L1955 ], [ <float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00>, %L1948 ]
  %235 = insertelement <4 x float> poison, float %"\CE\B1::Float32", i64 0
  %res.i509 = shufflevector <4 x float> %235, <4 x float> poison, <4 x i32> zeroinitializer
  %236 = call <4 x float> @llvm.fma.v4f32(<4 x float> %res.i509, <4 x float> %value_phi390, <4 x float> %value_phi391)
  %237 = call <4 x float> @llvm.fma.v4f32(<4 x float> %res.i509, <4 x float> %value_phi389, <4 x float> %value_phi392)
  %res.i511 = shufflevector <4 x float> %236, <4 x float> %237, <8 x i32> <i32 0, i32 4, i32 1, i32 5, i32 2, i32 6, i32 3, i32 7>
  %238 = getelementptr i8, ptr %8, i64 %229
  %239 = getelementptr i8, ptr %238, i64 -8
  store <8 x float> %res.i511, ptr %239, align 4
  %240 = add i64 %value_phi375, 4
  br label %L1987

L1987:                                            ; preds = %L1969, %L1887
  %value_phi393 = phi i64 [ %240, %L1969 ], [ %value_phi375, %L1887 ]
  %241 = add i64 %value_phi393, 1
  %.not557 = icmp sgt i64 %241, %"m::Int64"
  br i1 %.not557, label %L2087, label %L1992

L1992:                                            ; preds = %L1987
  %".n::Int64434" = call i64 @llvm.smax.i64(i64 %"n::Int64", i64 0)
  %242 = icmp slt i64 %"n::Int64", 1
  br i1 %242, label %L2048, label %L2010.preheader

L2010.preheader:                                  ; preds = %L1992
  %243 = add i64 %value_phi393, 2305843009213693951
  br label %L2010

L2010:                                            ; preds = %L2010, %L2010.preheader
  %value_phi398 = phi i64 [ %258, %L2010 ], [ 1, %L2010.preheader ]
  %value_phi400 = phi <2 x float> [ %257, %L2010 ], [ zeroinitializer, %L2010.preheader ]
  %value_phi401 = phi <2 x float> [ %255, %L2010 ], [ zeroinitializer, %L2010.preheader ]
  %244 = getelementptr [2 x float], ptr %7, i64 %value_phi398
  %245 = getelementptr [2 x float], ptr %244, i64 -1
  %pointerref403.sroa.0.0.copyload = load float, ptr %245, align 1
  %pointerref403.sroa.2.0..sroa_idx = getelementptr [2 x float], ptr %244, i64 -1, i64 1
  %pointerref403.sroa.2.0.copyload = load float, ptr %pointerref403.sroa.2.0..sroa_idx, align 1
  %246 = insertelement <2 x float> poison, float %pointerref403.sroa.0.0.copyload, i64 0
  %res.i512 = shufflevector <2 x float> %246, <2 x float> poison, <2 x i32> zeroinitializer
  %247 = insertelement <2 x float> poison, float %pointerref403.sroa.2.0.copyload, i64 0
  %res.i513 = shufflevector <2 x float> %247, <2 x float> poison, <2 x i32> zeroinitializer
  %248 = add nuw i64 %value_phi398, 2305843009213693951
  %249 = mul i64 %248, %"A::Array.size.sroa.0.0.copyload"
  %250 = add i64 %243, %249
  %251 = shl i64 %250, 3
  %252 = getelementptr i8, ptr %2, i64 %251
  %res.i514 = load <4 x float>, ptr %252, align 4
  %res.i515 = shufflevector <4 x float> %res.i514, <4 x float> poison, <2 x i32> <i32 0, i32 2>
  %res.i516 = shufflevector <4 x float> %res.i514, <4 x float> poison, <2 x i32> <i32 1, i32 3>
  %253 = fneg <2 x float> %res.i516
  %254 = call <2 x float> @llvm.fma.v2f32(<2 x float> %res.i515, <2 x float> %res.i512, <2 x float> %value_phi401)
  %255 = call <2 x float> @llvm.fma.v2f32(<2 x float> %253, <2 x float> %res.i513, <2 x float> %254)
  %256 = call <2 x float> @llvm.fma.v2f32(<2 x float> %res.i515, <2 x float> %res.i513, <2 x float> %value_phi400)
  %257 = call <2 x float> @llvm.fma.v2f32(<2 x float> %res.i516, <2 x float> %res.i512, <2 x float> %256)
  %.not558.not = icmp eq i64 %value_phi398, %".n::Int64434"
  %258 = add nuw i64 %value_phi398, 1
  br i1 %.not558.not, label %L2048, label %L2010

L2048:                                            ; preds = %L2010, %L1992
  %value_phi407 = phi <2 x float> [ zeroinitializer, %L1992 ], [ %257, %L2010 ]
  %value_phi408 = phi <2 x float> [ zeroinitializer, %L1992 ], [ %255, %L2010 ]
  %259 = shl i64 %value_phi393, 3
  br i1 %6, label %L2055, label %L2069

L2055:                                            ; preds = %L2048
  %260 = getelementptr i8, ptr %8, i64 %259
  %261 = getelementptr i8, ptr %260, i64 -8
  %res.i527 = load <4 x float>, ptr %261, align 4
  %res.i528 = shufflevector <4 x float> %res.i527, <4 x float> poison, <2 x i32> <i32 0, i32 2>
  %res.i529 = shufflevector <4 x float> %res.i527, <4 x float> poison, <2 x i32> <i32 1, i32 3>
  %262 = insertelement <2 x float> poison, float %"\CE\B2::Float32", i64 0
  %res.i530 = shufflevector <2 x float> %262, <2 x float> poison, <2 x i32> zeroinitializer
  %263 = fmul <2 x float> %res.i530, %res.i528
  %264 = fmul <2 x float> %res.i530, %res.i529
  br label %L2069

L2069:                                            ; preds = %L2055, %L2048
  %value_phi409 = phi <2 x float> [ %263, %L2055 ], [ <float -0.000000e+00, float -0.000000e+00>, %L2048 ]
  %value_phi410 = phi <2 x float> [ %264, %L2055 ], [ <float -0.000000e+00, float -0.000000e+00>, %L2048 ]
  %265 = insertelement <2 x float> poison, float %"\CE\B1::Float32", i64 0
  %res.i517 = shufflevector <2 x float> %265, <2 x float> poison, <2 x i32> zeroinitializer
  %266 = call <2 x float> @llvm.fma.v2f32(<2 x float> %res.i517, <2 x float> %value_phi408, <2 x float> %value_phi409)
  %267 = call <2 x float> @llvm.fma.v2f32(<2 x float> %res.i517, <2 x float> %value_phi407, <2 x float> %value_phi410)
  %res.i519 = shufflevector <2 x float> %266, <2 x float> %267, <4 x i32> <i32 0, i32 2, i32 1, i32 3>
  %268 = getelementptr i8, ptr %8, i64 %259
  %269 = getelementptr i8, ptr %268, i64 -8
  store <4 x float> %res.i519, ptr %269, align 4
  %270 = add i64 %value_phi393, 2
  br label %L2087

L2087:                                            ; preds = %L2069, %L1987
  %value_phi411 = phi i64 [ %270, %L2069 ], [ %value_phi393, %L1987 ]
  %.not559 = icmp sgt i64 %value_phi411, %"m::Int64"
  br i1 %.not559, label %L2194, label %L2092

L2092:                                            ; preds = %L2087
  %".n::Int64435" = call i64 @llvm.smax.i64(i64 %"n::Int64", i64 0)
  %271 = icmp slt i64 %"n::Int64", 1
  br i1 %271, label %L2148, label %L2110.preheader

L2110.preheader:                                  ; preds = %L2092
  %272 = add i64 %value_phi411, 2305843009213693951
  br label %L2110

L2110:                                            ; preds = %L2110, %L2110.preheader
  %value_phi416 = phi i64 [ %287, %L2110 ], [ 1, %L2110.preheader ]
  %value_phi418 = phi <1 x float> [ %286, %L2110 ], [ zeroinitializer, %L2110.preheader ]
  %value_phi419 = phi <1 x float> [ %284, %L2110 ], [ zeroinitializer, %L2110.preheader ]
  %273 = getelementptr [2 x float], ptr %7, i64 %value_phi416
  %274 = getelementptr [2 x float], ptr %273, i64 -1
  %pointerref421.sroa.0.0.copyload = load float, ptr %274, align 1
  %pointerref421.sroa.2.0..sroa_idx = getelementptr [2 x float], ptr %273, i64 -1, i64 1
  %pointerref421.sroa.2.0.copyload = load float, ptr %pointerref421.sroa.2.0..sroa_idx, align 1
  %275 = insertelement <1 x float> poison, float %pointerref421.sroa.0.0.copyload, i64 0
  %276 = insertelement <1 x float> poison, float %pointerref421.sroa.2.0.copyload, i64 0
  %277 = add nuw i64 %value_phi416, 2305843009213693951
  %278 = mul i64 %277, %"A::Array.size.sroa.0.0.copyload"
  %279 = add i64 %272, %278
  %280 = shl i64 %279, 3
  %281 = getelementptr i8, ptr %2, i64 %280
  %res.i520 = load <2 x float>, ptr %281, align 4
  %res.i521 = shufflevector <2 x float> %res.i520, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i522 = shufflevector <2 x float> %res.i520, <2 x float> poison, <1 x i32> <i32 1>
  %282 = fneg <1 x float> %res.i522
  %283 = call <1 x float> @llvm.fma.v1f32(<1 x float> %res.i521, <1 x float> %275, <1 x float> %value_phi419)
  %284 = call <1 x float> @llvm.fma.v1f32(<1 x float> %282, <1 x float> %276, <1 x float> %283)
  %285 = call <1 x float> @llvm.fma.v1f32(<1 x float> %res.i521, <1 x float> %276, <1 x float> %value_phi418)
  %286 = call <1 x float> @llvm.fma.v1f32(<1 x float> %res.i522, <1 x float> %275, <1 x float> %285)
  %.not560.not = icmp eq i64 %value_phi416, %".n::Int64435"
  %287 = add nuw i64 %value_phi416, 1
  br i1 %.not560.not, label %L2148, label %L2110

L2148:                                            ; preds = %L2110, %L2092
  %value_phi425 = phi <1 x float> [ zeroinitializer, %L2092 ], [ %286, %L2110 ]
  %value_phi426 = phi <1 x float> [ zeroinitializer, %L2092 ], [ %284, %L2110 ]
  %288 = shl i64 %value_phi411, 3
  br i1 %6, label %L2155, label %L2169

L2155:                                            ; preds = %L2148
  %289 = getelementptr i8, ptr %8, i64 %288
  %290 = getelementptr i8, ptr %289, i64 -8
  %res.i524 = load <2 x float>, ptr %290, align 4
  %res.i525 = shufflevector <2 x float> %res.i524, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i526 = shufflevector <2 x float> %res.i524, <2 x float> poison, <1 x i32> <i32 1>
  %291 = insertelement <1 x float> poison, float %"\CE\B2::Float32", i64 0
  %292 = fmul <1 x float> %291, %res.i525
  %293 = fmul <1 x float> %291, %res.i526
  br label %L2169

L2169:                                            ; preds = %L2155, %L2148
  %value_phi427 = phi <1 x float> [ %292, %L2155 ], [ <float -0.000000e+00>, %L2148 ]
  %value_phi428 = phi <1 x float> [ %293, %L2155 ], [ <float -0.000000e+00>, %L2148 ]
  %294 = insertelement <1 x float> poison, float %"\CE\B1::Float32", i64 0
  %295 = call <1 x float> @llvm.fma.v1f32(<1 x float> %294, <1 x float> %value_phi426, <1 x float> %value_phi427)
  %296 = call <1 x float> @llvm.fma.v1f32(<1 x float> %294, <1 x float> %value_phi425, <1 x float> %value_phi428)
  %res.i523 = shufflevector <1 x float> %295, <1 x float> %296, <2 x i32> <i32 0, i32 1>
  %297 = getelementptr i8, ptr %8, i64 %288
  %298 = getelementptr i8, ptr %297, i64 -8
  store <2 x float> %res.i523, ptr %298, align 4
  br label %L2194

L2194:                                            ; preds = %L2169, %L2087, %L1661, %L1409
  ret void
}
