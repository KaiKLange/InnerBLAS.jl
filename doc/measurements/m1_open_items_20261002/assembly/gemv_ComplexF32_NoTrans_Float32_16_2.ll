; Function Signature: gemv_kernel!(InnerBLAS.Vectorized{16, 2}, InnerBLAS.UnitStride, InnerBLAS.NoTrans, Float32, Array{Base.Complex{Float32}, 2}, Array{Base.Complex{Float32}, 1}, Float32, Array{Base.Complex{Float32}, 1}, Int64, Int64, Nothing)
; Function Attrs: noinline
define void @"julia_gemv_kernel!_9571"(float %"\CE\B1::Float32", ptr noundef nonnull align 8 dereferenceable(32) %"A::Array", ptr noundef nonnull align 8 dereferenceable(24) %"x::Array", float %"\CE\B2::Float32", ptr noundef nonnull align 8 dereferenceable(24) %"y::Array", i64 signext %"m::Int64", i64 signext %"n::Int64") #0 {
top:
  %"\CE\B2::Float32.fr" = freeze float %"\CE\B2::Float32"
  %0 = icmp sgt i64 %"m::Int64", 4611686018427387903
  br i1 %0, label %L4, label %L6

L4:                                               ; preds = %top
  call void @j_throw_vectorized_length_9784(ptr nonnull @"jl_sym#gemv!#9785.jit", i64 signext %"m::Int64") #4
  unreachable

L6:                                               ; preds = %top
  %1 = icmp sgt i64 %"n::Int64", 4611686018427387903
  br i1 %1, label %L9, label %L11

L9:                                               ; preds = %L6
  call void @j_throw_vectorized_length_9784(ptr nonnull @"jl_sym#gemv!#9785.jit", i64 signext %"n::Int64") #4
  unreachable

L11:                                              ; preds = %L6
  %2 = load ptr, ptr %"A::Array", align 8
  %"A::Array.size_ptr" = getelementptr inbounds i8, ptr %"A::Array", i64 16
  %"A::Array.size.sroa.0.0.copyload" = load i64, ptr %"A::Array.size_ptr", align 8
  %3 = shl i64 %"m::Int64", 3
  %4 = mul i64 %3, %"n::Int64"
  %5 = icmp slt i64 %4, 1048576
  %6 = fcmp une float %"\CE\B2::Float32.fr", 0.000000e+00
  %or.cond = or i1 %5, %6
  %7 = load ptr, ptr %"x::Array", align 8
  %8 = load ptr, ptr %"y::Array", align 8
  %.not693748 = icmp slt i64 %"m::Int64", 32
  br i1 %or.cond, label %L1760, label %L25

L25:                                              ; preds = %L11
  br i1 %.not693748, label %L68.preheader, label %L40.preheader

L40.preheader:                                    ; preds = %L40.preheader, %L25
  %indvar = phi i64 [ %indvar.next, %L40.preheader ], [ 0, %L25 ]
  %value_phi723 = phi i64 [ %10, %L40.preheader ], [ 1, %L25 ]
  %9 = shl i64 %indvar, 8
  %scevgep = getelementptr i8, ptr %8, i64 %9
  call void @llvm.memset.p0.i64(ptr noundef nonnull align 4 dereferenceable(256) %scevgep, i8 0, i64 256, i1 false)
  %10 = add i64 %value_phi723, 32
  %11 = add i64 %value_phi723, 63
  %.not = icmp sgt i64 %11, %"m::Int64"
  %indvar.next = add i64 %indvar, 1
  br i1 %.not, label %L68.preheader, label %L40.preheader

L68.preheader:                                    ; preds = %L40.preheader, %L25
  %value_phi.lcssa = phi i64 [ 1, %L25 ], [ %10, %L40.preheader ]
  %12 = add i64 %value_phi.lcssa, 15
  %.not681724 = icmp sgt i64 %12, %"m::Int64"
  br i1 %.not681724, label %L86, label %L73.lr.ph

L73.lr.ph:                                        ; preds = %L68.preheader
  %invariant.gep = getelementptr i8, ptr %8, i64 -8
  br label %L73

L73:                                              ; preds = %L73, %L73.lr.ph
  %value_phi6725 = phi i64 [ %value_phi.lcssa, %L73.lr.ph ], [ %14, %L73 ]
  %13 = shl i64 %value_phi6725, 3
  %gep757 = getelementptr i8, ptr %invariant.gep, i64 %13
  store <32 x float> zeroinitializer, ptr %gep757, align 4
  %14 = add i64 %value_phi6725, 16
  %15 = add i64 %value_phi6725, 31
  %.not681 = icmp sgt i64 %15, %"m::Int64"
  br i1 %.not681, label %L86, label %L73

L86:                                              ; preds = %L73, %L68.preheader
  %value_phi6.lcssa = phi i64 [ %value_phi.lcssa, %L68.preheader ], [ %14, %L73 ]
  %16 = add nsw i64 %"m::Int64", 1
  %17 = sub i64 %16, %value_phi6.lcssa
  %18 = icmp slt i64 %17, 8
  br i1 %18, label %L102, label %L90

L90:                                              ; preds = %L86
  %19 = shl i64 %value_phi6.lcssa, 3
  %20 = getelementptr i8, ptr %8, i64 %19
  %21 = getelementptr i8, ptr %20, i64 -8
  store <16 x float> zeroinitializer, ptr %21, align 4
  %22 = add i64 %value_phi6.lcssa, 8
  %23 = sub i64 %"m::Int64", %value_phi6.lcssa
  %.pre791 = add i64 %23, -7
  br label %L102

L102:                                             ; preds = %L90, %L86
  %.pre-phi = phi i64 [ %17, %L86 ], [ %.pre791, %L90 ]
  %value_phi7 = phi i64 [ %value_phi6.lcssa, %L86 ], [ %22, %L90 ]
  %24 = icmp slt i64 %.pre-phi, 4
  br i1 %24, label %L119, label %L107

L107:                                             ; preds = %L102
  %25 = shl i64 %value_phi7, 3
  %26 = getelementptr i8, ptr %8, i64 %25
  %27 = getelementptr i8, ptr %26, i64 -8
  store <8 x float> zeroinitializer, ptr %27, align 4
  %28 = add i64 %value_phi7, 4
  %29 = sub i64 %"m::Int64", %value_phi7
  %.pre793 = add i64 %29, -3
  br label %L119

L119:                                             ; preds = %L107, %L102
  %.pre-phi794 = phi i64 [ %.pre-phi, %L102 ], [ %.pre793, %L107 ]
  %value_phi8 = phi i64 [ %value_phi7, %L102 ], [ %28, %L107 ]
  %30 = icmp slt i64 %.pre-phi794, 2
  br i1 %30, label %L136, label %L124

L124:                                             ; preds = %L119
  %31 = shl i64 %value_phi8, 3
  %32 = getelementptr i8, ptr %8, i64 %31
  %33 = getelementptr i8, ptr %32, i64 -8
  store <4 x float> zeroinitializer, ptr %33, align 4
  %34 = add i64 %value_phi8, 2
  br label %L136

L136:                                             ; preds = %L124, %L119
  %value_phi9 = phi i64 [ %34, %L124 ], [ %value_phi8, %L119 ]
  %35 = sub i64 %"m::Int64", %value_phi9
  %36 = icmp ugt i64 %35, 9223372036854775806
  br i1 %36, label %L148, label %L141

L141:                                             ; preds = %L136
  %pointerset_idx = shl i64 %value_phi9, 3
  %37 = getelementptr i8, ptr %8, i64 %pointerset_idx
  %pointerset_ptr = getelementptr i8, ptr %37, i64 -8
  store i64 0, ptr %pointerset_ptr, align 1
  br label %L148

L148:                                             ; preds = %L141, %L136
  %.not682732 = icmp slt i64 %"n::Int64", 2
  br i1 %.not682732, label %L765.preheader, label %L154.lr.ph

L154.lr.ph:                                       ; preds = %L148
  %.not683727 = icmp slt i64 %"m::Int64", 16
  %invariant.gep758 = getelementptr i8, ptr %8, i64 -8
  br label %L154

L765.preheader:                                   ; preds = %L763, %L148
  %value_phi10.lcssa = phi i64 [ 1, %L148 ], [ %68, %L763 ]
  %.not687740 = icmp sgt i64 %value_phi10.lcssa, %"n::Int64"
  br i1 %.not687740, label %L1326.preheader, label %L768.lr.ph

L768.lr.ph:                                       ; preds = %L765.preheader
  %.not688735 = icmp slt i64 %"m::Int64", 16
  %invariant.gep767 = getelementptr i8, ptr %8, i64 -8
  br label %L768

