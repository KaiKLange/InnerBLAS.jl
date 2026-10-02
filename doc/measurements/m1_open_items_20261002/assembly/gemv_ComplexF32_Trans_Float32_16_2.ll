; Function Signature: gemv_kernel!(InnerBLAS.Vectorized{16, 2}, InnerBLAS.UnitStride, InnerBLAS.Trans, Float32, Array{Base.Complex{Float32}, 2}, Array{Base.Complex{Float32}, 1}, Float32, Array{Base.Complex{Float32}, 1}, Int64, Int64, Nothing)
; Function Attrs: noinline
define void @"julia_gemv_kernel!_10001"(float %"\CE\B1::Float32", ptr noundef nonnull align 8 dereferenceable(32) %"A::Array", ptr noundef nonnull align 8 dereferenceable(24) %"x::Array", float %"\CE\B2::Float32", ptr noundef nonnull align 8 dereferenceable(24) %"y::Array", i64 signext %"m::Int64", i64 signext %"n::Int64") #0 {
top:
  %0 = icmp sgt i64 %"m::Int64", 4611686018427387903
  br i1 %0, label %L4, label %L6

L4:                                               ; preds = %top
  call void @j_throw_vectorized_length_10105(ptr nonnull @"jl_sym#gemv!#10106.jit", i64 signext %"m::Int64") #10
  unreachable

L6:                                               ; preds = %top
  %1 = icmp sgt i64 %"n::Int64", 4611686018427387903
  br i1 %1, label %L9, label %L11

L9:                                               ; preds = %L6
  call void @j_throw_vectorized_length_10105(ptr nonnull @"jl_sym#gemv!#10106.jit", i64 signext %"n::Int64") #10
  unreachable

L11:                                              ; preds = %L6
  %2 = load ptr, ptr %"A::Array", align 8
  %"A::Array.size_ptr" = getelementptr inbounds i8, ptr %"A::Array", i64 16
  %"A::Array.size.sroa.0.0.copyload" = load i64, ptr %"A::Array.size_ptr", align 8
  %3 = load ptr, ptr %"x::Array", align 8
  %4 = load ptr, ptr %"y::Array", align 8
  %.not582 = icmp slt i64 %"m::Int64", 2
  br i1 %.not582, label %L1465.preheader, label %L32.lr.ph

L32.lr.ph:                                        ; preds = %L11
  %.not560566 = icmp slt i64 %"n::Int64", 16
  %invariant.gep = getelementptr i8, ptr %3, i64 -8
  %5 = fcmp une float %"\CE\B2::Float32", 0.000000e+00
  br label %L32

L1465.preheader:                                  ; preds = %L1463, %L11
  %value_phi.lcssa = phi i64 [ 1, %L11 ], [ %.pre-phi, %L1463 ]
  %.not563598 = icmp sgt i64 %value_phi.lcssa, %"m::Int64"
  br i1 %.not563598, label %L2315, label %L1468.lr.ph

L1468.lr.ph:                                      ; preds = %L1465.preheader
  %.not564585 = icmp slt i64 %"n::Int64", 16
  %invariant.gep600 = getelementptr i8, ptr %3, i64 -8
  %6 = fcmp une float %"\CE\B2::Float32", 0.000000e+00
  %7 = insertelement <2 x float> poison, float %"\CE\B1::Float32", i64 0
  %8 = shufflevector <2 x float> %7, <2 x float> poison, <2 x i32> zeroinitializer
  %9 = insertelement <2 x float> poison, float %"\CE\B2::Float32", i64 0
  %10 = shufflevector <2 x float> %9, <2 x float> poison, <2 x i32> zeroinitializer
  br label %L1468

L32:                                              ; preds = %L1463, %L32.lr.ph
  %value_phi583 = phi i64 [ 1, %L32.lr.ph ], [ %.pre-phi, %L1463 ]
  br i1 %.not560566, label %L103, label %L53.lr.ph

