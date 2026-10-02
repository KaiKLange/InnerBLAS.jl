; Function Signature: gemv_kernel!(InnerBLAS.Vectorized{16, 4}, InnerBLAS.UnitStride, InnerBLAS.ConjTrans, Base.Complex{Float32}, Array{Base.Complex{Float32}, 2}, Array{Base.Complex{Float32}, 1}, Base.Complex{Float32}, Array{Base.Complex{Float32}, 1}, Int64, Int64, Nothing)
; Function Attrs: noinline
define void @"julia_gemv_kernel!_11937"(ptr nocapture noundef nonnull readonly align 4 dereferenceable(8) %"\CE\B1::Complex", ptr noundef nonnull align 8 dereferenceable(32) %"A::Array", ptr noundef nonnull align 8 dereferenceable(24) %"x::Array", ptr nocapture noundef nonnull readonly align 4 dereferenceable(8) %"\CE\B2::Complex", ptr noundef nonnull align 8 dereferenceable(24) %"y::Array", i64 signext %"m::Int64", i64 signext %"n::Int64") #0 {
top:
  %0 = icmp sgt i64 %"m::Int64", 4611686018427387903
  br i1 %0, label %L4, label %L6

L4:                                               ; preds = %top
  call void @j_throw_vectorized_length_12105(ptr nonnull @"jl_sym#gemv!#12106.jit", i64 signext %"m::Int64") #9
  unreachable

L6:                                               ; preds = %top
  %1 = icmp sgt i64 %"n::Int64", 4611686018427387903
  br i1 %1, label %L9, label %L11

L9:                                               ; preds = %L6
  call void @j_throw_vectorized_length_12105(ptr nonnull @"jl_sym#gemv!#12106.jit", i64 signext %"n::Int64") #9
  unreachable

L11:                                              ; preds = %L6
  %2 = load ptr, ptr %"A::Array", align 8
  %"A::Array.size_ptr" = getelementptr inbounds i8, ptr %"A::Array", i64 16
  %"A::Array.size.sroa.0.0.copyload" = load i64, ptr %"A::Array.size_ptr", align 8
  %3 = load ptr, ptr %"x::Array", align 8
  %4 = load ptr, ptr %"y::Array", align 8
  %.not1108 = icmp slt i64 %"m::Int64", 4
  br i1 %.not1108, label %L3073.preheader, label %L32.lr.ph

L32.lr.ph:                                        ; preds = %L11
  %.not10681080 = icmp slt i64 %"n::Int64", 16
  %invariant.gep = getelementptr i8, ptr %3, i64 -8
  %"\CE\B2::Complex.unbox" = load float, ptr %"\CE\B2::Complex", align 4
  %5 = fcmp une float %"\CE\B2::Complex.unbox", 0.000000e+00
  %"\CE\B2::Complex.im_ptr" = getelementptr inbounds i8, ptr %"\CE\B2::Complex", i64 4
  %"\CE\B2::Complex.im_ptr.unbox" = load float, ptr %"\CE\B2::Complex.im_ptr", align 4
  %6 = fcmp une float %"\CE\B2::Complex.im_ptr.unbox", 0.000000e+00
  %.not1072 = or i1 %5, %6
  %7 = fneg float %"\CE\B2::Complex.im_ptr.unbox"
  %"\CE\B1::Complex.im_ptr" = getelementptr inbounds i8, ptr %"\CE\B1::Complex", i64 4
  %"\CE\B1::Complex.im_ptr.unbox" = load float, ptr %"\CE\B1::Complex.im_ptr", align 4
  %8 = fneg float %"\CE\B1::Complex.im_ptr.unbox"
  %"\CE\B1::Complex.unbox" = load float, ptr %"\CE\B1::Complex", align 4
  br label %L32

L3073.preheader:                                  ; preds = %L3071, %L11
  %value_phi.lcssa = phi i64 [ 1, %L11 ], [ %.pre-phi, %L3071 ]
  %.not10741124 = icmp sgt i64 %value_phi.lcssa, %"m::Int64"
  br i1 %.not10741124, label %L4404, label %L3076.lr.ph

L3076.lr.ph:                                      ; preds = %L3073.preheader
  %.not10751111 = icmp slt i64 %"n::Int64", 16
  %invariant.gep1126 = getelementptr i8, ptr %3, i64 -8
  %"\CE\B2::Complex.unbox788" = load float, ptr %"\CE\B2::Complex", align 4
  %9 = fcmp une float %"\CE\B2::Complex.unbox788", 0.000000e+00
  %"\CE\B2::Complex.im_ptr789" = getelementptr inbounds i8, ptr %"\CE\B2::Complex", i64 4
  %"\CE\B2::Complex.im_ptr789.unbox" = load float, ptr %"\CE\B2::Complex.im_ptr789", align 4
  %10 = fcmp une float %"\CE\B2::Complex.im_ptr789.unbox", 0.000000e+00
  %.not1079 = or i1 %9, %10
  %11 = fneg float %"\CE\B2::Complex.im_ptr789.unbox"
  %"\CE\B1::Complex.im_ptr792" = getelementptr inbounds i8, ptr %"\CE\B1::Complex", i64 4
  %"\CE\B1::Complex.im_ptr792.unbox" = load float, ptr %"\CE\B1::Complex.im_ptr792", align 4
  %12 = fneg float %"\CE\B1::Complex.im_ptr792.unbox"
  %"\CE\B1::Complex.unbox794" = load float, ptr %"\CE\B1::Complex", align 4
  br label %L3076

L32:                                              ; preds = %L3071, %L32.lr.ph
  %value_phi1109 = phi i64 [ 1, %L32.lr.ph ], [ %.pre-phi, %L3071 ]
  br i1 %.not10681080, label %L157, label %L69.lr.ph

L69.lr.ph:                                        ; preds = %L32
  %13 = add i64 %value_phi1109, 2305843009213693951
  %14 = mul i64 %13, %"A::Array.size.sroa.0.0.copyload"
  %15 = add i64 %14, 2305843009213693951
  %16 = mul i64 %value_phi1109, %"A::Array.size.sroa.0.0.copyload"
  %17 = add i64 %16, 2305843009213693951
  %18 = add nuw nsw i64 %value_phi1109, 1
  %19 = mul i64 %18, %"A::Array.size.sroa.0.0.copyload"
  %20 = add i64 %19, 2305843009213693951
  %21 = add nuw nsw i64 %value_phi1109, 2
  %22 = mul i64 %21, %"A::Array.size.sroa.0.0.copyload"
  %23 = add i64 %22, 2305843009213693951
  br label %L69

