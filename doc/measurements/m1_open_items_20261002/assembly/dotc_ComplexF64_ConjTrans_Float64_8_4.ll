; Function Signature: vdot(Base.Val{8}, Base.Val{4}, InnerBLAS.UnitStride, InnerBLAS.ConjTrans, Array{Base.Complex{Float64}, 1}, Array{Base.Complex{Float64}, 1}, Int64)
define void @julia_vdot_6598(ptr noalias nocapture noundef nonnull sret([2 x double]) align 8 dereferenceable(16) %sret_return, ptr noundef nonnull align 8 dereferenceable(24) %"x::Array", ptr noundef nonnull align 8 dereferenceable(24) %"y::Array", i64 signext %"n::Int64") #0 {
top:
  %.not188 = icmp slt i64 %"n::Int64", 32
  br i1 %.not188, label %L234, label %L232.lr.ph

L232.lr.ph:                                       ; preds = %top
  %0 = load ptr, ptr %"x::Array", align 8
  %invariant.gep = getelementptr i8, ptr %0, i64 -16
  %1 = load ptr, ptr %"y::Array", align 8
  %invariant.gep212 = getelementptr i8, ptr %1, i64 -16
  %invariant.gep214 = getelementptr i8, ptr %0, i64 112
  %invariant.gep216 = getelementptr i8, ptr %1, i64 112
  %invariant.gep218 = getelementptr i8, ptr %0, i64 240
  %invariant.gep220 = getelementptr i8, ptr %1, i64 240
  %invariant.gep222 = getelementptr i8, ptr %0, i64 368
  %invariant.gep224 = getelementptr i8, ptr %1, i64 368
  br label %L232

