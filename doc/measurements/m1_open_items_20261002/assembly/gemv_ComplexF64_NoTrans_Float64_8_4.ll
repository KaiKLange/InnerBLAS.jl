; Function Signature: gemv_kernel!(InnerBLAS.Vectorized{8, 4}, InnerBLAS.UnitStride, InnerBLAS.NoTrans, Float64, Array{Base.Complex{Float64}, 2}, Array{Base.Complex{Float64}, 1}, Float64, Array{Base.Complex{Float64}, 1}, Int64, Int64, Nothing)
; Function Attrs: noinline
define void @"julia_gemv_kernel!_6780"(double %"\CE\B1::Float64", ptr noundef nonnull align 8 dereferenceable(32) %"A::Array", ptr noundef nonnull align 8 dereferenceable(24) %"x::Array", double %"\CE\B2::Float64", ptr noundef nonnull align 8 dereferenceable(24) %"y::Array", i64 signext %"m::Int64", i64 signext %"n::Int64") #0 {
top:
  %"new::Tuple" = alloca [4 x [1 x <8 x double>]], align 16
  %"new::Tuple30" = alloca [4 x [1 x <8 x double>]], align 16
  %0 = alloca [32 x i64], align 16
  %1 = alloca [32 x i64], align 16
  %"\CE\B2::Float64.fr" = freeze double %"\CE\B2::Float64"
  %2 = icmp sgt i64 %"m::Int64", 4611686018427387903
  br i1 %2, label %L4, label %L6

L4:                                               ; preds = %top
  call void @j_throw_vectorized_length_7005(ptr nonnull @"jl_sym#gemv!#7006.jit", i64 signext %"m::Int64") #4
  unreachable

L6:                                               ; preds = %top
  %3 = icmp sgt i64 %"n::Int64", 4611686018427387903
  br i1 %3, label %L9, label %L11

L9:                                               ; preds = %L6
  call void @j_throw_vectorized_length_7005(ptr nonnull @"jl_sym#gemv!#7006.jit", i64 signext %"n::Int64") #4
  unreachable

L11:                                              ; preds = %L6
  %4 = load ptr, ptr %"A::Array", align 8
  %"A::Array.size_ptr" = getelementptr inbounds i8, ptr %"A::Array", i64 16
  %"A::Array.size.sroa.0.0.copyload" = load i64, ptr %"A::Array.size_ptr", align 8
  %5 = shl i64 %"m::Int64", 4
  %6 = mul i64 %5, %"n::Int64"
  %7 = icmp slt i64 %6, 1048576
  %8 = fcmp une double %"\CE\B2::Float64.fr", 0.000000e+00
  %or.cond = or i1 %7, %8
  %9 = load ptr, ptr %"x::Array", align 8
  %10 = load ptr, ptr %"y::Array", align 8
  %.not514570 = icmp slt i64 %"m::Int64", 32
  br i1 %or.cond, label %L645, label %L25

L25:                                              ; preds = %L11
  br i1 %.not514570, label %L68.preheader, label %L40.preheader

L40.preheader:                                    ; preds = %L40.preheader, %L25
  %indvar = phi i64 [ %indvar.next, %L40.preheader ], [ 0, %L25 ]
  %value_phi545 = phi i64 [ %12, %L40.preheader ], [ 1, %L25 ]
  %11 = shl i64 %indvar, 9
  %scevgep = getelementptr i8, ptr %10, i64 %11
  call void @llvm.memset.p0.i64(ptr noundef nonnull align 8 dereferenceable(512) %scevgep, i8 0, i64 512, i1 false)
  %12 = add i64 %value_phi545, 32
  %13 = add i64 %value_phi545, 63
  %.not = icmp sgt i64 %13, %"m::Int64"
  %indvar.next = add i64 %indvar, 1
  br i1 %.not, label %L68.preheader, label %L40.preheader

L68.preheader:                                    ; preds = %L40.preheader, %L25
  %value_phi.lcssa = phi i64 [ 1, %L25 ], [ %12, %L40.preheader ]
  %14 = add i64 %value_phi.lcssa, 7
  %.not502546 = icmp sgt i64 %14, %"m::Int64"
  br i1 %.not502546, label %L86, label %L73.lr.ph

L73.lr.ph:                                        ; preds = %L68.preheader
  %invariant.gep = getelementptr i8, ptr %10, i64 -16
  br label %L73

L73:                                              ; preds = %L73, %L73.lr.ph
  %value_phi6547 = phi i64 [ %value_phi.lcssa, %L73.lr.ph ], [ %16, %L73 ]
  %15 = shl i64 %value_phi6547, 4
  %gep582 = getelementptr i8, ptr %invariant.gep, i64 %15
  store <16 x double> zeroinitializer, ptr %gep582, align 8
  %16 = add i64 %value_phi6547, 8
  %17 = add i64 %value_phi6547, 15
  %.not502 = icmp sgt i64 %17, %"m::Int64"
  br i1 %.not502, label %L86, label %L73

L86:                                              ; preds = %L73, %L68.preheader
  %value_phi6.lcssa = phi i64 [ %value_phi.lcssa, %L68.preheader ], [ %16, %L73 ]
  %18 = add nsw i64 %"m::Int64", 1
  %19 = sub i64 %18, %value_phi6.lcssa
  %20 = icmp slt i64 %19, 4
  br i1 %20, label %L102, label %L90

L90:                                              ; preds = %L86
  %21 = shl i64 %value_phi6.lcssa, 4
  %22 = getelementptr i8, ptr %10, i64 %21
  %23 = getelementptr i8, ptr %22, i64 -16
  store <8 x double> zeroinitializer, ptr %23, align 8
  %24 = add i64 %value_phi6.lcssa, 4
  %25 = sub i64 %"m::Int64", %value_phi6.lcssa
  %.pre644 = add i64 %25, -3
  br label %L102

L102:                                             ; preds = %L90, %L86
  %.pre-phi = phi i64 [ %19, %L86 ], [ %.pre644, %L90 ]
  %value_phi7 = phi i64 [ %value_phi6.lcssa, %L86 ], [ %24, %L90 ]
  %26 = icmp slt i64 %.pre-phi, 2
  br i1 %26, label %L119, label %L107

L107:                                             ; preds = %L102
  %27 = shl i64 %value_phi7, 4
  %28 = getelementptr i8, ptr %10, i64 %27
  %29 = getelementptr i8, ptr %28, i64 -16
  store <4 x double> zeroinitializer, ptr %29, align 8
  %30 = add i64 %value_phi7, 2
  br label %L119

L119:                                             ; preds = %L107, %L102
  %value_phi8 = phi i64 [ %30, %L107 ], [ %value_phi7, %L102 ]
  %31 = sub i64 %"m::Int64", %value_phi8
  %32 = icmp ugt i64 %31, 9223372036854775806
  br i1 %32, label %L130, label %L124

L124:                                             ; preds = %L119
  %pointerset_idx = shl i64 %value_phi8, 4
  %33 = getelementptr i8, ptr %10, i64 %pointerset_idx
  %pointerset_ptr = getelementptr i8, ptr %33, i64 -16
  call void @llvm.memset.p0.i64(ptr noundef nonnull align 1 dereferenceable(16) %pointerset_ptr, i8 0, i64 16, i1 false)
  br label %L130

L130:                                             ; preds = %L124, %L119
  %.not503554 = icmp slt i64 %"n::Int64", 4
  br i1 %.not503554, label %L335.preheader, label %L136.lr.ph

L136.lr.ph:                                       ; preds = %L130
  %34 = getelementptr inbounds i8, ptr %"new::Tuple", i64 64
  %35 = getelementptr inbounds i8, ptr %"new::Tuple", i64 128
  %36 = getelementptr inbounds i8, ptr %"new::Tuple", i64 192
  %37 = getelementptr inbounds i8, ptr %"new::Tuple30", i64 64
  %38 = getelementptr inbounds i8, ptr %"new::Tuple30", i64 128
  %39 = getelementptr inbounds i8, ptr %"new::Tuple30", i64 192
  %.not504549 = icmp slt i64 %"m::Int64", 8
  %invariant.gep583 = getelementptr i8, ptr %10, i64 -16
  br label %L136

L335.preheader:                                   ; preds = %L333, %L130
  %value_phi9.lcssa = phi i64 [ 1, %L130 ], [ %98, %L333 ]
  %.not508562 = icmp sgt i64 %value_phi9.lcssa, %"n::Int64"
  br i1 %.not508562, label %L460.preheader, label %L338.lr.ph

L338.lr.ph:                                       ; preds = %L335.preheader
  %.not509557 = icmp slt i64 %"m::Int64", 8
  %invariant.gep591 = getelementptr i8, ptr %10, i64 -16
  br label %L338

