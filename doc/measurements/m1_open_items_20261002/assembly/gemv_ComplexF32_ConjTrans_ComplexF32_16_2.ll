; Function Signature: gemv_kernel!(InnerBLAS.Vectorized{16, 2}, InnerBLAS.UnitStride, InnerBLAS.ConjTrans, Base.Complex{Float32}, Array{Base.Complex{Float32}, 2}, Array{Base.Complex{Float32}, 1}, Base.Complex{Float32}, Array{Base.Complex{Float32}, 1}, Int64, Int64, Nothing)
; Function Attrs: noinline
define void @"julia_gemv_kernel!_10213"(ptr nocapture noundef nonnull readonly align 4 dereferenceable(8) %"\CE\B1::Complex", ptr noundef nonnull align 8 dereferenceable(32) %"A::Array", ptr noundef nonnull align 8 dereferenceable(24) %"x::Array", ptr nocapture noundef nonnull readonly align 4 dereferenceable(8) %"\CE\B2::Complex", ptr noundef nonnull align 8 dereferenceable(24) %"y::Array", i64 signext %"m::Int64", i64 signext %"n::Int64") #0 {
top:
  %0 = icmp sgt i64 %"m::Int64", 4611686018427387903
  br i1 %0, label %L4, label %L6

L4:                                               ; preds = %top
  call void @j_throw_vectorized_length_10317(ptr nonnull @"jl_sym#gemv!#10318.jit", i64 signext %"m::Int64") #9
  unreachable

L6:                                               ; preds = %top
  %1 = icmp sgt i64 %"n::Int64", 4611686018427387903
  br i1 %1, label %L9, label %L11

L9:                                               ; preds = %L6
  call void @j_throw_vectorized_length_10317(ptr nonnull @"jl_sym#gemv!#10318.jit", i64 signext %"n::Int64") #9
  unreachable

L11:                                              ; preds = %L6
  %2 = load ptr, ptr %"A::Array", align 8
  %"A::Array.size_ptr" = getelementptr inbounds i8, ptr %"A::Array", i64 16
  %"A::Array.size.sroa.0.0.copyload" = load i64, ptr %"A::Array.size_ptr", align 8
  %3 = load ptr, ptr %"x::Array", align 8
  %4 = load ptr, ptr %"y::Array", align 8
  %.not814 = icmp slt i64 %"m::Int64", 2
  br i1 %.not814, label %L1947.preheader, label %L32.lr.ph

L32.lr.ph:                                        ; preds = %L11
  %.not786798 = icmp slt i64 %"n::Int64", 16
  %invariant.gep = getelementptr i8, ptr %3, i64 -8
  %"\CE\B2::Complex.unbox" = load float, ptr %"\CE\B2::Complex", align 4
  %5 = fcmp une float %"\CE\B2::Complex.unbox", 0.000000e+00
  %"\CE\B2::Complex.im_ptr" = getelementptr inbounds i8, ptr %"\CE\B2::Complex", i64 4
  %"\CE\B2::Complex.im_ptr.unbox" = load float, ptr %"\CE\B2::Complex.im_ptr", align 4
  %6 = fcmp une float %"\CE\B2::Complex.im_ptr.unbox", 0.000000e+00
  %.not790 = or i1 %5, %6
  %7 = fneg float %"\CE\B2::Complex.im_ptr.unbox"
  %"\CE\B1::Complex.im_ptr" = getelementptr inbounds i8, ptr %"\CE\B1::Complex", i64 4
  %"\CE\B1::Complex.im_ptr.unbox" = load float, ptr %"\CE\B1::Complex.im_ptr", align 4
  %8 = fneg float %"\CE\B1::Complex.im_ptr.unbox"
  %"\CE\B1::Complex.unbox" = load float, ptr %"\CE\B1::Complex", align 4
  br label %L32

L1947.preheader:                                  ; preds = %L1945, %L11
  %value_phi.lcssa = phi i64 [ 1, %L11 ], [ %.pre-phi, %L1945 ]
  %.not792830 = icmp sgt i64 %value_phi.lcssa, %"m::Int64"
  br i1 %.not792830, label %L3278, label %L1950.lr.ph

