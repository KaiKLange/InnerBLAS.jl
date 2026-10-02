; Function Signature: gemv_kernel!(InnerBLAS.Vectorized{8, 2}, InnerBLAS.UnitStride, InnerBLAS.NoTrans, Base.Complex{Float64}, Array{Base.Complex{Float64}, 2}, Array{Base.Complex{Float64}, 1}, Base.Complex{Float64}, Array{Base.Complex{Float64}, 1}, Int64, Int64, Nothing)
; Function Attrs: noinline
define void @"julia_gemv_kernel!_6163"(ptr nocapture noundef nonnull readonly align 8 dereferenceable(16) %"\CE\B1::Complex", ptr noundef nonnull align 8 dereferenceable(32) %"A::Array", ptr noundef nonnull align 8 dereferenceable(24) %"x::Array", ptr nocapture noundef nonnull readonly align 8 dereferenceable(16) %"\CE\B2::Complex", ptr noundef nonnull align 8 dereferenceable(24) %"y::Array", i64 signext %"m::Int64", i64 signext %"n::Int64") #0 {
top:
  %0 = alloca [16 x i64], align 16
  %1 = alloca [16 x i64], align 16
  %2 = icmp sgt i64 %"m::Int64", 4611686018427387903
  br i1 %2, label %L4, label %L6

L4:                                               ; preds = %top
  call void @j_throw_vectorized_length_6359(ptr nonnull @"jl_sym#gemv!#6360.jit", i64 signext %"m::Int64") #4
  unreachable

L6:                                               ; preds = %top
  %3 = icmp sgt i64 %"n::Int64", 4611686018427387903
  br i1 %3, label %L9, label %L11

L9:                                               ; preds = %L6
  call void @j_throw_vectorized_length_6359(ptr nonnull @"jl_sym#gemv!#6360.jit", i64 signext %"n::Int64") #4
  unreachable

L11:                                              ; preds = %L6
  %4 = load ptr, ptr %"A::Array", align 8
  %"A::Array.size_ptr" = getelementptr inbounds i8, ptr %"A::Array", i64 16
  %"A::Array.size.sroa.0.0.copyload" = load i64, ptr %"A::Array.size_ptr", align 8
  %5 = shl i64 %"m::Int64", 4
  %6 = mul i64 %5, %"n::Int64"
  %7 = icmp slt i64 %6, 1048576
  br i1 %7, label %L664, label %L23

L23:                                              ; preds = %L11
  %"\CE\B2::Complex.unbox" = load double, ptr %"\CE\B2::Complex", align 8
  %8 = fcmp une double %"\CE\B2::Complex.unbox", 0.000000e+00
  %"\CE\B2::Complex.im_ptr" = getelementptr inbounds i8, ptr %"\CE\B2::Complex", i64 8
  %"\CE\B2::Complex.im_ptr.unbox" = load double, ptr %"\CE\B2::Complex.im_ptr", align 8
  %9 = fcmp une double %"\CE\B2::Complex.im_ptr.unbox", 0.000000e+00
  %.not444 = or i1 %8, %9
  br i1 %.not444, label %L664, label %L29

L29:                                              ; preds = %L23
  %10 = load ptr, ptr %"x::Array", align 8
  %11 = load ptr, ptr %"y::Array", align 8
  %.not498 = icmp slt i64 %"m::Int64", 16
  br i1 %.not498, label %L72.preheader, label %L44.preheader

L44.preheader:                                    ; preds = %L44.preheader, %L29
  %indvar = phi i64 [ %indvar.next, %L44.preheader ], [ 0, %L29 ]
  %value_phi499 = phi i64 [ %13, %L44.preheader ], [ 1, %L29 ]
  %12 = shl i64 %indvar, 8
  %scevgep = getelementptr i8, ptr %11, i64 %12
  call void @llvm.memset.p0.i64(ptr noundef nonnull align 8 dereferenceable(256) %scevgep, i8 0, i64 256, i1 false)
  %13 = add i64 %value_phi499, 16
  %14 = add i64 %value_phi499, 31
  %.not = icmp sgt i64 %14, %"m::Int64"
  %indvar.next = add i64 %indvar, 1
  br i1 %.not, label %L72.preheader, label %L44.preheader

L72.preheader:                                    ; preds = %L44.preheader, %L29
  %value_phi.lcssa = phi i64 [ 1, %L29 ], [ %13, %L44.preheader ]
  %15 = add i64 %value_phi.lcssa, 7
  %.not446500 = icmp sgt i64 %15, %"m::Int64"
  br i1 %.not446500, label %L90, label %L77.lr.ph

L77.lr.ph:                                        ; preds = %L72.preheader
  %invariant.gep = getelementptr i8, ptr %11, i64 -16
  br label %L77

L77:                                              ; preds = %L77, %L77.lr.ph
  %value_phi6501 = phi i64 [ %value_phi.lcssa, %L77.lr.ph ], [ %17, %L77 ]
  %16 = shl i64 %value_phi6501, 4
  %gep533 = getelementptr i8, ptr %invariant.gep, i64 %16
  store <16 x double> zeroinitializer, ptr %gep533, align 8
  %17 = add i64 %value_phi6501, 8
  %18 = add i64 %value_phi6501, 15
  %.not446 = icmp sgt i64 %18, %"m::Int64"
  br i1 %.not446, label %L90, label %L77

L90:                                              ; preds = %L77, %L72.preheader
  %value_phi6.lcssa = phi i64 [ %value_phi.lcssa, %L72.preheader ], [ %17, %L77 ]
  %19 = add nsw i64 %"m::Int64", 1
  %20 = sub i64 %19, %value_phi6.lcssa
  %21 = icmp slt i64 %20, 4
  br i1 %21, label %L106, label %L94

L94:                                              ; preds = %L90
  %22 = shl i64 %value_phi6.lcssa, 4
  %23 = getelementptr i8, ptr %11, i64 %22
  %24 = getelementptr i8, ptr %23, i64 -16
  store <8 x double> zeroinitializer, ptr %24, align 8
  %25 = add i64 %value_phi6.lcssa, 4
  %26 = sub i64 %"m::Int64", %value_phi6.lcssa
  %.pre567 = add i64 %26, -3
  br label %L106

L106:                                             ; preds = %L94, %L90
  %.pre-phi = phi i64 [ %20, %L90 ], [ %.pre567, %L94 ]
  %value_phi7 = phi i64 [ %value_phi6.lcssa, %L90 ], [ %25, %L94 ]
  %27 = icmp slt i64 %.pre-phi, 2
  br i1 %27, label %L123, label %L111

L111:                                             ; preds = %L106
  %28 = shl i64 %value_phi7, 4
  %29 = getelementptr i8, ptr %11, i64 %28
  %30 = getelementptr i8, ptr %29, i64 -16
  store <4 x double> zeroinitializer, ptr %30, align 8
  %31 = add i64 %value_phi7, 2
  br label %L123

L123:                                             ; preds = %L111, %L106
  %value_phi8 = phi i64 [ %31, %L111 ], [ %value_phi7, %L106 ]
  %32 = sub i64 %"m::Int64", %value_phi8
  %33 = icmp ugt i64 %32, 9223372036854775806
  br i1 %33, label %L134, label %L128

L128:                                             ; preds = %L123
  %pointerset_idx = shl i64 %value_phi8, 4
  %34 = getelementptr i8, ptr %11, i64 %pointerset_idx
  %pointerset_ptr = getelementptr i8, ptr %34, i64 -16
  call void @llvm.memset.p0.i64(ptr noundef nonnull align 1 dereferenceable(16) %pointerset_ptr, i8 0, i64 16, i1 false)
  br label %L134

L134:                                             ; preds = %L128, %L123
  %.not447508 = icmp slt i64 %"n::Int64", 2
  br i1 %.not447508, label %L315.preheader, label %L140.lr.ph

L140.lr.ph:                                       ; preds = %L134
  %.not448503 = icmp slt i64 %"m::Int64", 8
  %invariant.gep534 = getelementptr i8, ptr %11, i64 -16
  br label %L140

L315.preheader:                                   ; preds = %L313, %L134
  %value_phi9.lcssa = phi i64 [ 1, %L134 ], [ %71, %L313 ]
  %.not452516 = icmp sgt i64 %value_phi9.lcssa, %"n::Int64"
  br i1 %.not452516, label %L440.preheader, label %L318.lr.ph

L318.lr.ph:                                       ; preds = %L315.preheader
  %.not453511 = icmp slt i64 %"m::Int64", 8
  %invariant.gep542 = getelementptr i8, ptr %11, i64 -16
  br label %L318