L136:                                             ; preds = %L333, %L136.lr.ph
  %value_phi9555 = phi i64 [ 1, %L136.lr.ph ], [ %98, %L333 ]
  %40 = getelementptr [2 x double], ptr %9, i64 %value_phi9555
  %41 = getelementptr [2 x double], ptr %40, i64 -1
  %pointerref.sroa.0.0.copyload = load double, ptr %41, align 1
  %42 = insertelement <8 x double> poison, double %pointerref.sroa.0.0.copyload, i64 0
  %res.i = shufflevector <8 x double> %42, <8 x double> poison, <8 x i32> zeroinitializer
  store <8 x double> %res.i, ptr %"new::Tuple", align 16
  %pointerref11.sroa.0.0.copyload = load double, ptr %40, align 1
  %43 = insertelement <8 x double> poison, double %pointerref11.sroa.0.0.copyload, i64 0
  %res.i370 = shufflevector <8 x double> %43, <8 x double> poison, <8 x i32> zeroinitializer
  store <8 x double> %res.i370, ptr %34, align 16
  %44 = getelementptr [2 x double], ptr %40, i64 1
  %pointerref14.sroa.0.0.copyload = load double, ptr %44, align 1
  %45 = insertelement <8 x double> poison, double %pointerref14.sroa.0.0.copyload, i64 0
  %res.i371 = shufflevector <8 x double> %45, <8 x double> poison, <8 x i32> zeroinitializer
  store <8 x double> %res.i371, ptr %35, align 16
  %46 = getelementptr [2 x double], ptr %40, i64 2
  %pointerref17.sroa.0.0.copyload = load double, ptr %46, align 1
  %47 = insertelement <8 x double> poison, double %pointerref17.sroa.0.0.copyload, i64 0
  %res.i372 = shufflevector <8 x double> %47, <8 x double> poison, <8 x i32> zeroinitializer
  store <8 x double> %res.i372, ptr %36, align 16
  %pointerref20.sroa.1.0..sroa_idx = getelementptr [2 x double], ptr %40, i64 -1, i64 1
  %pointerref20.sroa.1.0.copyload = load double, ptr %pointerref20.sroa.1.0..sroa_idx, align 1
  %48 = insertelement <8 x double> poison, double %pointerref20.sroa.1.0.copyload, i64 0
  %res.i373 = shufflevector <8 x double> %48, <8 x double> poison, <8 x i32> zeroinitializer
  store <8 x double> %res.i373, ptr %"new::Tuple30", align 16
  %pointerref22.sroa.1.0..sroa_idx = getelementptr [2 x double], ptr %9, i64 %value_phi9555, i64 1
  %pointerref22.sroa.1.0.copyload = load double, ptr %pointerref22.sroa.1.0..sroa_idx, align 1
  %49 = insertelement <8 x double> poison, double %pointerref22.sroa.1.0.copyload, i64 0
  %res.i374 = shufflevector <8 x double> %49, <8 x double> poison, <8 x i32> zeroinitializer
  store <8 x double> %res.i374, ptr %37, align 16
  %pointerref25.sroa.1.0..sroa_idx = getelementptr [2 x double], ptr %40, i64 1, i64 1
  %pointerref25.sroa.1.0.copyload = load double, ptr %pointerref25.sroa.1.0..sroa_idx, align 1
  %50 = insertelement <8 x double> poison, double %pointerref25.sroa.1.0.copyload, i64 0
  %res.i375 = shufflevector <8 x double> %50, <8 x double> poison, <8 x i32> zeroinitializer
  store <8 x double> %res.i375, ptr %38, align 16
  %pointerref28.sroa.1.0..sroa_idx = getelementptr [2 x double], ptr %40, i64 2, i64 1
  %pointerref28.sroa.1.0.copyload = load double, ptr %pointerref28.sroa.1.0..sroa_idx, align 1
  %51 = insertelement <8 x double> poison, double %pointerref28.sroa.1.0.copyload, i64 0
  %res.i376 = shufflevector <8 x double> %51, <8 x double> poison, <8 x i32> zeroinitializer
  store <8 x double> %res.i376, ptr %39, align 16
  br i1 %.not504549, label %L256.preheader, label %L191.lr.ph

L191.lr.ph:                                       ; preds = %L136
  %52 = add i64 %value_phi9555, 1152921504606846974
  br label %L191

L256.preheader:                                   ; preds = %L244, %L136
  %value_phi31.lcssa = phi i64 [ 1, %L136 ], [ %55, %L244 ]
  %.not506552 = icmp sgt i64 %value_phi31.lcssa, %"m::Int64"
  br i1 %.not506552, label %L333, label %L329

L191:                                             ; preds = %L244, %L191.lr.ph
  %value_phi31550 = phi i64 [ 1, %L191.lr.ph ], [ %55, %L244 ]
  %53 = shl i64 %value_phi31550, 4
  %gep584 = getelementptr i8, ptr %invariant.gep583, i64 %53
  %res.i377 = load <16 x double>, ptr %gep584, align 8
  %res.i378 = shufflevector <16 x double> %res.i377, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i379 = shufflevector <16 x double> %res.i377, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %54 = add i64 %value_phi31550, 1152921504606846975
  br label %pass39

L244:                                             ; preds = %pass39
  %res.i383 = shufflevector <8 x double> %419, <8 x double> %421, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  store <16 x double> %res.i383, ptr %gep584, align 8
  %55 = add i64 %value_phi31550, 8
  %56 = add i64 %value_phi31550, 15
  %.not504 = icmp sgt i64 %56, %"m::Int64"
  br i1 %.not504, label %L256.preheader, label %L191

L329:                                             ; preds = %L329, %L256.preheader
  %value_phi46553 = phi i64 [ %97, %L329 ], [ %value_phi31.lcssa, %L256.preheader ]
  %57 = add i64 %value_phi46553, 1152921504606846975
  %58 = add i64 %value_phi9555, 2
  %59 = mul i64 %58, %"A::Array.size.sroa.0.0.copyload"
  %60 = add i64 %57, %59
  %61 = shl i64 %60, 4
  %62 = getelementptr i8, ptr %4, i64 %61
  %pointerref51.sroa.5.0..sroa_idx.3 = getelementptr inbounds i8, ptr %62, i64 8
  %pointerref51.sroa.5.0.copyload.3 = load double, ptr %pointerref51.sroa.5.0..sroa_idx.3, align 1
  %pointerref53.sroa.0.0.copyload.3 = load double, ptr %46, align 1
  %pointerref51.sroa.0.0.copyload.3 = load double, ptr %62, align 1
  %pointerref53.sroa.5.0.copyload.3 = load double, ptr %pointerref28.sroa.1.0..sroa_idx, align 1
  %63 = add i64 %value_phi9555, 1
  %64 = mul i64 %63, %"A::Array.size.sroa.0.0.copyload"
  %65 = add i64 %57, %64
  %66 = shl i64 %65, 4
  %67 = getelementptr i8, ptr %4, i64 %66
  %pointerref51.sroa.5.0..sroa_idx.2 = getelementptr inbounds i8, ptr %67, i64 8
  %pointerref51.sroa.5.0.copyload.2 = load double, ptr %pointerref51.sroa.5.0..sroa_idx.2, align 1
  %pointerref53.sroa.0.0.copyload.2 = load double, ptr %44, align 1
  %pointerref51.sroa.0.0.copyload.2 = load double, ptr %67, align 1
  %pointerref53.sroa.5.0.copyload.2 = load double, ptr %pointerref25.sroa.1.0..sroa_idx, align 1
  %68 = mul i64 %value_phi9555, %"A::Array.size.sroa.0.0.copyload"
  %69 = add i64 %57, %68
  %70 = shl i64 %69, 4
  %71 = getelementptr i8, ptr %4, i64 %70
  %pointerref51.sroa.5.0..sroa_idx.1 = getelementptr inbounds i8, ptr %71, i64 8
  %pointerref51.sroa.5.0.copyload.1 = load double, ptr %pointerref51.sroa.5.0..sroa_idx.1, align 1
  %pointerref53.sroa.0.0.copyload.1 = load double, ptr %40, align 1
  %pointerref51.sroa.0.0.copyload.1 = load double, ptr %71, align 1
  %pointerref53.sroa.5.0.copyload.1 = load double, ptr %pointerref22.sroa.1.0..sroa_idx, align 1
  %72 = add i64 %value_phi9555, 1152921504606846975
  %73 = mul i64 %72, %"A::Array.size.sroa.0.0.copyload"
  %74 = add i64 %57, %73
  %75 = shl i64 %74, 4
  %76 = getelementptr i8, ptr %4, i64 %75
  %pointerref51.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %76, i64 8
  %pointerref51.sroa.5.0.copyload = load double, ptr %pointerref51.sroa.5.0..sroa_idx, align 1
  %pointerref53.sroa.0.0.copyload = load double, ptr %41, align 1
  %pointerref51.sroa.0.0.copyload = load double, ptr %76, align 1
  %pointerref53.sroa.5.0.copyload = load double, ptr %pointerref20.sroa.1.0..sroa_idx, align 1
  %gep588 = getelementptr [2 x double], ptr %invariant.gep583, i64 %value_phi46553
  %pointerref48.sroa.2.0.gep588.sroa_idx = getelementptr inbounds i8, ptr %gep588, i64 8
  %pointerref48.sroa.2.0.copyload = load double, ptr %pointerref48.sroa.2.0.gep588.sroa_idx, align 1
  %77 = call double @llvm.fma.f64(double %pointerref51.sroa.0.0.copyload, double %pointerref53.sroa.5.0.copyload, double %pointerref48.sroa.2.0.copyload)
  %78 = call double @llvm.fma.f64(double %pointerref51.sroa.5.0.copyload, double %pointerref53.sroa.0.0.copyload, double %77)
  %79 = call double @llvm.fma.f64(double %pointerref51.sroa.0.0.copyload.1, double %pointerref53.sroa.5.0.copyload.1, double %78)
  %80 = call double @llvm.fma.f64(double %pointerref51.sroa.5.0.copyload.1, double %pointerref53.sroa.0.0.copyload.1, double %79)
  %81 = call double @llvm.fma.f64(double %pointerref51.sroa.0.0.copyload.2, double %pointerref53.sroa.5.0.copyload.2, double %80)
  %82 = call double @llvm.fma.f64(double %pointerref51.sroa.5.0.copyload.2, double %pointerref53.sroa.0.0.copyload.2, double %81)
  %83 = call double @llvm.fma.f64(double %pointerref51.sroa.0.0.copyload.3, double %pointerref53.sroa.5.0.copyload.3, double %82)
  %84 = call double @llvm.fma.f64(double %pointerref51.sroa.5.0.copyload.3, double %pointerref53.sroa.0.0.copyload.3, double %83)
  %85 = fneg double %pointerref51.sroa.5.0.copyload.3
  %86 = fneg double %pointerref51.sroa.5.0.copyload.2
  %87 = fneg double %pointerref51.sroa.5.0.copyload.1
  %88 = fneg double %pointerref51.sroa.5.0.copyload
  %pointerref48.sroa.0.0.copyload = load double, ptr %gep588, align 1
  %89 = call double @llvm.fma.f64(double %pointerref51.sroa.0.0.copyload, double %pointerref53.sroa.0.0.copyload, double %pointerref48.sroa.0.0.copyload)
  %90 = call double @llvm.fma.f64(double %88, double %pointerref53.sroa.5.0.copyload, double %89)
  %91 = call double @llvm.fma.f64(double %pointerref51.sroa.0.0.copyload.1, double %pointerref53.sroa.0.0.copyload.1, double %90)
  %92 = call double @llvm.fma.f64(double %87, double %pointerref53.sroa.5.0.copyload.1, double %91)
  %93 = call double @llvm.fma.f64(double %pointerref51.sroa.0.0.copyload.2, double %pointerref53.sroa.0.0.copyload.2, double %92)
  %94 = call double @llvm.fma.f64(double %86, double %pointerref53.sroa.5.0.copyload.2, double %93)
  %95 = call double @llvm.fma.f64(double %pointerref51.sroa.0.0.copyload.3, double %pointerref53.sroa.0.0.copyload.3, double %94)
  %96 = call double @llvm.fma.f64(double %85, double %pointerref53.sroa.5.0.copyload.3, double %95)
  %pointerset_idx66 = shl i64 %value_phi46553, 4
  %gep590 = getelementptr i8, ptr %invariant.gep583, i64 %pointerset_idx66
  store double %96, ptr %gep590, align 1
  %"new::Complex.sroa.2.0.gep590.sroa_idx" = getelementptr inbounds i8, ptr %gep590, i64 8
  store double %84, ptr %"new::Complex.sroa.2.0.gep590.sroa_idx", align 1
  %97 = add i64 %value_phi46553, 1
  %.not506 = icmp sgt i64 %97, %"m::Int64"
  br i1 %.not506, label %L333, label %L329

