	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.section	__TEXT,__literal8,8byte_literals
	.p2align	3, 0x0                          ; -- Begin function julia_vnrm2_4442
lCPI0_0:
	.byte	1                               ; 0x1
	.byte	2                               ; 0x2
	.byte	4                               ; 0x4
	.byte	8                               ; 0x8
	.byte	16                              ; 0x10
	.byte	32                              ; 0x20
	.byte	64                              ; 0x40
	.byte	128                             ; 0x80
	.section	__TEXT,__literal16,16byte_literals
	.p2align	4, 0x0
lCPI0_1:
	.quad	6                               ; 0x6
	.quad	7                               ; 0x7
lCPI0_2:
	.quad	4                               ; 0x4
	.quad	5                               ; 0x5
lCPI0_3:
	.quad	2                               ; 0x2
	.quad	3                               ; 0x3
lCPI0_4:
	.quad	0                               ; 0x0
	.quad	1                               ; 0x1
lCPI0_5:
	.short	1                               ; 0x1
	.short	2                               ; 0x2
	.short	4                               ; 0x4
	.short	8                               ; 0x8
	.short	16                              ; 0x10
	.short	32                              ; 0x20
	.short	64                              ; 0x40
	.short	128                             ; 0x80
	.section	__TEXT,__text,regular,pure_instructions
	.globl	_julia_vnrm2_4442
	.p2align	2
