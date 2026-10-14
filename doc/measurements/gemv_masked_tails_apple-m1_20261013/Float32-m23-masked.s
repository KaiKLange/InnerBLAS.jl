	.build_version macos, 14, 0
	.section	__TEXT,__literal16,16byte_literals
	.p2align	4, 0x0                          ; -- Begin function julia_rest!_10038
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
	.quad	8                               ; 0x8
	.quad	9                               ; 0x9
lCPI0_5:
	.quad	10                              ; 0xa
	.quad	11                              ; 0xb
lCPI0_6:
	.quad	12                              ; 0xc
	.quad	13                              ; 0xd
lCPI0_7:
	.quad	14                              ; 0xe
	.quad	15                              ; 0xf
lCPI0_8:
	.byte	1                               ; 0x1
	.byte	2                               ; 0x2
	.byte	4                               ; 0x4
	.byte	8                               ; 0x8
	.byte	16                              ; 0x10
	.byte	32                              ; 0x20
	.byte	64                              ; 0x40
	.byte	128                             ; 0x80
	.byte	1                               ; 0x1
	.byte	2                               ; 0x2
	.byte	4                               ; 0x4
	.byte	8                               ; 0x8
	.byte	16                              ; 0x10
	.byte	32                              ; 0x20
	.byte	64                              ; 0x40
	.byte	128                             ; 0x80
	.section	__TEXT,__text,regular,pure_instructions
	.globl	"_julia_rest!_10038"
	.p2align	2
