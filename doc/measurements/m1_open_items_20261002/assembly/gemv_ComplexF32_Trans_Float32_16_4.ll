; Function Signature: gemv_kernel!(InnerBLAS.Vectorized{16, 4}, InnerBLAS.UnitStride, InnerBLAS.Trans, Float32, Array{Base.Complex{Float32}, 2}, Array{Base.Complex{Float32}, 1}, Float32, Array{Base.Complex{Float32}, 1}, Int64, Int64, Nothing)
; Function Attrs: noinline
define void @"julia_gemv_kernel!_11597"(float %"\CE\B1::Float32", ptr noundef nonnull align 8 dereferenceable(32) %"A::Array", ptr noundef nonnull align 8 dereferenceable(24) %"x::Array", float %"\CE\B2::Float32", ptr noundef nonnull align 8 dereferenceable(24) %"y::Array", i64 signext %"m::Int64", i64 signext %"n::Int64") #0 {
top:
  %0 = icmp sgt i64 %"m::Int64", 4611686018427387903
  br i1 %0, label %L4, label %L6

L4:                                               ; preds = %top
  call void @j_throw_vectorized_length_11765(ptr nonnull @"jl_sym#gemv!#11766.jit", i64 signext %"m::Int64") #10
  unreachable

L6:                                               ; preds = %top
  %1 = icmp sgt i64 %"n::Int64", 4611686018427387903
  br i1 %1, label %L9, label %L11

L9:                                               ; preds = %L6
  call void @j_throw_vectorized_length_11765(ptr nonnull @"jl_sym#gemv!#11766.jit", i64 signext %"n::Int64") #10
  unreachable

L11:                                              ; preds = %L6
  %2 = load ptr, ptr %"A::Array", align 8
  %"A::Array.size_ptr" = getelementptr inbounds i8, ptr %"A::Array", i64 16
  %"A::Array.size.sroa.0.0.copyload" = load i64, ptr %"A::Array.size_ptr", align 8
  %3 = load ptr, ptr %"x::Array", align 8
  %4 = load ptr, ptr %"y::Array", align 8
  %.not880 = icmp slt i64 %"m::Int64", 4
  br i1 %.not880, label %L2589.preheader, label %L32.lr.ph

L32.lr.ph:                                        ; preds = %L11
  %.not846852 = icmp slt i64 %"n::Int64", 16
  %invariant.gep = getelementptr i8, ptr %3, i64 -8
  %5 = fcmp une float %"\CE\B2::Float32", 0.000000e+00
  br label %L32

L2589.preheader:                                  ; preds = %L2587, %L11
  %value_phi.lcssa = phi i64 [ 1, %L11 ], [ %.pre-phi, %L2587 ]
  %.not849896 = icmp sgt i64 %value_phi.lcssa, %"m::Int64"
  br i1 %.not849896, label %L3439, label %L2592.lr.ph

L2592.lr.ph:                                      ; preds = %L2589.preheader
  %.not850883 = icmp slt i64 %"n::Int64", 16
  %invariant.gep898 = getelementptr i8, ptr %3, i64 -8
  %6 = fcmp une float %"\CE\B2::Float32", 0.000000e+00
  %7 = insertelement <2 x float> poison, float %"\CE\B1::Float32", i64 0
  %8 = shufflevector <2 x float> %7, <2 x float> poison, <2 x i32> zeroinitializer
  %9 = insertelement <2 x float> poison, float %"\CE\B2::Float32", i64 0
  %10 = shufflevector <2 x float> %9, <2 x float> poison, <2 x i32> zeroinitializer
  br label %L2592

L32:                                              ; preds = %L2587, %L32.lr.ph
  %value_phi881 = phi i64 [ 1, %L32.lr.ph ], [ %.pre-phi, %L2587 ]
  br i1 %.not846852, label %L157, label %L69.lr.ph

L69.lr.ph:                                        ; preds = %L32
  %11 = add i64 %value_phi881, 2305843009213693951
  %12 = mul i64 %11, %"A::Array.size.sroa.0.0.copyload"
  %13 = add i64 %12, 2305843009213693951
  %14 = mul i64 %value_phi881, %"A::Array.size.sroa.0.0.copyload"
  %15 = add i64 %14, 2305843009213693951
  %16 = add nuw nsw i64 %value_phi881, 1
  %17 = mul i64 %16, %"A::Array.size.sroa.0.0.copyload"
  %18 = add i64 %17, 2305843009213693951
  %19 = add nuw nsw i64 %value_phi881, 2
  %20 = mul i64 %19, %"A::Array.size.sroa.0.0.copyload"
  %21 = add i64 %20, 2305843009213693951
  br label %L69