L232:                                             ; preds = %L232, %L232.lr.ph
  %value_phi40197 = phi i64 [ 1, %L232.lr.ph ], [ %23, %L232 ]
  %value_phi38196 = phi <8 x double> [ zeroinitializer, %L232.lr.ph ], [ %19, %L232 ]
  %value_phi36195 = phi <8 x double> [ zeroinitializer, %L232.lr.ph ], [ %14, %L232 ]
  %value_phi34194 = phi <8 x double> [ zeroinitializer, %L232.lr.ph ], [ %9, %L232 ]
  %value_phi32193 = phi <8 x double> [ zeroinitializer, %L232.lr.ph ], [ %4, %L232 ]
  %value_phi18192 = phi <8 x double> [ zeroinitializer, %L232.lr.ph ], [ %22, %L232 ]
  %value_phi16191 = phi <8 x double> [ zeroinitializer, %L232.lr.ph ], [ %17, %L232 ]
  %value_phi14190 = phi <8 x double> [ zeroinitializer, %L232.lr.ph ], [ %12, %L232 ]
  %value_phi12189 = phi <8 x double> [ zeroinitializer, %L232.lr.ph ], [ %7, %L232 ]
  %2 = shl i64 %value_phi40197, 4
  %gep = getelementptr i8, ptr %invariant.gep, i64 %2
  %res.i = load <16 x double>, ptr %gep, align 8
  %res.i124 = shufflevector <16 x double> %res.i, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i125 = shufflevector <16 x double> %res.i, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %gep213 = getelementptr i8, ptr %invariant.gep212, i64 %2
  %res.i126 = load <16 x double>, ptr %gep213, align 8
  %res.i127 = shufflevector <16 x double> %res.i126, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i128 = shufflevector <16 x double> %res.i126, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %3 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i124, <8 x double> %res.i127, <8 x double> %value_phi32193)
  %4 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i125, <8 x double> %res.i128, <8 x double> %3)
  %5 = fneg <8 x double> %res.i125
  %6 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i124, <8 x double> %res.i128, <8 x double> %value_phi12189)
  %7 = call <8 x double> @llvm.fma.v8f64(<8 x double> %5, <8 x double> %res.i127, <8 x double> %6)
  %gep215 = getelementptr i8, ptr %invariant.gep214, i64 %2
  %res.i129 = load <16 x double>, ptr %gep215, align 8
  %res.i130 = shufflevector <16 x double> %res.i129, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i131 = shufflevector <16 x double> %res.i129, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %gep217 = getelementptr i8, ptr %invariant.gep216, i64 %2
  %res.i132 = load <16 x double>, ptr %gep217, align 8
  %res.i133 = shufflevector <16 x double> %res.i132, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i134 = shufflevector <16 x double> %res.i132, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %8 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i130, <8 x double> %res.i133, <8 x double> %value_phi34194)
  %9 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i131, <8 x double> %res.i134, <8 x double> %8)
  %10 = fneg <8 x double> %res.i131
  %11 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i130, <8 x double> %res.i134, <8 x double> %value_phi14190)
  %12 = call <8 x double> @llvm.fma.v8f64(<8 x double> %10, <8 x double> %res.i133, <8 x double> %11)
  %gep219 = getelementptr i8, ptr %invariant.gep218, i64 %2
  %res.i135 = load <16 x double>, ptr %gep219, align 8
  %res.i136 = shufflevector <16 x double> %res.i135, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i137 = shufflevector <16 x double> %res.i135, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %gep221 = getelementptr i8, ptr %invariant.gep220, i64 %2
  %res.i138 = load <16 x double>, ptr %gep221, align 8
  %res.i139 = shufflevector <16 x double> %res.i138, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i140 = shufflevector <16 x double> %res.i138, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %13 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i136, <8 x double> %res.i139, <8 x double> %value_phi36195)
  %14 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i137, <8 x double> %res.i140, <8 x double> %13)
  %15 = fneg <8 x double> %res.i137
  %16 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i136, <8 x double> %res.i140, <8 x double> %value_phi16191)
  %17 = call <8 x double> @llvm.fma.v8f64(<8 x double> %15, <8 x double> %res.i139, <8 x double> %16)
  %gep223 = getelementptr i8, ptr %invariant.gep222, i64 %2
  %res.i141 = load <16 x double>, ptr %gep223, align 8
  %res.i142 = shufflevector <16 x double> %res.i141, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i143 = shufflevector <16 x double> %res.i141, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %gep225 = getelementptr i8, ptr %invariant.gep224, i64 %2
  %res.i144 = load <16 x double>, ptr %gep225, align 8
  %res.i145 = shufflevector <16 x double> %res.i144, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i146 = shufflevector <16 x double> %res.i144, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %18 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i142, <8 x double> %res.i145, <8 x double> %value_phi38196)
  %19 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i143, <8 x double> %res.i146, <8 x double> %18)
  %20 = fneg <8 x double> %res.i143
  %21 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i142, <8 x double> %res.i146, <8 x double> %value_phi18192)
  %22 = call <8 x double> @llvm.fma.v8f64(<8 x double> %20, <8 x double> %res.i145, <8 x double> %21)
  %23 = add i64 %value_phi40197, 32
  %24 = add i64 %value_phi40197, 63
  %.not = icmp sgt i64 %24, %"n::Int64"
  br i1 %.not, label %L234, label %L232

L234:                                             ; preds = %L232, %top
  %value_phi12.lcssa = phi <8 x double> [ zeroinitializer, %top ], [ %7, %L232 ]
  %value_phi14.lcssa = phi <8 x double> [ zeroinitializer, %top ], [ %12, %L232 ]
  %value_phi16.lcssa = phi <8 x double> [ zeroinitializer, %top ], [ %17, %L232 ]
  %value_phi18.lcssa = phi <8 x double> [ zeroinitializer, %top ], [ %22, %L232 ]
  %value_phi32.lcssa = phi <8 x double> [ zeroinitializer, %top ], [ %4, %L232 ]
  %value_phi34.lcssa = phi <8 x double> [ zeroinitializer, %top ], [ %9, %L232 ]
  %value_phi36.lcssa = phi <8 x double> [ zeroinitializer, %top ], [ %14, %L232 ]
  %value_phi38.lcssa = phi <8 x double> [ zeroinitializer, %top ], [ %19, %L232 ]
  %value_phi40.lcssa = phi i64 [ 1, %top ], [ %23, %L232 ]
  %25 = add i64 %value_phi40.lcssa, 7
  %.not183 = icmp sgt i64 %25, %"n::Int64"
  br i1 %.not183, label %L275, label %L239

