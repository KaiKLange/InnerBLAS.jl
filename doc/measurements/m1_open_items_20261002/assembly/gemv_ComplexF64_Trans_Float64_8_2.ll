; Function Signature: gemv_kernel!(InnerBLAS.Vectorized{8, 2}, InnerBLAS.UnitStride, InnerBLAS.Trans, Float64, Array{Base.Complex{Float64}, 2}, Array{Base.Complex{Float64}, 1}, Float64, Array{Base.Complex{Float64}, 1}, Int64, Int64, Nothing)
; Function Attrs: noinline
define void @"julia_gemv_kernel!_5807"(double %"\CE\B1::Float64", ptr noundef nonnull align 8 dereferenceable(32) %"A::Array", ptr noundef nonnull align 8 dereferenceable(24) %"x::Array", double %"\CE\B2::Float64", ptr noundef nonnull align 8 dereferenceable(24) %"y::Array", i64 signext %"m::Int64", i64 signext %"n::Int64") #0 {
top:
  %0 = icmp sgt i64 %"m::Int64", 4611686018427387903
  br i1 %0, label %L4, label %L6

L4:                                               ; preds = %top
  call void @j_throw_vectorized_length_5894(ptr nonnull @"jl_sym#gemv!#5895.jit", i64 signext %"m::Int64") #10
  unreachable

L6:                                               ; preds = %top
  %1 = icmp sgt i64 %"n::Int64", 4611686018427387903
  br i1 %1, label %L9, label %L11

L9:                                               ; preds = %L6
  call void @j_throw_vectorized_length_5894(ptr nonnull @"jl_sym#gemv!#5895.jit", i64 signext %"n::Int64") #10
  unreachable

L11:                                              ; preds = %L6
  %2 = load ptr, ptr %"A::Array", align 8
  %"A::Array.size_ptr" = getelementptr inbounds i8, ptr %"A::Array", i64 16
  %"A::Array.size.sroa.0.0.copyload" = load i64, ptr %"A::Array.size_ptr", align 8
  %3 = load ptr, ptr %"x::Array", align 8
  %4 = load ptr, ptr %"y::Array", align 8
  %.not188 = icmp slt i64 %"m::Int64", 2
  br i1 %.not188, label %L359.preheader, label %L32.lr.ph

L32.lr.ph:                                        ; preds = %L11
  %.not166172 = icmp slt i64 %"n::Int64", 8
  %invariant.gep = getelementptr i8, ptr %3, i64 -16
  %5 = fcmp une double %"\CE\B2::Float64", 0.000000e+00
  br label %L32

L359.preheader:                                   ; preds = %L357, %L11
  %value_phi.lcssa = phi i64 [ 1, %L11 ], [ %.pre-phi, %L357 ]
  %.not169204 = icmp sgt i64 %value_phi.lcssa, %"m::Int64"
  br i1 %.not169204, label %L547, label %L362.lr.ph

L362.lr.ph:                                       ; preds = %L359.preheader
  %.not170191 = icmp slt i64 %"n::Int64", 8
  %invariant.gep206 = getelementptr i8, ptr %3, i64 -16
  %6 = fcmp une double %"\CE\B2::Float64", 0.000000e+00
  br i1 %.not170191, label %L362.lr.ph.split.us, label %L362

L362.lr.ph.split.us:                              ; preds = %L362.lr.ph
  br i1 %6, label %L362.us.us, label %L362.us

L362.us.us:                                       ; preds = %L508.us.us, %L362.lr.ph.split.us
  %value_phi71205.us.us = phi i64 [ %35, %L508.us.us ], [ %value_phi.lcssa, %L362.lr.ph.split.us ]
  %.not171198.us.us = icmp slt i64 %"n::Int64", 1
  br i1 %.not171198.us.us, label %L508.us.us, label %L506.lr.ph.us.us

