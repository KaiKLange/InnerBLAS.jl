; Function Signature: vdot(Base.Val{16}, Base.Val{2}, InnerBLAS.UnitStride, InnerBLAS.ConjTrans, Array{Base.Complex{Float32}, 1}, Array{Base.Complex{Float32}, 1}, Int64)
define [2 x float] @julia_vdot_9447(ptr noundef nonnull align 8 dereferenceable(24) %"x::Array", ptr noundef nonnull align 8 dereferenceable(24) %"y::Array", i64 signext %"n::Int64") #0 {
top:
  %.not216 = icmp slt i64 %"n::Int64", 32
  br i1 %.not216, label %L122, label %L120.lr.ph

L120.lr.ph:                                       ; preds = %top
  %0 = load ptr, ptr %"x::Array", align 8
  %invariant.gep = getelementptr i8, ptr %0, i64 -8
  %1 = load ptr, ptr %"y::Array", align 8
  %invariant.gep232 = getelementptr i8, ptr %1, i64 -8
  %invariant.gep234 = getelementptr i8, ptr %0, i64 120
  %invariant.gep236 = getelementptr i8, ptr %1, i64 120
  br label %L120

L120:                                             ; preds = %L120, %L120.lr.ph
  %value_phi20221 = phi i64 [ 1, %L120.lr.ph ], [ %13, %L120 ]
  %value_phi18220 = phi <16 x float> [ zeroinitializer, %L120.lr.ph ], [ %9, %L120 ]
  %value_phi16219 = phi <16 x float> [ zeroinitializer, %L120.lr.ph ], [ %4, %L120 ]
  %value_phi8218 = phi <16 x float> [ zeroinitializer, %L120.lr.ph ], [ %12, %L120 ]
  %value_phi6217 = phi <16 x float> [ zeroinitializer, %L120.lr.ph ], [ %7, %L120 ]
  %2 = shl i64 %value_phi20221, 3
  %gep = getelementptr i8, ptr %invariant.gep, i64 %2
  %res.i = load <32 x float>, ptr %gep, align 4
  %res.i174 = shufflevector <32 x float> %res.i, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i175 = shufflevector <32 x float> %res.i, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %gep233 = getelementptr i8, ptr %invariant.gep232, i64 %2
  %res.i176 = load <32 x float>, ptr %gep233, align 4
  %res.i177 = shufflevector <32 x float> %res.i176, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i178 = shufflevector <32 x float> %res.i176, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %3 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i174, <16 x float> %res.i177, <16 x float> %value_phi16219)
  %4 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i175, <16 x float> %res.i178, <16 x float> %3)
  %5 = fneg <16 x float> %res.i175
  %6 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i174, <16 x float> %res.i178, <16 x float> %value_phi6217)
  %7 = call <16 x float> @llvm.fma.v16f32(<16 x float> %5, <16 x float> %res.i177, <16 x float> %6)
  %gep235 = getelementptr i8, ptr %invariant.gep234, i64 %2
  %res.i179 = load <32 x float>, ptr %gep235, align 4
  %res.i180 = shufflevector <32 x float> %res.i179, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i181 = shufflevector <32 x float> %res.i179, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %gep237 = getelementptr i8, ptr %invariant.gep236, i64 %2
  %res.i182 = load <32 x float>, ptr %gep237, align 4
  %res.i183 = shufflevector <32 x float> %res.i182, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i184 = shufflevector <32 x float> %res.i182, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %8 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i180, <16 x float> %res.i183, <16 x float> %value_phi18220)
  %9 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i181, <16 x float> %res.i184, <16 x float> %8)
  %10 = fneg <16 x float> %res.i181
  %11 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i180, <16 x float> %res.i184, <16 x float> %value_phi8218)
  %12 = call <16 x float> @llvm.fma.v16f32(<16 x float> %10, <16 x float> %res.i183, <16 x float> %11)
  %13 = add i64 %value_phi20221, 32
  %14 = add i64 %value_phi20221, 63
  %.not = icmp sgt i64 %14, %"n::Int64"
  br i1 %.not, label %L122, label %L120