L69:                                              ; preds = %L69, %L69.lr.ph
  %value_phi20861 = phi <16 x float> [ zeroinitializer, %L69.lr.ph ], [ %52, %L69 ]
  %value_phi18860 = phi <16 x float> [ zeroinitializer, %L69.lr.ph ], [ %44, %L69 ]
  %value_phi16859 = phi <16 x float> [ zeroinitializer, %L69.lr.ph ], [ %36, %L69 ]
  %value_phi14858 = phi <16 x float> [ zeroinitializer, %L69.lr.ph ], [ %28, %L69 ]
  %value_phi8857 = phi <16 x float> [ zeroinitializer, %L69.lr.ph ], [ %54, %L69 ]
  %value_phi6856 = phi <16 x float> [ zeroinitializer, %L69.lr.ph ], [ %46, %L69 ]
  %value_phi4855 = phi <16 x float> [ zeroinitializer, %L69.lr.ph ], [ %38, %L69 ]
  %value_phi2854 = phi <16 x float> [ zeroinitializer, %L69.lr.ph ], [ %30, %L69 ]
  %value_phi1853 = phi i64 [ 1, %L69.lr.ph ], [ %55, %L69 ]
  %22 = shl i64 %value_phi1853, 3
  %gep = getelementptr i8, ptr %invariant.gep, i64 %22
  %res.i = load <32 x float>, ptr %gep, align 4
  %res.i746 = shufflevector <32 x float> %res.i, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i747 = shufflevector <32 x float> %res.i, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %23 = add i64 %13, %value_phi1853
  %24 = shl i64 %23, 3
  %25 = getelementptr i8, ptr %2, i64 %24
  %res.i748 = load <32 x float>, ptr %25, align 4
  %res.i749 = shufflevector <32 x float> %res.i748, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i750 = shufflevector <32 x float> %res.i748, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %26 = fneg <16 x float> %res.i750
  %27 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i749, <16 x float> %res.i746, <16 x float> %value_phi14858)
  %28 = call <16 x float> @llvm.fma.v16f32(<16 x float> %26, <16 x float> %res.i747, <16 x float> %27)
  %29 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i749, <16 x float> %res.i747, <16 x float> %value_phi2854)
  %30 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i750, <16 x float> %res.i746, <16 x float> %29)
  %31 = add i64 %15, %value_phi1853
  %32 = shl i64 %31, 3
  %33 = getelementptr i8, ptr %2, i64 %32
  %res.i751 = load <32 x float>, ptr %33, align 4
  %res.i752 = shufflevector <32 x float> %res.i751, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i753 = shufflevector <32 x float> %res.i751, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %34 = fneg <16 x float> %res.i753
  %35 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i752, <16 x float> %res.i746, <16 x float> %value_phi16859)
  %36 = call <16 x float> @llvm.fma.v16f32(<16 x float> %34, <16 x float> %res.i747, <16 x float> %35)
  %37 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i752, <16 x float> %res.i747, <16 x float> %value_phi4855)
  %38 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i753, <16 x float> %res.i746, <16 x float> %37)
  %39 = add i64 %18, %value_phi1853
  %40 = shl i64 %39, 3
  %41 = getelementptr i8, ptr %2, i64 %40
  %res.i754 = load <32 x float>, ptr %41, align 4
  %res.i755 = shufflevector <32 x float> %res.i754, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i756 = shufflevector <32 x float> %res.i754, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %42 = fneg <16 x float> %res.i756
  %43 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i755, <16 x float> %res.i746, <16 x float> %value_phi18860)
  %44 = call <16 x float> @llvm.fma.v16f32(<16 x float> %42, <16 x float> %res.i747, <16 x float> %43)
  %45 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i755, <16 x float> %res.i747, <16 x float> %value_phi6856)
  %46 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i756, <16 x float> %res.i746, <16 x float> %45)
  %47 = add i64 %21, %value_phi1853
  %48 = shl i64 %47, 3
  %49 = getelementptr i8, ptr %2, i64 %48
  %res.i757 = load <32 x float>, ptr %49, align 4
  %res.i758 = shufflevector <32 x float> %res.i757, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i759 = shufflevector <32 x float> %res.i757, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %50 = fneg <16 x float> %res.i759
  %51 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i758, <16 x float> %res.i746, <16 x float> %value_phi20861)
  %52 = call <16 x float> @llvm.fma.v16f32(<16 x float> %50, <16 x float> %res.i747, <16 x float> %51)
  %53 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i758, <16 x float> %res.i747, <16 x float> %value_phi8857)
  %54 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i759, <16 x float> %res.i746, <16 x float> %53)
  %55 = add i64 %value_phi1853, 16
  %56 = add i64 %value_phi1853, 31
  %.not846 = icmp sgt i64 %56, %"n::Int64"
  br i1 %.not846, label %L157, label %L69

