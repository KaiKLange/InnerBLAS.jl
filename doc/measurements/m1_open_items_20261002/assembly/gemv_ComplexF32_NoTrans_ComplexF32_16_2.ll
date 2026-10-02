; Function Signature: gemv_kernel!(InnerBLAS.Vectorized{16, 2}, InnerBLAS.UnitStride, InnerBLAS.NoTrans, Base.Complex{Float32}, Array{Base.Complex{Float32}, 2}, Array{Base.Complex{Float32}, 1}, Base.Complex{Float32}, Array{Base.Complex{Float32}, 1}, Int64, Int64, Nothing)
; Function Attrs: noinline
define void @"julia_gemv_kernel!_10425"(ptr nocapture noundef nonnull readonly align 4 dereferenceable(8) %"\CE\B1::Complex", ptr noundef nonnull align 8 dereferenceable(32) %"A::Array", ptr noundef nonnull align 8 dereferenceable(24) %"x::Array", ptr nocapture noundef nonnull readonly align 4 dereferenceable(8) %"\CE\B2::Complex", ptr noundef nonnull align 8 dereferenceable(24) %"y::Array", i64 signext %"m::Int64", i64 signext %"n::Int64") #0 {
top:
  %0 = alloca [16 x i64], align 16
  %1 = alloca [16 x i64], align 16
  %2 = icmp sgt i64 %"m::Int64", 4611686018427387903
  br i1 %2, label %L4, label %L6

L4:                                               ; preds = %top
  call void @j_throw_vectorized_length_10655(ptr nonnull @"jl_sym#gemv!#10656.jit", i64 signext %"m::Int64") #4
  unreachable

L6:                                               ; preds = %top
  %3 = icmp sgt i64 %"n::Int64", 4611686018427387903
  br i1 %3, label %L9, label %L11

L9:                                               ; preds = %L6
  call void @j_throw_vectorized_length_10655(ptr nonnull @"jl_sym#gemv!#10656.jit", i64 signext %"n::Int64") #4
  unreachable

L11:                                              ; preds = %L6
  %4 = load ptr, ptr %"A::Array", align 8
  %"A::Array.size_ptr" = getelementptr inbounds i8, ptr %"A::Array", i64 16
  %"A::Array.size.sroa.0.0.copyload" = load i64, ptr %"A::Array.size_ptr", align 8
  %5 = shl i64 %"m::Int64", 3
  %6 = mul i64 %5, %"n::Int64"
  %7 = icmp slt i64 %6, 1048576
  br i1 %7, label %L2026, label %L23

L23:                                              ; preds = %L11
  %"\CE\B2::Complex.unbox" = load float, ptr %"\CE\B2::Complex", align 4
  %8 = fcmp une float %"\CE\B2::Complex.unbox", 0.000000e+00
  %"\CE\B2::Complex.im_ptr" = getelementptr inbounds i8, ptr %"\CE\B2::Complex", i64 4
  %"\CE\B2::Complex.im_ptr.unbox" = load float, ptr %"\CE\B2::Complex.im_ptr", align 4
  %9 = fcmp une float %"\CE\B2::Complex.im_ptr.unbox", 0.000000e+00
  %.not797 = or i1 %8, %9
  br i1 %.not797, label %L2026, label %L29

L29:                                              ; preds = %L23
  %10 = load ptr, ptr %"x::Array", align 8
  %11 = load ptr, ptr %"y::Array", align 8
  %.not858 = icmp slt i64 %"m::Int64", 32
  br i1 %.not858, label %L72.preheader, label %L44.preheader

L44.preheader:                                    ; preds = %L44.preheader, %L29
  %indvar = phi i64 [ %indvar.next, %L44.preheader ], [ 0, %L29 ]
  %value_phi859 = phi i64 [ %13, %L44.preheader ], [ 1, %L29 ]
  %12 = shl i64 %indvar, 8
  %scevgep = getelementptr i8, ptr %11, i64 %12
  call void @llvm.memset.p0.i64(ptr noundef nonnull align 4 dereferenceable(256) %scevgep, i8 0, i64 256, i1 false)
  %13 = add i64 %value_phi859, 32
  %14 = add i64 %value_phi859, 63
  %.not = icmp sgt i64 %14, %"m::Int64"
  %indvar.next = add i64 %indvar, 1
  br i1 %.not, label %L72.preheader, label %L44.preheader

L72.preheader:                                    ; preds = %L44.preheader, %L29
  %value_phi.lcssa = phi i64 [ 1, %L29 ], [ %13, %L44.preheader ]
  %15 = add i64 %value_phi.lcssa, 15
  %.not799860 = icmp sgt i64 %15, %"m::Int64"
  br i1 %.not799860, label %L90, label %L77.lr.ph

L77.lr.ph:                                        ; preds = %L72.preheader
  %invariant.gep = getelementptr i8, ptr %11, i64 -8
  br label %L77

L77:                                              ; preds = %L77, %L77.lr.ph
  %value_phi6861 = phi i64 [ %value_phi.lcssa, %L77.lr.ph ], [ %17, %L77 ]
  %16 = shl i64 %value_phi6861, 3
  %gep893 = getelementptr i8, ptr %invariant.gep, i64 %16
  store <32 x float> zeroinitializer, ptr %gep893, align 4
  %17 = add i64 %value_phi6861, 16
  %18 = add i64 %value_phi6861, 31
  %.not799 = icmp sgt i64 %18, %"m::Int64"
  br i1 %.not799, label %L90, label %L77

L90:                                              ; preds = %L77, %L72.preheader
  %value_phi6.lcssa = phi i64 [ %value_phi.lcssa, %L72.preheader ], [ %17, %L77 ]
  %19 = add nsw i64 %"m::Int64", 1
  %20 = sub i64 %19, %value_phi6.lcssa
  %21 = icmp slt i64 %20, 8
  br i1 %21, label %L106, label %L94

L94:                                              ; preds = %L90
  %22 = shl i64 %value_phi6.lcssa, 3
  %23 = getelementptr i8, ptr %11, i64 %22
  %24 = getelementptr i8, ptr %23, i64 -8
  store <16 x float> zeroinitializer, ptr %24, align 4
  %25 = add i64 %value_phi6.lcssa, 8
  %26 = sub i64 %"m::Int64", %value_phi6.lcssa
  %.pre927 = add i64 %26, -7
  br label %L106

L106:                                             ; preds = %L94, %L90
  %.pre-phi = phi i64 [ %20, %L90 ], [ %.pre927, %L94 ]
  %value_phi7 = phi i64 [ %value_phi6.lcssa, %L90 ], [ %25, %L94 ]
  %27 = icmp slt i64 %.pre-phi, 4
  br i1 %27, label %L123, label %L111

L111:                                             ; preds = %L106
  %28 = shl i64 %value_phi7, 3
  %29 = getelementptr i8, ptr %11, i64 %28
  %30 = getelementptr i8, ptr %29, i64 -8
  store <8 x float> zeroinitializer, ptr %30, align 4
  %31 = add i64 %value_phi7, 4
  %32 = sub i64 %"m::Int64", %value_phi7
  %.pre929 = add i64 %32, -3
  br label %L123

L123:                                             ; preds = %L111, %L106
  %.pre-phi930 = phi i64 [ %.pre-phi, %L106 ], [ %.pre929, %L111 ]
  %value_phi8 = phi i64 [ %value_phi7, %L106 ], [ %31, %L111 ]
  %33 = icmp slt i64 %.pre-phi930, 2
  br i1 %33, label %L140, label %L128

L128:                                             ; preds = %L123
  %34 = shl i64 %value_phi8, 3
  %35 = getelementptr i8, ptr %11, i64 %34
  %36 = getelementptr i8, ptr %35, i64 -8
  store <4 x float> zeroinitializer, ptr %36, align 4
  %37 = add i64 %value_phi8, 2
  br label %L140

L140:                                             ; preds = %L128, %L123
  %value_phi9 = phi i64 [ %37, %L128 ], [ %value_phi8, %L123 ]
  %38 = sub i64 %"m::Int64", %value_phi9
  %39 = icmp ugt i64 %38, 9223372036854775806
  br i1 %39, label %L152, label %L145

L145:                                             ; preds = %L140
  %pointerset_idx = shl i64 %value_phi9, 3
  %40 = getelementptr i8, ptr %11, i64 %pointerset_idx
  %pointerset_ptr = getelementptr i8, ptr %40, i64 -8
  store i64 0, ptr %pointerset_ptr, align 1
  br label %L152

L152:                                             ; preds = %L145, %L140
  %.not800868 = icmp slt i64 %"n::Int64", 2
  br i1 %.not800868, label %L769.preheader, label %L158.lr.ph

L158.lr.ph:                                       ; preds = %L152
  %.not801863 = icmp slt i64 %"m::Int64", 16
  %invariant.gep894 = getelementptr i8, ptr %11, i64 -8
  br label %L158

L769.preheader:                                   ; preds = %L767, %L152
  %value_phi10.lcssa = phi i64 [ 1, %L152 ], [ %71, %L767 ]
  %.not805876 = icmp sgt i64 %value_phi10.lcssa, %"n::Int64"
  br i1 %.not805876, label %L1330.preheader, label %L772.lr.ph

L772.lr.ph:                                       ; preds = %L769.preheader
  %.not806871 = icmp slt i64 %"m::Int64", 16
  %invariant.gep903 = getelementptr i8, ptr %11, i64 -8
  br label %L772

L158:                                             ; preds = %L767, %L158.lr.ph
  %value_phi10869 = phi i64 [ 1, %L158.lr.ph ], [ %71, %L767 ]
  %41 = getelementptr [2 x float], ptr %10, i64 %value_phi10869
  %42 = getelementptr [2 x float], ptr %41, i64 -1
  %pointerref.sroa.0.0.copyload = load float, ptr %42, align 1
  %43 = insertelement <16 x float> poison, float %pointerref.sroa.0.0.copyload, i64 0
  %res.i = shufflevector <16 x float> %43, <16 x float> poison, <16 x i32> zeroinitializer
  %pointerref12.sroa.0.0.copyload = load float, ptr %41, align 1
  %44 = insertelement <16 x float> poison, float %pointerref12.sroa.0.0.copyload, i64 0
  %res.i672 = shufflevector <16 x float> %44, <16 x float> poison, <16 x i32> zeroinitializer
  %pointerref15.sroa.1.0..sroa_idx = getelementptr [2 x float], ptr %41, i64 -1, i64 1
  %pointerref15.sroa.1.0.copyload = load float, ptr %pointerref15.sroa.1.0..sroa_idx, align 1
  %45 = insertelement <16 x float> poison, float %pointerref15.sroa.1.0.copyload, i64 0
  %res.i673 = shufflevector <16 x float> %45, <16 x float> poison, <16 x i32> zeroinitializer
  %pointerref17.sroa.1.0..sroa_idx = getelementptr [2 x float], ptr %10, i64 %value_phi10869, i64 1
  %pointerref17.sroa.1.0.copyload = load float, ptr %pointerref17.sroa.1.0..sroa_idx, align 1
  %46 = insertelement <16 x float> poison, float %pointerref17.sroa.1.0.copyload, i64 0
  %res.i674 = shufflevector <16 x float> %46, <16 x float> poison, <16 x i32> zeroinitializer
  br i1 %.not801863, label %L254.preheader, label %pass28.1

