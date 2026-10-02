; Function Signature: gemv_kernel!(InnerBLAS.Vectorized{8, 4}, InnerBLAS.UnitStride, InnerBLAS.NoTrans, Base.Complex{Float64}, Array{Base.Complex{Float64}, 2}, Array{Base.Complex{Float64}, 1}, Base.Complex{Float64}, Array{Base.Complex{Float64}, 1}, Int64, Int64, Nothing)
; Function Attrs: noinline
define void @"julia_gemv_kernel!_7798"(ptr nocapture noundef nonnull readonly align 8 dereferenceable(16) %"\CE\B1::Complex", ptr noundef nonnull align 8 dereferenceable(32) %"A::Array", ptr noundef nonnull align 8 dereferenceable(24) %"x::Array", ptr nocapture noundef nonnull readonly align 8 dereferenceable(16) %"\CE\B2::Complex", ptr noundef nonnull align 8 dereferenceable(24) %"y::Array", i64 signext %"m::Int64", i64 signext %"n::Int64") #0 {
top:
  %"new::Tuple" = alloca [4 x [1 x <8 x double>]], align 16
  %"new::Tuple30" = alloca [4 x [1 x <8 x double>]], align 16
  %0 = alloca [32 x i64], align 16
  %1 = alloca [32 x i64], align 16
  %2 = alloca [16 x i64], align 16
  %3 = alloca [16 x i64], align 16
  %4 = icmp sgt i64 %"m::Int64", 4611686018427387903
  br i1 %4, label %L4, label %L6

L4:                                               ; preds = %top
  call void @j_throw_vectorized_length_8039(ptr nonnull @"jl_sym#gemv!#8040.jit", i64 signext %"m::Int64") #4
  unreachable

L6:                                               ; preds = %top
  %5 = icmp sgt i64 %"n::Int64", 4611686018427387903
  br i1 %5, label %L9, label %L11

L9:                                               ; preds = %L6
  call void @j_throw_vectorized_length_8039(ptr nonnull @"jl_sym#gemv!#8040.jit", i64 signext %"n::Int64") #4
  unreachable

L11:                                              ; preds = %L6
  %6 = load ptr, ptr %"A::Array", align 8
  %"A::Array.size_ptr" = getelementptr inbounds i8, ptr %"A::Array", i64 16
  %"A::Array.size.sroa.0.0.copyload" = load i64, ptr %"A::Array.size_ptr", align 8
  %7 = shl i64 %"m::Int64", 4
  %8 = mul i64 %7, %"n::Int64"
  %9 = icmp slt i64 %8, 1048576
  br i1 %9, label %L688, label %L23

L23:                                              ; preds = %L11
  %"\CE\B2::Complex.unbox" = load double, ptr %"\CE\B2::Complex", align 8
  %10 = fcmp une double %"\CE\B2::Complex.unbox", 0.000000e+00
  %"\CE\B2::Complex.im_ptr" = getelementptr inbounds i8, ptr %"\CE\B2::Complex", i64 8
  %"\CE\B2::Complex.im_ptr.unbox" = load double, ptr %"\CE\B2::Complex.im_ptr", align 8
  %11 = fcmp une double %"\CE\B2::Complex.im_ptr.unbox", 0.000000e+00
  %.not568 = or i1 %10, %11
  br i1 %.not568, label %L688, label %L29

L29:                                              ; preds = %L23
  %12 = load ptr, ptr %"x::Array", align 8
  %13 = load ptr, ptr %"y::Array", align 8
  %.not630 = icmp slt i64 %"m::Int64", 32
  br i1 %.not630, label %L72.preheader, label %L44.preheader

L44.preheader:                                    ; preds = %L44.preheader, %L29
  %indvar = phi i64 [ %indvar.next, %L44.preheader ], [ 0, %L29 ]
  %value_phi631 = phi i64 [ %15, %L44.preheader ], [ 1, %L29 ]
  %14 = shl i64 %indvar, 9
  %scevgep = getelementptr i8, ptr %13, i64 %14
  call void @llvm.memset.p0.i64(ptr noundef nonnull align 8 dereferenceable(512) %scevgep, i8 0, i64 512, i1 false)
  %15 = add i64 %value_phi631, 32
  %16 = add i64 %value_phi631, 63
  %.not = icmp sgt i64 %16, %"m::Int64"
  %indvar.next = add i64 %indvar, 1
  br i1 %.not, label %L72.preheader, label %L44.preheader

L72.preheader:                                    ; preds = %L44.preheader, %L29
  %value_phi.lcssa = phi i64 [ 1, %L29 ], [ %15, %L44.preheader ]
  %17 = add i64 %value_phi.lcssa, 7
  %.not570632 = icmp sgt i64 %17, %"m::Int64"
  br i1 %.not570632, label %L90, label %L77.lr.ph

L77.lr.ph:                                        ; preds = %L72.preheader
  %invariant.gep = getelementptr i8, ptr %13, i64 -16
  br label %L77

L77:                                              ; preds = %L77, %L77.lr.ph
  %value_phi6633 = phi i64 [ %value_phi.lcssa, %L77.lr.ph ], [ %19, %L77 ]
  %18 = shl i64 %value_phi6633, 4
  %gep668 = getelementptr i8, ptr %invariant.gep, i64 %18
  store <16 x double> zeroinitializer, ptr %gep668, align 8
  %19 = add i64 %value_phi6633, 8
  %20 = add i64 %value_phi6633, 15
  %.not570 = icmp sgt i64 %20, %"m::Int64"
  br i1 %.not570, label %L90, label %L77

L90:                                              ; preds = %L77, %L72.preheader
  %value_phi6.lcssa = phi i64 [ %value_phi.lcssa, %L72.preheader ], [ %19, %L77 ]
  %21 = add nsw i64 %"m::Int64", 1
  %22 = sub i64 %21, %value_phi6.lcssa
  %23 = icmp slt i64 %22, 4
  br i1 %23, label %L106, label %L94

L94:                                              ; preds = %L90
  %24 = shl i64 %value_phi6.lcssa, 4
  %25 = getelementptr i8, ptr %13, i64 %24
  %26 = getelementptr i8, ptr %25, i64 -16
  store <8 x double> zeroinitializer, ptr %26, align 8
  %27 = add i64 %value_phi6.lcssa, 4
  %28 = sub i64 %"m::Int64", %value_phi6.lcssa
  %.pre728 = add i64 %28, -3
  br label %L106

L106:                                             ; preds = %L94, %L90
  %.pre-phi = phi i64 [ %22, %L90 ], [ %.pre728, %L94 ]
  %value_phi7 = phi i64 [ %value_phi6.lcssa, %L90 ], [ %27, %L94 ]
  %29 = icmp slt i64 %.pre-phi, 2
  br i1 %29, label %L123, label %L111

L111:                                             ; preds = %L106
  %30 = shl i64 %value_phi7, 4
  %31 = getelementptr i8, ptr %13, i64 %30
  %32 = getelementptr i8, ptr %31, i64 -16
  store <4 x double> zeroinitializer, ptr %32, align 8
  %33 = add i64 %value_phi7, 2
  br label %L123

L123:                                             ; preds = %L111, %L106
  %value_phi8 = phi i64 [ %33, %L111 ], [ %value_phi7, %L106 ]
  %34 = sub i64 %"m::Int64", %value_phi8
  %35 = icmp ugt i64 %34, 9223372036854775806
  br i1 %35, label %L134, label %L128

L128:                                             ; preds = %L123
  %pointerset_idx = shl i64 %value_phi8, 4
  %36 = getelementptr i8, ptr %13, i64 %pointerset_idx
  %pointerset_ptr = getelementptr i8, ptr %36, i64 -16
  call void @llvm.memset.p0.i64(ptr noundef nonnull align 1 dereferenceable(16) %pointerset_ptr, i8 0, i64 16, i1 false)
  br label %L134

L134:                                             ; preds = %L128, %L123
  %.not571640 = icmp slt i64 %"n::Int64", 4
  br i1 %.not571640, label %L339.preheader, label %L140.lr.ph

L140.lr.ph:                                       ; preds = %L134
  %37 = getelementptr inbounds i8, ptr %"new::Tuple", i64 64
  %38 = getelementptr inbounds i8, ptr %"new::Tuple", i64 128
  %39 = getelementptr inbounds i8, ptr %"new::Tuple", i64 192
  %40 = getelementptr inbounds i8, ptr %"new::Tuple30", i64 64
  %41 = getelementptr inbounds i8, ptr %"new::Tuple30", i64 128
  %42 = getelementptr inbounds i8, ptr %"new::Tuple30", i64 192
  %.not572635 = icmp slt i64 %"m::Int64", 8
  %invariant.gep669 = getelementptr i8, ptr %13, i64 -16
  br label %L140

L339.preheader:                                   ; preds = %L337, %L134
  %value_phi9.lcssa = phi i64 [ 1, %L134 ], [ %101, %L337 ]
  %.not576648 = icmp sgt i64 %value_phi9.lcssa, %"n::Int64"
  br i1 %.not576648, label %L464.preheader, label %L342.lr.ph

L342.lr.ph:                                       ; preds = %L339.preheader
  %.not577643 = icmp slt i64 %"m::Int64", 8
  %invariant.gep677 = getelementptr i8, ptr %13, i64 -16
  br label %L342

L140:                                             ; preds = %L337, %L140.lr.ph
  %value_phi9641 = phi i64 [ 1, %L140.lr.ph ], [ %101, %L337 ]
  %43 = getelementptr [2 x double], ptr %12, i64 %value_phi9641
  %44 = getelementptr [2 x double], ptr %43, i64 -1
  %pointerref.sroa.0.0.copyload = load double, ptr %44, align 1
  %45 = insertelement <8 x double> poison, double %pointerref.sroa.0.0.copyload, i64 0
  %res.i = shufflevector <8 x double> %45, <8 x double> poison, <8 x i32> zeroinitializer
  store <8 x double> %res.i, ptr %"new::Tuple", align 16
  %pointerref11.sroa.0.0.copyload = load double, ptr %43, align 1
  %46 = insertelement <8 x double> poison, double %pointerref11.sroa.0.0.copyload, i64 0
  %res.i436 = shufflevector <8 x double> %46, <8 x double> poison, <8 x i32> zeroinitializer
  store <8 x double> %res.i436, ptr %37, align 16
  %47 = getelementptr [2 x double], ptr %43, i64 1
  %pointerref14.sroa.0.0.copyload = load double, ptr %47, align 1
  %48 = insertelement <8 x double> poison, double %pointerref14.sroa.0.0.copyload, i64 0
  %res.i437 = shufflevector <8 x double> %48, <8 x double> poison, <8 x i32> zeroinitializer
  store <8 x double> %res.i437, ptr %38, align 16
  %49 = getelementptr [2 x double], ptr %43, i64 2
  %pointerref17.sroa.0.0.copyload = load double, ptr %49, align 1
  %50 = insertelement <8 x double> poison, double %pointerref17.sroa.0.0.copyload, i64 0
  %res.i438 = shufflevector <8 x double> %50, <8 x double> poison, <8 x i32> zeroinitializer
  store <8 x double> %res.i438, ptr %39, align 16
  %pointerref20.sroa.1.0..sroa_idx = getelementptr [2 x double], ptr %43, i64 -1, i64 1
  %pointerref20.sroa.1.0.copyload = load double, ptr %pointerref20.sroa.1.0..sroa_idx, align 1
  %51 = insertelement <8 x double> poison, double %pointerref20.sroa.1.0.copyload, i64 0
  %res.i439 = shufflevector <8 x double> %51, <8 x double> poison, <8 x i32> zeroinitializer
  store <8 x double> %res.i439, ptr %"new::Tuple30", align 16
  %pointerref22.sroa.1.0..sroa_idx = getelementptr [2 x double], ptr %12, i64 %value_phi9641, i64 1
  %pointerref22.sroa.1.0.copyload = load double, ptr %pointerref22.sroa.1.0..sroa_idx, align 1
  %52 = insertelement <8 x double> poison, double %pointerref22.sroa.1.0.copyload, i64 0
  %res.i440 = shufflevector <8 x double> %52, <8 x double> poison, <8 x i32> zeroinitializer
  store <8 x double> %res.i440, ptr %40, align 16
  %pointerref25.sroa.1.0..sroa_idx = getelementptr [2 x double], ptr %43, i64 1, i64 1
  %pointerref25.sroa.1.0.copyload = load double, ptr %pointerref25.sroa.1.0..sroa_idx, align 1
  %53 = insertelement <8 x double> poison, double %pointerref25.sroa.1.0.copyload, i64 0
  %res.i441 = shufflevector <8 x double> %53, <8 x double> poison, <8 x i32> zeroinitializer
  store <8 x double> %res.i441, ptr %41, align 16
  %pointerref28.sroa.1.0..sroa_idx = getelementptr [2 x double], ptr %43, i64 2, i64 1
  %pointerref28.sroa.1.0.copyload = load double, ptr %pointerref28.sroa.1.0..sroa_idx, align 1
  %54 = insertelement <8 x double> poison, double %pointerref28.sroa.1.0.copyload, i64 0
  %res.i442 = shufflevector <8 x double> %54, <8 x double> poison, <8 x i32> zeroinitializer
  store <8 x double> %res.i442, ptr %42, align 16
  br i1 %.not572635, label %L260.preheader, label %L195.lr.ph

