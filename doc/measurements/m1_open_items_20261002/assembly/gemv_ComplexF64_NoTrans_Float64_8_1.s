	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	"_julia_gemv_kernel!_4581"      ; -- Begin function julia_gemv_kernel!_4581
	.p2align	2
"_julia_gemv_kernel!_4581":             ; @"julia_gemv_kernel!_4581"
; Function Signature: gemv_kernel!(InnerBLAS.Vectorized{8, 1}, InnerBLAS.UnitStride, InnerBLAS.NoTrans, Float64, Array{Base.Complex{Float64}, 2}, Array{Base.Complex{Float64}, 1}, Float64, Array{Base.Complex{Float64}, 1}, Int64, Int64, Nothing)
; %bb.0:                                ; %top
	;DEBUG_VALUE: gemv_kernel!:α <- $d0
	;DEBUG_VALUE: gemv_kernel!:A <- [$x0+0]
	;DEBUG_VALUE: gemv_kernel!:x <- [$x1+0]
	;DEBUG_VALUE: gemv_kernel!:β <- $d1
	;DEBUG_VALUE: gemv_kernel!:y <- [$x2+0]
	;DEBUG_VALUE: gemv_kernel!:y <- [$x2+0]
	;DEBUG_VALUE: gemv_kernel!:m <- $x3
	;DEBUG_VALUE: gemv_kernel!:m <- $x3
	;DEBUG_VALUE: gemv_kernel!:n <- $x4
	;DEBUG_VALUE: gemv_kernel!:n <- $x4
	stp	d11, d10, [sp, #-64]!           ; 16-byte Folded Spill
	stp	d9, d8, [sp, #16]               ; 16-byte Folded Spill
	stp	x20, x19, [sp, #32]             ; 16-byte Folded Spill
	stp	x29, x30, [sp, #48]             ; 16-byte Folded Spill
                                        ; kill: def $d1 killed $d1 def $q1
	;DEBUG_VALUE: gemv_kernel!:β <- $d1
	;DEBUG_VALUE: gemv_kernel!:x <- [$x1+0]
	;DEBUG_VALUE: gemv_kernel!:A <- [$x0+0]
                                        ; kill: def $d0 killed $d0 def $q0
	;DEBUG_VALUE: gemv_kernel!:α <- $d0
	mov	x8, #4611686018427387904        ; =0x4000000000000000
	cmp	x3, x8
	b.ge	LBB0_94
; %bb.1:                                ; %L6
	cmp	x4, x8
	b.ge	LBB0_95
; %bb.2:                                ; %L11
	ldr	x10, [x0]
	ldr	x11, [x0, #16]
	mul	x8, x3, x4
	lsl	x12, x8, #4
	ldr	x9, [x1]
	ldr	x8, [x2]
	cmp	x12, #256, lsl #12              ; =1048576
	b.lt	LBB0_6
; %bb.3:                                ; %L11
	fcmp	d1, #0.0
	b.ne	LBB0_6
; %bb.4:                                ; %L25
	cmp	x3, #8
	b.ge	LBB0_21
; %bb.5:
	mov	w12, #1                         ; =0x1
	b	LBB0_24
LBB0_6:                                 ; %L537
	cmp	x3, #8
	b.ge	LBB0_12
; %bb.7:
	mov	w12, #1                         ; =0x1
LBB0_8:                                 ; %L649
	add	x13, x12, #3
	cmp	x13, x3
	b.gt	LBB0_75
; %bb.9:                                ; %L653
	cmp	x4, #1
	b.lt	LBB0_70
; %bb.10:                               ; %L671.preheader
	bic	x13, x4, x4, asr #63
	add	x14, x10, x12, lsl #4
	sub	x14, x14, #16
	lsl	x15, x11, #4
	add	x16, x9, #8
	movi	v2.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
LBB0_11:                                ; %L671
                                        ; =>This Inner Loop Header: Depth=1
	ldp	d6, d7, [x16, #-8]
	add	x17, x14, #32
	ld2	{ v16.2d, v17.2d }, [x14], x15
	ld2	{ v18.2d, v19.2d }, [x17]
	fmla	v5.2d, v18.2d, v6.d[0]
	fmla	v3.2d, v16.2d, v6.d[0]
	fmls	v3.2d, v17.2d, v7.d[0]
	fmls	v5.2d, v19.2d, v7.d[0]
	fmla	v4.2d, v18.2d, v7.d[0]
	fmla	v2.2d, v16.2d, v7.d[0]
	fmla	v2.2d, v17.2d, v6.d[0]
	fmla	v4.2d, v19.2d, v6.d[0]
	add	x16, x16, #16
	subs	x13, x13, #1
	b.ne	LBB0_11
	b	LBB0_71
LBB0_12:                                ; %L553.lr.ph
	sub	x13, x8, #16
	lsl	x14, x11, #4
	add	x15, x9, #8
	mov	w17, #1                         ; =0x1
	mov	x12, #-9223372036854775808      ; =0x8000000000000000
	dup	v2.2d, x12
	mov	x16, x10
	b	LBB0_15
LBB0_13:                                ; %L616
                                        ;   in Loop: Header=BB0_15 Depth=1
	add	x0, x13, x12
	mov	x1, x0
	ld2	{ v27.2d, v28.2d }, [x1], #32
	ld2	{ v29.2d, v30.2d }, [x1]
	add	x1, x0, #64
	add	x0, x0, #96
	ld2	{ v8.2d, v9.2d }, [x1]
	ld2	{ v10.2d, v11.2d }, [x0]
	fmul	v23.2d, v27.2d, v1.d[0]
	fmul	v19.2d, v10.2d, v1.d[0]
	fmul	v21.2d, v8.2d, v1.d[0]
	fmul	v25.2d, v29.2d, v1.d[0]
	fmul	v24.2d, v28.2d, v1.d[0]
	fmul	v20.2d, v11.2d, v1.d[0]
	fmul	v22.2d, v9.2d, v1.d[0]
	fmul	v26.2d, v30.2d, v1.d[0]
LBB0_14:                                ; %L630
                                        ;   in Loop: Header=BB0_15 Depth=1
	fmla	v23.2d, v18.2d, v0.d[0]
	fmla	v24.2d, v6.2d, v0.d[0]
	add	x12, x13, x12
	add	x0, x12, #64
	add	x1, x12, #96
	st2	{ v23.2d, v24.2d }, [x12], #32
	fmla	v25.2d, v16.2d, v0.d[0]
	fmla	v26.2d, v3.2d, v0.d[0]
	st2	{ v25.2d, v26.2d }, [x12]
	fmla	v21.2d, v7.2d, v0.d[0]
	fmla	v22.2d, v5.2d, v0.d[0]
	st2	{ v21.2d, v22.2d }, [x0]
	fmla	v19.2d, v17.2d, v0.d[0]
	fmla	v20.2d, v4.2d, v0.d[0]
	st2	{ v19.2d, v20.2d }, [x1]
	add	x12, x17, #8
	add	x0, x17, #15
	add	x16, x16, #128
	mov	x17, x12
	cmp	x0, x3
	b.gt	LBB0_8
LBB0_15:                                ; %L553
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_17 Depth 2
	movi	v6.2d, #0000000000000000
	cmp	x4, #1
	b.lt	LBB0_18
; %bb.16:                               ; %L571.preheader
                                        ;   in Loop: Header=BB0_15 Depth=1
	mov	x12, x15
	movi	v3.2d, #0000000000000000
	mov	x2, x16
	mov	x0, x4
	movi	v5.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	mov	x1, x16
	movi	v17.2d, #0000000000000000
LBB0_17:                                ; %L571
                                        ;   Parent Loop BB0_15 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	ldp	d19, d20, [x12, #-8]
	ld2	{ v21.2d, v22.2d }, [x1], x14
	add	x5, x2, #32
	ld2	{ v23.2d, v24.2d }, [x5]
	add	x5, x2, #64
	ld2	{ v25.2d, v26.2d }, [x5]
	add	x2, x2, #96
	ld2	{ v27.2d, v28.2d }, [x2]
	fmla	v16.2d, v23.2d, v19.d[0]
	fmla	v7.2d, v25.2d, v19.d[0]
	fmla	v17.2d, v27.2d, v19.d[0]
	fmla	v18.2d, v21.2d, v19.d[0]
	fmls	v18.2d, v22.2d, v20.d[0]
	fmls	v17.2d, v28.2d, v20.d[0]
	fmls	v7.2d, v26.2d, v20.d[0]
	fmls	v16.2d, v24.2d, v20.d[0]
	fmla	v3.2d, v23.2d, v20.d[0]
	fmla	v5.2d, v25.2d, v20.d[0]
	fmla	v4.2d, v27.2d, v20.d[0]
	fmla	v6.2d, v21.2d, v20.d[0]
	fmla	v6.2d, v22.2d, v19.d[0]
	fmla	v4.2d, v28.2d, v19.d[0]
	fmla	v5.2d, v26.2d, v19.d[0]
	fmla	v3.2d, v24.2d, v19.d[0]
	add	x12, x12, #16
	mov	x2, x1
	subs	x0, x0, #1
	b.ne	LBB0_17
	b	LBB0_19
LBB0_18:                                ;   in Loop: Header=BB0_15 Depth=1
	movi	v3.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
LBB0_19:                                ; %L609
                                        ;   in Loop: Header=BB0_15 Depth=1
	lsl	x12, x17, #4
	fcmp	d1, #0.0
	b.ne	LBB0_13
; %bb.20:                               ;   in Loop: Header=BB0_15 Depth=1
	mov	v23.16b, v2.16b
	mov	v25.16b, v2.16b
	mov	v21.16b, v2.16b
	mov	v19.16b, v2.16b
	mov	v24.16b, v2.16b
	mov	v26.16b, v2.16b
	mov	v22.16b, v2.16b
	mov	v20.16b, v2.16b
	b	LBB0_14
LBB0_21:                                ; %L39.lr.ph
	mov	w12, #8                         ; =0x8
	movi	v1.2d, #0000000000000000
	mov	x13, x8
LBB0_22:                                ; %L39
                                        ; =>This Inner Loop Header: Depth=1
	stp	q1, q1, [x13, #96]
	stp	q1, q1, [x13, #64]
	stp	q1, q1, [x13, #32]
	add	x12, x12, #8
	stp	q1, q1, [x13], #128
	cmp	x12, x3
	b.le	LBB0_22
; %bb.23:                               ; %L53.preheader.loopexit
	sub	x12, x12, #7
LBB0_24:                                ; %L53.preheader
	add	x13, x12, #7
	cmp	x13, x3
	b.le	LBB0_26
; %bb.25:
	mov	x13, x12
	b	LBB0_28
LBB0_26:                                ; %L58.lr.ph
	add	x13, x8, x12, lsl #4
	sub	x14, x13, #16
	movi	v1.2d, #0000000000000000
LBB0_27:                                ; %L58
                                        ; =>This Inner Loop Header: Depth=1
	stp	q1, q1, [x14, #96]
	stp	q1, q1, [x14, #64]
	stp	q1, q1, [x14, #32]
	add	x13, x12, #8
	add	x15, x12, #15
	stp	q1, q1, [x14], #128
	mov	x12, x13
	cmp	x15, x3
	b.le	LBB0_27
LBB0_28:                                ; %L71
	add	x12, x3, #1
	sub	x14, x12, x13
	cmp	x14, #4
	b.lt	LBB0_30
; %bb.29:                               ; %L75
	add	x14, x8, x13, lsl #4
	movi	v1.2d, #0000000000000000
	stp	q1, q1, [x14, #16]
	stp	q1, q1, [x14, #-16]
	sub	x14, x3, x13
	add	x13, x13, #4
	sub	x14, x14, #3
LBB0_30:                                ; %L87
	cmp	x14, #2
	b.lt	LBB0_32
; %bb.31:                               ; %L92
	add	x14, x8, x13, lsl #4
	movi	v1.2d, #0000000000000000
	stp	q1, q1, [x14, #-16]
	add	x13, x13, #2
LBB0_32:                                ; %L104
	mov	x14, #9223372036854775806       ; =0x7ffffffffffffffe
	sub	x15, x3, x13
	cmp	x15, x14
	b.hi	LBB0_34
; %bb.33:                               ; %L109
	add	x13, x8, x13, lsl #4
	stp	xzr, xzr, [x13, #-16]
LBB0_34:                                ; %L115
	lsl	x13, x11, #4
	cmp	x4, #1
	b.lt	LBB0_44
; %bb.35:                               ; %L121.lr.ph
	sub	x15, x8, #16
	mov	w14, #1                         ; =0x1
	mov	x16, x10
	b	LBB0_37
LBB0_36:                                ; %L240
                                        ;   in Loop: Header=BB0_37 Depth=1
	add	x14, x14, #1
	add	x16, x16, x13
	cmp	x14, x4
	b.gt	LBB0_45
LBB0_37:                                ; %L121
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_40 Depth 2
                                        ;     Child Loop BB0_43 Depth 2
	add	x17, x9, x14, lsl #4
	cmp	x3, #8
	b.ge	LBB0_39
; %bb.38:                               ;   in Loop: Header=BB0_37 Depth=1
	mov	w0, #1                          ; =0x1
	cmp	x0, x3
	b.gt	LBB0_36
	b	LBB0_42
LBB0_39:                                ; %L136.lr.ph
                                        ;   in Loop: Header=BB0_37 Depth=1
	ldp	d1, d2, [x17, #-16]
	mov	x0, x8
	mov	x2, x16
	mov	w1, #8                          ; =0x8
LBB0_40:                                ; %L136
                                        ;   Parent Loop BB0_37 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	mov	x5, x0
	ld2	{ v5.2d, v6.2d }, [x5], #32
	ld2	{ v3.2d, v4.2d }, [x5]
	add	x6, x0, #64
	ld2	{ v16.2d, v17.2d }, [x6]
	add	x7, x0, #96
	ld2	{ v18.2d, v19.2d }, [x7]
	mov	x19, x2
	ld2	{ v20.2d, v21.2d }, [x19], #32
	ld2	{ v22.2d, v23.2d }, [x19]
	add	x19, x2, #64
	ld2	{ v24.2d, v25.2d }, [x19]
	add	x19, x2, #96
	ld2	{ v26.2d, v27.2d }, [x19]
	fmla	v5.2d, v20.2d, v1.d[0]
	fmla	v3.2d, v22.2d, v1.d[0]
	fmla	v16.2d, v24.2d, v1.d[0]
	fmla	v18.2d, v26.2d, v1.d[0]
	fmls	v18.2d, v27.2d, v2.d[0]
	fmls	v16.2d, v25.2d, v2.d[0]
	fmls	v3.2d, v23.2d, v2.d[0]
	fmls	v5.2d, v21.2d, v2.d[0]
	fmla	v6.2d, v20.2d, v2.d[0]
	fmla	v6.2d, v21.2d, v1.d[0]
	st2	{ v5.2d, v6.2d }, [x0]
	fmla	v4.2d, v22.2d, v2.d[0]
	fmla	v4.2d, v23.2d, v1.d[0]
	st2	{ v3.2d, v4.2d }, [x5]
	fmla	v17.2d, v24.2d, v2.d[0]
	fmla	v17.2d, v25.2d, v1.d[0]
	st2	{ v16.2d, v17.2d }, [x6]
	fmla	v19.2d, v26.2d, v2.d[0]
	fmla	v19.2d, v27.2d, v1.d[0]
	st2	{ v18.2d, v19.2d }, [x7]
	add	x1, x1, #8
	add	x2, x2, #128
	add	x0, x0, #128
	cmp	x1, x3
	b.le	LBB0_40
; %bb.41:                               ; %L177.preheader.loopexit
                                        ;   in Loop: Header=BB0_37 Depth=1
	sub	x0, x1, #7
	cmp	x0, x3
	b.gt	LBB0_36
LBB0_42:                                ; %L234.lr.ph
                                        ;   in Loop: Header=BB0_37 Depth=1
	lsl	x1, x0, #4
LBB0_43:                                ; %L234
                                        ;   Parent Loop BB0_37 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	add	x2, x15, x1
	add	x5, x16, x1
	ldp	d1, d2, [x5, #-16]
	ldp	d3, d4, [x17, #-16]
	ldp	d6, d5, [x2]
	fmadd	d6, d1, d3, d6
	fmsub	d6, d2, d4, d6
	fmadd	d1, d1, d4, d5
	fmadd	d1, d2, d3, d1
	stp	d6, d1, [x2]
	add	x0, x0, #1
	add	x1, x1, #16
	cmp	x0, x3
	b.le	LBB0_43
	b	LBB0_36
LBB0_44:
	mov	w14, #1                         ; =0x1
LBB0_45:                                ; %L242.preheader
	cmp	x14, x4
	b.le	LBB0_48
LBB0_46:                                ; %L367.preheader
	cmp	x3, #8
	b.ge	LBB0_57
; %bb.47:
	mov	w10, #1                         ; =0x1
	b	LBB0_60
LBB0_48:                                ; %L245.lr.ph
	sub	x15, x14, #1
	mul	x11, x11, x15
	add	x10, x10, x11, lsl #4
	sub	x11, x8, #16
	b	LBB0_50
LBB0_49:                                ; %L364
                                        ;   in Loop: Header=BB0_50 Depth=1
	add	x14, x14, #1
	add	x10, x10, x13
	cmp	x14, x4
	b.gt	LBB0_46
LBB0_50:                                ; %L245
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_53 Depth 2
                                        ;     Child Loop BB0_56 Depth 2
	add	x15, x9, x14, lsl #4
	cmp	x3, #8
	b.ge	LBB0_52
; %bb.51:                               ;   in Loop: Header=BB0_50 Depth=1
	mov	w16, #1                         ; =0x1
	cmp	x16, x3
	b.gt	LBB0_49
	b	LBB0_55
LBB0_52:                                ; %L260.lr.ph
                                        ;   in Loop: Header=BB0_50 Depth=1
	ldp	d1, d2, [x15, #-16]
	mov	x16, x8
	mov	x0, x10
	mov	w17, #8                         ; =0x8
LBB0_53:                                ; %L260
                                        ;   Parent Loop BB0_50 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	mov	x1, x16
	ld2	{ v5.2d, v6.2d }, [x1], #32
	ld2	{ v3.2d, v4.2d }, [x1]
	add	x2, x16, #64
	ld2	{ v16.2d, v17.2d }, [x2]
	add	x5, x16, #96
	ld2	{ v18.2d, v19.2d }, [x5]
	mov	x6, x0
	ld2	{ v20.2d, v21.2d }, [x6], #32
	ld2	{ v22.2d, v23.2d }, [x6]
	add	x6, x0, #64
	ld2	{ v24.2d, v25.2d }, [x6]
	add	x6, x0, #96
	ld2	{ v26.2d, v27.2d }, [x6]
	fmla	v5.2d, v20.2d, v1.d[0]
	fmla	v3.2d, v22.2d, v1.d[0]
	fmla	v16.2d, v24.2d, v1.d[0]
	fmla	v18.2d, v26.2d, v1.d[0]
	fmls	v18.2d, v27.2d, v2.d[0]
	fmls	v16.2d, v25.2d, v2.d[0]
	fmls	v3.2d, v23.2d, v2.d[0]
	fmls	v5.2d, v21.2d, v2.d[0]
	fmla	v6.2d, v20.2d, v2.d[0]
	fmla	v6.2d, v21.2d, v1.d[0]
	st2	{ v5.2d, v6.2d }, [x16]
	fmla	v4.2d, v22.2d, v2.d[0]
	fmla	v4.2d, v23.2d, v1.d[0]
	st2	{ v3.2d, v4.2d }, [x1]
	fmla	v17.2d, v24.2d, v2.d[0]
	fmla	v17.2d, v25.2d, v1.d[0]
	st2	{ v16.2d, v17.2d }, [x2]
	fmla	v19.2d, v26.2d, v2.d[0]
	fmla	v19.2d, v27.2d, v1.d[0]
	st2	{ v18.2d, v19.2d }, [x5]
	add	x17, x17, #8
	add	x0, x0, #128
	add	x16, x16, #128
	cmp	x17, x3
	b.le	LBB0_53
; %bb.54:                               ; %L301.preheader.loopexit
                                        ;   in Loop: Header=BB0_50 Depth=1
	sub	x16, x17, #7
	cmp	x16, x3
	b.gt	LBB0_49
LBB0_55:                                ; %L358.lr.ph
                                        ;   in Loop: Header=BB0_50 Depth=1
	lsl	x17, x16, #4
LBB0_56:                                ; %L358
                                        ;   Parent Loop BB0_50 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	add	x0, x11, x17
	add	x1, x10, x17
	ldp	d1, d2, [x1, #-16]
	ldp	d3, d4, [x15, #-16]
	ldp	d6, d5, [x0]
	fmadd	d6, d1, d3, d6
	fmsub	d6, d2, d4, d6
	fmadd	d1, d1, d4, d5
	fmadd	d1, d2, d3, d1
	stp	d6, d1, [x0]
	add	x16, x16, #1
	add	x17, x17, #16
	cmp	x16, x3
	b.le	LBB0_56
	b	LBB0_49
LBB0_57:                                ; %L372.lr.ph
	mov	w9, #8                          ; =0x8
	mov	x10, x8
LBB0_58:                                ; %L372
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q1, q2, [x10]
	ldp	q3, q4, [x10, #32]
	ldp	q5, q6, [x10, #64]
	ldp	q7, q16, [x10, #96]
	fmul	v16.2d, v16.2d, v0.d[0]
	fmul	v7.2d, v7.2d, v0.d[0]
	fmul	v6.2d, v6.2d, v0.d[0]
	fmul	v5.2d, v5.2d, v0.d[0]
	fmul	v4.2d, v4.2d, v0.d[0]
	fmul	v3.2d, v3.2d, v0.d[0]
	fmul	v2.2d, v2.2d, v0.d[0]
	fmul	v1.2d, v1.2d, v0.d[0]
	stp	q1, q2, [x10]
	stp	q3, q4, [x10, #32]
	stp	q5, q6, [x10, #64]
	stp	q7, q16, [x10, #96]
	add	x9, x9, #8
	add	x10, x10, #128
	cmp	x9, x3
	b.le	LBB0_58
; %bb.59:                               ; %L399.preheader.loopexit
	sub	x10, x9, #7
LBB0_60:                                ; %L399.preheader
	add	x9, x10, #7
	cmp	x9, x3
	b.le	LBB0_62
; %bb.61:
	mov	x9, x10
	b	LBB0_64
LBB0_62:                                ; %L404.lr.ph
	add	x9, x8, x10, lsl #4
	sub	x11, x9, #16
LBB0_63:                                ; %L404
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q1, q2, [x11]
	ldp	q3, q4, [x11, #32]
	ldp	q5, q6, [x11, #64]
	ldp	q7, q16, [x11, #96]
	fmul	v16.2d, v16.2d, v0.d[0]
	fmul	v7.2d, v7.2d, v0.d[0]
	fmul	v6.2d, v6.2d, v0.d[0]
	fmul	v5.2d, v5.2d, v0.d[0]
	fmul	v4.2d, v4.2d, v0.d[0]
	fmul	v3.2d, v3.2d, v0.d[0]
	fmul	v2.2d, v2.2d, v0.d[0]
	fmul	v1.2d, v1.2d, v0.d[0]
	stp	q1, q2, [x11]
	stp	q3, q4, [x11, #32]
	stp	q5, q6, [x11, #64]
	stp	q7, q16, [x11, #96]
	add	x9, x10, #8
	add	x13, x10, #15
	add	x11, x11, #128
	mov	x10, x9
	cmp	x13, x3
	b.le	LBB0_63
LBB0_64:                                ; %L430
	sub	x10, x12, x9
	cmp	x10, #4
	b.lt	LBB0_66
; %bb.65:                               ; %L434
	add	x10, x8, x9, lsl #4
	ldp	q1, q2, [x10, #16]
	ldp	q3, q4, [x10, #-16]
	fmul	v4.2d, v4.2d, v0.d[0]
	fmul	v3.2d, v3.2d, v0.d[0]
	fmul	v2.2d, v2.2d, v0.d[0]
	fmul	v1.2d, v1.2d, v0.d[0]
	stp	q1, q2, [x10, #16]
	stp	q3, q4, [x10, #-16]
	sub	x10, x3, x9
	add	x9, x9, #4
	sub	x10, x10, #3
LBB0_66:                                ; %L459
	cmp	x10, #2
	b.lt	LBB0_68
; %bb.67:                               ; %L464
	add	x10, x8, x9, lsl #4
	ldp	q1, q2, [x10, #-16]
	fmul	v2.2d, v2.2d, v0.d[0]
	fmul	v1.2d, v1.2d, v0.d[0]
	stp	q1, q2, [x10, #-16]
	add	x9, x9, #2
LBB0_68:                                ; %L489
	mov	x10, #9223372036854775806       ; =0x7ffffffffffffffe
	sub	x11, x3, x9
	cmp	x11, x10
	b.hi	LBB0_93
; %bb.69:                               ; %L523
	add	x8, x8, x9, lsl #4
	ldur	q1, [x8, #-16]
	fmul	v0.2d, v1.2d, v0.d[0]
	stur	q0, [x8, #-16]
	b	LBB0_93
LBB0_70:
	movi	v2.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
LBB0_71:                                ; %L709
	lsl	x13, x12, #4
	fcmp	d1, #0.0
	b.eq	LBB0_73
; %bb.72:                               ; %L716
	add	x14, x8, x13
	sub	x15, x14, #16
	ld2	{ v18.2d, v19.2d }, [x15]
	add	x14, x14, #16
	ld2	{ v20.2d, v21.2d }, [x14]
	fmul	v6.2d, v20.2d, v1.d[0]
	fmul	v16.2d, v18.2d, v1.d[0]
	fmul	v7.2d, v21.2d, v1.d[0]
	fmul	v17.2d, v19.2d, v1.d[0]
	b	LBB0_74
LBB0_73:
	mov	x14, #-9223372036854775808      ; =0x8000000000000000
	dup	v16.2d, x14
	mov	v6.16b, v16.16b
	mov	v17.16b, v16.16b
	mov	v7.16b, v16.16b
LBB0_74:                                ; %L730
	fmla	v6.2d, v5.2d, v0.d[0]
	fmla	v7.2d, v4.2d, v0.d[0]
	fmla	v16.2d, v3.2d, v0.d[0]
	fmla	v17.2d, v2.2d, v0.d[0]
	add	x13, x8, x13
	sub	x14, x13, #16
	st2	{ v16.2d, v17.2d }, [x14]
	add	x13, x13, #16
	st2	{ v6.2d, v7.2d }, [x13]
	add	x12, x12, #4
LBB0_75:                                ; %L748
	add	x13, x12, #1
	cmp	x13, x3
	b.gt	LBB0_84
; %bb.76:                               ; %L753
	cmp	x4, #1
	b.lt	LBB0_79
; %bb.77:                               ; %L771.preheader
	bic	x13, x4, x4, asr #63
	add	x14, x10, x12, lsl #4
	sub	x14, x14, #16
	lsl	x15, x11, #4
	add	x16, x9, #8
	movi	v2.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
LBB0_78:                                ; %L771
                                        ; =>This Inner Loop Header: Depth=1
	ldp	d4, d5, [x16, #-8]
	ld2	{ v6.2d, v7.2d }, [x14], x15
	fmla	v3.2d, v6.2d, v4.d[0]
	fmls	v3.2d, v7.2d, v5.d[0]
	fmla	v2.2d, v6.2d, v5.d[0]
	fmla	v2.2d, v7.2d, v4.d[0]
	add	x16, x16, #16
	subs	x13, x13, #1
	b.ne	LBB0_78
	b	LBB0_80
LBB0_79:
	movi	v2.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
LBB0_80:                                ; %L809
	lsl	x13, x12, #4
	fcmp	d1, #0.0
	b.eq	LBB0_82
; %bb.81:                               ; %L816
	add	x14, x8, x13
	sub	x14, x14, #16
	ld2	{ v6.2d, v7.2d }, [x14]
	fmul	v4.2d, v6.2d, v1.d[0]
	fmul	v5.2d, v7.2d, v1.d[0]
	b	LBB0_83
LBB0_82:
	mov	x14, #-9223372036854775808      ; =0x8000000000000000
	dup	v4.2d, x14
	mov	v5.16b, v4.16b
LBB0_83:                                ; %L830
	fmla	v4.2d, v3.2d, v0.d[0]
	fmla	v5.2d, v2.2d, v0.d[0]
	add	x13, x8, x13
	sub	x13, x13, #16
	st2	{ v4.2d, v5.2d }, [x13]
	add	x12, x12, #2
LBB0_84:                                ; %L848
	cmp	x12, x3
	b.gt	LBB0_93
; %bb.85:                               ; %L853
	cmp	x4, #1
	b.lt	LBB0_88
; %bb.86:                               ; %L871.preheader
	bic	x13, x4, x4, asr #63
	add	x10, x10, x12, lsl #4
	sub	x10, x10, #16
	lsl	x11, x11, #4
	add	x9, x9, #8
	movi	d2, #0000000000000000
	movi	d3, #0000000000000000
LBB0_87:                                ; %L871
                                        ; =>This Inner Loop Header: Depth=1
	ldp	d4, d5, [x9, #-8]
	ldr	q6, [x10]
	fmadd	d3, d6, d4, d3
	fmls	d3, d5, v6.d[1]
	fmadd	d2, d6, d5, d2
	fmla	d2, d4, v6.d[1]
	add	x10, x10, x11
	add	x9, x9, #16
	subs	x13, x13, #1
	b.ne	LBB0_87
	b	LBB0_89
LBB0_88:
	movi	d2, #0000000000000000
	movi	d3, #0000000000000000
LBB0_89:                                ; %L909
	lsl	x9, x12, #4
	fcmp	d1, #0.0
	b.eq	LBB0_91
; %bb.90:                               ; %L916
	add	x10, x8, x9
	ldur	q5, [x10, #-16]
	fmul	d4, d1, d5
	fmul	d1, d1, v5.d[1]
	b	LBB0_92
LBB0_91:
	mov	x10, #-9223372036854775808      ; =0x8000000000000000
	fmov	d4, x10
	fmov	d1, d4
LBB0_92:                                ; %L930
	fmadd	d3, d0, d3, d4
	fmadd	d0, d0, d2, d1
	mov	v3.d[1], v0.d[0]
	add	x8, x8, x9
	stur	q3, [x8, #-16]
LBB0_93:                                ; %L954
	ldp	x29, x30, [sp, #48]             ; 16-byte Folded Reload
	ldp	x20, x19, [sp, #32]             ; 16-byte Folded Reload
	ldp	d9, d8, [sp, #16]               ; 16-byte Folded Reload
	ldp	d11, d10, [sp], #64             ; 16-byte Folded Reload
	ret
LBB0_94:                                ; %L4
Lloh0:
	adrp	x0, "l_jl_sym#gemv!#4735.jit"@PAGE
Lloh1:
	add	x0, x0, "l_jl_sym#gemv!#4735.jit"@PAGEOFF
	mov	x1, x3
	bl	_j_throw_vectorized_length_4734
LBB0_95:                                ; %L9
Lloh2:
	adrp	x0, "l_jl_sym#gemv!#4735.jit"@PAGE
Lloh3:
	add	x0, x0, "l_jl_sym#gemv!#4735.jit"@PAGEOFF
	mov	x1, x4
	bl	_j_throw_vectorized_length_4734
	.loh AdrpAdd	Lloh0, Lloh1
	.loh AdrpAdd	Lloh2, Lloh3
                                        ; -- End function
	.section	__TEXT,__literal16,16byte_literals
	.p2align	3, 0x0                          ; @"_j_const#1"
"l__j_const#1":
	.space	16

.set "l_jl_sym#gemv!#4735.jit", 4379089112
.subsections_via_symbols
