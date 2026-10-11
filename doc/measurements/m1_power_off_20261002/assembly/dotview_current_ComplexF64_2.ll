; Function Signature: vdot(Base.Val{8}, Base.Val{2}, InnerBLAS.UnitStride, InnerBLAS.ConjTrans, Base.SubArray{Base.Complex{Float64}, 1, Array{Base.Complex{Float64}, 1}, Tuple{Base.UnitRange{Int64}}, true}, Base.SubArray{Base.Complex{Float64}, 1, Array{Base.Complex{Float64}, 1}, Tuple{Base.UnitRange{Int64}}, true}, Int64)
define void @julia_vdot_6875(ptr noalias nocapture noundef nonnull sret([2 x double]) align 8 dereferenceable(16) %sret_return, ptr nocapture noundef nonnull readonly align 8 dereferenceable(40) %"x::SubArray", ptr nocapture readonly %.roots.x, ptr nocapture noundef nonnull readonly align 8 dereferenceable(40) %"y::SubArray", ptr nocapture readonly %.roots.y, i64 signext %"n::Int64") #0 {
top:
  %0 = load ptr, ptr %.roots.x, align 8
  %1 = load ptr, ptr %.roots.y, align 8
  %.not138 = icmp slt i64 %"n::Int64", 16
  br i1 %.not138, label %L134, label %L132.lr.ph

L132.lr.ph:                                       ; preds = %top
  %2 = getelementptr inbounds i8, ptr %"x::SubArray", i64 24
  %.unbox = load i64, ptr %2, align 8
  %3 = getelementptr inbounds i8, ptr %"y::SubArray", i64 24
  %.unbox21 = load i64, ptr %3, align 8
  %4 = load ptr, ptr %0, align 8
  %invariant.gep = getelementptr i8, ptr %4, i64 -16
  %5 = load ptr, ptr %1, align 8
  %invariant.gep154 = getelementptr i8, ptr %5, i64 -16
  br label %L132

L132:                                             ; preds = %L132, %L132.lr.ph
  %value_phi20143 = phi i64 [ 1, %L132.lr.ph ], [ %25, %L132 ]
  %value_phi18142 = phi <8 x double> [ zeroinitializer, %L132.lr.ph ], [ %21, %L132 ]
  %value_phi16141 = phi <8 x double> [ zeroinitializer, %L132.lr.ph ], [ %11, %L132 ]
  %value_phi8140 = phi <8 x double> [ zeroinitializer, %L132.lr.ph ], [ %24, %L132 ]
  %value_phi6139 = phi <8 x double> [ zeroinitializer, %L132.lr.ph ], [ %14, %L132 ]
  %6 = add i64 %.unbox, %value_phi20143
  %7 = shl i64 %6, 4
  %gep = getelementptr i8, ptr %invariant.gep, i64 %7
  %res.i = load <16 x double>, ptr %gep, align 8
  %res.i100 = shufflevector <16 x double> %res.i, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i101 = shufflevector <16 x double> %res.i, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %8 = add i64 %.unbox21, %value_phi20143
  %9 = shl i64 %8, 4
  %gep155 = getelementptr i8, ptr %invariant.gep154, i64 %9
  %res.i102 = load <16 x double>, ptr %gep155, align 8
  %res.i103 = shufflevector <16 x double> %res.i102, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i104 = shufflevector <16 x double> %res.i102, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %10 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i100, <8 x double> %res.i103, <8 x double> %value_phi16141)
  %11 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i101, <8 x double> %res.i104, <8 x double> %10)
  %12 = fneg <8 x double> %res.i101
  %13 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i100, <8 x double> %res.i104, <8 x double> %value_phi6139)
  %14 = call <8 x double> @llvm.fma.v8f64(<8 x double> %12, <8 x double> %res.i103, <8 x double> %13)
  %15 = add nuw nsw i64 %value_phi20143, 8
  %16 = add i64 %.unbox, %15
  %17 = shl i64 %16, 4
  %gep157 = getelementptr i8, ptr %invariant.gep, i64 %17
  %res.i105 = load <16 x double>, ptr %gep157, align 8
  %res.i106 = shufflevector <16 x double> %res.i105, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i107 = shufflevector <16 x double> %res.i105, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %18 = add i64 %.unbox21, %15
  %19 = shl i64 %18, 4
  %gep159 = getelementptr i8, ptr %invariant.gep154, i64 %19
  %res.i108 = load <16 x double>, ptr %gep159, align 8
  %res.i109 = shufflevector <16 x double> %res.i108, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i110 = shufflevector <16 x double> %res.i108, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %20 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i106, <8 x double> %res.i109, <8 x double> %value_phi18142)
  %21 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i107, <8 x double> %res.i110, <8 x double> %20)
  %22 = fneg <8 x double> %res.i107
  %23 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i106, <8 x double> %res.i110, <8 x double> %value_phi8140)
  %24 = call <8 x double> @llvm.fma.v8f64(<8 x double> %22, <8 x double> %res.i109, <8 x double> %23)
  %25 = add i64 %value_phi20143, 16
  %26 = add i64 %value_phi20143, 31
  %.not = icmp sgt i64 %26, %"n::Int64"
  br i1 %.not, label %L134, label %L132

