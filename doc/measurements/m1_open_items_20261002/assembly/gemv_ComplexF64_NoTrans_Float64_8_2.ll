; Function Signature: gemv_kernel!(InnerBLAS.Vectorized{8, 2}, InnerBLAS.UnitStride, InnerBLAS.NoTrans, Float64, Array{Base.Complex{Float64}, 2}, Array{Base.Complex{Float64}, 1}, Float64, Array{Base.Complex{Float64}, 1}, Int64, Int64, Nothing)
; Function Attrs: noinline
define void @"julia_gemv_kernel!_5439"(double %"\CE\B1::Float64", ptr noundef nonnull align 8 dereferenceable(32) %"A::Array", ptr noundef nonnull align 8 dereferenceable(24) %"x::Array", double %"\CE\B2::Float64", ptr noundef nonnull align 8 dereferenceable(24) %"y::Array", i64 signext %"m::Int64", i64 signext %"n::Int64") #0 {
top:
  %"\CE\B2::Float64.fr" = freeze double %"\CE\B2::Float64"
  %0 = icmp sgt i64 %"m::Int64", 4611686018427387903
  br i1 %0, label %L4, label %L6

L4:                                               ; preds = %top
  call void @j_throw_vectorized_length_5621(ptr nonnull @"jl_sym#gemv!#5622.jit", i64 signext %"m::Int64") #4
  unreachable

L6:                                               ; preds = %top
  %1 = icmp sgt i64 %"n::Int64", 4611686018427387903
  br i1 %1, label %L9, label %L11

L9:                                               ; preds = %L6
  call void @j_throw_vectorized_length_5621(ptr nonnull @"jl_sym#gemv!#5622.jit", i64 signext %"n::Int64") #4
  unreachable

L11:                                              ; preds = %L6
  %2 = load ptr, ptr %"A::Array", align 8
  %"A::Array.size_ptr" = getelementptr inbounds i8, ptr %"A::Array", i64 16
  %"A::Array.size.sroa.0.0.copyload" = load i64, ptr %"A::Array.size_ptr", align 8
  %3 = shl i64 %"m::Int64", 4
  %4 = mul i64 %3, %"n::Int64"
  %5 = icmp slt i64 %4, 1048576
  %6 = fcmp une double %"\CE\B2::Float64.fr", 0.000000e+00
  %or.cond = or i1 %5, %6
  %7 = load ptr, ptr %"x::Array", align 8
  %8 = load ptr, ptr %"y::Array", align 8
  %.not398449 = icmp slt i64 %"m::Int64", 16
  br i1 %or.cond, label %L621, label %L25

L25:                                              ; preds = %L11
  br i1 %.not398449, label %L68.preheader, label %L40.preheader

L40.preheader:                                    ; preds = %L40.preheader, %L25
  %indvar = phi i64 [ %indvar.next, %L40.preheader ], [ 0, %L25 ]
  %value_phi424 = phi i64 [ %10, %L40.preheader ], [ 1, %L25 ]
  %9 = shl i64 %indvar, 8
  %scevgep = getelementptr i8, ptr %8, i64 %9
  call void @llvm.memset.p0.i64(ptr noundef nonnull align 8 dereferenceable(256) %scevgep, i8 0, i64 256, i1 false)
  %10 = add i64 %value_phi424, 16
  %11 = add i64 %value_phi424, 31
  %.not = icmp sgt i64 %11, %"m::Int64"
  %indvar.next = add i64 %indvar, 1
  br i1 %.not, label %L68.preheader, label %L40.preheader

L68.preheader:                                    ; preds = %L40.preheader, %L25
  %value_phi.lcssa = phi i64 [ 1, %L25 ], [ %10, %L40.preheader ]
  %12 = add i64 %value_phi.lcssa, 7
  %.not386425 = icmp sgt i64 %12, %"m::Int64"
  br i1 %.not386425, label %L86, label %L73.lr.ph

L73.lr.ph:                                        ; preds = %L68.preheader
  %invariant.gep = getelementptr i8, ptr %8, i64 -16
  br label %L73

L73:                                              ; preds = %L73, %L73.lr.ph
  %value_phi6426 = phi i64 [ %value_phi.lcssa, %L73.lr.ph ], [ %14, %L73 ]
  %13 = shl i64 %value_phi6426, 4
  %gep458 = getelementptr i8, ptr %invariant.gep, i64 %13
  store <16 x double> zeroinitializer, ptr %gep458, align 8
  %14 = add i64 %value_phi6426, 8
  %15 = add i64 %value_phi6426, 15
  %.not386 = icmp sgt i64 %15, %"m::Int64"
  br i1 %.not386, label %L86, label %L73

L86:                                              ; preds = %L73, %L68.preheader
  %value_phi6.lcssa = phi i64 [ %value_phi.lcssa, %L68.preheader ], [ %14, %L73 ]
  %16 = add nsw i64 %"m::Int64", 1
  %17 = sub i64 %16, %value_phi6.lcssa
  %18 = icmp slt i64 %17, 4
  br i1 %18, label %L102, label %L90

L90:                                              ; preds = %L86
  %19 = shl i64 %value_phi6.lcssa, 4
  %20 = getelementptr i8, ptr %8, i64 %19
  %21 = getelementptr i8, ptr %20, i64 -16
  store <8 x double> zeroinitializer, ptr %21, align 8
  %22 = add i64 %value_phi6.lcssa, 4
  %23 = sub i64 %"m::Int64", %value_phi6.lcssa
  %.pre492 = add i64 %23, -3
  br label %L102

L102:                                             ; preds = %L90, %L86
  %.pre-phi = phi i64 [ %17, %L86 ], [ %.pre492, %L90 ]
  %value_phi7 = phi i64 [ %value_phi6.lcssa, %L86 ], [ %22, %L90 ]
  %24 = icmp slt i64 %.pre-phi, 2
  br i1 %24, label %L119, label %L107

L107:                                             ; preds = %L102
  %25 = shl i64 %value_phi7, 4
  %26 = getelementptr i8, ptr %8, i64 %25
  %27 = getelementptr i8, ptr %26, i64 -16
  store <4 x double> zeroinitializer, ptr %27, align 8
  %28 = add i64 %value_phi7, 2
  br label %L119

L119:                                             ; preds = %L107, %L102
  %value_phi8 = phi i64 [ %28, %L107 ], [ %value_phi7, %L102 ]
  %29 = sub i64 %"m::Int64", %value_phi8
  %30 = icmp ugt i64 %29, 9223372036854775806
  br i1 %30, label %L130, label %L124

L124:                                             ; preds = %L119
  %pointerset_idx = shl i64 %value_phi8, 4
  %31 = getelementptr i8, ptr %8, i64 %pointerset_idx
  %pointerset_ptr = getelementptr i8, ptr %31, i64 -16
  call void @llvm.memset.p0.i64(ptr noundef nonnull align 1 dereferenceable(16) %pointerset_ptr, i8 0, i64 16, i1 false)
  br label %L130

L130:                                             ; preds = %L124, %L119
  %.not387433 = icmp slt i64 %"n::Int64", 2
  br i1 %.not387433, label %L311.preheader, label %L136.lr.ph

L136.lr.ph:                                       ; preds = %L130
  %.not388428 = icmp slt i64 %"m::Int64", 8
  %invariant.gep459 = getelementptr i8, ptr %8, i64 -16
  br label %L136

L311.preheader:                                   ; preds = %L309, %L130
  %value_phi9.lcssa = phi i64 [ 1, %L130 ], [ %68, %L309 ]
  %.not392441 = icmp sgt i64 %value_phi9.lcssa, %"n::Int64"
  br i1 %.not392441, label %L436.preheader, label %L314.lr.ph