L69:                                              ; preds = %L69, %L69.lr.ph
  %value_phi201089 = phi <16 x float> [ zeroinitializer, %L69.lr.ph ], [ %53, %L69 ]
  %value_phi181088 = phi <16 x float> [ zeroinitializer, %L69.lr.ph ], [ %45, %L69 ]
  %value_phi161087 = phi <16 x float> [ zeroinitializer, %L69.lr.ph ], [ %37, %L69 ]
  %value_phi141086 = phi <16 x float> [ zeroinitializer, %L69.lr.ph ], [ %29, %L69 ]
  %value_phi81085 = phi <16 x float> [ zeroinitializer, %L69.lr.ph ], [ %56, %L69 ]
  %value_phi61084 = phi <16 x float> [ zeroinitializer, %L69.lr.ph ], [ %48, %L69 ]
  %value_phi41083 = phi <16 x float> [ zeroinitializer, %L69.lr.ph ], [ %40, %L69 ]
  %value_phi21082 = phi <16 x float> [ zeroinitializer, %L69.lr.ph ], [ %32, %L69 ]
  %value_phi11081 = phi i64 [ 1, %L69.lr.ph ], [ %57, %L69 ]
  %24 = shl i64 %value_phi11081, 3
  %gep = getelementptr i8, ptr %invariant.gep, i64 %24
  %res.i = load <32 x float>, ptr %gep, align 4
  %res.i968 = shufflevector <32 x float> %res.i, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i969 = shufflevector <32 x float> %res.i, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %25 = add i64 %15, %value_phi11081
  %26 = shl i64 %25, 3
  %27 = getelementptr i8, ptr %2, i64 %26
  %res.i970 = load <32 x float>, ptr %27, align 4
  %res.i971 = shufflevector <32 x float> %res.i970, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i972 = shufflevector <32 x float> %res.i970, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %28 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i971, <16 x float> %res.i968, <16 x float> %value_phi141086)
  %29 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i972, <16 x float> %res.i969, <16 x float> %28)
  %30 = fneg <16 x float> %res.i972
  %31 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i971, <16 x float> %res.i969, <16 x float> %value_phi21082)
  %32 = call <16 x float> @llvm.fma.v16f32(<16 x float> %30, <16 x float> %res.i968, <16 x float> %31)
  %33 = add i64 %17, %value_phi11081
  %34 = shl i64 %33, 3
  %35 = getelementptr i8, ptr %2, i64 %34
  %res.i973 = load <32 x float>, ptr %35, align 4
  %res.i974 = shufflevector <32 x float> %res.i973, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i975 = shufflevector <32 x float> %res.i973, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %36 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i974, <16 x float> %res.i968, <16 x float> %value_phi161087)
  %37 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i975, <16 x float> %res.i969, <16 x float> %36)
  %38 = fneg <16 x float> %res.i975
  %39 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i974, <16 x float> %res.i969, <16 x float> %value_phi41083)
  %40 = call <16 x float> @llvm.fma.v16f32(<16 x float> %38, <16 x float> %res.i968, <16 x float> %39)
  %41 = add i64 %20, %value_phi11081
  %42 = shl i64 %41, 3
  %43 = getelementptr i8, ptr %2, i64 %42
  %res.i976 = load <32 x float>, ptr %43, align 4
  %res.i977 = shufflevector <32 x float> %res.i976, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i978 = shufflevector <32 x float> %res.i976, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %44 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i977, <16 x float> %res.i968, <16 x float> %value_phi181088)
  %45 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i978, <16 x float> %res.i969, <16 x float> %44)
  %46 = fneg <16 x float> %res.i978
  %47 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i977, <16 x float> %res.i969, <16 x float> %value_phi61084)
  %48 = call <16 x float> @llvm.fma.v16f32(<16 x float> %46, <16 x float> %res.i968, <16 x float> %47)
  %49 = add i64 %23, %value_phi11081
  %50 = shl i64 %49, 3
  %51 = getelementptr i8, ptr %2, i64 %50
  %res.i979 = load <32 x float>, ptr %51, align 4
  %res.i980 = shufflevector <32 x float> %res.i979, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i981 = shufflevector <32 x float> %res.i979, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %52 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i980, <16 x float> %res.i968, <16 x float> %value_phi201089)
  %53 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i981, <16 x float> %res.i969, <16 x float> %52)
  %54 = fneg <16 x float> %res.i981
  %55 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i980, <16 x float> %res.i969, <16 x float> %value_phi81085)
  %56 = call <16 x float> @llvm.fma.v16f32(<16 x float> %54, <16 x float> %res.i968, <16 x float> %55)
  %57 = add i64 %value_phi11081, 16
  %58 = add i64 %value_phi11081, 31
  %.not1068 = icmp sgt i64 %58, %"n::Int64"
  br i1 %.not1068, label %L157, label %L69