L1950.lr.ph:                                      ; preds = %L1947.preheader
  %.not793817 = icmp slt i64 %"n::Int64", 16
  %invariant.gep832 = getelementptr i8, ptr %3, i64 -8
  %"\CE\B2::Complex.unbox544" = load float, ptr %"\CE\B2::Complex", align 4
  %9 = fcmp une float %"\CE\B2::Complex.unbox544", 0.000000e+00
  %"\CE\B2::Complex.im_ptr545" = getelementptr inbounds i8, ptr %"\CE\B2::Complex", i64 4
  %"\CE\B2::Complex.im_ptr545.unbox" = load float, ptr %"\CE\B2::Complex.im_ptr545", align 4
  %10 = fcmp une float %"\CE\B2::Complex.im_ptr545.unbox", 0.000000e+00
  %.not797 = or i1 %9, %10
  %11 = fneg float %"\CE\B2::Complex.im_ptr545.unbox"
  %"\CE\B1::Complex.im_ptr548" = getelementptr inbounds i8, ptr %"\CE\B1::Complex", i64 4
  %"\CE\B1::Complex.im_ptr548.unbox" = load float, ptr %"\CE\B1::Complex.im_ptr548", align 4
  %12 = fneg float %"\CE\B1::Complex.im_ptr548.unbox"
  %"\CE\B1::Complex.unbox550" = load float, ptr %"\CE\B1::Complex", align 4
  br label %L1950

L32:                                              ; preds = %L1945, %L32.lr.ph
  %value_phi815 = phi i64 [ 1, %L32.lr.ph ], [ %.pre-phi, %L1945 ]
  br i1 %.not786798, label %L103, label %L53.lr.ph

L53.lr.ph:                                        ; preds = %L32
  %13 = add i64 %value_phi815, 2305843009213693951
  %14 = mul i64 %13, %"A::Array.size.sroa.0.0.copyload"
  %15 = add i64 %14, 2305843009213693951
  %16 = mul i64 %value_phi815, %"A::Array.size.sroa.0.0.copyload"
  %17 = add i64 %16, 2305843009213693951
  br label %L53

L53:                                              ; preds = %L53, %L53.lr.ph
  %value_phi10803 = phi <16 x float> [ zeroinitializer, %L53.lr.ph ], [ %31, %L53 ]
  %value_phi8802 = phi <16 x float> [ zeroinitializer, %L53.lr.ph ], [ %23, %L53 ]
  %value_phi4801 = phi <16 x float> [ zeroinitializer, %L53.lr.ph ], [ %34, %L53 ]
  %value_phi2800 = phi <16 x float> [ zeroinitializer, %L53.lr.ph ], [ %26, %L53 ]
  %value_phi1799 = phi i64 [ 1, %L53.lr.ph ], [ %35, %L53 ]
  %18 = shl i64 %value_phi1799, 3
  %gep = getelementptr i8, ptr %invariant.gep, i64 %18
  %res.i = load <32 x float>, ptr %gep, align 4
  %res.i724 = shufflevector <32 x float> %res.i, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i725 = shufflevector <32 x float> %res.i, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %19 = add i64 %15, %value_phi1799
  %20 = shl i64 %19, 3
  %21 = getelementptr i8, ptr %2, i64 %20
  %res.i726 = load <32 x float>, ptr %21, align 4
  %res.i727 = shufflevector <32 x float> %res.i726, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i728 = shufflevector <32 x float> %res.i726, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %22 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i727, <16 x float> %res.i724, <16 x float> %value_phi8802)
  %23 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i728, <16 x float> %res.i725, <16 x float> %22)
  %24 = fneg <16 x float> %res.i728
  %25 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i727, <16 x float> %res.i725, <16 x float> %value_phi2800)
  %26 = call <16 x float> @llvm.fma.v16f32(<16 x float> %24, <16 x float> %res.i724, <16 x float> %25)
  %27 = add i64 %17, %value_phi1799
  %28 = shl i64 %27, 3
  %29 = getelementptr i8, ptr %2, i64 %28
  %res.i729 = load <32 x float>, ptr %29, align 4
  %res.i730 = shufflevector <32 x float> %res.i729, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i731 = shufflevector <32 x float> %res.i729, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %30 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i730, <16 x float> %res.i724, <16 x float> %value_phi10803)
  %31 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i731, <16 x float> %res.i725, <16 x float> %30)
  %32 = fneg <16 x float> %res.i731
  %33 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i730, <16 x float> %res.i725, <16 x float> %value_phi4801)
  %34 = call <16 x float> @llvm.fma.v16f32(<16 x float> %32, <16 x float> %res.i724, <16 x float> %33)
  %35 = add i64 %value_phi1799, 16
  %36 = add i64 %value_phi1799, 31
  %.not786 = icmp sgt i64 %36, %"n::Int64"
  br i1 %.not786, label %L103, label %L53