L122:                                             ; preds = %L120, %top
  %value_phi6.lcssa = phi <16 x float> [ zeroinitializer, %top ], [ %7, %L120 ]
  %value_phi8.lcssa = phi <16 x float> [ zeroinitializer, %top ], [ %12, %L120 ]
  %value_phi16.lcssa = phi <16 x float> [ zeroinitializer, %top ], [ %4, %L120 ]
  %value_phi18.lcssa = phi <16 x float> [ zeroinitializer, %top ], [ %9, %L120 ]
  %value_phi20.lcssa = phi i64 [ 1, %top ], [ %13, %L120 ]
  %15 = add i64 %value_phi20.lcssa, 15
  %.not213 = icmp sgt i64 %15, %"n::Int64"
  br i1 %.not213, label %pass, label %L127

L127:                                             ; preds = %L122
  %16 = load ptr, ptr %"x::Array", align 8
  %17 = shl i64 %value_phi20.lcssa, 3
  %18 = getelementptr i8, ptr %16, i64 %17
  %19 = getelementptr i8, ptr %18, i64 -8
  %res.i185 = load <32 x float>, ptr %19, align 4
  %res.i186 = shufflevector <32 x float> %res.i185, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i187 = shufflevector <32 x float> %res.i185, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %20 = load ptr, ptr %"y::Array", align 8
  %21 = getelementptr i8, ptr %20, i64 %17
  %22 = getelementptr i8, ptr %21, i64 -8
  %res.i188 = load <32 x float>, ptr %22, align 4
  %res.i189 = shufflevector <32 x float> %res.i188, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i190 = shufflevector <32 x float> %res.i188, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %23 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i186, <16 x float> %res.i189, <16 x float> %value_phi16.lcssa)
  %24 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i187, <16 x float> %res.i190, <16 x float> %23)
  %25 = fneg <16 x float> %res.i187
  %26 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i186, <16 x float> %res.i190, <16 x float> %value_phi6.lcssa)
  %27 = call <16 x float> @llvm.fma.v16f32(<16 x float> %25, <16 x float> %res.i189, <16 x float> %26)
  br label %pass

L776:                                             ; preds = %L776.lr.ph, %L776
  %value_phi47229 = phi i64 [ %54, %L776.lr.ph ], [ %35, %L776 ]
  %value_phi44228 = phi float [ 0.000000e+00, %L776.lr.ph ], [ %34, %L776 ]
  %value_phi43227 = phi float [ 0.000000e+00, %L776.lr.ph ], [ %32, %L776 ]
  %memoryref_offset = shl i64 %value_phi47229, 3
  %28 = getelementptr i8, ptr %memoryref_data, i64 %memoryref_offset
  %memoryref_data49 = getelementptr i8, ptr %28, i64 -8
  %.sroa.0172.0.copyload = load float, ptr %memoryref_data49, align 4
  %.sroa.5173.0.memoryref_data49.sroa_idx = getelementptr i8, ptr %28, i64 -4
  %.sroa.5173.0.copyload = load float, ptr %.sroa.5173.0.memoryref_data49.sroa_idx, align 4
  %29 = fneg float %.sroa.5173.0.copyload
  %30 = getelementptr i8, ptr %memoryref_data52, i64 %memoryref_offset
  %memoryref_data60 = getelementptr i8, ptr %30, i64 -8
  %.sroa.0.0.copyload = load float, ptr %memoryref_data60, align 4
  %.sroa.5.0.memoryref_data60.sroa_idx = getelementptr i8, ptr %30, i64 -4
  %.sroa.5.0.copyload = load float, ptr %.sroa.5.0.memoryref_data60.sroa_idx, align 4
  %31 = call float @llvm.fma.f32(float %.sroa.0172.0.copyload, float %.sroa.0.0.copyload, float %value_phi43227)
  %32 = call float @llvm.fma.f32(float %.sroa.5173.0.copyload, float %.sroa.5.0.copyload, float %31)
  %33 = call float @llvm.fma.f32(float %.sroa.0172.0.copyload, float %.sroa.5.0.copyload, float %value_phi44228)
  %34 = call float @llvm.fma.f32(float %29, float %.sroa.0.0.copyload, float %33)
  %35 = add i64 %value_phi47229, 1
  %.not215 = icmp sgt i64 %35, %"n::Int64"
  br i1 %.not215, label %L778, label %L776