L157:                                             ; preds = %L69, %L32
  %value_phi1.lcssa = phi i64 [ 1, %L32 ], [ %57, %L69 ]
  %value_phi2.lcssa = phi <16 x float> [ zeroinitializer, %L32 ], [ %32, %L69 ]
  %value_phi4.lcssa = phi <16 x float> [ zeroinitializer, %L32 ], [ %40, %L69 ]
  %value_phi6.lcssa = phi <16 x float> [ zeroinitializer, %L32 ], [ %48, %L69 ]
  %value_phi8.lcssa = phi <16 x float> [ zeroinitializer, %L32 ], [ %56, %L69 ]
  %value_phi14.lcssa = phi <16 x float> [ zeroinitializer, %L32 ], [ %29, %L69 ]
  %value_phi16.lcssa = phi <16 x float> [ zeroinitializer, %L32 ], [ %37, %L69 ]
  %value_phi18.lcssa = phi <16 x float> [ zeroinitializer, %L32 ], [ %45, %L69 ]
  %value_phi20.lcssa = phi <16 x float> [ zeroinitializer, %L32 ], [ %53, %L69 ]
  %res.i982 = shufflevector <16 x float> %value_phi14.lcssa, <16 x float> poison, <8 x i32> <i32 0, i32 1, i32 2, i32 3, i32 4, i32 5, i32 6, i32 7>
  %res.i983 = shufflevector <16 x float> %value_phi14.lcssa, <16 x float> poison, <8 x i32> <i32 8, i32 9, i32 10, i32 11, i32 12, i32 13, i32 14, i32 15>
  %59 = fadd <8 x float> %res.i982, %res.i983
  %res.i984 = shufflevector <8 x float> %59, <8 x float> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i985 = shufflevector <8 x float> %59, <8 x float> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %60 = fadd <4 x float> %res.i984, %res.i985
  %res.i986 = shufflevector <4 x float> %60, <4 x float> poison, <2 x i32> <i32 0, i32 1>
  %res.i987 = shufflevector <4 x float> %60, <4 x float> poison, <2 x i32> <i32 2, i32 3>
  %61 = fadd <2 x float> %res.i986, %res.i987
  %res.i988 = shufflevector <2 x float> %61, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i989 = shufflevector <2 x float> %61, <2 x float> poison, <1 x i32> <i32 1>
  %62 = fadd <1 x float> %res.i988, %res.i989
  %63 = extractelement <1 x float> %62, i64 0
  %res.i990 = shufflevector <16 x float> %value_phi2.lcssa, <16 x float> poison, <8 x i32> <i32 0, i32 1, i32 2, i32 3, i32 4, i32 5, i32 6, i32 7>
  %res.i991 = shufflevector <16 x float> %value_phi2.lcssa, <16 x float> poison, <8 x i32> <i32 8, i32 9, i32 10, i32 11, i32 12, i32 13, i32 14, i32 15>
  %64 = fadd <8 x float> %res.i990, %res.i991
  %res.i992 = shufflevector <8 x float> %64, <8 x float> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i993 = shufflevector <8 x float> %64, <8 x float> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %65 = fadd <4 x float> %res.i992, %res.i993
  %res.i994 = shufflevector <4 x float> %65, <4 x float> poison, <2 x i32> <i32 0, i32 1>
  %res.i995 = shufflevector <4 x float> %65, <4 x float> poison, <2 x i32> <i32 2, i32 3>
  %66 = fadd <2 x float> %res.i994, %res.i995
  %res.i996 = shufflevector <2 x float> %66, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i997 = shufflevector <2 x float> %66, <2 x float> poison, <1 x i32> <i32 1>
  %67 = fadd <1 x float> %res.i996, %res.i997
  %68 = extractelement <1 x float> %67, i64 0
  %res.i998 = shufflevector <16 x float> %value_phi16.lcssa, <16 x float> poison, <8 x i32> <i32 0, i32 1, i32 2, i32 3, i32 4, i32 5, i32 6, i32 7>
  %res.i999 = shufflevector <16 x float> %value_phi16.lcssa, <16 x float> poison, <8 x i32> <i32 8, i32 9, i32 10, i32 11, i32 12, i32 13, i32 14, i32 15>
  %69 = fadd <8 x float> %res.i998, %res.i999
  %res.i1000 = shufflevector <8 x float> %69, <8 x float> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i1001 = shufflevector <8 x float> %69, <8 x float> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %70 = fadd <4 x float> %res.i1000, %res.i1001
  %res.i1002 = shufflevector <4 x float> %70, <4 x float> poison, <2 x i32> <i32 0, i32 1>
  %res.i1003 = shufflevector <4 x float> %70, <4 x float> poison, <2 x i32> <i32 2, i32 3>
  %71 = fadd <2 x float> %res.i1002, %res.i1003
  %res.i1004 = shufflevector <2 x float> %71, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i1005 = shufflevector <2 x float> %71, <2 x float> poison, <1 x i32> <i32 1>
  %72 = fadd <1 x float> %res.i1004, %res.i1005
  %73 = extractelement <1 x float> %72, i64 0
  %res.i1006 = shufflevector <16 x float> %value_phi4.lcssa, <16 x float> poison, <8 x i32> <i32 0, i32 1, i32 2, i32 3, i32 4, i32 5, i32 6, i32 7>
  %res.i1007 = shufflevector <16 x float> %value_phi4.lcssa, <16 x float> poison, <8 x i32> <i32 8, i32 9, i32 10, i32 11, i32 12, i32 13, i32 14, i32 15>
  %74 = fadd <8 x float> %res.i1006, %res.i1007
  %res.i1008 = shufflevector <8 x float> %74, <8 x float> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i1009 = shufflevector <8 x float> %74, <8 x float> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %75 = fadd <4 x float> %res.i1008, %res.i1009
  %res.i1010 = shufflevector <4 x float> %75, <4 x float> poison, <2 x i32> <i32 0, i32 1>
  %res.i1011 = shufflevector <4 x float> %75, <4 x float> poison, <2 x i32> <i32 2, i32 3>
  %76 = fadd <2 x float> %res.i1010, %res.i1011
  %res.i1012 = shufflevector <2 x float> %76, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i1013 = shufflevector <2 x float> %76, <2 x float> poison, <1 x i32> <i32 1>
  %77 = fadd <1 x float> %res.i1012, %res.i1013
  %78 = extractelement <1 x float> %77, i64 0
  %res.i1014 = shufflevector <16 x float> %value_phi18.lcssa, <16 x float> poison, <8 x i32> <i32 0, i32 1, i32 2, i32 3, i32 4, i32 5, i32 6, i32 7>
  %res.i1015 = shufflevector <16 x float> %value_phi18.lcssa, <16 x float> poison, <8 x i32> <i32 8, i32 9, i32 10, i32 11, i32 12, i32 13, i32 14, i32 15>
  %79 = fadd <8 x float> %res.i1014, %res.i1015
  %res.i1016 = shufflevector <8 x float> %79, <8 x float> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i1017 = shufflevector <8 x float> %79, <8 x float> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %80 = fadd <4 x float> %res.i1016, %res.i1017
  %res.i1018 = shufflevector <4 x float> %80, <4 x float> poison, <2 x i32> <i32 0, i32 1>
  %res.i1019 = shufflevector <4 x float> %80, <4 x float> poison, <2 x i32> <i32 2, i32 3>
  %81 = fadd <2 x float> %res.i1018, %res.i1019
  %res.i1020 = shufflevector <2 x float> %81, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i1021 = shufflevector <2 x float> %81, <2 x float> poison, <1 x i32> <i32 1>
  %82 = fadd <1 x float> %res.i1020, %res.i1021
  %83 = extractelement <1 x float> %82, i64 0
  %res.i1022 = shufflevector <16 x float> %value_phi6.lcssa, <16 x float> poison, <8 x i32> <i32 0, i32 1, i32 2, i32 3, i32 4, i32 5, i32 6, i32 7>
  %res.i1023 = shufflevector <16 x float> %value_phi6.lcssa, <16 x float> poison, <8 x i32> <i32 8, i32 9, i32 10, i32 11, i32 12, i32 13, i32 14, i32 15>
  %84 = fadd <8 x float> %res.i1022, %res.i1023
  %res.i1024 = shufflevector <8 x float> %84, <8 x float> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i1025 = shufflevector <8 x float> %84, <8 x float> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %85 = fadd <4 x float> %res.i1024, %res.i1025
  %res.i1026 = shufflevector <4 x float> %85, <4 x float> poison, <2 x i32> <i32 0, i32 1>
  %res.i1027 = shufflevector <4 x float> %85, <4 x float> poison, <2 x i32> <i32 2, i32 3>
  %86 = fadd <2 x float> %res.i1026, %res.i1027
  %res.i1028 = shufflevector <2 x float> %86, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i1029 = shufflevector <2 x float> %86, <2 x float> poison, <1 x i32> <i32 1>
  %87 = fadd <1 x float> %res.i1028, %res.i1029
  %88 = extractelement <1 x float> %87, i64 0
  %res.i1030 = shufflevector <16 x float> %value_phi20.lcssa, <16 x float> poison, <8 x i32> <i32 0, i32 1, i32 2, i32 3, i32 4, i32 5, i32 6, i32 7>
  %res.i1031 = shufflevector <16 x float> %value_phi20.lcssa, <16 x float> poison, <8 x i32> <i32 8, i32 9, i32 10, i32 11, i32 12, i32 13, i32 14, i32 15>
  %89 = fadd <8 x float> %res.i1030, %res.i1031
  %res.i1032 = shufflevector <8 x float> %89, <8 x float> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i1033 = shufflevector <8 x float> %89, <8 x float> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %90 = fadd <4 x float> %res.i1032, %res.i1033
  %res.i1034 = shufflevector <4 x float> %90, <4 x float> poison, <2 x i32> <i32 0, i32 1>
  %res.i1035 = shufflevector <4 x float> %90, <4 x float> poison, <2 x i32> <i32 2, i32 3>
  %91 = fadd <2 x float> %res.i1034, %res.i1035
  %res.i1036 = shufflevector <2 x float> %91, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i1037 = shufflevector <2 x float> %91, <2 x float> poison, <1 x i32> <i32 1>
  %92 = fadd <1 x float> %res.i1036, %res.i1037
  %93 = extractelement <1 x float> %92, i64 0
  %res.i1038 = shufflevector <16 x float> %value_phi8.lcssa, <16 x float> poison, <8 x i32> <i32 0, i32 1, i32 2, i32 3, i32 4, i32 5, i32 6, i32 7>
  %res.i1039 = shufflevector <16 x float> %value_phi8.lcssa, <16 x float> poison, <8 x i32> <i32 8, i32 9, i32 10, i32 11, i32 12, i32 13, i32 14, i32 15>
  %94 = fadd <8 x float> %res.i1038, %res.i1039
  %res.i1040 = shufflevector <8 x float> %94, <8 x float> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i1041 = shufflevector <8 x float> %94, <8 x float> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %95 = fadd <4 x float> %res.i1040, %res.i1041
  %res.i1042 = shufflevector <4 x float> %95, <4 x float> poison, <2 x i32> <i32 0, i32 1>
  %res.i1043 = shufflevector <4 x float> %95, <4 x float> poison, <2 x i32> <i32 2, i32 3>
  %96 = fadd <2 x float> %res.i1042, %res.i1043
  %res.i1044 = shufflevector <2 x float> %96, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i1045 = shufflevector <2 x float> %96, <2 x float> poison, <1 x i32> <i32 1>
  %97 = fadd <1 x float> %res.i1044, %res.i1045
  %98 = extractelement <1 x float> %97, i64 0
  %.not10691098 = icmp sgt i64 %value_phi1.lcssa, %"n::Int64"
  br i1 %.not10691098, label %L2316.preheader, label %guard_exit967.lr.ph