L140:                                             ; preds = %L313, %L140.lr.ph
  %value_phi9509 = phi i64 [ 1, %L140.lr.ph ], [ %71, %L313 ]
  %35 = getelementptr [2 x double], ptr %10, i64 %value_phi9509
  %36 = getelementptr [2 x double], ptr %35, i64 -1
  %pointerref.sroa.0.0.copyload = load double, ptr %36, align 1
  %37 = insertelement <8 x double> poison, double %pointerref.sroa.0.0.copyload, i64 0
  %res.i = shufflevector <8 x double> %37, <8 x double> poison, <8 x i32> zeroinitializer
  %pointerref11.sroa.0.0.copyload = load double, ptr %35, align 1
  %38 = insertelement <8 x double> poison, double %pointerref11.sroa.0.0.copyload, i64 0
  %res.i338 = shufflevector <8 x double> %38, <8 x double> poison, <8 x i32> zeroinitializer
  %pointerref14.sroa.1.0..sroa_idx = getelementptr [2 x double], ptr %35, i64 -1, i64 1
  %pointerref14.sroa.1.0.copyload = load double, ptr %pointerref14.sroa.1.0..sroa_idx, align 1
  %39 = insertelement <8 x double> poison, double %pointerref14.sroa.1.0.copyload, i64 0
  %res.i339 = shufflevector <8 x double> %39, <8 x double> poison, <8 x i32> zeroinitializer
  %pointerref16.sroa.1.0..sroa_idx = getelementptr inbounds [2 x double], ptr %10, i64 %value_phi9509, i64 1
  %pointerref16.sroa.1.0.copyload = load double, ptr %pointerref16.sroa.1.0..sroa_idx, align 1
  %40 = insertelement <8 x double> poison, double %pointerref16.sroa.1.0.copyload, i64 0
  %res.i340 = shufflevector <8 x double> %40, <8 x double> poison, <8 x i32> zeroinitializer
  br i1 %.not448503, label %L236.preheader, label %pass27.1

L236.preheader:                                   ; preds = %pass27.1, %L140
  %value_phi19.lcssa = phi i64 [ 1, %L140 ], [ %397, %pass27.1 ]
  %.not450506 = icmp sgt i64 %value_phi19.lcssa, %"m::Int64"
  br i1 %.not450506, label %L313, label %L309

L309:                                             ; preds = %L309, %L236.preheader
  %value_phi34507 = phi i64 [ %70, %L309 ], [ %value_phi19.lcssa, %L236.preheader ]
  %41 = add i64 %value_phi34507, 1152921504606846975
  %42 = mul i64 %value_phi9509, %"A::Array.size.sroa.0.0.copyload"
  %43 = add i64 %41, %42
  %44 = shl i64 %43, 4
  %45 = getelementptr i8, ptr %4, i64 %44
  %pointerref39.sroa.5.0..sroa_idx.1 = getelementptr inbounds i8, ptr %45, i64 8
  %pointerref39.sroa.5.0.copyload.1 = load double, ptr %pointerref39.sroa.5.0..sroa_idx.1, align 1
  %pointerref39.sroa.0.0.copyload.1 = load double, ptr %45, align 1
  %46 = add i64 %value_phi9509, 1152921504606846975
  %47 = mul i64 %46, %"A::Array.size.sroa.0.0.copyload"
  %48 = add i64 %41, %47
  %49 = shl i64 %48, 4
  %50 = getelementptr i8, ptr %4, i64 %49
  %pointerref39.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %50, i64 8
  %pointerref39.sroa.5.0.copyload = load double, ptr %pointerref39.sroa.5.0..sroa_idx, align 1
  %pointerref39.sroa.0.0.copyload = load double, ptr %50, align 1
  %gep539 = getelementptr [2 x double], ptr %invariant.gep534, i64 %value_phi34507
  %51 = fneg double %pointerref39.sroa.5.0.copyload.1
  %52 = fneg double %pointerref39.sroa.5.0.copyload
  %pointerset_idx54 = shl i64 %value_phi34507, 4
  %gep541 = getelementptr i8, ptr %invariant.gep534, i64 %pointerset_idx54
  %53 = load <2 x double>, ptr %35, align 1
  %54 = shufflevector <2 x double> %53, <2 x double> poison, <2 x i32> <i32 1, i32 0>
  %55 = load <2 x double>, ptr %36, align 1
  %56 = shufflevector <2 x double> %55, <2 x double> poison, <2 x i32> <i32 1, i32 0>
  %57 = load <2 x double>, ptr %gep539, align 1
  %58 = insertelement <2 x double> poison, double %pointerref39.sroa.0.0.copyload, i64 0
  %59 = shufflevector <2 x double> %58, <2 x double> poison, <2 x i32> zeroinitializer
  %60 = call <2 x double> @llvm.fma.v2f64(<2 x double> %59, <2 x double> %55, <2 x double> %57)
  %61 = insertelement <2 x double> poison, double %52, i64 0
  %62 = insertelement <2 x double> %61, double %pointerref39.sroa.5.0.copyload, i64 1
  %63 = call <2 x double> @llvm.fma.v2f64(<2 x double> %62, <2 x double> %56, <2 x double> %60)
  %64 = insertelement <2 x double> poison, double %pointerref39.sroa.0.0.copyload.1, i64 0
  %65 = shufflevector <2 x double> %64, <2 x double> poison, <2 x i32> zeroinitializer
  %66 = call <2 x double> @llvm.fma.v2f64(<2 x double> %65, <2 x double> %53, <2 x double> %63)
  %67 = insertelement <2 x double> poison, double %51, i64 0
  %68 = insertelement <2 x double> %67, double %pointerref39.sroa.5.0.copyload.1, i64 1
  %69 = call <2 x double> @llvm.fma.v2f64(<2 x double> %68, <2 x double> %54, <2 x double> %66)
  store <2 x double> %69, ptr %gep541, align 1
  %70 = add i64 %value_phi34507, 1
  %.not450 = icmp sgt i64 %70, %"m::Int64"
  br i1 %.not450, label %L313, label %L309

L313:                                             ; preds = %L309, %L236.preheader
  %71 = add i64 %value_phi9509, 2
  %72 = add i64 %value_phi9509, 3
  %.not447 = icmp sgt i64 %72, %"n::Int64"
  br i1 %.not447, label %L315.preheader, label %L140

L440.preheader:                                   ; preds = %L437, %L315.preheader
  br i1 %.not498, label %L492.preheader, label %L446.preheader.lr.ph

L446.preheader.lr.ph:                             ; preds = %L440.preheader
  %invariant.gep544 = getelementptr i8, ptr %11, i64 -16
  %"\CE\B1::Complex.im_ptr" = getelementptr inbounds i8, ptr %"\CE\B1::Complex", i64 8
  br label %L446.preheader

L318:                                             ; preds = %L437, %L318.lr.ph
  %value_phi66517 = phi i64 [ %value_phi9.lcssa, %L318.lr.ph ], [ %106, %L437 ]
  %73 = getelementptr [2 x double], ptr %10, i64 %value_phi66517
  %74 = getelementptr [2 x double], ptr %73, i64 -1
  %pointerref68.sroa.0.0.copyload = load double, ptr %74, align 1
  %75 = insertelement <8 x double> poison, double %pointerref68.sroa.0.0.copyload, i64 0
  %res.i348 = shufflevector <8 x double> %75, <8 x double> poison, <8 x i32> zeroinitializer
  %pointerref70.sroa.1.0..sroa_idx = getelementptr [2 x double], ptr %73, i64 -1, i64 1
  %pointerref70.sroa.1.0.copyload = load double, ptr %pointerref70.sroa.1.0..sroa_idx, align 1
  %76 = insertelement <8 x double> poison, double %pointerref70.sroa.1.0.copyload, i64 0
  %res.i349 = shufflevector <8 x double> %76, <8 x double> poison, <8 x i32> zeroinitializer
  br i1 %.not453511, label %L374.preheader, label %L333.lr.ph

L333.lr.ph:                                       ; preds = %L318
  %77 = add i64 %value_phi66517, 1152921504606846975
  %78 = mul i64 %77, %"A::Array.size.sroa.0.0.copyload"
  %79 = add i64 %78, 1152921504606846975
  br label %L333

L374.preheader:                                   ; preds = %L333, %L318
  %value_phi71.lcssa = phi i64 [ 1, %L318 ], [ %92, %L333 ]
  %.not454514 = icmp sgt i64 %value_phi71.lcssa, %"m::Int64"
  br i1 %.not454514, label %L437, label %L431.lr.ph

L431.lr.ph:                                       ; preds = %L374.preheader
  %80 = add i64 %value_phi66517, 1152921504606846975
  %81 = mul i64 %80, %"A::Array.size.sroa.0.0.copyload"
  %82 = add i64 %81, 1152921504606846975
  br label %L431

L333:                                             ; preds = %L333, %L333.lr.ph
  %value_phi71512 = phi i64 [ 1, %L333.lr.ph ], [ %92, %L333 ]
  %83 = shl i64 %value_phi71512, 4
  %gep543 = getelementptr i8, ptr %invariant.gep542, i64 %83
  %res.i350 = load <16 x double>, ptr %gep543, align 8
  %res.i351 = shufflevector <16 x double> %res.i350, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i352 = shufflevector <16 x double> %res.i350, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %84 = add i64 %79, %value_phi71512
  %85 = shl i64 %84, 4
  %86 = getelementptr i8, ptr %4, i64 %85
  %res.i353 = load <16 x double>, ptr %86, align 8
  %res.i354 = shufflevector <16 x double> %res.i353, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i355 = shufflevector <16 x double> %res.i353, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %87 = fneg <8 x double> %res.i355
  %88 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i354, <8 x double> %res.i348, <8 x double> %res.i351)
  %89 = call <8 x double> @llvm.fma.v8f64(<8 x double> %87, <8 x double> %res.i349, <8 x double> %88)
  %90 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i354, <8 x double> %res.i349, <8 x double> %res.i352)
  %91 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i355, <8 x double> %res.i348, <8 x double> %90)
  %res.i356 = shufflevector <8 x double> %89, <8 x double> %91, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  store <16 x double> %res.i356, ptr %gep543, align 8
  %92 = add i64 %value_phi71512, 8
  %93 = add i64 %value_phi71512, 15
  %.not453 = icmp sgt i64 %93, %"m::Int64"
  br i1 %.not453, label %L374.preheader, label %L333

