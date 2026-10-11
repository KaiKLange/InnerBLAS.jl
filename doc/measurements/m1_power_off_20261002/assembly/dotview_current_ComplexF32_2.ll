; Function Signature: vdot(Base.Val{16}, Base.Val{2}, InnerBLAS.UnitStride, InnerBLAS.ConjTrans, Base.SubArray{Base.Complex{Float32}, 1, Array{Base.Complex{Float32}, 1}, Tuple{Base.UnitRange{Int64}}, true}, Base.SubArray{Base.Complex{Float32}, 1, Array{Base.Complex{Float32}, 1}, Tuple{Base.UnitRange{Int64}}, true}, Int64)
define [2 x float] @julia_vdot_7315(ptr nocapture noundef nonnull readonly align 8 dereferenceable(40) %"x::SubArray", ptr nocapture readonly %.roots.x, ptr nocapture noundef nonnull readonly align 8 dereferenceable(40) %"y::SubArray", ptr nocapture readonly %.roots.y, i64 signext %"n::Int64") #0 {
top:
  %0 = load ptr, ptr %.roots.x, align 8
  %1 = load ptr, ptr %.roots.y, align 8
  %.not236 = icmp slt i64 %"n::Int64", 32
  br i1 %.not236, label %L134, label %L132.lr.ph

L132.lr.ph:                                       ; preds = %top
  %2 = getelementptr inbounds i8, ptr %"x::SubArray", i64 24
  %.unbox = load i64, ptr %2, align 8
  %3 = getelementptr inbounds i8, ptr %"y::SubArray", i64 24
  %.unbox21 = load i64, ptr %3, align 8
  %4 = load ptr, ptr %0, align 8
  %invariant.gep = getelementptr i8, ptr %4, i64 -8
  %5 = load ptr, ptr %1, align 8
  %invariant.gep252 = getelementptr i8, ptr %5, i64 -8
  br label %L132

L132:                                             ; preds = %L132, %L132.lr.ph
  %value_phi20241 = phi i64 [ 1, %L132.lr.ph ], [ %25, %L132 ]
  %value_phi18240 = phi <16 x float> [ zeroinitializer, %L132.lr.ph ], [ %21, %L132 ]
  %value_phi16239 = phi <16 x float> [ zeroinitializer, %L132.lr.ph ], [ %11, %L132 ]
  %value_phi8238 = phi <16 x float> [ zeroinitializer, %L132.lr.ph ], [ %24, %L132 ]
  %value_phi6237 = phi <16 x float> [ zeroinitializer, %L132.lr.ph ], [ %14, %L132 ]
  %6 = add i64 %.unbox, %value_phi20241
  %7 = shl i64 %6, 3
  %gep = getelementptr i8, ptr %invariant.gep, i64 %7
  %res.i = load <32 x float>, ptr %gep, align 4
  %res.i194 = shufflevector <32 x float> %res.i, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i195 = shufflevector <32 x float> %res.i, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %8 = add i64 %.unbox21, %value_phi20241
  %9 = shl i64 %8, 3
  %gep253 = getelementptr i8, ptr %invariant.gep252, i64 %9
  %res.i196 = load <32 x float>, ptr %gep253, align 4
  %res.i197 = shufflevector <32 x float> %res.i196, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i198 = shufflevector <32 x float> %res.i196, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %10 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i194, <16 x float> %res.i197, <16 x float> %value_phi16239)
  %11 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i195, <16 x float> %res.i198, <16 x float> %10)
  %12 = fneg <16 x float> %res.i195
  %13 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i194, <16 x float> %res.i198, <16 x float> %value_phi6237)
  %14 = call <16 x float> @llvm.fma.v16f32(<16 x float> %12, <16 x float> %res.i197, <16 x float> %13)
  %15 = add nuw nsw i64 %value_phi20241, 16
  %16 = add i64 %.unbox, %15
  %17 = shl i64 %16, 3
  %gep255 = getelementptr i8, ptr %invariant.gep, i64 %17
  %res.i199 = load <32 x float>, ptr %gep255, align 4
  %res.i200 = shufflevector <32 x float> %res.i199, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i201 = shufflevector <32 x float> %res.i199, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %18 = add i64 %.unbox21, %15
  %19 = shl i64 %18, 3
  %gep257 = getelementptr i8, ptr %invariant.gep252, i64 %19
  %res.i202 = load <32 x float>, ptr %gep257, align 4
  %res.i203 = shufflevector <32 x float> %res.i202, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i204 = shufflevector <32 x float> %res.i202, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %20 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i200, <16 x float> %res.i203, <16 x float> %value_phi18240)
  %21 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i201, <16 x float> %res.i204, <16 x float> %20)
  %22 = fneg <16 x float> %res.i201
  %23 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i200, <16 x float> %res.i204, <16 x float> %value_phi8238)
  %24 = call <16 x float> @llvm.fma.v16f32(<16 x float> %22, <16 x float> %res.i203, <16 x float> %23)
  %25 = add i64 %value_phi20241, 32
  %26 = add i64 %value_phi20241, 63
  %.not = icmp sgt i64 %26, %"n::Int64"
  br i1 %.not, label %L134, label %L132

