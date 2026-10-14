	.build_version macos, 14, 0
	.section	__TEXT,__literal16,16byte_literals
	.p2align	4, 0x0                          ; -- Begin function julia_rest!_10507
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
	.globl	"_julia_rest!_10507"
	.p2align	2
"_julia_rest!_10507":                   ; @"julia_rest!_10507"
; Function Signature: rest!(Base.Val{:masked}, Base.Val{8}, Base.Val{0}, Float64, Array{Float64, 2}, Array{Float64, 1}, Float64, Array{Float64, 1}, Int64)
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
	ldr	x16, [x0, #24]
	adrp	x13, lCPI0_0@PAGE
	adrp	x12, lCPI0_1@PAGE
	dup.2d	v3, x3
	adrp	x11, lCPI0_2@PAGE
	adrp	x10, lCPI0_3@PAGE
	adrp	x9, lCPI0_4@PAGE
	cmp	x16, #1
	b.lt	LBB0_19
; %bb.1:                                ; %L35.preheader
	ldr	x14, [x0]
	ldr	x15, [x1]
	bic	x16, x16, x16, asr #63
	ldr	x17, [x0, #16]
	lsl	x17, x17, #3
	movi.2d	v5, #0000000000000000
	ldr	q2, [x13, lCPI0_0@PAGEOFF]
	cmgt.2d	v2, v3, v2
	ldr	q4, [x12, lCPI0_1@PAGEOFF]
	cmgt.2d	v4, v3, v4
	uzp1.4s	v2, v4, v2
	ldr	q4, [x11, lCPI0_2@PAGEOFF]
	cmgt.2d	v4, v3, v4
	ldr	q6, [x10, lCPI0_3@PAGEOFF]
	cmgt.2d	v6, v3, v6
	uzp1.4s	v4, v4, v6
	uzp1.8h	v2, v2, v4
	ldr	q4, [x9, lCPI0_4@PAGEOFF]
	and.16b	v2, v2, v4
	addv.8h	h2, v2
	fmov	w0, s2
	movi.2d	v6, #0000000000000000
	movi.2d	v4, #0000000000000000
	movi.2d	v2, #0000000000000000
	b	LBB0_3
LBB0_2:                                 ; %else23
                                        ;   in Loop: Header=BB0_3 Depth=1
	ldr	d19, [x15], #8
	fmla.2d	v5, v7, v19[0]
	fmla.2d	v6, v16, v19[0]
	fmla.2d	v4, v17, v19[0]
	fmla.2d	v2, v18, v19[0]
	add	x14, x14, x17
	subs	x16, x16, #1
	b.eq	LBB0_20
LBB0_3:                                 ; %L35
                                        ; =>This Inner Loop Header: Depth=1
	tbz	w0, #0, LBB0_12
; %bb.4:                                ; %cond.load
                                        ;   in Loop: Header=BB0_3 Depth=1
	ldr	d7, [x14]
	movi.2d	v16, #0000000000000000
	movi.2d	v17, #0000000000000000
	movi.2d	v18, #0000000000000000
	and	w1, w0, #0xff
	tbz	w1, #1, LBB0_6
LBB0_5:                                 ; %cond.load4
                                        ;   in Loop: Header=BB0_3 Depth=1
	add	x4, x14, #8
	ld1.d	{ v7 }[1], [x4]
LBB0_6:                                 ; %else5
                                        ;   in Loop: Header=BB0_3 Depth=1
	tbnz	w1, #2, LBB0_13
; %bb.7:                                ; %else8
                                        ;   in Loop: Header=BB0_3 Depth=1
	tbnz	w1, #3, LBB0_14
LBB0_8:                                 ; %else11
                                        ;   in Loop: Header=BB0_3 Depth=1
	tbnz	w1, #4, LBB0_15
LBB0_9:                                 ; %else14
                                        ;   in Loop: Header=BB0_3 Depth=1
	tbnz	w1, #5, LBB0_16
LBB0_10:                                ; %else17
                                        ;   in Loop: Header=BB0_3 Depth=1
	tbnz	w1, #6, LBB0_17
LBB0_11:                                ; %else20
                                        ;   in Loop: Header=BB0_3 Depth=1
	tbz	w1, #7, LBB0_2
	b	LBB0_18
LBB0_12:                                ;   in Loop: Header=BB0_3 Depth=1
	movi.2d	v7, #0000000000000000
	movi.2d	v16, #0000000000000000
	movi.2d	v17, #0000000000000000
	movi.2d	v18, #0000000000000000
	and	w1, w0, #0xff
	tbz	w1, #1, LBB0_6
	b	LBB0_5
LBB0_13:                                ; %cond.load7
                                        ;   in Loop: Header=BB0_3 Depth=1
	add	x4, x14, #16
	ld1.d	{ v16 }[0], [x4]
	tbz	w1, #3, LBB0_8
LBB0_14:                                ; %cond.load10
                                        ;   in Loop: Header=BB0_3 Depth=1
	add	x4, x14, #24
	ld1.d	{ v16 }[1], [x4]
	tbz	w1, #4, LBB0_9
LBB0_15:                                ; %cond.load13
                                        ;   in Loop: Header=BB0_3 Depth=1
	add	x4, x14, #32
	ld1.d	{ v17 }[0], [x4]
	tbz	w1, #5, LBB0_10
LBB0_16:                                ; %cond.load16
                                        ;   in Loop: Header=BB0_3 Depth=1
	add	x4, x14, #40
	ld1.d	{ v17 }[1], [x4]
	tbz	w1, #6, LBB0_11
LBB0_17:                                ; %cond.load19
                                        ;   in Loop: Header=BB0_3 Depth=1
	add	x4, x14, #48
	ld1.d	{ v18 }[0], [x4]
	tbz	w1, #7, LBB0_2
LBB0_18:                                ; %cond.load22
                                        ;   in Loop: Header=BB0_3 Depth=1
	add	x1, x14, #56
	ld1.d	{ v18 }[1], [x1]
	b	LBB0_2
LBB0_19:
	movi.2d	v5, #0000000000000000
	movi.2d	v6, #0000000000000000
	movi.2d	v4, #0000000000000000
	movi.2d	v2, #0000000000000000
LBB0_20:                                ; %L63
	fcmp	d1, #0.0
	b.eq	LBB0_23
; %bb.21:                               ; %L68
	dup.2d	v3, x3
	ldr	q7, [x10, lCPI0_3@PAGEOFF]
	cmgt.2d	v7, v3, v7
	ldr	q16, [x11, lCPI0_2@PAGEOFF]
	cmgt.2d	v16, v3, v16
	uzp1.4s	v7, v16, v7
	ldr	q16, [x13, lCPI0_0@PAGEOFF]
	cmgt.2d	v16, v3, v16
	ldr	q17, [x12, lCPI0_1@PAGEOFF]
	cmgt.2d	v17, v3, v17
	uzp1.4s	v16, v17, v16
	uzp1.8h	v7, v16, v7
	ldr	q16, [x9, lCPI0_4@PAGEOFF]
	and.16b	v7, v7, v16
	addv.8h	h7, v7
	fmov	w15, s7
	and	w14, w15, #0xff
	tbz	w15, #0, LBB0_24
; %bb.22:                               ; %cond.load26
	ldr	d7, [x8]
	movi.2d	v16, #0000000000000000
	movi.2d	v17, #0000000000000000
	movi.2d	v18, #0000000000000000
	tbz	w14, #1, LBB0_26
	b	LBB0_25
LBB0_23:                                ; %L63.L79_crit_edge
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
	tbz	w14, #1, LBB0_26
LBB0_25:                                ; %cond.load29
	add	x15, x8, #8
	ld1.d	{ v7 }[1], [x15]
LBB0_26:                                ; %else30
	tbnz	w14, #2, LBB0_51
; %bb.27:                               ; %else33
	tbnz	w14, #3, LBB0_52
LBB0_28:                                ; %else36
	tbnz	w14, #4, LBB0_53
LBB0_29:                                ; %else39
	tbnz	w14, #5, LBB0_54
LBB0_30:                                ; %else42
	tbnz	w14, #6, LBB0_55
LBB0_31:                                ; %else45
	tbz	w14, #7, LBB0_33
LBB0_32:                                ; %cond.load47
	add	x14, x8, #56
	ld1.d	{ v18 }[1], [x14]
LBB0_33:                                ; %else48
	fmul.2d	v19, v7, v1[0]
	fmul.2d	v16, v16, v1[0]
	fmul.2d	v7, v17, v1[0]
	fmul.2d	v1, v18, v1[0]
LBB0_34:                                ; %L79
	ldr	q17, [x13, lCPI0_0@PAGEOFF]
	cmgt.2d	v17, v3, v17
	ldr	q18, [x12, lCPI0_1@PAGEOFF]
	cmgt.2d	v18, v3, v18
	uzp1.4s	v17, v18, v17
	ldr	q18, [x11, lCPI0_2@PAGEOFF]
	cmgt.2d	v18, v3, v18
	ldr	q20, [x10, lCPI0_3@PAGEOFF]
	cmgt.2d	v3, v3, v20
	uzp1.4s	v3, v18, v3
	uzp1.8h	v3, v17, v3
	ldr	q17, [x9, lCPI0_4@PAGEOFF]
	and.16b	v3, v3, v17
	addv.8h	h3, v3
	fmov	w10, s3
	and	w9, w10, #0xff
	fmla.2d	v19, v5, v0[0]
	tbnz	w10, #0, LBB0_44
; %bb.35:                               ; %else51
	tbnz	w9, #1, LBB0_45
LBB0_36:                                ; %else53
	fmla.2d	v16, v6, v0[0]
	tbnz	w9, #2, LBB0_46
LBB0_37:                                ; %else55
	tbnz	w9, #3, LBB0_47
LBB0_38:                                ; %else57
	fmla.2d	v7, v4, v0[0]
	tbnz	w9, #4, LBB0_48
LBB0_39:                                ; %else59
	tbnz	w9, #5, LBB0_49
LBB0_40:                                ; %else61
	fmla.2d	v1, v2, v0[0]
	tbnz	w9, #6, LBB0_50
LBB0_41:                                ; %else63
	tbz	w9, #7, LBB0_43
LBB0_42:                                ; %cond.store64
	add	x8, x8, #56
	st1.d	{ v1 }[1], [x8]
LBB0_43:                                ; %else65
	mov	x0, x2
	ldp	x29, x30, [sp, #16]             ; 16-byte Folded Reload
	add	sp, sp, #32
	ret
LBB0_44:                                ; %cond.store
	str	d19, [x8]
	tbz	w9, #1, LBB0_36
LBB0_45:                                ; %cond.store52
	add	x10, x8, #8
	st1.d	{ v19 }[1], [x10]
	fmla.2d	v16, v6, v0[0]
	tbz	w9, #2, LBB0_37
LBB0_46:                                ; %cond.store54
	str	d16, [x8, #16]
	tbz	w9, #3, LBB0_38
LBB0_47:                                ; %cond.store56
	add	x10, x8, #24
	st1.d	{ v16 }[1], [x10]
	fmla.2d	v7, v4, v0[0]
	tbz	w9, #4, LBB0_39
LBB0_48:                                ; %cond.store58
	str	d7, [x8, #32]
	tbz	w9, #5, LBB0_40
LBB0_49:                                ; %cond.store60
	add	x10, x8, #40
	st1.d	{ v7 }[1], [x10]
	fmla.2d	v1, v2, v0[0]
	tbz	w9, #6, LBB0_41
LBB0_50:                                ; %cond.store62
	str	d1, [x8, #48]
	tbz	w9, #7, LBB0_43
	b	LBB0_42
LBB0_51:                                ; %cond.load32
	add	x15, x8, #16
	ld1.d	{ v16 }[0], [x15]
	tbz	w14, #3, LBB0_28
LBB0_52:                                ; %cond.load35
	add	x15, x8, #24
	ld1.d	{ v16 }[1], [x15]
	tbz	w14, #4, LBB0_29
LBB0_53:                                ; %cond.load38
	add	x15, x8, #32
	ld1.d	{ v17 }[0], [x15]
	tbz	w14, #5, LBB0_30
LBB0_54:                                ; %cond.load41
	add	x15, x8, #40
	ld1.d	{ v17 }[1], [x15]
	tbz	w14, #6, LBB0_31
LBB0_55:                                ; %cond.load44
	add	x15, x8, #48
	ld1.d	{ v18 }[0], [x15]
	tbz	w14, #7, LBB0_33
	b	LBB0_32
                                        ; -- End function
.subsections_via_symbols
