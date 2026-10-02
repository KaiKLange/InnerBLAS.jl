; Function Signature: gemv_kernel!(InnerBLAS.Vectorized{16, 4}, InnerBLAS.UnitStride, InnerBLAS.NoTrans, Base.Complex{Float32}, Array{Base.Complex{Float32}, 2}, Array{Base.Complex{Float32}, 1}, Base.Complex{Float32}, Array{Base.Complex{Float32}, 1}, Int64, Int64, Nothing)
; Function Attrs: noinline
define void @"julia_gemv_kernel!_12277"(ptr nocapture noundef nonnull readonly align 4 dereferenceable(8) %"\CE\B1::Complex", ptr noundef nonnull align 8 dereferenceable(32) %"A::Array", ptr noundef nonnull align 8 dereferenceable(24) %"x::Array", ptr nocapture noundef nonnull readonly align 4 dereferenceable(8) %"\CE\B2::Complex", ptr noundef nonnull align 8 dereferenceable(24) %"y::Array", i64 signext %"m::Int64", i64 signext %"n::Int64") #0 {
top:
  %"new::Tuple" = alloca [4 x [1 x <16 x float>]], align 16
  %"new::Tuple31" = alloca [4 x [1 x <16 x float>]], align 16
  %0 = alloca [32 x i64], align 16
  %1 = alloca [32 x i64], align 16
  %2 = alloca [16 x i64], align 16
  %3 = alloca [16 x i64], align 16
  %4 = icmp sgt i64 %"m::Int64", 4611686018427387903
  br i1 %4, label %L4, label %L6

L4:                                               ; preds = %top
  call void @j_throw_vectorized_length_12552(ptr nonnull @"jl_sym#gemv!#12553.jit", i64 signext %"m::Int64") #4
  unreachable

L6:                                               ; preds = %top
  %5 = icmp sgt i64 %"n::Int64", 4611686018427387903
  br i1 %5, label %L9, label %L11

L9:                                               ; preds = %L6
  call void @j_throw_vectorized_length_12552(ptr nonnull @"jl_sym#gemv!#12553.jit", i64 signext %"n::Int64") #4
  unreachable

L11:                                              ; preds = %L6
  %6 = load ptr, ptr %"A::Array", align 8
  %"A::Array.size_ptr" = getelementptr inbounds i8, ptr %"A::Array", i64 16
  %"A::Array.size.sroa.0.0.copyload" = load i64, ptr %"A::Array.size_ptr", align 8
  %7 = shl i64 %"m::Int64", 3
  %8 = mul i64 %7, %"n::Int64"
  %9 = icmp slt i64 %8, 1048576
  br i1 %9, label %L2050, label %L23

L23:                                              ; preds = %L11
  %"\CE\B2::Complex.unbox" = load float, ptr %"\CE\B2::Complex", align 4
  %10 = fcmp une float %"\CE\B2::Complex.unbox", 0.000000e+00
  %"\CE\B2::Complex.im_ptr" = getelementptr inbounds i8, ptr %"\CE\B2::Complex", i64 4
  %"\CE\B2::Complex.im_ptr.unbox" = load float, ptr %"\CE\B2::Complex.im_ptr", align 4
  %11 = fcmp une float %"\CE\B2::Complex.im_ptr.unbox", 0.000000e+00
  %.not921 = or i1 %10, %11
  br i1 %.not921, label %L2050, label %L29

L29:                                              ; preds = %L23
  %12 = load ptr, ptr %"x::Array", align 8
  %13 = load ptr, ptr %"y::Array", align 8
  %.not990 = icmp slt i64 %"m::Int64", 64
  br i1 %.not990, label %L72.preheader, label %L44.preheader

L44.preheader:                                    ; preds = %L44.preheader, %L29
  %indvar = phi i64 [ %indvar.next, %L44.preheader ], [ 0, %L29 ]
  %value_phi991 = phi i64 [ %15, %L44.preheader ], [ 1, %L29 ]
  %14 = shl i64 %indvar, 9
  %scevgep = getelementptr i8, ptr %13, i64 %14
  call void @llvm.memset.p0.i64(ptr noundef nonnull align 4 dereferenceable(512) %scevgep, i8 0, i64 512, i1 false)
  %15 = add i64 %value_phi991, 64
  %16 = add i64 %value_phi991, 127
  %.not = icmp sgt i64 %16, %"m::Int64"
  %indvar.next = add i64 %indvar, 1
  br i1 %.not, label %L72.preheader, label %L44.preheader

L72.preheader:                                    ; preds = %L44.preheader, %L29
  %value_phi.lcssa = phi i64 [ 1, %L29 ], [ %15, %L44.preheader ]
  %17 = add i64 %value_phi.lcssa, 15
  %.not923992 = icmp sgt i64 %17, %"m::Int64"
  br i1 %.not923992, label %L90, label %L77.lr.ph

L77.lr.ph:                                        ; preds = %L72.preheader
  %invariant.gep = getelementptr i8, ptr %13, i64 -8
  br label %L77

L77:                                              ; preds = %L77, %L77.lr.ph
  %value_phi6993 = phi i64 [ %value_phi.lcssa, %L77.lr.ph ], [ %19, %L77 ]
  %18 = shl i64 %value_phi6993, 3
  %gep1028 = getelementptr i8, ptr %invariant.gep, i64 %18
  store <32 x float> zeroinitializer, ptr %gep1028, align 4
  %19 = add i64 %value_phi6993, 16
  %20 = add i64 %value_phi6993, 31
  %.not923 = icmp sgt i64 %20, %"m::Int64"
  br i1 %.not923, label %L90, label %L77

L90:                                              ; preds = %L77, %L72.preheader
  %value_phi6.lcssa = phi i64 [ %value_phi.lcssa, %L72.preheader ], [ %19, %L77 ]
  %21 = add nsw i64 %"m::Int64", 1
  %22 = sub i64 %21, %value_phi6.lcssa
  %23 = icmp slt i64 %22, 8
  br i1 %23, label %L106, label %L94

L94:                                              ; preds = %L90
  %24 = shl i64 %value_phi6.lcssa, 3
  %25 = getelementptr i8, ptr %13, i64 %24
  %26 = getelementptr i8, ptr %25, i64 -8
  store <16 x float> zeroinitializer, ptr %26, align 4
  %27 = add i64 %value_phi6.lcssa, 8
  %28 = sub i64 %"m::Int64", %value_phi6.lcssa
  %.pre1102 = add i64 %28, -7
  br label %L106

L106:                                             ; preds = %L94, %L90
  %.pre-phi = phi i64 [ %22, %L90 ], [ %.pre1102, %L94 ]
  %value_phi7 = phi i64 [ %value_phi6.lcssa, %L90 ], [ %27, %L94 ]
  %29 = icmp slt i64 %.pre-phi, 4
  br i1 %29, label %L123, label %L111

L111:                                             ; preds = %L106
  %30 = shl i64 %value_phi7, 3
  %31 = getelementptr i8, ptr %13, i64 %30
  %32 = getelementptr i8, ptr %31, i64 -8
  store <8 x float> zeroinitializer, ptr %32, align 4
  %33 = add i64 %value_phi7, 4
  %34 = sub i64 %"m::Int64", %value_phi7
  %.pre1104 = add i64 %34, -3
  br label %L123

L123:                                             ; preds = %L111, %L106
  %.pre-phi1105 = phi i64 [ %.pre-phi, %L106 ], [ %.pre1104, %L111 ]
  %value_phi8 = phi i64 [ %value_phi7, %L106 ], [ %33, %L111 ]
  %35 = icmp slt i64 %.pre-phi1105, 2
  br i1 %35, label %L140, label %L128

L128:                                             ; preds = %L123
  %36 = shl i64 %value_phi8, 3
  %37 = getelementptr i8, ptr %13, i64 %36
  %38 = getelementptr i8, ptr %37, i64 -8
  store <4 x float> zeroinitializer, ptr %38, align 4
  %39 = add i64 %value_phi8, 2
  br label %L140

L140:                                             ; preds = %L128, %L123
  %value_phi9 = phi i64 [ %39, %L128 ], [ %value_phi8, %L123 ]
  %40 = sub i64 %"m::Int64", %value_phi9
  %41 = icmp ugt i64 %40, 9223372036854775806
  br i1 %41, label %L152, label %L145

L145:                                             ; preds = %L140
  %pointerset_idx = shl i64 %value_phi9, 3
  %42 = getelementptr i8, ptr %13, i64 %pointerset_idx
  %pointerset_ptr = getelementptr i8, ptr %42, i64 -8
  store i64 0, ptr %pointerset_ptr, align 1
  br label %L152

L152:                                             ; preds = %L145, %L140
  %.not9241000 = icmp slt i64 %"n::Int64", 4
  br i1 %.not9241000, label %L793.preheader, label %L158.lr.ph

L158.lr.ph:                                       ; preds = %L152
  %43 = getelementptr inbounds i8, ptr %"new::Tuple", i64 64
  %44 = getelementptr inbounds i8, ptr %"new::Tuple", i64 128
  %45 = getelementptr inbounds i8, ptr %"new::Tuple", i64 192
  %46 = getelementptr inbounds i8, ptr %"new::Tuple31", i64 64
  %47 = getelementptr inbounds i8, ptr %"new::Tuple31", i64 128
  %48 = getelementptr inbounds i8, ptr %"new::Tuple31", i64 192
  %.not925995 = icmp slt i64 %"m::Int64", 16
  %invariant.gep1029 = getelementptr i8, ptr %13, i64 -8
  br label %L158

L793.preheader:                                   ; preds = %L791, %L152
  %value_phi10.lcssa = phi i64 [ 1, %L152 ], [ %110, %L791 ]
  %.not9291008 = icmp sgt i64 %value_phi10.lcssa, %"n::Int64"
  br i1 %.not9291008, label %L1354.preheader, label %L796.lr.ph

L796.lr.ph:                                       ; preds = %L793.preheader
  %.not9301003 = icmp slt i64 %"m::Int64", 16
  %invariant.gep1038 = getelementptr i8, ptr %13, i64 -8
  br label %L796

L158:                                             ; preds = %L791, %L158.lr.ph
  %value_phi101001 = phi i64 [ 1, %L158.lr.ph ], [ %110, %L791 ]
  %49 = getelementptr [2 x float], ptr %12, i64 %value_phi101001
  %50 = getelementptr [2 x float], ptr %49, i64 -1
  %pointerref.sroa.0.0.copyload = load float, ptr %50, align 1
  %51 = insertelement <16 x float> poison, float %pointerref.sroa.0.0.copyload, i64 0
  %res.i = shufflevector <16 x float> %51, <16 x float> poison, <16 x i32> zeroinitializer
  store <16 x float> %res.i, ptr %"new::Tuple", align 16
  %pointerref12.sroa.0.0.copyload = load float, ptr %49, align 1
  %52 = insertelement <16 x float> poison, float %pointerref12.sroa.0.0.copyload, i64 0
  %res.i770 = shufflevector <16 x float> %52, <16 x float> poison, <16 x i32> zeroinitializer
  store <16 x float> %res.i770, ptr %43, align 16
  %53 = getelementptr [2 x float], ptr %49, i64 1
  %pointerref15.sroa.0.0.copyload = load float, ptr %53, align 1
  %54 = insertelement <16 x float> poison, float %pointerref15.sroa.0.0.copyload, i64 0
  %res.i771 = shufflevector <16 x float> %54, <16 x float> poison, <16 x i32> zeroinitializer
  store <16 x float> %res.i771, ptr %44, align 16
  %55 = getelementptr [2 x float], ptr %49, i64 2
  %pointerref18.sroa.0.0.copyload = load float, ptr %55, align 1
  %56 = insertelement <16 x float> poison, float %pointerref18.sroa.0.0.copyload, i64 0
  %res.i772 = shufflevector <16 x float> %56, <16 x float> poison, <16 x i32> zeroinitializer
  store <16 x float> %res.i772, ptr %45, align 16
  %pointerref21.sroa.1.0..sroa_idx = getelementptr [2 x float], ptr %49, i64 -1, i64 1
  %pointerref21.sroa.1.0.copyload = load float, ptr %pointerref21.sroa.1.0..sroa_idx, align 1
  %57 = insertelement <16 x float> poison, float %pointerref21.sroa.1.0.copyload, i64 0
  %res.i773 = shufflevector <16 x float> %57, <16 x float> poison, <16 x i32> zeroinitializer
  store <16 x float> %res.i773, ptr %"new::Tuple31", align 16
  %pointerref23.sroa.1.0..sroa_idx = getelementptr [2 x float], ptr %12, i64 %value_phi101001, i64 1
  %pointerref23.sroa.1.0.copyload = load float, ptr %pointerref23.sroa.1.0..sroa_idx, align 1
  %58 = insertelement <16 x float> poison, float %pointerref23.sroa.1.0.copyload, i64 0
  %res.i774 = shufflevector <16 x float> %58, <16 x float> poison, <16 x i32> zeroinitializer
  store <16 x float> %res.i774, ptr %46, align 16
  %pointerref26.sroa.1.0..sroa_idx = getelementptr [2 x float], ptr %49, i64 1, i64 1
  %pointerref26.sroa.1.0.copyload = load float, ptr %pointerref26.sroa.1.0..sroa_idx, align 1
  %59 = insertelement <16 x float> poison, float %pointerref26.sroa.1.0.copyload, i64 0
  %res.i775 = shufflevector <16 x float> %59, <16 x float> poison, <16 x i32> zeroinitializer
  store <16 x float> %res.i775, ptr %47, align 16
  %pointerref29.sroa.1.0..sroa_idx = getelementptr [2 x float], ptr %49, i64 2, i64 1
  %pointerref29.sroa.1.0.copyload = load float, ptr %pointerref29.sroa.1.0..sroa_idx, align 1
  %60 = insertelement <16 x float> poison, float %pointerref29.sroa.1.0.copyload, i64 0
  %res.i776 = shufflevector <16 x float> %60, <16 x float> poison, <16 x i32> zeroinitializer
  store <16 x float> %res.i776, ptr %48, align 16
  br i1 %.not925995, label %L278.preheader, label %L213.lr.ph