L195.lr.ph:                                       ; preds = %L140
  %55 = add i64 %value_phi9641, 1152921504606846974
  br label %L195

L260.preheader:                                   ; preds = %L248, %L140
  %value_phi31.lcssa = phi i64 [ 1, %L140 ], [ %58, %L248 ]
  %.not574638 = icmp sgt i64 %value_phi31.lcssa, %"m::Int64"
  br i1 %.not574638, label %L337, label %L333

L195:                                             ; preds = %L248, %L195.lr.ph
  %value_phi31636 = phi i64 [ 1, %L195.lr.ph ], [ %58, %L248 ]
  %56 = shl i64 %value_phi31636, 4
  %gep670 = getelementptr i8, ptr %invariant.gep669, i64 %56
  %res.i443 = load <16 x double>, ptr %gep670, align 8
  %res.i444 = shufflevector <16 x double> %res.i443, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i445 = shufflevector <16 x double> %res.i443, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %57 = add i64 %value_phi31636, 1152921504606846975
  br label %pass39

L248:                                             ; preds = %pass39
  %res.i449 = shufflevector <8 x double> %488, <8 x double> %490, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  store <16 x double> %res.i449, ptr %gep670, align 8
  %58 = add i64 %value_phi31636, 8
  %59 = add i64 %value_phi31636, 15
  %.not572 = icmp sgt i64 %59, %"m::Int64"
  br i1 %.not572, label %L260.preheader, label %L195

L333:                                             ; preds = %L333, %L260.preheader
  %value_phi46639 = phi i64 [ %100, %L333 ], [ %value_phi31.lcssa, %L260.preheader ]
  %60 = add i64 %value_phi46639, 1152921504606846975
  %61 = add i64 %value_phi9641, 2
  %62 = mul i64 %61, %"A::Array.size.sroa.0.0.copyload"
  %63 = add i64 %60, %62
  %64 = shl i64 %63, 4
  %65 = getelementptr i8, ptr %6, i64 %64
  %pointerref51.sroa.5.0..sroa_idx.3 = getelementptr inbounds i8, ptr %65, i64 8
  %pointerref51.sroa.5.0.copyload.3 = load double, ptr %pointerref51.sroa.5.0..sroa_idx.3, align 1
  %pointerref53.sroa.0.0.copyload.3 = load double, ptr %49, align 1
  %pointerref51.sroa.0.0.copyload.3 = load double, ptr %65, align 1
  %pointerref53.sroa.5.0.copyload.3 = load double, ptr %pointerref28.sroa.1.0..sroa_idx, align 1
  %66 = add i64 %value_phi9641, 1
  %67 = mul i64 %66, %"A::Array.size.sroa.0.0.copyload"
  %68 = add i64 %60, %67
  %69 = shl i64 %68, 4
  %70 = getelementptr i8, ptr %6, i64 %69
  %pointerref51.sroa.5.0..sroa_idx.2 = getelementptr inbounds i8, ptr %70, i64 8
  %pointerref51.sroa.5.0.copyload.2 = load double, ptr %pointerref51.sroa.5.0..sroa_idx.2, align 1
  %pointerref53.sroa.0.0.copyload.2 = load double, ptr %47, align 1
  %pointerref51.sroa.0.0.copyload.2 = load double, ptr %70, align 1
  %pointerref53.sroa.5.0.copyload.2 = load double, ptr %pointerref25.sroa.1.0..sroa_idx, align 1
  %71 = mul i64 %value_phi9641, %"A::Array.size.sroa.0.0.copyload"
  %72 = add i64 %60, %71
  %73 = shl i64 %72, 4
  %74 = getelementptr i8, ptr %6, i64 %73
  %pointerref51.sroa.5.0..sroa_idx.1 = getelementptr inbounds i8, ptr %74, i64 8
  %pointerref51.sroa.5.0.copyload.1 = load double, ptr %pointerref51.sroa.5.0..sroa_idx.1, align 1
  %pointerref53.sroa.0.0.copyload.1 = load double, ptr %43, align 1
  %pointerref51.sroa.0.0.copyload.1 = load double, ptr %74, align 1
  %pointerref53.sroa.5.0.copyload.1 = load double, ptr %pointerref22.sroa.1.0..sroa_idx, align 1
  %75 = add i64 %value_phi9641, 1152921504606846975
  %76 = mul i64 %75, %"A::Array.size.sroa.0.0.copyload"
  %77 = add i64 %60, %76
  %78 = shl i64 %77, 4
  %79 = getelementptr i8, ptr %6, i64 %78
  %pointerref51.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %79, i64 8
  %pointerref51.sroa.5.0.copyload = load double, ptr %pointerref51.sroa.5.0..sroa_idx, align 1
  %pointerref53.sroa.0.0.copyload = load double, ptr %44, align 1
  %pointerref51.sroa.0.0.copyload = load double, ptr %79, align 1
  %pointerref53.sroa.5.0.copyload = load double, ptr %pointerref20.sroa.1.0..sroa_idx, align 1
  %gep674 = getelementptr [2 x double], ptr %invariant.gep669, i64 %value_phi46639
  %pointerref48.sroa.2.0.gep674.sroa_idx = getelementptr inbounds i8, ptr %gep674, i64 8
  %pointerref48.sroa.2.0.copyload = load double, ptr %pointerref48.sroa.2.0.gep674.sroa_idx, align 1
  %80 = call double @llvm.fma.f64(double %pointerref51.sroa.0.0.copyload, double %pointerref53.sroa.5.0.copyload, double %pointerref48.sroa.2.0.copyload)
  %81 = call double @llvm.fma.f64(double %pointerref51.sroa.5.0.copyload, double %pointerref53.sroa.0.0.copyload, double %80)
  %82 = call double @llvm.fma.f64(double %pointerref51.sroa.0.0.copyload.1, double %pointerref53.sroa.5.0.copyload.1, double %81)
  %83 = call double @llvm.fma.f64(double %pointerref51.sroa.5.0.copyload.1, double %pointerref53.sroa.0.0.copyload.1, double %82)
  %84 = call double @llvm.fma.f64(double %pointerref51.sroa.0.0.copyload.2, double %pointerref53.sroa.5.0.copyload.2, double %83)
  %85 = call double @llvm.fma.f64(double %pointerref51.sroa.5.0.copyload.2, double %pointerref53.sroa.0.0.copyload.2, double %84)
  %86 = call double @llvm.fma.f64(double %pointerref51.sroa.0.0.copyload.3, double %pointerref53.sroa.5.0.copyload.3, double %85)
  %87 = call double @llvm.fma.f64(double %pointerref51.sroa.5.0.copyload.3, double %pointerref53.sroa.0.0.copyload.3, double %86)
  %88 = fneg double %pointerref51.sroa.5.0.copyload.3
  %89 = fneg double %pointerref51.sroa.5.0.copyload.2
  %90 = fneg double %pointerref51.sroa.5.0.copyload.1
  %91 = fneg double %pointerref51.sroa.5.0.copyload
  %pointerref48.sroa.0.0.copyload = load double, ptr %gep674, align 1
  %92 = call double @llvm.fma.f64(double %pointerref51.sroa.0.0.copyload, double %pointerref53.sroa.0.0.copyload, double %pointerref48.sroa.0.0.copyload)
  %93 = call double @llvm.fma.f64(double %91, double %pointerref53.sroa.5.0.copyload, double %92)
  %94 = call double @llvm.fma.f64(double %pointerref51.sroa.0.0.copyload.1, double %pointerref53.sroa.0.0.copyload.1, double %93)
  %95 = call double @llvm.fma.f64(double %90, double %pointerref53.sroa.5.0.copyload.1, double %94)
  %96 = call double @llvm.fma.f64(double %pointerref51.sroa.0.0.copyload.2, double %pointerref53.sroa.0.0.copyload.2, double %95)
  %97 = call double @llvm.fma.f64(double %89, double %pointerref53.sroa.5.0.copyload.2, double %96)
  %98 = call double @llvm.fma.f64(double %pointerref51.sroa.0.0.copyload.3, double %pointerref53.sroa.0.0.copyload.3, double %97)
  %99 = call double @llvm.fma.f64(double %88, double %pointerref53.sroa.5.0.copyload.3, double %98)
  %pointerset_idx66 = shl i64 %value_phi46639, 4
  %gep676 = getelementptr i8, ptr %invariant.gep669, i64 %pointerset_idx66
  store double %99, ptr %gep676, align 1
  %"new::Complex.sroa.2.0.gep676.sroa_idx" = getelementptr inbounds i8, ptr %gep676, i64 8
  store double %87, ptr %"new::Complex.sroa.2.0.gep676.sroa_idx", align 1
  %100 = add i64 %value_phi46639, 1
  %.not574 = icmp sgt i64 %100, %"m::Int64"
  br i1 %.not574, label %L337, label %L333

L337:                                             ; preds = %L333, %L260.preheader
  %101 = add i64 %value_phi9641, 4
  %102 = add i64 %value_phi9641, 7
  %.not571 = icmp sgt i64 %102, %"n::Int64"
  br i1 %.not571, label %L339.preheader, label %L140

L464.preheader:                                   ; preds = %L461, %L339.preheader
  br i1 %.not630, label %L516.preheader, label %L470.preheader.lr.ph

L470.preheader.lr.ph:                             ; preds = %L464.preheader
  %invariant.gep679 = getelementptr i8, ptr %13, i64 -16
  %"\CE\B1::Complex.im_ptr" = getelementptr inbounds i8, ptr %"\CE\B1::Complex", i64 8
  br label %L470.preheader

L342:                                             ; preds = %L461, %L342.lr.ph
  %value_phi78649 = phi i64 [ %value_phi9.lcssa, %L342.lr.ph ], [ %136, %L461 ]
  %103 = getelementptr [2 x double], ptr %12, i64 %value_phi78649
  %104 = getelementptr [2 x double], ptr %103, i64 -1
  %pointerref80.sroa.0.0.copyload = load double, ptr %104, align 1
  %105 = insertelement <8 x double> poison, double %pointerref80.sroa.0.0.copyload, i64 0
  %res.i450 = shufflevector <8 x double> %105, <8 x double> poison, <8 x i32> zeroinitializer
  %pointerref82.sroa.1.0..sroa_idx = getelementptr [2 x double], ptr %103, i64 -1, i64 1
  %pointerref82.sroa.1.0.copyload = load double, ptr %pointerref82.sroa.1.0..sroa_idx, align 1
  %106 = insertelement <8 x double> poison, double %pointerref82.sroa.1.0.copyload, i64 0
  %res.i451 = shufflevector <8 x double> %106, <8 x double> poison, <8 x i32> zeroinitializer
  br i1 %.not577643, label %L398.preheader, label %L357.lr.ph