L431:                                             ; preds = %L431, %L431.lr.ph
  %value_phi72515 = phi i64 [ %value_phi71.lcssa, %L431.lr.ph ], [ %105, %L431 ]
  %94 = getelementptr [2 x double], ptr %11, i64 %value_phi72515
  %pointerref74.sroa.3.0..sroa_idx = getelementptr [2 x double], ptr %94, i64 -1, i64 1
  %pointerref74.sroa.3.0.copyload = load double, ptr %pointerref74.sroa.3.0..sroa_idx, align 1
  %95 = add i64 %82, %value_phi72515
  %96 = shl i64 %95, 4
  %97 = getelementptr i8, ptr %4, i64 %96
  %pointerref75.sroa.0.0.copyload = load double, ptr %97, align 1
  %pointerref75.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %97, i64 8
  %pointerref75.sroa.5.0.copyload = load double, ptr %pointerref75.sroa.5.0..sroa_idx, align 1
  %pointerref77.sroa.0.0.copyload = load double, ptr %74, align 1
  %pointerref77.sroa.5.0.copyload = load double, ptr %pointerref70.sroa.1.0..sroa_idx, align 1
  %98 = fneg double %pointerref75.sroa.5.0.copyload
  %99 = getelementptr [2 x double], ptr %94, i64 -1
  %pointerref74.sroa.0.0.copyload = load double, ptr %99, align 1
  %100 = call double @llvm.fma.f64(double %pointerref75.sroa.0.0.copyload, double %pointerref77.sroa.0.0.copyload, double %pointerref74.sroa.0.0.copyload)
  %101 = call double @llvm.fma.f64(double %98, double %pointerref77.sroa.5.0.copyload, double %100)
  %102 = call double @llvm.fma.f64(double %pointerref75.sroa.0.0.copyload, double %pointerref77.sroa.5.0.copyload, double %pointerref74.sroa.3.0.copyload)
  %103 = call double @llvm.fma.f64(double %pointerref75.sroa.5.0.copyload, double %pointerref77.sroa.0.0.copyload, double %102)
  %pointerset_idx87 = shl i64 %value_phi72515, 4
  %104 = getelementptr i8, ptr %11, i64 %pointerset_idx87
  %pointerset_ptr89 = getelementptr i8, ptr %104, i64 -16
  store double %101, ptr %pointerset_ptr89, align 1
  %"new::Complex86.sroa.2.0.pointerset_ptr89.sroa_idx" = getelementptr i8, ptr %104, i64 -8
  store double %103, ptr %"new::Complex86.sroa.2.0.pointerset_ptr89.sroa_idx", align 1
  %105 = add i64 %value_phi72515, 1
  %.not454 = icmp sgt i64 %105, %"m::Int64"
  br i1 %.not454, label %L437, label %L431

L437:                                             ; preds = %L431, %L374.preheader
  %106 = add i64 %value_phi66517, 1
  %.not452 = icmp sgt i64 %106, %"n::Int64"
  br i1 %.not452, label %L440.preheader, label %L318

L446.preheader:                                   ; preds = %L446.preheader, %L446.preheader.lr.ph
  %value_phi99519 = phi i64 [ 1, %L446.preheader.lr.ph ], [ %119, %L446.preheader ]
  %107 = load <1 x double>, ptr %"\CE\B1::Complex", align 8
  %res.i360 = shufflevector <1 x double> %107, <1 x double> poison, <8 x i32> zeroinitializer
  %108 = load <1 x double>, ptr %"\CE\B1::Complex.im_ptr", align 8
  %res.i361 = shufflevector <1 x double> %108, <1 x double> poison, <8 x i32> zeroinitializer
  %109 = fneg <8 x double> %res.i361
  %110 = shl i64 %value_phi99519, 4
  %gep545 = getelementptr i8, ptr %invariant.gep544, i64 %110
  %res.i357 = load <16 x double>, ptr %gep545, align 8
  %res.i358 = shufflevector <16 x double> %res.i357, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i359 = shufflevector <16 x double> %res.i357, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %111 = fmul <8 x double> %res.i359, %109
  %112 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i360, <8 x double> %res.i358, <8 x double> %111)
  %113 = fmul <8 x double> %res.i358, %res.i361
  %114 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i360, <8 x double> %res.i359, <8 x double> %113)
  %res.i362 = shufflevector <8 x double> %112, <8 x double> %114, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  store <16 x double> %res.i362, ptr %gep545, align 8
  %gep545.1 = getelementptr i8, ptr %gep545, i64 128
  %res.i357.1 = load <16 x double>, ptr %gep545.1, align 8
  %res.i358.1 = shufflevector <16 x double> %res.i357.1, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i359.1 = shufflevector <16 x double> %res.i357.1, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %115 = fmul <8 x double> %res.i359.1, %109
  %116 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i360, <8 x double> %res.i358.1, <8 x double> %115)
  %117 = fmul <8 x double> %res.i358.1, %res.i361
  %118 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i360, <8 x double> %res.i359.1, <8 x double> %117)
  %res.i362.1 = shufflevector <8 x double> %116, <8 x double> %118, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  store <16 x double> %res.i362.1, ptr %gep545.1, align 8
  %119 = add i64 %value_phi99519, 16
  %120 = add i64 %value_phi99519, 31
  %.not455 = icmp sgt i64 %120, %"m::Int64"
  br i1 %.not455, label %L492.preheader, label %L446.preheader

L492.preheader:                                   ; preds = %L446.preheader, %L440.preheader
  %value_phi99.lcssa = phi i64 [ 1, %L440.preheader ], [ %119, %L446.preheader ]
  %121 = add i64 %value_phi99.lcssa, 7
  %.not457521 = icmp sgt i64 %121, %"m::Int64"
  br i1 %.not457521, label %L528, label %L497.lr.ph

L497.lr.ph:                                       ; preds = %L492.preheader
  %invariant.gep546 = getelementptr i8, ptr %11, i64 -16
  %122 = load <1 x double>, ptr %"\CE\B1::Complex", align 8
  %res.i366 = shufflevector <1 x double> %122, <1 x double> poison, <8 x i32> zeroinitializer
  %"\CE\B1::Complex.im_ptr107" = getelementptr inbounds i8, ptr %"\CE\B1::Complex", i64 8
  %123 = load <1 x double>, ptr %"\CE\B1::Complex.im_ptr107", align 8
  %res.i367 = shufflevector <1 x double> %123, <1 x double> poison, <8 x i32> zeroinitializer
  %124 = fneg <8 x double> %res.i367
  br label %L497

L497:                                             ; preds = %L497, %L497.lr.ph
  %value_phi105522 = phi i64 [ %value_phi99.lcssa, %L497.lr.ph ], [ %130, %L497 ]
  %125 = shl i64 %value_phi105522, 4
  %gep547 = getelementptr i8, ptr %invariant.gep546, i64 %125
  %res.i363 = load <16 x double>, ptr %gep547, align 8
  %res.i364 = shufflevector <16 x double> %res.i363, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i365 = shufflevector <16 x double> %res.i363, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %126 = fmul <8 x double> %res.i365, %124
  %127 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i366, <8 x double> %res.i364, <8 x double> %126)
  %128 = fmul <8 x double> %res.i364, %res.i367
  %129 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i366, <8 x double> %res.i365, <8 x double> %128)
  %res.i368 = shufflevector <8 x double> %127, <8 x double> %129, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  store <16 x double> %res.i368, ptr %gep547, align 8
  %130 = add i64 %value_phi105522, 8
  %131 = add i64 %value_phi105522, 15
  %.not457 = icmp sgt i64 %131, %"m::Int64"
  br i1 %.not457, label %L528, label %L497

L528:                                             ; preds = %L497, %L492.preheader
  %value_phi105.lcssa = phi i64 [ %value_phi99.lcssa, %L492.preheader ], [ %130, %L497 ]
  %132 = sub i64 %19, %value_phi105.lcssa
  %133 = icmp slt i64 %132, 4
  br i1 %133, label %L562, label %L532