L103:                                             ; preds = %L53, %L32
  %value_phi1.lcssa = phi i64 [ 1, %L32 ], [ %35, %L53 ]
  %value_phi2.lcssa = phi <16 x float> [ zeroinitializer, %L32 ], [ %26, %L53 ]
  %value_phi4.lcssa = phi <16 x float> [ zeroinitializer, %L32 ], [ %34, %L53 ]
  %value_phi8.lcssa = phi <16 x float> [ zeroinitializer, %L32 ], [ %23, %L53 ]
  %value_phi10.lcssa = phi <16 x float> [ zeroinitializer, %L32 ], [ %31, %L53 ]
  %res.i732 = shufflevector <16 x float> %value_phi8.lcssa, <16 x float> poison, <8 x i32> <i32 0, i32 1, i32 2, i32 3, i32 4, i32 5, i32 6, i32 7>
  %res.i733 = shufflevector <16 x float> %value_phi8.lcssa, <16 x float> poison, <8 x i32> <i32 8, i32 9, i32 10, i32 11, i32 12, i32 13, i32 14, i32 15>
  %37 = fadd <8 x float> %res.i732, %res.i733
  %res.i734 = shufflevector <8 x float> %37, <8 x float> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i735 = shufflevector <8 x float> %37, <8 x float> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %38 = fadd <4 x float> %res.i734, %res.i735
  %res.i736 = shufflevector <4 x float> %38, <4 x float> poison, <2 x i32> <i32 0, i32 1>
  %res.i737 = shufflevector <4 x float> %38, <4 x float> poison, <2 x i32> <i32 2, i32 3>
  %39 = fadd <2 x float> %res.i736, %res.i737
  %res.i738 = shufflevector <2 x float> %39, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i739 = shufflevector <2 x float> %39, <2 x float> poison, <1 x i32> <i32 1>
  %40 = fadd <1 x float> %res.i738, %res.i739
  %41 = extractelement <1 x float> %40, i64 0
  %res.i740 = shufflevector <16 x float> %value_phi2.lcssa, <16 x float> poison, <8 x i32> <i32 0, i32 1, i32 2, i32 3, i32 4, i32 5, i32 6, i32 7>
  %res.i741 = shufflevector <16 x float> %value_phi2.lcssa, <16 x float> poison, <8 x i32> <i32 8, i32 9, i32 10, i32 11, i32 12, i32 13, i32 14, i32 15>
  %42 = fadd <8 x float> %res.i740, %res.i741
  %res.i742 = shufflevector <8 x float> %42, <8 x float> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i743 = shufflevector <8 x float> %42, <8 x float> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %43 = fadd <4 x float> %res.i742, %res.i743
  %res.i744 = shufflevector <4 x float> %43, <4 x float> poison, <2 x i32> <i32 0, i32 1>
  %res.i745 = shufflevector <4 x float> %43, <4 x float> poison, <2 x i32> <i32 2, i32 3>
  %44 = fadd <2 x float> %res.i744, %res.i745
  %res.i746 = shufflevector <2 x float> %44, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i747 = shufflevector <2 x float> %44, <2 x float> poison, <1 x i32> <i32 1>
  %45 = fadd <1 x float> %res.i746, %res.i747
  %46 = extractelement <1 x float> %45, i64 0
  %res.i748 = shufflevector <16 x float> %value_phi10.lcssa, <16 x float> poison, <8 x i32> <i32 0, i32 1, i32 2, i32 3, i32 4, i32 5, i32 6, i32 7>
  %res.i749 = shufflevector <16 x float> %value_phi10.lcssa, <16 x float> poison, <8 x i32> <i32 8, i32 9, i32 10, i32 11, i32 12, i32 13, i32 14, i32 15>
  %47 = fadd <8 x float> %res.i748, %res.i749
  %res.i750 = shufflevector <8 x float> %47, <8 x float> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i751 = shufflevector <8 x float> %47, <8 x float> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %48 = fadd <4 x float> %res.i750, %res.i751
  %res.i752 = shufflevector <4 x float> %48, <4 x float> poison, <2 x i32> <i32 0, i32 1>
  %res.i753 = shufflevector <4 x float> %48, <4 x float> poison, <2 x i32> <i32 2, i32 3>
  %49 = fadd <2 x float> %res.i752, %res.i753
  %res.i754 = shufflevector <2 x float> %49, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i755 = shufflevector <2 x float> %49, <2 x float> poison, <1 x i32> <i32 1>
  %50 = fadd <1 x float> %res.i754, %res.i755
  %51 = extractelement <1 x float> %50, i64 0
  %res.i756 = shufflevector <16 x float> %value_phi4.lcssa, <16 x float> poison, <8 x i32> <i32 0, i32 1, i32 2, i32 3, i32 4, i32 5, i32 6, i32 7>
  %res.i757 = shufflevector <16 x float> %value_phi4.lcssa, <16 x float> poison, <8 x i32> <i32 8, i32 9, i32 10, i32 11, i32 12, i32 13, i32 14, i32 15>
  %52 = fadd <8 x float> %res.i756, %res.i757
  %res.i758 = shufflevector <8 x float> %52, <8 x float> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i759 = shufflevector <8 x float> %52, <8 x float> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %53 = fadd <4 x float> %res.i758, %res.i759
  %res.i760 = shufflevector <4 x float> %53, <4 x float> poison, <2 x i32> <i32 0, i32 1>
  %res.i761 = shufflevector <4 x float> %53, <4 x float> poison, <2 x i32> <i32 2, i32 3>
  %54 = fadd <2 x float> %res.i760, %res.i761
  %res.i762 = shufflevector <2 x float> %54, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i763 = shufflevector <2 x float> %54, <2 x float> poison, <1 x i32> <i32 1>
  %55 = fadd <1 x float> %res.i762, %res.i763
  %56 = extractelement <1 x float> %55, i64 0
  %.not787808 = icmp sgt i64 %value_phi1.lcssa, %"n::Int64"
  br i1 %.not787808, label %L1190.preheader, label %guard_exit723.lr.ph

