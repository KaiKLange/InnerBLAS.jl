; Function Signature: gemv_kernel!(InnerBLAS.Vectorized{8, 1}, InnerBLAS.UnitStride, InnerBLAS.Trans, Float64, Array{Base.Complex{Float64}, 2}, Array{Base.Complex{Float64}, 1}, Float64, Array{Base.Complex{Float64}, 1}, Int64, Int64, Nothing)
; Function Attrs: noinline
define void @"julia_gemv_kernel!_4739"(double %"\CE\B1::Float64", ptr noundef nonnull align 8 dereferenceable(32) %"A::Array", ptr noundef nonnull align 8 dereferenceable(24) %"x::Array", double %"\CE\B2::Float64", ptr noundef nonnull align 8 dereferenceable(24) %"y::Array", i64 signext %"m::Int64", i64 signext %"n::Int64") #0 {
top:
  %0 = icmp sgt i64 %"m::Int64", 4611686018427387903
  br i1 %0, label %L4, label %L6

L4:                                               ; preds = %top
  call void @j_throw_vectorized_length_4800(ptr nonnull @"jl_sym#gemv!#4801.jit", i64 signext %"m::Int64") #8
  unreachable

L6:                                               ; preds = %top
  %1 = icmp sgt i64 %"n::Int64", 4611686018427387903
  br i1 %1, label %L9, label %L11

L9:                                               ; preds = %L6
  call void @j_throw_vectorized_length_4800(ptr nonnull @"jl_sym#gemv!#4801.jit", i64 signext %"n::Int64") #8
  unreachable

L11:                                              ; preds = %L6
  %2 = load ptr, ptr %"A::Array", align 8
  %"A::Array.size_ptr" = getelementptr inbounds i8, ptr %"A::Array", i64 16
  %"A::Array.size.sroa.0.0.copyload" = load i64, ptr %"A::Array.size_ptr", align 8
  %3 = load ptr, ptr %"x::Array", align 8
  %4 = load ptr, ptr %"y::Array", align 8
  %.not130 = icmp slt i64 %"m::Int64", 1
  br i1 %.not130, label %L216.preheader, label %L32.lr.ph

L32.lr.ph:                                        ; preds = %L11
  %.not113118 = icmp slt i64 %"n::Int64", 8
  %invariant.gep = getelementptr i8, ptr %3, i64 -16
  %5 = fcmp une double %"\CE\B2::Float64", 0.000000e+00
  br i1 %.not113118, label %L32.lr.ph.split.us, label %L32

L32.lr.ph.split.us:                               ; preds = %L32.lr.ph
  br i1 %5, label %L32.us.us, label %L32.us

L32.us.us:                                        ; preds = %L178.us.us, %L32.lr.ph.split.us
  %value_phi131.us.us = phi i64 [ %34, %L178.us.us ], [ 1, %L32.lr.ph.split.us ]
  %.not114124.us.us = icmp slt i64 %"n::Int64", 1
  br i1 %.not114124.us.us, label %L178.us.us, label %L176.lr.ph.us.us

