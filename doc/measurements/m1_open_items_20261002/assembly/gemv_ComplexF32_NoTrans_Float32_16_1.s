	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	"_julia_gemv_kernel!_8560"      ; -- Begin function julia_gemv_kernel!_8560
	.p2align	2
"_julia_gemv_kernel!_8560":             ; @"julia_gemv_kernel!_8560"
; Function Signature: gemv_kernel!(InnerBLAS.Vectorized{16, 1}, InnerBLAS.UnitStride, InnerBLAS.NoTrans, Float32, Array{Base.Complex{Float32}, 2}, Array{Base.Complex{Float32}, 1}, Float32, Array{Base.Complex{Float32}, 1}, Int64, Int64, Nothing)
; %bb.0:                                ; %top
	;DEBUG_VALUE: gemv_kernel!:α <- $s0
	;DEBUG_VALUE: gemv_kernel!:A <- [$x0+0]
	;DEBUG_VALUE: gemv_kernel!:x <- [$x1+0]
	;DEBUG_VALUE: gemv_kernel!:β <- $s1
	;DEBUG_VALUE: gemv_kernel!:y <- [$x2+0]
	;DEBUG_VALUE: gemv_kernel!:y <- [$x2+0]
	;DEBUG_VALUE: gemv_kernel!:m <- $x3
	;DEBUG_VALUE: gemv_kernel!:m <- $x3
	;DEBUG_VALUE: gemv_kernel!:n <- $x4
	;DEBUG_VALUE: gemv_kernel!:n <- $x4
	stp	d9, d8, [sp, #-48]!             ; 16-byte Folded Spill
	stp	x20, x19, [sp, #16]             ; 16-byte Folded Spill
	stp	x29, x30, [sp, #32]             ; 16-byte Folded Spill
                                        ; kill: def $s1 killed $s1 def $q1
	;DEBUG_VALUE: gemv_kernel!:β <- $s1
	;DEBUG_VALUE: gemv_kernel!:x <- [$x1+0]
	;DEBUG_VALUE: gemv_kernel!:A <- [$x0+0]
                                        ; kill: def $s0 killed $s0 def $q0
	;DEBUG_VALUE: gemv_kernel!:α <- $s0
	mov	x8, #4611686018427387904        ; =0x4000000000000000
	cmp	x3, x8
	b.ge	LBB0_107
; %bb.1:                                ; %L6
	cmp	x4, x8
	b.ge	LBB0_108
; %bb.2:                                ; %L11
	ldr	x10, [x0]
	ldr	x11, [x0, #16]
	mul	x8, x3, x4
	lsl	x12, x8, #3
	ldr	x9, [x1]
	ldr	x8, [x2]
	cmp	x12, #256, lsl #12              ; =1048576
	b.lt	LBB0_6
; %bb.3:                                ; %L11
	fcmp	s1, #0.0
	b.ne	LBB0_6
; %bb.4:                                ; %L25
	cmp	x3, #16
	b.ge	LBB0_21
; %bb.5:
	mov	w12, #1                         ; =0x1
	b	LBB0_24
LBB0_6:                                 ; %L1676
	cmp	x3, #16
	b.ge	LBB0_12
; %bb.7:
	mov	w12, #1                         ; =0x1
LBB0_8:                                 ; %L1788
	add	x13, x12, #7
	cmp	x13, x3
	b.gt	LBB0_79
; %bb.9:                                ; %L1792
	cmp	x4, #1
	b.lt	LBB0_74
; %bb.10:                               ; %L1810.preheader
	bic	x13, x4, x4, asr #63
	add	x14, x10, x12, lsl #3
	sub	x14, x14, #8
	lsl	x15, x11, #3
	add	x16, x9, #4
	movi	v2.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
LBB0_11:                                ; %L1810
                                        ; =>This Inner Loop Header: Depth=1
	ldp	s6, s7, [x16, #-4]
	add	x17, x14, #32
	ld2	{ v16.4s, v17.4s }, [x14], x15
	ld2	{ v18.4s, v19.4s }, [x17]
	fmla	v5.4s, v18.4s, v6.s[0]
	fmla	v3.4s, v16.4s, v6.s[0]
	fmls	v3.4s, v17.4s, v7.s[0]
	fmls	v5.4s, v19.4s, v7.s[0]
	fmla	v4.4s, v18.4s, v7.s[0]
	fmla	v2.4s, v16.4s, v7.s[0]
	fmla	v2.4s, v17.4s, v6.s[0]
	fmla	v4.4s, v19.4s, v6.s[0]
	add	x16, x16, #8
	subs	x13, x13, #1
	b.ne	LBB0_11
	b	LBB0_75
LBB0_12:                                ; %L1692.lr.ph
	sub	x13, x8, #8
	lsl	x14, x11, #3
	add	x15, x9, #4
	mov	w17, #1                         ; =0x1
	mov	x16, x10
	b	LBB0_15
LBB0_13:                                ; %L1755
                                        ;   in Loop: Header=BB0_15 Depth=1
	add	x0, x13, x12
	mov	x1, x0
	ld2	{ v26.4s, v27.4s }, [x1], #32
	ld2	{ v28.4s, v29.4s }, [x1]
	add	x1, x0, #64
	add	x0, x0, #96
	ld2	{ v30.4s, v31.4s }, [x1]
	ld2	{ v8.4s, v9.4s }, [x0]
	fmul	v22.4s, v26.4s, v1.s[0]
	fmul	v18.4s, v8.4s, v1.s[0]
	fmul	v20.4s, v30.4s, v1.s[0]
	fmul	v24.4s, v28.4s, v1.s[0]
	fmul	v23.4s, v27.4s, v1.s[0]
	fmul	v19.4s, v9.4s, v1.s[0]
	fmul	v21.4s, v31.4s, v1.s[0]
	fmul	v25.4s, v29.4s, v1.s[0]
LBB0_14:                                ; %L1769
                                        ;   in Loop: Header=BB0_15 Depth=1
	fmla	v22.4s, v17.4s, v0.s[0]
	fmla	v23.4s, v5.4s, v0.s[0]
	add	x12, x13, x12
	add	x0, x12, #64
	add	x1, x12, #96
	st2	{ v22.4s, v23.4s }, [x12], #32
	fmla	v24.4s, v7.4s, v0.s[0]
	fmla	v25.4s, v2.4s, v0.s[0]
	st2	{ v24.4s, v25.4s }, [x12]
	fmla	v20.4s, v6.4s, v0.s[0]
	fmla	v21.4s, v4.4s, v0.s[0]
	st2	{ v20.4s, v21.4s }, [x0]
	fmla	v18.4s, v16.4s, v0.s[0]
	fmla	v19.4s, v3.4s, v0.s[0]
	st2	{ v18.4s, v19.4s }, [x1]
	add	x12, x17, #16
	add	x0, x17, #31
	add	x16, x16, #128
	mov	x17, x12
	cmp	x0, x3
	b.gt	LBB0_8
LBB0_15:                                ; %L1692
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_17 Depth 2
	movi	v5.2d, #0000000000000000
	cmp	x4, #1
	b.lt	LBB0_18
; %bb.16:                               ; %L1710.preheader
                                        ;   in Loop: Header=BB0_15 Depth=1
	mov	x12, x15
	movi	v2.2d, #0000000000000000
	mov	x2, x16
	mov	x0, x4
	movi	v4.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	mov	x1, x16
	movi	v16.2d, #0000000000000000
LBB0_17:                                ; %L1710
                                        ;   Parent Loop BB0_15 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	ldp	s18, s19, [x12, #-4]
	ld2	{ v20.4s, v21.4s }, [x1], x14
	add	x5, x2, #32
	ld2	{ v22.4s, v23.4s }, [x5]
	add	x5, x2, #64
	ld2	{ v24.4s, v25.4s }, [x5]
	add	x2, x2, #96
	ld2	{ v26.4s, v27.4s }, [x2]
	fmla	v7.4s, v22.4s, v18.s[0]
	fmla	v6.4s, v24.4s, v18.s[0]
	fmla	v16.4s, v26.4s, v18.s[0]
	fmla	v17.4s, v20.4s, v18.s[0]
	fmls	v17.4s, v21.4s, v19.s[0]
	fmls	v16.4s, v27.4s, v19.s[0]
	fmls	v6.4s, v25.4s, v19.s[0]
	fmls	v7.4s, v23.4s, v19.s[0]
	fmla	v2.4s, v22.4s, v19.s[0]
	fmla	v4.4s, v24.4s, v19.s[0]
	fmla	v3.4s, v26.4s, v19.s[0]
	fmla	v5.4s, v20.4s, v19.s[0]
	fmla	v5.4s, v21.4s, v18.s[0]
	fmla	v3.4s, v27.4s, v18.s[0]
	fmla	v4.4s, v25.4s, v18.s[0]
	fmla	v2.4s, v23.4s, v18.s[0]
	add	x12, x12, #8
	mov	x2, x1
	subs	x0, x0, #1
	b.ne	LBB0_17
	b	LBB0_19
LBB0_18:                                ;   in Loop: Header=BB0_15 Depth=1
	movi	v2.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
LBB0_19:                                ; %L1748
                                        ;   in Loop: Header=BB0_15 Depth=1
	lsl	x12, x17, #3
	fcmp	s1, #0.0
	b.ne	LBB0_13
; %bb.20:                               ;   in Loop: Header=BB0_15 Depth=1
	movi	v22.4s, #128, lsl #24
	movi	v24.4s, #128, lsl #24
	movi	v20.4s, #128, lsl #24
	movi	v18.4s, #128, lsl #24
	mov	v23.16b, v22.16b
	mov	v25.16b, v22.16b
	mov	v21.16b, v22.16b
	mov	v19.16b, v22.16b
	b	LBB0_14
LBB0_21:                                ; %L39.lr.ph
	mov	w12, #16                        ; =0x10
	movi	v1.2d, #0000000000000000
	mov	x13, x8
LBB0_22:                                ; %L39
                                        ; =>This Inner Loop Header: Depth=1
	stp	q1, q1, [x13, #96]
	stp	q1, q1, [x13, #64]
	stp	q1, q1, [x13, #32]
	add	x12, x12, #16
	stp	q1, q1, [x13], #128
	cmp	x12, x3
	b.le	LBB0_22
; %bb.23:                               ; %L53.preheader.loopexit
	sub	x12, x12, #15
LBB0_24:                                ; %L53.preheader
	add	x13, x12, #15
	cmp	x13, x3
	b.le	LBB0_26
; %bb.25:
	mov	x13, x12
	b	LBB0_28
LBB0_26:                                ; %L58.lr.ph
	add	x13, x8, x12, lsl #3
	sub	x14, x13, #8
	movi	v1.2d, #0000000000000000
LBB0_27:                                ; %L58
                                        ; =>This Inner Loop Header: Depth=1
	stp	q1, q1, [x14, #96]
	stp	q1, q1, [x14, #64]
	stp	q1, q1, [x14, #32]
	add	x13, x12, #16
	add	x15, x12, #31
	stp	q1, q1, [x14], #128
	mov	x12, x13
	cmp	x15, x3
	b.le	LBB0_27
LBB0_28:                                ; %L71
	add	x12, x3, #1
	sub	x14, x12, x13
	cmp	x14, #8
	b.ge	LBB0_44
; %bb.29:                               ; %L87
	cmp	x14, #4
	b.ge	LBB0_45
LBB0_30:                                ; %L104
	cmp	x14, #2
	b.lt	LBB0_32
LBB0_31:                                ; %L109
	add	x14, x8, x13, lsl #3
	stp	xzr, xzr, [x14, #-8]
	add	x13, x13, #2
LBB0_32:                                ; %L121
	mov	x14, #9223372036854775806       ; =0x7ffffffffffffffe
	sub	x15, x3, x13
	cmp	x15, x14
	b.hi	LBB0_34
; %bb.33:                               ; %L126
	add	x13, x8, x13, lsl #3
	stur	xzr, [x13, #-8]
LBB0_34:                                ; %L133
	lsl	x13, x11, #3
	cmp	x4, #1
	b.lt	LBB0_46
; %bb.35:                               ; %L139.lr.ph
	sub	x15, x8, #8
	mov	w14, #1                         ; =0x1
	mov	x16, x10
	b	LBB0_37
LBB0_36:                                ; %L694
                                        ;   in Loop: Header=BB0_37 Depth=1
	add	x14, x14, #1
	add	x16, x16, x13
	cmp	x14, x4
	b.gt	LBB0_47
LBB0_37:                                ; %L139
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_40 Depth 2
                                        ;     Child Loop BB0_43 Depth 2
	add	x17, x9, x14, lsl #3
	cmp	x3, #16
	b.ge	LBB0_39
; %bb.38:                               ;   in Loop: Header=BB0_37 Depth=1
	mov	w0, #1                          ; =0x1
	cmp	x0, x3
	b.gt	LBB0_36
	b	LBB0_42
LBB0_39:                                ; %L154.lr.ph
                                        ;   in Loop: Header=BB0_37 Depth=1
	ldp	s1, s2, [x17, #-8]
	mov	x0, x8
	mov	x2, x16
	mov	w1, #16                         ; =0x10
LBB0_40:                                ; %L154
                                        ;   Parent Loop BB0_37 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	mov	x5, x0
	ld2	{ v5.4s, v6.4s }, [x5], #32
	ld2	{ v3.4s, v4.4s }, [x5]
	add	x6, x0, #64
	ld2	{ v16.4s, v17.4s }, [x6]
	add	x7, x0, #96
	ld2	{ v18.4s, v19.4s }, [x7]
	mov	x19, x2
	ld2	{ v20.4s, v21.4s }, [x19], #32
	ld2	{ v22.4s, v23.4s }, [x19]
	add	x19, x2, #64
	ld2	{ v24.4s, v25.4s }, [x19]
	add	x19, x2, #96
	ld2	{ v26.4s, v27.4s }, [x19]
	fmla	v5.4s, v20.4s, v1.s[0]
	fmla	v3.4s, v22.4s, v1.s[0]
	fmla	v16.4s, v24.4s, v1.s[0]
	fmla	v18.4s, v26.4s, v1.s[0]
	fmls	v18.4s, v27.4s, v2.s[0]
	fmls	v16.4s, v25.4s, v2.s[0]
	fmls	v3.4s, v23.4s, v2.s[0]
	fmls	v5.4s, v21.4s, v2.s[0]
	fmla	v6.4s, v20.4s, v2.s[0]
	fmla	v6.4s, v21.4s, v1.s[0]
	st2	{ v5.4s, v6.4s }, [x0]
	fmla	v4.4s, v22.4s, v2.s[0]
	fmla	v4.4s, v23.4s, v1.s[0]
	st2	{ v3.4s, v4.4s }, [x5]
	fmla	v17.4s, v24.4s, v2.s[0]
	fmla	v17.4s, v25.4s, v1.s[0]
	st2	{ v16.4s, v17.4s }, [x6]
	fmla	v19.4s, v26.4s, v2.s[0]
	fmla	v19.4s, v27.4s, v1.s[0]
	st2	{ v18.4s, v19.4s }, [x7]
	add	x1, x1, #16
	add	x2, x2, #128
	add	x0, x0, #128
	cmp	x1, x3
	b.le	LBB0_40
; %bb.41:                               ; %L195.preheader.loopexit
                                        ;   in Loop: Header=BB0_37 Depth=1
	sub	x0, x1, #15
	cmp	x0, x3
	b.gt	LBB0_36
LBB0_42:                                ; %L688.lr.ph
                                        ;   in Loop: Header=BB0_37 Depth=1
	lsl	x1, x0, #3
LBB0_43:                                ; %L688
                                        ;   Parent Loop BB0_37 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	add	x2, x15, x1
	add	x5, x16, x1
	ldp	s1, s2, [x5, #-8]
	ldp	s3, s4, [x17, #-8]
	ldp	s6, s5, [x2]
	fmadd	s6, s1, s3, s6
	fmsub	s6, s2, s4, s6
	fmadd	s1, s1, s4, s5
	fmadd	s1, s2, s3, s1
	stp	s6, s1, [x2]
	add	x0, x0, #1
	add	x1, x1, #8
	cmp	x0, x3
	b.le	LBB0_43
	b	LBB0_36
LBB0_44:                                ; %L75
	add	x14, x8, x13, lsl #3
	movi	v1.2d, #0000000000000000
	stur	q1, [x14, #40]
	stur	q1, [x14, #24]
	stur	q1, [x14, #8]
	stur	q1, [x14, #-8]
	sub	x14, x3, x13
	add	x13, x13, #8
	sub	x14, x14, #7
	cmp	x14, #4
	b.lt	LBB0_30
LBB0_45:                                ; %L92
	add	x14, x8, x13, lsl #3
	movi	v1.2d, #0000000000000000
	stur	q1, [x14, #8]
	stur	q1, [x14, #-8]
	sub	x14, x3, x13
	add	x13, x13, #4
	sub	x14, x14, #3
	cmp	x14, #2
	b.lt	LBB0_32
	b	LBB0_31
LBB0_46:
	mov	w14, #1                         ; =0x1
LBB0_47:                                ; %L696.preheader
	cmp	x14, x4
	b.le	LBB0_50
LBB0_48:                                ; %L1257.preheader
	cmp	x3, #16
	b.ge	LBB0_59
; %bb.49:
	mov	w10, #1                         ; =0x1
	b	LBB0_62
LBB0_50:                                ; %L699.lr.ph
	sub	x15, x14, #1
	mul	x11, x11, x15
	add	x10, x10, x11, lsl #3
	sub	x11, x8, #8
	b	LBB0_52
LBB0_51:                                ; %L1254
                                        ;   in Loop: Header=BB0_52 Depth=1
	add	x14, x14, #1
	add	x10, x10, x13
	cmp	x14, x4
	b.gt	LBB0_48
LBB0_52:                                ; %L699
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_55 Depth 2
                                        ;     Child Loop BB0_58 Depth 2
	add	x15, x9, x14, lsl #3
	cmp	x3, #16
	b.ge	LBB0_54
; %bb.53:                               ;   in Loop: Header=BB0_52 Depth=1
	mov	w16, #1                         ; =0x1
	cmp	x16, x3
	b.gt	LBB0_51
	b	LBB0_57
LBB0_54:                                ; %L714.lr.ph
                                        ;   in Loop: Header=BB0_52 Depth=1
	ldp	s1, s2, [x15, #-8]
	mov	x16, x8
	mov	x0, x10
	mov	w17, #16                        ; =0x10
LBB0_55:                                ; %L714
                                        ;   Parent Loop BB0_52 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	mov	x1, x16
	ld2	{ v5.4s, v6.4s }, [x1], #32
	ld2	{ v3.4s, v4.4s }, [x1]
	add	x2, x16, #64
	ld2	{ v16.4s, v17.4s }, [x2]
	add	x5, x16, #96
	ld2	{ v18.4s, v19.4s }, [x5]
	mov	x6, x0
	ld2	{ v20.4s, v21.4s }, [x6], #32
	ld2	{ v22.4s, v23.4s }, [x6]
	add	x6, x0, #64
	ld2	{ v24.4s, v25.4s }, [x6]
	add	x6, x0, #96
	ld2	{ v26.4s, v27.4s }, [x6]
	fmla	v5.4s, v20.4s, v1.s[0]
	fmla	v3.4s, v22.4s, v1.s[0]
	fmla	v16.4s, v24.4s, v1.s[0]
	fmla	v18.4s, v26.4s, v1.s[0]
	fmls	v18.4s, v27.4s, v2.s[0]
	fmls	v16.4s, v25.4s, v2.s[0]
	fmls	v3.4s, v23.4s, v2.s[0]
	fmls	v5.4s, v21.4s, v2.s[0]
	fmla	v6.4s, v20.4s, v2.s[0]
	fmla	v6.4s, v21.4s, v1.s[0]
	st2	{ v5.4s, v6.4s }, [x16]
	fmla	v4.4s, v22.4s, v2.s[0]
	fmla	v4.4s, v23.4s, v1.s[0]
	st2	{ v3.4s, v4.4s }, [x1]
	fmla	v17.4s, v24.4s, v2.s[0]
	fmla	v17.4s, v25.4s, v1.s[0]
	st2	{ v16.4s, v17.4s }, [x2]
	fmla	v19.4s, v26.4s, v2.s[0]
	fmla	v19.4s, v27.4s, v1.s[0]
	st2	{ v18.4s, v19.4s }, [x5]
	add	x17, x17, #16
	add	x0, x0, #128
	add	x16, x16, #128
	cmp	x17, x3
	b.le	LBB0_55
; %bb.56:                               ; %L755.preheader.loopexit
                                        ;   in Loop: Header=BB0_52 Depth=1
	sub	x16, x17, #15
	cmp	x16, x3
	b.gt	LBB0_51
LBB0_57:                                ; %L1248.lr.ph
                                        ;   in Loop: Header=BB0_52 Depth=1
	lsl	x17, x16, #3
LBB0_58:                                ; %L1248
                                        ;   Parent Loop BB0_52 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	add	x0, x11, x17
	add	x1, x10, x17
	ldp	s1, s2, [x1, #-8]
	ldp	s3, s4, [x15, #-8]
	ldp	s6, s5, [x0]
	fmadd	s6, s1, s3, s6
	fmsub	s6, s2, s4, s6
	fmadd	s1, s1, s4, s5
	fmadd	s1, s2, s3, s1
	stp	s6, s1, [x0]
	add	x16, x16, #1
	add	x17, x17, #8
	cmp	x16, x3
	b.le	LBB0_58
	b	LBB0_51
LBB0_59:                                ; %L1262.lr.ph
	mov	w9, #16                         ; =0x10
	mov	x10, x8
LBB0_60:                                ; %L1262
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q1, q2, [x10]
	ldp	q3, q4, [x10, #32]
	ldp	q5, q6, [x10, #64]
	ldp	q7, q16, [x10, #96]
	fmul	v16.4s, v16.4s, v0.s[0]
	fmul	v7.4s, v7.4s, v0.s[0]
	fmul	v6.4s, v6.4s, v0.s[0]
	fmul	v5.4s, v5.4s, v0.s[0]
	fmul	v4.4s, v4.4s, v0.s[0]
	fmul	v3.4s, v3.4s, v0.s[0]
	fmul	v2.4s, v2.4s, v0.s[0]
	fmul	v1.4s, v1.4s, v0.s[0]
	stp	q1, q2, [x10]
	stp	q3, q4, [x10, #32]
	stp	q5, q6, [x10, #64]
	add	x9, x9, #16
	stp	q7, q16, [x10, #96]
	add	x10, x10, #128
	cmp	x9, x3
	b.le	LBB0_60
; %bb.61:                               ; %L1289.preheader.loopexit
	sub	x10, x9, #15
LBB0_62:                                ; %L1289.preheader
	add	x9, x10, #15
	cmp	x9, x3
	b.le	LBB0_64
; %bb.63:
	mov	x9, x10
	b	LBB0_66
LBB0_64:                                ; %L1294.lr.ph
	add	x9, x8, x10, lsl #3
	sub	x11, x9, #8
LBB0_65:                                ; %L1294
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q1, q2, [x11]
	ldp	q3, q4, [x11, #32]
	ldp	q5, q6, [x11, #64]
	ldp	q7, q16, [x11, #96]
	fmul	v16.4s, v16.4s, v0.s[0]
	fmul	v7.4s, v7.4s, v0.s[0]
	fmul	v6.4s, v6.4s, v0.s[0]
	fmul	v5.4s, v5.4s, v0.s[0]
	fmul	v4.4s, v4.4s, v0.s[0]
	fmul	v3.4s, v3.4s, v0.s[0]
	fmul	v2.4s, v2.4s, v0.s[0]
	fmul	v1.4s, v1.4s, v0.s[0]
	stp	q1, q2, [x11]
	stp	q3, q4, [x11, #32]
	stp	q5, q6, [x11, #64]
	add	x9, x10, #16
	add	x13, x10, #31
	stp	q7, q16, [x11, #96]
	add	x11, x11, #128
	mov	x10, x9
	cmp	x13, x3
	b.le	LBB0_65
LBB0_66:                                ; %L1320
	sub	x10, x12, x9
	cmp	x10, #8
	b.ge	LBB0_72
; %bb.67:                               ; %L1349
	cmp	x10, #4
	b.ge	LBB0_73
LBB0_68:                                ; %L1379
	cmp	x10, #2
	b.lt	LBB0_70
LBB0_69:                                ; %L1384
	add	x10, x8, x9, lsl #3
	ldur	q1, [x10, #-8]
	fmul	v1.4s, v1.4s, v0.s[0]
	stur	q1, [x10, #-8]
	add	x9, x9, #2
LBB0_70:                                ; %L1409
	mov	x10, #9223372036854775806       ; =0x7ffffffffffffffe
	sub	x11, x3, x9
	cmp	x11, x10
	b.hi	LBB0_106
; %bb.71:                               ; %L1661
	add	x8, x8, x9, lsl #3
	ldur	d1, [x8, #-8]
	fmul	v0.2s, v1.2s, v0.s[0]
	stur	d0, [x8, #-8]
	b	LBB0_106
LBB0_72:                                ; %L1324
	add	x10, x8, x9, lsl #3
	ldur	q1, [x10, #24]
	ldur	q2, [x10, #40]
	ldur	q3, [x10, #-8]
	ldur	q4, [x10, #8]
	fmul	v4.4s, v4.4s, v0.s[0]
	fmul	v3.4s, v3.4s, v0.s[0]
	fmul	v2.4s, v2.4s, v0.s[0]
	fmul	v1.4s, v1.4s, v0.s[0]
	stur	q1, [x10, #24]
	stur	q2, [x10, #40]
	stur	q3, [x10, #-8]
	stur	q4, [x10, #8]
	sub	x10, x3, x9
	add	x9, x9, #8
	sub	x10, x10, #7
	cmp	x10, #4
	b.lt	LBB0_68
LBB0_73:                                ; %L1354
	add	x10, x8, x9, lsl #3
	ldur	q1, [x10, #-8]
	ldur	q2, [x10, #8]
	fmul	v2.4s, v2.4s, v0.s[0]
	fmul	v1.4s, v1.4s, v0.s[0]
	stur	q1, [x10, #-8]
	stur	q2, [x10, #8]
	sub	x10, x3, x9
	add	x9, x9, #4
	sub	x10, x10, #3
	cmp	x10, #2
	b.lt	LBB0_70
	b	LBB0_69
LBB0_74:
	movi	v2.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
LBB0_75:                                ; %L1848
	lsl	x13, x12, #3
	fcmp	s1, #0.0
	b.eq	LBB0_77
; %bb.76:                               ; %L1855
	add	x14, x8, x13
	sub	x15, x14, #8
	ld2	{ v18.4s, v19.4s }, [x15]
	add	x14, x14, #24
	ld2	{ v20.4s, v21.4s }, [x14]
	fmul	v6.4s, v20.4s, v1.s[0]
	fmul	v16.4s, v18.4s, v1.s[0]
	fmul	v7.4s, v21.4s, v1.s[0]
	fmul	v17.4s, v19.4s, v1.s[0]
	b	LBB0_78
LBB0_77:
	movi	v16.4s, #128, lsl #24
	movi	v6.4s, #128, lsl #24
	mov	v17.16b, v16.16b
	mov	v7.16b, v16.16b
LBB0_78:                                ; %L1869
	fmla	v6.4s, v5.4s, v0.s[0]
	fmla	v7.4s, v4.4s, v0.s[0]
	fmla	v16.4s, v3.4s, v0.s[0]
	fmla	v17.4s, v2.4s, v0.s[0]
	add	x13, x8, x13
	sub	x14, x13, #8
	st2	{ v16.4s, v17.4s }, [x14]
	add	x13, x13, #24
	st2	{ v6.4s, v7.4s }, [x13]
	add	x12, x12, #8
LBB0_79:                                ; %L1887
	add	x13, x12, #3
	cmp	x13, x3
	b.gt	LBB0_88
; %bb.80:                               ; %L1892
	cmp	x4, #1
	b.lt	LBB0_83
; %bb.81:                               ; %L1910.preheader
	bic	x13, x4, x4, asr #63
	add	x14, x10, x12, lsl #3
	sub	x14, x14, #8
	lsl	x15, x11, #3
	add	x16, x9, #4
	movi	v2.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
LBB0_82:                                ; %L1910
                                        ; =>This Inner Loop Header: Depth=1
	ldp	s4, s5, [x16, #-4]
	ld2	{ v6.4s, v7.4s }, [x14], x15
	fmla	v3.4s, v6.4s, v4.s[0]
	fmls	v3.4s, v7.4s, v5.s[0]
	fmla	v2.4s, v6.4s, v5.s[0]
	fmla	v2.4s, v7.4s, v4.s[0]
	add	x16, x16, #8
	subs	x13, x13, #1
	b.ne	LBB0_82
	b	LBB0_84
LBB0_83:
	movi	v2.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
LBB0_84:                                ; %L1948
	lsl	x13, x12, #3
	fcmp	s1, #0.0
	b.eq	LBB0_86
; %bb.85:                               ; %L1955
	add	x14, x8, x13
	sub	x14, x14, #8
	ld2	{ v6.4s, v7.4s }, [x14]
	fmul	v4.4s, v6.4s, v1.s[0]
	fmul	v5.4s, v7.4s, v1.s[0]
	b	LBB0_87
LBB0_86:
	movi	v4.4s, #128, lsl #24
	mov	v5.16b, v4.16b
LBB0_87:                                ; %L1969
	fmla	v4.4s, v3.4s, v0.s[0]
	fmla	v5.4s, v2.4s, v0.s[0]
	add	x13, x8, x13
	sub	x13, x13, #8
	st2	{ v4.4s, v5.4s }, [x13]
	add	x12, x12, #4
LBB0_88:                                ; %L1987
	add	x13, x12, #1
	cmp	x13, x3
	b.gt	LBB0_97
; %bb.89:                               ; %L1992
	cmp	x4, #1
	b.lt	LBB0_92
; %bb.90:                               ; %L2010.preheader
	bic	x13, x4, x4, asr #63
	add	x14, x10, x12, lsl #3
	sub	x14, x14, #8
	lsl	x15, x11, #3
	add	x16, x9, #4
	movi	d2, #0000000000000000
	movi	d3, #0000000000000000
LBB0_91:                                ; %L2010
                                        ; =>This Inner Loop Header: Depth=1
	ldp	s4, s5, [x16, #-4]
	ld2	{ v6.2s, v7.2s }, [x14], x15
	fmla	v3.2s, v6.2s, v4.s[0]
	fmls	v3.2s, v7.2s, v5.s[0]
	fmla	v2.2s, v6.2s, v5.s[0]
	fmla	v2.2s, v7.2s, v4.s[0]
	add	x16, x16, #8
	subs	x13, x13, #1
	b.ne	LBB0_91
	b	LBB0_93
LBB0_92:
	movi	d2, #0000000000000000
	movi	d3, #0000000000000000
LBB0_93:                                ; %L2048
	lsl	x13, x12, #3
	fcmp	s1, #0.0
	b.eq	LBB0_95
; %bb.94:                               ; %L2055
	add	x14, x8, x13
	sub	x14, x14, #8
	ld2	{ v6.2s, v7.2s }, [x14]
	fmul	v4.2s, v6.2s, v1.s[0]
	fmul	v5.2s, v7.2s, v1.s[0]
	b	LBB0_96
LBB0_95:
	movi	v4.2s, #128, lsl #24
	fmov	d5, d4
LBB0_96:                                ; %L2069
	fmla	v4.2s, v3.2s, v0.s[0]
	fmla	v5.2s, v2.2s, v0.s[0]
	add	x13, x8, x13
	sub	x13, x13, #8
	st2	{ v4.2s, v5.2s }, [x13]
	add	x12, x12, #2
LBB0_97:                                ; %L2087
	cmp	x12, x3
	b.gt	LBB0_106
; %bb.98:                               ; %L2092
	cmp	x4, #1
	b.lt	LBB0_101
; %bb.99:                               ; %L2110.preheader
	bic	x13, x4, x4, asr #63
	add	x10, x10, x12, lsl #3
	sub	x10, x10, #8
	lsl	x11, x11, #3
	add	x9, x9, #4
	movi	d2, #0000000000000000
	movi	d3, #0000000000000000
LBB0_100:                               ; %L2110
                                        ; =>This Inner Loop Header: Depth=1
	ldp	s4, s5, [x9, #-4]
	ldr	d6, [x10]
	fmla	v3.2s, v4.2s, v6.2s
	fmls	v3.2s, v5.2s, v6.s[1]
	fmla	v2.2s, v5.2s, v6.2s
	fmla	v2.2s, v4.2s, v6.s[1]
	add	x10, x10, x11
	add	x9, x9, #8
	subs	x13, x13, #1
	b.ne	LBB0_100
	b	LBB0_102
LBB0_101:
	movi	d2, #0000000000000000
	movi	d3, #0000000000000000
LBB0_102:                               ; %L2148
	lsl	x9, x12, #3
	fcmp	s1, #0.0
	b.eq	LBB0_104
; %bb.103:                              ; %L2155
	add	x10, x8, x9
	ldur	d5, [x10, #-8]
	fmul	v4.2s, v1.2s, v5.2s
	fmul	v1.2s, v1.2s, v5.s[1]
	b	LBB0_105
LBB0_104:
	movi	v4.2s, #128, lsl #24
	movi	v1.2s, #128, lsl #24
LBB0_105:                               ; %L2169
	fmla	v4.2s, v3.2s, v0.2s
	fmla	v1.2s, v2.2s, v0.2s
	zip1	v0.2s, v4.2s, v1.2s
	add	x8, x8, x9
	stur	d0, [x8, #-8]
LBB0_106:                               ; %L2194
	ldp	x29, x30, [sp, #32]             ; 16-byte Folded Reload
	ldp	x20, x19, [sp, #16]             ; 16-byte Folded Reload
	ldp	d9, d8, [sp], #48               ; 16-byte Folded Reload
	ret
LBB0_107:                               ; %L4
Lloh0:
	adrp	x0, "l_jl_sym#gemv!#8745.jit"@PAGE
Lloh1:
	add	x0, x0, "l_jl_sym#gemv!#8745.jit"@PAGEOFF
	mov	x1, x3
	bl	_j_throw_vectorized_length_8744
LBB0_108:                               ; %L9
Lloh2:
	adrp	x0, "l_jl_sym#gemv!#8745.jit"@PAGE
Lloh3:
	add	x0, x0, "l_jl_sym#gemv!#8745.jit"@PAGEOFF
	mov	x1, x4
	bl	_j_throw_vectorized_length_8744
	.loh AdrpAdd	Lloh0, Lloh1
	.loh AdrpAdd	Lloh2, Lloh3
                                        ; -- End function
.set "l_jl_sym#gemv!#8745.jit", 4379089112
.subsections_via_symbols
