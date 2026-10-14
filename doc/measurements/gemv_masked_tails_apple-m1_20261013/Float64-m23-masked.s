	.build_version macos, 14, 0
	.section	__TEXT,__literal16,16byte_literals
	.p2align	4, 0x0                          ; -- Begin function julia_rest!_10672
lCPI0_0:
	.quad	2                               ; 0x2
	.quad	3                               ; 0x3
lCPI0_1:
	.quad	0                               ; 0x0
	.quad	1                               ; 0x1
lCPI0_2:
	.quad	4                               ; 0x4
	.quad	5                               ; 0x5
lCPI0_3:
	.quad	6                               ; 0x6
	.quad	7                               ; 0x7
lCPI0_4:
	.short	1                               ; 0x1
	.short	2                               ; 0x2
	.short	4                               ; 0x4
	.short	8                               ; 0x8
	.short	16                              ; 0x10
	.short	32                              ; 0x20
	.short	64                              ; 0x40
	.short	128                             ; 0x80
	.section	__TEXT,__text,regular,pure_instructions
	.globl	"_julia_rest!_10672"
	.p2align	2
"_julia_rest!_10672":                   ; @"julia_rest!_10672"
; Function Signature: rest!(Base.Val{:masked}, Base.Val{8}, Base.Val{2}, Float64, Array{Float64, 2}, Array{Float64, 1}, Float64, Array{Float64, 1}, Int64)
; %bb.0:                                ; %top
	;DEBUG_VALUE: rest!:alpha <- $d0
	;DEBUG_VALUE: rest!:A <- [$x0+0]
	;DEBUG_VALUE: rest!:x <- [$x1+0]
	;DEBUG_VALUE: rest!:beta <- $d1
	;DEBUG_VALUE: rest!:y <- [$x2+0]
	;DEBUG_VALUE: rest!:y <- [$x2+0]
	;DEBUG_VALUE: rest!:tail <- $x3
	;DEBUG_VALUE: rest!:tail <- $x3
	sub	sp, sp, #32
	stp	x29, x30, [sp, #16]             ; 16-byte Folded Spill
	add	x29, sp, #16
                                        ; kill: def $d1 killed $d1 def $q1
	;DEBUG_VALUE: rest!:A <- [$x0+0]
	;DEBUG_VALUE: rest!:x <- [$x1+0]
	;DEBUG_VALUE: rest!:beta <- $d1
                                        ; kill: def $d0 killed $d0 def $q0
	;DEBUG_VALUE: rest!:alpha <- $d0
	ldr	x8, [x2]
	ldr	x15, [x0, #24]
	adrp	x13, lCPI0_0@PAGE
	adrp	x12, lCPI0_1@PAGE
	dup.2d	v6, x3
	adrp	x11, lCPI0_2@PAGE
	adrp	x10, lCPI0_3@PAGE
	adrp	x9, lCPI0_4@PAGE
	cmp	x15, #1
	b.lt	LBB0_19
; %bb.1:                                ; %L40.preheader
	ldr	x16, [x0]
	movi.2d	v4, #0000000000000000
	ldr	q2, [x13, lCPI0_0@PAGEOFF]
	cmgt.2d	v2, v6, v2
	ldr	q3, [x12, lCPI0_1@PAGEOFF]
	cmgt.2d	v3, v6, v3
	uzp1.4s	v2, v3, v2
	ldr	q3, [x11, lCPI0_2@PAGEOFF]
	cmgt.2d	v3, v6, v3
	ldr	q5, [x10, lCPI0_3@PAGEOFF]
	cmgt.2d	v5, v6, v5
	uzp1.4s	v3, v3, v5
	uzp1.8h	v2, v2, v3
	ldr	q3, [x9, lCPI0_4@PAGEOFF]
	and.16b	v2, v2, v3
	ldr	x17, [x0, #16]
	addv.8h	h2, v2
	movi.2d	v5, #0000000000000000
	movi.2d	v3, #0000000000000000
	ldr	x14, [x1]
	bic	x15, x15, x15, asr #63
	add	x16, x16, #128
	lsl	x17, x17, #3
	fmov	w0, s2
	movi.2d	v2, #0000000000000000
	movi.2d	v19, #0000000000000000
	movi.2d	v21, #0000000000000000
	movi.2d	v20, #0000000000000000
	movi.2d	v22, #0000000000000000
	movi.2d	v7, #0000000000000000
	movi.2d	v17, #0000000000000000
	movi.2d	v16, #0000000000000000
	movi.2d	v18, #0000000000000000
	b	LBB0_3
LBB0_2:                                 ; %else25
                                        ;   in Loop: Header=BB0_3 Depth=1
	ldr	d27, [x14], #8
	ldp	q28, q29, [x16, #-128]
	ldp	q31, q30, [x16, #-96]
	fmla.2d	v20, v31, v27[0]
	fmla.2d	v21, v29, v27[0]
	fmla.2d	v19, v28, v27[0]
	fmla.2d	v22, v30, v27[0]
	ldp	q28, q29, [x16, #-64]
	ldp	q31, q30, [x16, #-32]
	fmla.2d	v16, v31, v27[0]
	fmla.2d	v17, v29, v27[0]
	fmla.2d	v7, v28, v27[0]
	fmla.2d	v18, v30, v27[0]
	fmla.2d	v4, v24, v27[0]
	fmla.2d	v5, v25, v27[0]
	fmla.2d	v3, v26, v27[0]
	add	x16, x16, x17
	fmla.2d	v2, v23, v27[0]
	subs	x15, x15, #1
	b.eq	LBB0_20
LBB0_3:                                 ; %L40
                                        ; =>This Inner Loop Header: Depth=1
	tbz	w0, #0, LBB0_12
; %bb.4:                                ; %cond.load
                                        ;   in Loop: Header=BB0_3 Depth=1
	ldr	d24, [x16]
	movi.2d	v25, #0000000000000000
	movi.2d	v26, #0000000000000000
	movi.2d	v23, #0000000000000000
	and	w1, w0, #0xff
	tbz	w1, #1, LBB0_6
LBB0_5:                                 ; %cond.load6
                                        ;   in Loop: Header=BB0_3 Depth=1
	add	x4, x16, #8
	ld1.d	{ v24 }[1], [x4]
LBB0_6:                                 ; %else7
                                        ;   in Loop: Header=BB0_3 Depth=1
	tbnz	w1, #2, LBB0_13
; %bb.7:                                ; %else10
                                        ;   in Loop: Header=BB0_3 Depth=1
	tbnz	w1, #3, LBB0_14
LBB0_8:                                 ; %else13
                                        ;   in Loop: Header=BB0_3 Depth=1
	tbnz	w1, #4, LBB0_15
LBB0_9:                                 ; %else16
                                        ;   in Loop: Header=BB0_3 Depth=1
	tbnz	w1, #5, LBB0_16
LBB0_10:                                ; %else19
                                        ;   in Loop: Header=BB0_3 Depth=1
	tbnz	w1, #6, LBB0_17
LBB0_11:                                ; %else22
                                        ;   in Loop: Header=BB0_3 Depth=1
	tbz	w1, #7, LBB0_2
	b	LBB0_18
LBB0_12:                                ;   in Loop: Header=BB0_3 Depth=1
	movi.2d	v24, #0000000000000000
	movi.2d	v25, #0000000000000000
	movi.2d	v26, #0000000000000000
	movi.2d	v23, #0000000000000000
	and	w1, w0, #0xff
	tbz	w1, #1, LBB0_6
	b	LBB0_5
LBB0_13:                                ; %cond.load9
                                        ;   in Loop: Header=BB0_3 Depth=1
	add	x4, x16, #16
	ld1.d	{ v25 }[0], [x4]
	tbz	w1, #3, LBB0_8
LBB0_14:                                ; %cond.load12
                                        ;   in Loop: Header=BB0_3 Depth=1
	add	x4, x16, #24
	ld1.d	{ v25 }[1], [x4]
	tbz	w1, #4, LBB0_9
LBB0_15:                                ; %cond.load15
                                        ;   in Loop: Header=BB0_3 Depth=1
	add	x4, x16, #32
	ld1.d	{ v26 }[0], [x4]
	tbz	w1, #5, LBB0_10
LBB0_16:                                ; %cond.load18
                                        ;   in Loop: Header=BB0_3 Depth=1
	add	x4, x16, #40
	ld1.d	{ v26 }[1], [x4]
	tbz	w1, #6, LBB0_11
LBB0_17:                                ; %cond.load21
                                        ;   in Loop: Header=BB0_3 Depth=1
	add	x4, x16, #48
	ld1.d	{ v23 }[0], [x4]
	tbz	w1, #7, LBB0_2
LBB0_18:                                ; %cond.load24
                                        ;   in Loop: Header=BB0_3 Depth=1
	add	x1, x16, #56
	ld1.d	{ v23 }[1], [x1]
	b	LBB0_2
LBB0_19:
	movi.2d	v19, #0000000000000000
	movi.2d	v21, #0000000000000000
	movi.2d	v20, #0000000000000000
	movi.2d	v22, #0000000000000000
	movi.2d	v7, #0000000000000000
	movi.2d	v17, #0000000000000000
	movi.2d	v16, #0000000000000000
	movi.2d	v18, #0000000000000000
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	movi.2d	v3, #0000000000000000
	movi.2d	v2, #0000000000000000
LBB0_20:                                ; %L89
	fcmp	d1, #0.0
	b.eq	LBB0_23
; %bb.21:                               ; %L137
	ldp	q23, q6, [x8]
	ldp	q25, q24, [x8, #32]
	fmul.2d	v25, v25, v1[0]
	fmul.2d	v23, v23, v1[0]
	fmul.2d	v6, v6, v1[0]
	fmul.2d	v24, v24, v1[0]
	fmla.2d	v24, v22, v0[0]
	fmla.2d	v6, v21, v0[0]
	fmla.2d	v23, v19, v0[0]
	fmla.2d	v25, v20, v0[0]
	stp	q23, q6, [x8]
	stp	q25, q24, [x8, #32]
	ldp	q19, q6, [x8, #64]
	ldp	q21, q20, [x8, #96]
	fmul.2d	v21, v21, v1[0]
	fmul.2d	v19, v19, v1[0]
	fmul.2d	v6, v6, v1[0]
	fmul.2d	v20, v20, v1[0]
	fmla.2d	v20, v18, v0[0]
	fmla.2d	v6, v17, v0[0]
	fmla.2d	v19, v7, v0[0]
	fmla.2d	v21, v16, v0[0]
	stp	q19, q6, [x8, #64]
	dup.2d	v6, x3
	stp	q21, q20, [x8, #96]
	ldr	q7, [x10, lCPI0_3@PAGEOFF]
	cmgt.2d	v7, v6, v7
	ldr	q16, [x11, lCPI0_2@PAGEOFF]
	cmgt.2d	v16, v6, v16
	uzp1.4s	v7, v16, v7
	ldr	q16, [x13, lCPI0_0@PAGEOFF]
	cmgt.2d	v16, v6, v16
	ldr	q17, [x12, lCPI0_1@PAGEOFF]
	cmgt.2d	v17, v6, v17
	uzp1.4s	v16, v17, v16
	uzp1.8h	v7, v16, v7
	ldr	q16, [x9, lCPI0_4@PAGEOFF]
	and.16b	v7, v7, v16
	addv.8h	h7, v7
	fmov	w16, s7
	and	w15, w16, #0xff
	add	x14, x8, #128
	tbz	w16, #0, LBB0_24
; %bb.22:                               ; %cond.load28
	ldr	d7, [x14]
	movi.2d	v16, #0000000000000000
	movi.2d	v17, #0000000000000000
	movi.2d	v18, #0000000000000000
	tbz	w15, #1, LBB0_26
	b	LBB0_25
LBB0_23:                                ; %L133.L148_crit_edge
	fmul.2d	v1, v22, v0[0]
	fmul.2d	v20, v20, v0[0]
	fmul.2d	v21, v21, v0[0]
	fmul.2d	v19, v19, v0[0]
	stp	q19, q21, [x8]
	stp	q20, q1, [x8, #32]
	fmul.2d	v1, v18, v0[0]
	fmul.2d	v16, v16, v0[0]
	fmul.2d	v17, v17, v0[0]
	fmul.2d	v7, v7, v0[0]
	stp	q7, q17, [x8, #64]
	stp	q16, q1, [x8, #96]
	movi.2d	v1, #0000000000000000
	fneg.2d	v19, v1
	mov.16b	v16, v19
	mov.16b	v7, v19
	mov.16b	v1, v19
	b	LBB0_34
LBB0_24:
	movi.2d	v7, #0000000000000000
	movi.2d	v16, #0000000000000000
	movi.2d	v17, #0000000000000000
	movi.2d	v18, #0000000000000000
	tbz	w15, #1, LBB0_26
LBB0_25:                                ; %cond.load31
	add	x16, x14, #8
	ld1.d	{ v7 }[1], [x16]
LBB0_26:                                ; %else32
	tbnz	w15, #2, LBB0_51
; %bb.27:                               ; %else35
	tbnz	w15, #3, LBB0_52
LBB0_28:                                ; %else38
	tbnz	w15, #4, LBB0_53
LBB0_29:                                ; %else41
	tbnz	w15, #5, LBB0_54
LBB0_30:                                ; %else44
	tbnz	w15, #6, LBB0_55
LBB0_31:                                ; %else47
	tbz	w15, #7, LBB0_33
LBB0_32:                                ; %cond.load49
	add	x14, x14, #56
	ld1.d	{ v18 }[1], [x14]
LBB0_33:                                ; %else50
	fmul.2d	v19, v7, v1[0]
	fmul.2d	v16, v16, v1[0]
	fmul.2d	v7, v17, v1[0]
	fmul.2d	v1, v18, v1[0]
LBB0_34:                                ; %L148
	ldr	q17, [x13, lCPI0_0@PAGEOFF]
	cmgt.2d	v17, v6, v17
	ldr	q18, [x12, lCPI0_1@PAGEOFF]
	cmgt.2d	v18, v6, v18
	uzp1.4s	v17, v18, v17
	ldr	q18, [x11, lCPI0_2@PAGEOFF]
	cmgt.2d	v18, v6, v18
	ldr	q20, [x10, lCPI0_3@PAGEOFF]
	cmgt.2d	v6, v6, v20
	uzp1.4s	v6, v18, v6
	uzp1.8h	v6, v17, v6
	ldr	q17, [x9, lCPI0_4@PAGEOFF]
	and.16b	v6, v6, v17
	addv.8h	h6, v6
	fmov	w10, s6
	and	w9, w10, #0xff
	fmla.2d	v19, v4, v0[0]
	add	x8, x8, #128
	tbnz	w10, #0, LBB0_44
; %bb.35:                               ; %else53
	tbnz	w9, #1, LBB0_45
LBB0_36:                                ; %else55
	fmla.2d	v16, v5, v0[0]
	tbnz	w9, #2, LBB0_46
LBB0_37:                                ; %else57
	tbnz	w9, #3, LBB0_47
LBB0_38:                                ; %else59
	fmla.2d	v7, v3, v0[0]
	tbnz	w9, #4, LBB0_48
LBB0_39:                                ; %else61
	tbnz	w9, #5, LBB0_49
LBB0_40:                                ; %else63
	fmla.2d	v1, v2, v0[0]
	tbnz	w9, #6, LBB0_50
LBB0_41:                                ; %else65
	tbz	w9, #7, LBB0_43
LBB0_42:                                ; %cond.store66
	add	x8, x8, #56
	st1.d	{ v1 }[1], [x8]
LBB0_43:                                ; %else67
	mov	x0, x2
	ldp	x29, x30, [sp, #16]             ; 16-byte Folded Reload
	add	sp, sp, #32
	ret
LBB0_44:                                ; %cond.store
	str	d19, [x8]
	tbz	w9, #1, LBB0_36
LBB0_45:                                ; %cond.store54
	add	x10, x8, #8
	st1.d	{ v19 }[1], [x10]
	fmla.2d	v16, v5, v0[0]
	tbz	w9, #2, LBB0_37
LBB0_46:                                ; %cond.store56
	str	d16, [x8, #16]
	tbz	w9, #3, LBB0_38
LBB0_47:                                ; %cond.store58
	add	x10, x8, #24
	st1.d	{ v16 }[1], [x10]
	fmla.2d	v7, v3, v0[0]
	tbz	w9, #4, LBB0_39
LBB0_48:                                ; %cond.store60
	str	d7, [x8, #32]
	tbz	w9, #5, LBB0_40
LBB0_49:                                ; %cond.store62
	add	x10, x8, #40
	st1.d	{ v7 }[1], [x10]
	fmla.2d	v1, v2, v0[0]
	tbz	w9, #6, LBB0_41
LBB0_50:                                ; %cond.store64
	str	d1, [x8, #48]
	tbz	w9, #7, LBB0_43
	b	LBB0_42
LBB0_51:                                ; %cond.load34
	add	x16, x14, #16
	ld1.d	{ v16 }[0], [x16]
	tbz	w15, #3, LBB0_28
LBB0_52:                                ; %cond.load37
	add	x16, x14, #24
	ld1.d	{ v16 }[1], [x16]
	tbz	w15, #4, LBB0_29
LBB0_53:                                ; %cond.load40
	add	x16, x14, #32
	ld1.d	{ v17 }[0], [x16]
	tbz	w15, #5, LBB0_30
LBB0_54:                                ; %cond.load43
	add	x16, x14, #40
	ld1.d	{ v17 }[1], [x16]
	tbz	w15, #6, LBB0_31
LBB0_55:                                ; %cond.load46
	add	x16, x14, #48
	ld1.d	{ v18 }[0], [x16]
	tbz	w15, #7, LBB0_33
	b	LBB0_32
                                        ; -- End function
.set "l_+Core.Tuple#10685.jit", 5768463184
.subsections_via_symbols