L154:                                             ; preds = %L763, %L154.lr.ph
  %value_phi10733 = phi i64 [ 1, %L154.lr.ph ], [ %68, %L763 ]
  %38 = getelementptr [2 x float], ptr %7, i64 %value_phi10733
  %39 = getelementptr [2 x float], ptr %38, i64 -1
  %pointerref.sroa.0.0.copyload = load float, ptr %39, align 1
  %40 = insertelement <16 x float> poison, float %pointerref.sroa.0.0.copyload, i64 0
  %res.i = shufflevector <16 x float> %40, <16 x float> poison, <16 x i32> zeroinitializer
  %pointerref12.sroa.0.0.copyload = load float, ptr %38, align 1
  %41 = insertelement <16 x float> poison, float %pointerref12.sroa.0.0.copyload, i64 0
  %res.i556 = shufflevector <16 x float> %41, <16 x float> poison, <16 x i32> zeroinitializer
  %pointerref15.sroa.1.0..sroa_idx = getelementptr [2 x float], ptr %38, i64 -1, i64 1
  %pointerref15.sroa.1.0.copyload = load float, ptr %pointerref15.sroa.1.0..sroa_idx, align 1
  %42 = insertelement <16 x float> poison, float %pointerref15.sroa.1.0.copyload, i64 0
  %res.i557 = shufflevector <16 x float> %42, <16 x float> poison, <16 x i32> zeroinitializer
  %pointerref17.sroa.1.0..sroa_idx = getelementptr [2 x float], ptr %7, i64 %value_phi10733, i64 1
  %pointerref17.sroa.1.0.copyload = load float, ptr %pointerref17.sroa.1.0..sroa_idx, align 1
  %43 = insertelement <16 x float> poison, float %pointerref17.sroa.1.0.copyload, i64 0
  %res.i558 = shufflevector <16 x float> %43, <16 x float> poison, <16 x i32> zeroinitializer
  br i1 %.not683727, label %L250.preheader, label %pass28.1

L250.preheader:                                   ; preds = %pass28.1, %L154
  %value_phi20.lcssa = phi i64 [ 1, %L154 ], [ %365, %pass28.1 ]
  %.not685730 = icmp sgt i64 %value_phi20.lcssa, %"m::Int64"
  br i1 %.not685730, label %L763, label %L759

L759:                                             ; preds = %L759, %L250.preheader
  %value_phi35731 = phi i64 [ %67, %L759 ], [ %value_phi20.lcssa, %L250.preheader ]
  %44 = add i64 %value_phi35731, 2305843009213693951
  %45 = mul i64 %value_phi10733, %"A::Array.size.sroa.0.0.copyload"
  %46 = add i64 %44, %45
  %47 = shl i64 %46, 3
  %48 = getelementptr i8, ptr %2, i64 %47
  %pointerref40.sroa.5.0..sroa_idx.1 = getelementptr inbounds i8, ptr %48, i64 4
  %pointerref40.sroa.5.0.copyload.1 = load float, ptr %pointerref40.sroa.5.0..sroa_idx.1, align 1
  %pointerref42.sroa.0.0.copyload.1 = load float, ptr %38, align 1
  %pointerref40.sroa.0.0.copyload.1 = load float, ptr %48, align 1
  %pointerref42.sroa.5.0.copyload.1 = load float, ptr %pointerref17.sroa.1.0..sroa_idx, align 1
  %49 = add i64 %value_phi10733, 2305843009213693951
  %50 = mul i64 %49, %"A::Array.size.sroa.0.0.copyload"
  %51 = add i64 %44, %50
  %52 = shl i64 %51, 3
  %53 = getelementptr i8, ptr %2, i64 %52
  %pointerref40.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %53, i64 4
  %pointerref40.sroa.5.0.copyload = load float, ptr %pointerref40.sroa.5.0..sroa_idx, align 1
  %pointerref42.sroa.0.0.copyload = load float, ptr %39, align 1
  %pointerref40.sroa.0.0.copyload = load float, ptr %53, align 1
  %pointerref42.sroa.5.0.copyload = load float, ptr %pointerref15.sroa.1.0..sroa_idx, align 1
  %gep761 = getelementptr [2 x float], ptr %invariant.gep758, i64 %value_phi35731
  %54 = load i64, ptr %gep761, align 1
  %.sroa.0.sroa.6.0.extract.shift = lshr i64 %54, 32
  %.sroa.0.sroa.6.0.extract.trunc = trunc i64 %.sroa.0.sroa.6.0.extract.shift to i32
  %55 = bitcast i32 %.sroa.0.sroa.6.0.extract.trunc to float
  %56 = call float @llvm.fma.f32(float %pointerref40.sroa.0.0.copyload, float %pointerref42.sroa.5.0.copyload, float %55)
  %57 = call float @llvm.fma.f32(float %pointerref40.sroa.5.0.copyload, float %pointerref42.sroa.0.0.copyload, float %56)
  %58 = call float @llvm.fma.f32(float %pointerref40.sroa.0.0.copyload.1, float %pointerref42.sroa.5.0.copyload.1, float %57)
  %59 = call float @llvm.fma.f32(float %pointerref40.sroa.5.0.copyload.1, float %pointerref42.sroa.0.0.copyload.1, float %58)
  %60 = fneg float %pointerref40.sroa.5.0.copyload.1
  %61 = fneg float %pointerref40.sroa.5.0.copyload
  %.sroa.0.sroa.0.0.extract.trunc = trunc i64 %54 to i32
  %62 = bitcast i32 %.sroa.0.sroa.0.0.extract.trunc to float
  %63 = call float @llvm.fma.f32(float %pointerref40.sroa.0.0.copyload, float %pointerref42.sroa.0.0.copyload, float %62)
  %64 = call float @llvm.fma.f32(float %61, float %pointerref42.sroa.5.0.copyload, float %63)
  %65 = call float @llvm.fma.f32(float %pointerref40.sroa.0.0.copyload.1, float %pointerref42.sroa.0.0.copyload.1, float %64)
  %66 = call float @llvm.fma.f32(float %60, float %pointerref42.sroa.5.0.copyload.1, float %65)
  %pointerset_idx55 = shl i64 %value_phi35731, 3
  %gep763 = getelementptr i8, ptr %invariant.gep758, i64 %pointerset_idx55
  store float %66, ptr %gep763, align 1
  %gep763.sroa_idx = getelementptr inbounds i8, ptr %gep763, i64 4
  store float %59, ptr %gep763.sroa_idx, align 1
  %67 = add i64 %value_phi35731, 1
  %.not685 = icmp sgt i64 %67, %"m::Int64"
  br i1 %.not685, label %L763, label %L759

L763:                                             ; preds = %L759, %L250.preheader
  %68 = add i64 %value_phi10733, 2
  %69 = add i64 %value_phi10733, 3
  %.not682 = icmp sgt i64 %69, %"n::Int64"
  br i1 %.not682, label %L765.preheader, label %L154

L1326.preheader:                                  ; preds = %L1323, %L765.preheader
  br i1 %.not693748, label %L1373.preheader, label %L1332.preheader.lr.ph

L1332.preheader.lr.ph:                            ; preds = %L1326.preheader
  %invariant.gep769 = getelementptr i8, ptr %8, i64 -8
  %70 = insertelement <16 x float> poison, float %"\CE\B1::Float32", i64 0
  %res.i578 = shufflevector <16 x float> %70, <16 x float> poison, <16 x i32> zeroinitializer
  br label %L1332.preheader

L768:                                             ; preds = %L1323, %L768.lr.ph
  %value_phi167741 = phi i64 [ %value_phi10.lcssa, %L768.lr.ph ], [ %104, %L1323 ]
  %71 = getelementptr [2 x float], ptr %7, i64 %value_phi167741
  %72 = getelementptr [2 x float], ptr %71, i64 -1
  %pointerref169.sroa.0.0.copyload = load float, ptr %72, align 1
  %73 = insertelement <16 x float> poison, float %pointerref169.sroa.0.0.copyload, i64 0
  %res.i566 = shufflevector <16 x float> %73, <16 x float> poison, <16 x i32> zeroinitializer
  %pointerref171.sroa.1.0..sroa_idx = getelementptr [2 x float], ptr %71, i64 -1, i64 1
  %pointerref171.sroa.1.0.copyload = load float, ptr %pointerref171.sroa.1.0..sroa_idx, align 1
  %74 = insertelement <16 x float> poison, float %pointerref171.sroa.1.0.copyload, i64 0
  %res.i567 = shufflevector <16 x float> %74, <16 x float> poison, <16 x i32> zeroinitializer
  br i1 %.not688735, label %L824.preheader, label %L783.lr.ph

L783.lr.ph:                                       ; preds = %L768
  %75 = add i64 %value_phi167741, 2305843009213693951
  %76 = mul i64 %75, %"A::Array.size.sroa.0.0.copyload"
  %77 = add i64 %76, 2305843009213693951
  br label %L783

L824.preheader:                                   ; preds = %L783, %L768
  %value_phi172.lcssa = phi i64 [ 1, %L768 ], [ %90, %L783 ]
  %.not689738 = icmp sgt i64 %value_phi172.lcssa, %"m::Int64"
  br i1 %.not689738, label %L1323, label %L1317.lr.ph

L1317.lr.ph:                                      ; preds = %L824.preheader
  %78 = add i64 %value_phi167741, 2305843009213693951
  %79 = mul i64 %78, %"A::Array.size.sroa.0.0.copyload"
  %80 = add i64 %79, 2305843009213693951
  br label %L1317