L239:                                             ; preds = %L234
  %26 = load ptr, ptr %"x::Array", align 8
  %27 = shl i64 %value_phi40.lcssa, 4
  %28 = getelementptr i8, ptr %26, i64 %27
  %29 = getelementptr i8, ptr %28, i64 -16
  %res.i147 = load <16 x double>, ptr %29, align 8
  %res.i148 = shufflevector <16 x double> %res.i147, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i149 = shufflevector <16 x double> %res.i147, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %30 = load ptr, ptr %"y::Array", align 8
  %31 = getelementptr i8, ptr %30, i64 %27
  %32 = getelementptr i8, ptr %31, i64 -16
  %res.i150 = load <16 x double>, ptr %32, align 8
  %res.i151 = shufflevector <16 x double> %res.i150, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i152 = shufflevector <16 x double> %res.i150, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %33 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i148, <8 x double> %res.i151, <8 x double> %value_phi32.lcssa)
  %34 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i149, <8 x double> %res.i152, <8 x double> %33)
  %35 = fneg <8 x double> %res.i149
  %36 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i148, <8 x double> %res.i152, <8 x double> %value_phi12.lcssa)
  %37 = call <8 x double> @llvm.fma.v8f64(<8 x double> %35, <8 x double> %res.i151, <8 x double> %36)
  br label %L275

L275:                                             ; preds = %L239, %L234
  %value_phi73 = phi <8 x double> [ %34, %L239 ], [ %value_phi32.lcssa, %L234 ]
  %value_phi74 = phi <8 x double> [ %37, %L239 ], [ %value_phi12.lcssa, %L234 ]
  %38 = add i64 %value_phi40.lcssa, 15
  %.not184 = icmp sgt i64 %38, %"n::Int64"
  br i1 %.not184, label %L316, label %L280

L280:                                             ; preds = %L275
  %39 = load ptr, ptr %"x::Array", align 8
  %40 = shl i64 %value_phi40.lcssa, 4
  %41 = getelementptr i8, ptr %39, i64 %40
  %42 = getelementptr i8, ptr %41, i64 112
  %res.i153 = load <16 x double>, ptr %42, align 8
  %res.i154 = shufflevector <16 x double> %res.i153, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i155 = shufflevector <16 x double> %res.i153, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %43 = load ptr, ptr %"y::Array", align 8
  %44 = getelementptr i8, ptr %43, i64 %40
  %45 = getelementptr i8, ptr %44, i64 112
  %res.i156 = load <16 x double>, ptr %45, align 8
  %res.i157 = shufflevector <16 x double> %res.i156, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i158 = shufflevector <16 x double> %res.i156, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %46 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i154, <8 x double> %res.i157, <8 x double> %value_phi34.lcssa)
  %47 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i155, <8 x double> %res.i158, <8 x double> %46)
  %48 = fneg <8 x double> %res.i155
  %49 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i154, <8 x double> %res.i158, <8 x double> %value_phi14.lcssa)
  %50 = call <8 x double> @llvm.fma.v8f64(<8 x double> %48, <8 x double> %res.i157, <8 x double> %49)
  br label %L316

L316:                                             ; preds = %L280, %L275
  %value_phi77 = phi <8 x double> [ %47, %L280 ], [ %value_phi34.lcssa, %L275 ]
  %value_phi78 = phi <8 x double> [ %50, %L280 ], [ %value_phi14.lcssa, %L275 ]
  %51 = add i64 %value_phi40.lcssa, 23
  %.not185 = icmp sgt i64 %51, %"n::Int64"
  br i1 %.not185, label %pass, label %L321