L213.lr.ph:                                       ; preds = %L158
  %61 = add i64 %value_phi101001, 2305843009213693950
  br label %L213

L278.preheader:                                   ; preds = %L266, %L158
  %value_phi32.lcssa = phi i64 [ 1, %L158 ], [ %64, %L266 ]
  %.not927998 = icmp sgt i64 %value_phi32.lcssa, %"m::Int64"
  br i1 %.not927998, label %L791, label %L787

L213:                                             ; preds = %L266, %L213.lr.ph
  %value_phi32996 = phi i64 [ 1, %L213.lr.ph ], [ %64, %L266 ]
  %62 = shl i64 %value_phi32996, 3
  %gep1030 = getelementptr i8, ptr %invariant.gep1029, i64 %62
  %res.i777 = load <32 x float>, ptr %gep1030, align 4
  %res.i778 = shufflevector <32 x float> %res.i777, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i779 = shufflevector <32 x float> %res.i777, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %63 = add i64 %value_phi32996, 2305843009213693951
  br label %pass40

L266:                                             ; preds = %pass40
  %res.i783 = shufflevector <16 x float> %538, <16 x float> %540, <32 x i32> <i32 0, i32 16, i32 1, i32 17, i32 2, i32 18, i32 3, i32 19, i32 4, i32 20, i32 5, i32 21, i32 6, i32 22, i32 7, i32 23, i32 8, i32 24, i32 9, i32 25, i32 10, i32 26, i32 11, i32 27, i32 12, i32 28, i32 13, i32 29, i32 14, i32 30, i32 15, i32 31>
  store <32 x float> %res.i783, ptr %gep1030, align 4
  %64 = add i64 %value_phi32996, 16
  %65 = add i64 %value_phi32996, 31
  %.not925 = icmp sgt i64 %65, %"m::Int64"
  br i1 %.not925, label %L278.preheader, label %L213

L787:                                             ; preds = %L787, %L278.preheader
  %value_phi47999 = phi i64 [ %109, %L787 ], [ %value_phi32.lcssa, %L278.preheader ]
  %66 = add i64 %value_phi47999, 2305843009213693951
  %67 = add i64 %value_phi101001, 2
  %68 = mul i64 %67, %"A::Array.size.sroa.0.0.copyload"
  %69 = add i64 %66, %68
  %70 = shl i64 %69, 3
  %71 = getelementptr i8, ptr %6, i64 %70
  %pointerref52.sroa.5.0..sroa_idx.3 = getelementptr inbounds i8, ptr %71, i64 4
  %pointerref52.sroa.5.0.copyload.3 = load float, ptr %pointerref52.sroa.5.0..sroa_idx.3, align 1
  %pointerref54.sroa.0.0.copyload.3 = load float, ptr %55, align 1
  %pointerref52.sroa.0.0.copyload.3 = load float, ptr %71, align 1
  %pointerref54.sroa.5.0.copyload.3 = load float, ptr %pointerref29.sroa.1.0..sroa_idx, align 1
  %72 = add i64 %value_phi101001, 1
  %73 = mul i64 %72, %"A::Array.size.sroa.0.0.copyload"
  %74 = add i64 %66, %73
  %75 = shl i64 %74, 3
  %76 = getelementptr i8, ptr %6, i64 %75
  %pointerref52.sroa.5.0..sroa_idx.2 = getelementptr inbounds i8, ptr %76, i64 4
  %pointerref52.sroa.5.0.copyload.2 = load float, ptr %pointerref52.sroa.5.0..sroa_idx.2, align 1
  %pointerref54.sroa.0.0.copyload.2 = load float, ptr %53, align 1
  %pointerref52.sroa.0.0.copyload.2 = load float, ptr %76, align 1
  %pointerref54.sroa.5.0.copyload.2 = load float, ptr %pointerref26.sroa.1.0..sroa_idx, align 1
  %77 = mul i64 %value_phi101001, %"A::Array.size.sroa.0.0.copyload"
  %78 = add i64 %66, %77
  %79 = shl i64 %78, 3
  %80 = getelementptr i8, ptr %6, i64 %79
  %pointerref52.sroa.5.0..sroa_idx.1 = getelementptr inbounds i8, ptr %80, i64 4
  %pointerref52.sroa.5.0.copyload.1 = load float, ptr %pointerref52.sroa.5.0..sroa_idx.1, align 1
  %pointerref54.sroa.0.0.copyload.1 = load float, ptr %49, align 1
  %pointerref52.sroa.0.0.copyload.1 = load float, ptr %80, align 1
  %pointerref54.sroa.5.0.copyload.1 = load float, ptr %pointerref23.sroa.1.0..sroa_idx, align 1
  %81 = add i64 %value_phi101001, 2305843009213693951
  %82 = mul i64 %81, %"A::Array.size.sroa.0.0.copyload"
  %83 = add i64 %66, %82
  %84 = shl i64 %83, 3
  %85 = getelementptr i8, ptr %6, i64 %84
  %pointerref52.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %85, i64 4
  %pointerref52.sroa.5.0.copyload = load float, ptr %pointerref52.sroa.5.0..sroa_idx, align 1
  %pointerref54.sroa.0.0.copyload = load float, ptr %50, align 1
  %pointerref52.sroa.0.0.copyload = load float, ptr %85, align 1
  %pointerref54.sroa.5.0.copyload = load float, ptr %pointerref21.sroa.1.0..sroa_idx, align 1
  %gep1032 = getelementptr [2 x float], ptr %invariant.gep1029, i64 %value_phi47999
  %86 = load i64, ptr %gep1032, align 1
  %.sroa.0.sroa.6.0.extract.shift = lshr i64 %86, 32
  %.sroa.0.sroa.6.0.extract.trunc = trunc i64 %.sroa.0.sroa.6.0.extract.shift to i32
  %87 = bitcast i32 %.sroa.0.sroa.6.0.extract.trunc to float
  %88 = call float @llvm.fma.f32(float %pointerref52.sroa.0.0.copyload, float %pointerref54.sroa.5.0.copyload, float %87)
  %89 = call float @llvm.fma.f32(float %pointerref52.sroa.5.0.copyload, float %pointerref54.sroa.0.0.copyload, float %88)
  %90 = call float @llvm.fma.f32(float %pointerref52.sroa.0.0.copyload.1, float %pointerref54.sroa.5.0.copyload.1, float %89)
  %91 = call float @llvm.fma.f32(float %pointerref52.sroa.5.0.copyload.1, float %pointerref54.sroa.0.0.copyload.1, float %90)
  %92 = call float @llvm.fma.f32(float %pointerref52.sroa.0.0.copyload.2, float %pointerref54.sroa.5.0.copyload.2, float %91)
  %93 = call float @llvm.fma.f32(float %pointerref52.sroa.5.0.copyload.2, float %pointerref54.sroa.0.0.copyload.2, float %92)
  %94 = call float @llvm.fma.f32(float %pointerref52.sroa.0.0.copyload.3, float %pointerref54.sroa.5.0.copyload.3, float %93)
  %95 = call float @llvm.fma.f32(float %pointerref52.sroa.5.0.copyload.3, float %pointerref54.sroa.0.0.copyload.3, float %94)
  %96 = fneg float %pointerref52.sroa.5.0.copyload.3
  %97 = fneg float %pointerref52.sroa.5.0.copyload.2
  %98 = fneg float %pointerref52.sroa.5.0.copyload.1
  %99 = fneg float %pointerref52.sroa.5.0.copyload
  %.sroa.0.sroa.0.0.extract.trunc = trunc i64 %86 to i32
  %100 = bitcast i32 %.sroa.0.sroa.0.0.extract.trunc to float
  %101 = call float @llvm.fma.f32(float %pointerref52.sroa.0.0.copyload, float %pointerref54.sroa.0.0.copyload, float %100)
  %102 = call float @llvm.fma.f32(float %99, float %pointerref54.sroa.5.0.copyload, float %101)
  %103 = call float @llvm.fma.f32(float %pointerref52.sroa.0.0.copyload.1, float %pointerref54.sroa.0.0.copyload.1, float %102)
  %104 = call float @llvm.fma.f32(float %98, float %pointerref54.sroa.5.0.copyload.1, float %103)
  %105 = call float @llvm.fma.f32(float %pointerref52.sroa.0.0.copyload.2, float %pointerref54.sroa.0.0.copyload.2, float %104)
  %106 = call float @llvm.fma.f32(float %97, float %pointerref54.sroa.5.0.copyload.2, float %105)
  %107 = call float @llvm.fma.f32(float %pointerref52.sroa.0.0.copyload.3, float %pointerref54.sroa.0.0.copyload.3, float %106)
  %108 = call float @llvm.fma.f32(float %96, float %pointerref54.sroa.5.0.copyload.3, float %107)
  %pointerset_idx67 = shl i64 %value_phi47999, 3
  %gep1034 = getelementptr i8, ptr %invariant.gep1029, i64 %pointerset_idx67
  store float %108, ptr %gep1034, align 1
  %gep1034.sroa_idx = getelementptr inbounds i8, ptr %gep1034, i64 4
  store float %95, ptr %gep1034.sroa_idx, align 1
  %109 = add i64 %value_phi47999, 1
  %.not927 = icmp sgt i64 %109, %"m::Int64"
  br i1 %.not927, label %L791, label %L787

L791:                                             ; preds = %L787, %L278.preheader
  %110 = add i64 %value_phi101001, 4
  %111 = add i64 %value_phi101001, 7
  %.not924 = icmp sgt i64 %111, %"n::Int64"
  br i1 %.not924, label %L793.preheader, label %L158

L1354.preheader:                                  ; preds = %L1351, %L793.preheader
  br i1 %.not990, label %L1406.preheader, label %L1360.preheader.lr.ph

L1360.preheader.lr.ph:                            ; preds = %L1354.preheader
  %invariant.gep1040 = getelementptr i8, ptr %13, i64 -8
  br label %L1360.preheader

L796:                                             ; preds = %L1351, %L796.lr.ph
  %value_phi1791009 = phi i64 [ %value_phi10.lcssa, %L796.lr.ph ], [ %145, %L1351 ]
  %112 = getelementptr [2 x float], ptr %12, i64 %value_phi1791009
  %113 = getelementptr [2 x float], ptr %112, i64 -1
  %pointerref181.sroa.0.0.copyload = load float, ptr %113, align 1
  %114 = insertelement <16 x float> poison, float %pointerref181.sroa.0.0.copyload, i64 0
  %res.i784 = shufflevector <16 x float> %114, <16 x float> poison, <16 x i32> zeroinitializer
  %pointerref183.sroa.1.0..sroa_idx = getelementptr [2 x float], ptr %112, i64 -1, i64 1
  %pointerref183.sroa.1.0.copyload = load float, ptr %pointerref183.sroa.1.0..sroa_idx, align 1
  %115 = insertelement <16 x float> poison, float %pointerref183.sroa.1.0.copyload, i64 0
  %res.i785 = shufflevector <16 x float> %115, <16 x float> poison, <16 x i32> zeroinitializer
  br i1 %.not9301003, label %L852.preheader, label %L811.lr.ph

L811.lr.ph:                                       ; preds = %L796
  %116 = add i64 %value_phi1791009, 2305843009213693951
  %117 = mul i64 %116, %"A::Array.size.sroa.0.0.copyload"
  %118 = add i64 %117, 2305843009213693951
  br label %L811

L852.preheader:                                   ; preds = %L811, %L796
  %value_phi184.lcssa = phi i64 [ 1, %L796 ], [ %131, %L811 ]
  %.not9311006 = icmp sgt i64 %value_phi184.lcssa, %"m::Int64"
  br i1 %.not9311006, label %L1351, label %L1345.lr.ph

L1345.lr.ph:                                      ; preds = %L852.preheader
  %119 = add i64 %value_phi1791009, 2305843009213693951
  %120 = mul i64 %119, %"A::Array.size.sroa.0.0.copyload"
  %121 = add i64 %120, 2305843009213693951
  br label %L1345

L811:                                             ; preds = %L811, %L811.lr.ph
  %value_phi1841004 = phi i64 [ 1, %L811.lr.ph ], [ %131, %L811 ]
  %122 = shl i64 %value_phi1841004, 3
  %gep1039 = getelementptr i8, ptr %invariant.gep1038, i64 %122
  %res.i786 = load <32 x float>, ptr %gep1039, align 4
  %res.i787 = shufflevector <32 x float> %res.i786, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i788 = shufflevector <32 x float> %res.i786, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %123 = add i64 %118, %value_phi1841004
  %124 = shl i64 %123, 3
  %125 = getelementptr i8, ptr %6, i64 %124
  %res.i789 = load <32 x float>, ptr %125, align 4
  %res.i790 = shufflevector <32 x float> %res.i789, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i791 = shufflevector <32 x float> %res.i789, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %126 = fneg <16 x float> %res.i791
  %127 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i790, <16 x float> %res.i784, <16 x float> %res.i787)
  %128 = call <16 x float> @llvm.fma.v16f32(<16 x float> %126, <16 x float> %res.i785, <16 x float> %127)
  %129 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i790, <16 x float> %res.i785, <16 x float> %res.i788)
  %130 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i791, <16 x float> %res.i784, <16 x float> %129)
  %res.i792 = shufflevector <16 x float> %128, <16 x float> %130, <32 x i32> <i32 0, i32 16, i32 1, i32 17, i32 2, i32 18, i32 3, i32 19, i32 4, i32 20, i32 5, i32 21, i32 6, i32 22, i32 7, i32 23, i32 8, i32 24, i32 9, i32 25, i32 10, i32 26, i32 11, i32 27, i32 12, i32 28, i32 13, i32 29, i32 14, i32 30, i32 15, i32 31>
  store <32 x float> %res.i792, ptr %gep1039, align 4
  %131 = add i64 %value_phi1841004, 16
  %132 = add i64 %value_phi1841004, 31
  %.not930 = icmp sgt i64 %132, %"m::Int64"
  br i1 %.not930, label %L852.preheader, label %L811

