; Function Signature: axpby!(Base.Complex{Float64}, Array{Base.Complex{Float64}, 1}, Base.Complex{Float64}, Array{Base.Complex{Float64}, 1}, InnerBLAS.Vectorized{4, 2})
define nonnull ptr @"julia_axpby!_6389"(ptr nocapture noundef nonnull readonly align 8 dereferenceable(16) %"\CE\B1::Complex", ptr noundef nonnull align 8 dereferenceable(24) %"x::Array", ptr nocapture noundef nonnull readonly align 8 dereferenceable(16) %"\CE\B2::Complex", ptr noundef nonnull align 8 dereferenceable(24) %"y::Array") #0 {
top:
  %"x::Array.size_ptr" = getelementptr inbounds i8, ptr %"x::Array", i64 16
  %"x::Array.size.0.copyload" = load i64, ptr %"x::Array.size_ptr", align 8
  %"y::Array.size_ptr" = getelementptr inbounds i8, ptr %"y::Array", i64 16
  %"y::Array.size.0.copyload" = load i64, ptr %"y::Array.size_ptr", align 8
  %.not = icmp eq i64 %"x::Array.size.0.copyload", %"y::Array.size.0.copyload"
  br i1 %.not, label %L12, label %L10

L10:                                              ; preds = %top
  call void @j_throw_lengths_6399(ptr nonnull @"jl_sym#axpby!#6400.jit", i64 signext %"x::Array.size.0.copyload", i64 signext %"y::Array.size.0.copyload") #15
  unreachable

L12:                                              ; preds = %top
  %.not77 = icmp eq i64 %"x::Array.size.0.copyload", 0
  br i1 %.not77, label %common.ret, label %L15

common.ret:                                       ; preds = %L180, %L177, %L130, %L127, %L73, %L70, %L49, %L44, %L41, %L12
  ret ptr %"y::Array"

L15:                                              ; preds = %L12
  %"\CE\B1::Complex.unbox" = load double, ptr %"\CE\B1::Complex", align 8
  %0 = fcmp une double %"\CE\B1::Complex.unbox", 0.000000e+00
  %"\CE\B1::Complex.im_ptr" = getelementptr inbounds i8, ptr %"\CE\B1::Complex", i64 8
  %"\CE\B1::Complex.im_ptr.unbox" = load double, ptr %"\CE\B1::Complex.im_ptr", align 8
  %1 = fcmp une double %"\CE\B1::Complex.im_ptr.unbox", 0.000000e+00
  %.not80 = or i1 %0, %1
  %"\CE\B2::Complex.unbox15" = load double, ptr %"\CE\B2::Complex", align 8
  %2 = fcmp une double %"\CE\B2::Complex.unbox15", 0.000000e+00
  %"\CE\B2::Complex.im_ptr16" = getelementptr inbounds i8, ptr %"\CE\B2::Complex", i64 8
  %"\CE\B2::Complex.im_ptr16.unbox" = load double, ptr %"\CE\B2::Complex.im_ptr16", align 8
  %3 = fcmp une double %"\CE\B2::Complex.im_ptr16.unbox", 0.000000e+00
  %.not93 = or i1 %2, %3
  br i1 %.not80, label %L79, label %L21

L21:                                              ; preds = %L15
  br i1 %.not93, label %L49, label %L27

L27:                                              ; preds = %L21
  %4 = load ptr, ptr %"y::Array", align 8
  %bitcast_coercion = ptrtoint ptr %4 to i64
  %5 = and i64 %bitcast_coercion, 7
  %.not84.not = icmp eq i64 %5, 0
  br i1 %.not84.not, label %L44, label %L41

L41:                                              ; preds = %L27
  %6 = call nonnull ptr @"j_fill_kernel!_6391"(ptr nocapture nonnull readonly @"_j_const#1", ptr nonnull %"y::Array", i64 signext %"x::Array.size.0.copyload")
  br label %common.ret