L53.lr.ph:                                        ; preds = %L32
  %11 = add i64 %value_phi583, 2305843009213693951
  %12 = mul i64 %11, %"A::Array.size.sroa.0.0.copyload"
  %13 = add i64 %12, 2305843009213693951
  %14 = mul i64 %value_phi583, %"A::Array.size.sroa.0.0.copyload"
  %15 = add i64 %14, 2305843009213693951
  br label %L53

L53:                                              ; preds = %L53, %L53.lr.ph
  %value_phi10571 = phi <16 x float> [ zeroinitializer, %L53.lr.ph ], [ %30, %L53 ]
  %value_phi8570 = phi <16 x float> [ zeroinitializer, %L53.lr.ph ], [ %22, %L53 ]
  %value_phi4569 = phi <16 x float> [ zeroinitializer, %L53.lr.ph ], [ %32, %L53 ]
  %value_phi2568 = phi <16 x float> [ zeroinitializer, %L53.lr.ph ], [ %24, %L53 ]
  %value_phi1567 = phi i64 [ 1, %L53.lr.ph ], [ %33, %L53 ]
  %16 = shl i64 %value_phi1567, 3
  %gep = getelementptr i8, ptr %invariant.gep, i64 %16
  %res.i = load <32 x float>, ptr %gep, align 4
  %res.i498 = shufflevector <32 x float> %res.i, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i499 = shufflevector <32 x float> %res.i, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %17 = add i64 %13, %value_phi1567
  %18 = shl i64 %17, 3
  %19 = getelementptr i8, ptr %2, i64 %18
  %res.i500 = load <32 x float>, ptr %19, align 4
  %res.i501 = shufflevector <32 x float> %res.i500, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i502 = shufflevector <32 x float> %res.i500, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %20 = fneg <16 x float> %res.i502
  %21 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i501, <16 x float> %res.i498, <16 x float> %value_phi8570)
  %22 = call <16 x float> @llvm.fma.v16f32(<16 x float> %20, <16 x float> %res.i499, <16 x float> %21)
  %23 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i501, <16 x float> %res.i499, <16 x float> %value_phi2568)
  %24 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i502, <16 x float> %res.i498, <16 x float> %23)
  %25 = add i64 %15, %value_phi1567
  %26 = shl i64 %25, 3
  %27 = getelementptr i8, ptr %2, i64 %26
  %res.i503 = load <32 x float>, ptr %27, align 4
  %res.i504 = shufflevector <32 x float> %res.i503, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i505 = shufflevector <32 x float> %res.i503, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %28 = fneg <16 x float> %res.i505
  %29 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i504, <16 x float> %res.i498, <16 x float> %value_phi10571)
  %30 = call <16 x float> @llvm.fma.v16f32(<16 x float> %28, <16 x float> %res.i499, <16 x float> %29)
  %31 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i504, <16 x float> %res.i499, <16 x float> %value_phi4569)
  %32 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i505, <16 x float> %res.i498, <16 x float> %31)
  %33 = add i64 %value_phi1567, 16
  %34 = add i64 %value_phi1567, 31
  %.not560 = icmp sgt i64 %34, %"n::Int64"
  br i1 %.not560, label %L103, label %L53