L333:                                             ; preds = %L329, %L256.preheader
  %98 = add i64 %value_phi9555, 4
  %99 = add i64 %value_phi9555, 7
  %.not503 = icmp sgt i64 %99, %"n::Int64"
  br i1 %.not503, label %L335.preheader, label %L136

L460.preheader:                                   ; preds = %L457, %L335.preheader
  br i1 %.not514570, label %L507.preheader, label %L466.preheader.lr.ph

L466.preheader.lr.ph:                             ; preds = %L460.preheader
  %invariant.gep593 = getelementptr i8, ptr %10, i64 -16
  %100 = insertelement <8 x double> poison, double %"\CE\B1::Float64", i64 0
  %res.i396 = shufflevector <8 x double> %100, <8 x double> poison, <8 x i32> zeroinitializer
  br label %L466.preheader

L338:                                             ; preds = %L457, %L338.lr.ph
  %value_phi78563 = phi i64 [ %value_phi9.lcssa, %L338.lr.ph ], [ %134, %L457 ]
  %101 = getelementptr [2 x double], ptr %9, i64 %value_phi78563
  %102 = getelementptr [2 x double], ptr %101, i64 -1
  %pointerref80.sroa.0.0.copyload = load double, ptr %102, align 1
  %103 = insertelement <8 x double> poison, double %pointerref80.sroa.0.0.copyload, i64 0
  %res.i384 = shufflevector <8 x double> %103, <8 x double> poison, <8 x i32> zeroinitializer
  %pointerref82.sroa.1.0..sroa_idx = getelementptr [2 x double], ptr %101, i64 -1, i64 1
  %pointerref82.sroa.1.0.copyload = load double, ptr %pointerref82.sroa.1.0..sroa_idx, align 1
  %104 = insertelement <8 x double> poison, double %pointerref82.sroa.1.0.copyload, i64 0
  %res.i385 = shufflevector <8 x double> %104, <8 x double> poison, <8 x i32> zeroinitializer
  br i1 %.not509557, label %L394.preheader, label %L353.lr.ph

L353.lr.ph:                                       ; preds = %L338
  %105 = add i64 %value_phi78563, 1152921504606846975
  %106 = mul i64 %105, %"A::Array.size.sroa.0.0.copyload"
  %107 = add i64 %106, 1152921504606846975
  br label %L353

L394.preheader:                                   ; preds = %L353, %L338
  %value_phi83.lcssa = phi i64 [ 1, %L338 ], [ %120, %L353 ]
  %.not510560 = icmp sgt i64 %value_phi83.lcssa, %"m::Int64"
  br i1 %.not510560, label %L457, label %L451.lr.ph

L451.lr.ph:                                       ; preds = %L394.preheader
  %108 = add i64 %value_phi78563, 1152921504606846975
  %109 = mul i64 %108, %"A::Array.size.sroa.0.0.copyload"
  %110 = add i64 %109, 1152921504606846975
  br label %L451

L353:                                             ; preds = %L353, %L353.lr.ph
  %value_phi83558 = phi i64 [ 1, %L353.lr.ph ], [ %120, %L353 ]
  %111 = shl i64 %value_phi83558, 4
  %gep592 = getelementptr i8, ptr %invariant.gep591, i64 %111
  %res.i386 = load <16 x double>, ptr %gep592, align 8
  %res.i387 = shufflevector <16 x double> %res.i386, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i388 = shufflevector <16 x double> %res.i386, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %112 = add i64 %107, %value_phi83558
  %113 = shl i64 %112, 4
  %114 = getelementptr i8, ptr %4, i64 %113
  %res.i389 = load <16 x double>, ptr %114, align 8
  %res.i390 = shufflevector <16 x double> %res.i389, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i391 = shufflevector <16 x double> %res.i389, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %115 = fneg <8 x double> %res.i391
  %116 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i390, <8 x double> %res.i384, <8 x double> %res.i387)
  %117 = call <8 x double> @llvm.fma.v8f64(<8 x double> %115, <8 x double> %res.i385, <8 x double> %116)
  %118 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i390, <8 x double> %res.i385, <8 x double> %res.i388)
  %119 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i391, <8 x double> %res.i384, <8 x double> %118)
  %res.i392 = shufflevector <8 x double> %117, <8 x double> %119, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  store <16 x double> %res.i392, ptr %gep592, align 8
  %120 = add i64 %value_phi83558, 8
  %121 = add i64 %value_phi83558, 15
  %.not509 = icmp sgt i64 %121, %"m::Int64"
  br i1 %.not509, label %L394.preheader, label %L353

L451:                                             ; preds = %L451, %L451.lr.ph
  %value_phi84561 = phi i64 [ %value_phi83.lcssa, %L451.lr.ph ], [ %133, %L451 ]
  %122 = getelementptr [2 x double], ptr %10, i64 %value_phi84561
  %pointerref86.sroa.3.0..sroa_idx = getelementptr [2 x double], ptr %122, i64 -1, i64 1
  %pointerref86.sroa.3.0.copyload = load double, ptr %pointerref86.sroa.3.0..sroa_idx, align 1
  %123 = add i64 %110, %value_phi84561
  %124 = shl i64 %123, 4
  %125 = getelementptr i8, ptr %4, i64 %124
  %pointerref87.sroa.0.0.copyload = load double, ptr %125, align 1
  %pointerref87.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %125, i64 8
  %pointerref87.sroa.5.0.copyload = load double, ptr %pointerref87.sroa.5.0..sroa_idx, align 1
  %pointerref89.sroa.0.0.copyload = load double, ptr %102, align 1
  %pointerref89.sroa.5.0.copyload = load double, ptr %pointerref82.sroa.1.0..sroa_idx, align 1
  %126 = fneg double %pointerref87.sroa.5.0.copyload
  %127 = getelementptr [2 x double], ptr %122, i64 -1
  %pointerref86.sroa.0.0.copyload = load double, ptr %127, align 1
  %128 = call double @llvm.fma.f64(double %pointerref87.sroa.0.0.copyload, double %pointerref89.sroa.0.0.copyload, double %pointerref86.sroa.0.0.copyload)
  %129 = call double @llvm.fma.f64(double %126, double %pointerref89.sroa.5.0.copyload, double %128)
  %130 = call double @llvm.fma.f64(double %pointerref87.sroa.0.0.copyload, double %pointerref89.sroa.5.0.copyload, double %pointerref86.sroa.3.0.copyload)
  %131 = call double @llvm.fma.f64(double %pointerref87.sroa.5.0.copyload, double %pointerref89.sroa.0.0.copyload, double %130)
  %pointerset_idx99 = shl i64 %value_phi84561, 4
  %132 = getelementptr i8, ptr %10, i64 %pointerset_idx99
  %pointerset_ptr101 = getelementptr i8, ptr %132, i64 -16
  store double %129, ptr %pointerset_ptr101, align 1
  %"new::Complex98.sroa.2.0.pointerset_ptr101.sroa_idx" = getelementptr i8, ptr %132, i64 -8
  store double %131, ptr %"new::Complex98.sroa.2.0.pointerset_ptr101.sroa_idx", align 1
  %133 = add i64 %value_phi84561, 1
  %.not510 = icmp sgt i64 %133, %"m::Int64"
  br i1 %.not510, label %L457, label %L451

L457:                                             ; preds = %L451, %L394.preheader
  %134 = add i64 %value_phi78563, 1
  %.not508 = icmp sgt i64 %134, %"n::Int64"
  br i1 %.not508, label %L460.preheader, label %L338

L466.preheader:                                   ; preds = %L466.preheader, %L466.preheader.lr.ph
  %value_phi111565 = phi i64 [ 1, %L466.preheader.lr.ph ], [ %144, %L466.preheader ]
  %135 = shl i64 %value_phi111565, 4
  %gep594 = getelementptr i8, ptr %invariant.gep593, i64 %135
  %res.i393 = load <16 x double>, ptr %gep594, align 8
  %res.i394 = shufflevector <16 x double> %res.i393, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i395 = shufflevector <16 x double> %res.i393, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %136 = fmul <8 x double> %res.i396, %res.i394
  %137 = fmul <8 x double> %res.i396, %res.i395
  %res.i398 = shufflevector <8 x double> %136, <8 x double> %137, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  store <16 x double> %res.i398, ptr %gep594, align 8
  %gep594.1 = getelementptr i8, ptr %gep594, i64 128
  %res.i393.1 = load <16 x double>, ptr %gep594.1, align 8
  %res.i394.1 = shufflevector <16 x double> %res.i393.1, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i395.1 = shufflevector <16 x double> %res.i393.1, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %138 = fmul <8 x double> %res.i396, %res.i394.1
  %139 = fmul <8 x double> %res.i396, %res.i395.1
  %res.i398.1 = shufflevector <8 x double> %138, <8 x double> %139, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  store <16 x double> %res.i398.1, ptr %gep594.1, align 8
  %gep594.2 = getelementptr i8, ptr %gep594, i64 256
  %res.i393.2 = load <16 x double>, ptr %gep594.2, align 8
  %res.i394.2 = shufflevector <16 x double> %res.i393.2, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i395.2 = shufflevector <16 x double> %res.i393.2, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %140 = fmul <8 x double> %res.i396, %res.i394.2
  %141 = fmul <8 x double> %res.i396, %res.i395.2
  %res.i398.2 = shufflevector <8 x double> %140, <8 x double> %141, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  store <16 x double> %res.i398.2, ptr %gep594.2, align 8
  %gep594.3 = getelementptr i8, ptr %gep594, i64 384
  %res.i393.3 = load <16 x double>, ptr %gep594.3, align 8
  %res.i394.3 = shufflevector <16 x double> %res.i393.3, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i395.3 = shufflevector <16 x double> %res.i393.3, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %142 = fmul <8 x double> %res.i396, %res.i394.3
  %143 = fmul <8 x double> %res.i396, %res.i395.3
  %res.i398.3 = shufflevector <8 x double> %142, <8 x double> %143, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  store <16 x double> %res.i398.3, ptr %gep594.3, align 8
  %144 = add i64 %value_phi111565, 32
  %145 = add i64 %value_phi111565, 63
  %.not511 = icmp sgt i64 %145, %"m::Int64"
  br i1 %.not511, label %L507.preheader, label %L466.preheader

