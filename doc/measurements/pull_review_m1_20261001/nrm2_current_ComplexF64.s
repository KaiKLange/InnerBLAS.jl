	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.section	__TEXT,__literal16,16byte_literals
	.p2align	4, 0x0                          ; -- Begin function julia_vnrm2_5397
lCPI0_0:
	.quad	0                               ; 0x0
	.quad	1                               ; 0x1
lCPI0_1:
	.quad	1                               ; 0x1
	.quad	2                               ; 0x2
lCPI0_3:
	.quad	6                               ; 0x6
	.quad	7                               ; 0x7
lCPI0_4:
	.quad	4                               ; 0x4
	.quad	5                               ; 0x5
lCPI0_5:
	.quad	2                               ; 0x2
	.quad	3                               ; 0x3
lCPI0_6:
	.short	1                               ; 0x1
	.short	2                               ; 0x2
	.short	4                               ; 0x4
	.short	8                               ; 0x8
	.short	16                              ; 0x10
	.short	32                              ; 0x20
	.short	64                              ; 0x40
	.short	128                             ; 0x80
	.section	__TEXT,__literal8,8byte_literals
	.p2align	3, 0x0
lCPI0_2:
	.byte	1                               ; 0x1
	.byte	2                               ; 0x2
	.byte	4                               ; 0x4
	.byte	8                               ; 0x8
	.byte	16                              ; 0x10
	.byte	32                              ; 0x20
	.byte	64                              ; 0x40
	.byte	128                             ; 0x80
	.section	__TEXT,__text,regular,pure_instructions
	.globl	_julia_vnrm2_5397
	.p2align	2