L103:                                             ; preds = %L53, %L32
  %value_phi1.lcssa = phi i64 [ 1, %L32 ], [ %33, %L53 ]
  %value_phi2.lcssa = phi <16 x float> [ zeroinitializer, %L32 ], [ %24, %L53 ]
  %value_phi4.lcssa = phi <16 x float> [ zeroinitializer, %L32 ], [ %32, %L53 ]
  %value_phi8.lcssa = phi <16 x float> [ zeroinitializer, %L32 ], [ %22, %L53 ]
  %value_phi10.lcssa = phi <16 x float> [ zeroinitializer, %L32 ], [ %30, %L53 ]
  %res.i506 = shufflevector <16 x float> %value_phi8.lcssa, <16 x float> poison, <8 x i32> <i32 0, i32 1, i32 2, i32 3, i32 4, i32 5, i32 6, i32 7>
  %res.i507 = shufflevector <16 x float> %value_phi8.lcssa, <16 x float> poison, <8 x i32> <i32 8, i32 9, i32 10, i32 11, i32 12, i32 13, i32 14, i32 15>
  %35 = fadd <8 x float> %res.i506, %res.i507
  %res.i508 = shufflevector <8 x float> %35, <8 x float> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i509 = shufflevector <8 x float> %35, <8 x float> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %36 = fadd <4 x float> %res.i508, %res.i509
  %res.i510 = shufflevector <4 x float> %36, <4 x float> poison, <2 x i32> <i32 0, i32 1>
  %res.i511 = shufflevector <4 x float> %36, <4 x float> poison, <2 x i32> <i32 2, i32 3>
  %37 = fadd <2 x float> %res.i510, %res.i511
  %res.i512 = shufflevector <2 x float> %37, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i513 = shufflevector <2 x float> %37, <2 x float> poison, <1 x i32> <i32 1>
  %38 = fadd <1 x float> %res.i512, %res.i513
  %39 = extractelement <1 x float> %38, i64 0
  %res.i514 = shufflevector <16 x float> %value_phi2.lcssa, <16 x float> poison, <8 x i32> <i32 0, i32 1, i32 2, i32 3, i32 4, i32 5, i32 6, i32 7>
  %res.i515 = shufflevector <16 x float> %value_phi2.lcssa, <16 x float> poison, <8 x i32> <i32 8, i32 9, i32 10, i32 11, i32 12, i32 13, i32 14, i32 15>
  %40 = fadd <8 x float> %res.i514, %res.i515
  %res.i516 = shufflevector <8 x float> %40, <8 x float> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i517 = shufflevector <8 x float> %40, <8 x float> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %41 = fadd <4 x float> %res.i516, %res.i517
  %res.i518 = shufflevector <4 x float> %41, <4 x float> poison, <2 x i32> <i32 0, i32 1>
  %res.i519 = shufflevector <4 x float> %41, <4 x float> poison, <2 x i32> <i32 2, i32 3>
  %42 = fadd <2 x float> %res.i518, %res.i519
  %res.i520 = shufflevector <2 x float> %42, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i521 = shufflevector <2 x float> %42, <2 x float> poison, <1 x i32> <i32 1>
  %43 = fadd <1 x float> %res.i520, %res.i521
  %44 = extractelement <1 x float> %43, i64 0
  %res.i522 = shufflevector <16 x float> %value_phi10.lcssa, <16 x float> poison, <8 x i32> <i32 0, i32 1, i32 2, i32 3, i32 4, i32 5, i32 6, i32 7>
  %res.i523 = shufflevector <16 x float> %value_phi10.lcssa, <16 x float> poison, <8 x i32> <i32 8, i32 9, i32 10, i32 11, i32 12, i32 13, i32 14, i32 15>
  %45 = fadd <8 x float> %res.i522, %res.i523
  %res.i524 = shufflevector <8 x float> %45, <8 x float> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i525 = shufflevector <8 x float> %45, <8 x float> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %46 = fadd <4 x float> %res.i524, %res.i525
  %res.i526 = shufflevector <4 x float> %46, <4 x float> poison, <2 x i32> <i32 0, i32 1>
  %res.i527 = shufflevector <4 x float> %46, <4 x float> poison, <2 x i32> <i32 2, i32 3>
  %47 = fadd <2 x float> %res.i526, %res.i527
  %res.i528 = shufflevector <2 x float> %47, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i529 = shufflevector <2 x float> %47, <2 x float> poison, <1 x i32> <i32 1>
  %48 = fadd <1 x float> %res.i528, %res.i529
  %49 = extractelement <1 x float> %48, i64 0
  %res.i530 = shufflevector <16 x float> %value_phi4.lcssa, <16 x float> poison, <8 x i32> <i32 0, i32 1, i32 2, i32 3, i32 4, i32 5, i32 6, i32 7>
  %res.i531 = shufflevector <16 x float> %value_phi4.lcssa, <16 x float> poison, <8 x i32> <i32 8, i32 9, i32 10, i32 11, i32 12, i32 13, i32 14, i32 15>
  %50 = fadd <8 x float> %res.i530, %res.i531
  %res.i532 = shufflevector <8 x float> %50, <8 x float> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i533 = shufflevector <8 x float> %50, <8 x float> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %51 = fadd <4 x float> %res.i532, %res.i533
  %res.i534 = shufflevector <4 x float> %51, <4 x float> poison, <2 x i32> <i32 0, i32 1>
  %res.i535 = shufflevector <4 x float> %51, <4 x float> poison, <2 x i32> <i32 2, i32 3>
  %52 = fadd <2 x float> %res.i534, %res.i535
  %res.i536 = shufflevector <2 x float> %52, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i537 = shufflevector <2 x float> %52, <2 x float> poison, <1 x i32> <i32 1>
  %53 = fadd <1 x float> %res.i536, %res.i537
  %54 = extractelement <1 x float> %53, i64 0
  %.not561576 = icmp sgt i64 %value_phi1.lcssa, %"n::Int64"
  br i1 %.not561576, label %L1188.preheader, label %guard_exit497.lr.ph