guard_exit967.lr.ph:                              ; preds = %L157
  %99 = add i64 %value_phi1109, 2305843009213693951
  %100 = mul i64 %99, %"A::Array.size.sroa.0.0.copyload"
  %101 = add i64 %100, 2305843009213693951
  %102 = mul i64 %value_phi1109, %"A::Array.size.sroa.0.0.copyload"
  %103 = add i64 %102, 2305843009213693951
  %104 = add nuw nsw i64 %value_phi1109, 1
  %105 = mul i64 %104, %"A::Array.size.sroa.0.0.copyload"
  %106 = add i64 %105, 2305843009213693951
  %107 = add nuw nsw i64 %value_phi1109, 2
  %108 = mul i64 %107, %"A::Array.size.sroa.0.0.copyload"
  %109 = add i64 %108, 2305843009213693951
  br label %guard_exit967

L2316.preheader:                                  ; preds = %guard_exit967, %L157
  %.sroa.01151.0 = phi float [ 0.000000e+00, %L157 ], [ %246, %guard_exit967 ]
  %.sroa.4.0 = phi float [ 0.000000e+00, %L157 ], [ %248, %guard_exit967 ]
  %.sroa.81152.0 = phi float [ 0.000000e+00, %L157 ], [ %254, %guard_exit967 ]
  %.sroa.121153.0 = phi float [ 0.000000e+00, %L157 ], [ %256, %guard_exit967 ]
  %.sroa.16.0 = phi float [ 0.000000e+00, %L157 ], [ %262, %guard_exit967 ]
  %.sroa.20.0 = phi float [ 0.000000e+00, %L157 ], [ %264, %guard_exit967 ]
  %.sroa.24.0 = phi float [ 0.000000e+00, %L157 ], [ %270, %guard_exit967 ]
  %.sroa.28.0 = phi float [ 0.000000e+00, %L157 ], [ %272, %guard_exit967 ]
  br i1 %.not1072, label %L2316.preheader.split.us, label %L2316.preheader.split

