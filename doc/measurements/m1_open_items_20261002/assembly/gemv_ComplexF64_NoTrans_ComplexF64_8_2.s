	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	"_julia_gemv_kernel!_6361"      ; -- Begin function julia_gemv_kernel!_6361
	.p2align	2
"_julia_gemv_kernel!_6361":             ; @"julia_gemv_kernel!_6361"
; Function Signature: gemv_kernel!(InnerBLAS.Vectorized{8, 2}, InnerBLAS.UnitStride, InnerBLAS.NoTrans, Base.Complex{Float64}, Array{Base.Complex{Float64}, 2}, Array{Base.Complex{Float64}, 1}, Base.Complex{Float64}, Array{Base.Complex{Float64}, 1}, Int64, Int64, Nothing)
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
	sub	sp, sp, #400
	stp	d15, d14, [sp, #256]            ; 16-byte Folded Spill
	stp	d13, d12, [sp, #272]            ; 16-byte Folded Spill
	stp	d11, d10, [sp, #288]            ; 16-byte Folded Spill
	stp	d9, d8, [sp, #304]              ; 16-byte Folded Spill
	stp	x28, x27, [sp, #320]            ; 16-byte Folded Spill
	stp	x24, x23, [sp, #336]            ; 16-byte Folded Spill
	stp	x22, x21, [sp, #352]            ; 16-byte Folded Spill
	stp	x20, x19, [sp, #368]            ; 16-byte Folded Spill
	stp	x29, x30, [sp, #384]            ; 16-byte Folded Spill
	mov	x8, #4611686018427387904        ; =0x4000000000000000
	cmp	x5, x8
	b.ge	LBB0_110
; %bb.1:                                ; %L6
	cmp	x6, x8
	b.ge	LBB0_111
; %bb.2:                                ; %L11
	ldr	x9, [x1]
	ldr	x8, [x1, #16]
	mul	x10, x5, x6
	lsl	x10, x10, #4
	cmp	x10, #256, lsl #12              ; =1048576
	b.ge	LBB0_11
LBB0_3:                                 ; %L664
	ldr	x12, [x2]
	ldr	x10, [x4]
	bic	x11, x6, x6, asr #63
	cmp	x5, #16
	b.ge	LBB0_15
; %bb.4:
	mov	w4, #1                          ; =0x1
LBB0_5:                                 ; %L848.preheader
	add	x13, x4, #7
	cmp	x13, x5
	b.le	LBB0_26
; %bb.6:
	mov	x13, x4
LBB0_7:                                 ; %L966
	add	x14, x13, #3
	cmp	x14, x5
	b.gt	LBB0_40
; %bb.8:                                ; %L970
	cmp	x6, #1
	b.lt	LBB0_35
; %bb.9:                                ; %L988.preheader
	add	x14, x9, x13, lsl #4
	sub	x14, x14, #16
	lsl	x15, x8, #4
	add	x16, x12, #8
	movi	v0.2d, #0000000000000000
	mov	x17, x11
	movi	v2.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
LBB0_10:                                ; %L988
                                        ; =>This Inner Loop Header: Depth=1
	ldp	d4, d5, [x16, #-8]
	add	x1, x14, #32
	ld2	{ v6.2d, v7.2d }, [x14], x15
	ld2	{ v16.2d, v17.2d }, [x1]
	fmla	v3.2d, v16.2d, v4.d[0]
	fmla	v1.2d, v6.2d, v4.d[0]
	fmls	v1.2d, v7.2d, v5.d[0]
	fmls	v3.2d, v17.2d, v5.d[0]
	fmla	v2.2d, v16.2d, v5.d[0]
	fmla	v0.2d, v6.2d, v5.d[0]
	fmla	v0.2d, v7.2d, v4.d[0]
	fmla	v2.2d, v17.2d, v4.d[0]
	add	x16, x16, #16
	subs	x17, x17, #1
	b.ne	LBB0_10
	b	LBB0_36
LBB0_11:                                ; %L23
	ldr	d0, [x3]
	fcmp	d0, #0.0
	b.ne	LBB0_3
; %bb.12:                               ; %L23
	ldr	d0, [x3, #8]
	fcmp	d0, #0.0
	b.ne	LBB0_3
; %bb.13:                               ; %L29
	ldr	x12, [x2]
	ldr	x10, [x4]
	cmp	x5, #16
	b.ge	LBB0_60
; %bb.14:
	mov	w11, #1                         ; =0x1
	b	LBB0_63
LBB0_15:                                ; %L680.lr.ph
	add	x13, x9, #128
	lsl	x14, x8, #4
	add	x15, x12, #8
	mov	w2, #1                          ; =0x1
	mov	x16, #-9223372036854775808      ; =0x8000000000000000
	dup	v0.2d, x16
	add	x16, sp, #128
	mov	x17, sp
	mov	x1, x10
	b	LBB0_17
LBB0_16:                                ; %L845
                                        ;   in Loop: Header=BB0_17 Depth=1
	add	x4, x2, #16
	add	x7, x2, #31
	add	x13, x13, #256
	add	x1, x1, #256
	mov	x2, x4
	cmp	x7, x5
	b.gt	LBB0_5
LBB0_17:                                ; %L680
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_19 Depth 2
                                        ;     Child Loop BB0_24 Depth 2
	cmp	x6, #1
	b.lt	LBB0_20
; %bb.18:                               ; %L706.preheader
                                        ;   in Loop: Header=BB0_17 Depth=1
	movi	v1.2d, #0000000000000000
	mov	x4, x15
	movi	v5.2d, #0000000000000000
	mov	x20, x13
	movi	v7.2d, #0000000000000000
	mov	x7, x11
	movi	v16.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v22.2d, #0000000000000000
	movi	v23.2d, #0000000000000000
	mov	x19, x13
	movi	v24.2d, #0000000000000000
LBB0_19:                                ; %L706
                                        ;   Parent Loop BB0_17 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	sub	x21, x20, #128
	ld2	{ v27.2d, v28.2d }, [x21]
	ldp	d25, d26, [x4, #-8]
	sub	x21, x20, #96
	ld2	{ v29.2d, v30.2d }, [x21]
	sub	x21, x20, #64
	ld2	{ v8.2d, v9.2d }, [x21]
	sub	x21, x20, #32
	ld2	{ v10.2d, v11.2d }, [x21]
	fmla	v17.2d, v27.2d, v25.d[0]
	fmla	v18.2d, v29.2d, v25.d[0]
	fmla	v19.2d, v8.2d, v25.d[0]
	fmla	v20.2d, v10.2d, v25.d[0]
	fmls	v20.2d, v11.2d, v26.d[0]
	fmls	v19.2d, v9.2d, v26.d[0]
	fmls	v18.2d, v30.2d, v26.d[0]
	fmls	v17.2d, v28.2d, v26.d[0]
	fmla	v1.2d, v27.2d, v26.d[0]
	fmla	v5.2d, v29.2d, v26.d[0]
	fmla	v7.2d, v8.2d, v26.d[0]
	fmla	v16.2d, v10.2d, v26.d[0]
	fmla	v16.2d, v11.2d, v25.d[0]
	fmla	v7.2d, v9.2d, v25.d[0]
	ld2	{ v8.2d, v9.2d }, [x19], x14
	fmla	v5.2d, v30.2d, v25.d[0]
	add	x21, x20, #32
	ld2	{ v29.2d, v30.2d }, [x21]
	fmla	v1.2d, v28.2d, v25.d[0]
	add	x21, x20, #64
	ld2	{ v27.2d, v28.2d }, [x21]
	add	x20, x20, #96
	ld2	{ v10.2d, v11.2d }, [x20]
	fmla	v22.2d, v29.2d, v25.d[0]
	fmla	v23.2d, v27.2d, v25.d[0]
	fmla	v24.2d, v10.2d, v25.d[0]
	fmla	v21.2d, v8.2d, v25.d[0]
	fmls	v21.2d, v9.2d, v26.d[0]
	fmls	v24.2d, v11.2d, v26.d[0]
	fmls	v23.2d, v28.2d, v26.d[0]
	fmls	v22.2d, v30.2d, v26.d[0]
	fmla	v3.2d, v29.2d, v26.d[0]
	fmla	v4.2d, v27.2d, v26.d[0]
	add	x4, x4, #16
	mov	x20, x19
	fmla	v6.2d, v10.2d, v26.d[0]
	fmla	v2.2d, v8.2d, v26.d[0]
	fmla	v2.2d, v9.2d, v25.d[0]
	fmla	v6.2d, v11.2d, v25.d[0]
	fmla	v4.2d, v28.2d, v25.d[0]
	fmla	v3.2d, v30.2d, v25.d[0]
	subs	x7, x7, #1
	b.ne	LBB0_19
	b	LBB0_21
LBB0_20:                                ;   in Loop: Header=BB0_17 Depth=1
	movi	v2.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v22.2d, #0000000000000000
	movi	v23.2d, #0000000000000000
	movi	v24.2d, #0000000000000000
LBB0_21:                                ; %L770
                                        ;   in Loop: Header=BB0_17 Depth=1
	mov	x4, #0                          ; =0x0
	stp	q1, q5, [sp, #128]
	stp	q7, q16, [sp, #160]
	stp	q2, q3, [sp, #192]
	stp	q4, q6, [sp, #224]
	stp	q17, q18, [sp]
	stp	q19, q20, [sp, #32]
	stp	q21, q22, [sp, #64]
	stp	q23, q24, [sp, #96]
	ldp	d1, d2, [x3]
	fcmp	d1, #0.0
	cset	w7, ne
	fcmp	d2, #0.0
	csinc	w7, w7, wzr, eq
	dup	v3.2d, v2.d[0]
	fneg	v3.2d, v3.2d
	ldp	d4, d5, [x0]
	dup	v6.2d, v5.d[0]
	fneg	v6.2d, v6.2d
	b	LBB0_24
LBB0_22:                                ; %L789
                                        ;   in Loop: Header=BB0_24 Depth=2
	mov	x20, x19
	ld2	{ v24.2d, v25.2d }, [x20], #32
	ld2	{ v26.2d, v27.2d }, [x20]
	add	x20, x19, #64
	ld2	{ v28.2d, v29.2d }, [x20]
	add	x20, x19, #96
	ld2	{ v30.2d, v31.2d }, [x20]
	fmul	v20.2d, v26.2d, v1.d[0]
	fmul	v18.2d, v28.2d, v1.d[0]
	fmul	v16.2d, v30.2d, v1.d[0]
	fmul	v22.2d, v24.2d, v1.d[0]
	fmla	v22.2d, v25.2d, v3.2d
	fmla	v16.2d, v31.2d, v3.2d
	fmla	v18.2d, v29.2d, v3.2d
	fmla	v20.2d, v27.2d, v3.2d
	fmul	v21.2d, v27.2d, v1.d[0]
	fmul	v19.2d, v29.2d, v1.d[0]
	fmul	v17.2d, v31.2d, v1.d[0]
	fmul	v23.2d, v25.2d, v1.d[0]
	fmla	v23.2d, v24.2d, v2.d[0]
	fmla	v17.2d, v30.2d, v2.d[0]
	fmla	v19.2d, v28.2d, v2.d[0]
	fmla	v21.2d, v26.2d, v2.d[0]
LBB0_23:                                ; %L808
                                        ;   in Loop: Header=BB0_24 Depth=2
	lsl	x20, x4, #6
	add	x21, x16, x20
	ldp	q24, q7, [x21, #32]
	ldp	q26, q25, [x21]
	fmla	v22.2d, v26.2d, v6.2d
	fmla	v20.2d, v25.2d, v6.2d
	fmla	v18.2d, v24.2d, v6.2d
	fmla	v16.2d, v7.2d, v6.2d
	add	x20, x17, x20
	ldp	q27, q28, [x20]
	ldp	q29, q30, [x20, #32]
	fmla	v16.2d, v30.2d, v4.d[0]
	fmla	v17.2d, v30.2d, v5.d[0]
	fmla	v17.2d, v7.2d, v4.d[0]
	fmla	v18.2d, v29.2d, v4.d[0]
	fmla	v19.2d, v29.2d, v5.d[0]
	fmla	v19.2d, v24.2d, v4.d[0]
	fmla	v20.2d, v28.2d, v4.d[0]
	fmla	v22.2d, v27.2d, v4.d[0]
	fmla	v23.2d, v27.2d, v5.d[0]
	fmla	v23.2d, v26.2d, v4.d[0]
	mov	x20, x19
	st2	{ v22.2d, v23.2d }, [x20], #32
	fmla	v21.2d, v28.2d, v5.d[0]
	fmla	v21.2d, v25.2d, v4.d[0]
	st2	{ v20.2d, v21.2d }, [x20]
	add	x20, x19, #64
	st2	{ v18.2d, v19.2d }, [x20]
	add	x19, x19, #96
	st2	{ v16.2d, v17.2d }, [x19]
	add	x4, x4, #1
	cmp	x4, #2
	b.eq	LBB0_16
LBB0_24:                                ; %pass178
                                        ;   Parent Loop BB0_17 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	add	x19, x1, x4, lsl #7
	tbnz	w7, #0, LBB0_22
; %bb.25:                               ;   in Loop: Header=BB0_24 Depth=2
	mov	v22.16b, v0.16b
	mov	v20.16b, v0.16b
	mov	v18.16b, v0.16b
	mov	v16.16b, v0.16b
	mov	v23.16b, v0.16b
	mov	v21.16b, v0.16b
	mov	v19.16b, v0.16b
	mov	v17.16b, v0.16b
	b	LBB0_23
LBB0_26:                                ; %L853.lr.ph
	ldp	d0, d1, [x3]
	fcmp	d0, #0.0
	cset	w13, ne
	fcmp	d1, #0.0
	csinc	w14, w13, wzr, eq
	sub	x15, x10, #16
	dup	v2.2d, v1.d[0]
	fneg	v2.2d, v2.2d
	ldp	d3, d4, [x0]
	dup	v5.2d, v4.d[0]
	fneg	v5.2d, v5.2d
	add	x13, x9, x4, lsl #4
	sub	x16, x13, #16
	lsl	x17, x8, #4
	add	x1, x12, #8
	mov	x13, #-9223372036854775808      ; =0x8000000000000000
	dup	v6.2d, x13
	b	LBB0_29
LBB0_27:                                ; %L922
                                        ;   in Loop: Header=BB0_29 Depth=1
	add	x2, x15, x13
	mov	x7, x2
	ld2	{ v8.2d, v9.2d }, [x7], #32
	ld2	{ v10.2d, v11.2d }, [x7]
	add	x7, x2, #64
	ld2	{ v12.2d, v13.2d }, [x7]
	add	x2, x2, #96
	ld2	{ v14.2d, v15.2d }, [x2]
	fmul	v27.2d, v10.2d, v0.d[0]
	fmul	v25.2d, v12.2d, v0.d[0]
	fmul	v23.2d, v14.2d, v0.d[0]
	fmul	v29.2d, v8.2d, v0.d[0]
	fmla	v29.2d, v9.2d, v2.2d
	fmla	v23.2d, v15.2d, v2.2d
	fmla	v25.2d, v13.2d, v2.2d
	fmla	v27.2d, v11.2d, v2.2d
	fmul	v28.2d, v11.2d, v0.d[0]
	fmul	v26.2d, v13.2d, v0.d[0]
	fmul	v24.2d, v15.2d, v0.d[0]
	fmul	v30.2d, v9.2d, v0.d[0]
	fmla	v30.2d, v8.2d, v1.d[0]
	fmla	v24.2d, v14.2d, v1.d[0]
	fmla	v26.2d, v12.2d, v1.d[0]
	fmla	v28.2d, v10.2d, v1.d[0]
LBB0_28:                                ; %L941
                                        ;   in Loop: Header=BB0_29 Depth=1
	fmla	v29.2d, v17.2d, v5.2d
	fmla	v27.2d, v18.2d, v5.2d
	fmla	v27.2d, v21.2d, v3.d[0]
	fmla	v29.2d, v22.2d, v3.d[0]
	fmla	v30.2d, v22.2d, v4.d[0]
	fmla	v30.2d, v17.2d, v3.d[0]
	add	x13, x15, x13
	mov	x2, x13
	st2	{ v29.2d, v30.2d }, [x2], #32
	fmla	v28.2d, v21.2d, v4.d[0]
	fmla	v28.2d, v18.2d, v3.d[0]
	st2	{ v27.2d, v28.2d }, [x2]
	add	x2, x13, #64
	add	x13, x13, #96
	fmla	v25.2d, v16.2d, v5.2d
	fmla	v23.2d, v7.2d, v5.2d
	fmla	v23.2d, v20.2d, v3.d[0]
	fmla	v25.2d, v19.2d, v3.d[0]
	fmla	v26.2d, v19.2d, v4.d[0]
	fmla	v26.2d, v16.2d, v3.d[0]
	st2	{ v25.2d, v26.2d }, [x2]
	fmla	v24.2d, v20.2d, v4.d[0]
	fmla	v24.2d, v7.2d, v3.d[0]
	st2	{ v23.2d, v24.2d }, [x13]
	add	x13, x4, #8
	add	x2, x4, #15
	add	x16, x16, #128
	mov	x4, x13
	cmp	x2, x5
	b.gt	LBB0_7
LBB0_29:                                ; %L853
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_31 Depth 2
	movi	v17.2d, #0000000000000000
	cmp	x6, #1
	b.lt	LBB0_33
; %bb.30:                               ; %L871.preheader
                                        ;   in Loop: Header=BB0_29 Depth=1
	mov	x13, x1
	movi	v18.2d, #0000000000000000
	mov	x19, x16
	mov	x2, x11
	movi	v16.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v22.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	mov	x7, x16
	movi	v20.2d, #0000000000000000
LBB0_31:                                ; %L871
                                        ;   Parent Loop BB0_29 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	ldp	d23, d24, [x13, #-8]
	ld2	{ v25.2d, v26.2d }, [x7], x17
	add	x20, x19, #32
	ld2	{ v27.2d, v28.2d }, [x20]
	add	x20, x19, #64
	ld2	{ v29.2d, v30.2d }, [x20]
	add	x19, x19, #96
	ld2	{ v8.2d, v9.2d }, [x19]
	fmla	v21.2d, v27.2d, v23.d[0]
	fmla	v19.2d, v29.2d, v23.d[0]
	fmla	v20.2d, v8.2d, v23.d[0]
	fmla	v22.2d, v25.2d, v23.d[0]
	fmls	v22.2d, v26.2d, v24.d[0]
	fmls	v20.2d, v9.2d, v24.d[0]
	fmls	v19.2d, v30.2d, v24.d[0]
	fmls	v21.2d, v28.2d, v24.d[0]
	fmla	v18.2d, v27.2d, v24.d[0]
	fmla	v16.2d, v29.2d, v24.d[0]
	fmla	v7.2d, v8.2d, v24.d[0]
	fmla	v17.2d, v25.2d, v24.d[0]
	fmla	v17.2d, v26.2d, v23.d[0]
	fmla	v7.2d, v9.2d, v23.d[0]
	fmla	v16.2d, v30.2d, v23.d[0]
	fmla	v18.2d, v28.2d, v23.d[0]
	add	x13, x13, #16
	mov	x19, x7
	subs	x2, x2, #1
	b.ne	LBB0_31
; %bb.32:                               ; %L909
                                        ;   in Loop: Header=BB0_29 Depth=1
	lsl	x13, x4, #4
	cbnz	w14, LBB0_27
	b	LBB0_34
LBB0_33:                                ;   in Loop: Header=BB0_29 Depth=1
	movi	v18.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v22.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	lsl	x13, x4, #4
	cbnz	w14, LBB0_27
LBB0_34:                                ;   in Loop: Header=BB0_29 Depth=1
	mov	v29.16b, v6.16b
	mov	v27.16b, v6.16b
	mov	v25.16b, v6.16b
	mov	v23.16b, v6.16b
	mov	v30.16b, v6.16b
	mov	v28.16b, v6.16b
	mov	v26.16b, v6.16b
	mov	v24.16b, v6.16b
	b	LBB0_28
LBB0_35:
	movi	v0.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
LBB0_36:                                ; %L1026
	ldp	d17, d16, [x3]
	lsl	x14, x13, #4
	fcmp	d17, #0.0
	b.ne	LBB0_38
; %bb.37:                               ; %L1026
	mov	x15, #-9223372036854775808      ; =0x8000000000000000
	dup	v4.2d, x15
	fcmp	d16, #0.0
	mov	v6.16b, v4.16b
	mov	v5.16b, v4.16b
	mov	v7.16b, v4.16b
	b.eq	LBB0_39
LBB0_38:                                ; %L1039
	add	x15, x10, x14
	sub	x16, x15, #16
	ld2	{ v18.2d, v19.2d }, [x16]
	add	x15, x15, #16
	ld2	{ v20.2d, v21.2d }, [x15]
	fmul	v4.2d, v18.2d, v17.d[0]
	fmul	v6.2d, v20.2d, v17.d[0]
	fmls	v6.2d, v21.2d, v16.d[0]
	fmls	v4.2d, v19.2d, v16.d[0]
	fmul	v5.2d, v19.2d, v17.d[0]
	fmul	v7.2d, v21.2d, v17.d[0]
	fmla	v7.2d, v20.2d, v16.d[0]
	fmla	v5.2d, v18.2d, v16.d[0]
LBB0_39:                                ; %L1058
	ldp	d16, d17, [x0]
	fmls	v4.2d, v0.2d, v17.d[0]
	fmls	v6.2d, v2.2d, v17.d[0]
	fmla	v6.2d, v3.2d, v16.d[0]
	fmla	v7.2d, v3.2d, v17.d[0]
	fmla	v7.2d, v2.2d, v16.d[0]
	fmla	v4.2d, v1.2d, v16.d[0]
	fmla	v5.2d, v1.2d, v17.d[0]
	fmla	v5.2d, v0.2d, v16.d[0]
	add	x14, x10, x14
	sub	x15, x14, #16
	st2	{ v4.2d, v5.2d }, [x15]
	add	x14, x14, #16
	st2	{ v6.2d, v7.2d }, [x14]
	add	x13, x13, #4
LBB0_40:                                ; %L1081
	add	x14, x13, #1
	cmp	x14, x5
	b.gt	LBB0_50
; %bb.41:                               ; %L1086
	cmp	x6, #1
	b.lt	LBB0_44
; %bb.42:                               ; %L1104.preheader
	add	x14, x9, x13, lsl #4
	sub	x14, x14, #16
	lsl	x15, x8, #4
	add	x16, x12, #8
	movi	v0.2d, #0000000000000000
	mov	x17, x11
	movi	v1.2d, #0000000000000000
LBB0_43:                                ; %L1104
                                        ; =>This Inner Loop Header: Depth=1
	ldp	d2, d3, [x16, #-8]
	ld2	{ v4.2d, v5.2d }, [x14], x15
	fmla	v1.2d, v4.2d, v2.d[0]
	fmls	v1.2d, v5.2d, v3.d[0]
	fmla	v0.2d, v4.2d, v3.d[0]
	fmla	v0.2d, v5.2d, v2.d[0]
	add	x16, x16, #16
	subs	x17, x17, #1
	b.ne	LBB0_43
	b	LBB0_45
LBB0_44:
	movi	v0.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
LBB0_45:                                ; %L1142
	ldp	d5, d4, [x3]
	lsl	x14, x13, #4
	fcmp	d5, #0.0
	b.ne	LBB0_48
; %bb.46:                               ; %L1142
	fcmp	d4, #0.0
	b.ne	LBB0_48
; %bb.47:
	mov	x15, #-9223372036854775808      ; =0x8000000000000000
	dup	v2.2d, x15
	mov	v3.16b, v2.16b
	b	LBB0_49
LBB0_48:                                ; %L1155
	add	x15, x10, x14
	sub	x15, x15, #16
	ld2	{ v6.2d, v7.2d }, [x15]
	fmul	v2.2d, v6.2d, v5.d[0]
	fmls	v2.2d, v7.2d, v4.d[0]
	fmul	v3.2d, v7.2d, v5.d[0]
	fmla	v3.2d, v6.2d, v4.d[0]
LBB0_49:                                ; %L1174
	ldr	q4, [x0]
	mov	x15, v4.d[1]
	fmov	d5, x15
	fmls	v2.2d, v0.2d, v5.d[0]
	fmla	v2.2d, v1.2d, v4.d[0]
	fmla	v3.2d, v1.2d, v5.d[0]
	fmla	v3.2d, v0.2d, v4.d[0]
	add	x14, x10, x14
	sub	x14, x14, #16
	st2	{ v2.2d, v3.2d }, [x14]
	add	x13, x13, #2
LBB0_50:                                ; %L1197
	cmp	x13, x5
	b.gt	LBB0_109
; %bb.51:                               ; %L1202
	cmp	x6, #1
	b.lt	LBB0_54
; %bb.52:                               ; %L1220.preheader
	add	x9, x9, x13, lsl #4
	sub	x9, x9, #16
	lsl	x8, x8, #4
	add	x12, x12, #8
	movi	d0, #0000000000000000
	movi	d1, #0000000000000000
LBB0_53:                                ; %L1220
                                        ; =>This Inner Loop Header: Depth=1
	ldp	d2, d3, [x12, #-8]
	ldr	q4, [x9]
	fmadd	d1, d4, d2, d1
	fmls	d1, d3, v4.d[1]
	fmadd	d0, d4, d3, d0
	fmla	d0, d2, v4.d[1]
	add	x9, x9, x8
	add	x12, x12, #16
	subs	x11, x11, #1
	b.ne	LBB0_53
	b	LBB0_55
LBB0_54:
	movi	d0, #0000000000000000
	movi	d1, #0000000000000000
LBB0_55:                                ; %L1258
	ldp	d4, d3, [x3]
	lsl	x8, x13, #4
	fcmp	d4, #0.0
	b.ne	LBB0_58
; %bb.56:                               ; %L1258
	fcmp	d3, #0.0
	b.ne	LBB0_58
; %bb.57:
	mov	x9, #-9223372036854775808       ; =0x8000000000000000
	fmov	d2, x9
	fmov	d3, d2
	b	LBB0_59
LBB0_58:                                ; %L1271
	add	x9, x10, x8
	ldur	q5, [x9, #-16]
	fmul	d2, d4, d5
	fmls	d2, d3, v5.d[1]
	fmul	d4, d4, v5.d[1]
	fmadd	d3, d3, d5, d4
LBB0_59:                                ; %L1290
	ldp	d5, d4, [x0]
	fmsub	d2, d4, d0, d2
	fmadd	d2, d5, d1, d2
	fmadd	d1, d4, d1, d3
	fmadd	d0, d5, d0, d1
	mov	v2.d[1], v0.d[0]
	add	x8, x10, x8
	stur	q2, [x8, #-16]
	b	LBB0_109
LBB0_60:                                ; %L44.preheader.preheader
	mov	w11, #16                        ; =0x10
	movi	v0.2d, #0000000000000000
	mov	x13, x10
LBB0_61:                                ; %L44.preheader
                                        ; =>This Inner Loop Header: Depth=1
	stp	q0, q0, [x13, #224]
	stp	q0, q0, [x13, #192]
	stp	q0, q0, [x13, #160]
	stp	q0, q0, [x13, #128]
	stp	q0, q0, [x13, #96]
	stp	q0, q0, [x13, #64]
	stp	q0, q0, [x13, #32]
	stp	q0, q0, [x13], #256
	add	x11, x11, #16
	cmp	x11, x5
	b.le	LBB0_61
; %bb.62:                               ; %L72.preheader.loopexit
	sub	x11, x11, #15
LBB0_63:                                ; %L72.preheader
	add	x13, x11, #7
	cmp	x13, x5
	b.le	LBB0_65
; %bb.64:
	mov	x13, x11
	b	LBB0_67
LBB0_65:                                ; %L77.lr.ph
	add	x13, x10, x11, lsl #4
	sub	x14, x13, #16
	movi	v0.2d, #0000000000000000
LBB0_66:                                ; %L77
                                        ; =>This Inner Loop Header: Depth=1
	stp	q0, q0, [x14, #96]
	stp	q0, q0, [x14, #64]
	stp	q0, q0, [x14, #32]
	add	x13, x11, #8
	add	x15, x11, #15
	stp	q0, q0, [x14], #128
	mov	x11, x13
	cmp	x15, x5
	b.le	LBB0_66
LBB0_67:                                ; %L90
	add	x11, x5, #1
	sub	x14, x11, x13
	cmp	x14, #4
	b.lt	LBB0_69
; %bb.68:                               ; %L94
	add	x14, x10, x13, lsl #4
	movi	v0.2d, #0000000000000000
	stp	q0, q0, [x14, #16]
	stp	q0, q0, [x14, #-16]
	sub	x14, x5, x13
	add	x13, x13, #4
	sub	x14, x14, #3
LBB0_69:                                ; %L106
	cmp	x14, #2
	b.lt	LBB0_71
; %bb.70:                               ; %L111
	add	x14, x10, x13, lsl #4
	movi	v0.2d, #0000000000000000
	stp	q0, q0, [x14, #-16]
	add	x13, x13, #2
LBB0_71:                                ; %L123
	mov	x14, #9223372036854775806       ; =0x7ffffffffffffffe
	sub	x15, x5, x13
	cmp	x15, x14
	b.hi	LBB0_73
; %bb.72:                               ; %L128
	add	x13, x10, x13, lsl #4
	stp	xzr, xzr, [x13, #-16]
LBB0_73:                                ; %L134
	cmp	x6, #2
	b.ge	LBB0_78
; %bb.74:
	mov	w2, #1                          ; =0x1
LBB0_75:                                ; %L315.preheader
	cmp	x2, x6
	b.le	LBB0_87
LBB0_76:                                ; %L440.preheader
	cmp	x5, #16
	b.ge	LBB0_96
; %bb.77:
	mov	w9, #1                          ; =0x1
	b	LBB0_99
LBB0_78:                                ; %L140.lr.ph
	sub	x13, x10, #16
	lsl	x14, x8, #4
	lsl	x15, x8, #5
	add	x16, x14, x9
	sub	x16, x16, #16
	mov	w1, #1                          ; =0x1
	mov	x17, x9
	b	LBB0_80
LBB0_79:                                ; %L313
                                        ;   in Loop: Header=BB0_80 Depth=1
	add	x2, x1, #2
	add	x3, x1, #3
	add	x17, x17, x15
	add	x16, x16, x15
	mov	x1, x2
	cmp	x3, x6
	b.gt	LBB0_75
LBB0_80:                                ; %L140
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_83 Depth 2
                                        ;     Child Loop BB0_86 Depth 2
	add	x2, x12, x1, lsl #4
	cmp	x5, #8
	b.ge	LBB0_82
; %bb.81:                               ;   in Loop: Header=BB0_80 Depth=1
	mov	w3, #1                          ; =0x1
	cmp	x3, x5
	b.gt	LBB0_79
	b	LBB0_85
LBB0_82:                                ; %pass27.1.preheader
                                        ;   in Loop: Header=BB0_80 Depth=1
	ldp	d0, d1, [x2, #-16]
	mov	x3, x10
	mov	x7, x17
	mov	w4, #8                          ; =0x8
	ldp	d2, d3, [x2]
LBB0_83:                                ; %pass27.1
                                        ;   Parent Loop BB0_80 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	mov	x22, x7
	ld2	{ v26.2d, v27.2d }, [x22], x14
	add	x19, x7, #32
	ld2	{ v24.2d, v25.2d }, [x19]
	add	x19, x7, #64
	ld2	{ v20.2d, v21.2d }, [x19]
	add	x19, x7, #96
	ld2	{ v22.2d, v23.2d }, [x19]
	mov	x19, x3
	ld2	{ v6.2d, v7.2d }, [x19], #32
	ld2	{ v4.2d, v5.2d }, [x19]
	add	x20, x3, #64
	ld2	{ v16.2d, v17.2d }, [x20]
	add	x21, x3, #96
	ld2	{ v18.2d, v19.2d }, [x21]
	fmla	v4.2d, v24.2d, v0.d[0]
	fmla	v6.2d, v26.2d, v0.d[0]
	fmls	v4.2d, v25.2d, v1.d[0]
	fmls	v6.2d, v27.2d, v1.d[0]
	fmla	v7.2d, v26.2d, v1.d[0]
	fmla	v7.2d, v27.2d, v0.d[0]
	add	x23, x22, #64
	add	x24, x22, #96
	ld2	{ v26.2d, v27.2d }, [x22], #32
	fmla	v5.2d, v24.2d, v1.d[0]
	fmla	v5.2d, v25.2d, v0.d[0]
	ld2	{ v24.2d, v25.2d }, [x22]
	fmla	v16.2d, v20.2d, v0.d[0]
	fmla	v18.2d, v22.2d, v0.d[0]
	fmls	v18.2d, v23.2d, v1.d[0]
	fmls	v16.2d, v21.2d, v1.d[0]
	fmla	v19.2d, v22.2d, v1.d[0]
	fmla	v17.2d, v20.2d, v1.d[0]
	fmla	v17.2d, v21.2d, v0.d[0]
	fmla	v19.2d, v23.2d, v0.d[0]
	ld2	{ v20.2d, v21.2d }, [x23]
	ld2	{ v22.2d, v23.2d }, [x24]
	fmla	v6.2d, v26.2d, v2.d[0]
	fmla	v4.2d, v24.2d, v2.d[0]
	fmla	v16.2d, v20.2d, v2.d[0]
	fmla	v18.2d, v22.2d, v2.d[0]
	fmls	v18.2d, v23.2d, v3.d[0]
	fmls	v16.2d, v21.2d, v3.d[0]
	fmls	v4.2d, v25.2d, v3.d[0]
	fmls	v6.2d, v27.2d, v3.d[0]
	fmla	v7.2d, v26.2d, v3.d[0]
	fmla	v7.2d, v27.2d, v2.d[0]
	st2	{ v6.2d, v7.2d }, [x3]
	fmla	v5.2d, v24.2d, v3.d[0]
	fmla	v5.2d, v25.2d, v2.d[0]
	st2	{ v4.2d, v5.2d }, [x19]
	fmla	v17.2d, v20.2d, v3.d[0]
	fmla	v17.2d, v21.2d, v2.d[0]
	st2	{ v16.2d, v17.2d }, [x20]
	fmla	v19.2d, v22.2d, v3.d[0]
	fmla	v19.2d, v23.2d, v2.d[0]
	st2	{ v18.2d, v19.2d }, [x21]
	add	x4, x4, #8
	add	x7, x7, #128
	add	x3, x3, #128
	cmp	x4, x5
	b.le	LBB0_83
; %bb.84:                               ; %L236.preheader.loopexit
                                        ;   in Loop: Header=BB0_80 Depth=1
	sub	x3, x4, #7
	cmp	x3, x5
	b.gt	LBB0_79
LBB0_85:                                ; %L309.preheader
                                        ;   in Loop: Header=BB0_80 Depth=1
	lsl	x4, x3, #4
LBB0_86:                                ; %L309
                                        ;   Parent Loop BB0_80 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	add	x7, x16, x4
	add	x19, x17, x4
	ldp	d1, d0, [x7]
	ldp	d3, d2, [x19, #-16]
	lsl	x7, x3, #4
	ldp	q5, q4, [x2, #-16]
	fneg	d6, d2
	ext	v7.16b, v5.16b, v5.16b, #8
	ldr	q16, [x13, x7]
	mov	v6.d[1], v2.d[0]
	fneg	d2, d0
	fmla	v16.2d, v5.2d, v3.d[0]
	fmla	v16.2d, v7.2d, v6.2d
	fmla	v16.2d, v4.2d, v1.d[0]
	mov	v2.d[1], v0.d[0]
	ext	v0.16b, v4.16b, v4.16b, #8
	fmla	v16.2d, v0.2d, v2.2d
	str	q16, [x13, x7]
	add	x3, x3, #1
	add	x4, x4, #16
	cmp	x3, x5
	b.le	LBB0_86
	b	LBB0_79
LBB0_87:                                ; %L318.lr.ph
	sub	x13, x2, #1
	mul	x13, x8, x13
	add	x9, x9, x13, lsl #4
	lsl	x8, x8, #4
	sub	x13, x10, #16
	b	LBB0_89
LBB0_88:                                ; %L437
                                        ;   in Loop: Header=BB0_89 Depth=1
	add	x2, x2, #1
	add	x9, x9, x8
	cmp	x2, x6
	b.gt	LBB0_76
LBB0_89:                                ; %L318
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_92 Depth 2
                                        ;     Child Loop BB0_95 Depth 2
	add	x14, x12, x2, lsl #4
	cmp	x5, #8
	b.ge	LBB0_91
; %bb.90:                               ;   in Loop: Header=BB0_89 Depth=1
	mov	w15, #1                         ; =0x1
	cmp	x15, x5
	b.gt	LBB0_88
	b	LBB0_94
LBB0_91:                                ; %L333.lr.ph
                                        ;   in Loop: Header=BB0_89 Depth=1
	ldp	d0, d1, [x14, #-16]
	mov	x15, x10
	mov	x17, x9
	mov	w16, #8                         ; =0x8
LBB0_92:                                ; %L333
                                        ;   Parent Loop BB0_89 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	mov	x1, x15
	ld2	{ v4.2d, v5.2d }, [x1], #32
	ld2	{ v2.2d, v3.2d }, [x1]
	add	x3, x15, #64
	ld2	{ v6.2d, v7.2d }, [x3]
	add	x4, x15, #96
	ld2	{ v16.2d, v17.2d }, [x4]
	mov	x7, x17
	ld2	{ v18.2d, v19.2d }, [x7], #32
	ld2	{ v20.2d, v21.2d }, [x7]
	add	x7, x17, #64
	ld2	{ v22.2d, v23.2d }, [x7]
	add	x7, x17, #96
	ld2	{ v24.2d, v25.2d }, [x7]
	fmla	v4.2d, v18.2d, v0.d[0]
	fmla	v2.2d, v20.2d, v0.d[0]
	fmla	v6.2d, v22.2d, v0.d[0]
	fmla	v16.2d, v24.2d, v0.d[0]
	fmls	v16.2d, v25.2d, v1.d[0]
	fmls	v6.2d, v23.2d, v1.d[0]
	fmls	v2.2d, v21.2d, v1.d[0]
	fmls	v4.2d, v19.2d, v1.d[0]
	fmla	v5.2d, v18.2d, v1.d[0]
	fmla	v5.2d, v19.2d, v0.d[0]
	st2	{ v4.2d, v5.2d }, [x15]
	fmla	v3.2d, v20.2d, v1.d[0]
	fmla	v3.2d, v21.2d, v0.d[0]
	st2	{ v2.2d, v3.2d }, [x1]
	fmla	v7.2d, v22.2d, v1.d[0]
	fmla	v7.2d, v23.2d, v0.d[0]
	st2	{ v6.2d, v7.2d }, [x3]
	fmla	v17.2d, v24.2d, v1.d[0]
	fmla	v17.2d, v25.2d, v0.d[0]
	st2	{ v16.2d, v17.2d }, [x4]
	add	x16, x16, #8
	add	x17, x17, #128
	add	x15, x15, #128
	cmp	x16, x5
	b.le	LBB0_92
; %bb.93:                               ; %L374.preheader.loopexit
                                        ;   in Loop: Header=BB0_89 Depth=1
	sub	x15, x16, #7
	cmp	x15, x5
	b.gt	LBB0_88
LBB0_94:                                ; %L431.lr.ph
                                        ;   in Loop: Header=BB0_89 Depth=1
	lsl	x16, x15, #4
LBB0_95:                                ; %L431
                                        ;   Parent Loop BB0_89 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	add	x17, x13, x16
	add	x1, x9, x16
	ldp	d0, d1, [x1, #-16]
	ldp	d2, d3, [x14, #-16]
	ldp	d5, d4, [x17]
	fmadd	d5, d0, d2, d5
	fmsub	d5, d1, d3, d5
	fmadd	d0, d0, d3, d4
	fmadd	d0, d1, d2, d0
	stp	d5, d0, [x17]
	add	x15, x15, #1
	add	x16, x16, #16
	cmp	x15, x5
	b.le	LBB0_95
	b	LBB0_88
LBB0_96:                                ; %L446.preheader.lr.ph
	add	x9, x10, #128
	mov	w8, #16                         ; =0x10
LBB0_97:                                ; %L446.preheader
                                        ; =>This Inner Loop Header: Depth=1
	ldp	d1, d0, [x0]
	dup	v2.2d, v0.d[0]
	sub	x12, x9, #128
	ld2	{ v3.2d, v4.2d }, [x12]
	fneg	v2.2d, v2.2d
	sub	x13, x9, #96
	ld2	{ v5.2d, v6.2d }, [x13]
	sub	x14, x9, #64
	ld2	{ v16.2d, v17.2d }, [x14]
	sub	x15, x9, #32
	ld2	{ v18.2d, v19.2d }, [x15]
	fmul	v20.2d, v4.2d, v2.2d
	fmul	v22.2d, v6.2d, v2.2d
	fmul	v24.2d, v17.2d, v2.2d
	fmul	v26.2d, v19.2d, v2.2d
	fmla	v26.2d, v18.2d, v1.d[0]
	fmla	v24.2d, v16.2d, v1.d[0]
	fmla	v22.2d, v5.2d, v1.d[0]
	fmla	v20.2d, v3.2d, v1.d[0]
	fmul	v21.2d, v3.2d, v0.d[0]
	fmla	v21.2d, v4.2d, v1.d[0]
	st2	{ v20.2d, v21.2d }, [x12]
	fmul	v23.2d, v5.2d, v0.d[0]
	fmla	v23.2d, v6.2d, v1.d[0]
	st2	{ v22.2d, v23.2d }, [x13]
	fmul	v25.2d, v16.2d, v0.d[0]
	fmla	v25.2d, v17.2d, v1.d[0]
	st2	{ v24.2d, v25.2d }, [x14]
	fmul	v27.2d, v18.2d, v0.d[0]
	fmla	v27.2d, v19.2d, v1.d[0]
	st2	{ v26.2d, v27.2d }, [x15]
	mov	x12, x9
	ld2	{ v3.2d, v4.2d }, [x12], #32
	ld2	{ v5.2d, v6.2d }, [x12]
	add	x13, x9, #64
	ld2	{ v16.2d, v17.2d }, [x13]
	add	x14, x9, #96
	ld2	{ v18.2d, v19.2d }, [x14]
	fmul	v20.2d, v4.2d, v2.2d
	fmul	v22.2d, v6.2d, v2.2d
	fmul	v24.2d, v17.2d, v2.2d
	fmul	v26.2d, v19.2d, v2.2d
	fmla	v26.2d, v18.2d, v1.d[0]
	fmla	v24.2d, v16.2d, v1.d[0]
	fmla	v22.2d, v5.2d, v1.d[0]
	fmla	v20.2d, v3.2d, v1.d[0]
	fmul	v21.2d, v3.2d, v0.d[0]
	fmla	v21.2d, v4.2d, v1.d[0]
	st2	{ v20.2d, v21.2d }, [x9]
	fmul	v23.2d, v5.2d, v0.d[0]
	fmla	v23.2d, v6.2d, v1.d[0]
	st2	{ v22.2d, v23.2d }, [x12]
	fmul	v25.2d, v16.2d, v0.d[0]
	fmla	v25.2d, v17.2d, v1.d[0]
	st2	{ v24.2d, v25.2d }, [x13]
	fmul	v27.2d, v18.2d, v0.d[0]
	fmla	v27.2d, v19.2d, v1.d[0]
	st2	{ v26.2d, v27.2d }, [x14]
	add	x8, x8, #16
	add	x9, x9, #256
	cmp	x8, x5
	b.le	LBB0_97
; %bb.98:                               ; %L492.preheader.loopexit
	sub	x9, x8, #15
LBB0_99:                                ; %L492.preheader
	add	x8, x9, #7
	cmp	x8, x5
	b.le	LBB0_101
; %bb.100:
	mov	x8, x9
	b	LBB0_103
LBB0_101:                               ; %L497.lr.ph
	ldp	d0, d1, [x0]
	dup	v2.2d, v1.d[0]
	fneg	v2.2d, v2.2d
	add	x8, x10, x9, lsl #4
	sub	x12, x8, #16
LBB0_102:                               ; %L497
                                        ; =>This Inner Loop Header: Depth=1
	mov	x8, x12
	ld2	{ v3.2d, v4.2d }, [x8], #32
	ld2	{ v5.2d, v6.2d }, [x8]
	add	x13, x12, #64
	ld2	{ v16.2d, v17.2d }, [x13]
	add	x14, x12, #96
	ld2	{ v18.2d, v19.2d }, [x14]
	fmul	v20.2d, v4.2d, v2.2d
	fmul	v22.2d, v6.2d, v2.2d
	fmul	v24.2d, v17.2d, v2.2d
	fmul	v26.2d, v19.2d, v2.2d
	fmla	v26.2d, v18.2d, v0.d[0]
	fmla	v24.2d, v16.2d, v0.d[0]
	fmla	v22.2d, v5.2d, v0.d[0]
	fmla	v20.2d, v3.2d, v0.d[0]
	fmul	v21.2d, v3.2d, v1.d[0]
	fmla	v21.2d, v4.2d, v0.d[0]
	st2	{ v20.2d, v21.2d }, [x12]
	fmul	v23.2d, v5.2d, v1.d[0]
	fmla	v23.2d, v6.2d, v0.d[0]
	st2	{ v22.2d, v23.2d }, [x8]
	fmul	v25.2d, v16.2d, v1.d[0]
	fmla	v25.2d, v17.2d, v0.d[0]
	st2	{ v24.2d, v25.2d }, [x13]
	fmul	v27.2d, v18.2d, v1.d[0]
	fmla	v27.2d, v19.2d, v0.d[0]
	st2	{ v26.2d, v27.2d }, [x14]
	add	x8, x9, #8
	add	x13, x9, #15
	add	x12, x12, #128
	mov	x9, x8
	cmp	x13, x5
	b.le	LBB0_102
LBB0_103:                               ; %L528
	sub	x9, x11, x8
	cmp	x9, #4
	b.lt	LBB0_105
; %bb.104:                              ; %L532
	add	x9, x10, x8, lsl #4
	sub	x11, x9, #16
	ld2	{ v0.2d, v1.2d }, [x11]
	add	x9, x9, #16
	ld2	{ v2.2d, v3.2d }, [x9]
	ldp	d6, d4, [x0]
	dup	v5.2d, v4.d[0]
	fneg	v5.2d, v5.2d
	fmul	v16.2d, v1.2d, v5.2d
	fmul	v18.2d, v3.2d, v5.2d
	fmla	v18.2d, v2.2d, v6.d[0]
	fmla	v16.2d, v0.2d, v6.d[0]
	fmul	v17.2d, v0.2d, v4.d[0]
	fmla	v17.2d, v1.2d, v6.d[0]
	st2	{ v16.2d, v17.2d }, [x11]
	fmul	v19.2d, v2.2d, v4.d[0]
	fmla	v19.2d, v3.2d, v6.d[0]
	st2	{ v18.2d, v19.2d }, [x9]
	sub	x9, x5, x8
	add	x8, x8, #4
	sub	x9, x9, #3
LBB0_105:                               ; %L562
	cmp	x9, #2
	b.lt	LBB0_107
; %bb.106:                              ; %L567
	add	x9, x10, x8, lsl #4
	sub	x9, x9, #16
	ld2	{ v0.2d, v1.2d }, [x9]
	ldr	q2, [x0]
	mov	x11, v2.d[1]
	fmov	d3, x11
	dup	v4.2d, v3.d[0]
	fneg	v4.2d, v4.2d
	fmul	v4.2d, v1.2d, v4.2d
	fmla	v4.2d, v0.2d, v2.d[0]
	fmul	v5.2d, v0.2d, v3.d[0]
	fmla	v5.2d, v1.2d, v2.d[0]
	st2	{ v4.2d, v5.2d }, [x9]
	add	x8, x8, #2
LBB0_107:                               ; %L597
	mov	x9, #9223372036854775806        ; =0x7ffffffffffffffe
	sub	x11, x5, x8
	cmp	x11, x9
	b.hi	LBB0_109
; %bb.108:                              ; %L650
	add	x8, x10, x8, lsl #4
	ldr	d0, [x0, #8]
	fneg	d1, d0
	ldr	q2, [x0]
	ldur	q3, [x8, #-16]
	mov	v0.d[1], v1.d[0]
	fmul	v0.2d, v3.2d, v0.2d
	ext	v0.16b, v0.16b, v0.16b, #8
	fmla	v0.2d, v3.2d, v2.d[0]
	stur	q0, [x8, #-16]
LBB0_109:                               ; %L1319
	ldp	x29, x30, [sp, #384]            ; 16-byte Folded Reload
	ldp	x20, x19, [sp, #368]            ; 16-byte Folded Reload
	ldp	x22, x21, [sp, #352]            ; 16-byte Folded Reload
	ldp	x24, x23, [sp, #336]            ; 16-byte Folded Reload
	ldp	x28, x27, [sp, #320]            ; 16-byte Folded Reload
	ldp	d9, d8, [sp, #304]              ; 16-byte Folded Reload
	ldp	d11, d10, [sp, #288]            ; 16-byte Folded Reload
	ldp	d13, d12, [sp, #272]            ; 16-byte Folded Reload
	ldp	d15, d14, [sp, #256]            ; 16-byte Folded Reload
	add	sp, sp, #400
	ret
LBB0_110:                               ; %L4
Lloh0:
	adrp	x0, "l_jl_sym#gemv!#6558.jit"@PAGE
Lloh1:
	add	x0, x0, "l_jl_sym#gemv!#6558.jit"@PAGEOFF
	mov	x1, x5
	bl	_j_throw_vectorized_length_6557
LBB0_111:                               ; %L9
Lloh2:
	adrp	x0, "l_jl_sym#gemv!#6558.jit"@PAGE
Lloh3:
	add	x0, x0, "l_jl_sym#gemv!#6558.jit"@PAGEOFF
	mov	x1, x6
	bl	_j_throw_vectorized_length_6557
	.loh AdrpAdd	Lloh0, Lloh1
	.loh AdrpAdd	Lloh2, Lloh3
                                        ; -- End function
	.section	__TEXT,__literal16,16byte_literals
	.p2align	3, 0x0                          ; @"_j_const#1"
"l__j_const#1":
	.space	16

.set "l_jl_sym#gemv!#6558.jit", 4379089112
.set "l_+Core.Tuple#6389.jit", 4575975376
.subsections_via_symbols