L134:                                             ; preds = %L132, %top
  %value_phi6.lcssa = phi <8 x double> [ zeroinitializer, %top ], [ %14, %L132 ]
  %value_phi8.lcssa = phi <8 x double> [ zeroinitializer, %top ], [ %24, %L132 ]
  %value_phi16.lcssa = phi <8 x double> [ zeroinitializer, %top ], [ %11, %L132 ]
  %value_phi18.lcssa = phi <8 x double> [ zeroinitializer, %top ], [ %21, %L132 ]
  %value_phi20.lcssa = phi i64 [ 1, %top ], [ %25, %L132 ]
  %27 = add i64 %value_phi20.lcssa, 7
  %.not135 = icmp sgt i64 %27, %"n::Int64"
  br i1 %.not135, label %pass, label %L139

L139:                                             ; preds = %L134
  %28 = getelementptr inbounds i8, ptr %"x::SubArray", i64 24
  %.unbox39 = load i64, ptr %28, align 8
  %29 = add i64 %.unbox39, %value_phi20.lcssa
  %30 = load ptr, ptr %0, align 8
  %31 = shl i64 %29, 4
  %32 = getelementptr i8, ptr %30, i64 %31
  %33 = getelementptr i8, ptr %32, i64 -16
  %res.i111 = load <16 x double>, ptr %33, align 8
  %res.i112 = shufflevector <16 x double> %res.i111, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i113 = shufflevector <16 x double> %res.i111, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %34 = getelementptr inbounds i8, ptr %"y::SubArray", i64 24
  %.unbox41 = load i64, ptr %34, align 8
  %35 = add i64 %.unbox41, %value_phi20.lcssa
  %36 = load ptr, ptr %1, align 8
  %37 = shl i64 %35, 4
  %38 = getelementptr i8, ptr %36, i64 %37
  %39 = getelementptr i8, ptr %38, i64 -16
  %res.i114 = load <16 x double>, ptr %39, align 8
  %res.i115 = shufflevector <16 x double> %res.i114, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i116 = shufflevector <16 x double> %res.i114, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %40 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i112, <8 x double> %res.i115, <8 x double> %value_phi16.lcssa)
  %41 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i113, <8 x double> %res.i116, <8 x double> %40)
  %42 = fneg <8 x double> %res.i113
  %43 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i112, <8 x double> %res.i116, <8 x double> %value_phi6.lcssa)
  %44 = call <8 x double> @llvm.fma.v8f64(<8 x double> %42, <8 x double> %res.i115, <8 x double> %43)
  br label %pass

L400:                                             ; preds = %L400.lr.ph, %L400
  %value_phi55151 = phi i64 [ %71, %L400.lr.ph ], [ %54, %L400 ]
  %value_phi52150 = phi double [ 0.000000e+00, %L400.lr.ph ], [ %53, %L400 ]
  %value_phi51149 = phi double [ 0.000000e+00, %L400.lr.ph ], [ %51, %L400 ]
  %45 = add i64 %.unbox57, %value_phi55151
  %memoryref_offset = shl i64 %45, 4
  %46 = getelementptr i8, ptr %memoryref_data, i64 %memoryref_offset
  %memoryref_data59 = getelementptr i8, ptr %46, i64 -16
  %.sroa.098.0.copyload = load double, ptr %memoryref_data59, align 8
  %.sroa.599.0.memoryref_data59.sroa_idx = getelementptr i8, ptr %46, i64 -8
  %.sroa.599.0.copyload = load double, ptr %.sroa.599.0.memoryref_data59.sroa_idx, align 8
  %47 = fneg double %.sroa.599.0.copyload
  %48 = add i64 %.unbox63, %value_phi55151
  %memoryref_offset70 = shl i64 %48, 4
  %49 = getelementptr i8, ptr %memoryref_data68, i64 %memoryref_offset70
  %memoryref_data76 = getelementptr i8, ptr %49, i64 -16
  %.sroa.0.0.copyload = load double, ptr %memoryref_data76, align 8
  %.sroa.5.0.memoryref_data76.sroa_idx = getelementptr i8, ptr %49, i64 -8
  %.sroa.5.0.copyload = load double, ptr %.sroa.5.0.memoryref_data76.sroa_idx, align 8
  %50 = call double @llvm.fma.f64(double %.sroa.098.0.copyload, double %.sroa.0.0.copyload, double %value_phi51149)
  %51 = call double @llvm.fma.f64(double %.sroa.599.0.copyload, double %.sroa.5.0.copyload, double %50)
  %52 = call double @llvm.fma.f64(double %.sroa.098.0.copyload, double %.sroa.5.0.copyload, double %value_phi52150)
  %53 = call double @llvm.fma.f64(double %47, double %.sroa.0.0.copyload, double %52)
  %54 = add i64 %value_phi55151, 1
  %.not137 = icmp sgt i64 %54, %"n::Int64"
  br i1 %.not137, label %L402, label %L400