L321:                                             ; preds = %L316
  %52 = load ptr, ptr %"x::Array", align 8
  %53 = shl i64 %value_phi40.lcssa, 4
  %54 = getelementptr i8, ptr %52, i64 %53
  %55 = getelementptr i8, ptr %54, i64 240
  %res.i159 = load <16 x double>, ptr %55, align 8
  %res.i160 = shufflevector <16 x double> %res.i159, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i161 = shufflevector <16 x double> %res.i159, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %56 = load ptr, ptr %"y::Array", align 8
  %57 = getelementptr i8, ptr %56, i64 %53
  %58 = getelementptr i8, ptr %57, i64 240
  %res.i162 = load <16 x double>, ptr %58, align 8
  %res.i163 = shufflevector <16 x double> %res.i162, <16 x double> poison, <8 x i32> <i32 0, i32 2, i32 4, i32 6, i32 8, i32 10, i32 12, i32 14>
  %res.i164 = shufflevector <16 x double> %res.i162, <16 x double> poison, <8 x i32> <i32 1, i32 3, i32 5, i32 7, i32 9, i32 11, i32 13, i32 15>
  %59 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i160, <8 x double> %res.i163, <8 x double> %value_phi36.lcssa)
  %60 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i161, <8 x double> %res.i164, <8 x double> %59)
  %61 = fneg <8 x double> %res.i161
  %62 = call <8 x double> @llvm.fma.v8f64(<8 x double> %res.i160, <8 x double> %res.i164, <8 x double> %value_phi16.lcssa)
  %63 = call <8 x double> @llvm.fma.v8f64(<8 x double> %61, <8 x double> %res.i163, <8 x double> %62)
  br label %pass

L530:                                             ; preds = %L530.lr.ph, %L530
  %value_phi91209 = phi i64 [ %92, %L530.lr.ph ], [ %71, %L530 ]
  %value_phi88208 = phi double [ 0.000000e+00, %L530.lr.ph ], [ %70, %L530 ]
  %value_phi87207 = phi double [ 0.000000e+00, %L530.lr.ph ], [ %68, %L530 ]
  %memoryref_offset = shl i64 %value_phi91209, 4
  %64 = getelementptr i8, ptr %memoryref_data, i64 %memoryref_offset
  %memoryref_data93 = getelementptr i8, ptr %64, i64 -16
  %.sroa.0122.0.copyload = load double, ptr %memoryref_data93, align 8
  %.sroa.5123.0.memoryref_data93.sroa_idx = getelementptr i8, ptr %64, i64 -8
  %.sroa.5123.0.copyload = load double, ptr %.sroa.5123.0.memoryref_data93.sroa_idx, align 8
  %65 = fneg double %.sroa.5123.0.copyload
  %66 = getelementptr i8, ptr %memoryref_data96, i64 %memoryref_offset
  %memoryref_data104 = getelementptr i8, ptr %66, i64 -16
  %.sroa.0.0.copyload = load double, ptr %memoryref_data104, align 8
  %.sroa.5.0.memoryref_data104.sroa_idx = getelementptr i8, ptr %66, i64 -8
  %.sroa.5.0.copyload = load double, ptr %.sroa.5.0.memoryref_data104.sroa_idx, align 8
  %67 = call double @llvm.fma.f64(double %.sroa.0122.0.copyload, double %.sroa.0.0.copyload, double %value_phi87207)
  %68 = call double @llvm.fma.f64(double %.sroa.5123.0.copyload, double %.sroa.5.0.copyload, double %67)
  %69 = call double @llvm.fma.f64(double %.sroa.0122.0.copyload, double %.sroa.5.0.copyload, double %value_phi88208)
  %70 = call double @llvm.fma.f64(double %65, double %.sroa.0.0.copyload, double %69)
  %71 = add i64 %value_phi91209, 1
  %.not187 = icmp sgt i64 %71, %"n::Int64"
  br i1 %.not187, label %L532, label %L530