L506.us.us:                                       ; preds = %L506.lr.ph.us.us, %L506.us.us
  %value_phi83201.us.us = phi i64 [ 1, %L506.lr.ph.us.us ], [ %22, %L506.us.us ]
  %7 = phi <2 x double> [ zeroinitializer, %L506.lr.ph.us.us ], [ %21, %L506.us.us ]
  %8 = getelementptr [2 x double], ptr %3, i64 %value_phi83201.us.us
  %9 = getelementptr [2 x double], ptr %8, i64 -1
  %10 = add i64 %38, %value_phi83201.us.us
  %11 = shl i64 %10, 4
  %12 = getelementptr i8, ptr %2, i64 %11
  %pointerref86.sroa.0.0.copyload.us.us = load double, ptr %12, align 1
  %pointerref86.sroa.5.0..sroa_idx.us.us = getelementptr inbounds i8, ptr %12, i64 8
  %pointerref86.sroa.5.0.copyload.us.us = load double, ptr %pointerref86.sroa.5.0..sroa_idx.us.us, align 1
  %13 = fneg double %pointerref86.sroa.5.0.copyload.us.us
  %14 = load <2 x double>, ptr %9, align 1
  %15 = shufflevector <2 x double> %14, <2 x double> poison, <2 x i32> <i32 1, i32 0>
  %16 = insertelement <2 x double> poison, double %pointerref86.sroa.0.0.copyload.us.us, i64 0
  %17 = shufflevector <2 x double> %16, <2 x double> poison, <2 x i32> zeroinitializer
  %18 = call <2 x double> @llvm.fma.v2f64(<2 x double> %17, <2 x double> %14, <2 x double> %7)
  %19 = insertelement <2 x double> poison, double %13, i64 0
  %20 = insertelement <2 x double> %19, double %pointerref86.sroa.5.0.copyload.us.us, i64 1
  %21 = call <2 x double> @llvm.fma.v2f64(<2 x double> %20, <2 x double> %15, <2 x double> %18)
  %22 = add i64 %value_phi83201.us.us, 1
  %.not171.us.us = icmp sgt i64 %22, %"n::Int64"
  br i1 %.not171.us.us, label %L508.us.us, label %L506.us.us

L508.us.us:                                       ; preds = %L506.us.us, %L362.us.us
  %23 = phi <2 x double> [ zeroinitializer, %L362.us.us ], [ %21, %L506.us.us ]
  %24 = fadd <2 x double> %23, zeroinitializer
  %25 = getelementptr [2 x double], ptr %4, i64 %value_phi71205.us.us
  %26 = getelementptr [2 x double], ptr %25, i64 -1
  %pointerset_idx107.us.us = shl i64 %value_phi71205.us.us, 4
  %27 = getelementptr i8, ptr %4, i64 %pointerset_idx107.us.us
  %pointerset_ptr109.us.us = getelementptr i8, ptr %27, i64 -16
  %28 = load <2 x double>, ptr %26, align 1
  %29 = insertelement <2 x double> poison, double %"\CE\B2::Float64", i64 0
  %30 = shufflevector <2 x double> %29, <2 x double> poison, <2 x i32> zeroinitializer
  %31 = fmul <2 x double> %28, %30
  %32 = insertelement <2 x double> poison, double %"\CE\B1::Float64", i64 0
  %33 = shufflevector <2 x double> %32, <2 x double> poison, <2 x i32> zeroinitializer
  %34 = call <2 x double> @llvm.fma.v2f64(<2 x double> %33, <2 x double> %24, <2 x double> %31)
  store <2 x double> %34, ptr %pointerset_ptr109.us.us, align 1
  %35 = add i64 %value_phi71205.us.us, 1
  %.not169.us.us = icmp sgt i64 %35, %"m::Int64"
  br i1 %.not169.us.us, label %L547, label %L362.us.us

L506.lr.ph.us.us:                                 ; preds = %L362.us.us
  %36 = add i64 %value_phi71205.us.us, 1152921504606846975
  %37 = mul i64 %36, %"A::Array.size.sroa.0.0.copyload"
  %38 = add i64 %37, 1152921504606846975
  br label %L506.us.us

L362.us:                                          ; preds = %L508.us, %L362.lr.ph.split.us
  %value_phi71205.us = phi i64 [ %61, %L508.us ], [ %value_phi.lcssa, %L362.lr.ph.split.us ]
  %.not171198.us = icmp slt i64 %"n::Int64", 1
  br i1 %.not171198.us, label %L508.us, label %L506.lr.ph.us