guard_exit497.lr.ph:                              ; preds = %L103
  %55 = add i64 %value_phi583, 2305843009213693951
  %56 = mul i64 %55, %"A::Array.size.sroa.0.0.copyload"
  %57 = add i64 %56, 2305843009213693951
  %58 = mul i64 %value_phi583, %"A::Array.size.sroa.0.0.copyload"
  %59 = add i64 %58, 2305843009213693951
  br label %guard_exit497

L1188.preheader:                                  ; preds = %guard_exit497, %L103
  %.sroa.0613.0 = phi float [ 0.000000e+00, %L103 ], [ %150, %guard_exit497 ]
  %.sroa.4.0 = phi float [ 0.000000e+00, %L103 ], [ %152, %guard_exit497 ]
  %.sroa.8614.0 = phi float [ 0.000000e+00, %L103 ], [ %158, %guard_exit497 ]
  %.sroa.12.0 = phi float [ 0.000000e+00, %L103 ], [ %160, %guard_exit497 ]
  br i1 %5, label %L1188.preheader.split.us, label %L1188.preheader.split

L1188.preheader.split.us:                         ; preds = %L1188.preheader
  %60 = getelementptr [2 x float], ptr %4, i64 %value_phi583
  %61 = fadd float %39, %.sroa.0613.0
  %62 = fadd float %44, %.sroa.4.0
  %63 = getelementptr [2 x float], ptr %60, i64 -1
  %pointerref308.sroa.0.0.copyload.us = load float, ptr %63, align 1
  %pointerref308.sroa.2.0..sroa_idx.us = getelementptr [2 x float], ptr %60, i64 -1, i64 1
  %pointerref308.sroa.2.0.copyload.us = load float, ptr %pointerref308.sroa.2.0..sroa_idx.us, align 1
  %64 = fmul float %pointerref308.sroa.0.0.copyload.us, %"\CE\B2::Float32"
  %65 = fmul float %pointerref308.sroa.2.0.copyload.us, %"\CE\B2::Float32"
  %66 = call float @llvm.fma.f32(float %"\CE\B1::Float32", float %61, float %64)
  %67 = call float @llvm.fma.f32(float %"\CE\B1::Float32", float %62, float %65)
  %68 = shl i64 %value_phi583, 3
  %69 = getelementptr i8, ptr %4, i64 %68
  %pointerset_ptr.us = getelementptr i8, ptr %69, i64 -8
  store float %66, ptr %pointerset_ptr.us, align 1
  %"new::Complex255.sroa.2.0.pointerset_ptr.sroa_idx.us" = getelementptr i8, ptr %69, i64 -4
  store float %67, ptr %"new::Complex255.sroa.2.0.pointerset_ptr.sroa_idx.us", align 1
  %70 = fadd float %49, %.sroa.8614.0
  %71 = fadd float %54, %.sroa.12.0
  %pointerref308.sroa.0.0.copyload.us.1 = load float, ptr %60, align 1
  %pointerref308.sroa.2.0..sroa_idx.us.1 = getelementptr [2 x float], ptr %4, i64 %value_phi583, i64 1
  %pointerref308.sroa.2.0.copyload.us.1 = load float, ptr %pointerref308.sroa.2.0..sroa_idx.us.1, align 1
  %72 = fmul float %pointerref308.sroa.0.0.copyload.us.1, %"\CE\B2::Float32"
  %73 = fmul float %pointerref308.sroa.2.0.copyload.us.1, %"\CE\B2::Float32"
  %74 = call float @llvm.fma.f32(float %"\CE\B1::Float32", float %70, float %72)
  %75 = call float @llvm.fma.f32(float %"\CE\B1::Float32", float %71, float %73)
  %76 = add i64 %value_phi583, 2
  %pointerset_idx.us.1 = shl i64 %76, 3
  %77 = getelementptr i8, ptr %4, i64 %pointerset_idx.us.1
  %pointerset_ptr.us.1 = getelementptr i8, ptr %77, i64 -16
  store float %74, ptr %pointerset_ptr.us.1, align 1
  %"new::Complex255.sroa.2.0.pointerset_ptr.sroa_idx.us.1" = getelementptr i8, ptr %77, i64 -12
  store float %75, ptr %"new::Complex255.sroa.2.0.pointerset_ptr.sroa_idx.us.1", align 1
  br label %L1463