L176.us.us:                                       ; preds = %L176.lr.ph.us.us, %L176.us.us
  %value_phi12127.us.us = phi i64 [ 1, %L176.lr.ph.us.us ], [ %21, %L176.us.us ]
  %6 = phi <2 x double> [ zeroinitializer, %L176.lr.ph.us.us ], [ %20, %L176.us.us ]
  %7 = getelementptr [2 x double], ptr %3, i64 %value_phi12127.us.us
  %8 = getelementptr [2 x double], ptr %7, i64 -1
  %9 = add i64 %37, %value_phi12127.us.us
  %10 = shl i64 %9, 4
  %11 = getelementptr i8, ptr %2, i64 %10
  %pointerref13.sroa.0.0.copyload.us.us = load double, ptr %11, align 1
  %pointerref13.sroa.5.0..sroa_idx.us.us = getelementptr inbounds i8, ptr %11, i64 8
  %pointerref13.sroa.5.0.copyload.us.us = load double, ptr %pointerref13.sroa.5.0..sroa_idx.us.us, align 1
  %12 = fneg double %pointerref13.sroa.5.0.copyload.us.us
  %13 = load <2 x double>, ptr %8, align 1
  %14 = shufflevector <2 x double> %13, <2 x double> poison, <2 x i32> <i32 1, i32 0>
  %15 = insertelement <2 x double> poison, double %pointerref13.sroa.0.0.copyload.us.us, i64 0
  %16 = shufflevector <2 x double> %15, <2 x double> poison, <2 x i32> zeroinitializer
  %17 = call <2 x double> @llvm.fma.v2f64(<2 x double> %16, <2 x double> %13, <2 x double> %6)
  %18 = insertelement <2 x double> poison, double %12, i64 0
  %19 = insertelement <2 x double> %18, double %pointerref13.sroa.5.0.copyload.us.us, i64 1
  %20 = call <2 x double> @llvm.fma.v2f64(<2 x double> %19, <2 x double> %14, <2 x double> %17)
  %21 = add i64 %value_phi12127.us.us, 1
  %.not114.us.us = icmp sgt i64 %21, %"n::Int64"
  br i1 %.not114.us.us, label %L178.us.us, label %L176.us.us

L178.us.us:                                       ; preds = %L176.us.us, %L32.us.us
  %22 = phi <2 x double> [ zeroinitializer, %L32.us.us ], [ %20, %L176.us.us ]
  %23 = fadd <2 x double> %22, zeroinitializer
  %24 = getelementptr [2 x double], ptr %4, i64 %value_phi131.us.us
  %25 = getelementptr [2 x double], ptr %24, i64 -1
  %pointerset_idx.us.us = shl i64 %value_phi131.us.us, 4
  %26 = getelementptr i8, ptr %4, i64 %pointerset_idx.us.us
  %pointerset_ptr.us.us = getelementptr i8, ptr %26, i64 -16
  %27 = load <2 x double>, ptr %25, align 1
  %28 = insertelement <2 x double> poison, double %"\CE\B2::Float64", i64 0
  %29 = shufflevector <2 x double> %28, <2 x double> poison, <2 x i32> zeroinitializer
  %30 = fmul <2 x double> %27, %29
  %31 = insertelement <2 x double> poison, double %"\CE\B1::Float64", i64 0
  %32 = shufflevector <2 x double> %31, <2 x double> poison, <2 x i32> zeroinitializer
  %33 = call <2 x double> @llvm.fma.v2f64(<2 x double> %32, <2 x double> %23, <2 x double> %30)
  store <2 x double> %33, ptr %pointerset_ptr.us.us, align 1
  %34 = add i64 %value_phi131.us.us, 1
  %.not.us.us = icmp sgt i64 %34, %"m::Int64"
  br i1 %.not.us.us, label %L216.preheader, label %L32.us.us

L176.lr.ph.us.us:                                 ; preds = %L32.us.us
  %35 = add i64 %value_phi131.us.us, 1152921504606846975
  %36 = mul i64 %35, %"A::Array.size.sroa.0.0.copyload"
  %37 = add i64 %36, 1152921504606846975
  br label %L176.us.us

L32.us:                                           ; preds = %L178.us, %L32.lr.ph.split.us
  %value_phi131.us = phi i64 [ %60, %L178.us ], [ 1, %L32.lr.ph.split.us ]
  %.not114124.us = icmp slt i64 %"n::Int64", 1
  br i1 %.not114124.us, label %L178.us, label %L176.lr.ph.us