L506.us:                                          ; preds = %L506.lr.ph.us, %L506.us
  %value_phi83201.us = phi i64 [ 1, %L506.lr.ph.us ], [ %54, %L506.us ]
  %39 = phi <2 x double> [ zeroinitializer, %L506.lr.ph.us ], [ %53, %L506.us ]
  %40 = getelementptr [2 x double], ptr %3, i64 %value_phi83201.us
  %41 = getelementptr [2 x double], ptr %40, i64 -1
  %42 = add i64 %64, %value_phi83201.us
  %43 = shl i64 %42, 4
  %44 = getelementptr i8, ptr %2, i64 %43
  %pointerref86.sroa.0.0.copyload.us = load double, ptr %44, align 1
  %pointerref86.sroa.5.0..sroa_idx.us = getelementptr inbounds i8, ptr %44, i64 8
  %pointerref86.sroa.5.0.copyload.us = load double, ptr %pointerref86.sroa.5.0..sroa_idx.us, align 1
  %45 = fneg double %pointerref86.sroa.5.0.copyload.us
  %46 = load <2 x double>, ptr %41, align 1
  %47 = shufflevector <2 x double> %46, <2 x double> poison, <2 x i32> <i32 1, i32 0>
  %48 = insertelement <2 x double> poison, double %pointerref86.sroa.0.0.copyload.us, i64 0
  %49 = shufflevector <2 x double> %48, <2 x double> poison, <2 x i32> zeroinitializer
  %50 = call <2 x double> @llvm.fma.v2f64(<2 x double> %49, <2 x double> %46, <2 x double> %39)
  %51 = insertelement <2 x double> poison, double %45, i64 0
  %52 = insertelement <2 x double> %51, double %pointerref86.sroa.5.0.copyload.us, i64 1
  %53 = call <2 x double> @llvm.fma.v2f64(<2 x double> %52, <2 x double> %47, <2 x double> %50)
  %54 = add i64 %value_phi83201.us, 1
  %.not171.us = icmp sgt i64 %54, %"n::Int64"
  br i1 %.not171.us, label %L508.us, label %L506.us

L508.us:                                          ; preds = %L506.us, %L362.us
  %55 = phi <2 x double> [ zeroinitializer, %L362.us ], [ %53, %L506.us ]
  %56 = fadd <2 x double> %55, zeroinitializer
  %pointerset_idx107.us = shl i64 %value_phi71205.us, 4
  %57 = getelementptr i8, ptr %4, i64 %pointerset_idx107.us
  %pointerset_ptr109.us = getelementptr i8, ptr %57, i64 -16
  %58 = insertelement <2 x double> poison, double %"\CE\B1::Float64", i64 0
  %59 = shufflevector <2 x double> %58, <2 x double> poison, <2 x i32> zeroinitializer
  %60 = fmul <2 x double> %56, %59
  store <2 x double> %60, ptr %pointerset_ptr109.us, align 1
  %61 = add i64 %value_phi71205.us, 1
  %.not169.us = icmp sgt i64 %61, %"m::Int64"
  br i1 %.not169.us, label %L547, label %L362.us

L506.lr.ph.us:                                    ; preds = %L362.us
  %62 = add i64 %value_phi71205.us, 1152921504606846975
  %63 = mul i64 %62, %"A::Array.size.sroa.0.0.copyload"
  %64 = add i64 %63, 1152921504606846975
  br label %L506.us

L32:                                              ; preds = %L357, %L32.lr.ph
  %value_phi189 = phi i64 [ 1, %L32.lr.ph ], [ %.pre-phi, %L357 ]
  br i1 %.not166172, label %L103, label %L53.lr.ph

L53.lr.ph:                                        ; preds = %L32
  %65 = add i64 %value_phi189, 1152921504606846975
  %66 = mul i64 %65, %"A::Array.size.sroa.0.0.copyload"
  %67 = add i64 %66, 1152921504606846975
  %68 = mul i64 %value_phi189, %"A::Array.size.sroa.0.0.copyload"
  %69 = add i64 %68, 1152921504606846975
  br label %L53

