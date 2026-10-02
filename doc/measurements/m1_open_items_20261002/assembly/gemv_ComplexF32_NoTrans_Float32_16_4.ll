; Function Signature: gemv_kernel!(InnerBLAS.Vectorized{16, 4}, InnerBLAS.UnitStride, InnerBLAS.NoTrans, Float32, Array{Base.Complex{Float32}, 2}, Array{Base.Complex{Float32}, 1}, Float32, Array{Base.Complex{Float32}, 1}, Int64, Int64, Nothing)
; Function Attrs: noinline
define void @"julia_gemv_kernel!_11081"(float %"\CE\B1::Float32", ptr noundef nonnull align 8 dereferenceable(32) %"A::Array", ptr noundef nonnull align 8 dereferenceable(24) %"x::Array", float %"\CE\B2::Float32", ptr noundef nonnull align 8 dereferenceable(24) %"y::Array", i64 signext %"m::Int64", i64 signext %"n::Int64") #0 {
top:
  %"new::Tuple" = alloca [4 x [1 x <16 x float>]], align 16
  %"new::Tuple31" = alloca [4 x [1 x <16 x float>]], align 16
  %0 = alloca [32 x i64], align 16
  %1 = alloca [32 x i64], align 16
  %"\CE\B2::Float32.fr" = freeze float %"\CE\B2::Float32"
  %2 = icmp sgt i64 %"m::Int64", 4611686018427387903
  br i1 %2, label %L4, label %L6

L4:                                               ; preds = %top
  call void @j_throw_vectorized_length_11337(ptr nonnull @"jl_sym#gemv!#11338.jit", i64 signext %"m::Int64") #4
  unreachable

L6:                                               ; preds = %top
  %3 = icmp sgt i64 %"n::Int64", 4611686018427387903
  br i1 %3, label %L9, label %L11

L9:                                               ; preds = %L6
  call void @j_throw_vectorized_length_11337(ptr nonnull @"jl_sym#gemv!#11338.jit", i64 signext %"n::Int64") #4
  unreachable

L11:                                              ; preds = %L6
  %4 = load ptr, ptr %"A::Array", align 8
  %"A::Array.size_ptr" = getelementptr inbounds i8, ptr %"A::Array", i64 16
  %"A::Array.size.sroa.0.0.copyload" = load i64, ptr %"A::Array.size_ptr", align 8
  %5 = shl i64 %"m::Int64", 3
  %6 = mul i64 %5, %"n::Int64"
  %7 = icmp slt i64 %6, 1048576
  %8 = fcmp une float %"\CE\B2::Float32.fr", 0.000000e+00
  %or.cond = or i1 %7, %8
  %9 = load ptr, ptr %"x::Array", align 8
  %10 = load ptr, ptr %"y::Array", align 8
  %.not809869 = icmp slt i64 %"m::Int64", 64
  br i1 %or.cond, label %L1784, label %L25

L25:                                              ; preds = %L11
  br i1 %.not809869, label %L68.preheader, label %L40.preheader

L40.preheader:                                    ; preds = %L40.preheader, %L25
  %indvar = phi i64 [ %indvar.next, %L40.preheader ], [ 0, %L25 ]
  %value_phi844 = phi i64 [ %12, %L40.preheader ], [ 1, %L25 ]
  %11 = shl i64 %indvar, 9
  %scevgep = getelementptr i8, ptr %10, i64 %11
  call void @llvm.memset.p0.i64(ptr noundef nonnull align 4 dereferenceable(512) %scevgep, i8 0, i64 512, i1 false)
  %12 = add i64 %value_phi844, 64
  %13 = add i64 %value_phi844, 127
  %.not = icmp sgt i64 %13, %"m::Int64"
  %indvar.next = add i64 %indvar, 1
  br i1 %.not, label %L68.preheader, label %L40.preheader

L68.preheader:                                    ; preds = %L40.preheader, %L25
  %value_phi.lcssa = phi i64 [ 1, %L25 ], [ %12, %L40.preheader ]
  %14 = add i64 %value_phi.lcssa, 15
  %.not797845 = icmp sgt i64 %14, %"m::Int64"
  br i1 %.not797845, label %L86, label %L73.lr.ph

L73.lr.ph:                                        ; preds = %L68.preheader
  %invariant.gep = getelementptr i8, ptr %10, i64 -8
  br label %L73

L73:                                              ; preds = %L73, %L73.lr.ph
  %value_phi6846 = phi i64 [ %value_phi.lcssa, %L73.lr.ph ], [ %16, %L73 ]
  %15 = shl i64 %value_phi6846, 3
  %gep881 = getelementptr i8, ptr %invariant.gep, i64 %15
  store <32 x float> zeroinitializer, ptr %gep881, align 4
  %16 = add i64 %value_phi6846, 16
  %17 = add i64 %value_phi6846, 31
  %.not797 = icmp sgt i64 %17, %"m::Int64"
  br i1 %.not797, label %L86, label %L73

L86:                                              ; preds = %L73, %L68.preheader
  %value_phi6.lcssa = phi i64 [ %value_phi.lcssa, %L68.preheader ], [ %16, %L73 ]
  %18 = add nsw i64 %"m::Int64", 1
  %19 = sub i64 %18, %value_phi6.lcssa
  %20 = icmp slt i64 %19, 8
  br i1 %20, label %L102, label %L90

L90:                                              ; preds = %L86
  %21 = shl i64 %value_phi6.lcssa, 3
  %22 = getelementptr i8, ptr %10, i64 %21
  %23 = getelementptr i8, ptr %22, i64 -8
  store <16 x float> zeroinitializer, ptr %23, align 4
  %24 = add i64 %value_phi6.lcssa, 8
  %25 = sub i64 %"m::Int64", %value_phi6.lcssa
  %.pre957 = add i64 %25, -7
  br label %L102

L102:                                             ; preds = %L90, %L86
  %.pre-phi = phi i64 [ %19, %L86 ], [ %.pre957, %L90 ]
  %value_phi7 = phi i64 [ %value_phi6.lcssa, %L86 ], [ %24, %L90 ]
  %26 = icmp slt i64 %.pre-phi, 4
  br i1 %26, label %L119, label %L107

L107:                                             ; preds = %L102
  %27 = shl i64 %value_phi7, 3
  %28 = getelementptr i8, ptr %10, i64 %27
  %29 = getelementptr i8, ptr %28, i64 -8
  store <8 x float> zeroinitializer, ptr %29, align 4
  %30 = add i64 %value_phi7, 4
  %31 = sub i64 %"m::Int64", %value_phi7
  %.pre959 = add i64 %31, -3
  br label %L119

L119:                                             ; preds = %L107, %L102
  %.pre-phi960 = phi i64 [ %.pre-phi, %L102 ], [ %.pre959, %L107 ]
  %value_phi8 = phi i64 [ %value_phi7, %L102 ], [ %30, %L107 ]
  %32 = icmp slt i64 %.pre-phi960, 2
  br i1 %32, label %L136, label %L124

L124:                                             ; preds = %L119
  %33 = shl i64 %value_phi8, 3
  %34 = getelementptr i8, ptr %10, i64 %33
  %35 = getelementptr i8, ptr %34, i64 -8
  store <4 x float> zeroinitializer, ptr %35, align 4
  %36 = add i64 %value_phi8, 2
  br label %L136

L136:                                             ; preds = %L124, %L119
  %value_phi9 = phi i64 [ %36, %L124 ], [ %value_phi8, %L119 ]
  %37 = sub i64 %"m::Int64", %value_phi9
  %38 = icmp ugt i64 %37, 9223372036854775806
  br i1 %38, label %L148, label %L141

L141:                                             ; preds = %L136
  %pointerset_idx = shl i64 %value_phi9, 3
  %39 = getelementptr i8, ptr %10, i64 %pointerset_idx
  %pointerset_ptr = getelementptr i8, ptr %39, i64 -8
  store i64 0, ptr %pointerset_ptr, align 1
  br label %L148

L148:                                             ; preds = %L141, %L136
  %.not798853 = icmp slt i64 %"n::Int64", 4
  br i1 %.not798853, label %L789.preheader, label %L154.lr.ph

L154.lr.ph:                                       ; preds = %L148
  %40 = getelementptr inbounds i8, ptr %"new::Tuple", i64 64
  %41 = getelementptr inbounds i8, ptr %"new::Tuple", i64 128
  %42 = getelementptr inbounds i8, ptr %"new::Tuple", i64 192
  %43 = getelementptr inbounds i8, ptr %"new::Tuple31", i64 64
  %44 = getelementptr inbounds i8, ptr %"new::Tuple31", i64 128
  %45 = getelementptr inbounds i8, ptr %"new::Tuple31", i64 192
  %.not799848 = icmp slt i64 %"m::Int64", 16
  %invariant.gep882 = getelementptr i8, ptr %10, i64 -8
  br label %L154

L789.preheader:                                   ; preds = %L787, %L148
  %value_phi10.lcssa = phi i64 [ 1, %L148 ], [ %107, %L787 ]
  %.not803861 = icmp sgt i64 %value_phi10.lcssa, %"n::Int64"
  br i1 %.not803861, label %L1350.preheader, label %L792.lr.ph

L792.lr.ph:                                       ; preds = %L789.preheader
  %.not804856 = icmp slt i64 %"m::Int64", 16
  %invariant.gep891 = getelementptr i8, ptr %10, i64 -8
  br label %L792

L154:                                             ; preds = %L787, %L154.lr.ph
  %value_phi10854 = phi i64 [ 1, %L154.lr.ph ], [ %107, %L787 ]
  %46 = getelementptr [2 x float], ptr %9, i64 %value_phi10854
  %47 = getelementptr [2 x float], ptr %46, i64 -1
  %pointerref.sroa.0.0.copyload = load float, ptr %47, align 1
  %48 = insertelement <16 x float> poison, float %pointerref.sroa.0.0.copyload, i64 0
  %res.i = shufflevector <16 x float> %48, <16 x float> poison, <16 x i32> zeroinitializer
  store <16 x float> %res.i, ptr %"new::Tuple", align 16
  %pointerref12.sroa.0.0.copyload = load float, ptr %46, align 1
  %49 = insertelement <16 x float> poison, float %pointerref12.sroa.0.0.copyload, i64 0
  %res.i646 = shufflevector <16 x float> %49, <16 x float> poison, <16 x i32> zeroinitializer
  store <16 x float> %res.i646, ptr %40, align 16
  %50 = getelementptr [2 x float], ptr %46, i64 1
  %pointerref15.sroa.0.0.copyload = load float, ptr %50, align 1
  %51 = insertelement <16 x float> poison, float %pointerref15.sroa.0.0.copyload, i64 0
  %res.i647 = shufflevector <16 x float> %51, <16 x float> poison, <16 x i32> zeroinitializer
  store <16 x float> %res.i647, ptr %41, align 16
  %52 = getelementptr [2 x float], ptr %46, i64 2
  %pointerref18.sroa.0.0.copyload = load float, ptr %52, align 1
  %53 = insertelement <16 x float> poison, float %pointerref18.sroa.0.0.copyload, i64 0
  %res.i648 = shufflevector <16 x float> %53, <16 x float> poison, <16 x i32> zeroinitializer
  store <16 x float> %res.i648, ptr %42, align 16
  %pointerref21.sroa.1.0..sroa_idx = getelementptr [2 x float], ptr %46, i64 -1, i64 1
  %pointerref21.sroa.1.0.copyload = load float, ptr %pointerref21.sroa.1.0..sroa_idx, align 1
  %54 = insertelement <16 x float> poison, float %pointerref21.sroa.1.0.copyload, i64 0
  %res.i649 = shufflevector <16 x float> %54, <16 x float> poison, <16 x i32> zeroinitializer
  store <16 x float> %res.i649, ptr %"new::Tuple31", align 16
  %pointerref23.sroa.1.0..sroa_idx = getelementptr [2 x float], ptr %9, i64 %value_phi10854, i64 1
  %pointerref23.sroa.1.0.copyload = load float, ptr %pointerref23.sroa.1.0..sroa_idx, align 1
  %55 = insertelement <16 x float> poison, float %pointerref23.sroa.1.0.copyload, i64 0
  %res.i650 = shufflevector <16 x float> %55, <16 x float> poison, <16 x i32> zeroinitializer
  store <16 x float> %res.i650, ptr %43, align 16
  %pointerref26.sroa.1.0..sroa_idx = getelementptr [2 x float], ptr %46, i64 1, i64 1
  %pointerref26.sroa.1.0.copyload = load float, ptr %pointerref26.sroa.1.0..sroa_idx, align 1
  %56 = insertelement <16 x float> poison, float %pointerref26.sroa.1.0.copyload, i64 0
  %res.i651 = shufflevector <16 x float> %56, <16 x float> poison, <16 x i32> zeroinitializer
  store <16 x float> %res.i651, ptr %44, align 16
  %pointerref29.sroa.1.0..sroa_idx = getelementptr [2 x float], ptr %46, i64 2, i64 1
  %pointerref29.sroa.1.0.copyload = load float, ptr %pointerref29.sroa.1.0..sroa_idx, align 1
  %57 = insertelement <16 x float> poison, float %pointerref29.sroa.1.0.copyload, i64 0
  %res.i652 = shufflevector <16 x float> %57, <16 x float> poison, <16 x i32> zeroinitializer
  store <16 x float> %res.i652, ptr %45, align 16
  br i1 %.not799848, label %L274.preheader, label %L209.lr.ph