L176.us:                                          ; preds = %L176.lr.ph.us, %L176.us
  %value_phi12127.us = phi i64 [ 1, %L176.lr.ph.us ], [ %53, %L176.us ]
  %38 = phi <2 x double> [ zeroinitializer, %L176.lr.ph.us ], [ %52, %L176.us ]
  %39 = getelementptr [2 x double], ptr %3, i64 %value_phi12127.us
  %40 = getelementptr [2 x double], ptr %39, i64 -1
  %41 = add i64 %63, %value_phi12127.us
  %42 = shl i64 %41, 4
  %43 = getelementptr i8, ptr %2, i64 %42
  %pointerref13.sroa.0.0.copyload.us = load double, ptr %43, align 1
  %pointerref13.sroa.5.0..sroa_idx.us = getelementptr inbounds i8, ptr %43, i64 8
  %pointerref13.sroa.5.0.copyload.us = load double, ptr %pointerref13.sroa.5.0..sroa_idx.us, align 1
  %44 = fneg double %pointerref13.sroa.5.0.copyload.us
  %45 = load <2 x double>, ptr %40, align 1
  %46 = shufflevector <2 x double> %45, <2 x double> poison, <2 x i32> <i32 1, i32 0>
  %47 = insertelement <2 x double> poison, double %pointerref13.sroa.0.0.copyload.us, i64 0
  %48 = shufflevector <2 x double> %47, <2 x double> poison, <2 x i32> zeroinitializer
  %49 = call <2 x double> @llvm.fma.v2f64(<2 x double> %48, <2 x double> %45, <2 x double> %38)
  %50 = insertelement <2 x double> poison, double %44, i64 0
  %51 = insertelement <2 x double> %50, double %pointerref13.sroa.5.0.copyload.us, i64 1
  %52 = call <2 x double> @llvm.fma.v2f64(<2 x double> %51, <2 x double> %46, <2 x double> %49)
  %53 = add i64 %value_phi12127.us, 1
  %.not114.us = icmp sgt i64 %53, %"n::Int64"
  br i1 %.not114.us, label %L178.us, label %L176.us

L178.us:                                          ; preds = %L176.us, %L32.us
  %54 = phi <2 x double> [ zeroinitializer, %L32.us ], [ %52, %L176.us ]
  %55 = fadd <2 x double> %54, zeroinitializer
  %pointerset_idx.us = shl i64 %value_phi131.us, 4
  %56 = getelementptr i8, ptr %4, i64 %pointerset_idx.us
  %pointerset_ptr.us = getelementptr i8, ptr %56, i64 -16
  %57 = insertelement <2 x double> poison, double %"\CE\B1::Float64", i64 0
  %58 = shufflevector <2 x double> %57, <2 x double> poison, <2 x i32> zeroinitializer
  %59 = fmul <2 x double> %55, %58
  store <2 x double> %59, ptr %pointerset_ptr.us, align 1
  %60 = add i64 %value_phi131.us, 1
  %.not.us = icmp sgt i64 %60, %"m::Int64"
  br i1 %.not.us, label %L216.preheader, label %L32.us

L176.lr.ph.us:                                    ; preds = %L32.us
  %61 = add i64 %value_phi131.us, 1152921504606846975
  %62 = mul i64 %61, %"A::Array.size.sroa.0.0.copyload"
  %63 = add i64 %62, 1152921504606846975
  br label %L176.us

L216.preheader:                                   ; preds = %L208, %L178.us, %L178.us.us, %L11
  %value_phi.lcssa = phi i64 [ 1, %L11 ], [ %34, %L178.us.us ], [ %60, %L178.us ], [ %119, %L208 ]
  %.not115146 = icmp sgt i64 %value_phi.lcssa, %"m::Int64"
  br i1 %.not115146, label %L404, label %L219.lr.ph