L1188.preheader.split:                            ; preds = %L1188.preheader
  %78 = fadd float %39, %.sroa.0613.0
  %79 = fadd float %44, %.sroa.4.0
  %80 = fmul float %78, %"\CE\B1::Float32"
  %81 = fmul float %79, %"\CE\B1::Float32"
  %82 = shl i64 %value_phi583, 3
  %83 = getelementptr i8, ptr %4, i64 %82
  %pointerset_ptr = getelementptr i8, ptr %83, i64 -8
  store float %80, ptr %pointerset_ptr, align 1
  %"new::Complex255.sroa.2.0.pointerset_ptr.sroa_idx" = getelementptr i8, ptr %83, i64 -4
  store float %81, ptr %"new::Complex255.sroa.2.0.pointerset_ptr.sroa_idx", align 1
  %84 = fadd float %49, %.sroa.8614.0
  %85 = fadd float %54, %.sroa.12.0
  %86 = fmul float %84, %"\CE\B1::Float32"
  %87 = fmul float %85, %"\CE\B1::Float32"
  %88 = add i64 %value_phi583, 2
  %pointerset_idx.1 = shl i64 %88, 3
  %89 = getelementptr i8, ptr %4, i64 %pointerset_idx.1
  %pointerset_ptr.1 = getelementptr i8, ptr %89, i64 -16
  store float %86, ptr %pointerset_ptr.1, align 1
  %"new::Complex255.sroa.2.0.pointerset_ptr.sroa_idx.1" = getelementptr i8, ptr %89, i64 -12
  store float %87, ptr %"new::Complex255.sroa.2.0.pointerset_ptr.sroa_idx.1", align 1
  br label %L1463

L1463:                                            ; preds = %L1188.preheader.split, %L1188.preheader.split.us
  %.pre-phi = phi i64 [ %76, %L1188.preheader.split.us ], [ %88, %L1188.preheader.split ]
  %90 = add i64 %.pre-phi, 1
  %.not = icmp sgt i64 %90, %"m::Int64"
  br i1 %.not, label %L1465.preheader, label %L32

L1468:                                            ; preds = %L2306, %L1468.lr.ph
  %value_phi309599 = phi i64 [ %value_phi.lcssa, %L1468.lr.ph ], [ %142, %L2306 ]
  br i1 %.not564585, label %L1512, label %L1481.lr.ph

L1481.lr.ph:                                      ; preds = %L1468
  %91 = add i64 %value_phi309599, 2305843009213693951
  %92 = mul i64 %91, %"A::Array.size.sroa.0.0.copyload"
  %93 = add i64 %92, 2305843009213693951
  br label %L1481