L1345:                                            ; preds = %L1345, %L1345.lr.ph
  %value_phi1851007 = phi i64 [ %value_phi184.lcssa, %L1345.lr.ph ], [ %144, %L1345 ]
  %133 = getelementptr [2 x float], ptr %13, i64 %value_phi1851007
  %pointerref187.sroa.6.0..sroa_idx = getelementptr [2 x float], ptr %133, i64 -1, i64 1
  %pointerref187.sroa.6.0.copyload = load float, ptr %pointerref187.sroa.6.0..sroa_idx, align 1
  %134 = add i64 %121, %value_phi1851007
  %135 = shl i64 %134, 3
  %136 = getelementptr i8, ptr %6, i64 %135
  %pointerref188.sroa.0.0.copyload = load float, ptr %136, align 1
  %pointerref188.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %136, i64 4
  %pointerref188.sroa.5.0.copyload = load float, ptr %pointerref188.sroa.5.0..sroa_idx, align 1
  %pointerref190.sroa.0.0.copyload = load float, ptr %113, align 1
  %pointerref190.sroa.5.0.copyload = load float, ptr %pointerref183.sroa.1.0..sroa_idx, align 1
  %137 = fneg float %pointerref188.sroa.5.0.copyload
  %138 = getelementptr [2 x float], ptr %133, i64 -1
  %pointerref187.sroa.0.0.copyload = load float, ptr %138, align 1
  %139 = call float @llvm.fma.f32(float %pointerref188.sroa.0.0.copyload, float %pointerref190.sroa.0.0.copyload, float %pointerref187.sroa.0.0.copyload)
  %140 = call float @llvm.fma.f32(float %137, float %pointerref190.sroa.5.0.copyload, float %139)
  %141 = call float @llvm.fma.f32(float %pointerref188.sroa.0.0.copyload, float %pointerref190.sroa.5.0.copyload, float %pointerref187.sroa.6.0.copyload)
  %142 = call float @llvm.fma.f32(float %pointerref188.sroa.5.0.copyload, float %pointerref190.sroa.0.0.copyload, float %141)
  %pointerset_idx200 = shl i64 %value_phi1851007, 3
  %143 = getelementptr i8, ptr %13, i64 %pointerset_idx200
  %pointerset_ptr202 = getelementptr i8, ptr %143, i64 -8
  store float %140, ptr %pointerset_ptr202, align 1
  %"new::Complex199.sroa.2.0.pointerset_ptr202.sroa_idx" = getelementptr i8, ptr %143, i64 -4
  store float %142, ptr %"new::Complex199.sroa.2.0.pointerset_ptr202.sroa_idx", align 1
  %144 = add i64 %value_phi1851007, 1
  %.not931 = icmp sgt i64 %144, %"m::Int64"
  br i1 %.not931, label %L1351, label %L1345

L1351:                                            ; preds = %L1345, %L852.preheader
  %145 = add i64 %value_phi1791009, 1
  %.not929 = icmp sgt i64 %145, %"n::Int64"
  br i1 %.not929, label %L1354.preheader, label %L796

L1360.preheader:                                  ; preds = %L1360.preheader, %L1360.preheader.lr.ph
  %value_phi3141011 = phi i64 [ 1, %L1360.preheader.lr.ph ], [ %165, %L1360.preheader ]
  %146 = load <2 x float>, ptr %"\CE\B1::Complex", align 4
  %res.i796 = shufflevector <2 x float> %146, <2 x float> poison, <16 x i32> zeroinitializer
  %res.i797 = shufflevector <2 x float> %146, <2 x float> poison, <16 x i32> <i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1>
  %147 = fneg <16 x float> %res.i797
  %148 = shl i64 %value_phi3141011, 3
  %gep1041 = getelementptr i8, ptr %invariant.gep1040, i64 %148
  %res.i793 = load <32 x float>, ptr %gep1041, align 4
  %res.i794 = shufflevector <32 x float> %res.i793, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i795 = shufflevector <32 x float> %res.i793, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %149 = fmul <16 x float> %res.i795, %147
  %150 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i796, <16 x float> %res.i794, <16 x float> %149)
  %151 = fmul <16 x float> %res.i794, %res.i797
  %152 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i796, <16 x float> %res.i795, <16 x float> %151)
  %res.i798 = shufflevector <16 x float> %150, <16 x float> %152, <32 x i32> <i32 0, i32 16, i32 1, i32 17, i32 2, i32 18, i32 3, i32 19, i32 4, i32 20, i32 5, i32 21, i32 6, i32 22, i32 7, i32 23, i32 8, i32 24, i32 9, i32 25, i32 10, i32 26, i32 11, i32 27, i32 12, i32 28, i32 13, i32 29, i32 14, i32 30, i32 15, i32 31>
  store <32 x float> %res.i798, ptr %gep1041, align 4
  %gep1041.1 = getelementptr i8, ptr %gep1041, i64 128
  %res.i793.1 = load <32 x float>, ptr %gep1041.1, align 4
  %res.i794.1 = shufflevector <32 x float> %res.i793.1, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i795.1 = shufflevector <32 x float> %res.i793.1, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %153 = fmul <16 x float> %res.i795.1, %147
  %154 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i796, <16 x float> %res.i794.1, <16 x float> %153)
  %155 = fmul <16 x float> %res.i794.1, %res.i797
  %156 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i796, <16 x float> %res.i795.1, <16 x float> %155)
  %res.i798.1 = shufflevector <16 x float> %154, <16 x float> %156, <32 x i32> <i32 0, i32 16, i32 1, i32 17, i32 2, i32 18, i32 3, i32 19, i32 4, i32 20, i32 5, i32 21, i32 6, i32 22, i32 7, i32 23, i32 8, i32 24, i32 9, i32 25, i32 10, i32 26, i32 11, i32 27, i32 12, i32 28, i32 13, i32 29, i32 14, i32 30, i32 15, i32 31>
  store <32 x float> %res.i798.1, ptr %gep1041.1, align 4
  %gep1041.2 = getelementptr i8, ptr %gep1041, i64 256
  %res.i793.2 = load <32 x float>, ptr %gep1041.2, align 4
  %res.i794.2 = shufflevector <32 x float> %res.i793.2, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i795.2 = shufflevector <32 x float> %res.i793.2, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %157 = fmul <16 x float> %res.i795.2, %147
  %158 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i796, <16 x float> %res.i794.2, <16 x float> %157)
  %159 = fmul <16 x float> %res.i794.2, %res.i797
  %160 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i796, <16 x float> %res.i795.2, <16 x float> %159)
  %res.i798.2 = shufflevector <16 x float> %158, <16 x float> %160, <32 x i32> <i32 0, i32 16, i32 1, i32 17, i32 2, i32 18, i32 3, i32 19, i32 4, i32 20, i32 5, i32 21, i32 6, i32 22, i32 7, i32 23, i32 8, i32 24, i32 9, i32 25, i32 10, i32 26, i32 11, i32 27, i32 12, i32 28, i32 13, i32 29, i32 14, i32 30, i32 15, i32 31>
  store <32 x float> %res.i798.2, ptr %gep1041.2, align 4
  %gep1041.3 = getelementptr i8, ptr %gep1041, i64 384
  %res.i793.3 = load <32 x float>, ptr %gep1041.3, align 4
  %res.i794.3 = shufflevector <32 x float> %res.i793.3, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i795.3 = shufflevector <32 x float> %res.i793.3, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %161 = fmul <16 x float> %res.i795.3, %147
  %162 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i796, <16 x float> %res.i794.3, <16 x float> %161)
  %163 = fmul <16 x float> %res.i794.3, %res.i797
  %164 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i796, <16 x float> %res.i795.3, <16 x float> %163)
  %res.i798.3 = shufflevector <16 x float> %162, <16 x float> %164, <32 x i32> <i32 0, i32 16, i32 1, i32 17, i32 2, i32 18, i32 3, i32 19, i32 4, i32 20, i32 5, i32 21, i32 6, i32 22, i32 7, i32 23, i32 8, i32 24, i32 9, i32 25, i32 10, i32 26, i32 11, i32 27, i32 12, i32 28, i32 13, i32 29, i32 14, i32 30, i32 15, i32 31>
  store <32 x float> %res.i798.3, ptr %gep1041.3, align 4
  %165 = add i64 %value_phi3141011, 64
  %166 = add i64 %value_phi3141011, 127
  %.not932 = icmp sgt i64 %166, %"m::Int64"
  br i1 %.not932, label %L1406.preheader, label %L1360.preheader

L1406.preheader:                                  ; preds = %L1360.preheader, %L1354.preheader
  %value_phi314.lcssa = phi i64 [ 1, %L1354.preheader ], [ %165, %L1360.preheader ]
  %167 = add i64 %value_phi314.lcssa, 15
  %.not9341013 = icmp sgt i64 %167, %"m::Int64"
  br i1 %.not9341013, label %L1442, label %L1411.lr.ph

L1411.lr.ph:                                      ; preds = %L1406.preheader
  %invariant.gep1042 = getelementptr i8, ptr %13, i64 -8
  %168 = load <2 x float>, ptr %"\CE\B1::Complex", align 4
  %res.i802 = shufflevector <2 x float> %168, <2 x float> poison, <16 x i32> zeroinitializer
  %res.i803 = shufflevector <2 x float> %168, <2 x float> poison, <16 x i32> <i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1>
  %169 = fneg <16 x float> %res.i803
  br label %L1411

L1411:                                            ; preds = %L1411, %L1411.lr.ph
  %value_phi3201014 = phi i64 [ %value_phi314.lcssa, %L1411.lr.ph ], [ %175, %L1411 ]
  %170 = shl i64 %value_phi3201014, 3
  %gep1043 = getelementptr i8, ptr %invariant.gep1042, i64 %170
  %res.i799 = load <32 x float>, ptr %gep1043, align 4
  %res.i800 = shufflevector <32 x float> %res.i799, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i801 = shufflevector <32 x float> %res.i799, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %171 = fmul <16 x float> %res.i801, %169
  %172 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i802, <16 x float> %res.i800, <16 x float> %171)
  %173 = fmul <16 x float> %res.i800, %res.i803
  %174 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i802, <16 x float> %res.i801, <16 x float> %173)
  %res.i804 = shufflevector <16 x float> %172, <16 x float> %174, <32 x i32> <i32 0, i32 16, i32 1, i32 17, i32 2, i32 18, i32 3, i32 19, i32 4, i32 20, i32 5, i32 21, i32 6, i32 22, i32 7, i32 23, i32 8, i32 24, i32 9, i32 25, i32 10, i32 26, i32 11, i32 27, i32 12, i32 28, i32 13, i32 29, i32 14, i32 30, i32 15, i32 31>
  store <32 x float> %res.i804, ptr %gep1043, align 4
  %175 = add i64 %value_phi3201014, 16
  %176 = add i64 %value_phi3201014, 31
  %.not934 = icmp sgt i64 %176, %"m::Int64"
  br i1 %.not934, label %L1442, label %L1411

L1442:                                            ; preds = %L1411, %L1406.preheader
  %value_phi320.lcssa = phi i64 [ %value_phi314.lcssa, %L1406.preheader ], [ %175, %L1411 ]
  %177 = sub i64 %21, %value_phi320.lcssa
  %178 = icmp slt i64 %177, 8
  br i1 %178, label %L1476, label %L1446

L1446:                                            ; preds = %L1442
  %179 = shl i64 %value_phi320.lcssa, 3
  %180 = getelementptr i8, ptr %13, i64 %179
  %181 = getelementptr i8, ptr %180, i64 -8
  %res.i805 = load <16 x float>, ptr %181, align 4
  %res.i806 = shufflevector <16 x float> %res.i805, <16 x float> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i807 = shufflevector <16 x float> %res.i805, <16 x float> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %182 = load <2 x float>, ptr %"\CE\B1::Complex", align 4
  %res.i808 = shufflevector <2 x float> %182, <2 x float> poison, <8 x i32> zeroinitializer
  %res.i809 = shufflevector <2 x float> %182, <2 x float> poison, <8 x i32> <i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1>
  %183 = fneg <8 x float> %res.i809
  %184 = fmul <8 x float> %res.i807, %183
  %185 = call <8 x float> @llvm.fma.v8f32(<8 x float> %res.i808, <8 x float> %res.i806, <8 x float> %184)
  %186 = fmul <8 x float> %res.i806, %res.i809
  %187 = call <8 x float> @llvm.fma.v8f32(<8 x float> %res.i808, <8 x float> %res.i807, <8 x float> %186)
  %res.i810 = shufflevector <8 x float> %185, <8 x float> %187, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  store <16 x float> %res.i810, ptr %181, align 4
  %188 = add i64 %value_phi320.lcssa, 8
  %189 = sub i64 %"m::Int64", %value_phi320.lcssa
  %.pre1107 = add i64 %189, -7
  br label %L1476

L1476:                                            ; preds = %L1446, %L1442
  %.pre-phi1108 = phi i64 [ %177, %L1442 ], [ %.pre1107, %L1446 ]
  %value_phi325 = phi i64 [ %value_phi320.lcssa, %L1442 ], [ %188, %L1446 ]
  %190 = icmp slt i64 %.pre-phi1108, 4
  br i1 %190, label %L1511, label %L1481

