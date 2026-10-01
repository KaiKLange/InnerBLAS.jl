; Function Signature: axpby_kernel!(InnerBLAS.Vectorized{4, 2}, InnerBLAS.UnitStride, Base.Complex{Float64}, Array{Base.Complex{Float64}, 1}, Base.Complex{Float64}, Array{Base.Complex{Float64}, 1}, Int64)
define nonnull ptr @"julia_axpby_kernel!_6454"(ptr nocapture noundef nonnull readonly align 8 dereferenceable(16) %"\CE\B1::Complex", ptr noundef nonnull align 8 dereferenceable(24) %"x::Array", ptr nocapture noundef nonnull readonly align 8 dereferenceable(16) %"\CE\B2::Complex", ptr noundef nonnull align 8 dereferenceable(24) %"y::Array", i64 signext %"n::Int64") #0 {
top:
  %0 = icmp sgt i64 %"n::Int64", 4611686018427387903
  br i1 %0, label %L4, label %L6

L4:                                               ; preds = %top
  call void @j_throw_vectorized_length_6505(ptr nonnull @"jl_sym#axpby!#6506.jit", i64 signext %"n::Int64") #7
  unreachable

L6:                                               ; preds = %top
  %1 = load ptr, ptr %"x::Array", align 8
  %2 = load ptr, ptr %"y::Array", align 8
  %.not81 = icmp slt i64 %"n::Int64", 8
  br i1 %.not81, label %L87.preheader, label %L23.preheader.lr.ph

L23.preheader.lr.ph:                              ; preds = %L6
  %invariant.gep = getelementptr i8, ptr %1, i64 -16
  %invariant.gep86 = getelementptr i8, ptr %2, i64 -16
  %"\CE\B2::Complex.im_ptr" = getelementptr inbounds i8, ptr %"\CE\B2::Complex", i64 8
  %"\CE\B1::Complex.im_ptr" = getelementptr inbounds i8, ptr %"\CE\B1::Complex", i64 8
  br label %L23.preheader

L23.preheader:                                    ; preds = %L23.preheader, %L23.preheader.lr.ph
  %value_phi82 = phi i64 [ 1, %L23.preheader.lr.ph ], [ %27, %L23.preheader ]
  %3 = load <1 x double>, ptr %"\CE\B2::Complex", align 8
  %res.i52 = shufflevector <1 x double> %3, <1 x double> poison, <4 x i32> zeroinitializer
  %4 = load <1 x double>, ptr %"\CE\B2::Complex.im_ptr", align 8
  %res.i53 = shufflevector <1 x double> %4, <1 x double> poison, <4 x i32> zeroinitializer
  %5 = fneg <4 x double> %res.i53
  %6 = load <1 x double>, ptr %"\CE\B1::Complex", align 8
  %res.i54 = shufflevector <1 x double> %6, <1 x double> poison, <4 x i32> zeroinitializer
  %7 = load <1 x double>, ptr %"\CE\B1::Complex.im_ptr", align 8
  %res.i55 = shufflevector <1 x double> %7, <1 x double> poison, <4 x i32> zeroinitializer
  %8 = fneg <4 x double> %res.i55
  %9 = shl i64 %value_phi82, 4
  %gep = getelementptr i8, ptr %invariant.gep, i64 %9
  %res.i = load <8 x double>, ptr %gep, align 8
  %res.i47 = shufflevector <8 x double> %res.i, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i48 = shufflevector <8 x double> %res.i, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %gep87 = getelementptr i8, ptr %invariant.gep86, i64 %9
  %res.i49 = load <8 x double>, ptr %gep87, align 8
  %res.i50 = shufflevector <8 x double> %res.i49, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i51 = shufflevector <8 x double> %res.i49, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %10 = fmul <4 x double> %res.i50, %res.i52
  %11 = call <4 x double> @llvm.fma.v4f64(<4 x double> %5, <4 x double> %res.i51, <4 x double> %10)
  %12 = fmul <4 x double> %res.i51, %res.i52
  %13 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i53, <4 x double> %res.i50, <4 x double> %12)
  %14 = call <4 x double> @llvm.fma.v4f64(<4 x double> %8, <4 x double> %res.i48, <4 x double> %11)
  %15 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i54, <4 x double> %res.i47, <4 x double> %14)
  %16 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i55, <4 x double> %res.i47, <4 x double> %13)
  %17 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i54, <4 x double> %res.i48, <4 x double> %16)
  %res.i56 = shufflevector <4 x double> %15, <4 x double> %17, <8 x i32> <i32 0, i32 4, i32 1, i32 5, i32 2, i32 6, i32 3, i32 7>
  store <8 x double> %res.i56, ptr %gep87, align 8
  %18 = add i64 %9, 64
  %gep.1 = getelementptr i8, ptr %invariant.gep, i64 %18
  %res.i.1 = load <8 x double>, ptr %gep.1, align 8
  %res.i47.1 = shufflevector <8 x double> %res.i.1, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i48.1 = shufflevector <8 x double> %res.i.1, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %gep87.1 = getelementptr i8, ptr %invariant.gep86, i64 %18
  %res.i49.1 = load <8 x double>, ptr %gep87.1, align 8
  %res.i50.1 = shufflevector <8 x double> %res.i49.1, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i51.1 = shufflevector <8 x double> %res.i49.1, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %19 = fmul <4 x double> %res.i50.1, %res.i52
  %20 = call <4 x double> @llvm.fma.v4f64(<4 x double> %5, <4 x double> %res.i51.1, <4 x double> %19)
  %21 = fmul <4 x double> %res.i51.1, %res.i52
  %22 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i53, <4 x double> %res.i50.1, <4 x double> %21)
  %23 = call <4 x double> @llvm.fma.v4f64(<4 x double> %8, <4 x double> %res.i48.1, <4 x double> %20)
  %24 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i54, <4 x double> %res.i47.1, <4 x double> %23)
  %25 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i55, <4 x double> %res.i47.1, <4 x double> %22)
  %26 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i54, <4 x double> %res.i48.1, <4 x double> %25)
  %res.i56.1 = shufflevector <4 x double> %24, <4 x double> %26, <8 x i32> <i32 0, i32 4, i32 1, i32 5, i32 2, i32 6, i32 3, i32 7>
  store <8 x double> %res.i56.1, ptr %gep87.1, align 8
  %27 = add i64 %value_phi82, 8
  %28 = add i64 %value_phi82, 15
  %.not = icmp sgt i64 %28, %"n::Int64"
  br i1 %.not, label %L87.preheader, label %L23.preheader