L157:                                             ; preds = %L69, %L32
  %value_phi1.lcssa = phi i64 [ 1, %L32 ], [ %55, %L69 ]
  %value_phi2.lcssa = phi <16 x float> [ zeroinitializer, %L32 ], [ %30, %L69 ]
  %value_phi4.lcssa = phi <16 x float> [ zeroinitializer, %L32 ], [ %38, %L69 ]
  %value_phi6.lcssa = phi <16 x float> [ zeroinitializer, %L32 ], [ %46, %L69 ]
  %value_phi8.lcssa = phi <16 x float> [ zeroinitializer, %L32 ], [ %54, %L69 ]
  %value_phi14.lcssa = phi <16 x float> [ zeroinitializer, %L32 ], [ %28, %L69 ]
  %value_phi16.lcssa = phi <16 x float> [ zeroinitializer, %L32 ], [ %36, %L69 ]
  %value_phi18.lcssa = phi <16 x float> [ zeroinitializer, %L32 ], [ %44, %L69 ]
  %value_phi20.lcssa = phi <16 x float> [ zeroinitializer, %L32 ], [ %52, %L69 ]
  %res.i760 = shufflevector <16 x float> %value_phi14.lcssa, <16 x float> poison, <8 x i32> <i32 0, i32 1, i32 2, i32 3, i32 4, i32 5, i32 6, i32 7>
  %res.i761 = shufflevector <16 x float> %value_phi14.lcssa, <16 x float> poison, <8 x i32> <i32 8, i32 9, i32 10, i32 11, i32 12, i32 13, i32 14, i32 15>
  %57 = fadd <8 x float> %res.i760, %res.i761
  %res.i762 = shufflevector <8 x float> %57, <8 x float> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i763 = shufflevector <8 x float> %57, <8 x float> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %58 = fadd <4 x float> %res.i762, %res.i763
  %res.i764 = shufflevector <4 x float> %58, <4 x float> poison, <2 x i32> <i32 0, i32 1>
  %res.i765 = shufflevector <4 x float> %58, <4 x float> poison, <2 x i32> <i32 2, i32 3>
  %59 = fadd <2 x float> %res.i764, %res.i765
  %res.i766 = shufflevector <2 x float> %59, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i767 = shufflevector <2 x float> %59, <2 x float> poison, <1 x i32> <i32 1>
  %60 = fadd <1 x float> %res.i766, %res.i767
  %61 = extractelement <1 x float> %60, i64 0
  %res.i768 = shufflevector <16 x float> %value_phi2.lcssa, <16 x float> poison, <8 x i32> <i32 0, i32 1, i32 2, i32 3, i32 4, i32 5, i32 6, i32 7>
  %res.i769 = shufflevector <16 x float> %value_phi2.lcssa, <16 x float> poison, <8 x i32> <i32 8, i32 9, i32 10, i32 11, i32 12, i32 13, i32 14, i32 15>
  %62 = fadd <8 x float> %res.i768, %res.i769
  %res.i770 = shufflevector <8 x float> %62, <8 x float> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i771 = shufflevector <8 x float> %62, <8 x float> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %63 = fadd <4 x float> %res.i770, %res.i771
  %res.i772 = shufflevector <4 x float> %63, <4 x float> poison, <2 x i32> <i32 0, i32 1>
  %res.i773 = shufflevector <4 x float> %63, <4 x float> poison, <2 x i32> <i32 2, i32 3>
  %64 = fadd <2 x float> %res.i772, %res.i773
  %res.i774 = shufflevector <2 x float> %64, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i775 = shufflevector <2 x float> %64, <2 x float> poison, <1 x i32> <i32 1>
  %65 = fadd <1 x float> %res.i774, %res.i775
  %66 = extractelement <1 x float> %65, i64 0
  %res.i776 = shufflevector <16 x float> %value_phi16.lcssa, <16 x float> poison, <8 x i32> <i32 0, i32 1, i32 2, i32 3, i32 4, i32 5, i32 6, i32 7>
  %res.i777 = shufflevector <16 x float> %value_phi16.lcssa, <16 x float> poison, <8 x i32> <i32 8, i32 9, i32 10, i32 11, i32 12, i32 13, i32 14, i32 15>
  %67 = fadd <8 x float> %res.i776, %res.i777
  %res.i778 = shufflevector <8 x float> %67, <8 x float> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i779 = shufflevector <8 x float> %67, <8 x float> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %68 = fadd <4 x float> %res.i778, %res.i779
  %res.i780 = shufflevector <4 x float> %68, <4 x float> poison, <2 x i32> <i32 0, i32 1>
  %res.i781 = shufflevector <4 x float> %68, <4 x float> poison, <2 x i32> <i32 2, i32 3>
  %69 = fadd <2 x float> %res.i780, %res.i781
  %res.i782 = shufflevector <2 x float> %69, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i783 = shufflevector <2 x float> %69, <2 x float> poison, <1 x i32> <i32 1>
  %70 = fadd <1 x float> %res.i782, %res.i783
  %71 = extractelement <1 x float> %70, i64 0
  %res.i784 = shufflevector <16 x float> %value_phi4.lcssa, <16 x float> poison, <8 x i32> <i32 0, i32 1, i32 2, i32 3, i32 4, i32 5, i32 6, i32 7>
  %res.i785 = shufflevector <16 x float> %value_phi4.lcssa, <16 x float> poison, <8 x i32> <i32 8, i32 9, i32 10, i32 11, i32 12, i32 13, i32 14, i32 15>
  %72 = fadd <8 x float> %res.i784, %res.i785
  %res.i786 = shufflevector <8 x float> %72, <8 x float> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i787 = shufflevector <8 x float> %72, <8 x float> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %73 = fadd <4 x float> %res.i786, %res.i787
  %res.i788 = shufflevector <4 x float> %73, <4 x float> poison, <2 x i32> <i32 0, i32 1>
  %res.i789 = shufflevector <4 x float> %73, <4 x float> poison, <2 x i32> <i32 2, i32 3>
  %74 = fadd <2 x float> %res.i788, %res.i789
  %res.i790 = shufflevector <2 x float> %74, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i791 = shufflevector <2 x float> %74, <2 x float> poison, <1 x i32> <i32 1>
  %75 = fadd <1 x float> %res.i790, %res.i791
  %76 = extractelement <1 x float> %75, i64 0
  %res.i792 = shufflevector <16 x float> %value_phi18.lcssa, <16 x float> poison, <8 x i32> <i32 0, i32 1, i32 2, i32 3, i32 4, i32 5, i32 6, i32 7>
  %res.i793 = shufflevector <16 x float> %value_phi18.lcssa, <16 x float> poison, <8 x i32> <i32 8, i32 9, i32 10, i32 11, i32 12, i32 13, i32 14, i32 15>
  %77 = fadd <8 x float> %res.i792, %res.i793
  %res.i794 = shufflevector <8 x float> %77, <8 x float> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i795 = shufflevector <8 x float> %77, <8 x float> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %78 = fadd <4 x float> %res.i794, %res.i795
  %res.i796 = shufflevector <4 x float> %78, <4 x float> poison, <2 x i32> <i32 0, i32 1>
  %res.i797 = shufflevector <4 x float> %78, <4 x float> poison, <2 x i32> <i32 2, i32 3>
  %79 = fadd <2 x float> %res.i796, %res.i797
  %res.i798 = shufflevector <2 x float> %79, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i799 = shufflevector <2 x float> %79, <2 x float> poison, <1 x i32> <i32 1>
  %80 = fadd <1 x float> %res.i798, %res.i799
  %81 = extractelement <1 x float> %80, i64 0
  %res.i800 = shufflevector <16 x float> %value_phi6.lcssa, <16 x float> poison, <8 x i32> <i32 0, i32 1, i32 2, i32 3, i32 4, i32 5, i32 6, i32 7>
  %res.i801 = shufflevector <16 x float> %value_phi6.lcssa, <16 x float> poison, <8 x i32> <i32 8, i32 9, i32 10, i32 11, i32 12, i32 13, i32 14, i32 15>
  %82 = fadd <8 x float> %res.i800, %res.i801
  %res.i802 = shufflevector <8 x float> %82, <8 x float> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i803 = shufflevector <8 x float> %82, <8 x float> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %83 = fadd <4 x float> %res.i802, %res.i803
  %res.i804 = shufflevector <4 x float> %83, <4 x float> poison, <2 x i32> <i32 0, i32 1>
  %res.i805 = shufflevector <4 x float> %83, <4 x float> poison, <2 x i32> <i32 2, i32 3>
  %84 = fadd <2 x float> %res.i804, %res.i805
  %res.i806 = shufflevector <2 x float> %84, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i807 = shufflevector <2 x float> %84, <2 x float> poison, <1 x i32> <i32 1>
  %85 = fadd <1 x float> %res.i806, %res.i807
  %86 = extractelement <1 x float> %85, i64 0
  %res.i808 = shufflevector <16 x float> %value_phi20.lcssa, <16 x float> poison, <8 x i32> <i32 0, i32 1, i32 2, i32 3, i32 4, i32 5, i32 6, i32 7>
  %res.i809 = shufflevector <16 x float> %value_phi20.lcssa, <16 x float> poison, <8 x i32> <i32 8, i32 9, i32 10, i32 11, i32 12, i32 13, i32 14, i32 15>
  %87 = fadd <8 x float> %res.i808, %res.i809
  %res.i810 = shufflevector <8 x float> %87, <8 x float> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i811 = shufflevector <8 x float> %87, <8 x float> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %88 = fadd <4 x float> %res.i810, %res.i811
  %res.i812 = shufflevector <4 x float> %88, <4 x float> poison, <2 x i32> <i32 0, i32 1>
  %res.i813 = shufflevector <4 x float> %88, <4 x float> poison, <2 x i32> <i32 2, i32 3>
  %89 = fadd <2 x float> %res.i812, %res.i813
  %res.i814 = shufflevector <2 x float> %89, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i815 = shufflevector <2 x float> %89, <2 x float> poison, <1 x i32> <i32 1>
  %90 = fadd <1 x float> %res.i814, %res.i815
  %91 = extractelement <1 x float> %90, i64 0
  %res.i816 = shufflevector <16 x float> %value_phi8.lcssa, <16 x float> poison, <8 x i32> <i32 0, i32 1, i32 2, i32 3, i32 4, i32 5, i32 6, i32 7>
  %res.i817 = shufflevector <16 x float> %value_phi8.lcssa, <16 x float> poison, <8 x i32> <i32 8, i32 9, i32 10, i32 11, i32 12, i32 13, i32 14, i32 15>
  %92 = fadd <8 x float> %res.i816, %res.i817
  %res.i818 = shufflevector <8 x float> %92, <8 x float> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i819 = shufflevector <8 x float> %92, <8 x float> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %93 = fadd <4 x float> %res.i818, %res.i819
  %res.i820 = shufflevector <4 x float> %93, <4 x float> poison, <2 x i32> <i32 0, i32 1>
  %res.i821 = shufflevector <4 x float> %93, <4 x float> poison, <2 x i32> <i32 2, i32 3>
  %94 = fadd <2 x float> %res.i820, %res.i821
  %res.i822 = shufflevector <2 x float> %94, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i823 = shufflevector <2 x float> %94, <2 x float> poison, <1 x i32> <i32 1>
  %95 = fadd <1 x float> %res.i822, %res.i823
  %96 = extractelement <1 x float> %95, i64 0
  %.not847870 = icmp sgt i64 %value_phi1.lcssa, %"n::Int64"
  br i1 %.not847870, label %L2312.preheader, label %guard_exit745.lr.ph