L209.lr.ph:                                       ; preds = %L154
  %58 = add i64 %value_phi10854, 2305843009213693950
  br label %L209

L274.preheader:                                   ; preds = %L262, %L154
  %value_phi32.lcssa = phi i64 [ 1, %L154 ], [ %61, %L262 ]
  %.not801851 = icmp sgt i64 %value_phi32.lcssa, %"m::Int64"
  br i1 %.not801851, label %L787, label %L783

L209:                                             ; preds = %L262, %L209.lr.ph
  %value_phi32849 = phi i64 [ 1, %L209.lr.ph ], [ %61, %L262 ]
  %59 = shl i64 %value_phi32849, 3
  %gep883 = getelementptr i8, ptr %invariant.gep882, i64 %59
  %res.i653 = load <32 x float>, ptr %gep883, align 4
  %res.i654 = shufflevector <32 x float> %res.i653, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i655 = shufflevector <32 x float> %res.i653, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %60 = add i64 %value_phi32849, 2305843009213693951
  br label %pass40

L262:                                             ; preds = %pass40
  %res.i659 = shufflevector <16 x float> %467, <16 x float> %469, <32 x i32> <i32 0, i32 16, i32 1, i32 17, i32 2, i32 18, i32 3, i32 19, i32 4, i32 20, i32 5, i32 21, i32 6, i32 22, i32 7, i32 23, i32 8, i32 24, i32 9, i32 25, i32 10, i32 26, i32 11, i32 27, i32 12, i32 28, i32 13, i32 29, i32 14, i32 30, i32 15, i32 31>
  store <32 x float> %res.i659, ptr %gep883, align 4
  %61 = add i64 %value_phi32849, 16
  %62 = add i64 %value_phi32849, 31
  %.not799 = icmp sgt i64 %62, %"m::Int64"
  br i1 %.not799, label %L274.preheader, label %L209

L783:                                             ; preds = %L783, %L274.preheader
  %value_phi47852 = phi i64 [ %106, %L783 ], [ %value_phi32.lcssa, %L274.preheader ]
  %63 = add i64 %value_phi47852, 2305843009213693951
  %64 = add i64 %value_phi10854, 2
  %65 = mul i64 %64, %"A::Array.size.sroa.0.0.copyload"
  %66 = add i64 %63, %65
  %67 = shl i64 %66, 3
  %68 = getelementptr i8, ptr %4, i64 %67
  %pointerref52.sroa.5.0..sroa_idx.3 = getelementptr inbounds i8, ptr %68, i64 4
  %pointerref52.sroa.5.0.copyload.3 = load float, ptr %pointerref52.sroa.5.0..sroa_idx.3, align 1
  %pointerref54.sroa.0.0.copyload.3 = load float, ptr %52, align 1
  %pointerref52.sroa.0.0.copyload.3 = load float, ptr %68, align 1
  %pointerref54.sroa.5.0.copyload.3 = load float, ptr %pointerref29.sroa.1.0..sroa_idx, align 1
  %69 = add i64 %value_phi10854, 1
  %70 = mul i64 %69, %"A::Array.size.sroa.0.0.copyload"
  %71 = add i64 %63, %70
  %72 = shl i64 %71, 3
  %73 = getelementptr i8, ptr %4, i64 %72
  %pointerref52.sroa.5.0..sroa_idx.2 = getelementptr inbounds i8, ptr %73, i64 4
  %pointerref52.sroa.5.0.copyload.2 = load float, ptr %pointerref52.sroa.5.0..sroa_idx.2, align 1
  %pointerref54.sroa.0.0.copyload.2 = load float, ptr %50, align 1
  %pointerref52.sroa.0.0.copyload.2 = load float, ptr %73, align 1
  %pointerref54.sroa.5.0.copyload.2 = load float, ptr %pointerref26.sroa.1.0..sroa_idx, align 1
  %74 = mul i64 %value_phi10854, %"A::Array.size.sroa.0.0.copyload"
  %75 = add i64 %63, %74
  %76 = shl i64 %75, 3
  %77 = getelementptr i8, ptr %4, i64 %76
  %pointerref52.sroa.5.0..sroa_idx.1 = getelementptr inbounds i8, ptr %77, i64 4
  %pointerref52.sroa.5.0.copyload.1 = load float, ptr %pointerref52.sroa.5.0..sroa_idx.1, align 1
  %pointerref54.sroa.0.0.copyload.1 = load float, ptr %46, align 1
  %pointerref52.sroa.0.0.copyload.1 = load float, ptr %77, align 1
  %pointerref54.sroa.5.0.copyload.1 = load float, ptr %pointerref23.sroa.1.0..sroa_idx, align 1
  %78 = add i64 %value_phi10854, 2305843009213693951
  %79 = mul i64 %78, %"A::Array.size.sroa.0.0.copyload"
  %80 = add i64 %63, %79
  %81 = shl i64 %80, 3
  %82 = getelementptr i8, ptr %4, i64 %81
  %pointerref52.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %82, i64 4
  %pointerref52.sroa.5.0.copyload = load float, ptr %pointerref52.sroa.5.0..sroa_idx, align 1
  %pointerref54.sroa.0.0.copyload = load float, ptr %47, align 1
  %pointerref52.sroa.0.0.copyload = load float, ptr %82, align 1
  %pointerref54.sroa.5.0.copyload = load float, ptr %pointerref21.sroa.1.0..sroa_idx, align 1
  %gep885 = getelementptr [2 x float], ptr %invariant.gep882, i64 %value_phi47852
  %83 = load i64, ptr %gep885, align 1
  %.sroa.0.sroa.6.0.extract.shift = lshr i64 %83, 32
  %.sroa.0.sroa.6.0.extract.trunc = trunc i64 %.sroa.0.sroa.6.0.extract.shift to i32
  %84 = bitcast i32 %.sroa.0.sroa.6.0.extract.trunc to float
  %85 = call float @llvm.fma.f32(float %pointerref52.sroa.0.0.copyload, float %pointerref54.sroa.5.0.copyload, float %84)
  %86 = call float @llvm.fma.f32(float %pointerref52.sroa.5.0.copyload, float %pointerref54.sroa.0.0.copyload, float %85)
  %87 = call float @llvm.fma.f32(float %pointerref52.sroa.0.0.copyload.1, float %pointerref54.sroa.5.0.copyload.1, float %86)
  %88 = call float @llvm.fma.f32(float %pointerref52.sroa.5.0.copyload.1, float %pointerref54.sroa.0.0.copyload.1, float %87)
  %89 = call float @llvm.fma.f32(float %pointerref52.sroa.0.0.copyload.2, float %pointerref54.sroa.5.0.copyload.2, float %88)
  %90 = call float @llvm.fma.f32(float %pointerref52.sroa.5.0.copyload.2, float %pointerref54.sroa.0.0.copyload.2, float %89)
  %91 = call float @llvm.fma.f32(float %pointerref52.sroa.0.0.copyload.3, float %pointerref54.sroa.5.0.copyload.3, float %90)
  %92 = call float @llvm.fma.f32(float %pointerref52.sroa.5.0.copyload.3, float %pointerref54.sroa.0.0.copyload.3, float %91)
  %93 = fneg float %pointerref52.sroa.5.0.copyload.3
  %94 = fneg float %pointerref52.sroa.5.0.copyload.2
  %95 = fneg float %pointerref52.sroa.5.0.copyload.1
  %96 = fneg float %pointerref52.sroa.5.0.copyload
  %.sroa.0.sroa.0.0.extract.trunc = trunc i64 %83 to i32
  %97 = bitcast i32 %.sroa.0.sroa.0.0.extract.trunc to float
  %98 = call float @llvm.fma.f32(float %pointerref52.sroa.0.0.copyload, float %pointerref54.sroa.0.0.copyload, float %97)
  %99 = call float @llvm.fma.f32(float %96, float %pointerref54.sroa.5.0.copyload, float %98)
  %100 = call float @llvm.fma.f32(float %pointerref52.sroa.0.0.copyload.1, float %pointerref54.sroa.0.0.copyload.1, float %99)
  %101 = call float @llvm.fma.f32(float %95, float %pointerref54.sroa.5.0.copyload.1, float %100)
  %102 = call float @llvm.fma.f32(float %pointerref52.sroa.0.0.copyload.2, float %pointerref54.sroa.0.0.copyload.2, float %101)
  %103 = call float @llvm.fma.f32(float %94, float %pointerref54.sroa.5.0.copyload.2, float %102)
  %104 = call float @llvm.fma.f32(float %pointerref52.sroa.0.0.copyload.3, float %pointerref54.sroa.0.0.copyload.3, float %103)
  %105 = call float @llvm.fma.f32(float %93, float %pointerref54.sroa.5.0.copyload.3, float %104)
  %pointerset_idx67 = shl i64 %value_phi47852, 3
  %gep887 = getelementptr i8, ptr %invariant.gep882, i64 %pointerset_idx67
  store float %105, ptr %gep887, align 1
  %gep887.sroa_idx = getelementptr inbounds i8, ptr %gep887, i64 4
  store float %92, ptr %gep887.sroa_idx, align 1
  %106 = add i64 %value_phi47852, 1
  %.not801 = icmp sgt i64 %106, %"m::Int64"
  br i1 %.not801, label %L787, label %L783

L787:                                             ; preds = %L783, %L274.preheader
  %107 = add i64 %value_phi10854, 4
  %108 = add i64 %value_phi10854, 7
  %.not798 = icmp sgt i64 %108, %"n::Int64"
  br i1 %.not798, label %L789.preheader, label %L154

L1350.preheader:                                  ; preds = %L1347, %L789.preheader
  br i1 %.not809869, label %L1397.preheader, label %L1356.preheader.lr.ph

L1356.preheader.lr.ph:                            ; preds = %L1350.preheader
  %invariant.gep893 = getelementptr i8, ptr %10, i64 -8
  %109 = insertelement <16 x float> poison, float %"\CE\B1::Float32", i64 0
  %res.i672 = shufflevector <16 x float> %109, <16 x float> poison, <16 x i32> zeroinitializer
  br label %L1356.preheader

L792:                                             ; preds = %L1347, %L792.lr.ph
  %value_phi179862 = phi i64 [ %value_phi10.lcssa, %L792.lr.ph ], [ %143, %L1347 ]
  %110 = getelementptr [2 x float], ptr %9, i64 %value_phi179862
  %111 = getelementptr [2 x float], ptr %110, i64 -1
  %pointerref181.sroa.0.0.copyload = load float, ptr %111, align 1
  %112 = insertelement <16 x float> poison, float %pointerref181.sroa.0.0.copyload, i64 0
  %res.i660 = shufflevector <16 x float> %112, <16 x float> poison, <16 x i32> zeroinitializer
  %pointerref183.sroa.1.0..sroa_idx = getelementptr [2 x float], ptr %110, i64 -1, i64 1
  %pointerref183.sroa.1.0.copyload = load float, ptr %pointerref183.sroa.1.0..sroa_idx, align 1
  %113 = insertelement <16 x float> poison, float %pointerref183.sroa.1.0.copyload, i64 0
  %res.i661 = shufflevector <16 x float> %113, <16 x float> poison, <16 x i32> zeroinitializer
  br i1 %.not804856, label %L848.preheader, label %L807.lr.ph