L314.lr.ph:                                       ; preds = %L311.preheader
  %.not393436 = icmp slt i64 %"m::Int64", 8
  %invariant.gep467 = getelementptr i8, ptr %8, i64 -16
  br label %L314

L136:                                             ; preds = %L309, %L136.lr.ph
  %value_phi9434 = phi i64 [ 1, %L136.lr.ph ], [ %68, %L309 ]
  %32 = getelementptr [2 x double], ptr %7, i64 %value_phi9434
  %33 = getelementptr [2 x double], ptr %32, i64 -1
  %pointerref.sroa.0.0.copyload = load double, ptr %33, align 1
  %34 = insertelement <8 x double> poison, double %pointerref.sroa.0.0.copyload, i64 0
  %res.i = shufflevector <8 x double> %34, <8 x double> poison, <8 x i32> zeroinitializer
  %pointerref11.sroa.0.0.copyload = load double, ptr %32, align 1
  %35 = insertelement <8 x double> poison, double %pointerref11.sroa.0.0.copyload, i64 0
  %res.i280 = shufflevector <8 x double> %35, <8 x double> poison, <8 x i32> zeroinitializer
  %pointerref14.sroa.1.0..sroa_idx = getelementptr [2 x double], ptr %32, i64 -1, i64 1
  %pointerref14.sroa.1.0.copyload = load double, ptr %pointerref14.sroa.1.0..sroa_idx, align 1
  %36 = insertelement <8 x double> poison, double %pointerref14.sroa.1.0.copyload, i64 0
  %res.i281 = shufflevector <8 x double> %36, <8 x double> poison, <8 x i32> zeroinitializer
  %pointerref16.sroa.1.0..sroa_idx = getelementptr inbounds [2 x double], ptr %7, i64 %value_phi9434, i64 1
  %pointerref16.sroa.1.0.copyload = load double, ptr %pointerref16.sroa.1.0..sroa_idx, align 1
  %37 = insertelement <8 x double> poison, double %pointerref16.sroa.1.0.copyload, i64 0
  %res.i282 = shufflevector <8 x double> %37, <8 x double> poison, <8 x i32> zeroinitializer
  br i1 %.not388428, label %L232.preheader, label %pass27.1

L232.preheader:                                   ; preds = %pass27.1, %L136
  %value_phi19.lcssa = phi i64 [ 1, %L136 ], [ %326, %pass27.1 ]
  %.not390431 = icmp sgt i64 %value_phi19.lcssa, %"m::Int64"
  br i1 %.not390431, label %L309, label %L305

L305:                                             ; preds = %L305, %L232.preheader
  %value_phi34432 = phi i64 [ %67, %L305 ], [ %value_phi19.lcssa, %L232.preheader ]
  %38 = add i64 %value_phi34432, 1152921504606846975
  %39 = mul i64 %value_phi9434, %"A::Array.size.sroa.0.0.copyload"
  %40 = add i64 %38, %39
  %41 = shl i64 %40, 4
  %42 = getelementptr i8, ptr %2, i64 %41
  %pointerref39.sroa.5.0..sroa_idx.1 = getelementptr inbounds i8, ptr %42, i64 8
  %pointerref39.sroa.5.0.copyload.1 = load double, ptr %pointerref39.sroa.5.0..sroa_idx.1, align 1
  %pointerref39.sroa.0.0.copyload.1 = load double, ptr %42, align 1
  %43 = add i64 %value_phi9434, 1152921504606846975
  %44 = mul i64 %43, %"A::Array.size.sroa.0.0.copyload"
  %45 = add i64 %38, %44
  %46 = shl i64 %45, 4
  %47 = getelementptr i8, ptr %2, i64 %46
  %pointerref39.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %47, i64 8
  %pointerref39.sroa.5.0.copyload = load double, ptr %pointerref39.sroa.5.0..sroa_idx, align 1
  %pointerref39.sroa.0.0.copyload = load double, ptr %47, align 1
  %gep464 = getelementptr [2 x double], ptr %invariant.gep459, i64 %value_phi34432
  %48 = fneg double %pointerref39.sroa.5.0.copyload.1
  %49 = fneg double %pointerref39.sroa.5.0.copyload
  %pointerset_idx54 = shl i64 %value_phi34432, 4
  %gep466 = getelementptr i8, ptr %invariant.gep459, i64 %pointerset_idx54
  %50 = load <2 x double>, ptr %32, align 1
  %51 = shufflevector <2 x double> %50, <2 x double> poison, <2 x i32> <i32 1, i32 0>
  %52 = load <2 x double>, ptr %33, align 1
  %53 = shufflevector <2 x double> %52, <2 x double> poison, <2 x i32> <i32 1, i32 0>
  %54 = load <2 x double>, ptr %gep464, align 1
  %55 = insertelement <2 x double> poison, double %pointerref39.sroa.0.0.copyload, i64 0
  %56 = shufflevector <2 x double> %55, <2 x double> poison, <2 x i32> zeroinitializer
  %57 = call <2 x double> @llvm.fma.v2f64(<2 x double> %56, <2 x double> %52, <2 x double> %54)
  %58 = insertelement <2 x double> poison, double %49, i64 0
  %59 = insertelement <2 x double> %58, double %pointerref39.sroa.5.0.copyload, i64 1
  %60 = call <2 x double> @llvm.fma.v2f64(<2 x double> %59, <2 x double> %53, <2 x double> %57)
  %61 = insertelement <2 x double> poison, double %pointerref39.sroa.0.0.copyload.1, i64 0
  %62 = shufflevector <2 x double> %61, <2 x double> poison, <2 x i32> zeroinitializer
  %63 = call <2 x double> @llvm.fma.v2f64(<2 x double> %62, <2 x double> %50, <2 x double> %60)
  %64 = insertelement <2 x double> poison, double %48, i64 0
  %65 = insertelement <2 x double> %64, double %pointerref39.sroa.5.0.copyload.1, i64 1
  %66 = call <2 x double> @llvm.fma.v2f64(<2 x double> %65, <2 x double> %51, <2 x double> %63)
  store <2 x double> %66, ptr %gep466, align 1
  %67 = add i64 %value_phi34432, 1
  %.not390 = icmp sgt i64 %67, %"m::Int64"
  br i1 %.not390, label %L309, label %L305

L309:                                             ; preds = %L305, %L232.preheader
  %68 = add i64 %value_phi9434, 2
  %69 = add i64 %value_phi9434, 3
  %.not387 = icmp sgt i64 %69, %"n::Int64"
  br i1 %.not387, label %L311.preheader, label %L136

L436.preheader:                                   ; preds = %L433, %L311.preheader
  br i1 %.not398449, label %L483.preheader, label %L442.preheader.lr.ph

L442.preheader.lr.ph:                             ; preds = %L436.preheader
  %invariant.gep469 = getelementptr i8, ptr %8, i64 -16
  %70 = insertelement <8 x double> poison, double %"\CE\B1::Float64", i64 0
  %res.i302 = shufflevector <8 x double> %70, <8 x double> poison, <8 x i32> zeroinitializer
  br label %L442.preheader