L53:                                              ; preds = %L53, %L53.lr.ph
  %value_phi10177 = phi <8 x double> [ zeroinitializer, %L53.lr.ph ], [ %84, %L53 ]
  %value_phi8176 = phi <8 x double> [ zeroinitializer, %L53.lr.ph ], [ %76, %L53 ]
  %value_phi4175 = phi <8 x double> [ zeroinitializer, %L53.lr.ph ], [ %86, %L53 ]
  %value_phi2174 = phi <8 x double> [ zeroinitializer, %L53.lr.ph ], [ %78, %L53 ]
  %value_phi1173 = phi i64 [ 1, %L53.lr.ph ], [ %87, %L53 ]
  %70 = shl i64 %value_phi1173, 4
  %gep = getelementptr i8, ptr %invariant.gep, i64 %70
  %res.i = load <16 x double>, ptr %gep, align 8
  %res.i116 = shufflevector <16 x double> %res.i, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i117 = shufflevector <16 x double> %res.i, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %71 = add i64 %67, %value_phi1173
  %72 = shl i64 %71, 4
  %73 = getelementptr i8, ptr %2, i64 %72
  %res.i118 = load <16 x double>, ptr %73, align 8
  %res.i119 = shufflevector <16 x double> %res.i118, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i120 = shufflevector <16 x double> %res.i118, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %74 = fneg <8 x double> %res.i120
  %75 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i119, <8 x double> %res.i116, <8 x double> %value_phi8176)
  %76 = call <8 x double> @llvm.fma.v8f64(<8 x double> %74, <8 x double> %res.i117, <8 x double> %75)
  %77 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i119, <8 x double> %res.i117, <8 x double> %value_phi2174)
  %78 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i120, <8 x double> %res.i116, <8 x double> %77)
  %79 = add i64 %69, %value_phi1173
  %80 = shl i64 %79, 4
  %81 = getelementptr i8, ptr %2, i64 %80
  %res.i121 = load <16 x double>, ptr %81, align 8
  %res.i122 = shufflevector <16 x double> %res.i121, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i123 = shufflevector <16 x double> %res.i121, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %82 = fneg <8 x double> %res.i123
  %83 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i122, <8 x double> %res.i116, <8 x double> %value_phi10177)
  %84 = call <8 x double> @llvm.fma.v8f64(<8 x double> %82, <8 x double> %res.i117, <8 x double> %83)
  %85 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i122, <8 x double> %res.i117, <8 x double> %value_phi4175)
  %86 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i123, <8 x double> %res.i116, <8 x double> %85)
  %87 = add i64 %value_phi1173, 8
  %88 = add i64 %value_phi1173, 15
  %.not166 = icmp sgt i64 %88, %"n::Int64"
  br i1 %.not166, label %L103, label %L53

L103:                                             ; preds = %L53, %L32
  %value_phi1.lcssa = phi i64 [ 1, %L32 ], [ %87, %L53 ]
  %value_phi2.lcssa = phi <8 x double> [ zeroinitializer, %L32 ], [ %78, %L53 ]
  %value_phi4.lcssa = phi <8 x double> [ zeroinitializer, %L32 ], [ %86, %L53 ]
  %value_phi8.lcssa = phi <8 x double> [ zeroinitializer, %L32 ], [ %76, %L53 ]
  %value_phi10.lcssa = phi <8 x double> [ zeroinitializer, %L32 ], [ %84, %L53 ]
  %res.i124 = shufflevector <8 x double> %value_phi8.lcssa, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i125 = shufflevector <8 x double> %value_phi8.lcssa, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %89 = fadd <4 x double> %res.i124, %res.i125
  %res.i126 = shufflevector <4 x double> %89, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i127 = shufflevector <4 x double> %89, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %90 = fadd <2 x double> %res.i126, %res.i127
  %res.i128 = shufflevector <2 x double> %90, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i129 = shufflevector <2 x double> %90, <2 x double> poison, <1 x i32> <i32 1>
  %91 = fadd <1 x double> %res.i128, %res.i129
  %92 = extractelement <1 x double> %91, i64 0
  %res.i130 = shufflevector <8 x double> %value_phi2.lcssa, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i131 = shufflevector <8 x double> %value_phi2.lcssa, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %93 = fadd <4 x double> %res.i130, %res.i131
  %res.i132 = shufflevector <4 x double> %93, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i133 = shufflevector <4 x double> %93, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %94 = fadd <2 x double> %res.i132, %res.i133
  %res.i134 = shufflevector <2 x double> %94, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i135 = shufflevector <2 x double> %94, <2 x double> poison, <1 x i32> <i32 1>
  %95 = fadd <1 x double> %res.i134, %res.i135
  %96 = extractelement <1 x double> %95, i64 0
  %res.i136 = shufflevector <8 x double> %value_phi10.lcssa, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i137 = shufflevector <8 x double> %value_phi10.lcssa, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %97 = fadd <4 x double> %res.i136, %res.i137
  %res.i138 = shufflevector <4 x double> %97, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i139 = shufflevector <4 x double> %97, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %98 = fadd <2 x double> %res.i138, %res.i139
  %res.i140 = shufflevector <2 x double> %98, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i141 = shufflevector <2 x double> %98, <2 x double> poison, <1 x i32> <i32 1>
  %99 = fadd <1 x double> %res.i140, %res.i141
  %100 = extractelement <1 x double> %99, i64 0
  %res.i142 = shufflevector <8 x double> %value_phi4.lcssa, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i143 = shufflevector <8 x double> %value_phi4.lcssa, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %101 = fadd <4 x double> %res.i142, %res.i143
  %res.i144 = shufflevector <4 x double> %101, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i145 = shufflevector <4 x double> %101, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %102 = fadd <2 x double> %res.i144, %res.i145
  %res.i146 = shufflevector <2 x double> %102, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i147 = shufflevector <2 x double> %102, <2 x double> poison, <1 x i32> <i32 1>
  %103 = fadd <1 x double> %res.i146, %res.i147
  %104 = extractelement <1 x double> %103, i64 0
  %.not167182 = icmp sgt i64 %value_phi1.lcssa, %"n::Int64"
  br i1 %.not167182, label %L300.preheader, label %guard_exit115.lr.ph