L807.lr.ph:                                       ; preds = %L792
  %114 = add i64 %value_phi179862, 2305843009213693951
  %115 = mul i64 %114, %"A::Array.size.sroa.0.0.copyload"
  %116 = add i64 %115, 2305843009213693951
  br label %L807

L848.preheader:                                   ; preds = %L807, %L792
  %value_phi184.lcssa = phi i64 [ 1, %L792 ], [ %129, %L807 ]
  %.not805859 = icmp sgt i64 %value_phi184.lcssa, %"m::Int64"
  br i1 %.not805859, label %L1347, label %L1341.lr.ph

L1341.lr.ph:                                      ; preds = %L848.preheader
  %117 = add i64 %value_phi179862, 2305843009213693951
  %118 = mul i64 %117, %"A::Array.size.sroa.0.0.copyload"
  %119 = add i64 %118, 2305843009213693951
  br label %L1341

L807:                                             ; preds = %L807, %L807.lr.ph
  %value_phi184857 = phi i64 [ 1, %L807.lr.ph ], [ %129, %L807 ]
  %120 = shl i64 %value_phi184857, 3
  %gep892 = getelementptr i8, ptr %invariant.gep891, i64 %120
  %res.i662 = load <32 x float>, ptr %gep892, align 4
  %res.i663 = shufflevector <32 x float> %res.i662, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i664 = shufflevector <32 x float> %res.i662, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %121 = add i64 %116, %value_phi184857
  %122 = shl i64 %121, 3
  %123 = getelementptr i8, ptr %4, i64 %122
  %res.i665 = load <32 x float>, ptr %123, align 4
  %res.i666 = shufflevector <32 x float> %res.i665, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i667 = shufflevector <32 x float> %res.i665, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %124 = fneg <16 x float> %res.i667
  %125 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i666, <16 x float> %res.i660, <16 x float> %res.i663)
  %126 = call <16 x float> @llvm.fma.v16f32(<16 x float> %124, <16 x float> %res.i661, <16 x float> %125)
  %127 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i666, <16 x float> %res.i661, <16 x float> %res.i664)
  %128 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i667, <16 x float> %res.i660, <16 x float> %127)
  %res.i668 = shufflevector <16 x float> %126, <16 x float> %128, <32 x i32> <i32 0, i32 16, i32 1, i32 17, i32 2, i32 18, i32 3, i32 19, i32 4, i32 20, i32 5, i32 21, i32 6, i32 22, i32 7, i32 23, i32 8, i32 24, i32 9, i32 25, i32 10, i32 26, i32 11, i32 27, i32 12, i32 28, i32 13, i32 29, i32 14, i32 30, i32 15, i32 31>
  store <32 x float> %res.i668, ptr %gep892, align 4
  %129 = add i64 %value_phi184857, 16
  %130 = add i64 %value_phi184857, 31
  %.not804 = icmp sgt i64 %130, %"m::Int64"
  br i1 %.not804, label %L848.preheader, label %L807

L1341:                                            ; preds = %L1341, %L1341.lr.ph
  %value_phi185860 = phi i64 [ %value_phi184.lcssa, %L1341.lr.ph ], [ %142, %L1341 ]
  %131 = getelementptr [2 x float], ptr %10, i64 %value_phi185860
  %pointerref187.sroa.6.0..sroa_idx = getelementptr [2 x float], ptr %131, i64 -1, i64 1
  %pointerref187.sroa.6.0.copyload = load float, ptr %pointerref187.sroa.6.0..sroa_idx, align 1
  %132 = add i64 %119, %value_phi185860
  %133 = shl i64 %132, 3
  %134 = getelementptr i8, ptr %4, i64 %133
  %pointerref188.sroa.0.0.copyload = load float, ptr %134, align 1
  %pointerref188.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %134, i64 4
  %pointerref188.sroa.5.0.copyload = load float, ptr %pointerref188.sroa.5.0..sroa_idx, align 1
  %pointerref190.sroa.0.0.copyload = load float, ptr %111, align 1
  %pointerref190.sroa.5.0.copyload = load float, ptr %pointerref183.sroa.1.0..sroa_idx, align 1
  %135 = fneg float %pointerref188.sroa.5.0.copyload
  %136 = getelementptr [2 x float], ptr %131, i64 -1
  %pointerref187.sroa.0.0.copyload = load float, ptr %136, align 1
  %137 = call float @llvm.fma.f32(float %pointerref188.sroa.0.0.copyload, float %pointerref190.sroa.0.0.copyload, float %pointerref187.sroa.0.0.copyload)
  %138 = call float @llvm.fma.f32(float %135, float %pointerref190.sroa.5.0.copyload, float %137)
  %139 = call float @llvm.fma.f32(float %pointerref188.sroa.0.0.copyload, float %pointerref190.sroa.5.0.copyload, float %pointerref187.sroa.6.0.copyload)
  %140 = call float @llvm.fma.f32(float %pointerref188.sroa.5.0.copyload, float %pointerref190.sroa.0.0.copyload, float %139)
  %pointerset_idx200 = shl i64 %value_phi185860, 3
  %141 = getelementptr i8, ptr %10, i64 %pointerset_idx200
  %pointerset_ptr202 = getelementptr i8, ptr %141, i64 -8
  store float %138, ptr %pointerset_ptr202, align 1
  %"new::Complex199.sroa.2.0.pointerset_ptr202.sroa_idx" = getelementptr i8, ptr %141, i64 -4
  store float %140, ptr %"new::Complex199.sroa.2.0.pointerset_ptr202.sroa_idx", align 1
  %142 = add i64 %value_phi185860, 1
  %.not805 = icmp sgt i64 %142, %"m::Int64"
  br i1 %.not805, label %L1347, label %L1341

L1347:                                            ; preds = %L1341, %L848.preheader
  %143 = add i64 %value_phi179862, 1
  %.not803 = icmp sgt i64 %143, %"n::Int64"
  br i1 %.not803, label %L1350.preheader, label %L792

L1356.preheader:                                  ; preds = %L1356.preheader, %L1356.preheader.lr.ph
  %value_phi314864 = phi i64 [ 1, %L1356.preheader.lr.ph ], [ %153, %L1356.preheader ]
  %144 = shl i64 %value_phi314864, 3
  %gep894 = getelementptr i8, ptr %invariant.gep893, i64 %144
  %res.i669 = load <32 x float>, ptr %gep894, align 4
  %res.i670 = shufflevector <32 x float> %res.i669, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i671 = shufflevector <32 x float> %res.i669, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %145 = fmul <16 x float> %res.i672, %res.i670
  %146 = fmul <16 x float> %res.i672, %res.i671
  %res.i674 = shufflevector <16 x float> %145, <16 x float> %146, <32 x i32> <i32 0, i32 16, i32 1, i32 17, i32 2, i32 18, i32 3, i32 19, i32 4, i32 20, i32 5, i32 21, i32 6, i32 22, i32 7, i32 23, i32 8, i32 24, i32 9, i32 25, i32 10, i32 26, i32 11, i32 27, i32 12, i32 28, i32 13, i32 29, i32 14, i32 30, i32 15, i32 31>
  store <32 x float> %res.i674, ptr %gep894, align 4
  %gep894.1 = getelementptr i8, ptr %gep894, i64 128
  %res.i669.1 = load <32 x float>, ptr %gep894.1, align 4
  %res.i670.1 = shufflevector <32 x float> %res.i669.1, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i671.1 = shufflevector <32 x float> %res.i669.1, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %147 = fmul <16 x float> %res.i672, %res.i670.1
  %148 = fmul <16 x float> %res.i672, %res.i671.1
  %res.i674.1 = shufflevector <16 x float> %147, <16 x float> %148, <32 x i32> <i32 0, i32 16, i32 1, i32 17, i32 2, i32 18, i32 3, i32 19, i32 4, i32 20, i32 5, i32 21, i32 6, i32 22, i32 7, i32 23, i32 8, i32 24, i32 9, i32 25, i32 10, i32 26, i32 11, i32 27, i32 12, i32 28, i32 13, i32 29, i32 14, i32 30, i32 15, i32 31>
  store <32 x float> %res.i674.1, ptr %gep894.1, align 4
  %gep894.2 = getelementptr i8, ptr %gep894, i64 256
  %res.i669.2 = load <32 x float>, ptr %gep894.2, align 4
  %res.i670.2 = shufflevector <32 x float> %res.i669.2, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i671.2 = shufflevector <32 x float> %res.i669.2, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %149 = fmul <16 x float> %res.i672, %res.i670.2
  %150 = fmul <16 x float> %res.i672, %res.i671.2
  %res.i674.2 = shufflevector <16 x float> %149, <16 x float> %150, <32 x i32> <i32 0, i32 16, i32 1, i32 17, i32 2, i32 18, i32 3, i32 19, i32 4, i32 20, i32 5, i32 21, i32 6, i32 22, i32 7, i32 23, i32 8, i32 24, i32 9, i32 25, i32 10, i32 26, i32 11, i32 27, i32 12, i32 28, i32 13, i32 29, i32 14, i32 30, i32 15, i32 31>
  store <32 x float> %res.i674.2, ptr %gep894.2, align 4
  %gep894.3 = getelementptr i8, ptr %gep894, i64 384
  %res.i669.3 = load <32 x float>, ptr %gep894.3, align 4
  %res.i670.3 = shufflevector <32 x float> %res.i669.3, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i671.3 = shufflevector <32 x float> %res.i669.3, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %151 = fmul <16 x float> %res.i672, %res.i670.3
  %152 = fmul <16 x float> %res.i672, %res.i671.3
  %res.i674.3 = shufflevector <16 x float> %151, <16 x float> %152, <32 x i32> <i32 0, i32 16, i32 1, i32 17, i32 2, i32 18, i32 3, i32 19, i32 4, i32 20, i32 5, i32 21, i32 6, i32 22, i32 7, i32 23, i32 8, i32 24, i32 9, i32 25, i32 10, i32 26, i32 11, i32 27, i32 12, i32 28, i32 13, i32 29, i32 14, i32 30, i32 15, i32 31>
  store <32 x float> %res.i674.3, ptr %gep894.3, align 4
  %153 = add i64 %value_phi314864, 64
  %154 = add i64 %value_phi314864, 127
  %.not806 = icmp sgt i64 %154, %"m::Int64"
  br i1 %.not806, label %L1397.preheader, label %L1356.preheader

L1397.preheader:                                  ; preds = %L1356.preheader, %L1350.preheader
  %value_phi314.lcssa = phi i64 [ 1, %L1350.preheader ], [ %153, %L1356.preheader ]
  %155 = add i64 %value_phi314.lcssa, 15
  %.not808866 = icmp sgt i64 %155, %"m::Int64"
  br i1 %.not808866, label %L1428, label %L1402.lr.ph

L1402.lr.ph:                                      ; preds = %L1397.preheader
  %invariant.gep895 = getelementptr i8, ptr %10, i64 -8
  %156 = insertelement <16 x float> poison, float %"\CE\B1::Float32", i64 0
  %res.i678 = shufflevector <16 x float> %156, <16 x float> poison, <16 x i32> zeroinitializer
  br label %L1402

L1402:                                            ; preds = %L1402, %L1402.lr.ph
  %value_phi320867 = phi i64 [ %value_phi314.lcssa, %L1402.lr.ph ], [ %160, %L1402 ]
  %157 = shl i64 %value_phi320867, 3
  %gep896 = getelementptr i8, ptr %invariant.gep895, i64 %157
  %res.i675 = load <32 x float>, ptr %gep896, align 4
  %res.i676 = shufflevector <32 x float> %res.i675, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i677 = shufflevector <32 x float> %res.i675, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %158 = fmul <16 x float> %res.i678, %res.i676
  %159 = fmul <16 x float> %res.i678, %res.i677
  %res.i680 = shufflevector <16 x float> %158, <16 x float> %159, <32 x i32> <i32 0, i32 16, i32 1, i32 17, i32 2, i32 18, i32 3, i32 19, i32 4, i32 20, i32 5, i32 21, i32 6, i32 22, i32 7, i32 23, i32 8, i32 24, i32 9, i32 25, i32 10, i32 26, i32 11, i32 27, i32 12, i32 28, i32 13, i32 29, i32 14, i32 30, i32 15, i32 31>
  store <32 x float> %res.i680, ptr %gep896, align 4
  %160 = add i64 %value_phi320867, 16
  %161 = add i64 %value_phi320867, 31
  %.not808 = icmp sgt i64 %161, %"m::Int64"
  br i1 %.not808, label %L1428, label %L1402