L314:                                             ; preds = %L433, %L314.lr.ph
  %value_phi66442 = phi i64 [ %value_phi9.lcssa, %L314.lr.ph ], [ %104, %L433 ]
  %71 = getelementptr [2 x double], ptr %7, i64 %value_phi66442
  %72 = getelementptr [2 x double], ptr %71, i64 -1
  %pointerref68.sroa.0.0.copyload = load double, ptr %72, align 1
  %73 = insertelement <8 x double> poison, double %pointerref68.sroa.0.0.copyload, i64 0
  %res.i290 = shufflevector <8 x double> %73, <8 x double> poison, <8 x i32> zeroinitializer
  %pointerref70.sroa.1.0..sroa_idx = getelementptr [2 x double], ptr %71, i64 -1, i64 1
  %pointerref70.sroa.1.0.copyload = load double, ptr %pointerref70.sroa.1.0..sroa_idx, align 1
  %74 = insertelement <8 x double> poison, double %pointerref70.sroa.1.0.copyload, i64 0
  %res.i291 = shufflevector <8 x double> %74, <8 x double> poison, <8 x i32> zeroinitializer
  br i1 %.not393436, label %L370.preheader, label %L329.lr.ph

L329.lr.ph:                                       ; preds = %L314
  %75 = add i64 %value_phi66442, 1152921504606846975
  %76 = mul i64 %75, %"A::Array.size.sroa.0.0.copyload"
  %77 = add i64 %76, 1152921504606846975
  br label %L329

L370.preheader:                                   ; preds = %L329, %L314
  %value_phi71.lcssa = phi i64 [ 1, %L314 ], [ %90, %L329 ]
  %.not394439 = icmp sgt i64 %value_phi71.lcssa, %"m::Int64"
  br i1 %.not394439, label %L433, label %L427.lr.ph

L427.lr.ph:                                       ; preds = %L370.preheader
  %78 = add i64 %value_phi66442, 1152921504606846975
  %79 = mul i64 %78, %"A::Array.size.sroa.0.0.copyload"
  %80 = add i64 %79, 1152921504606846975
  br label %L427

L329:                                             ; preds = %L329, %L329.lr.ph
  %value_phi71437 = phi i64 [ 1, %L329.lr.ph ], [ %90, %L329 ]
  %81 = shl i64 %value_phi71437, 4
  %gep468 = getelementptr i8, ptr %invariant.gep467, i64 %81
  %res.i292 = load <16 x double>, ptr %gep468, align 8
  %res.i293 = shufflevector <16 x double> %res.i292, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i294 = shufflevector <16 x double> %res.i292, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %82 = add i64 %77, %value_phi71437
  %83 = shl i64 %82, 4
  %84 = getelementptr i8, ptr %2, i64 %83
  %res.i295 = load <16 x double>, ptr %84, align 8
  %res.i296 = shufflevector <16 x double> %res.i295, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i297 = shufflevector <16 x double> %res.i295, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %85 = fneg <8 x double> %res.i297
  %86 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i296, <8 x double> %res.i290, <8 x double> %res.i293)
  %87 = call <8 x double> @llvm.fma.v8f64(<8 x double> %85, <8 x double> %res.i291, <8 x double> %86)
  %88 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i296, <8 x double> %res.i291, <8 x double> %res.i294)
  %89 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i297, <8 x double> %res.i290, <8 x double> %88)
  %res.i298 = shufflevector <8 x double> %87, <8 x double> %89, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  store <16 x double> %res.i298, ptr %gep468, align 8
  %90 = add i64 %value_phi71437, 8
  %91 = add i64 %value_phi71437, 15
  %.not393 = icmp sgt i64 %91, %"m::Int64"
  br i1 %.not393, label %L370.preheader, label %L329

L427:                                             ; preds = %L427, %L427.lr.ph
  %value_phi72440 = phi i64 [ %value_phi71.lcssa, %L427.lr.ph ], [ %103, %L427 ]
  %92 = getelementptr [2 x double], ptr %8, i64 %value_phi72440
  %pointerref74.sroa.3.0..sroa_idx = getelementptr [2 x double], ptr %92, i64 -1, i64 1
  %pointerref74.sroa.3.0.copyload = load double, ptr %pointerref74.sroa.3.0..sroa_idx, align 1
  %93 = add i64 %80, %value_phi72440
  %94 = shl i64 %93, 4
  %95 = getelementptr i8, ptr %2, i64 %94
  %pointerref75.sroa.0.0.copyload = load double, ptr %95, align 1
  %pointerref75.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %95, i64 8
  %pointerref75.sroa.5.0.copyload = load double, ptr %pointerref75.sroa.5.0..sroa_idx, align 1
  %pointerref77.sroa.0.0.copyload = load double, ptr %72, align 1
  %pointerref77.sroa.5.0.copyload = load double, ptr %pointerref70.sroa.1.0..sroa_idx, align 1
  %96 = fneg double %pointerref75.sroa.5.0.copyload
  %97 = getelementptr [2 x double], ptr %92, i64 -1
  %pointerref74.sroa.0.0.copyload = load double, ptr %97, align 1
  %98 = call double @llvm.fma.f64(double %pointerref75.sroa.0.0.copyload, double %pointerref77.sroa.0.0.copyload, double %pointerref74.sroa.0.0.copyload)
  %99 = call double @llvm.fma.f64(double %96, double %pointerref77.sroa.5.0.copyload, double %98)
  %100 = call double @llvm.fma.f64(double %pointerref75.sroa.0.0.copyload, double %pointerref77.sroa.5.0.copyload, double %pointerref74.sroa.3.0.copyload)
  %101 = call double @llvm.fma.f64(double %pointerref75.sroa.5.0.copyload, double %pointerref77.sroa.0.0.copyload, double %100)
  %pointerset_idx87 = shl i64 %value_phi72440, 4
  %102 = getelementptr i8, ptr %8, i64 %pointerset_idx87
  %pointerset_ptr89 = getelementptr i8, ptr %102, i64 -16
  store double %99, ptr %pointerset_ptr89, align 1
  %"new::Complex86.sroa.2.0.pointerset_ptr89.sroa_idx" = getelementptr i8, ptr %102, i64 -8
  store double %101, ptr %"new::Complex86.sroa.2.0.pointerset_ptr89.sroa_idx", align 1
  %103 = add i64 %value_phi72440, 1
  %.not394 = icmp sgt i64 %103, %"m::Int64"
  br i1 %.not394, label %L433, label %L427

L433:                                             ; preds = %L427, %L370.preheader
  %104 = add i64 %value_phi66442, 1
  %.not392 = icmp sgt i64 %104, %"n::Int64"
  br i1 %.not392, label %L436.preheader, label %L314

L442.preheader:                                   ; preds = %L442.preheader, %L442.preheader.lr.ph
  %value_phi99444 = phi i64 [ 1, %L442.preheader.lr.ph ], [ %110, %L442.preheader ]
  %105 = shl i64 %value_phi99444, 4
  %gep470 = getelementptr i8, ptr %invariant.gep469, i64 %105
  %res.i299 = load <16 x double>, ptr %gep470, align 8
  %res.i300 = shufflevector <16 x double> %res.i299, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i301 = shufflevector <16 x double> %res.i299, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %106 = fmul <8 x double> %res.i302, %res.i300
  %107 = fmul <8 x double> %res.i302, %res.i301
  %res.i304 = shufflevector <8 x double> %106, <8 x double> %107, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  store <16 x double> %res.i304, ptr %gep470, align 8
  %gep470.1 = getelementptr i8, ptr %gep470, i64 128
  %res.i299.1 = load <16 x double>, ptr %gep470.1, align 8
  %res.i300.1 = shufflevector <16 x double> %res.i299.1, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i301.1 = shufflevector <16 x double> %res.i299.1, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %108 = fmul <8 x double> %res.i302, %res.i300.1
  %109 = fmul <8 x double> %res.i302, %res.i301.1
  %res.i304.1 = shufflevector <8 x double> %108, <8 x double> %109, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  store <16 x double> %res.i304.1, ptr %gep470.1, align 8
  %110 = add i64 %value_phi99444, 16
  %111 = add i64 %value_phi99444, 31
  %.not395 = icmp sgt i64 %111, %"m::Int64"
  br i1 %.not395, label %L483.preheader, label %L442.preheader