L254.preheader:                                   ; preds = %pass28.1, %L158
  %value_phi20.lcssa = phi i64 [ 1, %L158 ], [ %439, %pass28.1 ]
  %.not803866 = icmp sgt i64 %value_phi20.lcssa, %"m::Int64"
  br i1 %.not803866, label %L767, label %L763

L763:                                             ; preds = %L763, %L254.preheader
  %value_phi35867 = phi i64 [ %70, %L763 ], [ %value_phi20.lcssa, %L254.preheader ]
  %47 = add i64 %value_phi35867, 2305843009213693951
  %48 = mul i64 %value_phi10869, %"A::Array.size.sroa.0.0.copyload"
  %49 = add i64 %47, %48
  %50 = shl i64 %49, 3
  %51 = getelementptr i8, ptr %4, i64 %50
  %pointerref40.sroa.5.0..sroa_idx.1 = getelementptr inbounds i8, ptr %51, i64 4
  %pointerref40.sroa.5.0.copyload.1 = load float, ptr %pointerref40.sroa.5.0..sroa_idx.1, align 1
  %pointerref42.sroa.0.0.copyload.1 = load float, ptr %41, align 1
  %pointerref40.sroa.0.0.copyload.1 = load float, ptr %51, align 1
  %pointerref42.sroa.5.0.copyload.1 = load float, ptr %pointerref17.sroa.1.0..sroa_idx, align 1
  %52 = add i64 %value_phi10869, 2305843009213693951
  %53 = mul i64 %52, %"A::Array.size.sroa.0.0.copyload"
  %54 = add i64 %47, %53
  %55 = shl i64 %54, 3
  %56 = getelementptr i8, ptr %4, i64 %55
  %pointerref40.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %56, i64 4
  %pointerref40.sroa.5.0.copyload = load float, ptr %pointerref40.sroa.5.0..sroa_idx, align 1
  %pointerref42.sroa.0.0.copyload = load float, ptr %42, align 1
  %pointerref40.sroa.0.0.copyload = load float, ptr %56, align 1
  %pointerref42.sroa.5.0.copyload = load float, ptr %pointerref15.sroa.1.0..sroa_idx, align 1
  %gep897 = getelementptr [2 x float], ptr %invariant.gep894, i64 %value_phi35867
  %57 = load i64, ptr %gep897, align 1
  %.sroa.0.sroa.6.0.extract.shift = lshr i64 %57, 32
  %.sroa.0.sroa.6.0.extract.trunc = trunc i64 %.sroa.0.sroa.6.0.extract.shift to i32
  %58 = bitcast i32 %.sroa.0.sroa.6.0.extract.trunc to float
  %59 = call float @llvm.fma.f32(float %pointerref40.sroa.0.0.copyload, float %pointerref42.sroa.5.0.copyload, float %58)
  %60 = call float @llvm.fma.f32(float %pointerref40.sroa.5.0.copyload, float %pointerref42.sroa.0.0.copyload, float %59)
  %61 = call float @llvm.fma.f32(float %pointerref40.sroa.0.0.copyload.1, float %pointerref42.sroa.5.0.copyload.1, float %60)
  %62 = call float @llvm.fma.f32(float %pointerref40.sroa.5.0.copyload.1, float %pointerref42.sroa.0.0.copyload.1, float %61)
  %63 = fneg float %pointerref40.sroa.5.0.copyload.1
  %64 = fneg float %pointerref40.sroa.5.0.copyload
  %.sroa.0.sroa.0.0.extract.trunc = trunc i64 %57 to i32
  %65 = bitcast i32 %.sroa.0.sroa.0.0.extract.trunc to float
  %66 = call float @llvm.fma.f32(float %pointerref40.sroa.0.0.copyload, float %pointerref42.sroa.0.0.copyload, float %65)
  %67 = call float @llvm.fma.f32(float %64, float %pointerref42.sroa.5.0.copyload, float %66)
  %68 = call float @llvm.fma.f32(float %pointerref40.sroa.0.0.copyload.1, float %pointerref42.sroa.0.0.copyload.1, float %67)
  %69 = call float @llvm.fma.f32(float %63, float %pointerref42.sroa.5.0.copyload.1, float %68)
  %pointerset_idx55 = shl i64 %value_phi35867, 3
  %gep899 = getelementptr i8, ptr %invariant.gep894, i64 %pointerset_idx55
  store float %69, ptr %gep899, align 1
  %gep899.sroa_idx = getelementptr inbounds i8, ptr %gep899, i64 4
  store float %62, ptr %gep899.sroa_idx, align 1
  %70 = add i64 %value_phi35867, 1
  %.not803 = icmp sgt i64 %70, %"m::Int64"
  br i1 %.not803, label %L767, label %L763

L767:                                             ; preds = %L763, %L254.preheader
  %71 = add i64 %value_phi10869, 2
  %72 = add i64 %value_phi10869, 3
  %.not800 = icmp sgt i64 %72, %"n::Int64"
  br i1 %.not800, label %L769.preheader, label %L158

L1330.preheader:                                  ; preds = %L1327, %L769.preheader
  br i1 %.not858, label %L1382.preheader, label %L1336.preheader.lr.ph

L1336.preheader.lr.ph:                            ; preds = %L1330.preheader
  %invariant.gep905 = getelementptr i8, ptr %11, i64 -8
  br label %L1336.preheader

L772:                                             ; preds = %L1327, %L772.lr.ph
  %value_phi167877 = phi i64 [ %value_phi10.lcssa, %L772.lr.ph ], [ %106, %L1327 ]
  %73 = getelementptr [2 x float], ptr %10, i64 %value_phi167877
  %74 = getelementptr [2 x float], ptr %73, i64 -1
  %pointerref169.sroa.0.0.copyload = load float, ptr %74, align 1
  %75 = insertelement <16 x float> poison, float %pointerref169.sroa.0.0.copyload, i64 0
  %res.i682 = shufflevector <16 x float> %75, <16 x float> poison, <16 x i32> zeroinitializer
  %pointerref171.sroa.1.0..sroa_idx = getelementptr [2 x float], ptr %73, i64 -1, i64 1
  %pointerref171.sroa.1.0.copyload = load float, ptr %pointerref171.sroa.1.0..sroa_idx, align 1
  %76 = insertelement <16 x float> poison, float %pointerref171.sroa.1.0.copyload, i64 0
  %res.i683 = shufflevector <16 x float> %76, <16 x float> poison, <16 x i32> zeroinitializer
  br i1 %.not806871, label %L828.preheader, label %L787.lr.ph

L787.lr.ph:                                       ; preds = %L772
  %77 = add i64 %value_phi167877, 2305843009213693951
  %78 = mul i64 %77, %"A::Array.size.sroa.0.0.copyload"
  %79 = add i64 %78, 2305843009213693951
  br label %L787

L828.preheader:                                   ; preds = %L787, %L772
  %value_phi172.lcssa = phi i64 [ 1, %L772 ], [ %92, %L787 ]
  %.not807874 = icmp sgt i64 %value_phi172.lcssa, %"m::Int64"
  br i1 %.not807874, label %L1327, label %L1321.lr.ph

L1321.lr.ph:                                      ; preds = %L828.preheader
  %80 = add i64 %value_phi167877, 2305843009213693951
  %81 = mul i64 %80, %"A::Array.size.sroa.0.0.copyload"
  %82 = add i64 %81, 2305843009213693951
  br label %L1321

L787:                                             ; preds = %L787, %L787.lr.ph
  %value_phi172872 = phi i64 [ 1, %L787.lr.ph ], [ %92, %L787 ]
  %83 = shl i64 %value_phi172872, 3
  %gep904 = getelementptr i8, ptr %invariant.gep903, i64 %83
  %res.i684 = load <32 x float>, ptr %gep904, align 4
  %res.i685 = shufflevector <32 x float> %res.i684, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i686 = shufflevector <32 x float> %res.i684, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %84 = add i64 %79, %value_phi172872
  %85 = shl i64 %84, 3
  %86 = getelementptr i8, ptr %4, i64 %85
  %res.i687 = load <32 x float>, ptr %86, align 4
  %res.i688 = shufflevector <32 x float> %res.i687, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i689 = shufflevector <32 x float> %res.i687, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %87 = fneg <16 x float> %res.i689
  %88 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i688, <16 x float> %res.i682, <16 x float> %res.i685)
  %89 = call <16 x float> @llvm.fma.v16f32(<16 x float> %87, <16 x float> %res.i683, <16 x float> %88)
  %90 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i688, <16 x float> %res.i683, <16 x float> %res.i686)
  %91 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i689, <16 x float> %res.i682, <16 x float> %90)
  %res.i690 = shufflevector <16 x float> %89, <16 x float> %91, <32 x i32> <i32 0, i32 16, i32 1, i32 17, i32 2, i32 18, i32 3, i32 19, i32 4, i32 20, i32 5, i32 21, i32 6, i32 22, i32 7, i32 23, i32 8, i32 24, i32 9, i32 25, i32 10, i32 26, i32 11, i32 27, i32 12, i32 28, i32 13, i32 29, i32 14, i32 30, i32 15, i32 31>
  store <32 x float> %res.i690, ptr %gep904, align 4
  %92 = add i64 %value_phi172872, 16
  %93 = add i64 %value_phi172872, 31
  %.not806 = icmp sgt i64 %93, %"m::Int64"
  br i1 %.not806, label %L828.preheader, label %L787