guard_exit745.lr.ph:                              ; preds = %L157
  %97 = add i64 %value_phi881, 2305843009213693951
  %98 = mul i64 %97, %"A::Array.size.sroa.0.0.copyload"
  %99 = add i64 %98, 2305843009213693951
  %100 = mul i64 %value_phi881, %"A::Array.size.sroa.0.0.copyload"
  %101 = add i64 %100, 2305843009213693951
  %102 = add nuw nsw i64 %value_phi881, 1
  %103 = mul i64 %102, %"A::Array.size.sroa.0.0.copyload"
  %104 = add i64 %103, 2305843009213693951
  %105 = add nuw nsw i64 %value_phi881, 2
  %106 = mul i64 %105, %"A::Array.size.sroa.0.0.copyload"
  %107 = add i64 %106, 2305843009213693951
  br label %guard_exit745

L2312.preheader:                                  ; preds = %guard_exit745, %L157
  %.sroa.0923.0 = phi float [ 0.000000e+00, %L157 ], [ %220, %guard_exit745 ]
  %.sroa.4.0 = phi float [ 0.000000e+00, %L157 ], [ %222, %guard_exit745 ]
  %.sroa.8924.0 = phi float [ 0.000000e+00, %L157 ], [ %228, %guard_exit745 ]
  %.sroa.12925.0 = phi float [ 0.000000e+00, %L157 ], [ %230, %guard_exit745 ]
  %.sroa.16.0 = phi float [ 0.000000e+00, %L157 ], [ %236, %guard_exit745 ]
  %.sroa.20.0 = phi float [ 0.000000e+00, %L157 ], [ %238, %guard_exit745 ]
  %.sroa.24.0 = phi float [ 0.000000e+00, %L157 ], [ %244, %guard_exit745 ]
  %.sroa.28.0 = phi float [ 0.000000e+00, %L157 ], [ %246, %guard_exit745 ]
  br i1 %5, label %L2312.preheader.split.us, label %L2312.preheader.split