L87.preheader:                                    ; preds = %L23.preheader, %L6
  %value_phi.lcssa = phi i64 [ 1, %L6 ], [ %27, %L23.preheader ]
  %29 = add i64 %value_phi.lcssa, 3
  %.not8083 = icmp sgt i64 %29, %"n::Int64"
  br i1 %.not8083, label %L141, label %L92.lr.ph

L92.lr.ph:                                        ; preds = %L87.preheader
  %invariant.gep88 = getelementptr i8, ptr %1, i64 -16
  %invariant.gep90 = getelementptr i8, ptr %2, i64 -16
  %30 = load <1 x double>, ptr %"\CE\B2::Complex", align 8
  %res.i63 = shufflevector <1 x double> %30, <1 x double> poison, <4 x i32> zeroinitializer
  %"\CE\B2::Complex.im_ptr9" = getelementptr inbounds i8, ptr %"\CE\B2::Complex", i64 8
  %31 = load <1 x double>, ptr %"\CE\B2::Complex.im_ptr9", align 8
  %res.i64 = shufflevector <1 x double> %31, <1 x double> poison, <4 x i32> zeroinitializer
  %32 = fneg <4 x double> %res.i64
  %33 = load <1 x double>, ptr %"\CE\B1::Complex", align 8
  %res.i65 = shufflevector <1 x double> %33, <1 x double> poison, <4 x i32> zeroinitializer
  %"\CE\B1::Complex.im_ptr11" = getelementptr inbounds i8, ptr %"\CE\B1::Complex", i64 8
  %34 = load <1 x double>, ptr %"\CE\B1::Complex.im_ptr11", align 8
  %res.i66 = shufflevector <1 x double> %34, <1 x double> poison, <4 x i32> zeroinitializer
  %35 = fneg <4 x double> %res.i66
  br label %L92