L532:                                             ; preds = %L528
  %134 = shl i64 %value_phi105.lcssa, 4
  %135 = getelementptr i8, ptr %11, i64 %134
  %136 = getelementptr i8, ptr %135, i64 -16
  %res.i369 = load <8 x double>, ptr %136, align 8
  %res.i370 = shufflevector <8 x double> %res.i369, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i371 = shufflevector <8 x double> %res.i369, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %137 = load <1 x double>, ptr %"\CE\B1::Complex", align 8
  %res.i372 = shufflevector <1 x double> %137, <1 x double> poison, <4 x i32> zeroinitializer
  %"\CE\B1::Complex.im_ptr109" = getelementptr inbounds i8, ptr %"\CE\B1::Complex", i64 8
  %138 = load <1 x double>, ptr %"\CE\B1::Complex.im_ptr109", align 8
  %res.i373 = shufflevector <1 x double> %138, <1 x double> poison, <4 x i32> zeroinitializer
  %139 = fneg <4 x double> %res.i373
  %140 = fmul <4 x double> %res.i371, %139
  %141 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i372, <4 x double> %res.i370, <4 x double> %140)
  %142 = fmul <4 x double> %res.i370, %res.i373
  %143 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i372, <4 x double> %res.i371, <4 x double> %142)
  %res.i374 = shufflevector <4 x double> %141, <4 x double> %143, <8 x i32> <i32 0, i32 4, i32 1, i32 5, i32 2, i32 6, i32 3, i32 7>
  store <8 x double> %res.i374, ptr %136, align 8
  %144 = add i64 %value_phi105.lcssa, 4
  %145 = sub i64 %"m::Int64", %value_phi105.lcssa
  %.pre569 = add i64 %145, -3
  br label %L562

L562:                                             ; preds = %L532, %L528
  %.pre-phi570 = phi i64 [ %132, %L528 ], [ %.pre569, %L532 ]
  %value_phi110 = phi i64 [ %value_phi105.lcssa, %L528 ], [ %144, %L532 ]
  %146 = icmp slt i64 %.pre-phi570, 2
  br i1 %146, label %L597, label %L567

L567:                                             ; preds = %L562
  %147 = shl i64 %value_phi110, 4
  %148 = getelementptr i8, ptr %11, i64 %147
  %149 = getelementptr i8, ptr %148, i64 -16
  %res.i375 = load <4 x double>, ptr %149, align 8
  %res.i376 = shufflevector <4 x double> %res.i375, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i377 = shufflevector <4 x double> %res.i375, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %150 = load <2 x double>, ptr %"\CE\B1::Complex", align 8
  %res.i378 = shufflevector <2 x double> %150, <2 x double> poison, <2 x i32> zeroinitializer
  %bc = bitcast <2 x double> %150 to <2 x i64>
  %151 = extractelement <2 x i64> %bc, i64 1
  %152 = bitcast i64 %151 to <1 x double>
  %res.i379 = shufflevector <1 x double> %152, <1 x double> poison, <2 x i32> zeroinitializer
  %153 = fneg <2 x double> %res.i379
  %154 = fmul <2 x double> %res.i377, %153
  %155 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i378, <2 x double> %res.i376, <2 x double> %154)
  %156 = fmul <2 x double> %res.i376, %res.i379
  %157 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i378, <2 x double> %res.i377, <2 x double> %156)
  %res.i380 = shufflevector <2 x double> %155, <2 x double> %157, <4 x i32> <i32 0, i32 2, i32 1, i32 3>
  store <4 x double> %res.i380, ptr %149, align 8
  %158 = add i64 %value_phi110, 2
  br label %L597

L597:                                             ; preds = %L567, %L562
  %value_phi113 = phi i64 [ %158, %L567 ], [ %value_phi110, %L562 ]
  %159 = sub i64 %"m::Int64", %value_phi113
  %160 = icmp ugt i64 %159, 9223372036854775806
  br i1 %160, label %L1319, label %L650

L650:                                             ; preds = %L597
  %161 = getelementptr [2 x double], ptr %11, i64 %value_phi113
  %162 = getelementptr [2 x double], ptr %161, i64 -1
  %"\CE\B1::Complex.im_ptr118" = getelementptr inbounds i8, ptr %"\CE\B1::Complex", i64 8
  %"\CE\B1::Complex.im_ptr118.unbox" = load double, ptr %"\CE\B1::Complex.im_ptr118", align 8
  %163 = fneg double %"\CE\B1::Complex.im_ptr118.unbox"
  %164 = load <2 x double>, ptr %"\CE\B1::Complex", align 8
  %pointerset_idx129 = shl i64 %value_phi113, 4
  %165 = getelementptr i8, ptr %11, i64 %pointerset_idx129
  %pointerset_ptr131 = getelementptr i8, ptr %165, i64 -16
  %166 = load <2 x double>, ptr %162, align 1
  %167 = insertelement <2 x double> poison, double %"\CE\B1::Complex.im_ptr118.unbox", i64 0
  %168 = insertelement <2 x double> %167, double %163, i64 1
  %169 = fmul <2 x double> %166, %168
  %170 = shufflevector <2 x double> %169, <2 x double> poison, <2 x i32> <i32 1, i32 0>
  %171 = shufflevector <2 x double> %164, <2 x double> poison, <2 x i32> zeroinitializer
  %172 = call <2 x double> @llvm.fma.v2f64(<2 x double> %171, <2 x double> %166, <2 x double> %170)
  store <2 x double> %172, ptr %pointerset_ptr131, align 1
  br label %L1319

L664:                                             ; preds = %L23, %L11
  %173 = load ptr, ptr %"x::Array", align 8
  %174 = load ptr, ptr %"y::Array", align 8
  %.not458524 = icmp slt i64 %"m::Int64", 16
  br i1 %.not458524, label %L848.preheader, label %L680.lr.ph

L680.lr.ph:                                       ; preds = %L664
  %".n::Int64" = call i64 @llvm.smax.i64(i64 %"n::Int64", i64 0)
  %175 = icmp slt i64 %"n::Int64", 1
  %"\CE\B2::Complex.im_ptr180" = getelementptr inbounds i8, ptr %"\CE\B2::Complex", i64 8
  %invariant.gep552 = getelementptr i8, ptr %174, i64 -16
  %"\CE\B1::Complex.im_ptr184" = getelementptr inbounds i8, ptr %"\CE\B1::Complex", i64 8
  br label %L680

L848.preheader:                                   ; preds = %L845, %L664
  %value_phi144.lcssa = phi i64 [ 1, %L664 ], [ %228, %L845 ]
  %176 = add i64 %value_phi144.lcssa, 7
  %.not464527 = icmp sgt i64 %176, %"m::Int64"
  br i1 %.not464527, label %L966, label %L853.lr.ph

L853.lr.ph:                                       ; preds = %L848.preheader
  %".n::Int64329" = call i64 @llvm.smax.i64(i64 %"n::Int64", i64 0)
  %177 = icmp slt i64 %"n::Int64", 1
  %"\CE\B2::Complex.unbox212" = load double, ptr %"\CE\B2::Complex", align 8
  %178 = fcmp une double %"\CE\B2::Complex.unbox212", 0.000000e+00
  %"\CE\B2::Complex.im_ptr213" = getelementptr inbounds i8, ptr %"\CE\B2::Complex", i64 8
  %"\CE\B2::Complex.im_ptr213.unbox" = load double, ptr %"\CE\B2::Complex.im_ptr213", align 8
  %179 = fcmp une double %"\CE\B2::Complex.im_ptr213.unbox", 0.000000e+00
  %.not468 = or i1 %178, %179
  %invariant.gep556 = getelementptr i8, ptr %174, i64 -16
  %180 = insertelement <8 x double> poison, double %"\CE\B2::Complex.unbox212", i64 0
  %res.i408 = shufflevector <8 x double> %180, <8 x double> poison, <8 x i32> zeroinitializer
  %181 = insertelement <8 x double> poison, double %"\CE\B2::Complex.im_ptr213.unbox", i64 0
  %res.i409 = shufflevector <8 x double> %181, <8 x double> poison, <8 x i32> zeroinitializer
  %182 = fneg <8 x double> %res.i409
  %183 = load <1 x double>, ptr %"\CE\B1::Complex", align 8
  %res.i402 = shufflevector <1 x double> %183, <1 x double> poison, <8 x i32> zeroinitializer
  %"\CE\B1::Complex.im_ptr217" = getelementptr inbounds i8, ptr %"\CE\B1::Complex", i64 8
  %184 = load <1 x double>, ptr %"\CE\B1::Complex.im_ptr217", align 8
  %res.i403 = shufflevector <1 x double> %184, <1 x double> poison, <8 x i32> zeroinitializer
  %185 = fneg <8 x double> %res.i403
  br label %L853

L680:                                             ; preds = %L845, %L680.lr.ph
  %value_phi144525 = phi i64 [ 1, %L680.lr.ph ], [ %228, %L845 ]
  br i1 %175, label %L770, label %L706.preheader

L706.preheader:                                   ; preds = %L680
  %186 = add i64 %value_phi144525, 1152921504606846975
  %187 = add nuw nsw i64 %value_phi144525, 7
  br label %L706