L357.lr.ph:                                       ; preds = %L342
  %107 = add i64 %value_phi78649, 1152921504606846975
  %108 = mul i64 %107, %"A::Array.size.sroa.0.0.copyload"
  %109 = add i64 %108, 1152921504606846975
  br label %L357

L398.preheader:                                   ; preds = %L357, %L342
  %value_phi83.lcssa = phi i64 [ 1, %L342 ], [ %122, %L357 ]
  %.not578646 = icmp sgt i64 %value_phi83.lcssa, %"m::Int64"
  br i1 %.not578646, label %L461, label %L455.lr.ph

L455.lr.ph:                                       ; preds = %L398.preheader
  %110 = add i64 %value_phi78649, 1152921504606846975
  %111 = mul i64 %110, %"A::Array.size.sroa.0.0.copyload"
  %112 = add i64 %111, 1152921504606846975
  br label %L455

L357:                                             ; preds = %L357, %L357.lr.ph
  %value_phi83644 = phi i64 [ 1, %L357.lr.ph ], [ %122, %L357 ]
  %113 = shl i64 %value_phi83644, 4
  %gep678 = getelementptr i8, ptr %invariant.gep677, i64 %113
  %res.i452 = load <16 x double>, ptr %gep678, align 8
  %res.i453 = shufflevector <16 x double> %res.i452, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i454 = shufflevector <16 x double> %res.i452, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %114 = add i64 %109, %value_phi83644
  %115 = shl i64 %114, 4
  %116 = getelementptr i8, ptr %6, i64 %115
  %res.i455 = load <16 x double>, ptr %116, align 8
  %res.i456 = shufflevector <16 x double> %res.i455, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i457 = shufflevector <16 x double> %res.i455, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %117 = fneg <8 x double> %res.i457
  %118 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i456, <8 x double> %res.i450, <8 x double> %res.i453)
  %119 = call <8 x double> @llvm.fma.v8f64(<8 x double> %117, <8 x double> %res.i451, <8 x double> %118)
  %120 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i456, <8 x double> %res.i451, <8 x double> %res.i454)
  %121 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i457, <8 x double> %res.i450, <8 x double> %120)
  %res.i458 = shufflevector <8 x double> %119, <8 x double> %121, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  store <16 x double> %res.i458, ptr %gep678, align 8
  %122 = add i64 %value_phi83644, 8
  %123 = add i64 %value_phi83644, 15
  %.not577 = icmp sgt i64 %123, %"m::Int64"
  br i1 %.not577, label %L398.preheader, label %L357

L455:                                             ; preds = %L455, %L455.lr.ph
  %value_phi84647 = phi i64 [ %value_phi83.lcssa, %L455.lr.ph ], [ %135, %L455 ]
  %124 = getelementptr [2 x double], ptr %13, i64 %value_phi84647
  %pointerref86.sroa.3.0..sroa_idx = getelementptr [2 x double], ptr %124, i64 -1, i64 1
  %pointerref86.sroa.3.0.copyload = load double, ptr %pointerref86.sroa.3.0..sroa_idx, align 1
  %125 = add i64 %112, %value_phi84647
  %126 = shl i64 %125, 4
  %127 = getelementptr i8, ptr %6, i64 %126
  %pointerref87.sroa.0.0.copyload = load double, ptr %127, align 1
  %pointerref87.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %127, i64 8
  %pointerref87.sroa.5.0.copyload = load double, ptr %pointerref87.sroa.5.0..sroa_idx, align 1
  %pointerref89.sroa.0.0.copyload = load double, ptr %104, align 1
  %pointerref89.sroa.5.0.copyload = load double, ptr %pointerref82.sroa.1.0..sroa_idx, align 1
  %128 = fneg double %pointerref87.sroa.5.0.copyload
  %129 = getelementptr [2 x double], ptr %124, i64 -1
  %pointerref86.sroa.0.0.copyload = load double, ptr %129, align 1
  %130 = call double @llvm.fma.f64(double %pointerref87.sroa.0.0.copyload, double %pointerref89.sroa.0.0.copyload, double %pointerref86.sroa.0.0.copyload)
  %131 = call double @llvm.fma.f64(double %128, double %pointerref89.sroa.5.0.copyload, double %130)
  %132 = call double @llvm.fma.f64(double %pointerref87.sroa.0.0.copyload, double %pointerref89.sroa.5.0.copyload, double %pointerref86.sroa.3.0.copyload)
  %133 = call double @llvm.fma.f64(double %pointerref87.sroa.5.0.copyload, double %pointerref89.sroa.0.0.copyload, double %132)
  %pointerset_idx99 = shl i64 %value_phi84647, 4
  %134 = getelementptr i8, ptr %13, i64 %pointerset_idx99
  %pointerset_ptr101 = getelementptr i8, ptr %134, i64 -16
  store double %131, ptr %pointerset_ptr101, align 1
  %"new::Complex98.sroa.2.0.pointerset_ptr101.sroa_idx" = getelementptr i8, ptr %134, i64 -8
  store double %133, ptr %"new::Complex98.sroa.2.0.pointerset_ptr101.sroa_idx", align 1
  %135 = add i64 %value_phi84647, 1
  %.not578 = icmp sgt i64 %135, %"m::Int64"
  br i1 %.not578, label %L461, label %L455

L461:                                             ; preds = %L455, %L398.preheader
  %136 = add i64 %value_phi78649, 1
  %.not576 = icmp sgt i64 %136, %"n::Int64"
  br i1 %.not576, label %L464.preheader, label %L342

L470.preheader:                                   ; preds = %L470.preheader, %L470.preheader.lr.ph
  %value_phi111651 = phi i64 [ 1, %L470.preheader.lr.ph ], [ %157, %L470.preheader ]
  %137 = load <1 x double>, ptr %"\CE\B1::Complex", align 8
  %res.i462 = shufflevector <1 x double> %137, <1 x double> poison, <8 x i32> zeroinitializer
  %138 = load <1 x double>, ptr %"\CE\B1::Complex.im_ptr", align 8
  %res.i463 = shufflevector <1 x double> %138, <1 x double> poison, <8 x i32> zeroinitializer
  %139 = fneg <8 x double> %res.i463
  %140 = shl i64 %value_phi111651, 4
  %gep680 = getelementptr i8, ptr %invariant.gep679, i64 %140
  %res.i459 = load <16 x double>, ptr %gep680, align 8
  %res.i460 = shufflevector <16 x double> %res.i459, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i461 = shufflevector <16 x double> %res.i459, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %141 = fmul <8 x double> %res.i461, %139
  %142 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i462, <8 x double> %res.i460, <8 x double> %141)
  %143 = fmul <8 x double> %res.i460, %res.i463
  %144 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i462, <8 x double> %res.i461, <8 x double> %143)
  %res.i464 = shufflevector <8 x double> %142, <8 x double> %144, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  store <16 x double> %res.i464, ptr %gep680, align 8
  %gep680.1 = getelementptr i8, ptr %gep680, i64 128
  %res.i459.1 = load <16 x double>, ptr %gep680.1, align 8
  %res.i460.1 = shufflevector <16 x double> %res.i459.1, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i461.1 = shufflevector <16 x double> %res.i459.1, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %145 = fmul <8 x double> %res.i461.1, %139
  %146 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i462, <8 x double> %res.i460.1, <8 x double> %145)
  %147 = fmul <8 x double> %res.i460.1, %res.i463
  %148 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i462, <8 x double> %res.i461.1, <8 x double> %147)
  %res.i464.1 = shufflevector <8 x double> %146, <8 x double> %148, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  store <16 x double> %res.i464.1, ptr %gep680.1, align 8
  %gep680.2 = getelementptr i8, ptr %gep680, i64 256
  %res.i459.2 = load <16 x double>, ptr %gep680.2, align 8
  %res.i460.2 = shufflevector <16 x double> %res.i459.2, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i461.2 = shufflevector <16 x double> %res.i459.2, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %149 = fmul <8 x double> %res.i461.2, %139
  %150 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i462, <8 x double> %res.i460.2, <8 x double> %149)
  %151 = fmul <8 x double> %res.i460.2, %res.i463
  %152 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i462, <8 x double> %res.i461.2, <8 x double> %151)
  %res.i464.2 = shufflevector <8 x double> %150, <8 x double> %152, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  store <16 x double> %res.i464.2, ptr %gep680.2, align 8
  %gep680.3 = getelementptr i8, ptr %gep680, i64 384
  %res.i459.3 = load <16 x double>, ptr %gep680.3, align 8
  %res.i460.3 = shufflevector <16 x double> %res.i459.3, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i461.3 = shufflevector <16 x double> %res.i459.3, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %153 = fmul <8 x double> %res.i461.3, %139
  %154 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i462, <8 x double> %res.i460.3, <8 x double> %153)
  %155 = fmul <8 x double> %res.i460.3, %res.i463
  %156 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i462, <8 x double> %res.i461.3, <8 x double> %155)
  %res.i464.3 = shufflevector <8 x double> %154, <8 x double> %156, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  store <16 x double> %res.i464.3, ptr %gep680.3, align 8
  %157 = add i64 %value_phi111651, 32
  %158 = add i64 %value_phi111651, 63
  %.not579 = icmp sgt i64 %158, %"m::Int64"
  br i1 %.not579, label %L516.preheader, label %L470.preheader

L516.preheader:                                   ; preds = %L470.preheader, %L464.preheader
  %value_phi111.lcssa = phi i64 [ 1, %L464.preheader ], [ %157, %L470.preheader ]
  %159 = add i64 %value_phi111.lcssa, 7
  %.not581653 = icmp sgt i64 %159, %"m::Int64"
  br i1 %.not581653, label %L552, label %L521.lr.ph

L521.lr.ph:                                       ; preds = %L516.preheader
  %invariant.gep681 = getelementptr i8, ptr %13, i64 -16
  %160 = load <1 x double>, ptr %"\CE\B1::Complex", align 8
  %res.i468 = shufflevector <1 x double> %160, <1 x double> poison, <8 x i32> zeroinitializer
  %"\CE\B1::Complex.im_ptr119" = getelementptr inbounds i8, ptr %"\CE\B1::Complex", i64 8
  %161 = load <1 x double>, ptr %"\CE\B1::Complex.im_ptr119", align 8
  %res.i469 = shufflevector <1 x double> %161, <1 x double> poison, <8 x i32> zeroinitializer
  %162 = fneg <8 x double> %res.i469
  br label %L521

L521:                                             ; preds = %L521, %L521.lr.ph
  %value_phi117654 = phi i64 [ %value_phi111.lcssa, %L521.lr.ph ], [ %168, %L521 ]
  %163 = shl i64 %value_phi117654, 4
  %gep682 = getelementptr i8, ptr %invariant.gep681, i64 %163
  %res.i465 = load <16 x double>, ptr %gep682, align 8
  %res.i466 = shufflevector <16 x double> %res.i465, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i467 = shufflevector <16 x double> %res.i465, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %164 = fmul <8 x double> %res.i467, %162
  %165 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i468, <8 x double> %res.i466, <8 x double> %164)
  %166 = fmul <8 x double> %res.i466, %res.i469
  %167 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i468, <8 x double> %res.i467, <8 x double> %166)
  %res.i470 = shufflevector <8 x double> %165, <8 x double> %167, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  store <16 x double> %res.i470, ptr %gep682, align 8
  %168 = add i64 %value_phi117654, 8
  %169 = add i64 %value_phi117654, 15
  %.not581 = icmp sgt i64 %169, %"m::Int64"
  br i1 %.not581, label %L552, label %L521