L2316.preheader.split.us:                         ; preds = %L2316.preheader
  %110 = getelementptr [2 x float], ptr %4, i64 %value_phi1109
  %111 = fadd float %63, %.sroa.01151.0
  %112 = fadd float %68, %.sroa.4.0
  %113 = getelementptr [2 x float], ptr %110, i64 -1
  %pointerref603.sroa.0.0.copyload.us = load float, ptr %113, align 1
  %pointerref603.sroa.4.0..sroa_idx.us = getelementptr [2 x float], ptr %110, i64 -1, i64 1
  %pointerref603.sroa.4.0.copyload.us = load float, ptr %pointerref603.sroa.4.0..sroa_idx.us, align 1
  %114 = fmul float %pointerref603.sroa.0.0.copyload.us, %"\CE\B2::Complex.unbox"
  %115 = call float @llvm.fma.f32(float %7, float %pointerref603.sroa.4.0.copyload.us, float %114)
  %116 = fmul float %pointerref603.sroa.4.0.copyload.us, %"\CE\B2::Complex.unbox"
  %117 = call float @llvm.fma.f32(float %"\CE\B2::Complex.im_ptr.unbox", float %pointerref603.sroa.0.0.copyload.us, float %116)
  %118 = call float @llvm.fma.f32(float %8, float %112, float %115)
  %119 = call float @llvm.fma.f32(float %"\CE\B1::Complex.unbox", float %111, float %118)
  %120 = call float @llvm.fma.f32(float %"\CE\B1::Complex.im_ptr.unbox", float %111, float %117)
  %121 = call float @llvm.fma.f32(float %"\CE\B1::Complex.unbox", float %112, float %120)
  %122 = shl i64 %value_phi1109, 3
  %123 = getelementptr i8, ptr %4, i64 %122
  %pointerset_ptr.us = getelementptr i8, ptr %123, i64 -8
  store float %119, ptr %pointerset_ptr.us, align 1
  %"new::Complex499.sroa.2.0.pointerset_ptr.sroa_idx.us" = getelementptr i8, ptr %123, i64 -4
  store float %121, ptr %"new::Complex499.sroa.2.0.pointerset_ptr.sroa_idx.us", align 1
  %124 = fadd float %73, %.sroa.81152.0
  %125 = fadd float %78, %.sroa.121153.0
  %pointerref603.sroa.0.0.copyload.us.1 = load float, ptr %110, align 1
  %pointerref603.sroa.4.0..sroa_idx.us.1 = getelementptr [2 x float], ptr %4, i64 %value_phi1109, i64 1
  %pointerref603.sroa.4.0.copyload.us.1 = load float, ptr %pointerref603.sroa.4.0..sroa_idx.us.1, align 1
  %126 = fmul float %pointerref603.sroa.0.0.copyload.us.1, %"\CE\B2::Complex.unbox"
  %127 = call float @llvm.fma.f32(float %7, float %pointerref603.sroa.4.0.copyload.us.1, float %126)
  %128 = fmul float %pointerref603.sroa.4.0.copyload.us.1, %"\CE\B2::Complex.unbox"
  %129 = call float @llvm.fma.f32(float %"\CE\B2::Complex.im_ptr.unbox", float %pointerref603.sroa.0.0.copyload.us.1, float %128)
  %130 = call float @llvm.fma.f32(float %8, float %125, float %127)
  %131 = call float @llvm.fma.f32(float %"\CE\B1::Complex.unbox", float %124, float %130)
  %132 = call float @llvm.fma.f32(float %"\CE\B1::Complex.im_ptr.unbox", float %124, float %129)
  %133 = call float @llvm.fma.f32(float %"\CE\B1::Complex.unbox", float %125, float %132)
  store float %131, ptr %123, align 1
  %"new::Complex499.sroa.2.0.pointerset_ptr.sroa_idx.us.1" = getelementptr i8, ptr %123, i64 4
  store float %133, ptr %"new::Complex499.sroa.2.0.pointerset_ptr.sroa_idx.us.1", align 1
  %134 = fadd float %83, %.sroa.16.0
  %135 = fadd float %88, %.sroa.20.0
  %136 = getelementptr [2 x float], ptr %110, i64 1
  %pointerref603.sroa.0.0.copyload.us.2 = load float, ptr %136, align 1
  %pointerref603.sroa.4.0..sroa_idx.us.2 = getelementptr [2 x float], ptr %110, i64 1, i64 1
  %pointerref603.sroa.4.0.copyload.us.2 = load float, ptr %pointerref603.sroa.4.0..sroa_idx.us.2, align 1
  %137 = fmul float %pointerref603.sroa.0.0.copyload.us.2, %"\CE\B2::Complex.unbox"
  %138 = call float @llvm.fma.f32(float %7, float %pointerref603.sroa.4.0.copyload.us.2, float %137)
  %139 = fmul float %pointerref603.sroa.4.0.copyload.us.2, %"\CE\B2::Complex.unbox"
  %140 = call float @llvm.fma.f32(float %"\CE\B2::Complex.im_ptr.unbox", float %pointerref603.sroa.0.0.copyload.us.2, float %139)
  %141 = call float @llvm.fma.f32(float %8, float %135, float %138)
  %142 = call float @llvm.fma.f32(float %"\CE\B1::Complex.unbox", float %134, float %141)
  %143 = call float @llvm.fma.f32(float %"\CE\B1::Complex.im_ptr.unbox", float %134, float %140)
  %144 = call float @llvm.fma.f32(float %"\CE\B1::Complex.unbox", float %135, float %143)
  %pointerset_ptr.us.2 = getelementptr i8, ptr %123, i64 8
  store float %142, ptr %pointerset_ptr.us.2, align 1
  %"new::Complex499.sroa.2.0.pointerset_ptr.sroa_idx.us.2" = getelementptr i8, ptr %123, i64 12
  store float %144, ptr %"new::Complex499.sroa.2.0.pointerset_ptr.sroa_idx.us.2", align 1
  %145 = fadd float %93, %.sroa.24.0
  %146 = fadd float %98, %.sroa.28.0
  %147 = getelementptr [2 x float], ptr %110, i64 2
  %pointerref603.sroa.0.0.copyload.us.3 = load float, ptr %147, align 1
  %pointerref603.sroa.4.0..sroa_idx.us.3 = getelementptr [2 x float], ptr %110, i64 2, i64 1
  %pointerref603.sroa.4.0.copyload.us.3 = load float, ptr %pointerref603.sroa.4.0..sroa_idx.us.3, align 1
  %148 = fmul float %pointerref603.sroa.0.0.copyload.us.3, %"\CE\B2::Complex.unbox"
  %149 = call float @llvm.fma.f32(float %7, float %pointerref603.sroa.4.0.copyload.us.3, float %148)
  %150 = fmul float %pointerref603.sroa.4.0.copyload.us.3, %"\CE\B2::Complex.unbox"
  %151 = call float @llvm.fma.f32(float %"\CE\B2::Complex.im_ptr.unbox", float %pointerref603.sroa.0.0.copyload.us.3, float %150)
  %152 = call float @llvm.fma.f32(float %8, float %146, float %149)
  %153 = call float @llvm.fma.f32(float %"\CE\B1::Complex.unbox", float %145, float %152)
  %154 = call float @llvm.fma.f32(float %"\CE\B1::Complex.im_ptr.unbox", float %145, float %151)
  %155 = call float @llvm.fma.f32(float %"\CE\B1::Complex.unbox", float %146, float %154)
  %156 = add i64 %value_phi1109, 4
  %pointerset_idx.us.3 = shl i64 %156, 3
  %157 = getelementptr i8, ptr %4, i64 %pointerset_idx.us.3
  %pointerset_ptr.us.3 = getelementptr i8, ptr %157, i64 -16
  store float %153, ptr %pointerset_ptr.us.3, align 1
  %"new::Complex499.sroa.2.0.pointerset_ptr.sroa_idx.us.3" = getelementptr i8, ptr %157, i64 -12
  store float %155, ptr %"new::Complex499.sroa.2.0.pointerset_ptr.sroa_idx.us.3", align 1
  br label %L3071