L783:                                             ; preds = %L783, %L783.lr.ph
  %value_phi172736 = phi i64 [ 1, %L783.lr.ph ], [ %90, %L783 ]
  %81 = shl i64 %value_phi172736, 3
  %gep768 = getelementptr i8, ptr %invariant.gep767, i64 %81
  %res.i568 = load <32 x float>, ptr %gep768, align 4
  %res.i569 = shufflevector <32 x float> %res.i568, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i570 = shufflevector <32 x float> %res.i568, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %82 = add i64 %77, %value_phi172736
  %83 = shl i64 %82, 3
  %84 = getelementptr i8, ptr %2, i64 %83
  %res.i571 = load <32 x float>, ptr %84, align 4
  %res.i572 = shufflevector <32 x float> %res.i571, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i573 = shufflevector <32 x float> %res.i571, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %85 = fneg <16 x float> %res.i573
  %86 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i572, <16 x float> %res.i566, <16 x float> %res.i569)
  %87 = call <16 x float> @llvm.fma.v16f32(<16 x float> %85, <16 x float> %res.i567, <16 x float> %86)
  %88 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i572, <16 x float> %res.i567, <16 x float> %res.i570)
  %89 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i573, <16 x float> %res.i566, <16 x float> %88)
  %res.i574 = shufflevector <16 x float> %87, <16 x float> %89, <32 x i32> <i32 0, i32 16, i32 1, i32 17, i32 2, i32 18, i32 3, i32 19, i32 4, i32 20, i32 5, i32 21, i32 6, i32 22, i32 7, i32 23, i32 8, i32 24, i32 9, i32 25, i32 10, i32 26, i32 11, i32 27, i32 12, i32 28, i32 13, i32 29, i32 14, i32 30, i32 15, i32 31>
  store <32 x float> %res.i574, ptr %gep768, align 4
  %90 = add i64 %value_phi172736, 16
  %91 = add i64 %value_phi172736, 31
  %.not688 = icmp sgt i64 %91, %"m::Int64"
  br i1 %.not688, label %L824.preheader, label %L783

L1317:                                            ; preds = %L1317, %L1317.lr.ph
  %value_phi173739 = phi i64 [ %value_phi172.lcssa, %L1317.lr.ph ], [ %103, %L1317 ]
  %92 = getelementptr [2 x float], ptr %8, i64 %value_phi173739
  %pointerref175.sroa.6.0..sroa_idx = getelementptr [2 x float], ptr %92, i64 -1, i64 1
  %pointerref175.sroa.6.0.copyload = load float, ptr %pointerref175.sroa.6.0..sroa_idx, align 1
  %93 = add i64 %80, %value_phi173739
  %94 = shl i64 %93, 3
  %95 = getelementptr i8, ptr %2, i64 %94
  %pointerref176.sroa.0.0.copyload = load float, ptr %95, align 1
  %pointerref176.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %95, i64 4
  %pointerref176.sroa.5.0.copyload = load float, ptr %pointerref176.sroa.5.0..sroa_idx, align 1
  %pointerref178.sroa.0.0.copyload = load float, ptr %72, align 1
  %pointerref178.sroa.5.0.copyload = load float, ptr %pointerref171.sroa.1.0..sroa_idx, align 1
  %96 = fneg float %pointerref176.sroa.5.0.copyload
  %97 = getelementptr [2 x float], ptr %92, i64 -1
  %pointerref175.sroa.0.0.copyload = load float, ptr %97, align 1
  %98 = call float @llvm.fma.f32(float %pointerref176.sroa.0.0.copyload, float %pointerref178.sroa.0.0.copyload, float %pointerref175.sroa.0.0.copyload)
  %99 = call float @llvm.fma.f32(float %96, float %pointerref178.sroa.5.0.copyload, float %98)
  %100 = call float @llvm.fma.f32(float %pointerref176.sroa.0.0.copyload, float %pointerref178.sroa.5.0.copyload, float %pointerref175.sroa.6.0.copyload)
  %101 = call float @llvm.fma.f32(float %pointerref176.sroa.5.0.copyload, float %pointerref178.sroa.0.0.copyload, float %100)
  %pointerset_idx188 = shl i64 %value_phi173739, 3
  %102 = getelementptr i8, ptr %8, i64 %pointerset_idx188
  %pointerset_ptr190 = getelementptr i8, ptr %102, i64 -8
  store float %99, ptr %pointerset_ptr190, align 1
  %"new::Complex187.sroa.2.0.pointerset_ptr190.sroa_idx" = getelementptr i8, ptr %102, i64 -4
  store float %101, ptr %"new::Complex187.sroa.2.0.pointerset_ptr190.sroa_idx", align 1
  %103 = add i64 %value_phi173739, 1
  %.not689 = icmp sgt i64 %103, %"m::Int64"
  br i1 %.not689, label %L1323, label %L1317

L1323:                                            ; preds = %L1317, %L824.preheader
  %104 = add i64 %value_phi167741, 1
  %.not687 = icmp sgt i64 %104, %"n::Int64"
  br i1 %.not687, label %L1326.preheader, label %L768

L1332.preheader:                                  ; preds = %L1332.preheader, %L1332.preheader.lr.ph
  %value_phi302743 = phi i64 [ 1, %L1332.preheader.lr.ph ], [ %110, %L1332.preheader ]
  %105 = shl i64 %value_phi302743, 3
  %gep770 = getelementptr i8, ptr %invariant.gep769, i64 %105
  %res.i575 = load <32 x float>, ptr %gep770, align 4
  %res.i576 = shufflevector <32 x float> %res.i575, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i577 = shufflevector <32 x float> %res.i575, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %106 = fmul <16 x float> %res.i578, %res.i576
  %107 = fmul <16 x float> %res.i578, %res.i577
  %res.i580 = shufflevector <16 x float> %106, <16 x float> %107, <32 x i32> <i32 0, i32 16, i32 1, i32 17, i32 2, i32 18, i32 3, i32 19, i32 4, i32 20, i32 5, i32 21, i32 6, i32 22, i32 7, i32 23, i32 8, i32 24, i32 9, i32 25, i32 10, i32 26, i32 11, i32 27, i32 12, i32 28, i32 13, i32 29, i32 14, i32 30, i32 15, i32 31>
  store <32 x float> %res.i580, ptr %gep770, align 4
  %gep770.1 = getelementptr i8, ptr %gep770, i64 128
  %res.i575.1 = load <32 x float>, ptr %gep770.1, align 4
  %res.i576.1 = shufflevector <32 x float> %res.i575.1, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i577.1 = shufflevector <32 x float> %res.i575.1, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %108 = fmul <16 x float> %res.i578, %res.i576.1
  %109 = fmul <16 x float> %res.i578, %res.i577.1
  %res.i580.1 = shufflevector <16 x float> %108, <16 x float> %109, <32 x i32> <i32 0, i32 16, i32 1, i32 17, i32 2, i32 18, i32 3, i32 19, i32 4, i32 20, i32 5, i32 21, i32 6, i32 22, i32 7, i32 23, i32 8, i32 24, i32 9, i32 25, i32 10, i32 26, i32 11, i32 27, i32 12, i32 28, i32 13, i32 29, i32 14, i32 30, i32 15, i32 31>
  store <32 x float> %res.i580.1, ptr %gep770.1, align 4
  %110 = add i64 %value_phi302743, 32
  %111 = add i64 %value_phi302743, 63
  %.not690 = icmp sgt i64 %111, %"m::Int64"
  br i1 %.not690, label %L1373.preheader, label %L1332.preheader

L1373.preheader:                                  ; preds = %L1332.preheader, %L1326.preheader
  %value_phi302.lcssa = phi i64 [ 1, %L1326.preheader ], [ %110, %L1332.preheader ]
  %112 = add i64 %value_phi302.lcssa, 15
  %.not692745 = icmp sgt i64 %112, %"m::Int64"
  br i1 %.not692745, label %L1404, label %L1378.lr.ph

L1378.lr.ph:                                      ; preds = %L1373.preheader
  %invariant.gep771 = getelementptr i8, ptr %8, i64 -8
  %113 = insertelement <16 x float> poison, float %"\CE\B1::Float32", i64 0
  %res.i584 = shufflevector <16 x float> %113, <16 x float> poison, <16 x i32> zeroinitializer
  br label %L1378

L1378:                                            ; preds = %L1378, %L1378.lr.ph
  %value_phi308746 = phi i64 [ %value_phi302.lcssa, %L1378.lr.ph ], [ %117, %L1378 ]
  %114 = shl i64 %value_phi308746, 3
  %gep772 = getelementptr i8, ptr %invariant.gep771, i64 %114
  %res.i581 = load <32 x float>, ptr %gep772, align 4
  %res.i582 = shufflevector <32 x float> %res.i581, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i583 = shufflevector <32 x float> %res.i581, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %115 = fmul <16 x float> %res.i584, %res.i582
  %116 = fmul <16 x float> %res.i584, %res.i583
  %res.i586 = shufflevector <16 x float> %115, <16 x float> %116, <32 x i32> <i32 0, i32 16, i32 1, i32 17, i32 2, i32 18, i32 3, i32 19, i32 4, i32 20, i32 5, i32 21, i32 6, i32 22, i32 7, i32 23, i32 8, i32 24, i32 9, i32 25, i32 10, i32 26, i32 11, i32 27, i32 12, i32 28, i32 13, i32 29, i32 14, i32 30, i32 15, i32 31>
  store <32 x float> %res.i586, ptr %gep772, align 4
  %117 = add i64 %value_phi308746, 16
  %118 = add i64 %value_phi308746, 31
  %.not692 = icmp sgt i64 %118, %"m::Int64"
  br i1 %.not692, label %L1404, label %L1378

L1404:                                            ; preds = %L1378, %L1373.preheader
  %value_phi308.lcssa = phi i64 [ %value_phi302.lcssa, %L1373.preheader ], [ %117, %L1378 ]
  %119 = sub i64 %16, %value_phi308.lcssa
  %120 = icmp slt i64 %119, 8
  br i1 %120, label %L1433, label %L1408