L219.lr.ph:                                       ; preds = %L216.preheader
  %.not116133 = icmp slt i64 %"n::Int64", 8
  %invariant.gep149 = getelementptr i8, ptr %3, i64 -16
  %64 = fcmp une double %"\CE\B2::Float64", 0.000000e+00
  %65 = insertelement <2 x double> poison, double %"\CE\B1::Float64", i64 0
  %66 = shufflevector <2 x double> %65, <2 x double> poison, <2 x i32> zeroinitializer
  %67 = insertelement <2 x double> poison, double %"\CE\B2::Float64", i64 0
  %68 = shufflevector <2 x double> %67, <2 x double> poison, <2 x i32> zeroinitializer
  br label %L219

L32:                                              ; preds = %L208, %L32.lr.ph
  %value_phi131 = phi i64 [ %119, %L208 ], [ 1, %L32.lr.ph ]
  %69 = add i64 %value_phi131, 1152921504606846975
  %70 = mul i64 %69, %"A::Array.size.sroa.0.0.copyload"
  %71 = add i64 %70, 1152921504606846975
  br label %L45

L45:                                              ; preds = %L45, %L32
  %value_phi5121 = phi <8 x double> [ zeroinitializer, %L32 ], [ %78, %L45 ]
  %value_phi2120 = phi <8 x double> [ zeroinitializer, %L32 ], [ %80, %L45 ]
  %value_phi1119 = phi i64 [ 1, %L32 ], [ %81, %L45 ]
  %72 = shl i64 %value_phi1119, 4
  %gep = getelementptr i8, ptr %invariant.gep, i64 %72
  %res.i = load <16 x double>, ptr %gep, align 8
  %res.i78 = shufflevector <16 x double> %res.i, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i79 = shufflevector <16 x double> %res.i, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %73 = add i64 %71, %value_phi1119
  %74 = shl i64 %73, 4
  %75 = getelementptr i8, ptr %2, i64 %74
  %res.i80 = load <16 x double>, ptr %75, align 8
  %res.i81 = shufflevector <16 x double> %res.i80, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i82 = shufflevector <16 x double> %res.i80, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %76 = fneg <8 x double> %res.i82
  %77 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i81, <8 x double> %res.i78, <8 x double> %value_phi5121)
  %78 = call <8 x double> @llvm.fma.v8f64(<8 x double> %76, <8 x double> %res.i79, <8 x double> %77)
  %79 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i81, <8 x double> %res.i79, <8 x double> %value_phi2120)
  %80 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i82, <8 x double> %res.i78, <8 x double> %79)
  %81 = add i64 %value_phi1119, 8
  %82 = add i64 %value_phi1119, 15
  %.not113 = icmp sgt i64 %82, %"n::Int64"
  br i1 %.not113, label %L34.L76_crit_edge, label %L45

L34.L76_crit_edge:                                ; preds = %L45
  %res.i83 = shufflevector <8 x double> %78, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i84 = shufflevector <8 x double> %78, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %83 = fadd <4 x double> %res.i83, %res.i84
  %res.i85 = shufflevector <4 x double> %83, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i86 = shufflevector <4 x double> %83, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %84 = fadd <2 x double> %res.i85, %res.i86
  %res.i87 = shufflevector <2 x double> %84, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i88 = shufflevector <2 x double> %84, <2 x double> poison, <1 x i32> <i32 1>
  %85 = fadd <1 x double> %res.i87, %res.i88
  %res.i89 = shufflevector <8 x double> %80, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i90 = shufflevector <8 x double> %80, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %86 = fadd <4 x double> %res.i89, %res.i90
  %res.i91 = shufflevector <4 x double> %86, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i92 = shufflevector <4 x double> %86, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %87 = fadd <2 x double> %res.i91, %res.i92
  %res.i93 = shufflevector <2 x double> %87, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i94 = shufflevector <2 x double> %87, <2 x double> poison, <1 x i32> <i32 1>
  %88 = fadd <1 x double> %res.i93, %res.i94
  %.not114124 = icmp sgt i64 %81, %"n::Int64"
  br i1 %.not114124, label %L178, label %L176