guard_exit723.lr.ph:                              ; preds = %L103
  %57 = add i64 %value_phi815, 2305843009213693951
  %58 = mul i64 %57, %"A::Array.size.sroa.0.0.copyload"
  %59 = add i64 %58, 2305843009213693951
  %60 = mul i64 %value_phi815, %"A::Array.size.sroa.0.0.copyload"
  %61 = add i64 %60, 2305843009213693951
  br label %guard_exit723

L1190.preheader:                                  ; preds = %guard_exit723, %L103
  %.sroa.0845.0 = phi float [ 0.000000e+00, %L103 ], [ %164, %guard_exit723 ]
  %.sroa.4.0 = phi float [ 0.000000e+00, %L103 ], [ %166, %guard_exit723 ]
  %.sroa.8846.0 = phi float [ 0.000000e+00, %L103 ], [ %172, %guard_exit723 ]
  %.sroa.12.0 = phi float [ 0.000000e+00, %L103 ], [ %174, %guard_exit723 ]
  br i1 %.not790, label %L1190.preheader.split.us, label %L1190.preheader.split

L1190.preheader.split.us:                         ; preds = %L1190.preheader
  %62 = getelementptr [2 x float], ptr %4, i64 %value_phi815
  %63 = fadd float %41, %.sroa.0845.0
  %64 = fadd float %46, %.sroa.4.0
  %65 = getelementptr [2 x float], ptr %62, i64 -1
  %pointerref359.sroa.0.0.copyload.us = load float, ptr %65, align 1
  %pointerref359.sroa.4.0..sroa_idx.us = getelementptr [2 x float], ptr %62, i64 -1, i64 1
  %pointerref359.sroa.4.0.copyload.us = load float, ptr %pointerref359.sroa.4.0..sroa_idx.us, align 1
  %66 = fmul float %pointerref359.sroa.0.0.copyload.us, %"\CE\B2::Complex.unbox"
  %67 = call float @llvm.fma.f32(float %7, float %pointerref359.sroa.4.0.copyload.us, float %66)
  %68 = fmul float %pointerref359.sroa.4.0.copyload.us, %"\CE\B2::Complex.unbox"
  %69 = call float @llvm.fma.f32(float %"\CE\B2::Complex.im_ptr.unbox", float %pointerref359.sroa.0.0.copyload.us, float %68)
  %70 = call float @llvm.fma.f32(float %8, float %64, float %67)
  %71 = call float @llvm.fma.f32(float %"\CE\B1::Complex.unbox", float %63, float %70)
  %72 = call float @llvm.fma.f32(float %"\CE\B1::Complex.im_ptr.unbox", float %63, float %69)
  %73 = call float @llvm.fma.f32(float %"\CE\B1::Complex.unbox", float %64, float %72)
  %74 = shl i64 %value_phi815, 3
  %75 = getelementptr i8, ptr %4, i64 %74
  %pointerset_ptr.us = getelementptr i8, ptr %75, i64 -8
  store float %71, ptr %pointerset_ptr.us, align 1
  %"new::Complex255.sroa.2.0.pointerset_ptr.sroa_idx.us" = getelementptr i8, ptr %75, i64 -4
  store float %73, ptr %"new::Complex255.sroa.2.0.pointerset_ptr.sroa_idx.us", align 1
  %76 = fadd float %51, %.sroa.8846.0
  %77 = fadd float %56, %.sroa.12.0
  %pointerref359.sroa.0.0.copyload.us.1 = load float, ptr %62, align 1
  %pointerref359.sroa.4.0..sroa_idx.us.1 = getelementptr [2 x float], ptr %4, i64 %value_phi815, i64 1
  %pointerref359.sroa.4.0.copyload.us.1 = load float, ptr %pointerref359.sroa.4.0..sroa_idx.us.1, align 1
  %78 = fmul float %pointerref359.sroa.0.0.copyload.us.1, %"\CE\B2::Complex.unbox"
  %79 = call float @llvm.fma.f32(float %7, float %pointerref359.sroa.4.0.copyload.us.1, float %78)
  %80 = fmul float %pointerref359.sroa.4.0.copyload.us.1, %"\CE\B2::Complex.unbox"
  %81 = call float @llvm.fma.f32(float %"\CE\B2::Complex.im_ptr.unbox", float %pointerref359.sroa.0.0.copyload.us.1, float %80)
  %82 = call float @llvm.fma.f32(float %8, float %77, float %79)
  %83 = call float @llvm.fma.f32(float %"\CE\B1::Complex.unbox", float %76, float %82)
  %84 = call float @llvm.fma.f32(float %"\CE\B1::Complex.im_ptr.unbox", float %76, float %81)
  %85 = call float @llvm.fma.f32(float %"\CE\B1::Complex.unbox", float %77, float %84)
  %86 = add i64 %value_phi815, 2
  %pointerset_idx.us.1 = shl i64 %86, 3
  %87 = getelementptr i8, ptr %4, i64 %pointerset_idx.us.1
  %pointerset_ptr.us.1 = getelementptr i8, ptr %87, i64 -16
  store float %83, ptr %pointerset_ptr.us.1, align 1
  %"new::Complex255.sroa.2.0.pointerset_ptr.sroa_idx.us.1" = getelementptr i8, ptr %87, i64 -12
  store float %85, ptr %"new::Complex255.sroa.2.0.pointerset_ptr.sroa_idx.us.1", align 1
  br label %L1945