L1481:                                            ; preds = %L1481, %L1481.lr.ph
  %value_phi314588 = phi <16 x float> [ zeroinitializer, %L1481.lr.ph ], [ %100, %L1481 ]
  %value_phi311587 = phi <16 x float> [ zeroinitializer, %L1481.lr.ph ], [ %102, %L1481 ]
  %value_phi310586 = phi i64 [ 1, %L1481.lr.ph ], [ %103, %L1481 ]
  %94 = shl i64 %value_phi310586, 3
  %gep601 = getelementptr i8, ptr %invariant.gep600, i64 %94
  %res.i538 = load <32 x float>, ptr %gep601, align 4
  %res.i539 = shufflevector <32 x float> %res.i538, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i540 = shufflevector <32 x float> %res.i538, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %95 = add i64 %93, %value_phi310586
  %96 = shl i64 %95, 3
  %97 = getelementptr i8, ptr %2, i64 %96
  %res.i541 = load <32 x float>, ptr %97, align 4
  %res.i542 = shufflevector <32 x float> %res.i541, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i543 = shufflevector <32 x float> %res.i541, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %98 = fneg <16 x float> %res.i543
  %99 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i542, <16 x float> %res.i539, <16 x float> %value_phi314588)
  %100 = call <16 x float> @llvm.fma.v16f32(<16 x float> %98, <16 x float> %res.i540, <16 x float> %99)
  %101 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i542, <16 x float> %res.i540, <16 x float> %value_phi311587)
  %102 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i543, <16 x float> %res.i539, <16 x float> %101)
  %103 = add i64 %value_phi310586, 16
  %104 = add i64 %value_phi310586, 31
  %.not564 = icmp sgt i64 %104, %"n::Int64"
  br i1 %.not564, label %L1512, label %L1481

L1512:                                            ; preds = %L1481, %L1468
  %value_phi310.lcssa = phi i64 [ 1, %L1468 ], [ %103, %L1481 ]
  %value_phi311.lcssa = phi <16 x float> [ zeroinitializer, %L1468 ], [ %102, %L1481 ]
  %value_phi314.lcssa = phi <16 x float> [ zeroinitializer, %L1468 ], [ %100, %L1481 ]
  %res.i544 = shufflevector <16 x float> %value_phi314.lcssa, <16 x float> poison, <8 x i32> <i32 0, i32 1, i32 2, i32 3, i32 4, i32 5, i32 6, i32 7>
  %res.i545 = shufflevector <16 x float> %value_phi314.lcssa, <16 x float> poison, <8 x i32> <i32 8, i32 9, i32 10, i32 11, i32 12, i32 13, i32 14, i32 15>
  %105 = fadd <8 x float> %res.i544, %res.i545
  %res.i546 = shufflevector <8 x float> %105, <8 x float> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i547 = shufflevector <8 x float> %105, <8 x float> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %106 = fadd <4 x float> %res.i546, %res.i547
  %res.i548 = shufflevector <4 x float> %106, <4 x float> poison, <2 x i32> <i32 0, i32 1>
  %res.i549 = shufflevector <4 x float> %106, <4 x float> poison, <2 x i32> <i32 2, i32 3>
  %107 = fadd <2 x float> %res.i548, %res.i549
  %res.i550 = shufflevector <2 x float> %107, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i551 = shufflevector <2 x float> %107, <2 x float> poison, <1 x i32> <i32 1>
  %108 = fadd <1 x float> %res.i550, %res.i551
  %res.i552 = shufflevector <16 x float> %value_phi311.lcssa, <16 x float> poison, <8 x i32> <i32 0, i32 1, i32 2, i32 3, i32 4, i32 5, i32 6, i32 7>
  %res.i553 = shufflevector <16 x float> %value_phi311.lcssa, <16 x float> poison, <8 x i32> <i32 8, i32 9, i32 10, i32 11, i32 12, i32 13, i32 14, i32 15>
  %109 = fadd <8 x float> %res.i552, %res.i553
  %res.i554 = shufflevector <8 x float> %109, <8 x float> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i555 = shufflevector <8 x float> %109, <8 x float> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %110 = fadd <4 x float> %res.i554, %res.i555
  %res.i556 = shufflevector <4 x float> %110, <4 x float> poison, <2 x i32> <i32 0, i32 1>
  %res.i557 = shufflevector <4 x float> %110, <4 x float> poison, <2 x i32> <i32 2, i32 3>
  %111 = fadd <2 x float> %res.i556, %res.i557
  %res.i558 = shufflevector <2 x float> %111, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i559 = shufflevector <2 x float> %111, <2 x float> poison, <1 x i32> <i32 1>
  %112 = fadd <1 x float> %res.i558, %res.i559
  %.not565592 = icmp sgt i64 %value_phi310.lcssa, %"n::Int64"
  br i1 %.not565592, label %L2058, label %L2056.lr.ph