L2316.preheader.split:                            ; preds = %L2316.preheader
  %158 = fadd float %63, %.sroa.01151.0
  %159 = fadd float %68, %.sroa.4.0
  %160 = fmul float %159, %8
  %161 = call float @llvm.fma.f32(float %"\CE\B1::Complex.unbox", float %158, float %160)
  %162 = fmul float %"\CE\B1::Complex.im_ptr.unbox", %158
  %163 = call float @llvm.fma.f32(float %"\CE\B1::Complex.unbox", float %159, float %162)
  %164 = shl i64 %value_phi1109, 3
  %165 = getelementptr i8, ptr %4, i64 %164
  %pointerset_ptr = getelementptr i8, ptr %165, i64 -8
  store float %161, ptr %pointerset_ptr, align 1
  %"new::Complex499.sroa.2.0.pointerset_ptr.sroa_idx" = getelementptr i8, ptr %165, i64 -4
  store float %163, ptr %"new::Complex499.sroa.2.0.pointerset_ptr.sroa_idx", align 1
  %166 = fadd float %73, %.sroa.81152.0
  %167 = fadd float %78, %.sroa.121153.0
  %168 = fmul float %167, %8
  %169 = call float @llvm.fma.f32(float %"\CE\B1::Complex.unbox", float %166, float %168)
  %170 = fmul float %"\CE\B1::Complex.im_ptr.unbox", %166
  %171 = call float @llvm.fma.f32(float %"\CE\B1::Complex.unbox", float %167, float %170)
  store float %169, ptr %165, align 1
  %"new::Complex499.sroa.2.0.pointerset_ptr.sroa_idx.1" = getelementptr i8, ptr %165, i64 4
  store float %171, ptr %"new::Complex499.sroa.2.0.pointerset_ptr.sroa_idx.1", align 1
  %172 = fadd float %83, %.sroa.16.0
  %173 = fadd float %88, %.sroa.20.0
  %174 = fmul float %173, %8
  %175 = call float @llvm.fma.f32(float %"\CE\B1::Complex.unbox", float %172, float %174)
  %176 = fmul float %"\CE\B1::Complex.im_ptr.unbox", %172
  %177 = call float @llvm.fma.f32(float %"\CE\B1::Complex.unbox", float %173, float %176)
  %pointerset_ptr.2 = getelementptr i8, ptr %165, i64 8
  store float %175, ptr %pointerset_ptr.2, align 1
  %"new::Complex499.sroa.2.0.pointerset_ptr.sroa_idx.2" = getelementptr i8, ptr %165, i64 12
  store float %177, ptr %"new::Complex499.sroa.2.0.pointerset_ptr.sroa_idx.2", align 1
  %178 = fadd float %93, %.sroa.24.0
  %179 = fadd float %98, %.sroa.28.0
  %180 = fmul float %179, %8
  %181 = call float @llvm.fma.f32(float %"\CE\B1::Complex.unbox", float %178, float %180)
  %182 = fmul float %"\CE\B1::Complex.im_ptr.unbox", %178
  %183 = call float @llvm.fma.f32(float %"\CE\B1::Complex.unbox", float %179, float %182)
  %184 = add i64 %value_phi1109, 4
  %pointerset_idx.3 = shl i64 %184, 3
  %185 = getelementptr i8, ptr %4, i64 %pointerset_idx.3
  %pointerset_ptr.3 = getelementptr i8, ptr %185, i64 -16
  store float %181, ptr %pointerset_ptr.3, align 1
  %"new::Complex499.sroa.2.0.pointerset_ptr.sroa_idx.3" = getelementptr i8, ptr %185, i64 -12
  store float %183, ptr %"new::Complex499.sroa.2.0.pointerset_ptr.sroa_idx.3", align 1
  br label %L3071

L3071:                                            ; preds = %L2316.preheader.split, %L2316.preheader.split.us
  %.pre-phi = phi i64 [ %156, %L2316.preheader.split.us ], [ %184, %L2316.preheader.split ]
  %186 = add i64 %.pre-phi, 3
  %.not = icmp sgt i64 %186, %"m::Int64"
  br i1 %.not, label %L3073.preheader, label %L32

L3076:                                            ; preds = %L4395, %L3076.lr.ph
  %value_phi6631125 = phi i64 [ %value_phi.lcssa, %L3076.lr.ph ], [ %238, %L4395 ]
  br i1 %.not10751111, label %L3120, label %L3089.lr.ph

L3089.lr.ph:                                      ; preds = %L3076
  %187 = add i64 %value_phi6631125, 2305843009213693951
  %188 = mul i64 %187, %"A::Array.size.sroa.0.0.copyload"
  %189 = add i64 %188, 2305843009213693951
  br label %L3089

L3089:                                            ; preds = %L3089, %L3089.lr.ph
  %value_phi6681114 = phi <16 x float> [ zeroinitializer, %L3089.lr.ph ], [ %195, %L3089 ]
  %value_phi6651113 = phi <16 x float> [ zeroinitializer, %L3089.lr.ph ], [ %198, %L3089 ]
  %value_phi6641112 = phi i64 [ 1, %L3089.lr.ph ], [ %199, %L3089 ]
  %190 = shl i64 %value_phi6641112, 3
  %gep1127 = getelementptr i8, ptr %invariant.gep1126, i64 %190
  %res.i1046 = load <32 x float>, ptr %gep1127, align 4
  %res.i1047 = shufflevector <32 x float> %res.i1046, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i1048 = shufflevector <32 x float> %res.i1046, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %191 = add i64 %189, %value_phi6641112
  %192 = shl i64 %191, 3
  %193 = getelementptr i8, ptr %2, i64 %192
  %res.i1049 = load <32 x float>, ptr %193, align 4
  %res.i1050 = shufflevector <32 x float> %res.i1049, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i1051 = shufflevector <32 x float> %res.i1049, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %194 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i1050, <16 x float> %res.i1047, <16 x float> %value_phi6681114)
  %195 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i1051, <16 x float> %res.i1048, <16 x float> %194)
  %196 = fneg <16 x float> %res.i1051
  %197 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i1050, <16 x float> %res.i1048, <16 x float> %value_phi6651113)
  %198 = call <16 x float> @llvm.fma.v16f32(<16 x float> %196, <16 x float> %res.i1047, <16 x float> %197)
  %199 = add i64 %value_phi6641112, 16
  %200 = add i64 %value_phi6641112, 31
  %.not1075 = icmp sgt i64 %200, %"n::Int64"
  br i1 %.not1075, label %L3120, label %L3089