guard_exit115.lr.ph:                              ; preds = %L103
  %105 = add i64 %value_phi189, 1152921504606846975
  %106 = mul i64 %105, %"A::Array.size.sroa.0.0.copyload"
  %107 = add i64 %106, 1152921504606846975
  %108 = mul i64 %value_phi189, %"A::Array.size.sroa.0.0.copyload"
  %109 = add i64 %108, 1152921504606846975
  br label %guard_exit115

L300.preheader:                                   ; preds = %guard_exit115, %L103
  %.sroa.0219.0 = phi double [ 0.000000e+00, %L103 ], [ %199, %guard_exit115 ]
  %.sroa.4.0 = phi double [ 0.000000e+00, %L103 ], [ %201, %guard_exit115 ]
  %.sroa.8220.0 = phi double [ 0.000000e+00, %L103 ], [ %207, %guard_exit115 ]
  %.sroa.12.0 = phi double [ 0.000000e+00, %L103 ], [ %209, %guard_exit115 ]
  br i1 %5, label %L300.preheader.split.us, label %L300.preheader.split

L300.preheader.split.us:                          ; preds = %L300.preheader
  %110 = getelementptr [2 x double], ptr %4, i64 %value_phi189
  %111 = fadd double %92, %.sroa.0219.0
  %112 = fadd double %96, %.sroa.4.0
  %113 = getelementptr [2 x double], ptr %110, i64 -1
  %pointerref70.sroa.0.0.copyload.us = load double, ptr %113, align 1
  %pointerref70.sroa.2.0..sroa_idx.us = getelementptr [2 x double], ptr %110, i64 -1, i64 1
  %pointerref70.sroa.2.0.copyload.us = load double, ptr %pointerref70.sroa.2.0..sroa_idx.us, align 1
  %114 = fmul double %pointerref70.sroa.0.0.copyload.us, %"\CE\B2::Float64"
  %115 = fmul double %pointerref70.sroa.2.0.copyload.us, %"\CE\B2::Float64"
  %116 = call double @llvm.fma.f64(double %"\CE\B1::Float64", double %111, double %114)
  %117 = call double @llvm.fma.f64(double %"\CE\B1::Float64", double %112, double %115)
  %118 = shl i64 %value_phi189, 4
  %119 = getelementptr i8, ptr %4, i64 %118
  %pointerset_ptr.us = getelementptr i8, ptr %119, i64 -16
  store double %116, ptr %pointerset_ptr.us, align 1
  %"new::Complex65.sroa.2.0.pointerset_ptr.sroa_idx.us" = getelementptr i8, ptr %119, i64 -8
  store double %117, ptr %"new::Complex65.sroa.2.0.pointerset_ptr.sroa_idx.us", align 1
  %120 = fadd double %100, %.sroa.8220.0
  %121 = fadd double %104, %.sroa.12.0
  %pointerref70.sroa.0.0.copyload.us.1 = load double, ptr %110, align 1
  %pointerref70.sroa.2.0..sroa_idx.us.1 = getelementptr [2 x double], ptr %4, i64 %value_phi189, i64 1
  %pointerref70.sroa.2.0.copyload.us.1 = load double, ptr %pointerref70.sroa.2.0..sroa_idx.us.1, align 1
  %122 = fmul double %pointerref70.sroa.0.0.copyload.us.1, %"\CE\B2::Float64"
  %123 = fmul double %pointerref70.sroa.2.0.copyload.us.1, %"\CE\B2::Float64"
  %124 = call double @llvm.fma.f64(double %"\CE\B1::Float64", double %120, double %122)
  %125 = call double @llvm.fma.f64(double %"\CE\B1::Float64", double %121, double %123)
  %126 = add i64 %value_phi189, 2
  %pointerset_idx.us.1 = shl i64 %126, 4
  %127 = getelementptr i8, ptr %4, i64 %pointerset_idx.us.1
  %pointerset_ptr.us.1 = getelementptr i8, ptr %127, i64 -32
  store double %124, ptr %pointerset_ptr.us.1, align 1
  %"new::Complex65.sroa.2.0.pointerset_ptr.sroa_idx.us.1" = getelementptr i8, ptr %127, i64 -24
  store double %125, ptr %"new::Complex65.sroa.2.0.pointerset_ptr.sroa_idx.us.1", align 1
  br label %L357