L507.preheader:                                   ; preds = %L466.preheader, %L460.preheader
  %value_phi111.lcssa = phi i64 [ 1, %L460.preheader ], [ %144, %L466.preheader ]
  %146 = add i64 %value_phi111.lcssa, 7
  %.not513567 = icmp sgt i64 %146, %"m::Int64"
  br i1 %.not513567, label %L538, label %L512.lr.ph

L512.lr.ph:                                       ; preds = %L507.preheader
  %invariant.gep595 = getelementptr i8, ptr %10, i64 -16
  %147 = insertelement <8 x double> poison, double %"\CE\B1::Float64", i64 0
  %res.i402 = shufflevector <8 x double> %147, <8 x double> poison, <8 x i32> zeroinitializer
  br label %L512

L512:                                             ; preds = %L512, %L512.lr.ph
  %value_phi117568 = phi i64 [ %value_phi111.lcssa, %L512.lr.ph ], [ %151, %L512 ]
  %148 = shl i64 %value_phi117568, 4
  %gep596 = getelementptr i8, ptr %invariant.gep595, i64 %148
  %res.i399 = load <16 x double>, ptr %gep596, align 8
  %res.i400 = shufflevector <16 x double> %res.i399, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i401 = shufflevector <16 x double> %res.i399, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %149 = fmul <8 x double> %res.i402, %res.i400
  %150 = fmul <8 x double> %res.i402, %res.i401
  %res.i404 = shufflevector <8 x double> %149, <8 x double> %150, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  store <16 x double> %res.i404, ptr %gep596, align 8
  %151 = add i64 %value_phi117568, 8
  %152 = add i64 %value_phi117568, 15
  %.not513 = icmp sgt i64 %152, %"m::Int64"
  br i1 %.not513, label %L538, label %L512

L538:                                             ; preds = %L512, %L507.preheader
  %value_phi117.lcssa = phi i64 [ %value_phi111.lcssa, %L507.preheader ], [ %151, %L512 ]
  %153 = sub i64 %18, %value_phi117.lcssa
  %154 = icmp slt i64 %153, 4
  br i1 %154, label %L567, label %L542

L542:                                             ; preds = %L538
  %155 = shl i64 %value_phi117.lcssa, 4
  %156 = getelementptr i8, ptr %10, i64 %155
  %157 = getelementptr i8, ptr %156, i64 -16
  %res.i405 = load <8 x double>, ptr %157, align 8
  %res.i406 = shufflevector <8 x double> %res.i405, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i407 = shufflevector <8 x double> %res.i405, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %158 = insertelement <4 x double> poison, double %"\CE\B1::Float64", i64 0
  %res.i408 = shufflevector <4 x double> %158, <4 x double> poison, <4 x i32> zeroinitializer
  %159 = fmul <4 x double> %res.i408, %res.i406
  %160 = fmul <4 x double> %res.i408, %res.i407
  %res.i410 = shufflevector <4 x double> %159, <4 x double> %160, <8 x i32> <i32 0, i32 4, i32 1, i32 5, i32 2, i32 6, i32 3, i32 7>
  store <8 x double> %res.i410, ptr %157, align 8
  %161 = add i64 %value_phi117.lcssa, 4
  %162 = sub i64 %"m::Int64", %value_phi117.lcssa
  %.pre646 = add i64 %162, -3
  br label %L567

L567:                                             ; preds = %L542, %L538
  %.pre-phi647 = phi i64 [ %153, %L538 ], [ %.pre646, %L542 ]
  %value_phi118 = phi i64 [ %value_phi117.lcssa, %L538 ], [ %161, %L542 ]
  %163 = icmp slt i64 %.pre-phi647, 2
  br i1 %163, label %L597, label %L572

L572:                                             ; preds = %L567
  %164 = shl i64 %value_phi118, 4
  %165 = getelementptr i8, ptr %10, i64 %164
  %166 = getelementptr i8, ptr %165, i64 -16
  %res.i411 = load <4 x double>, ptr %166, align 8
  %res.i412 = shufflevector <4 x double> %res.i411, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i413 = shufflevector <4 x double> %res.i411, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %167 = insertelement <2 x double> poison, double %"\CE\B1::Float64", i64 0
  %res.i414 = shufflevector <2 x double> %167, <2 x double> poison, <2 x i32> zeroinitializer
  %168 = fmul <2 x double> %res.i414, %res.i412
  %169 = fmul <2 x double> %res.i414, %res.i413
  %res.i416 = shufflevector <2 x double> %168, <2 x double> %169, <4 x i32> <i32 0, i32 2, i32 1, i32 3>
  store <4 x double> %res.i416, ptr %166, align 8
  %170 = add i64 %value_phi118, 2
  br label %L597

L597:                                             ; preds = %L572, %L567
  %value_phi119 = phi i64 [ %170, %L572 ], [ %value_phi118, %L567 ]
  %171 = sub i64 %"m::Int64", %value_phi119
  %172 = icmp ugt i64 %171, 9223372036854775806
  br i1 %172, label %L1430, label %L631

L631:                                             ; preds = %L597
  %173 = getelementptr [2 x double], ptr %10, i64 %value_phi119
  %174 = getelementptr [2 x double], ptr %173, i64 -1
  %pointerset_idx127 = shl i64 %value_phi119, 4
  %175 = getelementptr i8, ptr %10, i64 %pointerset_idx127
  %pointerset_ptr129 = getelementptr i8, ptr %175, i64 -16
  %176 = load <2 x double>, ptr %174, align 1
  %177 = insertelement <2 x double> poison, double %"\CE\B1::Float64", i64 0
  %178 = shufflevector <2 x double> %177, <2 x double> poison, <2 x i32> zeroinitializer
  %179 = fmul <2 x double> %176, %178
  store <2 x double> %179, ptr %pointerset_ptr129, align 1
  br label %L1430

L645:                                             ; preds = %L11
  br i1 %.not514570, label %L865.preheader, label %L661.lr.ph

L661.lr.ph:                                       ; preds = %L645
  %180 = icmp slt i64 %"n::Int64", 1
  %invariant.gep605 = getelementptr i8, ptr %10, i64 -16
  %181 = insertelement <8 x double> poison, double %"\CE\B2::Float64.fr", i64 0
  %res.i437 = shufflevector <8 x double> %181, <8 x double> poison, <8 x i32> zeroinitializer
  %182 = insertelement <8 x double> poison, double %"\CE\B1::Float64", i64 0
  %res.i431 = shufflevector <8 x double> %182, <8 x double> poison, <8 x i32> zeroinitializer
  br label %L661

L865.preheader:                                   ; preds = %L862, %L645
  %value_phi137.lcssa = phi i64 [ 1, %L645 ], [ %251, %L862 ]
  %183 = add i64 %value_phi137.lcssa, 15
  %.not517573 = icmp sgt i64 %183, %"m::Int64"
  br i1 %.not517573, label %L1022.preheader, label %L870.lr.ph

L870.lr.ph:                                       ; preds = %L865.preheader
  %".n::Int64356" = call i64 @llvm.smax.i64(i64 %"n::Int64", i64 0)
  %184 = icmp slt i64 %"n::Int64", 1
  %invariant.gep613 = getelementptr i8, ptr %10, i64 -16
  %185 = insertelement <8 x double> poison, double %"\CE\B2::Float64.fr", i64 0
  %res.i453 = shufflevector <8 x double> %185, <8 x double> poison, <8 x i32> zeroinitializer
  %186 = insertelement <8 x double> poison, double %"\CE\B1::Float64", i64 0
  %res.i447 = shufflevector <8 x double> %186, <8 x double> poison, <8 x i32> zeroinitializer
  br label %L870

L661:                                             ; preds = %L862, %L661.lr.ph
  %value_phi137571 = phi i64 [ 1, %L661.lr.ph ], [ %251, %L862 ]
  br i1 %180, label %L803, label %L695.preheader

L695.preheader:                                   ; preds = %L661
  %187 = add i64 %value_phi137571, 1152921504606846975
  %188 = add nuw nsw i64 %value_phi137571, 7
  %189 = add nuw nsw i64 %value_phi137571, 15
  %190 = add nuw nsw i64 %value_phi137571, 23
  br label %L695