L1190.preheader.split:                            ; preds = %L1190.preheader
  %88 = fadd float %41, %.sroa.0845.0
  %89 = fadd float %46, %.sroa.4.0
  %90 = fmul float %89, %8
  %91 = call float @llvm.fma.f32(float %"\CE\B1::Complex.unbox", float %88, float %90)
  %92 = fmul float %"\CE\B1::Complex.im_ptr.unbox", %88
  %93 = call float @llvm.fma.f32(float %"\CE\B1::Complex.unbox", float %89, float %92)
  %94 = shl i64 %value_phi815, 3
  %95 = getelementptr i8, ptr %4, i64 %94
  %pointerset_ptr = getelementptr i8, ptr %95, i64 -8
  store float %91, ptr %pointerset_ptr, align 1
  %"new::Complex255.sroa.2.0.pointerset_ptr.sroa_idx" = getelementptr i8, ptr %95, i64 -4
  store float %93, ptr %"new::Complex255.sroa.2.0.pointerset_ptr.sroa_idx", align 1
  %96 = fadd float %51, %.sroa.8846.0
  %97 = fadd float %56, %.sroa.12.0
  %98 = fmul float %97, %8
  %99 = call float @llvm.fma.f32(float %"\CE\B1::Complex.unbox", float %96, float %98)
  %100 = fmul float %"\CE\B1::Complex.im_ptr.unbox", %96
  %101 = call float @llvm.fma.f32(float %"\CE\B1::Complex.unbox", float %97, float %100)
  %102 = add i64 %value_phi815, 2
  %pointerset_idx.1 = shl i64 %102, 3
  %103 = getelementptr i8, ptr %4, i64 %pointerset_idx.1
  %pointerset_ptr.1 = getelementptr i8, ptr %103, i64 -16
  store float %99, ptr %pointerset_ptr.1, align 1
  %"new::Complex255.sroa.2.0.pointerset_ptr.sroa_idx.1" = getelementptr i8, ptr %103, i64 -12
  store float %101, ptr %"new::Complex255.sroa.2.0.pointerset_ptr.sroa_idx.1", align 1
  br label %L1945

L1945:                                            ; preds = %L1190.preheader.split, %L1190.preheader.split.us
  %.pre-phi = phi i64 [ %86, %L1190.preheader.split.us ], [ %102, %L1190.preheader.split ]
  %104 = add i64 %.pre-phi, 1
  %.not = icmp sgt i64 %104, %"m::Int64"
  br i1 %.not, label %L1947.preheader, label %L32

L1950:                                            ; preds = %L3269, %L1950.lr.ph
  %value_phi419831 = phi i64 [ %value_phi.lcssa, %L1950.lr.ph ], [ %156, %L3269 ]
  br i1 %.not793817, label %L1994, label %L1963.lr.ph

L1963.lr.ph:                                      ; preds = %L1950
  %105 = add i64 %value_phi419831, 2305843009213693951
  %106 = mul i64 %105, %"A::Array.size.sroa.0.0.copyload"
  %107 = add i64 %106, 2305843009213693951
  br label %L1963