L552:                                             ; preds = %L521, %L516.preheader
  %value_phi117.lcssa = phi i64 [ %value_phi111.lcssa, %L516.preheader ], [ %168, %L521 ]
  %170 = sub i64 %21, %value_phi117.lcssa
  %171 = icmp slt i64 %170, 4
  br i1 %171, label %L586, label %L556

L556:                                             ; preds = %L552
  %172 = shl i64 %value_phi117.lcssa, 4
  %173 = getelementptr i8, ptr %13, i64 %172
  %174 = getelementptr i8, ptr %173, i64 -16
  %res.i471 = load <8 x double>, ptr %174, align 8
  %res.i472 = shufflevector <8 x double> %res.i471, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i473 = shufflevector <8 x double> %res.i471, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %175 = load <1 x double>, ptr %"\CE\B1::Complex", align 8
  %res.i474 = shufflevector <1 x double> %175, <1 x double> poison, <4 x i32> zeroinitializer
  %"\CE\B1::Complex.im_ptr121" = getelementptr inbounds i8, ptr %"\CE\B1::Complex", i64 8
  %176 = load <1 x double>, ptr %"\CE\B1::Complex.im_ptr121", align 8
  %res.i475 = shufflevector <1 x double> %176, <1 x double> poison, <4 x i32> zeroinitializer
  %177 = fneg <4 x double> %res.i475
  %178 = fmul <4 x double> %res.i473, %177
  %179 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i474, <4 x double> %res.i472, <4 x double> %178)
  %180 = fmul <4 x double> %res.i472, %res.i475
  %181 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i474, <4 x double> %res.i473, <4 x double> %180)
  %res.i476 = shufflevector <4 x double> %179, <4 x double> %181, <8 x i32> <i32 0, i32 4, i32 1, i32 5, i32 2, i32 6, i32 3, i32 7>
  store <8 x double> %res.i476, ptr %174, align 8
  %182 = add i64 %value_phi117.lcssa, 4
  %183 = sub i64 %"m::Int64", %value_phi117.lcssa
  %.pre730 = add i64 %183, -3
  br label %L586

L586:                                             ; preds = %L556, %L552
  %.pre-phi731 = phi i64 [ %170, %L552 ], [ %.pre730, %L556 ]
  %value_phi122 = phi i64 [ %value_phi117.lcssa, %L552 ], [ %182, %L556 ]
  %184 = icmp slt i64 %.pre-phi731, 2
  br i1 %184, label %L621, label %L591

L591:                                             ; preds = %L586
  %185 = shl i64 %value_phi122, 4
  %186 = getelementptr i8, ptr %13, i64 %185
  %187 = getelementptr i8, ptr %186, i64 -16
  %res.i477 = load <4 x double>, ptr %187, align 8
  %res.i478 = shufflevector <4 x double> %res.i477, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i479 = shufflevector <4 x double> %res.i477, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %188 = load <2 x double>, ptr %"\CE\B1::Complex", align 8
  %res.i480 = shufflevector <2 x double> %188, <2 x double> poison, <2 x i32> zeroinitializer
  %bc = bitcast <2 x double> %188 to <2 x i64>
  %189 = extractelement <2 x i64> %bc, i64 1
  %190 = bitcast i64 %189 to <1 x double>
  %res.i481 = shufflevector <1 x double> %190, <1 x double> poison, <2 x i32> zeroinitializer
  %191 = fneg <2 x double> %res.i481
  %192 = fmul <2 x double> %res.i479, %191
  %193 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i480, <2 x double> %res.i478, <2 x double> %192)
  %194 = fmul <2 x double> %res.i478, %res.i481
  %195 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i480, <2 x double> %res.i479, <2 x double> %194)
  %res.i482 = shufflevector <2 x double> %193, <2 x double> %195, <4 x i32> <i32 0, i32 2, i32 1, i32 3>
  store <4 x double> %res.i482, ptr %187, align 8
  %196 = add i64 %value_phi122, 2
  br label %L621

L621:                                             ; preds = %L591, %L586
  %value_phi125 = phi i64 [ %196, %L591 ], [ %value_phi122, %L586 ]
  %197 = sub i64 %"m::Int64", %value_phi125
  %198 = icmp ugt i64 %197, 9223372036854775806
  br i1 %198, label %L1569, label %L674

L674:                                             ; preds = %L621
  %199 = getelementptr [2 x double], ptr %13, i64 %value_phi125
  %200 = getelementptr [2 x double], ptr %199, i64 -1
  %"\CE\B1::Complex.im_ptr130" = getelementptr inbounds i8, ptr %"\CE\B1::Complex", i64 8
  %"\CE\B1::Complex.im_ptr130.unbox" = load double, ptr %"\CE\B1::Complex.im_ptr130", align 8
  %201 = fneg double %"\CE\B1::Complex.im_ptr130.unbox"
  %202 = load <2 x double>, ptr %"\CE\B1::Complex", align 8
  %pointerset_idx141 = shl i64 %value_phi125, 4
  %203 = getelementptr i8, ptr %13, i64 %pointerset_idx141
  %pointerset_ptr143 = getelementptr i8, ptr %203, i64 -16
  %204 = load <2 x double>, ptr %200, align 1
  %205 = insertelement <2 x double> poison, double %"\CE\B1::Complex.im_ptr130.unbox", i64 0
  %206 = insertelement <2 x double> %205, double %201, i64 1
  %207 = fmul <2 x double> %204, %206
  %208 = shufflevector <2 x double> %207, <2 x double> poison, <2 x i32> <i32 1, i32 0>
  %209 = shufflevector <2 x double> %202, <2 x double> poison, <2 x i32> zeroinitializer
  %210 = call <2 x double> @llvm.fma.v2f64(<2 x double> %209, <2 x double> %204, <2 x double> %208)
  store <2 x double> %210, ptr %pointerset_ptr143, align 1
  br label %L1569

L688:                                             ; preds = %L23, %L11
  %211 = load ptr, ptr %"x::Array", align 8
  %212 = load ptr, ptr %"y::Array", align 8
  %.not582656 = icmp slt i64 %"m::Int64", 32
  br i1 %.not582656, label %L924.preheader, label %L704.lr.ph

L704.lr.ph:                                       ; preds = %L688
  %".n::Int64" = call i64 @llvm.smax.i64(i64 %"n::Int64", i64 0)
  %213 = icmp slt i64 %"n::Int64", 1
  %"\CE\B2::Complex.im_ptr204" = getelementptr inbounds i8, ptr %"\CE\B2::Complex", i64 8
  %invariant.gep691 = getelementptr i8, ptr %212, i64 -16
  %"\CE\B1::Complex.im_ptr208" = getelementptr inbounds i8, ptr %"\CE\B1::Complex", i64 8
  br label %L704

L924.preheader:                                   ; preds = %L921, %L688
  %value_phi156.lcssa = phi i64 [ 1, %L688 ], [ %276, %L921 ]
  %214 = add i64 %value_phi156.lcssa, 15
  %.not588659 = icmp sgt i64 %214, %"m::Int64"
  br i1 %.not588659, label %L1097.preheader, label %L929.lr.ph

L929.lr.ph:                                       ; preds = %L924.preheader
  %".n::Int64422" = call i64 @llvm.smax.i64(i64 %"n::Int64", i64 0)
  %215 = icmp slt i64 %"n::Int64", 1
  %"\CE\B2::Complex.im_ptr253" = getelementptr inbounds i8, ptr %"\CE\B2::Complex", i64 8
  %invariant.gep699 = getelementptr i8, ptr %212, i64 -16
  %"\CE\B1::Complex.im_ptr257" = getelementptr inbounds i8, ptr %"\CE\B1::Complex", i64 8
  br label %L929

L704:                                             ; preds = %L921, %L704.lr.ph
  %value_phi156657 = phi i64 [ 1, %L704.lr.ph ], [ %276, %L921 ]
  br i1 %213, label %L846, label %L738.preheader

L738.preheader:                                   ; preds = %L704
  %216 = add i64 %value_phi156657, 1152921504606846975
  %217 = add nuw nsw i64 %value_phi156657, 7
  %218 = add nuw nsw i64 %value_phi156657, 15
  %219 = add nuw nsw i64 %value_phi156657, 23
  br label %L738

L738:                                             ; preds = %L738, %L738.preheader
  %value_phi169 = phi i64 [ %258, %L738 ], [ 1, %L738.preheader ]
  %value_phi171 = phi <8 x double> [ %233, %L738 ], [ zeroinitializer, %L738.preheader ]
  %value_phi172 = phi <8 x double> [ %241, %L738 ], [ zeroinitializer, %L738.preheader ]
  %value_phi173 = phi <8 x double> [ %249, %L738 ], [ zeroinitializer, %L738.preheader ]
  %value_phi174 = phi <8 x double> [ %257, %L738 ], [ zeroinitializer, %L738.preheader ]
  %value_phi175 = phi <8 x double> [ %231, %L738 ], [ zeroinitializer, %L738.preheader ]
  %value_phi176 = phi <8 x double> [ %239, %L738 ], [ zeroinitializer, %L738.preheader ]
  %value_phi177 = phi <8 x double> [ %247, %L738 ], [ zeroinitializer, %L738.preheader ]
  %value_phi178 = phi <8 x double> [ %255, %L738 ], [ zeroinitializer, %L738.preheader ]
  %220 = getelementptr [2 x double], ptr %211, i64 %value_phi169
  %221 = getelementptr [2 x double], ptr %220, i64 -1
  %pointerref180.sroa.0.0.copyload = load double, ptr %221, align 1
  %pointerref180.sroa.2.0..sroa_idx = getelementptr [2 x double], ptr %220, i64 -1, i64 1
  %pointerref180.sroa.2.0.copyload = load double, ptr %pointerref180.sroa.2.0..sroa_idx, align 1
  %222 = insertelement <8 x double> poison, double %pointerref180.sroa.0.0.copyload, i64 0
  %res.i483 = shufflevector <8 x double> %222, <8 x double> poison, <8 x i32> zeroinitializer
  %223 = insertelement <8 x double> poison, double %pointerref180.sroa.2.0.copyload, i64 0
  %res.i484 = shufflevector <8 x double> %223, <8 x double> poison, <8 x i32> zeroinitializer
  %224 = add nuw i64 %value_phi169, 1152921504606846975
  %225 = mul i64 %224, %"A::Array.size.sroa.0.0.copyload"
  %226 = add i64 %216, %225
  %227 = shl i64 %226, 4
  %228 = getelementptr i8, ptr %6, i64 %227
  %res.i485 = load <16 x double>, ptr %228, align 8
  %res.i486 = shufflevector <16 x double> %res.i485, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i487 = shufflevector <16 x double> %res.i485, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %229 = fneg <8 x double> %res.i487
  %230 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i486, <8 x double> %res.i483, <8 x double> %value_phi175)
  %231 = call <8 x double> @llvm.fma.v8f64(<8 x double> %229, <8 x double> %res.i484, <8 x double> %230)
  %232 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i486, <8 x double> %res.i484, <8 x double> %value_phi171)
  %233 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i487, <8 x double> %res.i483, <8 x double> %232)
  %234 = add i64 %217, %225
  %235 = shl i64 %234, 4
  %236 = getelementptr i8, ptr %6, i64 %235
  %res.i488 = load <16 x double>, ptr %236, align 8
  %res.i489 = shufflevector <16 x double> %res.i488, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i490 = shufflevector <16 x double> %res.i488, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %237 = fneg <8 x double> %res.i490
  %238 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i489, <8 x double> %res.i483, <8 x double> %value_phi176)
  %239 = call <8 x double> @llvm.fma.v8f64(<8 x double> %237, <8 x double> %res.i484, <8 x double> %238)
  %240 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i489, <8 x double> %res.i484, <8 x double> %value_phi172)
  %241 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i490, <8 x double> %res.i483, <8 x double> %240)
  %242 = add i64 %218, %225
  %243 = shl i64 %242, 4
  %244 = getelementptr i8, ptr %6, i64 %243
  %res.i491 = load <16 x double>, ptr %244, align 8
  %res.i492 = shufflevector <16 x double> %res.i491, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i493 = shufflevector <16 x double> %res.i491, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %245 = fneg <8 x double> %res.i493
  %246 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i492, <8 x double> %res.i483, <8 x double> %value_phi177)
  %247 = call <8 x double> @llvm.fma.v8f64(<8 x double> %245, <8 x double> %res.i484, <8 x double> %246)
  %248 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i492, <8 x double> %res.i484, <8 x double> %value_phi173)
  %249 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i493, <8 x double> %res.i483, <8 x double> %248)
  %250 = add i64 %219, %225
  %251 = shl i64 %250, 4
  %252 = getelementptr i8, ptr %6, i64 %251
  %res.i494 = load <16 x double>, ptr %252, align 8
  %res.i495 = shufflevector <16 x double> %res.i494, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i496 = shufflevector <16 x double> %res.i494, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %253 = fneg <8 x double> %res.i496
  %254 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i495, <8 x double> %res.i483, <8 x double> %value_phi178)
  %255 = call <8 x double> @llvm.fma.v8f64(<8 x double> %253, <8 x double> %res.i484, <8 x double> %254)
  %256 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i495, <8 x double> %res.i484, <8 x double> %value_phi174)
  %257 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i496, <8 x double> %res.i483, <8 x double> %256)
  %.not583.not = icmp eq i64 %value_phi169, %".n::Int64"
  %258 = add nuw i64 %value_phi169, 1
  br i1 %.not583.not, label %L846, label %L738