L176:                                             ; preds = %L176, %L34.L76_crit_edge
  %value_phi12127 = phi i64 [ %104, %L176 ], [ %81, %L34.L76_crit_edge ]
  %89 = phi <2 x double> [ %103, %L176 ], [ zeroinitializer, %L34.L76_crit_edge ]
  %90 = getelementptr [2 x double], ptr %3, i64 %value_phi12127
  %91 = getelementptr [2 x double], ptr %90, i64 -1
  %92 = add i64 %71, %value_phi12127
  %93 = shl i64 %92, 4
  %94 = getelementptr i8, ptr %2, i64 %93
  %pointerref13.sroa.0.0.copyload = load double, ptr %94, align 1
  %pointerref13.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %94, i64 8
  %pointerref13.sroa.5.0.copyload = load double, ptr %pointerref13.sroa.5.0..sroa_idx, align 1
  %95 = fneg double %pointerref13.sroa.5.0.copyload
  %96 = load <2 x double>, ptr %91, align 1
  %97 = shufflevector <2 x double> %96, <2 x double> poison, <2 x i32> <i32 1, i32 0>
  %98 = insertelement <2 x double> poison, double %pointerref13.sroa.0.0.copyload, i64 0
  %99 = shufflevector <2 x double> %98, <2 x double> poison, <2 x i32> zeroinitializer
  %100 = call <2 x double> @llvm.fma.v2f64(<2 x double> %99, <2 x double> %96, <2 x double> %89)
  %101 = insertelement <2 x double> poison, double %95, i64 0
  %102 = insertelement <2 x double> %101, double %pointerref13.sroa.5.0.copyload, i64 1
  %103 = call <2 x double> @llvm.fma.v2f64(<2 x double> %102, <2 x double> %97, <2 x double> %100)
  %104 = add i64 %value_phi12127, 1
  %.not114 = icmp sgt i64 %104, %"n::Int64"
  br i1 %.not114, label %L178, label %L176

L178:                                             ; preds = %L176, %L34.L76_crit_edge
  %105 = phi <2 x double> [ zeroinitializer, %L34.L76_crit_edge ], [ %103, %L176 ]
  %106 = shufflevector <1 x double> %85, <1 x double> %88, <2 x i32> <i32 0, i32 1>
  %107 = fadd <2 x double> %106, %105
  br i1 %5, label %L183, label %L208

L183:                                             ; preds = %L178
  %108 = getelementptr [2 x double], ptr %4, i64 %value_phi131
  %109 = getelementptr [2 x double], ptr %108, i64 -1
  %110 = load <2 x double>, ptr %109, align 1
  %111 = insertelement <2 x double> poison, double %"\CE\B2::Float64", i64 0
  %112 = shufflevector <2 x double> %111, <2 x double> poison, <2 x i32> zeroinitializer
  %113 = fmul <2 x double> %110, %112
  br label %L208

L208:                                             ; preds = %L183, %L178
  %114 = phi <2 x double> [ %113, %L183 ], [ <double -0.000000e+00, double -0.000000e+00>, %L178 ]
  %115 = insertelement <2 x double> poison, double %"\CE\B1::Float64", i64 0
  %116 = shufflevector <2 x double> %115, <2 x double> poison, <2 x i32> zeroinitializer
  %117 = call <2 x double> @llvm.fma.v2f64(<2 x double> %116, <2 x double> %107, <2 x double> %114)
  %pointerset_idx = shl i64 %value_phi131, 4
  %118 = getelementptr i8, ptr %4, i64 %pointerset_idx
  %pointerset_ptr = getelementptr i8, ptr %118, i64 -16
  store <2 x double> %117, ptr %pointerset_ptr, align 1
  %119 = add i64 %value_phi131, 1
  %.not = icmp sgt i64 %119, %"m::Int64"
  br i1 %.not, label %L216.preheader, label %L32