L483.preheader:                                   ; preds = %L442.preheader, %L436.preheader
  %value_phi99.lcssa = phi i64 [ 1, %L436.preheader ], [ %110, %L442.preheader ]
  %112 = add i64 %value_phi99.lcssa, 7
  %.not397446 = icmp sgt i64 %112, %"m::Int64"
  br i1 %.not397446, label %L514, label %L488.lr.ph

L488.lr.ph:                                       ; preds = %L483.preheader
  %invariant.gep471 = getelementptr i8, ptr %8, i64 -16
  %113 = insertelement <8 x double> poison, double %"\CE\B1::Float64", i64 0
  %res.i308 = shufflevector <8 x double> %113, <8 x double> poison, <8 x i32> zeroinitializer
  br label %L488

L488:                                             ; preds = %L488, %L488.lr.ph
  %value_phi105447 = phi i64 [ %value_phi99.lcssa, %L488.lr.ph ], [ %117, %L488 ]
  %114 = shl i64 %value_phi105447, 4
  %gep472 = getelementptr i8, ptr %invariant.gep471, i64 %114
  %res.i305 = load <16 x double>, ptr %gep472, align 8
  %res.i306 = shufflevector <16 x double> %res.i305, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i307 = shufflevector <16 x double> %res.i305, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %115 = fmul <8 x double> %res.i308, %res.i306
  %116 = fmul <8 x double> %res.i308, %res.i307
  %res.i310 = shufflevector <8 x double> %115, <8 x double> %116, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  store <16 x double> %res.i310, ptr %gep472, align 8
  %117 = add i64 %value_phi105447, 8
  %118 = add i64 %value_phi105447, 15
  %.not397 = icmp sgt i64 %118, %"m::Int64"
  br i1 %.not397, label %L514, label %L488

L514:                                             ; preds = %L488, %L483.preheader
  %value_phi105.lcssa = phi i64 [ %value_phi99.lcssa, %L483.preheader ], [ %117, %L488 ]
  %119 = sub i64 %16, %value_phi105.lcssa
  %120 = icmp slt i64 %119, 4
  br i1 %120, label %L543, label %L518

L518:                                             ; preds = %L514
  %121 = shl i64 %value_phi105.lcssa, 4
  %122 = getelementptr i8, ptr %8, i64 %121
  %123 = getelementptr i8, ptr %122, i64 -16
  %res.i311 = load <8 x double>, ptr %123, align 8
  %res.i312 = shufflevector <8 x double> %res.i311, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i313 = shufflevector <8 x double> %res.i311, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %124 = insertelement <4 x double> poison, double %"\CE\B1::Float64", i64 0
  %res.i314 = shufflevector <4 x double> %124, <4 x double> poison, <4 x i32> zeroinitializer
  %125 = fmul <4 x double> %res.i314, %res.i312
  %126 = fmul <4 x double> %res.i314, %res.i313
  %res.i316 = shufflevector <4 x double> %125, <4 x double> %126, <8 x i32> <i32 0, i32 4, i32 1, i32 5, i32 2, i32 6, i32 3, i32 7>
  store <8 x double> %res.i316, ptr %123, align 8
  %127 = add i64 %value_phi105.lcssa, 4
  %128 = sub i64 %"m::Int64", %value_phi105.lcssa
  %.pre494 = add i64 %128, -3
  br label %L543

L543:                                             ; preds = %L518, %L514
  %.pre-phi495 = phi i64 [ %119, %L514 ], [ %.pre494, %L518 ]
  %value_phi106 = phi i64 [ %value_phi105.lcssa, %L514 ], [ %127, %L518 ]
  %129 = icmp slt i64 %.pre-phi495, 2
  br i1 %129, label %L573, label %L548

L548:                                             ; preds = %L543
  %130 = shl i64 %value_phi106, 4
  %131 = getelementptr i8, ptr %8, i64 %130
  %132 = getelementptr i8, ptr %131, i64 -16
  %res.i317 = load <4 x double>, ptr %132, align 8
  %res.i318 = shufflevector <4 x double> %res.i317, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i319 = shufflevector <4 x double> %res.i317, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %133 = insertelement <2 x double> poison, double %"\CE\B1::Float64", i64 0
  %res.i320 = shufflevector <2 x double> %133, <2 x double> poison, <2 x i32> zeroinitializer
  %134 = fmul <2 x double> %res.i320, %res.i318
  %135 = fmul <2 x double> %res.i320, %res.i319
  %res.i322 = shufflevector <2 x double> %134, <2 x double> %135, <4 x i32> <i32 0, i32 2, i32 1, i32 3>
  store <4 x double> %res.i322, ptr %132, align 8
  %136 = add i64 %value_phi106, 2
  br label %L573

L573:                                             ; preds = %L548, %L543
  %value_phi107 = phi i64 [ %136, %L548 ], [ %value_phi106, %L543 ]
  %137 = sub i64 %"m::Int64", %value_phi107
  %138 = icmp ugt i64 %137, 9223372036854775806
  br i1 %138, label %L1196, label %L607

L607:                                             ; preds = %L573
  %139 = getelementptr [2 x double], ptr %8, i64 %value_phi107
  %140 = getelementptr [2 x double], ptr %139, i64 -1
  %pointerset_idx115 = shl i64 %value_phi107, 4
  %141 = getelementptr i8, ptr %8, i64 %pointerset_idx115
  %pointerset_ptr117 = getelementptr i8, ptr %141, i64 -16
  %142 = load <2 x double>, ptr %140, align 1
  %143 = insertelement <2 x double> poison, double %"\CE\B1::Float64", i64 0
  %144 = shufflevector <2 x double> %143, <2 x double> poison, <2 x i32> zeroinitializer
  %145 = fmul <2 x double> %142, %144
  store <2 x double> %145, ptr %pointerset_ptr117, align 1
  br label %L1196

L621:                                             ; preds = %L11
  br i1 %.not398449, label %L789.preheader, label %L637.lr.ph

L637.lr.ph:                                       ; preds = %L621
  %146 = icmp slt i64 %"n::Int64", 1
  %invariant.gep477 = getelementptr i8, ptr %8, i64 -16
  %147 = insertelement <8 x double> poison, double %"\CE\B2::Float64.fr", i64 0
  %res.i337 = shufflevector <8 x double> %147, <8 x double> poison, <8 x i32> zeroinitializer
  %148 = insertelement <8 x double> poison, double %"\CE\B1::Float64", i64 0
  %res.i331 = shufflevector <8 x double> %148, <8 x double> poison, <8 x i32> zeroinitializer
  br label %L637

L789.preheader:                                   ; preds = %L786, %L621
  %value_phi125.lcssa = phi i64 [ 1, %L621 ], [ %192, %L786 ]
  %149 = add i64 %value_phi125.lcssa, 7
  %.not401452 = icmp sgt i64 %149, %"m::Int64"
  br i1 %.not401452, label %L891, label %L794.lr.ph

L794.lr.ph:                                       ; preds = %L789.preheader
  %".n::Int64271" = call i64 @llvm.smax.i64(i64 %"n::Int64", i64 0)
  %150 = icmp slt i64 %"n::Int64", 1
  %invariant.gep481 = getelementptr i8, ptr %8, i64 -16
  %151 = insertelement <8 x double> poison, double %"\CE\B2::Float64.fr", i64 0
  %res.i350 = shufflevector <8 x double> %151, <8 x double> poison, <8 x i32> zeroinitializer
  %152 = insertelement <8 x double> poison, double %"\CE\B1::Float64", i64 0
  %res.i344 = shufflevector <8 x double> %152, <8 x double> poison, <8 x i32> zeroinitializer
  br label %L794