L1408:                                            ; preds = %L1404
  %121 = shl i64 %value_phi308.lcssa, 3
  %122 = getelementptr i8, ptr %8, i64 %121
  %123 = getelementptr i8, ptr %122, i64 -8
  %res.i587 = load <16 x float>, ptr %123, align 4
  %res.i588 = shufflevector <16 x float> %res.i587, <16 x float> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i589 = shufflevector <16 x float> %res.i587, <16 x float> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %124 = insertelement <8 x float> poison, float %"\CE\B1::Float32", i64 0
  %res.i590 = shufflevector <8 x float> %124, <8 x float> poison, <8 x i32> zeroinitializer
  %125 = fmul <8 x float> %res.i590, %res.i588
  %126 = fmul <8 x float> %res.i590, %res.i589
  %res.i592 = shufflevector <8 x float> %125, <8 x float> %126, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  store <16 x float> %res.i592, ptr %123, align 4
  %127 = add i64 %value_phi308.lcssa, 8
  %128 = sub i64 %"m::Int64", %value_phi308.lcssa
  %.pre796 = add i64 %128, -7
  br label %L1433

L1433:                                            ; preds = %L1408, %L1404
  %.pre-phi797 = phi i64 [ %119, %L1404 ], [ %.pre796, %L1408 ]
  %value_phi309 = phi i64 [ %value_phi308.lcssa, %L1404 ], [ %127, %L1408 ]
  %129 = icmp slt i64 %.pre-phi797, 4
  br i1 %129, label %L1463, label %L1438

L1438:                                            ; preds = %L1433
  %130 = shl i64 %value_phi309, 3
  %131 = getelementptr i8, ptr %8, i64 %130
  %132 = getelementptr i8, ptr %131, i64 -8
  %res.i593 = load <8 x float>, ptr %132, align 4
  %res.i594 = shufflevector <8 x float> %res.i593, <8 x float> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i595 = shufflevector <8 x float> %res.i593, <8 x float> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %133 = insertelement <4 x float> poison, float %"\CE\B1::Float32", i64 0
  %res.i596 = shufflevector <4 x float> %133, <4 x float> poison, <4 x i32> zeroinitializer
  %134 = fmul <4 x float> %res.i596, %res.i594
  %135 = fmul <4 x float> %res.i596, %res.i595
  %res.i598 = shufflevector <4 x float> %134, <4 x float> %135, <8 x i32> <i32 0, i32 4, i32 1, i32 5, i32 2, i32 6, i32 3, i32 7>
  store <8 x float> %res.i598, ptr %132, align 4
  %136 = add i64 %value_phi309, 4
  %137 = sub i64 %"m::Int64", %value_phi309
  %.pre799 = add i64 %137, -3
  br label %L1463

L1463:                                            ; preds = %L1438, %L1433
  %.pre-phi800 = phi i64 [ %.pre-phi797, %L1433 ], [ %.pre799, %L1438 ]
  %value_phi310 = phi i64 [ %value_phi309, %L1433 ], [ %136, %L1438 ]
  %138 = icmp slt i64 %.pre-phi800, 2
  br i1 %138, label %L1493, label %L1468

L1468:                                            ; preds = %L1463
  %139 = shl i64 %value_phi310, 3
  %140 = getelementptr i8, ptr %8, i64 %139
  %141 = getelementptr i8, ptr %140, i64 -8
  %res.i599 = load <4 x float>, ptr %141, align 4
  %res.i600 = shufflevector <4 x float> %res.i599, <4 x float> poison, <2 x i32> <i32 0, i32 2>
  %res.i601 = shufflevector <4 x float> %res.i599, <4 x float> poison, <2 x i32> <i32 1, i32 3>
  %142 = insertelement <2 x float> poison, float %"\CE\B1::Float32", i64 0
  %res.i602 = shufflevector <2 x float> %142, <2 x float> poison, <2 x i32> zeroinitializer
  %143 = fmul <2 x float> %res.i602, %res.i600
  %144 = fmul <2 x float> %res.i602, %res.i601
  %res.i604 = shufflevector <2 x float> %143, <2 x float> %144, <4 x i32> <i32 0, i32 2, i32 1, i32 3>
  store <4 x float> %res.i604, ptr %141, align 4
  %145 = add i64 %value_phi310, 2
  br label %L1493

L1493:                                            ; preds = %L1468, %L1463
  %value_phi311 = phi i64 [ %145, %L1468 ], [ %value_phi310, %L1463 ]
  %146 = sub i64 %"m::Int64", %value_phi311
  %147 = icmp ugt i64 %146, 9223372036854775806
  br i1 %147, label %L2436, label %L1745

L1745:                                            ; preds = %L1493
  %148 = getelementptr [2 x float], ptr %8, i64 %value_phi311
  %149 = getelementptr [2 x float], ptr %148, i64 -1
  %pointerset_idx319 = shl i64 %value_phi311, 3
  %150 = getelementptr i8, ptr %8, i64 %pointerset_idx319
  %pointerset_ptr321 = getelementptr i8, ptr %150, i64 -8
  %151 = load <2 x float>, ptr %149, align 1
  %152 = insertelement <2 x float> poison, float %"\CE\B1::Float32", i64 0
  %153 = shufflevector <2 x float> %152, <2 x float> poison, <2 x i32> zeroinitializer
  %154 = fmul <2 x float> %151, %153
  store <2 x float> %154, ptr %pointerset_ptr321, align 1
  br label %L2436

L1760:                                            ; preds = %L11
  br i1 %.not693748, label %L1928.preheader, label %L1776.lr.ph

L1776.lr.ph:                                      ; preds = %L1760
  %155 = icmp slt i64 %"n::Int64", 1
  %invariant.gep777 = getelementptr i8, ptr %8, i64 -8
  %156 = insertelement <16 x float> poison, float %"\CE\B2::Float32.fr", i64 0
  %res.i619 = shufflevector <16 x float> %156, <16 x float> poison, <16 x i32> zeroinitializer
  %157 = insertelement <16 x float> poison, float %"\CE\B1::Float32", i64 0
  %res.i613 = shufflevector <16 x float> %157, <16 x float> poison, <16 x i32> zeroinitializer
  br label %L1776

L1928.preheader:                                  ; preds = %L1925, %L1760
  %value_phi377.lcssa = phi i64 [ 1, %L1760 ], [ %201, %L1925 ]
  %158 = add i64 %value_phi377.lcssa, 15
  %.not696751 = icmp sgt i64 %158, %"m::Int64"
  br i1 %.not696751, label %L2030, label %L1933.lr.ph

L1933.lr.ph:                                      ; preds = %L1928.preheader
  %".n::Int64541" = call i64 @llvm.smax.i64(i64 %"n::Int64", i64 0)
  %159 = icmp slt i64 %"n::Int64", 1
  %invariant.gep781 = getelementptr i8, ptr %8, i64 -8
  %160 = insertelement <16 x float> poison, float %"\CE\B2::Float32.fr", i64 0
  %res.i632 = shufflevector <16 x float> %160, <16 x float> poison, <16 x i32> zeroinitializer
  %161 = insertelement <16 x float> poison, float %"\CE\B1::Float32", i64 0
  %res.i626 = shufflevector <16 x float> %161, <16 x float> poison, <16 x i32> zeroinitializer
  br label %L1933

L1776:                                            ; preds = %L1925, %L1776.lr.ph
  %value_phi377749 = phi i64 [ 1, %L1776.lr.ph ], [ %201, %L1925 ]
  br i1 %155, label %L1866, label %L1802.preheader

L1802.preheader:                                  ; preds = %L1776
  %162 = add i64 %value_phi377749, 2305843009213693951
  %163 = add nuw nsw i64 %value_phi377749, 15
  br label %L1802

L1802:                                            ; preds = %L1802, %L1802.preheader
  %value_phi386 = phi i64 [ %186, %L1802 ], [ 1, %L1802.preheader ]
  %value_phi388 = phi <16 x float> [ %177, %L1802 ], [ zeroinitializer, %L1802.preheader ]
  %value_phi389 = phi <16 x float> [ %185, %L1802 ], [ zeroinitializer, %L1802.preheader ]
  %value_phi390 = phi <16 x float> [ %175, %L1802 ], [ zeroinitializer, %L1802.preheader ]
  %value_phi391 = phi <16 x float> [ %183, %L1802 ], [ zeroinitializer, %L1802.preheader ]
  %164 = getelementptr [2 x float], ptr %7, i64 %value_phi386
  %165 = getelementptr [2 x float], ptr %164, i64 -1
  %pointerref393.sroa.0.0.copyload = load float, ptr %165, align 1
  %pointerref393.sroa.2.0..sroa_idx = getelementptr [2 x float], ptr %164, i64 -1, i64 1
  %pointerref393.sroa.2.0.copyload = load float, ptr %pointerref393.sroa.2.0..sroa_idx, align 1
  %166 = insertelement <16 x float> poison, float %pointerref393.sroa.0.0.copyload, i64 0
  %res.i605 = shufflevector <16 x float> %166, <16 x float> poison, <16 x i32> zeroinitializer
  %167 = insertelement <16 x float> poison, float %pointerref393.sroa.2.0.copyload, i64 0
  %res.i606 = shufflevector <16 x float> %167, <16 x float> poison, <16 x i32> zeroinitializer
  %168 = add nuw nsw i64 %value_phi386, 2305843009213693951
  %169 = mul i64 %168, %"A::Array.size.sroa.0.0.copyload"
  %170 = add i64 %162, %169
  %171 = shl i64 %170, 3
  %172 = getelementptr i8, ptr %2, i64 %171
  %res.i607 = load <32 x float>, ptr %172, align 4
  %res.i608 = shufflevector <32 x float> %res.i607, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i609 = shufflevector <32 x float> %res.i607, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %173 = fneg <16 x float> %res.i609
  %174 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i608, <16 x float> %res.i605, <16 x float> %value_phi390)
  %175 = call <16 x float> @llvm.fma.v16f32(<16 x float> %173, <16 x float> %res.i606, <16 x float> %174)
  %176 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i608, <16 x float> %res.i606, <16 x float> %value_phi388)
  %177 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i609, <16 x float> %res.i605, <16 x float> %176)
  %178 = add i64 %163, %169
  %179 = shl i64 %178, 3
  %180 = getelementptr i8, ptr %2, i64 %179
  %res.i610 = load <32 x float>, ptr %180, align 4
  %res.i611 = shufflevector <32 x float> %res.i610, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i612 = shufflevector <32 x float> %res.i610, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %181 = fneg <16 x float> %res.i612
  %182 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i611, <16 x float> %res.i605, <16 x float> %value_phi391)
  %183 = call <16 x float> @llvm.fma.v16f32(<16 x float> %181, <16 x float> %res.i606, <16 x float> %182)
  %184 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i611, <16 x float> %res.i606, <16 x float> %value_phi389)
  %185 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i612, <16 x float> %res.i605, <16 x float> %184)
  %.not694.not = icmp eq i64 %value_phi386, %"n::Int64"
  %186 = add nuw nsw i64 %value_phi386, 1
  br i1 %.not694.not, label %L1866, label %L1802