L532:                                             ; preds = %pass, %L530
  %value_phi87.lcssa = phi double [ 0.000000e+00, %pass ], [ %68, %L530 ]
  %value_phi88.lcssa = phi double [ 0.000000e+00, %pass ], [ %70, %L530 ]
  %72 = fadd <8 x double> %value_phi74, %value_phi78
  %73 = fadd <8 x double> %value_phi82, %value_phi18.lcssa
  %74 = fadd <8 x double> %72, %73
  %res.i177 = shufflevector <8 x double> %74, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i178 = shufflevector <8 x double> %74, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %75 = fadd <4 x double> %res.i177, %res.i178
  %res.i179 = shufflevector <4 x double> %75, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i180 = shufflevector <4 x double> %75, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %76 = fadd <2 x double> %res.i179, %res.i180
  %res.i181 = shufflevector <2 x double> %76, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i182 = shufflevector <2 x double> %76, <2 x double> poison, <1 x i32> <i32 1>
  %77 = fadd <1 x double> %res.i181, %res.i182
  %78 = extractelement <1 x double> %77, i64 0
  %79 = fadd <8 x double> %value_phi73, %value_phi77
  %80 = fadd <8 x double> %value_phi81, %value_phi38.lcssa
  %81 = fadd <8 x double> %79, %80
  %res.i171 = shufflevector <8 x double> %81, <8 x double> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 3>
  %res.i172 = shufflevector <8 x double> %81, <8 x double> poison, <4 x i32> <i32 4, i32 5, i32 6, i32 7>
  %82 = fadd <4 x double> %res.i171, %res.i172
  %res.i173 = shufflevector <4 x double> %82, <4 x double> poison, <2 x i32> <i32 0, i32 1>
  %res.i174 = shufflevector <4 x double> %82, <4 x double> poison, <2 x i32> <i32 2, i32 3>
  %83 = fadd <2 x double> %res.i173, %res.i174
  %res.i175 = shufflevector <2 x double> %83, <2 x double> poison, <1 x i32> zeroinitializer
  %res.i176 = shufflevector <2 x double> %83, <2 x double> poison, <1 x i32> <i32 1>
  %84 = fadd <1 x double> %res.i175, %res.i176
  %85 = extractelement <1 x double> %84, i64 0
  %86 = fadd double %85, %value_phi87.lcssa
  %87 = fadd double %78, %value_phi88.lcssa
  store double %86, ptr %sret_return, align 8
  %"new::Complex.sroa.2.0.sret_return.sroa_idx" = getelementptr inbounds i8, ptr %sret_return, i64 8
  store double %87, ptr %"new::Complex.sroa.2.0.sret_return.sroa_idx", align 8
  ret void

pass:                                             ; preds = %L321, %L316
  %value_phi81 = phi <8 x double> [ %60, %L321 ], [ %value_phi36.lcssa, %L316 ]
  %value_phi82 = phi <8 x double> [ %63, %L321 ], [ %value_phi16.lcssa, %L316 ]
  %88 = add nsw i64 %"n::Int64", 1
  %89 = sub i64 %88, %value_phi40.lcssa
  %90 = sdiv i64 %89, 8
  %91 = shl nsw i64 %90, 3
  %92 = add i64 %91, %value_phi40.lcssa
  %.not187206 = icmp sgt i64 %92, %"n::Int64"
  br i1 %.not187206, label %L532, label %L530.lr.ph

L530.lr.ph:                                       ; preds = %pass
  %memoryref_data = load ptr, ptr %"x::Array", align 8
  %memoryref_data96 = load ptr, ptr %"y::Array", align 8
  br label %L530
}