L300.preheader.split:                             ; preds = %L300.preheader
  %128 = fadd double %92, %.sroa.0219.0
  %129 = fadd double %96, %.sroa.4.0
  %130 = fmul double %128, %"\CE\B1::Float64"
  %131 = fmul double %129, %"\CE\B1::Float64"
  %132 = shl i64 %value_phi189, 4
  %133 = getelementptr i8, ptr %4, i64 %132
  %pointerset_ptr = getelementptr i8, ptr %133, i64 -16
  store double %130, ptr %pointerset_ptr, align 1
  %"new::Complex65.sroa.2.0.pointerset_ptr.sroa_idx" = getelementptr i8, ptr %133, i64 -8
  store double %131, ptr %"new::Complex65.sroa.2.0.pointerset_ptr.sroa_idx", align 1
  %134 = fadd double %100, %.sroa.8220.0
  %135 = fadd double %104, %.sroa.12.0
  %136 = fmul double %134, %"\CE\B1::Float64"
  %137 = fmul double %135, %"\CE\B1::Float64"
  %138 = add i64 %value_phi189, 2
  %pointerset_idx.1 = shl i64 %138, 4
  %139 = getelementptr i8, ptr %4, i64 %pointerset_idx.1
  %pointerset_ptr.1 = getelementptr i8, ptr %139, i64 -32
  store double %136, ptr %pointerset_ptr.1, align 1
  %"new::Complex65.sroa.2.0.pointerset_ptr.sroa_idx.1" = getelementptr i8, ptr %139, i64 -24
  store double %137, ptr %"new::Complex65.sroa.2.0.pointerset_ptr.sroa_idx.1", align 1
  br label %L357

L357:                                             ; preds = %L300.preheader.split, %L300.preheader.split.us
  %.pre-phi = phi i64 [ %126, %L300.preheader.split.us ], [ %138, %L300.preheader.split ]
  %140 = add i64 %.pre-phi, 1
  %.not = icmp sgt i64 %140, %"m::Int64"
  br i1 %.not, label %L359.preheader, label %L32

L362:                                             ; preds = %L538, %L362.lr.ph
  %value_phi71205 = phi i64 [ %191, %L538 ], [ %value_phi.lcssa, %L362.lr.ph ]
  %141 = add i64 %value_phi71205, 1152921504606846975
  %142 = mul i64 %141, %"A::Array.size.sroa.0.0.copyload"
  %143 = add i64 %142, 1152921504606846975
  br label %L375

L375:                                             ; preds = %L375, %L362
  %value_phi76194 = phi <8 x double> [ zeroinitializer, %L362 ], [ %150, %L375 ]
  %value_phi73193 = phi <8 x double> [ zeroinitializer, %L362 ], [ %152, %L375 ]
  %value_phi72192 = phi i64 [ 1, %L362 ], [ %153, %L375 ]
  %144 = shl i64 %value_phi72192, 4
  %gep207 = getelementptr i8, ptr %invariant.gep206, i64 %144
  %res.i148 = load <16 x double>, ptr %gep207, align 8
  %res.i149 = shufflevector <16 x double> %res.i148, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i150 = shufflevector <16 x double> %res.i148, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %145 = add i64 %143, %value_phi72192
  %146 = shl i64 %145, 4
  %147 = getelementptr i8, ptr %2, i64 %146
  %res.i151 = load <16 x double>, ptr %147, align 8
  %res.i152 = shufflevector <16 x double> %res.i151, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i153 = shufflevector <16 x double> %res.i151, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %148 = fneg <8 x double> %res.i153
  %149 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i152, <8 x double> %res.i149, <8 x double> %value_phi76194)
  %150 = call <8 x double> @llvm.fma.v8f64(<8 x double> %148, <8 x double> %res.i150, <8 x double> %149)
  %151 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i152, <8 x double> %res.i150, <8 x double> %value_phi73193)
  %152 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i153, <8 x double> %res.i149, <8 x double> %151)
  %153 = add i64 %value_phi72192, 8
  %154 = add i64 %value_phi72192, 15
  %.not170 = icmp sgt i64 %154, %"n::Int64"
  br i1 %.not170, label %L364.L406_crit_edge, label %L375