L2056.lr.ph:                                      ; preds = %L1512
  %113 = add i64 %value_phi309599, 2305843009213693951
  %114 = mul i64 %113, %"A::Array.size.sroa.0.0.copyload"
  %115 = add i64 %114, 2305843009213693951
  br label %L2056

L2056:                                            ; preds = %L2056, %L2056.lr.ph
  %value_phi321595 = phi i64 [ %value_phi310.lcssa, %L2056.lr.ph ], [ %131, %L2056 ]
  %116 = phi <2 x float> [ zeroinitializer, %L2056.lr.ph ], [ %130, %L2056 ]
  %117 = getelementptr [2 x float], ptr %3, i64 %value_phi321595
  %118 = getelementptr [2 x float], ptr %117, i64 -1
  %119 = add i64 %115, %value_phi321595
  %120 = shl i64 %119, 3
  %121 = getelementptr i8, ptr %2, i64 %120
  %pointerref324.sroa.0.0.copyload = load float, ptr %121, align 1
  %pointerref324.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %121, i64 4
  %pointerref324.sroa.5.0.copyload = load float, ptr %pointerref324.sroa.5.0..sroa_idx, align 1
  %122 = fneg float %pointerref324.sroa.5.0.copyload
  %123 = load <2 x float>, ptr %118, align 1
  %124 = shufflevector <2 x float> %123, <2 x float> poison, <2 x i32> <i32 1, i32 0>
  %125 = insertelement <2 x float> poison, float %pointerref324.sroa.0.0.copyload, i64 0
  %126 = shufflevector <2 x float> %125, <2 x float> poison, <2 x i32> zeroinitializer
  %127 = call <2 x float> @llvm.fma.v2f32(<2 x float> %126, <2 x float> %123, <2 x float> %116)
  %128 = insertelement <2 x float> poison, float %122, i64 0
  %129 = insertelement <2 x float> %128, float %pointerref324.sroa.5.0.copyload, i64 1
  %130 = call <2 x float> @llvm.fma.v2f32(<2 x float> %129, <2 x float> %124, <2 x float> %127)
  %131 = add i64 %value_phi321595, 1
  %.not565 = icmp sgt i64 %131, %"n::Int64"
  br i1 %.not565, label %L2058, label %L2056

L2058:                                            ; preds = %L2056, %L1512
  %132 = phi <2 x float> [ zeroinitializer, %L1512 ], [ %130, %L2056 ]
  %133 = shufflevector <1 x float> %108, <1 x float> %112, <2 x i32> <i32 0, i32 1>
  %134 = fadd <2 x float> %133, %132
  br i1 %6, label %L2063, label %L2306

L2063:                                            ; preds = %L2058
  %135 = getelementptr [2 x float], ptr %4, i64 %value_phi309599
  %136 = getelementptr [2 x float], ptr %135, i64 -1
  %137 = load <2 x float>, ptr %136, align 1
  %138 = fmul <2 x float> %137, %10
  br label %L2306

L2306:                                            ; preds = %L2063, %L2058
  %139 = phi <2 x float> [ %138, %L2063 ], [ <float -0.000000e+00, float -0.000000e+00>, %L2058 ]
  %140 = call <2 x float> @llvm.fma.v2f32(<2 x float> %8, <2 x float> %134, <2 x float> %139)
  %pointerset_idx441 = shl i64 %value_phi309599, 3
  %141 = getelementptr i8, ptr %4, i64 %pointerset_idx441
  %pointerset_ptr443 = getelementptr i8, ptr %141, i64 -8
  store <2 x float> %140, ptr %pointerset_ptr443, align 1
  %142 = add i64 %value_phi309599, 1
  %.not563 = icmp sgt i64 %142, %"m::Int64"
  br i1 %.not563, label %L2315, label %L1468