L1428:                                            ; preds = %L1402, %L1397.preheader
  %value_phi320.lcssa = phi i64 [ %value_phi314.lcssa, %L1397.preheader ], [ %160, %L1402 ]
  %162 = sub i64 %18, %value_phi320.lcssa
  %163 = icmp slt i64 %162, 8
  br i1 %163, label %L1457, label %L1432

L1432:                                            ; preds = %L1428
  %164 = shl i64 %value_phi320.lcssa, 3
  %165 = getelementptr i8, ptr %10, i64 %164
  %166 = getelementptr i8, ptr %165, i64 -8
  %res.i681 = load <16 x float>, ptr %166, align 4
  %res.i682 = shufflevector <16 x float> %res.i681, <16 x float> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i683 = shufflevector <16 x float> %res.i681, <16 x float> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %167 = insertelement <8 x float> poison, float %"\CE\B1::Float32", i64 0
  %res.i684 = shufflevector <8 x float> %167, <8 x float> poison, <8 x i32> zeroinitializer
  %168 = fmul <8 x float> %res.i684, %res.i682
  %169 = fmul <8 x float> %res.i684, %res.i683
  %res.i686 = shufflevector <8 x float> %168, <8 x float> %169, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  store <16 x float> %res.i686, ptr %166, align 4
  %170 = add i64 %value_phi320.lcssa, 8
  %171 = sub i64 %"m::Int64", %value_phi320.lcssa
  %.pre962 = add i64 %171, -7
  br label %L1457

L1457:                                            ; preds = %L1432, %L1428
  %.pre-phi963 = phi i64 [ %162, %L1428 ], [ %.pre962, %L1432 ]
  %value_phi321 = phi i64 [ %value_phi320.lcssa, %L1428 ], [ %170, %L1432 ]
  %172 = icmp slt i64 %.pre-phi963, 4
  br i1 %172, label %L1487, label %L1462

L1462:                                            ; preds = %L1457
  %173 = shl i64 %value_phi321, 3
  %174 = getelementptr i8, ptr %10, i64 %173
  %175 = getelementptr i8, ptr %174, i64 -8
  %res.i687 = load <8 x float>, ptr %175, align 4
  %res.i688 = shufflevector <8 x float> %res.i687, <8 x float> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i689 = shufflevector <8 x float> %res.i687, <8 x float> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %176 = insertelement <4 x float> poison, float %"\CE\B1::Float32", i64 0
  %res.i690 = shufflevector <4 x float> %176, <4 x float> poison, <4 x i32> zeroinitializer
  %177 = fmul <4 x float> %res.i690, %res.i688
  %178 = fmul <4 x float> %res.i690, %res.i689
  %res.i692 = shufflevector <4 x float> %177, <4 x float> %178, <8 x i32> <i32 0, i32 4, i32 1, i32 5, i32 2, i32 6, i32 3, i32 7>
  store <8 x float> %res.i692, ptr %175, align 4
  %179 = add i64 %value_phi321, 4
  %180 = sub i64 %"m::Int64", %value_phi321
  %.pre965 = add i64 %180, -3
  br label %L1487

L1487:                                            ; preds = %L1462, %L1457
  %.pre-phi966 = phi i64 [ %.pre-phi963, %L1457 ], [ %.pre965, %L1462 ]
  %value_phi322 = phi i64 [ %value_phi321, %L1457 ], [ %179, %L1462 ]
  %181 = icmp slt i64 %.pre-phi966, 2
  br i1 %181, label %L1517, label %L1492

L1492:                                            ; preds = %L1487
  %182 = shl i64 %value_phi322, 3
  %183 = getelementptr i8, ptr %10, i64 %182
  %184 = getelementptr i8, ptr %183, i64 -8
  %res.i693 = load <4 x float>, ptr %184, align 4
  %res.i694 = shufflevector <4 x float> %res.i693, <4 x float> poison, <2 x i32> <i32 0, i32 2>
  %res.i695 = shufflevector <4 x float> %res.i693, <4 x float> poison, <2 x i32> <i32 1, i32 3>
  %185 = insertelement <2 x float> poison, float %"\CE\B1::Float32", i64 0
  %res.i696 = shufflevector <2 x float> %185, <2 x float> poison, <2 x i32> zeroinitializer
  %186 = fmul <2 x float> %res.i696, %res.i694
  %187 = fmul <2 x float> %res.i696, %res.i695
  %res.i698 = shufflevector <2 x float> %186, <2 x float> %187, <4 x i32> <i32 0, i32 2, i32 1, i32 3>
  store <4 x float> %res.i698, ptr %184, align 4
  %188 = add i64 %value_phi322, 2
  br label %L1517

L1517:                                            ; preds = %L1492, %L1487
  %value_phi323 = phi i64 [ %188, %L1492 ], [ %value_phi322, %L1487 ]
  %189 = sub i64 %"m::Int64", %value_phi323
  %190 = icmp ugt i64 %189, 9223372036854775806
  br i1 %190, label %L2670, label %L1769

L1769:                                            ; preds = %L1517
  %191 = getelementptr [2 x float], ptr %10, i64 %value_phi323
  %192 = getelementptr [2 x float], ptr %191, i64 -1
  %pointerset_idx331 = shl i64 %value_phi323, 3
  %193 = getelementptr i8, ptr %10, i64 %pointerset_idx331
  %pointerset_ptr333 = getelementptr i8, ptr %193, i64 -8
  %194 = load <2 x float>, ptr %192, align 1
  %195 = insertelement <2 x float> poison, float %"\CE\B1::Float32", i64 0
  %196 = shufflevector <2 x float> %195, <2 x float> poison, <2 x i32> zeroinitializer
  %197 = fmul <2 x float> %194, %196
  store <2 x float> %197, ptr %pointerset_ptr333, align 1
  br label %L2670

L1784:                                            ; preds = %L11
  br i1 %.not809869, label %L2004.preheader, label %L1800.lr.ph

L1800.lr.ph:                                      ; preds = %L1784
  %198 = icmp slt i64 %"n::Int64", 1
  %invariant.gep905 = getelementptr i8, ptr %10, i64 -8
  %199 = insertelement <16 x float> poison, float %"\CE\B2::Float32.fr", i64 0
  %res.i719 = shufflevector <16 x float> %199, <16 x float> poison, <16 x i32> zeroinitializer
  %200 = insertelement <16 x float> poison, float %"\CE\B1::Float32", i64 0
  %res.i713 = shufflevector <16 x float> %200, <16 x float> poison, <16 x i32> zeroinitializer
  br label %L1800

L2004.preheader:                                  ; preds = %L2001, %L1784
  %value_phi389.lcssa = phi i64 [ 1, %L1784 ], [ %269, %L2001 ]
  %201 = add i64 %value_phi389.lcssa, 31
  %.not812872 = icmp sgt i64 %201, %"m::Int64"
  br i1 %.not812872, label %L2161.preheader, label %L2009.lr.ph

L2009.lr.ph:                                      ; preds = %L2004.preheader
  %".n::Int64626" = call i64 @llvm.smax.i64(i64 %"n::Int64", i64 0)
  %202 = icmp slt i64 %"n::Int64", 1
  %invariant.gep913 = getelementptr i8, ptr %10, i64 -8
  %203 = insertelement <16 x float> poison, float %"\CE\B2::Float32.fr", i64 0
  %res.i735 = shufflevector <16 x float> %203, <16 x float> poison, <16 x i32> zeroinitializer
  %204 = insertelement <16 x float> poison, float %"\CE\B1::Float32", i64 0
  %res.i729 = shufflevector <16 x float> %204, <16 x float> poison, <16 x i32> zeroinitializer
  br label %L2009

L1800:                                            ; preds = %L2001, %L1800.lr.ph
  %value_phi389870 = phi i64 [ 1, %L1800.lr.ph ], [ %269, %L2001 ]
  br i1 %198, label %L1942, label %L1834.preheader

L1834.preheader:                                  ; preds = %L1800
  %205 = add i64 %value_phi389870, 2305843009213693951
  %206 = add nuw nsw i64 %value_phi389870, 15
  %207 = add nuw nsw i64 %value_phi389870, 31
  %208 = add nuw nsw i64 %value_phi389870, 47
  br label %L1834

L1834:                                            ; preds = %L1834, %L1834.preheader
  %value_phi402 = phi i64 [ %247, %L1834 ], [ 1, %L1834.preheader ]
  %value_phi404 = phi <16 x float> [ %222, %L1834 ], [ zeroinitializer, %L1834.preheader ]
  %value_phi405 = phi <16 x float> [ %230, %L1834 ], [ zeroinitializer, %L1834.preheader ]
  %value_phi406 = phi <16 x float> [ %238, %L1834 ], [ zeroinitializer, %L1834.preheader ]
  %value_phi407 = phi <16 x float> [ %246, %L1834 ], [ zeroinitializer, %L1834.preheader ]
  %value_phi408 = phi <16 x float> [ %220, %L1834 ], [ zeroinitializer, %L1834.preheader ]
  %value_phi409 = phi <16 x float> [ %228, %L1834 ], [ zeroinitializer, %L1834.preheader ]
  %value_phi410 = phi <16 x float> [ %236, %L1834 ], [ zeroinitializer, %L1834.preheader ]
  %value_phi411 = phi <16 x float> [ %244, %L1834 ], [ zeroinitializer, %L1834.preheader ]
  %209 = getelementptr [2 x float], ptr %9, i64 %value_phi402
  %210 = getelementptr [2 x float], ptr %209, i64 -1
  %pointerref413.sroa.0.0.copyload = load float, ptr %210, align 1
  %pointerref413.sroa.2.0..sroa_idx = getelementptr [2 x float], ptr %209, i64 -1, i64 1
  %pointerref413.sroa.2.0.copyload = load float, ptr %pointerref413.sroa.2.0..sroa_idx, align 1
  %211 = insertelement <16 x float> poison, float %pointerref413.sroa.0.0.copyload, i64 0
  %res.i699 = shufflevector <16 x float> %211, <16 x float> poison, <16 x i32> zeroinitializer
  %212 = insertelement <16 x float> poison, float %pointerref413.sroa.2.0.copyload, i64 0
  %res.i700 = shufflevector <16 x float> %212, <16 x float> poison, <16 x i32> zeroinitializer
  %213 = add nuw nsw i64 %value_phi402, 2305843009213693951
  %214 = mul i64 %213, %"A::Array.size.sroa.0.0.copyload"
  %215 = add i64 %205, %214
  %216 = shl i64 %215, 3
  %217 = getelementptr i8, ptr %4, i64 %216
  %res.i701 = load <32 x float>, ptr %217, align 4
  %res.i702 = shufflevector <32 x float> %res.i701, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i703 = shufflevector <32 x float> %res.i701, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %218 = fneg <16 x float> %res.i703
  %219 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i702, <16 x float> %res.i699, <16 x float> %value_phi408)
  %220 = call <16 x float> @llvm.fma.v16f32(<16 x float> %218, <16 x float> %res.i700, <16 x float> %219)
  %221 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i702, <16 x float> %res.i700, <16 x float> %value_phi404)
  %222 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i703, <16 x float> %res.i699, <16 x float> %221)
  %223 = add i64 %206, %214
  %224 = shl i64 %223, 3
  %225 = getelementptr i8, ptr %4, i64 %224
  %res.i704 = load <32 x float>, ptr %225, align 4
  %res.i705 = shufflevector <32 x float> %res.i704, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i706 = shufflevector <32 x float> %res.i704, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %226 = fneg <16 x float> %res.i706
  %227 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i705, <16 x float> %res.i699, <16 x float> %value_phi409)
  %228 = call <16 x float> @llvm.fma.v16f32(<16 x float> %226, <16 x float> %res.i700, <16 x float> %227)
  %229 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i705, <16 x float> %res.i700, <16 x float> %value_phi405)
  %230 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i706, <16 x float> %res.i699, <16 x float> %229)
  %231 = add i64 %207, %214
  %232 = shl i64 %231, 3
  %233 = getelementptr i8, ptr %4, i64 %232
  %res.i707 = load <32 x float>, ptr %233, align 4
  %res.i708 = shufflevector <32 x float> %res.i707, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i709 = shufflevector <32 x float> %res.i707, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %234 = fneg <16 x float> %res.i709
  %235 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i708, <16 x float> %res.i699, <16 x float> %value_phi410)
  %236 = call <16 x float> @llvm.fma.v16f32(<16 x float> %234, <16 x float> %res.i700, <16 x float> %235)
  %237 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i708, <16 x float> %res.i700, <16 x float> %value_phi406)
  %238 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i709, <16 x float> %res.i699, <16 x float> %237)
  %239 = add i64 %208, %214
  %240 = shl i64 %239, 3
  %241 = getelementptr i8, ptr %4, i64 %240
  %res.i710 = load <32 x float>, ptr %241, align 4
  %res.i711 = shufflevector <32 x float> %res.i710, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i712 = shufflevector <32 x float> %res.i710, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %242 = fneg <16 x float> %res.i712
  %243 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i711, <16 x float> %res.i699, <16 x float> %value_phi411)
  %244 = call <16 x float> @llvm.fma.v16f32(<16 x float> %242, <16 x float> %res.i700, <16 x float> %243)
  %245 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i711, <16 x float> %res.i700, <16 x float> %value_phi407)
  %246 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i712, <16 x float> %res.i699, <16 x float> %245)
  %.not810.not = icmp eq i64 %value_phi402, %"n::Int64"
  %247 = add nuw nsw i64 %value_phi402, 1
  br i1 %.not810.not, label %L1942, label %L1834