L695:                                             ; preds = %L695, %L695.preheader
  %value_phi150 = phi i64 [ %229, %L695 ], [ 1, %L695.preheader ]
  %value_phi152 = phi <8 x double> [ %204, %L695 ], [ zeroinitializer, %L695.preheader ]
  %value_phi153 = phi <8 x double> [ %212, %L695 ], [ zeroinitializer, %L695.preheader ]
  %value_phi154 = phi <8 x double> [ %220, %L695 ], [ zeroinitializer, %L695.preheader ]
  %value_phi155 = phi <8 x double> [ %228, %L695 ], [ zeroinitializer, %L695.preheader ]
  %value_phi156 = phi <8 x double> [ %202, %L695 ], [ zeroinitializer, %L695.preheader ]
  %value_phi157 = phi <8 x double> [ %210, %L695 ], [ zeroinitializer, %L695.preheader ]
  %value_phi158 = phi <8 x double> [ %218, %L695 ], [ zeroinitializer, %L695.preheader ]
  %value_phi159 = phi <8 x double> [ %226, %L695 ], [ zeroinitializer, %L695.preheader ]
  %191 = getelementptr [2 x double], ptr %9, i64 %value_phi150
  %192 = getelementptr [2 x double], ptr %191, i64 -1
  %pointerref161.sroa.0.0.copyload = load double, ptr %192, align 1
  %pointerref161.sroa.2.0..sroa_idx = getelementptr [2 x double], ptr %191, i64 -1, i64 1
  %pointerref161.sroa.2.0.copyload = load double, ptr %pointerref161.sroa.2.0..sroa_idx, align 1
  %193 = insertelement <8 x double> poison, double %pointerref161.sroa.0.0.copyload, i64 0
  %res.i417 = shufflevector <8 x double> %193, <8 x double> poison, <8 x i32> zeroinitializer
  %194 = insertelement <8 x double> poison, double %pointerref161.sroa.2.0.copyload, i64 0
  %res.i418 = shufflevector <8 x double> %194, <8 x double> poison, <8 x i32> zeroinitializer
  %195 = add nuw nsw i64 %value_phi150, 1152921504606846975
  %196 = mul i64 %195, %"A::Array.size.sroa.0.0.copyload"
  %197 = add i64 %187, %196
  %198 = shl i64 %197, 4
  %199 = getelementptr i8, ptr %4, i64 %198
  %res.i419 = load <16 x double>, ptr %199, align 8
  %res.i420 = shufflevector <16 x double> %res.i419, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i421 = shufflevector <16 x double> %res.i419, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %200 = fneg <8 x double> %res.i421
  %201 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i420, <8 x double> %res.i417, <8 x double> %value_phi156)
  %202 = call <8 x double> @llvm.fma.v8f64(<8 x double> %200, <8 x double> %res.i418, <8 x double> %201)
  %203 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i420, <8 x double> %res.i418, <8 x double> %value_phi152)
  %204 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i421, <8 x double> %res.i417, <8 x double> %203)
  %205 = add i64 %188, %196
  %206 = shl i64 %205, 4
  %207 = getelementptr i8, ptr %4, i64 %206
  %res.i422 = load <16 x double>, ptr %207, align 8
  %res.i423 = shufflevector <16 x double> %res.i422, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i424 = shufflevector <16 x double> %res.i422, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %208 = fneg <8 x double> %res.i424
  %209 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i423, <8 x double> %res.i417, <8 x double> %value_phi157)
  %210 = call <8 x double> @llvm.fma.v8f64(<8 x double> %208, <8 x double> %res.i418, <8 x double> %209)
  %211 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i423, <8 x double> %res.i418, <8 x double> %value_phi153)
  %212 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i424, <8 x double> %res.i417, <8 x double> %211)
  %213 = add i64 %189, %196
  %214 = shl i64 %213, 4
  %215 = getelementptr i8, ptr %4, i64 %214
  %res.i425 = load <16 x double>, ptr %215, align 8
  %res.i426 = shufflevector <16 x double> %res.i425, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i427 = shufflevector <16 x double> %res.i425, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %216 = fneg <8 x double> %res.i427
  %217 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i426, <8 x double> %res.i417, <8 x double> %value_phi158)
  %218 = call <8 x double> @llvm.fma.v8f64(<8 x double> %216, <8 x double> %res.i418, <8 x double> %217)
  %219 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i426, <8 x double> %res.i418, <8 x double> %value_phi154)
  %220 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i427, <8 x double> %res.i417, <8 x double> %219)
  %221 = add i64 %190, %196
  %222 = shl i64 %221, 4
  %223 = getelementptr i8, ptr %4, i64 %222
  %res.i428 = load <16 x double>, ptr %223, align 8
  %res.i429 = shufflevector <16 x double> %res.i428, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i430 = shufflevector <16 x double> %res.i428, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %224 = fneg <8 x double> %res.i430
  %225 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i429, <8 x double> %res.i417, <8 x double> %value_phi159)
  %226 = call <8 x double> @llvm.fma.v8f64(<8 x double> %224, <8 x double> %res.i418, <8 x double> %225)
  %227 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i429, <8 x double> %res.i418, <8 x double> %value_phi155)
  %228 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i430, <8 x double> %res.i417, <8 x double> %227)
  %.not515.not = icmp eq i64 %value_phi150, %"n::Int64"
  %229 = add nuw nsw i64 %value_phi150, 1
  br i1 %.not515.not, label %L803, label %L695

L803:                                             ; preds = %L695, %L661
  %.unbox187 = phi <8 x double> [ zeroinitializer, %L661 ], [ %204, %L695 ]
  %.unbox187.1 = phi <8 x double> [ zeroinitializer, %L661 ], [ %212, %L695 ]
  %.unbox187.2 = phi <8 x double> [ zeroinitializer, %L661 ], [ %220, %L695 ]
  %.unbox187.3 = phi <8 x double> [ zeroinitializer, %L661 ], [ %228, %L695 ]
  %.unbox186 = phi <8 x double> [ zeroinitializer, %L661 ], [ %202, %L695 ]
  %.unbox186.1 = phi <8 x double> [ zeroinitializer, %L661 ], [ %210, %L695 ]
  %.unbox186.2 = phi <8 x double> [ zeroinitializer, %L661 ], [ %218, %L695 ]
  %.unbox186.3 = phi <8 x double> [ zeroinitializer, %L661 ], [ %226, %L695 ]
  store <8 x double> %.unbox187, ptr %0, align 16
  %.sroa.6632.0..sroa_idx = getelementptr inbounds i8, ptr %0, i64 64
  store <8 x double> %.unbox187.1, ptr %.sroa.6632.0..sroa_idx, align 16
  %.sroa.7.0..sroa_idx = getelementptr inbounds i8, ptr %0, i64 128
  store <8 x double> %.unbox187.2, ptr %.sroa.7.0..sroa_idx, align 16
  %.sroa.8.0..sroa_idx = getelementptr inbounds i8, ptr %0, i64 192
  store <8 x double> %.unbox187.3, ptr %.sroa.8.0..sroa_idx, align 16
  store <8 x double> %.unbox186, ptr %1, align 16
  %.sroa.6638.0..sroa_idx = getelementptr inbounds i8, ptr %1, i64 64
  store <8 x double> %.unbox186.1, ptr %.sroa.6638.0..sroa_idx, align 16
  %.sroa.7640.0..sroa_idx = getelementptr inbounds i8, ptr %1, i64 128
  store <8 x double> %.unbox186.2, ptr %.sroa.7640.0..sroa_idx, align 16
  %.sroa.8642.0..sroa_idx = getelementptr inbounds i8, ptr %1, i64 192
  store <8 x double> %.unbox186.3, ptr %.sroa.8642.0..sroa_idx, align 16
  br i1 %8, label %pass183.us, label %pass183.3

pass183.us:                                       ; preds = %pass183.us, %L803
  %value_phi174.us = phi i64 [ %241, %pass183.us ], [ 1, %L803 ]
  %230 = add nsw i64 %value_phi174.us, -1
  %231 = getelementptr inbounds [1 x <8 x double>], ptr %1, i64 %230
  %232 = getelementptr inbounds [1 x <8 x double>], ptr %0, i64 %230
  %233 = shl i64 %value_phi174.us, 7
  %234 = shl i64 %value_phi137571, 4
  %235 = getelementptr i8, ptr %invariant.gep605, i64 %233
  %236 = getelementptr i8, ptr %235, i64 %234
  %gep606.us = getelementptr i8, ptr %236, i64 -128
  %res.i434.us = load <16 x double>, ptr %gep606.us, align 8
  %res.i435.us = shufflevector <16 x double> %res.i434.us, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i436.us = shufflevector <16 x double> %res.i434.us, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %237 = fmul <8 x double> %res.i437, %res.i435.us
  %238 = fmul <8 x double> %res.i437, %res.i436.us
  %.unbox186.us = load <8 x double>, ptr %231, align 16
  %239 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i431, <8 x double> %.unbox186.us, <8 x double> %237)
  %.unbox187.us = load <8 x double>, ptr %232, align 16
  %240 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i431, <8 x double> %.unbox187.us, <8 x double> %238)
  %res.i433.us = shufflevector <8 x double> %239, <8 x double> %240, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  store <16 x double> %res.i433.us, ptr %gep606.us, align 8
  %.not516.not.us = icmp eq i64 %value_phi174.us, 4
  %241 = add nuw nsw i64 %value_phi174.us, 1
  br i1 %.not516.not.us, label %L862, label %pass183.us

pass183.3:                                        ; preds = %L803
  %242 = fmul <8 x double> %res.i431, %.unbox186
  %243 = fmul <8 x double> %res.i431, %.unbox187
  %res.i433 = shufflevector <8 x double> %242, <8 x double> %243, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  %244 = shl i64 %value_phi137571, 4
  %gep608 = getelementptr i8, ptr %invariant.gep605, i64 %244
  store <16 x double> %res.i433, ptr %gep608, align 8
  %245 = fmul <8 x double> %res.i431, %.unbox186.1
  %246 = fmul <8 x double> %res.i431, %.unbox187.1
  %res.i433.1 = shufflevector <8 x double> %245, <8 x double> %246, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  %gep608.1 = getelementptr i8, ptr %gep608, i64 128
  store <16 x double> %res.i433.1, ptr %gep608.1, align 8
  %247 = fmul <8 x double> %res.i431, %.unbox186.2
  %248 = fmul <8 x double> %res.i431, %.unbox187.2
  %res.i433.2 = shufflevector <8 x double> %247, <8 x double> %248, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  %gep608.2 = getelementptr i8, ptr %gep608, i64 256
  store <16 x double> %res.i433.2, ptr %gep608.2, align 8
  %249 = fmul <8 x double> %res.i431, %.unbox186.3
  %250 = fmul <8 x double> %res.i431, %.unbox187.3
  %res.i433.3 = shufflevector <8 x double> %249, <8 x double> %250, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  %gep608.3 = getelementptr i8, ptr %gep608, i64 384
  store <16 x double> %res.i433.3, ptr %gep608.3, align 8
  br label %L862

L862:                                             ; preds = %pass183.3, %pass183.us
  %251 = add i64 %value_phi137571, 32
  %252 = add i64 %value_phi137571, 63
  %.not514 = icmp sgt i64 %252, %"m::Int64"
  br i1 %.not514, label %L865.preheader, label %L661

L1022.preheader:                                  ; preds = %L1019, %L865.preheader
  %value_phi191.lcssa = phi i64 [ %value_phi137.lcssa, %L865.preheader ], [ %296, %L1019 ]
  %253 = add i64 %value_phi191.lcssa, 7
  %.not520576 = icmp sgt i64 %253, %"m::Int64"
  br i1 %.not520576, label %L1125, label %L1027.lr.ph