L2312.preheader.split.us:                         ; preds = %L2312.preheader
  %108 = getelementptr [2 x float], ptr %4, i64 %value_phi881
  %109 = fadd float %61, %.sroa.0923.0
  %110 = fadd float %66, %.sroa.4.0
  %111 = getelementptr [2 x float], ptr %108, i64 -1
  %pointerref556.sroa.0.0.copyload.us = load float, ptr %111, align 1
  %pointerref556.sroa.2.0..sroa_idx.us = getelementptr [2 x float], ptr %108, i64 -1, i64 1
  %pointerref556.sroa.2.0.copyload.us = load float, ptr %pointerref556.sroa.2.0..sroa_idx.us, align 1
  %112 = fmul float %pointerref556.sroa.0.0.copyload.us, %"\CE\B2::Float32"
  %113 = fmul float %pointerref556.sroa.2.0.copyload.us, %"\CE\B2::Float32"
  %114 = call float @llvm.fma.f32(float %"\CE\B1::Float32", float %109, float %112)
  %115 = call float @llvm.fma.f32(float %"\CE\B1::Float32", float %110, float %113)
  %116 = shl i64 %value_phi881, 3
  %117 = getelementptr i8, ptr %4, i64 %116
  %pointerset_ptr.us = getelementptr i8, ptr %117, i64 -8
  store float %114, ptr %pointerset_ptr.us, align 1
  %"new::Complex503.sroa.2.0.pointerset_ptr.sroa_idx.us" = getelementptr i8, ptr %117, i64 -4
  store float %115, ptr %"new::Complex503.sroa.2.0.pointerset_ptr.sroa_idx.us", align 1
  %118 = fadd float %71, %.sroa.8924.0
  %119 = fadd float %76, %.sroa.12925.0
  %pointerref556.sroa.0.0.copyload.us.1 = load float, ptr %108, align 1
  %pointerref556.sroa.2.0..sroa_idx.us.1 = getelementptr [2 x float], ptr %4, i64 %value_phi881, i64 1
  %pointerref556.sroa.2.0.copyload.us.1 = load float, ptr %pointerref556.sroa.2.0..sroa_idx.us.1, align 1
  %120 = fmul float %pointerref556.sroa.0.0.copyload.us.1, %"\CE\B2::Float32"
  %121 = fmul float %pointerref556.sroa.2.0.copyload.us.1, %"\CE\B2::Float32"
  %122 = call float @llvm.fma.f32(float %"\CE\B1::Float32", float %118, float %120)
  %123 = call float @llvm.fma.f32(float %"\CE\B1::Float32", float %119, float %121)
  store float %122, ptr %117, align 1
  %"new::Complex503.sroa.2.0.pointerset_ptr.sroa_idx.us.1" = getelementptr i8, ptr %117, i64 4
  store float %123, ptr %"new::Complex503.sroa.2.0.pointerset_ptr.sroa_idx.us.1", align 1
  %124 = fadd float %81, %.sroa.16.0
  %125 = fadd float %86, %.sroa.20.0
  %126 = getelementptr [2 x float], ptr %108, i64 1
  %pointerref556.sroa.0.0.copyload.us.2 = load float, ptr %126, align 1
  %pointerref556.sroa.2.0..sroa_idx.us.2 = getelementptr [2 x float], ptr %108, i64 1, i64 1
  %pointerref556.sroa.2.0.copyload.us.2 = load float, ptr %pointerref556.sroa.2.0..sroa_idx.us.2, align 1
  %127 = fmul float %pointerref556.sroa.0.0.copyload.us.2, %"\CE\B2::Float32"
  %128 = fmul float %pointerref556.sroa.2.0.copyload.us.2, %"\CE\B2::Float32"
  %129 = call float @llvm.fma.f32(float %"\CE\B1::Float32", float %124, float %127)
  %130 = call float @llvm.fma.f32(float %"\CE\B1::Float32", float %125, float %128)
  %pointerset_ptr.us.2 = getelementptr i8, ptr %117, i64 8
  store float %129, ptr %pointerset_ptr.us.2, align 1
  %"new::Complex503.sroa.2.0.pointerset_ptr.sroa_idx.us.2" = getelementptr i8, ptr %117, i64 12
  store float %130, ptr %"new::Complex503.sroa.2.0.pointerset_ptr.sroa_idx.us.2", align 1
  %131 = fadd float %91, %.sroa.24.0
  %132 = fadd float %96, %.sroa.28.0
  %133 = getelementptr [2 x float], ptr %108, i64 2
  %pointerref556.sroa.0.0.copyload.us.3 = load float, ptr %133, align 1
  %pointerref556.sroa.2.0..sroa_idx.us.3 = getelementptr [2 x float], ptr %108, i64 2, i64 1
  %pointerref556.sroa.2.0.copyload.us.3 = load float, ptr %pointerref556.sroa.2.0..sroa_idx.us.3, align 1
  %134 = fmul float %pointerref556.sroa.0.0.copyload.us.3, %"\CE\B2::Float32"
  %135 = fmul float %pointerref556.sroa.2.0.copyload.us.3, %"\CE\B2::Float32"
  %136 = call float @llvm.fma.f32(float %"\CE\B1::Float32", float %131, float %134)
  %137 = call float @llvm.fma.f32(float %"\CE\B1::Float32", float %132, float %135)
  %138 = add i64 %value_phi881, 4
  %pointerset_idx.us.3 = shl i64 %138, 3
  %139 = getelementptr i8, ptr %4, i64 %pointerset_idx.us.3
  %pointerset_ptr.us.3 = getelementptr i8, ptr %139, i64 -16
  store float %136, ptr %pointerset_ptr.us.3, align 1
  %"new::Complex503.sroa.2.0.pointerset_ptr.sroa_idx.us.3" = getelementptr i8, ptr %139, i64 -12
  store float %137, ptr %"new::Complex503.sroa.2.0.pointerset_ptr.sroa_idx.us.3", align 1
  br label %L2587