L402:                                             ; preds = %pass, %L400
  %value_phi51.lcssa = phi double [ 0.000000e+00, %pass ], [ %51, %L400 ]
  %value_phi52.lcssa = phi double [ 0.000000e+00, %pass ], [ %53, %L400 ]
  %55 = fadd <8 x double> %value_phi44, %value_phi8.lcssa
  %res.i129 = shufflevector <8 x double> %55, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i130 = shufflevector <8 x double> %55, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %56 = fadd <4 x double> %res.i129, %res.i130
  %res.i131 = shufflevector <4 x double> %56, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i132 = shufflevector <4 x double> %56, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %57 = fadd <2 x double> %res.i131, %res.i132
  %res.i133 = shufflevector <2 x double> %57, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i134 = shufflevector <2 x double> %57, <2 x double> poison, <1 x i32> <i32 1>
  %58 = fadd <1 x double> %res.i133, %res.i134
  %59 = extractelement <1 x double> %58, i64 0
  %60 = fadd <8 x double> %value_phi43, %value_phi18.lcssa
  %res.i123 = shufflevector <8 x double> %60, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i124 = shufflevector <8 x double> %60, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %61 = fadd <4 x double> %res.i123, %res.i124
  %res.i125 = shufflevector <4 x double> %61, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i126 = shufflevector <4 x double> %61, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %62 = fadd <2 x double> %res.i125, %res.i126
  %res.i127 = shufflevector <2 x double> %62, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i128 = shufflevector <2 x double> %62, <2 x double> poison, <1 x i32> <i32 1>
  %63 = fadd <1 x double> %res.i127, %res.i128
  %64 = extractelement <1 x double> %63, i64 0
  %65 = fadd double %64, %value_phi51.lcssa
  %66 = fadd double %59, %value_phi52.lcssa
  store double %65, ptr %sret_return, align 8
  %"new::Complex.sroa.2.0.sret_return.sroa_idx" = getelementptr inbounds i8, ptr %sret_return, i64 8
  store double %66, ptr %"new::Complex.sroa.2.0.sret_return.sroa_idx", align 8
  ret void

pass:                                             ; preds = %L139, %L134
  %value_phi43 = phi <8 x double> [ %41, %L139 ], [ %value_phi16.lcssa, %L134 ]
  %value_phi44 = phi <8 x double> [ %44, %L139 ], [ %value_phi6.lcssa, %L134 ]
  %67 = add nsw i64 %"n::Int64", 1
  %68 = sub i64 %67, %value_phi20.lcssa
  %69 = sdiv i64 %68, 8
  %70 = shl nsw i64 %69, 3
  %71 = add i64 %70, %value_phi20.lcssa
  %.not137148 = icmp sgt i64 %71, %"n::Int64"
  br i1 %.not137148, label %L402, label %L400.lr.ph

L400.lr.ph:                                       ; preds = %pass
  %72 = getelementptr inbounds i8, ptr %"x::SubArray", i64 24
  %.unbox57 = load i64, ptr %72, align 8
  %memoryref_data = load ptr, ptr %0, align 8
  %73 = getelementptr inbounds i8, ptr %"y::SubArray", i64 24
  %.unbox63 = load i64, ptr %73, align 8
  %memoryref_data68 = load ptr, ptr %1, align 8
  br label %L400
}