L219:                                             ; preds = %L395, %L219.lr.ph
  %value_phi35147 = phi i64 [ %value_phi.lcssa, %L219.lr.ph ], [ %169, %L395 ]
  br i1 %.not116133, label %L263, label %L232.lr.ph

L232.lr.ph:                                       ; preds = %L219
  %120 = add i64 %value_phi35147, 1152921504606846975
  %121 = mul i64 %120, %"A::Array.size.sroa.0.0.copyload"
  %122 = add i64 %121, 1152921504606846975
  br label %L232

L232:                                             ; preds = %L232, %L232.lr.ph
  %value_phi40136 = phi <8 x double> [ zeroinitializer, %L232.lr.ph ], [ %129, %L232 ]
  %value_phi37135 = phi <8 x double> [ zeroinitializer, %L232.lr.ph ], [ %131, %L232 ]
  %value_phi36134 = phi i64 [ 1, %L232.lr.ph ], [ %132, %L232 ]
  %123 = shl i64 %value_phi36134, 4
  %gep150 = getelementptr i8, ptr %invariant.gep149, i64 %123
  %res.i95 = load <16 x double>, ptr %gep150, align 8
  %res.i96 = shufflevector <16 x double> %res.i95, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i97 = shufflevector <16 x double> %res.i95, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %124 = add i64 %122, %value_phi36134
  %125 = shl i64 %124, 4
  %126 = getelementptr i8, ptr %2, i64 %125
  %res.i98 = load <16 x double>, ptr %126, align 8
  %res.i99 = shufflevector <16 x double> %res.i98, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i100 = shufflevector <16 x double> %res.i98, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %127 = fneg <8 x double> %res.i100
  %128 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i99, <8 x double> %res.i96, <8 x double> %value_phi40136)
  %129 = call <8 x double> @llvm.fma.v8f64(<8 x double> %127, <8 x double> %res.i97, <8 x double> %128)
  %130 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i99, <8 x double> %res.i97, <8 x double> %value_phi37135)
  %131 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i100, <8 x double> %res.i96, <8 x double> %130)
  %132 = add i64 %value_phi36134, 8
  %133 = add i64 %value_phi36134, 15
  %.not116 = icmp sgt i64 %133, %"n::Int64"
  br i1 %.not116, label %L263, label %L232

L263:                                             ; preds = %L232, %L219
  %value_phi36.lcssa = phi i64 [ 1, %L219 ], [ %132, %L232 ]
  %value_phi37.lcssa = phi <8 x double> [ zeroinitializer, %L219 ], [ %131, %L232 ]
  %value_phi40.lcssa = phi <8 x double> [ zeroinitializer, %L219 ], [ %129, %L232 ]
  %res.i101 = shufflevector <8 x double> %value_phi40.lcssa, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i102 = shufflevector <8 x double> %value_phi40.lcssa, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %134 = fadd <4 x double> %res.i101, %res.i102
  %res.i103 = shufflevector <4 x double> %134, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i104 = shufflevector <4 x double> %134, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %135 = fadd <2 x double> %res.i103, %res.i104
  %res.i105 = shufflevector <2 x double> %135, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i106 = shufflevector <2 x double> %135, <2 x double> poison, <1 x i32> <i32 1>
  %136 = fadd <1 x double> %res.i105, %res.i106
  %res.i107 = shufflevector <8 x double> %value_phi37.lcssa, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i108 = shufflevector <8 x double> %value_phi37.lcssa, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %137 = fadd <4 x double> %res.i107, %res.i108
  %res.i109 = shufflevector <4 x double> %137, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i110 = shufflevector <4 x double> %137, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %138 = fadd <2 x double> %res.i109, %res.i110
  %res.i111 = shufflevector <2 x double> %138, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i112 = shufflevector <2 x double> %138, <2 x double> poison, <1 x i32> <i32 1>
  %139 = fadd <1 x double> %res.i111, %res.i112
  %.not117140 = icmp sgt i64 %value_phi36.lcssa, %"n::Int64"
  br i1 %.not117140, label %L365, label %L363.lr.ph