"_julia_rest!_10038":                   ; @"julia_rest!_10038"
; Function Signature: rest!(Base.Val{:masked}, Base.Val{16}, Base.Val{1}, Float32, Array{Float32, 2}, Array{Float32, 1}, Float32, Array{Float32, 1}, Int64)
; %bb.0:                                ; %top
	;DEBUG_VALUE: rest!:alpha <- $s0
	;DEBUG_VALUE: rest!:A <- [$x0+0]
	;DEBUG_VALUE: rest!:x <- [$x1+0]
	;DEBUG_VALUE: rest!:beta <- $s1
	;DEBUG_VALUE: rest!:y <- [$x2+0]
	;DEBUG_VALUE: rest!:y <- [$x2+0]
	;DEBUG_VALUE: rest!:tail <- $x3
	;DEBUG_VALUE: rest!:tail <- $x3
	sub	sp, sp, #48
	stp	x20, x19, [sp, #16]             ; 16-byte Folded Spill
	stp	x29, x30, [sp, #32]             ; 16-byte Folded Spill
	add	x29, sp, #32
                                        ; kill: def $s1 killed $s1 def $q1
	;DEBUG_VALUE: rest!:A <- [$x0+0]
	;DEBUG_VALUE: rest!:x <- [$x1+0]
	;DEBUG_VALUE: rest!:beta <- $s1
                                        ; kill: def $s0 killed $s0 def $q0
	;DEBUG_VALUE: rest!:alpha <- $s0
	ldr	x8, [x2]
	ldr	x4, [x0, #24]
	adrp	x17, lCPI0_0@PAGE
	adrp	x16, lCPI0_1@PAGE
	dup.2d	v4, x3
	adrp	x15, lCPI0_2@PAGE
	adrp	x14, lCPI0_3@PAGE
	adrp	x13, lCPI0_4@PAGE
	adrp	x12, lCPI0_5@PAGE
	adrp	x11, lCPI0_6@PAGE
	adrp	x10, lCPI0_7@PAGE
	adrp	x9, lCPI0_8@PAGE
	cmp	x4, #1
	b.lt	LBB0_35
; %bb.1:                                ; %L36.preheader
	ldr	x5, [x0]
	ldr	x6, [x0, #16]
	ldr	x0, [x1]
	bic	x1, x4, x4, asr #63
	add	x4, x5, #64
	lsl	x5, x6, #2
	movi.2d	v5, #0000000000000000
	ldr	q2, [x17, lCPI0_0@PAGEOFF]
	cmgt.2d	v2, v4, v2
	ldr	q3, [x16, lCPI0_1@PAGEOFF]
	cmgt.2d	v3, v4, v3
	uzp1.4s	v2, v3, v2
	ldr	q3, [x15, lCPI0_2@PAGEOFF]
	cmgt.2d	v3, v4, v3
	ldr	q6, [x14, lCPI0_3@PAGEOFF]
	cmgt.2d	v6, v4, v6
	uzp1.4s	v3, v3, v6
	uzp1.8h	v2, v2, v3
	ldr	q3, [x13, lCPI0_4@PAGEOFF]
	cmgt.2d	v3, v4, v3
	ldr	q6, [x12, lCPI0_5@PAGEOFF]
	cmgt.2d	v6, v4, v6
	uzp1.4s	v3, v3, v6
	ldr	q6, [x11, lCPI0_6@PAGEOFF]
	cmgt.2d	v6, v4, v6
	ldr	q7, [x10, lCPI0_7@PAGEOFF]
	cmgt.2d	v7, v4, v7
	uzp1.4s	v6, v6, v7
	uzp1.8h	v3, v3, v6
	uzp1.16b	v2, v2, v3
	shl.16b	v2, v2, #7
	cmlt.16b	v2, v2, #0
	ldr	q3, [x9, lCPI0_8@PAGEOFF]
	and.16b	v2, v2, v3
	ext.16b	v3, v2, v2, #8
	zip1.16b	v2, v2, v3
	addv.8h	h2, v2
	fmov	w6, s2
	fmov	w7, s2
	movi.2d	v6, #0000000000000000
	movi.2d	v3, #0000000000000000
	movi.2d	v2, #0000000000000000
	movi.2d	v7, #0000000000000000
	movi.2d	v16, #0000000000000000
	movi.2d	v17, #0000000000000000
	movi.2d	v18, #0000000000000000
	b	LBB0_3
LBB0_2:                                 ; %else48
                                        ;   in Loop: Header=BB0_3 Depth=1
	fmla.4s	v17, v27, v23[0]
	fmla.4s	v16, v26, v23[0]
	fmla.4s	v7, v25, v23[0]
	fmla.4s	v18, v24, v23[0]
	fmla.4s	v5, v21, v23[0]
	fmla.4s	v6, v22, v23[0]
	add	x4, x4, x5
	fmla.4s	v3, v20, v23[0]
	add	x0, x0, #4
	fmla.4s	v2, v19, v23[0]
	subs	x1, x1, #1
	b.eq	LBB0_36
LBB0_3:                                 ; %L36
                                        ; =>This Inner Loop Header: Depth=1
	tbz	w6, #0, LBB0_21
; %bb.4:                                ; %cond.load
                                        ;   in Loop: Header=BB0_3 Depth=1
	ldr	s21, [x4]
	movi.2d	v22, #0000000000000000
	movi.2d	v20, #0000000000000000
	movi.2d	v19, #0000000000000000
	tbz	w7, #1, LBB0_6
LBB0_5:                                 ; %cond.load5
                                        ;   in Loop: Header=BB0_3 Depth=1
	add	x19, x4, #4
	ld1.s	{ v21 }[1], [x19]
LBB0_6:                                 ; %else6
                                        ;   in Loop: Header=BB0_3 Depth=1
	tbnz	w7, #2, LBB0_22
; %bb.7:                                ; %else9
                                        ;   in Loop: Header=BB0_3 Depth=1
	tbnz	w7, #3, LBB0_23
LBB0_8:                                 ; %else12
                                        ;   in Loop: Header=BB0_3 Depth=1
	tbnz	w7, #4, LBB0_24
LBB0_9:                                 ; %else15
                                        ;   in Loop: Header=BB0_3 Depth=1
	tbnz	w7, #5, LBB0_25
LBB0_10:                                ; %else18
                                        ;   in Loop: Header=BB0_3 Depth=1
	tbnz	w7, #6, LBB0_26
LBB0_11:                                ; %else21
                                        ;   in Loop: Header=BB0_3 Depth=1
	tbnz	w7, #7, LBB0_27
LBB0_12:                                ; %else24
                                        ;   in Loop: Header=BB0_3 Depth=1
	tbnz	w7, #8, LBB0_28
LBB0_13:                                ; %else27
                                        ;   in Loop: Header=BB0_3 Depth=1
	tbz	w7, #9, LBB0_15
LBB0_14:                                ; %cond.load29
                                        ;   in Loop: Header=BB0_3 Depth=1
	add	x19, x4, #36
	ld1.s	{ v20 }[1], [x19]
LBB0_15:                                ; %else30
                                        ;   in Loop: Header=BB0_3 Depth=1
	ldr	s23, [x0]
	ldp	q25, q26, [x4, #-64]
	ldp	q27, q24, [x4, #-32]
	tbnz	w7, #10, LBB0_29
; %bb.16:                               ; %else33
                                        ;   in Loop: Header=BB0_3 Depth=1
	tbnz	w7, #11, LBB0_30
LBB0_17:                                ; %else36
                                        ;   in Loop: Header=BB0_3 Depth=1
	tbnz	w7, #12, LBB0_31
LBB0_18:                                ; %else39
                                        ;   in Loop: Header=BB0_3 Depth=1
	tbnz	w7, #13, LBB0_32
LBB0_19:                                ; %else42
                                        ;   in Loop: Header=BB0_3 Depth=1
	tbnz	w7, #14, LBB0_33
LBB0_20:                                ; %else45
                                        ;   in Loop: Header=BB0_3 Depth=1
	tbz	w7, #15, LBB0_2
	b	LBB0_34
LBB0_21:                                ;   in Loop: Header=BB0_3 Depth=1
	movi.2d	v21, #0000000000000000
	movi.2d	v22, #0000000000000000
	movi.2d	v20, #0000000000000000
	movi.2d	v19, #0000000000000000
	tbz	w7, #1, LBB0_6
	b	LBB0_5
LBB0_22:                                ; %cond.load8
                                        ;   in Loop: Header=BB0_3 Depth=1
	add	x19, x4, #8
	ld1.s	{ v21 }[2], [x19]
	tbz	w7, #3, LBB0_8
LBB0_23:                                ; %cond.load11
                                        ;   in Loop: Header=BB0_3 Depth=1
	add	x19, x4, #12
	ld1.s	{ v21 }[3], [x19]
	tbz	w7, #4, LBB0_9
LBB0_24:                                ; %cond.load14
                                        ;   in Loop: Header=BB0_3 Depth=1
	add	x19, x4, #16
	ld1.s	{ v22 }[0], [x19]
	tbz	w7, #5, LBB0_10
LBB0_25:                                ; %cond.load17
                                        ;   in Loop: Header=BB0_3 Depth=1
	add	x19, x4, #20
	ld1.s	{ v22 }[1], [x19]
	tbz	w7, #6, LBB0_11
LBB0_26:                                ; %cond.load20
                                        ;   in Loop: Header=BB0_3 Depth=1
	add	x19, x4, #24
	ld1.s	{ v22 }[2], [x19]
	tbz	w7, #7, LBB0_12
LBB0_27:                                ; %cond.load23
                                        ;   in Loop: Header=BB0_3 Depth=1
	add	x19, x4, #28
	ld1.s	{ v22 }[3], [x19]
	tbz	w7, #8, LBB0_13
LBB0_28:                                ; %cond.load26
                                        ;   in Loop: Header=BB0_3 Depth=1
	add	x19, x4, #32
	ld1.s	{ v20 }[0], [x19]
	tbz	w7, #9, LBB0_15
	b	LBB0_14
LBB0_29:                                ; %cond.load32
                                        ;   in Loop: Header=BB0_3 Depth=1
	add	x19, x4, #40
	ld1.s	{ v20 }[2], [x19]
	tbz	w7, #11, LBB0_17
LBB0_30:                                ; %cond.load35
                                        ;   in Loop: Header=BB0_3 Depth=1
	add	x19, x4, #44
	ld1.s	{ v20 }[3], [x19]
	tbz	w7, #12, LBB0_18
LBB0_31:                                ; %cond.load38
                                        ;   in Loop: Header=BB0_3 Depth=1
	add	x19, x4, #48
	ld1.s	{ v19 }[0], [x19]
	tbz	w7, #13, LBB0_19
LBB0_32:                                ; %cond.load41
                                        ;   in Loop: Header=BB0_3 Depth=1
	add	x19, x4, #52
	ld1.s	{ v19 }[1], [x19]
	tbz	w7, #14, LBB0_20
LBB0_33:                                ; %cond.load44
                                        ;   in Loop: Header=BB0_3 Depth=1
	add	x19, x4, #56
	ld1.s	{ v19 }[2], [x19]
	tbz	w7, #15, LBB0_2
LBB0_34:                                ; %cond.load47
                                        ;   in Loop: Header=BB0_3 Depth=1
	add	x19, x4, #60
	ld1.s	{ v19 }[3], [x19]
	b	LBB0_2
LBB0_35:
	movi.2d	v5, #0000000000000000
	movi.2d	v6, #0000000000000000
	movi.2d	v3, #0000000000000000
	movi.2d	v2, #0000000000000000
	movi.2d	v7, #0000000000000000
	movi.2d	v16, #0000000000000000
	movi.2d	v17, #0000000000000000
	movi.2d	v18, #0000000000000000
LBB0_36:                                ; %L73
	fcmp	s1, #0.0
	b.eq	LBB0_38
; %bb.37:                               ; %L79
	ldp	q19, q22, [x8]
	ldp	q21, q20, [x8, #32]
	fmul.4s	v20, v20, v1[0]
	fmul.4s	v21, v21, v1[0]
	fmul.4s	v22, v22, v1[0]
	fmul.4s	v19, v19, v1[0]
	b	LBB0_39
LBB0_38:
	movi.4s	v19, #128, lsl #24
	movi.4s	v22, #128, lsl #24
	movi.4s	v21, #128, lsl #24
	movi.4s	v20, #128, lsl #24
LBB0_39:                                ; %L85
	fmla.4s	v20, v18, v0[0]
	fmla.4s	v21, v17, v0[0]
	fmla.4s	v19, v7, v0[0]
	fmla.4s	v22, v16, v0[0]
	stp	q19, q22, [x8]
	stp	q21, q20, [x8, #32]
	fcmp	s1, #0.0
	b.eq	LBB0_42
; %bb.40:                               ; %L96
	dup.2d	v4, x3
	ldr	q7, [x10, lCPI0_7@PAGEOFF]
	cmgt.2d	v7, v4, v7
	ldr	q16, [x11, lCPI0_6@PAGEOFF]
	cmgt.2d	v16, v4, v16
	uzp1.4s	v7, v16, v7
	ldr	q16, [x12, lCPI0_5@PAGEOFF]
	cmgt.2d	v16, v4, v16
	ldr	q17, [x13, lCPI0_4@PAGEOFF]
	cmgt.2d	v17, v4, v17
	uzp1.4s	v16, v17, v16
	uzp1.8h	v7, v16, v7
	ldr	q16, [x14, lCPI0_3@PAGEOFF]
	cmgt.2d	v16, v4, v16
	ldr	q17, [x15, lCPI0_2@PAGEOFF]
	cmgt.2d	v17, v4, v17
	uzp1.4s	v16, v17, v16
	ldr	q17, [x17, lCPI0_0@PAGEOFF]
	cmgt.2d	v17, v4, v17
	ldr	q18, [x16, lCPI0_1@PAGEOFF]
	cmgt.2d	v18, v4, v18
	uzp1.4s	v17, v18, v17
	uzp1.8h	v16, v17, v16
	uzp1.16b	v7, v16, v7
	shl.16b	v7, v7, #7
	cmlt.16b	v7, v7, #0
	ldr	q16, [x9, lCPI0_8@PAGEOFF]
	and.16b	v7, v7, v16
	ext.16b	v16, v7, v7, #8
	zip1.16b	v7, v7, v16
	addv.8h	h7, v7
	fmov	w3, s7
	fmov	w1, s7
	add	x0, x8, #64
	tbz	w3, #0, LBB0_43
; %bb.41:                               ; %cond.load51
	ldr	s7, [x0]
	movi.2d	v16, #0000000000000000
	movi.2d	v17, #0000000000000000
	movi.2d	v18, #0000000000000000
	tbz	w1, #1, LBB0_45
	b	LBB0_44
LBB0_42:                                ; %L85.L107_crit_edge
	movi.4s	v19, #128, lsl #24
	movi.4s	v16, #128, lsl #24
	movi.4s	v7, #128, lsl #24
	movi.4s	v1, #128, lsl #24
	b	LBB0_61
LBB0_43:
	movi.2d	v7, #0000000000000000
	movi.2d	v16, #0000000000000000
	movi.2d	v17, #0000000000000000
	movi.2d	v18, #0000000000000000
	tbz	w1, #1, LBB0_45
LBB0_44:                                ; %cond.load54
	add	x3, x0, #4
	ld1.s	{ v7 }[1], [x3]
LBB0_45:                                ; %else55
	tbnz	w1, #2, LBB0_94
; %bb.46:                               ; %else58
	tbnz	w1, #3, LBB0_95
LBB0_47:                                ; %else61
	tbnz	w1, #4, LBB0_96
LBB0_48:                                ; %else64
	tbnz	w1, #5, LBB0_97
LBB0_49:                                ; %else67
	tbnz	w1, #6, LBB0_98
LBB0_50:                                ; %else70
	tbnz	w1, #7, LBB0_99
LBB0_51:                                ; %else73
	tbnz	w1, #8, LBB0_100
LBB0_52:                                ; %else76
	tbnz	w1, #9, LBB0_101
LBB0_53:                                ; %else79
	tbnz	w1, #10, LBB0_102
LBB0_54:                                ; %else82
	tbnz	w1, #11, LBB0_103
LBB0_55:                                ; %else85
	tbnz	w1, #12, LBB0_104
LBB0_56:                                ; %else88
	tbnz	w1, #13, LBB0_105
LBB0_57:                                ; %else91
	tbnz	w1, #14, LBB0_106
LBB0_58:                                ; %else94
	tbz	w1, #15, LBB0_60
LBB0_59:                                ; %cond.load96
	add	x0, x0, #60
	ld1.s	{ v18 }[3], [x0]
LBB0_60:                                ; %else97
	fmul.4s	v19, v7, v1[0]
	fmul.4s	v16, v16, v1[0]
	fmul.4s	v7, v17, v1[0]
	fmul.4s	v1, v18, v1[0]
LBB0_61:                                ; %L107
	ldr	q17, [x17, lCPI0_0@PAGEOFF]
	cmgt.2d	v17, v4, v17
	ldr	q18, [x16, lCPI0_1@PAGEOFF]
	cmgt.2d	v18, v4, v18
	uzp1.4s	v17, v18, v17
	ldr	q18, [x15, lCPI0_2@PAGEOFF]
	cmgt.2d	v18, v4, v18
	ldr	q20, [x14, lCPI0_3@PAGEOFF]
	cmgt.2d	v20, v4, v20
	uzp1.4s	v18, v18, v20
	uzp1.8h	v17, v17, v18
	ldr	q18, [x13, lCPI0_4@PAGEOFF]
	cmgt.2d	v18, v4, v18
	ldr	q20, [x12, lCPI0_5@PAGEOFF]
	cmgt.2d	v20, v4, v20
	uzp1.4s	v18, v18, v20
	ldr	q20, [x11, lCPI0_6@PAGEOFF]
	cmgt.2d	v20, v4, v20
	ldr	q21, [x10, lCPI0_7@PAGEOFF]
	cmgt.2d	v4, v4, v21
	uzp1.4s	v4, v20, v4
	uzp1.8h	v4, v18, v4
	uzp1.16b	v4, v17, v4
	shl.16b	v4, v4, #7
	cmlt.16b	v4, v4, #0
	ldr	q17, [x9, lCPI0_8@PAGEOFF]
	and.16b	v4, v4, v17
	ext.16b	v17, v4, v4, #8
	zip1.16b	v4, v4, v17
	addv.8h	h4, v4
	fmov	w10, s4
	fmov	w9, s4
	fmla.4s	v19, v5, v0[0]
	add	x8, x8, #64
	tbnz	w10, #0, LBB0_79
; %bb.62:                               ; %else100
	tbnz	w9, #1, LBB0_80
LBB0_63:                                ; %else102
	tbnz	w9, #2, LBB0_81
LBB0_64:                                ; %else104
	tbnz	w9, #3, LBB0_82
LBB0_65:                                ; %else106
	fmla.4s	v16, v6, v0[0]
	tbnz	w9, #4, LBB0_83
LBB0_66:                                ; %else108
	tbnz	w9, #5, LBB0_84
LBB0_67:                                ; %else110
	tbnz	w9, #6, LBB0_85
LBB0_68:                                ; %else112
	tbnz	w9, #7, LBB0_86
LBB0_69:                                ; %else114
	fmla.4s	v7, v3, v0[0]
	tbnz	w9, #8, LBB0_87
LBB0_70:                                ; %else116
	tbnz	w9, #9, LBB0_88
LBB0_71:                                ; %else118
	tbnz	w9, #10, LBB0_89
LBB0_72:                                ; %else120
	tbnz	w9, #11, LBB0_90
LBB0_73:                                ; %else122
	fmla.4s	v1, v2, v0[0]
	tbnz	w9, #12, LBB0_91
LBB0_74:                                ; %else124
	tbnz	w9, #13, LBB0_92
LBB0_75:                                ; %else126
	tbnz	w9, #14, LBB0_93
LBB0_76:                                ; %else128
	tbz	w9, #15, LBB0_78
LBB0_77:                                ; %cond.store129
	add	x8, x8, #60
	st1.s	{ v1 }[3], [x8]
LBB0_78:                                ; %else130
	mov	x0, x2
	ldp	x29, x30, [sp, #32]             ; 16-byte Folded Reload
	ldp	x20, x19, [sp, #16]             ; 16-byte Folded Reload
	add	sp, sp, #48
	ret
LBB0_79:                                ; %cond.store
	str	s19, [x8]
	tbz	w9, #1, LBB0_63
LBB0_80:                                ; %cond.store101
	add	x10, x8, #4
	st1.s	{ v19 }[1], [x10]
	tbz	w9, #2, LBB0_64
LBB0_81:                                ; %cond.store103
	add	x10, x8, #8
	st1.s	{ v19 }[2], [x10]
	tbz	w9, #3, LBB0_65
LBB0_82:                                ; %cond.store105
	add	x10, x8, #12
	st1.s	{ v19 }[3], [x10]
	fmla.4s	v16, v6, v0[0]
	tbz	w9, #4, LBB0_66
LBB0_83:                                ; %cond.store107
	str	s16, [x8, #16]
	tbz	w9, #5, LBB0_67
LBB0_84:                                ; %cond.store109
	add	x10, x8, #20
	st1.s	{ v16 }[1], [x10]
	tbz	w9, #6, LBB0_68
LBB0_85:                                ; %cond.store111
	add	x10, x8, #24
	st1.s	{ v16 }[2], [x10]
	tbz	w9, #7, LBB0_69
LBB0_86:                                ; %cond.store113
	add	x10, x8, #28
	st1.s	{ v16 }[3], [x10]
	fmla.4s	v7, v3, v0[0]
	tbz	w9, #8, LBB0_70
LBB0_87:                                ; %cond.store115
	str	s7, [x8, #32]
	tbz	w9, #9, LBB0_71
LBB0_88:                                ; %cond.store117
	add	x10, x8, #36
	st1.s	{ v7 }[1], [x10]
	tbz	w9, #10, LBB0_72
LBB0_89:                                ; %cond.store119
	add	x10, x8, #40
	st1.s	{ v7 }[2], [x10]
	tbz	w9, #11, LBB0_73
LBB0_90:                                ; %cond.store121
	add	x10, x8, #44
	st1.s	{ v7 }[3], [x10]
	fmla.4s	v1, v2, v0[0]
	tbz	w9, #12, LBB0_74
LBB0_91:                                ; %cond.store123
	str	s1, [x8, #48]
	tbz	w9, #13, LBB0_75
LBB0_92:                                ; %cond.store125
	add	x10, x8, #52
	st1.s	{ v1 }[1], [x10]
	tbz	w9, #14, LBB0_76
LBB0_93:                                ; %cond.store127
	add	x10, x8, #56
	st1.s	{ v1 }[2], [x10]
	tbz	w9, #15, LBB0_78
	b	LBB0_77
LBB0_94:                                ; %cond.load57
	add	x3, x0, #8
	ld1.s	{ v7 }[2], [x3]
	tbz	w1, #3, LBB0_47
LBB0_95:                                ; %cond.load60
	add	x3, x0, #12
	ld1.s	{ v7 }[3], [x3]
	tbz	w1, #4, LBB0_48
LBB0_96:                                ; %cond.load63
	add	x3, x0, #16
	ld1.s	{ v16 }[0], [x3]
	tbz	w1, #5, LBB0_49
LBB0_97:                                ; %cond.load66
	add	x3, x0, #20
	ld1.s	{ v16 }[1], [x3]
	tbz	w1, #6, LBB0_50
LBB0_98:                                ; %cond.load69
	add	x3, x0, #24
	ld1.s	{ v16 }[2], [x3]
	tbz	w1, #7, LBB0_51
LBB0_99:                                ; %cond.load72
	add	x3, x0, #28
	ld1.s	{ v16 }[3], [x3]
	tbz	w1, #8, LBB0_52
LBB0_100:                               ; %cond.load75
	add	x3, x0, #32
	ld1.s	{ v17 }[0], [x3]
	tbz	w1, #9, LBB0_53
LBB0_101:                               ; %cond.load78
	add	x3, x0, #36
	ld1.s	{ v17 }[1], [x3]
	tbz	w1, #10, LBB0_54
LBB0_102:                               ; %cond.load81
	add	x3, x0, #40
	ld1.s	{ v17 }[2], [x3]
	tbz	w1, #11, LBB0_55
LBB0_103:                               ; %cond.load84
	add	x3, x0, #44
	ld1.s	{ v17 }[3], [x3]
	tbz	w1, #12, LBB0_56
LBB0_104:                               ; %cond.load87
	add	x3, x0, #48
	ld1.s	{ v18 }[0], [x3]
	tbz	w1, #13, LBB0_57
LBB0_105:                               ; %cond.load90
	add	x3, x0, #52
	ld1.s	{ v18 }[1], [x3]
	tbz	w1, #14, LBB0_58
LBB0_106:                               ; %cond.load93
	add	x3, x0, #56
	ld1.s	{ v18 }[2], [x3]
	tbz	w1, #15, LBB0_60
	b	LBB0_59
                                        ; -- End function
.subsections_via_symbols