L92:                                              ; preds = %L92, %L92.lr.ph
  %value_phi784 = phi i64 [ %value_phi.lcssa, %L92.lr.ph ], [ %45, %L92 ]
  %36 = shl i64 %value_phi784, 4
  %gep89 = getelementptr i8, ptr %invariant.gep88, i64 %36
  %res.i57 = load <8 x double>, ptr %gep89, align 8
  %res.i58 = shufflevector <8 x double> %res.i57, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i59 = shufflevector <8 x double> %res.i57, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %gep91 = getelementptr i8, ptr %invariant.gep90, i64 %36
  %res.i60 = load <8 x double>, ptr %gep91, align 8
  %res.i61 = shufflevector <8 x double> %res.i60, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i62 = shufflevector <8 x double> %res.i60, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %37 = fmul <4 x double> %res.i61, %res.i63
  %38 = call <4 x double> @llvm.fma.v4f64(<4 x double> %32, <4 x double> %res.i62, <4 x double> %37)
  %39 = fmul <4 x double> %res.i62, %res.i63
  %40 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i64, <4 x double> %res.i61, <4 x double> %39)
  %41 = call <4 x double> @llvm.fma.v4f64(<4 x double> %35, <4 x double> %res.i59, <4 x double> %38)
  %42 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i65, <4 x double> %res.i58, <4 x double> %41)
  %43 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i66, <4 x double> %res.i58, <4 x double> %40)
  %44 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i65, <4 x double> %res.i59, <4 x double> %43)
  %res.i67 = shufflevector <4 x double> %42, <4 x double> %44, <8 x i32> <i32 0, i32 4, i32 1, i32 5, i32 2, i32 6, i32 3, i32 7>
  store <8 x double> %res.i67, ptr %gep91, align 8
  %45 = add i64 %value_phi784, 4
  %46 = add i64 %value_phi784, 7
  %.not80 = icmp sgt i64 %46, %"n::Int64"
  br i1 %.not80, label %L141, label %L92

L141:                                             ; preds = %L92, %L87.preheader
  %value_phi7.lcssa = phi i64 [ %value_phi.lcssa, %L87.preheader ], [ %45, %L92 ]
  %47 = add nsw i64 %"n::Int64", 1
  %48 = sub i64 %47, %value_phi7.lcssa
  %49 = icmp slt i64 %48, 2
  br i1 %49, label %L193, label %L145

L145:                                             ; preds = %L141
  %50 = shl i64 %value_phi7.lcssa, 4
  %51 = getelementptr i8, ptr %1, i64 %50
  %52 = getelementptr i8, ptr %51, i64 -16
  %res.i68 = load <4 x double>, ptr %52, align 8
  %res.i69 = shufflevector <4 x double> %res.i68, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i70 = shufflevector <4 x double> %res.i68, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %53 = getelementptr i8, ptr %2, i64 %50
  %54 = getelementptr i8, ptr %53, i64 -16
  %res.i71 = load <4 x double>, ptr %54, align 8
  %res.i72 = shufflevector <4 x double> %res.i71, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i73 = shufflevector <4 x double> %res.i71, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %55 = load <2 x double>, ptr %"\CE\B2::Complex", align 8
  %res.i74 = shufflevector <2 x double> %55, <2 x double> poison, <2 x i32> zeroinitializer
  %bc = bitcast <2 x double> %55 to <2 x i64>
  %56 = extractelement <2 x i64> %bc, i64 1
  %57 = bitcast i64 %56 to <1 x double>
  %res.i75 = shufflevector <1 x double> %57, <1 x double> poison, <2 x i32> zeroinitializer
  %58 = fneg <2 x double> %res.i75
  %59 = fmul <2 x double> %res.i72, %res.i74
  %60 = call <2 x double> @llvm.fma.v2f64(<2 x double> %58, <2 x double> %res.i73, <2 x double> %59)
  %61 = fmul <2 x double> %res.i73, %res.i74
  %62 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i75, <2 x double> %res.i72, <2 x double> %61)
  %63 = load <2 x double>, ptr %"\CE\B1::Complex", align 8
  %res.i76 = shufflevector <2 x double> %63, <2 x double> poison, <2 x i32> zeroinitializer
  %bc1 = bitcast <2 x double> %63 to <2 x i64>
  %64 = extractelement <2 x i64> %bc1, i64 1
  %65 = bitcast i64 %64 to <1 x double>
  %res.i77 = shufflevector <1 x double> %65, <1 x double> poison, <2 x i32> zeroinitializer
  %66 = fneg <2 x double> %res.i77
  %67 = call <2 x double> @llvm.fma.v2f64(<2 x double> %66, <2 x double> %res.i70, <2 x double> %60)
  %68 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i76, <2 x double> %res.i69, <2 x double> %67)
  %69 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i77, <2 x double> %res.i69, <2 x double> %62)
  %70 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i76, <2 x double> %res.i70, <2 x double> %69)
  %res.i78 = shufflevector <2 x double> %68, <2 x double> %70, <4 x i32> <i32 0, i32 2, i32 1, i32 3>
  store <4 x double> %res.i78, ptr %54, align 8
  %71 = add i64 %value_phi7.lcssa, 2
  br label %L193