L1866:                                            ; preds = %L1802, %L1776
  %.unbox414.us = phi <16 x float> [ zeroinitializer, %L1776 ], [ %175, %L1802 ]
  %.unbox414.us.1 = phi <16 x float> [ zeroinitializer, %L1776 ], [ %183, %L1802 ]
  %.unbox415.us.1 = phi <16 x float> [ zeroinitializer, %L1776 ], [ %185, %L1802 ]
  %.unbox415.us = phi <16 x float> [ zeroinitializer, %L1776 ], [ %177, %L1802 ]
  %187 = shl i64 %value_phi377749, 3
  %188 = getelementptr i8, ptr %invariant.gep777, i64 %187
  %gep778.us.1 = getelementptr i8, ptr %188, i64 128
  br i1 %6, label %pass411.us.1, label %pass411.1

pass411.us.1:                                     ; preds = %L1866
  %res.i616.us = load <32 x float>, ptr %188, align 4
  %res.i617.us = shufflevector <32 x float> %res.i616.us, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i618.us = shufflevector <32 x float> %res.i616.us, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %189 = fmul <16 x float> %res.i619, %res.i617.us
  %190 = fmul <16 x float> %res.i619, %res.i618.us
  %191 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i613, <16 x float> %.unbox414.us, <16 x float> %189)
  %192 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i613, <16 x float> %.unbox415.us, <16 x float> %190)
  %res.i615.us = shufflevector <16 x float> %191, <16 x float> %192, <32 x i32> <i32 0, i32 16, i32 1, i32 17, i32 2, i32 18, i32 3, i32 19, i32 4, i32 20, i32 5, i32 21, i32 6, i32 22, i32 7, i32 23, i32 8, i32 24, i32 9, i32 25, i32 10, i32 26, i32 11, i32 27, i32 12, i32 28, i32 13, i32 29, i32 14, i32 30, i32 15, i32 31>
  store <32 x float> %res.i615.us, ptr %188, align 4
  %res.i616.us.1 = load <32 x float>, ptr %gep778.us.1, align 4
  %res.i617.us.1 = shufflevector <32 x float> %res.i616.us.1, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i618.us.1 = shufflevector <32 x float> %res.i616.us.1, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %193 = fmul <16 x float> %res.i619, %res.i617.us.1
  %194 = fmul <16 x float> %res.i619, %res.i618.us.1
  %195 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i613, <16 x float> %.unbox414.us.1, <16 x float> %193)
  %196 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i613, <16 x float> %.unbox415.us.1, <16 x float> %194)
  %res.i615.us.1 = shufflevector <16 x float> %195, <16 x float> %196, <32 x i32> <i32 0, i32 16, i32 1, i32 17, i32 2, i32 18, i32 3, i32 19, i32 4, i32 20, i32 5, i32 21, i32 6, i32 22, i32 7, i32 23, i32 8, i32 24, i32 9, i32 25, i32 10, i32 26, i32 11, i32 27, i32 12, i32 28, i32 13, i32 29, i32 14, i32 30, i32 15, i32 31>
  br label %L1925

pass411.1:                                        ; preds = %L1866
  %197 = fmul <16 x float> %res.i613, %.unbox414.us
  %198 = fmul <16 x float> %res.i613, %.unbox415.us
  %res.i615 = shufflevector <16 x float> %197, <16 x float> %198, <32 x i32> <i32 0, i32 16, i32 1, i32 17, i32 2, i32 18, i32 3, i32 19, i32 4, i32 20, i32 5, i32 21, i32 6, i32 22, i32 7, i32 23, i32 8, i32 24, i32 9, i32 25, i32 10, i32 26, i32 11, i32 27, i32 12, i32 28, i32 13, i32 29, i32 14, i32 30, i32 15, i32 31>
  store <32 x float> %res.i615, ptr %188, align 4
  %199 = fmul <16 x float> %res.i613, %.unbox414.us.1
  %200 = fmul <16 x float> %res.i613, %.unbox415.us.1
  %res.i615.1 = shufflevector <16 x float> %199, <16 x float> %200, <32 x i32> <i32 0, i32 16, i32 1, i32 17, i32 2, i32 18, i32 3, i32 19, i32 4, i32 20, i32 5, i32 21, i32 6, i32 22, i32 7, i32 23, i32 8, i32 24, i32 9, i32 25, i32 10, i32 26, i32 11, i32 27, i32 12, i32 28, i32 13, i32 29, i32 14, i32 30, i32 15, i32 31>
  br label %L1925

L1925:                                            ; preds = %pass411.1, %pass411.us.1
  %storemerge = phi <32 x float> [ %res.i615.1, %pass411.1 ], [ %res.i615.us.1, %pass411.us.1 ]
  store <32 x float> %storemerge, ptr %gep778.us.1, align 4
  %201 = add i64 %value_phi377749, 32
  %202 = add i64 %value_phi377749, 63
  %.not693 = icmp sgt i64 %202, %"m::Int64"
  br i1 %.not693, label %L1928.preheader, label %L1776

L1933:                                            ; preds = %L2010, %L1933.lr.ph
  %value_phi419752 = phi i64 [ %value_phi377.lcssa, %L1933.lr.ph ], [ %224, %L2010 ]
  br i1 %159, label %L1989, label %L1951.preheader

L1951.preheader:                                  ; preds = %L1933
  %203 = add i64 %value_phi419752, 2305843009213693951
  br label %L1951

L1951:                                            ; preds = %L1951, %L1951.preheader
  %value_phi424 = phi i64 [ %218, %L1951 ], [ 1, %L1951.preheader ]
  %value_phi426 = phi <16 x float> [ %217, %L1951 ], [ zeroinitializer, %L1951.preheader ]
  %value_phi427 = phi <16 x float> [ %215, %L1951 ], [ zeroinitializer, %L1951.preheader ]
  %204 = getelementptr [2 x float], ptr %7, i64 %value_phi424
  %205 = getelementptr [2 x float], ptr %204, i64 -1
  %pointerref429.sroa.0.0.copyload = load float, ptr %205, align 1
  %pointerref429.sroa.2.0..sroa_idx = getelementptr [2 x float], ptr %204, i64 -1, i64 1
  %pointerref429.sroa.2.0.copyload = load float, ptr %pointerref429.sroa.2.0..sroa_idx, align 1
  %206 = insertelement <16 x float> poison, float %pointerref429.sroa.0.0.copyload, i64 0
  %res.i621 = shufflevector <16 x float> %206, <16 x float> poison, <16 x i32> zeroinitializer
  %207 = insertelement <16 x float> poison, float %pointerref429.sroa.2.0.copyload, i64 0
  %res.i622 = shufflevector <16 x float> %207, <16 x float> poison, <16 x i32> zeroinitializer
  %208 = add nuw i64 %value_phi424, 2305843009213693951
  %209 = mul i64 %208, %"A::Array.size.sroa.0.0.copyload"
  %210 = add i64 %203, %209
  %211 = shl i64 %210, 3
  %212 = getelementptr i8, ptr %2, i64 %211
  %res.i623 = load <32 x float>, ptr %212, align 4
  %res.i624 = shufflevector <32 x float> %res.i623, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i625 = shufflevector <32 x float> %res.i623, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %213 = fneg <16 x float> %res.i625
  %214 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i624, <16 x float> %res.i621, <16 x float> %value_phi427)
  %215 = call <16 x float> @llvm.fma.v16f32(<16 x float> %213, <16 x float> %res.i622, <16 x float> %214)
  %216 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i624, <16 x float> %res.i622, <16 x float> %value_phi426)
  %217 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i625, <16 x float> %res.i621, <16 x float> %216)
  %.not697.not = icmp eq i64 %value_phi424, %".n::Int64541"
  %218 = add nuw i64 %value_phi424, 1
  br i1 %.not697.not, label %L1989, label %L1951