L134:                                             ; preds = %L132, %top
  %value_phi6.lcssa = phi <16 x float> [ zeroinitializer, %top ], [ %14, %L132 ]
  %value_phi8.lcssa = phi <16 x float> [ zeroinitializer, %top ], [ %24, %L132 ]
  %value_phi16.lcssa = phi <16 x float> [ zeroinitializer, %top ], [ %11, %L132 ]
  %value_phi18.lcssa = phi <16 x float> [ zeroinitializer, %top ], [ %21, %L132 ]
  %value_phi20.lcssa = phi i64 [ 1, %top ], [ %25, %L132 ]
  %27 = add i64 %value_phi20.lcssa, 15
  %.not233 = icmp sgt i64 %27, %"n::Int64"
  br i1 %.not233, label %pass, label %L139

L139:                                             ; preds = %L134
  %28 = getelementptr inbounds i8, ptr %"x::SubArray", i64 24
  %.unbox39 = load i64, ptr %28, align 8
  %29 = add i64 %.unbox39, %value_phi20.lcssa
  %30 = load ptr, ptr %0, align 8
  %31 = shl i64 %29, 3
  %32 = getelementptr i8, ptr %30, i64 %31
  %33 = getelementptr i8, ptr %32, i64 -8
  %res.i205 = load <32 x float>, ptr %33, align 4
  %res.i206 = shufflevector <32 x float> %res.i205, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i207 = shufflevector <32 x float> %res.i205, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %34 = getelementptr inbounds i8, ptr %"y::SubArray", i64 24
  %.unbox41 = load i64, ptr %34, align 8
  %35 = add i64 %.unbox41, %value_phi20.lcssa
  %36 = load ptr, ptr %1, align 8
  %37 = shl i64 %35, 3
  %38 = getelementptr i8, ptr %36, i64 %37
  %39 = getelementptr i8, ptr %38, i64 -8
  %res.i208 = load <32 x float>, ptr %39, align 4
  %res.i209 = shufflevector <32 x float> %res.i208, <32 x float> poison, <16 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14, i32 16, i32 18, i32 20, i32 22, i32 24, i32 26, i32 28, i32 30>
  %res.i210 = shufflevector <32 x float> %res.i208, <32 x float> poison, <16 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15, i32 17, i32 19, i32 21, i32 23, i32 25, i32 27, i32 29, i32 31>
  %40 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i206, <16 x float> %res.i209, <16 x float> %value_phi16.lcssa)
  %41 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i207, <16 x float> %res.i210, <16 x float> %40)
  %42 = fneg <16 x float> %res.i207
  %43 = call <16 x float> @llvm.fma.v16f32(<16 x float> %res.i206, <16 x float> %res.i210, <16 x float> %value_phi6.lcssa)
  %44 = call <16 x float> @llvm.fma.v16f32(<16 x float> %42, <16 x float> %res.i209, <16 x float> %43)
  br label %pass

L844:                                             ; preds = %L844.lr.ph, %L844
  %value_phi55249 = phi i64 [ %73, %L844.lr.ph ], [ %54, %L844 ]
  %value_phi52248 = phi float [ 0.000000e+00, %L844.lr.ph ], [ %53, %L844 ]
  %value_phi51247 = phi float [ 0.000000e+00, %L844.lr.ph ], [ %51, %L844 ]
  %45 = add i64 %.unbox57, %value_phi55249
  %memoryref_offset = shl i64 %45, 3
  %46 = getelementptr i8, ptr %memoryref_data, i64 %memoryref_offset
  %memoryref_data59 = getelementptr i8, ptr %46, i64 -8
  %.sroa.0192.0.copyload = load float, ptr %memoryref_data59, align 4
  %.sroa.5193.0.memoryref_data59.sroa_idx = getelementptr i8, ptr %46, i64 -4
  %.sroa.5193.0.copyload = load float, ptr %.sroa.5193.0.memoryref_data59.sroa_idx, align 4
  %47 = fneg float %.sroa.5193.0.copyload
  %48 = add i64 %.unbox63, %value_phi55249
  %memoryref_offset70 = shl i64 %48, 3
  %49 = getelementptr i8, ptr %memoryref_data68, i64 %memoryref_offset70
  %memoryref_data76 = getelementptr i8, ptr %49, i64 -8
  %.sroa.0.0.copyload = load float, ptr %memoryref_data76, align 4
  %.sroa.5.0.memoryref_data76.sroa_idx = getelementptr i8, ptr %49, i64 -4
  %.sroa.5.0.copyload = load float, ptr %.sroa.5.0.memoryref_data76.sroa_idx, align 4
  %50 = call float @llvm.fma.f32(float %.sroa.0192.0.copyload, float %.sroa.0.0.copyload, float %value_phi51247)
  %51 = call float @llvm.fma.f32(float %.sroa.5193.0.copyload, float %.sroa.5.0.copyload, float %50)
  %52 = call float @llvm.fma.f32(float %.sroa.0192.0.copyload, float %.sroa.5.0.copyload, float %value_phi52248)
  %53 = call float @llvm.fma.f32(float %47, float %.sroa.0.0.copyload, float %52)
  %54 = add i64 %value_phi55249, 1
  %.not235 = icmp sgt i64 %54, %"n::Int64"
  br i1 %.not235, label %L846, label %L844