L363.lr.ph:                                       ; preds = %L263
  %140 = add i64 %value_phi35147, 1152921504606846975
  %141 = mul i64 %140, %"A::Array.size.sroa.0.0.copyload"
  %142 = add i64 %141, 1152921504606846975
  br label %L363

L363:                                             ; preds = %L363, %L363.lr.ph
  %value_phi47143 = phi i64 [ %value_phi36.lcssa, %L363.lr.ph ], [ %158, %L363 ]
  %143 = phi <2 x double> [ zeroinitializer, %L363.lr.ph ], [ %157, %L363 ]
  %144 = getelementptr [2 x double], ptr %3, i64 %value_phi47143
  %145 = getelementptr [2 x double], ptr %144, i64 -1
  %146 = add i64 %142, %value_phi47143
  %147 = shl i64 %146, 4
  %148 = getelementptr i8, ptr %2, i64 %147
  %pointerref50.sroa.0.0.copyload = load double, ptr %148, align 1
  %pointerref50.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %148, i64 8
  %pointerref50.sroa.5.0.copyload = load double, ptr %pointerref50.sroa.5.0..sroa_idx, align 1
  %149 = fneg double %pointerref50.sroa.5.0.copyload
  %150 = load <2 x double>, ptr %145, align 1
  %151 = shufflevector <2 x double> %150, <2 x double> poison, <2 x i32> <i32 1, i32 0>
  %152 = insertelement <2 x double> poison, double %pointerref50.sroa.0.0.copyload, i64 0
  %153 = shufflevector <2 x double> %152, <2 x double> poison, <2 x i32> zeroinitializer
  %154 = call <2 x double> @llvm.fma.v2f64(<2 x double> %153, <2 x double> %150, <2 x double> %143)
  %155 = insertelement <2 x double> poison, double %149, i64 0
  %156 = insertelement <2 x double> %155, double %pointerref50.sroa.5.0.copyload, i64 1
  %157 = call <2 x double> @llvm.fma.v2f64(<2 x double> %156, <2 x double> %151, <2 x double> %154)
  %158 = add i64 %value_phi47143, 1
  %.not117 = icmp sgt i64 %158, %"n::Int64"
  br i1 %.not117, label %L365, label %L363

L365:                                             ; preds = %L363, %L263
  %159 = phi <2 x double> [ zeroinitializer, %L263 ], [ %157, %L363 ]
  %160 = shufflevector <1 x double> %136, <1 x double> %139, <2 x i32> <i32 0, i32 1>
  %161 = fadd <2 x double> %160, %159
  br i1 %64, label %L370, label %L395

L370:                                             ; preds = %L365
  %162 = getelementptr [2 x double], ptr %4, i64 %value_phi35147
  %163 = getelementptr [2 x double], ptr %162, i64 -1
  %164 = load <2 x double>, ptr %163, align 1
  %165 = fmul <2 x double> %164, %68
  br label %L395

L395:                                             ; preds = %L370, %L365
  %166 = phi <2 x double> [ %165, %L370 ], [ <double -0.000000e+00, double -0.000000e+00>, %L365 ]
  %167 = call <2 x double> @llvm.fma.v2f64(<2 x double> %66, <2 x double> %161, <2 x double> %166)
  %pointerset_idx71 = shl i64 %value_phi35147, 4
  %168 = getelementptr i8, ptr %4, i64 %pointerset_idx71
  %pointerset_ptr73 = getelementptr i8, ptr %168, i64 -16
  store <2 x double> %167, ptr %pointerset_ptr73, align 1
  %169 = add i64 %value_phi35147, 1
  %.not115 = icmp sgt i64 %169, %"m::Int64"
  br i1 %.not115, label %L404, label %L219

L404:                                             ; preds = %L395, %L216.preheader
  ret void
}