L1321:                                            ; preds = %L1321, %L1321.lr.ph
  %value_phi173875 = phi i64 [ %value_phi172.lcssa, %L1321.lr.ph ], [ %105, %L1321 ]
  %94 = getelementptr [2 x float], ptr %11, i64 %value_phi173875
  %pointerref175.sroa.6.0..sroa_idx = getelementptr [2 x float], ptr %94, i64 -1, i64 1
  %pointerref175.sroa.6.0.copyload = load float, ptr %pointerref175.sroa.6.0..sroa_idx, align 1
  %95 = add i64 %82, %value_phi173875
  %96 = shl i64 %95, 3
  %97 = getelementptr i8, ptr %4, i64 %96
  %pointerref176.sroa.0.0.copyload = load float, ptr %97, align 1
  %pointerref176.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %97, i64 4
  %pointerref176.sroa.5.0.copyload = load float, ptr %pointerref176.sroa.5.0..sroa_idx, align 1
  %pointerref178.sroa.0.0.copyload = load float, ptr %74, align 1
  %pointerref178.sroa.5.0.copyload = load float, ptr %pointerref171.sroa.1.0..sroa_idx, align 1
  %98 = fneg float %pointerref176.sroa.5.0.copyload
  %99 = getelementptr [2 x float], ptr %94, i64 -1
  %pointerref175.sroa.0.0.copyload = load float, ptr %99, align 1
  %100 = call float @llvm.fma.f32(float %pointerref176.sroa.0.0.copyload, float %pointerref178.sroa.0.0.copyload, float %pointerref175.sroa.0.0.copyload)
  %101 = call float @llvm.fma.f32(float %98, float %pointerref178.sroa.5.0.copyload, float %100)
  %102 = call float @llvm.fma.f32(float %pointerref176.sroa.0.0.copyload, float %pointerref178.sroa.5.0.copyload, float %pointerref175.sroa.6.0.copyload)
  %103 = call float @llvm.fma.f32(float %pointerref176.sroa.5.0.copyload, float %pointerref178.sroa.0.0.copyload, float %102)
  %pointerset_idx188 = shl i64 %value_phi173875, 3
  %104 = getelementptr i8, ptr %11, i64 %pointerset_idx188
  %pointerset_ptr190 = getelementptr i8, ptr %104, i64 -8
  store float %101, ptr %pointerset_ptr190, align 1
  %"new::Complex187.sroa.2.0.pointerset_ptr190.sroa_idx" = getelementptr i8, ptr %104, i64 -4
  store float %103, ptr %"new::Complex187.sroa.2.0.pointerset_ptr190.sroa_idx", align 1
  %105 = add i64 %value_phi173875, 1
  %.not807 = icmp sgt i64 %105, %"m::Int64"
  br i1 %.not807, label %L1327, label %L1321

L1327:                                            ; preds = %L1321, %L828.preheader
  %106 = add i64 %value_phi167877, 1
  %.not805 = icmp sgt i64 %106, %"n::Int64"
  br i1 %.not805, label %L1330.preheader, label %L772

L1336.preheader:                                  ; preds = %L1336.preheader, %L1336.preheader.lr.ph
  %value_phi302879 = phi i64 [ 1, %L1336.preheader.lr.ph ], [ %118, %L1336.preheader ]
  %107 = load <2 x float>, ptr %"\CE\B1::Complex", align 4
  %res.i694 = shufflevector <2 x float> %107, <2 x float> poison, <16 x i32> zeroinitializer
  %res.i695 = shufflevector <2 x float> %107, <2 x float> poison, <16 x i32> <i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1>
  %108 = fneg <16 x float> %res.i695
  %109 = shl i64 %value_phi302879, 3
  %gep906 = getelementptr i8, ptr %invariant.gep905, i64 %109
  %res.i691 = load <32 x float>, ptr %gep906, align 4
  %res.i692 = shufflevector <32 x float> %res.i691, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i693 = shufflevector <32 x float> %res.i691, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %110 = fmul <16 x float> %res.i693, %108
  %111 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i694, <16 x float> %res.i692, <16 x float> %110)
  %112 = fmul <16 x float> %res.i692, %res.i695
  %113 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i694, <16 x float> %res.i693, <16 x float> %112)
  %res.i696 = shufflevector <16 x float> %111, <16 x float> %113, <32 x i32> <i32 0, i32 16, i32 1, i32 17, i32 2, i32 18, i32 3, i32 19, i32 4, i32 20, i32 5, i32 21, i32 6, i32 22, i32 7, i32 23, i32 8, i32 24, i32 9, i32 25, i32 10, i32 26, i32 11, i32 27, i32 12, i32 28, i32 13, i32 29, i32 14, i32 30, i32 15, i32 31>
  store <32 x float> %res.i696, ptr %gep906, align 4
  %gep906.1 = getelementptr i8, ptr %gep906, i64 128
  %res.i691.1 = load <32 x float>, ptr %gep906.1, align 4
  %res.i692.1 = shufflevector <32 x float> %res.i691.1, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i693.1 = shufflevector <32 x float> %res.i691.1, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %114 = fmul <16 x float> %res.i693.1, %108
  %115 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i694, <16 x float> %res.i692.1, <16 x float> %114)
  %116 = fmul <16 x float> %res.i692.1, %res.i695
  %117 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i694, <16 x float> %res.i693.1, <16 x float> %116)
  %res.i696.1 = shufflevector <16 x float> %115, <16 x float> %117, <32 x i32> <i32 0, i32 16, i32 1, i32 17, i32 2, i32 18, i32 3, i32 19, i32 4, i32 20, i32 5, i32 21, i32 6, i32 22, i32 7, i32 23, i32 8, i32 24, i32 9, i32 25, i32 10, i32 26, i32 11, i32 27, i32 12, i32 28, i32 13, i32 29, i32 14, i32 30, i32 15, i32 31>
  store <32 x float> %res.i696.1, ptr %gep906.1, align 4
  %118 = add i64 %value_phi302879, 32
  %119 = add i64 %value_phi302879, 63
  %.not808 = icmp sgt i64 %119, %"m::Int64"
  br i1 %.not808, label %L1382.preheader, label %L1336.preheader

L1382.preheader:                                  ; preds = %L1336.preheader, %L1330.preheader
  %value_phi302.lcssa = phi i64 [ 1, %L1330.preheader ], [ %118, %L1336.preheader ]
  %120 = add i64 %value_phi302.lcssa, 15
  %.not810881 = icmp sgt i64 %120, %"m::Int64"
  br i1 %.not810881, label %L1418, label %L1387.lr.ph

L1387.lr.ph:                                      ; preds = %L1382.preheader
  %invariant.gep907 = getelementptr i8, ptr %11, i64 -8
  %121 = load <2 x float>, ptr %"\CE\B1::Complex", align 4
  %res.i700 = shufflevector <2 x float> %121, <2 x float> poison, <16 x i32> zeroinitializer
  %res.i701 = shufflevector <2 x float> %121, <2 x float> poison, <16 x i32> <i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1>
  %122 = fneg <16 x float> %res.i701
  br label %L1387

L1387:                                            ; preds = %L1387, %L1387.lr.ph
  %value_phi308882 = phi i64 [ %value_phi302.lcssa, %L1387.lr.ph ], [ %128, %L1387 ]
  %123 = shl i64 %value_phi308882, 3
  %gep908 = getelementptr i8, ptr %invariant.gep907, i64 %123
  %res.i697 = load <32 x float>, ptr %gep908, align 4
  %res.i698 = shufflevector <32 x float> %res.i697, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i699 = shufflevector <32 x float> %res.i697, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %124 = fmul <16 x float> %res.i699, %122
  %125 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i700, <16 x float> %res.i698, <16 x float> %124)
  %126 = fmul <16 x float> %res.i698, %res.i701
  %127 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i700, <16 x float> %res.i699, <16 x float> %126)
  %res.i702 = shufflevector <16 x float> %125, <16 x float> %127, <32 x i32> <i32 0, i32 16, i32 1, i32 17, i32 2, i32 18, i32 3, i32 19, i32 4, i32 20, i32 5, i32 21, i32 6, i32 22, i32 7, i32 23, i32 8, i32 24, i32 9, i32 25, i32 10, i32 26, i32 11, i32 27, i32 12, i32 28, i32 13, i32 29, i32 14, i32 30, i32 15, i32 31>
  store <32 x float> %res.i702, ptr %gep908, align 4
  %128 = add i64 %value_phi308882, 16
  %129 = add i64 %value_phi308882, 31
  %.not810 = icmp sgt i64 %129, %"m::Int64"
  br i1 %.not810, label %L1418, label %L1387

L1418:                                            ; preds = %L1387, %L1382.preheader
  %value_phi308.lcssa = phi i64 [ %value_phi302.lcssa, %L1382.preheader ], [ %128, %L1387 ]
  %130 = sub i64 %19, %value_phi308.lcssa
  %131 = icmp slt i64 %130, 8
  br i1 %131, label %L1452, label %L1422

L1422:                                            ; preds = %L1418
  %132 = shl i64 %value_phi308.lcssa, 3
  %133 = getelementptr i8, ptr %11, i64 %132
  %134 = getelementptr i8, ptr %133, i64 -8
  %res.i703 = load <16 x float>, ptr %134, align 4
  %res.i704 = shufflevector <16 x float> %res.i703, <16 x float> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i705 = shufflevector <16 x float> %res.i703, <16 x float> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %135 = load <2 x float>, ptr %"\CE\B1::Complex", align 4
  %res.i706 = shufflevector <2 x float> %135, <2 x float> poison, <8 x i32> zeroinitializer
  %res.i707 = shufflevector <2 x float> %135, <2 x float> poison, <8 x i32> <i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1>
  %136 = fneg <8 x float> %res.i707
  %137 = fmul <8 x float> %res.i705, %136
  %138 = call <8 x float> @llvm.fma.v8f32(<8 x float> %res.i706, <8 x float> %res.i704, <8 x float> %137)
  %139 = fmul <8 x float> %res.i704, %res.i707
  %140 = call <8 x float> @llvm.fma.v8f32(<8 x float> %res.i706, <8 x float> %res.i705, <8 x float> %139)
  %res.i708 = shufflevector <8 x float> %138, <8 x float> %140, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  store <16 x float> %res.i708, ptr %134, align 4
  %141 = add i64 %value_phi308.lcssa, 8
  %142 = sub i64 %"m::Int64", %value_phi308.lcssa
  %.pre932 = add i64 %142, -7
  br label %L1452

L1452:                                            ; preds = %L1422, %L1418
  %.pre-phi933 = phi i64 [ %130, %L1418 ], [ %.pre932, %L1422 ]
  %value_phi313 = phi i64 [ %value_phi308.lcssa, %L1418 ], [ %141, %L1422 ]
  %143 = icmp slt i64 %.pre-phi933, 4
  br i1 %143, label %L1487, label %L1457

L1457:                                            ; preds = %L1452
  %144 = shl i64 %value_phi313, 3
  %145 = getelementptr i8, ptr %11, i64 %144
  %146 = getelementptr i8, ptr %145, i64 -8
  %res.i709 = load <8 x float>, ptr %146, align 4
  %res.i710 = shufflevector <8 x float> %res.i709, <8 x float> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i711 = shufflevector <8 x float> %res.i709, <8 x float> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %147 = load <2 x float>, ptr %"\CE\B1::Complex", align 4
  %res.i712 = shufflevector <2 x float> %147, <2 x float> poison, <4 x i32> zeroinitializer
  %res.i713 = shufflevector <2 x float> %147, <2 x float> poison, <4 x i32> <i32 1, i32 1, i32 1, i32 1>
  %148 = fneg <4 x float> %res.i713
  %149 = fmul <4 x float> %res.i711, %148
  %150 = call <4 x float> @llvm.fma.v4f32(<4 x float> %res.i712, <4 x float> %res.i710, <4 x float> %149)
  %151 = fmul <4 x float> %res.i710, %res.i713
  %152 = call <4 x float> @llvm.fma.v4f32(<4 x float> %res.i712, <4 x float> %res.i711, <4 x float> %151)
  %res.i714 = shufflevector <4 x float> %150, <4 x float> %152, <8 x i32> <i32 0, i32 4, i32 1, i32 5, i32 2, i32 6, i32 3, i32 7>
  store <8 x float> %res.i714, ptr %146, align 4
  %153 = add i64 %value_phi313, 4
  %154 = sub i64 %"m::Int64", %value_phi313
  %.pre935 = add i64 %154, -3
  br label %L1487