L1963:                                            ; preds = %L1963, %L1963.lr.ph
  %value_phi424820 = phi <16 x float> [ zeroinitializer, %L1963.lr.ph ], [ %113, %L1963 ]
  %value_phi421819 = phi <16 x float> [ zeroinitializer, %L1963.lr.ph ], [ %116, %L1963 ]
  %value_phi420818 = phi i64 [ 1, %L1963.lr.ph ], [ %117, %L1963 ]
  %108 = shl i64 %value_phi420818, 3
  %gep833 = getelementptr i8, ptr %invariant.gep832, i64 %108
  %res.i764 = load <32 x float>, ptr %gep833, align 4
  %res.i765 = shufflevector <32 x float> %res.i764, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i766 = shufflevector <32 x float> %res.i764, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %109 = add i64 %107, %value_phi420818
  %110 = shl i64 %109, 3
  %111 = getelementptr i8, ptr %2, i64 %110
  %res.i767 = load <32 x float>, ptr %111, align 4
  %res.i768 = shufflevector <32 x float> %res.i767, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i769 = shufflevector <32 x float> %res.i767, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %112 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i768, <16 x float> %res.i765, <16 x float> %value_phi424820)
  %113 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i769, <16 x float> %res.i766, <16 x float> %112)
  %114 = fneg <16 x float> %res.i769
  %115 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i768, <16 x float> %res.i766, <16 x float> %value_phi421819)
  %116 = call <16 x float> @llvm.fma.v16f32(<16 x float> %114, <16 x float> %res.i765, <16 x float> %115)
  %117 = add i64 %value_phi420818, 16
  %118 = add i64 %value_phi420818, 31
  %.not793 = icmp sgt i64 %118, %"n::Int64"
  br i1 %.not793, label %L1994, label %L1963

L1994:                                            ; preds = %L1963, %L1950
  %value_phi420.lcssa = phi i64 [ 1, %L1950 ], [ %117, %L1963 ]
  %value_phi421.lcssa = phi <16 x float> [ zeroinitializer, %L1950 ], [ %116, %L1963 ]
  %value_phi424.lcssa = phi <16 x float> [ zeroinitializer, %L1950 ], [ %113, %L1963 ]
  %res.i770 = shufflevector <16 x float> %value_phi424.lcssa, <16 x float> poison, <8 x i32> <i32 0, i32 1, i32 2, i32 3, i32 4, i32 5, i32 6, i32 7>
  %res.i771 = shufflevector <16 x float> %value_phi424.lcssa, <16 x float> poison, <8 x i32> <i32 8, i32 9, i32 10, i32 11, i32 12, i32 13, i32 14, i32 15>
  %119 = fadd <8 x float> %res.i770, %res.i771
  %res.i772 = shufflevector <8 x float> %119, <8 x float> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i773 = shufflevector <8 x float> %119, <8 x float> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %120 = fadd <4 x float> %res.i772, %res.i773
  %res.i774 = shufflevector <4 x float> %120, <4 x float> poison, <2 x i32> <i32 0, i32 1>
  %res.i775 = shufflevector <4 x float> %120, <4 x float> poison, <2 x i32> <i32 2, i32 3>
  %121 = fadd <2 x float> %res.i774, %res.i775
  %res.i776 = shufflevector <2 x float> %121, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i777 = shufflevector <2 x float> %121, <2 x float> poison, <1 x i32> <i32 1>
  %122 = fadd <1 x float> %res.i776, %res.i777
  %123 = extractelement <1 x float> %122, i64 0
  %res.i778 = shufflevector <16 x float> %value_phi421.lcssa, <16 x float> poison, <8 x i32> <i32 0, i32 1, i32 2, i32 3, i32 4, i32 5, i32 6, i32 7>
  %res.i779 = shufflevector <16 x float> %value_phi421.lcssa, <16 x float> poison, <8 x i32> <i32 8, i32 9, i32 10, i32 11, i32 12, i32 13, i32 14, i32 15>
  %124 = fadd <8 x float> %res.i778, %res.i779
  %res.i780 = shufflevector <8 x float> %124, <8 x float> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i781 = shufflevector <8 x float> %124, <8 x float> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %125 = fadd <4 x float> %res.i780, %res.i781
  %res.i782 = shufflevector <4 x float> %125, <4 x float> poison, <2 x i32> <i32 0, i32 1>
  %res.i783 = shufflevector <4 x float> %125, <4 x float> poison, <2 x i32> <i32 2, i32 3>
  %126 = fadd <2 x float> %res.i782, %res.i783
  %res.i784 = shufflevector <2 x float> %126, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i785 = shufflevector <2 x float> %126, <2 x float> poison, <1 x i32> <i32 1>
  %127 = fadd <1 x float> %res.i784, %res.i785
  %128 = extractelement <1 x float> %127, i64 0
  %.not794824 = icmp sgt i64 %value_phi420.lcssa, %"n::Int64"
  br i1 %.not794824, label %L2541, label %L2539.lr.ph