L637:                                             ; preds = %L786, %L637.lr.ph
  %value_phi125450 = phi i64 [ 1, %L637.lr.ph ], [ %192, %L786 ]
  br i1 %146, label %L727, label %L663.preheader

L663.preheader:                                   ; preds = %L637
  %153 = add i64 %value_phi125450, 1152921504606846975
  %154 = add nuw nsw i64 %value_phi125450, 7
  br label %L663

L663:                                             ; preds = %L663, %L663.preheader
  %value_phi134 = phi i64 [ %177, %L663 ], [ 1, %L663.preheader ]
  %value_phi136 = phi <8 x double> [ %168, %L663 ], [ zeroinitializer, %L663.preheader ]
  %value_phi137 = phi <8 x double> [ %176, %L663 ], [ zeroinitializer, %L663.preheader ]
  %value_phi138 = phi <8 x double> [ %166, %L663 ], [ zeroinitializer, %L663.preheader ]
  %value_phi139 = phi <8 x double> [ %174, %L663 ], [ zeroinitializer, %L663.preheader ]
  %155 = getelementptr [2 x double], ptr %7, i64 %value_phi134
  %156 = getelementptr [2 x double], ptr %155, i64 -1
  %pointerref141.sroa.0.0.copyload = load double, ptr %156, align 1
  %pointerref141.sroa.2.0..sroa_idx = getelementptr [2 x double], ptr %155, i64 -1, i64 1
  %pointerref141.sroa.2.0.copyload = load double, ptr %pointerref141.sroa.2.0..sroa_idx, align 1
  %157 = insertelement <8 x double> poison, double %pointerref141.sroa.0.0.copyload, i64 0
  %res.i323 = shufflevector <8 x double> %157, <8 x double> poison, <8 x i32> zeroinitializer
  %158 = insertelement <8 x double> poison, double %pointerref141.sroa.2.0.copyload, i64 0
  %res.i324 = shufflevector <8 x double> %158, <8 x double> poison, <8 x i32> zeroinitializer
  %159 = add nuw nsw i64 %value_phi134, 1152921504606846975
  %160 = mul i64 %159, %"A::Array.size.sroa.0.0.copyload"
  %161 = add i64 %153, %160
  %162 = shl i64 %161, 4
  %163 = getelementptr i8, ptr %2, i64 %162
  %res.i325 = load <16 x double>, ptr %163, align 8
  %res.i326 = shufflevector <16 x double> %res.i325, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i327 = shufflevector <16 x double> %res.i325, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %164 = fneg <8 x double> %res.i327
  %165 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i326, <8 x double> %res.i323, <8 x double> %value_phi138)
  %166 = call <8 x double> @llvm.fma.v8f64(<8 x double> %164, <8 x double> %res.i324, <8 x double> %165)
  %167 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i326, <8 x double> %res.i324, <8 x double> %value_phi136)
  %168 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i327, <8 x double> %res.i323, <8 x double> %167)
  %169 = add i64 %154, %160
  %170 = shl i64 %169, 4
  %171 = getelementptr i8, ptr %2, i64 %170
  %res.i328 = load <16 x double>, ptr %171, align 8
  %res.i329 = shufflevector <16 x double> %res.i328, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i330 = shufflevector <16 x double> %res.i328, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %172 = fneg <8 x double> %res.i330
  %173 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i329, <8 x double> %res.i323, <8 x double> %value_phi139)
  %174 = call <8 x double> @llvm.fma.v8f64(<8 x double> %172, <8 x double> %res.i324, <8 x double> %173)
  %175 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i329, <8 x double> %res.i324, <8 x double> %value_phi137)
  %176 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i330, <8 x double> %res.i323, <8 x double> %175)
  %.not399.not = icmp eq i64 %value_phi134, %"n::Int64"
  %177 = add nuw nsw i64 %value_phi134, 1
  br i1 %.not399.not, label %L727, label %L663

L727:                                             ; preds = %L663, %L637
  %.unbox163.us.1 = phi <8 x double> [ zeroinitializer, %L637 ], [ %176, %L663 ]
  %.unbox163.us = phi <8 x double> [ zeroinitializer, %L637 ], [ %168, %L663 ]
  %.unbox162.us = phi <8 x double> [ zeroinitializer, %L637 ], [ %166, %L663 ]
  %.unbox162.us.1 = phi <8 x double> [ zeroinitializer, %L637 ], [ %174, %L663 ]
  %178 = shl i64 %value_phi125450, 4
  %179 = getelementptr i8, ptr %invariant.gep477, i64 %178
  %gep478.us.1 = getelementptr i8, ptr %179, i64 128
  br i1 %6, label %pass159.us.1, label %pass159.1

pass159.us.1:                                     ; preds = %L727
  %res.i334.us = load <16 x double>, ptr %179, align 8
  %res.i335.us = shufflevector <16 x double> %res.i334.us, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i336.us = shufflevector <16 x double> %res.i334.us, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %180 = fmul <8 x double> %res.i337, %res.i335.us
  %181 = fmul <8 x double> %res.i337, %res.i336.us
  %182 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i331, <8 x double> %.unbox162.us, <8 x double> %180)
  %183 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i331, <8 x double> %.unbox163.us, <8 x double> %181)
  %res.i333.us = shufflevector <8 x double> %182, <8 x double> %183, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  store <16 x double> %res.i333.us, ptr %179, align 8
  %res.i334.us.1 = load <16 x double>, ptr %gep478.us.1, align 8
  %res.i335.us.1 = shufflevector <16 x double> %res.i334.us.1, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i336.us.1 = shufflevector <16 x double> %res.i334.us.1, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %184 = fmul <8 x double> %res.i337, %res.i335.us.1
  %185 = fmul <8 x double> %res.i337, %res.i336.us.1
  %186 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i331, <8 x double> %.unbox162.us.1, <8 x double> %184)
  %187 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i331, <8 x double> %.unbox163.us.1, <8 x double> %185)
  %res.i333.us.1 = shufflevector <8 x double> %186, <8 x double> %187, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  br label %L786

pass159.1:                                        ; preds = %L727
  %188 = fmul <8 x double> %res.i331, %.unbox162.us
  %189 = fmul <8 x double> %res.i331, %.unbox163.us
  %res.i333 = shufflevector <8 x double> %188, <8 x double> %189, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  store <16 x double> %res.i333, ptr %179, align 8
  %190 = fmul <8 x double> %res.i331, %.unbox162.us.1
  %191 = fmul <8 x double> %res.i331, %.unbox163.us.1
  %res.i333.1 = shufflevector <8 x double> %190, <8 x double> %191, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  br label %L786

L786:                                             ; preds = %pass159.1, %pass159.us.1
  %storemerge = phi <16 x double> [ %res.i333.1, %pass159.1 ], [ %res.i333.us.1, %pass159.us.1 ]
  store <16 x double> %storemerge, ptr %gep478.us.1, align 8
  %192 = add i64 %value_phi125450, 16
  %193 = add i64 %value_phi125450, 31
  %.not398 = icmp sgt i64 %193, %"m::Int64"
  br i1 %.not398, label %L789.preheader, label %L637

L794:                                             ; preds = %L871, %L794.lr.ph
  %value_phi167453 = phi i64 [ %value_phi125.lcssa, %L794.lr.ph ], [ %215, %L871 ]
  br i1 %150, label %L850, label %L812.preheader

L812.preheader:                                   ; preds = %L794
  %194 = add i64 %value_phi167453, 1152921504606846975
  br label %L812