L1487:                                            ; preds = %L1457, %L1452
  %.pre-phi936 = phi i64 [ %.pre-phi933, %L1452 ], [ %.pre935, %L1457 ]
  %value_phi316 = phi i64 [ %value_phi313, %L1452 ], [ %153, %L1457 ]
  %155 = icmp slt i64 %.pre-phi936, 2
  br i1 %155, label %L1522, label %L1492

L1492:                                            ; preds = %L1487
  %156 = shl i64 %value_phi316, 3
  %157 = getelementptr i8, ptr %11, i64 %156
  %158 = getelementptr i8, ptr %157, i64 -8
  %res.i715 = load <4 x float>, ptr %158, align 4
  %res.i716 = shufflevector <4 x float> %res.i715, <4 x float> poison, <2 x i32> <i32 0, i32 2>
  %res.i717 = shufflevector <4 x float> %res.i715, <4 x float> poison, <2 x i32> <i32 1, i32 3>
  %159 = load <2 x float>, ptr %"\CE\B1::Complex", align 4
  %res.i718 = shufflevector <2 x float> %159, <2 x float> poison, <2 x i32> zeroinitializer
  %res.i719 = shufflevector <2 x float> %159, <2 x float> poison, <2 x i32> <i32 1, i32 1>
  %160 = fneg <2 x float> %res.i719
  %161 = fmul <2 x float> %res.i717, %160
  %162 = call <2 x float> @llvm.fma.v2f32(<2 x float> %res.i718, <2 x float> %res.i716, <2 x float> %161)
  %163 = fmul <2 x float> %res.i716, %res.i719
  %164 = call <2 x float> @llvm.fma.v2f32(<2 x float> %res.i718, <2 x float> %res.i717, <2 x float> %163)
  %res.i720 = shufflevector <2 x float> %162, <2 x float> %164, <4 x i32> <i32 0, i32 2, i32 1, i32 3>
  store <4 x float> %res.i720, ptr %158, align 4
  %165 = add i64 %value_phi316, 2
  br label %L1522

L1522:                                            ; preds = %L1492, %L1487
  %value_phi319 = phi i64 [ %165, %L1492 ], [ %value_phi316, %L1487 ]
  %166 = sub i64 %"m::Int64", %value_phi319
  %167 = icmp ugt i64 %166, 9223372036854775806
  br i1 %167, label %L2798, label %L2011

L2011:                                            ; preds = %L1522
  %168 = getelementptr [2 x float], ptr %11, i64 %value_phi319
  %169 = getelementptr [2 x float], ptr %168, i64 -1
  %"\CE\B1::Complex.im_ptr324" = getelementptr inbounds i8, ptr %"\CE\B1::Complex", i64 4
  %"\CE\B1::Complex.im_ptr324.unbox" = load float, ptr %"\CE\B1::Complex.im_ptr324", align 4
  %170 = fneg float %"\CE\B1::Complex.im_ptr324.unbox"
  %171 = load <2 x float>, ptr %"\CE\B1::Complex", align 4
  %pointerset_idx335 = shl i64 %value_phi319, 3
  %172 = getelementptr i8, ptr %11, i64 %pointerset_idx335
  %pointerset_ptr337 = getelementptr i8, ptr %172, i64 -8
  %173 = load <2 x float>, ptr %169, align 1
  %174 = insertelement <2 x float> poison, float %"\CE\B1::Complex.im_ptr324.unbox", i64 0
  %175 = insertelement <2 x float> %174, float %170, i64 1
  %176 = fmul <2 x float> %173, %175
  %177 = shufflevector <2 x float> %176, <2 x float> poison, <2 x i32> <i32 1, i32 0>
  %178 = shufflevector <2 x float> %171, <2 x float> poison, <2 x i32> zeroinitializer
  %179 = call <2 x float> @llvm.fma.v2f32(<2 x float> %178, <2 x float> %173, <2 x float> %177)
  store <2 x float> %179, ptr %pointerset_ptr337, align 1
  br label %L2798

L2026:                                            ; preds = %L23, %L11
  %180 = load ptr, ptr %"x::Array", align 8
  %181 = load ptr, ptr %"y::Array", align 8
  %.not811884 = icmp slt i64 %"m::Int64", 32
  br i1 %.not811884, label %L2210.preheader, label %L2042.lr.ph

L2042.lr.ph:                                      ; preds = %L2026
  %".n::Int64" = call i64 @llvm.smax.i64(i64 %"n::Int64", i64 0)
  %182 = icmp slt i64 %"n::Int64", 1
  %"\CE\B2::Complex.im_ptr482" = getelementptr inbounds i8, ptr %"\CE\B2::Complex", i64 4
  %invariant.gep913 = getelementptr i8, ptr %181, i64 -8
  br label %L2042

L2210.preheader:                                  ; preds = %L2207, %L2026
  %value_phi446.lcssa = phi i64 [ 1, %L2026 ], [ %233, %L2207 ]
  %183 = add i64 %value_phi446.lcssa, 15
  %.not817887 = icmp sgt i64 %183, %"m::Int64"
  br i1 %.not817887, label %L2328, label %L2215.lr.ph

L2215.lr.ph:                                      ; preds = %L2210.preheader
  %".n::Int64657" = call i64 @llvm.smax.i64(i64 %"n::Int64", i64 0)
  %184 = icmp slt i64 %"n::Int64", 1
  %"\CE\B2::Complex.unbox514" = load float, ptr %"\CE\B2::Complex", align 4
  %185 = fcmp une float %"\CE\B2::Complex.unbox514", 0.000000e+00
  %"\CE\B2::Complex.im_ptr515" = getelementptr inbounds i8, ptr %"\CE\B2::Complex", i64 4
  %"\CE\B2::Complex.im_ptr515.unbox" = load float, ptr %"\CE\B2::Complex.im_ptr515", align 4
  %186 = fcmp une float %"\CE\B2::Complex.im_ptr515.unbox", 0.000000e+00
  %.not821 = or i1 %185, %186
  %invariant.gep917 = getelementptr i8, ptr %181, i64 -8
  %187 = insertelement <16 x float> poison, float %"\CE\B2::Complex.unbox514", i64 0
  %res.i748 = shufflevector <16 x float> %187, <16 x float> poison, <16 x i32> zeroinitializer
  %188 = insertelement <16 x float> poison, float %"\CE\B2::Complex.im_ptr515.unbox", i64 0
  %res.i749 = shufflevector <16 x float> %188, <16 x float> poison, <16 x i32> zeroinitializer
  %189 = fneg <16 x float> %res.i749
  %190 = load <2 x float>, ptr %"\CE\B1::Complex", align 4
  %res.i742 = shufflevector <2 x float> %190, <2 x float> poison, <16 x i32> zeroinitializer
  %res.i743 = shufflevector <2 x float> %190, <2 x float> poison, <16 x i32> <i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1>
  %191 = fneg <16 x float> %res.i743
  br label %L2215

L2042:                                            ; preds = %L2207, %L2042.lr.ph
  %value_phi446885 = phi i64 [ 1, %L2042.lr.ph ], [ %233, %L2207 ]
  br i1 %182, label %L2132, label %L2068.preheader

L2068.preheader:                                  ; preds = %L2042
  %192 = add i64 %value_phi446885, 2305843009213693951
  %193 = add nuw nsw i64 %value_phi446885, 15
  br label %L2068

L2068:                                            ; preds = %L2068, %L2068.preheader
  %value_phi455 = phi i64 [ %216, %L2068 ], [ 1, %L2068.preheader ]
  %value_phi457 = phi <16 x float> [ %207, %L2068 ], [ zeroinitializer, %L2068.preheader ]
  %value_phi458 = phi <16 x float> [ %215, %L2068 ], [ zeroinitializer, %L2068.preheader ]
  %value_phi459 = phi <16 x float> [ %205, %L2068 ], [ zeroinitializer, %L2068.preheader ]
  %value_phi460 = phi <16 x float> [ %213, %L2068 ], [ zeroinitializer, %L2068.preheader ]
  %194 = getelementptr [2 x float], ptr %180, i64 %value_phi455
  %195 = getelementptr [2 x float], ptr %194, i64 -1
  %pointerref462.sroa.0.0.copyload = load float, ptr %195, align 1
  %pointerref462.sroa.2.0..sroa_idx = getelementptr [2 x float], ptr %194, i64 -1, i64 1
  %pointerref462.sroa.2.0.copyload = load float, ptr %pointerref462.sroa.2.0..sroa_idx, align 1
  %196 = insertelement <16 x float> poison, float %pointerref462.sroa.0.0.copyload, i64 0
  %res.i721 = shufflevector <16 x float> %196, <16 x float> poison, <16 x i32> zeroinitializer
  %197 = insertelement <16 x float> poison, float %pointerref462.sroa.2.0.copyload, i64 0
  %res.i722 = shufflevector <16 x float> %197, <16 x float> poison, <16 x i32> zeroinitializer
  %198 = add nuw i64 %value_phi455, 2305843009213693951
  %199 = mul i64 %198, %"A::Array.size.sroa.0.0.copyload"
  %200 = add i64 %192, %199
  %201 = shl i64 %200, 3
  %202 = getelementptr i8, ptr %4, i64 %201
  %res.i723 = load <32 x float>, ptr %202, align 4
  %res.i724 = shufflevector <32 x float> %res.i723, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i725 = shufflevector <32 x float> %res.i723, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %203 = fneg <16 x float> %res.i725
  %204 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i724, <16 x float> %res.i721, <16 x float> %value_phi459)
  %205 = call <16 x float> @llvm.fma.v16f32(<16 x float> %203, <16 x float> %res.i722, <16 x float> %204)
  %206 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i724, <16 x float> %res.i722, <16 x float> %value_phi457)
  %207 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i725, <16 x float> %res.i721, <16 x float> %206)
  %208 = add i64 %193, %199
  %209 = shl i64 %208, 3
  %210 = getelementptr i8, ptr %4, i64 %209
  %res.i726 = load <32 x float>, ptr %210, align 4
  %res.i727 = shufflevector <32 x float> %res.i726, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i728 = shufflevector <32 x float> %res.i726, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %211 = fneg <16 x float> %res.i728
  %212 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i727, <16 x float> %res.i721, <16 x float> %value_phi460)
  %213 = call <16 x float> @llvm.fma.v16f32(<16 x float> %211, <16 x float> %res.i722, <16 x float> %212)
  %214 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i727, <16 x float> %res.i722, <16 x float> %value_phi458)
  %215 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i728, <16 x float> %res.i721, <16 x float> %214)
  %.not812.not = icmp eq i64 %value_phi455, %".n::Int64"
  %216 = add nuw i64 %value_phi455, 1
  br i1 %.not812.not, label %L2132, label %L2068