L846:                                             ; preds = %L738, %L704
  %.sroa.0714.0 = phi <8 x double> [ zeroinitializer, %L704 ], [ %233, %L738 ]
  %.sroa.6716.0 = phi <8 x double> [ zeroinitializer, %L704 ], [ %241, %L738 ]
  %.sroa.7.0 = phi <8 x double> [ zeroinitializer, %L704 ], [ %249, %L738 ]
  %.sroa.8.0 = phi <8 x double> [ zeroinitializer, %L704 ], [ %257, %L738 ]
  %.sroa.0720.0 = phi <8 x double> [ zeroinitializer, %L704 ], [ %231, %L738 ]
  %.sroa.6722.0 = phi <8 x double> [ zeroinitializer, %L704 ], [ %239, %L738 ]
  %.sroa.7724.0 = phi <8 x double> [ zeroinitializer, %L704 ], [ %247, %L738 ]
  %.sroa.8726.0 = phi <8 x double> [ zeroinitializer, %L704 ], [ %255, %L738 ]
  store <8 x double> %.sroa.0714.0, ptr %0, align 16
  %.sroa.6716.0..sroa_idx = getelementptr inbounds i8, ptr %0, i64 64
  store <8 x double> %.sroa.6716.0, ptr %.sroa.6716.0..sroa_idx, align 16
  %.sroa.7.0..sroa_idx = getelementptr inbounds i8, ptr %0, i64 128
  store <8 x double> %.sroa.7.0, ptr %.sroa.7.0..sroa_idx, align 16
  %.sroa.8.0..sroa_idx = getelementptr inbounds i8, ptr %0, i64 192
  store <8 x double> %.sroa.8.0, ptr %.sroa.8.0..sroa_idx, align 16
  store <8 x double> %.sroa.0720.0, ptr %1, align 16
  %.sroa.6722.0..sroa_idx = getelementptr inbounds i8, ptr %1, i64 64
  store <8 x double> %.sroa.6722.0, ptr %.sroa.6722.0..sroa_idx, align 16
  %.sroa.7724.0..sroa_idx = getelementptr inbounds i8, ptr %1, i64 128
  store <8 x double> %.sroa.7724.0, ptr %.sroa.7724.0..sroa_idx, align 16
  %.sroa.8726.0..sroa_idx = getelementptr inbounds i8, ptr %1, i64 192
  store <8 x double> %.sroa.8726.0, ptr %.sroa.8726.0..sroa_idx, align 16
  %"\CE\B2::Complex.unbox203" = load double, ptr %"\CE\B2::Complex", align 8
  %259 = fcmp une double %"\CE\B2::Complex.unbox203", 0.000000e+00
  %"\CE\B2::Complex.im_ptr204.unbox" = load double, ptr %"\CE\B2::Complex.im_ptr204", align 8
  %260 = fcmp une double %"\CE\B2::Complex.im_ptr204.unbox", 0.000000e+00
  %.not586 = or i1 %259, %260
  %261 = insertelement <8 x double> poison, double %"\CE\B2::Complex.unbox203", i64 0
  %res.i503 = shufflevector <8 x double> %261, <8 x double> poison, <8 x i32> zeroinitializer
  %262 = insertelement <8 x double> poison, double %"\CE\B2::Complex.im_ptr204.unbox", i64 0
  %res.i504 = shufflevector <8 x double> %262, <8 x double> poison, <8 x i32> zeroinitializer
  %263 = fneg <8 x double> %res.i504
  %264 = load <1 x double>, ptr %"\CE\B1::Complex", align 8
  %res.i497 = shufflevector <1 x double> %264, <1 x double> poison, <8 x i32> zeroinitializer
  %265 = load <1 x double>, ptr %"\CE\B1::Complex.im_ptr208", align 8
  %res.i498 = shufflevector <1 x double> %265, <1 x double> poison, <8 x i32> zeroinitializer
  %266 = fneg <8 x double> %res.i498
  br label %pass202

L865:                                             ; preds = %pass202
  %gep692 = getelementptr i8, ptr %invariant.gep691, i64 %498
  %res.i500 = load <16 x double>, ptr %gep692, align 8
  %res.i501 = shufflevector <16 x double> %res.i500, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i502 = shufflevector <16 x double> %res.i500, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %267 = fmul <8 x double> %res.i501, %res.i503
  %268 = call <8 x double> @llvm.fma.v8f64(<8 x double> %263, <8 x double> %res.i502, <8 x double> %267)
  %269 = fmul <8 x double> %res.i502, %res.i503
  %270 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i504, <8 x double> %res.i501, <8 x double> %269)
  br label %L884

L884:                                             ; preds = %pass202, %L865
  %value_phi205 = phi <8 x double> [ %268, %L865 ], [ <double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00>, %pass202 ]
  %value_phi206 = phi <8 x double> [ %270, %L865 ], [ <double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00>, %pass202 ]
  %.unbox209 = load <8 x double>, ptr %494, align 16
  %271 = call <8 x double> @llvm.fma.v8f64(<8 x double> %266, <8 x double> %.unbox209, <8 x double> %value_phi205)
  %.unbox210 = load <8 x double>, ptr %493, align 16
  %272 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i497, <8 x double> %.unbox210, <8 x double> %271)
  %273 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i498, <8 x double> %.unbox210, <8 x double> %value_phi206)
  %274 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i497, <8 x double> %.unbox209, <8 x double> %273)
  %res.i499 = shufflevector <8 x double> %272, <8 x double> %274, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  %gep694 = getelementptr i8, ptr %invariant.gep691, i64 %498
  store <16 x double> %res.i499, ptr %gep694, align 8
  %.not587.not = icmp eq i64 %value_phi193, 4
  %275 = add nuw nsw i64 %value_phi193, 1
  br i1 %.not587.not, label %L921, label %pass202

L921:                                             ; preds = %L884
  %276 = add i64 %value_phi156657, 32
  %277 = add i64 %value_phi156657, 63
  %.not582 = icmp sgt i64 %277, %"m::Int64"
  br i1 %.not582, label %L924.preheader, label %L704

L1097.preheader:                                  ; preds = %L1094, %L924.preheader
  %value_phi218.lcssa = phi i64 [ %value_phi156.lcssa, %L924.preheader ], [ %330, %L1094 ]
  %278 = add i64 %value_phi218.lcssa, 7
  %.not594662 = icmp sgt i64 %278, %"m::Int64"
  br i1 %.not594662, label %L1216, label %L1102.lr.ph

L1102.lr.ph:                                      ; preds = %L1097.preheader
  %".n::Int64425" = call i64 @llvm.smax.i64(i64 %"n::Int64", i64 0)
  %279 = icmp slt i64 %"n::Int64", 1
  %"\CE\B2::Complex.unbox285" = load double, ptr %"\CE\B2::Complex", align 8
  %280 = fcmp une double %"\CE\B2::Complex.unbox285", 0.000000e+00
  %"\CE\B2::Complex.im_ptr286" = getelementptr inbounds i8, ptr %"\CE\B2::Complex", i64 8
  %"\CE\B2::Complex.im_ptr286.unbox" = load double, ptr %"\CE\B2::Complex.im_ptr286", align 8
  %281 = fcmp une double %"\CE\B2::Complex.im_ptr286.unbox", 0.000000e+00
  %.not598 = or i1 %280, %281
  %invariant.gep703 = getelementptr i8, ptr %212, i64 -16
  %282 = insertelement <8 x double> poison, double %"\CE\B2::Complex.unbox285", i64 0
  %res.i532 = shufflevector <8 x double> %282, <8 x double> poison, <8 x i32> zeroinitializer
  %283 = insertelement <8 x double> poison, double %"\CE\B2::Complex.im_ptr286.unbox", i64 0
  %res.i533 = shufflevector <8 x double> %283, <8 x double> poison, <8 x i32> zeroinitializer
  %284 = fneg <8 x double> %res.i533
  %285 = load <1 x double>, ptr %"\CE\B1::Complex", align 8
  %res.i526 = shufflevector <1 x double> %285, <1 x double> poison, <8 x i32> zeroinitializer
  %"\CE\B1::Complex.im_ptr290" = getelementptr inbounds i8, ptr %"\CE\B1::Complex", i64 8
  %286 = load <1 x double>, ptr %"\CE\B1::Complex.im_ptr290", align 8
  %res.i527 = shufflevector <1 x double> %286, <1 x double> poison, <8 x i32> zeroinitializer
  %287 = fneg <8 x double> %res.i527
  br label %L1102

L929:                                             ; preds = %L1094, %L929.lr.ph
  %value_phi218660 = phi i64 [ %value_phi156.lcssa, %L929.lr.ph ], [ %330, %L1094 ]
  br i1 %215, label %L1019, label %L955.preheader

L955.preheader:                                   ; preds = %L929
  %288 = add i64 %value_phi218660, 1152921504606846975
  %289 = add i64 %value_phi218660, 7
  br label %L955