L1942:                                            ; preds = %L1834, %L1800
  %.unbox439 = phi <16 x float> [ zeroinitializer, %L1800 ], [ %222, %L1834 ]
  %.unbox439.1 = phi <16 x float> [ zeroinitializer, %L1800 ], [ %230, %L1834 ]
  %.unbox439.2 = phi <16 x float> [ zeroinitializer, %L1800 ], [ %238, %L1834 ]
  %.unbox439.3 = phi <16 x float> [ zeroinitializer, %L1800 ], [ %246, %L1834 ]
  %.unbox438 = phi <16 x float> [ zeroinitializer, %L1800 ], [ %220, %L1834 ]
  %.unbox438.1 = phi <16 x float> [ zeroinitializer, %L1800 ], [ %228, %L1834 ]
  %.unbox438.2 = phi <16 x float> [ zeroinitializer, %L1800 ], [ %236, %L1834 ]
  %.unbox438.3 = phi <16 x float> [ zeroinitializer, %L1800 ], [ %244, %L1834 ]
  store <16 x float> %.unbox439, ptr %0, align 16
  %.sroa.6931.0..sroa_idx = getelementptr inbounds i8, ptr %0, i64 64
  store <16 x float> %.unbox439.1, ptr %.sroa.6931.0..sroa_idx, align 16
  %.sroa.7.0..sroa_idx = getelementptr inbounds i8, ptr %0, i64 128
  store <16 x float> %.unbox439.2, ptr %.sroa.7.0..sroa_idx, align 16
  %.sroa.8.0..sroa_idx = getelementptr inbounds i8, ptr %0, i64 192
  store <16 x float> %.unbox439.3, ptr %.sroa.8.0..sroa_idx, align 16
  store <16 x float> %.unbox438, ptr %1, align 16
  %.sroa.6937.0..sroa_idx = getelementptr inbounds i8, ptr %1, i64 64
  store <16 x float> %.unbox438.1, ptr %.sroa.6937.0..sroa_idx, align 16
  %.sroa.7939.0..sroa_idx = getelementptr inbounds i8, ptr %1, i64 128
  store <16 x float> %.unbox438.2, ptr %.sroa.7939.0..sroa_idx, align 16
  %.sroa.8941.0..sroa_idx = getelementptr inbounds i8, ptr %1, i64 192
  store <16 x float> %.unbox438.3, ptr %.sroa.8941.0..sroa_idx, align 16
  br i1 %8, label %pass435.us, label %pass435.3

pass435.us:                                       ; preds = %pass435.us, %L1942
  %value_phi426.us = phi i64 [ %259, %pass435.us ], [ 1, %L1942 ]
  %248 = add nsw i64 %value_phi426.us, -1
  %249 = getelementptr inbounds [1 x <16 x float>], ptr %1, i64 %248
  %250 = getelementptr inbounds [1 x <16 x float>], ptr %0, i64 %248
  %251 = shl i64 %value_phi426.us, 7
  %252 = shl i64 %value_phi389870, 3
  %253 = getelementptr i8, ptr %invariant.gep905, i64 %251
  %254 = getelementptr i8, ptr %253, i64 %252
  %gep906.us = getelementptr i8, ptr %254, i64 -128
  %res.i716.us = load <32 x float>, ptr %gep906.us, align 4
  %res.i717.us = shufflevector <32 x float> %res.i716.us, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i718.us = shufflevector <32 x float> %res.i716.us, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %255 = fmul <16 x float> %res.i719, %res.i717.us
  %256 = fmul <16 x float> %res.i719, %res.i718.us
  %.unbox438.us = load <16 x float>, ptr %249, align 16
  %257 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i713, <16 x float> %.unbox438.us, <16 x float> %255)
  %.unbox439.us = load <16 x float>, ptr %250, align 16
  %258 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i713, <16 x float> %.unbox439.us, <16 x float> %256)
  %res.i715.us = shufflevector <16 x float> %257, <16 x float> %258, <32 x i32> <i32 0, i32 16, i32 1, i32 17, i32 2, i32 18, i32 3, i32 19, i32 4, i32 20, i32 5, i32 21, i32 6, i32 22, i32 7, i32 23, i32 8, i32 24, i32 9, i32 25, i32 10, i32 26, i32 11, i32 27, i32 12, i32 28, i32 13, i32 29, i32 14, i32 30, i32 15, i32 31>
  store <32 x float> %res.i715.us, ptr %gep906.us, align 4
  %.not811.not.us = icmp eq i64 %value_phi426.us, 4
  %259 = add nuw nsw i64 %value_phi426.us, 1
  br i1 %.not811.not.us, label %L2001, label %pass435.us

pass435.3:                                        ; preds = %L1942
  %260 = fmul <16 x float> %res.i713, %.unbox438
  %261 = fmul <16 x float> %res.i713, %.unbox439
  %res.i715 = shufflevector <16 x float> %260, <16 x float> %261, <32 x i32> <i32 0, i32 16, i32 1, i32 17, i32 2, i32 18, i32 3, i32 19, i32 4, i32 20, i32 5, i32 21, i32 6, i32 22, i32 7, i32 23, i32 8, i32 24, i32 9, i32 25, i32 10, i32 26, i32 11, i32 27, i32 12, i32 28, i32 13, i32 29, i32 14, i32 30, i32 15, i32 31>
  %262 = shl i64 %value_phi389870, 3
  %gep908 = getelementptr i8, ptr %invariant.gep905, i64 %262
  store <32 x float> %res.i715, ptr %gep908, align 4
  %263 = fmul <16 x float> %res.i713, %.unbox438.1
  %264 = fmul <16 x float> %res.i713, %.unbox439.1
  %res.i715.1 = shufflevector <16 x float> %263, <16 x float> %264, <32 x i32> <i32 0, i32 16, i32 1, i32 17, i32 2, i32 18, i32 3, i32 19, i32 4, i32 20, i32 5, i32 21, i32 6, i32 22, i32 7, i32 23, i32 8, i32 24, i32 9, i32 25, i32 10, i32 26, i32 11, i32 27, i32 12, i32 28, i32 13, i32 29, i32 14, i32 30, i32 15, i32 31>
  %gep908.1 = getelementptr i8, ptr %gep908, i64 128
  store <32 x float> %res.i715.1, ptr %gep908.1, align 4
  %265 = fmul <16 x float> %res.i713, %.unbox438.2
  %266 = fmul <16 x float> %res.i713, %.unbox439.2
  %res.i715.2 = shufflevector <16 x float> %265, <16 x float> %266, <32 x i32> <i32 0, i32 16, i32 1, i32 17, i32 2, i32 18, i32 3, i32 19, i32 4, i32 20, i32 5, i32 21, i32 6, i32 22, i32 7, i32 23, i32 8, i32 24, i32 9, i32 25, i32 10, i32 26, i32 11, i32 27, i32 12, i32 28, i32 13, i32 29, i32 14, i32 30, i32 15, i32 31>
  %gep908.2 = getelementptr i8, ptr %gep908, i64 256
  store <32 x float> %res.i715.2, ptr %gep908.2, align 4
  %267 = fmul <16 x float> %res.i713, %.unbox438.3
  %268 = fmul <16 x float> %res.i713, %.unbox439.3
  %res.i715.3 = shufflevector <16 x float> %267, <16 x float> %268, <32 x i32> <i32 0, i32 16, i32 1, i32 17, i32 2, i32 18, i32 3, i32 19, i32 4, i32 20, i32 5, i32 21, i32 6, i32 22, i32 7, i32 23, i32 8, i32 24, i32 9, i32 25, i32 10, i32 26, i32 11, i32 27, i32 12, i32 28, i32 13, i32 29, i32 14, i32 30, i32 15, i32 31>
  %gep908.3 = getelementptr i8, ptr %gep908, i64 384
  store <32 x float> %res.i715.3, ptr %gep908.3, align 4
  br label %L2001

L2001:                                            ; preds = %pass435.3, %pass435.us
  %269 = add i64 %value_phi389870, 64
  %270 = add i64 %value_phi389870, 127
  %.not809 = icmp sgt i64 %270, %"m::Int64"
  br i1 %.not809, label %L2004.preheader, label %L1800

L2161.preheader:                                  ; preds = %L2158, %L2004.preheader
  %value_phi443.lcssa = phi i64 [ %value_phi389.lcssa, %L2004.preheader ], [ %314, %L2158 ]
  %271 = add i64 %value_phi443.lcssa, 15
  %.not815875 = icmp sgt i64 %271, %"m::Int64"
  br i1 %.not815875, label %L2264, label %L2166.lr.ph

L2166.lr.ph:                                      ; preds = %L2161.preheader
  %".n::Int64629" = call i64 @llvm.smax.i64(i64 %"n::Int64", i64 0)
  %272 = icmp slt i64 %"n::Int64", 1
  %invariant.gep919 = getelementptr i8, ptr %10, i64 -8
  %273 = insertelement <16 x float> poison, float %"\CE\B2::Float32.fr", i64 0
  %res.i748 = shufflevector <16 x float> %273, <16 x float> poison, <16 x i32> zeroinitializer
  %274 = insertelement <16 x float> poison, float %"\CE\B1::Float32", i64 0
  %res.i742 = shufflevector <16 x float> %274, <16 x float> poison, <16 x i32> zeroinitializer
  br label %L2166

L2009:                                            ; preds = %L2158, %L2009.lr.ph
  %value_phi443873 = phi i64 [ %value_phi389.lcssa, %L2009.lr.ph ], [ %314, %L2158 ]
  br i1 %202, label %L2099, label %L2035.preheader

L2035.preheader:                                  ; preds = %L2009
  %275 = add i64 %value_phi443873, 2305843009213693951
  %276 = add i64 %value_phi443873, 15
  br label %L2035

