	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	"_julia_gemv_kernel!_10657"     ; -- Begin function julia_gemv_kernel!_10657
	.p2align	2
"_julia_gemv_kernel!_10657":            ; @"julia_gemv_kernel!_10657"
; Function Signature: gemv_kernel!(InnerBLAS.Vectorized{16, 2}, InnerBLAS.UnitStride, InnerBLAS.NoTrans, Base.Complex{Float32}, Array{Base.Complex{Float32}, 2}, Array{Base.Complex{Float32}, 1}, Base.Complex{Float32}, Array{Base.Complex{Float32}, 1}, Int64, Int64, Nothing)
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
	sub	sp, sp, #384
	stp	d13, d12, [sp, #256]            ; 16-byte Folded Spill
	stp	d11, d10, [sp, #272]            ; 16-byte Folded Spill
	stp	d9, d8, [sp, #288]              ; 16-byte Folded Spill
	stp	x28, x27, [sp, #304]            ; 16-byte Folded Spill
	stp	x24, x23, [sp, #320]            ; 16-byte Folded Spill
	stp	x22, x21, [sp, #336]            ; 16-byte Folded Spill
	stp	x20, x19, [sp, #352]            ; 16-byte Folded Spill
	stp	x29, x30, [sp, #368]            ; 16-byte Folded Spill
	mov	x8, #4611686018427387904        ; =0x4000000000000000
	cmp	x5, x8
	b.ge	LBB0_121
; %bb.1:                                ; %L6
	cmp	x6, x8
	b.ge	LBB0_122
; %bb.2:                                ; %L11
	ldr	x9, [x1]
	ldr	x8, [x1, #16]
	mul	x10, x5, x6
	lsl	x10, x10, #3
	cmp	x10, #256, lsl #12              ; =1048576
	b.ge	LBB0_11
LBB0_3:                                 ; %L2026
	ldr	x12, [x2]
	ldr	x10, [x4]
	bic	x11, x6, x6, asr #63
	cmp	x5, #32
	b.ge	LBB0_15
; %bb.4:
	mov	w4, #1                          ; =0x1
LBB0_5:                                 ; %L2210.preheader
	add	x13, x4, #15
	cmp	x13, x5
	b.le	LBB0_26
; %bb.6:
	mov	x13, x4
LBB0_7:                                 ; %L2328
	add	x14, x13, #7
	cmp	x14, x5
	b.gt	LBB0_40
; %bb.8:                                ; %L2332
	cmp	x6, #1
	b.lt	LBB0_35
; %bb.9:                                ; %L2350.preheader
	add	x14, x9, x13, lsl #3
	sub	x14, x14, #8
	lsl	x15, x8, #3
	add	x16, x12, #4
	movi	v0.2d, #0000000000000000
	mov	x17, x11
	movi	v2.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
LBB0_10:                                ; %L2350
                                        ; =>This Inner Loop Header: Depth=1
	ldp	s4, s5, [x16, #-4]
	add	x1, x14, #32
	ld2	{ v6.4s, v7.4s }, [x14], x15
	ld2	{ v16.4s, v17.4s }, [x1]
	fmla	v3.4s, v16.4s, v4.s[0]
	fmla	v1.4s, v6.4s, v4.s[0]
	fmls	v1.4s, v7.4s, v5.s[0]
	fmls	v3.4s, v17.4s, v5.s[0]
	fmla	v2.4s, v16.4s, v5.s[0]
	fmla	v0.4s, v6.4s, v5.s[0]
	fmla	v0.4s, v7.4s, v4.s[0]
	fmla	v2.4s, v17.4s, v4.s[0]
	add	x16, x16, #8
	subs	x17, x17, #1
	b.ne	LBB0_10
	b	LBB0_36
LBB0_11:                                ; %L23
	ldr	s0, [x3]
	fcmp	s0, #0.0
	b.ne	LBB0_3
; %bb.12:                               ; %L23
	ldr	s0, [x3, #4]
	fcmp	s0, #0.0
	b.ne	LBB0_3
; %bb.13:                               ; %L29
	ldr	x12, [x2]
	ldr	x10, [x4]
	cmp	x5, #32
	b.ge	LBB0_67
; %bb.14:
	mov	w11, #1                         ; =0x1
	b	LBB0_70
LBB0_15:                                ; %L2042.lr.ph
	add	x13, x9, #128
	lsl	x14, x8, #3
	add	x15, x12, #4
	mov	w2, #1                          ; =0x1
	add	x16, sp, #128
	mov	x17, sp
	mov	x1, x10
	b	LBB0_17
LBB0_16:                                ; %L2207
                                        ;   in Loop: Header=BB0_17 Depth=1
	add	x4, x2, #32
	add	x7, x2, #63
	add	x13, x13, #256
	add	x1, x1, #256
	mov	x2, x4
	cmp	x7, x5
	b.gt	LBB0_5
LBB0_17:                                ; %L2042
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_19 Depth 2
                                        ;     Child Loop BB0_24 Depth 2
	cmp	x6, #1
	b.lt	LBB0_20
; %bb.18:                               ; %L2068.preheader
                                        ;   in Loop: Header=BB0_17 Depth=1
	movi	v5.2d, #0000000000000000
	mov	x4, x15
	movi	v20.2d, #0000000000000000
	mov	x20, x13
	movi	v22.2d, #0000000000000000
	mov	x7, x11
	movi	v23.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v0.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	mov	x19, x13
	movi	v18.2d, #0000000000000000
LBB0_19:                                ; %L2068
                                        ;   Parent Loop BB0_17 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	sub	x21, x20, #128
	ld2	{ v26.4s, v27.4s }, [x21]
	sub	x21, x20, #96
	ld2	{ v28.4s, v29.4s }, [x21]
	sub	x21, x20, #64
	ld2	{ v30.4s, v31.4s }, [x21]
	sub	x21, x20, #32
	ld2	{ v8.4s, v9.4s }, [x21]
	ldp	s24, s25, [x4, #-4]
	fmla	v0.4s, v26.4s, v24.s[0]
	fmla	v1.4s, v28.4s, v24.s[0]
	fmla	v2.4s, v30.4s, v24.s[0]
	fmla	v3.4s, v8.4s, v24.s[0]
	fmls	v3.4s, v9.4s, v25.s[0]
	fmls	v2.4s, v31.4s, v25.s[0]
	fmls	v1.4s, v29.4s, v25.s[0]
	fmls	v0.4s, v27.4s, v25.s[0]
	fmla	v5.4s, v26.4s, v25.s[0]
	fmla	v20.4s, v28.4s, v25.s[0]
	fmla	v22.4s, v30.4s, v25.s[0]
	fmla	v23.4s, v8.4s, v25.s[0]
	fmla	v23.4s, v9.4s, v24.s[0]
	fmla	v22.4s, v31.4s, v24.s[0]
	ld2	{ v30.4s, v31.4s }, [x19], x14
	fmla	v20.4s, v29.4s, v24.s[0]
	add	x21, x20, #32
	ld2	{ v28.4s, v29.4s }, [x21]
	fmla	v5.4s, v27.4s, v24.s[0]
	add	x21, x20, #64
	ld2	{ v26.4s, v27.4s }, [x21]
	add	x20, x20, #96
	ld2	{ v8.4s, v9.4s }, [x20]
	fmla	v6.4s, v28.4s, v24.s[0]
	fmla	v7.4s, v26.4s, v24.s[0]
	fmla	v18.4s, v8.4s, v24.s[0]
	fmla	v4.4s, v30.4s, v24.s[0]
	fmls	v4.4s, v31.4s, v25.s[0]
	fmls	v18.4s, v9.4s, v25.s[0]
	fmls	v7.4s, v27.4s, v25.s[0]
	fmls	v6.4s, v29.4s, v25.s[0]
	fmla	v17.4s, v28.4s, v25.s[0]
	fmla	v19.4s, v26.4s, v25.s[0]
	fmla	v21.4s, v8.4s, v25.s[0]
	fmla	v16.4s, v30.4s, v25.s[0]
	fmla	v16.4s, v31.4s, v24.s[0]
	fmla	v21.4s, v9.4s, v24.s[0]
	add	x4, x4, #8
	fmla	v19.4s, v27.4s, v24.s[0]
	mov	x20, x19
	fmla	v17.4s, v29.4s, v24.s[0]
	subs	x7, x7, #1
	b.ne	LBB0_19
	b	LBB0_21
LBB0_20:                                ;   in Loop: Header=BB0_17 Depth=1
	movi	v0.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	movi	v22.2d, #0000000000000000
	movi	v23.2d, #0000000000000000
LBB0_21:                                ; %L2132
                                        ;   in Loop: Header=BB0_17 Depth=1
	mov	x4, #0                          ; =0x0
	stp	q5, q20, [sp, #128]
	stp	q22, q23, [sp, #160]
	stp	q16, q17, [sp, #192]
	stp	q19, q21, [sp, #224]
	stp	q0, q1, [sp]
	stp	q2, q3, [sp, #32]
	stp	q4, q6, [sp, #64]
	stp	q7, q18, [sp, #96]
	ldp	s0, s1, [x3]
	fcmp	s0, #0.0
	cset	w7, ne
	fcmp	s1, #0.0
	dup	v2.4s, v1.s[0]
	csinc	w7, w7, wzr, eq
	fneg	v2.4s, v2.4s
	ldr	d3, [x0]
	dup	v4.4s, v3.s[1]
	fneg	v4.4s, v4.4s
	b	LBB0_24
LBB0_22:                                ; %L2151
                                        ;   in Loop: Header=BB0_24 Depth=2
	mov	x20, x19
	ld2	{ v22.4s, v23.4s }, [x20], #32
	ld2	{ v24.4s, v25.4s }, [x20]
	add	x20, x19, #64
	ld2	{ v26.4s, v27.4s }, [x20]
	add	x20, x19, #96
	ld2	{ v28.4s, v29.4s }, [x20]
	fmul	v18.4s, v24.4s, v0.s[0]
	fmul	v16.4s, v26.4s, v0.s[0]
	fmul	v5.4s, v28.4s, v0.s[0]
	fmul	v20.4s, v22.4s, v0.s[0]
	fmla	v20.4s, v23.4s, v2.4s
	fmla	v5.4s, v29.4s, v2.4s
	fmla	v16.4s, v27.4s, v2.4s
	fmla	v18.4s, v25.4s, v2.4s
	fmul	v19.4s, v25.4s, v0.s[0]
	fmul	v17.4s, v27.4s, v0.s[0]
	fmul	v6.4s, v29.4s, v0.s[0]
	fmul	v21.4s, v23.4s, v0.s[0]
	fmla	v21.4s, v22.4s, v1.s[0]
	fmla	v6.4s, v28.4s, v1.s[0]
	fmla	v17.4s, v26.4s, v1.s[0]
	fmla	v19.4s, v24.4s, v1.s[0]
LBB0_23:                                ; %L2170
                                        ;   in Loop: Header=BB0_24 Depth=2
	lsl	x20, x4, #6
	add	x21, x16, x20
	ldp	q22, q7, [x21, #32]
	ldp	q24, q23, [x21]
	fmla	v20.4s, v24.4s, v4.4s
	fmla	v18.4s, v23.4s, v4.4s
	fmla	v16.4s, v22.4s, v4.4s
	fmla	v5.4s, v7.4s, v4.4s
	add	x20, x17, x20
	ldp	q25, q26, [x20]
	ldp	q27, q28, [x20, #32]
	fmla	v5.4s, v28.4s, v3.s[0]
	fmla	v6.4s, v28.4s, v3.s[1]
	fmla	v6.4s, v7.4s, v3.s[0]
	fmla	v16.4s, v27.4s, v3.s[0]
	fmla	v17.4s, v27.4s, v3.s[1]
	fmla	v17.4s, v22.4s, v3.s[0]
	fmla	v18.4s, v26.4s, v3.s[0]
	fmla	v20.4s, v25.4s, v3.s[0]
	fmla	v21.4s, v25.4s, v3.s[1]
	fmla	v21.4s, v24.4s, v3.s[0]
	mov	x20, x19
	st2	{ v20.4s, v21.4s }, [x20], #32
	fmla	v19.4s, v26.4s, v3.s[1]
	fmla	v19.4s, v23.4s, v3.s[0]
	st2	{ v18.4s, v19.4s }, [x20]
	add	x20, x19, #64
	st2	{ v16.4s, v17.4s }, [x20]
	add	x19, x19, #96
	st2	{ v5.4s, v6.4s }, [x19]
	add	x4, x4, #1
	cmp	x4, #2
	b.eq	LBB0_16
LBB0_24:                                ; %pass480
                                        ;   Parent Loop BB0_17 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	add	x19, x1, x4, lsl #7
	tbnz	w7, #0, LBB0_22
; %bb.25:                               ;   in Loop: Header=BB0_24 Depth=2
	movi	v20.4s, #128, lsl #24
	movi	v18.4s, #128, lsl #24
	movi	v16.4s, #128, lsl #24
	movi	v5.4s, #128, lsl #24
	mov	v21.16b, v20.16b
	mov	v19.16b, v20.16b
	mov	v17.16b, v20.16b
	mov	v6.16b, v20.16b
	b	LBB0_23
LBB0_26:                                ; %L2215.lr.ph
	ldp	s0, s1, [x3]
	fcmp	s0, #0.0
	cset	w13, ne
	fcmp	s1, #0.0
	csinc	w14, w13, wzr, eq
	sub	x15, x10, #8
	dup	v3.4s, v1.s[0]
	ldr	d2, [x0]
	dup	v4.4s, v2.s[1]
	fneg	v3.4s, v3.4s
	fneg	v4.4s, v4.4s
	add	x13, x9, x4, lsl #3
	sub	x16, x13, #8
	lsl	x17, x8, #3
	add	x1, x12, #4
	b	LBB0_29
LBB0_27:                                ; %L2284
                                        ;   in Loop: Header=BB0_29 Depth=1
	add	x2, x15, x13
	mov	x7, x2
	ld2	{ v29.4s, v30.4s }, [x7], #32
	ld2	{ v8.4s, v9.4s }, [x7]
	add	x7, x2, #64
	ld2	{ v10.4s, v11.4s }, [x7]
	add	x2, x2, #96
	ld2	{ v12.4s, v13.4s }, [x2]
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
LBB0_28:                                ; %L2303
                                        ;   in Loop: Header=BB0_29 Depth=1
	fmla	v27.4s, v7.4s, v4.4s
	fmla	v25.4s, v16.4s, v4.4s
	fmla	v25.4s, v19.4s, v2.s[0]
	fmla	v27.4s, v20.4s, v2.s[0]
	fmla	v28.4s, v20.4s, v2.s[1]
	fmla	v28.4s, v7.4s, v2.s[0]
	add	x13, x15, x13
	mov	x2, x13
	st2	{ v27.4s, v28.4s }, [x2], #32
	fmla	v26.4s, v19.4s, v2.s[1]
	fmla	v26.4s, v16.4s, v2.s[0]
	st2	{ v25.4s, v26.4s }, [x2]
	add	x2, x13, #64
	add	x13, x13, #96
	fmla	v23.4s, v6.4s, v4.4s
	fmla	v21.4s, v5.4s, v4.4s
	fmla	v21.4s, v18.4s, v2.s[0]
	fmla	v23.4s, v17.4s, v2.s[0]
	fmla	v24.4s, v17.4s, v2.s[1]
	fmla	v24.4s, v6.4s, v2.s[0]
	st2	{ v23.4s, v24.4s }, [x2]
	fmla	v22.4s, v18.4s, v2.s[1]
	fmla	v22.4s, v5.4s, v2.s[0]
	st2	{ v21.4s, v22.4s }, [x13]
	add	x13, x4, #16
	add	x2, x4, #31
	add	x16, x16, #128
	mov	x4, x13
	cmp	x2, x5
	b.gt	LBB0_7
LBB0_29:                                ; %L2215
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_31 Depth 2
	movi	v7.2d, #0000000000000000
	cmp	x6, #1
	b.lt	LBB0_33
; %bb.30:                               ; %L2233.preheader
                                        ;   in Loop: Header=BB0_29 Depth=1
	mov	x13, x1
	movi	v16.2d, #0000000000000000
	mov	x19, x16
	mov	x2, x11
	movi	v6.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	mov	x7, x16
	movi	v18.2d, #0000000000000000
LBB0_31:                                ; %L2233
                                        ;   Parent Loop BB0_29 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	ldp	s21, s22, [x13, #-4]
	ld2	{ v23.4s, v24.4s }, [x7], x17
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
	add	x13, x13, #8
	mov	x19, x7
	subs	x2, x2, #1
	b.ne	LBB0_31
; %bb.32:                               ; %L2271
                                        ;   in Loop: Header=BB0_29 Depth=1
	lsl	x13, x4, #3
	cbnz	w14, LBB0_27
	b	LBB0_34
LBB0_33:                                ;   in Loop: Header=BB0_29 Depth=1
	movi	v16.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	lsl	x13, x4, #3
	cbnz	w14, LBB0_27
LBB0_34:                                ;   in Loop: Header=BB0_29 Depth=1
	movi	v27.4s, #128, lsl #24
	movi	v25.4s, #128, lsl #24
	movi	v23.4s, #128, lsl #24
	movi	v21.4s, #128, lsl #24
	mov	v28.16b, v27.16b
	mov	v26.16b, v27.16b
	mov	v24.16b, v27.16b
	mov	v22.16b, v27.16b
	b	LBB0_28
LBB0_35:
	movi	v0.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
LBB0_36:                                ; %L2388
	ldp	s17, s16, [x3]
	lsl	x14, x13, #3
	fcmp	s17, #0.0
	b.ne	LBB0_38
; %bb.37:                               ; %L2388
	movi	v4.4s, #128, lsl #24
	fcmp	s16, #0.0
	movi	v6.4s, #128, lsl #24
	movi	v5.4s, #128, lsl #24
	movi	v7.4s, #128, lsl #24
	b.eq	LBB0_39
LBB0_38:                                ; %L2401
	add	x15, x10, x14
	sub	x16, x15, #8
	ld2	{ v18.4s, v19.4s }, [x16]
	add	x15, x15, #24
	ld2	{ v20.4s, v21.4s }, [x15]
	fmul	v4.4s, v18.4s, v17.s[0]
	fmul	v6.4s, v20.4s, v17.s[0]
	fmls	v6.4s, v21.4s, v16.s[0]
	fmls	v4.4s, v19.4s, v16.s[0]
	fmul	v5.4s, v19.4s, v17.s[0]
	fmul	v7.4s, v21.4s, v17.s[0]
	fmla	v7.4s, v20.4s, v16.s[0]
	fmla	v5.4s, v18.4s, v16.s[0]
LBB0_39:                                ; %L2420
	ldr	d16, [x0]
	fmls	v4.4s, v0.4s, v16.s[1]
	fmls	v6.4s, v2.4s, v16.s[1]
	fmla	v6.4s, v3.4s, v16.s[0]
	fmla	v7.4s, v3.4s, v16.s[1]
	fmla	v7.4s, v2.4s, v16.s[0]
	fmla	v4.4s, v1.4s, v16.s[0]
	fmla	v5.4s, v1.4s, v16.s[1]
	fmla	v5.4s, v0.4s, v16.s[0]
	add	x14, x10, x14
	sub	x15, x14, #8
	st2	{ v4.4s, v5.4s }, [x15]
	add	x14, x14, #24
	st2	{ v6.4s, v7.4s }, [x14]
	add	x13, x13, #8
LBB0_40:                                ; %L2443
	add	x14, x13, #3
	cmp	x14, x5
	b.gt	LBB0_49
; %bb.41:                               ; %L2448
	cmp	x6, #1
	b.lt	LBB0_44
; %bb.42:                               ; %L2466.preheader
	add	x14, x9, x13, lsl #3
	sub	x14, x14, #8
	lsl	x15, x8, #3
	add	x16, x12, #4
	movi	v0.2d, #0000000000000000
	mov	x17, x11
	movi	v1.2d, #0000000000000000
LBB0_43:                                ; %L2466
                                        ; =>This Inner Loop Header: Depth=1
	ldp	s2, s3, [x16, #-4]
	ld2	{ v4.4s, v5.4s }, [x14], x15
	fmla	v1.4s, v4.4s, v2.s[0]
	fmls	v1.4s, v5.4s, v3.s[0]
	fmla	v0.4s, v4.4s, v3.s[0]
	fmla	v0.4s, v5.4s, v2.s[0]
	add	x16, x16, #8
	subs	x17, x17, #1
	b.ne	LBB0_43
	b	LBB0_45
LBB0_44:
	movi	v0.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
LBB0_45:                                ; %L2504
	ldp	s5, s4, [x3]
	lsl	x14, x13, #3
	fcmp	s5, #0.0
	b.ne	LBB0_47
; %bb.46:                               ; %L2504
	movi	v2.4s, #128, lsl #24
	fcmp	s4, #0.0
	movi	v3.4s, #128, lsl #24
	b.eq	LBB0_48
LBB0_47:                                ; %L2517
	add	x15, x10, x14
	sub	x15, x15, #8
	ld2	{ v6.4s, v7.4s }, [x15]
	fmul	v2.4s, v6.4s, v5.s[0]
	fmls	v2.4s, v7.4s, v4.s[0]
	fmul	v3.4s, v7.4s, v5.s[0]
	fmla	v3.4s, v6.4s, v4.s[0]
LBB0_48:                                ; %L2536
	ldr	d4, [x0]
	fmls	v2.4s, v0.4s, v4.s[1]
	fmla	v2.4s, v1.4s, v4.s[0]
	fmla	v3.4s, v1.4s, v4.s[1]
	fmla	v3.4s, v0.4s, v4.s[0]
	add	x14, x10, x14
	sub	x14, x14, #8
	st2	{ v2.4s, v3.4s }, [x14]
	add	x13, x13, #4
LBB0_49:                                ; %L2559
	add	x14, x13, #1
	cmp	x14, x5
	b.gt	LBB0_58
; %bb.50:                               ; %L2564
	cmp	x6, #1
	b.lt	LBB0_53
; %bb.51:                               ; %L2582.preheader
	add	x14, x9, x13, lsl #3
	sub	x14, x14, #8
	lsl	x15, x8, #3
	add	x16, x12, #4
	movi	d0, #0000000000000000
	mov	x17, x11
	movi	d1, #0000000000000000
LBB0_52:                                ; %L2582
                                        ; =>This Inner Loop Header: Depth=1
	ldp	s2, s3, [x16, #-4]
	ld2	{ v4.2s, v5.2s }, [x14], x15
	fmla	v1.2s, v4.2s, v2.s[0]
	fmls	v1.2s, v5.2s, v3.s[0]
	fmla	v0.2s, v4.2s, v3.s[0]
	fmla	v0.2s, v5.2s, v2.s[0]
	add	x16, x16, #8
	subs	x17, x17, #1
	b.ne	LBB0_52
	b	LBB0_54
LBB0_53:
	movi	d0, #0000000000000000
	movi	d1, #0000000000000000
LBB0_54:                                ; %L2620
	ldp	s5, s4, [x3]
	lsl	x14, x13, #3
	fcmp	s5, #0.0
	b.ne	LBB0_56
; %bb.55:                               ; %L2620
	movi	v2.2s, #128, lsl #24
	fcmp	s4, #0.0
	movi	v3.2s, #128, lsl #24
	b.eq	LBB0_57
LBB0_56:                                ; %L2633
	add	x15, x10, x14
	sub	x15, x15, #8
	ld2	{ v6.2s, v7.2s }, [x15]
	fmul	v2.2s, v6.2s, v5.s[0]
	fmls	v2.2s, v7.2s, v4.s[0]
	fmul	v3.2s, v7.2s, v5.s[0]
	fmla	v3.2s, v6.2s, v4.s[0]
LBB0_57:                                ; %L2652
	ldr	d4, [x0]
	fmls	v2.2s, v0.2s, v4.s[1]
	fmla	v2.2s, v1.2s, v4.s[0]
	fmla	v3.2s, v1.2s, v4.s[1]
	fmla	v3.2s, v0.2s, v4.s[0]
	add	x14, x10, x14
	sub	x14, x14, #8
	st2	{ v2.2s, v3.2s }, [x14]
	add	x13, x13, #2
LBB0_58:                                ; %L2675
	cmp	x13, x5
	b.gt	LBB0_118
; %bb.59:                               ; %L2680
	cmp	x6, #1
	b.lt	LBB0_62
; %bb.60:                               ; %L2698.preheader
	add	x9, x9, x13, lsl #3
	sub	x9, x9, #8
	lsl	x8, x8, #3
	add	x12, x12, #4
	movi	d0, #0000000000000000
	movi	d1, #0000000000000000
LBB0_61:                                ; %L2698
                                        ; =>This Inner Loop Header: Depth=1
	ldp	s2, s3, [x12, #-4]
	ldr	d4, [x9]
	fmla	v1.2s, v2.2s, v4.2s
	fmls	v1.2s, v3.2s, v4.s[1]
	fmla	v0.2s, v3.2s, v4.2s
	fmla	v0.2s, v2.2s, v4.s[1]
	add	x9, x9, x8
	add	x12, x12, #8
	subs	x11, x11, #1
	b.ne	LBB0_61
	b	LBB0_63
LBB0_62:
	movi	d0, #0000000000000000
	movi	d1, #0000000000000000
LBB0_63:                                ; %L2736
	ldp	s4, s3, [x3]
	lsl	x8, x13, #3
	fcmp	s4, #0.0
	b.ne	LBB0_65
; %bb.64:                               ; %L2736
	movi	v2.2s, #128, lsl #24
	fcmp	s3, #0.0
	movi	v5.2s, #128, lsl #24
	b.eq	LBB0_66
LBB0_65:                                ; %L2749
	add	x9, x10, x8
	ldur	d6, [x9, #-8]
	fmul	v2.2s, v6.2s, v4.2s
	fmls	v2.2s, v3.2s, v6.s[1]
	fmul	v5.2s, v4.2s, v6.s[1]
	fmla	v5.2s, v6.2s, v3.2s
LBB0_66:                                ; %L2768
	ldr	d3, [x0]
	fmls	v2.2s, v0.2s, v3.s[1]
	fmla	v2.2s, v1.2s, v3.2s
	fmla	v5.2s, v1.2s, v3.s[1]
	fmla	v5.2s, v0.2s, v3.2s
	zip1	v0.2s, v2.2s, v5.2s
	add	x8, x10, x8
	stur	d0, [x8, #-8]
	b	LBB0_118
LBB0_67:                                ; %L44.preheader.preheader
	mov	x11, #0                         ; =0x0
	movi	v0.2d, #0000000000000000
LBB0_68:                                ; %L44.preheader
                                        ; =>This Inner Loop Header: Depth=1
	add	x14, x10, x11, lsl #3
	stp	q0, q0, [x14, #224]
	stp	q0, q0, [x14, #192]
	stp	q0, q0, [x14, #160]
	stp	q0, q0, [x14, #128]
	stp	q0, q0, [x14, #96]
	stp	q0, q0, [x14, #64]
	stp	q0, q0, [x14, #32]
	add	x13, x11, #32
	add	x15, x11, #64
	stp	q0, q0, [x14]
	mov	x11, x13
	cmp	x15, x5
	b.le	LBB0_68
; %bb.69:                               ; %L72.preheader.loopexit
	add	x11, x13, #1
LBB0_70:                                ; %L72.preheader
	add	x13, x11, #15
	cmp	x13, x5
	b.le	LBB0_72
; %bb.71:
	mov	x13, x11
	b	LBB0_74
LBB0_72:                                ; %L77.lr.ph
	add	x13, x10, x11, lsl #3
	sub	x14, x13, #8
	movi	v0.2d, #0000000000000000
LBB0_73:                                ; %L77
                                        ; =>This Inner Loop Header: Depth=1
	stp	q0, q0, [x14, #96]
	stp	q0, q0, [x14, #64]
	stp	q0, q0, [x14, #32]
	add	x13, x11, #16
	add	x15, x11, #31
	stp	q0, q0, [x14], #128
	mov	x11, x13
	cmp	x15, x5
	b.le	LBB0_73
LBB0_74:                                ; %L90
	add	x11, x5, #1
	sub	x14, x11, x13
	cmp	x14, #8
	b.ge	LBB0_85
; %bb.75:                               ; %L106
	cmp	x14, #4
	b.ge	LBB0_86
LBB0_76:                                ; %L123
	cmp	x14, #2
	b.lt	LBB0_78
LBB0_77:                                ; %L128
	add	x14, x10, x13, lsl #3
	stp	xzr, xzr, [x14, #-8]
	add	x13, x13, #2
LBB0_78:                                ; %L140
	mov	x14, #9223372036854775806       ; =0x7ffffffffffffffe
	sub	x15, x5, x13
	cmp	x15, x14
	b.hi	LBB0_80
; %bb.79:                               ; %L145
	add	x13, x10, x13, lsl #3
	stur	xzr, [x13, #-8]
LBB0_80:                                ; %L152
	cmp	x6, #2
	b.ge	LBB0_87
; %bb.81:
	mov	w1, #1                          ; =0x1
LBB0_82:                                ; %L769.preheader
	cmp	x1, x6
	b.le	LBB0_96
LBB0_83:                                ; %L1330.preheader
	cmp	x5, #32
	b.ge	LBB0_105
; %bb.84:
	mov	w9, #1                          ; =0x1
	b	LBB0_108
LBB0_85:                                ; %L94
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
	b.lt	LBB0_76
LBB0_86:                                ; %L111
	add	x14, x10, x13, lsl #3
	movi	v0.2d, #0000000000000000
	stur	q0, [x14, #8]
	stur	q0, [x14, #-8]
	sub	x14, x5, x13
	add	x13, x13, #4
	sub	x14, x14, #3
	cmp	x14, #2
	b.lt	LBB0_78
	b	LBB0_77
LBB0_87:                                ; %L158.lr.ph
	lsl	x13, x8, #3
	lsl	x14, x8, #4
	add	x15, x13, x9
	sub	x15, x15, #8
	mov	w17, #1                         ; =0x1
	mov	x16, x9
	b	LBB0_89
LBB0_88:                                ; %L767
                                        ;   in Loop: Header=BB0_89 Depth=1
	add	x1, x17, #2
	add	x2, x17, #3
	add	x16, x16, x14
	add	x15, x15, x14
	mov	x17, x1
	cmp	x2, x6
	b.gt	LBB0_82
LBB0_89:                                ; %L158
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_92 Depth 2
                                        ;     Child Loop BB0_95 Depth 2
	add	x1, x12, x17, lsl #3
	mov	x2, x1
	ldr	s0, [x2, #4]!
	cmp	x5, #16
	b.ge	LBB0_91
; %bb.90:                               ;   in Loop: Header=BB0_89 Depth=1
	mov	w3, #1                          ; =0x1
	cmp	x3, x5
	b.gt	LBB0_88
	b	LBB0_94
LBB0_91:                                ; %pass28.1.preheader
                                        ;   in Loop: Header=BB0_89 Depth=1
	ldp	s3, s1, [x1, #-4]
	mov	x3, x10
	mov	x7, x16
	mov	w4, #16                         ; =0x10
	ldur	s2, [x1, #-8]
LBB0_92:                                ; %pass28.1
                                        ;   Parent Loop BB0_89 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	mov	x22, x7
	ld2	{ v26.4s, v27.4s }, [x22], x13
	add	x19, x7, #32
	ld2	{ v24.4s, v25.4s }, [x19]
	add	x19, x7, #64
	ld2	{ v20.4s, v21.4s }, [x19]
	add	x19, x7, #96
	ld2	{ v22.4s, v23.4s }, [x19]
	mov	x19, x3
	ld2	{ v6.4s, v7.4s }, [x19], #32
	ld2	{ v4.4s, v5.4s }, [x19]
	add	x20, x3, #64
	ld2	{ v16.4s, v17.4s }, [x20]
	add	x21, x3, #96
	ld2	{ v18.4s, v19.4s }, [x21]
	fmla	v4.4s, v24.4s, v2.s[0]
	fmla	v6.4s, v26.4s, v2.s[0]
	fmls	v4.4s, v25.4s, v3.s[0]
	fmls	v6.4s, v27.4s, v3.s[0]
	fmla	v7.4s, v26.4s, v3.s[0]
	fmla	v7.4s, v27.4s, v2.s[0]
	add	x23, x22, #64
	add	x24, x22, #96
	ld2	{ v26.4s, v27.4s }, [x22], #32
	fmla	v5.4s, v24.4s, v3.s[0]
	fmla	v5.4s, v25.4s, v2.s[0]
	ld2	{ v24.4s, v25.4s }, [x22]
	fmla	v16.4s, v20.4s, v2.s[0]
	fmla	v18.4s, v22.4s, v2.s[0]
	fmls	v18.4s, v23.4s, v3.s[0]
	fmls	v16.4s, v21.4s, v3.s[0]
	fmla	v19.4s, v22.4s, v3.s[0]
	fmla	v17.4s, v20.4s, v3.s[0]
	fmla	v17.4s, v21.4s, v2.s[0]
	fmla	v19.4s, v23.4s, v2.s[0]
	ld2	{ v20.4s, v21.4s }, [x23]
	ld2	{ v22.4s, v23.4s }, [x24]
	fmla	v6.4s, v26.4s, v1.s[0]
	fmla	v4.4s, v24.4s, v1.s[0]
	fmla	v16.4s, v20.4s, v1.s[0]
	fmla	v18.4s, v22.4s, v1.s[0]
	fmls	v18.4s, v23.4s, v0.s[0]
	fmls	v16.4s, v21.4s, v0.s[0]
	fmls	v4.4s, v25.4s, v0.s[0]
	fmls	v6.4s, v27.4s, v0.s[0]
	fmla	v7.4s, v26.4s, v0.s[0]
	fmla	v7.4s, v27.4s, v1.s[0]
	st2	{ v6.4s, v7.4s }, [x3]
	fmla	v5.4s, v24.4s, v0.s[0]
	fmla	v5.4s, v25.4s, v1.s[0]
	st2	{ v4.4s, v5.4s }, [x19]
	fmla	v17.4s, v20.4s, v0.s[0]
	fmla	v17.4s, v21.4s, v1.s[0]
	st2	{ v16.4s, v17.4s }, [x20]
	fmla	v19.4s, v22.4s, v0.s[0]
	fmla	v19.4s, v23.4s, v1.s[0]
	st2	{ v18.4s, v19.4s }, [x21]
	add	x4, x4, #16
	add	x7, x7, #128
	add	x3, x3, #128
	cmp	x4, x5
	b.le	LBB0_92
; %bb.93:                               ; %L254.preheader.loopexit
                                        ;   in Loop: Header=BB0_89 Depth=1
	sub	x3, x4, #15
	cmp	x3, x5
	b.gt	LBB0_88
LBB0_94:                                ; %L763.preheader
                                        ;   in Loop: Header=BB0_89 Depth=1
	lsl	x4, x3, #3
LBB0_95:                                ; %L763
                                        ;   Parent Loop BB0_89 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	add	x7, x15, x4
	ldp	s7, s0, [x1, #-4]
	ldp	s2, s1, [x7]
	ldr	s3, [x2]
	add	x7, x16, x4
	ldp	s5, s4, [x7, #-8]
	ldur	s6, [x1, #-8]
	add	x7, x10, x4
	ldp	s17, s16, [x7, #-8]
	fmadd	s16, s5, s7, s16
	fmadd	s16, s4, s6, s16
	fmadd	s16, s2, s3, s16
	fmadd	s5, s5, s6, s17
	fmsub	s4, s4, s7, s5
	fmadd	s2, s2, s0, s4
	fmadd	s0, s1, s0, s16
	fmsub	s1, s1, s3, s2
	stp	s1, s0, [x7, #-8]
	add	x3, x3, #1
	add	x4, x4, #8
	cmp	x3, x5
	b.le	LBB0_95
	b	LBB0_88
LBB0_96:                                ; %L772.lr.ph
	sub	x13, x1, #1
	mul	x13, x8, x13
	add	x9, x9, x13, lsl #3
	lsl	x8, x8, #3
	sub	x13, x10, #8
	b	LBB0_98
LBB0_97:                                ; %L1327
                                        ;   in Loop: Header=BB0_98 Depth=1
	add	x1, x1, #1
	add	x9, x9, x8
	cmp	x1, x6
	b.gt	LBB0_83
LBB0_98:                                ; %L772
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_101 Depth 2
                                        ;     Child Loop BB0_104 Depth 2
	add	x14, x12, x1, lsl #3
	cmp	x5, #16
	b.ge	LBB0_100
; %bb.99:                               ;   in Loop: Header=BB0_98 Depth=1
	mov	w15, #1                         ; =0x1
	cmp	x15, x5
	b.gt	LBB0_97
	b	LBB0_103
LBB0_100:                               ; %L787.lr.ph
                                        ;   in Loop: Header=BB0_98 Depth=1
	ldp	s0, s1, [x14, #-8]
	mov	x15, x10
	mov	x17, x9
	mov	w16, #16                        ; =0x10
LBB0_101:                               ; %L787
                                        ;   Parent Loop BB0_98 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	mov	x2, x15
	ld2	{ v4.4s, v5.4s }, [x2], #32
	ld2	{ v2.4s, v3.4s }, [x2]
	add	x3, x15, #64
	ld2	{ v6.4s, v7.4s }, [x3]
	add	x4, x15, #96
	ld2	{ v16.4s, v17.4s }, [x4]
	mov	x7, x17
	ld2	{ v18.4s, v19.4s }, [x7], #32
	ld2	{ v20.4s, v21.4s }, [x7]
	add	x7, x17, #64
	ld2	{ v22.4s, v23.4s }, [x7]
	add	x7, x17, #96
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
	st2	{ v4.4s, v5.4s }, [x15]
	fmla	v3.4s, v20.4s, v1.s[0]
	fmla	v3.4s, v21.4s, v0.s[0]
	st2	{ v2.4s, v3.4s }, [x2]
	fmla	v7.4s, v22.4s, v1.s[0]
	fmla	v7.4s, v23.4s, v0.s[0]
	st2	{ v6.4s, v7.4s }, [x3]
	fmla	v17.4s, v24.4s, v1.s[0]
	fmla	v17.4s, v25.4s, v0.s[0]
	st2	{ v16.4s, v17.4s }, [x4]
	add	x16, x16, #16
	add	x17, x17, #128
	add	x15, x15, #128
	cmp	x16, x5
	b.le	LBB0_101
; %bb.102:                              ; %L828.preheader.loopexit
                                        ;   in Loop: Header=BB0_98 Depth=1
	sub	x15, x16, #15
	cmp	x15, x5
	b.gt	LBB0_97
LBB0_103:                               ; %L1321.lr.ph
                                        ;   in Loop: Header=BB0_98 Depth=1
	lsl	x16, x15, #3
LBB0_104:                               ; %L1321
                                        ;   Parent Loop BB0_98 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	add	x17, x13, x16
	add	x2, x9, x16
	ldp	s0, s1, [x2, #-8]
	ldp	s2, s3, [x14, #-8]
	ldp	s5, s4, [x17]
	fmadd	s5, s0, s2, s5
	fmsub	s5, s1, s3, s5
	fmadd	s0, s0, s3, s4
	fmadd	s0, s1, s2, s0
	stp	s5, s0, [x17]
	add	x15, x15, #1
	add	x16, x16, #8
	cmp	x15, x5
	b.le	LBB0_104
	b	LBB0_97
LBB0_105:                               ; %L1336.preheader.lr.ph
	add	x9, x10, #128
	mov	w8, #32                         ; =0x20
LBB0_106:                               ; %L1336.preheader
                                        ; =>This Inner Loop Header: Depth=1
	ldr	d0, [x0]
	dup	v1.4s, v0.s[1]
	sub	x12, x9, #128
	ld2	{ v2.4s, v3.4s }, [x12]
	fneg	v1.4s, v1.4s
	sub	x13, x9, #96
	ld2	{ v4.4s, v5.4s }, [x13]
	sub	x14, x9, #64
	ld2	{ v6.4s, v7.4s }, [x14]
	sub	x15, x9, #32
	ld2	{ v16.4s, v17.4s }, [x15]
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
	st2	{ v20.4s, v21.4s }, [x13]
	fmul	v23.4s, v6.4s, v0.s[1]
	fmla	v23.4s, v7.4s, v0.s[0]
	st2	{ v22.4s, v23.4s }, [x14]
	fmul	v25.4s, v16.4s, v0.s[1]
	fmla	v25.4s, v17.4s, v0.s[0]
	st2	{ v24.4s, v25.4s }, [x15]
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
	add	x8, x8, #32
	add	x9, x9, #256
	cmp	x8, x5
	b.le	LBB0_106
; %bb.107:                              ; %L1382.preheader.loopexit
	sub	x9, x8, #31
LBB0_108:                               ; %L1382.preheader
	add	x8, x9, #15
	cmp	x8, x5
	b.le	LBB0_110
; %bb.109:
	mov	x8, x9
	b	LBB0_112
LBB0_110:                               ; %L1387.lr.ph
	ldr	d0, [x0]
	dup	v1.4s, v0.s[1]
	fneg	v1.4s, v1.4s
	add	x8, x10, x9, lsl #3
	sub	x12, x8, #8
LBB0_111:                               ; %L1387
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
	b.le	LBB0_111
LBB0_112:                               ; %L1418
	sub	x9, x11, x8
	cmp	x9, #8
	b.ge	LBB0_119
; %bb.113:                              ; %L1452
	cmp	x9, #4
	b.ge	LBB0_120
LBB0_114:                               ; %L1487
	cmp	x9, #2
	b.lt	LBB0_116
LBB0_115:                               ; %L1492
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
LBB0_116:                               ; %L1522
	mov	x9, #9223372036854775806        ; =0x7ffffffffffffffe
	sub	x11, x5, x8
	cmp	x11, x9
	b.hi	LBB0_118
; %bb.117:                              ; %L2011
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
LBB0_118:                               ; %L2798
	ldp	x29, x30, [sp, #368]            ; 16-byte Folded Reload
	ldp	x20, x19, [sp, #352]            ; 16-byte Folded Reload
	ldp	x22, x21, [sp, #336]            ; 16-byte Folded Reload
	ldp	x24, x23, [sp, #320]            ; 16-byte Folded Reload
	ldp	x28, x27, [sp, #304]            ; 16-byte Folded Reload
	ldp	d9, d8, [sp, #288]              ; 16-byte Folded Reload
	ldp	d11, d10, [sp, #272]            ; 16-byte Folded Reload
	ldp	d13, d12, [sp, #256]            ; 16-byte Folded Reload
	add	sp, sp, #384
	ret
LBB0_119:                               ; %L1422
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
	b.lt	LBB0_114
LBB0_120:                               ; %L1457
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
	b.lt	LBB0_116
	b	LBB0_115
LBB0_121:                               ; %L4
Lloh0:
	adrp	x0, "l_jl_sym#gemv!#10888.jit"@PAGE
Lloh1:
	add	x0, x0, "l_jl_sym#gemv!#10888.jit"@PAGEOFF
	mov	x1, x5
	bl	_j_throw_vectorized_length_10887
LBB0_122:                               ; %L9
Lloh2:
	adrp	x0, "l_jl_sym#gemv!#10888.jit"@PAGE
Lloh3:
	add	x0, x0, "l_jl_sym#gemv!#10888.jit"@PAGEOFF
	mov	x1, x6
	bl	_j_throw_vectorized_length_10887
	.loh AdrpAdd	Lloh0, Lloh1
	.loh AdrpAdd	Lloh2, Lloh3
                                        ; -- End function
.set "l_jl_sym#gemv!#10888.jit", 4379089112
.set "l_+Core.Tuple#10689.jit", 4575974864
.subsections_via_symbols