L44:                                              ; preds = %L27
  %7 = call nonnull ptr @"j_fill_kernel!_6392"(ptr nocapture nonnull readonly @"_j_const#1", ptr nonnull %"y::Array", i64 signext %"x::Array.size.0.copyload")
  br label %common.ret

L49:                                              ; preds = %L21
  %8 = fcmp oeq double %"\CE\B2::Complex.unbox15", 1.000000e+00
  %9 = fcmp oeq double %"\CE\B2::Complex.im_ptr16.unbox", 0.000000e+00
  %.not87.not = and i1 %8, %9
  br i1 %.not87.not, label %common.ret, label %L56

L56:                                              ; preds = %L49
  %10 = load ptr, ptr %"y::Array", align 8
  %bitcast_coercion7 = ptrtoint ptr %10 to i64
  %11 = and i64 %bitcast_coercion7, 7
  %.not90.not = icmp eq i64 %11, 0
  br i1 %.not90.not, label %L73, label %L70

L70:                                              ; preds = %L56
  %12 = call nonnull ptr @"j_scal_kernel!_6393"(ptr nocapture nonnull readonly %"\CE\B2::Complex", ptr nonnull %"y::Array", i64 signext %"x::Array.size.0.copyload")
  br label %common.ret

L73:                                              ; preds = %L56
  %13 = call nonnull ptr @"j_scal_kernel!_6394"(ptr nocapture nonnull readonly %"\CE\B2::Complex", ptr nonnull %"y::Array", i64 signext %"x::Array.size.0.copyload")
  br label %common.ret

L79:                                              ; preds = %L15
  %14 = load ptr, ptr %"x::Array", align 8
  %bitcast_coercion37 = ptrtoint ptr %14 to i64
  %15 = and i64 %bitcast_coercion37, 7
  %.not98 = icmp eq i64 %15, 0
  %16 = load ptr, ptr %"y::Array", align 8
  %bitcast_coercion45 = ptrtoint ptr %16 to i64
  %17 = and i64 %bitcast_coercion45, 7
  %.not99.not100 = icmp eq i64 %17, 0
  %narrow.not102 = select i1 %.not99.not100, i1 %.not98, i1 false
  br i1 %.not93, label %L135, label %L85

L85:                                              ; preds = %L79
  br i1 %narrow.not102, label %L130, label %L127

L127:                                             ; preds = %L85
  %18 = call nonnull ptr @"j_scale_copy_kernel!_6395"(ptr nocapture nonnull readonly %"\CE\B1::Complex", ptr nonnull %"x::Array", ptr nonnull %"y::Array", i64 signext %"x::Array.size.0.copyload")
  br label %common.ret

L130:                                             ; preds = %L85
  %19 = call nonnull ptr @"j_scale_copy_kernel!_6396"(ptr nocapture nonnull readonly %"\CE\B1::Complex", ptr nonnull %"x::Array", ptr nonnull %"y::Array", i64 signext %"x::Array.size.0.copyload")
  br label %common.ret

L135:                                             ; preds = %L79
  br i1 %narrow.not102, label %L180, label %L177

L177:                                             ; preds = %L135
  %20 = call nonnull ptr @"j_axpby_kernel!_6397"(ptr nocapture nonnull readonly %"\CE\B1::Complex", ptr nonnull %"x::Array", ptr nocapture nonnull readonly %"\CE\B2::Complex", ptr nonnull %"y::Array", i64 signext %"x::Array.size.0.copyload")
  br label %common.ret

L180:                                             ; preds = %L135
  %21 = call nonnull ptr @"j_axpby_kernel!_6398"(ptr nocapture nonnull readonly %"\CE\B1::Complex", ptr nonnull %"x::Array", ptr nocapture nonnull readonly %"\CE\B2::Complex", ptr nonnull %"y::Array", i64 signext %"x::Array.size.0.copyload")
  br label %common.ret
}