L778:                                             ; preds = %pass, %L776
  %value_phi43.lcssa = phi float [ 0.000000e+00, %pass ], [ %32, %L776 ]
  %value_phi44.lcssa = phi float [ 0.000000e+00, %pass ], [ %34, %L776 ]
  %36 = fadd <16 x float> %value_phi38, %value_phi8.lcssa
  %res.i205 = shufflevector <16 x float> %36, <16 x float> poison, <8 x i32> <i32 0, i32 1, i32 2, i32 3, i32 4, i32 5, i32 6, i32 7>
  %res.i206 = shufflevector <16 x float> %36, <16 x float> poison, <8 x i32> <i32 8, i32 9, i32 10, i32 11, i32 12, i32 13, i32 14, i32 15>
  %37 = fadd <8 x float> %res.i205, %res.i206
  %res.i207 = shufflevector <8 x float> %37, <8 x float> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i208 = shufflevector <8 x float> %37, <8 x float> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %38 = fadd <4 x float> %res.i207, %res.i208
  %res.i209 = shufflevector <4 x float> %38, <4 x float> poison, <2 x i32> <i32 0, i32 1>
  %res.i210 = shufflevector <4 x float> %38, <4 x float> poison, <2 x i32> <i32 2, i32 3>
  %39 = fadd <2 x float> %res.i209, %res.i210
  %res.i211 = shufflevector <2 x float> %39, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i212 = shufflevector <2 x float> %39, <2 x float> poison, <1 x i32> <i32 1>
  %40 = fadd <1 x float> %res.i211, %res.i212
  %41 = extractelement <1 x float> %40, i64 0
  %42 = fadd <16 x float> %value_phi37, %value_phi18.lcssa
  %res.i197 = shufflevector <16 x float> %42, <16 x float> poison, <8 x i32> <i32 0, i32 1, i32 2, i32 3, i32 4, i32 5, i32 6, i32 7>
  %res.i198 = shufflevector <16 x float> %42, <16 x float> poison, <8 x i32> <i32 8, i32 9, i32 10, i32 11, i32 12, i32 13, i32 14, i32 15>
  %43 = fadd <8 x float> %res.i197, %res.i198
  %res.i199 = shufflevector <8 x float> %43, <8 x float> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i200 = shufflevector <8 x float> %43, <8 x float> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %44 = fadd <4 x float> %res.i199, %res.i200
  %res.i201 = shufflevector <4 x float> %44, <4 x float> poison, <2 x i32> <i32 0, i32 1>
  %res.i202 = shufflevector <4 x float> %44, <4 x float> poison, <2 x i32> <i32 2, i32 3>
  %45 = fadd <2 x float> %res.i201, %res.i202
  %res.i203 = shufflevector <2 x float> %45, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i204 = shufflevector <2 x float> %45, <2 x float> poison, <1 x i32> <i32 1>
  %46 = fadd <1 x float> %res.i203, %res.i204
  %47 = extractelement <1 x float> %46, i64 0
  %48 = fadd float %47, %value_phi43.lcssa
  %49 = fadd float %41, %value_phi44.lcssa
  %"new::Complex.unbox.fca.0.insert" = insertvalue [2 x float] zeroinitializer, float %48, 0
  %"new::Complex.unbox.fca.1.insert" = insertvalue [2 x float] %"new::Complex.unbox.fca.0.insert", float %49, 1
  ret [2 x float] %"new::Complex.unbox.fca.1.insert"

pass:                                             ; preds = %L127, %L122
  %value_phi37 = phi <16 x float> [ %24, %L127 ], [ %value_phi16.lcssa, %L122 ]
  %value_phi38 = phi <16 x float> [ %27, %L127 ], [ %value_phi6.lcssa, %L122 ]
  %50 = add nsw i64 %"n::Int64", 1
  %51 = sub i64 %50, %value_phi20.lcssa
  %52 = sdiv i64 %51, 16
  %53 = shl nsw i64 %52, 4
  %54 = add i64 %53, %value_phi20.lcssa
  %.not215226 = icmp sgt i64 %54, %"n::Int64"
  br i1 %.not215226, label %L778, label %L776.lr.ph

L776.lr.ph:                                       ; preds = %pass
  %memoryref_data = load ptr, ptr %"x::Array", align 8
  %memoryref_data52 = load ptr, ptr %"y::Array", align 8
  br label %L776
}