L2539.lr.ph:                                      ; preds = %L1994
  %129 = add i64 %value_phi419831, 2305843009213693951
  %130 = mul i64 %129, %"A::Array.size.sroa.0.0.copyload"
  %131 = add i64 %130, 2305843009213693951
  br label %L2539

L2539:                                            ; preds = %L2539, %L2539.lr.ph
  %value_phi431827 = phi i64 [ %value_phi420.lcssa, %L2539.lr.ph ], [ %142, %L2539 ]
  %value_phi428826 = phi float [ 0.000000e+00, %L2539.lr.ph ], [ %141, %L2539 ]
  %value_phi427825 = phi float [ 0.000000e+00, %L2539.lr.ph ], [ %139, %L2539 ]
  %132 = getelementptr [2 x float], ptr %3, i64 %value_phi431827
  %133 = getelementptr [2 x float], ptr %132, i64 -1
  %pointerref433.sroa.0.0.copyload = load float, ptr %133, align 1
  %pointerref433.sroa.5.0..sroa_idx = getelementptr [2 x float], ptr %132, i64 -1, i64 1
  %pointerref433.sroa.5.0.copyload = load float, ptr %pointerref433.sroa.5.0..sroa_idx, align 1
  %134 = add i64 %131, %value_phi431827
  %135 = shl i64 %134, 3
  %136 = getelementptr i8, ptr %2, i64 %135
  %pointerref434.sroa.0.0.copyload = load float, ptr %136, align 1
  %pointerref434.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %136, i64 4
  %pointerref434.sroa.5.0.copyload = load float, ptr %pointerref434.sroa.5.0..sroa_idx, align 1
  %137 = fneg float %pointerref434.sroa.5.0.copyload
  %138 = call float @llvm.fma.f32(float %pointerref434.sroa.0.0.copyload, float %pointerref433.sroa.0.0.copyload, float %value_phi427825)
  %139 = call float @llvm.fma.f32(float %pointerref434.sroa.5.0.copyload, float %pointerref433.sroa.5.0.copyload, float %138)
  %140 = call float @llvm.fma.f32(float %pointerref434.sroa.0.0.copyload, float %pointerref433.sroa.5.0.copyload, float %value_phi428826)
  %141 = call float @llvm.fma.f32(float %137, float %pointerref433.sroa.0.0.copyload, float %140)
  %142 = add i64 %value_phi431827, 1
  %.not794 = icmp sgt i64 %142, %"n::Int64"
  br i1 %.not794, label %L2541, label %L2539

L2541:                                            ; preds = %L2539, %L1994
  %value_phi427.lcssa = phi float [ 0.000000e+00, %L1994 ], [ %139, %L2539 ]
  %value_phi428.lcssa = phi float [ 0.000000e+00, %L1994 ], [ %141, %L2539 ]
  %143 = fadd float %123, %value_phi427.lcssa
  %144 = fadd float %128, %value_phi428.lcssa
  br i1 %.not797, label %L2679, label %L3269

L2679:                                            ; preds = %L2541
  %145 = getelementptr [2 x float], ptr %4, i64 %value_phi419831
  %146 = getelementptr [2 x float], ptr %145, i64 -1
  %pointerref660.sroa.0.0.copyload = load float, ptr %146, align 1
  %pointerref660.sroa.4.0..sroa_idx = getelementptr [2 x float], ptr %145, i64 -1, i64 1
  %pointerref660.sroa.4.0.copyload = load float, ptr %pointerref660.sroa.4.0..sroa_idx, align 1
  %147 = fmul float %pointerref660.sroa.0.0.copyload, %"\CE\B2::Complex.unbox544"
  %148 = call float @llvm.fma.f32(float %11, float %pointerref660.sroa.4.0.copyload, float %147)
  %149 = fmul float %pointerref660.sroa.4.0.copyload, %"\CE\B2::Complex.unbox544"
  %150 = call float @llvm.fma.f32(float %"\CE\B2::Complex.im_ptr545.unbox", float %pointerref660.sroa.0.0.copyload, float %149)
  br label %L3269