L1989:                                            ; preds = %L1951, %L1933
  %value_phi433 = phi <16 x float> [ zeroinitializer, %L1933 ], [ %217, %L1951 ]
  %value_phi434 = phi <16 x float> [ zeroinitializer, %L1933 ], [ %215, %L1951 ]
  %219 = shl i64 %value_phi419752, 3
  br i1 %6, label %L1996, label %L2010

L1996:                                            ; preds = %L1989
  %gep782 = getelementptr i8, ptr %invariant.gep781, i64 %219
  %res.i629 = load <32 x float>, ptr %gep782, align 4
  %res.i630 = shufflevector <32 x float> %res.i629, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i631 = shufflevector <32 x float> %res.i629, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %220 = fmul <16 x float> %res.i632, %res.i630
  %221 = fmul <16 x float> %res.i632, %res.i631
  br label %L2010

L2010:                                            ; preds = %L1996, %L1989
  %value_phi435 = phi <16 x float> [ %220, %L1996 ], [ <float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00>, %L1989 ]
  %value_phi436 = phi <16 x float> [ %221, %L1996 ], [ <float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00>, %L1989 ]
  %222 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i626, <16 x float> %value_phi434, <16 x float> %value_phi435)
  %223 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i626, <16 x float> %value_phi433, <16 x float> %value_phi436)
  %res.i628 = shufflevector <16 x float> %222, <16 x float> %223, <32 x i32> <i32 0, i32 16, i32 1, i32 17, i32 2, i32 18, i32 3, i32 19, i32 4, i32 20, i32 5, i32 21, i32 6, i32 22, i32 7, i32 23, i32 8, i32 24, i32 9, i32 25, i32 10, i32 26, i32 11, i32 27, i32 12, i32 28, i32 13, i32 29, i32 14, i32 30, i32 15, i32 31>
  %gep784 = getelementptr i8, ptr %invariant.gep781, i64 %219
  store <32 x float> %res.i628, ptr %gep784, align 4
  %224 = add i64 %value_phi419752, 16
  %225 = add i64 %value_phi419752, 31
  %.not696 = icmp sgt i64 %225, %"m::Int64"
  br i1 %.not696, label %L2030, label %L1933

L2030:                                            ; preds = %L2010, %L1928.preheader
  %value_phi419.lcssa = phi i64 [ %value_phi377.lcssa, %L1928.preheader ], [ %224, %L2010 ]
  %226 = add i64 %value_phi419.lcssa, 7
  %.not698 = icmp sgt i64 %226, %"m::Int64"
  br i1 %.not698, label %L2129, label %L2034

L2034:                                            ; preds = %L2030
  %".n::Int64542" = call i64 @llvm.smax.i64(i64 %"n::Int64", i64 0)
  %227 = icmp slt i64 %"n::Int64", 1
  br i1 %227, label %L2090, label %L2052.preheader

L2052.preheader:                                  ; preds = %L2034
  %228 = add i64 %value_phi419.lcssa, 2305843009213693951
  br label %L2052

L2052:                                            ; preds = %L2052, %L2052.preheader
  %value_phi441 = phi i64 [ %243, %L2052 ], [ 1, %L2052.preheader ]
  %value_phi443 = phi <8 x float> [ %242, %L2052 ], [ zeroinitializer, %L2052.preheader ]
  %value_phi444 = phi <8 x float> [ %240, %L2052 ], [ zeroinitializer, %L2052.preheader ]
  %229 = getelementptr [2 x float], ptr %7, i64 %value_phi441
  %230 = getelementptr [2 x float], ptr %229, i64 -1
  %pointerref446.sroa.0.0.copyload = load float, ptr %230, align 1
  %pointerref446.sroa.2.0..sroa_idx = getelementptr [2 x float], ptr %229, i64 -1, i64 1
  %pointerref446.sroa.2.0.copyload = load float, ptr %pointerref446.sroa.2.0..sroa_idx, align 1
  %231 = insertelement <8 x float> poison, float %pointerref446.sroa.0.0.copyload, i64 0
  %res.i634 = shufflevector <8 x float> %231, <8 x float> poison, <8 x i32> zeroinitializer
  %232 = insertelement <8 x float> poison, float %pointerref446.sroa.2.0.copyload, i64 0
  %res.i635 = shufflevector <8 x float> %232, <8 x float> poison, <8 x i32> zeroinitializer
  %233 = add nuw i64 %value_phi441, 2305843009213693951
  %234 = mul i64 %233, %"A::Array.size.sroa.0.0.copyload"
  %235 = add i64 %228, %234
  %236 = shl i64 %235, 3
  %237 = getelementptr i8, ptr %2, i64 %236
  %res.i636 = load <16 x float>, ptr %237, align 4
  %res.i637 = shufflevector <16 x float> %res.i636, <16 x float> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i638 = shufflevector <16 x float> %res.i636, <16 x float> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %238 = fneg <8 x float> %res.i638
  %239 = call <8 x float> @llvm.fma.v8f32(<8 x float> %res.i637, <8 x float> %res.i634, <8 x float> %value_phi444)
  %240 = call <8 x float> @llvm.fma.v8f32(<8 x float> %238, <8 x float> %res.i635, <8 x float> %239)
  %241 = call <8 x float> @llvm.fma.v8f32(<8 x float> %res.i637, <8 x float> %res.i635, <8 x float> %value_phi443)
  %242 = call <8 x float> @llvm.fma.v8f32(<8 x float> %res.i638, <8 x float> %res.i634, <8 x float> %241)
  %.not699.not = icmp eq i64 %value_phi441, %".n::Int64542"
  %243 = add nuw i64 %value_phi441, 1
  br i1 %.not699.not, label %L2090, label %L2052

L2090:                                            ; preds = %L2052, %L2034
  %value_phi450 = phi <8 x float> [ zeroinitializer, %L2034 ], [ %242, %L2052 ]
  %value_phi451 = phi <8 x float> [ zeroinitializer, %L2034 ], [ %240, %L2052 ]
  %244 = shl i64 %value_phi419.lcssa, 3
  br i1 %6, label %L2097, label %L2111

L2097:                                            ; preds = %L2090
  %245 = getelementptr i8, ptr %8, i64 %244
  %246 = getelementptr i8, ptr %245, i64 -8
  %res.i675 = load <16 x float>, ptr %246, align 4
  %res.i676 = shufflevector <16 x float> %res.i675, <16 x float> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i677 = shufflevector <16 x float> %res.i675, <16 x float> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %247 = insertelement <8 x float> poison, float %"\CE\B2::Float32.fr", i64 0
  %res.i678 = shufflevector <8 x float> %247, <8 x float> poison, <8 x i32> zeroinitializer
  %248 = fmul <8 x float> %res.i678, %res.i676
  %249 = fmul <8 x float> %res.i678, %res.i677
  br label %L2111

L2111:                                            ; preds = %L2097, %L2090
  %value_phi452 = phi <8 x float> [ %248, %L2097 ], [ <float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00>, %L2090 ]
  %value_phi453 = phi <8 x float> [ %249, %L2097 ], [ <float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00>, %L2090 ]
  %250 = insertelement <8 x float> poison, float %"\CE\B1::Float32", i64 0
  %res.i639 = shufflevector <8 x float> %250, <8 x float> poison, <8 x i32> zeroinitializer
  %251 = call <8 x float> @llvm.fma.v8f32(<8 x float> %res.i639, <8 x float> %value_phi451, <8 x float> %value_phi452)
  %252 = call <8 x float> @llvm.fma.v8f32(<8 x float> %res.i639, <8 x float> %value_phi450, <8 x float> %value_phi453)
  %res.i641 = shufflevector <8 x float> %251, <8 x float> %252, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  %253 = getelementptr i8, ptr %8, i64 %244
  %254 = getelementptr i8, ptr %253, i64 -8
  store <16 x float> %res.i641, ptr %254, align 4
  %255 = add i64 %value_phi419.lcssa, 8
  br label %L2129

L2129:                                            ; preds = %L2111, %L2030
  %value_phi454 = phi i64 [ %255, %L2111 ], [ %value_phi419.lcssa, %L2030 ]
  %256 = add i64 %value_phi454, 3
  %.not700 = icmp sgt i64 %256, %"m::Int64"
  br i1 %.not700, label %L2229, label %L2134

L2134:                                            ; preds = %L2129
  %".n::Int64543" = call i64 @llvm.smax.i64(i64 %"n::Int64", i64 0)
  %257 = icmp slt i64 %"n::Int64", 1
  br i1 %257, label %L2190, label %L2152.preheader

L2152.preheader:                                  ; preds = %L2134
  %258 = add i64 %value_phi454, 2305843009213693951
  br label %L2152