L1481:                                            ; preds = %L1476
  %191 = shl i64 %value_phi325, 3
  %192 = getelementptr i8, ptr %13, i64 %191
  %193 = getelementptr i8, ptr %192, i64 -8
  %res.i811 = load <8 x float>, ptr %193, align 4
  %res.i812 = shufflevector <8 x float> %res.i811, <8 x float> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i813 = shufflevector <8 x float> %res.i811, <8 x float> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %194 = load <2 x float>, ptr %"\CE\B1::Complex", align 4
  %res.i814 = shufflevector <2 x float> %194, <2 x float> poison, <4 x i32> zeroinitializer
  %res.i815 = shufflevector <2 x float> %194, <2 x float> poison, <4 x i32> <i32 1, i32 1, i32 1, i32 1>
  %195 = fneg <4 x float> %res.i815
  %196 = fmul <4 x float> %res.i813, %195
  %197 = call <4 x float> @llvm.fma.v4f32(<4 x float> %res.i814, <4 x float> %res.i812, <4 x float> %196)
  %198 = fmul <4 x float> %res.i812, %res.i815
  %199 = call <4 x float> @llvm.fma.v4f32(<4 x float> %res.i814, <4 x float> %res.i813, <4 x float> %198)
  %res.i816 = shufflevector <4 x float> %197, <4 x float> %199, <8 x i32> <i32 0, i32 4, i32 1, i32 5, i32 2, i32 6, i32 3, i32 7>
  store <8 x float> %res.i816, ptr %193, align 4
  %200 = add i64 %value_phi325, 4
  %201 = sub i64 %"m::Int64", %value_phi325
  %.pre1110 = add i64 %201, -3
  br label %L1511

L1511:                                            ; preds = %L1481, %L1476
  %.pre-phi1111 = phi i64 [ %.pre-phi1108, %L1476 ], [ %.pre1110, %L1481 ]
  %value_phi328 = phi i64 [ %value_phi325, %L1476 ], [ %200, %L1481 ]
  %202 = icmp slt i64 %.pre-phi1111, 2
  br i1 %202, label %L1546, label %L1516

L1516:                                            ; preds = %L1511
  %203 = shl i64 %value_phi328, 3
  %204 = getelementptr i8, ptr %13, i64 %203
  %205 = getelementptr i8, ptr %204, i64 -8
  %res.i817 = load <4 x float>, ptr %205, align 4
  %res.i818 = shufflevector <4 x float> %res.i817, <4 x float> poison, <2 x i32> <i32 0, i32 2>
  %res.i819 = shufflevector <4 x float> %res.i817, <4 x float> poison, <2 x i32> <i32 1, i32 3>
  %206 = load <2 x float>, ptr %"\CE\B1::Complex", align 4
  %res.i820 = shufflevector <2 x float> %206, <2 x float> poison, <2 x i32> zeroinitializer
  %res.i821 = shufflevector <2 x float> %206, <2 x float> poison, <2 x i32> <i32 1, i32 1>
  %207 = fneg <2 x float> %res.i821
  %208 = fmul <2 x float> %res.i819, %207
  %209 = call <2 x float> @llvm.fma.v2f32(<2 x float> %res.i820, <2 x float> %res.i818, <2 x float> %208)
  %210 = fmul <2 x float> %res.i818, %res.i821
  %211 = call <2 x float> @llvm.fma.v2f32(<2 x float> %res.i820, <2 x float> %res.i819, <2 x float> %210)
  %res.i822 = shufflevector <2 x float> %209, <2 x float> %211, <4 x i32> <i32 0, i32 2, i32 1, i32 3>
  store <4 x float> %res.i822, ptr %205, align 4
  %212 = add i64 %value_phi328, 2
  br label %L1546

L1546:                                            ; preds = %L1516, %L1511
  %value_phi331 = phi i64 [ %212, %L1516 ], [ %value_phi328, %L1511 ]
  %213 = sub i64 %"m::Int64", %value_phi331
  %214 = icmp ugt i64 %213, 9223372036854775806
  br i1 %214, label %L3048, label %L2035

L2035:                                            ; preds = %L1546
  %215 = getelementptr [2 x float], ptr %13, i64 %value_phi331
  %216 = getelementptr [2 x float], ptr %215, i64 -1
  %"\CE\B1::Complex.im_ptr336" = getelementptr inbounds i8, ptr %"\CE\B1::Complex", i64 4
  %"\CE\B1::Complex.im_ptr336.unbox" = load float, ptr %"\CE\B1::Complex.im_ptr336", align 4
  %217 = fneg float %"\CE\B1::Complex.im_ptr336.unbox"
  %218 = load <2 x float>, ptr %"\CE\B1::Complex", align 4
  %pointerset_idx347 = shl i64 %value_phi331, 3
  %219 = getelementptr i8, ptr %13, i64 %pointerset_idx347
  %pointerset_ptr349 = getelementptr i8, ptr %219, i64 -8
  %220 = load <2 x float>, ptr %216, align 1
  %221 = insertelement <2 x float> poison, float %"\CE\B1::Complex.im_ptr336.unbox", i64 0
  %222 = insertelement <2 x float> %221, float %217, i64 1
  %223 = fmul <2 x float> %220, %222
  %224 = shufflevector <2 x float> %223, <2 x float> poison, <2 x i32> <i32 1, i32 0>
  %225 = shufflevector <2 x float> %218, <2 x float> poison, <2 x i32> zeroinitializer
  %226 = call <2 x float> @llvm.fma.v2f32(<2 x float> %225, <2 x float> %220, <2 x float> %224)
  store <2 x float> %226, ptr %pointerset_ptr349, align 1
  br label %L3048

L2050:                                            ; preds = %L23, %L11
  %227 = load ptr, ptr %"x::Array", align 8
  %228 = load ptr, ptr %"y::Array", align 8
  %.not9351016 = icmp slt i64 %"m::Int64", 64
  br i1 %.not9351016, label %L2286.preheader, label %L2066.lr.ph

L2066.lr.ph:                                      ; preds = %L2050
  %".n::Int64" = call i64 @llvm.smax.i64(i64 %"n::Int64", i64 0)
  %229 = icmp slt i64 %"n::Int64", 1
  %"\CE\B2::Complex.im_ptr506" = getelementptr inbounds i8, ptr %"\CE\B2::Complex", i64 4
  %invariant.gep1052 = getelementptr i8, ptr %228, i64 -8
  br label %L2066

L2286.preheader:                                  ; preds = %L2283, %L2050
  %value_phi458.lcssa = phi i64 [ 1, %L2050 ], [ %291, %L2283 ]
  %230 = add i64 %value_phi458.lcssa, 31
  %.not9411019 = icmp sgt i64 %230, %"m::Int64"
  br i1 %.not9411019, label %L2459.preheader, label %L2291.lr.ph

L2291.lr.ph:                                      ; preds = %L2286.preheader
  %".n::Int64750" = call i64 @llvm.smax.i64(i64 %"n::Int64", i64 0)
  %231 = icmp slt i64 %"n::Int64", 1
  %"\CE\B2::Complex.im_ptr555" = getelementptr inbounds i8, ptr %"\CE\B2::Complex", i64 4
  %invariant.gep1060 = getelementptr i8, ptr %228, i64 -8
  br label %L2291

L2066:                                            ; preds = %L2283, %L2066.lr.ph
  %value_phi4581017 = phi i64 [ 1, %L2066.lr.ph ], [ %291, %L2283 ]
  br i1 %229, label %L2208, label %L2100.preheader

L2100.preheader:                                  ; preds = %L2066
  %232 = add i64 %value_phi4581017, 2305843009213693951
  %233 = add nuw nsw i64 %value_phi4581017, 15
  %234 = add nuw nsw i64 %value_phi4581017, 31
  %235 = add nuw nsw i64 %value_phi4581017, 47
  br label %L2100

L2100:                                            ; preds = %L2100, %L2100.preheader
  %value_phi471 = phi i64 [ %274, %L2100 ], [ 1, %L2100.preheader ]
  %value_phi473 = phi <16 x float> [ %249, %L2100 ], [ zeroinitializer, %L2100.preheader ]
  %value_phi474 = phi <16 x float> [ %257, %L2100 ], [ zeroinitializer, %L2100.preheader ]
  %value_phi475 = phi <16 x float> [ %265, %L2100 ], [ zeroinitializer, %L2100.preheader ]
  %value_phi476 = phi <16 x float> [ %273, %L2100 ], [ zeroinitializer, %L2100.preheader ]
  %value_phi477 = phi <16 x float> [ %247, %L2100 ], [ zeroinitializer, %L2100.preheader ]
  %value_phi478 = phi <16 x float> [ %255, %L2100 ], [ zeroinitializer, %L2100.preheader ]
  %value_phi479 = phi <16 x float> [ %263, %L2100 ], [ zeroinitializer, %L2100.preheader ]
  %value_phi480 = phi <16 x float> [ %271, %L2100 ], [ zeroinitializer, %L2100.preheader ]
  %236 = getelementptr [2 x float], ptr %227, i64 %value_phi471
  %237 = getelementptr [2 x float], ptr %236, i64 -1
  %pointerref482.sroa.0.0.copyload = load float, ptr %237, align 1
  %pointerref482.sroa.2.0..sroa_idx = getelementptr [2 x float], ptr %236, i64 -1, i64 1
  %pointerref482.sroa.2.0.copyload = load float, ptr %pointerref482.sroa.2.0..sroa_idx, align 1
  %238 = insertelement <16 x float> poison, float %pointerref482.sroa.0.0.copyload, i64 0
  %res.i823 = shufflevector <16 x float> %238, <16 x float> poison, <16 x i32> zeroinitializer
  %239 = insertelement <16 x float> poison, float %pointerref482.sroa.2.0.copyload, i64 0
  %res.i824 = shufflevector <16 x float> %239, <16 x float> poison, <16 x i32> zeroinitializer
  %240 = add nuw i64 %value_phi471, 2305843009213693951
  %241 = mul i64 %240, %"A::Array.size.sroa.0.0.copyload"
  %242 = add i64 %232, %241
  %243 = shl i64 %242, 3
  %244 = getelementptr i8, ptr %6, i64 %243
  %res.i825 = load <32 x float>, ptr %244, align 4
  %res.i826 = shufflevector <32 x float> %res.i825, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i827 = shufflevector <32 x float> %res.i825, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %245 = fneg <16 x float> %res.i827
  %246 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i826, <16 x float> %res.i823, <16 x float> %value_phi477)
  %247 = call <16 x float> @llvm.fma.v16f32(<16 x float> %245, <16 x float> %res.i824, <16 x float> %246)
  %248 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i826, <16 x float> %res.i824, <16 x float> %value_phi473)
  %249 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i827, <16 x float> %res.i823, <16 x float> %248)
  %250 = add i64 %233, %241
  %251 = shl i64 %250, 3
  %252 = getelementptr i8, ptr %6, i64 %251
  %res.i828 = load <32 x float>, ptr %252, align 4
  %res.i829 = shufflevector <32 x float> %res.i828, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i830 = shufflevector <32 x float> %res.i828, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %253 = fneg <16 x float> %res.i830
  %254 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i829, <16 x float> %res.i823, <16 x float> %value_phi478)
  %255 = call <16 x float> @llvm.fma.v16f32(<16 x float> %253, <16 x float> %res.i824, <16 x float> %254)
  %256 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i829, <16 x float> %res.i824, <16 x float> %value_phi474)
  %257 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i830, <16 x float> %res.i823, <16 x float> %256)
  %258 = add i64 %234, %241
  %259 = shl i64 %258, 3
  %260 = getelementptr i8, ptr %6, i64 %259
  %res.i831 = load <32 x float>, ptr %260, align 4
  %res.i832 = shufflevector <32 x float> %res.i831, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i833 = shufflevector <32 x float> %res.i831, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %261 = fneg <16 x float> %res.i833
  %262 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i832, <16 x float> %res.i823, <16 x float> %value_phi479)
  %263 = call <16 x float> @llvm.fma.v16f32(<16 x float> %261, <16 x float> %res.i824, <16 x float> %262)
  %264 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i832, <16 x float> %res.i824, <16 x float> %value_phi475)
  %265 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i833, <16 x float> %res.i823, <16 x float> %264)
  %266 = add i64 %235, %241
  %267 = shl i64 %266, 3
  %268 = getelementptr i8, ptr %6, i64 %267
  %res.i834 = load <32 x float>, ptr %268, align 4
  %res.i835 = shufflevector <32 x float> %res.i834, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i836 = shufflevector <32 x float> %res.i834, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %269 = fneg <16 x float> %res.i836
  %270 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i835, <16 x float> %res.i823, <16 x float> %value_phi480)
  %271 = call <16 x float> @llvm.fma.v16f32(<16 x float> %269, <16 x float> %res.i824, <16 x float> %270)
  %272 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i835, <16 x float> %res.i824, <16 x float> %value_phi476)
  %273 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i836, <16 x float> %res.i823, <16 x float> %272)
  %.not936.not = icmp eq i64 %value_phi471, %".n::Int64"
  %274 = add nuw i64 %value_phi471, 1
  br i1 %.not936.not, label %L2208, label %L2100