L2132:                                            ; preds = %L2068, %L2042
  %.sroa.0923.0 = phi <16 x float> [ zeroinitializer, %L2042 ], [ %205, %L2068 ]
  %.sroa.6925.0 = phi <16 x float> [ zeroinitializer, %L2042 ], [ %213, %L2068 ]
  %.sroa.6.0 = phi <16 x float> [ zeroinitializer, %L2042 ], [ %215, %L2068 ]
  %.sroa.0.0 = phi <16 x float> [ zeroinitializer, %L2042 ], [ %207, %L2068 ]
  store <16 x float> %.sroa.0.0, ptr %0, align 16
  %.sroa.6.0..sroa_idx = getelementptr inbounds i8, ptr %0, i64 64
  store <16 x float> %.sroa.6.0, ptr %.sroa.6.0..sroa_idx, align 16
  store <16 x float> %.sroa.0923.0, ptr %1, align 16
  %.sroa.6925.0..sroa_idx = getelementptr inbounds i8, ptr %1, i64 64
  store <16 x float> %.sroa.6925.0, ptr %.sroa.6925.0..sroa_idx, align 16
  %"\CE\B2::Complex.unbox481" = load float, ptr %"\CE\B2::Complex", align 4
  %217 = fcmp une float %"\CE\B2::Complex.unbox481", 0.000000e+00
  %"\CE\B2::Complex.im_ptr482.unbox" = load float, ptr %"\CE\B2::Complex.im_ptr482", align 4
  %218 = fcmp une float %"\CE\B2::Complex.im_ptr482.unbox", 0.000000e+00
  %.not815 = or i1 %217, %218
  %219 = insertelement <16 x float> poison, float %"\CE\B2::Complex.unbox481", i64 0
  %res.i735 = shufflevector <16 x float> %219, <16 x float> poison, <16 x i32> zeroinitializer
  %220 = insertelement <16 x float> poison, float %"\CE\B2::Complex.im_ptr482.unbox", i64 0
  %res.i736 = shufflevector <16 x float> %220, <16 x float> poison, <16 x i32> zeroinitializer
  %221 = fneg <16 x float> %res.i736
  %222 = load <2 x float>, ptr %"\CE\B1::Complex", align 4
  %res.i729 = shufflevector <2 x float> %222, <2 x float> poison, <16 x i32> zeroinitializer
  %res.i730 = shufflevector <2 x float> %222, <2 x float> poison, <16 x i32> <i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1>
  %223 = fneg <16 x float> %res.i730
  br label %pass480

L2151:                                            ; preds = %pass480
  %gep914 = getelementptr i8, ptr %invariant.gep913, i64 %447
  %res.i732 = load <32 x float>, ptr %gep914, align 4
  %res.i733 = shufflevector <32 x float> %res.i732, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i734 = shufflevector <32 x float> %res.i732, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %224 = fmul <16 x float> %res.i733, %res.i735
  %225 = call <16 x float> @llvm.fma.v16f32(<16 x float> %221, <16 x float> %res.i734, <16 x float> %224)
  %226 = fmul <16 x float> %res.i734, %res.i735
  %227 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i736, <16 x float> %res.i733, <16 x float> %226)
  br label %L2170

L2170:                                            ; preds = %pass480, %L2151
  %value_phi483 = phi <16 x float> [ %225, %L2151 ], [ <float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00>, %pass480 ]
  %value_phi484 = phi <16 x float> [ %227, %L2151 ], [ <float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00>, %pass480 ]
  %.unbox487 = load <16 x float>, ptr %443, align 16
  %228 = call <16 x float> @llvm.fma.v16f32(<16 x float> %223, <16 x float> %.unbox487, <16 x float> %value_phi483)
  %.unbox488 = load <16 x float>, ptr %442, align 16
  %229 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i729, <16 x float> %.unbox488, <16 x float> %228)
  %230 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i730, <16 x float> %.unbox488, <16 x float> %value_phi484)
  %231 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i729, <16 x float> %.unbox487, <16 x float> %230)
  %res.i731 = shufflevector <16 x float> %229, <16 x float> %231, <32 x i32> <i32 0, i32 16, i32 1, i32 17, i32 2, i32 18, i32 3, i32 19, i32 4, i32 20, i32 5, i32 21, i32 6, i32 22, i32 7, i32 23, i32 8, i32 24, i32 9, i32 25, i32 10, i32 26, i32 11, i32 27, i32 12, i32 28, i32 13, i32 29, i32 14, i32 30, i32 15, i32 31>
  %gep916 = getelementptr i8, ptr %invariant.gep913, i64 %447
  store <32 x float> %res.i731, ptr %gep916, align 4
  %.not816.not = icmp eq i64 %value_phi471, 2
  %232 = add nuw nsw i64 %value_phi471, 1
  br i1 %.not816.not, label %L2207, label %pass480

L2207:                                            ; preds = %L2170
  %233 = add i64 %value_phi446885, 32
  %234 = add i64 %value_phi446885, 63
  %.not811 = icmp sgt i64 %234, %"m::Int64"
  br i1 %.not811, label %L2210.preheader, label %L2042

L2215:                                            ; preds = %L2303, %L2215.lr.ph
  %value_phi496888 = phi i64 [ %value_phi446.lcssa, %L2215.lr.ph ], [ %260, %L2303 ]
  br i1 %184, label %L2271, label %L2233.preheader

L2233.preheader:                                  ; preds = %L2215
  %235 = add i64 %value_phi496888, 2305843009213693951
  br label %L2233

L2233:                                            ; preds = %L2233, %L2233.preheader
  %value_phi501 = phi i64 [ %250, %L2233 ], [ 1, %L2233.preheader ]
  %value_phi503 = phi <16 x float> [ %249, %L2233 ], [ zeroinitializer, %L2233.preheader ]
  %value_phi504 = phi <16 x float> [ %247, %L2233 ], [ zeroinitializer, %L2233.preheader ]
  %236 = getelementptr [2 x float], ptr %180, i64 %value_phi501
  %237 = getelementptr [2 x float], ptr %236, i64 -1
  %pointerref506.sroa.0.0.copyload = load float, ptr %237, align 1
  %pointerref506.sroa.2.0..sroa_idx = getelementptr [2 x float], ptr %236, i64 -1, i64 1
  %pointerref506.sroa.2.0.copyload = load float, ptr %pointerref506.sroa.2.0..sroa_idx, align 1
  %238 = insertelement <16 x float> poison, float %pointerref506.sroa.0.0.copyload, i64 0
  %res.i737 = shufflevector <16 x float> %238, <16 x float> poison, <16 x i32> zeroinitializer
  %239 = insertelement <16 x float> poison, float %pointerref506.sroa.2.0.copyload, i64 0
  %res.i738 = shufflevector <16 x float> %239, <16 x float> poison, <16 x i32> zeroinitializer
  %240 = add nuw i64 %value_phi501, 2305843009213693951
  %241 = mul i64 %240, %"A::Array.size.sroa.0.0.copyload"
  %242 = add i64 %235, %241
  %243 = shl i64 %242, 3
  %244 = getelementptr i8, ptr %4, i64 %243
  %res.i739 = load <32 x float>, ptr %244, align 4
  %res.i740 = shufflevector <32 x float> %res.i739, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i741 = shufflevector <32 x float> %res.i739, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %245 = fneg <16 x float> %res.i741
  %246 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i740, <16 x float> %res.i737, <16 x float> %value_phi504)
  %247 = call <16 x float> @llvm.fma.v16f32(<16 x float> %245, <16 x float> %res.i738, <16 x float> %246)
  %248 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i740, <16 x float> %res.i738, <16 x float> %value_phi503)
  %249 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i741, <16 x float> %res.i737, <16 x float> %248)
  %.not818.not = icmp eq i64 %value_phi501, %".n::Int64657"
  %250 = add nuw i64 %value_phi501, 1
  br i1 %.not818.not, label %L2271, label %L2233

L2271:                                            ; preds = %L2233, %L2215
  %value_phi510 = phi <16 x float> [ zeroinitializer, %L2215 ], [ %249, %L2233 ]
  %value_phi512 = phi <16 x float> [ zeroinitializer, %L2215 ], [ %247, %L2233 ]
  %251 = shl i64 %value_phi496888, 3
  br i1 %.not821, label %L2284, label %L2303

L2284:                                            ; preds = %L2271
  %gep918 = getelementptr i8, ptr %invariant.gep917, i64 %251
  %res.i745 = load <32 x float>, ptr %gep918, align 4
  %res.i746 = shufflevector <32 x float> %res.i745, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i747 = shufflevector <32 x float> %res.i745, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %252 = fmul <16 x float> %res.i746, %res.i748
  %253 = call <16 x float> @llvm.fma.v16f32(<16 x float> %189, <16 x float> %res.i747, <16 x float> %252)
  %254 = fmul <16 x float> %res.i747, %res.i748
  %255 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i749, <16 x float> %res.i746, <16 x float> %254)
  br label %L2303

L2303:                                            ; preds = %L2284, %L2271
  %value_phi516 = phi <16 x float> [ %253, %L2284 ], [ <float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00>, %L2271 ]
  %value_phi517 = phi <16 x float> [ %255, %L2284 ], [ <float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00>, %L2271 ]
  %256 = call <16 x float> @llvm.fma.v16f32(<16 x float> %191, <16 x float> %value_phi510, <16 x float> %value_phi516)
  %257 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i742, <16 x float> %value_phi512, <16 x float> %256)
  %258 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i743, <16 x float> %value_phi512, <16 x float> %value_phi517)
  %259 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i742, <16 x float> %value_phi510, <16 x float> %258)
  %res.i744 = shufflevector <16 x float> %257, <16 x float> %259, <32 x i32> <i32 0, i32 16, i32 1, i32 17, i32 2, i32 18, i32 3, i32 19, i32 4, i32 20, i32 5, i32 21, i32 6, i32 22, i32 7, i32 23, i32 8, i32 24, i32 9, i32 25, i32 10, i32 26, i32 11, i32 27, i32 12, i32 28, i32 13, i32 29, i32 14, i32 30, i32 15, i32 31>
  %gep920 = getelementptr i8, ptr %invariant.gep917, i64 %251
  store <32 x float> %res.i744, ptr %gep920, align 4
  %260 = add i64 %value_phi496888, 16
  %261 = add i64 %value_phi496888, 31
  %.not817 = icmp sgt i64 %261, %"m::Int64"
  br i1 %.not817, label %L2328, label %L2215

L2328:                                            ; preds = %L2303, %L2210.preheader
  %value_phi496.lcssa = phi i64 [ %value_phi446.lcssa, %L2210.preheader ], [ %260, %L2303 ]
  %262 = add i64 %value_phi496.lcssa, 7
  %.not822 = icmp sgt i64 %262, %"m::Int64"
  br i1 %.not822, label %L2443, label %L2332