L706:                                             ; preds = %L706, %L706.preheader
  %value_phi153 = phi i64 [ %210, %L706 ], [ 1, %L706.preheader ]
  %value_phi155 = phi <8 x double> [ %201, %L706 ], [ zeroinitializer, %L706.preheader ]
  %value_phi156 = phi <8 x double> [ %209, %L706 ], [ zeroinitializer, %L706.preheader ]
  %value_phi157 = phi <8 x double> [ %199, %L706 ], [ zeroinitializer, %L706.preheader ]
  %value_phi158 = phi <8 x double> [ %207, %L706 ], [ zeroinitializer, %L706.preheader ]
  %188 = getelementptr [2 x double], ptr %173, i64 %value_phi153
  %189 = getelementptr [2 x double], ptr %188, i64 -1
  %pointerref160.sroa.0.0.copyload = load double, ptr %189, align 1
  %pointerref160.sroa.2.0..sroa_idx = getelementptr [2 x double], ptr %188, i64 -1, i64 1
  %pointerref160.sroa.2.0.copyload = load double, ptr %pointerref160.sroa.2.0..sroa_idx, align 1
  %190 = insertelement <8 x double> poison, double %pointerref160.sroa.0.0.copyload, i64 0
  %res.i381 = shufflevector <8 x double> %190, <8 x double> poison, <8 x i32> zeroinitializer
  %191 = insertelement <8 x double> poison, double %pointerref160.sroa.2.0.copyload, i64 0
  %res.i382 = shufflevector <8 x double> %191, <8 x double> poison, <8 x i32> zeroinitializer
  %192 = add nuw i64 %value_phi153, 1152921504606846975
  %193 = mul i64 %192, %"A::Array.size.sroa.0.0.copyload"
  %194 = add i64 %186, %193
  %195 = shl i64 %194, 4
  %196 = getelementptr i8, ptr %4, i64 %195
  %res.i383 = load <16 x double>, ptr %196, align 8
  %res.i384 = shufflevector <16 x double> %res.i383, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i385 = shufflevector <16 x double> %res.i383, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %197 = fneg <8 x double> %res.i385
  %198 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i384, <8 x double> %res.i381, <8 x double> %value_phi157)
  %199 = call <8 x double> @llvm.fma.v8f64(<8 x double> %197, <8 x double> %res.i382, <8 x double> %198)
  %200 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i384, <8 x double> %res.i382, <8 x double> %value_phi155)
  %201 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i385, <8 x double> %res.i381, <8 x double> %200)
  %202 = add i64 %187, %193
  %203 = shl i64 %202, 4
  %204 = getelementptr i8, ptr %4, i64 %203
  %res.i386 = load <16 x double>, ptr %204, align 8
  %res.i387 = shufflevector <16 x double> %res.i386, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i388 = shufflevector <16 x double> %res.i386, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %205 = fneg <8 x double> %res.i388
  %206 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i387, <8 x double> %res.i381, <8 x double> %value_phi158)
  %207 = call <8 x double> @llvm.fma.v8f64(<8 x double> %205, <8 x double> %res.i382, <8 x double> %206)
  %208 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i387, <8 x double> %res.i382, <8 x double> %value_phi156)
  %209 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i388, <8 x double> %res.i381, <8 x double> %208)
  %.not459.not = icmp eq i64 %value_phi153, %".n::Int64"
  %210 = add nuw i64 %value_phi153, 1
  br i1 %.not459.not, label %L770, label %L706

L770:                                             ; preds = %L706, %L680
  %.sroa.6.0 = phi <8 x double> [ zeroinitializer, %L680 ], [ %209, %L706 ]
  %.sroa.0.0 = phi <8 x double> [ zeroinitializer, %L680 ], [ %201, %L706 ]
  %.sroa.0563.0 = phi <8 x double> [ zeroinitializer, %L680 ], [ %199, %L706 ]
  %.sroa.6565.0 = phi <8 x double> [ zeroinitializer, %L680 ], [ %207, %L706 ]
  store <8 x double> %.sroa.0.0, ptr %0, align 16
  %.sroa.6.0..sroa_idx = getelementptr inbounds i8, ptr %0, i64 64
  store <8 x double> %.sroa.6.0, ptr %.sroa.6.0..sroa_idx, align 16
  store <8 x double> %.sroa.0563.0, ptr %1, align 16
  %.sroa.6565.0..sroa_idx = getelementptr inbounds i8, ptr %1, i64 64
  store <8 x double> %.sroa.6565.0, ptr %.sroa.6565.0..sroa_idx, align 16
  %"\CE\B2::Complex.unbox179" = load double, ptr %"\CE\B2::Complex", align 8
  %211 = fcmp une double %"\CE\B2::Complex.unbox179", 0.000000e+00
  %"\CE\B2::Complex.im_ptr180.unbox" = load double, ptr %"\CE\B2::Complex.im_ptr180", align 8
  %212 = fcmp une double %"\CE\B2::Complex.im_ptr180.unbox", 0.000000e+00
  %.not462 = or i1 %211, %212
  %213 = insertelement <8 x double> poison, double %"\CE\B2::Complex.unbox179", i64 0
  %res.i395 = shufflevector <8 x double> %213, <8 x double> poison, <8 x i32> zeroinitializer
  %214 = insertelement <8 x double> poison, double %"\CE\B2::Complex.im_ptr180.unbox", i64 0
  %res.i396 = shufflevector <8 x double> %214, <8 x double> poison, <8 x i32> zeroinitializer
  %215 = fneg <8 x double> %res.i396
  %216 = load <1 x double>, ptr %"\CE\B1::Complex", align 8
  %res.i389 = shufflevector <1 x double> %216, <1 x double> poison, <8 x i32> zeroinitializer
  %217 = load <1 x double>, ptr %"\CE\B1::Complex.im_ptr184", align 8
  %res.i390 = shufflevector <1 x double> %217, <1 x double> poison, <8 x i32> zeroinitializer
  %218 = fneg <8 x double> %res.i390
  br label %pass178

L789:                                             ; preds = %pass178
  %gep553 = getelementptr i8, ptr %invariant.gep552, i64 %405
  %res.i392 = load <16 x double>, ptr %gep553, align 8
  %res.i393 = shufflevector <16 x double> %res.i392, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i394 = shufflevector <16 x double> %res.i392, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %219 = fmul <8 x double> %res.i393, %res.i395
  %220 = call <8 x double> @llvm.fma.v8f64(<8 x double> %215, <8 x double> %res.i394, <8 x double> %219)
  %221 = fmul <8 x double> %res.i394, %res.i395
  %222 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i396, <8 x double> %res.i393, <8 x double> %221)
  br label %L808

L808:                                             ; preds = %pass178, %L789
  %value_phi181 = phi <8 x double> [ %220, %L789 ], [ <double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00>, %pass178 ]
  %value_phi182 = phi <8 x double> [ %222, %L789 ], [ <double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00>, %pass178 ]
  %.unbox185 = load <8 x double>, ptr %401, align 16
  %223 = call <8 x double> @llvm.fma.v8f64(<8 x double> %218, <8 x double> %.unbox185, <8 x double> %value_phi181)
  %.unbox186 = load <8 x double>, ptr %400, align 16
  %224 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i389, <8 x double> %.unbox186, <8 x double> %223)
  %225 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i390, <8 x double> %.unbox186, <8 x double> %value_phi182)
  %226 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i389, <8 x double> %.unbox185, <8 x double> %225)
  %res.i391 = shufflevector <8 x double> %224, <8 x double> %226, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  %gep555 = getelementptr i8, ptr %invariant.gep552, i64 %405
  store <16 x double> %res.i391, ptr %gep555, align 8
  %.not463.not = icmp eq i64 %value_phi169, 2
  %227 = add nuw nsw i64 %value_phi169, 1
  br i1 %.not463.not, label %L845, label %pass178

L845:                                             ; preds = %L808
  %228 = add i64 %value_phi144525, 16
  %229 = add i64 %value_phi144525, 31
  %.not458 = icmp sgt i64 %229, %"m::Int64"
  br i1 %.not458, label %L848.preheader, label %L680

L853:                                             ; preds = %L941, %L853.lr.ph
  %value_phi194528 = phi i64 [ %value_phi144.lcssa, %L853.lr.ph ], [ %255, %L941 ]
  br i1 %177, label %L909, label %L871.preheader

L871.preheader:                                   ; preds = %L853
  %230 = add i64 %value_phi194528, 1152921504606846975
  br label %L871

L871:                                             ; preds = %L871, %L871.preheader
  %value_phi199 = phi i64 [ %245, %L871 ], [ 1, %L871.preheader ]
  %value_phi201 = phi <8 x double> [ %244, %L871 ], [ zeroinitializer, %L871.preheader ]
  %value_phi202 = phi <8 x double> [ %242, %L871 ], [ zeroinitializer, %L871.preheader ]
  %231 = getelementptr [2 x double], ptr %173, i64 %value_phi199
  %232 = getelementptr [2 x double], ptr %231, i64 -1
  %pointerref204.sroa.0.0.copyload = load double, ptr %232, align 1
  %pointerref204.sroa.2.0..sroa_idx = getelementptr [2 x double], ptr %231, i64 -1, i64 1
  %pointerref204.sroa.2.0.copyload = load double, ptr %pointerref204.sroa.2.0..sroa_idx, align 1
  %233 = insertelement <8 x double> poison, double %pointerref204.sroa.0.0.copyload, i64 0
  %res.i397 = shufflevector <8 x double> %233, <8 x double> poison, <8 x i32> zeroinitializer
  %234 = insertelement <8 x double> poison, double %pointerref204.sroa.2.0.copyload, i64 0
  %res.i398 = shufflevector <8 x double> %234, <8 x double> poison, <8 x i32> zeroinitializer
  %235 = add nuw i64 %value_phi199, 1152921504606846975
  %236 = mul i64 %235, %"A::Array.size.sroa.0.0.copyload"
  %237 = add i64 %230, %236
  %238 = shl i64 %237, 4
  %239 = getelementptr i8, ptr %4, i64 %238
  %res.i399 = load <16 x double>, ptr %239, align 8
  %res.i400 = shufflevector <16 x double> %res.i399, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i401 = shufflevector <16 x double> %res.i399, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %240 = fneg <8 x double> %res.i401
  %241 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i400, <8 x double> %res.i397, <8 x double> %value_phi202)
  %242 = call <8 x double> @llvm.fma.v8f64(<8 x double> %240, <8 x double> %res.i398, <8 x double> %241)
  %243 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i400, <8 x double> %res.i398, <8 x double> %value_phi201)
  %244 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i401, <8 x double> %res.i397, <8 x double> %243)
  %.not465.not = icmp eq i64 %value_phi199, %".n::Int64329"
  %245 = add nuw i64 %value_phi199, 1
  br i1 %.not465.not, label %L909, label %L871