L812:                                             ; preds = %L812, %L812.preheader
  %value_phi172 = phi i64 [ %209, %L812 ], [ 1, %L812.preheader ]
  %value_phi174 = phi <8 x double> [ %208, %L812 ], [ zeroinitializer, %L812.preheader ]
  %value_phi175 = phi <8 x double> [ %206, %L812 ], [ zeroinitializer, %L812.preheader ]
  %195 = getelementptr [2 x double], ptr %7, i64 %value_phi172
  %196 = getelementptr [2 x double], ptr %195, i64 -1
  %pointerref177.sroa.0.0.copyload = load double, ptr %196, align 1
  %pointerref177.sroa.2.0..sroa_idx = getelementptr [2 x double], ptr %195, i64 -1, i64 1
  %pointerref177.sroa.2.0.copyload = load double, ptr %pointerref177.sroa.2.0..sroa_idx, align 1
  %197 = insertelement <8 x double> poison, double %pointerref177.sroa.0.0.copyload, i64 0
  %res.i339 = shufflevector <8 x double> %197, <8 x double> poison, <8 x i32> zeroinitializer
  %198 = insertelement <8 x double> poison, double %pointerref177.sroa.2.0.copyload, i64 0
  %res.i340 = shufflevector <8 x double> %198, <8 x double> poison, <8 x i32> zeroinitializer
  %199 = add nuw i64 %value_phi172, 1152921504606846975
  %200 = mul i64 %199, %"A::Array.size.sroa.0.0.copyload"
  %201 = add i64 %194, %200
  %202 = shl i64 %201, 4
  %203 = getelementptr i8, ptr %2, i64 %202
  %res.i341 = load <16 x double>, ptr %203, align 8
  %res.i342 = shufflevector <16 x double> %res.i341, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i343 = shufflevector <16 x double> %res.i341, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %204 = fneg <8 x double> %res.i343
  %205 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i342, <8 x double> %res.i339, <8 x double> %value_phi175)
  %206 = call <8 x double> @llvm.fma.v8f64(<8 x double> %204, <8 x double> %res.i340, <8 x double> %205)
  %207 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i342, <8 x double> %res.i340, <8 x double> %value_phi174)
  %208 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i343, <8 x double> %res.i339, <8 x double> %207)
  %.not402.not = icmp eq i64 %value_phi172, %".n::Int64271"
  %209 = add nuw i64 %value_phi172, 1
  br i1 %.not402.not, label %L850, label %L812

L850:                                             ; preds = %L812, %L794
  %value_phi181 = phi <8 x double> [ zeroinitializer, %L794 ], [ %208, %L812 ]
  %value_phi182 = phi <8 x double> [ zeroinitializer, %L794 ], [ %206, %L812 ]
  %210 = shl i64 %value_phi167453, 4
  br i1 %6, label %L857, label %L871

L857:                                             ; preds = %L850
  %gep482 = getelementptr i8, ptr %invariant.gep481, i64 %210
  %res.i347 = load <16 x double>, ptr %gep482, align 8
  %res.i348 = shufflevector <16 x double> %res.i347, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i349 = shufflevector <16 x double> %res.i347, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %211 = fmul <8 x double> %res.i350, %res.i348
  %212 = fmul <8 x double> %res.i350, %res.i349
  br label %L871

L871:                                             ; preds = %L857, %L850
  %value_phi183 = phi <8 x double> [ %211, %L857 ], [ <double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00>, %L850 ]
  %value_phi184 = phi <8 x double> [ %212, %L857 ], [ <double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00>, %L850 ]
  %213 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i344, <8 x double> %value_phi182, <8 x double> %value_phi183)
  %214 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i344, <8 x double> %value_phi181, <8 x double> %value_phi184)
  %res.i346 = shufflevector <8 x double> %213, <8 x double> %214, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  %gep484 = getelementptr i8, ptr %invariant.gep481, i64 %210
  store <16 x double> %res.i346, ptr %gep484, align 8
  %215 = add i64 %value_phi167453, 8
  %216 = add i64 %value_phi167453, 15
  %.not401 = icmp sgt i64 %216, %"m::Int64"
  br i1 %.not401, label %L891, label %L794

L891:                                             ; preds = %L871, %L789.preheader
  %value_phi167.lcssa = phi i64 [ %value_phi125.lcssa, %L789.preheader ], [ %215, %L871 ]
  %217 = add i64 %value_phi167.lcssa, 3
  %.not403 = icmp sgt i64 %217, %"m::Int64"
  br i1 %.not403, label %L990, label %L895

L895:                                             ; preds = %L891
  %".n::Int64272" = call i64 @llvm.smax.i64(i64 %"n::Int64", i64 0)
  %218 = icmp slt i64 %"n::Int64", 1
  br i1 %218, label %L951, label %L913.preheader

L913.preheader:                                   ; preds = %L895
  %219 = add i64 %value_phi167.lcssa, 1152921504606846975
  br label %L913

L913:                                             ; preds = %L913, %L913.preheader
  %value_phi189 = phi i64 [ %234, %L913 ], [ 1, %L913.preheader ]
  %value_phi191 = phi <4 x double> [ %233, %L913 ], [ zeroinitializer, %L913.preheader ]
  %value_phi192 = phi <4 x double> [ %231, %L913 ], [ zeroinitializer, %L913.preheader ]
  %220 = getelementptr [2 x double], ptr %7, i64 %value_phi189
  %221 = getelementptr [2 x double], ptr %220, i64 -1
  %pointerref194.sroa.0.0.copyload = load double, ptr %221, align 1
  %pointerref194.sroa.2.0..sroa_idx = getelementptr [2 x double], ptr %220, i64 -1, i64 1
  %pointerref194.sroa.2.0.copyload = load double, ptr %pointerref194.sroa.2.0..sroa_idx, align 1
  %222 = insertelement <4 x double> poison, double %pointerref194.sroa.0.0.copyload, i64 0
  %res.i352 = shufflevector <4 x double> %222, <4 x double> poison, <4 x i32> zeroinitializer
  %223 = insertelement <4 x double> poison, double %pointerref194.sroa.2.0.copyload, i64 0
  %res.i353 = shufflevector <4 x double> %223, <4 x double> poison, <4 x i32> zeroinitializer
  %224 = add nuw i64 %value_phi189, 1152921504606846975
  %225 = mul i64 %224, %"A::Array.size.sroa.0.0.copyload"
  %226 = add i64 %219, %225
  %227 = shl i64 %226, 4
  %228 = getelementptr i8, ptr %2, i64 %227
  %res.i354 = load <8 x double>, ptr %228, align 8
  %res.i355 = shufflevector <8 x double> %res.i354, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i356 = shufflevector <8 x double> %res.i354, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %229 = fneg <4 x double> %res.i356
  %230 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i355, <4 x double> %res.i352, <4 x double> %value_phi192)
  %231 = call <4 x double> @llvm.fma.v4f64(<4 x double> %229, <4 x double> %res.i353, <4 x double> %230)
  %232 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i355, <4 x double> %res.i353, <4 x double> %value_phi191)
  %233 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i356, <4 x double> %res.i352, <4 x double> %232)
  %.not404.not = icmp eq i64 %value_phi189, %".n::Int64272"
  %234 = add nuw i64 %value_phi189, 1
  br i1 %.not404.not, label %L951, label %L913

L951:                                             ; preds = %L913, %L895
  %value_phi198 = phi <4 x double> [ zeroinitializer, %L895 ], [ %233, %L913 ]
  %value_phi199 = phi <4 x double> [ zeroinitializer, %L895 ], [ %231, %L913 ]
  %235 = shl i64 %value_phi167.lcssa, 4
  br i1 %6, label %L958, label %L972