L193:                                             ; preds = %L145, %L141
  %value_phi16 = phi i64 [ %71, %L145 ], [ %value_phi7.lcssa, %L141 ]
  %72 = sub i64 %"n::Int64", %value_phi16
  %73 = icmp ugt i64 %72, 9223372036854775806
  br i1 %73, label %L265, label %L254

L254:                                             ; preds = %L193
  %74 = getelementptr [2 x double], ptr %1, i64 %value_phi16
  %75 = getelementptr [2 x double], ptr %74, i64 -1
  %pointerref.sroa.0.0.copyload = load double, ptr %75, align 1
  %pointerref.sroa.5.0..sroa_idx = getelementptr [2 x double], ptr %74, i64 -1, i64 1
  %pointerref.sroa.5.0.copyload = load double, ptr %pointerref.sroa.5.0..sroa_idx, align 1
  %76 = getelementptr [2 x double], ptr %2, i64 %value_phi16
  %77 = getelementptr [2 x double], ptr %76, i64 -1
  %pointerref18.sroa.0.0.copyload = load double, ptr %77, align 1
  %pointerref18.sroa.4.0..sroa_idx = getelementptr [2 x double], ptr %76, i64 -1, i64 1
  %pointerref18.sroa.4.0.copyload = load double, ptr %pointerref18.sroa.4.0..sroa_idx, align 1
  %"\CE\B2::Complex.im_ptr19" = getelementptr inbounds i8, ptr %"\CE\B2::Complex", i64 8
  %"\CE\B2::Complex.unbox20" = load double, ptr %"\CE\B2::Complex", align 8
  %78 = fmul double %pointerref18.sroa.0.0.copyload, %"\CE\B2::Complex.unbox20"
  %"\CE\B2::Complex.im_ptr19.unbox" = load double, ptr %"\CE\B2::Complex.im_ptr19", align 8
  %79 = fneg double %"\CE\B2::Complex.im_ptr19.unbox"
  %80 = call double @llvm.fma.f64(double %79, double %pointerref18.sroa.4.0.copyload, double %78)
  %81 = fmul double %pointerref18.sroa.4.0.copyload, %"\CE\B2::Complex.unbox20"
  %82 = call double @llvm.fma.f64(double %"\CE\B2::Complex.im_ptr19.unbox", double %pointerref18.sroa.0.0.copyload, double %81)
  %"\CE\B1::Complex.im_ptr27" = getelementptr inbounds i8, ptr %"\CE\B1::Complex", i64 8
  %"\CE\B1::Complex.im_ptr27.unbox" = load double, ptr %"\CE\B1::Complex.im_ptr27", align 8
  %83 = fneg double %"\CE\B1::Complex.im_ptr27.unbox"
  %84 = call double @llvm.fma.f64(double %83, double %pointerref.sroa.5.0.copyload, double %80)
  %"\CE\B1::Complex.unbox29" = load double, ptr %"\CE\B1::Complex", align 8
  %85 = call double @llvm.fma.f64(double %"\CE\B1::Complex.unbox29", double %pointerref.sroa.0.0.copyload, double %84)
  %86 = call double @llvm.fma.f64(double %"\CE\B1::Complex.im_ptr27.unbox", double %pointerref.sroa.0.0.copyload, double %82)
  %87 = call double @llvm.fma.f64(double %"\CE\B1::Complex.unbox29", double %pointerref.sroa.5.0.copyload, double %86)
  %pointerset_idx = shl i64 %value_phi16, 4
  %88 = getelementptr i8, ptr %2, i64 %pointerset_idx
  %pointerset_ptr = getelementptr i8, ptr %88, i64 -16
  store double %85, ptr %pointerset_ptr, align 1
  %"new::Complex.sroa.2.0.pointerset_ptr.sroa_idx" = getelementptr i8, ptr %88, i64 -8
  store double %87, ptr %"new::Complex.sroa.2.0.pointerset_ptr.sroa_idx", align 1
  br label %L265

L265:                                             ; preds = %L254, %L193
  ret ptr %"y::Array"
}