L909:                                             ; preds = %L871, %L853
  %value_phi208 = phi <8 x double> [ zeroinitializer, %L853 ], [ %244, %L871 ]
  %value_phi210 = phi <8 x double> [ zeroinitializer, %L853 ], [ %242, %L871 ]
  %246 = shl i64 %value_phi194528, 4
  br i1 %.not468, label %L922, label %L941

L922:                                             ; preds = %L909
  %gep557 = getelementptr i8, ptr %invariant.gep556, i64 %246
  %res.i405 = load <16 x double>, ptr %gep557, align 8
  %res.i406 = shufflevector <16 x double> %res.i405, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i407 = shufflevector <16 x double> %res.i405, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %247 = fmul <8 x double> %res.i406, %res.i408
  %248 = call <8 x double> @llvm.fma.v8f64(<8 x double> %182, <8 x double> %res.i407, <8 x double> %247)
  %249 = fmul <8 x double> %res.i407, %res.i408
  %250 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i409, <8 x double> %res.i406, <8 x double> %249)
  br label %L941

L941:                                             ; preds = %L922, %L909
  %value_phi214 = phi <8 x double> [ %248, %L922 ], [ <double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00>, %L909 ]
  %value_phi215 = phi <8 x double> [ %250, %L922 ], [ <double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00>, %L909 ]
  %251 = call <8 x double> @llvm.fma.v8f64(<8 x double> %185, <8 x double> %value_phi208, <8 x double> %value_phi214)
  %252 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i402, <8 x double> %value_phi210, <8 x double> %251)
  %253 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i403, <8 x double> %value_phi210, <8 x double> %value_phi215)
  %254 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i402, <8 x double> %value_phi208, <8 x double> %253)
  %res.i404 = shufflevector <8 x double> %252, <8 x double> %254, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  %gep559 = getelementptr i8, ptr %invariant.gep556, i64 %246
  store <16 x double> %res.i404, ptr %gep559, align 8
  %255 = add i64 %value_phi194528, 8
  %256 = add i64 %value_phi194528, 15
  %.not464 = icmp sgt i64 %256, %"m::Int64"
  br i1 %.not464, label %L966, label %L853

L966:                                             ; preds = %L941, %L848.preheader
  %value_phi194.lcssa = phi i64 [ %value_phi144.lcssa, %L848.preheader ], [ %255, %L941 ]
  %257 = add i64 %value_phi194.lcssa, 3
  %.not469 = icmp sgt i64 %257, %"m::Int64"
  br i1 %.not469, label %L1081, label %L970

L970:                                             ; preds = %L966
  %".n::Int64330" = call i64 @llvm.smax.i64(i64 %"n::Int64", i64 0)
  %258 = icmp slt i64 %"n::Int64", 1
  br i1 %258, label %L1026, label %L988.preheader

L988.preheader:                                   ; preds = %L970
  %259 = add i64 %value_phi194.lcssa, 1152921504606846975
  br label %L988

L988:                                             ; preds = %L988, %L988.preheader
  %value_phi224 = phi i64 [ %274, %L988 ], [ 1, %L988.preheader ]
  %value_phi226 = phi <4 x double> [ %273, %L988 ], [ zeroinitializer, %L988.preheader ]
  %value_phi227 = phi <4 x double> [ %271, %L988 ], [ zeroinitializer, %L988.preheader ]
  %260 = getelementptr [2 x double], ptr %173, i64 %value_phi224
  %261 = getelementptr [2 x double], ptr %260, i64 -1
  %pointerref229.sroa.0.0.copyload = load double, ptr %261, align 1
  %pointerref229.sroa.2.0..sroa_idx = getelementptr [2 x double], ptr %260, i64 -1, i64 1
  %pointerref229.sroa.2.0.copyload = load double, ptr %pointerref229.sroa.2.0..sroa_idx, align 1
  %262 = insertelement <4 x double> poison, double %pointerref229.sroa.0.0.copyload, i64 0
  %res.i410 = shufflevector <4 x double> %262, <4 x double> poison, <4 x i32> zeroinitializer
  %263 = insertelement <4 x double> poison, double %pointerref229.sroa.2.0.copyload, i64 0
  %res.i411 = shufflevector <4 x double> %263, <4 x double> poison, <4 x i32> zeroinitializer
  %264 = add nuw i64 %value_phi224, 1152921504606846975
  %265 = mul i64 %264, %"A::Array.size.sroa.0.0.copyload"
  %266 = add i64 %259, %265
  %267 = shl i64 %266, 4
  %268 = getelementptr i8, ptr %4, i64 %267
  %res.i412 = load <8 x double>, ptr %268, align 8
  %res.i413 = shufflevector <8 x double> %res.i412, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i414 = shufflevector <8 x double> %res.i412, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %269 = fneg <4 x double> %res.i414
  %270 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i413, <4 x double> %res.i410, <4 x double> %value_phi227)
  %271 = call <4 x double> @llvm.fma.v4f64(<4 x double> %269, <4 x double> %res.i411, <4 x double> %270)
  %272 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i413, <4 x double> %res.i411, <4 x double> %value_phi226)
  %273 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i414, <4 x double> %res.i410, <4 x double> %272)
  %.not470.not = icmp eq i64 %value_phi224, %".n::Int64330"
  %274 = add nuw i64 %value_phi224, 1
  br i1 %.not470.not, label %L1026, label %L988

L1026:                                            ; preds = %L988, %L970
  %value_phi233 = phi <4 x double> [ zeroinitializer, %L970 ], [ %273, %L988 ]
  %value_phi235 = phi <4 x double> [ zeroinitializer, %L970 ], [ %271, %L988 ]
  %"\CE\B2::Complex.unbox237" = load double, ptr %"\CE\B2::Complex", align 8
  %275 = fcmp une double %"\CE\B2::Complex.unbox237", 0.000000e+00
  %"\CE\B2::Complex.im_ptr238" = getelementptr inbounds i8, ptr %"\CE\B2::Complex", i64 8
  %"\CE\B2::Complex.im_ptr238.unbox" = load double, ptr %"\CE\B2::Complex.im_ptr238", align 8
  %276 = fcmp une double %"\CE\B2::Complex.im_ptr238.unbox", 0.000000e+00
  %.not473 = or i1 %275, %276
  %277 = shl i64 %value_phi194.lcssa, 4
  br i1 %.not473, label %L1039, label %L1058

L1039:                                            ; preds = %L1026
  %278 = getelementptr i8, ptr %174, i64 %277
  %279 = getelementptr i8, ptr %278, i64 -16
  %res.i438 = load <8 x double>, ptr %279, align 8
  %res.i439 = shufflevector <8 x double> %res.i438, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i440 = shufflevector <8 x double> %res.i438, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %280 = insertelement <4 x double> poison, double %"\CE\B2::Complex.unbox237", i64 0
  %res.i441 = shufflevector <4 x double> %280, <4 x double> poison, <4 x i32> zeroinitializer
  %281 = insertelement <4 x double> poison, double %"\CE\B2::Complex.im_ptr238.unbox", i64 0
  %res.i442 = shufflevector <4 x double> %281, <4 x double> poison, <4 x i32> zeroinitializer
  %282 = fneg <4 x double> %res.i442
  %283 = fmul <4 x double> %res.i439, %res.i441
  %284 = call <4 x double> @llvm.fma.v4f64(<4 x double> %282, <4 x double> %res.i440, <4 x double> %283)
  %285 = fmul <4 x double> %res.i440, %res.i441
  %286 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i442, <4 x double> %res.i439, <4 x double> %285)
  br label %L1058