L2332:                                            ; preds = %L2328
  %".n::Int64658" = call i64 @llvm.smax.i64(i64 %"n::Int64", i64 0)
  %263 = icmp slt i64 %"n::Int64", 1
  br i1 %263, label %L2388, label %L2350.preheader

L2350.preheader:                                  ; preds = %L2332
  %264 = add i64 %value_phi496.lcssa, 2305843009213693951
  br label %L2350

L2350:                                            ; preds = %L2350, %L2350.preheader
  %value_phi526 = phi i64 [ %279, %L2350 ], [ 1, %L2350.preheader ]
  %value_phi528 = phi <8 x float> [ %278, %L2350 ], [ zeroinitializer, %L2350.preheader ]
  %value_phi529 = phi <8 x float> [ %276, %L2350 ], [ zeroinitializer, %L2350.preheader ]
  %265 = getelementptr [2 x float], ptr %180, i64 %value_phi526
  %266 = getelementptr [2 x float], ptr %265, i64 -1
  %pointerref531.sroa.0.0.copyload = load float, ptr %266, align 1
  %pointerref531.sroa.2.0..sroa_idx = getelementptr [2 x float], ptr %265, i64 -1, i64 1
  %pointerref531.sroa.2.0.copyload = load float, ptr %pointerref531.sroa.2.0..sroa_idx, align 1
  %267 = insertelement <8 x float> poison, float %pointerref531.sroa.0.0.copyload, i64 0
  %res.i750 = shufflevector <8 x float> %267, <8 x float> poison, <8 x i32> zeroinitializer
  %268 = insertelement <8 x float> poison, float %pointerref531.sroa.2.0.copyload, i64 0
  %res.i751 = shufflevector <8 x float> %268, <8 x float> poison, <8 x i32> zeroinitializer
  %269 = add nuw i64 %value_phi526, 2305843009213693951
  %270 = mul i64 %269, %"A::Array.size.sroa.0.0.copyload"
  %271 = add i64 %264, %270
  %272 = shl i64 %271, 3
  %273 = getelementptr i8, ptr %4, i64 %272
  %res.i752 = load <16 x float>, ptr %273, align 4
  %res.i753 = shufflevector <16 x float> %res.i752, <16 x float> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i754 = shufflevector <16 x float> %res.i752, <16 x float> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %274 = fneg <8 x float> %res.i754
  %275 = call <8 x float> @llvm.fma.v8f32(<8 x float> %res.i753, <8 x float> %res.i750, <8 x float> %value_phi529)
  %276 = call <8 x float> @llvm.fma.v8f32(<8 x float> %274, <8 x float> %res.i751, <8 x float> %275)
  %277 = call <8 x float> @llvm.fma.v8f32(<8 x float> %res.i753, <8 x float> %res.i751, <8 x float> %value_phi528)
  %278 = call <8 x float> @llvm.fma.v8f32(<8 x float> %res.i754, <8 x float> %res.i750, <8 x float> %277)
  %.not823.not = icmp eq i64 %value_phi526, %".n::Int64658"
  %279 = add nuw i64 %value_phi526, 1
  br i1 %.not823.not, label %L2388, label %L2350

L2388:                                            ; preds = %L2350, %L2332
  %value_phi535 = phi <8 x float> [ zeroinitializer, %L2332 ], [ %278, %L2350 ]
  %value_phi537 = phi <8 x float> [ zeroinitializer, %L2332 ], [ %276, %L2350 ]
  %"\CE\B2::Complex.unbox539" = load float, ptr %"\CE\B2::Complex", align 4
  %280 = fcmp une float %"\CE\B2::Complex.unbox539", 0.000000e+00
  %"\CE\B2::Complex.im_ptr540" = getelementptr inbounds i8, ptr %"\CE\B2::Complex", i64 4
  %"\CE\B2::Complex.im_ptr540.unbox" = load float, ptr %"\CE\B2::Complex.im_ptr540", align 4
  %281 = fcmp une float %"\CE\B2::Complex.im_ptr540.unbox", 0.000000e+00
  %.not826 = or i1 %280, %281
  %282 = shl i64 %value_phi496.lcssa, 3
  br i1 %.not826, label %L2401, label %L2420

L2401:                                            ; preds = %L2388
  %283 = getelementptr i8, ptr %181, i64 %282
  %284 = getelementptr i8, ptr %283, i64 -8
  %res.i791 = load <16 x float>, ptr %284, align 4
  %res.i792 = shufflevector <16 x float> %res.i791, <16 x float> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i793 = shufflevector <16 x float> %res.i791, <16 x float> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %285 = insertelement <8 x float> poison, float %"\CE\B2::Complex.unbox539", i64 0
  %res.i794 = shufflevector <8 x float> %285, <8 x float> poison, <8 x i32> zeroinitializer
  %286 = insertelement <8 x float> poison, float %"\CE\B2::Complex.im_ptr540.unbox", i64 0
  %res.i795 = shufflevector <8 x float> %286, <8 x float> poison, <8 x i32> zeroinitializer
  %287 = fneg <8 x float> %res.i795
  %288 = fmul <8 x float> %res.i792, %res.i794
  %289 = call <8 x float> @llvm.fma.v8f32(<8 x float> %287, <8 x float> %res.i793, <8 x float> %288)
  %290 = fmul <8 x float> %res.i793, %res.i794
  %291 = call <8 x float> @llvm.fma.v8f32(<8 x float> %res.i795, <8 x float> %res.i792, <8 x float> %290)
  br label %L2420

L2420:                                            ; preds = %L2401, %L2388
  %value_phi541 = phi <8 x float> [ %289, %L2401 ], [ <float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00>, %L2388 ]
  %value_phi542 = phi <8 x float> [ %291, %L2401 ], [ <float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00>, %L2388 ]
  %292 = load <2 x float>, ptr %"\CE\B1::Complex", align 4
  %res.i755 = shufflevector <2 x float> %292, <2 x float> poison, <8 x i32> zeroinitializer
  %res.i756 = shufflevector <2 x float> %292, <2 x float> poison, <8 x i32> <i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1, i32 1>
  %293 = fneg <8 x float> %res.i756
  %294 = call <8 x float> @llvm.fma.v8f32(<8 x float> %293, <8 x float> %value_phi535, <8 x float> %value_phi541)
  %295 = call <8 x float> @llvm.fma.v8f32(<8 x float> %res.i755, <8 x float> %value_phi537, <8 x float> %294)
  %296 = call <8 x float> @llvm.fma.v8f32(<8 x float> %res.i756, <8 x float> %value_phi537, <8 x float> %value_phi542)
  %297 = call <8 x float> @llvm.fma.v8f32(<8 x float> %res.i755, <8 x float> %value_phi535, <8 x float> %296)
  %res.i757 = shufflevector <8 x float> %295, <8 x float> %297, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  %298 = getelementptr i8, ptr %181, i64 %282
  %299 = getelementptr i8, ptr %298, i64 -8
  store <16 x float> %res.i757, ptr %299, align 4
  %300 = add i64 %value_phi496.lcssa, 8
  br label %L2443

L2443:                                            ; preds = %L2420, %L2328
  %value_phi545 = phi i64 [ %300, %L2420 ], [ %value_phi496.lcssa, %L2328 ]
  %301 = add i64 %value_phi545, 3
  %.not827 = icmp sgt i64 %301, %"m::Int64"
  br i1 %.not827, label %L2559, label %L2448

L2448:                                            ; preds = %L2443
  %".n::Int64659" = call i64 @llvm.smax.i64(i64 %"n::Int64", i64 0)
  %302 = icmp slt i64 %"n::Int64", 1
  br i1 %302, label %L2504, label %L2466.preheader

L2466.preheader:                                  ; preds = %L2448
  %303 = add i64 %value_phi545, 2305843009213693951
  br label %L2466

L2466:                                            ; preds = %L2466, %L2466.preheader
  %value_phi550 = phi i64 [ %318, %L2466 ], [ 1, %L2466.preheader ]
  %value_phi552 = phi <4 x float> [ %317, %L2466 ], [ zeroinitializer, %L2466.preheader ]
  %value_phi553 = phi <4 x float> [ %315, %L2466 ], [ zeroinitializer, %L2466.preheader ]
  %304 = getelementptr [2 x float], ptr %180, i64 %value_phi550
  %305 = getelementptr [2 x float], ptr %304, i64 -1
  %pointerref555.sroa.0.0.copyload = load float, ptr %305, align 1
  %pointerref555.sroa.2.0..sroa_idx = getelementptr [2 x float], ptr %304, i64 -1, i64 1
  %pointerref555.sroa.2.0.copyload = load float, ptr %pointerref555.sroa.2.0..sroa_idx, align 1
  %306 = insertelement <4 x float> poison, float %pointerref555.sroa.0.0.copyload, i64 0
  %res.i758 = shufflevector <4 x float> %306, <4 x float> poison, <4 x i32> zeroinitializer
  %307 = insertelement <4 x float> poison, float %pointerref555.sroa.2.0.copyload, i64 0
  %res.i759 = shufflevector <4 x float> %307, <4 x float> poison, <4 x i32> zeroinitializer
  %308 = add nuw i64 %value_phi550, 2305843009213693951
  %309 = mul i64 %308, %"A::Array.size.sroa.0.0.copyload"
  %310 = add i64 %303, %309
  %311 = shl i64 %310, 3
  %312 = getelementptr i8, ptr %4, i64 %311
  %res.i760 = load <8 x float>, ptr %312, align 4
  %res.i761 = shufflevector <8 x float> %res.i760, <8 x float> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i762 = shufflevector <8 x float> %res.i760, <8 x float> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %313 = fneg <4 x float> %res.i762
  %314 = call <4 x float> @llvm.fma.v4f32(<4 x float> %res.i761, <4 x float> %res.i758, <4 x float> %value_phi553)
  %315 = call <4 x float> @llvm.fma.v4f32(<4 x float> %313, <4 x float> %res.i759, <4 x float> %314)
  %316 = call <4 x float> @llvm.fma.v4f32(<4 x float> %res.i761, <4 x float> %res.i759, <4 x float> %value_phi552)
  %317 = call <4 x float> @llvm.fma.v4f32(<4 x float> %res.i762, <4 x float> %res.i758, <4 x float> %316)
  %.not828.not = icmp eq i64 %value_phi550, %".n::Int64659"
  %318 = add nuw i64 %value_phi550, 1
  br i1 %.not828.not, label %L2504, label %L2466

