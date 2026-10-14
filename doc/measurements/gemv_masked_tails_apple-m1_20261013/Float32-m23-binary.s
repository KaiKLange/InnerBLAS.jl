	.build_version macos, 14, 0
	.section	__TEXT,__text,regular,pure_instructions
	.globl	"_julia_rest!_10066"            ; -- Begin function julia_rest!_10066
	.p2align	2
"_julia_rest!_10066":                   ; @"julia_rest!_10066"
; Function Signature: rest!(Base.Val{:binary}, Base.Val{16}, Base.Val{1}, Float32, Array{Float32, 2}, Array{Float32, 1}, Float32, Array{Float32, 1}, Int64)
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
	cmp	x3, #15
	b.hi	LBB0_167
; %bb.1:                                ; %top
	ldr	x11, [x0]
	ldr	x9, [x1]
	ldr	x8, [x2]
	ldp	x12, x10, [x0, #16]
Lloh0:
	adrp	x13, LJTI0_0@PAGE
Lloh1:
	add	x13, x13, LJTI0_0@PAGEOFF
	adr	x14, LBB0_2
	ldrh	w15, [x13, x3, lsl #1]
	add	x14, x14, x15, lsl #2
	br	x14
LBB0_2:                                 ; %L22
	cmp	x10, #1
	b.lt	LBB0_133
; %bb.3:                                ; %L37.preheader
	lsl	x12, x12, #2
	movi.2d	v2, #0000000000000000
	movi.2d	v4, #0000000000000000
	movi.2d	v3, #0000000000000000
	movi.2d	v5, #0000000000000000
	bic	x10, x10, x10, asr #63
LBB0_4:                                 ; %L37
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q7, q6, [x11, #32]
	ldp	q16, q17, [x11]
	ld1r.4s	{ v18 }, [x9], #4
	fmla.4s	v4, v18, v17
	fmla.4s	v2, v18, v16
	fmla.4s	v3, v18, v7
	fmla.4s	v5, v18, v6
	add	x11, x11, x12
	subs	x10, x10, #1
	b.ne	LBB0_4
; %bb.5:                                ; %L62
	fcmp	s1, #0.0
	b.eq	LBB0_134
LBB0_6:                                 ; %L67
	ldp	q17, q16, [x8]
	ldp	q7, q6, [x8, #32]
	fmul.4s	v6, v6, v1[0]
	fmul.4s	v7, v7, v1[0]
	fmul.4s	v16, v16, v1[0]
	fmul.4s	v1, v17, v1[0]
	b	LBB0_135
LBB0_7:                                 ; %L1626
	movi.2d	v3, #0000000000000000
	cmp	x10, #1
	b.lt	LBB0_82
; %bb.8:                                ; %L1644.preheader
	add	x11, x11, #112
	movi	d2, #0000000000000000
	lsl	x12, x12, #2
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	bic	x10, x10, x10, asr #63
	movi.2d	v6, #0000000000000000
	movi.2d	v7, #0000000000000000
	movi.2d	v16, #0000000000000000
	movi.2d	v17, #0000000000000000
LBB0_9:                                 ; %L1644
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q18, q19, [x11, #-112]
	ldp	q21, q20, [x11, #-80]
	ldr	s22, [x9], #4
	fmla.4s	v16, v21, v22[0]
	fmla.4s	v7, v19, v22[0]
	fmla.4s	v6, v18, v22[0]
	fmla.4s	v17, v20, v22[0]
	ldp	q18, q19, [x11, #-48]
	fmla.4s	v5, v19, v22[0]
	fmla.4s	v4, v18, v22[0]
	dup.4s	v18, v22[0]
	ldur	q19, [x11, #-16]
	fmla.4s	v3, v19, v22[0]
	ldr	d19, [x11]
	fmla.2s	v2, v18, v19
	add	x11, x11, x12
	subs	x10, x10, #1
	b.ne	LBB0_9
; %bb.10:                               ; %L1702
	fcmp	s1, #0.0
	b.eq	LBB0_83
LBB0_11:                                ; %L1710
	ldp	q19, q18, [x8]
	ldp	q21, q20, [x8, #32]
	fmul.4s	v21, v21, v1[0]
	fmul.4s	v19, v19, v1[0]
	fmul.4s	v18, v18, v1[0]
	fmul.4s	v20, v20, v1[0]
	fmla.4s	v20, v17, v0[0]
	fmla.4s	v18, v7, v0[0]
	fmla.4s	v19, v6, v0[0]
	fmla.4s	v21, v16, v0[0]
	stp	q19, q18, [x8]
	stp	q21, q20, [x8, #32]
	ldp	q6, q7, [x8, #64]
	fmul.4s	v7, v7, v1[0]
	fmul.4s	v6, v6, v1[0]
	b	LBB0_84
LBB0_12:                                ; %L1203
	movi.2d	v4, #0000000000000000
	cmp	x10, #1
	b.lt	LBB0_88
; %bb.13:                               ; %L1221.preheader
	add	x11, x11, #104
	movi	d2, #0000000000000000
	lsl	x12, x12, #2
	movi	d3, #0000000000000000
	movi.2d	v5, #0000000000000000
	bic	x10, x10, x10, asr #63
	movi.2d	v6, #0000000000000000
	movi.2d	v7, #0000000000000000
	movi.2d	v16, #0000000000000000
	movi.2d	v17, #0000000000000000
LBB0_14:                                ; %L1221
                                        ; =>This Inner Loop Header: Depth=1
	ldur	q18, [x11, #-56]
	ldur	q19, [x11, #-104]
	ldur	q20, [x11, #-88]
	ldur	q21, [x11, #-72]
	ldr	s22, [x9], #4
	fmla.4s	v16, v21, v22[0]
	fmla.4s	v7, v20, v22[0]
	fmla.4s	v6, v19, v22[0]
	fmla.4s	v17, v18, v22[0]
	ldur	q18, [x11, #-40]
	ldur	q19, [x11, #-24]
	dup.4s	v20, v22[0]
	fmla.4s	v5, v19, v22[0]
	fmla.4s	v4, v18, v22[0]
	ldur	d18, [x11, #-8]
	fmla.2s	v3, v20, v18
	ldr	s18, [x11]
	fmla.2s	v2, v22, v18
	add	x11, x11, x12
	subs	x10, x10, #1
	b.ne	LBB0_14
; %bb.15:                               ; %L1279
	fcmp	s1, #0.0
	b.eq	LBB0_89
LBB0_16:                                ; %L1287
	ldp	q19, q18, [x8]
	ldp	q21, q20, [x8, #32]
	fmul.4s	v21, v21, v1[0]
	fmul.4s	v19, v19, v1[0]
	fmul.4s	v18, v18, v1[0]
	fmul.4s	v20, v20, v1[0]
	fmla.4s	v20, v17, v0[0]
	fmla.4s	v18, v7, v0[0]
	fmla.4s	v19, v6, v0[0]
	fmla.4s	v21, v16, v0[0]
	stp	q19, q18, [x8]
	stp	q21, q20, [x8, #32]
	ldp	q6, q7, [x8, #64]
	fmul.4s	v7, v7, v1[0]
	fmul.4s	v6, v6, v1[0]
	b	LBB0_90
LBB0_17:                                ; %L386
	cmp	x10, #1
	b.lt	LBB0_94
; %bb.18:                               ; %L402.preheader
	add	x11, x11, #64
	lsl	x12, x12, #2
	movi.2d	v2, #0000000000000000
	movi.2d	v3, #0000000000000000
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	bic	x10, x10, x10, asr #63
	movi.2d	v6, #0000000000000000
LBB0_19:                                ; %L402
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q16, q7, [x11, #-32]
	ldp	q17, q18, [x11, #-64]
	ld1r.4s	{ v19 }, [x9], #4
	fmla.4s	v4, v19, v18
	fmla.4s	v3, v19, v17
	fmla.4s	v5, v19, v16
	fmla.4s	v6, v19, v7
	ldr	q7, [x11]
	fmla.4s	v2, v19, v7
	add	x11, x11, x12
	subs	x10, x10, #1
	b.ne	LBB0_19
; %bb.20:                               ; %L438
	fcmp	s1, #0.0
	b.eq	LBB0_95
LBB0_21:                                ; %L444
	ldp	q16, q7, [x8]
	ldp	q18, q17, [x8, #32]
	fmul.4s	v18, v18, v1[0]
	fmul.4s	v16, v16, v1[0]
	fmul.4s	v7, v7, v1[0]
	fmul.4s	v17, v17, v1[0]
	fmla.4s	v17, v6, v0[0]
	fmla.4s	v7, v4, v0[0]
	fmla.4s	v16, v3, v0[0]
	fmla.4s	v18, v5, v0[0]
	stp	q16, q7, [x8]
	stp	q18, q17, [x8, #32]
	ldr	q3, [x8, #64]
	fmul.4s	v1, v3, v1[0]
	b	LBB0_96
LBB0_22:                                ; %L1354
	movi.2d	v2, #0000000000000000
	cmp	x10, #1
	b.lt	LBB0_97
; %bb.23:                               ; %L1371.preheader
	add	x11, x11, #96
	lsl	x12, x12, #2
	movi.2d	v3, #0000000000000000
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	bic	x10, x10, x10, asr #63
	movi.2d	v6, #0000000000000000
	movi.2d	v7, #0000000000000000
	movi.2d	v16, #0000000000000000
LBB0_24:                                ; %L1371
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q18, q17, [x11, #-64]
	ldp	q19, q20, [x11, #-96]
	ld1r.4s	{ v21 }, [x9], #4
	fmla.4s	v6, v21, v20
	fmla.4s	v5, v21, v19
	fmla.4s	v7, v21, v18
	fmla.4s	v16, v21, v17
	ldp	q17, q18, [x11, #-32]
	fmla.4s	v4, v21, v18
	fmla.4s	v3, v21, v17
	ldr	q17, [x11]
	fmla.4s	v2, v21, v17
	add	x11, x11, x12
	subs	x10, x10, #1
	b.ne	LBB0_24
; %bb.25:                               ; %L1418
	fcmp	s1, #0.0
	b.eq	LBB0_98
LBB0_26:                                ; %L1425
	ldp	q18, q17, [x8]
	ldp	q20, q19, [x8, #32]
	fmul.4s	v20, v20, v1[0]
	fmul.4s	v18, v18, v1[0]
	fmul.4s	v17, v17, v1[0]
	fmul.4s	v19, v19, v1[0]
	fmla.4s	v19, v16, v0[0]
	fmla.4s	v17, v6, v0[0]
	fmla.4s	v18, v5, v0[0]
	fmla.4s	v20, v7, v0[0]
	stp	q18, q17, [x8]
	stp	q20, q19, [x8, #32]
	ldp	q5, q6, [x8, #64]
	fmul.4s	v6, v6, v1[0]
	fmul.4s	v5, v5, v1[0]
	b	LBB0_99
LBB0_27:                                ; %L961
	movi.2d	v3, #0000000000000000
	cmp	x10, #1
	b.lt	LBB0_103
; %bb.28:                               ; %L978.preheader
	add	x11, x11, #96
	lsl	x12, x12, #2
	movi	d2, #0000000000000000
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	bic	x10, x10, x10, asr #63
	movi.2d	v6, #0000000000000000
	movi.2d	v7, #0000000000000000
	movi.2d	v16, #0000000000000000
LBB0_29:                                ; %L978
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q17, q18, [x11, #-96]
	ldp	q20, q19, [x11, #-64]
	ldr	s21, [x9], #4
	fmla.4s	v7, v20, v21[0]
	fmla.4s	v6, v18, v21[0]
	fmla.4s	v5, v17, v21[0]
	fmla.4s	v16, v19, v21[0]
	ldp	q17, q18, [x11, #-32]
	fmla.4s	v4, v18, v21[0]
	fmla.4s	v3, v17, v21[0]
	ldr	s17, [x11]
	fmla.2s	v2, v21, v17
	add	x11, x11, x12
	subs	x10, x10, #1
	b.ne	LBB0_29
; %bb.30:                               ; %L1025
	fcmp	s1, #0.0
	b.eq	LBB0_104
LBB0_31:                                ; %L1032
	ldp	q18, q17, [x8]
	ldp	q20, q19, [x8, #32]
	fmul.4s	v20, v20, v1[0]
	fmul.4s	v18, v18, v1[0]
	fmul.4s	v17, v17, v1[0]
	fmul.4s	v19, v19, v1[0]
	fmla.4s	v19, v16, v0[0]
	fmla.4s	v17, v6, v0[0]
	fmla.4s	v18, v5, v0[0]
	fmla.4s	v20, v7, v0[0]
	stp	q18, q17, [x8]
	stp	q20, q19, [x8, #32]
	ldp	q5, q6, [x8, #64]
	fmul.4s	v6, v6, v1[0]
	fmul.4s	v5, v5, v1[0]
	b	LBB0_105
LBB0_32:                                ; %L174
	cmp	x10, #1
	b.lt	LBB0_109
; %bb.33:                               ; %L190.preheader
	add	x11, x11, #64
	lsl	x12, x12, #2
	movi.2d	v3, #0000000000000000
	movi	d2, #0000000000000000
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	bic	x10, x10, x10, asr #63
	movi.2d	v6, #0000000000000000
LBB0_34:                                ; %L190
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q7, q16, [x11, #-64]
	ldp	q18, q17, [x11, #-32]
	ldr	s19, [x9], #4
	dup.4s	v20, v19[0]
	fmla.4s	v5, v18, v19[0]
	fmla.4s	v4, v16, v19[0]
	fmla.4s	v3, v7, v19[0]
	fmla.4s	v6, v17, v19[0]
	ldr	d7, [x11]
	fmla.2s	v2, v20, v7
	add	x11, x11, x12
	subs	x10, x10, #1
	b.ne	LBB0_34
; %bb.35:                               ; %L226
	fcmp	s1, #0.0
	b.eq	LBB0_110
LBB0_36:                                ; %L232
	dup.4s	v7, v1[0]
	ldp	q17, q16, [x8]
	ldp	q19, q18, [x8, #32]
	fmul.4s	v19, v19, v1[0]
	fmul.4s	v17, v17, v1[0]
	fmul.4s	v16, v16, v1[0]
	fmul.4s	v1, v18, v1[0]
	fmla.4s	v1, v6, v0[0]
	fmla.4s	v16, v4, v0[0]
	fmla.4s	v17, v3, v0[0]
	fmla.4s	v19, v5, v0[0]
	stp	q17, q16, [x8]
	stp	q19, q1, [x8, #32]
	ldr	d1, [x8, #64]
	fmul.2s	v1, v7, v1
	b	LBB0_111
LBB0_37:                                ; %L1777
	movi.2d	v3, #0000000000000000
	cmp	x10, #1
	b.lt	LBB0_112
; %bb.38:                               ; %L1796.preheader
	add	x11, x11, #120
	movi	d2, #0000000000000000
	lsl	x12, x12, #2
	movi	d4, #0000000000000000
	movi.2d	v5, #0000000000000000
	bic	x10, x10, x10, asr #63
	movi.2d	v6, #0000000000000000
	movi.2d	v7, #0000000000000000
	movi.2d	v16, #0000000000000000
	movi.2d	v17, #0000000000000000
	movi.2d	v18, #0000000000000000
LBB0_39:                                ; %L1796
                                        ; =>This Inner Loop Header: Depth=1
	ldur	q19, [x11, #-72]
	ldur	q20, [x11, #-120]
	ldur	q21, [x11, #-104]
	ldur	q22, [x11, #-88]
	ldr	s23, [x9], #4
	fmla.4s	v17, v22, v23[0]
	fmla.4s	v16, v21, v23[0]
	fmla.4s	v7, v20, v23[0]
	fmla.4s	v18, v19, v23[0]
	ldur	q19, [x11, #-56]
	ldur	q20, [x11, #-40]
	fmla.4s	v6, v20, v23[0]
	fmla.4s	v5, v19, v23[0]
	ldur	q19, [x11, #-24]
	dup.4s	v20, v23[0]
	fmla.4s	v3, v19, v23[0]
	ldur	d19, [x11, #-8]
	fmla.2s	v4, v20, v19
	ldr	s19, [x11]
	fmla.2s	v2, v23, v19
	add	x11, x11, x12
	subs	x10, x10, #1
	b.ne	LBB0_39
; %bb.40:                               ; %L1865
	fcmp	s1, #0.0
	b.eq	LBB0_113
LBB0_41:                                ; %L1874
	ldp	q20, q19, [x8]
	ldp	q22, q21, [x8, #32]
	fmul.4s	v22, v22, v1[0]
	fmul.4s	v20, v20, v1[0]
	fmul.4s	v19, v19, v1[0]
	fmul.4s	v21, v21, v1[0]
	fmla.4s	v21, v18, v0[0]
	fmla.4s	v19, v16, v0[0]
	fmla.4s	v20, v7, v0[0]
	fmla.4s	v22, v17, v0[0]
	stp	q20, q19, [x8]
	stp	q22, q21, [x8, #32]
	ldp	q7, q16, [x8, #64]
	fmul.4s	v16, v16, v1[0]
	fmul.4s	v7, v7, v1[0]
	b	LBB0_114
LBB0_42:                                ; %L265
	cmp	x10, #1
	b.lt	LBB0_121
; %bb.43:                               ; %L282.preheader
	add	x11, x11, #72
	lsl	x12, x12, #2
	movi.2d	v4, #0000000000000000
	movi	d2, #0000000000000000
	movi	d3, #0000000000000000
	movi.2d	v5, #0000000000000000
	bic	x10, x10, x10, asr #63
	movi.2d	v6, #0000000000000000
	movi.2d	v7, #0000000000000000
LBB0_44:                                ; %L282
                                        ; =>This Inner Loop Header: Depth=1
	ldur	q16, [x11, #-24]
	ldur	q17, [x11, #-72]
	ldur	q18, [x11, #-56]
	ldur	q19, [x11, #-40]
	ldr	s20, [x9], #4
	dup.4s	v21, v20[0]
	fmla.4s	v6, v19, v20[0]
	fmla.4s	v5, v18, v20[0]
	fmla.4s	v4, v17, v20[0]
	fmla.4s	v7, v16, v20[0]
	ldur	d16, [x11, #-8]
	fmla.2s	v3, v21, v16
	ldr	s16, [x11]
	fmla.2s	v2, v20, v16
	add	x11, x11, x12
	subs	x10, x10, #1
	b.ne	LBB0_44
; %bb.45:                               ; %L329
	fcmp	s1, #0.0
	b.eq	LBB0_122
LBB0_46:                                ; %L336
	dup.4s	v16, v1[0]
	ldp	q18, q17, [x8]
	ldp	q20, q19, [x8, #32]
	fmul.4s	v20, v20, v1[0]
	fmul.4s	v18, v18, v1[0]
	fmul.4s	v17, v17, v1[0]
	fmul.4s	v19, v19, v1[0]
	fmla.4s	v19, v7, v0[0]
	fmla.4s	v17, v5, v0[0]
	fmla.4s	v18, v4, v0[0]
	fmla.4s	v20, v6, v0[0]
	stp	q18, q17, [x8]
	stp	q20, q19, [x8, #32]
	ldr	d4, [x8, #64]
	fmul.2s	v4, v16, v4
	b	LBB0_123
LBB0_47:                                ; %L719
	movi.2d	v3, #0000000000000000
	cmp	x10, #1
	b.lt	LBB0_127
; %bb.48:                               ; %L737.preheader
	add	x11, x11, #88
	lsl	x12, x12, #2
	movi	d2, #0000000000000000
	movi	d4, #0000000000000000
	movi.2d	v5, #0000000000000000
	bic	x10, x10, x10, asr #63
	movi.2d	v6, #0000000000000000
	movi.2d	v7, #0000000000000000
	movi.2d	v16, #0000000000000000
LBB0_49:                                ; %L737
                                        ; =>This Inner Loop Header: Depth=1
	ldur	q17, [x11, #-40]
	ldur	q18, [x11, #-88]
	ldur	q19, [x11, #-72]
	ldur	q20, [x11, #-56]
	ldr	s21, [x9], #4
	fmla.4s	v7, v20, v21[0]
	fmla.4s	v6, v19, v21[0]
	fmla.4s	v5, v18, v21[0]
	fmla.4s	v16, v17, v21[0]
	ldur	q17, [x11, #-24]
	dup.4s	v18, v21[0]
	fmla.4s	v3, v17, v21[0]
	ldur	d17, [x11, #-8]
	fmla.2s	v4, v18, v17
	ldr	s17, [x11]
	fmla.2s	v2, v21, v17
	add	x11, x11, x12
	subs	x10, x10, #1
	b.ne	LBB0_49
; %bb.50:                               ; %L795
	fcmp	s1, #0.0
	b.eq	LBB0_128
LBB0_51:                                ; %L803
	ldp	q18, q17, [x8]
	ldp	q20, q19, [x8, #32]
	fmul.4s	v20, v20, v1[0]
	fmul.4s	v18, v18, v1[0]
	fmul.4s	v17, v17, v1[0]
	fmul.4s	v19, v19, v1[0]
	fmla.4s	v19, v16, v0[0]
	fmla.4s	v17, v6, v0[0]
	fmla.4s	v18, v5, v0[0]
	fmla.4s	v20, v7, v0[0]
	stp	q18, q17, [x8]
	stp	q20, q19, [x8, #32]
	ldr	q5, [x8, #64]
	fmul.4s	v5, v5, v1[0]
	b	LBB0_129
LBB0_52:                                ; %L83
	cmp	x10, #1
	b.lt	LBB0_136
; %bb.53:                               ; %L99.preheader
	add	x11, x11, #64
	lsl	x12, x12, #2
	movi.2d	v3, #0000000000000000
	movi	d2, #0000000000000000
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	bic	x10, x10, x10, asr #63
	movi.2d	v6, #0000000000000000
LBB0_54:                                ; %L99
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q7, q16, [x11, #-64]
	ldp	q18, q17, [x11, #-32]
	ldr	s19, [x9], #4
	fmla.4s	v5, v18, v19[0]
	fmla.4s	v4, v16, v19[0]
	fmla.4s	v3, v7, v19[0]
	fmla.4s	v6, v17, v19[0]
	ldr	s7, [x11]
	fmla.2s	v2, v19, v7
	add	x11, x11, x12
	subs	x10, x10, #1
	b.ne	LBB0_54
; %bb.55:                               ; %L135
	fcmp	s1, #0.0
	b.eq	LBB0_137
LBB0_56:                                ; %L141
	ldp	q16, q7, [x8]
	ldp	q18, q17, [x8, #32]
	fmul.4s	v18, v18, v1[0]
	fmul.4s	v16, v16, v1[0]
	fmul.4s	v7, v7, v1[0]
	fmul.4s	v17, v17, v1[0]
	fmla.4s	v17, v6, v0[0]
	fmla.4s	v7, v4, v0[0]
	fmla.4s	v16, v3, v0[0]
	fmla.4s	v18, v5, v0[0]
	stp	q16, q7, [x8]
	stp	q18, q17, [x8, #32]
	ldr	s3, [x8, #64]
	fmul.2s	v1, v1, v3
	b	LBB0_138
LBB0_57:                                ; %L477
	cmp	x10, #1
	b.lt	LBB0_139
; %bb.58:                               ; %L494.preheader
	add	x11, x11, #80
	lsl	x12, x12, #2
	movi.2d	v3, #0000000000000000
	movi	d2, #0000000000000000
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	bic	x10, x10, x10, asr #63
	movi.2d	v6, #0000000000000000
	movi.2d	v7, #0000000000000000
LBB0_59:                                ; %L494
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q16, q17, [x11, #-80]
	ldp	q19, q18, [x11, #-48]
	ldr	s20, [x9], #4
	fmla.4s	v6, v19, v20[0]
	fmla.4s	v5, v17, v20[0]
	fmla.4s	v4, v16, v20[0]
	fmla.4s	v7, v18, v20[0]
	ldur	q16, [x11, #-16]
	fmla.4s	v3, v16, v20[0]
	ldr	s16, [x11]
	fmla.2s	v2, v20, v16
	add	x11, x11, x12
	subs	x10, x10, #1
	b.ne	LBB0_59
; %bb.60:                               ; %L541
	fcmp	s1, #0.0
	b.eq	LBB0_140
LBB0_61:                                ; %L548
	ldp	q17, q16, [x8]
	ldp	q19, q18, [x8, #32]
	fmul.4s	v19, v19, v1[0]
	fmul.4s	v17, v17, v1[0]
	fmul.4s	v16, v16, v1[0]
	fmul.4s	v18, v18, v1[0]
	fmla.4s	v18, v7, v0[0]
	fmla.4s	v16, v5, v0[0]
	fmla.4s	v17, v4, v0[0]
	fmla.4s	v19, v6, v0[0]
	stp	q17, q16, [x8]
	stp	q19, q18, [x8, #32]
	ldr	q4, [x8, #64]
	fmul.4s	v4, v4, v1[0]
	b	LBB0_141
LBB0_62:                                ; %L1475
	movi.2d	v3, #0000000000000000
	cmp	x10, #1
	b.lt	LBB0_145
; %bb.63:                               ; %L1493.preheader
	add	x11, x11, #112
	movi	d2, #0000000000000000
	lsl	x12, x12, #2
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	bic	x10, x10, x10, asr #63
	movi.2d	v6, #0000000000000000
	movi.2d	v7, #0000000000000000
	movi.2d	v16, #0000000000000000
	movi.2d	v17, #0000000000000000
LBB0_64:                                ; %L1493
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q18, q19, [x11, #-112]
	ldp	q21, q20, [x11, #-80]
	ldr	s22, [x9], #4
	fmla.4s	v16, v21, v22[0]
	fmla.4s	v7, v19, v22[0]
	fmla.4s	v6, v18, v22[0]
	fmla.4s	v17, v20, v22[0]
	ldp	q18, q19, [x11, #-48]
	fmla.4s	v5, v19, v22[0]
	fmla.4s	v4, v18, v22[0]
	ldur	q18, [x11, #-16]
	fmla.4s	v3, v18, v22[0]
	ldr	s18, [x11]
	fmla.2s	v2, v22, v18
	add	x11, x11, x12
	subs	x10, x10, #1
	b.ne	LBB0_64
; %bb.65:                               ; %L1551
	fcmp	s1, #0.0
	b.eq	LBB0_146
LBB0_66:                                ; %L1559
	ldp	q19, q18, [x8]
	ldp	q21, q20, [x8, #32]
	fmul.4s	v21, v21, v1[0]
	fmul.4s	v19, v19, v1[0]
	fmul.4s	v18, v18, v1[0]
	fmul.4s	v20, v20, v1[0]
	fmla.4s	v20, v17, v0[0]
	fmla.4s	v18, v7, v0[0]
	fmla.4s	v19, v6, v0[0]
	fmla.4s	v21, v16, v0[0]
	stp	q19, q18, [x8]
	stp	q21, q20, [x8, #32]
	ldp	q6, q7, [x8, #64]
	fmul.4s	v7, v7, v1[0]
	fmul.4s	v6, v6, v1[0]
	b	LBB0_147
LBB0_67:                                ; %L598
	cmp	x10, #1
	b.lt	LBB0_151
; %bb.68:                               ; %L615.preheader
	add	x11, x11, #80
	lsl	x12, x12, #2
	movi.2d	v3, #0000000000000000
	movi	d2, #0000000000000000
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	bic	x10, x10, x10, asr #63
	movi.2d	v6, #0000000000000000
	movi.2d	v7, #0000000000000000
LBB0_69:                                ; %L615
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q16, q17, [x11, #-80]
	ldp	q19, q18, [x11, #-48]
	ldr	s20, [x9], #4
	fmla.4s	v6, v19, v20[0]
	fmla.4s	v5, v17, v20[0]
	fmla.4s	v4, v16, v20[0]
	fmla.4s	v7, v18, v20[0]
	dup.4s	v16, v20[0]
	ldur	q17, [x11, #-16]
	fmla.4s	v3, v17, v20[0]
	ldr	d17, [x11]
	fmla.2s	v2, v16, v17
	add	x11, x11, x12
	subs	x10, x10, #1
	b.ne	LBB0_69
; %bb.70:                               ; %L662
	fcmp	s1, #0.0
	b.eq	LBB0_152
LBB0_71:                                ; %L669
	ldp	q17, q16, [x8]
	ldp	q19, q18, [x8, #32]
	fmul.4s	v19, v19, v1[0]
	fmul.4s	v17, v17, v1[0]
	fmul.4s	v16, v16, v1[0]
	fmul.4s	v18, v18, v1[0]
	fmla.4s	v18, v7, v0[0]
	fmla.4s	v16, v5, v0[0]
	fmla.4s	v17, v4, v0[0]
	fmla.4s	v19, v6, v0[0]
	stp	q17, q16, [x8]
	stp	q19, q18, [x8, #32]
	ldr	q4, [x8, #64]
	fmul.4s	v4, v4, v1[0]
	b	LBB0_153
LBB0_72:                                ; %L1082
	movi.2d	v3, #0000000000000000
	cmp	x10, #1
	b.lt	LBB0_157
; %bb.73:                               ; %L1099.preheader
	add	x11, x11, #96
	lsl	x12, x12, #2
	movi	d2, #0000000000000000
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	bic	x10, x10, x10, asr #63
	movi.2d	v6, #0000000000000000
	movi.2d	v7, #0000000000000000
	movi.2d	v16, #0000000000000000
LBB0_74:                                ; %L1099
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q17, q18, [x11, #-96]
	ldp	q20, q19, [x11, #-64]
	ldr	s21, [x9], #4
	fmla.4s	v7, v20, v21[0]
	fmla.4s	v6, v18, v21[0]
	fmla.4s	v5, v17, v21[0]
	fmla.4s	v16, v19, v21[0]
	ldp	q17, q18, [x11, #-32]
	dup.4s	v19, v21[0]
	fmla.4s	v4, v18, v21[0]
	fmla.4s	v3, v17, v21[0]
	ldr	d17, [x11]
	fmla.2s	v2, v19, v17
	add	x11, x11, x12
	subs	x10, x10, #1
	b.ne	LBB0_74
; %bb.75:                               ; %L1146
	fcmp	s1, #0.0
	b.eq	LBB0_158
LBB0_76:                                ; %L1153
	ldp	q18, q17, [x8]
	ldp	q20, q19, [x8, #32]
	fmul.4s	v20, v20, v1[0]
	fmul.4s	v18, v18, v1[0]
	fmul.4s	v17, v17, v1[0]
	fmul.4s	v19, v19, v1[0]
	fmla.4s	v19, v16, v0[0]
	fmla.4s	v17, v6, v0[0]
	fmla.4s	v18, v5, v0[0]
	fmla.4s	v20, v7, v0[0]
	stp	q18, q17, [x8]
	stp	q20, q19, [x8, #32]
	ldp	q5, q6, [x8, #64]
	fmul.4s	v6, v6, v1[0]
	fmul.4s	v5, v5, v1[0]
	b	LBB0_159
LBB0_77:                                ; %L870
	cmp	x10, #1
	b.lt	LBB0_163
; %bb.78:                               ; %L886.preheader
	add	x11, x11, #64
	lsl	x12, x12, #2
	movi.2d	v2, #0000000000000000
	movi.2d	v3, #0000000000000000
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	bic	x10, x10, x10, asr #63
	movi.2d	v6, #0000000000000000
	movi.2d	v7, #0000000000000000
LBB0_79:                                ; %L886
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q17, q16, [x11, #-32]
	ldp	q18, q19, [x11, #-64]
	ld1r.4s	{ v20 }, [x9], #4
	fmla.4s	v5, v20, v19
	fmla.4s	v4, v20, v18
	fmla.4s	v6, v20, v17
	fmla.4s	v7, v20, v16
	ldp	q16, q17, [x11]
	fmla.4s	v3, v20, v17
	fmla.4s	v2, v20, v16
	add	x11, x11, x12
	subs	x10, x10, #1
	b.ne	LBB0_79
; %bb.80:                               ; %L922
	fcmp	s1, #0.0
	b.eq	LBB0_164
LBB0_81:                                ; %L928
	ldp	q17, q16, [x8]
	ldp	q19, q18, [x8, #32]
	fmul.4s	v19, v19, v1[0]
	fmul.4s	v17, v17, v1[0]
	fmul.4s	v16, v16, v1[0]
	fmul.4s	v18, v18, v1[0]
	fmla.4s	v18, v7, v0[0]
	fmla.4s	v16, v5, v0[0]
	fmla.4s	v17, v4, v0[0]
	fmla.4s	v19, v6, v0[0]
	stp	q17, q16, [x8]
	stp	q19, q18, [x8, #32]
	ldp	q5, q4, [x8, #64]
	fmul.4s	v4, v4, v1[0]
	fmul.4s	v1, v5, v1[0]
	b	LBB0_165
LBB0_82:
	movi	d2, #0000000000000000
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	movi.2d	v6, #0000000000000000
	movi.2d	v7, #0000000000000000
	movi.2d	v16, #0000000000000000
	movi.2d	v17, #0000000000000000
	fcmp	s1, #0.0
	b.ne	LBB0_11
LBB0_83:                                ; %L1733.critedge
	fmul.4s	v17, v17, v0[0]
	fmul.4s	v16, v16, v0[0]
	fmul.4s	v6, v6, v0[0]
	fmul.4s	v7, v7, v0[0]
	stp	q6, q7, [x8]
	stp	q16, q17, [x8, #32]
	movi.4s	v6, #128, lsl #24
	movi.4s	v7, #128, lsl #24
LBB0_84:                                ; %L1733
	fmla.4s	v6, v4, v0[0]
	fmla.4s	v7, v5, v0[0]
	stp	q6, q7, [x8, #64]
	fcmp	s1, #0.0
	b.eq	LBB0_86
; %bb.85:                               ; %L1744
	dup.4s	v4, v1[0]
	ldr	q5, [x8, #96]
	fmul.4s	v1, v5, v1[0]
	fmla.4s	v1, v3, v0[0]
	str	q1, [x8, #96]
	ldr	d1, [x8, #112]
	fmul.2s	v1, v4, v1
	b	LBB0_87
LBB0_86:                                ; %L1767.critedge
	fmul.4s	v1, v3, v0[0]
	str	q1, [x8, #96]
	movi.2s	v1, #128, lsl #24
LBB0_87:                                ; %L1767
	fmla.2s	v1, v2, v0[0]
	str	d1, [x8, #112]
	b	LBB0_166
LBB0_88:
	movi	d2, #0000000000000000
	movi	d3, #0000000000000000
	movi.2d	v5, #0000000000000000
	movi.2d	v6, #0000000000000000
	movi.2d	v7, #0000000000000000
	movi.2d	v16, #0000000000000000
	movi.2d	v17, #0000000000000000
	fcmp	s1, #0.0
	b.ne	LBB0_16
LBB0_89:                                ; %L1310.critedge
	fmul.4s	v17, v17, v0[0]
	fmul.4s	v16, v16, v0[0]
	fmul.4s	v6, v6, v0[0]
	fmul.4s	v7, v7, v0[0]
	stp	q6, q7, [x8]
	stp	q16, q17, [x8, #32]
	movi.4s	v6, #128, lsl #24
	movi.4s	v7, #128, lsl #24
LBB0_90:                                ; %L1310
	fmla.4s	v6, v4, v0[0]
	fmla.4s	v7, v5, v0[0]
	stp	q6, q7, [x8, #64]
	fcmp	s1, #0.0
	b.eq	LBB0_92
; %bb.91:                               ; %L1321
	ldr	d4, [x8, #96]
	fmul.2s	v4, v4, v1[0]
	fmla.2s	v4, v3, v0[0]
	str	d4, [x8, #96]
	ldr	s3, [x8, #104]
	fmul.2s	v1, v1, v3
	b	LBB0_93
LBB0_92:                                ; %L1344.critedge
	fmul.2s	v1, v3, v0[0]
	str	d1, [x8, #96]
	movi.2s	v1, #128, lsl #24
LBB0_93:                                ; %L1344
	fmla.2s	v1, v2, v0
	str	s1, [x8, #104]
	b	LBB0_166
LBB0_94:
	movi.2d	v2, #0000000000000000
	movi.2d	v3, #0000000000000000
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	movi.2d	v6, #0000000000000000
	fcmp	s1, #0.0
	b.ne	LBB0_21
LBB0_95:                                ; %L467.critedge
	fmul.4s	v1, v6, v0[0]
	fmul.4s	v5, v5, v0[0]
	fmul.4s	v3, v3, v0[0]
	fmul.4s	v4, v4, v0[0]
	stp	q3, q4, [x8]
	stp	q5, q1, [x8, #32]
	movi.4s	v1, #128, lsl #24
LBB0_96:                                ; %L467
	fmla.4s	v1, v2, v0[0]
	str	q1, [x8, #64]
	b	LBB0_166
LBB0_97:
	movi.2d	v3, #0000000000000000
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	movi.2d	v6, #0000000000000000
	movi.2d	v7, #0000000000000000
	movi.2d	v16, #0000000000000000
	fcmp	s1, #0.0
	b.ne	LBB0_26
LBB0_98:                                ; %L1448.critedge
	fmul.4s	v16, v16, v0[0]
	fmul.4s	v7, v7, v0[0]
	fmul.4s	v5, v5, v0[0]
	fmul.4s	v6, v6, v0[0]
	stp	q5, q6, [x8]
	stp	q7, q16, [x8, #32]
	movi.4s	v5, #128, lsl #24
	movi.4s	v6, #128, lsl #24
LBB0_99:                                ; %L1448
	fmla.4s	v5, v3, v0[0]
	fmla.4s	v6, v4, v0[0]
	stp	q5, q6, [x8, #64]
	fcmp	s1, #0.0
	b.eq	LBB0_101
; %bb.100:                              ; %L1459
	ldr	q3, [x8, #96]
	fmul.4s	v1, v3, v1[0]
	b	LBB0_102
LBB0_101:
	movi.4s	v1, #128, lsl #24
LBB0_102:                               ; %L1465
	fmla.4s	v1, v2, v0[0]
	str	q1, [x8, #96]
	b	LBB0_166
LBB0_103:
	movi	d2, #0000000000000000
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	movi.2d	v6, #0000000000000000
	movi.2d	v7, #0000000000000000
	movi.2d	v16, #0000000000000000
	fcmp	s1, #0.0
	b.ne	LBB0_31
LBB0_104:                               ; %L1055.critedge
	fmul.4s	v16, v16, v0[0]
	fmul.4s	v7, v7, v0[0]
	fmul.4s	v5, v5, v0[0]
	fmul.4s	v6, v6, v0[0]
	stp	q5, q6, [x8]
	stp	q7, q16, [x8, #32]
	movi.4s	v5, #128, lsl #24
	movi.4s	v6, #128, lsl #24
LBB0_105:                               ; %L1055
	fmla.4s	v5, v3, v0[0]
	fmla.4s	v6, v4, v0[0]
	stp	q5, q6, [x8, #64]
	fcmp	s1, #0.0
	b.eq	LBB0_107
; %bb.106:                              ; %L1066
	ldr	s3, [x8, #96]
	fmul.2s	v1, v1, v3
	b	LBB0_108
LBB0_107:
	movi.2s	v1, #128, lsl #24
LBB0_108:                               ; %L1072
	fmla.2s	v1, v2, v0
	str	s1, [x8, #96]
	b	LBB0_166
LBB0_109:
	movi.2d	v3, #0000000000000000
	movi	d2, #0000000000000000
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	movi.2d	v6, #0000000000000000
	fcmp	s1, #0.0
	b.ne	LBB0_36
LBB0_110:                               ; %L255.critedge
	fmul.4s	v1, v6, v0[0]
	fmul.4s	v5, v5, v0[0]
	fmul.4s	v3, v3, v0[0]
	fmul.4s	v4, v4, v0[0]
	stp	q3, q4, [x8]
	stp	q5, q1, [x8, #32]
	movi.2s	v1, #128, lsl #24
LBB0_111:                               ; %L255
	fmla.2s	v1, v2, v0[0]
	str	d1, [x8, #64]
	b	LBB0_166
LBB0_112:
	movi	d2, #0000000000000000
	movi	d4, #0000000000000000
	movi.2d	v5, #0000000000000000
	movi.2d	v6, #0000000000000000
	movi.2d	v7, #0000000000000000
	movi.2d	v16, #0000000000000000
	movi.2d	v17, #0000000000000000
	movi.2d	v18, #0000000000000000
	fcmp	s1, #0.0
	b.ne	LBB0_41
LBB0_113:                               ; %L1897.critedge
	fmul.4s	v18, v18, v0[0]
	fmul.4s	v17, v17, v0[0]
	fmul.4s	v7, v7, v0[0]
	fmul.4s	v16, v16, v0[0]
	stp	q7, q16, [x8]
	stp	q17, q18, [x8, #32]
	movi.4s	v7, #128, lsl #24
	movi.4s	v16, #128, lsl #24
LBB0_114:                               ; %L1897
	fmla.4s	v7, v5, v0[0]
	fmla.4s	v16, v6, v0[0]
	stp	q7, q16, [x8, #64]
	fcmp	s1, #0.0
	b.eq	LBB0_116
; %bb.115:                              ; %L1908
	dup.4s	v5, v1[0]
	ldr	q6, [x8, #96]
	fmul.4s	v6, v6, v1[0]
	fmla.4s	v6, v3, v0[0]
	str	q6, [x8, #96]
	ldr	d3, [x8, #112]
	fmul.2s	v3, v5, v3
	b	LBB0_117
LBB0_116:                               ; %L1931.critedge
	fmul.4s	v3, v3, v0[0]
	str	q3, [x8, #96]
	movi.2s	v3, #128, lsl #24
LBB0_117:                               ; %L1931
	fmla.2s	v3, v4, v0[0]
	str	d3, [x8, #112]
	fcmp	s1, #0.0
	b.eq	LBB0_119
; %bb.118:                              ; %L1942
	ldr	s3, [x8, #120]
	fmul.2s	v1, v1, v3
	b	LBB0_120
LBB0_119:
	movi.2s	v1, #128, lsl #24
LBB0_120:                               ; %L1948
	fmla.2s	v1, v2, v0
	str	s1, [x8, #120]
	b	LBB0_166
LBB0_121:
	movi.2d	v4, #0000000000000000
	movi	d2, #0000000000000000
	movi	d3, #0000000000000000
	movi.2d	v5, #0000000000000000
	movi.2d	v6, #0000000000000000
	movi.2d	v7, #0000000000000000
	fcmp	s1, #0.0
	b.ne	LBB0_46
LBB0_122:                               ; %L359.critedge
	fmul.4s	v7, v7, v0[0]
	fmul.4s	v6, v6, v0[0]
	fmul.4s	v4, v4, v0[0]
	fmul.4s	v5, v5, v0[0]
	stp	q4, q5, [x8]
	stp	q6, q7, [x8, #32]
	movi.2s	v4, #128, lsl #24
LBB0_123:                               ; %L359
	fmla.2s	v4, v3, v0[0]
	str	d4, [x8, #64]
	fcmp	s1, #0.0
	b.eq	LBB0_125
; %bb.124:                              ; %L370
	ldr	s3, [x8, #72]
	fmul.2s	v1, v1, v3
	b	LBB0_126
LBB0_125:
	movi.2s	v1, #128, lsl #24
LBB0_126:                               ; %L376
	fmla.2s	v1, v2, v0
	str	s1, [x8, #72]
	b	LBB0_166
LBB0_127:
	movi	d2, #0000000000000000
	movi	d4, #0000000000000000
	movi.2d	v5, #0000000000000000
	movi.2d	v6, #0000000000000000
	movi.2d	v7, #0000000000000000
	movi.2d	v16, #0000000000000000
	fcmp	s1, #0.0
	b.ne	LBB0_51
LBB0_128:                               ; %L826.critedge
	fmul.4s	v16, v16, v0[0]
	fmul.4s	v7, v7, v0[0]
	fmul.4s	v5, v5, v0[0]
	fmul.4s	v6, v6, v0[0]
	stp	q5, q6, [x8]
	stp	q7, q16, [x8, #32]
	movi.4s	v5, #128, lsl #24
LBB0_129:                               ; %L826
	fmla.4s	v5, v3, v0[0]
	str	q5, [x8, #64]
	fcmp	s1, #0.0
	b.eq	LBB0_131
; %bb.130:                              ; %L837
	ldr	d3, [x8, #80]
	fmul.2s	v3, v3, v1[0]
	fmla.2s	v3, v4, v0[0]
	str	d3, [x8, #80]
	ldr	s3, [x8, #88]
	fmul.2s	v1, v1, v3
	b	LBB0_132
LBB0_131:                               ; %L860.critedge
	fmul.2s	v1, v4, v0[0]
	str	d1, [x8, #80]
	movi.2s	v1, #128, lsl #24
LBB0_132:                               ; %L860
	fmla.2s	v1, v2, v0
	str	s1, [x8, #88]
	b	LBB0_166
LBB0_133:
	movi.2d	v2, #0000000000000000
	movi.2d	v4, #0000000000000000
	movi.2d	v3, #0000000000000000
	movi.2d	v5, #0000000000000000
	fcmp	s1, #0.0
	b.ne	LBB0_6
LBB0_134:
	movi.4s	v1, #128, lsl #24
	movi.4s	v16, #128, lsl #24
	movi.4s	v7, #128, lsl #24
	movi.4s	v6, #128, lsl #24
LBB0_135:                               ; %L73
	fmla.4s	v6, v5, v0[0]
	fmla.4s	v1, v2, v0[0]
	fmla.4s	v16, v4, v0[0]
	stp	q1, q16, [x8]
	fmla.4s	v7, v3, v0[0]
	stp	q7, q6, [x8, #32]
	b	LBB0_166
LBB0_136:
	movi.2d	v3, #0000000000000000
	movi	d2, #0000000000000000
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	movi.2d	v6, #0000000000000000
	fcmp	s1, #0.0
	b.ne	LBB0_56
LBB0_137:                               ; %L164.critedge
	fmul.4s	v1, v6, v0[0]
	fmul.4s	v5, v5, v0[0]
	fmul.4s	v3, v3, v0[0]
	fmul.4s	v4, v4, v0[0]
	stp	q3, q4, [x8]
	stp	q5, q1, [x8, #32]
	movi.2s	v1, #128, lsl #24
LBB0_138:                               ; %L164
	fmla.2s	v1, v2, v0
	str	s1, [x8, #64]
	b	LBB0_166
LBB0_139:
	movi.2d	v3, #0000000000000000
	movi	d2, #0000000000000000
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	movi.2d	v6, #0000000000000000
	movi.2d	v7, #0000000000000000
	fcmp	s1, #0.0
	b.ne	LBB0_61
LBB0_140:                               ; %L571.critedge
	fmul.4s	v7, v7, v0[0]
	fmul.4s	v6, v6, v0[0]
	fmul.4s	v4, v4, v0[0]
	fmul.4s	v5, v5, v0[0]
	stp	q4, q5, [x8]
	stp	q6, q7, [x8, #32]
	movi.4s	v4, #128, lsl #24
LBB0_141:                               ; %L571
	fmla.4s	v4, v3, v0[0]
	str	q4, [x8, #64]
	fcmp	s1, #0.0
	b.eq	LBB0_143
; %bb.142:                              ; %L582
	ldr	s3, [x8, #80]
	fmul.2s	v1, v1, v3
	b	LBB0_144
LBB0_143:
	movi.2s	v1, #128, lsl #24
LBB0_144:                               ; %L588
	fmla.2s	v1, v2, v0
	str	s1, [x8, #80]
	b	LBB0_166
LBB0_145:
	movi	d2, #0000000000000000
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	movi.2d	v6, #0000000000000000
	movi.2d	v7, #0000000000000000
	movi.2d	v16, #0000000000000000
	movi.2d	v17, #0000000000000000
	fcmp	s1, #0.0
	b.ne	LBB0_66
LBB0_146:                               ; %L1582.critedge
	fmul.4s	v17, v17, v0[0]
	fmul.4s	v16, v16, v0[0]
	fmul.4s	v6, v6, v0[0]
	fmul.4s	v7, v7, v0[0]
	stp	q6, q7, [x8]
	stp	q16, q17, [x8, #32]
	movi.4s	v6, #128, lsl #24
	movi.4s	v7, #128, lsl #24
LBB0_147:                               ; %L1582
	fmla.4s	v6, v4, v0[0]
	fmla.4s	v7, v5, v0[0]
	stp	q6, q7, [x8, #64]
	fcmp	s1, #0.0
	b.eq	LBB0_149
; %bb.148:                              ; %L1593
	ldr	q4, [x8, #96]
	fmul.4s	v4, v4, v1[0]
	fmla.4s	v4, v3, v0[0]
	str	q4, [x8, #96]
	ldr	s3, [x8, #112]
	fmul.2s	v1, v1, v3
	b	LBB0_150
LBB0_149:                               ; %L1616.critedge
	fmul.4s	v1, v3, v0[0]
	str	q1, [x8, #96]
	movi.2s	v1, #128, lsl #24
LBB0_150:                               ; %L1616
	fmla.2s	v1, v2, v0
	str	s1, [x8, #112]
	b	LBB0_166
LBB0_151:
	movi.2d	v3, #0000000000000000
	movi	d2, #0000000000000000
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	movi.2d	v6, #0000000000000000
	movi.2d	v7, #0000000000000000
	fcmp	s1, #0.0
	b.ne	LBB0_71
LBB0_152:                               ; %L692.critedge
	fmul.4s	v7, v7, v0[0]
	fmul.4s	v6, v6, v0[0]
	fmul.4s	v4, v4, v0[0]
	fmul.4s	v5, v5, v0[0]
	stp	q4, q5, [x8]
	stp	q6, q7, [x8, #32]
	movi.4s	v4, #128, lsl #24
LBB0_153:                               ; %L692
	fmla.4s	v4, v3, v0[0]
	str	q4, [x8, #64]
	fcmp	s1, #0.0
	b.eq	LBB0_155
; %bb.154:                              ; %L703
	ldr	d3, [x8, #80]
	fmul.2s	v1, v3, v1[0]
	b	LBB0_156
LBB0_155:
	movi.2s	v1, #128, lsl #24
LBB0_156:                               ; %L709
	fmla.2s	v1, v2, v0[0]
	str	d1, [x8, #80]
	b	LBB0_166
LBB0_157:
	movi	d2, #0000000000000000
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	movi.2d	v6, #0000000000000000
	movi.2d	v7, #0000000000000000
	movi.2d	v16, #0000000000000000
	fcmp	s1, #0.0
	b.ne	LBB0_76
LBB0_158:                               ; %L1176.critedge
	fmul.4s	v16, v16, v0[0]
	fmul.4s	v7, v7, v0[0]
	fmul.4s	v5, v5, v0[0]
	fmul.4s	v6, v6, v0[0]
	stp	q5, q6, [x8]
	stp	q7, q16, [x8, #32]
	movi.4s	v5, #128, lsl #24
	movi.4s	v6, #128, lsl #24
LBB0_159:                               ; %L1176
	fmla.4s	v5, v3, v0[0]
	fmla.4s	v6, v4, v0[0]
	stp	q5, q6, [x8, #64]
	fcmp	s1, #0.0
	b.eq	LBB0_161
; %bb.160:                              ; %L1187
	ldr	d3, [x8, #96]
	fmul.2s	v1, v3, v1[0]
	b	LBB0_162
LBB0_161:
	movi.2s	v1, #128, lsl #24
LBB0_162:                               ; %L1193
	fmla.2s	v1, v2, v0[0]
	str	d1, [x8, #96]
	b	LBB0_166
LBB0_163:
	movi.2d	v2, #0000000000000000
	movi.2d	v3, #0000000000000000
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	movi.2d	v6, #0000000000000000
	movi.2d	v7, #0000000000000000
	fcmp	s1, #0.0
	b.ne	LBB0_81
LBB0_164:                               ; %L951.critedge
	fmul.4s	v1, v7, v0[0]
	fmul.4s	v6, v6, v0[0]
	fmul.4s	v4, v4, v0[0]
	fmul.4s	v5, v5, v0[0]
	stp	q4, q5, [x8]
	stp	q6, q1, [x8, #32]
	movi.4s	v1, #128, lsl #24
	movi.4s	v4, #128, lsl #24
LBB0_165:                               ; %L951
	fmla.4s	v1, v2, v0[0]
	fmla.4s	v4, v3, v0[0]
	stp	q1, q4, [x8, #64]
LBB0_166:                               ; %L1958
	mov	x0, x2
	ldp	x29, x30, [sp], #16             ; 16-byte Folded Reload
	ret
LBB0_167:                               ; %L1956
Lloh2:
	adrp	x0, "l_jl_global#10501.jit"@PAGE
Lloh3:
	add	x0, x0, "l_jl_global#10501.jit"@PAGEOFF
	bl	_j_error_10500
	.loh AdrpAdd	Lloh0, Lloh1
	.loh AdrpAdd	Lloh2, Lloh3
	.section	__TEXT,__const
	.p2align	1, 0x0
LJTI0_0:
	.short	(LBB0_2-LBB0_2)>>2
	.short	(LBB0_52-LBB0_2)>>2
	.short	(LBB0_32-LBB0_2)>>2
	.short	(LBB0_42-LBB0_2)>>2
	.short	(LBB0_17-LBB0_2)>>2
	.short	(LBB0_57-LBB0_2)>>2
	.short	(LBB0_67-LBB0_2)>>2
	.short	(LBB0_47-LBB0_2)>>2
	.short	(LBB0_77-LBB0_2)>>2
	.short	(LBB0_27-LBB0_2)>>2
	.short	(LBB0_72-LBB0_2)>>2
	.short	(LBB0_12-LBB0_2)>>2
	.short	(LBB0_22-LBB0_2)>>2
	.short	(LBB0_62-LBB0_2)>>2
	.short	(LBB0_7-LBB0_2)>>2
	.short	(LBB0_37-LBB0_2)>>2
                                        ; -- End function
.set "l_jl_global#10501.jit", 4579727312
.subsections_via_symbols