L2035:                                            ; preds = %L2035, %L2035.preheader
  %value_phi452 = phi i64 [ %299, %L2035 ], [ 1, %L2035.preheader ]
  %value_phi454 = phi <16 x float> [ %290, %L2035 ], [ zeroinitializer, %L2035.preheader ]
  %value_phi455 = phi <16 x float> [ %298, %L2035 ], [ zeroinitializer, %L2035.preheader ]
  %value_phi456 = phi <16 x float> [ %288, %L2035 ], [ zeroinitializer, %L2035.preheader ]
  %value_phi457 = phi <16 x float> [ %296, %L2035 ], [ zeroinitializer, %L2035.preheader ]
  %277 = getelementptr [2 x float], ptr %9, i64 %value_phi452
  %278 = getelementptr [2 x float], ptr %277, i64 -1
  %pointerref459.sroa.0.0.copyload = load float, ptr %278, align 1
  %pointerref459.sroa.2.0..sroa_idx = getelementptr [2 x float], ptr %277, i64 -1, i64 1
  %pointerref459.sroa.2.0.copyload = load float, ptr %pointerref459.sroa.2.0..sroa_idx, align 1
  %279 = insertelement <16 x float> poison, float %pointerref459.sroa.0.0.copyload, i64 0
  %res.i721 = shufflevector <16 x float> %279, <16 x float> poison, <16 x i32> zeroinitializer
  %280 = insertelement <16 x float> poison, float %pointerref459.sroa.2.0.copyload, i64 0
  %res.i722 = shufflevector <16 x float> %280, <16 x float> poison, <16 x i32> zeroinitializer
  %281 = add nuw i64 %value_phi452, 2305843009213693951
  %282 = mul i64 %281, %"A::Array.size.sroa.0.0.copyload"
  %283 = add i64 %275, %282
  %284 = shl i64 %283, 3
  %285 = getelementptr i8, ptr %4, i64 %284
  %res.i723 = load <32 x float>, ptr %285, align 4
  %res.i724 = shufflevector <32 x float> %res.i723, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i725 = shufflevector <32 x float> %res.i723, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %286 = fneg <16 x float> %res.i725
  %287 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i724, <16 x float> %res.i721, <16 x float> %value_phi456)
  %288 = call <16 x float> @llvm.fma.v16f32(<16 x float> %286, <16 x float> %res.i722, <16 x float> %287)
  %289 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i724, <16 x float> %res.i722, <16 x float> %value_phi454)
  %290 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i725, <16 x float> %res.i721, <16 x float> %289)
  %291 = add i64 %276, %282
  %292 = shl i64 %291, 3
  %293 = getelementptr i8, ptr %4, i64 %292
  %res.i726 = load <32 x float>, ptr %293, align 4
  %res.i727 = shufflevector <32 x float> %res.i726, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i728 = shufflevector <32 x float> %res.i726, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %294 = fneg <16 x float> %res.i728
  %295 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i727, <16 x float> %res.i721, <16 x float> %value_phi457)
  %296 = call <16 x float> @llvm.fma.v16f32(<16 x float> %294, <16 x float> %res.i722, <16 x float> %295)
  %297 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i727, <16 x float> %res.i722, <16 x float> %value_phi455)
  %298 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i728, <16 x float> %res.i721, <16 x float> %297)
  %.not813.not = icmp eq i64 %value_phi452, %".n::Int64626"
  %299 = add nuw i64 %value_phi452, 1
  br i1 %.not813.not, label %L2099, label %L2035

L2099:                                            ; preds = %L2035, %L2009
  %.unbox479.us.1 = phi <16 x float> [ zeroinitializer, %L2009 ], [ %296, %L2035 ]
  %.unbox479.us = phi <16 x float> [ zeroinitializer, %L2009 ], [ %288, %L2035 ]
  %.unbox480.us.1 = phi <16 x float> [ zeroinitializer, %L2009 ], [ %298, %L2035 ]
  %.unbox480.us = phi <16 x float> [ zeroinitializer, %L2009 ], [ %290, %L2035 ]
  %300 = shl i64 %value_phi443873, 3
  %301 = getelementptr i8, ptr %invariant.gep913, i64 %300
  %gep914.us.1 = getelementptr i8, ptr %301, i64 128
  br i1 %8, label %pass476.us.1, label %pass476.1

pass476.us.1:                                     ; preds = %L2099
  %res.i732.us = load <32 x float>, ptr %301, align 4
  %res.i733.us = shufflevector <32 x float> %res.i732.us, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i734.us = shufflevector <32 x float> %res.i732.us, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %302 = fmul <16 x float> %res.i735, %res.i733.us
  %303 = fmul <16 x float> %res.i735, %res.i734.us
  %304 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i729, <16 x float> %.unbox479.us, <16 x float> %302)
  %305 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i729, <16 x float> %.unbox480.us, <16 x float> %303)
  %res.i731.us = shufflevector <16 x float> %304, <16 x float> %305, <32 x i32> <i32 0, i32 16, i32 1, i32 17, i32 2, i32 18, i32 3, i32 19, i32 4, i32 20, i32 5, i32 21, i32 6, i32 22, i32 7, i32 23, i32 8, i32 24, i32 9, i32 25, i32 10, i32 26, i32 11, i32 27, i32 12, i32 28, i32 13, i32 29, i32 14, i32 30, i32 15, i32 31>
  store <32 x float> %res.i731.us, ptr %301, align 4
  %res.i732.us.1 = load <32 x float>, ptr %gep914.us.1, align 4
  %res.i733.us.1 = shufflevector <32 x float> %res.i732.us.1, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i734.us.1 = shufflevector <32 x float> %res.i732.us.1, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %306 = fmul <16 x float> %res.i735, %res.i733.us.1
  %307 = fmul <16 x float> %res.i735, %res.i734.us.1
  %308 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i729, <16 x float> %.unbox479.us.1, <16 x float> %306)
  %309 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i729, <16 x float> %.unbox480.us.1, <16 x float> %307)
  %res.i731.us.1 = shufflevector <16 x float> %308, <16 x float> %309, <32 x i32> <i32 0, i32 16, i32 1, i32 17, i32 2, i32 18, i32 3, i32 19, i32 4, i32 20, i32 5, i32 21, i32 6, i32 22, i32 7, i32 23, i32 8, i32 24, i32 9, i32 25, i32 10, i32 26, i32 11, i32 27, i32 12, i32 28, i32 13, i32 29, i32 14, i32 30, i32 15, i32 31>
  br label %L2158

pass476.1:                                        ; preds = %L2099
  %310 = fmul <16 x float> %res.i729, %.unbox479.us
  %311 = fmul <16 x float> %res.i729, %.unbox480.us
  %res.i731 = shufflevector <16 x float> %310, <16 x float> %311, <32 x i32> <i32 0, i32 16, i32 1, i32 17, i32 2, i32 18, i32 3, i32 19, i32 4, i32 20, i32 5, i32 21, i32 6, i32 22, i32 7, i32 23, i32 8, i32 24, i32 9, i32 25, i32 10, i32 26, i32 11, i32 27, i32 12, i32 28, i32 13, i32 29, i32 14, i32 30, i32 15, i32 31>
  store <32 x float> %res.i731, ptr %301, align 4
  %312 = fmul <16 x float> %res.i729, %.unbox479.us.1
  %313 = fmul <16 x float> %res.i729, %.unbox480.us.1
  %res.i731.1 = shufflevector <16 x float> %312, <16 x float> %313, <32 x i32> <i32 0, i32 16, i32 1, i32 17, i32 2, i32 18, i32 3, i32 19, i32 4, i32 20, i32 5, i32 21, i32 6, i32 22, i32 7, i32 23, i32 8, i32 24, i32 9, i32 25, i32 10, i32 26, i32 11, i32 27, i32 12, i32 28, i32 13, i32 29, i32 14, i32 30, i32 15, i32 31>
  br label %L2158

L2158:                                            ; preds = %pass476.1, %pass476.us.1
  %storemerge = phi <32 x float> [ %res.i731.1, %pass476.1 ], [ %res.i731.us.1, %pass476.us.1 ]
  store <32 x float> %storemerge, ptr %gep914.us.1, align 4
  %314 = add i64 %value_phi443873, 32
  %315 = add i64 %value_phi443873, 63
  %.not812 = icmp sgt i64 %315, %"m::Int64"
  br i1 %.not812, label %L2161.preheader, label %L2009

L2166:                                            ; preds = %L2243, %L2166.lr.ph
  %value_phi484876 = phi i64 [ %value_phi443.lcssa, %L2166.lr.ph ], [ %337, %L2243 ]
  br i1 %272, label %L2222, label %L2184.preheader

L2184.preheader:                                  ; preds = %L2166
  %316 = add i64 %value_phi484876, 2305843009213693951
  br label %L2184

L2184:                                            ; preds = %L2184, %L2184.preheader
  %value_phi489 = phi i64 [ %331, %L2184 ], [ 1, %L2184.preheader ]
  %value_phi491 = phi <16 x float> [ %330, %L2184 ], [ zeroinitializer, %L2184.preheader ]
  %value_phi492 = phi <16 x float> [ %328, %L2184 ], [ zeroinitializer, %L2184.preheader ]
  %317 = getelementptr [2 x float], ptr %9, i64 %value_phi489
  %318 = getelementptr [2 x float], ptr %317, i64 -1
  %pointerref494.sroa.0.0.copyload = load float, ptr %318, align 1
  %pointerref494.sroa.2.0..sroa_idx = getelementptr [2 x float], ptr %317, i64 -1, i64 1
  %pointerref494.sroa.2.0.copyload = load float, ptr %pointerref494.sroa.2.0..sroa_idx, align 1
  %319 = insertelement <16 x float> poison, float %pointerref494.sroa.0.0.copyload, i64 0
  %res.i737 = shufflevector <16 x float> %319, <16 x float> poison, <16 x i32> zeroinitializer
  %320 = insertelement <16 x float> poison, float %pointerref494.sroa.2.0.copyload, i64 0
  %res.i738 = shufflevector <16 x float> %320, <16 x float> poison, <16 x i32> zeroinitializer
  %321 = add nuw i64 %value_phi489, 2305843009213693951
  %322 = mul i64 %321, %"A::Array.size.sroa.0.0.copyload"
  %323 = add i64 %316, %322
  %324 = shl i64 %323, 3
  %325 = getelementptr i8, ptr %4, i64 %324
  %res.i739 = load <32 x float>, ptr %325, align 4
  %res.i740 = shufflevector <32 x float> %res.i739, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i741 = shufflevector <32 x float> %res.i739, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %326 = fneg <16 x float> %res.i741
  %327 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i740, <16 x float> %res.i737, <16 x float> %value_phi492)
  %328 = call <16 x float> @llvm.fma.v16f32(<16 x float> %326, <16 x float> %res.i738, <16 x float> %327)
  %329 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i740, <16 x float> %res.i738, <16 x float> %value_phi491)
  %330 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i741, <16 x float> %res.i737, <16 x float> %329)
  %.not816.not = icmp eq i64 %value_phi489, %".n::Int64629"
  %331 = add nuw i64 %value_phi489, 1
  br i1 %.not816.not, label %L2222, label %L2184

L2222:                                            ; preds = %L2184, %L2166
  %value_phi498 = phi <16 x float> [ zeroinitializer, %L2166 ], [ %330, %L2184 ]
  %value_phi499 = phi <16 x float> [ zeroinitializer, %L2166 ], [ %328, %L2184 ]
  %332 = shl i64 %value_phi484876, 3
  br i1 %8, label %L2229, label %L2243

L2229:                                            ; preds = %L2222
  %gep920 = getelementptr i8, ptr %invariant.gep919, i64 %332
  %res.i745 = load <32 x float>, ptr %gep920, align 4
  %res.i746 = shufflevector <32 x float> %res.i745, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i747 = shufflevector <32 x float> %res.i745, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %333 = fmul <16 x float> %res.i748, %res.i746
  %334 = fmul <16 x float> %res.i748, %res.i747
  br label %L2243

L2243:                                            ; preds = %L2229, %L2222
  %value_phi500 = phi <16 x float> [ %333, %L2229 ], [ <float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00>, %L2222 ]
  %value_phi501 = phi <16 x float> [ %334, %L2229 ], [ <float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00>, %L2222 ]
  %335 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i742, <16 x float> %value_phi499, <16 x float> %value_phi500)
  %336 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i742, <16 x float> %value_phi498, <16 x float> %value_phi501)
  %res.i744 = shufflevector <16 x float> %335, <16 x float> %336, <32 x i32> <i32 0, i32 16, i32 1, i32 17, i32 2, i32 18, i32 3, i32 19, i32 4, i32 20, i32 5, i32 21, i32 6, i32 22, i32 7, i32 23, i32 8, i32 24, i32 9, i32 25, i32 10, i32 26, i32 11, i32 27, i32 12, i32 28, i32 13, i32 29, i32 14, i32 30, i32 15, i32 31>
  %gep922 = getelementptr i8, ptr %invariant.gep919, i64 %332
  store <32 x float> %res.i744, ptr %gep922, align 4
  %337 = add i64 %value_phi484876, 16
  %338 = add i64 %value_phi484876, 31
  %.not815 = icmp sgt i64 %338, %"m::Int64"
  br i1 %.not815, label %L2264, label %L2166