L2208:                                            ; preds = %L2100, %L2066
  %.sroa.01074.0 = phi <16 x float> [ zeroinitializer, %L2066 ], [ %249, %L2100 ]
  %.sroa.61076.0 = phi <16 x float> [ zeroinitializer, %L2066 ], [ %257, %L2100 ]
  %.sroa.7.0 = phi <16 x float> [ zeroinitializer, %L2066 ], [ %265, %L2100 ]
  %.sroa.8.0 = phi <16 x float> [ zeroinitializer, %L2066 ], [ %273, %L2100 ]
  %.sroa.01080.0 = phi <16 x float> [ zeroinitializer, %L2066 ], [ %247, %L2100 ]
  %.sroa.61082.0 = phi <16 x float> [ zeroinitializer, %L2066 ], [ %255, %L2100 ]
  %.sroa.71084.0 = phi <16 x float> [ zeroinitializer, %L2066 ], [ %263, %L2100 ]
  %.sroa.81086.0 = phi <16 x float> [ zeroinitializer, %L2066 ], [ %271, %L2100 ]
  store <16 x float> %.sroa.01074.0, ptr %0, align 16
  %.sroa.61076.0..sroa_idx = getelementptr inbounds i8, ptr %0, i64 64
  store <16 x float> %.sroa.61076.0, ptr %.sroa.61076.0..sroa_idx, align 16
  %.sroa.7.0..sroa_idx = getelementptr inbounds i8, ptr %0, i64 128
  store <16 x float> %.sroa.7.0, ptr %.sroa.7.0..sroa_idx, align 16
  %.sroa.8.0..sroa_idx = getelementptr inbounds i8, ptr %0, i64 192
  store <16 x float> %.sroa.8.0, ptr %.sroa.8.0..sroa_idx, align 16
  store <16 x float> %.sroa.01080.0, ptr %1, align 16
  %.sroa.61082.0..sroa_idx = getelementptr inbounds i8, ptr %1, i64 64
  store <16 x float> %.sroa.61082.0, ptr %.sroa.61082.0..sroa_idx, align 16
  %.sroa.71084.0..sroa_idx = getelementptr inbounds i8, ptr %1, i64 128
  store <16 x float> %.sroa.71084.0, ptr %.sroa.71084.0..sroa_idx, align 16
  %.sroa.81086.0..sroa_idx = getelementptr inbounds i8, ptr %1, i64 192
  store <16 x float> %.sroa.81086.0, ptr %.sroa.81086.0..sroa_idx, align 16
  %"\CE\B2::Complex.unbox505" = load float, ptr %"\CE\B2::Complex", align 4
  %275 = fcmp une float %"\CE\B2::Complex.unbox505", 0.000000e+00
  %"\CE\B2::Complex.im_ptr506.unbox" = load float, ptr %"\CE\B2::Complex.im_ptr506", align 4
  %276 = fcmp une float %"\CE\B2::Complex.im_ptr506.unbox", 0.000000e+00
  %.not939 = or i1 %275, %276
  %277 = insertelement <16 x float> poison, float %"\CE\B2::Complex.unbox505", i64 0
  %res.i843 = shufflevector <16 x float> %277, <16 x float> poison, <16 x i32> zeroinitializer
  %278 = insertelement <16 x float> poison, float %"\CE\B2::Complex.im_ptr506.unbox", i64 0
  %res.i844 = shufflevector <16 x float> %278, <16 x float> poison, <16 x i32> zeroinitializer
  %279 = fneg <16 x float> %res.i844
  %280 = load <2 x float>, ptr %"\CE\B1::Complex", align 4
  %res.i837 = shufflevector <2 x float> %280, <2 x float> poison, <16 x i32> zeroinitializer
  %res.i838 = shufflevector <2 x float> %280, <2 x float> poison, <16 x i32> <i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1>
  %281 = fneg <16 x float> %res.i838
  br label %pass504

L2227:                                            ; preds = %pass504
  %gep1053 = getelementptr i8, ptr %invariant.gep1052, i64 %548
  %res.i840 = load <32 x float>, ptr %gep1053, align 4
  %res.i841 = shufflevector <32 x float> %res.i840, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i842 = shufflevector <32 x float> %res.i840, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %282 = fmul <16 x float> %res.i841, %res.i843
  %283 = call <16 x float> @llvm.fma.v16f32(<16 x float> %279, <16 x float> %res.i842, <16 x float> %282)
  %284 = fmul <16 x float> %res.i842, %res.i843
  %285 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i844, <16 x float> %res.i841, <16 x float> %284)
  br label %L2246

L2246:                                            ; preds = %pass504, %L2227
  %value_phi507 = phi <16 x float> [ %283, %L2227 ], [ <float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00>, %pass504 ]
  %value_phi508 = phi <16 x float> [ %285, %L2227 ], [ <float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00>, %pass504 ]
  %.unbox511 = load <16 x float>, ptr %544, align 16
  %286 = call <16 x float> @llvm.fma.v16f32(<16 x float> %281, <16 x float> %.unbox511, <16 x float> %value_phi507)
  %.unbox512 = load <16 x float>, ptr %543, align 16
  %287 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i837, <16 x float> %.unbox512, <16 x float> %286)
  %288 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i838, <16 x float> %.unbox512, <16 x float> %value_phi508)
  %289 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i837, <16 x float> %.unbox511, <16 x float> %288)
  %res.i839 = shufflevector <16 x float> %287, <16 x float> %289, <32 x i32> <i32 0, i32 16, i32 1, i32 17, i32 2, i32 18, i32 3, i32 19, i32 4, i32 20, i32 5, i32 21, i32 6, i32 22, i32 7, i32 23, i32 8, i32 24, i32 9, i32 25, i32 10, i32 26, i32 11, i32 27, i32 12, i32 28, i32 13, i32 29, i32 14, i32 30, i32 15, i32 31>
  %gep1055 = getelementptr i8, ptr %invariant.gep1052, i64 %548
  store <32 x float> %res.i839, ptr %gep1055, align 4
  %.not940.not = icmp eq i64 %value_phi495, 4
  %290 = add nuw nsw i64 %value_phi495, 1
  br i1 %.not940.not, label %L2283, label %pass504

L2283:                                            ; preds = %L2246
  %291 = add i64 %value_phi4581017, 64
  %292 = add i64 %value_phi4581017, 127
  %.not935 = icmp sgt i64 %292, %"m::Int64"
  br i1 %.not935, label %L2286.preheader, label %L2066

L2459.preheader:                                  ; preds = %L2456, %L2286.preheader
  %value_phi520.lcssa = phi i64 [ %value_phi458.lcssa, %L2286.preheader ], [ %343, %L2456 ]
  %293 = add i64 %value_phi520.lcssa, 15
  %.not9471022 = icmp sgt i64 %293, %"m::Int64"
  br i1 %.not9471022, label %L2578, label %L2464.lr.ph

L2464.lr.ph:                                      ; preds = %L2459.preheader
  %".n::Int64753" = call i64 @llvm.smax.i64(i64 %"n::Int64", i64 0)
  %294 = icmp slt i64 %"n::Int64", 1
  %"\CE\B2::Complex.unbox587" = load float, ptr %"\CE\B2::Complex", align 4
  %295 = fcmp une float %"\CE\B2::Complex.unbox587", 0.000000e+00
  %"\CE\B2::Complex.im_ptr588" = getelementptr inbounds i8, ptr %"\CE\B2::Complex", i64 4
  %"\CE\B2::Complex.im_ptr588.unbox" = load float, ptr %"\CE\B2::Complex.im_ptr588", align 4
  %296 = fcmp une float %"\CE\B2::Complex.im_ptr588.unbox", 0.000000e+00
  %.not951 = or i1 %295, %296
  %invariant.gep1064 = getelementptr i8, ptr %228, i64 -8
  %297 = insertelement <16 x float> poison, float %"\CE\B2::Complex.unbox587", i64 0
  %res.i872 = shufflevector <16 x float> %297, <16 x float> poison, <16 x i32> zeroinitializer
  %298 = insertelement <16 x float> poison, float %"\CE\B2::Complex.im_ptr588.unbox", i64 0
  %res.i873 = shufflevector <16 x float> %298, <16 x float> poison, <16 x i32> zeroinitializer
  %299 = fneg <16 x float> %res.i873
  %300 = load <2 x float>, ptr %"\CE\B1::Complex", align 4
  %res.i866 = shufflevector <2 x float> %300, <2 x float> poison, <16 x i32> zeroinitializer
  %res.i867 = shufflevector <2 x float> %300, <2 x float> poison, <16 x i32> <i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1>
  %301 = fneg <16 x float> %res.i867
  br label %L2464

L2291:                                            ; preds = %L2456, %L2291.lr.ph
  %value_phi5201020 = phi i64 [ %value_phi458.lcssa, %L2291.lr.ph ], [ %343, %L2456 ]
  br i1 %231, label %L2381, label %L2317.preheader

L2317.preheader:                                  ; preds = %L2291
  %302 = add i64 %value_phi5201020, 2305843009213693951
  %303 = add i64 %value_phi5201020, 15
  br label %L2317

L2317:                                            ; preds = %L2317, %L2317.preheader
  %value_phi529 = phi i64 [ %326, %L2317 ], [ 1, %L2317.preheader ]
  %value_phi531 = phi <16 x float> [ %317, %L2317 ], [ zeroinitializer, %L2317.preheader ]
  %value_phi532 = phi <16 x float> [ %325, %L2317 ], [ zeroinitializer, %L2317.preheader ]
  %value_phi533 = phi <16 x float> [ %315, %L2317 ], [ zeroinitializer, %L2317.preheader ]
  %value_phi534 = phi <16 x float> [ %323, %L2317 ], [ zeroinitializer, %L2317.preheader ]
  %304 = getelementptr [2 x float], ptr %227, i64 %value_phi529
  %305 = getelementptr [2 x float], ptr %304, i64 -1
  %pointerref536.sroa.0.0.copyload = load float, ptr %305, align 1
  %pointerref536.sroa.2.0..sroa_idx = getelementptr [2 x float], ptr %304, i64 -1, i64 1
  %pointerref536.sroa.2.0.copyload = load float, ptr %pointerref536.sroa.2.0..sroa_idx, align 1
  %306 = insertelement <16 x float> poison, float %pointerref536.sroa.0.0.copyload, i64 0
  %res.i845 = shufflevector <16 x float> %306, <16 x float> poison, <16 x i32> zeroinitializer
  %307 = insertelement <16 x float> poison, float %pointerref536.sroa.2.0.copyload, i64 0
  %res.i846 = shufflevector <16 x float> %307, <16 x float> poison, <16 x i32> zeroinitializer
  %308 = add nuw i64 %value_phi529, 2305843009213693951
  %309 = mul i64 %308, %"A::Array.size.sroa.0.0.copyload"
  %310 = add i64 %302, %309
  %311 = shl i64 %310, 3
  %312 = getelementptr i8, ptr %6, i64 %311
  %res.i847 = load <32 x float>, ptr %312, align 4
  %res.i848 = shufflevector <32 x float> %res.i847, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i849 = shufflevector <32 x float> %res.i847, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %313 = fneg <16 x float> %res.i849
  %314 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i848, <16 x float> %res.i845, <16 x float> %value_phi533)
  %315 = call <16 x float> @llvm.fma.v16f32(<16 x float> %313, <16 x float> %res.i846, <16 x float> %314)
  %316 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i848, <16 x float> %res.i846, <16 x float> %value_phi531)
  %317 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i849, <16 x float> %res.i845, <16 x float> %316)
  %318 = add i64 %303, %309
  %319 = shl i64 %318, 3
  %320 = getelementptr i8, ptr %6, i64 %319
  %res.i850 = load <32 x float>, ptr %320, align 4
  %res.i851 = shufflevector <32 x float> %res.i850, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i852 = shufflevector <32 x float> %res.i850, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %321 = fneg <16 x float> %res.i852
  %322 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i851, <16 x float> %res.i845, <16 x float> %value_phi534)
  %323 = call <16 x float> @llvm.fma.v16f32(<16 x float> %321, <16 x float> %res.i846, <16 x float> %322)
  %324 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i851, <16 x float> %res.i846, <16 x float> %value_phi532)
  %325 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i852, <16 x float> %res.i845, <16 x float> %324)
  %.not942.not = icmp eq i64 %value_phi529, %".n::Int64750"
  %326 = add nuw i64 %value_phi529, 1
  br i1 %.not942.not, label %L2381, label %L2317

L2381:                                            ; preds = %L2317, %L2291
  %.sroa.61072.0 = phi <16 x float> [ zeroinitializer, %L2291 ], [ %323, %L2317 ]
  %.sroa.01070.0 = phi <16 x float> [ zeroinitializer, %L2291 ], [ %315, %L2317 ]
  %.sroa.6.0 = phi <16 x float> [ zeroinitializer, %L2291 ], [ %325, %L2317 ]
  %.sroa.0.0 = phi <16 x float> [ zeroinitializer, %L2291 ], [ %317, %L2317 ]
  store <16 x float> %.sroa.0.0, ptr %2, align 16
  %.sroa.6.0..sroa_idx = getelementptr inbounds i8, ptr %2, i64 64
  store <16 x float> %.sroa.6.0, ptr %.sroa.6.0..sroa_idx, align 16
  store <16 x float> %.sroa.01070.0, ptr %3, align 16
  %.sroa.61072.0..sroa_idx = getelementptr inbounds i8, ptr %3, i64 64
  store <16 x float> %.sroa.61072.0, ptr %.sroa.61072.0..sroa_idx, align 16
  %"\CE\B2::Complex.unbox554" = load float, ptr %"\CE\B2::Complex", align 4
  %327 = fcmp une float %"\CE\B2::Complex.unbox554", 0.000000e+00
  %"\CE\B2::Complex.im_ptr555.unbox" = load float, ptr %"\CE\B2::Complex.im_ptr555", align 4
  %328 = fcmp une float %"\CE\B2::Complex.im_ptr555.unbox", 0.000000e+00
  %.not945 = or i1 %327, %328
  %329 = insertelement <16 x float> poison, float %"\CE\B2::Complex.unbox554", i64 0
  %res.i859 = shufflevector <16 x float> %329, <16 x float> poison, <16 x i32> zeroinitializer
  %330 = insertelement <16 x float> poison, float %"\CE\B2::Complex.im_ptr555.unbox", i64 0
  %res.i860 = shufflevector <16 x float> %330, <16 x float> poison, <16 x i32> zeroinitializer
  %331 = fneg <16 x float> %res.i860
  %332 = load <2 x float>, ptr %"\CE\B1::Complex", align 4
  %res.i853 = shufflevector <2 x float> %332, <2 x float> poison, <16 x i32> zeroinitializer
  %res.i854 = shufflevector <2 x float> %332, <2 x float> poison, <16 x i32> <i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1>
  %333 = fneg <16 x float> %res.i854
  br label %pass553