L2312.preheader.split:                            ; preds = %L2312.preheader
  %140 = fadd float %61, %.sroa.0923.0
  %141 = fadd float %66, %.sroa.4.0
  %142 = fmul float %140, %"\CE\B1::Float32"
  %143 = fmul float %141, %"\CE\B1::Float32"
  %144 = shl i64 %value_phi881, 3
  %145 = getelementptr i8, ptr %4, i64 %144
  %pointerset_ptr = getelementptr i8, ptr %145, i64 -8
  store float %142, ptr %pointerset_ptr, align 1
  %"new::Complex503.sroa.2.0.pointerset_ptr.sroa_idx" = getelementptr i8, ptr %145, i64 -4
  store float %143, ptr %"new::Complex503.sroa.2.0.pointerset_ptr.sroa_idx", align 1
  %146 = fadd float %71, %.sroa.8924.0
  %147 = fadd float %76, %.sroa.12925.0
  %148 = fmul float %146, %"\CE\B1::Float32"
  %149 = fmul float %147, %"\CE\B1::Float32"
  store float %148, ptr %145, align 1
  %"new::Complex503.sroa.2.0.pointerset_ptr.sroa_idx.1" = getelementptr i8, ptr %145, i64 4
  store float %149, ptr %"new::Complex503.sroa.2.0.pointerset_ptr.sroa_idx.1", align 1
  %150 = fadd float %81, %.sroa.16.0
  %151 = fadd float %86, %.sroa.20.0
  %152 = fmul float %150, %"\CE\B1::Float32"
  %153 = fmul float %151, %"\CE\B1::Float32"
  %pointerset_ptr.2 = getelementptr i8, ptr %145, i64 8
  store float %152, ptr %pointerset_ptr.2, align 1
  %"new::Complex503.sroa.2.0.pointerset_ptr.sroa_idx.2" = getelementptr i8, ptr %145, i64 12
  store float %153, ptr %"new::Complex503.sroa.2.0.pointerset_ptr.sroa_idx.2", align 1
  %154 = fadd float %91, %.sroa.24.0
  %155 = fadd float %96, %.sroa.28.0
  %156 = fmul float %154, %"\CE\B1::Float32"
  %157 = fmul float %155, %"\CE\B1::Float32"
  %158 = add i64 %value_phi881, 4
  %pointerset_idx.3 = shl i64 %158, 3
  %159 = getelementptr i8, ptr %4, i64 %pointerset_idx.3
  %pointerset_ptr.3 = getelementptr i8, ptr %159, i64 -16
  store float %156, ptr %pointerset_ptr.3, align 1
  %"new::Complex503.sroa.2.0.pointerset_ptr.sroa_idx.3" = getelementptr i8, ptr %159, i64 -12
  store float %157, ptr %"new::Complex503.sroa.2.0.pointerset_ptr.sroa_idx.3", align 1
  br label %L2587

L2587:                                            ; preds = %L2312.preheader.split, %L2312.preheader.split.us
  %.pre-phi = phi i64 [ %138, %L2312.preheader.split.us ], [ %158, %L2312.preheader.split ]
  %160 = add i64 %.pre-phi, 3
  %.not = icmp sgt i64 %160, %"m::Int64"
  br i1 %.not, label %L2589.preheader, label %L32

L2592:                                            ; preds = %L3430, %L2592.lr.ph
  %value_phi557897 = phi i64 [ %value_phi.lcssa, %L2592.lr.ph ], [ %212, %L3430 ]
  br i1 %.not850883, label %L2636, label %L2605.lr.ph

L2605.lr.ph:                                      ; preds = %L2592
  %161 = add i64 %value_phi557897, 2305843009213693951
  %162 = mul i64 %161, %"A::Array.size.sroa.0.0.copyload"
  %163 = add i64 %162, 2305843009213693951
  br label %L2605

L2605:                                            ; preds = %L2605, %L2605.lr.ph
  %value_phi562886 = phi <16 x float> [ zeroinitializer, %L2605.lr.ph ], [ %170, %L2605 ]
  %value_phi559885 = phi <16 x float> [ zeroinitializer, %L2605.lr.ph ], [ %172, %L2605 ]
  %value_phi558884 = phi i64 [ 1, %L2605.lr.ph ], [ %173, %L2605 ]
  %164 = shl i64 %value_phi558884, 3
  %gep899 = getelementptr i8, ptr %invariant.gep898, i64 %164
  %res.i824 = load <32 x float>, ptr %gep899, align 4
  %res.i825 = shufflevector <32 x float> %res.i824, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i826 = shufflevector <32 x float> %res.i824, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %165 = add i64 %163, %value_phi558884
  %166 = shl i64 %165, 3
  %167 = getelementptr i8, ptr %2, i64 %166
  %res.i827 = load <32 x float>, ptr %167, align 4
  %res.i828 = shufflevector <32 x float> %res.i827, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i829 = shufflevector <32 x float> %res.i827, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %168 = fneg <16 x float> %res.i829
  %169 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i828, <16 x float> %res.i825, <16 x float> %value_phi562886)
  %170 = call <16 x float> @llvm.fma.v16f32(<16 x float> %168, <16 x float> %res.i826, <16 x float> %169)
  %171 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i828, <16 x float> %res.i826, <16 x float> %value_phi559885)
  %172 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i829, <16 x float> %res.i825, <16 x float> %171)
  %173 = add i64 %value_phi558884, 16
  %174 = add i64 %value_phi558884, 31
  %.not850 = icmp sgt i64 %174, %"n::Int64"
  br i1 %.not850, label %L2636, label %L2605