L2264:                                            ; preds = %L2243, %L2161.preheader
  %value_phi484.lcssa = phi i64 [ %value_phi443.lcssa, %L2161.preheader ], [ %337, %L2243 ]
  %339 = add i64 %value_phi484.lcssa, 7
  %.not817 = icmp sgt i64 %339, %"m::Int64"
  br i1 %.not817, label %L2363, label %L2268

L2268:                                            ; preds = %L2264
  %".n::Int64630" = call i64 @llvm.smax.i64(i64 %"n::Int64", i64 0)
  %340 = icmp slt i64 %"n::Int64", 1
  br i1 %340, label %L2324, label %L2286.preheader

L2286.preheader:                                  ; preds = %L2268
  %341 = add i64 %value_phi484.lcssa, 2305843009213693951
  br label %L2286

L2286:                                            ; preds = %L2286, %L2286.preheader
  %value_phi506 = phi i64 [ %356, %L2286 ], [ 1, %L2286.preheader ]
  %value_phi508 = phi <8 x float> [ %355, %L2286 ], [ zeroinitializer, %L2286.preheader ]
  %value_phi509 = phi <8 x float> [ %353, %L2286 ], [ zeroinitializer, %L2286.preheader ]
  %342 = getelementptr [2 x float], ptr %9, i64 %value_phi506
  %343 = getelementptr [2 x float], ptr %342, i64 -1
  %pointerref511.sroa.0.0.copyload = load float, ptr %343, align 1
  %pointerref511.sroa.2.0..sroa_idx = getelementptr [2 x float], ptr %342, i64 -1, i64 1
  %pointerref511.sroa.2.0.copyload = load float, ptr %pointerref511.sroa.2.0..sroa_idx, align 1
  %344 = insertelement <8 x float> poison, float %pointerref511.sroa.0.0.copyload, i64 0
  %res.i750 = shufflevector <8 x float> %344, <8 x float> poison, <8 x i32> zeroinitializer
  %345 = insertelement <8 x float> poison, float %pointerref511.sroa.2.0.copyload, i64 0
  %res.i751 = shufflevector <8 x float> %345, <8 x float> poison, <8 x i32> zeroinitializer
  %346 = add nuw i64 %value_phi506, 2305843009213693951
  %347 = mul i64 %346, %"A::Array.size.sroa.0.0.copyload"
  %348 = add i64 %341, %347
  %349 = shl i64 %348, 3
  %350 = getelementptr i8, ptr %4, i64 %349
  %res.i752 = load <16 x float>, ptr %350, align 4
  %res.i753 = shufflevector <16 x float> %res.i752, <16 x float> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i754 = shufflevector <16 x float> %res.i752, <16 x float> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %351 = fneg <8 x float> %res.i754
  %352 = call <8 x float> @llvm.fma.v8f32(<8 x float> %res.i753, <8 x float> %res.i750, <8 x float> %value_phi509)
  %353 = call <8 x float> @llvm.fma.v8f32(<8 x float> %351, <8 x float> %res.i751, <8 x float> %352)
  %354 = call <8 x float> @llvm.fma.v8f32(<8 x float> %res.i753, <8 x float> %res.i751, <8 x float> %value_phi508)
  %355 = call <8 x float> @llvm.fma.v8f32(<8 x float> %res.i754, <8 x float> %res.i750, <8 x float> %354)
  %.not818.not = icmp eq i64 %value_phi506, %".n::Int64630"
  %356 = add nuw i64 %value_phi506, 1
  br i1 %.not818.not, label %L2324, label %L2286

L2324:                                            ; preds = %L2286, %L2268
  %value_phi515 = phi <8 x float> [ zeroinitializer, %L2268 ], [ %355, %L2286 ]
  %value_phi516 = phi <8 x float> [ zeroinitializer, %L2268 ], [ %353, %L2286 ]
  %357 = shl i64 %value_phi484.lcssa, 3
  br i1 %8, label %L2331, label %L2345

L2331:                                            ; preds = %L2324
  %358 = getelementptr i8, ptr %10, i64 %357
  %359 = getelementptr i8, ptr %358, i64 -8
  %res.i791 = load <16 x float>, ptr %359, align 4
  %res.i792 = shufflevector <16 x float> %res.i791, <16 x float> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i793 = shufflevector <16 x float> %res.i791, <16 x float> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %360 = insertelement <8 x float> poison, float %"\CE\B2::Float32.fr", i64 0
  %res.i794 = shufflevector <8 x float> %360, <8 x float> poison, <8 x i32> zeroinitializer
  %361 = fmul <8 x float> %res.i794, %res.i792
  %362 = fmul <8 x float> %res.i794, %res.i793
  br label %L2345

L2345:                                            ; preds = %L2331, %L2324
  %value_phi517 = phi <8 x float> [ %361, %L2331 ], [ <float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00>, %L2324 ]
  %value_phi518 = phi <8 x float> [ %362, %L2331 ], [ <float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00>, %L2324 ]
  %363 = insertelement <8 x float> poison, float %"\CE\B1::Float32", i64 0
  %res.i755 = shufflevector <8 x float> %363, <8 x float> poison, <8 x i32> zeroinitializer
  %364 = call <8 x float> @llvm.fma.v8f32(<8 x float> %res.i755, <8 x float> %value_phi516, <8 x float> %value_phi517)
  %365 = call <8 x float> @llvm.fma.v8f32(<8 x float> %res.i755, <8 x float> %value_phi515, <8 x float> %value_phi518)
  %res.i757 = shufflevector <8 x float> %364, <8 x float> %365, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  %366 = getelementptr i8, ptr %10, i64 %357
  %367 = getelementptr i8, ptr %366, i64 -8
  store <16 x float> %res.i757, ptr %367, align 4
  %368 = add i64 %value_phi484.lcssa, 8
  br label %L2363

L2363:                                            ; preds = %L2345, %L2264
  %value_phi519 = phi i64 [ %368, %L2345 ], [ %value_phi484.lcssa, %L2264 ]
  %369 = add i64 %value_phi519, 3
  %.not819 = icmp sgt i64 %369, %"m::Int64"
  br i1 %.not819, label %L2463, label %L2368

L2368:                                            ; preds = %L2363
  %".n::Int64631" = call i64 @llvm.smax.i64(i64 %"n::Int64", i64 0)
  %370 = icmp slt i64 %"n::Int64", 1
  br i1 %370, label %L2424, label %L2386.preheader

L2386.preheader:                                  ; preds = %L2368
  %371 = add i64 %value_phi519, 2305843009213693951
  br label %L2386

L2386:                                            ; preds = %L2386, %L2386.preheader
  %value_phi524 = phi i64 [ %386, %L2386 ], [ 1, %L2386.preheader ]
  %value_phi526 = phi <4 x float> [ %385, %L2386 ], [ zeroinitializer, %L2386.preheader ]
  %value_phi527 = phi <4 x float> [ %383, %L2386 ], [ zeroinitializer, %L2386.preheader ]
  %372 = getelementptr [2 x float], ptr %9, i64 %value_phi524
  %373 = getelementptr [2 x float], ptr %372, i64 -1
  %pointerref529.sroa.0.0.copyload = load float, ptr %373, align 1
  %pointerref529.sroa.2.0..sroa_idx = getelementptr [2 x float], ptr %372, i64 -1, i64 1
  %pointerref529.sroa.2.0.copyload = load float, ptr %pointerref529.sroa.2.0..sroa_idx, align 1
  %374 = insertelement <4 x float> poison, float %pointerref529.sroa.0.0.copyload, i64 0
  %res.i758 = shufflevector <4 x float> %374, <4 x float> poison, <4 x i32> zeroinitializer
  %375 = insertelement <4 x float> poison, float %pointerref529.sroa.2.0.copyload, i64 0
  %res.i759 = shufflevector <4 x float> %375, <4 x float> poison, <4 x i32> zeroinitializer
  %376 = add nuw i64 %value_phi524, 2305843009213693951
  %377 = mul i64 %376, %"A::Array.size.sroa.0.0.copyload"
  %378 = add i64 %371, %377
  %379 = shl i64 %378, 3
  %380 = getelementptr i8, ptr %4, i64 %379
  %res.i760 = load <8 x float>, ptr %380, align 4
  %res.i761 = shufflevector <8 x float> %res.i760, <8 x float> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i762 = shufflevector <8 x float> %res.i760, <8 x float> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %381 = fneg <4 x float> %res.i762
  %382 = call <4 x float> @llvm.fma.v4f32(<4 x float> %res.i761, <4 x float> %res.i758, <4 x float> %value_phi527)
  %383 = call <4 x float> @llvm.fma.v4f32(<4 x float> %381, <4 x float> %res.i759, <4 x float> %382)
  %384 = call <4 x float> @llvm.fma.v4f32(<4 x float> %res.i761, <4 x float> %res.i759, <4 x float> %value_phi526)
  %385 = call <4 x float> @llvm.fma.v4f32(<4 x float> %res.i762, <4 x float> %res.i758, <4 x float> %384)
  %.not820.not = icmp eq i64 %value_phi524, %".n::Int64631"
  %386 = add nuw i64 %value_phi524, 1
  br i1 %.not820.not, label %L2424, label %L2386

L2424:                                            ; preds = %L2386, %L2368
  %value_phi533 = phi <4 x float> [ zeroinitializer, %L2368 ], [ %385, %L2386 ]
  %value_phi534 = phi <4 x float> [ zeroinitializer, %L2368 ], [ %383, %L2386 ]
  %387 = shl i64 %value_phi519, 3
  br i1 %8, label %L2431, label %L2445

L2431:                                            ; preds = %L2424
  %388 = getelementptr i8, ptr %10, i64 %387
  %389 = getelementptr i8, ptr %388, i64 -8
  %res.i786 = load <8 x float>, ptr %389, align 4
  %res.i787 = shufflevector <8 x float> %res.i786, <8 x float> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i788 = shufflevector <8 x float> %res.i786, <8 x float> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %390 = insertelement <4 x float> poison, float %"\CE\B2::Float32.fr", i64 0
  %res.i789 = shufflevector <4 x float> %390, <4 x float> poison, <4 x i32> zeroinitializer
  %391 = fmul <4 x float> %res.i789, %res.i787
  %392 = fmul <4 x float> %res.i789, %res.i788
  br label %L2445

L2445:                                            ; preds = %L2431, %L2424
  %value_phi535 = phi <4 x float> [ %391, %L2431 ], [ <float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00>, %L2424 ]
  %value_phi536 = phi <4 x float> [ %392, %L2431 ], [ <float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00>, %L2424 ]
  %393 = insertelement <4 x float> poison, float %"\CE\B1::Float32", i64 0
  %res.i763 = shufflevector <4 x float> %393, <4 x float> poison, <4 x i32> zeroinitializer
  %394 = call <4 x float> @llvm.fma.v4f32(<4 x float> %res.i763, <4 x float> %value_phi534, <4 x float> %value_phi535)
  %395 = call <4 x float> @llvm.fma.v4f32(<4 x float> %res.i763, <4 x float> %value_phi533, <4 x float> %value_phi536)
  %res.i765 = shufflevector <4 x float> %394, <4 x float> %395, <8 x i32> <i32 0, i32 4, i32 1, i32 5, i32 2, i32 6, i32 3, i32 7>
  %396 = getelementptr i8, ptr %10, i64 %387
  %397 = getelementptr i8, ptr %396, i64 -8
  store <8 x float> %res.i765, ptr %397, align 4
  %398 = add i64 %value_phi519, 4
  br label %L2463

L2463:                                            ; preds = %L2445, %L2363
  %value_phi537 = phi i64 [ %398, %L2445 ], [ %value_phi519, %L2363 ]
  %399 = add i64 %value_phi537, 1
  %.not821 = icmp sgt i64 %399, %"m::Int64"
  br i1 %.not821, label %L2563, label %L2468

L2468:                                            ; preds = %L2463
  %".n::Int64632" = call i64 @llvm.smax.i64(i64 %"n::Int64", i64 0)
  %400 = icmp slt i64 %"n::Int64", 1
  br i1 %400, label %L2524, label %L2486.preheader

L2486.preheader:                                  ; preds = %L2468
  %401 = add i64 %value_phi537, 2305843009213693951
  br label %L2486