L3120:                                            ; preds = %L3089, %L3076
  %value_phi664.lcssa = phi i64 [ 1, %L3076 ], [ %199, %L3089 ]
  %value_phi665.lcssa = phi <16 x float> [ zeroinitializer, %L3076 ], [ %198, %L3089 ]
  %value_phi668.lcssa = phi <16 x float> [ zeroinitializer, %L3076 ], [ %195, %L3089 ]
  %res.i1052 = shufflevector <16 x float> %value_phi668.lcssa, <16 x float> poison, <8 x i32> <i32 0, i32 1, i32 2, i32 3, i32 4, i32 5, i32 6, i32 7>
  %res.i1053 = shufflevector <16 x float> %value_phi668.lcssa, <16 x float> poison, <8 x i32> <i32 8, i32 9, i32 10, i32 11, i32 12, i32 13, i32 14, i32 15>
  %201 = fadd <8 x float> %res.i1052, %res.i1053
  %res.i1054 = shufflevector <8 x float> %201, <8 x float> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i1055 = shufflevector <8 x float> %201, <8 x float> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %202 = fadd <4 x float> %res.i1054, %res.i1055
  %res.i1056 = shufflevector <4 x float> %202, <4 x float> poison, <2 x i32> <i32 0, i32 1>
  %res.i1057 = shufflevector <4 x float> %202, <4 x float> poison, <2 x i32> <i32 2, i32 3>
  %203 = fadd <2 x float> %res.i1056, %res.i1057
  %res.i1058 = shufflevector <2 x float> %203, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i1059 = shufflevector <2 x float> %203, <2 x float> poison, <1 x i32> <i32 1>
  %204 = fadd <1 x float> %res.i1058, %res.i1059
  %205 = extractelement <1 x float> %204, i64 0
  %res.i1060 = shufflevector <16 x float> %value_phi665.lcssa, <16 x float> poison, <8 x i32> <i32 0, i32 1, i32 2, i32 3, i32 4, i32 5, i32 6, i32 7>
  %res.i1061 = shufflevector <16 x float> %value_phi665.lcssa, <16 x float> poison, <8 x i32> <i32 8, i32 9, i32 10, i32 11, i32 12, i32 13, i32 14, i32 15>
  %206 = fadd <8 x float> %res.i1060, %res.i1061
  %res.i1062 = shufflevector <8 x float> %206, <8 x float> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i1063 = shufflevector <8 x float> %206, <8 x float> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %207 = fadd <4 x float> %res.i1062, %res.i1063
  %res.i1064 = shufflevector <4 x float> %207, <4 x float> poison, <2 x i32> <i32 0, i32 1>
  %res.i1065 = shufflevector <4 x float> %207, <4 x float> poison, <2 x i32> <i32 2, i32 3>
  %208 = fadd <2 x float> %res.i1064, %res.i1065
  %res.i1066 = shufflevector <2 x float> %208, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i1067 = shufflevector <2 x float> %208, <2 x float> poison, <1 x i32> <i32 1>
  %209 = fadd <1 x float> %res.i1066, %res.i1067
  %210 = extractelement <1 x float> %209, i64 0
  %.not10761118 = icmp sgt i64 %value_phi664.lcssa, %"n::Int64"
  br i1 %.not10761118, label %L3667, label %L3665.lr.ph

L3665.lr.ph:                                      ; preds = %L3120
  %211 = add i64 %value_phi6631125, 2305843009213693951
  %212 = mul i64 %211, %"A::Array.size.sroa.0.0.copyload"
  %213 = add i64 %212, 2305843009213693951
  br label %L3665

L3665:                                            ; preds = %L3665, %L3665.lr.ph
  %value_phi6751121 = phi i64 [ %value_phi664.lcssa, %L3665.lr.ph ], [ %224, %L3665 ]
  %value_phi6721120 = phi float [ 0.000000e+00, %L3665.lr.ph ], [ %223, %L3665 ]
  %value_phi6711119 = phi float [ 0.000000e+00, %L3665.lr.ph ], [ %221, %L3665 ]
  %214 = getelementptr [2 x float], ptr %3, i64 %value_phi6751121
  %215 = getelementptr [2 x float], ptr %214, i64 -1
  %pointerref677.sroa.0.0.copyload = load float, ptr %215, align 1
  %pointerref677.sroa.5.0..sroa_idx = getelementptr [2 x float], ptr %214, i64 -1, i64 1
  %pointerref677.sroa.5.0.copyload = load float, ptr %pointerref677.sroa.5.0..sroa_idx, align 1
  %216 = add i64 %213, %value_phi6751121
  %217 = shl i64 %216, 3
  %218 = getelementptr i8, ptr %2, i64 %217
  %pointerref678.sroa.0.0.copyload = load float, ptr %218, align 1
  %pointerref678.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %218, i64 4
  %pointerref678.sroa.5.0.copyload = load float, ptr %pointerref678.sroa.5.0..sroa_idx, align 1
  %219 = fneg float %pointerref678.sroa.5.0.copyload
  %220 = call float @llvm.fma.f32(float %pointerref678.sroa.0.0.copyload, float %pointerref677.sroa.0.0.copyload, float %value_phi6711119)
  %221 = call float @llvm.fma.f32(float %pointerref678.sroa.5.0.copyload, float %pointerref677.sroa.5.0.copyload, float %220)
  %222 = call float @llvm.fma.f32(float %pointerref678.sroa.0.0.copyload, float %pointerref677.sroa.5.0.copyload, float %value_phi6721120)
  %223 = call float @llvm.fma.f32(float %219, float %pointerref677.sroa.0.0.copyload, float %222)
  %224 = add i64 %value_phi6751121, 1
  %.not1076 = icmp sgt i64 %224, %"n::Int64"
  br i1 %.not1076, label %L3667, label %L3665

L3667:                                            ; preds = %L3665, %L3120
  %value_phi671.lcssa = phi float [ 0.000000e+00, %L3120 ], [ %221, %L3665 ]
  %value_phi672.lcssa = phi float [ 0.000000e+00, %L3120 ], [ %223, %L3665 ]
  %225 = fadd float %205, %value_phi671.lcssa
  %226 = fadd float %210, %value_phi672.lcssa
  br i1 %.not1079, label %L3805, label %L4395

L3805:                                            ; preds = %L3667
  %227 = getelementptr [2 x float], ptr %4, i64 %value_phi6631125
  %228 = getelementptr [2 x float], ptr %227, i64 -1
  %pointerref904.sroa.0.0.copyload = load float, ptr %228, align 1
  %pointerref904.sroa.4.0..sroa_idx = getelementptr [2 x float], ptr %227, i64 -1, i64 1
  %pointerref904.sroa.4.0.copyload = load float, ptr %pointerref904.sroa.4.0..sroa_idx, align 1
  %229 = fmul float %pointerref904.sroa.0.0.copyload, %"\CE\B2::Complex.unbox788"
  %230 = call float @llvm.fma.f32(float %11, float %pointerref904.sroa.4.0.copyload, float %229)
  %231 = fmul float %pointerref904.sroa.4.0.copyload, %"\CE\B2::Complex.unbox788"
  %232 = call float @llvm.fma.f32(float %"\CE\B2::Complex.im_ptr789.unbox", float %pointerref904.sroa.0.0.copyload, float %231)
  br label %L4395

L4395:                                            ; preds = %L3805, %L3667
  %value_phi790 = phi float [ -0.000000e+00, %L3667 ], [ %230, %L3805 ]
  %value_phi791 = phi float [ -0.000000e+00, %L3667 ], [ %232, %L3805 ]
  %233 = call float @llvm.fma.f32(float %12, float %226, float %value_phi790)
  %234 = call float @llvm.fma.f32(float %"\CE\B1::Complex.unbox794", float %225, float %233)
  %235 = call float @llvm.fma.f32(float %"\CE\B1::Complex.im_ptr792.unbox", float %225, float %value_phi791)
  %236 = call float @llvm.fma.f32(float %"\CE\B1::Complex.unbox794", float %226, float %235)
  %pointerset_idx801 = shl i64 %value_phi6631125, 3
  %237 = getelementptr i8, ptr %4, i64 %pointerset_idx801
  %pointerset_ptr803 = getelementptr i8, ptr %237, i64 -8
  store float %234, ptr %pointerset_ptr803, align 1
  %"new::Complex800.sroa.2.0.pointerset_ptr803.sroa_idx" = getelementptr i8, ptr %237, i64 -4
  store float %236, ptr %"new::Complex800.sroa.2.0.pointerset_ptr803.sroa_idx", align 1
  %238 = add i64 %value_phi6631125, 1
  %.not1074 = icmp sgt i64 %238, %"m::Int64"
  br i1 %.not1074, label %L4404, label %L3076