L1027.lr.ph:                                      ; preds = %L1022.preheader
  %".n::Int64359" = call i64 @llvm.smax.i64(i64 %"n::Int64", i64 0)
  %254 = icmp slt i64 %"n::Int64", 1
  %invariant.gep619 = getelementptr i8, ptr %10, i64 -16
  %255 = insertelement <8 x double> poison, double %"\CE\B2::Float64.fr", i64 0
  %res.i466 = shufflevector <8 x double> %255, <8 x double> poison, <8 x i32> zeroinitializer
  %256 = insertelement <8 x double> poison, double %"\CE\B1::Float64", i64 0
  %res.i460 = shufflevector <8 x double> %256, <8 x double> poison, <8 x i32> zeroinitializer
  br label %L1027

L870:                                             ; preds = %L1019, %L870.lr.ph
  %value_phi191574 = phi i64 [ %value_phi137.lcssa, %L870.lr.ph ], [ %296, %L1019 ]
  br i1 %184, label %L960, label %L896.preheader

L896.preheader:                                   ; preds = %L870
  %257 = add i64 %value_phi191574, 1152921504606846975
  %258 = add i64 %value_phi191574, 7
  br label %L896

L896:                                             ; preds = %L896, %L896.preheader
  %value_phi200 = phi i64 [ %281, %L896 ], [ 1, %L896.preheader ]
  %value_phi202 = phi <8 x double> [ %272, %L896 ], [ zeroinitializer, %L896.preheader ]
  %value_phi203 = phi <8 x double> [ %280, %L896 ], [ zeroinitializer, %L896.preheader ]
  %value_phi204 = phi <8 x double> [ %270, %L896 ], [ zeroinitializer, %L896.preheader ]
  %value_phi205 = phi <8 x double> [ %278, %L896 ], [ zeroinitializer, %L896.preheader ]
  %259 = getelementptr [2 x double], ptr %9, i64 %value_phi200
  %260 = getelementptr [2 x double], ptr %259, i64 -1
  %pointerref207.sroa.0.0.copyload = load double, ptr %260, align 1
  %pointerref207.sroa.2.0..sroa_idx = getelementptr [2 x double], ptr %259, i64 -1, i64 1
  %pointerref207.sroa.2.0.copyload = load double, ptr %pointerref207.sroa.2.0..sroa_idx, align 1
  %261 = insertelement <8 x double> poison, double %pointerref207.sroa.0.0.copyload, i64 0
  %res.i439 = shufflevector <8 x double> %261, <8 x double> poison, <8 x i32> zeroinitializer
  %262 = insertelement <8 x double> poison, double %pointerref207.sroa.2.0.copyload, i64 0
  %res.i440 = shufflevector <8 x double> %262, <8 x double> poison, <8 x i32> zeroinitializer
  %263 = add nuw i64 %value_phi200, 1152921504606846975
  %264 = mul i64 %263, %"A::Array.size.sroa.0.0.copyload"
  %265 = add i64 %257, %264
  %266 = shl i64 %265, 4
  %267 = getelementptr i8, ptr %4, i64 %266
  %res.i441 = load <16 x double>, ptr %267, align 8
  %res.i442 = shufflevector <16 x double> %res.i441, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i443 = shufflevector <16 x double> %res.i441, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %268 = fneg <8 x double> %res.i443
  %269 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i442, <8 x double> %res.i439, <8 x double> %value_phi204)
  %270 = call <8 x double> @llvm.fma.v8f64(<8 x double> %268, <8 x double> %res.i440, <8 x double> %269)
  %271 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i442, <8 x double> %res.i440, <8 x double> %value_phi202)
  %272 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i443, <8 x double> %res.i439, <8 x double> %271)
  %273 = add i64 %258, %264
  %274 = shl i64 %273, 4
  %275 = getelementptr i8, ptr %4, i64 %274
  %res.i444 = load <16 x double>, ptr %275, align 8
  %res.i445 = shufflevector <16 x double> %res.i444, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i446 = shufflevector <16 x double> %res.i444, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %276 = fneg <8 x double> %res.i446
  %277 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i445, <8 x double> %res.i439, <8 x double> %value_phi205)
  %278 = call <8 x double> @llvm.fma.v8f64(<8 x double> %276, <8 x double> %res.i440, <8 x double> %277)
  %279 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i445, <8 x double> %res.i440, <8 x double> %value_phi203)
  %280 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i446, <8 x double> %res.i439, <8 x double> %279)
  %.not518.not = icmp eq i64 %value_phi200, %".n::Int64356"
  %281 = add nuw i64 %value_phi200, 1
  br i1 %.not518.not, label %L960, label %L896

L960:                                             ; preds = %L896, %L870
  %.unbox227.us.1 = phi <8 x double> [ zeroinitializer, %L870 ], [ %278, %L896 ]
  %.unbox227.us = phi <8 x double> [ zeroinitializer, %L870 ], [ %270, %L896 ]
  %.unbox228.us.1 = phi <8 x double> [ zeroinitializer, %L870 ], [ %280, %L896 ]
  %.unbox228.us = phi <8 x double> [ zeroinitializer, %L870 ], [ %272, %L896 ]
  %282 = shl i64 %value_phi191574, 4
  %283 = getelementptr i8, ptr %invariant.gep613, i64 %282
  %gep614.us.1 = getelementptr i8, ptr %283, i64 128
  br i1 %8, label %pass224.us.1, label %pass224.1

pass224.us.1:                                     ; preds = %L960
  %res.i450.us = load <16 x double>, ptr %283, align 8
  %res.i451.us = shufflevector <16 x double> %res.i450.us, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i452.us = shufflevector <16 x double> %res.i450.us, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %284 = fmul <8 x double> %res.i453, %res.i451.us
  %285 = fmul <8 x double> %res.i453, %res.i452.us
  %286 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i447, <8 x double> %.unbox227.us, <8 x double> %284)
  %287 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i447, <8 x double> %.unbox228.us, <8 x double> %285)
  %res.i449.us = shufflevector <8 x double> %286, <8 x double> %287, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  store <16 x double> %res.i449.us, ptr %283, align 8
  %res.i450.us.1 = load <16 x double>, ptr %gep614.us.1, align 8
  %res.i451.us.1 = shufflevector <16 x double> %res.i450.us.1, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i452.us.1 = shufflevector <16 x double> %res.i450.us.1, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %288 = fmul <8 x double> %res.i453, %res.i451.us.1
  %289 = fmul <8 x double> %res.i453, %res.i452.us.1
  %290 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i447, <8 x double> %.unbox227.us.1, <8 x double> %288)
  %291 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i447, <8 x double> %.unbox228.us.1, <8 x double> %289)
  %res.i449.us.1 = shufflevector <8 x double> %290, <8 x double> %291, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  br label %L1019

pass224.1:                                        ; preds = %L960
  %292 = fmul <8 x double> %res.i447, %.unbox227.us
  %293 = fmul <8 x double> %res.i447, %.unbox228.us
  %res.i449 = shufflevector <8 x double> %292, <8 x double> %293, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  store <16 x double> %res.i449, ptr %283, align 8
  %294 = fmul <8 x double> %res.i447, %.unbox227.us.1
  %295 = fmul <8 x double> %res.i447, %.unbox228.us.1
  %res.i449.1 = shufflevector <8 x double> %294, <8 x double> %295, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  br label %L1019

L1019:                                            ; preds = %pass224.1, %pass224.us.1
  %storemerge = phi <16 x double> [ %res.i449.1, %pass224.1 ], [ %res.i449.us.1, %pass224.us.1 ]
  store <16 x double> %storemerge, ptr %gep614.us.1, align 8
  %296 = add i64 %value_phi191574, 16
  %297 = add i64 %value_phi191574, 31
  %.not517 = icmp sgt i64 %297, %"m::Int64"
  br i1 %.not517, label %L1022.preheader, label %L870

L1027:                                            ; preds = %L1104, %L1027.lr.ph
  %value_phi232577 = phi i64 [ %value_phi191.lcssa, %L1027.lr.ph ], [ %319, %L1104 ]
  br i1 %254, label %L1083, label %L1045.preheader

L1045.preheader:                                  ; preds = %L1027
  %298 = add i64 %value_phi232577, 1152921504606846975
  br label %L1045

L1045:                                            ; preds = %L1045, %L1045.preheader
  %value_phi237 = phi i64 [ %313, %L1045 ], [ 1, %L1045.preheader ]
  %value_phi239 = phi <8 x double> [ %312, %L1045 ], [ zeroinitializer, %L1045.preheader ]
  %value_phi240 = phi <8 x double> [ %310, %L1045 ], [ zeroinitializer, %L1045.preheader ]
  %299 = getelementptr [2 x double], ptr %9, i64 %value_phi237
  %300 = getelementptr [2 x double], ptr %299, i64 -1
  %pointerref242.sroa.0.0.copyload = load double, ptr %300, align 1
  %pointerref242.sroa.2.0..sroa_idx = getelementptr [2 x double], ptr %299, i64 -1, i64 1
  %pointerref242.sroa.2.0.copyload = load double, ptr %pointerref242.sroa.2.0..sroa_idx, align 1
  %301 = insertelement <8 x double> poison, double %pointerref242.sroa.0.0.copyload, i64 0
  %res.i455 = shufflevector <8 x double> %301, <8 x double> poison, <8 x i32> zeroinitializer
  %302 = insertelement <8 x double> poison, double %pointerref242.sroa.2.0.copyload, i64 0
  %res.i456 = shufflevector <8 x double> %302, <8 x double> poison, <8 x i32> zeroinitializer
  %303 = add nuw i64 %value_phi237, 1152921504606846975
  %304 = mul i64 %303, %"A::Array.size.sroa.0.0.copyload"
  %305 = add i64 %298, %304
  %306 = shl i64 %305, 4
  %307 = getelementptr i8, ptr %4, i64 %306
  %res.i457 = load <16 x double>, ptr %307, align 8
  %res.i458 = shufflevector <16 x double> %res.i457, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i459 = shufflevector <16 x double> %res.i457, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %308 = fneg <8 x double> %res.i459
  %309 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i458, <8 x double> %res.i455, <8 x double> %value_phi240)
  %310 = call <8 x double> @llvm.fma.v8f64(<8 x double> %308, <8 x double> %res.i456, <8 x double> %309)
  %311 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i458, <8 x double> %res.i456, <8 x double> %value_phi239)
  %312 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i459, <8 x double> %res.i455, <8 x double> %311)
  %.not521.not = icmp eq i64 %value_phi237, %".n::Int64359"
  %313 = add nuw i64 %value_phi237, 1
  br i1 %.not521.not, label %L1083, label %L1045

