	.build_version macos, 14, 0
	.section	__TEXT,__text,regular,pure_instructions
	.globl	"_julia_rest!_10527"            ; -- Begin function julia_rest!_10527
	.p2align	2
"_julia_rest!_10527":                   ; @"julia_rest!_10527"
; Function Signature: rest!(Base.Val{:binary}, Base.Val{8}, Base.Val{0}, Float64, Array{Float64, 2}, Array{Float64, 1}, Float64, Array{Float64, 1}, Int64)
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
	ldr	x10, [x0]
	ldr	x9, [x1]
	ldr	x8, [x2]
	ldp	x12, x11, [x0, #16]
	cmp	x3, #3
	b.gt	LBB0_9
; %bb.1:                                ; %top
	cmp	x3, #1
	b.gt	LBB0_17
; %bb.2:                                ; %top
	cbz	x3, LBB0_68
; %bb.3:                                ; %top
	cmp	x3, #1
	b.ne	LBB0_69
; %bb.4:                                ; %L50
	movi	d3, #0000000000000000
	movi	d2, #0000000000000000
	cmp	x11, #1
	b.lt	LBB0_7
; %bb.5:                                ; %L65.preheader
	lsl	x12, x12, #3
	bic	x11, x11, x11, asr #63
LBB0_6:                                 ; %L65
                                        ; =>This Inner Loop Header: Depth=1
	ldr	d4, [x9], #8
	ldr	d5, [x10]
	fmadd	d2, d5, d4, d2
	add	x10, x10, x12
	subs	x11, x11, #1
	b.ne	LBB0_6
LBB0_7:                                 ; %L90
	fcmp	d1, #0.0
	b.eq	LBB0_54
; %bb.8:                                ; %L95
	ldr	d3, [x8]
	fmul	d1, d1, d3
	b	LBB0_55
LBB0_9:                                 ; %top
	cmp	x3, #5
	b.gt	LBB0_24
; %bb.10:                               ; %top
	cmp	x3, #4
	b.eq	LBB0_31
; %bb.11:                               ; %top
	cmp	x3, #5
	b.ne	LBB0_69
; %bb.12:                               ; %L324
	cmp	x11, #1
	b.lt	LBB0_56
; %bb.13:                               ; %L340.preheader
	add	x10, x10, #32
	lsl	x12, x12, #3
	movi.2d	v3, #0000000000000000
	movi	d2, #0000000000000000
	movi.2d	v4, #0000000000000000
	bic	x11, x11, x11, asr #63
LBB0_14:                                ; %L340
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q5, q6, [x10, #-32]
	ldr	d7, [x9], #8
	fmla.2d	v4, v6, v7[0]
	fmla.2d	v3, v5, v7[0]
	ldr	d5, [x10]
	fmadd	d2, d5, d7, d2
	add	x10, x10, x12
	subs	x11, x11, #1
	b.ne	LBB0_14
; %bb.15:                               ; %L376
	fcmp	d1, #0.0
	b.eq	LBB0_57
LBB0_16:                                ; %L382
	ldp	q6, q5, [x8]
	fmul.2d	v6, v6, v1[0]
	fmul.2d	v5, v5, v1[0]
	fmla.2d	v5, v4, v0[0]
	fmla.2d	v6, v3, v0[0]
	stp	q6, q5, [x8]
	ldr	d3, [x8, #32]
	fmul	d1, d1, d3
	b	LBB0_58
LBB0_17:                                ; %top
	cmp	x3, #2
	b.eq	LBB0_36
; %bb.18:                               ; %top
	cmp	x3, #3
	b.ne	LBB0_69
; %bb.19:                               ; %L172
	cmp	x11, #1
	b.lt	LBB0_59
; %bb.20:                               ; %L188.preheader
	add	x10, x10, #16
	lsl	x12, x12, #3
	movi.2d	v3, #0000000000000000
	movi	d2, #0000000000000000
	bic	x11, x11, x11, asr #63
LBB0_21:                                ; %L188
                                        ; =>This Inner Loop Header: Depth=1
	ldr	d4, [x9], #8
	ldur	q5, [x10, #-16]
	fmla.2d	v3, v5, v4[0]
	ldr	d5, [x10]
	fmadd	d2, d5, d4, d2
	add	x10, x10, x12
	subs	x11, x11, #1
	b.ne	LBB0_21
; %bb.22:                               ; %L224
	fcmp	d1, #0.0
	b.eq	LBB0_60
LBB0_23:                                ; %L230
	ldr	q4, [x8]
	fmul.2d	v4, v4, v1[0]
	fmla.2d	v4, v3, v0[0]
	str	q4, [x8]
	ldr	d3, [x8, #16]
	fmul	d1, d1, d3
	b	LBB0_61
LBB0_24:                                ; %top
	cmp	x3, #6
	b.eq	LBB0_41
; %bb.25:                               ; %top
	cmp	x3, #7
	b.ne	LBB0_69
; %bb.26:                               ; %L506
	cmp	x11, #1
	b.lt	LBB0_62
; %bb.27:                               ; %L523.preheader
	add	x10, x10, #48
	lsl	x12, x12, #3
	movi.2d	v3, #0000000000000000
	movi	d2, #0000000000000000
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	bic	x11, x11, x11, asr #63
LBB0_28:                                ; %L523
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q6, q7, [x10, #-48]
	ldr	d16, [x9], #8
	fmla.2d	v5, v7, v16[0]
	fmla.2d	v4, v6, v16[0]
	ldur	q6, [x10, #-16]
	fmla.2d	v3, v6, v16[0]
	ldr	d6, [x10]
	fmadd	d2, d6, d16, d2
	add	x10, x10, x12
	subs	x11, x11, #1
	b.ne	LBB0_28
; %bb.29:                               ; %L570
	fcmp	d1, #0.0
	b.eq	LBB0_63
LBB0_30:                                ; %L577
	ldp	q7, q6, [x8]
	fmul.2d	v7, v7, v1[0]
	fmul.2d	v6, v6, v1[0]
	fmla.2d	v6, v5, v0[0]
	fmla.2d	v7, v4, v0[0]
	stp	q7, q6, [x8]
	ldr	q4, [x8, #32]
	fmul.2d	v4, v4, v1[0]
	b	LBB0_64
LBB0_31:                                ; %L263
	movi.2d	v4, #0000000000000000
	cmp	x11, #1
	b.lt	LBB0_46
; %bb.32:                               ; %L278.preheader
	lsl	x12, x12, #3
	movi.2d	v2, #0000000000000000
	movi.2d	v3, #0000000000000000
	bic	x11, x11, x11, asr #63
LBB0_33:                                ; %L278
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q5, q6, [x10]
	ld1r.2d	{ v7 }, [x9], #8
	fmla.2d	v3, v7, v6
	fmla.2d	v2, v7, v5
	add	x10, x10, x12
	subs	x11, x11, #1
	b.ne	LBB0_33
; %bb.34:                               ; %L303
	fcmp	d1, #0.0
	b.eq	LBB0_47
LBB0_35:                                ; %L308
	ldp	q5, q4, [x8]
	fmul.2d	v4, v4, v1[0]
	fmul.2d	v1, v5, v1[0]
	b	LBB0_48
LBB0_36:                                ; %L111
	movi.2d	v3, #0000000000000000
	movi.2d	v2, #0000000000000000
	cmp	x11, #1
	b.lt	LBB0_39
; %bb.37:                               ; %L126.preheader
	lsl	x12, x12, #3
	bic	x11, x11, x11, asr #63
LBB0_38:                                ; %L126
                                        ; =>This Inner Loop Header: Depth=1
	ldr	q4, [x10]
	ldr	d5, [x9], #8
	fmla.2d	v2, v4, v5[0]
	add	x10, x10, x12
	subs	x11, x11, #1
	b.ne	LBB0_38
LBB0_39:                                ; %L151
	fcmp	d1, #0.0
	b.eq	LBB0_49
; %bb.40:                               ; %L156
	ldr	q3, [x8]
	fmul.2d	v1, v3, v1[0]
	b	LBB0_50
LBB0_41:                                ; %L415
	cmp	x11, #1
	b.lt	LBB0_51
; %bb.42:                               ; %L431.preheader
	add	x10, x10, #32
	lsl	x12, x12, #3
	movi.2d	v2, #0000000000000000
	movi.2d	v3, #0000000000000000
	movi.2d	v4, #0000000000000000
	bic	x11, x11, x11, asr #63
LBB0_43:                                ; %L431
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q5, q6, [x10, #-32]
	ld1r.2d	{ v7 }, [x9], #8
	fmla.2d	v4, v7, v6
	fmla.2d	v3, v7, v5
	ldr	q5, [x10]
	fmla.2d	v2, v7, v5
	add	x10, x10, x12
	subs	x11, x11, #1
	b.ne	LBB0_43
; %bb.44:                               ; %L467
	fcmp	d1, #0.0
	b.eq	LBB0_52
LBB0_45:                                ; %L473
	ldp	q6, q5, [x8]
	fmul.2d	v6, v6, v1[0]
	fmul.2d	v5, v5, v1[0]
	fmla.2d	v5, v4, v0[0]
	fmla.2d	v6, v3, v0[0]
	stp	q6, q5, [x8]
	ldr	q3, [x8, #32]
	fmul.2d	v1, v3, v1[0]
	b	LBB0_53
LBB0_46:
	movi.2d	v2, #0000000000000000
	movi.2d	v3, #0000000000000000
	fcmp	d1, #0.0
	b.ne	LBB0_35
LBB0_47:
	fneg.2d	v1, v4
	mov.16b	v4, v1
LBB0_48:                                ; %L314
	fmla.2d	v1, v2, v0[0]
	fmla.2d	v4, v3, v0[0]
	stp	q1, q4, [x8]
	b	LBB0_68
LBB0_49:
	fneg.2d	v1, v3
LBB0_50:                                ; %L162
	fmla.2d	v1, v2, v0[0]
	str	q1, [x8]
	b	LBB0_68
LBB0_51:
	movi.2d	v2, #0000000000000000
	movi.2d	v3, #0000000000000000
	movi.2d	v4, #0000000000000000
	fcmp	d1, #0.0
	b.ne	LBB0_45
LBB0_52:                                ; %L496.critedge
	fmul.2d	v1, v3, v0[0]
	fmul.2d	v3, v4, v0[0]
	stp	q1, q3, [x8]
	movi.2d	v1, #0000000000000000
	fneg.2d	v1, v1
LBB0_53:                                ; %L496
	fmla.2d	v1, v2, v0[0]
	str	q1, [x8, #32]
	b	LBB0_68
LBB0_54:
	fneg	d1, d3
LBB0_55:                                ; %L101
	fmadd	d0, d0, d2, d1
	str	d0, [x8]
	b	LBB0_68
LBB0_56:
	movi.2d	v3, #0000000000000000
	movi	d2, #0000000000000000
	movi.2d	v4, #0000000000000000
	fcmp	d1, #0.0
	b.ne	LBB0_16
LBB0_57:                                ; %L405.critedge
	fmul.2d	v1, v3, v0[0]
	fmul.2d	v3, v4, v0[0]
	stp	q1, q3, [x8]
	movi	d1, #0000000000000000
	fneg	d1, d1
LBB0_58:                                ; %L405
	fmadd	d0, d0, d2, d1
	str	d0, [x8, #32]
	b	LBB0_68
LBB0_59:
	movi.2d	v3, #0000000000000000
	movi	d2, #0000000000000000
	fcmp	d1, #0.0
	b.ne	LBB0_23
LBB0_60:                                ; %L253.critedge
	fmul.2d	v1, v3, v0[0]
	str	q1, [x8]
	movi	d1, #0000000000000000
	fneg	d1, d1
LBB0_61:                                ; %L253
	fmadd	d0, d0, d2, d1
	str	d0, [x8, #16]
	b	LBB0_68
LBB0_62:
	movi.2d	v3, #0000000000000000
	movi	d2, #0000000000000000
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	fcmp	d1, #0.0
	b.ne	LBB0_30
LBB0_63:                                ; %L600.critedge
	fmul.2d	v4, v4, v0[0]
	fmul.2d	v5, v5, v0[0]
	stp	q4, q5, [x8]
	movi.2d	v4, #0000000000000000
	fneg.2d	v4, v4
LBB0_64:                                ; %L600
	fmla.2d	v4, v3, v0[0]
	str	q4, [x8, #32]
	fcmp	d1, #0.0
	b.eq	LBB0_66
; %bb.65:                               ; %L611
	ldr	d3, [x8, #48]
	fmul	d1, d1, d3
	b	LBB0_67
LBB0_66:
	movi	d1, #0000000000000000
	fneg	d1, d1
LBB0_67:                                ; %L617
	fmadd	d0, d0, d2, d1
	str	d0, [x8, #48]
LBB0_68:                                ; %L627
	mov	x0, x2
	ldp	x29, x30, [sp], #16             ; 16-byte Folded Reload
	ret
LBB0_69:                                ; %L625
Lloh0:
	adrp	x0, "l_jl_global#10638.jit"@PAGE
Lloh1:
	add	x0, x0, "l_jl_global#10638.jit"@PAGEOFF
	bl	_j_error_10637
	.loh AdrpAdd	Lloh0, Lloh1
                                        ; -- End function
.set "l_jl_global#10638.jit", 4579727312
.subsections_via_symbols