L955:                                             ; preds = %L955, %L955.preheader
  %value_phi227 = phi i64 [ %312, %L955 ], [ 1, %L955.preheader ]
  %value_phi229 = phi <8 x double> [ %303, %L955 ], [ zeroinitializer, %L955.preheader ]
  %value_phi230 = phi <8 x double> [ %311, %L955 ], [ zeroinitializer, %L955.preheader ]
  %value_phi231 = phi <8 x double> [ %301, %L955 ], [ zeroinitializer, %L955.preheader ]
  %value_phi232 = phi <8 x double> [ %309, %L955 ], [ zeroinitializer, %L955.preheader ]
  %290 = getelementptr [2 x double], ptr %211, i64 %value_phi227
  %291 = getelementptr [2 x double], ptr %290, i64 -1
  %pointerref234.sroa.0.0.copyload = load double, ptr %291, align 1
  %pointerref234.sroa.2.0..sroa_idx = getelementptr [2 x double], ptr %290, i64 -1, i64 1
  %pointerref234.sroa.2.0.copyload = load double, ptr %pointerref234.sroa.2.0..sroa_idx, align 1
  %292 = insertelement <8 x double> poison, double %pointerref234.sroa.0.0.copyload, i64 0
  %res.i505 = shufflevector <8 x double> %292, <8 x double> poison, <8 x i32> zeroinitializer
  %293 = insertelement <8 x double> poison, double %pointerref234.sroa.2.0.copyload, i64 0
  %res.i506 = shufflevector <8 x double> %293, <8 x double> poison, <8 x i32> zeroinitializer
  %294 = add nuw i64 %value_phi227, 1152921504606846975
  %295 = mul i64 %294, %"A::Array.size.sroa.0.0.copyload"
  %296 = add i64 %288, %295
  %297 = shl i64 %296, 4
  %298 = getelementptr i8, ptr %6, i64 %297
  %res.i507 = load <16 x double>, ptr %298, align 8
  %res.i508 = shufflevector <16 x double> %res.i507, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i509 = shufflevector <16 x double> %res.i507, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %299 = fneg <8 x double> %res.i509
  %300 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i508, <8 x double> %res.i505, <8 x double> %value_phi231)
  %301 = call <8 x double> @llvm.fma.v8f64(<8 x double> %299, <8 x double> %res.i506, <8 x double> %300)
  %302 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i508, <8 x double> %res.i506, <8 x double> %value_phi229)
  %303 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i509, <8 x double> %res.i505, <8 x double> %302)
  %304 = add i64 %289, %295
  %305 = shl i64 %304, 4
  %306 = getelementptr i8, ptr %6, i64 %305
  %res.i510 = load <16 x double>, ptr %306, align 8
  %res.i511 = shufflevector <16 x double> %res.i510, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i512 = shufflevector <16 x double> %res.i510, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %307 = fneg <8 x double> %res.i512
  %308 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i511, <8 x double> %res.i505, <8 x double> %value_phi232)
  %309 = call <8 x double> @llvm.fma.v8f64(<8 x double> %307, <8 x double> %res.i506, <8 x double> %308)
  %310 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i511, <8 x double> %res.i506, <8 x double> %value_phi230)
  %311 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i512, <8 x double> %res.i505, <8 x double> %310)
  %.not589.not = icmp eq i64 %value_phi227, %".n::Int64422"
  %312 = add nuw i64 %value_phi227, 1
  br i1 %.not589.not, label %L1019, label %L955

L1019:                                            ; preds = %L955, %L929
  %.sroa.6712.0 = phi <8 x double> [ zeroinitializer, %L929 ], [ %309, %L955 ]
  %.sroa.0710.0 = phi <8 x double> [ zeroinitializer, %L929 ], [ %301, %L955 ]
  %.sroa.6.0 = phi <8 x double> [ zeroinitializer, %L929 ], [ %311, %L955 ]
  %.sroa.0.0 = phi <8 x double> [ zeroinitializer, %L929 ], [ %303, %L955 ]
  store <8 x double> %.sroa.0.0, ptr %2, align 16
  %.sroa.6.0..sroa_idx = getelementptr inbounds i8, ptr %2, i64 64
  store <8 x double> %.sroa.6.0, ptr %.sroa.6.0..sroa_idx, align 16
  store <8 x double> %.sroa.0710.0, ptr %3, align 16
  %.sroa.6712.0..sroa_idx = getelementptr inbounds i8, ptr %3, i64 64
  store <8 x double> %.sroa.6712.0, ptr %.sroa.6712.0..sroa_idx, align 16
  %"\CE\B2::Complex.unbox252" = load double, ptr %"\CE\B2::Complex", align 8
  %313 = fcmp une double %"\CE\B2::Complex.unbox252", 0.000000e+00
  %"\CE\B2::Complex.im_ptr253.unbox" = load double, ptr %"\CE\B2::Complex.im_ptr253", align 8
  %314 = fcmp une double %"\CE\B2::Complex.im_ptr253.unbox", 0.000000e+00
  %.not592 = or i1 %313, %314
  %315 = insertelement <8 x double> poison, double %"\CE\B2::Complex.unbox252", i64 0
  %res.i519 = shufflevector <8 x double> %315, <8 x double> poison, <8 x i32> zeroinitializer
  %316 = insertelement <8 x double> poison, double %"\CE\B2::Complex.im_ptr253.unbox", i64 0
  %res.i520 = shufflevector <8 x double> %316, <8 x double> poison, <8 x i32> zeroinitializer
  %317 = fneg <8 x double> %res.i520
  %318 = load <1 x double>, ptr %"\CE\B1::Complex", align 8
  %res.i513 = shufflevector <1 x double> %318, <1 x double> poison, <8 x i32> zeroinitializer
  %319 = load <1 x double>, ptr %"\CE\B1::Complex.im_ptr257", align 8
  %res.i514 = shufflevector <1 x double> %319, <1 x double> poison, <8 x i32> zeroinitializer
  %320 = fneg <8 x double> %res.i514
  br label %pass251

L1038:                                            ; preds = %pass251
  %gep700 = getelementptr i8, ptr %invariant.gep699, i64 %505
  %res.i516 = load <16 x double>, ptr %gep700, align 8
  %res.i517 = shufflevector <16 x double> %res.i516, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i518 = shufflevector <16 x double> %res.i516, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %321 = fmul <8 x double> %res.i517, %res.i519
  %322 = call <8 x double> @llvm.fma.v8f64(<8 x double> %317, <8 x double> %res.i518, <8 x double> %321)
  %323 = fmul <8 x double> %res.i518, %res.i519
  %324 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i520, <8 x double> %res.i517, <8 x double> %323)
  br label %L1057

L1057:                                            ; preds = %pass251, %L1038
  %value_phi254 = phi <8 x double> [ %322, %L1038 ], [ <double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00>, %pass251 ]
  %value_phi255 = phi <8 x double> [ %324, %L1038 ], [ <double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00>, %pass251 ]
  %.unbox258 = load <8 x double>, ptr %501, align 16
  %325 = call <8 x double> @llvm.fma.v8f64(<8 x double> %320, <8 x double> %.unbox258, <8 x double> %value_phi254)
  %.unbox259 = load <8 x double>, ptr %500, align 16
  %326 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i513, <8 x double> %.unbox259, <8 x double> %325)
  %327 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i514, <8 x double> %.unbox259, <8 x double> %value_phi255)
  %328 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i513, <8 x double> %.unbox258, <8 x double> %327)
  %res.i515 = shufflevector <8 x double> %326, <8 x double> %328, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  %gep702 = getelementptr i8, ptr %invariant.gep699, i64 %505
  store <16 x double> %res.i515, ptr %gep702, align 8
  %.not593.not = icmp eq i64 %value_phi243, 2
  %329 = add nuw nsw i64 %value_phi243, 1
  br i1 %.not593.not, label %L1094, label %pass251

L1094:                                            ; preds = %L1057
  %330 = add i64 %value_phi218660, 16
  %331 = add i64 %value_phi218660, 31
  %.not588 = icmp sgt i64 %331, %"m::Int64"
  br i1 %.not588, label %L1097.preheader, label %L929

L1102:                                            ; preds = %L1190, %L1102.lr.ph
  %value_phi267663 = phi i64 [ %value_phi218.lcssa, %L1102.lr.ph ], [ %357, %L1190 ]
  br i1 %279, label %L1158, label %L1120.preheader

L1120.preheader:                                  ; preds = %L1102
  %332 = add i64 %value_phi267663, 1152921504606846975
  br label %L1120

L1120:                                            ; preds = %L1120, %L1120.preheader
  %value_phi272 = phi i64 [ %347, %L1120 ], [ 1, %L1120.preheader ]
  %value_phi274 = phi <8 x double> [ %346, %L1120 ], [ zeroinitializer, %L1120.preheader ]
  %value_phi275 = phi <8 x double> [ %344, %L1120 ], [ zeroinitializer, %L1120.preheader ]
  %333 = getelementptr [2 x double], ptr %211, i64 %value_phi272
  %334 = getelementptr [2 x double], ptr %333, i64 -1
  %pointerref277.sroa.0.0.copyload = load double, ptr %334, align 1
  %pointerref277.sroa.2.0..sroa_idx = getelementptr [2 x double], ptr %333, i64 -1, i64 1
  %pointerref277.sroa.2.0.copyload = load double, ptr %pointerref277.sroa.2.0..sroa_idx, align 1
  %335 = insertelement <8 x double> poison, double %pointerref277.sroa.0.0.copyload, i64 0
  %res.i521 = shufflevector <8 x double> %335, <8 x double> poison, <8 x i32> zeroinitializer
  %336 = insertelement <8 x double> poison, double %pointerref277.sroa.2.0.copyload, i64 0
  %res.i522 = shufflevector <8 x double> %336, <8 x double> poison, <8 x i32> zeroinitializer
  %337 = add nuw i64 %value_phi272, 1152921504606846975
  %338 = mul i64 %337, %"A::Array.size.sroa.0.0.copyload"
  %339 = add i64 %332, %338
  %340 = shl i64 %339, 4
  %341 = getelementptr i8, ptr %6, i64 %340
  %res.i523 = load <16 x double>, ptr %341, align 8
  %res.i524 = shufflevector <16 x double> %res.i523, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i525 = shufflevector <16 x double> %res.i523, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %342 = fneg <8 x double> %res.i525
  %343 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i524, <8 x double> %res.i521, <8 x double> %value_phi275)
  %344 = call <8 x double> @llvm.fma.v8f64(<8 x double> %342, <8 x double> %res.i522, <8 x double> %343)
  %345 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i524, <8 x double> %res.i522, <8 x double> %value_phi274)
  %346 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i525, <8 x double> %res.i521, <8 x double> %345)
  %.not595.not = icmp eq i64 %value_phi272, %".n::Int64425"
  %347 = add nuw i64 %value_phi272, 1
  br i1 %.not595.not, label %L1158, label %L1120

L1158:                                            ; preds = %L1120, %L1102
  %value_phi281 = phi <8 x double> [ zeroinitializer, %L1102 ], [ %346, %L1120 ]
  %value_phi283 = phi <8 x double> [ zeroinitializer, %L1102 ], [ %344, %L1120 ]
  %348 = shl i64 %value_phi267663, 4
  br i1 %.not598, label %L1171, label %L1190

L1171:                                            ; preds = %L1158
  %gep704 = getelementptr i8, ptr %invariant.gep703, i64 %348
  %res.i529 = load <16 x double>, ptr %gep704, align 8
  %res.i530 = shufflevector <16 x double> %res.i529, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i531 = shufflevector <16 x double> %res.i529, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %349 = fmul <8 x double> %res.i530, %res.i532
  %350 = call <8 x double> @llvm.fma.v8f64(<8 x double> %284, <8 x double> %res.i531, <8 x double> %349)
  %351 = fmul <8 x double> %res.i531, %res.i532
  %352 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i533, <8 x double> %res.i530, <8 x double> %351)
  br label %L1190

L1190:                                            ; preds = %L1171, %L1158
  %value_phi287 = phi <8 x double> [ %350, %L1171 ], [ <double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00>, %L1158 ]
  %value_phi288 = phi <8 x double> [ %352, %L1171 ], [ <double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00>, %L1158 ]
  %353 = call <8 x double> @llvm.fma.v8f64(<8 x double> %287, <8 x double> %value_phi281, <8 x double> %value_phi287)
  %354 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i526, <8 x double> %value_phi283, <8 x double> %353)
  %355 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i527, <8 x double> %value_phi283, <8 x double> %value_phi288)
  %356 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i526, <8 x double> %value_phi281, <8 x double> %355)
  %res.i528 = shufflevector <8 x double> %354, <8 x double> %356, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  %gep706 = getelementptr i8, ptr %invariant.gep703, i64 %348
  store <16 x double> %res.i528, ptr %gep706, align 8
  %357 = add i64 %value_phi267663, 8
  %358 = add i64 %value_phi267663, 15
  %.not594 = icmp sgt i64 %358, %"m::Int64"
  br i1 %.not594, label %L1216, label %L1102

L1216:                                            ; preds = %L1190, %L1097.preheader
  %value_phi267.lcssa = phi i64 [ %value_phi218.lcssa, %L1097.preheader ], [ %357, %L1190 ]
  %359 = add i64 %value_phi267.lcssa, 3
  %.not599 = icmp sgt i64 %359, %"m::Int64"
  br i1 %.not599, label %L1331, label %L1220