L4404:                                            ; preds = %L4395, %L3073.preheader
  ret void

guard_exit967:                                    ; preds = %guard_exit967, %guard_exit967.lr.ph
  %value_phi371107 = phi i64 [ %value_phi1.lcssa, %guard_exit967.lr.ph ], [ %273, %guard_exit967 ]
  %value_phi361106 = phi float [ 0.000000e+00, %guard_exit967.lr.ph ], [ %272, %guard_exit967 ]
  %value_phi351105 = phi float [ 0.000000e+00, %guard_exit967.lr.ph ], [ %270, %guard_exit967 ]
  %value_phi341104 = phi float [ 0.000000e+00, %guard_exit967.lr.ph ], [ %264, %guard_exit967 ]
  %value_phi331103 = phi float [ 0.000000e+00, %guard_exit967.lr.ph ], [ %262, %guard_exit967 ]
  %value_phi321102 = phi float [ 0.000000e+00, %guard_exit967.lr.ph ], [ %256, %guard_exit967 ]
  %value_phi311101 = phi float [ 0.000000e+00, %guard_exit967.lr.ph ], [ %254, %guard_exit967 ]
  %value_phi301100 = phi float [ 0.000000e+00, %guard_exit967.lr.ph ], [ %248, %guard_exit967 ]
  %value_phi291099 = phi float [ 0.000000e+00, %guard_exit967.lr.ph ], [ %246, %guard_exit967 ]
  %239 = getelementptr [2 x float], ptr %3, i64 %value_phi371107
  %240 = getelementptr [2 x float], ptr %239, i64 -1
  %pointerref.sroa.0.0.copyload = load float, ptr %240, align 1
  %pointerref.sroa.17.0..sroa_idx = getelementptr [2 x float], ptr %239, i64 -1, i64 1
  %pointerref.sroa.17.0.copyload = load float, ptr %pointerref.sroa.17.0..sroa_idx, align 1
  %241 = add i64 %101, %value_phi371107
  %242 = shl i64 %241, 3
  %243 = getelementptr i8, ptr %2, i64 %242
  %pointerref38.sroa.0.0.copyload = load float, ptr %243, align 1
  %pointerref38.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %243, i64 4
  %pointerref38.sroa.5.0.copyload = load float, ptr %pointerref38.sroa.5.0..sroa_idx, align 1
  %244 = fneg float %pointerref38.sroa.5.0.copyload
  %245 = call float @llvm.fma.f32(float %pointerref38.sroa.0.0.copyload, float %pointerref.sroa.0.0.copyload, float %value_phi291099)
  %246 = call float @llvm.fma.f32(float %pointerref38.sroa.5.0.copyload, float %pointerref.sroa.17.0.copyload, float %245)
  %247 = call float @llvm.fma.f32(float %pointerref38.sroa.0.0.copyload, float %pointerref.sroa.17.0.copyload, float %value_phi301100)
  %248 = call float @llvm.fma.f32(float %244, float %pointerref.sroa.0.0.copyload, float %247)
  %249 = add i64 %103, %value_phi371107
  %250 = shl i64 %249, 3
  %251 = getelementptr i8, ptr %2, i64 %250
  %pointerref47.sroa.0.0.copyload = load float, ptr %251, align 1
  %pointerref47.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %251, i64 4
  %pointerref47.sroa.5.0.copyload = load float, ptr %pointerref47.sroa.5.0..sroa_idx, align 1
  %252 = fneg float %pointerref47.sroa.5.0.copyload
  %253 = call float @llvm.fma.f32(float %pointerref47.sroa.0.0.copyload, float %pointerref.sroa.0.0.copyload, float %value_phi311101)
  %254 = call float @llvm.fma.f32(float %pointerref47.sroa.5.0.copyload, float %pointerref.sroa.17.0.copyload, float %253)
  %255 = call float @llvm.fma.f32(float %pointerref47.sroa.0.0.copyload, float %pointerref.sroa.17.0.copyload, float %value_phi321102)
  %256 = call float @llvm.fma.f32(float %252, float %pointerref.sroa.0.0.copyload, float %255)
  %257 = add i64 %106, %value_phi371107
  %258 = shl i64 %257, 3
  %259 = getelementptr i8, ptr %2, i64 %258
  %pointerref58.sroa.0.0.copyload = load float, ptr %259, align 1
  %pointerref58.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %259, i64 4
  %pointerref58.sroa.5.0.copyload = load float, ptr %pointerref58.sroa.5.0..sroa_idx, align 1
  %260 = fneg float %pointerref58.sroa.5.0.copyload
  %261 = call float @llvm.fma.f32(float %pointerref58.sroa.0.0.copyload, float %pointerref.sroa.0.0.copyload, float %value_phi331103)
  %262 = call float @llvm.fma.f32(float %pointerref58.sroa.5.0.copyload, float %pointerref.sroa.17.0.copyload, float %261)
  %263 = call float @llvm.fma.f32(float %pointerref58.sroa.0.0.copyload, float %pointerref.sroa.17.0.copyload, float %value_phi341104)
  %264 = call float @llvm.fma.f32(float %260, float %pointerref.sroa.0.0.copyload, float %263)
  %265 = add i64 %109, %value_phi371107
  %266 = shl i64 %265, 3
  %267 = getelementptr i8, ptr %2, i64 %266
  %pointerref69.sroa.0.0.copyload = load float, ptr %267, align 1
  %pointerref69.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %267, i64 4
  %pointerref69.sroa.5.0.copyload = load float, ptr %pointerref69.sroa.5.0..sroa_idx, align 1
  %268 = fneg float %pointerref69.sroa.5.0.copyload
  %269 = call float @llvm.fma.f32(float %pointerref69.sroa.0.0.copyload, float %pointerref.sroa.0.0.copyload, float %value_phi351105)
  %270 = call float @llvm.fma.f32(float %pointerref69.sroa.5.0.copyload, float %pointerref.sroa.17.0.copyload, float %269)
  %271 = call float @llvm.fma.f32(float %pointerref69.sroa.0.0.copyload, float %pointerref.sroa.17.0.copyload, float %value_phi361106)
  %272 = call float @llvm.fma.f32(float %268, float %pointerref.sroa.0.0.copyload, float %271)
  %273 = add i64 %value_phi371107, 1
  %.not1069 = icmp sgt i64 %273, %"n::Int64"
  br i1 %.not1069, label %L2316.preheader, label %guard_exit967
}