L1083:                                            ; preds = %L1045, %L1027
  %value_phi246 = phi <8 x double> [ zeroinitializer, %L1027 ], [ %312, %L1045 ]
  %value_phi247 = phi <8 x double> [ zeroinitializer, %L1027 ], [ %310, %L1045 ]
  %314 = shl i64 %value_phi232577, 4
  br i1 %8, label %L1090, label %L1104

L1090:                                            ; preds = %L1083
  %gep620 = getelementptr i8, ptr %invariant.gep619, i64 %314
  %res.i463 = load <16 x double>, ptr %gep620, align 8
  %res.i464 = shufflevector <16 x double> %res.i463, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i465 = shufflevector <16 x double> %res.i463, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %315 = fmul <8 x double> %res.i466, %res.i464
  %316 = fmul <8 x double> %res.i466, %res.i465
  br label %L1104

L1104:                                            ; preds = %L1090, %L1083
  %value_phi248 = phi <8 x double> [ %315, %L1090 ], [ <double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00>, %L1083 ]
  %value_phi249 = phi <8 x double> [ %316, %L1090 ], [ <double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00>, %L1083 ]
  %317 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i460, <8 x double> %value_phi247, <8 x double> %value_phi248)
  %318 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i460, <8 x double> %value_phi246, <8 x double> %value_phi249)
  %res.i462 = shufflevector <8 x double> %317, <8 x double> %318, <16 x i32> <i32 0, i32 8, i32 1, i32 9, i32 2, i32 10, i32 3, i32 11, i32 4, i32 12, i32 5, i32 13, i32 6, i32 14, i32 7, i32 15>
  %gep622 = getelementptr i8, ptr %invariant.gep619, i64 %314
  store <16 x double> %res.i462, ptr %gep622, align 8
  %319 = add i64 %value_phi232577, 8
  %320 = add i64 %value_phi232577, 15
  %.not520 = icmp sgt i64 %320, %"m::Int64"
  br i1 %.not520, label %L1125, label %L1027

L1125:                                            ; preds = %L1104, %L1022.preheader
  %value_phi232.lcssa = phi i64 [ %value_phi191.lcssa, %L1022.preheader ], [ %319, %L1104 ]
  %321 = add i64 %value_phi232.lcssa, 3
  %.not522 = icmp sgt i64 %321, %"m::Int64"
  br i1 %.not522, label %L1224, label %L1129

L1129:                                            ; preds = %L1125
  %".n::Int64360" = call i64 @llvm.smax.i64(i64 %"n::Int64", i64 0)
  %322 = icmp slt i64 %"n::Int64", 1
  br i1 %322, label %L1185, label %L1147.preheader

L1147.preheader:                                  ; preds = %L1129
  %323 = add i64 %value_phi232.lcssa, 1152921504606846975
  br label %L1147

L1147:                                            ; preds = %L1147, %L1147.preheader
  %value_phi254 = phi i64 [ %338, %L1147 ], [ 1, %L1147.preheader ]
  %value_phi256 = phi <4 x double> [ %337, %L1147 ], [ zeroinitializer, %L1147.preheader ]
  %value_phi257 = phi <4 x double> [ %335, %L1147 ], [ zeroinitializer, %L1147.preheader ]
  %324 = getelementptr [2 x double], ptr %9, i64 %value_phi254
  %325 = getelementptr [2 x double], ptr %324, i64 -1
  %pointerref259.sroa.0.0.copyload = load double, ptr %325, align 1
  %pointerref259.sroa.2.0..sroa_idx = getelementptr [2 x double], ptr %324, i64 -1, i64 1
  %pointerref259.sroa.2.0.copyload = load double, ptr %pointerref259.sroa.2.0..sroa_idx, align 1
  %326 = insertelement <4 x double> poison, double %pointerref259.sroa.0.0.copyload, i64 0
  %res.i468 = shufflevector <4 x double> %326, <4 x double> poison, <4 x i32> zeroinitializer
  %327 = insertelement <4 x double> poison, double %pointerref259.sroa.2.0.copyload, i64 0
  %res.i469 = shufflevector <4 x double> %327, <4 x double> poison, <4 x i32> zeroinitializer
  %328 = add nuw i64 %value_phi254, 1152921504606846975
  %329 = mul i64 %328, %"A::Array.size.sroa.0.0.copyload"
  %330 = add i64 %323, %329
  %331 = shl i64 %330, 4
  %332 = getelementptr i8, ptr %4, i64 %331
  %res.i470 = load <8 x double>, ptr %332, align 8
  %res.i471 = shufflevector <8 x double> %res.i470, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i472 = shufflevector <8 x double> %res.i470, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %333 = fneg <4 x double> %res.i472
  %334 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i471, <4 x double> %res.i468, <4 x double> %value_phi257)
  %335 = call <4 x double> @llvm.fma.v4f64(<4 x double> %333, <4 x double> %res.i469, <4 x double> %334)
  %336 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i471, <4 x double> %res.i469, <4 x double> %value_phi256)
  %337 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i472, <4 x double> %res.i468, <4 x double> %336)
  %.not523.not = icmp eq i64 %value_phi254, %".n::Int64360"
  %338 = add nuw i64 %value_phi254, 1
  br i1 %.not523.not, label %L1185, label %L1147

L1185:                                            ; preds = %L1147, %L1129
  %value_phi263 = phi <4 x double> [ zeroinitializer, %L1129 ], [ %337, %L1147 ]
  %value_phi264 = phi <4 x double> [ zeroinitializer, %L1129 ], [ %335, %L1147 ]
  %339 = shl i64 %value_phi232.lcssa, 4
  br i1 %8, label %L1192, label %L1206

L1192:                                            ; preds = %L1185
  %340 = getelementptr i8, ptr %10, i64 %339
  %341 = getelementptr i8, ptr %340, i64 -16
  %res.i496 = load <8 x double>, ptr %341, align 8
  %res.i497 = shufflevector <8 x double> %res.i496, <8 x double> poison, <4 x i32> <i32 0, i32 2, i32 4, i32 6>
  %res.i498 = shufflevector <8 x double> %res.i496, <8 x double> poison, <4 x i32> <i32 1, i32 3, i32 5, i32 7>
  %342 = insertelement <4 x double> poison, double %"\CE\B2::Float64.fr", i64 0
  %res.i499 = shufflevector <4 x double> %342, <4 x double> poison, <4 x i32> zeroinitializer
  %343 = fmul <4 x double> %res.i499, %res.i497
  %344 = fmul <4 x double> %res.i499, %res.i498
  br label %L1206

L1206:                                            ; preds = %L1192, %L1185
  %value_phi265 = phi <4 x double> [ %343, %L1192 ], [ <double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00>, %L1185 ]
  %value_phi266 = phi <4 x double> [ %344, %L1192 ], [ <double -0.000000e+00, double -0.000000e+00, double -0.000000e+00, double -0.000000e+00>, %L1185 ]
  %345 = insertelement <4 x double> poison, double %"\CE\B1::Float64", i64 0
  %res.i473 = shufflevector <4 x double> %345, <4 x double> poison, <4 x i32> zeroinitializer
  %346 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i473, <4 x double> %value_phi264, <4 x double> %value_phi265)
  %347 = call <4 x double> @llvm.fma.v4f64(<4 x double> %res.i473, <4 x double> %value_phi263, <4 x double> %value_phi266)
  %res.i475 = shufflevector <4 x double> %346, <4 x double> %347, <8 x i32> <i32 0, i32 4, i32 1, i32 5, i32 2, i32 6, i32 3, i32 7>
  %348 = getelementptr i8, ptr %10, i64 %339
  %349 = getelementptr i8, ptr %348, i64 -16
  store <8 x double> %res.i475, ptr %349, align 8
  %350 = add i64 %value_phi232.lcssa, 4
  br label %L1224

L1224:                                            ; preds = %L1206, %L1125
  %value_phi267 = phi i64 [ %350, %L1206 ], [ %value_phi232.lcssa, %L1125 ]
  %351 = add i64 %value_phi267, 1
  %.not524 = icmp sgt i64 %351, %"m::Int64"
  br i1 %.not524, label %L1324, label %L1229

L1229:                                            ; preds = %L1224
  %".n::Int64361" = call i64 @llvm.smax.i64(i64 %"n::Int64", i64 0)
  %352 = icmp slt i64 %"n::Int64", 1
  br i1 %352, label %L1285, label %L1247.preheader

L1247.preheader:                                  ; preds = %L1229
  %353 = add i64 %value_phi267, 1152921504606846975
  br label %L1247

L1247:                                            ; preds = %L1247, %L1247.preheader
  %value_phi272 = phi i64 [ %368, %L1247 ], [ 1, %L1247.preheader ]
  %value_phi274 = phi <2 x double> [ %367, %L1247 ], [ zeroinitializer, %L1247.preheader ]
  %value_phi275 = phi <2 x double> [ %365, %L1247 ], [ zeroinitializer, %L1247.preheader ]
  %354 = getelementptr [2 x double], ptr %9, i64 %value_phi272
  %355 = getelementptr [2 x double], ptr %354, i64 -1
  %pointerref277.sroa.0.0.copyload = load double, ptr %355, align 1
  %pointerref277.sroa.2.0..sroa_idx = getelementptr [2 x double], ptr %354, i64 -1, i64 1
  %pointerref277.sroa.2.0.copyload = load double, ptr %pointerref277.sroa.2.0..sroa_idx, align 1
  %356 = insertelement <2 x double> poison, double %pointerref277.sroa.0.0.copyload, i64 0
  %res.i476 = shufflevector <2 x double> %356, <2 x double> poison, <2 x i32> zeroinitializer
  %357 = insertelement <2 x double> poison, double %pointerref277.sroa.2.0.copyload, i64 0
  %res.i477 = shufflevector <2 x double> %357, <2 x double> poison, <2 x i32> zeroinitializer
  %358 = add nuw i64 %value_phi272, 1152921504606846975
  %359 = mul i64 %358, %"A::Array.size.sroa.0.0.copyload"
  %360 = add i64 %353, %359
  %361 = shl i64 %360, 4
  %362 = getelementptr i8, ptr %4, i64 %361
  %res.i478 = load <4 x double>, ptr %362, align 8
  %res.i479 = shufflevector <4 x double> %res.i478, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i480 = shufflevector <4 x double> %res.i478, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %363 = fneg <2 x double> %res.i480
  %364 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i479, <2 x double> %res.i476, <2 x double> %value_phi275)
  %365 = call <2 x double> @llvm.fma.v2f64(<2 x double> %363, <2 x double> %res.i477, <2 x double> %364)
  %366 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i479, <2 x double> %res.i477, <2 x double> %value_phi274)
  %367 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i480, <2 x double> %res.i476, <2 x double> %366)
  %.not525.not = icmp eq i64 %value_phi272, %".n::Int64361"
  %368 = add nuw i64 %value_phi272, 1
  br i1 %.not525.not, label %L1285, label %L1247