L958:                                             ; preds = %L951
  %236 = getelementptr i8, ptr %8, i64 %235
  %237 = getelementptr i8, ptr %236, i64 -16
  %res.i380 = load <8 x double>, ptr %237, align 8
  %res.i381 = shufflevector <8 x double> %res.i380, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i382 = shufflevector <8 x double> %res.i380, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %238 = insertelement <4 x double> poison, double %"\CE\B2::Float64.fr", i64 0
  %res.i383 = shufflevector <4 x double> %238, <4 x double> poison, <4 x i32> zeroinitializer
  %239 = fmul <4 x double> %res.i383, %res.i381
  %240 = fmul <4 x double> %res.i383, %res.i382
  br label %L972

L972:                                             ; preds = %L958, %L951
  %value_phi200 = phi <4 x double> [ %239, %L958 ], [ <double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00>, %L951 ]
  %value_phi201 = phi <4 x double> [ %240, %L958 ], [ <double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00>, %L951 ]
  %241 = insertelement <4 x double> poison, double %"\CE\B1::Float64", i64 0
  %res.i357 = shufflevector <4 x double> %241, <4 x double> poison, <4 x i32> zeroinitializer
  %242 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i357, <4 x double> %value_phi199, <4 x double> %value_phi200)
  %243 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i357, <4 x double> %value_phi198, <4 x double> %value_phi201)
  %res.i359 = shufflevector <4 x double> %242, <4 x double> %243, <8 x i32> <i32 0, i32 4, i32 1, i32 5, i32 2, i32 6, i32 3, i32 7>
  %244 = getelementptr i8, ptr %8, i64 %235
  %245 = getelementptr i8, ptr %244, i64 -16
  store <8 x double> %res.i359, ptr %245, align 8
  %246 = add i64 %value_phi167.lcssa, 4
  br label %L990

L990:                                             ; preds = %L972, %L891
  %value_phi202 = phi i64 [ %246, %L972 ], [ %value_phi167.lcssa, %L891 ]
  %247 = add i64 %value_phi202, 1
  %.not405 = icmp sgt i64 %247, %"m::Int64"
  br i1 %.not405, label %L1090, label %L995

L995:                                             ; preds = %L990
  %".n::Int64273" = call i64 @llvm.smax.i64(i64 %"n::Int64", i64 0)
  %248 = icmp slt i64 %"n::Int64", 1
  br i1 %248, label %L1051, label %L1013.preheader

L1013.preheader:                                  ; preds = %L995
  %249 = add i64 %value_phi202, 1152921504606846975
  br label %L1013

L1013:                                            ; preds = %L1013, %L1013.preheader
  %value_phi207 = phi i64 [ %264, %L1013 ], [ 1, %L1013.preheader ]
  %value_phi209 = phi <2 x double> [ %263, %L1013 ], [ zeroinitializer, %L1013.preheader ]
  %value_phi210 = phi <2 x double> [ %261, %L1013 ], [ zeroinitializer, %L1013.preheader ]
  %250 = getelementptr [2 x double], ptr %7, i64 %value_phi207
  %251 = getelementptr [2 x double], ptr %250, i64 -1
  %pointerref212.sroa.0.0.copyload = load double, ptr %251, align 1
  %pointerref212.sroa.2.0..sroa_idx = getelementptr [2 x double], ptr %250, i64 -1, i64 1
  %pointerref212.sroa.2.0.copyload = load double, ptr %pointerref212.sroa.2.0..sroa_idx, align 1
  %252 = insertelement <2 x double> poison, double %pointerref212.sroa.0.0.copyload, i64 0
  %res.i360 = shufflevector <2 x double> %252, <2 x double> poison, <2 x i32> zeroinitializer
  %253 = insertelement <2 x double> poison, double %pointerref212.sroa.2.0.copyload, i64 0
  %res.i361 = shufflevector <2 x double> %253, <2 x double> poison, <2 x i32> zeroinitializer
  %254 = add nuw i64 %value_phi207, 1152921504606846975
  %255 = mul i64 %254, %"A::Array.size.sroa.0.0.copyload"
  %256 = add i64 %249, %255
  %257 = shl i64 %256, 4
  %258 = getelementptr i8, ptr %2, i64 %257
  %res.i362 = load <4 x double>, ptr %258, align 8
  %res.i363 = shufflevector <4 x double> %res.i362, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i364 = shufflevector <4 x double> %res.i362, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %259 = fneg <2 x double> %res.i364
  %260 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i363, <2 x double> %res.i360, <2 x double> %value_phi210)
  %261 = call <2 x double> @llvm.fma.v2f64(<2 x double> %259, <2 x double> %res.i361, <2 x double> %260)
  %262 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i363, <2 x double> %res.i361, <2 x double> %value_phi209)
  %263 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i364, <2 x double> %res.i360, <2 x double> %262)
  %.not406.not = icmp eq i64 %value_phi207, %".n::Int64273"
  %264 = add nuw i64 %value_phi207, 1
  br i1 %.not406.not, label %L1051, label %L1013

L1051:                                            ; preds = %L1013, %L995
  %value_phi216 = phi <2 x double> [ zeroinitializer, %L995 ], [ %263, %L1013 ]
  %value_phi217 = phi <2 x double> [ zeroinitializer, %L995 ], [ %261, %L1013 ]
  %265 = shl i64 %value_phi202, 4
  br i1 %6, label %L1058, label %L1072

L1058:                                            ; preds = %L1051
  %266 = getelementptr i8, ptr %8, i64 %265
  %267 = getelementptr i8, ptr %266, i64 -16
  %res.i375 = load <4 x double>, ptr %267, align 8
  %res.i376 = shufflevector <4 x double> %res.i375, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i377 = shufflevector <4 x double> %res.i375, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %268 = insertelement <2 x double> poison, double %"\CE\B2::Float64.fr", i64 0
  %res.i378 = shufflevector <2 x double> %268, <2 x double> poison, <2 x i32> zeroinitializer
  %269 = fmul <2 x double> %res.i378, %res.i376
  %270 = fmul <2 x double> %res.i378, %res.i377
  br label %L1072

L1072:                                            ; preds = %L1058, %L1051
  %value_phi218 = phi <2 x double> [ %269, %L1058 ], [ <double -0.000000e+00, double -0.000000e+00>, %L1051 ]
  %value_phi219 = phi <2 x double> [ %270, %L1058 ], [ <double -0.000000e+00, double -0.000000e+00>, %L1051 ]
  %271 = insertelement <2 x double> poison, double %"\CE\B1::Float64", i64 0
  %res.i365 = shufflevector <2 x double> %271, <2 x double> poison, <2 x i32> zeroinitializer
  %272 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i365, <2 x double> %value_phi217, <2 x double> %value_phi218)
  %273 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i365, <2 x double> %value_phi216, <2 x double> %value_phi219)
  %res.i367 = shufflevector <2 x double> %272, <2 x double> %273, <4 x i32> <i32 0, i32 2, i32 1, i32 3>
  %274 = getelementptr i8, ptr %8, i64 %265
  %275 = getelementptr i8, ptr %274, i64 -16
  store <4 x double> %res.i367, ptr %275, align 8
  %276 = add i64 %value_phi202, 2
  br label %L1090

L1090:                                            ; preds = %L1072, %L990
  %value_phi220 = phi i64 [ %276, %L1072 ], [ %value_phi202, %L990 ]
  %.not407 = icmp sgt i64 %value_phi220, %"m::Int64"
  br i1 %.not407, label %L1196, label %L1095