L2400:                                            ; preds = %pass553
  %gep1061 = getelementptr i8, ptr %invariant.gep1060, i64 %555
  %res.i856 = load <32 x float>, ptr %gep1061, align 4
  %res.i857 = shufflevector <32 x float> %res.i856, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i858 = shufflevector <32 x float> %res.i856, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %334 = fmul <16 x float> %res.i857, %res.i859
  %335 = call <16 x float> @llvm.fma.v16f32(<16 x float> %331, <16 x float> %res.i858, <16 x float> %334)
  %336 = fmul <16 x float> %res.i858, %res.i859
  %337 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i860, <16 x float> %res.i857, <16 x float> %336)
  br label %L2419

L2419:                                            ; preds = %pass553, %L2400
  %value_phi556 = phi <16 x float> [ %335, %L2400 ], [ <float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00>, %pass553 ]
  %value_phi557 = phi <16 x float> [ %337, %L2400 ], [ <float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00>, %pass553 ]
  %.unbox560 = load <16 x float>, ptr %551, align 16
  %338 = call <16 x float> @llvm.fma.v16f32(<16 x float> %333, <16 x float> %.unbox560, <16 x float> %value_phi556)
  %.unbox561 = load <16 x float>, ptr %550, align 16
  %339 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i853, <16 x float> %.unbox561, <16 x float> %338)
  %340 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i854, <16 x float> %.unbox561, <16 x float> %value_phi557)
  %341 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i853, <16 x float> %.unbox560, <16 x float> %340)
  %res.i855 = shufflevector <16 x float> %339, <16 x float> %341, <32 x i32> <i32 0, i32 16, i32 1, i32 17, i32 2, i32 18, i32 3, i32 19, i32 4, i32 20, i32 5, i32 21, i32 6, i32 22, i32 7, i32 23, i32 8, i32 24, i32 9, i32 25, i32 10, i32 26, i32 11, i32 27, i32 12, i32 28, i32 13, i32 29, i32 14, i32 30, i32 15, i32 31>
  %gep1063 = getelementptr i8, ptr %invariant.gep1060, i64 %555
  store <32 x float> %res.i855, ptr %gep1063, align 4
  %.not946.not = icmp eq i64 %value_phi545, 2
  %342 = add nuw nsw i64 %value_phi545, 1
  br i1 %.not946.not, label %L2456, label %pass553

L2456:                                            ; preds = %L2419
  %343 = add i64 %value_phi5201020, 32
  %344 = add i64 %value_phi5201020, 63
  %.not941 = icmp sgt i64 %344, %"m::Int64"
  br i1 %.not941, label %L2459.preheader, label %L2291

L2464:                                            ; preds = %L2552, %L2464.lr.ph
  %value_phi5691023 = phi i64 [ %value_phi520.lcssa, %L2464.lr.ph ], [ %370, %L2552 ]
  br i1 %294, label %L2520, label %L2482.preheader

L2482.preheader:                                  ; preds = %L2464
  %345 = add i64 %value_phi5691023, 2305843009213693951
  br label %L2482

L2482:                                            ; preds = %L2482, %L2482.preheader
  %value_phi574 = phi i64 [ %360, %L2482 ], [ 1, %L2482.preheader ]
  %value_phi576 = phi <16 x float> [ %359, %L2482 ], [ zeroinitializer, %L2482.preheader ]
  %value_phi577 = phi <16 x float> [ %357, %L2482 ], [ zeroinitializer, %L2482.preheader ]
  %346 = getelementptr [2 x float], ptr %227, i64 %value_phi574
  %347 = getelementptr [2 x float], ptr %346, i64 -1
  %pointerref579.sroa.0.0.copyload = load float, ptr %347, align 1
  %pointerref579.sroa.2.0..sroa_idx = getelementptr [2 x float], ptr %346, i64 -1, i64 1
  %pointerref579.sroa.2.0.copyload = load float, ptr %pointerref579.sroa.2.0..sroa_idx, align 1
  %348 = insertelement <16 x float> poison, float %pointerref579.sroa.0.0.copyload, i64 0
  %res.i861 = shufflevector <16 x float> %348, <16 x float> poison, <16 x i32> zeroinitializer
  %349 = insertelement <16 x float> poison, float %pointerref579.sroa.2.0.copyload, i64 0
  %res.i862 = shufflevector <16 x float> %349, <16 x float> poison, <16 x i32> zeroinitializer
  %350 = add nuw i64 %value_phi574, 2305843009213693951
  %351 = mul i64 %350, %"A::Array.size.sroa.0.0.copyload"
  %352 = add i64 %345, %351
  %353 = shl i64 %352, 3
  %354 = getelementptr i8, ptr %6, i64 %353
  %res.i863 = load <32 x float>, ptr %354, align 4
  %res.i864 = shufflevector <32 x float> %res.i863, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i865 = shufflevector <32 x float> %res.i863, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %355 = fneg <16 x float> %res.i865
  %356 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i864, <16 x float> %res.i861, <16 x float> %value_phi577)
  %357 = call <16 x float> @llvm.fma.v16f32(<16 x float> %355, <16 x float> %res.i862, <16 x float> %356)
  %358 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i864, <16 x float> %res.i862, <16 x float> %value_phi576)
  %359 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i865, <16 x float> %res.i861, <16 x float> %358)
  %.not948.not = icmp eq i64 %value_phi574, %".n::Int64753"
  %360 = add nuw i64 %value_phi574, 1
  br i1 %.not948.not, label %L2520, label %L2482

L2520:                                            ; preds = %L2482, %L2464
  %value_phi583 = phi <16 x float> [ zeroinitializer, %L2464 ], [ %359, %L2482 ]
  %value_phi585 = phi <16 x float> [ zeroinitializer, %L2464 ], [ %357, %L2482 ]
  %361 = shl i64 %value_phi5691023, 3
  br i1 %.not951, label %L2533, label %L2552

L2533:                                            ; preds = %L2520
  %gep1065 = getelementptr i8, ptr %invariant.gep1064, i64 %361
  %res.i869 = load <32 x float>, ptr %gep1065, align 4
  %res.i870 = shufflevector <32 x float> %res.i869, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i871 = shufflevector <32 x float> %res.i869, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %362 = fmul <16 x float> %res.i870, %res.i872
  %363 = call <16 x float> @llvm.fma.v16f32(<16 x float> %299, <16 x float> %res.i871, <16 x float> %362)
  %364 = fmul <16 x float> %res.i871, %res.i872
  %365 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i873, <16 x float> %res.i870, <16 x float> %364)
  br label %L2552

L2552:                                            ; preds = %L2533, %L2520
  %value_phi589 = phi <16 x float> [ %363, %L2533 ], [ <float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00>, %L2520 ]
  %value_phi590 = phi <16 x float> [ %365, %L2533 ], [ <float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00>, %L2520 ]
  %366 = call <16 x float> @llvm.fma.v16f32(<16 x float> %301, <16 x float> %value_phi583, <16 x float> %value_phi589)
  %367 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i866, <16 x float> %value_phi585, <16 x float> %366)
  %368 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i867, <16 x float> %value_phi585, <16 x float> %value_phi590)
  %369 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i866, <16 x float> %value_phi583, <16 x float> %368)
  %res.i868 = shufflevector <16 x float> %367, <16 x float> %369, <32 x i32> <i32 0, i32 16, i32 1, i32 17, i32 2, i32 18, i32 3, i32 19, i32 4, i32 20, i32 5, i32 21, i32 6, i32 22, i32 7, i32 23, i32 8, i32 24, i32 9, i32 25, i32 10, i32 26, i32 11, i32 27, i32 12, i32 28, i32 13, i32 29, i32 14, i32 30, i32 15, i32 31>
  %gep1067 = getelementptr i8, ptr %invariant.gep1064, i64 %361
  store <32 x float> %res.i868, ptr %gep1067, align 4
  %370 = add i64 %value_phi5691023, 16
  %371 = add i64 %value_phi5691023, 31
  %.not947 = icmp sgt i64 %371, %"m::Int64"
  br i1 %.not947, label %L2578, label %L2464

L2578:                                            ; preds = %L2552, %L2459.preheader
  %value_phi569.lcssa = phi i64 [ %value_phi520.lcssa, %L2459.preheader ], [ %370, %L2552 ]
  %372 = add i64 %value_phi569.lcssa, 7
  %.not952 = icmp sgt i64 %372, %"m::Int64"
  br i1 %.not952, label %L2693, label %L2582

L2582:                                            ; preds = %L2578
  %".n::Int64754" = call i64 @llvm.smax.i64(i64 %"n::Int64", i64 0)
  %373 = icmp slt i64 %"n::Int64", 1
  br i1 %373, label %L2638, label %L2600.preheader

L2600.preheader:                                  ; preds = %L2582
  %374 = add i64 %value_phi569.lcssa, 2305843009213693951
  br label %L2600

L2600:                                            ; preds = %L2600, %L2600.preheader
  %value_phi599 = phi i64 [ %389, %L2600 ], [ 1, %L2600.preheader ]
  %value_phi601 = phi <8 x float> [ %388, %L2600 ], [ zeroinitializer, %L2600.preheader ]
  %value_phi602 = phi <8 x float> [ %386, %L2600 ], [ zeroinitializer, %L2600.preheader ]
  %375 = getelementptr [2 x float], ptr %227, i64 %value_phi599
  %376 = getelementptr [2 x float], ptr %375, i64 -1
  %pointerref604.sroa.0.0.copyload = load float, ptr %376, align 1
  %pointerref604.sroa.2.0..sroa_idx = getelementptr [2 x float], ptr %375, i64 -1, i64 1
  %pointerref604.sroa.2.0.copyload = load float, ptr %pointerref604.sroa.2.0..sroa_idx, align 1
  %377 = insertelement <8 x float> poison, float %pointerref604.sroa.0.0.copyload, i64 0
  %res.i874 = shufflevector <8 x float> %377, <8 x float> poison, <8 x i32> zeroinitializer
  %378 = insertelement <8 x float> poison, float %pointerref604.sroa.2.0.copyload, i64 0
  %res.i875 = shufflevector <8 x float> %378, <8 x float> poison, <8 x i32> zeroinitializer
  %379 = add nuw i64 %value_phi599, 2305843009213693951
  %380 = mul i64 %379, %"A::Array.size.sroa.0.0.copyload"
  %381 = add i64 %374, %380
  %382 = shl i64 %381, 3
  %383 = getelementptr i8, ptr %6, i64 %382
  %res.i876 = load <16 x float>, ptr %383, align 4
  %res.i877 = shufflevector <16 x float> %res.i876, <16 x float> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i878 = shufflevector <16 x float> %res.i876, <16 x float> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %384 = fneg <8 x float> %res.i878
  %385 = call <8 x float> @llvm.fma.v8f32(<8 x float> %res.i877, <8 x float> %res.i874, <8 x float> %value_phi602)
  %386 = call <8 x float> @llvm.fma.v8f32(<8 x float> %384, <8 x float> %res.i875, <8 x float> %385)
  %387 = call <8 x float> @llvm.fma.v8f32(<8 x float> %res.i877, <8 x float> %res.i875, <8 x float> %value_phi601)
  %388 = call <8 x float> @llvm.fma.v8f32(<8 x float> %res.i878, <8 x float> %res.i874, <8 x float> %387)
  %.not953.not = icmp eq i64 %value_phi599, %".n::Int64754"
  %389 = add nuw i64 %value_phi599, 1
  br i1 %.not953.not, label %L2638, label %L2600

L2638:                                            ; preds = %L2600, %L2582
  %value_phi608 = phi <8 x float> [ zeroinitializer, %L2582 ], [ %388, %L2600 ]
  %value_phi610 = phi <8 x float> [ zeroinitializer, %L2582 ], [ %386, %L2600 ]
  %"\CE\B2::Complex.unbox612" = load float, ptr %"\CE\B2::Complex", align 4
  %390 = fcmp une float %"\CE\B2::Complex.unbox612", 0.000000e+00
  %"\CE\B2::Complex.im_ptr613" = getelementptr inbounds i8, ptr %"\CE\B2::Complex", i64 4
  %"\CE\B2::Complex.im_ptr613.unbox" = load float, ptr %"\CE\B2::Complex.im_ptr613", align 4
  %391 = fcmp une float %"\CE\B2::Complex.im_ptr613.unbox", 0.000000e+00
  %.not956 = or i1 %390, %391
  %392 = shl i64 %value_phi569.lcssa, 3
  br i1 %.not956, label %L2651, label %L2670