L364.L406_crit_edge:                              ; preds = %L375
  %res.i154 = shufflevector <8 x double> %150, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i155 = shufflevector <8 x double> %150, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %155 = fadd <4 x double> %res.i154, %res.i155
  %res.i156 = shufflevector <4 x double> %155, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i157 = shufflevector <4 x double> %155, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %156 = fadd <2 x double> %res.i156, %res.i157
  %res.i158 = shufflevector <2 x double> %156, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i159 = shufflevector <2 x double> %156, <2 x double> poison, <1 x i32> <i32 1>
  %157 = fadd <1 x double> %res.i158, %res.i159
  %res.i160 = shufflevector <8 x double> %152, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i161 = shufflevector <8 x double> %152, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %158 = fadd <4 x double> %res.i160, %res.i161
  %res.i162 = shufflevector <4 x double> %158, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i163 = shufflevector <4 x double> %158, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %159 = fadd <2 x double> %res.i162, %res.i163
  %res.i164 = shufflevector <2 x double> %159, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i165 = shufflevector <2 x double> %159, <2 x double> poison, <1 x i32> <i32 1>
  %160 = fadd <1 x double> %res.i164, %res.i165
  %.not171198 = icmp sgt i64 %153, %"n::Int64"
  br i1 %.not171198, label %L508, label %L506

L506:                                             ; preds = %L506, %L364.L406_crit_edge
  %value_phi83201 = phi i64 [ %176, %L506 ], [ %153, %L364.L406_crit_edge ]
  %161 = phi <2 x double> [ %175, %L506 ], [ zeroinitializer, %L364.L406_crit_edge ]
  %162 = getelementptr [2 x double], ptr %3, i64 %value_phi83201
  %163 = getelementptr [2 x double], ptr %162, i64 -1
  %164 = add i64 %143, %value_phi83201
  %165 = shl i64 %164, 4
  %166 = getelementptr i8, ptr %2, i64 %165
  %pointerref86.sroa.0.0.copyload = load double, ptr %166, align 1
  %pointerref86.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %166, i64 8
  %pointerref86.sroa.5.0.copyload = load double, ptr %pointerref86.sroa.5.0..sroa_idx, align 1
  %167 = fneg double %pointerref86.sroa.5.0.copyload
  %168 = load <2 x double>, ptr %163, align 1
  %169 = shufflevector <2 x double> %168, <2 x double> poison, <2 x i32> <i32 1, i32 0>
  %170 = insertelement <2 x double> poison, double %pointerref86.sroa.0.0.copyload, i64 0
  %171 = shufflevector <2 x double> %170, <2 x double> poison, <2 x i32> zeroinitializer
  %172 = call <2 x double> @llvm.fma.v2f64(<2 x double> %171, <2 x double> %168, <2 x double> %161)
  %173 = insertelement <2 x double> poison, double %167, i64 0
  %174 = insertelement <2 x double> %173, double %pointerref86.sroa.5.0.copyload, i64 1
  %175 = call <2 x double> @llvm.fma.v2f64(<2 x double> %174, <2 x double> %169, <2 x double> %172)
  %176 = add i64 %value_phi83201, 1
  %.not171 = icmp sgt i64 %176, %"n::Int64"
  br i1 %.not171, label %L508, label %L506

L508:                                             ; preds = %L506, %L364.L406_crit_edge
  %177 = phi <2 x double> [ zeroinitializer, %L364.L406_crit_edge ], [ %175, %L506 ]
  %178 = shufflevector <1 x double> %157, <1 x double> %160, <2 x i32> <i32 0, i32 1>
  %179 = fadd <2 x double> %178, %177
  br i1 %6, label %L513, label %L538

L513:                                             ; preds = %L508
  %180 = getelementptr [2 x double], ptr %4, i64 %value_phi71205
  %181 = getelementptr [2 x double], ptr %180, i64 -1
  %182 = load <2 x double>, ptr %181, align 1
  %183 = insertelement <2 x double> poison, double %"\CE\B2::Float64", i64 0
  %184 = shufflevector <2 x double> %183, <2 x double> poison, <2 x i32> zeroinitializer
  %185 = fmul <2 x double> %182, %184
  br label %L538