L2504:                                            ; preds = %L2466, %L2448
  %value_phi559 = phi <4 x float> [ zeroinitializer, %L2448 ], [ %317, %L2466 ]
  %value_phi561 = phi <4 x float> [ zeroinitializer, %L2448 ], [ %315, %L2466 ]
  %"\CE\B2::Complex.unbox563" = load float, ptr %"\CE\B2::Complex", align 4
  %319 = fcmp une float %"\CE\B2::Complex.unbox563", 0.000000e+00
  %"\CE\B2::Complex.im_ptr564" = getelementptr inbounds i8, ptr %"\CE\B2::Complex", i64 4
  %"\CE\B2::Complex.im_ptr564.unbox" = load float, ptr %"\CE\B2::Complex.im_ptr564", align 4
  %320 = fcmp une float %"\CE\B2::Complex.im_ptr564.unbox", 0.000000e+00
  %.not831 = or i1 %319, %320
  %321 = shl i64 %value_phi545, 3
  br i1 %.not831, label %L2517, label %L2536

L2517:                                            ; preds = %L2504
  %322 = getelementptr i8, ptr %181, i64 %321
  %323 = getelementptr i8, ptr %322, i64 -8
  %res.i786 = load <8 x float>, ptr %323, align 4
  %res.i787 = shufflevector <8 x float> %res.i786, <8 x float> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i788 = shufflevector <8 x float> %res.i786, <8 x float> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %324 = insertelement <4 x float> poison, float %"\CE\B2::Complex.unbox563", i64 0
  %res.i789 = shufflevector <4 x float> %324, <4 x float> poison, <4 x i32> zeroinitializer
  %325 = insertelement <4 x float> poison, float %"\CE\B2::Complex.im_ptr564.unbox", i64 0
  %res.i790 = shufflevector <4 x float> %325, <4 x float> poison, <4 x i32> zeroinitializer
  %326 = fneg <4 x float> %res.i790
  %327 = fmul <4 x float> %res.i787, %res.i789
  %328 = call <4 x float> @llvm.fma.v4f32(<4 x float> %326, <4 x float> %res.i788, <4 x float> %327)
  %329 = fmul <4 x float> %res.i788, %res.i789
  %330 = call <4 x float> @llvm.fma.v4f32(<4 x float> %res.i790, <4 x float> %res.i787, <4 x float> %329)
  br label %L2536

L2536:                                            ; preds = %L2517, %L2504
  %value_phi565 = phi <4 x float> [ %328, %L2517 ], [ <float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00>, %L2504 ]
  %value_phi566 = phi <4 x float> [ %330, %L2517 ], [ <float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00>, %L2504 ]
  %331 = load <2 x float>, ptr %"\CE\B1::Complex", align 4
  %res.i763 = shufflevector <2 x float> %331, <2 x float> poison, <4 x i32> zeroinitializer
  %res.i764 = shufflevector <2 x float> %331, <2 x float> poison, <4 x i32> <i32 1, i32 1, i32 1, i32 1>
  %332 = fneg <4 x float> %res.i764
  %333 = call <4 x float> @llvm.fma.v4f32(<4 x float> %332, <4 x float> %value_phi559, <4 x float> %value_phi565)
  %334 = call <4 x float> @llvm.fma.v4f32(<4 x float> %res.i763, <4 x float> %value_phi561, <4 x float> %333)
  %335 = call <4 x float> @llvm.fma.v4f32(<4 x float> %res.i764, <4 x float> %value_phi561, <4 x float> %value_phi566)
  %336 = call <4 x float> @llvm.fma.v4f32(<4 x float> %res.i763, <4 x float> %value_phi559, <4 x float> %335)
  %res.i765 = shufflevector <4 x float> %334, <4 x float> %336, <8 x i32> <i32 0, i32 4, i32 1, i32 5, i32 2, i32 6, i32 3, i32 7>
  %337 = getelementptr i8, ptr %181, i64 %321
  %338 = getelementptr i8, ptr %337, i64 -8
  store <8 x float> %res.i765, ptr %338, align 4
  %339 = add i64 %value_phi545, 4
  br label %L2559

L2559:                                            ; preds = %L2536, %L2443
  %value_phi569 = phi i64 [ %339, %L2536 ], [ %value_phi545, %L2443 ]
  %340 = add i64 %value_phi569, 1
  %.not832 = icmp sgt i64 %340, %"m::Int64"
  br i1 %.not832, label %L2675, label %L2564

L2564:                                            ; preds = %L2559
  %".n::Int64660" = call i64 @llvm.smax.i64(i64 %"n::Int64", i64 0)
  %341 = icmp slt i64 %"n::Int64", 1
  br i1 %341, label %L2620, label %L2582.preheader

L2582.preheader:                                  ; preds = %L2564
  %342 = add i64 %value_phi569, 2305843009213693951
  br label %L2582

L2582:                                            ; preds = %L2582, %L2582.preheader
  %value_phi574 = phi i64 [ %357, %L2582 ], [ 1, %L2582.preheader ]
  %value_phi576 = phi <2 x float> [ %356, %L2582 ], [ zeroinitializer, %L2582.preheader ]
  %value_phi577 = phi <2 x float> [ %354, %L2582 ], [ zeroinitializer, %L2582.preheader ]
  %343 = getelementptr [2 x float], ptr %180, i64 %value_phi574
  %344 = getelementptr [2 x float], ptr %343, i64 -1
  %pointerref579.sroa.0.0.copyload = load float, ptr %344, align 1
  %pointerref579.sroa.2.0..sroa_idx = getelementptr [2 x float], ptr %343, i64 -1, i64 1
  %pointerref579.sroa.2.0.copyload = load float, ptr %pointerref579.sroa.2.0..sroa_idx, align 1
  %345 = insertelement <2 x float> poison, float %pointerref579.sroa.0.0.copyload, i64 0
  %res.i766 = shufflevector <2 x float> %345, <2 x float> poison, <2 x i32> zeroinitializer
  %346 = insertelement <2 x float> poison, float %pointerref579.sroa.2.0.copyload, i64 0
  %res.i767 = shufflevector <2 x float> %346, <2 x float> poison, <2 x i32> zeroinitializer
  %347 = add nuw i64 %value_phi574, 2305843009213693951
  %348 = mul i64 %347, %"A::Array.size.sroa.0.0.copyload"
  %349 = add i64 %342, %348
  %350 = shl i64 %349, 3
  %351 = getelementptr i8, ptr %4, i64 %350
  %res.i768 = load <4 x float>, ptr %351, align 4
  %res.i769 = shufflevector <4 x float> %res.i768, <4 x float> poison, <2 x i32> <i32 0, i32 2>
  %res.i770 = shufflevector <4 x float> %res.i768, <4 x float> poison, <2 x i32> <i32 1, i32 3>
  %352 = fneg <2 x float> %res.i770
  %353 = call <2 x float> @llvm.fma.v2f32(<2 x float> %res.i769, <2 x float> %res.i766, <2 x float> %value_phi577)
  %354 = call <2 x float> @llvm.fma.v2f32(<2 x float> %352, <2 x float> %res.i767, <2 x float> %353)
  %355 = call <2 x float> @llvm.fma.v2f32(<2 x float> %res.i769, <2 x float> %res.i767, <2 x float> %value_phi576)
  %356 = call <2 x float> @llvm.fma.v2f32(<2 x float> %res.i770, <2 x float> %res.i766, <2 x float> %355)
  %.not833.not = icmp eq i64 %value_phi574, %".n::Int64660"
  %357 = add nuw i64 %value_phi574, 1
  br i1 %.not833.not, label %L2620, label %L2582

L2620:                                            ; preds = %L2582, %L2564
  %value_phi583 = phi <2 x float> [ zeroinitializer, %L2564 ], [ %356, %L2582 ]
  %value_phi585 = phi <2 x float> [ zeroinitializer, %L2564 ], [ %354, %L2582 ]
  %"\CE\B2::Complex.unbox587" = load float, ptr %"\CE\B2::Complex", align 4
  %358 = fcmp une float %"\CE\B2::Complex.unbox587", 0.000000e+00
  %"\CE\B2::Complex.im_ptr588" = getelementptr inbounds i8, ptr %"\CE\B2::Complex", i64 4
  %"\CE\B2::Complex.im_ptr588.unbox" = load float, ptr %"\CE\B2::Complex.im_ptr588", align 4
  %359 = fcmp une float %"\CE\B2::Complex.im_ptr588.unbox", 0.000000e+00
  %.not836 = or i1 %358, %359
  %360 = shl i64 %value_phi569, 3
  br i1 %.not836, label %L2633, label %L2652

L2633:                                            ; preds = %L2620
  %361 = getelementptr i8, ptr %181, i64 %360
  %362 = getelementptr i8, ptr %361, i64 -8
  %res.i781 = load <4 x float>, ptr %362, align 4
  %res.i782 = shufflevector <4 x float> %res.i781, <4 x float> poison, <2 x i32> <i32 0, i32 2>
  %res.i783 = shufflevector <4 x float> %res.i781, <4 x float> poison, <2 x i32> <i32 1, i32 3>
  %363 = insertelement <2 x float> poison, float %"\CE\B2::Complex.unbox587", i64 0
  %res.i784 = shufflevector <2 x float> %363, <2 x float> poison, <2 x i32> zeroinitializer
  %364 = insertelement <2 x float> poison, float %"\CE\B2::Complex.im_ptr588.unbox", i64 0
  %res.i785 = shufflevector <2 x float> %364, <2 x float> poison, <2 x i32> zeroinitializer
  %365 = fneg <2 x float> %res.i785
  %366 = fmul <2 x float> %res.i782, %res.i784
  %367 = call <2 x float> @llvm.fma.v2f32(<2 x float> %365, <2 x float> %res.i783, <2 x float> %366)
  %368 = fmul <2 x float> %res.i783, %res.i784
  %369 = call <2 x float> @llvm.fma.v2f32(<2 x float> %res.i785, <2 x float> %res.i782, <2 x float> %368)
  br label %L2652

L2652:                                            ; preds = %L2633, %L2620
  %value_phi589 = phi <2 x float> [ %367, %L2633 ], [ <float -0.000000e+00, float -0.000000e+00>, %L2620 ]
  %value_phi590 = phi <2 x float> [ %369, %L2633 ], [ <float -0.000000e+00, float -0.000000e+00>, %L2620 ]
  %370 = load <2 x float>, ptr %"\CE\B1::Complex", align 4
  %res.i771 = shufflevector <2 x float> %370, <2 x float> poison, <2 x i32> zeroinitializer
  %res.i772 = shufflevector <2 x float> %370, <2 x float> poison, <2 x i32> <i32 1, i32 1>
  %371 = fneg <2 x float> %res.i772
  %372 = call <2 x float> @llvm.fma.v2f32(<2 x float> %371, <2 x float> %value_phi583, <2 x float> %value_phi589)
  %373 = call <2 x float> @llvm.fma.v2f32(<2 x float> %res.i771, <2 x float> %value_phi585, <2 x float> %372)
  %374 = call <2 x float> @llvm.fma.v2f32(<2 x float> %res.i772, <2 x float> %value_phi585, <2 x float> %value_phi590)
  %375 = call <2 x float> @llvm.fma.v2f32(<2 x float> %res.i771, <2 x float> %value_phi583, <2 x float> %374)
  %res.i773 = shufflevector <2 x float> %373, <2 x float> %375, <4 x i32> <i32 0, i32 2, i32 1, i32 3>
  %376 = getelementptr i8, ptr %181, i64 %360
  %377 = getelementptr i8, ptr %376, i64 -8
  store <4 x float> %res.i773, ptr %377, align 4
  %378 = add i64 %value_phi569, 2
  br label %L2675