L1058:                                            ; preds = %L1039, %L1026
  %value_phi239 = phi <4 x double> [ %284, %L1039 ], [ <double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00>, %L1026 ]
  %value_phi240 = phi <4 x double> [ %286, %L1039 ], [ <double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00>, %L1026 ]
  %287 = load <1 x double>, ptr %"\CE\B1::Complex", align 8
  %res.i415 = shufflevector <1 x double> %287, <1 x double> poison, <4 x i32> zeroinitializer
  %"\CE\B1::Complex.im_ptr242" = getelementptr inbounds i8, ptr %"\CE\B1::Complex", i64 8
  %288 = load <1 x double>, ptr %"\CE\B1::Complex.im_ptr242", align 8
  %res.i416 = shufflevector <1 x double> %288, <1 x double> poison, <4 x i32> zeroinitializer
  %289 = fneg <4 x double> %res.i416
  %290 = call <4 x double> @llvm.fma.v4f64(<4 x double> %289, <4 x double> %value_phi233, <4 x double> %value_phi239)
  %291 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i415, <4 x double> %value_phi235, <4 x double> %290)
  %292 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i416, <4 x double> %value_phi235, <4 x double> %value_phi240)
  %293 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i415, <4 x double> %value_phi233, <4 x double> %292)
  %res.i417 = shufflevector <4 x double> %291, <4 x double> %293, <8 x i32> <i32 0, i32 4, i32 1, i32 5, i32 2, i32 6, i32 3, i32 7>
  %294 = getelementptr i8, ptr %174, i64 %277
  %295 = getelementptr i8, ptr %294, i64 -16
  store <8 x double> %res.i417, ptr %295, align 8
  %296 = add i64 %value_phi194.lcssa, 4
  br label %L1081

L1081:                                            ; preds = %L1058, %L966
  %value_phi243 = phi i64 [ %296, %L1058 ], [ %value_phi194.lcssa, %L966 ]
  %297 = add i64 %value_phi243, 1
  %.not474 = icmp sgt i64 %297, %"m::Int64"
  br i1 %.not474, label %L1197, label %L1086

L1086:                                            ; preds = %L1081
  %".n::Int64331" = call i64 @llvm.smax.i64(i64 %"n::Int64", i64 0)
  %298 = icmp slt i64 %"n::Int64", 1
  br i1 %298, label %L1142, label %L1104.preheader

L1104.preheader:                                  ; preds = %L1086
  %299 = add i64 %value_phi243, 1152921504606846975
  br label %L1104

L1104:                                            ; preds = %L1104, %L1104.preheader
  %value_phi248 = phi i64 [ %314, %L1104 ], [ 1, %L1104.preheader ]
  %value_phi250 = phi <2 x double> [ %313, %L1104 ], [ zeroinitializer, %L1104.preheader ]
  %value_phi251 = phi <2 x double> [ %311, %L1104 ], [ zeroinitializer, %L1104.preheader ]
  %300 = getelementptr [2 x double], ptr %173, i64 %value_phi248
  %301 = getelementptr [2 x double], ptr %300, i64 -1
  %pointerref253.sroa.0.0.copyload = load double, ptr %301, align 1
  %pointerref253.sroa.2.0..sroa_idx = getelementptr [2 x double], ptr %300, i64 -1, i64 1
  %pointerref253.sroa.2.0.copyload = load double, ptr %pointerref253.sroa.2.0..sroa_idx, align 1
  %302 = insertelement <2 x double> poison, double %pointerref253.sroa.0.0.copyload, i64 0
  %res.i418 = shufflevector <2 x double> %302, <2 x double> poison, <2 x i32> zeroinitializer
  %303 = insertelement <2 x double> poison, double %pointerref253.sroa.2.0.copyload, i64 0
  %res.i419 = shufflevector <2 x double> %303, <2 x double> poison, <2 x i32> zeroinitializer
  %304 = add nuw i64 %value_phi248, 1152921504606846975
  %305 = mul i64 %304, %"A::Array.size.sroa.0.0.copyload"
  %306 = add i64 %299, %305
  %307 = shl i64 %306, 4
  %308 = getelementptr i8, ptr %4, i64 %307
  %res.i420 = load <4 x double>, ptr %308, align 8
  %res.i421 = shufflevector <4 x double> %res.i420, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i422 = shufflevector <4 x double> %res.i420, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %309 = fneg <2 x double> %res.i422
  %310 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i421, <2 x double> %res.i418, <2 x double> %value_phi251)
  %311 = call <2 x double> @llvm.fma.v2f64(<2 x double> %309, <2 x double> %res.i419, <2 x double> %310)
  %312 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i421, <2 x double> %res.i419, <2 x double> %value_phi250)
  %313 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i422, <2 x double> %res.i418, <2 x double> %312)
  %.not475.not = icmp eq i64 %value_phi248, %".n::Int64331"
  %314 = add nuw i64 %value_phi248, 1
  br i1 %.not475.not, label %L1142, label %L1104

L1142:                                            ; preds = %L1104, %L1086
  %value_phi257 = phi <2 x double> [ zeroinitializer, %L1086 ], [ %313, %L1104 ]
  %value_phi259 = phi <2 x double> [ zeroinitializer, %L1086 ], [ %311, %L1104 ]
  %"\CE\B2::Complex.unbox261" = load double, ptr %"\CE\B2::Complex", align 8
  %315 = fcmp une double %"\CE\B2::Complex.unbox261", 0.000000e+00
  %"\CE\B2::Complex.im_ptr262" = getelementptr inbounds i8, ptr %"\CE\B2::Complex", i64 8
  %"\CE\B2::Complex.im_ptr262.unbox" = load double, ptr %"\CE\B2::Complex.im_ptr262", align 8
  %316 = fcmp une double %"\CE\B2::Complex.im_ptr262.unbox", 0.000000e+00
  %.not478 = or i1 %315, %316
  %317 = shl i64 %value_phi243, 4
  br i1 %.not478, label %L1155, label %L1174

L1155:                                            ; preds = %L1142
  %318 = getelementptr i8, ptr %174, i64 %317
  %319 = getelementptr i8, ptr %318, i64 -16
  %res.i433 = load <4 x double>, ptr %319, align 8
  %res.i434 = shufflevector <4 x double> %res.i433, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i435 = shufflevector <4 x double> %res.i433, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %320 = insertelement <2 x double> poison, double %"\CE\B2::Complex.unbox261", i64 0
  %res.i436 = shufflevector <2 x double> %320, <2 x double> poison, <2 x i32> zeroinitializer
  %321 = insertelement <2 x double> poison, double %"\CE\B2::Complex.im_ptr262.unbox", i64 0
  %res.i437 = shufflevector <2 x double> %321, <2 x double> poison, <2 x i32> zeroinitializer
  %322 = fneg <2 x double> %res.i437
  %323 = fmul <2 x double> %res.i434, %res.i436
  %324 = call <2 x double> @llvm.fma.v2f64(<2 x double> %322, <2 x double> %res.i435, <2 x double> %323)
  %325 = fmul <2 x double> %res.i435, %res.i436
  %326 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i437, <2 x double> %res.i434, <2 x double> %325)
  br label %L1174

L1174:                                            ; preds = %L1155, %L1142
  %value_phi263 = phi <2 x double> [ %324, %L1155 ], [ <double -0.000000e+00, double -0.000000e+00>, %L1142 ]
  %value_phi264 = phi <2 x double> [ %326, %L1155 ], [ <double -0.000000e+00, double -0.000000e+00>, %L1142 ]
  %327 = load <2 x double>, ptr %"\CE\B1::Complex", align 8
  %res.i423 = shufflevector <2 x double> %327, <2 x double> poison, <2 x i32> zeroinitializer
  %bc1 = bitcast <2 x double> %327 to <2 x i64>
  %328 = extractelement <2 x i64> %bc1, i64 1
  %329 = bitcast i64 %328 to <1 x double>
  %res.i424 = shufflevector <1 x double> %329, <1 x double> poison, <2 x i32> zeroinitializer
  %330 = fneg <2 x double> %res.i424
  %331 = call <2 x double> @llvm.fma.v2f64(<2 x double> %330, <2 x double> %value_phi257, <2 x double> %value_phi263)
  %332 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i423, <2 x double> %value_phi259, <2 x double> %331)
  %333 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i424, <2 x double> %value_phi259, <2 x double> %value_phi264)
  %334 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i423, <2 x double> %value_phi257, <2 x double> %333)
  %res.i425 = shufflevector <2 x double> %332, <2 x double> %334, <4 x i32> <i32 0, i32 2, i32 1, i32 3>
  %335 = getelementptr i8, ptr %174, i64 %317
  %336 = getelementptr i8, ptr %335, i64 -16
  store <4 x double> %res.i425, ptr %336, align 8
  %337 = add i64 %value_phi243, 2
  br label %L1197

L1197:                                            ; preds = %L1174, %L1081
  %value_phi267 = phi i64 [ %337, %L1174 ], [ %value_phi243, %L1081 ]
  %.not479 = icmp sgt i64 %value_phi267, %"m::Int64"
  br i1 %.not479, label %L1319, label %L1202

L1202:                                            ; preds = %L1197
  %".n::Int64332" = call i64 @llvm.smax.i64(i64 %"n::Int64", i64 0)
  %338 = icmp slt i64 %"n::Int64", 1
  br i1 %338, label %L1258, label %L1220.preheader

L1220.preheader:                                  ; preds = %L1202
  %339 = add i64 %value_phi267, 1152921504606846975
  br label %L1220