L2486:                                            ; preds = %L2486, %L2486.preheader
  %value_phi542 = phi i64 [ %416, %L2486 ], [ 1, %L2486.preheader ]
  %value_phi544 = phi <2 x float> [ %415, %L2486 ], [ zeroinitializer, %L2486.preheader ]
  %value_phi545 = phi <2 x float> [ %413, %L2486 ], [ zeroinitializer, %L2486.preheader ]
  %402 = getelementptr [2 x float], ptr %9, i64 %value_phi542
  %403 = getelementptr [2 x float], ptr %402, i64 -1
  %pointerref547.sroa.0.0.copyload = load float, ptr %403, align 1
  %pointerref547.sroa.2.0..sroa_idx = getelementptr [2 x float], ptr %402, i64 -1, i64 1
  %pointerref547.sroa.2.0.copyload = load float, ptr %pointerref547.sroa.2.0..sroa_idx, align 1
  %404 = insertelement <2 x float> poison, float %pointerref547.sroa.0.0.copyload, i64 0
  %res.i766 = shufflevector <2 x float> %404, <2 x float> poison, <2 x i32> zeroinitializer
  %405 = insertelement <2 x float> poison, float %pointerref547.sroa.2.0.copyload, i64 0
  %res.i767 = shufflevector <2 x float> %405, <2 x float> poison, <2 x i32> zeroinitializer
  %406 = add nuw i64 %value_phi542, 2305843009213693951
  %407 = mul i64 %406, %"A::Array.size.sroa.0.0.copyload"
  %408 = add i64 %401, %407
  %409 = shl i64 %408, 3
  %410 = getelementptr i8, ptr %4, i64 %409
  %res.i768 = load <4 x float>, ptr %410, align 4
  %res.i769 = shufflevector <4 x float> %res.i768, <4 x float> poison, <2 x i32> <i32 0, i32 2>
  %res.i770 = shufflevector <4 x float> %res.i768, <4 x float> poison, <2 x i32> <i32 1, i32 3>
  %411 = fneg <2 x float> %res.i770
  %412 = call <2 x float> @llvm.fma.v2f32(<2 x float> %res.i769, <2 x float> %res.i766, <2 x float> %value_phi545)
  %413 = call <2 x float> @llvm.fma.v2f32(<2 x float> %411, <2 x float> %res.i767, <2 x float> %412)
  %414 = call <2 x float> @llvm.fma.v2f32(<2 x float> %res.i769, <2 x float> %res.i767, <2 x float> %value_phi544)
  %415 = call <2 x float> @llvm.fma.v2f32(<2 x float> %res.i770, <2 x float> %res.i766, <2 x float> %414)
  %.not822.not = icmp eq i64 %value_phi542, %".n::Int64632"
  %416 = add nuw i64 %value_phi542, 1
  br i1 %.not822.not, label %L2524, label %L2486

L2524:                                            ; preds = %L2486, %L2468
  %value_phi551 = phi <2 x float> [ zeroinitializer, %L2468 ], [ %415, %L2486 ]
  %value_phi552 = phi <2 x float> [ zeroinitializer, %L2468 ], [ %413, %L2486 ]
  %417 = shl i64 %value_phi537, 3
  br i1 %8, label %L2531, label %L2545

L2531:                                            ; preds = %L2524
  %418 = getelementptr i8, ptr %10, i64 %417
  %419 = getelementptr i8, ptr %418, i64 -8
  %res.i781 = load <4 x float>, ptr %419, align 4
  %res.i782 = shufflevector <4 x float> %res.i781, <4 x float> poison, <2 x i32> <i32 0, i32 2>
  %res.i783 = shufflevector <4 x float> %res.i781, <4 x float> poison, <2 x i32> <i32 1, i32 3>
  %420 = insertelement <2 x float> poison, float %"\CE\B2::Float32.fr", i64 0
  %res.i784 = shufflevector <2 x float> %420, <2 x float> poison, <2 x i32> zeroinitializer
  %421 = fmul <2 x float> %res.i784, %res.i782
  %422 = fmul <2 x float> %res.i784, %res.i783
  br label %L2545

L2545:                                            ; preds = %L2531, %L2524
  %value_phi553 = phi <2 x float> [ %421, %L2531 ], [ <float -0.000000e+00, float -0.000000e+00>, %L2524 ]
  %value_phi554 = phi <2 x float> [ %422, %L2531 ], [ <float -0.000000e+00, float -0.000000e+00>, %L2524 ]
  %423 = insertelement <2 x float> poison, float %"\CE\B1::Float32", i64 0
  %res.i771 = shufflevector <2 x float> %423, <2 x float> poison, <2 x i32> zeroinitializer
  %424 = call <2 x float> @llvm.fma.v2f32(<2 x float> %res.i771, <2 x float> %value_phi552, <2 x float> %value_phi553)
  %425 = call <2 x float> @llvm.fma.v2f32(<2 x float> %res.i771, <2 x float> %value_phi551, <2 x float> %value_phi554)
  %res.i773 = shufflevector <2 x float> %424, <2 x float> %425, <4 x i32> <i32 0, i32 2, i32 1, i32 3>
  %426 = getelementptr i8, ptr %10, i64 %417
  %427 = getelementptr i8, ptr %426, i64 -8
  store <4 x float> %res.i773, ptr %427, align 4
  %428 = add i64 %value_phi537, 2
  br label %L2563

L2563:                                            ; preds = %L2545, %L2463
  %value_phi555 = phi i64 [ %428, %L2545 ], [ %value_phi537, %L2463 ]
  %.not823 = icmp sgt i64 %value_phi555, %"m::Int64"
  br i1 %.not823, label %L2670, label %L2568

L2568:                                            ; preds = %L2563
  %".n::Int64633" = call i64 @llvm.smax.i64(i64 %"n::Int64", i64 0)
  %429 = icmp slt i64 %"n::Int64", 1
  br i1 %429, label %L2624, label %L2586.preheader

L2586.preheader:                                  ; preds = %L2568
  %430 = add i64 %value_phi555, 2305843009213693951
  br label %L2586

L2586:                                            ; preds = %L2586, %L2586.preheader
  %value_phi560 = phi i64 [ %445, %L2586 ], [ 1, %L2586.preheader ]
  %value_phi562 = phi <1 x float> [ %444, %L2586 ], [ zeroinitializer, %L2586.preheader ]
  %value_phi563 = phi <1 x float> [ %442, %L2586 ], [ zeroinitializer, %L2586.preheader ]
  %431 = getelementptr [2 x float], ptr %9, i64 %value_phi560
  %432 = getelementptr [2 x float], ptr %431, i64 -1
  %pointerref565.sroa.0.0.copyload = load float, ptr %432, align 1
  %pointerref565.sroa.2.0..sroa_idx = getelementptr [2 x float], ptr %431, i64 -1, i64 1
  %pointerref565.sroa.2.0.copyload = load float, ptr %pointerref565.sroa.2.0..sroa_idx, align 1
  %433 = insertelement <1 x float> poison, float %pointerref565.sroa.0.0.copyload, i64 0
  %434 = insertelement <1 x float> poison, float %pointerref565.sroa.2.0.copyload, i64 0
  %435 = add nuw i64 %value_phi560, 2305843009213693951
  %436 = mul i64 %435, %"A::Array.size.sroa.0.0.copyload"
  %437 = add i64 %430, %436
  %438 = shl i64 %437, 3
  %439 = getelementptr i8, ptr %4, i64 %438
  %res.i774 = load <2 x float>, ptr %439, align 4
  %res.i775 = shufflevector <2 x float> %res.i774, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i776 = shufflevector <2 x float> %res.i774, <2 x float> poison, <1 x i32> <i32 1>
  %440 = fneg <1 x float> %res.i776
  %441 = call <1 x float> @llvm.fma.v1f32(<1 x float> %res.i775, <1 x float> %433, <1 x float> %value_phi563)
  %442 = call <1 x float> @llvm.fma.v1f32(<1 x float> %440, <1 x float> %434, <1 x float> %441)
  %443 = call <1 x float> @llvm.fma.v1f32(<1 x float> %res.i775, <1 x float> %434, <1 x float> %value_phi562)
  %444 = call <1 x float> @llvm.fma.v1f32(<1 x float> %res.i776, <1 x float> %433, <1 x float> %443)
  %.not824.not = icmp eq i64 %value_phi560, %".n::Int64633"
  %445 = add nuw i64 %value_phi560, 1
  br i1 %.not824.not, label %L2624, label %L2586

L2624:                                            ; preds = %L2586, %L2568
  %value_phi569 = phi <1 x float> [ zeroinitializer, %L2568 ], [ %444, %L2586 ]
  %value_phi570 = phi <1 x float> [ zeroinitializer, %L2568 ], [ %442, %L2586 ]
  %446 = shl i64 %value_phi555, 3
  br i1 %8, label %L2631, label %L2645

L2631:                                            ; preds = %L2624
  %447 = getelementptr i8, ptr %10, i64 %446
  %448 = getelementptr i8, ptr %447, i64 -8
  %res.i778 = load <2 x float>, ptr %448, align 4
  %res.i779 = shufflevector <2 x float> %res.i778, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i780 = shufflevector <2 x float> %res.i778, <2 x float> poison, <1 x i32> <i32 1>
  %449 = insertelement <1 x float> poison, float %"\CE\B2::Float32.fr", i64 0
  %450 = fmul <1 x float> %449, %res.i779
  %451 = fmul <1 x float> %449, %res.i780
  br label %L2645

L2645:                                            ; preds = %L2631, %L2624
  %value_phi571 = phi <1 x float> [ %450, %L2631 ], [ <float -0.000000e+00>, %L2624 ]
  %value_phi572 = phi <1 x float> [ %451, %L2631 ], [ <float -0.000000e+00>, %L2624 ]
  %452 = insertelement <1 x float> poison, float %"\CE\B1::Float32", i64 0
  %453 = call <1 x float> @llvm.fma.v1f32(<1 x float> %452, <1 x float> %value_phi570, <1 x float> %value_phi571)
  %454 = call <1 x float> @llvm.fma.v1f32(<1 x float> %452, <1 x float> %value_phi569, <1 x float> %value_phi572)
  %res.i777 = shufflevector <1 x float> %453, <1 x float> %454, <2 x i32> <i32 0, i32 1>
  %455 = getelementptr i8, ptr %10, i64 %446
  %456 = getelementptr i8, ptr %455, i64 -8
  store <2 x float> %res.i777, ptr %456, align 4
  br label %L2670

L2670:                                            ; preds = %L2645, %L2563, %L1769, %L1517
  ret void

pass40:                                           ; preds = %pass40, %L209
  %value_phi33 = phi i64 [ 1, %L209 ], [ %470, %pass40 ]
  %value_phi35 = phi <16 x float> [ %res.i654, %L209 ], [ %467, %pass40 ]
  %value_phi36 = phi <16 x float> [ %res.i655, %L209 ], [ %469, %pass40 ]
  %457 = add nsw i64 %value_phi33, -1
  %458 = add i64 %58, %value_phi33
  %459 = mul i64 %458, %"A::Array.size.sroa.0.0.copyload"
  %460 = add i64 %60, %459
  %461 = shl i64 %460, 3
  %462 = getelementptr i8, ptr %4, i64 %461
  %res.i656 = load <32 x float>, ptr %462, align 4
  %res.i658 = shufflevector <32 x float> %res.i656, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %res.i657 = shufflevector <32 x float> %res.i656, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %463 = getelementptr inbounds [1 x <16 x float>], ptr %"new::Tuple", i64 %457
  %464 = getelementptr inbounds [1 x <16 x float>], ptr %"new::Tuple31", i64 %457
  %465 = fneg <16 x float> %res.i658
  %.unbox = load <16 x float>, ptr %463, align 16
  %466 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i657, <16 x float> %.unbox, <16 x float> %value_phi35)
  %.unbox41 = load <16 x float>, ptr %464, align 16
  %467 = call <16 x float> @llvm.fma.v16f32(<16 x float> %465, <16 x float> %.unbox41, <16 x float> %466)
  %468 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i657, <16 x float> %.unbox41, <16 x float> %value_phi36)
  %469 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i658, <16 x float> %.unbox, <16 x float> %468)
  %.not800.not = icmp eq i64 %value_phi33, 4
  %470 = add nuw nsw i64 %value_phi33, 1
  br i1 %.not800.not, label %L262, label %pass40
}