L1095:                                            ; preds = %L1090
  %".n::Int64274" = call i64 @llvm.smax.i64(i64 %"n::Int64", i64 0)
  %277 = icmp slt i64 %"n::Int64", 1
  br i1 %277, label %L1151, label %L1113.preheader

L1113.preheader:                                  ; preds = %L1095
  %278 = add i64 %value_phi220, 1152921504606846975
  br label %L1113

L1113:                                            ; preds = %L1113, %L1113.preheader
  %value_phi225 = phi i64 [ %293, %L1113 ], [ 1, %L1113.preheader ]
  %value_phi227 = phi <1 x double> [ %292, %L1113 ], [ zeroinitializer, %L1113.preheader ]
  %value_phi228 = phi <1 x double> [ %290, %L1113 ], [ zeroinitializer, %L1113.preheader ]
  %279 = getelementptr [2 x double], ptr %7, i64 %value_phi225
  %280 = getelementptr [2 x double], ptr %279, i64 -1
  %pointerref230.sroa.0.0.copyload = load double, ptr %280, align 1
  %pointerref230.sroa.2.0..sroa_idx = getelementptr [2 x double], ptr %279, i64 -1, i64 1
  %pointerref230.sroa.2.0.copyload = load double, ptr %pointerref230.sroa.2.0..sroa_idx, align 1
  %281 = insertelement <1 x double> poison, double %pointerref230.sroa.0.0.copyload, i64 0
  %282 = insertelement <1 x double> poison, double %pointerref230.sroa.2.0.copyload, i64 0
  %283 = add nuw i64 %value_phi225, 1152921504606846975
  %284 = mul i64 %283, %"A::Array.size.sroa.0.0.copyload"
  %285 = add i64 %278, %284
  %286 = shl i64 %285, 4
  %287 = getelementptr i8, ptr %2, i64 %286
  %res.i368 = load <2 x double>, ptr %287, align 8
  %res.i369 = shufflevector <2 x double> %res.i368, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i370 = shufflevector <2 x double> %res.i368, <2 x double> poison, <1 x i32> <i32 1>
  %288 = fneg <1 x double> %res.i370
  %289 = call <1 x double> @llvm.fma.v1f64(<1 x double> %res.i369, <1 x double> %281, <1 x double> %value_phi228)
  %290 = call <1 x double> @llvm.fma.v1f64(<1 x double> %288, <1 x double> %282, <1 x double> %289)
  %291 = call <1 x double> @llvm.fma.v1f64(<1 x double> %res.i369, <1 x double> %282, <1 x double> %value_phi227)
  %292 = call <1 x double> @llvm.fma.v1f64(<1 x double> %res.i370, <1 x double> %281, <1 x double> %291)
  %.not408.not = icmp eq i64 %value_phi225, %".n::Int64274"
  %293 = add nuw i64 %value_phi225, 1
  br i1 %.not408.not, label %L1151, label %L1113

L1151:                                            ; preds = %L1113, %L1095
  %value_phi234 = phi <1 x double> [ zeroinitializer, %L1095 ], [ %292, %L1113 ]
  %value_phi235 = phi <1 x double> [ zeroinitializer, %L1095 ], [ %290, %L1113 ]
  %294 = shl i64 %value_phi220, 4
  br i1 %6, label %L1158, label %L1172

L1158:                                            ; preds = %L1151
  %295 = getelementptr i8, ptr %8, i64 %294
  %296 = getelementptr i8, ptr %295, i64 -16
  %res.i372 = load <2 x double>, ptr %296, align 8
  %res.i373 = shufflevector <2 x double> %res.i372, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i374 = shufflevector <2 x double> %res.i372, <2 x double> poison, <1 x i32> <i32 1>
  %297 = insertelement <1 x double> poison, double %"\CE\B2::Float64.fr", i64 0
  %298 = fmul <1 x double> %297, %res.i373
  %299 = fmul <1 x double> %297, %res.i374
  br label %L1172

L1172:                                            ; preds = %L1158, %L1151
  %value_phi236 = phi <1 x double> [ %298, %L1158 ], [ <double -0.000000e+00>, %L1151 ]
  %value_phi237 = phi <1 x double> [ %299, %L1158 ], [ <double -0.000000e+00>, %L1151 ]
  %300 = insertelement <1 x double> poison, double %"\CE\B1::Float64", i64 0
  %301 = call <1 x double> @llvm.fma.v1f64(<1 x double> %300, <1 x double> %value_phi235, <1 x double> %value_phi236)
  %302 = call <1 x double> @llvm.fma.v1f64(<1 x double> %300, <1 x double> %value_phi234, <1 x double> %value_phi237)
  %res.i371 = shufflevector <1 x double> %301, <1 x double> %302, <2 x i32> <i32 0, i32 1>
  %303 = getelementptr i8, ptr %8, i64 %294
  %304 = getelementptr i8, ptr %303, i64 -16
  store <2 x double> %res.i371, ptr %304, align 8
  br label %L1196

L1196:                                            ; preds = %L1172, %L1090, %L607, %L573
  ret void

pass27.1:                                         ; preds = %pass27.1, %L136
  %value_phi19429 = phi i64 [ %326, %pass27.1 ], [ 1, %L136 ]
  %305 = shl i64 %value_phi19429, 4
  %gep460 = getelementptr i8, ptr %invariant.gep459, i64 %305
  %306 = add i64 %value_phi19429, 1152921504606846975
  %307 = add i64 %value_phi9434, 1152921504606846975
  %308 = mul i64 %307, %"A::Array.size.sroa.0.0.copyload"
  %309 = add i64 %306, %308
  %310 = shl i64 %309, 4
  %311 = getelementptr i8, ptr %2, i64 %310
  %res.i286 = load <16 x double>, ptr %311, align 8
  %res.i288 = shufflevector <16 x double> %res.i286, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %res.i287 = shufflevector <16 x double> %res.i286, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i283 = load <16 x double>, ptr %gep460, align 8
  %res.i285 = shufflevector <16 x double> %res.i283, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %res.i284 = shufflevector <16 x double> %res.i283, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %312 = fneg <8 x double> %res.i288
  %313 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i287, <8 x double> %res.i, <8 x double> %res.i284)
  %314 = call <8 x double> @llvm.fma.v8f64(<8 x double> %312, <8 x double> %res.i281, <8 x double> %313)
  %315 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i287, <8 x double> %res.i281, <8 x double> %res.i285)
  %316 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i288, <8 x double> %res.i, <8 x double> %315)
  %317 = mul i64 %value_phi9434, %"A::Array.size.sroa.0.0.copyload"
  %318 = add i64 %306, %317
  %319 = shl i64 %318, 4
  %320 = getelementptr i8, ptr %2, i64 %319
  %res.i286.1 = load <16 x double>, ptr %320, align 8
  %res.i288.1 = shufflevector <16 x double> %res.i286.1, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %res.i287.1 = shufflevector <16 x double> %res.i286.1, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %321 = fneg <8 x double> %res.i288.1
  %322 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i287.1, <8 x double> %res.i280, <8 x double> %314)
  %323 = call <8 x double> @llvm.fma.v8f64(<8 x double> %321, <8 x double> %res.i282, <8 x double> %322)
  %324 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i287.1, <8 x double> %res.i282, <8 x double> %316)
  %325 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i288.1, <8 x double> %res.i280, <8 x double> %324)
  %res.i289 = shufflevector <8 x double> %323, <8 x double> %325, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  store <16 x double> %res.i289, ptr %gep460, align 8
  %326 = add i64 %value_phi19429, 8
  %327 = add i64 %value_phi19429, 15
  %.not388 = icmp sgt i64 %327, %"m::Int64"
  br i1 %.not388, label %L232.preheader, label %pass27.1
}
