	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	"_julia_gemv_kernel!_9246"      ; -- Begin function julia_gemv_kernel!_9246
	.p2align	2
"_julia_gemv_kernel!_9246":             ; @"julia_gemv_kernel!_9246"
; Function Signature: gemv_kernel!(InnerBLAS.Vectorized{16, 1}, InnerBLAS.UnitStride, InnerBLAS.NoTrans, Base.Complex{Float32}, Array{Base.Complex{Float32}, 2}, Array{Base.Complex{Float32}, 1}, Base.Complex{Float32}, Array{Base.Complex{Float32}, 1}, Int64, Int64, Nothing)
; %bb.0:                                ; %top
	;DEBUG_VALUE: gemv_kernel!:α <- [$x0+0]
	;DEBUG_VALUE: gemv_kernel!:α <- [$x0+0]
	;DEBUG_VALUE: gemv_kernel!:A <- [$x1+0]
	;DEBUG_VALUE: gemv_kernel!:A <- [$x1+0]
	;DEBUG_VALUE: gemv_kernel!:x <- [$x2+0]
	;DEBUG_VALUE: gemv_kernel!:x <- [$x2+0]
	;DEBUG_VALUE: gemv_kernel!:β <- [$x3+0]
	;DEBUG_VALUE: gemv_kernel!:β <- [$x3+0]
	;DEBUG_VALUE: gemv_kernel!:y <- [$x4+0]
	;DEBUG_VALUE: gemv_kernel!:y <- [$x4+0]
	;DEBUG_VALUE: gemv_kernel!:m <- $x5
	;DEBUG_VALUE: gemv_kernel!:m <- $x5
	;DEBUG_VALUE: gemv_kernel!:n <- $x6
	;DEBUG_VALUE: gemv_kernel!:n <- $x6
	stp	d13, d12, [sp, #-80]!           ; 16-byte Folded Spill
	stp	d11, d10, [sp, #16]             ; 16-byte Folded Spill
	stp	d9, d8, [sp, #32]               ; 16-byte Folded Spill
	stp	x20, x19, [sp, #48]             ; 16-byte Folded Spill
	stp	x29, x30, [sp, #64]             ; 16-byte Folded Spill
	mov	x8, #4611686018427387904        ; =0x4000000000000000
	cmp	x5, x8
	b.ge	LBB0_108
; %bb.1:                                ; %L6
	cmp	x6, x8
	b.ge	LBB0_109
; %bb.2:                                ; %L11
	ldr	x8, [x1]
	ldr	x9, [x1, #16]
	mul	x10, x5, x6
	lsl	x10, x10, #3
	cmp	x10, #256, lsl #12              ; =1048576
	b.ge	LBB0_9
LBB0_3:                                 ; %L1942
	ldr	x11, [x2]
	ldr	x10, [x4]
	cmp	x5, #16
	b.ge	LBB0_13
; %bb.4:
	mov	w12, #1                         ; =0x1
LBB0_5:                                 ; %L2070
	add	x13, x12, #7
	cmp	x13, x5
	b.gt	LBB0_27
; %bb.6:                                ; %L2074
	cmp	x6, #1
	b.lt	LBB0_22
; %bb.7:                                ; %L2092.preheader
	bic	x13, x6, x6, asr #63
	add	x14, x8, x12, lsl #3
	sub	x14, x14, #8
	lsl	x15, x9, #3
	add	x16, x11, #4
	movi	v0.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
LBB0_8:                                 ; %L2092
                                        ; =>This Inner Loop Header: Depth=1
	ldp	s4, s5, [x16, #-4]
	add	x17, x14, #32
	ld2	{ v6.4s, v7.4s }, [x14], x15
	ld2	{ v16.4s, v17.4s }, [x17]
	fmla	v3.4s, v16.4s, v4.s[0]
	fmla	v1.4s, v6.4s, v4.s[0]
	fmls	v1.4s, v7.4s, v5.s[0]
	fmls	v3.4s, v17.4s, v5.s[0]
	fmla	v2.4s, v16.4s, v5.s[0]
	fmla	v0.4s, v6.4s, v5.s[0]
	fmla	v0.4s, v7.4s, v4.s[0]
	fmla	v2.4s, v17.4s, v4.s[0]
	add	x16, x16, #8
	subs	x13, x13, #1
	b.ne	LBB0_8
	b	LBB0_23
LBB0_9:                                 ; %L23
	ldr	s0, [x3]
	fcmp	s0, #0.0
	b.ne	LBB0_3
; %bb.10:                               ; %L23
	ldr	s0, [x3, #4]
	fcmp	s0, #0.0
	b.ne	LBB0_3
; %bb.11:                               ; %L29
	ldr	x12, [x2]
	ldr	x10, [x4]
	cmp	x5, #16
	b.ge	LBB0_54
; %bb.12:
	mov	w11, #1                         ; =0x1
	b	LBB0_57
LBB0_13:                                ; %L1958.lr.ph
	bic	x13, x6, x6, asr #63
	ldp	s0, s1, [x3]
	fcmp	s0, #0.0
	cset	w12, ne
	fcmp	s1, #0.0
	csinc	w14, w12, wzr, eq
	sub	x15, x10, #8
	dup	v3.4s, v1.s[0]
	ldr	d2, [x0]
	dup	v4.4s, v2.s[1]
	fneg	v3.4s, v3.4s
	fneg	v4.4s, v4.4s
	lsl	x16, x9, #3
	add	x17, x11, #4
	mov	w2, #1                          ; =0x1
	mov	x1, x8
	b	LBB0_16
LBB0_14:                                ; %L2027
                                        ;   in Loop: Header=BB0_16 Depth=1
	add	x4, x15, x12
	mov	x7, x4
	ld2	{ v29.4s, v30.4s }, [x7], #32
	ld2	{ v8.4s, v9.4s }, [x7]
	add	x7, x4, #64
	ld2	{ v10.4s, v11.4s }, [x7]
	add	x4, x4, #96
	ld2	{ v12.4s, v13.4s }, [x4]
	fmul	v25.4s, v8.4s, v0.s[0]
	fmul	v23.4s, v10.4s, v0.s[0]
	fmul	v21.4s, v12.4s, v0.s[0]
	fmul	v27.4s, v29.4s, v0.s[0]
	fmla	v27.4s, v30.4s, v3.4s
	fmla	v21.4s, v13.4s, v3.4s
	fmla	v23.4s, v11.4s, v3.4s
	fmla	v25.4s, v9.4s, v3.4s
	fmul	v26.4s, v9.4s, v0.s[0]
	fmul	v24.4s, v11.4s, v0.s[0]
	fmul	v22.4s, v13.4s, v0.s[0]
	fmul	v28.4s, v30.4s, v0.s[0]
	fmla	v28.4s, v29.4s, v1.s[0]
	fmla	v22.4s, v12.4s, v1.s[0]
	fmla	v24.4s, v10.4s, v1.s[0]
	fmla	v26.4s, v8.4s, v1.s[0]
LBB0_15:                                ; %L2046
                                        ;   in Loop: Header=BB0_16 Depth=1
	fmla	v27.4s, v7.4s, v4.4s
	fmla	v25.4s, v16.4s, v4.4s
	fmla	v25.4s, v19.4s, v2.s[0]
	fmla	v27.4s, v20.4s, v2.s[0]
	fmla	v28.4s, v20.4s, v2.s[1]
	fmla	v28.4s, v7.4s, v2.s[0]
	add	x12, x15, x12
	mov	x4, x12
	st2	{ v27.4s, v28.4s }, [x4], #32
	fmla	v26.4s, v19.4s, v2.s[1]
	fmla	v26.4s, v16.4s, v2.s[0]
	st2	{ v25.4s, v26.4s }, [x4]
	add	x4, x12, #64
	add	x12, x12, #96
	fmla	v23.4s, v6.4s, v4.4s
	fmla	v21.4s, v5.4s, v4.4s
	fmla	v21.4s, v18.4s, v2.s[0]
	fmla	v23.4s, v17.4s, v2.s[0]
	fmla	v24.4s, v17.4s, v2.s[1]
	fmla	v24.4s, v6.4s, v2.s[0]
	st2	{ v23.4s, v24.4s }, [x4]
	fmla	v22.4s, v18.4s, v2.s[1]
	fmla	v22.4s, v5.4s, v2.s[0]
	st2	{ v21.4s, v22.4s }, [x12]
	add	x12, x2, #16
	add	x4, x2, #31
	add	x1, x1, #128
	mov	x2, x12
	cmp	x4, x5
	b.gt	LBB0_5
LBB0_16:                                ; %L1958
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_18 Depth 2
	movi	v7.2d, #0000000000000000
	cmp	x6, #1
	b.lt	LBB0_20
; %bb.17:                               ; %L1976.preheader
                                        ;   in Loop: Header=BB0_16 Depth=1
	mov	x12, x17
	movi	v16.2d, #0000000000000000
	mov	x19, x1
	mov	x4, x13
	movi	v6.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	mov	x7, x1
	movi	v18.2d, #0000000000000000
LBB0_18:                                ; %L1976
                                        ;   Parent Loop BB0_16 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	ldp	s21, s22, [x12, #-4]
	ld2	{ v23.4s, v24.4s }, [x7], x16
	add	x20, x19, #32
	ld2	{ v25.4s, v26.4s }, [x20]
	add	x20, x19, #64
	ld2	{ v27.4s, v28.4s }, [x20]
	add	x19, x19, #96
	ld2	{ v29.4s, v30.4s }, [x19]
	fmla	v19.4s, v25.4s, v21.s[0]
	fmla	v17.4s, v27.4s, v21.s[0]
	fmla	v18.4s, v29.4s, v21.s[0]
	fmla	v20.4s, v23.4s, v21.s[0]
	fmls	v20.4s, v24.4s, v22.s[0]
	fmls	v18.4s, v30.4s, v22.s[0]
	fmls	v17.4s, v28.4s, v22.s[0]
	fmls	v19.4s, v26.4s, v22.s[0]
	fmla	v16.4s, v25.4s, v22.s[0]
	fmla	v6.4s, v27.4s, v22.s[0]
	fmla	v5.4s, v29.4s, v22.s[0]
	fmla	v7.4s, v23.4s, v22.s[0]
	fmla	v7.4s, v24.4s, v21.s[0]
	fmla	v5.4s, v30.4s, v21.s[0]
	fmla	v6.4s, v28.4s, v21.s[0]
	fmla	v16.4s, v26.4s, v21.s[0]
	add	x12, x12, #8
	mov	x19, x7
	subs	x4, x4, #1
	b.ne	LBB0_18
; %bb.19:                               ; %L2014
                                        ;   in Loop: Header=BB0_16 Depth=1
	lsl	x12, x2, #3
	cbnz	w14, LBB0_14
	b	LBB0_21
LBB0_20:                                ;   in Loop: Header=BB0_16 Depth=1
	movi	v16.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	lsl	x12, x2, #3
	cbnz	w14, LBB0_14
LBB0_21:                                ;   in Loop: Header=BB0_16 Depth=1
	movi	v27.4s, #128, lsl #24
	movi	v25.4s, #128, lsl #24
	movi	v23.4s, #128, lsl #24
	movi	v21.4s, #128, lsl #24
	mov	v28.16b, v27.16b
	mov	v26.16b, v27.16b
	mov	v24.16b, v27.16b
	mov	v22.16b, v27.16b
	b	LBB0_15
LBB0_22:
	movi	v0.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
LBB0_23:                                ; %L2130
	ldp	s17, s16, [x3]
	lsl	x13, x12, #3
	fcmp	s17, #0.0
	b.ne	LBB0_25
; %bb.24:                               ; %L2130
	movi	v4.4s, #128, lsl #24
	fcmp	s16, #0.0
	movi	v6.4s, #128, lsl #24
	movi	v5.4s, #128, lsl #24
	movi	v7.4s, #128, lsl #24
	b.eq	LBB0_26
LBB0_25:                                ; %L2143
	add	x14, x10, x13
	sub	x15, x14, #8
	ld2	{ v18.4s, v19.4s }, [x15]
	add	x14, x14, #24
	ld2	{ v20.4s, v21.4s }, [x14]
	fmul	v4.4s, v18.4s, v17.s[0]
	fmul	v6.4s, v20.4s, v17.s[0]
	fmls	v6.4s, v21.4s, v16.s[0]
	fmls	v4.4s, v19.4s, v16.s[0]
	fmul	v5.4s, v19.4s, v17.s[0]
	fmul	v7.4s, v21.4s, v17.s[0]
	fmla	v7.4s, v20.4s, v16.s[0]
	fmla	v5.4s, v18.4s, v16.s[0]
LBB0_26:                                ; %L2162
	ldr	d16, [x0]
	fmls	v4.4s, v0.4s, v16.s[1]
	fmls	v6.4s, v2.4s, v16.s[1]
	fmla	v6.4s, v3.4s, v16.s[0]
	fmla	v7.4s, v3.4s, v16.s[1]
	fmla	v7.4s, v2.4s, v16.s[0]
	fmla	v4.4s, v1.4s, v16.s[0]
	fmla	v5.4s, v1.4s, v16.s[1]
	fmla	v5.4s, v0.4s, v16.s[0]
	add	x13, x10, x13
	sub	x14, x13, #8
	st2	{ v4.4s, v5.4s }, [x14]
	add	x13, x13, #24
	st2	{ v6.4s, v7.4s }, [x13]
	add	x12, x12, #8
LBB0_27:                                ; %L2185
	add	x13, x12, #3
	cmp	x13, x5
	b.gt	LBB0_36
; %bb.28:                               ; %L2190
	cmp	x6, #1
	b.lt	LBB0_31
; %bb.29:                               ; %L2208.preheader
	bic	x13, x6, x6, asr #63
	add	x14, x8, x12, lsl #3
	sub	x14, x14, #8
	lsl	x15, x9, #3
	add	x16, x11, #4
	movi	v0.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
LBB0_30:                                ; %L2208
                                        ; =>This Inner Loop Header: Depth=1
	ldp	s2, s3, [x16, #-4]
	ld2	{ v4.4s, v5.4s }, [x14], x15
	fmla	v1.4s, v4.4s, v2.s[0]
	fmls	v1.4s, v5.4s, v3.s[0]
	fmla	v0.4s, v4.4s, v3.s[0]
	fmla	v0.4s, v5.4s, v2.s[0]
	add	x16, x16, #8
	subs	x13, x13, #1
	b.ne	LBB0_30
	b	LBB0_32
LBB0_31:
	movi	v0.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
LBB0_32:                                ; %L2246
	ldp	s5, s4, [x3]
	lsl	x13, x12, #3
	fcmp	s5, #0.0
	b.ne	LBB0_34
; %bb.33:                               ; %L2246
	movi	v2.4s, #128, lsl #24
	fcmp	s4, #0.0
	movi	v3.4s, #128, lsl #24
	b.eq	LBB0_35
LBB0_34:                                ; %L2259
	add	x14, x10, x13
	sub	x14, x14, #8
	ld2	{ v6.4s, v7.4s }, [x14]
	fmul	v2.4s, v6.4s, v5.s[0]
	fmls	v2.4s, v7.4s, v4.s[0]
	fmul	v3.4s, v7.4s, v5.s[0]
	fmla	v3.4s, v6.4s, v4.s[0]
LBB0_35:                                ; %L2278
	ldr	d4, [x0]
	fmls	v2.4s, v0.4s, v4.s[1]
	fmla	v2.4s, v1.4s, v4.s[0]
	fmla	v3.4s, v1.4s, v4.s[1]
	fmla	v3.4s, v0.4s, v4.s[0]
	add	x13, x10, x13
	sub	x13, x13, #8
	st2	{ v2.4s, v3.4s }, [x13]
	add	x12, x12, #4
LBB0_36:                                ; %L2301
	add	x13, x12, #1
	cmp	x13, x5
	b.gt	LBB0_45
; %bb.37:                               ; %L2306
	cmp	x6, #1
	b.lt	LBB0_40
; %bb.38:                               ; %L2324.preheader
	bic	x13, x6, x6, asr #63
	add	x14, x8, x12, lsl #3
	sub	x14, x14, #8
	lsl	x15, x9, #3
	add	x16, x11, #4
	movi	d0, #0000000000000000
	movi	d1, #0000000000000000
LBB0_39:                                ; %L2324
                                        ; =>This Inner Loop Header: Depth=1
	ldp	s2, s3, [x16, #-4]
	ld2	{ v4.2s, v5.2s }, [x14], x15
	fmla	v1.2s, v4.2s, v2.s[0]
	fmls	v1.2s, v5.2s, v3.s[0]
	fmla	v0.2s, v4.2s, v3.s[0]
	fmla	v0.2s, v5.2s, v2.s[0]
	add	x16, x16, #8
	subs	x13, x13, #1
	b.ne	LBB0_39
	b	LBB0_41
LBB0_40:
	movi	d0, #0000000000000000
	movi	d1, #0000000000000000
LBB0_41:                                ; %L2362
	ldp	s5, s4, [x3]
	lsl	x13, x12, #3
	fcmp	s5, #0.0
	b.ne	LBB0_43
; %bb.42:                               ; %L2362
	movi	v2.2s, #128, lsl #24
	fcmp	s4, #0.0
	movi	v3.2s, #128, lsl #24
	b.eq	LBB0_44
LBB0_43:                                ; %L2375
	add	x14, x10, x13
	sub	x14, x14, #8
	ld2	{ v6.2s, v7.2s }, [x14]
	fmul	v2.2s, v6.2s, v5.s[0]
	fmls	v2.2s, v7.2s, v4.s[0]
	fmul	v3.2s, v7.2s, v5.s[0]
	fmla	v3.2s, v6.2s, v4.s[0]
LBB0_44:                                ; %L2394
	ldr	d4, [x0]
	fmls	v2.2s, v0.2s, v4.s[1]
	fmla	v2.2s, v1.2s, v4.s[0]
	fmla	v3.2s, v1.2s, v4.s[1]
	fmla	v3.2s, v0.2s, v4.s[0]
	add	x13, x10, x13
	sub	x13, x13, #8
	st2	{ v2.2s, v3.2s }, [x13]
	add	x12, x12, #2
LBB0_45:                                ; %L2417
	cmp	x12, x5
	b.gt	LBB0_105
; %bb.46:                               ; %L2422
	cmp	x6, #1
	b.lt	LBB0_49
; %bb.47:                               ; %L2440.preheader
	bic	x13, x6, x6, asr #63
	add	x8, x8, x12, lsl #3
	sub	x8, x8, #8
	lsl	x9, x9, #3
	add	x11, x11, #4
	movi	d0, #0000000000000000
	movi	d1, #0000000000000000
LBB0_48:                                ; %L2440
                                        ; =>This Inner Loop Header: Depth=1
	ldp	s2, s3, [x11, #-4]
	ldr	d4, [x8]
	fmla	v1.2s, v2.2s, v4.2s
	fmls	v1.2s, v3.2s, v4.s[1]
	fmla	v0.2s, v3.2s, v4.2s
	fmla	v0.2s, v2.2s, v4.s[1]
	add	x8, x8, x9
	add	x11, x11, #8
	subs	x13, x13, #1
	b.ne	LBB0_48
	b	LBB0_50
LBB0_49:
	movi	d0, #0000000000000000
	movi	d1, #0000000000000000
LBB0_50:                                ; %L2478
	ldp	s4, s3, [x3]
	lsl	x8, x12, #3
	fcmp	s4, #0.0
	b.ne	LBB0_52
; %bb.51:                               ; %L2478
	movi	v2.2s, #128, lsl #24
	fcmp	s3, #0.0
	movi	v5.2s, #128, lsl #24
	b.eq	LBB0_53
LBB0_52:                                ; %L2491
	add	x9, x10, x8
	ldur	d6, [x9, #-8]
	fmul	v2.2s, v6.2s, v4.2s
	fmls	v2.2s, v3.2s, v6.s[1]
	fmul	v5.2s, v4.2s, v6.s[1]
	fmla	v5.2s, v6.2s, v3.2s
LBB0_53:                                ; %L2510
	ldr	d3, [x0]
	fmls	v2.2s, v0.2s, v3.s[1]
	fmla	v2.2s, v1.2s, v3.2s
	fmla	v5.2s, v1.2s, v3.s[1]
	fmla	v5.2s, v0.2s, v3.2s
	zip1	v0.2s, v2.2s, v5.2s
	add	x8, x10, x8
	stur	d0, [x8, #-8]
	b	LBB0_105
LBB0_54:                                ; %L43.lr.ph
	mov	w11, #16                        ; =0x10
	movi	v0.2d, #0000000000000000
	mov	x13, x10
LBB0_55:                                ; %L43
                                        ; =>This Inner Loop Header: Depth=1
	stp	q0, q0, [x13, #96]
	stp	q0, q0, [x13, #64]
	stp	q0, q0, [x13, #32]
	add	x11, x11, #16
	stp	q0, q0, [x13], #128
	cmp	x11, x5
	b.le	LBB0_55
; %bb.56:                               ; %L57.preheader.loopexit
	sub	x11, x11, #15
LBB0_57:                                ; %L57.preheader
	add	x13, x11, #15
	cmp	x13, x5
	b.le	LBB0_59
; %bb.58:
	mov	x13, x11
	b	LBB0_61
LBB0_59:                                ; %L62.lr.ph
	add	x13, x10, x11, lsl #3
	sub	x14, x13, #8
	movi	v0.2d, #0000000000000000
LBB0_60:                                ; %L62
                                        ; =>This Inner Loop Header: Depth=1
	stp	q0, q0, [x14, #96]
	stp	q0, q0, [x14, #64]
	stp	q0, q0, [x14, #32]
	add	x13, x11, #16
	add	x15, x11, #31
	stp	q0, q0, [x14], #128
	mov	x11, x13
	cmp	x15, x5
	b.le	LBB0_60
LBB0_61:                                ; %L75
	add	x11, x5, #1
	sub	x14, x11, x13
	cmp	x14, #8
	b.ge	LBB0_77
; %bb.62:                               ; %L91
	cmp	x14, #4
	b.ge	LBB0_78
LBB0_63:                                ; %L108
	cmp	x14, #2
	b.lt	LBB0_65
LBB0_64:                                ; %L113
	add	x14, x10, x13, lsl #3
	stp	xzr, xzr, [x14, #-8]
	add	x13, x13, #2
LBB0_65:                                ; %L125
	mov	x14, #9223372036854775806       ; =0x7ffffffffffffffe
	sub	x15, x5, x13
	cmp	x15, x14
	b.hi	LBB0_67
; %bb.66:                               ; %L130
	add	x13, x10, x13, lsl #3
	stur	xzr, [x13, #-8]
LBB0_67:                                ; %L137
	lsl	x13, x9, #3
	cmp	x6, #1
	b.lt	LBB0_79
; %bb.68:                               ; %L143.lr.ph
	sub	x15, x10, #8
	mov	w14, #1                         ; =0x1
	mov	x16, x8
	b	LBB0_70
LBB0_69:                                ; %L698
                                        ;   in Loop: Header=BB0_70 Depth=1
	add	x14, x14, #1
	add	x16, x16, x13
	cmp	x14, x6
	b.gt	LBB0_80
LBB0_70:                                ; %L143
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_73 Depth 2
                                        ;     Child Loop BB0_76 Depth 2
	add	x17, x12, x14, lsl #3
	cmp	x5, #16
	b.ge	LBB0_72
; %bb.71:                               ;   in Loop: Header=BB0_70 Depth=1
	mov	w1, #1                          ; =0x1
	cmp	x1, x5
	b.gt	LBB0_69
	b	LBB0_75
LBB0_72:                                ; %L158.lr.ph
                                        ;   in Loop: Header=BB0_70 Depth=1
	ldp	s0, s1, [x17, #-8]
	mov	x1, x10
	mov	x3, x16
	mov	w2, #16                         ; =0x10
LBB0_73:                                ; %L158
                                        ;   Parent Loop BB0_70 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	mov	x4, x1
	ld2	{ v4.4s, v5.4s }, [x4], #32
	ld2	{ v2.4s, v3.4s }, [x4]
	add	x7, x1, #64
	ld2	{ v6.4s, v7.4s }, [x7]
	add	x19, x1, #96
	ld2	{ v16.4s, v17.4s }, [x19]
	mov	x20, x3
	ld2	{ v18.4s, v19.4s }, [x20], #32
	ld2	{ v20.4s, v21.4s }, [x20]
	add	x20, x3, #64
	ld2	{ v22.4s, v23.4s }, [x20]
	add	x20, x3, #96
	ld2	{ v24.4s, v25.4s }, [x20]
	fmla	v4.4s, v18.4s, v0.s[0]
	fmla	v2.4s, v20.4s, v0.s[0]
	fmla	v6.4s, v22.4s, v0.s[0]
	fmla	v16.4s, v24.4s, v0.s[0]
	fmls	v16.4s, v25.4s, v1.s[0]
	fmls	v6.4s, v23.4s, v1.s[0]
	fmls	v2.4s, v21.4s, v1.s[0]
	fmls	v4.4s, v19.4s, v1.s[0]
	fmla	v5.4s, v18.4s, v1.s[0]
	fmla	v5.4s, v19.4s, v0.s[0]
	st2	{ v4.4s, v5.4s }, [x1]
	fmla	v3.4s, v20.4s, v1.s[0]
	fmla	v3.4s, v21.4s, v0.s[0]
	st2	{ v2.4s, v3.4s }, [x4]
	fmla	v7.4s, v22.4s, v1.s[0]
	fmla	v7.4s, v23.4s, v0.s[0]
	st2	{ v6.4s, v7.4s }, [x7]
	fmla	v17.4s, v24.4s, v1.s[0]
	fmla	v17.4s, v25.4s, v0.s[0]
	st2	{ v16.4s, v17.4s }, [x19]
	add	x2, x2, #16
	add	x3, x3, #128
	add	x1, x1, #128
	cmp	x2, x5
	b.le	LBB0_73
; %bb.74:                               ; %L199.preheader.loopexit
                                        ;   in Loop: Header=BB0_70 Depth=1
	sub	x1, x2, #15
	cmp	x1, x5
	b.gt	LBB0_69
LBB0_75:                                ; %L692.lr.ph
                                        ;   in Loop: Header=BB0_70 Depth=1
	lsl	x2, x1, #3
LBB0_76:                                ; %L692
                                        ;   Parent Loop BB0_70 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	add	x3, x15, x2
	add	x4, x16, x2
	ldp	s0, s1, [x4, #-8]
	ldp	s2, s3, [x17, #-8]
	ldp	s5, s4, [x3]
	fmadd	s5, s0, s2, s5
	fmsub	s5, s1, s3, s5
	fmadd	s0, s0, s3, s4
	fmadd	s0, s1, s2, s0
	stp	s5, s0, [x3]
	add	x1, x1, #1
	add	x2, x2, #8
	cmp	x1, x5
	b.le	LBB0_76
	b	LBB0_69
LBB0_77:                                ; %L79
	add	x14, x10, x13, lsl #3
	movi	v0.2d, #0000000000000000
	stur	q0, [x14, #40]
	stur	q0, [x14, #24]
	stur	q0, [x14, #8]
	stur	q0, [x14, #-8]
	sub	x14, x5, x13
	add	x13, x13, #8
	sub	x14, x14, #7
	cmp	x14, #4
	b.lt	LBB0_63
LBB0_78:                                ; %L96
	add	x14, x10, x13, lsl #3
	movi	v0.2d, #0000000000000000
	stur	q0, [x14, #8]
	stur	q0, [x14, #-8]
	sub	x14, x5, x13
	add	x13, x13, #4
	sub	x14, x14, #3
	cmp	x14, #2
	b.lt	LBB0_65
	b	LBB0_64
LBB0_79:
	mov	w14, #1                         ; =0x1
LBB0_80:                                ; %L700.preheader
	cmp	x14, x6
	b.le	LBB0_83
LBB0_81:                                ; %L1261.preheader
	cmp	x5, #16
	b.ge	LBB0_92
; %bb.82:
	mov	w9, #1                          ; =0x1
	b	LBB0_95
LBB0_83:                                ; %L703.lr.ph
	sub	x15, x14, #1
	mul	x9, x9, x15
	add	x8, x8, x9, lsl #3
	sub	x9, x10, #8
	b	LBB0_85
LBB0_84:                                ; %L1258
                                        ;   in Loop: Header=BB0_85 Depth=1
	add	x14, x14, #1
	add	x8, x8, x13
	cmp	x14, x6
	b.gt	LBB0_81
LBB0_85:                                ; %L703
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_88 Depth 2
                                        ;     Child Loop BB0_91 Depth 2
	add	x15, x12, x14, lsl #3
	cmp	x5, #16
	b.ge	LBB0_87
; %bb.86:                               ;   in Loop: Header=BB0_85 Depth=1
	mov	w16, #1                         ; =0x1
	cmp	x16, x5
	b.gt	LBB0_84
	b	LBB0_90
LBB0_87:                                ; %L718.lr.ph
                                        ;   in Loop: Header=BB0_85 Depth=1
	ldp	s0, s1, [x15, #-8]
	mov	x16, x10
	mov	x1, x8
	mov	w17, #16                        ; =0x10
LBB0_88:                                ; %L718
                                        ;   Parent Loop BB0_85 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	mov	x2, x16
	ld2	{ v4.4s, v5.4s }, [x2], #32
	ld2	{ v2.4s, v3.4s }, [x2]
	add	x3, x16, #64
	ld2	{ v6.4s, v7.4s }, [x3]
	add	x4, x16, #96
	ld2	{ v16.4s, v17.4s }, [x4]
	mov	x7, x1
	ld2	{ v18.4s, v19.4s }, [x7], #32
	ld2	{ v20.4s, v21.4s }, [x7]
	add	x7, x1, #64
	ld2	{ v22.4s, v23.4s }, [x7]
	add	x7, x1, #96
	ld2	{ v24.4s, v25.4s }, [x7]
	fmla	v4.4s, v18.4s, v0.s[0]
	fmla	v2.4s, v20.4s, v0.s[0]
	fmla	v6.4s, v22.4s, v0.s[0]
	fmla	v16.4s, v24.4s, v0.s[0]
	fmls	v16.4s, v25.4s, v1.s[0]
	fmls	v6.4s, v23.4s, v1.s[0]
	fmls	v2.4s, v21.4s, v1.s[0]
	fmls	v4.4s, v19.4s, v1.s[0]
	fmla	v5.4s, v18.4s, v1.s[0]
	fmla	v5.4s, v19.4s, v0.s[0]
	st2	{ v4.4s, v5.4s }, [x16]
	fmla	v3.4s, v20.4s, v1.s[0]
	fmla	v3.4s, v21.4s, v0.s[0]
	st2	{ v2.4s, v3.4s }, [x2]
	fmla	v7.4s, v22.4s, v1.s[0]
	fmla	v7.4s, v23.4s, v0.s[0]
	st2	{ v6.4s, v7.4s }, [x3]
	fmla	v17.4s, v24.4s, v1.s[0]
	fmla	v17.4s, v25.4s, v0.s[0]
	st2	{ v16.4s, v17.4s }, [x4]
	add	x17, x17, #16
	add	x1, x1, #128
	add	x16, x16, #128
	cmp	x17, x5
	b.le	LBB0_88
; %bb.89:                               ; %L759.preheader.loopexit
                                        ;   in Loop: Header=BB0_85 Depth=1
	sub	x16, x17, #15
	cmp	x16, x5
	b.gt	LBB0_84
LBB0_90:                                ; %L1252.lr.ph
                                        ;   in Loop: Header=BB0_85 Depth=1
	lsl	x17, x16, #3
LBB0_91:                                ; %L1252
                                        ;   Parent Loop BB0_85 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	add	x1, x9, x17
	add	x2, x8, x17
	ldp	s0, s1, [x2, #-8]
	ldp	s2, s3, [x15, #-8]
	ldp	s5, s4, [x1]
	fmadd	s5, s0, s2, s5
	fmsub	s5, s1, s3, s5
	fmadd	s0, s0, s3, s4
	fmadd	s0, s1, s2, s0
	stp	s5, s0, [x1]
	add	x16, x16, #1
	add	x17, x17, #8
	cmp	x16, x5
	b.le	LBB0_91
	b	LBB0_84
LBB0_92:                                ; %L1266.lr.ph
	ldr	d0, [x0]
	dup	v1.4s, v0.s[1]
	fneg	v1.4s, v1.4s
	mov	w8, #16                         ; =0x10
	mov	x9, x10
LBB0_93:                                ; %L1266
                                        ; =>This Inner Loop Header: Depth=1
	mov	x12, x9
	ld2	{ v2.4s, v3.4s }, [x12], #32
	ld2	{ v4.4s, v5.4s }, [x12]
	add	x13, x9, #64
	ld2	{ v6.4s, v7.4s }, [x13]
	add	x14, x9, #96
	ld2	{ v16.4s, v17.4s }, [x14]
	fmul	v18.4s, v3.4s, v1.4s
	fmul	v20.4s, v5.4s, v1.4s
	fmul	v22.4s, v7.4s, v1.4s
	fmul	v24.4s, v17.4s, v1.4s
	fmla	v24.4s, v16.4s, v0.s[0]
	fmla	v22.4s, v6.4s, v0.s[0]
	fmla	v20.4s, v4.4s, v0.s[0]
	fmla	v18.4s, v2.4s, v0.s[0]
	fmul	v19.4s, v2.4s, v0.s[1]
	fmla	v19.4s, v3.4s, v0.s[0]
	st2	{ v18.4s, v19.4s }, [x9]
	fmul	v21.4s, v4.4s, v0.s[1]
	fmla	v21.4s, v5.4s, v0.s[0]
	st2	{ v20.4s, v21.4s }, [x12]
	fmul	v23.4s, v6.4s, v0.s[1]
	fmla	v23.4s, v7.4s, v0.s[0]
	st2	{ v22.4s, v23.4s }, [x13]
	fmul	v25.4s, v16.4s, v0.s[1]
	fmla	v25.4s, v17.4s, v0.s[0]
	st2	{ v24.4s, v25.4s }, [x14]
	add	x8, x8, #16
	add	x9, x9, #128
	cmp	x8, x5
	b.le	LBB0_93
; %bb.94:                               ; %L1298.preheader.loopexit
	sub	x9, x8, #15
LBB0_95:                                ; %L1298.preheader
	add	x8, x9, #15
	cmp	x8, x5
	b.le	LBB0_97
; %bb.96:
	mov	x8, x9
	b	LBB0_99
LBB0_97:                                ; %L1303.lr.ph
	ldr	d0, [x0]
	dup	v1.4s, v0.s[1]
	fneg	v1.4s, v1.4s
	add	x8, x10, x9, lsl #3
	sub	x12, x8, #8
LBB0_98:                                ; %L1303
                                        ; =>This Inner Loop Header: Depth=1
	mov	x8, x12
	ld2	{ v2.4s, v3.4s }, [x8], #32
	ld2	{ v4.4s, v5.4s }, [x8]
	add	x13, x12, #64
	ld2	{ v6.4s, v7.4s }, [x13]
	add	x14, x12, #96
	ld2	{ v16.4s, v17.4s }, [x14]
	fmul	v18.4s, v3.4s, v1.4s
	fmul	v20.4s, v5.4s, v1.4s
	fmul	v22.4s, v7.4s, v1.4s
	fmul	v24.4s, v17.4s, v1.4s
	fmla	v24.4s, v16.4s, v0.s[0]
	fmla	v22.4s, v6.4s, v0.s[0]
	fmla	v20.4s, v4.4s, v0.s[0]
	fmla	v18.4s, v2.4s, v0.s[0]
	fmul	v19.4s, v2.4s, v0.s[1]
	fmla	v19.4s, v3.4s, v0.s[0]
	st2	{ v18.4s, v19.4s }, [x12]
	fmul	v21.4s, v4.4s, v0.s[1]
	fmla	v21.4s, v5.4s, v0.s[0]
	st2	{ v20.4s, v21.4s }, [x8]
	fmul	v23.4s, v6.4s, v0.s[1]
	fmla	v23.4s, v7.4s, v0.s[0]
	st2	{ v22.4s, v23.4s }, [x13]
	fmul	v25.4s, v16.4s, v0.s[1]
	fmla	v25.4s, v17.4s, v0.s[0]
	st2	{ v24.4s, v25.4s }, [x14]
	add	x8, x9, #16
	add	x13, x9, #31
	add	x12, x12, #128
	mov	x9, x8
	cmp	x13, x5
	b.le	LBB0_98
LBB0_99:                                ; %L1334
	sub	x9, x11, x8
	cmp	x9, #8
	b.ge	LBB0_106
; %bb.100:                              ; %L1368
	cmp	x9, #4
	b.ge	LBB0_107
LBB0_101:                               ; %L1403
	cmp	x9, #2
	b.lt	LBB0_103
LBB0_102:                               ; %L1408
	add	x9, x10, x8, lsl #3
	sub	x9, x9, #8
	ld2	{ v0.2s, v1.2s }, [x9]
	ldr	d2, [x0]
	dup	v3.2s, v2.s[1]
	fneg	v3.2s, v3.2s
	fmul	v3.2s, v1.2s, v3.2s
	fmla	v3.2s, v0.2s, v2.s[0]
	fmul	v4.2s, v0.2s, v2.s[1]
	fmla	v4.2s, v1.2s, v2.s[0]
	st2	{ v3.2s, v4.2s }, [x9]
	add	x8, x8, #2
LBB0_103:                               ; %L1438
	mov	x9, #9223372036854775806        ; =0x7ffffffffffffffe
	sub	x11, x5, x8
	cmp	x11, x9
	b.hi	LBB0_105
; %bb.104:                              ; %L1927
	add	x8, x10, x8, lsl #3
	ldr	s0, [x0, #4]
	fneg	s1, s0
	ldr	d2, [x0]
	ldur	d3, [x8, #-8]
	mov	v0.s[1], v1.s[0]
	fmul	v0.2s, v3.2s, v0.2s
	rev64	v0.2s, v0.2s
	fmla	v0.2s, v3.2s, v2.s[0]
	stur	d0, [x8, #-8]
LBB0_105:                               ; %L2540
	ldp	x29, x30, [sp, #64]             ; 16-byte Folded Reload
	ldp	x20, x19, [sp, #48]             ; 16-byte Folded Reload
	ldp	d9, d8, [sp, #32]               ; 16-byte Folded Reload
	ldp	d11, d10, [sp, #16]             ; 16-byte Folded Reload
	ldp	d13, d12, [sp], #80             ; 16-byte Folded Reload
	ret
LBB0_106:                               ; %L1338
	add	x9, x10, x8, lsl #3
	sub	x11, x9, #8
	ld2	{ v0.4s, v1.4s }, [x11]
	add	x9, x9, #24
	ld2	{ v2.4s, v3.4s }, [x9]
	ldr	d4, [x0]
	dup	v5.4s, v4.s[1]
	fneg	v5.4s, v5.4s
	fmul	v6.4s, v1.4s, v5.4s
	fmul	v16.4s, v3.4s, v5.4s
	fmla	v16.4s, v2.4s, v4.s[0]
	fmla	v6.4s, v0.4s, v4.s[0]
	fmul	v7.4s, v0.4s, v4.s[1]
	fmla	v7.4s, v1.4s, v4.s[0]
	st2	{ v6.4s, v7.4s }, [x11]
	fmul	v17.4s, v2.4s, v4.s[1]
	fmla	v17.4s, v3.4s, v4.s[0]
	st2	{ v16.4s, v17.4s }, [x9]
	sub	x9, x5, x8
	add	x8, x8, #8
	sub	x9, x9, #7
	cmp	x9, #4
	b.lt	LBB0_101
LBB0_107:                               ; %L1373
	add	x9, x10, x8, lsl #3
	sub	x9, x9, #8
	ld2	{ v0.4s, v1.4s }, [x9]
	ldr	d2, [x0]
	dup	v3.4s, v2.s[1]
	fneg	v3.4s, v3.4s
	fmul	v3.4s, v1.4s, v3.4s
	fmla	v3.4s, v0.4s, v2.s[0]
	fmul	v4.4s, v0.4s, v2.s[1]
	fmla	v4.4s, v1.4s, v2.s[0]
	st2	{ v3.4s, v4.4s }, [x9]
	sub	x9, x5, x8
	add	x8, x8, #4
	sub	x9, x9, #3
	cmp	x9, #2
	b.lt	LBB0_103
	b	LBB0_102
LBB0_108:                               ; %L4
Lloh0:
	adrp	x0, "l_jl_sym#gemv!#9446.jit"@PAGE
Lloh1:
	add	x0, x0, "l_jl_sym#gemv!#9446.jit"@PAGEOFF
	mov	x1, x5
	bl	_j_throw_vectorized_length_9445
LBB0_109:                               ; %L9
Lloh2:
	adrp	x0, "l_jl_sym#gemv!#9446.jit"@PAGE
Lloh3:
	add	x0, x0, "l_jl_sym#gemv!#9446.jit"@PAGEOFF
	mov	x1, x6
	bl	_j_throw_vectorized_length_9445
	.loh AdrpAdd	Lloh0, Lloh1
	.loh AdrpAdd	Lloh2, Lloh3
                                        ; -- End function
.set "l_jl_sym#gemv!#9446.jit", 4379089112
.subsections_via_symbols