L2152:                                            ; preds = %L2152, %L2152.preheader
  %value_phi459 = phi i64 [ %273, %L2152 ], [ 1, %L2152.preheader ]
  %value_phi461 = phi <4 x float> [ %272, %L2152 ], [ zeroinitializer, %L2152.preheader ]
  %value_phi462 = phi <4 x float> [ %270, %L2152 ], [ zeroinitializer, %L2152.preheader ]
  %259 = getelementptr [2 x float], ptr %7, i64 %value_phi459
  %260 = getelementptr [2 x float], ptr %259, i64 -1
  %pointerref464.sroa.0.0.copyload = load float, ptr %260, align 1
  %pointerref464.sroa.2.0..sroa_idx = getelementptr [2 x float], ptr %259, i64 -1, i64 1
  %pointerref464.sroa.2.0.copyload = load float, ptr %pointerref464.sroa.2.0..sroa_idx, align 1
  %261 = insertelement <4 x float> poison, float %pointerref464.sroa.0.0.copyload, i64 0
  %res.i642 = shufflevector <4 x float> %261, <4 x float> poison, <4 x i32> zeroinitializer
  %262 = insertelement <4 x float> poison, float %pointerref464.sroa.2.0.copyload, i64 0
  %res.i643 = shufflevector <4 x float> %262, <4 x float> poison, <4 x i32> zeroinitializer
  %263 = add nuw i64 %value_phi459, 2305843009213693951
  %264 = mul i64 %263, %"A::Array.size.sroa.0.0.copyload"
  %265 = add i64 %258, %264
  %266 = shl i64 %265, 3
  %267 = getelementptr i8, ptr %2, i64 %266
  %res.i644 = load <8 x float>, ptr %267, align 4
  %res.i645 = shufflevector <8 x float> %res.i644, <8 x float> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i646 = shufflevector <8 x float> %res.i644, <8 x float> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %268 = fneg <4 x float> %res.i646
  %269 = call <4 x float> @llvm.fma.v4f32(<4 x float> %res.i645, <4 x float> %res.i642, <4 x float> %value_phi462)
  %270 = call <4 x float> @llvm.fma.v4f32(<4 x float> %268, <4 x float> %res.i643, <4 x float> %269)
  %271 = call <4 x float> @llvm.fma.v4f32(<4 x float> %res.i645, <4 x float> %res.i643, <4 x float> %value_phi461)
  %272 = call <4 x float> @llvm.fma.v4f32(<4 x float> %res.i646, <4 x float> %res.i642, <4 x float> %271)
  %.not701.not = icmp eq i64 %value_phi459, %".n::Int64543"
  %273 = add nuw i64 %value_phi459, 1
  br i1 %.not701.not, label %L2190, label %L2152

L2190:                                            ; preds = %L2152, %L2134
  %value_phi468 = phi <4 x float> [ zeroinitializer, %L2134 ], [ %272, %L2152 ]
  %value_phi469 = phi <4 x float> [ zeroinitializer, %L2134 ], [ %270, %L2152 ]
  %274 = shl i64 %value_phi454, 3
  br i1 %6, label %L2197, label %L2211

L2197:                                            ; preds = %L2190
  %275 = getelementptr i8, ptr %8, i64 %274
  %276 = getelementptr i8, ptr %275, i64 -8
  %res.i670 = load <8 x float>, ptr %276, align 4
  %res.i671 = shufflevector <8 x float> %res.i670, <8 x float> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i672 = shufflevector <8 x float> %res.i670, <8 x float> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %277 = insertelement <4 x float> poison, float %"\CE\B2::Float32.fr", i64 0
  %res.i673 = shufflevector <4 x float> %277, <4 x float> poison, <4 x i32> zeroinitializer
  %278 = fmul <4 x float> %res.i673, %res.i671
  %279 = fmul <4 x float> %res.i673, %res.i672
  br label %L2211

L2211:                                            ; preds = %L2197, %L2190
  %value_phi470 = phi <4 x float> [ %278, %L2197 ], [ <float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00>, %L2190 ]
  %value_phi471 = phi <4 x float> [ %279, %L2197 ], [ <float -0.000000e+00, float -0.000000e+00, float -0.000000e+00, float -0.000000e+00>, %L2190 ]
  %280 = insertelement <4 x float> poison, float %"\CE\B1::Float32", i64 0
  %res.i647 = shufflevector <4 x float> %280, <4 x float> poison, <4 x i32> zeroinitializer
  %281 = call <4 x float> @llvm.fma.v4f32(<4 x float> %res.i647, <4 x float> %value_phi469, <4 x float> %value_phi470)
  %282 = call <4 x float> @llvm.fma.v4f32(<4 x float> %res.i647, <4 x float> %value_phi468, <4 x float> %value_phi471)
  %res.i649 = shufflevector <4 x float> %281, <4 x float> %282, <8 x i32> <i32 0, i32 4, i32 1, i32 5, i32 2, i32 6, i32 3, i32 7>
  %283 = getelementptr i8, ptr %8, i64 %274
  %284 = getelementptr i8, ptr %283, i64 -8
  store <8 x float> %res.i649, ptr %284, align 4
  %285 = add i64 %value_phi454, 4
  br label %L2229

L2229:                                            ; preds = %L2211, %L2129
  %value_phi472 = phi i64 [ %285, %L2211 ], [ %value_phi454, %L2129 ]
  %286 = add i64 %value_phi472, 1
  %.not702 = icmp sgt i64 %286, %"m::Int64"
  br i1 %.not702, label %L2329, label %L2234

L2234:                                            ; preds = %L2229
  %".n::Int64544" = call i64 @llvm.smax.i64(i64 %"n::Int64", i64 0)
  %287 = icmp slt i64 %"n::Int64", 1
  br i1 %287, label %L2290, label %L2252.preheader

L2252.preheader:                                  ; preds = %L2234
  %288 = add i64 %value_phi472, 2305843009213693951
  br label %L2252

L2252:                                            ; preds = %L2252, %L2252.preheader
  %value_phi477 = phi i64 [ %303, %L2252 ], [ 1, %L2252.preheader ]
  %value_phi479 = phi <2 x float> [ %302, %L2252 ], [ zeroinitializer, %L2252.preheader ]
  %value_phi480 = phi <2 x float> [ %300, %L2252 ], [ zeroinitializer, %L2252.preheader ]
  %289 = getelementptr [2 x float], ptr %7, i64 %value_phi477
  %290 = getelementptr [2 x float], ptr %289, i64 -1
  %pointerref482.sroa.0.0.copyload = load float, ptr %290, align 1
  %pointerref482.sroa.2.0..sroa_idx = getelementptr [2 x float], ptr %289, i64 -1, i64 1
  %pointerref482.sroa.2.0.copyload = load float, ptr %pointerref482.sroa.2.0..sroa_idx, align 1
  %291 = insertelement <2 x float> poison, float %pointerref482.sroa.0.0.copyload, i64 0
  %res.i650 = shufflevector <2 x float> %291, <2 x float> poison, <2 x i32> zeroinitializer
  %292 = insertelement <2 x float> poison, float %pointerref482.sroa.2.0.copyload, i64 0
  %res.i651 = shufflevector <2 x float> %292, <2 x float> poison, <2 x i32> zeroinitializer
  %293 = add nuw i64 %value_phi477, 2305843009213693951
  %294 = mul i64 %293, %"A::Array.size.sroa.0.0.copyload"
  %295 = add i64 %288, %294
  %296 = shl i64 %295, 3
  %297 = getelementptr i8, ptr %2, i64 %296
  %res.i652 = load <4 x float>, ptr %297, align 4
  %res.i653 = shufflevector <4 x float> %res.i652, <4 x float> poison, <2 x i32> <i32 0, i32 2>
  %res.i654 = shufflevector <4 x float> %res.i652, <4 x float> poison, <2 x i32> <i32 1, i32 3>
  %298 = fneg <2 x float> %res.i654
  %299 = call <2 x float> @llvm.fma.v2f32(<2 x float> %res.i653, <2 x float> %res.i650, <2 x float> %value_phi480)
  %300 = call <2 x float> @llvm.fma.v2f32(<2 x float> %298, <2 x float> %res.i651, <2 x float> %299)
  %301 = call <2 x float> @llvm.fma.v2f32(<2 x float> %res.i653, <2 x float> %res.i651, <2 x float> %value_phi479)
  %302 = call <2 x float> @llvm.fma.v2f32(<2 x float> %res.i654, <2 x float> %res.i650, <2 x float> %301)
  %.not703.not = icmp eq i64 %value_phi477, %".n::Int64544"
  %303 = add nuw i64 %value_phi477, 1
  br i1 %.not703.not, label %L2290, label %L2252

L2290:                                            ; preds = %L2252, %L2234
  %value_phi486 = phi <2 x float> [ zeroinitializer, %L2234 ], [ %302, %L2252 ]
  %value_phi487 = phi <2 x float> [ zeroinitializer, %L2234 ], [ %300, %L2252 ]
  %304 = shl i64 %value_phi472, 3
  br i1 %6, label %L2297, label %L2311

L2297:                                            ; preds = %L2290
  %305 = getelementptr i8, ptr %8, i64 %304
  %306 = getelementptr i8, ptr %305, i64 -8
  %res.i665 = load <4 x float>, ptr %306, align 4
  %res.i666 = shufflevector <4 x float> %res.i665, <4 x float> poison, <2 x i32> <i32 0, i32 2>
  %res.i667 = shufflevector <4 x float> %res.i665, <4 x float> poison, <2 x i32> <i32 1, i32 3>
  %307 = insertelement <2 x float> poison, float %"\CE\B2::Float32.fr", i64 0
  %res.i668 = shufflevector <2 x float> %307, <2 x float> poison, <2 x i32> zeroinitializer
  %308 = fmul <2 x float> %res.i668, %res.i666
  %309 = fmul <2 x float> %res.i668, %res.i667
  br label %L2311