L1220:                                            ; preds = %L1220, %L1220.preheader
  %value_phi272 = phi i64 [ %354, %L1220 ], [ 1, %L1220.preheader ]
  %value_phi274 = phi <1 x double> [ %353, %L1220 ], [ zeroinitializer, %L1220.preheader ]
  %value_phi275 = phi <1 x double> [ %351, %L1220 ], [ zeroinitializer, %L1220.preheader ]
  %340 = getelementptr [2 x double], ptr %173, i64 %value_phi272
  %341 = getelementptr [2 x double], ptr %340, i64 -1
  %pointerref277.sroa.0.0.copyload = load double, ptr %341, align 1
  %pointerref277.sroa.2.0..sroa_idx = getelementptr [2 x double], ptr %340, i64 -1, i64 1
  %pointerref277.sroa.2.0.copyload = load double, ptr %pointerref277.sroa.2.0..sroa_idx, align 1
  %342 = insertelement <1 x double> poison, double %pointerref277.sroa.0.0.copyload, i64 0
  %343 = insertelement <1 x double> poison, double %pointerref277.sroa.2.0.copyload, i64 0
  %344 = add nuw i64 %value_phi272, 1152921504606846975
  %345 = mul i64 %344, %"A::Array.size.sroa.0.0.copyload"
  %346 = add i64 %339, %345
  %347 = shl i64 %346, 4
  %348 = getelementptr i8, ptr %4, i64 %347
  %res.i426 = load <2 x double>, ptr %348, align 8
  %res.i427 = shufflevector <2 x double> %res.i426, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i428 = shufflevector <2 x double> %res.i426, <2 x double> poison, <1 x i32> <i32 1>
  %349 = fneg <1 x double> %res.i428
  %350 = call <1 x double> @llvm.fma.v1f64(<1 x double> %res.i427, <1 x double> %342, <1 x double> %value_phi275)
  %351 = call <1 x double> @llvm.fma.v1f64(<1 x double> %349, <1 x double> %343, <1 x double> %350)
  %352 = call <1 x double> @llvm.fma.v1f64(<1 x double> %res.i427, <1 x double> %343, <1 x double> %value_phi274)
  %353 = call <1 x double> @llvm.fma.v1f64(<1 x double> %res.i428, <1 x double> %342, <1 x double> %352)
  %.not480.not = icmp eq i64 %value_phi272, %".n::Int64332"
  %354 = add nuw i64 %value_phi272, 1
  br i1 %.not480.not, label %L1258, label %L1220

L1258:                                            ; preds = %L1220, %L1202
  %value_phi281 = phi <1 x double> [ zeroinitializer, %L1202 ], [ %353, %L1220 ]
  %value_phi283 = phi <1 x double> [ zeroinitializer, %L1202 ], [ %351, %L1220 ]
  %"\CE\B2::Complex.unbox285" = load double, ptr %"\CE\B2::Complex", align 8
  %355 = fcmp une double %"\CE\B2::Complex.unbox285", 0.000000e+00
  %"\CE\B2::Complex.im_ptr286" = getelementptr inbounds i8, ptr %"\CE\B2::Complex", i64 8
  %"\CE\B2::Complex.im_ptr286.unbox" = load double, ptr %"\CE\B2::Complex.im_ptr286", align 8
  %356 = fcmp une double %"\CE\B2::Complex.im_ptr286.unbox", 0.000000e+00
  %.not483 = or i1 %355, %356
  %357 = shl i64 %value_phi267, 4
  br i1 %.not483, label %L1271, label %L1290

L1271:                                            ; preds = %L1258
  %358 = getelementptr i8, ptr %174, i64 %357
  %359 = getelementptr i8, ptr %358, i64 -16
  %res.i430 = load <2 x double>, ptr %359, align 8
  %res.i431 = shufflevector <2 x double> %res.i430, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i432 = shufflevector <2 x double> %res.i430, <2 x double> poison, <1 x i32> <i32 1>
  %360 = insertelement <1 x double> poison, double %"\CE\B2::Complex.unbox285", i64 0
  %361 = insertelement <1 x double> poison, double %"\CE\B2::Complex.im_ptr286.unbox", i64 0
  %362 = fneg <1 x double> %361
  %363 = fmul <1 x double> %res.i431, %360
  %364 = call <1 x double> @llvm.fma.v1f64(<1 x double> %362, <1 x double> %res.i432, <1 x double> %363)
  %365 = fmul <1 x double> %res.i432, %360
  %366 = call <1 x double> @llvm.fma.v1f64(<1 x double> %361, <1 x double> %res.i431, <1 x double> %365)
  br label %L1290

L1290:                                            ; preds = %L1271, %L1258
  %value_phi287 = phi <1 x double> [ %364, %L1271 ], [ <double -0.000000e+00>, %L1258 ]
  %value_phi288 = phi <1 x double> [ %366, %L1271 ], [ <double -0.000000e+00>, %L1258 ]
  %367 = load <1 x double>, ptr %"\CE\B1::Complex", align 8
  %"\CE\B1::Complex.im_ptr290" = getelementptr inbounds i8, ptr %"\CE\B1::Complex", i64 8
  %368 = load <1 x double>, ptr %"\CE\B1::Complex.im_ptr290", align 8
  %369 = fneg <1 x double> %368
  %370 = call <1 x double> @llvm.fma.v1f64(<1 x double> %369, <1 x double> %value_phi281, <1 x double> %value_phi287)
  %371 = call <1 x double> @llvm.fma.v1f64(<1 x double> %367, <1 x double> %value_phi283, <1 x double> %370)
  %372 = call <1 x double> @llvm.fma.v1f64(<1 x double> %368, <1 x double> %value_phi283, <1 x double> %value_phi288)
  %373 = call <1 x double> @llvm.fma.v1f64(<1 x double> %367, <1 x double> %value_phi281, <1 x double> %372)
  %res.i429 = shufflevector <1 x double> %371, <1 x double> %373, <2 x i32> <i32 0, i32 1>
  %374 = getelementptr i8, ptr %174, i64 %357
  %375 = getelementptr i8, ptr %374, i64 -16
  store <2 x double> %res.i429, ptr %375, align 8
  br label %L1319

L1319:                                            ; preds = %L1290, %L1197, %L650, %L597
  ret void

pass27.1:                                         ; preds = %pass27.1, %L140
  %value_phi19504 = phi i64 [ %397, %pass27.1 ], [ 1, %L140 ]
  %376 = shl i64 %value_phi19504, 4
  %gep535 = getelementptr i8, ptr %invariant.gep534, i64 %376
  %377 = add i64 %value_phi19504, 1152921504606846975
  %378 = add i64 %value_phi9509, 1152921504606846975
  %379 = mul i64 %378, %"A::Array.size.sroa.0.0.copyload"
  %380 = add i64 %377, %379
  %381 = shl i64 %380, 4
  %382 = getelementptr i8, ptr %4, i64 %381
  %res.i344 = load <16 x double>, ptr %382, align 8
  %res.i346 = shufflevector <16 x double> %res.i344, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %res.i345 = shufflevector <16 x double> %res.i344, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i341 = load <16 x double>, ptr %gep535, align 8
  %res.i343 = shufflevector <16 x double> %res.i341, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %res.i342 = shufflevector <16 x double> %res.i341, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %383 = fneg <8 x double> %res.i346
  %384 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i345, <8 x double> %res.i, <8 x double> %res.i342)
  %385 = call <8 x double> @llvm.fma.v8f64(<8 x double> %383, <8 x double> %res.i339, <8 x double> %384)
  %386 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i345, <8 x double> %res.i339, <8 x double> %res.i343)
  %387 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i346, <8 x double> %res.i, <8 x double> %386)
  %388 = mul i64 %value_phi9509, %"A::Array.size.sroa.0.0.copyload"
  %389 = add i64 %377, %388
  %390 = shl i64 %389, 4
  %391 = getelementptr i8, ptr %4, i64 %390
  %res.i344.1 = load <16 x double>, ptr %391, align 8
  %res.i346.1 = shufflevector <16 x double> %res.i344.1, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %res.i345.1 = shufflevector <16 x double> %res.i344.1, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %392 = fneg <8 x double> %res.i346.1
  %393 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i345.1, <8 x double> %res.i338, <8 x double> %385)
  %394 = call <8 x double> @llvm.fma.v8f64(<8 x double> %392, <8 x double> %res.i340, <8 x double> %393)
  %395 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i345.1, <8 x double> %res.i340, <8 x double> %387)
  %396 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i346.1, <8 x double> %res.i338, <8 x double> %395)
  %res.i347 = shufflevector <8 x double> %394, <8 x double> %396, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  store <16 x double> %res.i347, ptr %gep535, align 8
  %397 = add i64 %value_phi19504, 8
  %398 = add i64 %value_phi19504, 15
  %.not448 = icmp sgt i64 %398, %"m::Int64"
  br i1 %.not448, label %L236.preheader, label %pass27.1

pass178:                                          ; preds = %L808, %L770
  %value_phi169 = phi i64 [ 1, %L770 ], [ %227, %L808 ]
  %399 = add nsw i64 %value_phi169, -1
  %400 = getelementptr inbounds [1 x <8 x double>], ptr %1, i64 %399
  %401 = getelementptr inbounds [1 x <8 x double>], ptr %0, i64 %399
  %402 = shl i64 %value_phi169, 7
  %403 = shl i64 %value_phi144525, 4
  %404 = add i64 %403, -128
  %405 = add i64 %402, %404
  br i1 %.not462, label %L789, label %L808
}
