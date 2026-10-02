	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	"_julia_gemv_kernel!_5158"      ; -- Begin function julia_gemv_kernel!_5158
	.p2align	2
"_julia_gemv_kernel!_5158":             ; @"julia_gemv_kernel!_5158"
; Function Signature: gemv_kernel!(InnerBLAS.Vectorized{8, 1}, InnerBLAS.UnitStride, InnerBLAS.NoTrans, Base.Complex{Float64}, Array{Base.Complex{Float64}, 2}, Array{Base.Complex{Float64}, 1}, Base.Complex{Float64}, Array{Base.Complex{Float64}, 1}, Int64, Int64, Nothing)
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
	stp	d15, d14, [sp, #-96]!           ; 16-byte Folded Spill
	stp	d13, d12, [sp, #16]             ; 16-byte Folded Spill
	stp	d11, d10, [sp, #32]             ; 16-byte Folded Spill
	stp	d9, d8, [sp, #48]               ; 16-byte Folded Spill
	stp	x20, x19, [sp, #64]             ; 16-byte Folded Spill
	stp	x29, x30, [sp, #80]             ; 16-byte Folded Spill
	mov	x8, #4611686018427387904        ; =0x4000000000000000
	cmp	x5, x8
	b.ge	LBB0_97
; %bb.1:                                ; %L6
	cmp	x6, x8
	b.ge	LBB0_98
; %bb.2:                                ; %L11
	ldr	x8, [x1]
	ldr	x9, [x1, #16]
	mul	x10, x5, x6
	lsl	x10, x10, #4
	cmp	x10, #256, lsl #12              ; =1048576
	b.ge	LBB0_9
LBB0_3:                                 ; %L580
	ldr	x11, [x2]
	ldr	x10, [x4]
	cmp	x5, #8
	b.ge	LBB0_13
; %bb.4:
	mov	w12, #1                         ; =0x1
LBB0_5:                                 ; %L708
	add	x13, x12, #3
	cmp	x13, x5
	b.gt	LBB0_27
; %bb.6:                                ; %L712
	cmp	x6, #1
	b.lt	LBB0_22
; %bb.7:                                ; %L730.preheader
	bic	x13, x6, x6, asr #63
	add	x14, x8, x12, lsl #4
	sub	x14, x14, #16
	lsl	x15, x9, #4
	add	x16, x11, #8
	movi	v0.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
LBB0_8:                                 ; %L730
                                        ; =>This Inner Loop Header: Depth=1
	ldp	d4, d5, [x16, #-8]
	add	x17, x14, #32
	ld2	{ v6.2d, v7.2d }, [x14], x15
	ld2	{ v16.2d, v17.2d }, [x17]
	fmla	v3.2d, v16.2d, v4.d[0]
	fmla	v1.2d, v6.2d, v4.d[0]
	fmls	v1.2d, v7.2d, v5.d[0]
	fmls	v3.2d, v17.2d, v5.d[0]
	fmla	v2.2d, v16.2d, v5.d[0]
	fmla	v0.2d, v6.2d, v5.d[0]
	fmla	v0.2d, v7.2d, v4.d[0]
	fmla	v2.2d, v17.2d, v4.d[0]
	add	x16, x16, #16
	subs	x13, x13, #1
	b.ne	LBB0_8
	b	LBB0_23
LBB0_9:                                 ; %L23
	ldr	d0, [x3]
	fcmp	d0, #0.0
	b.ne	LBB0_3
; %bb.10:                               ; %L23
	ldr	d0, [x3, #8]
	fcmp	d0, #0.0
	b.ne	LBB0_3
; %bb.11:                               ; %L29
	ldr	x12, [x2]
	ldr	x10, [x4]
	cmp	x5, #8
	b.ge	LBB0_47
; %bb.12:
	mov	w11, #1                         ; =0x1
	b	LBB0_50
LBB0_13:                                ; %L596.lr.ph
	bic	x13, x6, x6, asr #63
	ldp	d0, d1, [x3]
	fcmp	d0, #0.0
	cset	w12, ne
	fcmp	d1, #0.0
	csinc	w14, w12, wzr, eq
	sub	x15, x10, #16
	dup	v2.2d, v1.d[0]
	fneg	v2.2d, v2.2d
	ldp	d3, d4, [x0]
	dup	v5.2d, v4.d[0]
	fneg	v5.2d, v5.2d
	lsl	x16, x9, #4
	add	x17, x11, #8
	mov	w1, #1                          ; =0x1
	mov	x12, #-9223372036854775808      ; =0x8000000000000000
	dup	v6.2d, x12
	mov	x2, x8
	b	LBB0_16
LBB0_14:                                ; %L665
                                        ;   in Loop: Header=BB0_16 Depth=1
	add	x4, x15, x12
	mov	x7, x4
	ld2	{ v8.2d, v9.2d }, [x7], #32
	ld2	{ v10.2d, v11.2d }, [x7]
	add	x7, x4, #64
	ld2	{ v12.2d, v13.2d }, [x7]
	add	x4, x4, #96
	ld2	{ v14.2d, v15.2d }, [x4]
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
LBB0_15:                                ; %L684
                                        ;   in Loop: Header=BB0_16 Depth=1
	fmla	v29.2d, v17.2d, v5.2d
	fmla	v27.2d, v18.2d, v5.2d
	fmla	v27.2d, v21.2d, v3.d[0]
	fmla	v29.2d, v22.2d, v3.d[0]
	fmla	v30.2d, v22.2d, v4.d[0]
	fmla	v30.2d, v17.2d, v3.d[0]
	add	x12, x15, x12
	mov	x4, x12
	st2	{ v29.2d, v30.2d }, [x4], #32
	fmla	v28.2d, v21.2d, v4.d[0]
	fmla	v28.2d, v18.2d, v3.d[0]
	st2	{ v27.2d, v28.2d }, [x4]
	add	x4, x12, #64
	add	x12, x12, #96
	fmla	v25.2d, v16.2d, v5.2d
	fmla	v23.2d, v7.2d, v5.2d
	fmla	v23.2d, v20.2d, v3.d[0]
	fmla	v25.2d, v19.2d, v3.d[0]
	fmla	v26.2d, v19.2d, v4.d[0]
	fmla	v26.2d, v16.2d, v3.d[0]
	st2	{ v25.2d, v26.2d }, [x4]
	fmla	v24.2d, v20.2d, v4.d[0]
	fmla	v24.2d, v7.2d, v3.d[0]
	st2	{ v23.2d, v24.2d }, [x12]
	add	x12, x1, #8
	add	x4, x1, #15
	add	x2, x2, #128
	mov	x1, x12
	cmp	x4, x5
	b.gt	LBB0_5
LBB0_16:                                ; %L596
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_18 Depth 2
	movi	v17.2d, #0000000000000000
	cmp	x6, #1
	b.lt	LBB0_20
; %bb.17:                               ; %L614.preheader
                                        ;   in Loop: Header=BB0_16 Depth=1
	mov	x12, x17
	movi	v18.2d, #0000000000000000
	mov	x19, x2
	mov	x4, x13
	movi	v16.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v22.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	mov	x7, x2
	movi	v20.2d, #0000000000000000
LBB0_18:                                ; %L614
                                        ;   Parent Loop BB0_16 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	ldp	d23, d24, [x12, #-8]
	ld2	{ v25.2d, v26.2d }, [x7], x16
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
	add	x12, x12, #16
	mov	x19, x7
	subs	x4, x4, #1
	b.ne	LBB0_18
; %bb.19:                               ; %L652
                                        ;   in Loop: Header=BB0_16 Depth=1
	lsl	x12, x1, #4
	cbnz	w14, LBB0_14
	b	LBB0_21
LBB0_20:                                ;   in Loop: Header=BB0_16 Depth=1
	movi	v18.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v22.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	lsl	x12, x1, #4
	cbnz	w14, LBB0_14
LBB0_21:                                ;   in Loop: Header=BB0_16 Depth=1
	mov	v29.16b, v6.16b
	mov	v27.16b, v6.16b
	mov	v25.16b, v6.16b
	mov	v23.16b, v6.16b
	mov	v30.16b, v6.16b
	mov	v28.16b, v6.16b
	mov	v26.16b, v6.16b
	mov	v24.16b, v6.16b
	b	LBB0_15
LBB0_22:
	movi	v0.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
LBB0_23:                                ; %L768
	ldp	d17, d16, [x3]
	lsl	x13, x12, #4
	fcmp	d17, #0.0
	b.ne	LBB0_25
; %bb.24:                               ; %L768
	mov	x14, #-9223372036854775808      ; =0x8000000000000000
	dup	v4.2d, x14
	fcmp	d16, #0.0
	mov	v6.16b, v4.16b
	mov	v5.16b, v4.16b
	mov	v7.16b, v4.16b
	b.eq	LBB0_26
LBB0_25:                                ; %L781
	add	x14, x10, x13
	sub	x15, x14, #16
	ld2	{ v18.2d, v19.2d }, [x15]
	add	x14, x14, #16
	ld2	{ v20.2d, v21.2d }, [x14]
	fmul	v4.2d, v18.2d, v17.d[0]
	fmul	v6.2d, v20.2d, v17.d[0]
	fmls	v6.2d, v21.2d, v16.d[0]
	fmls	v4.2d, v19.2d, v16.d[0]
	fmul	v5.2d, v19.2d, v17.d[0]
	fmul	v7.2d, v21.2d, v17.d[0]
	fmla	v7.2d, v20.2d, v16.d[0]
	fmla	v5.2d, v18.2d, v16.d[0]
LBB0_26:                                ; %L800
	ldp	d16, d17, [x0]
	fmls	v4.2d, v0.2d, v17.d[0]
	fmls	v6.2d, v2.2d, v17.d[0]
	fmla	v6.2d, v3.2d, v16.d[0]
	fmla	v7.2d, v3.2d, v17.d[0]
	fmla	v7.2d, v2.2d, v16.d[0]
	fmla	v4.2d, v1.2d, v16.d[0]
	fmla	v5.2d, v1.2d, v17.d[0]
	fmla	v5.2d, v0.2d, v16.d[0]
	add	x13, x10, x13
	sub	x14, x13, #16
	st2	{ v4.2d, v5.2d }, [x14]
	add	x13, x13, #16
	st2	{ v6.2d, v7.2d }, [x13]
	add	x12, x12, #4
LBB0_27:                                ; %L823
	add	x13, x12, #1
	cmp	x13, x5
	b.gt	LBB0_37
; %bb.28:                               ; %L828
	cmp	x6, #1
	b.lt	LBB0_31
; %bb.29:                               ; %L846.preheader
	bic	x13, x6, x6, asr #63
	add	x14, x8, x12, lsl #4
	sub	x14, x14, #16
	lsl	x15, x9, #4
	add	x16, x11, #8
	movi	v0.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
LBB0_30:                                ; %L846
                                        ; =>This Inner Loop Header: Depth=1
	ldp	d2, d3, [x16, #-8]
	ld2	{ v4.2d, v5.2d }, [x14], x15
	fmla	v1.2d, v4.2d, v2.d[0]
	fmls	v1.2d, v5.2d, v3.d[0]
	fmla	v0.2d, v4.2d, v3.d[0]
	fmla	v0.2d, v5.2d, v2.d[0]
	add	x16, x16, #16
	subs	x13, x13, #1
	b.ne	LBB0_30
	b	LBB0_32
LBB0_31:
	movi	v0.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
LBB0_32:                                ; %L884
	ldp	d5, d4, [x3]
	lsl	x13, x12, #4
	fcmp	d5, #0.0
	b.ne	LBB0_35
; %bb.33:                               ; %L884
	fcmp	d4, #0.0
	b.ne	LBB0_35
; %bb.34:
	mov	x14, #-9223372036854775808      ; =0x8000000000000000
	dup	v2.2d, x14
	mov	v3.16b, v2.16b
	b	LBB0_36
LBB0_35:                                ; %L897
	add	x14, x10, x13
	sub	x14, x14, #16
	ld2	{ v6.2d, v7.2d }, [x14]
	fmul	v2.2d, v6.2d, v5.d[0]
	fmls	v2.2d, v7.2d, v4.d[0]
	fmul	v3.2d, v7.2d, v5.d[0]
	fmla	v3.2d, v6.2d, v4.d[0]
LBB0_36:                                ; %L916
	ldr	q4, [x0]
	mov	x14, v4.d[1]
	fmov	d5, x14
	fmls	v2.2d, v0.2d, v5.d[0]
	fmla	v2.2d, v1.2d, v4.d[0]
	fmla	v3.2d, v1.2d, v5.d[0]
	fmla	v3.2d, v0.2d, v4.d[0]
	add	x13, x10, x13
	sub	x13, x13, #16
	st2	{ v2.2d, v3.2d }, [x13]
	add	x12, x12, #2
LBB0_37:                                ; %L939
	cmp	x12, x5
	b.gt	LBB0_96
; %bb.38:                               ; %L944
	cmp	x6, #1
	b.lt	LBB0_41
; %bb.39:                               ; %L962.preheader
	bic	x13, x6, x6, asr #63
	add	x8, x8, x12, lsl #4
	sub	x8, x8, #16
	lsl	x9, x9, #4
	add	x11, x11, #8
	movi	d0, #0000000000000000
	movi	d1, #0000000000000000
LBB0_40:                                ; %L962
                                        ; =>This Inner Loop Header: Depth=1
	ldp	d2, d3, [x11, #-8]
	ldr	q4, [x8]
	fmadd	d1, d4, d2, d1
	fmls	d1, d3, v4.d[1]
	fmadd	d0, d4, d3, d0
	fmla	d0, d2, v4.d[1]
	add	x8, x8, x9
	add	x11, x11, #16
	subs	x13, x13, #1
	b.ne	LBB0_40
	b	LBB0_42
LBB0_41:
	movi	d0, #0000000000000000
	movi	d1, #0000000000000000
LBB0_42:                                ; %L1000
	ldp	d4, d3, [x3]
	lsl	x8, x12, #4
	fcmp	d4, #0.0
	b.ne	LBB0_45
; %bb.43:                               ; %L1000
	fcmp	d3, #0.0
	b.ne	LBB0_45
; %bb.44:
	mov	x9, #-9223372036854775808       ; =0x8000000000000000
	fmov	d2, x9
	fmov	d3, d2
	b	LBB0_46
LBB0_45:                                ; %L1013
	add	x9, x10, x8
	ldur	q5, [x9, #-16]
	fmul	d2, d4, d5
	fmls	d2, d3, v5.d[1]
	fmul	d4, d4, v5.d[1]
	fmadd	d3, d3, d5, d4
LBB0_46:                                ; %L1032
	ldp	d5, d4, [x0]
	fmsub	d2, d4, d0, d2
	fmadd	d2, d5, d1, d2
	fmadd	d1, d4, d1, d3
	fmadd	d0, d5, d0, d1
	mov	v2.d[1], v0.d[0]
	add	x8, x10, x8
	stur	q2, [x8, #-16]
	b	LBB0_96
LBB0_47:                                ; %L43.lr.ph
	mov	w11, #8                         ; =0x8
	movi	v0.2d, #0000000000000000
	mov	x13, x10
LBB0_48:                                ; %L43
                                        ; =>This Inner Loop Header: Depth=1
	stp	q0, q0, [x13, #96]
	stp	q0, q0, [x13, #64]
	stp	q0, q0, [x13, #32]
	add	x11, x11, #8
	stp	q0, q0, [x13], #128
	cmp	x11, x5
	b.le	LBB0_48
; %bb.49:                               ; %L57.preheader.loopexit
	sub	x11, x11, #7
LBB0_50:                                ; %L57.preheader
	add	x13, x11, #7
	cmp	x13, x5
	b.le	LBB0_52
; %bb.51:
	mov	x13, x11
	b	LBB0_54
LBB0_52:                                ; %L62.lr.ph
	add	x13, x10, x11, lsl #4
	sub	x14, x13, #16
	movi	v0.2d, #0000000000000000
LBB0_53:                                ; %L62
                                        ; =>This Inner Loop Header: Depth=1
	stp	q0, q0, [x14, #96]
	stp	q0, q0, [x14, #64]
	stp	q0, q0, [x14, #32]
	add	x13, x11, #8
	add	x15, x11, #15
	stp	q0, q0, [x14], #128
	mov	x11, x13
	cmp	x15, x5
	b.le	LBB0_53
LBB0_54:                                ; %L75
	add	x11, x5, #1
	sub	x14, x11, x13
	cmp	x14, #4
	b.lt	LBB0_56
; %bb.55:                               ; %L79
	add	x14, x10, x13, lsl #4
	movi	v0.2d, #0000000000000000
	stp	q0, q0, [x14, #16]
	stp	q0, q0, [x14, #-16]
	sub	x14, x5, x13
	add	x13, x13, #4
	sub	x14, x14, #3
LBB0_56:                                ; %L91
	cmp	x14, #2
	b.lt	LBB0_58
; %bb.57:                               ; %L96
	add	x14, x10, x13, lsl #4
	movi	v0.2d, #0000000000000000
	stp	q0, q0, [x14, #-16]
	add	x13, x13, #2
LBB0_58:                                ; %L108
	mov	x14, #9223372036854775806       ; =0x7ffffffffffffffe
	sub	x15, x5, x13
	cmp	x15, x14
	b.hi	LBB0_60
; %bb.59:                               ; %L113
	add	x13, x10, x13, lsl #4
	stp	xzr, xzr, [x13, #-16]
LBB0_60:                                ; %L119
	lsl	x13, x9, #4
	cmp	x6, #1
	b.lt	LBB0_70
; %bb.61:                               ; %L125.lr.ph
	sub	x15, x10, #16
	mov	w14, #1                         ; =0x1
	mov	x16, x8
	b	LBB0_63
LBB0_62:                                ; %L244
                                        ;   in Loop: Header=BB0_63 Depth=1
	add	x14, x14, #1
	add	x16, x16, x13
	cmp	x14, x6
	b.gt	LBB0_71
LBB0_63:                                ; %L125
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_66 Depth 2
                                        ;     Child Loop BB0_69 Depth 2
	add	x17, x12, x14, lsl #4
	cmp	x5, #8
	b.ge	LBB0_65
; %bb.64:                               ;   in Loop: Header=BB0_63 Depth=1
	mov	w1, #1                          ; =0x1
	cmp	x1, x5
	b.gt	LBB0_62
	b	LBB0_68
LBB0_65:                                ; %L140.lr.ph
                                        ;   in Loop: Header=BB0_63 Depth=1
	ldp	d0, d1, [x17, #-16]
	mov	x1, x10
	mov	x3, x16
	mov	w2, #8                          ; =0x8
LBB0_66:                                ; %L140
                                        ;   Parent Loop BB0_63 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	mov	x4, x1
	ld2	{ v4.2d, v5.2d }, [x4], #32
	ld2	{ v2.2d, v3.2d }, [x4]
	add	x7, x1, #64
	ld2	{ v6.2d, v7.2d }, [x7]
	add	x19, x1, #96
	ld2	{ v16.2d, v17.2d }, [x19]
	mov	x20, x3
	ld2	{ v18.2d, v19.2d }, [x20], #32
	ld2	{ v20.2d, v21.2d }, [x20]
	add	x20, x3, #64
	ld2	{ v22.2d, v23.2d }, [x20]
	add	x20, x3, #96
	ld2	{ v24.2d, v25.2d }, [x20]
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
	st2	{ v4.2d, v5.2d }, [x1]
	fmla	v3.2d, v20.2d, v1.d[0]
	fmla	v3.2d, v21.2d, v0.d[0]
	st2	{ v2.2d, v3.2d }, [x4]
	fmla	v7.2d, v22.2d, v1.d[0]
	fmla	v7.2d, v23.2d, v0.d[0]
	st2	{ v6.2d, v7.2d }, [x7]
	fmla	v17.2d, v24.2d, v1.d[0]
	fmla	v17.2d, v25.2d, v0.d[0]
	st2	{ v16.2d, v17.2d }, [x19]
	add	x2, x2, #8
	add	x3, x3, #128
	add	x1, x1, #128
	cmp	x2, x5
	b.le	LBB0_66
; %bb.67:                               ; %L181.preheader.loopexit
                                        ;   in Loop: Header=BB0_63 Depth=1
	sub	x1, x2, #7
	cmp	x1, x5
	b.gt	LBB0_62
LBB0_68:                                ; %L238.lr.ph
                                        ;   in Loop: Header=BB0_63 Depth=1
	lsl	x2, x1, #4
LBB0_69:                                ; %L238
                                        ;   Parent Loop BB0_63 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	add	x3, x15, x2
	add	x4, x16, x2
	ldp	d0, d1, [x4, #-16]
	ldp	d2, d3, [x17, #-16]
	ldp	d5, d4, [x3]
	fmadd	d5, d0, d2, d5
	fmsub	d5, d1, d3, d5
	fmadd	d0, d0, d3, d4
	fmadd	d0, d1, d2, d0
	stp	d5, d0, [x3]
	add	x1, x1, #1
	add	x2, x2, #16
	cmp	x1, x5
	b.le	LBB0_69
	b	LBB0_62
LBB0_70:
	mov	w14, #1                         ; =0x1
LBB0_71:                                ; %L246.preheader
	cmp	x14, x6
	b.le	LBB0_74
LBB0_72:                                ; %L371.preheader
	cmp	x5, #8
	b.ge	LBB0_83
; %bb.73:
	mov	w9, #1                          ; =0x1
	b	LBB0_86
LBB0_74:                                ; %L249.lr.ph
	sub	x15, x14, #1
	mul	x9, x9, x15
	add	x8, x8, x9, lsl #4
	sub	x9, x10, #16
	b	LBB0_76
LBB0_75:                                ; %L368
                                        ;   in Loop: Header=BB0_76 Depth=1
	add	x14, x14, #1
	add	x8, x8, x13
	cmp	x14, x6
	b.gt	LBB0_72
LBB0_76:                                ; %L249
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_79 Depth 2
                                        ;     Child Loop BB0_82 Depth 2
	add	x15, x12, x14, lsl #4
	cmp	x5, #8
	b.ge	LBB0_78
; %bb.77:                               ;   in Loop: Header=BB0_76 Depth=1
	mov	w16, #1                         ; =0x1
	cmp	x16, x5
	b.gt	LBB0_75
	b	LBB0_81
LBB0_78:                                ; %L264.lr.ph
                                        ;   in Loop: Header=BB0_76 Depth=1
	ldp	d0, d1, [x15, #-16]
	mov	x16, x10
	mov	x1, x8
	mov	w17, #8                         ; =0x8
LBB0_79:                                ; %L264
                                        ;   Parent Loop BB0_76 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	mov	x2, x16
	ld2	{ v4.2d, v5.2d }, [x2], #32
	ld2	{ v2.2d, v3.2d }, [x2]
	add	x3, x16, #64
	ld2	{ v6.2d, v7.2d }, [x3]
	add	x4, x16, #96
	ld2	{ v16.2d, v17.2d }, [x4]
	mov	x7, x1
	ld2	{ v18.2d, v19.2d }, [x7], #32
	ld2	{ v20.2d, v21.2d }, [x7]
	add	x7, x1, #64
	ld2	{ v22.2d, v23.2d }, [x7]
	add	x7, x1, #96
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
	st2	{ v4.2d, v5.2d }, [x16]
	fmla	v3.2d, v20.2d, v1.d[0]
	fmla	v3.2d, v21.2d, v0.d[0]
	st2	{ v2.2d, v3.2d }, [x2]
	fmla	v7.2d, v22.2d, v1.d[0]
	fmla	v7.2d, v23.2d, v0.d[0]
	st2	{ v6.2d, v7.2d }, [x3]
	fmla	v17.2d, v24.2d, v1.d[0]
	fmla	v17.2d, v25.2d, v0.d[0]
	st2	{ v16.2d, v17.2d }, [x4]
	add	x17, x17, #8
	add	x1, x1, #128
	add	x16, x16, #128
	cmp	x17, x5
	b.le	LBB0_79
; %bb.80:                               ; %L305.preheader.loopexit
                                        ;   in Loop: Header=BB0_76 Depth=1
	sub	x16, x17, #7
	cmp	x16, x5
	b.gt	LBB0_75
LBB0_81:                                ; %L362.lr.ph
                                        ;   in Loop: Header=BB0_76 Depth=1
	lsl	x17, x16, #4
LBB0_82:                                ; %L362
                                        ;   Parent Loop BB0_76 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	add	x1, x9, x17
	add	x2, x8, x17
	ldp	d0, d1, [x2, #-16]
	ldp	d2, d3, [x15, #-16]
	ldp	d5, d4, [x1]
	fmadd	d5, d0, d2, d5
	fmsub	d5, d1, d3, d5
	fmadd	d0, d0, d3, d4
	fmadd	d0, d1, d2, d0
	stp	d5, d0, [x1]
	add	x16, x16, #1
	add	x17, x17, #16
	cmp	x16, x5
	b.le	LBB0_82
	b	LBB0_75
LBB0_83:                                ; %L376.lr.ph
	ldp	d0, d1, [x0]
	dup	v2.2d, v1.d[0]
	fneg	v2.2d, v2.2d
	mov	w8, #8                          ; =0x8
	mov	x9, x10
LBB0_84:                                ; %L376
                                        ; =>This Inner Loop Header: Depth=1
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
	fmla	v26.2d, v18.2d, v0.d[0]
	fmla	v24.2d, v16.2d, v0.d[0]
	fmla	v22.2d, v5.2d, v0.d[0]
	fmla	v20.2d, v3.2d, v0.d[0]
	fmul	v21.2d, v3.2d, v1.d[0]
	fmla	v21.2d, v4.2d, v0.d[0]
	st2	{ v20.2d, v21.2d }, [x9]
	fmul	v23.2d, v5.2d, v1.d[0]
	fmla	v23.2d, v6.2d, v0.d[0]
	st2	{ v22.2d, v23.2d }, [x12]
	fmul	v25.2d, v16.2d, v1.d[0]
	fmla	v25.2d, v17.2d, v0.d[0]
	st2	{ v24.2d, v25.2d }, [x13]
	fmul	v27.2d, v18.2d, v1.d[0]
	fmla	v27.2d, v19.2d, v0.d[0]
	st2	{ v26.2d, v27.2d }, [x14]
	add	x8, x8, #8
	add	x9, x9, #128
	cmp	x8, x5
	b.le	LBB0_84
; %bb.85:                               ; %L408.preheader.loopexit
	sub	x9, x8, #7
LBB0_86:                                ; %L408.preheader
	add	x8, x9, #7
	cmp	x8, x5
	b.le	LBB0_88
; %bb.87:
	mov	x8, x9
	b	LBB0_90
LBB0_88:                                ; %L413.lr.ph
	ldp	d0, d1, [x0]
	dup	v2.2d, v1.d[0]
	fneg	v2.2d, v2.2d
	add	x8, x10, x9, lsl #4
	sub	x12, x8, #16
LBB0_89:                                ; %L413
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
	b.le	LBB0_89
LBB0_90:                                ; %L444
	sub	x9, x11, x8
	cmp	x9, #4
	b.lt	LBB0_92
; %bb.91:                               ; %L448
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
LBB0_92:                                ; %L478
	cmp	x9, #2
	b.lt	LBB0_94
; %bb.93:                               ; %L483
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
LBB0_94:                                ; %L513
	mov	x9, #9223372036854775806        ; =0x7ffffffffffffffe
	sub	x11, x5, x8
	cmp	x11, x9
	b.hi	LBB0_96
; %bb.95:                               ; %L566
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
LBB0_96:                                ; %L1061
	ldp	x29, x30, [sp, #80]             ; 16-byte Folded Reload
	ldp	x20, x19, [sp, #64]             ; 16-byte Folded Reload
	ldp	d9, d8, [sp, #48]               ; 16-byte Folded Reload
	ldp	d11, d10, [sp, #32]             ; 16-byte Folded Reload
	ldp	d13, d12, [sp, #16]             ; 16-byte Folded Reload
	ldp	d15, d14, [sp], #96             ; 16-byte Folded Reload
	ret
LBB0_97:                                ; %L4
Lloh0:
	adrp	x0, "l_jl_sym#gemv!#5324.jit"@PAGE
Lloh1:
	add	x0, x0, "l_jl_sym#gemv!#5324.jit"@PAGEOFF
	mov	x1, x5
	bl	_j_throw_vectorized_length_5323
LBB0_98:                                ; %L9
Lloh2:
	adrp	x0, "l_jl_sym#gemv!#5324.jit"@PAGE
Lloh3:
	add	x0, x0, "l_jl_sym#gemv!#5324.jit"@PAGEOFF
	mov	x1, x6
	bl	_j_throw_vectorized_length_5323
	.loh AdrpAdd	Lloh0, Lloh1
	.loh AdrpAdd	Lloh2, Lloh3
                                        ; -- End function
	.section	__TEXT,__literal16,16byte_literals
	.p2align	3, 0x0                          ; @"_j_const#1"
"l__j_const#1":
	.space	16

.set "l_jl_sym#gemv!#5324.jit", 4379089112
.subsections_via_symbols