_julia_vnrm2_4442:                      ; @julia_vnrm2_4442
; Function Signature: vnrm2(Base.Val{8}, Base.Val{2}, AfterClassification.InnerBLAS.UnitStride, Array{Float64, 1}, Int64)
; %bb.0:                                ; %top
	;DEBUG_VALUE: vnrm2:x <- [$x0+0]
	;DEBUG_VALUE: vnrm2:n <- $x1
	;DEBUG_VALUE: vnrm2:n <- $x1
	stp	d15, d14, [sp, #-160]!          ; 16-byte Folded Spill
	stp	d13, d12, [sp, #16]             ; 16-byte Folded Spill
	stp	d11, d10, [sp, #32]             ; 16-byte Folded Spill
	stp	d9, d8, [sp, #48]               ; 16-byte Folded Spill
	stp	x28, x27, [sp, #64]             ; 16-byte Folded Spill
	stp	x26, x25, [sp, #80]             ; 16-byte Folded Spill
	stp	x24, x23, [sp, #96]             ; 16-byte Folded Spill
	stp	x22, x21, [sp, #112]            ; 16-byte Folded Spill
	stp	x20, x19, [sp, #128]            ; 16-byte Folded Spill
	stp	x29, x30, [sp, #144]            ; 16-byte Folded Spill
	sub	sp, sp, #800
	mov	x20, x0
	;DEBUG_VALUE: vnrm2:x <- [$x20+0]
	cmp	x1, #1
	b.ne	LBB0_2
; %bb.1:                                ; %L18
	ldr	x8, [x20]
	ldr	d0, [x8]
	fabs	d0, d0
	b	LBB0_77
LBB0_2:                                 ; %L39.preheader
	mov	w8, #0                          ; =0x0
	mov	w23, #0                         ; =0x0
	movi.2d	v0, #0000000000000000
	stp	q0, q0, [sp, #608]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #576]              ; 32-byte Folded Spill
	mov	w25, #1                         ; =0x1
	stp	q0, q0, [sp, #640]              ; 32-byte Folded Spill
	mov	x26, #2184245819274690560       ; =0x1e50000000000000
	movi.2d	v13, #0000000000000000
	movi.2d	v9, #0000000000000000
	movi.2d	v11, #0000000000000000
	mov	x13, #2305843009213693952       ; =0x2000000000000000
	movi.2d	v12, #0000000000000000
	mov	x14, #6795931837702078464       ; =0x5e50000000000000
	movi.2d	v22, #0000000000000000
	adrp	x24, lCPI0_0@PAGE
	movi.2d	v21, #0000000000000000
	mov	x16, #7025615418697973760       ; =0x6180000000000000
	movi.2d	v23, #0000000000000000
	mov	x19, #9223372036854775807       ; =0x7fffffffffffffff
	movi.2d	v24, #0000000000000000
	mov	x28, #-6917529027641081857      ; =0x9fffffffffffffff
	movi.2d	v25, #0000000000000000
	movi.2d	v26, #0000000000000000
	movi.2d	v31, #0000000000000000
	movi.2d	v7, #0000000000000000
	movi.2d	v17, #0000000000000000
	movi.2d	v19, #0000000000000000
	movi.2d	v27, #0000000000000000
	movi.2d	v28, #0000000000000000
	movi.2d	v29, #0000000000000000
	movi.2d	v30, #0000000000000000
	str	x1, [sp, #8]                    ; 8-byte Folded Spill
LBB0_3:                                 ; %L39
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_6 Depth 2
                                        ;       Child Loop BB0_9 Depth 3
                                        ;         Child Loop BB0_18 Depth 4
                                        ;         Child Loop BB0_14 Depth 4
                                        ;       Child Loop BB0_25 Depth 3
                                        ;       Child Loop BB0_34 Depth 3
	add	x9, x25, #15
	cmp	x9, x1
	b.gt	LBB0_49
; %bb.4:                                ; %guard_exit482
                                        ;   in Loop: Header=BB0_3 Depth=1
	mov	x11, #140737488355327           ; =0x7fffffffffff
	add	x9, x25, x11
	sub	x10, x1, x25
	cmp	x10, x11
	csel	x27, x9, x1, gt
	b	LBB0_6
LBB0_5:                                 ; %guard_pass791
                                        ;   in Loop: Header=BB0_6 Depth=2
	mov	x8, #4503599627370496           ; =0x10000000000000
	dup.2d	v0, x8
	ldr	q12, [sp, #672]                 ; 16-byte Folded Reload
	fcmgt.2d	v1, v0, v12
	fcmgt.2d	v2, v0, v11
	uzp1.4s	v1, v2, v1
	fcmgt.2d	v2, v0, v22
	fcmgt.2d	v3, v0, v21
	uzp1.4s	v2, v2, v3
	uzp1.8h	v1, v1, v2
	fcmgt.2d	v2, v0, v24
	fcmgt.2d	v3, v0, v23
	uzp1.4s	v2, v3, v2
	fcmgt.2d	v3, v0, v25
	fcmgt.2d	v0, v0, v26
	uzp1.4s	v0, v3, v0
	uzp1.8h	v0, v2, v0
	orr.16b	v0, v0, v1
	xtn.8b	v0, v0
	shl.8b	v0, v0, #7
	cmlt.8b	v0, v0, #0
	umaxv.8b	b0, v0
	fmov	w8, s0
	and	w8, w8, #0x1
LBB0_6:                                 ; %L72.outer
                                        ;   Parent Loop BB0_3 Depth=1
                                        ; =>  This Loop Header: Depth=2
                                        ;       Child Loop BB0_9 Depth 3
                                        ;         Child Loop BB0_18 Depth 4
                                        ;         Child Loop BB0_14 Depth 4
                                        ;       Child Loop BB0_25 Depth 3
                                        ;       Child Loop BB0_34 Depth 3
	mov.16b	v10, v7
	stp	q19, q17, [sp, #480]            ; 32-byte Folded Spill
	mov.16b	v15, v21
	str	q23, [sp, #704]                 ; 16-byte Folded Spill
	mov.16b	v8, v25
	mov	x21, x25
	mov	x9, x23
	stp	q9, q13, [sp, #448]             ; 32-byte Folded Spill
	b	LBB0_9
LBB0_7:                                 ;   in Loop: Header=BB0_9 Depth=3
	str	q23, [sp, #704]                 ; 16-byte Folded Spill
	movi.2d	v0, #0000000000000000
	mov.16b	v13, v24
	mov.16b	v8, v25
	mov.16b	v14, v26
	ldr	q12, [sp, #672]                 ; 16-byte Folded Reload
	mov.16b	v9, v22
	mov.16b	v15, v21
	movi.2d	v2, #0000000000000000
	mov.16b	v10, v7
	movi.2d	v3, #0000000000000000
	mov.16b	v21, v17
	movi.2d	v4, #0000000000000000
	mov.16b	v22, v19
	movi.2d	v1, #0000000000000000
	movi.2d	v5, #0000000000000000
	movi.2d	v6, #0000000000000000
	movi.2d	v7, #0000000000000000
	mov	x21, x25
LBB0_8:                                 ; %L182
                                        ;   in Loop: Header=BB0_9 Depth=3
	stp	q22, q21, [sp, #480]            ; 32-byte Folded Spill
	mov	w8, #0                          ; =0x0
	ldr	q16, [sp, #560]                 ; 16-byte Folded Reload
	fcmge.2d	v5, v16, v5
	fcmge.2d	v1, v16, v1
	uzp1.4s	v1, v1, v5
	fcmge.2d	v5, v16, v6
	fcmge.2d	v6, v16, v7
	uzp1.4s	v5, v5, v6
	uzp1.8h	v1, v1, v5
	mvn.16b	v1, v1
	cmeq.2d	v0, v0, #0
	cmeq.2d	v2, v2, #0
	uzp1.4s	v0, v0, v2
	cmeq.2d	v2, v3, #0
	cmeq.2d	v3, v4, #0
	uzp1.4s	v2, v2, v3
	uzp1.8h	v0, v0, v2
	orn.16b	v0, v1, v0
	xtn.8b	v0, v0
	shl.8b	v0, v0, #7
	cmlt.8b	v0, v0, #0
	umaxv.8b	b0, v0
	fmov	w10, s0
	mov	w9, #1                          ; =0x1
	mov.16b	v24, v13
	mov.16b	v26, v14
	mov.16b	v22, v9
	ldp	q9, q13, [sp, #448]             ; 32-byte Folded Reload
	tbnz	w10, #0, LBB0_22
LBB0_9:                                 ; %L72
                                        ;   Parent Loop BB0_3 Depth=1
                                        ;     Parent Loop BB0_6 Depth=2
                                        ; =>    This Loop Header: Depth=3
                                        ;         Child Loop BB0_18 Depth 4
                                        ;         Child Loop BB0_14 Depth 4
	mov	x23, x9
	mov	x25, x21
	mov.16b	v25, v8
	ldr	q23, [sp, #704]                 ; 16-byte Folded Reload
	mov.16b	v21, v15
	str	q12, [sp, #672]                 ; 16-byte Folded Spill
	ldp	q19, q17, [sp, #480]            ; 32-byte Folded Reload
	mov.16b	v7, v10
	add	x9, x21, #15
	cmp	x9, x27
	b.gt	LBB0_42
; %bb.10:                               ; %L96
                                        ;   in Loop: Header=BB0_9 Depth=3
	add	x10, x25, #255
	cmp	x10, x27
	csel	x22, x10, x27, lt
	dup.2d	v1, x13
	dup.2d	v0, x14
	stp	q1, q0, [sp, #544]              ; 32-byte Folded Spill
	dup.2d	v1, x26
	dup.2d	v0, x16
	stp	q1, q0, [sp, #512]              ; 32-byte Folded Spill
	tbnz	w8, #0, LBB0_31
; %bb.11:                               ; %L102
                                        ;   in Loop: Header=BB0_9 Depth=3
	stp	q24, q23, [sp, #416]            ; 32-byte Folded Spill
	stp	q26, q25, [sp, #384]            ; 32-byte Folded Spill
	stp	q28, q27, [sp, #352]            ; 32-byte Folded Spill
	stp	q30, q29, [sp, #320]            ; 32-byte Folded Spill
	stp	q21, q31, [sp, #288]            ; 32-byte Folded Spill
	stp	q11, q22, [sp, #256]            ; 32-byte Folded Spill
	stp	q17, q7, [sp, #224]             ; 32-byte Folded Spill
	str	q19, [sp, #208]                 ; 16-byte Folded Spill
	cmp	x9, x22
	tbz	w23, #0, LBB0_15
; %bb.12:                               ; %guard_exit512
                                        ;   in Loop: Header=BB0_9 Depth=3
	b.gt	LBB0_7
; %bb.13:                               ; %guard_exit517.preheader
                                        ;   in Loop: Header=BB0_9 Depth=3
	ldr	x8, [x20]
	add	x8, x8, x25, lsl #3
	add	x8, x8, #56
	movi.2d	v1, #0000000000000000
	str	q23, [sp, #704]                 ; 16-byte Folded Spill
	mov.16b	v13, v24
	mov.16b	v8, v25
	movi.2d	v5, #0000000000000000
	mov.16b	v14, v26
	ldr	q12, [sp, #672]                 ; 16-byte Folded Reload
	mov.16b	v9, v22
	mov.16b	v15, v21
	mov	x9, x25
	movi.2d	v6, #0000000000000000
	movi.2d	v7, #0000000000000000
	movi.2d	v0, #0000000000000000
	movi.2d	v2, #0000000000000000
	movi.2d	v3, #0000000000000000
	movi.2d	v4, #0000000000000000
LBB0_14:                                ; %guard_exit517
                                        ;   Parent Loop BB0_3 Depth=1
                                        ;     Parent Loop BB0_6 Depth=2
                                        ;       Parent Loop BB0_9 Depth=3
                                        ; =>      This Inner Loop Header: Depth=4
	ldp	q17, q16, [x8, #-64]
	fabs.2d	v18, v17
	fabs.2d	v19, v16
	ldp	q21, q20, [x8, #-32]
	fabs.2d	v22, v21
	fabs.2d	v23, v20
	ldp	q25, q24, [x8]
	fabs.2d	v26, v25
	fabs.2d	v27, v24
	ldp	q29, q28, [x8, #32]
	fabs.2d	v30, v29
	fabs.2d	v31, v28
	fmla.2d	v12, v16, v16
	fmla.2d	v11, v17, v17
	fmla.2d	v9, v21, v21
	fmla.2d	v15, v20, v20
	fmla.2d	v13, v24, v24
	mov.16b	v10, v15
	ldr	q15, [sp, #704]                 ; 16-byte Folded Reload
	fmla.2d	v15, v25, v25
	fmla.2d	v8, v29, v29
	fmla.2d	v14, v28, v28
	facgt.2d	v17, v17, v25
	facgt.2d	v16, v16, v24
	facgt.2d	v21, v21, v29
	facgt.2d	v20, v20, v28
	bsl.16b	v20, v23, v31
	bsl.16b	v21, v22, v30
	bsl.16b	v16, v19, v27
	bsl.16b	v17, v18, v26
	fcmgt.2d	v24, v1, v17
	fcmgt.2d	v25, v5, v16
	fcmgt.2d	v28, v6, v21
	fcmgt.2d	v29, v7, v20
	bif.16b	v7, v20, v29
	bif.16b	v6, v21, v28
	bif.16b	v5, v16, v25
	bif.16b	v1, v17, v24
	dup.2d	v16, x19
	add.2d	v17, v18, v16
	add.2d	v18, v19, v16
	add.2d	v19, v22, v16
	add.2d	v20, v23, v16
	dup.2d	v21, x28
	cmgt.2d	v20, v21, v20
	cmgt.2d	v19, v21, v19
	cmgt.2d	v18, v21, v18
	cmgt.2d	v17, v21, v17
	add.2d	v22, v26, v16
	add.2d	v23, v27, v16
	add.2d	v24, v30, v16
	add.2d	v16, v31, v16
	cmgt.2d	v16, v21, v16
	cmgt.2d	v24, v21, v24
	cmgt.2d	v23, v21, v23
	add	x21, x9, #16
	add	x10, x9, #31
	cmgt.2d	v21, v21, v22
	add	x8, x8, #128
	orr.16b	v17, v21, v17
	str	q15, [sp, #704]                 ; 16-byte Folded Spill
	mov.16b	v31, v15
	mov.16b	v15, v10
	orr.16b	v18, v23, v18
	mov.16b	v10, v13
	mov.16b	v21, v8
	orr.16b	v19, v24, v19
	mov.16b	v22, v14
	orr.16b	v16, v16, v20
	mov.16b	v27, v11
	orr.16b	v4, v4, v16
	mov.16b	v28, v12
	mov.16b	v29, v9
	orr.16b	v3, v3, v19
	mov.16b	v30, v15
	orr.16b	v2, v2, v18
	mov	x9, x21
	orr.16b	v0, v0, v17
	cmp	x10, x22
	b.le	LBB0_14
	b	LBB0_8
LBB0_15:                                ; %guard_exit872
                                        ;   in Loop: Header=BB0_9 Depth=3
	b.le	LBB0_17
; %bb.16:                               ;   in Loop: Header=BB0_9 Depth=3
	str	q23, [sp, #704]                 ; 16-byte Folded Spill
	mov.16b	v8, v25
	mov	x8, #9218868437227405312        ; =0x7ff0000000000000
	dup.2d	v0, x8
	ldr	q12, [sp, #672]                 ; 16-byte Folded Reload
	movi.2d	v1, #0000000000000000
	mov.16b	v15, v21
	mov.16b	v10, v7
	mov.16b	v20, v17
	mov.16b	v3, v0
	mov.16b	v2, v0
	mov.16b	v4, v0
	movi.2d	v6, #0000000000000000
	movi.2d	v5, #0000000000000000
	movi.2d	v7, #0000000000000000
	mov	x21, x25
	b	LBB0_19
LBB0_17:                                ; %guard_exit877.preheader
                                        ;   in Loop: Header=BB0_9 Depth=3
	ldr	x8, [x20]
	add	x8, x8, x25, lsl #3
	add	x8, x8, #56
	mov	x9, #9218868437227405312        ; =0x7ff0000000000000
	dup.2d	v0, x9
	movi.2d	v1, #0000000000000000
	str	q23, [sp, #704]                 ; 16-byte Folded Spill
	mov.16b	v8, v25
	ldr	q12, [sp, #672]                 ; 16-byte Folded Reload
	mov.16b	v15, v21
	mov	x9, x25
	movi.2d	v6, #0000000000000000
	movi.2d	v5, #0000000000000000
	movi.2d	v7, #0000000000000000
	mov.16b	v3, v0
	mov.16b	v2, v0
	mov.16b	v4, v0
LBB0_18:                                ; %guard_exit877
                                        ;   Parent Loop BB0_3 Depth=1
                                        ;     Parent Loop BB0_6 Depth=2
                                        ;       Parent Loop BB0_9 Depth=3
                                        ; =>      This Inner Loop Header: Depth=4
	str	q15, [sp, #688]                 ; 16-byte Folded Spill
	ldp	q19, q17, [x8, #-64]
	fabs.2d	v20, v19
	fabs.2d	v21, v17
	ldp	q18, q16, [x8, #-32]
	mov.16b	v15, v22
	fabs.2d	v22, v18
	fabs.2d	v23, v16
	mov.16b	v14, v12
	mov.16b	v12, v8
	mov.16b	v10, v26
	mov.16b	v13, v11
	mov.16b	v11, v24
	ldp	q25, q24, [x8]
	fabs.2d	v26, v25
	fabs.2d	v27, v24
	ldp	q29, q28, [x8, #32]
	fabs.2d	v30, v29
	fabs.2d	v31, v28
	facgt.2d	v8, v16, v28
	bsl.16b	v8, v23, v31
	fcmgt.2d	v9, v7, v8
	bif.16b	v7, v8, v9
	facgt.2d	v8, v18, v29
	bsl.16b	v8, v22, v30
	fcmgt.2d	v9, v5, v8
	bif.16b	v5, v8, v9
	facgt.2d	v8, v17, v24
	bsl.16b	v8, v21, v27
	fcmgt.2d	v9, v6, v8
	bif.16b	v6, v8, v9
	facgt.2d	v8, v19, v25
	bsl.16b	v8, v20, v26
	fcmgt.2d	v9, v1, v8
	bif.16b	v1, v8, v9
	facgt.2d	v8, v28, v16
	bif.16b	v23, v31, v8
	facgt.2d	v31, v29, v18
	bif.16b	v22, v30, v31
	facgt.2d	v30, v24, v17
	bif.16b	v21, v27, v30
	facgt.2d	v27, v25, v19
	bif.16b	v20, v26, v27
	fmla.2d	v13, v19, v19
	fmla.2d	v11, v24, v24
	mov.16b	v24, v11
	mov.16b	v11, v13
	mov.16b	v26, v10
	mov.16b	v8, v12
	mov.16b	v12, v14
	ldr	q27, [sp, #704]                 ; 16-byte Folded Reload
	fmla.2d	v27, v25, v25
	fmla.2d	v8, v29, v29
	fmla.2d	v26, v28, v28
	fcmgt.2d	v19, v23, v4
	bif.16b	v4, v23, v19
	fcmgt.2d	v19, v20, v0
	fcmgt.2d	v23, v22, v2
	bif.16b	v2, v22, v23
	fcmgt.2d	v22, v21, v3
	bif.16b	v3, v21, v22
	bif.16b	v0, v20, v19
	add	x21, x9, #16
	add	x10, x9, #31
	add	x8, x8, #128
	str	q27, [sp, #704]                 ; 16-byte Folded Spill
	mov.16b	v31, v27
	mov.16b	v10, v24
	mov.16b	v20, v8
	mov.16b	v19, v26
	mov.16b	v27, v13
	fmla.2d	v12, v17, v17
	mov.16b	v28, v12
	fmla.2d	v15, v18, v18
	mov.16b	v22, v15
	ldr	q15, [sp, #688]                 ; 16-byte Folded Reload
	mov.16b	v29, v22
	fmla.2d	v15, v16, v16
	mov.16b	v30, v15
	mov	x9, x21
	cmp	x10, x22
	b.le	LBB0_18
LBB0_19:                                ; %L259
                                        ;   in Loop: Header=BB0_9 Depth=3
	stp	q19, q20, [sp, #480]            ; 32-byte Folded Spill
	ldr	q16, [sp, #560]                 ; 16-byte Folded Reload
	fcmge.2d	v6, v16, v6
	fcmge.2d	v1, v16, v1
	uzp1.4s	v1, v1, v6
	fcmge.2d	v5, v16, v5
	fcmge.2d	v6, v16, v7
	uzp1.4s	v5, v5, v6
	uzp1.8h	v1, v1, v5
	mvn.16b	v1, v1
	xtn.8b	v1, v1
	umaxv.8b	b1, v1
	fmov	w8, s1
	ldp	q9, q13, [sp, #448]             ; 32-byte Folded Reload
	tbnz	w8, #0, LBB0_22
; %bb.20:                               ; %L273
                                        ;   in Loop: Header=BB0_9 Depth=3
	mov	w8, #0                          ; =0x0
	mov	w9, #0                          ; =0x0
	ldr	q5, [sp, #544]                  ; 16-byte Folded Reload
	fcmge.2d	v1, v3, v5
	fcmge.2d	v0, v0, v5
	uzp1.4s	v0, v0, v1
	fcmge.2d	v1, v2, v5
	fcmge.2d	v2, v4, v5
	uzp1.4s	v1, v1, v2
	uzp1.8h	v0, v0, v1
	mvn.16b	v0, v0
	xtn.8b	v0, v0
	umaxv.8b	b0, v0
	fmov	w10, s0
	tbz	w10, #0, LBB0_9
; %bb.21:                               ; %guard_exit567
                                        ;   in Loop: Header=BB0_9 Depth=3
	ldr	q0, [sp, #544]                  ; 16-byte Folded Reload
	stp	q0, q0, [sp, #768]
	stp	q0, q0, [sp, #736]
	add	x3, sp, #736
	mov	x0, x20
	mov	x1, x25
	mov	x2, x22
	stp	q8, q24, [sp, #176]             ; 32-byte Folded Spill
	stp	q12, q11, [sp, #144]            ; 32-byte Folded Spill
	stp	q22, q26, [sp, #112]            ; 32-byte Folded Spill
	str	q15, [sp, #688]                 ; 16-byte Folded Spill
	stp	q10, q31, [sp, #80]             ; 32-byte Folded Spill
	stp	q28, q27, [sp, #48]             ; 32-byte Folded Spill
	stp	q30, q29, [sp, #16]             ; 32-byte Folded Spill
	bl	_j_nrm2_has_small_4548
	ldp	q30, q29, [sp, #16]             ; 32-byte Folded Reload
	ldp	q28, q27, [sp, #48]             ; 32-byte Folded Reload
	ldp	q10, q31, [sp, #80]             ; 32-byte Folded Reload
	ldr	q15, [sp, #688]                 ; 16-byte Folded Reload
	ldp	q22, q26, [sp, #112]            ; 32-byte Folded Reload
	ldp	q12, q11, [sp, #144]            ; 32-byte Folded Reload
	ldp	q8, q24, [sp, #176]             ; 32-byte Folded Reload
	mov	x16, #7025615418697973760       ; =0x6180000000000000
	mov	x14, #6795931837702078464       ; =0x5e50000000000000
	mov	x13, #2305843009213693952       ; =0x2000000000000000
	ldp	q9, q13, [sp, #448]             ; 32-byte Folded Reload
	mov	w8, #0                          ; =0x0
	mov	w9, #1                          ; =0x1
	tbz	w0, #0, LBB0_9
LBB0_22:                                ; %L288.preheader
                                        ;   in Loop: Header=BB0_6 Depth=2
	lsl	x8, x25, #3
	ldp	q24, q23, [sp, #416]            ; 32-byte Folded Reload
	ldp	q26, q25, [sp, #384]            ; 32-byte Folded Reload
	ldp	q28, q27, [sp, #352]            ; 32-byte Folded Reload
	ldp	q30, q29, [sp, #320]            ; 32-byte Folded Reload
	ldp	q21, q31, [sp, #288]            ; 32-byte Folded Reload
	ldp	q11, q22, [sp, #256]            ; 32-byte Folded Reload
	ldp	q17, q7, [sp, #224]             ; 32-byte Folded Reload
	ldr	q19, [sp, #208]                 ; 16-byte Folded Reload
	ldr	q8, [sp, #512]                  ; 16-byte Folded Reload
	b	LBB0_25
LBB0_23:                                ; %guard_pass711
                                        ;   in Loop: Header=BB0_25 Depth=3
	fmla.2d	v23, v7, v7
	fmla.2d	v24, v6, v6
	fmla.2d	v25, v5, v5
	fmla.2d	v26, v4, v4
LBB0_24:                                ; %guard_exit627
                                        ;   in Loop: Header=BB0_25 Depth=3
	add	x25, x25, #16
	add	x8, x8, #128
	mov.16b	v31, v23
	mov.16b	v7, v24
	mov.16b	v17, v25
	mov.16b	v19, v26
	mov.16b	v27, v11
	str	q28, [sp, #672]                 ; 16-byte Folded Spill
	mov.16b	v29, v22
	mov.16b	v30, v21
LBB0_25:                                ; %L288
                                        ;   Parent Loop BB0_3 Depth=1
                                        ;     Parent Loop BB0_6 Depth=2
                                        ; =>    This Inner Loop Header: Depth=3
	add	x9, x25, #15
	cmp	x9, x22
	b.gt	LBB0_5
; %bb.26:                               ; %L316
                                        ;   in Loop: Header=BB0_25 Depth=3
	ldr	x9, [x20]
	add	x10, x9, x8
	ldur	q4, [x10, #40]
	ldur	q5, [x10, #24]
	ldur	q6, [x10, #8]
	ldur	q7, [x10, #-8]
	fabs.2d	v1, v7
	fabs.2d	v0, v6
	fabs.2d	v2, v5
	fabs.2d	v3, v4
	ldp	q29, q30, [sp, #544]            ; 32-byte Folded Reload
	fcmge.2d	v16, v3, v29
	fcmge.2d	v17, v2, v29
	uzp1.4s	v16, v17, v16
	fcmge.2d	v17, v0, v29
	fcmge.2d	v18, v1, v29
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
	fcmge.2d	v17, v30, v3
	fcmge.2d	v18, v30, v2
	uzp1.4s	v17, v18, v17
	fcmge.2d	v18, v30, v0
	fcmge.2d	v19, v30, v1
	uzp1.4s	v18, v19, v18
	uzp1.8h	v17, v18, v17
	and.16b	v16, v16, v17
	xtn.8b	v16, v16
	shl.8b	v16, v16, #7
	cmlt.8b	v16, v16, #0
	uminv.8b	b16, v16
	fmov	w10, s16
	tbnz	w10, #0, LBB0_28
; %bb.27:                               ; %guard_pass656
                                        ;   in Loop: Header=BB0_25 Depth=3
	fcmgt.2d	v4, v3, v30
	fcmgt.2d	v5, v2, v30
	fcmgt.2d	v6, v1, v30
	fcmgt.2d	v7, v0, v30
	fcmgt.2d	v16, v29, v3
	fcmgt.2d	v17, v29, v2
	fcmgt.2d	v18, v29, v1
	fcmgt.2d	v19, v29, v0
	fmul.2d	v20, v3, v8
	and.16b	v20, v20, v4
	orr.16b	v4, v4, v16
	bic.16b	v4, v3, v4
	ldr	q28, [sp, #528]                 ; 16-byte Folded Reload
	fmul.2d	v3, v3, v28
	and.16b	v3, v3, v16
	fmul.2d	v16, v2, v8
	and.16b	v16, v16, v5
	orr.16b	v5, v5, v17
	bic.16b	v5, v2, v5
	fmul.2d	v2, v2, v28
	and.16b	v2, v2, v17
	fmul.2d	v17, v1, v8
	and.16b	v17, v17, v6
	orr.16b	v6, v6, v18
	bic.16b	v6, v1, v6
	fmul.2d	v1, v1, v28
	and.16b	v1, v1, v18
	fmul.2d	v18, v0, v8
	and.16b	v18, v18, v7
	orr.16b	v7, v7, v19
	bic.16b	v7, v0, v7
	fmul.2d	v0, v0, v28
	and.16b	v0, v0, v19
	ldr	q19, [sp, #608]                 ; 16-byte Folded Reload
	fmla.2d	v19, v0, v0
	ldr	q0, [sp, #624]                  ; 16-byte Folded Reload
	fmla.2d	v0, v1, v1
	stp	q19, q0, [sp, #608]             ; 32-byte Folded Spill
	ldr	q0, [sp, #592]                  ; 16-byte Folded Reload
	fmla.2d	v0, v2, v2
	str	q0, [sp, #592]                  ; 16-byte Folded Spill
	ldr	q0, [sp, #576]                  ; 16-byte Folded Reload
	fmla.2d	v0, v3, v3
	str	q0, [sp, #576]                  ; 16-byte Folded Spill
	ldr	q28, [sp, #672]                 ; 16-byte Folded Reload
	fmla.2d	v28, v7, v7
	fmla.2d	v11, v6, v6
	fmla.2d	v22, v5, v5
	fmla.2d	v21, v4, v4
	ldr	q0, [sp, #640]                  ; 16-byte Folded Reload
	fmla.2d	v0, v18, v18
	str	q0, [sp, #640]                  ; 16-byte Folded Spill
	ldr	q0, [sp, #656]                  ; 16-byte Folded Reload
	fmla.2d	v0, v17, v17
	str	q0, [sp, #656]                  ; 16-byte Folded Spill
	fmla.2d	v13, v16, v16
	fmla.2d	v9, v20, v20
	b	LBB0_29
LBB0_28:                                ; %guard_pass651
                                        ;   in Loop: Header=BB0_25 Depth=3
	fmla.2d	v11, v7, v7
	ldr	q28, [sp, #672]                 ; 16-byte Folded Reload
	fmla.2d	v28, v6, v6
	fmla.2d	v22, v5, v5
	fmla.2d	v21, v4, v4
LBB0_29:                                ; %L396
                                        ;   in Loop: Header=BB0_25 Depth=3
	add	x9, x9, x8
	ldur	q4, [x9, #104]
	ldur	q5, [x9, #88]
	ldur	q6, [x9, #72]
	ldur	q7, [x9, #56]
	fabs.2d	v1, v7
	fabs.2d	v0, v6
	fabs.2d	v2, v5
	fabs.2d	v3, v4
	fcmge.2d	v16, v3, v29
	fcmge.2d	v17, v2, v29
	uzp1.4s	v16, v17, v16
	fcmge.2d	v17, v0, v29
	fcmge.2d	v18, v1, v29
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
	fcmge.2d	v17, v30, v3
	fcmge.2d	v18, v30, v2
	uzp1.4s	v17, v18, v17
	fcmge.2d	v18, v30, v0
	fcmge.2d	v19, v30, v1
	uzp1.4s	v18, v19, v18
	uzp1.8h	v17, v18, v17
	and.16b	v16, v16, v17
	xtn.8b	v16, v16
	shl.8b	v16, v16, #7
	cmlt.8b	v16, v16, #0
	uminv.8b	b16, v16
	fmov	w9, s16
	tbnz	w9, #0, LBB0_23
; %bb.30:                               ; %guard_pass716
                                        ;   in Loop: Header=BB0_25 Depth=3
	fcmgt.2d	v4, v3, v30
	fcmgt.2d	v5, v2, v30
	fcmgt.2d	v6, v1, v30
	fcmgt.2d	v7, v0, v30
	fcmgt.2d	v16, v29, v3
	fcmgt.2d	v17, v29, v2
	fcmgt.2d	v18, v29, v1
	fcmgt.2d	v19, v29, v0
	fmul.2d	v20, v3, v8
	and.16b	v20, v20, v4
	orr.16b	v4, v4, v16
	bic.16b	v4, v3, v4
	ldr	q29, [sp, #528]                 ; 16-byte Folded Reload
	fmul.2d	v3, v3, v29
	and.16b	v3, v3, v16
	fmul.2d	v16, v2, v8
	and.16b	v16, v16, v5
	orr.16b	v5, v5, v17
	bic.16b	v5, v2, v5
	fmul.2d	v2, v2, v29
	and.16b	v2, v2, v17
	fmul.2d	v17, v1, v8
	and.16b	v17, v17, v6
	orr.16b	v6, v6, v18
	bic.16b	v6, v1, v6
	fmul.2d	v1, v1, v29
	and.16b	v1, v1, v18
	fmul.2d	v18, v0, v8
	and.16b	v18, v18, v7
	orr.16b	v7, v7, v19
	bic.16b	v7, v0, v7
	fmul.2d	v0, v0, v29
	and.16b	v0, v0, v19
	ldr	q19, [sp, #608]                 ; 16-byte Folded Reload
	fmla.2d	v19, v0, v0
	ldr	q0, [sp, #624]                  ; 16-byte Folded Reload
	fmla.2d	v0, v1, v1
	stp	q19, q0, [sp, #608]             ; 32-byte Folded Spill
	ldr	q0, [sp, #592]                  ; 16-byte Folded Reload
	fmla.2d	v0, v2, v2
	str	q0, [sp, #592]                  ; 16-byte Folded Spill
	ldr	q0, [sp, #576]                  ; 16-byte Folded Reload
	fmla.2d	v0, v3, v3
	str	q0, [sp, #576]                  ; 16-byte Folded Spill
	fmla.2d	v24, v7, v7
	fmla.2d	v23, v6, v6
	fmla.2d	v25, v5, v5
	fmla.2d	v26, v4, v4
	ldr	q0, [sp, #640]                  ; 16-byte Folded Reload
	fmla.2d	v0, v18, v18
	str	q0, [sp, #640]                  ; 16-byte Folded Spill
	ldr	q0, [sp, #656]                  ; 16-byte Folded Reload
	fmla.2d	v0, v17, v17
	str	q0, [sp, #656]                  ; 16-byte Folded Spill
	fmla.2d	v13, v16, v16
	fmla.2d	v9, v20, v20
	b	LBB0_24
LBB0_31:                                ; %L506.preheader
                                        ;   in Loop: Header=BB0_6 Depth=2
	lsl	x8, x25, #3
	mov	w9, #1                          ; =0x1
	b	LBB0_34
LBB0_32:                                ; %guard_pass1016
                                        ;   in Loop: Header=BB0_34 Depth=3
	fcmgt.2d	v0, v4, v10
	fcmgt.2d	v5, v3, v10
	fcmgt.2d	v6, v2, v10
	fcmgt.2d	v7, v1, v10
	fcmgt.2d	v16, v31, v4
	fcmgt.2d	v17, v31, v3
	fcmgt.2d	v18, v31, v2
	fcmgt.2d	v19, v31, v1
	ldp	q21, q22, [sp, #512]            ; 32-byte Folded Reload
	fmul.2d	v20, v4, v21
	and.16b	v20, v20, v0
	orr.16b	v0, v0, v16
	bic.16b	v0, v4, v0
	fmul.2d	v4, v4, v22
	and.16b	v4, v4, v16
	fmul.2d	v16, v3, v21
	and.16b	v16, v16, v5
	orr.16b	v5, v5, v17
	bic.16b	v5, v3, v5
	fmul.2d	v3, v3, v22
	and.16b	v3, v3, v17
	fmul.2d	v17, v2, v21
	and.16b	v17, v17, v6
	orr.16b	v6, v6, v18
	bic.16b	v6, v2, v6
	fmul.2d	v2, v2, v22
	and.16b	v2, v2, v18
	fmul.2d	v18, v1, v21
	and.16b	v18, v18, v7
	orr.16b	v7, v7, v19
	bic.16b	v7, v1, v7
	fmul.2d	v1, v1, v22
	and.16b	v1, v1, v19
	ldr	q19, [sp, #608]                 ; 16-byte Folded Reload
	fmla.2d	v19, v1, v1
	ldr	q1, [sp, #624]                  ; 16-byte Folded Reload
	fmla.2d	v1, v2, v2
	stp	q19, q1, [sp, #608]             ; 32-byte Folded Spill
	ldr	q1, [sp, #592]                  ; 16-byte Folded Reload
	fmla.2d	v1, v3, v3
	str	q1, [sp, #592]                  ; 16-byte Folded Spill
	ldr	q1, [sp, #576]                  ; 16-byte Folded Reload
	fmla.2d	v1, v4, v4
	str	q1, [sp, #576]                  ; 16-byte Folded Spill
	fmla.2d	v24, v7, v7
	fmla.2d	v23, v6, v6
	fmla.2d	v25, v5, v5
	fmla.2d	v26, v0, v0
	ldr	q0, [sp, #640]                  ; 16-byte Folded Reload
	fmla.2d	v0, v18, v18
	str	q0, [sp, #640]                  ; 16-byte Folded Spill
	ldr	q0, [sp, #656]                  ; 16-byte Folded Reload
	fmla.2d	v0, v17, v17
	str	q0, [sp, #656]                  ; 16-byte Folded Spill
	fmla.2d	v13, v16, v16
	fmla.2d	v9, v20, v20
	mov.16b	v31, v23
	mov.16b	v7, v24
	mov.16b	v17, v25
	mov.16b	v19, v26
LBB0_33:                                ; %guard_exit927
                                        ;   in Loop: Header=BB0_34 Depth=3
	and	w10, w11, w10
	cmp	w10, #255
	cset	w10, eq
	and	w9, w9, w10
	add	x25, x25, #16
	add	x8, x8, #128
	mov.16b	v11, v27
	str	q28, [sp, #672]                 ; 16-byte Folded Spill
	mov.16b	v22, v29
	mov.16b	v21, v30
LBB0_34:                                ; %L506
                                        ;   Parent Loop BB0_3 Depth=1
                                        ;     Parent Loop BB0_6 Depth=2
                                        ; =>    This Inner Loop Header: Depth=3
	add	x10, x25, #15
	cmp	x10, x22
	b.gt	LBB0_40
; %bb.35:                               ; %L535
                                        ;   in Loop: Header=BB0_34 Depth=3
	ldr	x10, [x20]
	add	x11, x10, x8
	ldur	q6, [x11, #40]
	ldur	q7, [x11, #24]
	ldur	q16, [x11, #8]
	ldur	q17, [x11, #-8]
	fabs.2d	v3, v17
	fabs.2d	v2, v16
	fabs.2d	v4, v7
	fabs.2d	v5, v6
	ldp	q31, q10, [sp, #544]            ; 32-byte Folded Reload
	fcmge.2d	v0, v5, v31
	fcmge.2d	v1, v4, v31
	uzp1.4s	v0, v1, v0
	fcmge.2d	v1, v2, v31
	fcmge.2d	v18, v3, v31
	uzp1.4s	v1, v18, v1
	uzp1.8h	v0, v1, v0
	fcmeq.2d	v1, v6, #0.0
	fcmeq.2d	v18, v7, #0.0
	uzp1.4s	v1, v18, v1
	fcmeq.2d	v18, v16, #0.0
	fcmeq.2d	v19, v17, #0.0
	uzp1.4s	v18, v19, v18
	uzp1.8h	v1, v18, v1
	orr.16b	v0, v0, v1
	fcmge.2d	v1, v10, v5
	fcmge.2d	v18, v10, v4
	uzp1.4s	v1, v18, v1
	fcmge.2d	v18, v10, v2
	fcmge.2d	v19, v10, v3
	uzp1.4s	v18, v19, v18
	uzp1.8h	v1, v18, v1
	and.16b	v0, v0, v1
	xtn.8b	v1, v0
	ldr	d0, [x24, lCPI0_0@PAGEOFF]
	shl.8b	v1, v1, #7
	cmlt.8b	v18, v1, #0
	and.8b	v1, v18, v0
	addv.8b	b1, v1
	uminv.8b	b18, v18
	fmov	w11, s18
	tbnz	w11, #0, LBB0_37
; %bb.36:                               ; %guard_pass956
                                        ;   in Loop: Header=BB0_34 Depth=3
	fcmgt.2d	v6, v5, v10
	fcmgt.2d	v7, v4, v10
	fcmgt.2d	v16, v3, v10
	fcmgt.2d	v17, v2, v10
	fcmgt.2d	v18, v31, v5
	fcmgt.2d	v19, v31, v4
	fcmgt.2d	v20, v31, v3
	mov.16b	v30, v21
	fcmgt.2d	v21, v31, v2
	mov.16b	v29, v22
	ldp	q28, q15, [sp, #512]            ; 32-byte Folded Reload
	fmul.2d	v22, v5, v28
	and.16b	v22, v22, v6
	orr.16b	v6, v6, v18
	bic.16b	v6, v5, v6
	fmul.2d	v5, v5, v15
	and.16b	v5, v5, v18
	fmul.2d	v18, v4, v28
	and.16b	v18, v18, v7
	orr.16b	v7, v7, v19
	bic.16b	v7, v4, v7
	fmul.2d	v4, v4, v15
	and.16b	v4, v4, v19
	fmul.2d	v19, v3, v28
	and.16b	v19, v19, v16
	orr.16b	v16, v16, v20
	bic.16b	v16, v3, v16
	fmul.2d	v3, v3, v15
	and.16b	v3, v3, v20
	fmul.2d	v20, v2, v28
	and.16b	v20, v20, v17
	orr.16b	v17, v17, v21
	bic.16b	v17, v2, v17
	fmul.2d	v2, v2, v15
	and.16b	v2, v2, v21
	ldr	q21, [sp, #608]                 ; 16-byte Folded Reload
	fmla.2d	v21, v2, v2
	ldr	q2, [sp, #624]                  ; 16-byte Folded Reload
	fmla.2d	v2, v3, v3
	stp	q21, q2, [sp, #608]             ; 32-byte Folded Spill
	ldr	q2, [sp, #592]                  ; 16-byte Folded Reload
	fmla.2d	v2, v4, v4
	str	q2, [sp, #592]                  ; 16-byte Folded Spill
	ldr	q2, [sp, #576]                  ; 16-byte Folded Reload
	fmla.2d	v2, v5, v5
	str	q2, [sp, #576]                  ; 16-byte Folded Spill
	ldr	q28, [sp, #672]                 ; 16-byte Folded Reload
	fmla.2d	v28, v17, v17
	fmla.2d	v11, v16, v16
	fmla.2d	v29, v7, v7
	fmla.2d	v30, v6, v6
	ldr	q2, [sp, #640]                  ; 16-byte Folded Reload
	fmla.2d	v2, v20, v20
	str	q2, [sp, #640]                  ; 16-byte Folded Spill
	ldr	q2, [sp, #656]                  ; 16-byte Folded Reload
	fmla.2d	v2, v19, v19
	str	q2, [sp, #656]                  ; 16-byte Folded Spill
	fmla.2d	v13, v18, v18
	fmla.2d	v9, v22, v22
	mov.16b	v27, v11
	b	LBB0_38
LBB0_37:                                ; %guard_pass951
                                        ;   in Loop: Header=BB0_34 Depth=3
	fmla.2d	v11, v17, v17
	ldr	q28, [sp, #672]                 ; 16-byte Folded Reload
	fmla.2d	v28, v16, v16
	fmla.2d	v22, v7, v7
	fmla.2d	v21, v6, v6
	mov.16b	v27, v11
	mov.16b	v29, v22
	mov.16b	v30, v21
LBB0_38:                                ; %L616
                                        ;   in Loop: Header=BB0_34 Depth=3
	fmov	w11, s1
	add	x10, x10, x8
	ldur	q5, [x10, #104]
	ldur	q6, [x10, #88]
	ldur	q7, [x10, #72]
	ldur	q16, [x10, #56]
	fabs.2d	v2, v16
	fabs.2d	v1, v7
	fabs.2d	v3, v6
	fabs.2d	v4, v5
	fcmge.2d	v17, v4, v31
	fcmge.2d	v18, v3, v31
	uzp1.4s	v17, v18, v17
	fcmge.2d	v18, v1, v31
	fcmge.2d	v19, v2, v31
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
	fcmge.2d	v18, v10, v4
	fcmge.2d	v19, v10, v3
	uzp1.4s	v18, v19, v18
	fcmge.2d	v19, v10, v1
	fcmge.2d	v20, v10, v2
	uzp1.4s	v19, v20, v19
	uzp1.8h	v18, v19, v18
	and.16b	v17, v17, v18
	xtn.8b	v17, v17
	shl.8b	v17, v17, #7
	cmlt.8b	v17, v17, #0
	and.8b	v0, v17, v0
	addv.8b	b0, v0
	fmov	w10, s0
	uminv.8b	b0, v17
	fmov	w12, s0
	tbz	w12, #0, LBB0_32
; %bb.39:                               ; %guard_pass1011
                                        ;   in Loop: Header=BB0_34 Depth=3
	fmla.2d	v23, v16, v16
	fmla.2d	v24, v7, v7
	fmla.2d	v25, v6, v6
	fmla.2d	v26, v5, v5
	mov.16b	v31, v23
	mov.16b	v7, v24
	mov.16b	v17, v25
	mov.16b	v19, v26
	b	LBB0_33
LBB0_40:                                ; %L699
                                        ;   in Loop: Header=BB0_6 Depth=2
	mov	w8, #0                          ; =0x0
	ldr	q12, [sp, #672]                 ; 16-byte Folded Reload
	tbnz	w9, #0, LBB0_6
; %bb.41:                               ; %L701
                                        ;   in Loop: Header=BB0_6 Depth=2
	mov	x8, #4503599627370496           ; =0x10000000000000
	dup.2d	v0, x8
	fcmgt.2d	v1, v0, v12
	fcmgt.2d	v2, v0, v11
	uzp1.4s	v1, v2, v1
	fcmgt.2d	v2, v0, v22
	fcmgt.2d	v3, v0, v21
	uzp1.4s	v2, v2, v3
	uzp1.8h	v1, v1, v2
	fcmgt.2d	v2, v0, v24
	fcmgt.2d	v3, v0, v23
	uzp1.4s	v2, v3, v2
	fcmgt.2d	v3, v0, v25
	fcmgt.2d	v0, v0, v26
	uzp1.4s	v0, v3, v0
	uzp1.8h	v0, v2, v0
	orr.16b	v0, v0, v1
	xtn.8b	v0, v0
	shl.8b	v0, v0, #7
	cmlt.8b	v0, v0, #0
	umaxv.8b	b0, v0
	fmov	w8, s0
	and	w8, w8, #0x1
	b	LBB0_6
LBB0_42:                                ; %L735
                                        ;   in Loop: Header=BB0_3 Depth=1
	mov	x9, #9191846839463182336        ; =0x7f90000000000000
	dup.2d	v0, x9
	ldp	q3, q1, [sp, #608]              ; 32-byte Folded Reload
	fcmgt.2d	v2, v3, v0
	fcmgt.2d	v3, v1, v0
	uzp1.4s	v5, v3, v2
	ldp	q1, q6, [sp, #576]              ; 32-byte Folded Reload
	fcmgt.2d	v4, v6, v0
	fcmgt.2d	v1, v1, v0
	uzp1.4s	v6, v4, v1
	uzp1.8h	v5, v5, v6
	xtn.8b	v5, v5
	umaxv.8b	b5, v5
	fmov	w9, s5
	ldr	x1, [sp, #8]                    ; 8-byte Folded Reload
	tbz	w9, #0, LBB0_44
; %bb.43:                               ; %guard_pass1081
                                        ;   in Loop: Header=BB0_3 Depth=1
	mov	x9, #2188749418902061056        ; =0x1e60000000000000
	dup.2d	v5, x9
	ldp	q19, q27, [sp, #608]            ; 32-byte Folded Reload
	fmul.2d	v6, v19, v5
	fmul.2d	v7, v27, v5
	ldp	q31, q28, [sp, #576]            ; 32-byte Folded Reload
	fmul.2d	v16, v28, v5
	fmul.2d	v17, v31, v5
	and.16b	v17, v17, v1
	and.16b	v16, v16, v4
	and.16b	v7, v7, v3
	and.16b	v6, v6, v2
	ldr	q12, [sp, #672]                 ; 16-byte Folded Reload
	fmla.2d	v12, v5, v6
	fmla.2d	v11, v5, v7
	fmla.2d	v22, v5, v16
	fmla.2d	v21, v5, v17
	bic.16b	v19, v19, v2
	bic.16b	v27, v27, v3
	stp	q19, q27, [sp, #608]            ; 32-byte Folded Spill
	bic.16b	v2, v28, v4
	mov.16b	v27, v11
	mov.16b	v28, v12
	mov.16b	v29, v22
	mov.16b	v30, v21
	bic.16b	v31, v31, v1
	stp	q31, q2, [sp, #576]             ; 32-byte Folded Spill
	mov.16b	v31, v23
	mov.16b	v7, v24
	mov.16b	v17, v25
	mov.16b	v19, v26
	b	LBB0_45
LBB0_44:                                ;   in Loop: Header=BB0_3 Depth=1
	ldr	q12, [sp, #672]                 ; 16-byte Folded Reload
LBB0_45:                                ; %guard_exit1122
                                        ;   in Loop: Header=BB0_3 Depth=1
	fcmgt.2d	v1, v12, v0
	fcmgt.2d	v2, v11, v0
	uzp1.4s	v5, v2, v1
	fcmgt.2d	v3, v22, v0
	fcmgt.2d	v4, v21, v0
	uzp1.4s	v6, v3, v4
	uzp1.8h	v5, v5, v6
	xtn.8b	v5, v5
	umaxv.8b	b5, v5
	fmov	w9, s5
	tbz	w9, #0, LBB0_47
; %bb.46:                               ; %guard_pass1161
                                        ;   in Loop: Header=BB0_3 Depth=1
	dup.2d	v5, x26
	fmul.2d	v6, v12, v5
	fmul.2d	v7, v11, v5
	fmul.2d	v16, v22, v5
	fmul.2d	v17, v21, v5
	and.16b	v17, v17, v4
	and.16b	v16, v16, v3
	and.16b	v7, v7, v2
	and.16b	v6, v6, v1
	ldr	q19, [sp, #640]                 ; 16-byte Folded Reload
	fmla.2d	v19, v5, v6
	ldr	q6, [sp, #656]                  ; 16-byte Folded Reload
	fmla.2d	v6, v5, v7
	stp	q19, q6, [sp, #640]             ; 32-byte Folded Spill
	fmla.2d	v13, v5, v16
	bic.16b	v28, v12, v1
	bic.16b	v27, v11, v2
	bic.16b	v29, v22, v3
	bic.16b	v30, v21, v4
	mov.16b	v11, v27
	mov.16b	v12, v28
	mov.16b	v22, v29
	mov.16b	v21, v30
	fmla.2d	v9, v5, v17
	mov.16b	v31, v23
	mov.16b	v7, v24
	mov.16b	v17, v25
	mov.16b	v19, v26
LBB0_47:                                ; %L823
                                        ;   in Loop: Header=BB0_3 Depth=1
	fcmgt.2d	v1, v24, v0
	fcmgt.2d	v2, v23, v0
	uzp1.4s	v4, v2, v1
	fcmgt.2d	v3, v25, v0
	fcmgt.2d	v0, v26, v0
	uzp1.4s	v5, v3, v0
	uzp1.8h	v4, v4, v5
	xtn.8b	v4, v4
	umaxv.8b	b4, v4
	fmov	w9, s4
	tbz	w9, #0, LBB0_3
; %bb.48:                               ; %guard_pass1161.1
                                        ;   in Loop: Header=BB0_3 Depth=1
	dup.2d	v4, x26
	fmul.2d	v5, v24, v4
	fmul.2d	v6, v23, v4
	fmul.2d	v7, v25, v4
	fmul.2d	v16, v26, v4
	and.16b	v16, v16, v0
	and.16b	v7, v7, v3
	and.16b	v6, v6, v2
	and.16b	v5, v5, v1
	ldr	q17, [sp, #640]                 ; 16-byte Folded Reload
	fmla.2d	v17, v4, v5
	ldr	q5, [sp, #656]                  ; 16-byte Folded Reload
	fmla.2d	v5, v4, v6
	stp	q17, q5, [sp, #640]             ; 32-byte Folded Spill
	fmla.2d	v13, v4, v7
	bic.16b	v24, v24, v1
	bic.16b	v23, v23, v2
	bic.16b	v25, v25, v3
	bic.16b	v26, v26, v0
	mov.16b	v31, v23
	mov.16b	v7, v24
	mov.16b	v17, v25
	mov.16b	v19, v26
	fmla.2d	v9, v4, v16
	mov.16b	v27, v11
	mov.16b	v28, v12
	mov.16b	v29, v22
	mov.16b	v30, v21
	b	LBB0_3
LBB0_49:                                ; %L846
	add	x8, x25, #7
	cmp	x8, x1
	b.gt	LBB0_53
; %bb.50:                               ; %L850
	mov.16b	v26, v19
	mov.16b	v25, v17
	mov.16b	v24, v7
	ldr	x8, [x20]
	add	x8, x8, x25, lsl #3
	ldur	q4, [x8, #40]
	ldur	q5, [x8, #24]
	ldur	q6, [x8, #8]
	ldur	q7, [x8, #-8]
	fabs.2d	v0, v7
	fabs.2d	v3, v6
	fabs.2d	v1, v5
	fabs.2d	v2, v4
	mov	x8, #2305843009213693952        ; =0x2000000000000000
	dup.2d	v16, x8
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
	mov	x8, #6795931837702078464        ; =0x5e50000000000000
	dup.2d	v17, x8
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
	fmov	w8, s18
	tbnz	w8, #0, LBB0_52
; %bb.51:                               ; %guard_pass1176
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
	orr.16b	v23, v4, v17
	bic.16b	v23, v2, v23
	bic.16b	v22, v1, v22
	bic.16b	v21, v0, v21
	bic.16b	v20, v3, v20
	fmla.2d	v28, v20, v20
	fmla.2d	v27, v21, v21
	fmla.2d	v29, v22, v22
	fmla.2d	v30, v23, v23
	mov	x8, #7025615418697973760        ; =0x6180000000000000
	dup.2d	v20, x8
	fmul.2d	v21, v3, v20
	fmul.2d	v22, v0, v20
	fmul.2d	v23, v1, v20
	fmul.2d	v20, v2, v20
	and.16b	v17, v20, v17
	and.16b	v18, v23, v18
	and.16b	v19, v22, v19
	and.16b	v16, v21, v16
	ldr	q20, [sp, #608]                 ; 16-byte Folded Reload
	fmla.2d	v20, v16, v16
	ldr	q16, [sp, #624]                 ; 16-byte Folded Reload
	fmla.2d	v16, v19, v19
	stp	q20, q16, [sp, #608]            ; 32-byte Folded Spill
	ldr	q16, [sp, #592]                 ; 16-byte Folded Reload
	fmla.2d	v16, v18, v18
	str	q16, [sp, #592]                 ; 16-byte Folded Spill
	ldr	q16, [sp, #576]                 ; 16-byte Folded Reload
	fmla.2d	v16, v17, v17
	str	q16, [sp, #576]                 ; 16-byte Folded Spill
	mov	x8, #2184245819274690560        ; =0x1e50000000000000
	dup.2d	v16, x8
	fmul.2d	v3, v3, v16
	fmul.2d	v0, v0, v16
	fmul.2d	v1, v1, v16
	fmul.2d	v2, v2, v16
	and.16b	v2, v2, v4
	and.16b	v1, v1, v5
	and.16b	v0, v0, v6
	and.16b	v3, v3, v7
	ldr	q4, [sp, #640]                  ; 16-byte Folded Reload
	fmla.2d	v4, v3, v3
	ldr	q3, [sp, #656]                  ; 16-byte Folded Reload
	fmla.2d	v3, v0, v0
	stp	q4, q3, [sp, #640]              ; 32-byte Folded Spill
	fmla.2d	v13, v1, v1
	fmla.2d	v9, v2, v2
	mov.16b	v7, v24
	mov.16b	v17, v25
	mov.16b	v19, v26
	b	LBB0_53
LBB0_52:                                ; %guard_pass1171
	fmla.2d	v27, v7, v7
	fmla.2d	v28, v6, v6
	fmla.2d	v29, v5, v5
	fmla.2d	v30, v4, v4
	mov.16b	v7, v24
	mov.16b	v17, v25
	mov.16b	v19, v26
LBB0_53:                                ; %pass366
	add	x8, x1, #1
	sub	x9, x8, x25
	add	x10, x9, #7
	cmp	x9, #0
	csel	x9, x10, x9, lt
	and	x9, x9, #0xfffffffffffffff8
	add	x9, x9, x25
	cmp	x9, x1
	b.gt	LBB0_73
; %bb.54:                               ; %L984
	sub	x8, x8, x9
	dup.2d	v0, x8
Lloh0:
	adrp	x8, lCPI0_1@PAGE
Lloh1:
	ldr	q1, [x8, lCPI0_1@PAGEOFF]
	cmgt.2d	v1, v0, v1
Lloh2:
	adrp	x8, lCPI0_2@PAGE
Lloh3:
	ldr	q2, [x8, lCPI0_2@PAGEOFF]
	cmgt.2d	v2, v0, v2
	uzp1.4s	v1, v2, v1
Lloh4:
	adrp	x8, lCPI0_3@PAGE
Lloh5:
	ldr	q2, [x8, lCPI0_3@PAGEOFF]
	cmgt.2d	v2, v0, v2
Lloh6:
	adrp	x8, lCPI0_4@PAGE
Lloh7:
	ldr	q3, [x8, lCPI0_4@PAGEOFF]
	cmgt.2d	v0, v0, v3
	uzp1.4s	v0, v0, v2
	uzp1.8h	v0, v0, v1
Lloh8:
	adrp	x8, lCPI0_5@PAGE
Lloh9:
	ldr	q1, [x8, lCPI0_5@PAGEOFF]
	and.16b	v0, v0, v1
	addv.8h	h0, v0
	fmov	w10, s0
	and	w8, w10, #0xff
	ldr	x11, [x20]
	add	x9, x11, x9, lsl #3
	sub	x9, x9, #8
	tbz	w10, #0, LBB0_56
; %bb.55:                               ; %cond.load
	ldr	d0, [x9]
	movi.2d	v1, #0000000000000000
	movi.2d	v2, #0000000000000000
	tbz	w8, #1, LBB0_58
	b	LBB0_57
LBB0_56:
	movi.2d	v0, #0000000000000000
	movi.2d	v1, #0000000000000000
	movi.2d	v2, #0000000000000000
	tbz	w8, #1, LBB0_58
LBB0_57:                                ; %cond.load21
	add	x10, x9, #8
	ld1.d	{ v0 }[1], [x10]
LBB0_58:                                ; %else22
	tbnz	w8, #2, LBB0_62
; %bb.59:                               ; %else25
	tbnz	w8, #3, LBB0_63
LBB0_60:                                ; %else28
	tbz	w8, #4, LBB0_64
LBB0_61:                                ; %cond.load30
	add	x10, x9, #32
	mov.16b	v3, v2
	ld1.d	{ v2 }[0], [x10]
	tbz	w8, #5, LBB0_66
	b	LBB0_65
LBB0_62:                                ; %cond.load24
	add	x10, x9, #16
	ld1.d	{ v1 }[0], [x10]
	tbz	w8, #3, LBB0_60
LBB0_63:                                ; %cond.load27
	add	x10, x9, #24
	ld1.d	{ v1 }[1], [x10]
	tbnz	w8, #4, LBB0_61
LBB0_64:
	mov.16b	v3, v2
	tbz	w8, #5, LBB0_66
LBB0_65:                                ; %cond.load33
	add	x10, x9, #40
	ld1.d	{ v2 }[1], [x10]
LBB0_66:                                ; %else34
	tbz	w8, #6, LBB0_68
; %bb.67:                               ; %cond.load36
	add	x10, x9, #48
	ld1.d	{ v3 }[0], [x10]
LBB0_68:                                ; %else37
	mov.16b	v26, v19
	mov.16b	v25, v17
	mov.16b	v24, v7
	tbz	w8, #7, LBB0_70
; %bb.69:                               ; %cond.load39
	add	x8, x9, #56
	ld1.d	{ v3 }[1], [x8]
LBB0_70:                                ; %else40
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
	tbnz	w8, #0, LBB0_72
; %bb.71:                               ; %guard_pass1216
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
	orr.16b	v23, v0, v17
	bic.16b	v23, v4, v23
	bic.16b	v22, v5, v22
	bic.16b	v21, v6, v21
	bic.16b	v20, v7, v20
	fmla.2d	v28, v20, v20
	fmla.2d	v27, v21, v21
	fmla.2d	v29, v22, v22
	fmla.2d	v30, v23, v23
	mov	x8, #7025615418697973760        ; =0x6180000000000000
	dup.2d	v20, x8
	fmul.2d	v21, v7, v20
	fmul.2d	v22, v6, v20
	fmul.2d	v23, v5, v20
	fmul.2d	v20, v4, v20
	and.16b	v17, v20, v17
	and.16b	v18, v23, v18
	and.16b	v19, v22, v19
	and.16b	v16, v21, v16
	ldr	q20, [sp, #608]                 ; 16-byte Folded Reload
	fmla.2d	v20, v16, v16
	ldr	q16, [sp, #624]                 ; 16-byte Folded Reload
	fmla.2d	v16, v19, v19
	stp	q20, q16, [sp, #608]            ; 32-byte Folded Spill
	ldr	q16, [sp, #592]                 ; 16-byte Folded Reload
	fmla.2d	v16, v18, v18
	str	q16, [sp, #592]                 ; 16-byte Folded Spill
	ldr	q16, [sp, #576]                 ; 16-byte Folded Reload
	fmla.2d	v16, v17, v17
	str	q16, [sp, #576]                 ; 16-byte Folded Spill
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
	ldr	q4, [sp, #640]                  ; 16-byte Folded Reload
	fmla.2d	v4, v3, v3
	ldr	q3, [sp, #656]                  ; 16-byte Folded Reload
	fmla.2d	v3, v2, v2
	stp	q4, q3, [sp, #640]              ; 32-byte Folded Spill
	fmla.2d	v13, v1, v1
	fmla.2d	v9, v0, v0
	mov.16b	v7, v24
	mov.16b	v17, v25
	mov.16b	v19, v26
	b	LBB0_73
LBB0_72:                                ; %guard_pass1211
	fmla.2d	v27, v0, v0
	fmla.2d	v28, v1, v1
	fmla.2d	v29, v2, v2
	fmla.2d	v30, v3, v3
	mov.16b	v7, v24
	mov.16b	v17, v25
	mov.16b	v19, v26
LBB0_73:                                ; %L1042
	fadd.2d	v0, v7, v28
	fadd.2d	v1, v19, v30
	fadd.2d	v2, v31, v27
	fadd.2d	v3, v17, v29
	fadd.2d	v2, v2, v3
	fadd.2d	v0, v0, v1
	fadd.2d	v0, v2, v0
	faddp.2d	d1, v0
	ldp	q2, q0, [sp, #608]              ; 32-byte Folded Reload
	fcmeq.2d	v0, v0, #0.0
	fcmeq.2d	v2, v2, #0.0
	uzp1.4s	v0, v0, v2
	ldp	q3, q2, [sp, #576]              ; 32-byte Folded Reload
	fcmeq.2d	v2, v2, #0.0
	fcmeq.2d	v3, v3, #0.0
	uzp1.4s	v2, v2, v3
	uzp1.8h	v0, v0, v2
	mvn.16b	v0, v0
	ldp	q3, q2, [sp, #640]              ; 32-byte Folded Reload
	fcmeq.2d	v2, v2, #0.0
	fcmeq.2d	v3, v3, #0.0
	uzp1.4s	v2, v2, v3
	fcmeq.2d	v3, v13, #0.0
	fcmeq.2d	v4, v9, #0.0
	uzp1.4s	v3, v3, v4
	uzp1.8h	v2, v2, v3
	orn.16b	v0, v0, v2
	xtn.8b	v0, v0
	shl.8b	v0, v0, #7
	cmlt.8b	v0, v0, #0
	umaxv.8b	b0, v0
	fmov	w8, s0
	tbnz	w8, #0, LBB0_76
; %bb.74:                               ; %L1080
	fcmp	d1, #0.0
	b.mi	LBB0_78
; %bb.75:                               ; %L1084
	fsqrt	d0, d1
	b	LBB0_77
LBB0_76:                                ; %L1087
	str	x1, [sp, #728]
	ldr	q0, [sp, #624]                  ; 16-byte Folded Reload
	ldp	q3, q2, [sp, #592]              ; 32-byte Folded Reload
	fadd.2d	v0, v0, v3
	ldr	q3, [sp, #576]                  ; 16-byte Folded Reload
	fadd.2d	v2, v2, v3
	fadd.2d	v0, v0, v2
	faddp.2d	d0, v0
	ldp	q3, q2, [sp, #640]              ; 32-byte Folded Reload
	fadd.2d	v2, v2, v13
	fadd.2d	v3, v3, v9
	fadd.2d	v2, v2, v3
	faddp.2d	d2, v2
	mov	x8, #7025615418697973760        ; =0x6180000000000000
	fmov	d3, x8
	mov	x8, #2184245819274690560        ; =0x1e50000000000000
	fmov	d4, x8
	add	x0, sp, #728
	bl	_j_nrm2_combine_4663
LBB0_77:                                ; %common.ret
	add	sp, sp, #800
	ldp	x29, x30, [sp, #144]            ; 16-byte Folded Reload
	ldp	x20, x19, [sp, #128]            ; 16-byte Folded Reload
	ldp	x22, x21, [sp, #112]            ; 16-byte Folded Reload
	ldp	x24, x23, [sp, #96]             ; 16-byte Folded Reload
	ldp	x26, x25, [sp, #80]             ; 16-byte Folded Reload
	ldp	x28, x27, [sp, #64]             ; 16-byte Folded Reload
	ldp	d9, d8, [sp, #48]               ; 16-byte Folded Reload
	ldp	d11, d10, [sp, #32]             ; 16-byte Folded Reload
	ldp	d13, d12, [sp, #16]             ; 16-byte Folded Reload
	ldp	d15, d14, [sp], #160            ; 16-byte Folded Reload
	ret
LBB0_78:                                ; %L1082
Lloh10:
	adrp	x0, "l_jl_sym#sqrt#4668.jit"@PAGE
Lloh11:
	add	x0, x0, "l_jl_sym#sqrt#4668.jit"@PAGEOFF
	fmov	d0, d1
	bl	_j_throw_complex_domainerror_4667
	.loh AdrpLdr	Lloh8, Lloh9
	.loh AdrpAdrp	Lloh6, Lloh8
	.loh AdrpLdr	Lloh6, Lloh7
	.loh AdrpAdrp	Lloh4, Lloh6
	.loh AdrpLdr	Lloh4, Lloh5
	.loh AdrpAdrp	Lloh2, Lloh4
	.loh AdrpLdr	Lloh2, Lloh3
	.loh AdrpAdrp	Lloh0, Lloh2
	.loh AdrpLdr	Lloh0, Lloh1
	.loh AdrpAdd	Lloh10, Lloh11
                                        ; -- End function
	.section	__DATA,__const
	.p2align	3, 0x0                          ; @"+Core.Float64#4444"
"l_+Core.Float64#4444":
	.quad	"l_+Core.Float64#4444.jit"

.set "l_jl_sym#sqrt#4668.jit", 4364996256
.set "l_+Core.Tuple#4594.jit", 4562141392
.set "l_+Core.Float64#4444.jit", 4824572480
.subsections_via_symbols