L2636:                                            ; preds = %L2605, %L2592
  %value_phi558.lcssa = phi i64 [ 1, %L2592 ], [ %173, %L2605 ]
  %value_phi559.lcssa = phi <16 x float> [ zeroinitializer, %L2592 ], [ %172, %L2605 ]
  %value_phi562.lcssa = phi <16 x float> [ zeroinitializer, %L2592 ], [ %170, %L2605 ]
  %res.i830 = shufflevector <16 x float> %value_phi562.lcssa, <16 x float> poison, <8 x i32> <i32 0, i32 1, i32 2, i32 3, i32 4, i32 5, i32 6, i32 7>
  %res.i831 = shufflevector <16 x float> %value_phi562.lcssa, <16 x float> poison, <8 x i32> <i32 8, i32 9, i32 10, i32 11, i32 12, i32 13, i32 14, i32 15>
  %175 = fadd <8 x float> %res.i830, %res.i831
  %res.i832 = shufflevector <8 x float> %175, <8 x float> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i833 = shufflevector <8 x float> %175, <8 x float> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %176 = fadd <4 x float> %res.i832, %res.i833
  %res.i834 = shufflevector <4 x float> %176, <4 x float> poison, <2 x i32> <i32 0, i32 1>
  %res.i835 = shufflevector <4 x float> %176, <4 x float> poison, <2 x i32> <i32 2, i32 3>
  %177 = fadd <2 x float> %res.i834, %res.i835
  %res.i836 = shufflevector <2 x float> %177, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i837 = shufflevector <2 x float> %177, <2 x float> poison, <1 x i32> <i32 1>
  %178 = fadd <1 x float> %res.i836, %res.i837
  %res.i838 = shufflevector <16 x float> %value_phi559.lcssa, <16 x float> poison, <8 x i32> <i32 0, i32 1, i32 2, i32 3, i32 4, i32 5, i32 6, i32 7>
  %res.i839 = shufflevector <16 x float> %value_phi559.lcssa, <16 x float> poison, <8 x i32> <i32 8, i32 9, i32 10, i32 11, i32 12, i32 13, i32 14, i32 15>
  %179 = fadd <8 x float> %res.i838, %res.i839
  %res.i840 = shufflevector <8 x float> %179, <8 x float> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i841 = shufflevector <8 x float> %179, <8 x float> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %180 = fadd <4 x float> %res.i840, %res.i841
  %res.i842 = shufflevector <4 x float> %180, <4 x float> poison, <2 x i32> <i32 0, i32 1>
  %res.i843 = shufflevector <4 x float> %180, <4 x float> poison, <2 x i32> <i32 2, i32 3>
  %181 = fadd <2 x float> %res.i842, %res.i843
  %res.i844 = shufflevector <2 x float> %181, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i845 = shufflevector <2 x float> %181, <2 x float> poison, <1 x i32> <i32 1>
  %182 = fadd <1 x float> %res.i844, %res.i845
  %.not851890 = icmp sgt i64 %value_phi558.lcssa, %"n::Int64"
  br i1 %.not851890, label %L3182, label %L3180.lr.ph

L3180.lr.ph:                                      ; preds = %L2636
  %183 = add i64 %value_phi557897, 2305843009213693951
  %184 = mul i64 %183, %"A::Array.size.sroa.0.0.copyload"
  %185 = add i64 %184, 2305843009213693951
  br label %L3180

L3180:                                            ; preds = %L3180, %L3180.lr.ph
  %value_phi569893 = phi i64 [ %value_phi558.lcssa, %L3180.lr.ph ], [ %201, %L3180 ]
  %186 = phi <2 x float> [ zeroinitializer, %L3180.lr.ph ], [ %200, %L3180 ]
  %187 = getelementptr [2 x float], ptr %3, i64 %value_phi569893
  %188 = getelementptr [2 x float], ptr %187, i64 -1
  %189 = add i64 %185, %value_phi569893
  %190 = shl i64 %189, 3
  %191 = getelementptr i8, ptr %2, i64 %190
  %pointerref572.sroa.0.0.copyload = load float, ptr %191, align 1
  %pointerref572.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %191, i64 4
  %pointerref572.sroa.5.0.copyload = load float, ptr %pointerref572.sroa.5.0..sroa_idx, align 1
  %192 = fneg float %pointerref572.sroa.5.0.copyload
  %193 = load <2 x float>, ptr %188, align 1
  %194 = shufflevector <2 x float> %193, <2 x float> poison, <2 x i32> <i32 1, i32 0>
  %195 = insertelement <2 x float> poison, float %pointerref572.sroa.0.0.copyload, i64 0
  %196 = shufflevector <2 x float> %195, <2 x float> poison, <2 x i32> zeroinitializer
  %197 = call <2 x float> @llvm.fma.v2f32(<2 x float> %196, <2 x float> %193, <2 x float> %186)
  %198 = insertelement <2 x float> poison, float %192, i64 0
  %199 = insertelement <2 x float> %198, float %pointerref572.sroa.5.0.copyload, i64 1
  %200 = call <2 x float> @llvm.fma.v2f32(<2 x float> %199, <2 x float> %194, <2 x float> %197)
  %201 = add i64 %value_phi569893, 1
  %.not851 = icmp sgt i64 %201, %"n::Int64"
  br i1 %.not851, label %L3182, label %L3180

L3182:                                            ; preds = %L3180, %L2636
  %202 = phi <2 x float> [ zeroinitializer, %L2636 ], [ %200, %L3180 ]
  %203 = shufflevector <1 x float> %178, <1 x float> %182, <2 x i32> <i32 0, i32 1>
  %204 = fadd <2 x float> %203, %202
  br i1 %6, label %L3187, label %L3430

L3187:                                            ; preds = %L3182
  %205 = getelementptr [2 x float], ptr %4, i64 %value_phi557897
  %206 = getelementptr [2 x float], ptr %205, i64 -1
  %207 = load <2 x float>, ptr %206, align 1
  %208 = fmul <2 x float> %207, %10
  br label %L3430

L3430:                                            ; preds = %L3187, %L3182
  %209 = phi <2 x float> [ %208, %L3187 ], [ <float -0.000000e+00, float -0.000000e+00>, %L3182 ]
  %210 = call <2 x float> @llvm.fma.v2f32(<2 x float> %8, <2 x float> %204, <2 x float> %209)
  %pointerset_idx689 = shl i64 %value_phi557897, 3
  %211 = getelementptr i8, ptr %4, i64 %pointerset_idx689
  %pointerset_ptr691 = getelementptr i8, ptr %211, i64 -8
  store <2 x float> %210, ptr %pointerset_ptr691, align 1
  %212 = add i64 %value_phi557897, 1
  %.not849 = icmp sgt i64 %212, %"m::Int64"
  br i1 %.not849, label %L3439, label %L2592

L3439:                                            ; preds = %L3430, %L2589.preheader
  ret void