L2315:                                            ; preds = %L2306, %L1465.preheader
  ret void

guard_exit497:                                    ; preds = %guard_exit497, %guard_exit497.lr.ph
  %value_phi19581 = phi i64 [ %value_phi1.lcssa, %guard_exit497.lr.ph ], [ %161, %guard_exit497 ]
  %value_phi18580 = phi float [ 0.000000e+00, %guard_exit497.lr.ph ], [ %160, %guard_exit497 ]
  %value_phi17579 = phi float [ 0.000000e+00, %guard_exit497.lr.ph ], [ %158, %guard_exit497 ]
  %value_phi16578 = phi float [ 0.000000e+00, %guard_exit497.lr.ph ], [ %152, %guard_exit497 ]
  %value_phi15577 = phi float [ 0.000000e+00, %guard_exit497.lr.ph ], [ %150, %guard_exit497 ]
  %143 = getelementptr [2 x float], ptr %3, i64 %value_phi19581
  %144 = getelementptr [2 x float], ptr %143, i64 -1
  %pointerref.sroa.0.0.copyload = load float, ptr %144, align 1
  %pointerref.sroa.9.0..sroa_idx = getelementptr [2 x float], ptr %143, i64 -1, i64 1
  %pointerref.sroa.9.0.copyload = load float, ptr %pointerref.sroa.9.0..sroa_idx, align 1
  %145 = add i64 %57, %value_phi19581
  %146 = shl i64 %145, 3
  %147 = getelementptr i8, ptr %2, i64 %146
  %pointerref20.sroa.0.0.copyload = load float, ptr %147, align 1
  %pointerref20.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %147, i64 4
  %pointerref20.sroa.5.0.copyload = load float, ptr %pointerref20.sroa.5.0..sroa_idx, align 1
  %148 = fneg float %pointerref20.sroa.5.0.copyload
  %149 = call float @llvm.fma.f32(float %pointerref20.sroa.0.0.copyload, float %pointerref.sroa.0.0.copyload, float %value_phi15577)
  %150 = call float @llvm.fma.f32(float %148, float %pointerref.sroa.9.0.copyload, float %149)
  %151 = call float @llvm.fma.f32(float %pointerref20.sroa.0.0.copyload, float %pointerref.sroa.9.0.copyload, float %value_phi16578)
  %152 = call float @llvm.fma.f32(float %pointerref20.sroa.5.0.copyload, float %pointerref.sroa.0.0.copyload, float %151)
  %153 = add i64 %59, %value_phi19581
  %154 = shl i64 %153, 3
  %155 = getelementptr i8, ptr %2, i64 %154
  %pointerref30.sroa.0.0.copyload = load float, ptr %155, align 1
  %pointerref30.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %155, i64 4
  %pointerref30.sroa.5.0.copyload = load float, ptr %pointerref30.sroa.5.0..sroa_idx, align 1
  %156 = fneg float %pointerref30.sroa.5.0.copyload
  %157 = call float @llvm.fma.f32(float %pointerref30.sroa.0.0.copyload, float %pointerref.sroa.0.0.copyload, float %value_phi17579)
  %158 = call float @llvm.fma.f32(float %156, float %pointerref.sroa.9.0.copyload, float %157)
  %159 = call float @llvm.fma.f32(float %pointerref30.sroa.0.0.copyload, float %pointerref.sroa.9.0.copyload, float %value_phi18580)
  %160 = call float @llvm.fma.f32(float %pointerref30.sroa.5.0.copyload, float %pointerref.sroa.0.0.copyload, float %159)
  %161 = add i64 %value_phi19581, 1
  %.not561 = icmp sgt i64 %161, %"n::Int64"
  br i1 %.not561, label %L1188.preheader, label %guard_exit497
}