L1285:                                            ; preds = %L1247, %L1229
  %value_phi281 = phi <2 x double> [ zeroinitializer, %L1229 ], [ %367, %L1247 ]
  %value_phi282 = phi <2 x double> [ zeroinitializer, %L1229 ], [ %365, %L1247 ]
  %369 = shl i64 %value_phi267, 4
  br i1 %8, label %L1292, label %L1306

L1292:                                            ; preds = %L1285
  %370 = getelementptr i8, ptr %10, i64 %369
  %371 = getelementptr i8, ptr %370, i64 -16
  %res.i491 = load <4 x double>, ptr %371, align 8
  %res.i492 = shufflevector <4 x double> %res.i491, <4 x double> poison, <2 x i32> <i32 0, i32 2>
  %res.i493 = shufflevector <4 x double> %res.i491, <4 x double> poison, <2 x i32> <i32 1, i32 3>
  %372 = insertelement <2 x double> poison, double %"\CE\B2::Float64.fr", i64 0
  %res.i494 = shufflevector <2 x double> %372, <2 x double> poison, <2 x i32> zeroinitializer
  %373 = fmul <2 x double> %res.i494, %res.i492
  %374 = fmul <2 x double> %res.i494, %res.i493
  br label %L1306

L1306:                                            ; preds = %L1292, %L1285
  %value_phi283 = phi <2 x double> [ %373, %L1292 ], [ <double -0.000000e+00, double -0.000000e+00>, %L1285 ]
  %value_phi284 = phi <2 x double> [ %374, %L1292 ], [ <double -0.000000e+00, double -0.000000e+00>, %L1285 ]
  %375 = insertelement <2 x double> poison, double %"\CE\B1::Float64", i64 0
  %res.i481 = shufflevector <2 x double> %375, <2 x double> poison, <2 x i32> zeroinitializer
  %376 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i481, <2 x double> %value_phi282, <2 x double> %value_phi283)
  %377 = call <2 x double> @llvm.fma.v2f64(<2 x double> %res.i481, <2 x double> %value_phi281, <2 x double> %value_phi284)
  %res.i483 = shufflevector <2 x double> %376, <2 x double> %377, <4 x i32> <i32 0, i32 2, i32 1, i32 3>
  %378 = getelementptr i8, ptr %10, i64 %369
  %379 = getelementptr i8, ptr %378, i64 -16
  store <4 x double> %res.i483, ptr %379, align 8
  %380 = add i64 %value_phi267, 2
  br label %L1324

L1324:                                            ; preds = %L1306, %L1224
  %value_phi285 = phi i64 [ %380, %L1306 ], [ %value_phi267, %L1224 ]
  %.not526 = icmp sgt i64 %value_phi285, %"m::Int64"
  br i1 %.not526, label %L1430, label %L1329

L1329:                                            ; preds = %L1324
  %".n::Int64362" = call i64 @llvm.smax.i64(i64 %"n::Int64", i64 0)
  %381 = icmp slt i64 %"n::Int64", 1
  br i1 %381, label %L1385, label %L1347.preheader

L1347.preheader:                                  ; preds = %L1329
  %382 = add i64 %value_phi285, 1152921504606846975
  br label %L1347

L1347:                                            ; preds = %L1347, %L1347.preheader
  %value_phi290 = phi i64 [ %397, %L1347 ], [ 1, %L1347.preheader ]
  %value_phi292 = phi <1 x double> [ %396, %L1347 ], [ zeroinitializer, %L1347.preheader ]
  %value_phi293 = phi <1 x double> [ %394, %L1347 ], [ zeroinitializer, %L1347.preheader ]
  %383 = getelementptr [2 x double], ptr %9, i64 %value_phi290
  %384 = getelementptr [2 x double], ptr %383, i64 -1
  %pointerref295.sroa.0.0.copyload = load double, ptr %384, align 1
  %pointerref295.sroa.2.0..sroa_idx = getelementptr [2 x double], ptr %383, i64 -1, i64 1
  %pointerref295.sroa.2.0.copyload = load double, ptr %pointerref295.sroa.2.0..sroa_idx, align 1
  %385 = insertelement <1 x double> poison, double %pointerref295.sroa.0.0.copyload, i64 0
  %386 = insertelement <1 x double> poison, double %pointerref295.sroa.2.0.copyload, i64 0
  %387 = add nuw i64 %value_phi290, 1152921504606846975
  %388 = mul i64 %387, %"A::Array.size.sroa.0.0.copyload"
  %389 = add i64 %382, %388
  %390 = shl i64 %389, 4
  %391 = getelementptr i8, ptr %4, i64 %390
  %res.i484 = load <2 x double>, ptr %391, align 8
  %res.i485 = shufflevector <2 x double> %res.i484, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i486 = shufflevector <2 x double> %res.i484, <2 x double> poison, <1 x i32> <i32 1>
  %392 = fneg <1 x double> %res.i486
  %393 = call <1 x double> @llvm.fma.v1f64(<1 x double> %res.i485, <1 x double> %385, <1 x double> %value_phi293)
  %394 = call <1 x double> @llvm.fma.v1f64(<1 x double> %392, <1 x double> %386, <1 x double> %393)
  %395 = call <1 x double> @llvm.fma.v1f64(<1 x double> %res.i485, <1 x double> %386, <1 x double> %value_phi292)
  %396 = call <1 x double> @llvm.fma.v1f64(<1 x double> %res.i486, <1 x double> %385, <1 x double> %395)
  %.not527.not = icmp eq i64 %value_phi290, %".n::Int64362"
  %397 = add nuw i64 %value_phi290, 1
  br i1 %.not527.not, label %L1385, label %L1347

L1385:                                            ; preds = %L1347, %L1329
  %value_phi299 = phi <1 x double> [ zeroinitializer, %L1329 ], [ %396, %L1347 ]
  %value_phi300 = phi <1 x double> [ zeroinitializer, %L1329 ], [ %394, %L1347 ]
  %398 = shl i64 %value_phi285, 4
  br i1 %8, label %L1392, label %L1406

L1392:                                            ; preds = %L1385
  %399 = getelementptr i8, ptr %10, i64 %398
  %400 = getelementptr i8, ptr %399, i64 -16
  %res.i488 = load <2 x double>, ptr %400, align 8
  %res.i489 = shufflevector <2 x double> %res.i488, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i490 = shufflevector <2 x double> %res.i488, <2 x double> poison, <1 x i32> <i32 1>
  %401 = insertelement <1 x double> poison, double %"\CE\B2::Float64.fr", i64 0
  %402 = fmul <1 x double> %401, %res.i489
  %403 = fmul <1 x double> %401, %res.i490
  br label %L1406

L1406:                                            ; preds = %L1392, %L1385
  %value_phi301 = phi <1 x double> [ %402, %L1392 ], [ <double -0.000000e+00>, %L1385 ]
  %value_phi302 = phi <1 x double> [ %403, %L1392 ], [ <double -0.000000e+00>, %L1385 ]
  %404 = insertelement <1 x double> poison, double %"\CE\B1::Float64", i64 0
  %405 = call <1 x double> @llvm.fma.v1f64(<1 x double> %404, <1 x double> %value_phi300, <1 x double> %value_phi301)
  %406 = call <1 x double> @llvm.fma.v1f64(<1 x double> %404, <1 x double> %value_phi299, <1 x double> %value_phi302)
  %res.i487 = shufflevector <1 x double> %405, <1 x double> %406, <2 x i32> <i32 0, i32 1>
  %407 = getelementptr i8, ptr %10, i64 %398
  %408 = getelementptr i8, ptr %407, i64 -16
  store <2 x double> %res.i487, ptr %408, align 8
  br label %L1430

L1430:                                            ; preds = %L1406, %L1324, %L631, %L597
  ret void

pass39:                                           ; preds = %pass39, %L191
  %value_phi32 = phi i64 [ 1, %L191 ], [ %422, %pass39 ]
  %value_phi34 = phi <8 x double> [ %res.i378, %L191 ], [ %419, %pass39 ]
  %value_phi35 = phi <8 x double> [ %res.i379, %L191 ], [ %421, %pass39 ]
  %409 = add nsw i64 %value_phi32, -1
  %410 = add i64 %52, %value_phi32
  %411 = mul i64 %410, %"A::Array.size.sroa.0.0.copyload"
  %412 = add i64 %54, %411
  %413 = shl i64 %412, 4
  %414 = getelementptr i8, ptr %4, i64 %413
  %res.i380 = load <16 x double>, ptr %414, align 8
  %res.i382 = shufflevector <16 x double> %res.i380, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %res.i381 = shufflevector <16 x double> %res.i380, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %415 = getelementptr inbounds [1 x <8 x double>], ptr %"new::Tuple", i64 %409
  %416 = getelementptr inbounds [1 x <8 x double>], ptr %"new::Tuple30", i64 %409
  %417 = fneg <8 x double> %res.i382
  %.unbox = load <8 x double>, ptr %415, align 16
  %418 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i381, <8 x double> %.unbox, <8 x double> %value_phi34)
  %.unbox40 = load <8 x double>, ptr %416, align 16
  %419 = call <8 x double> @llvm.fma.v8f64(<8 x double> %417, <8 x double> %.unbox40, <8 x double> %418)
  %420 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i381, <8 x double> %.unbox40, <8 x double> %value_phi35)
  %421 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i382, <8 x double> %.unbox, <8 x double> %420)
  %.not505.not = icmp eq i64 %value_phi32, 4
  %422 = add nuw nsw i64 %value_phi32, 1
  br i1 %.not505.not, label %L244, label %pass39
}