L2311:                                            ; preds = %L2297, %L2290
  %value_phi488 = phi <2 x float> [ %308, %L2297 ], [ <float -0.000000e+00, float -0.000000e+00>, %L2290 ]
  %value_phi489 = phi <2 x float> [ %309, %L2297 ], [ <float -0.000000e+00, float -0.000000e+00>, %L2290 ]
  %310 = insertelement <2 x float> poison, float %"\CE\B1::Float32", i64 0
  %res.i655 = shufflevector <2 x float> %310, <2 x float> poison, <2 x i32> zeroinitializer
  %311 = call <2 x float> @llvm.fma.v2f32(<2 x float> %res.i655, <2 x float> %value_phi487, <2 x float> %value_phi488)
  %312 = call <2 x float> @llvm.fma.v2f32(<2 x float> %res.i655, <2 x float> %value_phi486, <2 x float> %value_phi489)
  %res.i657 = shufflevector <2 x float> %311, <2 x float> %312, <4 x i32> <i32 0, i32 2, i32 1, i32 3>
  %313 = getelementptr i8, ptr %8, i64 %304
  %314 = getelementptr i8, ptr %313, i64 -8
  store <4 x float> %res.i657, ptr %314, align 4
  %315 = add i64 %value_phi472, 2
  br label %L2329

L2329:                                            ; preds = %L2311, %L2229
  %value_phi490 = phi i64 [ %315, %L2311 ], [ %value_phi472, %L2229 ]
  %.not704 = icmp sgt i64 %value_phi490, %"m::Int64"
  br i1 %.not704, label %L2436, label %L2334

L2334:                                            ; preds = %L2329
  %".n::Int64545" = call i64 @llvm.smax.i64(i64 %"n::Int64", i64 0)
  %316 = icmp slt i64 %"n::Int64", 1
  br i1 %316, label %L2390, label %L2352.preheader

L2352.preheader:                                  ; preds = %L2334
  %317 = add i64 %value_phi490, 2305843009213693951
  br label %L2352

L2352:                                            ; preds = %L2352, %L2352.preheader
  %value_phi495 = phi i64 [ %332, %L2352 ], [ 1, %L2352.preheader ]
  %value_phi497 = phi <1 x float> [ %331, %L2352 ], [ zeroinitializer, %L2352.preheader ]
  %value_phi498 = phi <1 x float> [ %329, %L2352 ], [ zeroinitializer, %L2352.preheader ]
  %318 = getelementptr [2 x float], ptr %7, i64 %value_phi495
  %319 = getelementptr [2 x float], ptr %318, i64 -1
  %pointerref500.sroa.0.0.copyload = load float, ptr %319, align 1
  %pointerref500.sroa.2.0..sroa_idx = getelementptr [2 x float], ptr %318, i64 -1, i64 1
  %pointerref500.sroa.2.0.copyload = load float, ptr %pointerref500.sroa.2.0..sroa_idx, align 1
  %320 = insertelement <1 x float> poison, float %pointerref500.sroa.0.0.copyload, i64 0
  %321 = insertelement <1 x float> poison, float %pointerref500.sroa.2.0.copyload, i64 0
  %322 = add nuw i64 %value_phi495, 2305843009213693951
  %323 = mul i64 %322, %"A::Array.size.sroa.0.0.copyload"
  %324 = add i64 %317, %323
  %325 = shl i64 %324, 3
  %326 = getelementptr i8, ptr %2, i64 %325
  %res.i658 = load <2 x float>, ptr %326, align 4
  %res.i659 = shufflevector <2 x float> %res.i658, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i660 = shufflevector <2 x float> %res.i658, <2 x float> poison, <1 x i32> <i32 1>
  %327 = fneg <1 x float> %res.i660
  %328 = call <1 x float> @llvm.fma.v1f32(<1 x float> %res.i659, <1 x float> %320, <1 x float> %value_phi498)
  %329 = call <1 x float> @llvm.fma.v1f32(<1 x float> %327, <1 x float> %321, <1 x float> %328)
  %330 = call <1 x float> @llvm.fma.v1f32(<1 x float> %res.i659, <1 x float> %321, <1 x float> %value_phi497)
  %331 = call <1 x float> @llvm.fma.v1f32(<1 x float> %res.i660, <1 x float> %320, <1 x float> %330)
  %.not705.not = icmp eq i64 %value_phi495, %".n::Int64545"
  %332 = add nuw i64 %value_phi495, 1
  br i1 %.not705.not, label %L2390, label %L2352

L2390:                                            ; preds = %L2352, %L2334
  %value_phi504 = phi <1 x float> [ zeroinitializer, %L2334 ], [ %331, %L2352 ]
  %value_phi505 = phi <1 x float> [ zeroinitializer, %L2334 ], [ %329, %L2352 ]
  %333 = shl i64 %value_phi490, 3
  br i1 %6, label %L2397, label %L2411

L2397:                                            ; preds = %L2390
  %334 = getelementptr i8, ptr %8, i64 %333
  %335 = getelementptr i8, ptr %334, i64 -8
  %res.i662 = load <2 x float>, ptr %335, align 4
  %res.i663 = shufflevector <2 x float> %res.i662, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i664 = shufflevector <2 x float> %res.i662, <2 x float> poison, <1 x i32> <i32 1>
  %336 = insertelement <1 x float> poison, float %"\CE\B2::Float32.fr", i64 0
  %337 = fmul <1 x float> %336, %res.i663
  %338 = fmul <1 x float> %336, %res.i664
  br label %L2411

L2411:                                            ; preds = %L2397, %L2390
  %value_phi506 = phi <1 x float> [ %337, %L2397 ], [ <float -0.000000e+00>, %L2390 ]
  %value_phi507 = phi <1 x float> [ %338, %L2397 ], [ <float -0.000000e+00>, %L2390 ]
  %339 = insertelement <1 x float> poison, float %"\CE\B1::Float32", i64 0
  %340 = call <1 x float> @llvm.fma.v1f32(<1 x float> %339, <1 x float> %value_phi505, <1 x float> %value_phi506)
  %341 = call <1 x float> @llvm.fma.v1f32(<1 x float> %339, <1 x float> %value_phi504, <1 x float> %value_phi507)
  %res.i661 = shufflevector <1 x float> %340, <1 x float> %341, <2 x i32> <i32 0, i32 1>
  %342 = getelementptr i8, ptr %8, i64 %333
  %343 = getelementptr i8, ptr %342, i64 -8
  store <2 x float> %res.i661, ptr %343, align 4
  br label %L2436

L2436:                                            ; preds = %L2411, %L2329, %L1745, %L1493
  ret void

pass28.1:                                         ; preds = %pass28.1, %L154
  %value_phi20728 = phi i64 [ %365, %pass28.1 ], [ 1, %L154 ]
  %344 = shl i64 %value_phi20728, 3
  %gep759 = getelementptr i8, ptr %invariant.gep758, i64 %344
  %345 = add i64 %value_phi20728, 2305843009213693951
  %346 = add i64 %value_phi10733, 2305843009213693951
  %347 = mul i64 %346, %"A::Array.size.sroa.0.0.copyload"
  %348 = add i64 %345, %347
  %349 = shl i64 %348, 3
  %350 = getelementptr i8, ptr %2, i64 %349
  %res.i562 = load <32 x float>, ptr %350, align 4
  %res.i564 = shufflevector <32 x float> %res.i562, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %res.i563 = shufflevector <32 x float> %res.i562, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i559 = load <32 x float>, ptr %gep759, align 4
  %res.i561 = shufflevector <32 x float> %res.i559, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %res.i560 = shufflevector <32 x float> %res.i559, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %351 = fneg <16 x float> %res.i564
  %352 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i563, <16 x float> %res.i, <16 x float> %res.i560)
  %353 = call <16 x float> @llvm.fma.v16f32(<16 x float> %351, <16 x float> %res.i557, <16 x float> %352)
  %354 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i563, <16 x float> %res.i557, <16 x float> %res.i561)
  %355 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i564, <16 x float> %res.i, <16 x float> %354)
  %356 = mul i64 %value_phi10733, %"A::Array.size.sroa.0.0.copyload"
  %357 = add i64 %345, %356
  %358 = shl i64 %357, 3
  %359 = getelementptr i8, ptr %2, i64 %358
  %res.i562.1 = load <32 x float>, ptr %359, align 4
  %res.i564.1 = shufflevector <32 x float> %res.i562.1, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %res.i563.1 = shufflevector <32 x float> %res.i562.1, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %360 = fneg <16 x float> %res.i564.1
  %361 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i563.1, <16 x float> %res.i556, <16 x float> %353)
  %362 = call <16 x float> @llvm.fma.v16f32(<16 x float> %360, <16 x float> %res.i558, <16 x float> %361)
  %363 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i563.1, <16 x float> %res.i558, <16 x float> %355)
  %364 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i564.1, <16 x float> %res.i556, <16 x float> %363)
  %res.i565 = shufflevector <16 x float> %362, <16 x float> %364, <32 x i32> <i32 0, i32 16, i32 1, i32 17, i32 2, i32 18, i32 3, i32 19, i32 4, i32 20, i32 5, i32 21, i32 6, i32 22, i32 7, i32 23, i32 8, i32 24, i32 9, i32 25, i32 10, i32 26, i32 11, i32 27, i32 12, i32 28, i32 13, i32 29, i32 14, i32 30, i32 15, i32 31>
  store <32 x float> %res.i565, ptr %gep759, align 4
  %365 = add i64 %value_phi20728, 16
  %366 = add i64 %value_phi20728, 31
  %.not683 = icmp sgt i64 %366, %"m::Int64"
  br i1 %.not683, label %L250.preheader, label %pass28.1
}