L1220:                                            ; preds = %L1216
  %".n::Int64426" = call i64 @llvm.smax.i64(i64 %"n::Int64", i64 0)
  %360 = icmp slt i64 %"n::Int64", 1
  br i1 %360, label %L1276, label %L1238.preheader

L1238.preheader:                                  ; preds = %L1220
  %361 = add i64 %value_phi267.lcssa, 1152921504606846975
  br label %L1238

L1238:                                            ; preds = %L1238, %L1238.preheader
  %value_phi297 = phi i64 [ %376, %L1238 ], [ 1, %L1238.preheader ]
  %value_phi299 = phi <4 x double> [ %375, %L1238 ], [ zeroinitializer, %L1238.preheader ]
  %value_phi300 = phi <4 x double> [ %373, %L1238 ], [ zeroinitializer, %L1238.preheader ]
  %362 = getelementptr [2 x double], ptr %211, i64 %value_phi297
  %363 = getelementptr [2 x double], ptr %362, i64 -1
  %pointerref302.sroa.0.0.copyload = load double, ptr %363, align 1
  %pointerref302.sroa.2.0..sroa_idx = getelementptr [2 x double], ptr %362, i64 -1, i64 1
  %pointerref302.sroa.2.0.copyload = load double, ptr %pointerref302.sroa.2.0..sroa_idx, align 1
  %364 = insertelement <4 x double> poison, double %pointerref302.sroa.0.0.copyload, i64 0
  %res.i534 = shufflevector <4 x double> %364, <4 x double> poison, <4 x i32> zeroinitializer
  %365 = insertelement <4 x double> poison, double %pointerref302.sroa.2.0.copyload, i64 0
  %res.i535 = shufflevector <4 x double> %365, <4 x double> poison, <4 x i32> zeroinitializer
  %366 = add nuw i64 %value_phi297, 1152921504606846975
  %367 = mul i64 %366, %"A::Array.size.sroa.0.0.copyload"
  %368 = add i64 %361, %367
  %369 = shl i64 %368, 4
  %370 = getelementptr i8, ptr %6, i64 %369
  %res.i536 = load <8 x double>, ptr %370, align 8
  %res.i537 = shufflevector <8 x double> %res.i536, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i538 = shufflevector <8 x double> %res.i536, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %371 = fneg <4 x double> %res.i538
  %372 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i537, <4 x double> %res.i534, <4 x double> %value_phi300)
  %373 = call <4 x double> @llvm.fma.v4f64(<4 x double> %371, <4 x double> %res.i535, <4 x double> %372)
  %374 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i537, <4 x double> %res.i535, <4 x double> %value_phi299)
  %375 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i538, <4 x double> %res.i534, <4 x double> %374)
  %.not600.not = icmp eq i64 %value_phi297, %".n::Int64426"
  %376 = add nuw i64 %value_phi297, 1
  br i1 %.not600.not, label %L1276, label %L1238

L1276:                                            ; preds = %L1238, %L1220
  %value_phi306 = phi <4 x double> [ zeroinitializer, %L1220 ], [ %375, %L1238 ]
  %value_phi308 = phi <4 x double> [ zeroinitializer, %L1220 ], [ %373, %L1238 ]
  %"\CE\B2::Complex.unbox310" = load double, ptr %"\CE\B2::Complex", align 8
  %377 = fcmp une double %"\CE\B2::Complex.unbox310", 0.000000e+00
  %"\CE\B2::Complex.im_ptr311" = getelementptr inbounds i8, ptr %"\CE\B2::Complex", i64 8
  %"\CE\B2::Complex.im_ptr311.unbox" = load double, ptr %"\CE\B2::Complex.im_ptr311", align 8
  %378 = fcmp une double %"\CE\B2::Complex.im_ptr311.unbox", 0.000000e+00
  %.not603 = or i1 %377, %378
  %379 = shl i64 %value_phi267.lcssa, 4
  br i1 %.not603, label %L1289, label %L1308

L1289:                                            ; preds = %L1276
  %380 = getelementptr i8, ptr %212, i64 %379
  %381 = getelementptr i8, ptr %380, i64 -16
  %res.i562 = load <8 x double>, ptr %381, align 8
  %res.i563 = shufflevector <8 x double> %res.i562, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i564 = shufflevector <8 x double> %res.i562, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %382 = insertelement <4 x double> poison, double %"\CE\B2::Complex.unbox310", i64 0
  %res.i565 = shufflevector <4 x double> %382, <4 x double> poison, <4 x i32> zeroinitializer
  %383 = insertelement <4 x double> poison, double %"\CE\B2::Complex.im_ptr311.unbox", i64 0
  %res.i566 = shufflevector <4 x double> %383, <4 x double> poison, <4 x i32> zeroinitializer
  %384 = fneg <4 x double> %res.i566
  %385 = fmul <4 x double> %res.i563, %res.i565
  %386 = call <4 x double> @llvm.fma.v4f64(<4 x double> %384, <4 x double> %res.i564, <4 x double> %385)
  %387 = fmul <4 x double> %res.i564, %res.i565
  %388 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i566, <4 x double> %res.i563, <4 x double> %387)
  br label %L1308

L1308:                                            ; preds = %L1289, %L1276
  %value_phi312 = phi <4 x double> [ %386, %L1289 ], [ <double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00>, %L1276 ]
  %value_phi313 = phi <4 x double> [ %388, %L1289 ], [ <double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00>, %L1276 ]
  %389 = load <1 x double>, ptr %"\CE\B1::Complex", align 8
  %res.i539 = shufflevector <1 x double> %389, <1 x double> poison, <4 x i32> zeroinitializer
  %"\CE\B1::Complex.im_ptr315" = getelementptr inbounds i8, ptr %"\CE\B1::Complex", i64 8
  %390 = load <1 x double>, ptr %"\CE\B1::Complex.im_ptr315", align 8
  %res.i540 = shufflevector <1 x double> %390, <1 x double> poison, <4 x i32> zeroinitializer
  %391 = fneg <4 x double> %res.i540
  %392 = call <4 x double> @llvm.fma.v4f64(<4 x double> %391, <4 x double> %value_phi306, <4 x double> %value_phi312)
  %393 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i539, <4 x double> %value_phi308, <4 x double> %392)
  %394 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i540, <4 x double> %value_phi308, <4 x double> %value_phi313)
  %395 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i539, <4 x double> %value_phi306, <4 x double> %394)
  %res.i541 = shufflevector <4 x double> %393, <4 x double> %395, <8 x i32> <i32 0, i32 4, i32 1, i32 5, i32 2, i32 6, i32 3, i32 7>
  %396 = getelementptr i8, ptr %212, i64 %379
  %397 = getelementptr i8, ptr %396, i64 -16
  store <8 x double> %res.i541, ptr %397, align 8
  %398 = add i64 %value_phi267.lcssa, 4
  br label %L1331

L1331:                                            ; preds = %L1308, %L1216
  %value_phi316 = phi i64 [ %398, %L1308 ], [ %value_phi267.lcssa, %L1216 ]
  %399 = add i64 %value_phi316, 1
  %.not604 = icmp sgt i64 %399, %"m::Int64"
  br i1 %.not604, label %L1447, label %L1336

L1336:                                            ; preds = %L1331
  %".n::Int64427" = call i64 @llvm.smax.i64(i64 %"n::Int64", i64 0)
  %400 = icmp slt i64 %"n::Int64", 1
  br i1 %400, label %L1392, label %L1354.preheader

L1354.preheader:                                  ; preds = %L1336
  %401 = add i64 %value_phi316, 1152921504606846975
  br label %L1354

L1354:                                            ; preds = %L1354, %L1354.preheader
  %value_phi321 = phi i64 [ %416, %L1354 ], [ 1, %L1354.preheader ]
  %value_phi323 = phi <2 x double> [ %415, %L1354 ], [ zeroinitializer, %L1354.preheader ]
  %value_phi324 = phi <2 x double> [ %413, %L1354 ], [ zeroinitializer, %L1354.preheader ]
  %402 = getelementptr [2 x double], ptr %211, i64 %value_phi321
  %403 = getelementptr [2 x double], ptr %402, i64 -1
  %pointerref326.sroa.0.0.copyload = load double, ptr %403, align 1
  %pointerref326.sroa.2.0..sroa_idx = getelementptr [2 x double], ptr %402, i64 -1, i64 1
  %pointerref326.sroa.2.0.copyload = load double, ptr %pointerref326.sroa.2.0..sroa_idx, align 1
  %404 = insertelement <2 x double> poison, double %pointerref326.sroa.0.0.copyload, i64 0
  %res.i542 = shufflevector <2 x double> %404, <2 x double> poison, <2 x i32> zeroinitializer
  %405 = insertelement <2 x double> poison, double %pointerref326.sroa.2.0.copyload, i64 0
  %res.i543 = shufflevector <2 x double> %405, <2 x double> poison, <2 x i32> zeroinitializer
  %406 = add nuw i64 %value_phi321, 1152921504606846975
  %407 = mul i64 %406, %"A::Array.size.sroa.0.0.copyload"
  %408 = add i64 %401, %407
  %409 = shl i64 %408, 4
  %410 = getelementptr i8, ptr %6, i64 %409
  %res.i544 = load <4 x double>, ptr %410, align 8
  %res.i545 = shufflevector <4 x double> %res.i544, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i546 = shufflevector <4 x double> %res.i544, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %411 = fneg <2 x double> %res.i546
  %412 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i545, <2 x double> %res.i542, <2 x double> %value_phi324)
  %413 = call <2 x double> @llvm.fma.v2f64(<2 x double> %411, <2 x double> %res.i543, <2 x double> %412)
  %414 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i545, <2 x double> %res.i543, <2 x double> %value_phi323)
  %415 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i546, <2 x double> %res.i542, <2 x double> %414)
  %.not605.not = icmp eq i64 %value_phi321, %".n::Int64427"
  %416 = add nuw i64 %value_phi321, 1
  br i1 %.not605.not, label %L1392, label %L1354

L1392:                                            ; preds = %L1354, %L1336
  %value_phi330 = phi <2 x double> [ zeroinitializer, %L1336 ], [ %415, %L1354 ]
  %value_phi332 = phi <2 x double> [ zeroinitializer, %L1336 ], [ %413, %L1354 ]
  %"\CE\B2::Complex.unbox334" = load double, ptr %"\CE\B2::Complex", align 8
  %417 = fcmp une double %"\CE\B2::Complex.unbox334", 0.000000e+00
  %"\CE\B2::Complex.im_ptr335" = getelementptr inbounds i8, ptr %"\CE\B2::Complex", i64 8
  %"\CE\B2::Complex.im_ptr335.unbox" = load double, ptr %"\CE\B2::Complex.im_ptr335", align 8
  %418 = fcmp une double %"\CE\B2::Complex.im_ptr335.unbox", 0.000000e+00
  %.not608 = or i1 %417, %418
  %419 = shl i64 %value_phi316, 4
  br i1 %.not608, label %L1405, label %L1424

L1405:                                            ; preds = %L1392
  %420 = getelementptr i8, ptr %212, i64 %419
  %421 = getelementptr i8, ptr %420, i64 -16
  %res.i557 = load <4 x double>, ptr %421, align 8
  %res.i558 = shufflevector <4 x double> %res.i557, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i559 = shufflevector <4 x double> %res.i557, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %422 = insertelement <2 x double> poison, double %"\CE\B2::Complex.unbox334", i64 0
  %res.i560 = shufflevector <2 x double> %422, <2 x double> poison, <2 x i32> zeroinitializer
  %423 = insertelement <2 x double> poison, double %"\CE\B2::Complex.im_ptr335.unbox", i64 0
  %res.i561 = shufflevector <2 x double> %423, <2 x double> poison, <2 x i32> zeroinitializer
  %424 = fneg <2 x double> %res.i561
  %425 = fmul <2 x double> %res.i558, %res.i560
  %426 = call <2 x double> @llvm.fma.v2f64(<2 x double> %424, <2 x double> %res.i559, <2 x double> %425)
  %427 = fmul <2 x double> %res.i559, %res.i560
  %428 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i561, <2 x double> %res.i558, <2 x double> %427)
  br label %L1424