L538:                                             ; preds = %L513, %L508
  %186 = phi <2 x double> [ %185, %L513 ], [ <double -0.000000e+00, double -0.000000e+00>, %L508 ]
  %187 = insertelement <2 x double> poison, double %"\CE\B1::Float64", i64 0
  %188 = shufflevector <2 x double> %187, <2 x double> poison, <2 x i32> zeroinitializer
  %189 = call <2 x double> @llvm.fma.v2f64(<2 x double> %188, <2 x double> %179, <2 x double> %186)
  %pointerset_idx107 = shl i64 %value_phi71205, 4
  %190 = getelementptr i8, ptr %4, i64 %pointerset_idx107
  %pointerset_ptr109 = getelementptr i8, ptr %190, i64 -16
  store <2 x double> %189, ptr %pointerset_ptr109, align 1
  %191 = add i64 %value_phi71205, 1
  %.not169 = icmp sgt i64 %191, %"m::Int64"
  br i1 %.not169, label %L547, label %L362

L547:                                             ; preds = %L538, %L508.us, %L508.us.us, %L359.preheader
  ret void

guard_exit115:                                    ; preds = %guard_exit115, %guard_exit115.lr.ph
  %value_phi19187 = phi i64 [ %value_phi1.lcssa, %guard_exit115.lr.ph ], [ %210, %guard_exit115 ]
  %value_phi18186 = phi double [ 0.000000e+00, %guard_exit115.lr.ph ], [ %209, %guard_exit115 ]
  %value_phi17185 = phi double [ 0.000000e+00, %guard_exit115.lr.ph ], [ %207, %guard_exit115 ]
  %value_phi16184 = phi double [ 0.000000e+00, %guard_exit115.lr.ph ], [ %201, %guard_exit115 ]
  %value_phi15183 = phi double [ 0.000000e+00, %guard_exit115.lr.ph ], [ %199, %guard_exit115 ]
  %192 = getelementptr [2 x double], ptr %3, i64 %value_phi19187
  %193 = getelementptr [2 x double], ptr %192, i64 -1
  %pointerref.sroa.0.0.copyload = load double, ptr %193, align 1
  %pointerref.sroa.9.0..sroa_idx = getelementptr [2 x double], ptr %192, i64 -1, i64 1
  %pointerref.sroa.9.0.copyload = load double, ptr %pointerref.sroa.9.0..sroa_idx, align 1
  %194 = add i64 %107, %value_phi19187
  %195 = shl i64 %194, 4
  %196 = getelementptr i8, ptr %2, i64 %195
  %pointerref20.sroa.0.0.copyload = load double, ptr %196, align 1
  %pointerref20.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %196, i64 8
  %pointerref20.sroa.5.0.copyload = load double, ptr %pointerref20.sroa.5.0..sroa_idx, align 1
  %197 = fneg double %pointerref20.sroa.5.0.copyload
  %198 = call double @llvm.fma.f64(double %pointerref20.sroa.0.0.copyload, double %pointerref.sroa.0.0.copyload, double %value_phi15183)
  %199 = call double @llvm.fma.f64(double %197, double %pointerref.sroa.9.0.copyload, double %198)
  %200 = call double @llvm.fma.f64(double %pointerref20.sroa.0.0.copyload, double %pointerref.sroa.9.0.copyload, double %value_phi16184)
  %201 = call double @llvm.fma.f64(double %pointerref20.sroa.5.0.copyload, double %pointerref.sroa.0.0.copyload, double %200)
  %202 = add i64 %109, %value_phi19187
  %203 = shl i64 %202, 4
  %204 = getelementptr i8, ptr %2, i64 %203
  %pointerref30.sroa.0.0.copyload = load double, ptr %204, align 1
  %pointerref30.sroa.5.0..sroa_idx = getelementptr inbounds i8, ptr %204, i64 8
  %pointerref30.sroa.5.0.copyload = load double, ptr %pointerref30.sroa.5.0..sroa_idx, align 1
  %205 = fneg double %pointerref30.sroa.5.0.copyload
  %206 = call double @llvm.fma.f64(double %pointerref30.sroa.0.0.copyload, double %pointerref.sroa.0.0.copyload, double %value_phi17185)
  %207 = call double @llvm.fma.f64(double %205, double %pointerref.sroa.9.0.copyload, double %206)
  %208 = call double @llvm.fma.f64(double %pointerref30.sroa.0.0.copyload, double %pointerref.sroa.9.0.copyload, double %value_phi18186)
  %209 = call double @llvm.fma.f64(double %pointerref30.sroa.5.0.copyload, double %pointerref.sroa.0.0.copyload, double %208)
  %210 = add i64 %value_phi19187, 1
  %.not167 = icmp sgt i64 %210, %"n::Int64"
  br i1 %.not167, label %L300.preheader, label %guard_exit115
}