L3269:                                            ; preds = %L2679, %L2541
  %value_phi546 = phi float [ -0.000000e+00, %L2541 ], [ %148, %L2679 ]
  %value_phi547 = phi float [ -0.000000e+00, %L2541 ], [ %150, %L2679 ]
  %151 = call float @llvm.fma.f32(float %12, float %144, float %value_phi546)
  %152 = call float @llvm.fma.f32(float %"\CE\B1::Complex.unbox550", float %143, float %151)
  %153 = call float @llvm.fma.f32(float %"\CE\B1::Complex.im_ptr548.unbox", float %143, float %value_phi547)
  %154 = call float @llvm.fma.f32(float %"\CE\B1::Complex.unbox550", float %144, float %153)
  %pointerset_idx557 = shl i64 %value_phi419831, 3
  %155 = getelementptr i8, ptr %4, i64 %pointerset_idx557
  %pointerset_ptr559 = getelementptr i8, ptr %155, i64 -8
  store float %152, ptr %pointerset_ptr559, align 1
  %"new::Complex556.sroa.2.0.pointerset_ptr559.sroa_idx" = getelementptr i8, ptr %155, i64 -4
  store float %154, ptr %"new::Complex556.sroa.2.0.pointerset_ptr559.sroa_idx", align 1
  %156 = add i64 %value_phi419831, 1
  %.not792 = icmp sgt i64 %156, %"m::Int64"
  br i1 %.not792, label %L3278, label %L1950

L3278:                                            ; preds = %L3269, %L1947.preheader
  ret void

guard_exit723:                                    ; preds = %guard_exit723, %guard_exit723.lr.ph
  %value_phi19813 = phi i64 [ %value_phi1.lcssa, %guard_exit723.lr.ph ], [ %175, %guard_exit723 ]
  %value_phi18812 = phi float [ 0.000000e+00, %guard_exit723.lr.ph ], [ %174, %guard_exit723 ]
  %value_phi17811 = phi float [ 0.000000e+00, %guard_exit723.lr.ph ], [ %172, %guard_exit723 ]
  %value_phi16810 = phi float [ 0.000000e+00, %guard_exit723.lr.ph ], [ %166, %guard_exit723 ]
  %value_phi15809 = phi float [ 0.000000e+00, %guard_exit723.lr.ph ], [ %164, %guard_exit723 ]
  %157 = getelementptr [2 x float], ptr %3, i64 %value_phi19813
  %158 = getelementptr [2 x float], ptr %157, i64 -1
  %pointerref.sroa.0.0.copyload = load float, ptr %158, align 1
  %pointerref.sroa.9.0..sroa_idx = getelementptr [2 x float], ptr %157, i64 -1, i64 1
  %pointerref.sroa.9.0.copyload = load float, ptr %pointerref.sroa.9.0..sroa_idx, align 1
  %159 = add i64 %59, %value_phi19813
  %160 = shl i64 %159, 3
  %161 = getelementptr i8, ptr %2, i64 %160
  %pointerref20.sroa.0.0.copyload = load float, ptr %161, align 1
  %pointerref20.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %161, i64 4
  %pointerref20.sroa.5.0.copyload = load float, ptr %pointerref20.sroa.5.0..sroa_idx, align 1
  %162 = fneg float %pointerref20.sroa.5.0.copyload
  %163 = call float @llvm.fma.f32(float %pointerref20.sroa.0.0.copyload, float %pointerref.sroa.0.0.copyload, float %value_phi15809)
  %164 = call float @llvm.fma.f32(float %pointerref20.sroa.5.0.copyload, float %pointerref.sroa.9.0.copyload, float %163)
  %165 = call float @llvm.fma.f32(float %pointerref20.sroa.0.0.copyload, float %pointerref.sroa.9.0.copyload, float %value_phi16810)
  %166 = call float @llvm.fma.f32(float %162, float %pointerref.sroa.0.0.copyload, float %165)
  %167 = add i64 %61, %value_phi19813
  %168 = shl i64 %167, 3
  %169 = getelementptr i8, ptr %2, i64 %168
  %pointerref29.sroa.0.0.copyload = load float, ptr %169, align 1
  %pointerref29.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %169, i64 4
  %pointerref29.sroa.5.0.copyload = load float, ptr %pointerref29.sroa.5.0..sroa_idx, align 1
  %170 = fneg float %pointerref29.sroa.5.0.copyload
  %171 = call float @llvm.fma.f32(float %pointerref29.sroa.0.0.copyload, float %pointerref.sroa.0.0.copyload, float %value_phi17811)
  %172 = call float @llvm.fma.f32(float %pointerref29.sroa.5.0.copyload, float %pointerref.sroa.9.0.copyload, float %171)
  %173 = call float @llvm.fma.f32(float %pointerref29.sroa.0.0.copyload, float %pointerref.sroa.9.0.copyload, float %value_phi18812)
  %174 = call float @llvm.fma.f32(float %170, float %pointerref.sroa.0.0.copyload, float %173)
  %175 = add i64 %value_phi19813, 1
  %.not787 = icmp sgt i64 %175, %"n::Int64"
  br i1 %.not787, label %L1190.preheader, label %guard_exit723
}