L2651:                                            ; preds = %L2638
  %393 = getelementptr i8, ptr %228, i64 %392
  %394 = getelementptr i8, ptr %393, i64 -8
  %res.i915 = load <16 x float>, ptr %394, align 4
  %res.i916 = shufflevector <16 x float> %res.i915, <16 x float> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i917 = shufflevector <16 x float> %res.i915, <16 x float> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %395 = insertelement <8 x float> poison, float %"\CE\B2::Complex.unbox612", i64 0
  %res.i918 = shufflevector <8 x float> %395, <8 x float> poison, <8 x i32> zeroinitializer
  %396 = insertelement <8 x float> poison, float %"\CE\B2::Complex.im_ptr613.unbox", i64 0
  %res.i919 = shufflevector <8 x float> %396, <8 x float> poison, <8 x i32> zeroinitializer
  %397 = fneg <8 x float> %res.i919
  %398 = fmul <8 x float> %res.i916, %res.i918
  %399 = call <8 x float> @llvm.fma.v8f32(<8 x float> %397, <8 x float> %res.i917, <8 x float> %398)
  %400 = fmul <8 x float> %res.i917, %res.i918
  %401 = call <8 x float> @llvm.fma.v8f32(<8 x float> %res.i919, <8 x float> %res.i916, <8 x float> %400)
  br label %L2670

L2670:                                            ; preds = %L2651, %L2638
  %value_phi614 = phi <8 x float> [ %399, %L2651 ], [ <float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00>, %L2638 ]
  %value_phi615 = phi <8 x float> [ %401, %L2651 ], [ <float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00>, %L2638 ]
  %402 = load <2 x float>, ptr %"\CE\B1::Complex", align 4
  %res.i879 = shufflevector <2 x float> %402, <2 x float> poison, <8 x i32> zeroinitializer
  %res.i880 = shufflevector <2 x float> %402, <2 x float> poison, <8 x i32> <i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1>
  %403 = fneg <8 x float> %res.i880
  %404 = call <8 x float> @llvm.fma.v8f32(<8 x float> %403, <8 x float> %value_phi608, <8 x float> %value_phi614)
  %405 = call <8 x float> @llvm.fma.v8f32(<8 x float> %res.i879, <8 x float> %value_phi610, <8 x float> %404)
  %406 = call <8 x float> @llvm.fma.v8f32(<8 x float> %res.i880, <8 x float> %value_phi610, <8 x float> %value_phi615)
  %407 = call <8 x float> @llvm.fma.v8f32(<8 x float> %res.i879, <8 x float> %value_phi608, <8 x float> %406)
  %res.i881 = shufflevector <8 x float> %405, <8 x float> %407, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  %408 = getelementptr i8, ptr %228, i64 %392
  %409 = getelementptr i8, ptr %408, i64 -8
  store <16 x float> %res.i881, ptr %409, align 4
  %410 = add i64 %value_phi569.lcssa, 8
  br label %L2693

L2693:                                            ; preds = %L2670, %L2578
  %value_phi618 = phi i64 [ %410, %L2670 ], [ %value_phi569.lcssa, %L2578 ]
  %411 = add i64 %value_phi618, 3
  %.not957 = icmp sgt i64 %411, %"m::Int64"
  br i1 %.not957, label %L2809, label %L2698

L2698:                                            ; preds = %L2693
  %".n::Int64755" = call i64 @llvm.smax.i64(i64 %"n::Int64", i64 0)
  %412 = icmp slt i64 %"n::Int64", 1
  br i1 %412, label %L2754, label %L2716.preheader

L2716.preheader:                                  ; preds = %L2698
  %413 = add i64 %value_phi618, 2305843009213693951
  br label %L2716

L2716:                                            ; preds = %L2716, %L2716.preheader
  %value_phi623 = phi i64 [ %428, %L2716 ], [ 1, %L2716.preheader ]
  %value_phi625 = phi <4 x float> [ %427, %L2716 ], [ zeroinitializer, %L2716.preheader ]
  %value_phi626 = phi <4 x float> [ %425, %L2716 ], [ zeroinitializer, %L2716.preheader ]
  %414 = getelementptr [2 x float], ptr %227, i64 %value_phi623
  %415 = getelementptr [2 x float], ptr %414, i64 -1
  %pointerref628.sroa.0.0.copyload = load float, ptr %415, align 1
  %pointerref628.sroa.2.0..sroa_idx = getelementptr [2 x float], ptr %414, i64 -1, i64 1
  %pointerref628.sroa.2.0.copyload = load float, ptr %pointerref628.sroa.2.0..sroa_idx, align 1
  %416 = insertelement <4 x float> poison, float %pointerref628.sroa.0.0.copyload, i64 0
  %res.i882 = shufflevector <4 x float> %416, <4 x float> poison, <4 x i32> zeroinitializer
  %417 = insertelement <4 x float> poison, float %pointerref628.sroa.2.0.copyload, i64 0
  %res.i883 = shufflevector <4 x float> %417, <4 x float> poison, <4 x i32> zeroinitializer
  %418 = add nuw i64 %value_phi623, 2305843009213693951
  %419 = mul i64 %418, %"A::Array.size.sroa.0.0.copyload"
  %420 = add i64 %413, %419
  %421 = shl i64 %420, 3
  %422 = getelementptr i8, ptr %6, i64 %421
  %res.i884 = load <8 x float>, ptr %422, align 4
  %res.i885 = shufflevector <8 x float> %res.i884, <8 x float> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i886 = shufflevector <8 x float> %res.i884, <8 x float> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %423 = fneg <4 x float> %res.i886
  %424 = call <4 x float> @llvm.fma.v4f32(<4 x float> %res.i885, <4 x float> %res.i882, <4 x float> %value_phi626)
  %425 = call <4 x float> @llvm.fma.v4f32(<4 x float> %423, <4 x float> %res.i883, <4 x float> %424)
  %426 = call <4 x float> @llvm.fma.v4f32(<4 x float> %res.i885, <4 x float> %res.i883, <4 x float> %value_phi625)
  %427 = call <4 x float> @llvm.fma.v4f32(<4 x float> %res.i886, <4 x float> %res.i882, <4 x float> %426)
  %.not958.not = icmp eq i64 %value_phi623, %".n::Int64755"
  %428 = add nuw i64 %value_phi623, 1
  br i1 %.not958.not, label %L2754, label %L2716

L2754:                                            ; preds = %L2716, %L2698
  %value_phi632 = phi <4 x float> [ zeroinitializer, %L2698 ], [ %427, %L2716 ]
  %value_phi634 = phi <4 x float> [ zeroinitializer, %L2698 ], [ %425, %L2716 ]
  %"\CE\B2::Complex.unbox636" = load float, ptr %"\CE\B2::Complex", align 4
  %429 = fcmp une float %"\CE\B2::Complex.unbox636", 0.000000e+00
  %"\CE\B2::Complex.im_ptr637" = getelementptr inbounds i8, ptr %"\CE\B2::Complex", i64 4
  %"\CE\B2::Complex.im_ptr637.unbox" = load float, ptr %"\CE\B2::Complex.im_ptr637", align 4
  %430 = fcmp une float %"\CE\B2::Complex.im_ptr637.unbox", 0.000000e+00
  %.not961 = or i1 %429, %430
  %431 = shl i64 %value_phi618, 3
  br i1 %.not961, label %L2767, label %L2786

L2767:                                            ; preds = %L2754
  %432 = getelementptr i8, ptr %228, i64 %431
  %433 = getelementptr i8, ptr %432, i64 -8
  %res.i910 = load <8 x float>, ptr %433, align 4
  %res.i911 = shufflevector <8 x float> %res.i910, <8 x float> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i912 = shufflevector <8 x float> %res.i910, <8 x float> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %434 = insertelement <4 x float> poison, float %"\CE\B2::Complex.unbox636", i64 0
  %res.i913 = shufflevector <4 x float> %434, <4 x float> poison, <4 x i32> zeroinitializer
  %435 = insertelement <4 x float> poison, float %"\CE\B2::Complex.im_ptr637.unbox", i64 0
  %res.i914 = shufflevector <4 x float> %435, <4 x float> poison, <4 x i32> zeroinitializer
  %436 = fneg <4 x float> %res.i914
  %437 = fmul <4 x float> %res.i911, %res.i913
  %438 = call <4 x float> @llvm.fma.v4f32(<4 x float> %436, <4 x float> %res.i912, <4 x float> %437)
  %439 = fmul <4 x float> %res.i912, %res.i913
  %440 = call <4 x float> @llvm.fma.v4f32(<4 x float> %res.i914, <4 x float> %res.i911, <4 x float> %439)
  br label %L2786

L2786:                                            ; preds = %L2767, %L2754
  %value_phi638 = phi <4 x float> [ %438, %L2767 ], [ <float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00>, %L2754 ]
  %value_phi639 = phi <4 x float> [ %440, %L2767 ], [ <float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00>, %L2754 ]
  %441 = load <2 x float>, ptr %"\CE\B1::Complex", align 4
  %res.i887 = shufflevector <2 x float> %441, <2 x float> poison, <4 x i32> zeroinitializer
  %res.i888 = shufflevector <2 x float> %441, <2 x float> poison, <4 x i32> <i32 1, i32 1, i32 1, i32 1>
  %442 = fneg <4 x float> %res.i888
  %443 = call <4 x float> @llvm.fma.v4f32(<4 x float> %442, <4 x float> %value_phi632, <4 x float> %value_phi638)
  %444 = call <4 x float> @llvm.fma.v4f32(<4 x float> %res.i887, <4 x float> %value_phi634, <4 x float> %443)
  %445 = call <4 x float> @llvm.fma.v4f32(<4 x float> %res.i888, <4 x float> %value_phi634, <4 x float> %value_phi639)
  %446 = call <4 x float> @llvm.fma.v4f32(<4 x float> %res.i887, <4 x float> %value_phi632, <4 x float> %445)
  %res.i889 = shufflevector <4 x float> %444, <4 x float> %446, <8 x i32> <i32 0, i32 4, i32 1, i32 5, i32 2, i32 6, i32 3, i32 7>
  %447 = getelementptr i8, ptr %228, i64 %431
  %448 = getelementptr i8, ptr %447, i64 -8
  store <8 x float> %res.i889, ptr %448, align 4
  %449 = add i64 %value_phi618, 4
  br label %L2809

L2809:                                            ; preds = %L2786, %L2693
  %value_phi642 = phi i64 [ %449, %L2786 ], [ %value_phi618, %L2693 ]
  %450 = add i64 %value_phi642, 1
  %.not962 = icmp sgt i64 %450, %"m::Int64"
  br i1 %.not962, label %L2925, label %L2814

L2814:                                            ; preds = %L2809
  %".n::Int64756" = call i64 @llvm.smax.i64(i64 %"n::Int64", i64 0)
  %451 = icmp slt i64 %"n::Int64", 1
  br i1 %451, label %L2870, label %L2832.preheader

L2832.preheader:                                  ; preds = %L2814
  %452 = add i64 %value_phi642, 2305843009213693951
  br label %L2832

L2832:                                            ; preds = %L2832, %L2832.preheader
  %value_phi647 = phi i64 [ %467, %L2832 ], [ 1, %L2832.preheader ]
  %value_phi649 = phi <2 x float> [ %466, %L2832 ], [ zeroinitializer, %L2832.preheader ]
  %value_phi650 = phi <2 x float> [ %464, %L2832 ], [ zeroinitializer, %L2832.preheader ]
  %453 = getelementptr [2 x float], ptr %227, i64 %value_phi647
  %454 = getelementptr [2 x float], ptr %453, i64 -1
  %pointerref652.sroa.0.0.copyload = load float, ptr %454, align 1
  %pointerref652.sroa.2.0..sroa_idx = getelementptr [2 x float], ptr %453, i64 -1, i64 1
  %pointerref652.sroa.2.0.copyload = load float, ptr %pointerref652.sroa.2.0..sroa_idx, align 1
  %455 = insertelement <2 x float> poison, float %pointerref652.sroa.0.0.copyload, i64 0
  %res.i890 = shufflevector <2 x float> %455, <2 x float> poison, <2 x i32> zeroinitializer
  %456 = insertelement <2 x float> poison, float %pointerref652.sroa.2.0.copyload, i64 0
  %res.i891 = shufflevector <2 x float> %456, <2 x float> poison, <2 x i32> zeroinitializer
  %457 = add nuw i64 %value_phi647, 2305843009213693951
  %458 = mul i64 %457, %"A::Array.size.sroa.0.0.copyload"
  %459 = add i64 %452, %458
  %460 = shl i64 %459, 3
  %461 = getelementptr i8, ptr %6, i64 %460
  %res.i892 = load <4 x float>, ptr %461, align 4
  %res.i893 = shufflevector <4 x float> %res.i892, <4 x float> poison, <2 x i32> <i32 0, i32 2>
  %res.i894 = shufflevector <4 x float> %res.i892, <4 x float> poison, <2 x i32> <i32 1, i32 3>
  %462 = fneg <2 x float> %res.i894
  %463 = call <2 x float> @llvm.fma.v2f32(<2 x float> %res.i893, <2 x float> %res.i890, <2 x float> %value_phi650)
  %464 = call <2 x float> @llvm.fma.v2f32(<2 x float> %462, <2 x float> %res.i891, <2 x float> %463)
  %465 = call <2 x float> @llvm.fma.v2f32(<2 x float> %res.i893, <2 x float> %res.i891, <2 x float> %value_phi649)
  %466 = call <2 x float> @llvm.fma.v2f32(<2 x float> %res.i894, <2 x float> %res.i890, <2 x float> %465)
  %.not963.not = icmp eq i64 %value_phi647, %".n::Int64756"
  %467 = add nuw i64 %value_phi647, 1
  br i1 %.not963.not, label %L2870, label %L2832