_julia_vnrm2_5397:                      ; @julia_vnrm2_5397
; Function Signature: vnrm2(Base.Val{4}, Base.Val{2}, InnerBLAS.UnitStride, Array{Base.Complex{Float64}, 1}, Int64)
; %bb.0:                                ; %top
	;DEBUG_VALUE: vnrm2:x <- [$x0+0]
	;DEBUG_VALUE: vnrm2:x <- [$x0+0]
	;DEBUG_VALUE: vnrm2:n <- $x1
	;DEBUG_VALUE: vnrm2:n <- $x1
	stp	d15, d14, [sp, #-128]!          ; 16-byte Folded Spill
	stp	d13, d12, [sp, #16]             ; 16-byte Folded Spill
	stp	d11, d10, [sp, #32]             ; 16-byte Folded Spill
	stp	d9, d8, [sp, #48]               ; 16-byte Folded Spill
	stp	x24, x23, [sp, #64]             ; 16-byte Folded Spill
	stp	x22, x21, [sp, #80]             ; 16-byte Folded Spill
	stp	x20, x19, [sp, #96]             ; 16-byte Folded Spill
	stp	x29, x30, [sp, #112]            ; 16-byte Folded Spill
	sub	sp, sp, #576
	cmp	x1, #4
	b.lt	LBB0_52
; %bb.1:                                ; %L435.preheader
	mov	w19, #0                         ; =0x0
	mov	w12, #0                         ; =0x0
	movi.2d	v0, #0000000000000000
	stp	q0, q0, [sp, #400]              ; 32-byte Folded Spill
	str	q0, [sp, #384]                  ; 16-byte Folded Spill
	mov	w8, #1                          ; =0x1
	movi.2d	v9, #0000000000000000
	mov	x9, #70368744177663             ; =0x3fffffffffff
	str	q0, [sp, #432]                  ; 16-byte Folded Spill
	mov	x10, #9191846839463182336       ; =0x7f90000000000000
	movi.2d	v10, #0000000000000000
	mov	x11, #2184245819274690560       ; =0x1e50000000000000
	movi.2d	v11, #0000000000000000
	mov	x13, #2188749418902061056       ; =0x1e60000000000000
	movi.2d	v23, #0000000000000000
	mov	x14, #4503599627370496          ; =0x10000000000000
	movi.2d	v18, #0000000000000000
	mov	x15, #2305843009213693952       ; =0x2000000000000000
	movi.2d	v19, #0000000000000000
	mov	x16, #6795931837702078464       ; =0x5e50000000000000
	movi.2d	v24, #0000000000000000
	adrp	x17, lCPI0_2@PAGE
	movi.2d	v30, #0000000000000000
	mov	x2, #7025615418697973760        ; =0x6180000000000000
	movi.2d	v31, #0000000000000000
	mov	x3, #9223372036854775807        ; =0x7fffffffffffffff
	movi.2d	v27, #0000000000000000
	mov	x4, #-6917529027641081857       ; =0x9fffffffffffffff
	movi.2d	v21, #0000000000000000
	mov	x5, #9218868437227405312        ; =0x7ff0000000000000
	movi.2d	v22, #0000000000000000
	movi.2d	v29, #0000000000000000
	movi.2d	v8, #0000000000000000
	movi.2d	v17, #0000000000000000
	movi.2d	v20, #0000000000000000
	movi.2d	v25, #0000000000000000
	movi.2d	v26, #0000000000000000
	movi.2d	v28, #0000000000000000
	movi.2d	v15, #0000000000000000
LBB0_2:                                 ; %L435
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_5 Depth 2
                                        ;       Child Loop BB0_8 Depth 3
                                        ;         Child Loop BB0_17 Depth 4
                                        ;         Child Loop BB0_22 Depth 4
                                        ;         Child Loop BB0_13 Depth 4
                                        ;       Child Loop BB0_28 Depth 3
                                        ;       Child Loop BB0_37 Depth 3
	add	x6, x8, #7
	cmp	x6, x1
	b.gt	LBB0_56
; %bb.3:                                ; %guard_exit556
                                        ;   in Loop: Header=BB0_2 Depth=1
	add	x6, x8, x9
	sub	x7, x1, x8
	cmp	x7, x9
	csel	x6, x6, x1, gt
	b	LBB0_5
LBB0_4:                                 ; %guard_pass865
                                        ;   in Loop: Header=BB0_5 Depth=2
	dup.2d	v0, x14
	ldp	q19, q18, [sp, #352]            ; 32-byte Folded Reload
	fcmgt.2d	v1, v0, v19
	fcmgt.2d	v2, v0, v18
	uzp1.4s	v1, v2, v1
	fcmgt.2d	v2, v0, v24
	fcmgt.2d	v3, v0, v30
	uzp1.4s	v2, v2, v3
	uzp1.8h	v1, v1, v2
	fcmgt.2d	v2, v0, v27
	fcmgt.2d	v3, v0, v31
	uzp1.4s	v2, v3, v2
	fcmgt.2d	v3, v0, v21
	fcmgt.2d	v0, v0, v22
	uzp1.4s	v0, v3, v0
	uzp1.8h	v0, v2, v0
	orr.16b	v0, v0, v1
	xtn.8b	v0, v0
	shl.8b	v0, v0, #7
	cmlt.8b	v0, v0, #0
	umaxv.8b	b0, v0
	fmov	w7, s0
	and	w19, w7, #0x1
LBB0_5:                                 ; %L468.outer
                                        ;   Parent Loop BB0_2 Depth=1
                                        ; =>  This Loop Header: Depth=2
                                        ;       Child Loop BB0_8 Depth 3
                                        ;         Child Loop BB0_17 Depth 4
                                        ;         Child Loop BB0_22 Depth 4
                                        ;         Child Loop BB0_13 Depth 4
                                        ;       Child Loop BB0_28 Depth 3
                                        ;       Child Loop BB0_37 Depth 3
	mov.16b	v3, v24
	mov.16b	v24, v29
	mov.16b	v1, v30
	mov.16b	v30, v17
	mov.16b	v4, v20
	mov.16b	v20, v25
	mov.16b	v0, v26
	mov.16b	v6, v28
	mov.16b	v2, v15
	mov.16b	v28, v18
	mov.16b	v25, v3
	mov.16b	v14, v1
	mov.16b	v12, v31
	stp	q21, q27, [sp, #496]            ; 32-byte Folded Spill
	mov.16b	v26, v22
	mov	x20, x8
	mov	x21, x12
	stp	q10, q9, [sp, #160]             ; 32-byte Folded Spill
	stp	q23, q11, [sp, #128]            ; 32-byte Folded Spill
	b	LBB0_8
LBB0_6:                                 ;   in Loop: Header=BB0_8 Depth=3
	mov.16b	v12, v31
	movi.2d	v3, #0000000000000000
	stp	q21, q27, [sp, #496]            ; 32-byte Folded Spill
	mov.16b	v26, v22
	ldp	q19, q28, [sp, #352]            ; 32-byte Folded Reload
	mov.16b	v25, v2
	mov.16b	v14, v0
	movi.2d	v1, #0000000000000000
	mov.16b	v24, v29
	movi.2d	v5, #0000000000000000
	mov.16b	v30, v17
	movi.2d	v16, #0000000000000000
	mov.16b	v4, v20
	movi.2d	v7, #0000000000000000
	ldp	q0, q20, [sp, #224]             ; 32-byte Folded Reload
	movi.2d	v17, #0000000000000000
	ldp	q2, q6, [sp, #192]              ; 32-byte Folded Reload
	movi.2d	v18, #0000000000000000
	movi.2d	v31, #0000000000000000
	mov	x20, x8
LBB0_7:                                 ; %L578
                                        ;   in Loop: Header=BB0_8 Depth=3
	mov	w19, #0                         ; =0x0
	ldr	q21, [sp, #288]                 ; 16-byte Folded Reload
	fcmge.2d	v17, v21, v17
	fcmge.2d	v7, v21, v7
	uzp1.4s	v7, v7, v17
	fcmge.2d	v17, v21, v18
	fcmge.2d	v18, v21, v31
	uzp1.4s	v17, v17, v18
	uzp1.8h	v7, v7, v17
	mvn.16b	v7, v7
	cmeq.2d	v3, v3, #0
	cmeq.2d	v1, v1, #0
	uzp1.4s	v1, v3, v1
	cmeq.2d	v3, v5, #0
	cmeq.2d	v5, v16, #0
	uzp1.4s	v3, v3, v5
	uzp1.8h	v1, v1, v3
	orn.16b	v1, v7, v1
	xtn.8b	v1, v1
	shl.8b	v1, v1, #7
	cmlt.8b	v1, v1, #0
	umaxv.8b	b1, v1
	fmov	w22, s1
	mov	w21, #1                         ; =0x1
	ldp	q10, q9, [sp, #160]             ; 32-byte Folded Reload
	ldp	q23, q11, [sp, #128]            ; 32-byte Folded Reload
	tbnz	w22, #0, LBB0_25
LBB0_8:                                 ; %L468
                                        ;   Parent Loop BB0_2 Depth=1
                                        ;     Parent Loop BB0_5 Depth=2
                                        ; =>    This Loop Header: Depth=3
                                        ;         Child Loop BB0_17 Depth 4
                                        ;         Child Loop BB0_22 Depth 4
                                        ;         Child Loop BB0_13 Depth 4
	mov	x12, x21
	mov	x8, x20
	mov.16b	v22, v26
	ldp	q21, q27, [sp, #496]            ; 32-byte Folded Reload
	mov.16b	v31, v12
	stp	q25, q14, [sp, #256]            ; 32-byte Folded Spill
	stp	q19, q28, [sp, #352]            ; 32-byte Folded Spill
	mov.16b	v15, v2
	mov.16b	v28, v6
	mov.16b	v26, v0
	mov.16b	v25, v20
	mov.16b	v20, v4
	mov.16b	v17, v30
	mov.16b	v29, v24
	add	x20, x20, #7
	cmp	x20, x6
	b.gt	LBB0_45
; %bb.9:                                ; %L492
                                        ;   in Loop: Header=BB0_8 Depth=3
	add	x7, x8, #127
	cmp	x7, x6
	csel	x7, x7, x6, lt
	dup.2d	v1, x15
	dup.2d	v2, x16
	dup.2d	v0, x11
	stp	q0, q1, [sp, #320]              ; 32-byte Folded Spill
	dup.2d	v0, x2
	stp	q2, q0, [sp, #288]              ; 32-byte Folded Spill
	tbnz	w19, #0, LBB0_34
; %bb.10:                               ; %L498
                                        ;   in Loop: Header=BB0_8 Depth=3
	ldp	q2, q0, [sp, #256]              ; 32-byte Folded Reload
	stp	q27, q31, [sp, #96]             ; 32-byte Folded Spill
	stp	q22, q21, [sp, #64]             ; 32-byte Folded Spill
	stp	q26, q25, [sp, #224]            ; 32-byte Folded Spill
	stp	q15, q28, [sp, #192]            ; 32-byte Folded Spill
	stp	q8, q29, [sp, #32]              ; 32-byte Folded Spill
	stp	q20, q17, [sp]                  ; 32-byte Folded Spill
	cmp	x20, x7
	tbz	w12, #0, LBB0_14
; %bb.11:                               ; %guard_exit586
                                        ;   in Loop: Header=BB0_8 Depth=3
	b.gt	LBB0_6
; %bb.12:                               ; %guard_exit591.preheader
                                        ;   in Loop: Header=BB0_8 Depth=3
	ldr	x19, [x0]
	add	x19, x19, x8, lsl #4
	add	x19, x19, #48
	movi.2d	v7, #0000000000000000
	mov.16b	v12, v31
	stp	q21, q27, [sp, #496]            ; 32-byte Folded Spill
	movi.2d	v17, #0000000000000000
	mov.16b	v26, v22
	ldp	q19, q28, [sp, #352]            ; 32-byte Folded Reload
	mov.16b	v25, v2
	mov.16b	v14, v0
	mov	x21, x8
	movi.2d	v18, #0000000000000000
	movi.2d	v31, #0000000000000000
	movi.2d	v3, #0000000000000000
	movi.2d	v1, #0000000000000000
	movi.2d	v5, #0000000000000000
	movi.2d	v16, #0000000000000000
LBB0_13:                                ; %guard_exit591
                                        ;   Parent Loop BB0_2 Depth=1
                                        ;     Parent Loop BB0_5 Depth=2
                                        ;       Parent Loop BB0_8 Depth=3
                                        ; =>      This Inner Loop Header: Depth=4
	ldp	q2, q0, [x19, #-64]
	fabs.2d	v4, v2
	fabs.2d	v6, v0
	ldp	q24, q20, [x19, #-32]
	fabs.2d	v29, v24
	fabs.2d	v30, v20
	ldp	q22, q23, [x19]
	fabs.2d	v27, v22
	fabs.2d	v21, v23
	ldp	q11, q10, [x19, #32]
	fabs.2d	v9, v11
	fabs.2d	v8, v10
	fmla.2d	v19, v0, v0
	mov.16b	v13, v28
	fmla.2d	v13, v2, v2
	fmla.2d	v25, v24, v24
	fmla.2d	v14, v20, v20
	ldp	q15, q28, [sp, #496]            ; 32-byte Folded Reload
	fmla.2d	v28, v23, v23
	fmla.2d	v12, v22, v22
	fmla.2d	v15, v11, v11
	fmla.2d	v26, v10, v10
	facgt.2d	v2, v2, v22
	facgt.2d	v0, v0, v23
	facgt.2d	v22, v24, v11
	facgt.2d	v20, v20, v10
	bsl.16b	v20, v30, v8
	bsl.16b	v22, v29, v9
	bsl.16b	v0, v6, v21
	bsl.16b	v2, v4, v27
	fcmgt.2d	v23, v7, v2
	fcmgt.2d	v24, v17, v0
	fcmgt.2d	v10, v18, v22
	fcmgt.2d	v11, v31, v20
	bif.16b	v31, v20, v11
	bif.16b	v18, v22, v10
	bif.16b	v17, v0, v24
	bif.16b	v7, v2, v23
	dup.2d	v0, x3
	add.2d	v2, v4, v0
	add.2d	v4, v6, v0
	add.2d	v6, v29, v0
	add.2d	v20, v30, v0
	dup.2d	v22, x4
	cmgt.2d	v20, v22, v20
	cmgt.2d	v6, v22, v6
	cmgt.2d	v4, v22, v4
	cmgt.2d	v2, v22, v2
	add.2d	v23, v27, v0
	add.2d	v21, v21, v0
	add.2d	v24, v9, v0
	add.2d	v0, v8, v0
	cmgt.2d	v0, v22, v0
	cmgt.2d	v27, v22, v24
	cmgt.2d	v21, v22, v21
	add	x20, x21, #8
	add	x22, x21, #15
	cmgt.2d	v22, v22, v23
	add	x19, x19, #128
	orr.16b	v22, v22, v2
	mov.16b	v24, v12
	orr.16b	v21, v21, v4
	stp	q15, q28, [sp, #496]            ; 32-byte Folded Spill
	mov.16b	v8, v28
	mov.16b	v30, v15
	orr.16b	v2, v27, v6
	mov.16b	v4, v26
	orr.16b	v0, v0, v20
	mov.16b	v28, v13
	mov.16b	v20, v13
	orr.16b	v16, v16, v0
	mov.16b	v0, v19
	mov.16b	v6, v25
	orr.16b	v5, v5, v2
	mov.16b	v2, v14
	orr.16b	v1, v1, v21
	mov	x21, x20
	orr.16b	v3, v3, v22
	cmp	x22, x7
	b.le	LBB0_13
	b	LBB0_7
LBB0_14:                                ; %guard_exit946
                                        ;   in Loop: Header=BB0_8 Depth=3
	b.le	LBB0_16
; %bb.15:                               ;   in Loop: Header=BB0_8 Depth=3
	mov.16b	v12, v31
	stp	q21, q27, [sp, #496]            ; 32-byte Folded Spill
	mov.16b	v26, v22
	dup.2d	v13, x5
	ldp	q19, q28, [sp, #352]            ; 32-byte Folded Reload
	movi.2d	v3, #0000000000000000
	str	q3, [sp, #480]                  ; 16-byte Folded Spill
	mov.16b	v25, v2
	mov.16b	v14, v0
	mov.16b	v24, v29
	mov.16b	v30, v17
	mov.16b	v4, v20
	ldp	q0, q20, [sp, #224]             ; 32-byte Folded Reload
	ldp	q2, q6, [sp, #192]              ; 32-byte Folded Reload
	mov.16b	v16, v13
	mov.16b	v7, v13
	mov.16b	v5, v13
	movi.2d	v18, #0000000000000000
	movi.2d	v17, #0000000000000000
	movi.2d	v31, #0000000000000000
	mov	x20, x8
	b	LBB0_18
LBB0_16:                                ; %guard_exit951.preheader
                                        ;   in Loop: Header=BB0_8 Depth=3
	ldr	x19, [x0]
	add	x19, x19, x8, lsl #4
	add	x19, x19, #48
	dup.2d	v13, x5
	movi.2d	v3, #0000000000000000
	stp	q3, q21, [sp, #480]             ; 32-byte Folded Spill
	mov.16b	v12, v31
	str	q27, [sp, #512]                 ; 16-byte Folded Spill
	mov.16b	v26, v22
	ldp	q19, q28, [sp, #352]            ; 32-byte Folded Reload
	mov.16b	v25, v2
	mov.16b	v14, v0
	mov	x21, x8
	movi.2d	v18, #0000000000000000
	movi.2d	v17, #0000000000000000
	movi.2d	v31, #0000000000000000
	mov.16b	v16, v13
	mov.16b	v7, v13
	mov.16b	v5, v13
LBB0_17:                                ; %guard_exit951
                                        ;   Parent Loop BB0_2 Depth=1
                                        ;     Parent Loop BB0_5 Depth=2
                                        ;       Parent Loop BB0_8 Depth=3
                                        ; =>      This Inner Loop Header: Depth=4
	ldp	q4, q1, [x19, #-64]
	fabs.2d	v0, v4
	fabs.2d	v20, v1
	mov.16b	v2, v1
	ldp	q29, q15, [x19, #-32]
	fabs.2d	v22, v29
	fabs.2d	v6, v15
	stp	q6, q12, [sp, #448]             ; 32-byte Folded Spill
	ldp	q27, q24, [x19]
	fabs.2d	v1, v27
	fabs.2d	v30, v24
	ldp	q9, q8, [x19, #32]
	fabs.2d	v10, v9
	fabs.2d	v11, v8
	facgt.2d	v12, v15, v8
	bsl.16b	v12, v6, v11
	mov.16b	v23, v13
	mov.16b	v21, v25
	mov.16b	v25, v26
	mov.16b	v26, v19
	mov.16b	v19, v28
	fcmgt.2d	v13, v31, v12
	bif.16b	v31, v12, v13
	facgt.2d	v12, v29, v9
	bsl.16b	v12, v22, v10
	fcmgt.2d	v13, v17, v12
	bif.16b	v17, v12, v13
	facgt.2d	v12, v2, v24
	mov.16b	v3, v2
	bsl.16b	v12, v20, v30
	mov.16b	v6, v20
	fcmgt.2d	v13, v18, v12
	bif.16b	v18, v12, v13
	facgt.2d	v12, v4, v27
	bsl.16b	v12, v0, v1
	mov.16b	v2, v1
	mov.16b	v1, v0
	mov.16b	v0, v31
	mov.16b	v31, v18
	mov.16b	v18, v17
	mov.16b	v17, v16
	mov.16b	v16, v5
	mov.16b	v5, v7
	mov.16b	v7, v14
	ldp	q14, q28, [sp, #480]            ; 32-byte Folded Reload
	fcmgt.2d	v13, v14, v12
	bif.16b	v14, v12, v13
	str	q14, [sp, #480]                 ; 16-byte Folded Spill
	mov.16b	v14, v7
	mov.16b	v7, v5
	mov.16b	v5, v16
	mov.16b	v16, v17
	mov.16b	v17, v18
	mov.16b	v18, v31
	mov.16b	v31, v0
	ldr	q0, [sp, #512]                  ; 16-byte Folded Reload
	mov.16b	v20, v19
	mov.16b	v19, v26
	mov.16b	v26, v25
	mov.16b	v25, v21
	mov.16b	v13, v23
	facgt.2d	v12, v8, v15
	ldr	q21, [sp, #448]                 ; 16-byte Folded Reload
	mov.16b	v23, v12
	bsl.16b	v23, v21, v11
	ldr	q12, [sp, #464]                 ; 16-byte Folded Reload
	facgt.2d	v11, v9, v29
	bif.16b	v22, v10, v11
	facgt.2d	v10, v24, v3
	mov.16b	v21, v10
	bsl.16b	v21, v6, v30
	facgt.2d	v30, v27, v4
	bif.16b	v1, v2, v30
	fmla.2d	v20, v4, v4
	fmla.2d	v0, v24, v24
	fmla.2d	v12, v27, v27
	fmla.2d	v28, v9, v9
	fmla.2d	v26, v8, v8
	fcmgt.2d	v4, v23, v5
	bif.16b	v5, v23, v4
	fcmgt.2d	v4, v1, v13
	fcmgt.2d	v23, v22, v7
	bif.16b	v7, v22, v23
	fcmgt.2d	v22, v21, v16
	bif.16b	v16, v21, v22
	bif.16b	v13, v1, v4
	add	x20, x21, #8
	add	x22, x21, #15
	add	x19, x19, #128
	mov.16b	v24, v12
	stp	q28, q0, [sp, #496]             ; 32-byte Folded Spill
	mov.16b	v8, v0
	mov.16b	v30, v28
	mov.16b	v4, v26
	mov.16b	v28, v20
	fmla.2d	v19, v3, v3
	mov.16b	v0, v19
	fmla.2d	v25, v29, v29
	mov.16b	v6, v25
	fmla.2d	v14, v15, v15
	mov.16b	v2, v14
	mov	x21, x20
	cmp	x22, x7
	b.le	LBB0_17
LBB0_18:                                ; %L655
                                        ;   in Loop: Header=BB0_8 Depth=3
	ldr	q21, [sp, #288]                 ; 16-byte Folded Reload
	fcmge.2d	v18, v21, v18
	ldr	q3, [sp, #480]                  ; 16-byte Folded Reload
	fcmge.2d	v3, v21, v3
	uzp1.4s	v3, v3, v18
	fcmge.2d	v17, v21, v17
	fcmge.2d	v18, v21, v31
	uzp1.4s	v17, v17, v18
	uzp1.8h	v3, v3, v17
	mvn.16b	v3, v3
	xtn.8b	v3, v3
	umaxv.8b	b3, v3
	fmov	w19, s3
	ldp	q10, q9, [sp, #160]             ; 32-byte Folded Reload
	ldp	q23, q11, [sp, #128]            ; 32-byte Folded Reload
	tbnz	w19, #0, LBB0_25
; %bb.19:                               ; %L669
                                        ;   in Loop: Header=BB0_8 Depth=3
	mov	w19, #0                         ; =0x0
	mov	w21, #0                         ; =0x0
	ldr	q17, [sp, #336]                 ; 16-byte Folded Reload
	fcmge.2d	v3, v16, v17
	fcmge.2d	v1, v13, v17
	uzp1.4s	v1, v1, v3
	fcmge.2d	v3, v7, v17
	fcmge.2d	v5, v5, v17
	uzp1.4s	v3, v3, v5
	uzp1.8h	v1, v1, v3
	mvn.16b	v1, v1
	xtn.8b	v1, v1
	umaxv.8b	b1, v1
	fmov	w22, s1
	tbz	w22, #0, LBB0_8
; %bb.20:                               ; %L671
                                        ;   in Loop: Header=BB0_8 Depth=3
	mov	w19, #0                         ; =0x0
	add	x22, x8, #3
	mov	w21, #1                         ; =0x1
	cmp	x22, x7
	b.gt	LBB0_8
; %bb.21:                               ; %L678.lr.ph
                                        ;   in Loop: Header=BB0_8 Depth=3
	ldr	x19, [x0]
	add	x19, x19, x8, lsl #4
	sub	x19, x19, #16
LBB0_22:                                ; %L678
                                        ;   Parent Loop BB0_2 Depth=1
                                        ;     Parent Loop BB0_5 Depth=2
                                        ;       Parent Loop BB0_8 Depth=3
                                        ; =>      This Inner Loop Header: Depth=4
	ldp	q3, q1, [x19, #32]
	ldp	q7, q5, [x19]
	fabs.2d	v16, v7
	fabs.2d	v17, v5
	fabs.2d	v18, v3
	fabs.2d	v31, v1
	ldr	q21, [sp, #336]                 ; 16-byte Folded Reload
	fcmgt.2d	v31, v21, v31
	fcmgt.2d	v18, v21, v18
	uzp1.4s	v18, v18, v31
	fcmgt.2d	v17, v21, v17
	fcmgt.2d	v16, v21, v16
	uzp1.4s	v16, v16, v17
	uzp1.8h	v16, v16, v18
	fcmeq.2d	v1, v1, #0.0
	fcmeq.2d	v3, v3, #0.0
	uzp1.4s	v1, v3, v1
	fcmeq.2d	v3, v5, #0.0
	fcmeq.2d	v5, v7, #0.0
	uzp1.4s	v3, v5, v3
	uzp1.8h	v1, v3, v1
	bic.16b	v1, v16, v1
	xtn.8b	v1, v1
	shl.8b	v1, v1, #7
	cmlt.8b	v1, v1, #0
	umaxv.8b	b1, v1
	fmov	w21, s1
	tbnz	w21, #0, LBB0_25
; %bb.23:                               ; %L673
                                        ;   in Loop: Header=BB0_22 Depth=4
	add	x19, x19, #64
	add	x22, x22, #4
	cmp	x22, x7
	b.le	LBB0_22
; %bb.24:                               ;   in Loop: Header=BB0_8 Depth=3
	mov	w19, #0                         ; =0x0
	mov	w21, #1                         ; =0x1
	b	LBB0_8
LBB0_25:                                ; %L710.preheader
                                        ;   in Loop: Header=BB0_5 Depth=2
	lsl	x19, x8, #4
	ldp	q27, q31, [sp, #96]             ; 32-byte Folded Reload
	ldp	q22, q21, [sp, #64]             ; 32-byte Folded Reload
	ldp	q26, q25, [sp, #224]            ; 32-byte Folded Reload
	ldp	q15, q28, [sp, #192]            ; 32-byte Folded Reload
	ldp	q8, q29, [sp, #32]              ; 32-byte Folded Reload
	ldp	q24, q30, [sp, #256]            ; 32-byte Folded Reload
	ldp	q20, q17, [sp]                  ; 32-byte Folded Reload
	b	LBB0_28
LBB0_26:                                ; %guard_pass790
                                        ;   in Loop: Header=BB0_28 Depth=3
	fcmgt.2d	v4, v3, v29
	fcmgt.2d	v5, v2, v29
	fcmgt.2d	v6, v1, v29
	fcmgt.2d	v7, v0, v29
	fcmgt.2d	v16, v28, v3
	fcmgt.2d	v17, v28, v2
	fcmgt.2d	v18, v28, v1
	fcmgt.2d	v19, v28, v0
	ldp	q29, q28, [sp, #304]            ; 32-byte Folded Reload
	fmul.2d	v20, v3, v28
	and.16b	v20, v20, v4
	orr.16b	v4, v4, v16
	bic.16b	v4, v3, v4
	fmul.2d	v3, v3, v29
	and.16b	v3, v3, v16
	fmul.2d	v16, v2, v28
	and.16b	v16, v16, v5
	orr.16b	v5, v5, v17
	bic.16b	v5, v2, v5
	fmul.2d	v2, v2, v29
	and.16b	v2, v2, v17
	fmul.2d	v17, v1, v28
	and.16b	v17, v17, v6
	orr.16b	v6, v6, v18
	bic.16b	v6, v1, v6
	fmul.2d	v1, v1, v29
	and.16b	v1, v1, v18
	fmul.2d	v18, v0, v28
	and.16b	v18, v18, v7
	orr.16b	v7, v7, v19
	bic.16b	v7, v0, v7
	fmul.2d	v0, v0, v29
	and.16b	v0, v0, v19
	ldr	q19, [sp, #400]                 ; 16-byte Folded Reload
	fmla.2d	v19, v0, v0
	ldr	q0, [sp, #416]                  ; 16-byte Folded Reload
	fmla.2d	v0, v1, v1
	stp	q19, q0, [sp, #400]             ; 32-byte Folded Spill
	ldr	q0, [sp, #384]                  ; 16-byte Folded Reload
	fmla.2d	v0, v2, v2
	str	q0, [sp, #384]                  ; 16-byte Folded Spill
	fmla.2d	v9, v3, v3
	fmla.2d	v27, v7, v7
	fmla.2d	v31, v6, v6
	fmla.2d	v21, v5, v5
	fmla.2d	v22, v4, v4
	fmla.2d	v10, v18, v18
	ldr	q0, [sp, #432]                  ; 16-byte Folded Reload
	fmla.2d	v0, v17, v17
	str	q0, [sp, #432]                  ; 16-byte Folded Spill
	fmla.2d	v11, v16, v16
	fmla.2d	v23, v20, v20
LBB0_27:                                ; %guard_exit701
                                        ;   in Loop: Header=BB0_28 Depth=3
	add	x8, x8, #8
	add	x19, x19, #128
	mov.16b	v29, v31
	mov.16b	v8, v27
	mov.16b	v17, v21
	mov.16b	v20, v22
	stp	q26, q25, [sp, #352]            ; 32-byte Folded Spill
	mov.16b	v28, v24
	mov.16b	v15, v30
LBB0_28:                                ; %L710
                                        ;   Parent Loop BB0_2 Depth=1
                                        ;     Parent Loop BB0_5 Depth=2
                                        ; =>    This Inner Loop Header: Depth=3
	add	x20, x8, #7
	cmp	x20, x7
	b.gt	LBB0_4
; %bb.29:                               ; %L738
                                        ;   in Loop: Header=BB0_28 Depth=3
	ldr	x20, [x0]
	add	x21, x20, x19
	ldp	q5, q4, [x21, #16]
	ldp	q7, q6, [x21, #-16]
	fabs.2d	v1, v7
	fabs.2d	v0, v6
	fabs.2d	v2, v5
	fabs.2d	v3, v4
	ldr	q28, [sp, #336]                 ; 16-byte Folded Reload
	fcmge.2d	v16, v3, v28
	fcmge.2d	v17, v2, v28
	uzp1.4s	v16, v17, v16
	fcmge.2d	v17, v0, v28
	fcmge.2d	v18, v1, v28
	uzp1.4s	v17, v18, v17
	uzp1.8h	v16, v17, v16
	fcmeq.2d	v17, v4, #0.0
	fcmeq.2d	v18, v5, #0.0
	uzp1.4s	v17, v18, v17
	fcmeq.2d	v18, v6, #0.0
	fcmeq.2d	v19, v7, #0.0
	uzp1.4s	v18, v19, v18
	uzp1.8h	v17, v18, v17
	orr.16b	v16, v16, v17
	ldr	q29, [sp, #288]                 ; 16-byte Folded Reload
	fcmge.2d	v17, v29, v3
	fcmge.2d	v18, v29, v2
	uzp1.4s	v17, v18, v17
	fcmge.2d	v18, v29, v0
	fcmge.2d	v19, v29, v1
	uzp1.4s	v18, v19, v18
	uzp1.8h	v17, v18, v17
	and.16b	v16, v16, v17
	xtn.8b	v16, v16
	shl.8b	v16, v16, #7
	cmlt.8b	v16, v16, #0
	uminv.8b	b16, v16
	fmov	w21, s16
	tbnz	w21, #0, LBB0_31
; %bb.30:                               ; %guard_pass730
                                        ;   in Loop: Header=BB0_28 Depth=3
	fcmgt.2d	v4, v3, v29
	fcmgt.2d	v5, v2, v29
	fcmgt.2d	v6, v1, v29
	fcmgt.2d	v7, v0, v29
	fcmgt.2d	v16, v28, v3
	fcmgt.2d	v17, v28, v2
	fcmgt.2d	v18, v28, v1
	fcmgt.2d	v19, v28, v0
	ldp	q26, q25, [sp, #304]            ; 32-byte Folded Reload
	fmul.2d	v20, v3, v25
	and.16b	v20, v20, v4
	orr.16b	v4, v4, v16
	bic.16b	v4, v3, v4
	fmul.2d	v3, v3, v26
	and.16b	v3, v3, v16
	fmul.2d	v16, v2, v25
	and.16b	v16, v16, v5
	orr.16b	v5, v5, v17
	bic.16b	v5, v2, v5
	fmul.2d	v2, v2, v26
	and.16b	v2, v2, v17
	fmul.2d	v17, v1, v25
	and.16b	v17, v17, v6
	orr.16b	v6, v6, v18
	bic.16b	v6, v1, v6
	fmul.2d	v1, v1, v26
	and.16b	v1, v1, v18
	fmul.2d	v18, v0, v25
	and.16b	v18, v18, v7
	orr.16b	v7, v7, v19
	bic.16b	v7, v0, v7
	fmul.2d	v0, v0, v26
	and.16b	v0, v0, v19
	ldr	q19, [sp, #400]                 ; 16-byte Folded Reload
	fmla.2d	v19, v0, v0
	ldr	q0, [sp, #416]                  ; 16-byte Folded Reload
	fmla.2d	v0, v1, v1
	stp	q19, q0, [sp, #400]             ; 32-byte Folded Spill
	ldp	q25, q0, [sp, #368]             ; 32-byte Folded Reload
	fmla.2d	v0, v2, v2
	str	q0, [sp, #384]                  ; 16-byte Folded Spill
	fmla.2d	v9, v3, v3
	ldr	q26, [sp, #352]                 ; 16-byte Folded Reload
	fmla.2d	v26, v7, v7
	fmla.2d	v25, v6, v6
	fmla.2d	v24, v5, v5
	fmla.2d	v30, v4, v4
	fmla.2d	v10, v18, v18
	ldr	q0, [sp, #432]                  ; 16-byte Folded Reload
	fmla.2d	v0, v17, v17
	str	q0, [sp, #432]                  ; 16-byte Folded Spill
	fmla.2d	v11, v16, v16
	fmla.2d	v23, v20, v20
	b	LBB0_32
LBB0_31:                                ; %guard_pass725
                                        ;   in Loop: Header=BB0_28 Depth=3
	ldp	q26, q25, [sp, #352]            ; 32-byte Folded Reload
	fmla.2d	v25, v7, v7
	fmla.2d	v26, v6, v6
	fmla.2d	v24, v5, v5
	fmla.2d	v30, v4, v4
LBB0_32:                                ; %L818
                                        ;   in Loop: Header=BB0_28 Depth=3
	add	x20, x20, x19
	ldp	q5, q4, [x20, #80]
	ldp	q7, q6, [x20, #48]
	fabs.2d	v1, v7
	fabs.2d	v0, v6
	fabs.2d	v2, v5
	fabs.2d	v3, v4
	fcmge.2d	v16, v3, v28
	fcmge.2d	v17, v2, v28
	uzp1.4s	v16, v17, v16
	fcmge.2d	v17, v0, v28
	fcmge.2d	v18, v1, v28
	uzp1.4s	v17, v18, v17
	uzp1.8h	v16, v17, v16
	fcmeq.2d	v17, v4, #0.0
	fcmeq.2d	v18, v5, #0.0
	uzp1.4s	v17, v18, v17
	fcmeq.2d	v18, v6, #0.0
	fcmeq.2d	v19, v7, #0.0
	uzp1.4s	v18, v19, v18
	uzp1.8h	v17, v18, v17
	orr.16b	v16, v16, v17
	fcmge.2d	v17, v29, v3
	fcmge.2d	v18, v29, v2
	uzp1.4s	v17, v18, v17
	fcmge.2d	v18, v29, v0
	fcmge.2d	v19, v29, v1
	uzp1.4s	v18, v19, v18
	uzp1.8h	v17, v18, v17
	and.16b	v16, v16, v17
	xtn.8b	v16, v16
	shl.8b	v16, v16, #7
	cmlt.8b	v16, v16, #0
	uminv.8b	b16, v16
	fmov	w20, s16
	tbz	w20, #0, LBB0_26
; %bb.33:                               ; %guard_pass785
                                        ;   in Loop: Header=BB0_28 Depth=3
	fmla.2d	v31, v7, v7
	fmla.2d	v27, v6, v6
	fmla.2d	v21, v5, v5
	fmla.2d	v22, v4, v4
	b	LBB0_27
LBB0_34:                                ; %L928.preheader
                                        ;   in Loop: Header=BB0_5 Depth=2
	lsl	x19, x8, #4
	mov	w20, #1                         ; =0x1
	ldp	q24, q30, [sp, #256]            ; 32-byte Folded Reload
	b	LBB0_37
LBB0_35:                                ; %guard_pass1090
                                        ;   in Loop: Header=BB0_37 Depth=3
	fcmgt.2d	v0, v4, v24
	fcmgt.2d	v5, v3, v24
	fcmgt.2d	v6, v2, v24
	fcmgt.2d	v7, v1, v24
	fcmgt.2d	v16, v29, v4
	fcmgt.2d	v17, v29, v3
	fcmgt.2d	v18, v29, v2
	fcmgt.2d	v19, v29, v1
	ldp	q29, q24, [sp, #304]            ; 32-byte Folded Reload
	fmul.2d	v20, v4, v24
	and.16b	v20, v20, v0
	orr.16b	v0, v0, v16
	bic.16b	v0, v4, v0
	fmul.2d	v4, v4, v29
	and.16b	v4, v4, v16
	fmul.2d	v16, v3, v24
	and.16b	v16, v16, v5
	orr.16b	v5, v5, v17
	bic.16b	v5, v3, v5
	fmul.2d	v3, v3, v29
	and.16b	v3, v3, v17
	fmul.2d	v17, v2, v24
	and.16b	v17, v17, v6
	orr.16b	v6, v6, v18
	bic.16b	v6, v2, v6
	fmul.2d	v2, v2, v29
	and.16b	v2, v2, v18
	fmul.2d	v18, v1, v24
	and.16b	v18, v18, v7
	orr.16b	v7, v7, v19
	bic.16b	v7, v1, v7
	fmul.2d	v1, v1, v29
	and.16b	v1, v1, v19
	ldr	q19, [sp, #400]                 ; 16-byte Folded Reload
	fmla.2d	v19, v1, v1
	ldr	q1, [sp, #416]                  ; 16-byte Folded Reload
	fmla.2d	v1, v2, v2
	stp	q19, q1, [sp, #400]             ; 32-byte Folded Spill
	ldr	q1, [sp, #384]                  ; 16-byte Folded Reload
	fmla.2d	v1, v3, v3
	str	q1, [sp, #384]                  ; 16-byte Folded Spill
	fmla.2d	v9, v4, v4
	fmla.2d	v27, v7, v7
	fmla.2d	v31, v6, v6
	fmla.2d	v21, v5, v5
	fmla.2d	v22, v0, v0
	fmla.2d	v10, v18, v18
	ldr	q0, [sp, #432]                  ; 16-byte Folded Reload
	fmla.2d	v0, v17, v17
	str	q0, [sp, #432]                  ; 16-byte Folded Spill
	fmla.2d	v11, v16, v16
	fmla.2d	v23, v20, v20
	mov.16b	v29, v31
	mov.16b	v8, v27
	mov.16b	v17, v21
	mov.16b	v20, v22
LBB0_36:                                ; %guard_exit1001
                                        ;   in Loop: Header=BB0_37 Depth=3
	and	w21, w22, w21
	cmp	w21, #255
	cset	w21, eq
	and	w20, w20, w21
	add	x8, x8, #8
	add	x19, x19, #128
	stp	q26, q25, [sp, #352]            ; 32-byte Folded Spill
	mov.16b	v24, v28
	mov.16b	v30, v15
LBB0_37:                                ; %L928
                                        ;   Parent Loop BB0_2 Depth=1
                                        ;     Parent Loop BB0_5 Depth=2
                                        ; =>    This Inner Loop Header: Depth=3
	add	x21, x8, #7
	cmp	x21, x7
	b.gt	LBB0_43
; %bb.38:                               ; %L957
                                        ;   in Loop: Header=BB0_37 Depth=3
	ldr	x21, [x0]
	add	x22, x21, x19
	ldp	q7, q6, [x22, #16]
	ldp	q17, q16, [x22, #-16]
	fabs.2d	v3, v17
	fabs.2d	v1, v16
	fabs.2d	v4, v7
	fabs.2d	v5, v6
	ldr	q29, [sp, #336]                 ; 16-byte Folded Reload
	fcmge.2d	v0, v5, v29
	fcmge.2d	v2, v4, v29
	uzp1.4s	v0, v2, v0
	fcmge.2d	v2, v1, v29
	fcmge.2d	v18, v3, v29
	uzp1.4s	v2, v18, v2
	uzp1.8h	v0, v2, v0
	fcmeq.2d	v2, v6, #0.0
	fcmeq.2d	v18, v7, #0.0
	uzp1.4s	v2, v18, v2
	fcmeq.2d	v18, v16, #0.0
	fcmeq.2d	v19, v17, #0.0
	uzp1.4s	v18, v19, v18
	uzp1.8h	v2, v18, v2
	orr.16b	v0, v0, v2
	ldr	q15, [sp, #288]                 ; 16-byte Folded Reload
	fcmge.2d	v2, v15, v5
	fcmge.2d	v18, v15, v4
	uzp1.4s	v2, v18, v2
	fcmge.2d	v18, v15, v1
	fcmge.2d	v19, v15, v3
	uzp1.4s	v18, v19, v18
	uzp1.8h	v2, v18, v2
	and.16b	v0, v0, v2
	xtn.8b	v2, v0
	ldr	d0, [x17, lCPI0_2@PAGEOFF]
	shl.8b	v2, v2, #7
	cmlt.8b	v18, v2, #0
	and.8b	v2, v18, v0
	addv.8b	b14, v2
	uminv.8b	b18, v18
	fmov	w22, s18
	tbnz	w22, #0, LBB0_40
; %bb.39:                               ; %guard_pass1030
                                        ;   in Loop: Header=BB0_37 Depth=3
	fcmgt.2d	v6, v5, v15
	fcmgt.2d	v7, v4, v15
	fcmgt.2d	v16, v3, v15
	fcmgt.2d	v17, v1, v15
	fcmgt.2d	v18, v29, v5
	fcmgt.2d	v19, v29, v4
	fcmgt.2d	v20, v29, v3
	mov.16b	v28, v24
	mov.16b	v24, v21
	fcmgt.2d	v21, v29, v1
	mov.16b	v25, v22
	ldp	q12, q26, [sp, #304]            ; 32-byte Folded Reload
	fmul.2d	v22, v5, v26
	and.16b	v22, v22, v6
	orr.16b	v6, v6, v18
	bic.16b	v6, v5, v6
	mov.16b	v2, v23
	mov.16b	v23, v11
	mov.16b	v11, v9
	mov.16b	v9, v10
	fmul.2d	v5, v5, v12
	and.16b	v5, v5, v18
	fmul.2d	v18, v4, v26
	and.16b	v18, v18, v7
	orr.16b	v7, v7, v19
	bic.16b	v7, v4, v7
	fmul.2d	v4, v4, v12
	and.16b	v4, v4, v19
	fmul.2d	v19, v3, v26
	and.16b	v19, v19, v16
	orr.16b	v16, v16, v20
	bic.16b	v16, v3, v16
	fmul.2d	v3, v3, v12
	and.16b	v3, v3, v20
	fmul.2d	v20, v1, v26
	and.16b	v20, v20, v17
	orr.16b	v17, v17, v21
	bic.16b	v17, v1, v17
	fmul.2d	v1, v1, v12
	ldp	q12, q26, [sp, #400]            ; 32-byte Folded Reload
	ldr	q8, [sp, #432]                  ; 16-byte Folded Reload
	ldr	q13, [sp, #384]                 ; 16-byte Folded Reload
	mov.16b	v9, v11
	mov.16b	v11, v23
	mov.16b	v23, v2
	and.16b	v1, v1, v21
	mov.16b	v21, v24
	fmla.2d	v12, v1, v1
	fmla.2d	v26, v3, v3
	stp	q12, q26, [sp, #400]            ; 32-byte Folded Spill
	fmla.2d	v13, v4, v4
	str	q13, [sp, #384]                 ; 16-byte Folded Spill
	fmla.2d	v9, v5, v5
	ldp	q26, q1, [sp, #352]             ; 32-byte Folded Reload
	fmla.2d	v26, v17, v17
	fmla.2d	v1, v16, v16
	fmla.2d	v28, v7, v7
	fmla.2d	v30, v6, v6
	fmla.2d	v10, v20, v20
	fmla.2d	v8, v19, v19
	str	q8, [sp, #432]                  ; 16-byte Folded Spill
	fmla.2d	v11, v18, v18
	fmla.2d	v23, v22, v22
	mov.16b	v22, v25
	mov.16b	v25, v1
	mov.16b	v24, v15
	mov.16b	v15, v30
	b	LBB0_41
LBB0_40:                                ; %guard_pass1025
                                        ;   in Loop: Header=BB0_37 Depth=3
	ldp	q26, q25, [sp, #352]            ; 32-byte Folded Reload
	fmla.2d	v25, v17, v17
	fmla.2d	v26, v16, v16
	fmla.2d	v24, v7, v7
	fmla.2d	v30, v6, v6
	mov.16b	v28, v24
	mov.16b	v24, v15
	mov.16b	v15, v30
LBB0_41:                                ; %L1038
                                        ;   in Loop: Header=BB0_37 Depth=3
	fmov	w22, s14
	add	x21, x21, x19
	ldp	q6, q5, [x21, #80]
	ldp	q16, q7, [x21, #48]
	fabs.2d	v2, v16
	fabs.2d	v1, v7
	fabs.2d	v3, v6
	fabs.2d	v4, v5
	fcmge.2d	v17, v4, v29
	fcmge.2d	v18, v3, v29
	uzp1.4s	v17, v18, v17
	fcmge.2d	v18, v1, v29
	fcmge.2d	v19, v2, v29
	uzp1.4s	v18, v19, v18
	uzp1.8h	v17, v18, v17
	fcmeq.2d	v18, v5, #0.0
	fcmeq.2d	v19, v6, #0.0
	uzp1.4s	v18, v19, v18
	fcmeq.2d	v19, v7, #0.0
	fcmeq.2d	v20, v16, #0.0
	uzp1.4s	v19, v20, v19
	uzp1.8h	v18, v19, v18
	orr.16b	v17, v17, v18
	fcmge.2d	v18, v24, v4
	fcmge.2d	v19, v24, v3
	uzp1.4s	v18, v19, v18
	fcmge.2d	v19, v24, v1
	fcmge.2d	v20, v24, v2
	uzp1.4s	v19, v20, v19
	uzp1.8h	v18, v19, v18
	and.16b	v17, v17, v18
	xtn.8b	v17, v17
	shl.8b	v17, v17, #7
	cmlt.8b	v17, v17, #0
	and.8b	v0, v17, v0
	addv.8b	b0, v0
	fmov	w21, s0
	uminv.8b	b0, v17
	fmov	w23, s0
	tbz	w23, #0, LBB0_35
; %bb.42:                               ; %guard_pass1085
                                        ;   in Loop: Header=BB0_37 Depth=3
	fmla.2d	v31, v16, v16
	fmla.2d	v27, v7, v7
	fmla.2d	v21, v6, v6
	fmla.2d	v22, v5, v5
	mov.16b	v29, v31
	mov.16b	v8, v27
	mov.16b	v17, v21
	mov.16b	v20, v22
	b	LBB0_36
LBB0_43:                                ; %L1121
                                        ;   in Loop: Header=BB0_5 Depth=2
	mov	w19, #0                         ; =0x0
	ldp	q19, q18, [sp, #352]            ; 32-byte Folded Reload
	tbnz	w20, #0, LBB0_5
; %bb.44:                               ; %L1123
                                        ;   in Loop: Header=BB0_5 Depth=2
	dup.2d	v0, x14
	fcmgt.2d	v1, v0, v19
	fcmgt.2d	v2, v0, v18
	uzp1.4s	v1, v2, v1
	fcmgt.2d	v2, v0, v24
	fcmgt.2d	v3, v0, v30
	uzp1.4s	v2, v2, v3
	uzp1.8h	v1, v1, v2
	fcmgt.2d	v2, v0, v27
	fcmgt.2d	v3, v0, v31
	uzp1.4s	v2, v3, v2
	fcmgt.2d	v3, v0, v21
	fcmgt.2d	v0, v0, v22
	uzp1.4s	v0, v3, v0
	uzp1.8h	v0, v2, v0
	orr.16b	v0, v0, v1
	xtn.8b	v0, v0
	shl.8b	v0, v0, #7
	cmlt.8b	v0, v0, #0
	umaxv.8b	b0, v0
	fmov	w7, s0
	and	w19, w7, #0x1
	b	LBB0_5
LBB0_45:                                ; %L1157
                                        ;   in Loop: Header=BB0_2 Depth=1
	dup.2d	v0, x10
	ldp	q3, q1, [sp, #400]              ; 32-byte Folded Reload
	fcmgt.2d	v2, v3, v0
	fcmgt.2d	v3, v1, v0
	uzp1.4s	v5, v3, v2
	ldr	q1, [sp, #384]                  ; 16-byte Folded Reload
	fcmgt.2d	v4, v1, v0
	fcmgt.2d	v1, v9, v0
	uzp1.4s	v6, v4, v1
	uzp1.8h	v5, v5, v6
	xtn.8b	v5, v5
	umaxv.8b	b5, v5
	fmov	w6, s5
	tbz	w6, #0, LBB0_47
; %bb.46:                               ; %guard_pass1155
                                        ;   in Loop: Header=BB0_2 Depth=1
	dup.2d	v5, x13
	ldp	q20, q25, [sp, #400]            ; 32-byte Folded Reload
	fmul.2d	v6, v20, v5
	fmul.2d	v7, v25, v5
	ldp	q18, q26, [sp, #368]            ; 32-byte Folded Reload
	fmul.2d	v16, v26, v5
	fmul.2d	v17, v9, v5
	and.16b	v17, v17, v1
	and.16b	v16, v16, v4
	and.16b	v7, v7, v3
	and.16b	v6, v6, v2
	ldr	q19, [sp, #352]                 ; 16-byte Folded Reload
	fmla.2d	v19, v5, v6
	fmla.2d	v18, v5, v7
	ldp	q24, q30, [sp, #256]            ; 32-byte Folded Reload
	fmla.2d	v24, v5, v16
	fmla.2d	v30, v5, v17
	bic.16b	v20, v20, v2
	bic.16b	v25, v25, v3
	stp	q20, q25, [sp, #400]            ; 32-byte Folded Spill
	bic.16b	v26, v26, v4
	str	q26, [sp, #384]                 ; 16-byte Folded Spill
	mov.16b	v25, v18
	mov.16b	v26, v19
	mov.16b	v28, v24
	mov.16b	v15, v30
	bic.16b	v9, v9, v1
	mov.16b	v29, v31
	mov.16b	v8, v27
	mov.16b	v17, v21
	mov.16b	v20, v22
	b	LBB0_48
LBB0_47:                                ;   in Loop: Header=BB0_2 Depth=1
	ldp	q24, q30, [sp, #256]            ; 32-byte Folded Reload
	ldp	q19, q18, [sp, #352]            ; 32-byte Folded Reload
LBB0_48:                                ; %guard_exit1196
                                        ;   in Loop: Header=BB0_2 Depth=1
	fcmgt.2d	v1, v19, v0
	fcmgt.2d	v2, v18, v0
	uzp1.4s	v5, v2, v1
	fcmgt.2d	v3, v24, v0
	fcmgt.2d	v4, v30, v0
	uzp1.4s	v6, v3, v4
	uzp1.8h	v5, v5, v6
	xtn.8b	v5, v5
	umaxv.8b	b5, v5
	fmov	w6, s5
	tbz	w6, #0, LBB0_50
; %bb.49:                               ; %guard_pass1235
                                        ;   in Loop: Header=BB0_2 Depth=1
	dup.2d	v5, x11
	fmul.2d	v6, v19, v5
	fmul.2d	v7, v18, v5
	fmul.2d	v16, v24, v5
	fmul.2d	v17, v30, v5
	and.16b	v17, v17, v4
	and.16b	v16, v16, v3
	and.16b	v7, v7, v2
	and.16b	v6, v6, v1
	fmla.2d	v10, v5, v6
	ldr	q6, [sp, #432]                  ; 16-byte Folded Reload
	fmla.2d	v6, v5, v7
	str	q6, [sp, #432]                  ; 16-byte Folded Spill
	fmla.2d	v11, v5, v16
	bic.16b	v26, v19, v1
	bic.16b	v25, v18, v2
	bic.16b	v28, v24, v3
	bic.16b	v15, v30, v4
	mov.16b	v18, v25
	mov.16b	v19, v26
	mov.16b	v24, v28
	mov.16b	v30, v15
	fmla.2d	v23, v5, v17
	mov.16b	v29, v31
	mov.16b	v8, v27
	mov.16b	v17, v21
	mov.16b	v20, v22
LBB0_50:                                ; %L1245
                                        ;   in Loop: Header=BB0_2 Depth=1
	fcmgt.2d	v1, v27, v0
	fcmgt.2d	v2, v31, v0
	uzp1.4s	v4, v2, v1
	fcmgt.2d	v3, v21, v0
	fcmgt.2d	v0, v22, v0
	uzp1.4s	v5, v3, v0
	uzp1.8h	v4, v4, v5
	xtn.8b	v4, v4
	umaxv.8b	b4, v4
	fmov	w6, s4
	tbz	w6, #0, LBB0_2
; %bb.51:                               ; %guard_pass1235.1
                                        ;   in Loop: Header=BB0_2 Depth=1
	dup.2d	v4, x11
	fmul.2d	v5, v27, v4
	fmul.2d	v6, v31, v4
	fmul.2d	v7, v21, v4
	fmul.2d	v16, v22, v4
	and.16b	v16, v16, v0
	and.16b	v7, v7, v3
	and.16b	v6, v6, v2
	and.16b	v5, v5, v1
	fmla.2d	v10, v4, v5
	ldr	q5, [sp, #432]                  ; 16-byte Folded Reload
	fmla.2d	v5, v4, v6
	str	q5, [sp, #432]                  ; 16-byte Folded Spill
	fmla.2d	v11, v4, v7
	bic.16b	v27, v27, v1
	bic.16b	v31, v31, v2
	bic.16b	v21, v21, v3
	bic.16b	v22, v22, v0
	mov.16b	v29, v31
	mov.16b	v8, v27
	mov.16b	v17, v21
	mov.16b	v20, v22
	fmla.2d	v23, v4, v16
	mov.16b	v25, v18
	mov.16b	v26, v19
	mov.16b	v28, v24
	mov.16b	v15, v30
	b	LBB0_2
LBB0_52:                                ; %L4
	cmp	x1, #1
	b.le	LBB0_59
; %bb.53:                               ; %L131
	ldr	x8, [x0]
	cmp	x1, #3
	b.ne	LBB0_61
; %bb.54:                               ; %L299
	ldr	d5, [x8]
	add	x9, x8, #8
	ldr	d6, [x8, #16]
	add	x10, x8, #24
	ldr	d7, [x8, #32]
	add	x8, x8, #40
	ld1.d	{ v6 }[1], [x10]
	ld1.d	{ v5 }[1], [x9]
	ld1.d	{ v7 }[1], [x8]
	movi.2d	v0, #0000000000000000
	fabs.2d	v1, v7
	fabs.2d	v3, v5
	fabs.2d	v4, v6
	mov	x8, #2305843009213693952        ; =0x2000000000000000
	dup.2d	v16, x8
	fcmge.2d	v2, v4, v16
	fcmge.2d	v17, v3, v16
	uzp1.4s	v17, v17, v2
	movi.2d	v2, #0000000000000000
	fcmge.2d	v18, v1, v16
	xtn.2s	v18, v18
	uzp1.8h	v17, v17, v18
	fcmeq.2d	v18, v6, #0.0
	fcmeq.2d	v19, v5, #0.0
	uzp1.4s	v18, v19, v18
	movi.2d	v19, #0xffffffffffffffff
	fcmeq.2d	v20, v7, #0.0
	xtn.2s	v20, v20
	mov.d	v20[1], v19[0]
	uzp1.8h	v18, v18, v20
	orr.16b	v18, v17, v18
	mov	x8, #6795931837702078464        ; =0x5e50000000000000
	dup.2d	v17, x8
	fcmge.2d	v20, v17, v4
	fcmge.2d	v21, v17, v3
	uzp1.4s	v20, v21, v20
	fcmge.2d	v21, v17, v1
	xtn.2s	v21, v21
	mov.d	v21[1], v19[0]
	uzp1.8h	v19, v20, v21
	and.16b	v18, v18, v19
	xtn.8b	v18, v18
	shl.8b	v18, v18, #7
	cmlt.8b	v18, v18, #0
	uminv.8b	b18, v18
	fmov	w8, s18
	tbnz	w8, #0, LBB0_98
; %bb.55:                               ; %L322
	fcmgt.2d	v2, v0, v17
	fcmgt.2d	v5, v1, v17
	fcmgt.2d	v6, v3, v17
	fcmgt.2d	v7, v4, v17
	fcmgt.2d	v17, v16, v0
	fcmgt.2d	v18, v16, v1
	fcmgt.2d	v19, v16, v3
	fcmgt.2d	v16, v16, v4
	orr.16b	v20, v7, v16
	orr.16b	v21, v6, v19
	orr.16b	v22, v5, v18
	orr.16b	v23, v2, v17
	bic.16b	v23, v0, v23
	bic.16b	v22, v1, v22
	bic.16b	v21, v3, v21
	bic.16b	v20, v4, v20
	mov	x8, #2184245819274690560        ; =0x1e50000000000000
	dup.2d	v24, x8
	fmul.2d	v25, v4, v24
	fmul.2d	v26, v3, v24
	fmul.2d	v27, v1, v24
	fmul.2d	v24, v0, v24
	and.16b	v24, v24, v2
	and.16b	v27, v27, v5
	and.16b	v26, v26, v6
	and.16b	v2, v25, v7
	mov	x8, #7025615418697973760        ; =0x6180000000000000
	dup.2d	v5, x8
	fmul.2d	v4, v4, v5
	fmul.2d	v3, v3, v5
	fmul.2d	v1, v1, v5
	fmul.2d	v0, v0, v5
	and.16b	v7, v0, v17
	and.16b	v1, v1, v18
	and.16b	v5, v3, v19
	and.16b	v3, v4, v16
	movi.2d	v0, #0000000000000000
	fmla.2d	v0, v3, v3
	movi.2d	v3, #0000000000000000
	fmla.2d	v3, v5, v5
	movi.2d	v5, #0000000000000000
	fmla.2d	v5, v1, v1
	movi.2d	v6, #0000000000000000
	fmla.2d	v6, v7, v7
	movi.2d	v1, #0000000000000000
	fmla.2d	v1, v20, v20
	movi.2d	v17, #0000000000000000
	fmla.2d	v17, v21, v21
	movi.2d	v18, #0000000000000000
	fmla.2d	v18, v22, v22
	movi.2d	v19, #0000000000000000
	fmla.2d	v19, v23, v23
	movi.2d	v4, #0000000000000000
	fmla.2d	v4, v2, v2
	movi.2d	v2, #0000000000000000
	fmla.2d	v2, v26, v26
	movi.2d	v7, #0000000000000000
	fmla.2d	v7, v27, v27
	movi.2d	v16, #0000000000000000
	fmla.2d	v16, v24, v24
	b	LBB0_99
LBB0_56:                                ; %L1268
	add	x9, x8, #3
	cmp	x9, x1
	b.gt	LBB0_70
; %bb.57:                               ; %L1272
	mov.16b	v14, v20
	mov.16b	v31, v17
	ldr	x9, [x0]
	add	x9, x9, x8, lsl #4
	ldp	q5, q4, [x9, #16]
	ldp	q7, q6, [x9, #-16]
	fabs.2d	v0, v7
	fabs.2d	v3, v6
	fabs.2d	v1, v5
	fabs.2d	v2, v4
	mov	x9, #2305843009213693952        ; =0x2000000000000000
	dup.2d	v16, x9
	fcmge.2d	v17, v2, v16
	fcmge.2d	v18, v1, v16
	uzp1.4s	v17, v18, v17
	fcmge.2d	v18, v3, v16
	fcmge.2d	v19, v0, v16
	uzp1.4s	v18, v19, v18
	uzp1.8h	v17, v18, v17
	fcmeq.2d	v18, v4, #0.0
	fcmeq.2d	v19, v5, #0.0
	uzp1.4s	v18, v19, v18
	fcmeq.2d	v19, v6, #0.0
	fcmeq.2d	v20, v7, #0.0
	uzp1.4s	v19, v20, v19
	uzp1.8h	v18, v19, v18
	orr.16b	v18, v17, v18
	mov	x9, #6795931837702078464        ; =0x5e50000000000000
	dup.2d	v17, x9
	fcmge.2d	v19, v17, v2
	fcmge.2d	v20, v17, v1
	uzp1.4s	v19, v20, v19
	fcmge.2d	v20, v17, v3
	fcmge.2d	v21, v17, v0
	uzp1.4s	v20, v21, v20
	uzp1.8h	v19, v20, v19
	and.16b	v18, v18, v19
	xtn.8b	v18, v18
	shl.8b	v18, v18, #7
	cmlt.8b	v18, v18, #0
	uminv.8b	b18, v18
	fmov	w9, s18
	tbnz	w9, #0, LBB0_69
; %bb.58:                               ; %guard_pass1250
	fcmgt.2d	v4, v2, v17
	fcmgt.2d	v5, v1, v17
	fcmgt.2d	v6, v0, v17
	fcmgt.2d	v7, v3, v17
	fcmgt.2d	v17, v16, v2
	fcmgt.2d	v18, v16, v1
	fcmgt.2d	v19, v16, v0
	fcmgt.2d	v16, v16, v3
	orr.16b	v20, v7, v16
	orr.16b	v21, v6, v19
	orr.16b	v22, v5, v18
	mov.16b	v24, v23
	orr.16b	v23, v4, v17
	bic.16b	v23, v2, v23
	bic.16b	v22, v1, v22
	bic.16b	v21, v0, v21
	bic.16b	v20, v3, v20
	fmla.2d	v26, v20, v20
	fmla.2d	v25, v21, v21
	fmla.2d	v28, v22, v22
	fmla.2d	v15, v23, v23
	mov	x9, #7025615418697973760        ; =0x6180000000000000
	dup.2d	v20, x9
	fmul.2d	v21, v3, v20
	fmul.2d	v22, v0, v20
	fmul.2d	v23, v1, v20
	fmul.2d	v20, v2, v20
	and.16b	v17, v20, v17
	and.16b	v18, v23, v18
	mov.16b	v23, v24
	and.16b	v19, v22, v19
	and.16b	v16, v21, v16
	ldr	q20, [sp, #400]                 ; 16-byte Folded Reload
	fmla.2d	v20, v16, v16
	ldr	q16, [sp, #416]                 ; 16-byte Folded Reload
	fmla.2d	v16, v19, v19
	stp	q20, q16, [sp, #400]            ; 32-byte Folded Spill
	ldr	q16, [sp, #384]                 ; 16-byte Folded Reload
	fmla.2d	v16, v18, v18
	str	q16, [sp, #384]                 ; 16-byte Folded Spill
	fmla.2d	v9, v17, v17
	mov	x9, #2184245819274690560        ; =0x1e50000000000000
	dup.2d	v16, x9
	fmul.2d	v3, v3, v16
	fmul.2d	v0, v0, v16
	fmul.2d	v1, v1, v16
	fmul.2d	v2, v2, v16
	and.16b	v2, v2, v4
	and.16b	v1, v1, v5
	and.16b	v0, v0, v6
	and.16b	v3, v3, v7
	fmla.2d	v10, v3, v3
	ldr	q3, [sp, #432]                  ; 16-byte Folded Reload
	fmla.2d	v3, v0, v0
	str	q3, [sp, #432]                  ; 16-byte Folded Spill
	fmla.2d	v11, v1, v1
	fmla.2d	v23, v2, v2
	mov.16b	v17, v31
	mov.16b	v20, v14
	b	LBB0_70
LBB0_59:                                ; %L6
	b.ne	LBB0_63
; %bb.60:                               ; %L12
	ldr	x8, [x0]
	ldr	q0, [x8]
	b	LBB0_67
LBB0_61:                                ; %L162
	ldp	q4, q3, [x8]
	fabs.2d	v0, v4
	mov	x8, #2305843009213693952        ; =0x2000000000000000
	dup.2d	v2, x8
	fabs.2d	v1, v3
	fcmge.2d	v5, v1, v2
	fcmge.2d	v6, v0, v2
	uzp1.4s	v5, v6, v5
	fcmeq.2d	v6, v3, #0.0
	fcmeq.2d	v7, v4, #0.0
	uzp1.4s	v6, v7, v6
	orr.16b	v6, v5, v6
	mov	x8, #6795931837702078464        ; =0x5e50000000000000
	dup.2d	v5, x8
	fcmge.2d	v7, v5, v1
	fcmge.2d	v16, v5, v0
	uzp1.4s	v7, v16, v7
	and.16b	v6, v6, v7
	xtn.4h	v6, v6
	uminv.4h	h6, v6
	fmov	w8, s6
	tbnz	w8, #0, LBB0_101
; %bb.62:                               ; %L185
	fcmgt.2d	v3, v0, v5
	fcmgt.2d	v4, v1, v5
	fcmgt.2d	v5, v2, v0
	fcmgt.2d	v6, v2, v1
	orr.16b	v2, v4, v6
	orr.16b	v7, v3, v5
	bic.16b	v7, v0, v7
	bic.16b	v16, v1, v2
	movi.2d	v2, #0000000000000000
	mov	x8, #2184245819274690560        ; =0x1e50000000000000
	dup.2d	v17, x8
	fmul.2d	v18, v1, v17
	fmul.2d	v17, v0, v17
	and.16b	v17, v17, v3
	and.16b	v18, v18, v4
	mov	x8, #7025615418697973760        ; =0x6180000000000000
	dup.2d	v3, x8
	fmul.2d	v1, v1, v3
	fmul.2d	v0, v0, v3
	and.16b	v4, v0, v5
	and.16b	v1, v1, v6
	movi.2d	v0, #0000000000000000
	fmla.2d	v0, v1, v1
	movi.2d	v3, #0000000000000000
	fmla.2d	v3, v4, v4
	movi.2d	v5, #0000000000000000
	fmla.2d	v5, v16, v16
	movi.2d	v1, #0000000000000000
	fmla.2d	v1, v7, v7
	movi.2d	v4, #0000000000000000
	fmla.2d	v4, v18, v18
	fmla.2d	v2, v17, v17
	b	LBB0_102
LBB0_63:                                ; %L22
	lsl	x8, x1, #1
	dup.2d	v0, x8
Lloh0:
	adrp	x8, lCPI0_0@PAGE
Lloh1:
	ldr	q1, [x8, lCPI0_0@PAGEOFF]
	cmgt.2d	v0, v0, v1
Lloh2:
	adrp	x8, lCPI0_1@PAGE
Lloh3:
	ldr	q1, [x8, lCPI0_1@PAGEOFF]
	and.16b	v0, v0, v1
	addp.2d	d0, v0
	fmov	x9, d0
	ldr	x8, [x0]
	movi.2d	v0, #0000000000000000
	tbz	w9, #0, LBB0_65
; %bb.64:                               ; %cond.load
	ldr	d0, [x8]
LBB0_65:                                ; %else
	tbz	w9, #1, LBB0_67
; %bb.66:                               ; %cond.load27
	add	x8, x8, #8
	ld1.d	{ v0 }[1], [x8]
LBB0_67:                                ; %L35
	mov	x8, #2305843009213693952        ; =0x2000000000000000
	dup.2d	v1, x8
	fabs.2d	v0, v0
	fcmge.2d	v3, v0, v1
	fcmeq.2d	v4, v0, #0.0
	mov	x8, #6795931837702078464        ; =0x5e50000000000000
	dup.2d	v2, x8
	orr.16b	v3, v3, v4
	fcmge.2d	v4, v2, v0
	and.16b	v3, v3, v4
	xtn.2s	v3, v3
	uminp.2s	v3, v3, v3
	fmov	w8, s3
	tbnz	w8, #0, LBB0_89
; %bb.68:                               ; %L58
	fcmgt.2d	v3, v0, v2
	fcmgt.2d	v1, v1, v0
	orr.16b	v2, v3, v1
	bic.16b	v4, v0, v2
	movi.2d	v2, #0000000000000000
	mov	x8, #2184245819274690560        ; =0x1e50000000000000
	dup.2d	v5, x8
	fmul.2d	v5, v0, v5
	and.16b	v3, v5, v3
	mov	x8, #7025615418697973760        ; =0x6180000000000000
	dup.2d	v5, x8
	fmul.2d	v0, v0, v5
	and.16b	v1, v0, v1
	movi.2d	v0, #0000000000000000
	fmla.2d	v0, v1, v1
	movi.2d	v1, #0000000000000000
	fmla.2d	v1, v4, v4
	fmla.2d	v2, v3, v3
	b	LBB0_90
LBB0_69:                                ; %guard_pass1245
	fmla.2d	v25, v7, v7
	fmla.2d	v26, v6, v6
	fmla.2d	v28, v5, v5
	fmla.2d	v15, v4, v4
	mov.16b	v17, v31
	mov.16b	v20, v14
LBB0_70:                                ; %pass437
	sub	x9, x1, x8
	add	x10, x9, #1
	add	x11, x9, #4
	cmp	x10, #0
	csinc	x9, x11, x9, lt
	and	x9, x9, #0xfffffffffffffffc
	add	x9, x9, x8
	subs	x8, x1, x9
	b.lt	LBB0_93
; %bb.71:                               ; %L1406
	lsl	x8, x8, #1
	add	x8, x8, #2
	dup.2d	v0, x8
Lloh4:
	adrp	x8, lCPI0_3@PAGE
Lloh5:
	ldr	q1, [x8, lCPI0_3@PAGEOFF]
	cmgt.2d	v1, v0, v1
Lloh6:
	adrp	x8, lCPI0_4@PAGE
Lloh7:
	ldr	q2, [x8, lCPI0_4@PAGEOFF]
	cmgt.2d	v2, v0, v2
	uzp1.4s	v1, v2, v1
Lloh8:
	adrp	x8, lCPI0_5@PAGE
Lloh9:
	ldr	q2, [x8, lCPI0_5@PAGEOFF]
	cmgt.2d	v2, v0, v2
Lloh10:
	adrp	x8, lCPI0_0@PAGE
Lloh11:
	ldr	q3, [x8, lCPI0_0@PAGEOFF]
	cmgt.2d	v0, v0, v3
	uzp1.4s	v0, v0, v2
	uzp1.8h	v0, v0, v1
Lloh12:
	adrp	x8, lCPI0_6@PAGE
Lloh13:
	ldr	q1, [x8, lCPI0_6@PAGEOFF]
	and.16b	v0, v0, v1
	addv.8h	h0, v0
	fmov	w10, s0
	and	w8, w10, #0xff
	ldr	x11, [x0]
	add	x9, x11, x9, lsl #4
	sub	x9, x9, #16
	tbz	w10, #0, LBB0_73
; %bb.72:                               ; %cond.load31
	ldr	d0, [x9]
	movi.2d	v1, #0000000000000000
	movi.2d	v2, #0000000000000000
	tbz	w8, #1, LBB0_75
	b	LBB0_74
LBB0_73:
	movi.2d	v0, #0000000000000000
	movi.2d	v1, #0000000000000000
	movi.2d	v2, #0000000000000000
	tbz	w8, #1, LBB0_75
LBB0_74:                                ; %cond.load34
	add	x10, x9, #8
	ld1.d	{ v0 }[1], [x10]
LBB0_75:                                ; %else35
	tbnz	w8, #2, LBB0_79
; %bb.76:                               ; %else38
	tbnz	w8, #3, LBB0_80
LBB0_77:                                ; %else41
	tbz	w8, #4, LBB0_81
LBB0_78:                                ; %cond.load43
	add	x10, x9, #32
	mov.16b	v3, v2
	ld1.d	{ v2 }[0], [x10]
	tbz	w8, #5, LBB0_83
	b	LBB0_82
LBB0_79:                                ; %cond.load37
	add	x10, x9, #16
	ld1.d	{ v1 }[0], [x10]
	tbz	w8, #3, LBB0_77
LBB0_80:                                ; %cond.load40
	add	x10, x9, #24
	ld1.d	{ v1 }[1], [x10]
	tbnz	w8, #4, LBB0_78
LBB0_81:
	mov.16b	v3, v2
	tbz	w8, #5, LBB0_83
LBB0_82:                                ; %cond.load46
	add	x10, x9, #40
	ld1.d	{ v2 }[1], [x10]
LBB0_83:                                ; %else47
	tbz	w8, #6, LBB0_85
; %bb.84:                               ; %cond.load49
	add	x10, x9, #48
	ld1.d	{ v3 }[0], [x10]
LBB0_85:                                ; %else50
	mov.16b	v14, v20
	mov.16b	v31, v17
	tbz	w8, #7, LBB0_87
; %bb.86:                               ; %cond.load52
	add	x8, x9, #56
	ld1.d	{ v3 }[1], [x8]
LBB0_87:                                ; %else53
	fabs.2d	v4, v3
	fabs.2d	v5, v2
	fabs.2d	v7, v1
	fabs.2d	v6, v0
	mov	x8, #2305843009213693952        ; =0x2000000000000000
	dup.2d	v16, x8
	fcmge.2d	v17, v6, v16
	fcmge.2d	v18, v7, v16
	uzp1.4s	v17, v17, v18
	fcmge.2d	v18, v5, v16
	fcmge.2d	v19, v4, v16
	uzp1.4s	v18, v18, v19
	uzp1.8h	v17, v17, v18
	fcmeq.2d	v18, v0, #0.0
	fcmeq.2d	v19, v1, #0.0
	uzp1.4s	v18, v18, v19
	fcmeq.2d	v19, v2, #0.0
	fcmeq.2d	v20, v3, #0.0
	uzp1.4s	v19, v19, v20
	uzp1.8h	v18, v18, v19
	orr.16b	v18, v17, v18
	mov	x8, #6795931837702078464        ; =0x5e50000000000000
	dup.2d	v17, x8
	fcmge.2d	v19, v17, v6
	fcmge.2d	v20, v17, v7
	uzp1.4s	v19, v19, v20
	fcmge.2d	v20, v17, v5
	fcmge.2d	v21, v17, v4
	uzp1.4s	v20, v20, v21
	uzp1.8h	v19, v19, v20
	and.16b	v18, v18, v19
	xtn.8b	v18, v18
	shl.8b	v18, v18, #7
	cmlt.8b	v18, v18, #0
	uminv.8b	b18, v18
	fmov	w8, s18
	tbnz	w8, #0, LBB0_92
; %bb.88:                               ; %guard_pass1290
	fcmgt.2d	v0, v4, v17
	fcmgt.2d	v1, v5, v17
	fcmgt.2d	v2, v6, v17
	fcmgt.2d	v3, v7, v17
	fcmgt.2d	v17, v16, v4
	fcmgt.2d	v18, v16, v5
	fcmgt.2d	v19, v16, v6
	fcmgt.2d	v16, v16, v7
	orr.16b	v20, v3, v16
	orr.16b	v21, v2, v19
	orr.16b	v22, v1, v18
	mov.16b	v24, v23
	orr.16b	v23, v0, v17
	bic.16b	v23, v4, v23
	bic.16b	v22, v5, v22
	bic.16b	v21, v6, v21
	bic.16b	v20, v7, v20
	fmla.2d	v26, v20, v20
	fmla.2d	v25, v21, v21
	fmla.2d	v28, v22, v22
	fmla.2d	v15, v23, v23
	mov	x8, #7025615418697973760        ; =0x6180000000000000
	dup.2d	v20, x8
	fmul.2d	v21, v7, v20
	fmul.2d	v22, v6, v20
	fmul.2d	v23, v5, v20
	fmul.2d	v20, v4, v20
	and.16b	v17, v20, v17
	and.16b	v18, v23, v18
	mov.16b	v23, v24
	and.16b	v19, v22, v19
	and.16b	v16, v21, v16
	ldr	q20, [sp, #400]                 ; 16-byte Folded Reload
	fmla.2d	v20, v16, v16
	ldr	q16, [sp, #416]                 ; 16-byte Folded Reload
	fmla.2d	v16, v19, v19
	stp	q20, q16, [sp, #400]            ; 32-byte Folded Spill
	ldr	q16, [sp, #384]                 ; 16-byte Folded Reload
	fmla.2d	v16, v18, v18
	str	q16, [sp, #384]                 ; 16-byte Folded Spill
	fmla.2d	v9, v17, v17
	mov	x8, #2184245819274690560        ; =0x1e50000000000000
	dup.2d	v16, x8
	fmul.2d	v7, v7, v16
	fmul.2d	v6, v6, v16
	fmul.2d	v5, v5, v16
	fmul.2d	v4, v4, v16
	and.16b	v0, v4, v0
	and.16b	v1, v5, v1
	and.16b	v2, v6, v2
	and.16b	v3, v7, v3
	fmla.2d	v10, v3, v3
	ldr	q3, [sp, #432]                  ; 16-byte Folded Reload
	fmla.2d	v3, v2, v2
	str	q3, [sp, #432]                  ; 16-byte Folded Spill
	fmla.2d	v11, v1, v1
	fmla.2d	v23, v0, v0
	mov.16b	v17, v31
	mov.16b	v20, v14
	b	LBB0_93
LBB0_89:                                ; %L56
	movi.2d	v2, #0000000000000000
	movi.2d	v1, #0000000000000000
	fmla.2d	v1, v0, v0
	movi.2d	v0, #0000000000000000
LBB0_90:                                ; %L79
	faddp.2d	d1, v1
	fcmeq.2d	v3, v0, #0.0
	mvn.16b	v3, v3
	fcmeq.2d	v4, v2, #0.0
	orn.16b	v3, v3, v4
	xtn.2s	v3, v3
	umaxp.2s	v3, v3, v3
	fmov	w8, s3
	tbz	w8, #0, LBB0_97
; %bb.91:                               ; %L106
	str	x1, [sp, #568]
	faddp.2d	d0, v0
	faddp.2d	d2, v2
	mov	x8, #7025615418697973760        ; =0x6180000000000000
	fmov	d3, x8
	mov	x8, #2184245819274690560        ; =0x1e50000000000000
	fmov	d4, x8
	add	x0, sp, #568
	bl	_j_nrm2_combine_5430
	b	LBB0_108
LBB0_92:                                ; %guard_pass1285
	fmla.2d	v25, v0, v0
	fmla.2d	v26, v1, v1
	fmla.2d	v28, v2, v2
	fmla.2d	v15, v3, v3
	mov.16b	v17, v31
	mov.16b	v20, v14
LBB0_93:                                ; %L1464
	fadd.2d	v0, v8, v26
	fadd.2d	v1, v20, v15
	fadd.2d	v2, v29, v25
	fadd.2d	v3, v17, v28
	fadd.2d	v2, v2, v3
	fadd.2d	v0, v0, v1
	fadd.2d	v0, v2, v0
	faddp.2d	d1, v0
	ldp	q2, q0, [sp, #400]              ; 32-byte Folded Reload
	fcmeq.2d	v0, v0, #0.0
	fcmeq.2d	v2, v2, #0.0
	uzp1.4s	v0, v0, v2
	ldr	q2, [sp, #384]                  ; 16-byte Folded Reload
	fcmeq.2d	v2, v2, #0.0
	fcmeq.2d	v3, v9, #0.0
	uzp1.4s	v2, v2, v3
	uzp1.8h	v0, v0, v2
	mvn.16b	v0, v0
	ldr	q2, [sp, #432]                  ; 16-byte Folded Reload
	fcmeq.2d	v2, v2, #0.0
	fcmeq.2d	v3, v10, #0.0
	uzp1.4s	v2, v2, v3
	fcmeq.2d	v3, v11, #0.0
	fcmeq.2d	v4, v23, #0.0
	uzp1.4s	v3, v3, v4
	uzp1.8h	v2, v2, v3
	orn.16b	v0, v0, v2
	xtn.8b	v0, v0
	shl.8b	v0, v0, #7
	cmlt.8b	v0, v0, #0
	umaxv.8b	b0, v0
	fmov	w8, s0
	tbnz	w8, #0, LBB0_96
; %bb.94:                               ; %L1502
	fcmp	d1, #0.0
	b.mi	LBB0_109
; %bb.95:                               ; %L1506
	fsqrt	d0, d1
	b	LBB0_108
LBB0_96:                                ; %L1509
	str	x1, [sp, #544]
	ldr	q0, [sp, #416]                  ; 16-byte Folded Reload
	ldp	q3, q2, [sp, #384]              ; 32-byte Folded Reload
	fadd.2d	v0, v0, v3
	fadd.2d	v2, v2, v9
	fadd.2d	v0, v0, v2
	faddp.2d	d0, v0
	ldr	q2, [sp, #432]                  ; 16-byte Folded Reload
	fadd.2d	v2, v2, v11
	fadd.2d	v3, v10, v23
	fadd.2d	v2, v2, v3
	faddp.2d	d2, v2
	mov	x8, #7025615418697973760        ; =0x6180000000000000
	fmov	d3, x8
	mov	x8, #2184245819274690560        ; =0x1e50000000000000
	fmov	d4, x8
	add	x0, sp, #544
	bl	_j_nrm2_combine_5786
	b	LBB0_108
LBB0_97:                                ; %L103
	fsqrt	d0, d1
	b	LBB0_108
LBB0_98:                                ; %L320
	movi.2d	v17, #0000000000000000
	fmla.2d	v17, v5, v5
	movi.2d	v1, #0000000000000000
	fmla.2d	v1, v6, v6
	movi.2d	v18, #0000000000000000
	fmla.2d	v18, v7, v7
	movi.2d	v19, #0000000000000000
	fmla.2d	v19, v0, v0
	movi.2d	v4, #0000000000000000
	movi.2d	v7, #0000000000000000
	movi.2d	v16, #0000000000000000
	movi.2d	v3, #0000000000000000
	movi.2d	v5, #0000000000000000
	movi.2d	v6, #0000000000000000
LBB0_99:                                ; %L343
	fadd.2d	v17, v17, v18
	fadd.2d	v1, v1, v19
	fadd.2d	v1, v17, v1
	faddp.2d	d1, v1
	fcmeq.2d	v17, v3, #0.0
	fcmeq.2d	v18, v0, #0.0
	uzp1.4s	v17, v17, v18
	fcmeq.2d	v18, v5, #0.0
	fcmeq.2d	v19, v6, #0.0
	uzp1.4s	v18, v18, v19
	uzp1.8h	v17, v17, v18
	mvn.16b	v17, v17
	fcmeq.2d	v18, v2, #0.0
	fcmeq.2d	v19, v4, #0.0
	uzp1.4s	v18, v18, v19
	fcmeq.2d	v19, v7, #0.0
	fcmeq.2d	v20, v16, #0.0
	uzp1.4s	v19, v19, v20
	uzp1.8h	v18, v18, v19
	orn.16b	v17, v17, v18
	xtn.8b	v17, v17
	shl.8b	v17, v17, #7
	cmlt.8b	v17, v17, #0
	umaxv.8b	b17, v17
	fmov	w8, s17
	tbz	w8, #0, LBB0_104
; %bb.100:                              ; %L378
	mov	w8, #3                          ; =0x3
	str	x8, [sp, #552]
	fadd.2d	v3, v3, v5
	fadd.2d	v0, v0, v6
	fadd.2d	v0, v3, v0
	faddp.2d	d0, v0
	fadd.2d	v2, v2, v7
	fadd.2d	v3, v4, v16
	fadd.2d	v2, v2, v3
	faddp.2d	d2, v2
	mov	x8, #7025615418697973760        ; =0x6180000000000000
	fmov	d3, x8
	mov	x8, #2184245819274690560        ; =0x1e50000000000000
	fmov	d4, x8
	add	x0, sp, #552
	bl	_j_nrm2_combine_5430
	b	LBB0_108
LBB0_101:                               ; %L183
	movi.2d	v2, #0000000000000000
	movi.2d	v1, #0000000000000000
	fmla.2d	v1, v4, v4
	movi.2d	v5, #0000000000000000
	fmla.2d	v5, v3, v3
	movi.2d	v4, #0000000000000000
	movi.2d	v3, #0000000000000000
	movi.2d	v0, #0000000000000000
LBB0_102:                               ; %L206
	fadd.2d	v1, v1, v5
	faddp.2d	d1, v1
	fcmeq.2d	v5, v3, #0.0
	fcmeq.2d	v6, v0, #0.0
	uzp1.4s	v5, v5, v6
	mvn.16b	v5, v5
	fcmeq.2d	v6, v2, #0.0
	fcmeq.2d	v7, v4, #0.0
	uzp1.4s	v6, v6, v7
	orn.16b	v5, v5, v6
	xtn.4h	v5, v5
	umaxv.4h	h5, v5
	fmov	w8, s5
	tbz	w8, #0, LBB0_106
; %bb.103:                              ; %L237
	str	x1, [sp, #560]
	fadd.2d	v0, v3, v0
	faddp.2d	d0, v0
	fadd.2d	v2, v2, v4
	faddp.2d	d2, v2
	mov	x8, #7025615418697973760        ; =0x6180000000000000
	fmov	d3, x8
	mov	x8, #2184245819274690560        ; =0x1e50000000000000
	fmov	d4, x8
	add	x0, sp, #560
	bl	_j_nrm2_combine_5430
	b	LBB0_108
LBB0_104:                               ; %L371
	fcmp	d1, #0.0
	b.mi	LBB0_110
; %bb.105:                              ; %L375
	fsqrt	d0, d1
	b	LBB0_108
LBB0_106:                               ; %L230
	fcmp	d1, #0.0
	b.mi	LBB0_111
; %bb.107:                              ; %L234
	fsqrt	d0, d1
LBB0_108:                               ; %common.ret
	add	sp, sp, #576
	ldp	x29, x30, [sp, #112]            ; 16-byte Folded Reload
	ldp	x20, x19, [sp, #96]             ; 16-byte Folded Reload
	ldp	x22, x21, [sp, #80]             ; 16-byte Folded Reload
	ldp	x24, x23, [sp, #64]             ; 16-byte Folded Reload
	ldp	d9, d8, [sp, #48]               ; 16-byte Folded Reload
	ldp	d11, d10, [sp, #32]             ; 16-byte Folded Reload
	ldp	d13, d12, [sp, #16]             ; 16-byte Folded Reload
	ldp	d15, d14, [sp], #128            ; 16-byte Folded Reload
	ret
LBB0_109:                               ; %L1504
Lloh14:
	adrp	x0, "l_jl_sym#sqrt#5435.jit"@PAGE
Lloh15:
	add	x0, x0, "l_jl_sym#sqrt#5435.jit"@PAGEOFF
	fmov	d0, d1
	bl	_j_throw_complex_domainerror_5434
LBB0_110:                               ; %L373
Lloh16:
	adrp	x0, "l_jl_sym#sqrt#5435.jit"@PAGE
Lloh17:
	add	x0, x0, "l_jl_sym#sqrt#5435.jit"@PAGEOFF
	fmov	d0, d1
	bl	_j_throw_complex_domainerror_5434
LBB0_111:                               ; %L232
Lloh18:
	adrp	x0, "l_jl_sym#sqrt#5435.jit"@PAGE
Lloh19:
	add	x0, x0, "l_jl_sym#sqrt#5435.jit"@PAGEOFF
	fmov	d0, d1
	bl	_j_throw_complex_domainerror_5434
	.loh AdrpLdr	Lloh2, Lloh3
	.loh AdrpAdrp	Lloh0, Lloh2
	.loh AdrpLdr	Lloh0, Lloh1
	.loh AdrpLdr	Lloh12, Lloh13
	.loh AdrpAdrp	Lloh10, Lloh12
	.loh AdrpLdr	Lloh10, Lloh11
	.loh AdrpAdrp	Lloh8, Lloh10
	.loh AdrpLdr	Lloh8, Lloh9
	.loh AdrpAdrp	Lloh6, Lloh8
	.loh AdrpLdr	Lloh6, Lloh7
	.loh AdrpAdrp	Lloh4, Lloh6
	.loh AdrpLdr	Lloh4, Lloh5
	.loh AdrpAdd	Lloh14, Lloh15
	.loh AdrpAdd	Lloh16, Lloh17
	.loh AdrpAdd	Lloh18, Lloh19
                                        ; -- End function
	.section	__DATA,__const
	.p2align	3, 0x0                          ; @"+Core.Float64#5399"
"l_+Core.Float64#5399":
	.quad	"l_+Core.Float64#5399.jit"

.set "l_jl_sym#sqrt#5435.jit", 4364996256
.set "l_+Core.Tuple#5719.jit", 4562141392
.set "l_+Core.Float64#5399.jit", 4824572480
.subsections_via_symbols