guard_exit745:                                    ; preds = %guard_exit745, %guard_exit745.lr.ph
  %value_phi37879 = phi i64 [ %value_phi1.lcssa, %guard_exit745.lr.ph ], [ %247, %guard_exit745 ]
  %value_phi36878 = phi float [ 0.000000e+00, %guard_exit745.lr.ph ], [ %246, %guard_exit745 ]
  %value_phi35877 = phi float [ 0.000000e+00, %guard_exit745.lr.ph ], [ %244, %guard_exit745 ]
  %value_phi34876 = phi float [ 0.000000e+00, %guard_exit745.lr.ph ], [ %238, %guard_exit745 ]
  %value_phi33875 = phi float [ 0.000000e+00, %guard_exit745.lr.ph ], [ %236, %guard_exit745 ]
  %value_phi32874 = phi float [ 0.000000e+00, %guard_exit745.lr.ph ], [ %230, %guard_exit745 ]
  %value_phi31873 = phi float [ 0.000000e+00, %guard_exit745.lr.ph ], [ %228, %guard_exit745 ]
  %value_phi30872 = phi float [ 0.000000e+00, %guard_exit745.lr.ph ], [ %222, %guard_exit745 ]
  %value_phi29871 = phi float [ 0.000000e+00, %guard_exit745.lr.ph ], [ %220, %guard_exit745 ]
  %213 = getelementptr [2 x float], ptr %3, i64 %value_phi37879
  %214 = getelementptr [2 x float], ptr %213, i64 -1
  %pointerref.sroa.0.0.copyload = load float, ptr %214, align 1
  %pointerref.sroa.17.0..sroa_idx = getelementptr [2 x float], ptr %213, i64 -1, i64 1
  %pointerref.sroa.17.0.copyload = load float, ptr %pointerref.sroa.17.0..sroa_idx, align 1
  %215 = add i64 %99, %value_phi37879
  %216 = shl i64 %215, 3
  %217 = getelementptr i8, ptr %2, i64 %216
  %pointerref38.sroa.0.0.copyload = load float, ptr %217, align 1
  %pointerref38.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %217, i64 4
  %pointerref38.sroa.5.0.copyload = load float, ptr %pointerref38.sroa.5.0..sroa_idx, align 1
  %218 = fneg float %pointerref38.sroa.5.0.copyload
  %219 = call float @llvm.fma.f32(float %pointerref38.sroa.0.0.copyload, float %pointerref.sroa.0.0.copyload, float %value_phi29871)
  %220 = call float @llvm.fma.f32(float %218, float %pointerref.sroa.17.0.copyload, float %219)
  %221 = call float @llvm.fma.f32(float %pointerref38.sroa.0.0.copyload, float %pointerref.sroa.17.0.copyload, float %value_phi30872)
  %222 = call float @llvm.fma.f32(float %pointerref38.sroa.5.0.copyload, float %pointerref.sroa.0.0.copyload, float %221)
  %223 = add i64 %101, %value_phi37879
  %224 = shl i64 %223, 3
  %225 = getelementptr i8, ptr %2, i64 %224
  %pointerref48.sroa.0.0.copyload = load float, ptr %225, align 1
  %pointerref48.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %225, i64 4
  %pointerref48.sroa.5.0.copyload = load float, ptr %pointerref48.sroa.5.0..sroa_idx, align 1
  %226 = fneg float %pointerref48.sroa.5.0.copyload
  %227 = call float @llvm.fma.f32(float %pointerref48.sroa.0.0.copyload, float %pointerref.sroa.0.0.copyload, float %value_phi31873)
  %228 = call float @llvm.fma.f32(float %226, float %pointerref.sroa.17.0.copyload, float %227)
  %229 = call float @llvm.fma.f32(float %pointerref48.sroa.0.0.copyload, float %pointerref.sroa.17.0.copyload, float %value_phi32874)
  %230 = call float @llvm.fma.f32(float %pointerref48.sroa.5.0.copyload, float %pointerref.sroa.0.0.copyload, float %229)
  %231 = add i64 %104, %value_phi37879
  %232 = shl i64 %231, 3
  %233 = getelementptr i8, ptr %2, i64 %232
  %pointerref60.sroa.0.0.copyload = load float, ptr %233, align 1
  %pointerref60.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %233, i64 4
  %pointerref60.sroa.5.0.copyload = load float, ptr %pointerref60.sroa.5.0..sroa_idx, align 1
  %234 = fneg float %pointerref60.sroa.5.0.copyload
  %235 = call float @llvm.fma.f32(float %pointerref60.sroa.0.0.copyload, float %pointerref.sroa.0.0.copyload, float %value_phi33875)
  %236 = call float @llvm.fma.f32(float %234, float %pointerref.sroa.17.0.copyload, float %235)
  %237 = call float @llvm.fma.f32(float %pointerref60.sroa.0.0.copyload, float %pointerref.sroa.17.0.copyload, float %value_phi34876)
  %238 = call float @llvm.fma.f32(float %pointerref60.sroa.5.0.copyload, float %pointerref.sroa.0.0.copyload, float %237)
  %239 = add i64 %107, %value_phi37879
  %240 = shl i64 %239, 3
  %241 = getelementptr i8, ptr %2, i64 %240
  %pointerref72.sroa.0.0.copyload = load float, ptr %241, align 1
  %pointerref72.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %241, i64 4
  %pointerref72.sroa.5.0.copyload = load float, ptr %pointerref72.sroa.5.0..sroa_idx, align 1
  %242 = fneg float %pointerref72.sroa.5.0.copyload
  %243 = call float @llvm.fma.f32(float %pointerref72.sroa.0.0.copyload, float %pointerref.sroa.0.0.copyload, float %value_phi35877)
  %244 = call float @llvm.fma.f32(float %242, float %pointerref.sroa.17.0.copyload, float %243)
  %245 = call float @llvm.fma.f32(float %pointerref72.sroa.0.0.copyload, float %pointerref.sroa.17.0.copyload, float %value_phi36878)
  %246 = call float @llvm.fma.f32(float %pointerref72.sroa.5.0.copyload, float %pointerref.sroa.0.0.copyload, float %245)
  %247 = add i64 %value_phi37879, 1
  %.not847 = icmp sgt i64 %247, %"n::Int64"
  br i1 %.not847, label %L2312.preheader, label %guard_exit745
}