L2870:                                            ; preds = %L2832, %L2814
  %value_phi656 = phi <2 x float> [ zeroinitializer, %L2814 ], [ %466, %L2832 ]
  %value_phi658 = phi <2 x float> [ zeroinitializer, %L2814 ], [ %464, %L2832 ]
  %"\CE\B2::Complex.unbox660" = load float, ptr %"\CE\B2::Complex", align 4
  %468 = fcmp une float %"\CE\B2::Complex.unbox660", 0.000000e+00
  %"\CE\B2::Complex.im_ptr661" = getelementptr inbounds i8, ptr %"\CE\B2::Complex", i64 4
  %"\CE\B2::Complex.im_ptr661.unbox" = load float, ptr %"\CE\B2::Complex.im_ptr661", align 4
  %469 = fcmp une float %"\CE\B2::Complex.im_ptr661.unbox", 0.000000e+00
  %.not966 = or i1 %468, %469
  %470 = shl i64 %value_phi642, 3
  br i1 %.not966, label %L2883, label %L2902

L2883:                                            ; preds = %L2870
  %471 = getelementptr i8, ptr %228, i64 %470
  %472 = getelementptr i8, ptr %471, i64 -8
  %res.i905 = load <4 x float>, ptr %472, align 4
  %res.i906 = shufflevector <4 x float> %res.i905, <4 x float> poison, <2 x i32> <i32 0, i32 2>
  %res.i907 = shufflevector <4 x float> %res.i905, <4 x float> poison, <2 x i32> <i32 1, i32 3>
  %473 = insertelement <2 x float> poison, float %"\CE\B2::Complex.unbox660", i64 0
  %res.i908 = shufflevector <2 x float> %473, <2 x float> poison, <2 x i32> zeroinitializer
  %474 = insertelement <2 x float> poison, float %"\CE\B2::Complex.im_ptr661.unbox", i64 0
  %res.i909 = shufflevector <2 x float> %474, <2 x float> poison, <2 x i32> zeroinitializer
  %475 = fneg <2 x float> %res.i909
  %476 = fmul <2 x float> %res.i906, %res.i908
  %477 = call <2 x float> @llvm.fma.v2f32(<2 x float> %475, <2 x float> %res.i907, <2 x float> %476)
  %478 = fmul <2 x float> %res.i907, %res.i908
  %479 = call <2 x float> @llvm.fma.v2f32(<2 x float> %res.i909, <2 x float> %res.i906, <2 x float> %478)
  br label %L2902

L2902:                                            ; preds = %L2883, %L2870
  %value_phi662 = phi <2 x float> [ %477, %L2883 ], [ <float -0.000000e+00, float -0.000000e+00>, %L2870 ]
  %value_phi663 = phi <2 x float> [ %479, %L2883 ], [ <float -0.000000e+00, float -0.000000e+00>, %L2870 ]
  %480 = load <2 x float>, ptr %"\CE\B1::Complex", align 4
  %res.i895 = shufflevector <2 x float> %480, <2 x float> poison, <2 x i32> zeroinitializer
  %res.i896 = shufflevector <2 x float> %480, <2 x float> poison, <2 x i32> <i32 1, i32 1>
  %481 = fneg <2 x float> %res.i896
  %482 = call <2 x float> @llvm.fma.v2f32(<2 x float> %481, <2 x float> %value_phi656, <2 x float> %value_phi662)
  %483 = call <2 x float> @llvm.fma.v2f32(<2 x float> %res.i895, <2 x float> %value_phi658, <2 x float> %482)
  %484 = call <2 x float> @llvm.fma.v2f32(<2 x float> %res.i896, <2 x float> %value_phi658, <2 x float> %value_phi663)
  %485 = call <2 x float> @llvm.fma.v2f32(<2 x float> %res.i895, <2 x float> %value_phi656, <2 x float> %484)
  %res.i897 = shufflevector <2 x float> %483, <2 x float> %485, <4 x i32> <i32 0, i32 2, i32 1, i32 3>
  %486 = getelementptr i8, ptr %228, i64 %470
  %487 = getelementptr i8, ptr %486, i64 -8
  store <4 x float> %res.i897, ptr %487, align 4
  %488 = add i64 %value_phi642, 2
  br label %L2925

L2925:                                            ; preds = %L2902, %L2809
  %value_phi666 = phi i64 [ %488, %L2902 ], [ %value_phi642, %L2809 ]
  %.not967 = icmp sgt i64 %value_phi666, %"m::Int64"
  br i1 %.not967, label %L3048, label %L2930

L2930:                                            ; preds = %L2925
  %".n::Int64757" = call i64 @llvm.smax.i64(i64 %"n::Int64", i64 0)
  %489 = icmp slt i64 %"n::Int64", 1
  br i1 %489, label %L2986, label %L2948.preheader

L2948.preheader:                                  ; preds = %L2930
  %490 = add i64 %value_phi666, 2305843009213693951
  br label %L2948

L2948:                                            ; preds = %L2948, %L2948.preheader
  %value_phi671 = phi i64 [ %505, %L2948 ], [ 1, %L2948.preheader ]
  %value_phi673 = phi <1 x float> [ %504, %L2948 ], [ zeroinitializer, %L2948.preheader ]
  %value_phi674 = phi <1 x float> [ %502, %L2948 ], [ zeroinitializer, %L2948.preheader ]
  %491 = getelementptr [2 x float], ptr %227, i64 %value_phi671
  %492 = getelementptr [2 x float], ptr %491, i64 -1
  %pointerref676.sroa.0.0.copyload = load float, ptr %492, align 1
  %pointerref676.sroa.2.0..sroa_idx = getelementptr [2 x float], ptr %491, i64 -1, i64 1
  %pointerref676.sroa.2.0.copyload = load float, ptr %pointerref676.sroa.2.0..sroa_idx, align 1
  %493 = insertelement <1 x float> poison, float %pointerref676.sroa.0.0.copyload, i64 0
  %494 = insertelement <1 x float> poison, float %pointerref676.sroa.2.0.copyload, i64 0
  %495 = add nuw i64 %value_phi671, 2305843009213693951
  %496 = mul i64 %495, %"A::Array.size.sroa.0.0.copyload"
  %497 = add i64 %490, %496
  %498 = shl i64 %497, 3
  %499 = getelementptr i8, ptr %6, i64 %498
  %res.i898 = load <2 x float>, ptr %499, align 4
  %res.i899 = shufflevector <2 x float> %res.i898, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i900 = shufflevector <2 x float> %res.i898, <2 x float> poison, <1 x i32> <i32 1>
  %500 = fneg <1 x float> %res.i900
  %501 = call <1 x float> @llvm.fma.v1f32(<1 x float> %res.i899, <1 x float> %493, <1 x float> %value_phi674)
  %502 = call <1 x float> @llvm.fma.v1f32(<1 x float> %500, <1 x float> %494, <1 x float> %501)
  %503 = call <1 x float> @llvm.fma.v1f32(<1 x float> %res.i899, <1 x float> %494, <1 x float> %value_phi673)
  %504 = call <1 x float> @llvm.fma.v1f32(<1 x float> %res.i900, <1 x float> %493, <1 x float> %503)
  %.not968.not = icmp eq i64 %value_phi671, %".n::Int64757"
  %505 = add nuw i64 %value_phi671, 1
  br i1 %.not968.not, label %L2986, label %L2948

L2986:                                            ; preds = %L2948, %L2930
  %value_phi680 = phi <1 x float> [ zeroinitializer, %L2930 ], [ %504, %L2948 ]
  %value_phi682 = phi <1 x float> [ zeroinitializer, %L2930 ], [ %502, %L2948 ]
  %"\CE\B2::Complex.unbox684" = load float, ptr %"\CE\B2::Complex", align 4
  %506 = fcmp une float %"\CE\B2::Complex.unbox684", 0.000000e+00
  %"\CE\B2::Complex.im_ptr685" = getelementptr inbounds i8, ptr %"\CE\B2::Complex", i64 4
  %"\CE\B2::Complex.im_ptr685.unbox" = load float, ptr %"\CE\B2::Complex.im_ptr685", align 4
  %507 = fcmp une float %"\CE\B2::Complex.im_ptr685.unbox", 0.000000e+00
  %.not971 = or i1 %506, %507
  %508 = shl i64 %value_phi666, 3
  br i1 %.not971, label %L2999, label %L3018

L2999:                                            ; preds = %L2986
  %509 = getelementptr i8, ptr %228, i64 %508
  %510 = getelementptr i8, ptr %509, i64 -8
  %res.i902 = load <2 x float>, ptr %510, align 4
  %res.i903 = shufflevector <2 x float> %res.i902, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i904 = shufflevector <2 x float> %res.i902, <2 x float> poison, <1 x i32> <i32 1>
  %511 = insertelement <1 x float> poison, float %"\CE\B2::Complex.unbox684", i64 0
  %512 = insertelement <1 x float> poison, float %"\CE\B2::Complex.im_ptr685.unbox", i64 0
  %513 = fneg <1 x float> %512
  %514 = fmul <1 x float> %res.i903, %511
  %515 = call <1 x float> @llvm.fma.v1f32(<1 x float> %513, <1 x float> %res.i904, <1 x float> %514)
  %516 = fmul <1 x float> %res.i904, %511
  %517 = call <1 x float> @llvm.fma.v1f32(<1 x float> %512, <1 x float> %res.i903, <1 x float> %516)
  br label %L3018

L3018:                                            ; preds = %L2999, %L2986
  %value_phi686 = phi <1 x float> [ %515, %L2999 ], [ <float -0.000000e+00>, %L2986 ]
  %value_phi687 = phi <1 x float> [ %517, %L2999 ], [ <float -0.000000e+00>, %L2986 ]
  %518 = load <2 x float>, ptr %"\CE\B1::Complex", align 4
  %519 = shufflevector <2 x float> %518, <2 x float> poison, <1 x i32> zeroinitializer
  %520 = shufflevector <2 x float> %518, <2 x float> poison, <1 x i32> <i32 1>
  %521 = fneg <1 x float> %520
  %522 = call <1 x float> @llvm.fma.v1f32(<1 x float> %521, <1 x float> %value_phi680, <1 x float> %value_phi686)
  %523 = call <1 x float> @llvm.fma.v1f32(<1 x float> %519, <1 x float> %value_phi682, <1 x float> %522)
  %524 = call <1 x float> @llvm.fma.v1f32(<1 x float> %520, <1 x float> %value_phi682, <1 x float> %value_phi687)
  %525 = call <1 x float> @llvm.fma.v1f32(<1 x float> %519, <1 x float> %value_phi680, <1 x float> %524)
  %res.i901 = shufflevector <1 x float> %523, <1 x float> %525, <2 x i32> <i32 0, i32 1>
  %526 = getelementptr i8, ptr %228, i64 %508
  %527 = getelementptr i8, ptr %526, i64 -8
  store <2 x float> %res.i901, ptr %527, align 4
  br label %L3048

L3048:                                            ; preds = %L3018, %L2925, %L2035, %L1546
  ret void

pass40:                                           ; preds = %pass40, %L213
  %value_phi33 = phi i64 [ 1, %L213 ], [ %541, %pass40 ]
  %value_phi35 = phi <16 x float> [ %res.i778, %L213 ], [ %538, %pass40 ]
  %value_phi36 = phi <16 x float> [ %res.i779, %L213 ], [ %540, %pass40 ]
  %528 = add nsw i64 %value_phi33, -1
  %529 = add i64 %61, %value_phi33
  %530 = mul i64 %529, %"A::Array.size.sroa.0.0.copyload"
  %531 = add i64 %63, %530
  %532 = shl i64 %531, 3
  %533 = getelementptr i8, ptr %6, i64 %532
  %res.i780 = load <32 x float>, ptr %533, align 4
  %res.i782 = shufflevector <32 x float> %res.i780, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %res.i781 = shufflevector <32 x float> %res.i780, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %534 = getelementptr inbounds [1 x <16 x float>], ptr %"new::Tuple", i64 %528
  %535 = getelementptr inbounds [1 x <16 x float>], ptr %"new::Tuple31", i64 %528
  %536 = fneg <16 x float> %res.i782
  %.unbox = load <16 x float>, ptr %534, align 16
  %537 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i781, <16 x float> %.unbox, <16 x float> %value_phi35)
  %.unbox41 = load <16 x float>, ptr %535, align 16
  %538 = call <16 x float> @llvm.fma.v16f32(<16 x float> %536, <16 x float> %.unbox41, <16 x float> %537)
  %539 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i781, <16 x float> %.unbox41, <16 x float> %value_phi36)
  %540 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i782, <16 x float> %.unbox, <16 x float> %539)
  %.not926.not = icmp eq i64 %value_phi33, 4
  %541 = add nuw nsw i64 %value_phi33, 1
  br i1 %.not926.not, label %L266, label %pass40

pass504:                                          ; preds = %L2246, %L2208
  %value_phi495 = phi i64 [ 1, %L2208 ], [ %290, %L2246 ]
  %542 = add nsw i64 %value_phi495, -1
  %543 = getelementptr inbounds [1 x <16 x float>], ptr %1, i64 %542
  %544 = getelementptr inbounds [1 x <16 x float>], ptr %0, i64 %542
  %545 = shl i64 %value_phi495, 7
  %546 = shl i64 %value_phi4581017, 3
  %547 = add i64 %546, -128
  %548 = add i64 %545, %547
  br i1 %.not939, label %L2227, label %L2246

pass553:                                          ; preds = %L2419, %L2381
  %value_phi545 = phi i64 [ 1, %L2381 ], [ %342, %L2419 ]
  %549 = add nsw i64 %value_phi545, -1
  %550 = getelementptr inbounds [1 x <16 x float>], ptr %3, i64 %549
  %551 = getelementptr inbounds [1 x <16 x float>], ptr %2, i64 %549
  %552 = shl i64 %value_phi545, 7
  %553 = shl i64 %value_phi5201020, 3
  %554 = add i64 %553, -128
  %555 = add i64 %552, %554
  br i1 %.not945, label %L2400, label %L2419
}