L2675:                                            ; preds = %L2652, %L2559
  %value_phi593 = phi i64 [ %378, %L2652 ], [ %value_phi569, %L2559 ]
  %.not837 = icmp sgt i64 %value_phi593, %"m::Int64"
  br i1 %.not837, label %L2798, label %L2680

L2680:                                            ; preds = %L2675
  %".n::Int64661" = call i64 @llvm.smax.i64(i64 %"n::Int64", i64 0)
  %379 = icmp slt i64 %"n::Int64", 1
  br i1 %379, label %L2736, label %L2698.preheader

L2698.preheader:                                  ; preds = %L2680
  %380 = add i64 %value_phi593, 2305843009213693951
  br label %L2698

L2698:                                            ; preds = %L2698, %L2698.preheader
  %value_phi598 = phi i64 [ %395, %L2698 ], [ 1, %L2698.preheader ]
  %value_phi600 = phi <1 x float> [ %394, %L2698 ], [ zeroinitializer, %L2698.preheader ]
  %value_phi601 = phi <1 x float> [ %392, %L2698 ], [ zeroinitializer, %L2698.preheader ]
  %381 = getelementptr [2 x float], ptr %180, i64 %value_phi598
  %382 = getelementptr [2 x float], ptr %381, i64 -1
  %pointerref603.sroa.0.0.copyload = load float, ptr %382, align 1
  %pointerref603.sroa.2.0..sroa_idx = getelementptr [2 x float], ptr %381, i64 -1, i64 1
  %pointerref603.sroa.2.0.copyload = load float, ptr %pointerref603.sroa.2.0..sroa_idx, align 1
  %383 = insertelement <1 x float> poison, float %pointerref603.sroa.0.0.copyload, i64 0
  %384 = insertelement <1 x float> poison, float %pointerref603.sroa.2.0.copyload, i64 0
  %385 = add nuw i64 %value_phi598, 2305843009213693951
  %386 = mul i64 %385, %"A::Array.size.sroa.0.0.copyload"
  %387 = add i64 %380, %386
  %388 = shl i64 %387, 3
  %389 = getelementptr i8, ptr %4, i64 %388
  %res.i774 = load <2 x float>, ptr %389, align 4
  %res.i775 = shufflevector <2 x float> %res.i774, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i776 = shufflevector <2 x float> %res.i774, <2 x float> poison, <1 x i32> <i32 1>
  %390 = fneg <1 x float> %res.i776
  %391 = call <1 x float> @llvm.fma.v1f32(<1 x float> %res.i775, <1 x float> %383, <1 x float> %value_phi601)
  %392 = call <1 x float> @llvm.fma.v1f32(<1 x float> %390, <1 x float> %384, <1 x float> %391)
  %393 = call <1 x float> @llvm.fma.v1f32(<1 x float> %res.i775, <1 x float> %384, <1 x float> %value_phi600)
  %394 = call <1 x float> @llvm.fma.v1f32(<1 x float> %res.i776, <1 x float> %383, <1 x float> %393)
  %.not838.not = icmp eq i64 %value_phi598, %".n::Int64661"
  %395 = add nuw i64 %value_phi598, 1
  br i1 %.not838.not, label %L2736, label %L2698

L2736:                                            ; preds = %L2698, %L2680
  %value_phi607 = phi <1 x float> [ zeroinitializer, %L2680 ], [ %394, %L2698 ]
  %value_phi609 = phi <1 x float> [ zeroinitializer, %L2680 ], [ %392, %L2698 ]
  %"\CE\B2::Complex.unbox611" = load float, ptr %"\CE\B2::Complex", align 4
  %396 = fcmp une float %"\CE\B2::Complex.unbox611", 0.000000e+00
  %"\CE\B2::Complex.im_ptr612" = getelementptr inbounds i8, ptr %"\CE\B2::Complex", i64 4
  %"\CE\B2::Complex.im_ptr612.unbox" = load float, ptr %"\CE\B2::Complex.im_ptr612", align 4
  %397 = fcmp une float %"\CE\B2::Complex.im_ptr612.unbox", 0.000000e+00
  %.not841 = or i1 %396, %397
  %398 = shl i64 %value_phi593, 3
  br i1 %.not841, label %L2749, label %L2768

L2749:                                            ; preds = %L2736
  %399 = getelementptr i8, ptr %181, i64 %398
  %400 = getelementptr i8, ptr %399, i64 -8
  %res.i778 = load <2 x float>, ptr %400, align 4
  %res.i779 = shufflevector <2 x float> %res.i778, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i780 = shufflevector <2 x float> %res.i778, <2 x float> poison, <1 x i32> <i32 1>
  %401 = insertelement <1 x float> poison, float %"\CE\B2::Complex.unbox611", i64 0
  %402 = insertelement <1 x float> poison, float %"\CE\B2::Complex.im_ptr612.unbox", i64 0
  %403 = fneg <1 x float> %402
  %404 = fmul <1 x float> %res.i779, %401
  %405 = call <1 x float> @llvm.fma.v1f32(<1 x float> %403, <1 x float> %res.i780, <1 x float> %404)
  %406 = fmul <1 x float> %res.i780, %401
  %407 = call <1 x float> @llvm.fma.v1f32(<1 x float> %402, <1 x float> %res.i779, <1 x float> %406)
  br label %L2768

L2768:                                            ; preds = %L2749, %L2736
  %value_phi613 = phi <1 x float> [ %405, %L2749 ], [ <float -0.000000e+00>, %L2736 ]
  %value_phi614 = phi <1 x float> [ %407, %L2749 ], [ <float -0.000000e+00>, %L2736 ]
  %408 = load <2 x float>, ptr %"\CE\B1::Complex", align 4
  %409 = shufflevector <2 x float> %408, <2 x float> poison, <1 x i32> zeroinitializer
  %410 = shufflevector <2 x float> %408, <2 x float> poison, <1 x i32> <i32 1>
  %411 = fneg <1 x float> %410
  %412 = call <1 x float> @llvm.fma.v1f32(<1 x float> %411, <1 x float> %value_phi607, <1 x float> %value_phi613)
  %413 = call <1 x float> @llvm.fma.v1f32(<1 x float> %409, <1 x float> %value_phi609, <1 x float> %412)
  %414 = call <1 x float> @llvm.fma.v1f32(<1 x float> %410, <1 x float> %value_phi609, <1 x float> %value_phi614)
  %415 = call <1 x float> @llvm.fma.v1f32(<1 x float> %409, <1 x float> %value_phi607, <1 x float> %414)
  %res.i777 = shufflevector <1 x float> %413, <1 x float> %415, <2 x i32> <i32 0, i32 1>
  %416 = getelementptr i8, ptr %181, i64 %398
  %417 = getelementptr i8, ptr %416, i64 -8
  store <2 x float> %res.i777, ptr %417, align 4
  br label %L2798

L2798:                                            ; preds = %L2768, %L2675, %L2011, %L1522
  ret void

pass28.1:                                         ; preds = %pass28.1, %L158
  %value_phi20864 = phi i64 [ %439, %pass28.1 ], [ 1, %L158 ]
  %418 = shl i64 %value_phi20864, 3
  %gep895 = getelementptr i8, ptr %invariant.gep894, i64 %418
  %419 = add i64 %value_phi20864, 2305843009213693951
  %420 = add i64 %value_phi10869, 2305843009213693951
  %421 = mul i64 %420, %"A::Array.size.sroa.0.0.copyload"
  %422 = add i64 %419, %421
  %423 = shl i64 %422, 3
  %424 = getelementptr i8, ptr %4, i64 %423
  %res.i678 = load <32 x float>, ptr %424, align 4
  %res.i680 = shufflevector <32 x float> %res.i678, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %res.i679 = shufflevector <32 x float> %res.i678, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i675 = load <32 x float>, ptr %gep895, align 4
  %res.i677 = shufflevector <32 x float> %res.i675, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %res.i676 = shufflevector <32 x float> %res.i675, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %425 = fneg <16 x float> %res.i680
  %426 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i679, <16 x float> %res.i, <16 x float> %res.i676)
  %427 = call <16 x float> @llvm.fma.v16f32(<16 x float> %425, <16 x float> %res.i673, <16 x float> %426)
  %428 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i679, <16 x float> %res.i673, <16 x float> %res.i677)
  %429 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i680, <16 x float> %res.i, <16 x float> %428)
  %430 = mul i64 %value_phi10869, %"A::Array.size.sroa.0.0.copyload"
  %431 = add i64 %419, %430
  %432 = shl i64 %431, 3
  %433 = getelementptr i8, ptr %4, i64 %432
  %res.i678.1 = load <32 x float>, ptr %433, align 4
  %res.i680.1 = shufflevector <32 x float> %res.i678.1, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %res.i679.1 = shufflevector <32 x float> %res.i678.1, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %434 = fneg <16 x float> %res.i680.1
  %435 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i679.1, <16 x float> %res.i672, <16 x float> %427)
  %436 = call <16 x float> @llvm.fma.v16f32(<16 x float> %434, <16 x float> %res.i674, <16 x float> %435)
  %437 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i679.1, <16 x float> %res.i674, <16 x float> %429)
  %438 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i680.1, <16 x float> %res.i672, <16 x float> %437)
  %res.i681 = shufflevector <16 x float> %436, <16 x float> %438, <32 x i32> <i32 0, i32 16, i32 1, i32 17, i32 2, i32 18, i32 3, i32 19, i32 4, i32 20, i32 5, i32 21, i32 6, i32 22, i32 7, i32 23, i32 8, i32 24, i32 9, i32 25, i32 10, i32 26, i32 11, i32 27, i32 12, i32 28, i32 13, i32 29, i32 14, i32 30, i32 15, i32 31>
  store <32 x float> %res.i681, ptr %gep895, align 4
  %439 = add i64 %value_phi20864, 16
  %440 = add i64 %value_phi20864, 31
  %.not801 = icmp sgt i64 %440, %"m::Int64"
  br i1 %.not801, label %L254.preheader, label %pass28.1

pass480:                                          ; preds = %L2170, %L2132
  %value_phi471 = phi i64 [ 1, %L2132 ], [ %232, %L2170 ]
  %441 = add nsw i64 %value_phi471, -1
  %442 = getelementptr inbounds [1 x <16 x float>], ptr %1, i64 %441
  %443 = getelementptr inbounds [1 x <16 x float>], ptr %0, i64 %441
  %444 = shl i64 %value_phi471, 7
  %445 = shl i64 %value_phi446885, 3
  %446 = add i64 %445, -128
  %447 = add i64 %444, %446
  br i1 %.not815, label %L2151, label %L2170
}