L846:                                             ; preds = %pass, %L844
  %value_phi51.lcssa = phi float [ 0.000000e+00, %pass ], [ %51, %L844 ]
  %value_phi52.lcssa = phi float [ 0.000000e+00, %pass ], [ %53, %L844 ]
  %55 = fadd <16 x float> %value_phi44, %value_phi8.lcssa
  %res.i225 = shufflevector <16 x float> %55, <16 x float> poison, <8 x i32> <i32 0, i32 1, i32 2, i32 3, i32 4, i32 5, i32 6, i32 7>
  %res.i226 = shufflevector <16 x float> %55, <16 x float> poison, <8 x i32> <i32 8, i32 9, i32 10, i32 11, i32 12, i32 13, i32 14, i32 15>
  %56 = fadd <8 x float> %res.i225, %res.i226
  %res.i227 = shufflevector <8 x float> %56, <8 x float> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i228 = shufflevector <8 x float> %56, <8 x float> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %57 = fadd <4 x float> %res.i227, %res.i228
  %res.i229 = shufflevector <4 x float> %57, <4 x float> poison, <2 x i32> <i32 0, i32 1>
  %res.i230 = shufflevector <4 x float> %57, <4 x float> poison, <2 x i32> <i32 2, i32 3>
  %58 = fadd <2 x float> %res.i229, %res.i230
  %res.i231 = shufflevector <2 x float> %58, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i232 = shufflevector <2 x float> %58, <2 x float> poison, <1 x i32> <i32 1>
  %59 = fadd <1 x float> %res.i231, %res.i232
  %60 = extractelement <1 x float> %59, i64 0
  %61 = fadd <16 x float> %value_phi43, %value_phi18.lcssa
  %res.i217 = shufflevector <16 x float> %61, <16 x float> poison, <8 x i32> <i32 0, i32 1, i32 2, i32 3, i32 4, i32 5, i32 6, i32 7>
  %res.i218 = shufflevector <16 x float> %61, <16 x float> poison, <8 x i32> <i32 8, i32 9, i32 10, i32 11, i32 12, i32 13, i32 14, i32 15>
  %62 = fadd <8 x float> %res.i217, %res.i218
  %res.i219 = shufflevector <8 x float> %62, <8 x float> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i220 = shufflevector <8 x float> %62, <8 x float> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %63 = fadd <4 x float> %res.i219, %res.i220
  %res.i221 = shufflevector <4 x float> %63, <4 x float> poison, <2 x i32> <i32 0, i32 1>
  %res.i222 = shufflevector <4 x float> %63, <4 x float> poison, <2 x i32> <i32 2, i32 3>
  %64 = fadd <2 x float> %res.i221, %res.i222
  %res.i223 = shufflevector <2 x float> %64, <2 x float> poison, <1 x i32> zeroinitializer
  %res.i224 = shufflevector <2 x float> %64, <2 x float> poison, <1 x i32> <i32 1>
  %65 = fadd <1 x float> %res.i223, %res.i224
  %66 = extractelement <1 x float> %65, i64 0
  %67 = fadd float %66, %value_phi51.lcssa
  %68 = fadd float %60, %value_phi52.lcssa
  %"new::Complex.unbox.fca.0.insert" = insertvalue [2 x float] zeroinitializer, float %67, 0
  %"new::Complex.unbox.fca.1.insert" = insertvalue [2 x float] %"new::Complex.unbox.fca.0.insert", float %68, 1
  ret [2 x float] %"new::Complex.unbox.fca.1.insert"

pass:                                             ; preds = %L139, %L134
  %value_phi43 = phi <16 x float> [ %41, %L139 ], [ %value_phi16.lcssa, %L134 ]
  %value_phi44 = phi <16 x float> [ %44, %L139 ], [ %value_phi6.lcssa, %L134 ]
  %69 = add nsw i64 %"n::Int64", 1
  %70 = sub i64 %69, %value_phi20.lcssa
  %71 = sdiv i64 %70, 16
  %72 = shl nsw i64 %71, 4
  %73 = add i64 %72, %value_phi20.lcssa
  %.not235246 = icmp sgt i64 %73, %"n::Int64"
  br i1 %.not235246, label %L846, label %L844.lr.ph

L844.lr.ph:                                       ; preds = %pass
  %74 = getelementptr inbounds i8, ptr %"x::SubArray", i64 24
  %.unbox57 = load i64, ptr %74, align 8
  %memoryref_data = load ptr, ptr %0, align 8
  %75 = getelementptr inbounds i8, ptr %"y::SubArray", i64 24
  %.unbox63 = load i64, ptr %75, align 8
  %memoryref_data68 = load ptr, ptr %1, align 8
  br label %L844
}
