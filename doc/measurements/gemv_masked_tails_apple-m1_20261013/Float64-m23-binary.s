	.build_version macos, 14, 0
	.section	__TEXT,__text,regular,pure_instructions
	.globl	"_julia_rest!_10703"            ; -- Begin function julia_rest!_10703
	.p2align	2
"_julia_rest!_10703":                   ; @"julia_rest!_10703"
; Function Signature: rest!(Base.Val{:binary}, Base.Val{8}, Base.Val{2}, Float64, Array{Float64, 2}, Array{Float64, 1}, Float64, Array{Float64, 1}, Int64)
; %bb.0:                                ; %top
	;DEBUG_VALUE: rest!:alpha <- $d0
	;DEBUG_VALUE: rest!:A <- [$x0+0]
	;DEBUG_VALUE: rest!:x <- [$x1+0]
	;DEBUG_VALUE: rest!:beta <- $d1
	;DEBUG_VALUE: rest!:y <- [$x2+0]
	;DEBUG_VALUE: rest!:y <- [$x2+0]
	;DEBUG_VALUE: rest!:tail <- $x3
	;DEBUG_VALUE: rest!:tail <- $x3
	stp	x29, x30, [sp, #-16]!           ; 16-byte Folded Spill
	mov	x29, sp
                                        ; kill: def $d1 killed $d1 def $q1
	;DEBUG_VALUE: rest!:A <- [$x0+0]
	;DEBUG_VALUE: rest!:x <- [$x1+0]
	;DEBUG_VALUE: rest!:beta <- $d1
                                        ; kill: def $d0 killed $d0 def $q0
	;DEBUG_VALUE: rest!:alpha <- $d0
	ldr	x12, [x0]
	ldr	x9, [x1]
	ldr	x8, [x2]
	ldp	x11, x10, [x0, #16]
	cmp	x3, #3
	b.gt	LBB0_9
; %bb.1:                                ; %top
	cmp	x3, #1
	b.gt	LBB0_17
; %bb.2:                                ; %top
	cbz	x3, LBB0_31
; %bb.3:                                ; %top
	cmp	x3, #1
	b.ne	LBB0_112
; %bb.4:                                ; %L113
	movi.2d	v17, #0000000000000000
	cmp	x10, #1
	b.lt	LBB0_78
; %bb.5:                                ; %L130.preheader
	movi.2d	v3, #0000000000000000
	add	x12, x12, #128
	movi	d2, #0000000000000000
	lsl	x11, x11, #3
	movi.2d	v5, #0000000000000000
	movi.2d	v4, #0000000000000000
	bic	x10, x10, x10, asr #63
	movi.2d	v6, #0000000000000000
	movi.2d	v7, #0000000000000000
	movi.2d	v16, #0000000000000000
	movi.2d	v18, #0000000000000000
	movi.2d	v19, #0000000000000000
LBB0_6:                                 ; %L130
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q20, q21, [x12, #-128]
	ldp	q23, q22, [x12, #-96]
	ldr	d24, [x9], #8
	fmla.2d	v18, v23, v24[0]
	fmla.2d	v16, v21, v24[0]
	fmla.2d	v7, v20, v24[0]
	fmla.2d	v19, v22, v24[0]
	ldp	q20, q21, [x12, #-64]
	ldp	q23, q22, [x12, #-32]
	fmla.2d	v4, v23, v24[0]
	fmla.2d	v5, v21, v24[0]
	fmla.2d	v3, v20, v24[0]
	fmla.2d	v6, v22, v24[0]
	ldr	d20, [x12]
	fmadd	d2, d20, d24, d2
	add	x12, x12, x11
	subs	x10, x10, #1
	b.ne	LBB0_6
; %bb.7:                                ; %L177
	fcmp	d1, #0.0
	b.eq	LBB0_79
LBB0_8:                                 ; %L184
	ldp	q17, q22, [x8]
	ldp	q21, q20, [x8, #32]
	fmul.2d	v20, v20, v1[0]
	fmul.2d	v21, v21, v1[0]
	fmul.2d	v22, v22, v1[0]
	fmul.2d	v17, v17, v1[0]
	b	LBB0_80
LBB0_9:                                 ; %top
	cmp	x3, #5
	b.gt	LBB0_24
; %bb.10:                               ; %top
	cmp	x3, #4
	b.eq	LBB0_36
; %bb.11:                               ; %top
	cmp	x3, #5
	b.ne	LBB0_112
; %bb.12:                               ; %L627
	movi.2d	v17, #0000000000000000
	cmp	x10, #1
	b.lt	LBB0_82
; %bb.13:                               ; %L645.preheader
	movi.2d	v3, #0000000000000000
	add	x12, x12, #128
	movi	d2, #0000000000000000
	lsl	x11, x11, #3
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	bic	x10, x10, x10, asr #63
	movi.2d	v7, #0000000000000000
	movi.2d	v6, #0000000000000000
	movi.2d	v16, #0000000000000000
	movi.2d	v18, #0000000000000000
	movi.2d	v19, #0000000000000000
	movi.2d	v20, #0000000000000000
	movi.2d	v21, #0000000000000000
LBB0_14:                                ; %L645
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q22, q23, [x12, #-128]
	ldp	q25, q24, [x12, #-96]
	ldr	d26, [x9], #8
	fmla.2d	v20, v25, v26[0]
	fmla.2d	v19, v23, v26[0]
	fmla.2d	v18, v22, v26[0]
	fmla.2d	v21, v24, v26[0]
	ldp	q22, q23, [x12, #-64]
	ldp	q25, q24, [x12, #-32]
	fmla.2d	v6, v25, v26[0]
	fmla.2d	v7, v23, v26[0]
	fmla.2d	v5, v22, v26[0]
	fmla.2d	v16, v24, v26[0]
	ldp	q22, q23, [x12]
	fmla.2d	v4, v23, v26[0]
	fmla.2d	v3, v22, v26[0]
	ldr	d22, [x12, #32]
	fmadd	d2, d22, d26, d2
	add	x12, x12, x11
	subs	x10, x10, #1
	b.ne	LBB0_14
; %bb.15:                               ; %L703
	fcmp	d1, #0.0
	b.eq	LBB0_83
LBB0_16:                                ; %L711
	ldp	q17, q24, [x8]
	ldp	q23, q22, [x8, #32]
	fmul.2d	v22, v22, v1[0]
	fmul.2d	v23, v23, v1[0]
	fmul.2d	v24, v24, v1[0]
	fmul.2d	v17, v17, v1[0]
	b	LBB0_84
LBB0_17:                                ; %top
	cmp	x3, #2
	b.eq	LBB0_41
; %bb.18:                               ; %top
	cmp	x3, #3
	b.ne	LBB0_112
; %bb.19:                               ; %L355
	movi.2d	v16, #0000000000000000
	cmp	x10, #1
	b.lt	LBB0_86
; %bb.20:                               ; %L373.preheader
	movi.2d	v3, #0000000000000000
	add	x12, x12, #128
	movi	d2, #0000000000000000
	lsl	x11, x11, #3
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	bic	x10, x10, x10, asr #63
	movi.2d	v6, #0000000000000000
	movi.2d	v7, #0000000000000000
	movi.2d	v17, #0000000000000000
	movi.2d	v18, #0000000000000000
	movi.2d	v19, #0000000000000000
	movi.2d	v20, #0000000000000000
LBB0_21:                                ; %L373
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q21, q22, [x12, #-128]
	ldp	q24, q23, [x12, #-96]
	ldr	d25, [x9], #8
	fmla.2d	v19, v24, v25[0]
	fmla.2d	v18, v22, v25[0]
	fmla.2d	v17, v21, v25[0]
	fmla.2d	v20, v23, v25[0]
	ldp	q21, q22, [x12, #-64]
	ldp	q24, q23, [x12, #-32]
	fmla.2d	v6, v24, v25[0]
	fmla.2d	v5, v22, v25[0]
	fmla.2d	v4, v21, v25[0]
	fmla.2d	v7, v23, v25[0]
	ldr	q21, [x12]
	fmla.2d	v3, v21, v25[0]
	ldr	d21, [x12, #16]
	fmadd	d2, d21, d25, d2
	add	x12, x12, x11
	subs	x10, x10, #1
	b.ne	LBB0_21
; %bb.22:                               ; %L431
	fcmp	d1, #0.0
	b.eq	LBB0_87
LBB0_23:                                ; %L439
	ldp	q16, q23, [x8]
	ldp	q22, q21, [x8, #32]
	fmul.2d	v21, v21, v1[0]
	fmul.2d	v22, v22, v1[0]
	fmul.2d	v23, v23, v1[0]
	fmul.2d	v16, v16, v1[0]
	b	LBB0_88
LBB0_24:                                ; %top
	cmp	x3, #6
	b.eq	LBB0_46
; %bb.25:                               ; %top
	cmp	x3, #7
	b.ne	LBB0_112
; %bb.26:                               ; %L929
	movi.2d	v18, #0000000000000000
	cmp	x10, #1
	b.lt	LBB0_90
; %bb.27:                               ; %L948.preheader
	movi.2d	v3, #0000000000000000
	add	x12, x12, #176
	movi	d2, #0000000000000000
	lsl	x11, x11, #3
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	bic	x10, x10, x10, asr #63
	movi.2d	v6, #0000000000000000
	movi.2d	v16, #0000000000000000
	movi.2d	v7, #0000000000000000
	movi.2d	v17, #0000000000000000
	movi.2d	v19, #0000000000000000
	movi.2d	v20, #0000000000000000
	movi.2d	v21, #0000000000000000
	movi.2d	v22, #0000000000000000
LBB0_28:                                ; %L948
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q23, q24, [x12, #-176]
	ldp	q26, q25, [x12, #-144]
	ldr	d27, [x9], #8
	fmla.2d	v21, v26, v27[0]
	fmla.2d	v20, v24, v27[0]
	fmla.2d	v19, v23, v27[0]
	fmla.2d	v22, v25, v27[0]
	ldp	q23, q24, [x12, #-112]
	ldp	q26, q25, [x12, #-80]
	fmla.2d	v7, v26, v27[0]
	fmla.2d	v16, v24, v27[0]
	fmla.2d	v6, v23, v27[0]
	fmla.2d	v17, v25, v27[0]
	ldp	q23, q24, [x12, #-48]
	fmla.2d	v5, v24, v27[0]
	fmla.2d	v4, v23, v27[0]
	ldur	q23, [x12, #-16]
	fmla.2d	v3, v23, v27[0]
	ldr	d23, [x12]
	fmadd	d2, d23, d27, d2
	add	x12, x12, x11
	subs	x10, x10, #1
	b.ne	LBB0_28
; %bb.29:                               ; %L1017
	fcmp	d1, #0.0
	b.eq	LBB0_91
LBB0_30:                                ; %L1026
	ldp	q18, q25, [x8]
	ldp	q24, q23, [x8, #32]
	fmul.2d	v23, v23, v1[0]
	fmul.2d	v24, v24, v1[0]
	fmul.2d	v25, v25, v1[0]
	fmul.2d	v18, v18, v1[0]
	b	LBB0_92
LBB0_31:                                ; %L22
	movi.2d	v16, #0000000000000000
	movi.2d	v2, #0000000000000000
	cmp	x10, #1
	b.lt	LBB0_51
; %bb.32:                               ; %L38.preheader
	add	x12, x12, #64
	movi.2d	v4, #0000000000000000
	lsl	x11, x11, #3
	movi.2d	v3, #0000000000000000
	movi.2d	v5, #0000000000000000
	bic	x10, x10, x10, asr #63
	movi.2d	v6, #0000000000000000
	movi.2d	v7, #0000000000000000
	movi.2d	v17, #0000000000000000
	movi.2d	v18, #0000000000000000
LBB0_33:                                ; %L38
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q20, q19, [x12, #-32]
	ldp	q21, q22, [x12, #-64]
	ld1r.2d	{ v23 }, [x9], #8
	fmla.2d	v7, v23, v22
	fmla.2d	v6, v23, v21
	fmla.2d	v17, v23, v20
	fmla.2d	v18, v23, v19
	ldp	q20, q19, [x12, #32]
	ldp	q21, q22, [x12]
	fmla.2d	v4, v23, v22
	fmla.2d	v2, v23, v21
	fmla.2d	v3, v23, v20
	fmla.2d	v5, v23, v19
	add	x12, x12, x11
	subs	x10, x10, #1
	b.ne	LBB0_33
; %bb.34:                               ; %L74
	fcmp	d1, #0.0
	b.eq	LBB0_52
LBB0_35:                                ; %L80
	ldp	q16, q21, [x8]
	ldp	q20, q19, [x8, #32]
	fmul.2d	v19, v19, v1[0]
	fmul.2d	v20, v20, v1[0]
	fmul.2d	v21, v21, v1[0]
	fmul.2d	v16, v16, v1[0]
	b	LBB0_53
LBB0_36:                                ; %L506
	movi.2d	v18, #0000000000000000
	movi.2d	v2, #0000000000000000
	cmp	x10, #1
	b.lt	LBB0_55
; %bb.37:                               ; %L523.preheader
	add	x12, x12, #128
	movi.2d	v3, #0000000000000000
	lsl	x11, x11, #3
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	bic	x10, x10, x10, asr #63
	movi.2d	v6, #0000000000000000
	movi.2d	v7, #0000000000000000
	movi.2d	v16, #0000000000000000
	movi.2d	v17, #0000000000000000
	movi.2d	v19, #0000000000000000
	movi.2d	v20, #0000000000000000
LBB0_38:                                ; %L523
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q22, q21, [x12, #-96]
	ldp	q23, q24, [x12, #-128]
	ld1r.2d	{ v25 }, [x9], #8
	fmla.2d	v17, v25, v24
	fmla.2d	v16, v25, v23
	fmla.2d	v19, v25, v22
	fmla.2d	v20, v25, v21
	ldp	q22, q21, [x12, #-32]
	ldp	q23, q24, [x12, #-64]
	fmla.2d	v5, v25, v24
	fmla.2d	v4, v25, v23
	fmla.2d	v6, v25, v22
	fmla.2d	v7, v25, v21
	ldp	q21, q22, [x12]
	fmla.2d	v3, v25, v22
	fmla.2d	v2, v25, v21
	add	x12, x12, x11
	subs	x10, x10, #1
	b.ne	LBB0_38
; %bb.39:                               ; %L570
	fcmp	d1, #0.0
	b.eq	LBB0_56
LBB0_40:                                ; %L577
	ldp	q18, q23, [x8]
	ldp	q22, q21, [x8, #32]
	fmul.2d	v21, v21, v1[0]
	fmul.2d	v22, v22, v1[0]
	fmul.2d	v23, v23, v1[0]
	fmul.2d	v18, v18, v1[0]
	b	LBB0_57
LBB0_41:                                ; %L234
	movi.2d	v17, #0000000000000000
	movi.2d	v2, #0000000000000000
	cmp	x10, #1
	b.lt	LBB0_59
; %bb.42:                               ; %L251.preheader
	add	x12, x12, #128
	movi.2d	v3, #0000000000000000
	lsl	x11, x11, #3
	movi.2d	v5, #0000000000000000
	movi.2d	v4, #0000000000000000
	bic	x10, x10, x10, asr #63
	movi.2d	v6, #0000000000000000
	movi.2d	v7, #0000000000000000
	movi.2d	v16, #0000000000000000
	movi.2d	v18, #0000000000000000
	movi.2d	v19, #0000000000000000
LBB0_43:                                ; %L251
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q21, q20, [x12, #-96]
	ldp	q22, q23, [x12, #-128]
	ld1r.2d	{ v24 }, [x9], #8
	fmla.2d	v16, v24, v23
	fmla.2d	v7, v24, v22
	fmla.2d	v18, v24, v21
	fmla.2d	v19, v24, v20
	ldp	q21, q20, [x12, #-32]
	ldp	q22, q23, [x12, #-64]
	fmla.2d	v5, v24, v23
	fmla.2d	v3, v24, v22
	fmla.2d	v4, v24, v21
	fmla.2d	v6, v24, v20
	ldr	q20, [x12]
	fmla.2d	v2, v24, v20
	add	x12, x12, x11
	subs	x10, x10, #1
	b.ne	LBB0_43
; %bb.44:                               ; %L298
	fcmp	d1, #0.0
	b.eq	LBB0_60
LBB0_45:                                ; %L305
	ldp	q17, q22, [x8]
	ldp	q21, q20, [x8, #32]
	fmul.2d	v20, v20, v1[0]
	fmul.2d	v21, v21, v1[0]
	fmul.2d	v22, v22, v1[0]
	fmul.2d	v17, v17, v1[0]
	b	LBB0_61
LBB0_46:                                ; %L778
	movi.2d	v17, #0000000000000000
	movi.2d	v2, #0000000000000000
	cmp	x10, #1
	b.lt	LBB0_63
; %bb.47:                               ; %L796.preheader
	add	x12, x12, #128
	movi.2d	v3, #0000000000000000
	lsl	x11, x11, #3
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	bic	x10, x10, x10, asr #63
	movi.2d	v7, #0000000000000000
	movi.2d	v6, #0000000000000000
	movi.2d	v16, #0000000000000000
	movi.2d	v18, #0000000000000000
	movi.2d	v19, #0000000000000000
	movi.2d	v20, #0000000000000000
	movi.2d	v21, #0000000000000000
LBB0_48:                                ; %L796
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q23, q22, [x12, #-96]
	ldp	q24, q25, [x12, #-128]
	ld1r.2d	{ v26 }, [x9], #8
	fmla.2d	v19, v26, v25
	fmla.2d	v18, v26, v24
	fmla.2d	v20, v26, v23
	fmla.2d	v21, v26, v22
	ldp	q23, q22, [x12, #-32]
	ldp	q24, q25, [x12, #-64]
	fmla.2d	v7, v26, v25
	fmla.2d	v5, v26, v24
	fmla.2d	v6, v26, v23
	fmla.2d	v16, v26, v22
	ldp	q22, q23, [x12]
	fmla.2d	v4, v26, v23
	fmla.2d	v3, v26, v22
	ldr	q22, [x12, #32]
	fmla.2d	v2, v26, v22
	add	x12, x12, x11
	subs	x10, x10, #1
	b.ne	LBB0_48
; %bb.49:                               ; %L854
	fcmp	d1, #0.0
	b.eq	LBB0_64
LBB0_50:                                ; %L862
	ldp	q17, q24, [x8]
	ldp	q23, q22, [x8, #32]
	fmul.2d	v22, v22, v1[0]
	fmul.2d	v23, v23, v1[0]
	fmul.2d	v24, v24, v1[0]
	fmul.2d	v17, v17, v1[0]
	b	LBB0_65
LBB0_51:
	movi.2d	v4, #0000000000000000
	movi.2d	v3, #0000000000000000
	movi.2d	v5, #0000000000000000
	movi.2d	v6, #0000000000000000
	movi.2d	v7, #0000000000000000
	movi.2d	v17, #0000000000000000
	movi.2d	v18, #0000000000000000
	fcmp	d1, #0.0
	b.ne	LBB0_35
LBB0_52:
	fneg.2d	v16, v16
	mov.16b	v21, v16
	mov.16b	v20, v16
	mov.16b	v19, v16
LBB0_53:                                ; %L86
	fmla.2d	v19, v18, v0[0]
	fmla.2d	v20, v17, v0[0]
	fmla.2d	v16, v6, v0[0]
	fmla.2d	v21, v7, v0[0]
	stp	q16, q21, [x8]
	stp	q20, q19, [x8, #32]
	fcmp	d1, #0.0
	b.eq	LBB0_67
; %bb.54:                               ; %L97
	ldp	q17, q16, [x8, #64]
	ldp	q7, q6, [x8, #96]
	fmul.2d	v6, v6, v1[0]
	fmul.2d	v7, v7, v1[0]
	fmul.2d	v16, v16, v1[0]
	fmul.2d	v1, v17, v1[0]
	b	LBB0_68
LBB0_55:
	movi.2d	v3, #0000000000000000
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	movi.2d	v6, #0000000000000000
	movi.2d	v7, #0000000000000000
	movi.2d	v16, #0000000000000000
	movi.2d	v17, #0000000000000000
	movi.2d	v19, #0000000000000000
	movi.2d	v20, #0000000000000000
	fcmp	d1, #0.0
	b.ne	LBB0_40
LBB0_56:
	fneg.2d	v18, v18
	mov.16b	v23, v18
	mov.16b	v22, v18
	mov.16b	v21, v18
LBB0_57:                                ; %L583
	fmla.2d	v21, v20, v0[0]
	fmla.2d	v22, v19, v0[0]
	fmla.2d	v18, v16, v0[0]
	fmla.2d	v23, v17, v0[0]
	stp	q18, q23, [x8]
	stp	q22, q21, [x8, #32]
	fcmp	d1, #0.0
	b.eq	LBB0_69
; %bb.58:                               ; %L611
	ldp	q17, q16, [x8, #64]
	ldp	q19, q18, [x8, #96]
	fmul.2d	v19, v19, v1[0]
	fmul.2d	v17, v17, v1[0]
	fmul.2d	v16, v16, v1[0]
	fmul.2d	v18, v18, v1[0]
	fmla.2d	v18, v7, v0[0]
	fmla.2d	v16, v5, v0[0]
	fmla.2d	v17, v4, v0[0]
	fmla.2d	v19, v6, v0[0]
	stp	q17, q16, [x8, #64]
	stp	q19, q18, [x8, #96]
	ldp	q5, q4, [x8, #128]
	fmul.2d	v4, v4, v1[0]
	fmul.2d	v1, v5, v1[0]
	b	LBB0_70
LBB0_59:
	movi.2d	v3, #0000000000000000
	movi.2d	v5, #0000000000000000
	movi.2d	v4, #0000000000000000
	movi.2d	v6, #0000000000000000
	movi.2d	v7, #0000000000000000
	movi.2d	v16, #0000000000000000
	movi.2d	v18, #0000000000000000
	movi.2d	v19, #0000000000000000
	fcmp	d1, #0.0
	b.ne	LBB0_45
LBB0_60:
	fneg.2d	v17, v17
	mov.16b	v22, v17
	mov.16b	v21, v17
	mov.16b	v20, v17
LBB0_61:                                ; %L311
	fmla.2d	v20, v19, v0[0]
	fmla.2d	v21, v18, v0[0]
	fmla.2d	v17, v7, v0[0]
	fmla.2d	v22, v16, v0[0]
	stp	q17, q22, [x8]
	stp	q21, q20, [x8, #32]
	fcmp	d1, #0.0
	b.eq	LBB0_71
; %bb.62:                               ; %L339
	ldp	q16, q7, [x8, #64]
	ldp	q18, q17, [x8, #96]
	fmul.2d	v18, v18, v1[0]
	fmul.2d	v16, v16, v1[0]
	fmul.2d	v7, v7, v1[0]
	fmul.2d	v17, v17, v1[0]
	fmla.2d	v17, v6, v0[0]
	fmla.2d	v7, v5, v0[0]
	fmla.2d	v16, v3, v0[0]
	fmla.2d	v18, v4, v0[0]
	stp	q16, q7, [x8, #64]
	stp	q18, q17, [x8, #96]
	ldr	q3, [x8, #128]
	fmul.2d	v1, v3, v1[0]
	b	LBB0_72
LBB0_63:
	movi.2d	v3, #0000000000000000
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	movi.2d	v7, #0000000000000000
	movi.2d	v6, #0000000000000000
	movi.2d	v16, #0000000000000000
	movi.2d	v18, #0000000000000000
	movi.2d	v19, #0000000000000000
	movi.2d	v20, #0000000000000000
	movi.2d	v21, #0000000000000000
	fcmp	d1, #0.0
	b.ne	LBB0_50
LBB0_64:
	fneg.2d	v17, v17
	mov.16b	v24, v17
	mov.16b	v23, v17
	mov.16b	v22, v17
LBB0_65:                                ; %L868
	fmla.2d	v22, v21, v0[0]
	fmla.2d	v23, v20, v0[0]
	fmla.2d	v17, v18, v0[0]
	fmla.2d	v24, v19, v0[0]
	stp	q17, q24, [x8]
	stp	q23, q22, [x8, #32]
	fcmp	d1, #0.0
	b.eq	LBB0_73
; %bb.66:                               ; %L896
	ldp	q18, q17, [x8, #64]
	ldp	q20, q19, [x8, #96]
	fmul.2d	v20, v20, v1[0]
	fmul.2d	v18, v18, v1[0]
	fmul.2d	v17, v17, v1[0]
	fmul.2d	v19, v19, v1[0]
	fmla.2d	v19, v16, v0[0]
	fmla.2d	v17, v7, v0[0]
	fmla.2d	v18, v5, v0[0]
	fmla.2d	v20, v6, v0[0]
	stp	q18, q17, [x8, #64]
	stp	q20, q19, [x8, #96]
	ldp	q5, q6, [x8, #128]
	fmul.2d	v6, v6, v1[0]
	fmul.2d	v5, v5, v1[0]
	b	LBB0_74
LBB0_67:
	movi.2d	v1, #0000000000000000
	fneg.2d	v1, v1
	mov.16b	v16, v1
	mov.16b	v7, v1
	mov.16b	v6, v1
LBB0_68:                                ; %L103
	fmla.2d	v6, v5, v0[0]
	fmla.2d	v16, v4, v0[0]
	fmla.2d	v1, v2, v0[0]
	stp	q1, q16, [x8, #64]
	fmla.2d	v7, v3, v0[0]
	stp	q7, q6, [x8, #96]
	b	LBB0_111
LBB0_69:                                ; %L609
	fmul.2d	v1, v7, v0[0]
	fmul.2d	v6, v6, v0[0]
	fmul.2d	v5, v5, v0[0]
	fmul.2d	v4, v4, v0[0]
	stp	q4, q5, [x8, #64]
	stp	q6, q1, [x8, #96]
	movi.2d	v1, #0000000000000000
	fneg.2d	v1, v1
	mov.16b	v4, v1
LBB0_70:                                ; %L617
	fmla.2d	v1, v2, v0[0]
	fmla.2d	v4, v3, v0[0]
	stp	q1, q4, [x8, #128]
	b	LBB0_111
LBB0_71:                                ; %L337
	fmul.2d	v1, v6, v0[0]
	fmul.2d	v4, v4, v0[0]
	fmul.2d	v5, v5, v0[0]
	fmul.2d	v3, v3, v0[0]
	stp	q3, q5, [x8, #64]
	stp	q4, q1, [x8, #96]
	movi.2d	v1, #0000000000000000
	fneg.2d	v1, v1
LBB0_72:                                ; %L345
	fmla.2d	v1, v2, v0[0]
	str	q1, [x8, #128]
	b	LBB0_111
LBB0_73:                                ; %L894
	fmul.2d	v16, v16, v0[0]
	fmul.2d	v6, v6, v0[0]
	fmul.2d	v7, v7, v0[0]
	fmul.2d	v5, v5, v0[0]
	stp	q5, q7, [x8, #64]
	stp	q6, q16, [x8, #96]
	movi.2d	v5, #0000000000000000
	fneg.2d	v5, v5
	mov.16b	v6, v5
LBB0_74:                                ; %L902
	fmla.2d	v5, v3, v0[0]
	fmla.2d	v6, v4, v0[0]
	stp	q5, q6, [x8, #128]
	fcmp	d1, #0.0
	b.eq	LBB0_76
; %bb.75:                               ; %L913
	ldr	q3, [x8, #160]
	fmul.2d	v1, v3, v1[0]
	b	LBB0_77
LBB0_76:
	movi.2d	v1, #0000000000000000
	fneg.2d	v1, v1
LBB0_77:                                ; %L919
	fmla.2d	v1, v2, v0[0]
	str	q1, [x8, #160]
	b	LBB0_111
LBB0_78:
	movi	d2, #0000000000000000
	movi.2d	v3, #0000000000000000
	movi.2d	v5, #0000000000000000
	movi.2d	v4, #0000000000000000
	movi.2d	v6, #0000000000000000
	movi.2d	v7, #0000000000000000
	movi.2d	v16, #0000000000000000
	movi.2d	v18, #0000000000000000
	movi.2d	v19, #0000000000000000
	fcmp	d1, #0.0
	b.ne	LBB0_8
LBB0_79:
	fneg.2d	v17, v17
	mov.16b	v22, v17
	mov.16b	v21, v17
	mov.16b	v20, v17
LBB0_80:                                ; %L190
	fmla.2d	v20, v19, v0[0]
	fmla.2d	v21, v18, v0[0]
	fmla.2d	v17, v7, v0[0]
	fmla.2d	v22, v16, v0[0]
	stp	q17, q22, [x8]
	stp	q21, q20, [x8, #32]
	fcmp	d1, #0.0
	b.eq	LBB0_94
; %bb.81:                               ; %L218
	ldp	q16, q7, [x8, #64]
	ldp	q18, q17, [x8, #96]
	fmul.2d	v18, v18, v1[0]
	fmul.2d	v16, v16, v1[0]
	fmul.2d	v7, v7, v1[0]
	fmul.2d	v17, v17, v1[0]
	fmla.2d	v17, v6, v0[0]
	fmla.2d	v7, v5, v0[0]
	fmla.2d	v16, v3, v0[0]
	fmla.2d	v18, v4, v0[0]
	stp	q16, q7, [x8, #64]
	stp	q18, q17, [x8, #96]
	ldr	d3, [x8, #128]
	fmul	d1, d1, d3
	b	LBB0_95
LBB0_82:
	movi	d2, #0000000000000000
	movi.2d	v3, #0000000000000000
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	movi.2d	v7, #0000000000000000
	movi.2d	v6, #0000000000000000
	movi.2d	v16, #0000000000000000
	movi.2d	v18, #0000000000000000
	movi.2d	v19, #0000000000000000
	movi.2d	v20, #0000000000000000
	movi.2d	v21, #0000000000000000
	fcmp	d1, #0.0
	b.ne	LBB0_16
LBB0_83:
	fneg.2d	v17, v17
	mov.16b	v24, v17
	mov.16b	v23, v17
	mov.16b	v22, v17
LBB0_84:                                ; %L717
	fmla.2d	v22, v21, v0[0]
	fmla.2d	v23, v20, v0[0]
	fmla.2d	v17, v18, v0[0]
	fmla.2d	v24, v19, v0[0]
	stp	q17, q24, [x8]
	stp	q23, q22, [x8, #32]
	fcmp	d1, #0.0
	b.eq	LBB0_96
; %bb.85:                               ; %L745
	ldp	q18, q17, [x8, #64]
	ldp	q20, q19, [x8, #96]
	fmul.2d	v20, v20, v1[0]
	fmul.2d	v18, v18, v1[0]
	fmul.2d	v17, v17, v1[0]
	fmul.2d	v19, v19, v1[0]
	fmla.2d	v19, v16, v0[0]
	fmla.2d	v17, v7, v0[0]
	fmla.2d	v18, v5, v0[0]
	fmla.2d	v20, v6, v0[0]
	stp	q18, q17, [x8, #64]
	stp	q20, q19, [x8, #96]
	ldp	q5, q6, [x8, #128]
	fmul.2d	v6, v6, v1[0]
	fmul.2d	v5, v5, v1[0]
	b	LBB0_97
LBB0_86:
	movi	d2, #0000000000000000
	movi.2d	v3, #0000000000000000
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	movi.2d	v6, #0000000000000000
	movi.2d	v7, #0000000000000000
	movi.2d	v17, #0000000000000000
	movi.2d	v18, #0000000000000000
	movi.2d	v19, #0000000000000000
	movi.2d	v20, #0000000000000000
	fcmp	d1, #0.0
	b.ne	LBB0_23
LBB0_87:
	fneg.2d	v16, v16
	mov.16b	v23, v16
	mov.16b	v22, v16
	mov.16b	v21, v16
LBB0_88:                                ; %L445
	fmla.2d	v21, v20, v0[0]
	fmla.2d	v22, v19, v0[0]
	fmla.2d	v16, v17, v0[0]
	fmla.2d	v23, v18, v0[0]
	stp	q16, q23, [x8]
	stp	q22, q21, [x8, #32]
	fcmp	d1, #0.0
	b.eq	LBB0_99
; %bb.89:                               ; %L473
	ldp	q17, q16, [x8, #64]
	ldp	q19, q18, [x8, #96]
	fmul.2d	v19, v19, v1[0]
	fmul.2d	v17, v17, v1[0]
	fmul.2d	v16, v16, v1[0]
	fmul.2d	v18, v18, v1[0]
	fmla.2d	v18, v7, v0[0]
	fmla.2d	v16, v5, v0[0]
	fmla.2d	v17, v4, v0[0]
	fmla.2d	v19, v6, v0[0]
	stp	q17, q16, [x8, #64]
	stp	q19, q18, [x8, #96]
	ldr	q4, [x8, #128]
	fmul.2d	v4, v4, v1[0]
	b	LBB0_100
LBB0_90:
	movi	d2, #0000000000000000
	movi.2d	v3, #0000000000000000
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	movi.2d	v6, #0000000000000000
	movi.2d	v16, #0000000000000000
	movi.2d	v7, #0000000000000000
	movi.2d	v17, #0000000000000000
	movi.2d	v19, #0000000000000000
	movi.2d	v20, #0000000000000000
	movi.2d	v21, #0000000000000000
	movi.2d	v22, #0000000000000000
	fcmp	d1, #0.0
	b.ne	LBB0_30
LBB0_91:
	fneg.2d	v18, v18
	mov.16b	v25, v18
	mov.16b	v24, v18
	mov.16b	v23, v18
LBB0_92:                                ; %L1032
	fmla.2d	v23, v22, v0[0]
	fmla.2d	v24, v21, v0[0]
	fmla.2d	v18, v19, v0[0]
	fmla.2d	v25, v20, v0[0]
	stp	q18, q25, [x8]
	stp	q24, q23, [x8, #32]
	fcmp	d1, #0.0
	b.eq	LBB0_102
; %bb.93:                               ; %L1060
	ldp	q19, q18, [x8, #64]
	ldp	q21, q20, [x8, #96]
	fmul.2d	v21, v21, v1[0]
	fmul.2d	v19, v19, v1[0]
	fmul.2d	v18, v18, v1[0]
	fmul.2d	v20, v20, v1[0]
	fmla.2d	v20, v17, v0[0]
	fmla.2d	v18, v16, v0[0]
	fmla.2d	v19, v6, v0[0]
	fmla.2d	v21, v7, v0[0]
	stp	q19, q18, [x8, #64]
	stp	q21, q20, [x8, #96]
	ldp	q6, q7, [x8, #128]
	fmul.2d	v7, v7, v1[0]
	fmul.2d	v6, v6, v1[0]
	b	LBB0_103
LBB0_94:                                ; %L216
	fmul.2d	v1, v6, v0[0]
	fmul.2d	v4, v4, v0[0]
	fmul.2d	v5, v5, v0[0]
	fmul.2d	v3, v3, v0[0]
	stp	q3, q5, [x8, #64]
	stp	q4, q1, [x8, #96]
	movi	d1, #0000000000000000
	fneg	d1, d1
LBB0_95:                                ; %L224
	fmadd	d0, d0, d2, d1
	str	d0, [x8, #128]
	b	LBB0_111
LBB0_96:                                ; %L743
	fmul.2d	v16, v16, v0[0]
	fmul.2d	v6, v6, v0[0]
	fmul.2d	v7, v7, v0[0]
	fmul.2d	v5, v5, v0[0]
	stp	q5, q7, [x8, #64]
	stp	q6, q16, [x8, #96]
	movi.2d	v5, #0000000000000000
	fneg.2d	v5, v5
	mov.16b	v6, v5
LBB0_97:                                ; %L751
	fmla.2d	v5, v3, v0[0]
	fmla.2d	v6, v4, v0[0]
	stp	q5, q6, [x8, #128]
	fcmp	d1, #0.0
	b.eq	LBB0_105
; %bb.98:                               ; %L762
	ldr	d3, [x8, #160]
	fmul	d1, d1, d3
	b	LBB0_106
LBB0_99:                                ; %L471
	fmul.2d	v7, v7, v0[0]
	fmul.2d	v6, v6, v0[0]
	fmul.2d	v5, v5, v0[0]
	fmul.2d	v4, v4, v0[0]
	stp	q4, q5, [x8, #64]
	stp	q6, q7, [x8, #96]
	movi.2d	v4, #0000000000000000
	fneg.2d	v4, v4
LBB0_100:                               ; %L479
	fmla.2d	v4, v3, v0[0]
	str	q4, [x8, #128]
	fcmp	d1, #0.0
	b.eq	LBB0_107
; %bb.101:                              ; %L490
	ldr	d3, [x8, #144]
	fmul	d1, d1, d3
	b	LBB0_108
LBB0_102:                               ; %L1058
	fmul.2d	v17, v17, v0[0]
	fmul.2d	v7, v7, v0[0]
	fmul.2d	v16, v16, v0[0]
	fmul.2d	v6, v6, v0[0]
	stp	q6, q16, [x8, #64]
	stp	q7, q17, [x8, #96]
	movi.2d	v6, #0000000000000000
	fneg.2d	v6, v6
	mov.16b	v7, v6
LBB0_103:                               ; %L1066
	fmla.2d	v6, v4, v0[0]
	fmla.2d	v7, v5, v0[0]
	stp	q6, q7, [x8, #128]
	fcmp	d1, #0.0
	b.eq	LBB0_109
; %bb.104:                              ; %L1077
	ldr	q4, [x8, #160]
	fmul.2d	v4, v4, v1[0]
	fmla.2d	v4, v3, v0[0]
	str	q4, [x8, #160]
	ldr	d3, [x8, #176]
	fmul	d1, d1, d3
	b	LBB0_110
LBB0_105:
	movi	d1, #0000000000000000
	fneg	d1, d1
LBB0_106:                               ; %L768
	fmadd	d0, d0, d2, d1
	str	d0, [x8, #160]
	b	LBB0_111
LBB0_107:
	movi	d1, #0000000000000000
	fneg	d1, d1
LBB0_108:                               ; %L496
	fmadd	d0, d0, d2, d1
	str	d0, [x8, #144]
	b	LBB0_111
LBB0_109:                               ; %L1100.critedge
	fmul.2d	v1, v3, v0[0]
	str	q1, [x8, #160]
	movi	d1, #0000000000000000
	fneg	d1, d1
LBB0_110:                               ; %L1100
	fmadd	d0, d0, d2, d1
	str	d0, [x8, #176]
LBB0_111:                               ; %L1110
	mov	x0, x2
	ldp	x29, x30, [sp], #16             ; 16-byte Folded Reload
	ret
LBB0_112:                               ; %L1108
Lloh0:
	adrp	x0, "l_jl_global#10958.jit"@PAGE
Lloh1:
	add	x0, x0, "l_jl_global#10958.jit"@PAGEOFF
	bl	_j_error_10957
	.loh AdrpAdd	Lloh0, Lloh1
                                        ; -- End function
.set "l_jl_global#10958.jit", 4579727312
.subsections_via_symbols
