	.build_version macos, 14, 0
	.section	__TEXT,__text,regular,pure_instructions
	.globl	"_julia_rest!_9865"             ; -- Begin function julia_rest!_9865
	.p2align	2
"_julia_rest!_9865":                    ; @"julia_rest!_9865"
; Function Signature: rest!(Base.Val{:binary}, Base.Val{8}, Base.Val{0}, Float32, Array{Float32, 2}, Array{Float32, 1}, Float32, Array{Float32, 1}, Int64)
; %bb.0:                                ; %top
	;DEBUG_VALUE: rest!:alpha <- $s0
	;DEBUG_VALUE: rest!:A <- [$x0+0]
	;DEBUG_VALUE: rest!:x <- [$x1+0]
	;DEBUG_VALUE: rest!:beta <- $s1
	;DEBUG_VALUE: rest!:y <- [$x2+0]
	;DEBUG_VALUE: rest!:y <- [$x2+0]
	;DEBUG_VALUE: rest!:tail <- $x3
	;DEBUG_VALUE: rest!:tail <- $x3
	stp	x29, x30, [sp, #-16]!           ; 16-byte Folded Spill
	mov	x29, sp
                                        ; kill: def $s1 killed $s1 def $q1
	;DEBUG_VALUE: rest!:A <- [$x0+0]
	;DEBUG_VALUE: rest!:x <- [$x1+0]
	;DEBUG_VALUE: rest!:beta <- $s1
                                        ; kill: def $s0 killed $s0 def $q0
	;DEBUG_VALUE: rest!:alpha <- $s0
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
	cbz	x3, LBB0_70
; %bb.3:                                ; %top
	cmp	x3, #1
	b.ne	LBB0_71
; %bb.4:                                ; %L50
	cmp	x11, #1
	b.lt	LBB0_55
; %bb.5:                                ; %L65.preheader
	lsl	x12, x12, #2
	movi	d2, #0000000000000000
	bic	x11, x11, x11, asr #63
LBB0_6:                                 ; %L65
                                        ; =>This Inner Loop Header: Depth=1
	ldr	s3, [x10]
	ldr	s4, [x9], #4
	fmla.2s	v2, v4, v3
	add	x10, x10, x12
	subs	x11, x11, #1
	b.ne	LBB0_6
; %bb.7:                                ; %L90
	fcmp	s1, #0.0
	b.eq	LBB0_56
LBB0_8:                                 ; %L95
	ldr	s3, [x8]
	fmul.2s	v1, v1, v3
	b	LBB0_57
LBB0_9:                                 ; %top
	cmp	x3, #5
	b.gt	LBB0_24
; %bb.10:                               ; %top
	cmp	x3, #4
	b.eq	LBB0_31
; %bb.11:                               ; %top
	cmp	x3, #5
	b.ne	LBB0_71
; %bb.12:                               ; %L324
	cmp	x11, #1
	b.lt	LBB0_58
; %bb.13:                               ; %L340.preheader
	add	x10, x10, #16
	lsl	x12, x12, #2
	movi.2d	v3, #0000000000000000
	movi	d2, #0000000000000000
	bic	x11, x11, x11, asr #63
LBB0_14:                                ; %L340
                                        ; =>This Inner Loop Header: Depth=1
	ldr	s4, [x9], #4
	ldur	q5, [x10, #-16]
	fmla.4s	v3, v5, v4[0]
	ldr	s5, [x10]
	fmla.2s	v2, v4, v5
	add	x10, x10, x12
	subs	x11, x11, #1
	b.ne	LBB0_14
; %bb.15:                               ; %L376
	fcmp	s1, #0.0
	b.eq	LBB0_59
LBB0_16:                                ; %L382
	ldr	q4, [x8]
	fmul.4s	v4, v4, v1[0]
	fmla.4s	v4, v3, v0[0]
	str	q4, [x8]
	ldr	s3, [x8, #16]
	fmul.2s	v1, v1, v3
	b	LBB0_60
LBB0_17:                                ; %top
	cmp	x3, #2
	b.eq	LBB0_36
; %bb.18:                               ; %top
	cmp	x3, #3
	b.ne	LBB0_71
; %bb.19:                               ; %L172
	cmp	x11, #1
	b.lt	LBB0_61
; %bb.20:                               ; %L188.preheader
	add	x10, x10, #8
	lsl	x12, x12, #2
	movi	d2, #0000000000000000
	movi	d3, #0000000000000000
	bic	x11, x11, x11, asr #63
LBB0_21:                                ; %L188
                                        ; =>This Inner Loop Header: Depth=1
	ldr	s4, [x9], #4
	ldur	d5, [x10, #-8]
	fmla.2s	v3, v5, v4[0]
	ldr	s5, [x10]
	fmla.2s	v2, v4, v5
	add	x10, x10, x12
	subs	x11, x11, #1
	b.ne	LBB0_21
; %bb.22:                               ; %L224
	fcmp	s1, #0.0
	b.eq	LBB0_62
LBB0_23:                                ; %L230
	ldr	d4, [x8]
	fmul.2s	v4, v4, v1[0]
	fmla.2s	v4, v3, v0[0]
	str	d4, [x8]
	ldr	s3, [x8, #8]
	fmul.2s	v1, v1, v3
	b	LBB0_63
LBB0_24:                                ; %top
	cmp	x3, #6
	b.eq	LBB0_41
; %bb.25:                               ; %top
	cmp	x3, #7
	b.ne	LBB0_71
; %bb.26:                               ; %L506
	cmp	x11, #1
	b.lt	LBB0_64
; %bb.27:                               ; %L523.preheader
	add	x10, x10, #24
	lsl	x12, x12, #2
	movi.2d	v4, #0000000000000000
	movi	d2, #0000000000000000
	movi	d3, #0000000000000000
	bic	x11, x11, x11, asr #63
LBB0_28:                                ; %L523
                                        ; =>This Inner Loop Header: Depth=1
	ldur	q5, [x10, #-24]
	ldr	s6, [x9], #4
	dup.4s	v7, v6[0]
	fmla.4s	v4, v5, v6[0]
	ldur	d5, [x10, #-8]
	fmla.2s	v3, v7, v5
	ldr	s5, [x10]
	fmla.2s	v2, v6, v5
	add	x10, x10, x12
	subs	x11, x11, #1
	b.ne	LBB0_28
; %bb.29:                               ; %L570
	fcmp	s1, #0.0
	b.eq	LBB0_65
LBB0_30:                                ; %L577
	dup.4s	v5, v1[0]
	ldr	q6, [x8]
	fmul.4s	v6, v6, v1[0]
	fmla.4s	v6, v4, v0[0]
	str	q6, [x8]
	ldr	d4, [x8, #16]
	fmul.2s	v4, v5, v4
	b	LBB0_66
LBB0_31:                                ; %L263
	cmp	x11, #1
	b.lt	LBB0_46
; %bb.32:                               ; %L278.preheader
	lsl	x12, x12, #2
	movi.2d	v2, #0000000000000000
	bic	x11, x11, x11, asr #63
LBB0_33:                                ; %L278
                                        ; =>This Inner Loop Header: Depth=1
	ldr	q3, [x10]
	ldr	s4, [x9], #4
	fmla.4s	v2, v3, v4[0]
	add	x10, x10, x12
	subs	x11, x11, #1
	b.ne	LBB0_33
; %bb.34:                               ; %L303
	fcmp	s1, #0.0
	b.eq	LBB0_47
LBB0_35:                                ; %L308
	ldr	q3, [x8]
	fmul.4s	v1, v3, v1[0]
	b	LBB0_48
LBB0_36:                                ; %L111
	cmp	x11, #1
	b.lt	LBB0_49
; %bb.37:                               ; %L126.preheader
	lsl	x12, x12, #2
	movi	d2, #0000000000000000
	bic	x11, x11, x11, asr #63
LBB0_38:                                ; %L126
                                        ; =>This Inner Loop Header: Depth=1
	ldr	d3, [x10]
	ldr	s4, [x9], #4
	fmla.2s	v2, v3, v4[0]
	add	x10, x10, x12
	subs	x11, x11, #1
	b.ne	LBB0_38
; %bb.39:                               ; %L151
	fcmp	s1, #0.0
	b.eq	LBB0_50
LBB0_40:                                ; %L156
	ldr	d3, [x8]
	fmul.2s	v1, v3, v1[0]
	b	LBB0_51
LBB0_41:                                ; %L415
	cmp	x11, #1
	b.lt	LBB0_52
; %bb.42:                               ; %L431.preheader
	add	x10, x10, #16
	lsl	x12, x12, #2
	movi.2d	v3, #0000000000000000
	movi	d2, #0000000000000000
	bic	x11, x11, x11, asr #63
LBB0_43:                                ; %L431
                                        ; =>This Inner Loop Header: Depth=1
	ldr	s4, [x9], #4
	dup.4s	v5, v4[0]
	ldur	q6, [x10, #-16]
	fmla.4s	v3, v6, v4[0]
	ldr	d4, [x10]
	fmla.2s	v2, v5, v4
	add	x10, x10, x12
	subs	x11, x11, #1
	b.ne	LBB0_43
; %bb.44:                               ; %L467
	fcmp	s1, #0.0
	b.eq	LBB0_53
LBB0_45:                                ; %L473
	dup.4s	v4, v1[0]
	ldr	q5, [x8]
	fmul.4s	v1, v5, v1[0]
	fmla.4s	v1, v3, v0[0]
	str	q1, [x8]
	ldr	d1, [x8, #16]
	fmul.2s	v1, v4, v1
	b	LBB0_54
LBB0_46:
	movi.2d	v2, #0000000000000000
	fcmp	s1, #0.0
	b.ne	LBB0_35
LBB0_47:
	movi.4s	v1, #128, lsl #24
LBB0_48:                                ; %L314
	fmla.4s	v1, v2, v0[0]
	str	q1, [x8]
	b	LBB0_70
LBB0_49:
	movi	d2, #0000000000000000
	fcmp	s1, #0.0
	b.ne	LBB0_40
LBB0_50:
	movi.2s	v1, #128, lsl #24
LBB0_51:                                ; %L162
	fmla.2s	v1, v2, v0[0]
	str	d1, [x8]
	b	LBB0_70
LBB0_52:
	movi.2d	v3, #0000000000000000
	movi	d2, #0000000000000000
	fcmp	s1, #0.0
	b.ne	LBB0_45
LBB0_53:                                ; %L496.critedge
	fmul.4s	v1, v3, v0[0]
	str	q1, [x8]
	movi.2s	v1, #128, lsl #24
LBB0_54:                                ; %L496
	fmla.2s	v1, v2, v0[0]
	str	d1, [x8, #16]
	b	LBB0_70
LBB0_55:
	movi	d2, #0000000000000000
	fcmp	s1, #0.0
	b.ne	LBB0_8
LBB0_56:
	movi.2s	v1, #128, lsl #24
LBB0_57:                                ; %L101
	fmla.2s	v1, v2, v0
	str	s1, [x8]
	b	LBB0_70
LBB0_58:
	movi.2d	v3, #0000000000000000
	movi	d2, #0000000000000000
	fcmp	s1, #0.0
	b.ne	LBB0_16
LBB0_59:                                ; %L405.critedge
	fmul.4s	v1, v3, v0[0]
	str	q1, [x8]
	movi.2s	v1, #128, lsl #24
LBB0_60:                                ; %L405
	fmla.2s	v1, v2, v0
	str	s1, [x8, #16]
	b	LBB0_70
LBB0_61:
	movi	d2, #0000000000000000
	movi	d3, #0000000000000000
	fcmp	s1, #0.0
	b.ne	LBB0_23
LBB0_62:                                ; %L253.critedge
	fmul.2s	v1, v3, v0[0]
	str	d1, [x8]
	movi.2s	v1, #128, lsl #24
LBB0_63:                                ; %L253
	fmla.2s	v1, v2, v0
	str	s1, [x8, #8]
	b	LBB0_70
LBB0_64:
	movi.2d	v4, #0000000000000000
	movi	d2, #0000000000000000
	movi	d3, #0000000000000000
	fcmp	s1, #0.0
	b.ne	LBB0_30
LBB0_65:                                ; %L600.critedge
	fmul.4s	v4, v4, v0[0]
	str	q4, [x8]
	movi.2s	v4, #128, lsl #24
LBB0_66:                                ; %L600
	fmla.2s	v4, v3, v0[0]
	str	d4, [x8, #16]
	fcmp	s1, #0.0
	b.eq	LBB0_68
; %bb.67:                               ; %L611
	ldr	s3, [x8, #24]
	fmul.2s	v1, v1, v3
	b	LBB0_69
LBB0_68:
	movi.2s	v1, #128, lsl #24
LBB0_69:                                ; %L617
	fmla.2s	v1, v2, v0
	str	s1, [x8, #24]
LBB0_70:                                ; %L627
	mov	x0, x2
	ldp	x29, x30, [sp], #16             ; 16-byte Folded Reload
	ret
LBB0_71:                                ; %L625
Lloh0:
	adrp	x0, "l_jl_global#9976.jit"@PAGE
Lloh1:
	add	x0, x0, "l_jl_global#9976.jit"@PAGEOFF
	bl	_j_error_9975
	.loh AdrpAdd	Lloh0, Lloh1
                                        ; -- End function
.set "l_jl_global#9976.jit", 4579727312
.subsections_via_symbols