L1424:                                            ; preds = %L1405, %L1392
  %value_phi336 = phi <2 x double> [ %426, %L1405 ], [ <double -0.000000e+00, double -0.000000e+00>, %L1392 ]
  %value_phi337 = phi <2 x double> [ %428, %L1405 ], [ <double -0.000000e+00, double -0.000000e+00>, %L1392 ]
  %429 = load <2 x double>, ptr %"\CE\B1::Complex", align 8
  %res.i547 = shufflevector <2 x double> %429, <2 x double> poison, <2 x i32> zeroinitializer
  %bc1 = bitcast <2 x double> %429 to <2 x i64>
  %430 = extractelement <2 x i64> %bc1, i64 1
  %431 = bitcast i64 %430 to <1 x double>
  %res.i548 = shufflevector <1 x double> %431, <1 x double> poison, <2 x i32> zeroinitializer
  %432 = fneg <2 x double> %res.i548
  %433 = call <2 x double> @llvm.fma.v2f64(<2 x double> %432, <2 x double> %value_phi330, <2 x double> %value_phi336)
  %434 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i547, <2 x double> %value_phi332, <2 x double> %433)
  %435 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i548, <2 x double> %value_phi332, <2 x double> %value_phi337)
  %436 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i547, <2 x double> %value_phi330, <2 x double> %435)
  %res.i549 = shufflevector <2 x double> %434, <2 x double> %436, <4 x i32> <i32 0, i32 2, i32 1, i32 3>
  %437 = getelementptr i8, ptr %212, i64 %419
  %438 = getelementptr i8, ptr %437, i64 -16
  store <4 x double> %res.i549, ptr %438, align 8
  %439 = add i64 %value_phi316, 2
  br label %L1447

L1447:                                            ; preds = %L1424, %L1331
  %value_phi340 = phi i64 [ %439, %L1424 ], [ %value_phi316, %L1331 ]
  %.not609 = icmp sgt i64 %value_phi340, %"m::Int64"
  br i1 %.not609, label %L1569, label %L1452

L1452:                                            ; preds = %L1447
  %".n::Int64428" = call i64 @llvm.smax.i64(i64 %"n::Int64", i64 0)
  %440 = icmp slt i64 %"n::Int64", 1
  br i1 %440, label %L1508, label %L1470.preheader

L1470.preheader:                                  ; preds = %L1452
  %441 = add i64 %value_phi340, 1152921504606846975
  br label %L1470

L1470:                                            ; preds = %L1470, %L1470.preheader
  %value_phi345 = phi i64 [ %456, %L1470 ], [ 1, %L1470.preheader ]
  %value_phi347 = phi <1 x double> [ %455, %L1470 ], [ zeroinitializer, %L1470.preheader ]
  %value_phi348 = phi <1 x double> [ %453, %L1470 ], [ zeroinitializer, %L1470.preheader ]
  %442 = getelementptr [2 x double], ptr %211, i64 %value_phi345
  %443 = getelementptr [2 x double], ptr %442, i64 -1
  %pointerref350.sroa.0.0.copyload = load double, ptr %443, align 1
  %pointerref350.sroa.2.0..sroa_idx = getelementptr [2 x double], ptr %442, i64 -1, i64 1
  %pointerref350.sroa.2.0.copyload = load double, ptr %pointerref350.sroa.2.0..sroa_idx, align 1
  %444 = insertelement <1 x double> poison, double %pointerref350.sroa.0.0.copyload, i64 0
  %445 = insertelement <1 x double> poison, double %pointerref350.sroa.2.0.copyload, i64 0
  %446 = add nuw i64 %value_phi345, 1152921504606846975
  %447 = mul i64 %446, %"A::Array.size.sroa.0.0.copyload"
  %448 = add i64 %441, %447
  %449 = shl i64 %448, 4
  %450 = getelementptr i8, ptr %6, i64 %449
  %res.i550 = load <2 x double>, ptr %450, align 8
  %res.i551 = shufflevector <2 x double> %res.i550, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i552 = shufflevector <2 x double> %res.i550, <2 x double> poison, <1 x i32> <i32 1>
  %451 = fneg <1 x double> %res.i552
  %452 = call <1 x double> @llvm.fma.v1f64(<1 x double> %res.i551, <1 x double> %444, <1 x double> %value_phi348)
  %453 = call <1 x double> @llvm.fma.v1f64(<1 x double> %451, <1 x double> %445, <1 x double> %452)
  %454 = call <1 x double> @llvm.fma.v1f64(<1 x double> %res.i551, <1 x double> %445, <1 x double> %value_phi347)
  %455 = call <1 x double> @llvm.fma.v1f64(<1 x double> %res.i552, <1 x double> %444, <1 x double> %454)
  %.not610.not = icmp eq i64 %value_phi345, %".n::Int64428"
  %456 = add nuw i64 %value_phi345, 1
  br i1 %.not610.not, label %L1508, label %L1470

L1508:                                            ; preds = %L1470, %L1452
  %value_phi354 = phi <1 x double> [ zeroinitializer, %L1452 ], [ %455, %L1470 ]
  %value_phi356 = phi <1 x double> [ zeroinitializer, %L1452 ], [ %453, %L1470 ]
  %"\CE\B2::Complex.unbox358" = load double, ptr %"\CE\B2::Complex", align 8
  %457 = fcmp une double %"\CE\B2::Complex.unbox358", 0.000000e+00
  %"\CE\B2::Complex.im_ptr359" = getelementptr inbounds i8, ptr %"\CE\B2::Complex", i64 8
  %"\CE\B2::Complex.im_ptr359.unbox" = load double, ptr %"\CE\B2::Complex.im_ptr359", align 8
  %458 = fcmp une double %"\CE\B2::Complex.im_ptr359.unbox", 0.000000e+00
  %.not613 = or i1 %457, %458
  %459 = shl i64 %value_phi340, 4
  br i1 %.not613, label %L1521, label %L1540

L1521:                                            ; preds = %L1508
  %460 = getelementptr i8, ptr %212, i64 %459
  %461 = getelementptr i8, ptr %460, i64 -16
  %res.i554 = load <2 x double>, ptr %461, align 8
  %res.i555 = shufflevector <2 x double> %res.i554, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i556 = shufflevector <2 x double> %res.i554, <2 x double> poison, <1 x i32> <i32 1>
  %462 = insertelement <1 x double> poison, double %"\CE\B2::Complex.unbox358", i64 0
  %463 = insertelement <1 x double> poison, double %"\CE\B2::Complex.im_ptr359.unbox", i64 0
  %464 = fneg <1 x double> %463
  %465 = fmul <1 x double> %res.i555, %462
  %466 = call <1 x double> @llvm.fma.v1f64(<1 x double> %464, <1 x double> %res.i556, <1 x double> %465)
  %467 = fmul <1 x double> %res.i556, %462
  %468 = call <1 x double> @llvm.fma.v1f64(<1 x double> %463, <1 x double> %res.i555, <1 x double> %467)
  br label %L1540

L1540:                                            ; preds = %L1521, %L1508
  %value_phi360 = phi <1 x double> [ %466, %L1521 ], [ <double -0.000000e+00>, %L1508 ]
  %value_phi361 = phi <1 x double> [ %468, %L1521 ], [ <double -0.000000e+00>, %L1508 ]
  %469 = load <1 x double>, ptr %"\CE\B1::Complex", align 8
  %"\CE\B1::Complex.im_ptr363" = getelementptr inbounds i8, ptr %"\CE\B1::Complex", i64 8
  %470 = load <1 x double>, ptr %"\CE\B1::Complex.im_ptr363", align 8
  %471 = fneg <1 x double> %470
  %472 = call <1 x double> @llvm.fma.v1f64(<1 x double> %471, <1 x double> %value_phi354, <1 x double> %value_phi360)
  %473 = call <1 x double> @llvm.fma.v1f64(<1 x double> %469, <1 x double> %value_phi356, <1 x double> %472)
  %474 = call <1 x double> @llvm.fma.v1f64(<1 x double> %470, <1 x double> %value_phi356, <1 x double> %value_phi361)
  %475 = call <1 x double> @llvm.fma.v1f64(<1 x double> %469, <1 x double> %value_phi354, <1 x double> %474)
  %res.i553 = shufflevector <1 x double> %473, <1 x double> %475, <2 x i32> <i32 0, i32 1>
  %476 = getelementptr i8, ptr %212, i64 %459
  %477 = getelementptr i8, ptr %476, i64 -16
  store <2 x double> %res.i553, ptr %477, align 8
  br label %L1569

L1569:                                            ; preds = %L1540, %L1447, %L674, %L621
  ret void

pass39:                                           ; preds = %pass39, %L195
  %value_phi32 = phi i64 [ 1, %L195 ], [ %491, %pass39 ]
  %value_phi34 = phi <8 x double> [ %res.i444, %L195 ], [ %488, %pass39 ]
  %value_phi35 = phi <8 x double> [ %res.i445, %L195 ], [ %490, %pass39 ]
  %478 = add nsw i64 %value_phi32, -1
  %479 = add i64 %55, %value_phi32
  %480 = mul i64 %479, %"A::Array.size.sroa.0.0.copyload"
  %481 = add i64 %57, %480
  %482 = shl i64 %481, 4
  %483 = getelementptr i8, ptr %6, i64 %482
  %res.i446 = load <16 x double>, ptr %483, align 8
  %res.i448 = shufflevector <16 x double> %res.i446, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %res.i447 = shufflevector <16 x double> %res.i446, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %484 = getelementptr inbounds [1 x <8 x double>], ptr %"new::Tuple", i64 %478
  %485 = getelementptr inbounds [1 x <8 x double>], ptr %"new::Tuple30", i64 %478
  %486 = fneg <8 x double> %res.i448
  %.unbox = load <8 x double>, ptr %484, align 16
  %487 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i447, <8 x double> %.unbox, <8 x double> %value_phi34)
  %.unbox40 = load <8 x double>, ptr %485, align 16
  %488 = call <8 x double> @llvm.fma.v8f64(<8 x double> %486, <8 x double> %.unbox40, <8 x double> %487)
  %489 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i447, <8 x double> %.unbox40, <8 x double> %value_phi35)
  %490 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i448, <8 x double> %.unbox, <8 x double> %489)
  %.not573.not = icmp eq i64 %value_phi32, 4
  %491 = add nuw nsw i64 %value_phi32, 1
  br i1 %.not573.not, label %L248, label %pass39

pass202:                                          ; preds = %L884, %L846
  %value_phi193 = phi i64 [ 1, %L846 ], [ %275, %L884 ]
  %492 = add nsw i64 %value_phi193, -1
  %493 = getelementptr inbounds [1 x <8 x double>], ptr %1, i64 %492
  %494 = getelementptr inbounds [1 x <8 x double>], ptr %0, i64 %492
  %495 = shl i64 %value_phi193, 7
  %496 = shl i64 %value_phi156657, 4
  %497 = add i64 %496, -128
  %498 = add i64 %495, %497
  br i1 %.not586, label %L865, label %L884

pass251:                                          ; preds = %L1057, %L1019
  %value_phi243 = phi i64 [ 1, %L1019 ], [ %329, %L1057 ]
  %499 = add nsw i64 %value_phi243, -1
  %500 = getelementptr inbounds [1 x <8 x double>], ptr %3, i64 %499
  %501 = getelementptr inbounds [1 x <8 x double>], ptr %2, i64 %499
  %502 = shl i64 %value_phi243, 7
  %503 = shl i64 %value_phi218660, 4
  %504 = add i64 %503, -128
  %505 = add i64 %502, %504
  br i1 %.not592, label %L1038, label %L1057
}
