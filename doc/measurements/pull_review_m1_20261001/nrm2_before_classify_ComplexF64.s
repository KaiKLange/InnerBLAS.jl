	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.section	__TEXT,__literal16,16byte_literals
	.p2align	4, 0x0                          ; -- Begin function julia_vnrm2_4219
lCPI0_0:
	.quad	6                               ; 0x6
	.quad	7                               ; 0x7
lCPI0_1:
	.quad	4                               ; 0x4
	.quad	5                               ; 0x5
lCPI0_2:
	.quad	2                               ; 0x2
	.quad	3                               ; 0x3
lCPI0_3:
	.quad	0                               ; 0x0
	.quad	1                               ; 0x1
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
	.globl	_julia_vnrm2_4219
	.p2align	2
_julia_vnrm2_4219:                      ; @julia_vnrm2_4219
; Function Signature: vnrm2(Base.Val{4}, Base.Val{2}, Before.InnerBLAS.UnitStride, Array{Base.Complex{Float64}, 1}, Int64)
; %bb.0:                                ; %guard_exit322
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
	sub	sp, sp, #784
	mov	x20, x0
	;DEBUG_VALUE: vnrm2:x <- [$x20+0]
	mov	w23, #0                         ; =0x0
	movi.2d	v24, #0000000000000000
	movi.2d	v25, #0000000000000000
	movi.2d	v28, #0000000000000000
	movi.2d	v29, #0000000000000000
	mov	w24, #1                         ; =0x1
	movi.2d	v26, #0000000000000000
	movi.2d	v27, #0000000000000000
	movi.2d	v30, #0000000000000000
	mov	x26, #2184245819274690560       ; =0x1e50000000000000
	movi.2d	v0, #0000000000000000
	stp	q0, q0, [sp, #560]              ; 32-byte Folded Spill
	movi.2d	v17, #0000000000000000
	mov	x11, #6795931837702078464       ; =0x5e50000000000000
	movi.2d	v13, #0000000000000000
	mov	x27, #9223372036854775807       ; =0x7fffffffffffffff
	movi.2d	v20, #0000000000000000
	mov	x25, #-6917529027641081857      ; =0x9fffffffffffffff
	movi.2d	v21, #0000000000000000
	mov	x12, #2305843009213693952       ; =0x2000000000000000
	stp	q0, q0, [sp, #624]              ; 32-byte Folded Spill
	mov	x19, #7025615418697973760       ; =0x6180000000000000
	movi.2d	v8, #0000000000000000
	movi.2d	v9, #0000000000000000
	movi.2d	v23, #0000000000000000
	movi.2d	v16, #0000000000000000
	movi.2d	v19, #0000000000000000
	movi.2d	v6, #0000000000000000
	stp	q0, q0, [sp, #528]              ; 32-byte Folded Spill
	movi.2d	v22, #0000000000000000
	str	x1, [sp, #8]                    ; 8-byte Folded Spill
LBB0_1:                                 ; %L15
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_4 Depth 2
                                        ;       Child Loop BB0_7 Depth 3
                                        ;         Child Loop BB0_15 Depth 4
                                        ;         Child Loop BB0_11 Depth 4
                                        ;       Child Loop BB0_22 Depth 3
	add	x8, x24, #7
	cmp	x8, x1
	b.gt	LBB0_35
; %bb.2:                                ; %guard_exit372
                                        ;   in Loop: Header=BB0_1 Depth=1
	stp	q30, q29, [sp, #16]             ; 32-byte Folded Spill
	stp	q28, q27, [sp, #48]             ; 32-byte Folded Spill
	stp	q26, q25, [sp, #80]             ; 32-byte Folded Spill
	str	q24, [sp, #112]                 ; 16-byte Folded Spill
	mov	x10, #70368744177663            ; =0x3fffffffffff
	add	x8, x24, x10
	sub	x9, x1, x24
	cmp	x9, x10
	csel	x28, x8, x1, gt
	mov.16b	v24, v17
	b	LBB0_4
LBB0_3:                                 ;   in Loop: Header=BB0_4 Depth=2
	stp	q12, q30, [sp, #16]             ; 32-byte Folded Spill
	stp	q29, q28, [sp, #48]             ; 32-byte Folded Spill
	stp	q27, q26, [sp, #80]             ; 32-byte Folded Spill
	str	q25, [sp, #112]                 ; 16-byte Folded Spill
	ldr	q13, [sp, #592]                 ; 16-byte Folded Reload
LBB0_4:                                 ; %L47.outer
                                        ;   Parent Loop BB0_1 Depth=1
                                        ; =>  This Loop Header: Depth=2
                                        ;       Child Loop BB0_7 Depth 3
                                        ;         Child Loop BB0_15 Depth 4
                                        ;         Child Loop BB0_11 Depth 4
                                        ;       Child Loop BB0_22 Depth 3
	mov.16b	v25, v23
	mov.16b	v23, v16
	mov.16b	v27, v19
	mov.16b	v29, v6
	ldp	q28, q26, [sp, #544]            ; 32-byte Folded Reload
	ldr	q30, [sp, #528]                 ; 16-byte Folded Reload
	mov.16b	v11, v24
	mov.16b	v15, v20
	mov.16b	v12, v21
	ldp	q0, q14, [sp, #624]             ; 32-byte Folded Reload
	str	q0, [sp, #688]                  ; 16-byte Folded Spill
	mov	x21, x24
	mov	x8, x23
	b	LBB0_7
LBB0_5:                                 ;   in Loop: Header=BB0_7 Depth=3
	ldp	q0, q14, [sp, #624]             ; 32-byte Folded Reload
	str	q0, [sp, #688]                  ; 16-byte Folded Spill
	movi.2d	v0, #0000000000000000
	mov.16b	v11, v2
	mov.16b	v15, v20
	mov.16b	v12, v21
	movi.2d	v2, #0000000000000000
	mov.16b	v25, v23
	mov.16b	v23, v16
	movi.2d	v3, #0000000000000000
	mov.16b	v27, v19
	movi.2d	v4, #0000000000000000
	mov.16b	v29, v7
	movi.2d	v1, #0000000000000000
	ldp	q28, q26, [sp, #544]            ; 32-byte Folded Reload
	movi.2d	v5, #0000000000000000
	ldr	q30, [sp, #528]                 ; 16-byte Folded Reload
	movi.2d	v6, #0000000000000000
	movi.2d	v7, #0000000000000000
	mov	x21, x24
LBB0_6:                                 ; %L154
                                        ;   in Loop: Header=BB0_7 Depth=3
	ldr	q16, [sp, #656]                 ; 16-byte Folded Reload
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
	fmov	w9, s0
	mov	w8, #1                          ; =0x1
	tbnz	w9, #0, LBB0_19
LBB0_7:                                 ; %L47
                                        ;   Parent Loop BB0_1 Depth=1
                                        ;     Parent Loop BB0_4 Depth=2
                                        ; =>    This Loop Header: Depth=3
                                        ;         Child Loop BB0_15 Depth 4
                                        ;         Child Loop BB0_11 Depth 4
	mov	x23, x8
	mov	x24, x21
	ldr	q0, [sp, #688]                  ; 16-byte Folded Reload
	stp	q0, q14, [sp, #624]             ; 32-byte Folded Spill
	mov.16b	v21, v12
	mov.16b	v20, v15
	mov.16b	v2, v11
	stp	q30, q28, [sp, #528]            ; 32-byte Folded Spill
	str	q26, [sp, #560]                 ; 16-byte Folded Spill
	mov.16b	v7, v29
	mov.16b	v19, v27
	mov.16b	v16, v23
	mov.16b	v23, v25
	add	x8, x21, #7
	dup.2d	v0, x26
	str	q0, [sp, #512]                  ; 16-byte Folded Spill
	cmp	x8, x28
	b.gt	LBB0_28
; %bb.8:                                ; %L70
                                        ;   in Loop: Header=BB0_7 Depth=3
	add	x9, x24, #127
	cmp	x9, x28
	csel	x22, x9, x28, lt
	dup.2d	v0, x12
	stp	q13, q0, [sp, #592]             ; 32-byte Folded Spill
	dup.2d	v0, x11
	str	q0, [sp, #656]                  ; 16-byte Folded Spill
	stp	q9, q8, [sp, #480]              ; 32-byte Folded Spill
	stp	q23, q22, [sp, #448]            ; 32-byte Folded Spill
	stp	q20, q2, [sp, #416]             ; 32-byte Folded Spill
	stp	q16, q21, [sp, #384]            ; 32-byte Folded Spill
	stp	q7, q19, [sp, #352]             ; 32-byte Folded Spill
	cmp	x9, x8
	tbz	w23, #0, LBB0_12
; %bb.9:                                ; %guard_exit402
                                        ;   in Loop: Header=BB0_7 Depth=3
	b.lt	LBB0_5
; %bb.10:                               ; %guard_exit407.preheader
                                        ;   in Loop: Header=BB0_7 Depth=3
	ldr	x8, [x20]
	add	x8, x8, x24, lsl #4
	add	x8, x8, #48
	movi.2d	v1, #0000000000000000
	ldp	q0, q14, [sp, #624]             ; 32-byte Folded Reload
	str	q0, [sp, #688]                  ; 16-byte Folded Spill
	movi.2d	v5, #0000000000000000
	mov.16b	v11, v2
	mov.16b	v15, v20
	mov.16b	v12, v21
	mov	x9, x24
	movi.2d	v6, #0000000000000000
	movi.2d	v7, #0000000000000000
	movi.2d	v0, #0000000000000000
	movi.2d	v2, #0000000000000000
	movi.2d	v3, #0000000000000000
	movi.2d	v4, #0000000000000000
LBB0_11:                                ; %guard_exit407
                                        ;   Parent Loop BB0_1 Depth=1
                                        ;     Parent Loop BB0_4 Depth=2
                                        ;       Parent Loop BB0_7 Depth=3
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
	fmla.2d	v13, v16, v16
	fmla.2d	v11, v17, v17
	fmla.2d	v15, v21, v21
	fmla.2d	v12, v20, v20
	fmla.2d	v8, v24, v24
	mov.16b	v10, v12
	ldr	q12, [sp, #688]                 ; 16-byte Folded Reload
	fmla.2d	v12, v25, v25
	fmla.2d	v9, v29, v29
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
	dup.2d	v16, x27
	add.2d	v17, v18, v16
	add.2d	v18, v19, v16
	add.2d	v19, v22, v16
	add.2d	v20, v23, v16
	dup.2d	v21, x25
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
	add	x21, x9, #8
	add	x10, x9, #15
	cmgt.2d	v21, v21, v22
	add	x8, x8, #128
	orr.16b	v17, v21, v17
	str	q12, [sp, #688]                 ; 16-byte Folded Spill
	mov.16b	v25, v12
	mov.16b	v12, v10
	orr.16b	v18, v23, v18
	mov.16b	v23, v8
	mov.16b	v27, v9
	orr.16b	v19, v24, v19
	mov.16b	v29, v14
	orr.16b	v16, v16, v20
	mov.16b	v26, v11
	orr.16b	v4, v4, v16
	mov.16b	v28, v13
	mov.16b	v30, v15
	orr.16b	v3, v3, v19
	mov.16b	v22, v10
	orr.16b	v2, v2, v18
	mov	x9, x21
	orr.16b	v0, v0, v17
	cmp	x10, x22
	b.le	LBB0_11
	b	LBB0_6
LBB0_12:                                ; %guard_exit712
                                        ;   in Loop: Header=BB0_7 Depth=3
	b.ge	LBB0_14
; %bb.13:                               ;   in Loop: Header=BB0_7 Depth=3
	ldp	q0, q14, [sp, #624]             ; 32-byte Folded Reload
	str	q0, [sp, #688]                  ; 16-byte Folded Spill
	mov	x8, #9218868437227405312        ; =0x7ff0000000000000
	dup.2d	v31, x8
	mov.16b	v11, v2
	movi.2d	v1, #0000000000000000
	mov.16b	v15, v20
	mov.16b	v12, v21
	ldp	q28, q26, [sp, #544]            ; 32-byte Folded Reload
	ldr	q30, [sp, #528]                 ; 16-byte Folded Reload
	mov.16b	v25, v23
	mov.16b	v23, v16
	mov.16b	v27, v19
	mov.16b	v29, v7
	mov.16b	v3, v31
	mov.16b	v2, v31
	mov.16b	v4, v31
	movi.2d	v6, #0000000000000000
	movi.2d	v5, #0000000000000000
	movi.2d	v7, #0000000000000000
	mov	x21, x24
	b	LBB0_16
LBB0_14:                                ; %guard_exit717.preheader
                                        ;   in Loop: Header=BB0_7 Depth=3
	ldr	x8, [x20]
	add	x8, x8, x24, lsl #4
	add	x8, x8, #48
	mov	x9, #9218868437227405312        ; =0x7ff0000000000000
	dup.2d	v31, x9
	movi.2d	v1, #0000000000000000
	ldp	q3, q14, [sp, #624]             ; 32-byte Folded Reload
	str	q3, [sp, #688]                  ; 16-byte Folded Spill
	mov.16b	v11, v2
	mov.16b	v15, v20
	mov.16b	v12, v21
	mov	x9, x24
	movi.2d	v6, #0000000000000000
	movi.2d	v5, #0000000000000000
	movi.2d	v7, #0000000000000000
	mov.16b	v3, v31
	mov.16b	v2, v31
	mov.16b	v4, v31
LBB0_15:                                ; %guard_exit717
                                        ;   Parent Loop BB0_1 Depth=1
                                        ;     Parent Loop BB0_4 Depth=2
                                        ;       Parent Loop BB0_7 Depth=3
                                        ; =>      This Inner Loop Header: Depth=4
	str	q31, [sp, #672]                 ; 16-byte Folded Spill
	ldp	q20, q19, [x8, #-64]
	fabs.2d	v23, v20
	fabs.2d	v24, v19
	ldp	q22, q21, [x8, #-32]
	fabs.2d	v25, v22
	fabs.2d	v26, v21
	ldp	q27, q17, [x8]
	fabs.2d	v28, v27
	fabs.2d	v29, v17
	ldp	q18, q16, [x8, #32]
	fabs.2d	v30, v18
	fabs.2d	v31, v16
	mov.16b	v10, v11
	mov.16b	v11, v8
	facgt.2d	v8, v21, v16
	bsl.16b	v8, v26, v31
	mov.16b	v0, v12
	mov.16b	v12, v15
	mov.16b	v15, v14
	mov.16b	v14, v13
	mov.16b	v13, v9
	fcmgt.2d	v9, v7, v8
	bif.16b	v7, v8, v9
	facgt.2d	v8, v22, v18
	bsl.16b	v8, v25, v30
	fcmgt.2d	v9, v5, v8
	bif.16b	v5, v8, v9
	facgt.2d	v8, v19, v17
	bsl.16b	v8, v24, v29
	fcmgt.2d	v9, v6, v8
	bif.16b	v6, v8, v9
	facgt.2d	v8, v20, v27
	bsl.16b	v8, v23, v28
	fcmgt.2d	v9, v1, v8
	bif.16b	v1, v8, v9
	mov.16b	v9, v13
	mov.16b	v13, v14
	mov.16b	v14, v15
	mov.16b	v15, v12
	mov.16b	v12, v0
	facgt.2d	v8, v16, v21
	bif.16b	v26, v31, v8
	mov.16b	v8, v11
	mov.16b	v11, v10
	facgt.2d	v31, v18, v22
	bif.16b	v25, v30, v31
	facgt.2d	v30, v17, v19
	bif.16b	v24, v29, v30
	facgt.2d	v29, v27, v20
	bif.16b	v23, v28, v29
	fmla.2d	v13, v19, v19
	fmla.2d	v11, v20, v20
	fmla.2d	v15, v22, v22
	fmla.2d	v12, v21, v21
	ldp	q31, q21, [sp, #672]            ; 32-byte Folded Reload
	fmla.2d	v21, v27, v27
	fcmgt.2d	v19, v26, v4
	bif.16b	v4, v26, v19
	fcmgt.2d	v19, v23, v31
	fcmgt.2d	v20, v25, v2
	bif.16b	v2, v25, v20
	fcmgt.2d	v20, v24, v3
	bif.16b	v3, v24, v20
	bif.16b	v31, v23, v19
	add	x21, x9, #8
	add	x10, x9, #15
	add	x8, x8, #128
	mov.16b	v26, v11
	mov.16b	v28, v13
	mov.16b	v30, v15
	mov.16b	v22, v12
	str	q21, [sp, #688]                 ; 16-byte Folded Spill
	mov.16b	v25, v21
	fmla.2d	v8, v17, v17
	mov.16b	v23, v8
	fmla.2d	v9, v18, v18
	mov.16b	v27, v9
	fmla.2d	v14, v16, v16
	mov.16b	v29, v14
	mov	x9, x21
	cmp	x10, x22
	b.le	LBB0_15
LBB0_16:                                ; %L231
                                        ;   in Loop: Header=BB0_7 Depth=3
	ldr	q16, [sp, #656]                 ; 16-byte Folded Reload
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
	tbnz	w8, #0, LBB0_19
; %bb.17:                               ; %L245
                                        ;   in Loop: Header=BB0_7 Depth=3
	mov	w8, #0                          ; =0x0
	ldr	q5, [sp, #608]                  ; 16-byte Folded Reload
	fcmge.2d	v1, v3, v5
	fcmge.2d	v0, v31, v5
	uzp1.4s	v0, v0, v1
	fcmge.2d	v1, v2, v5
	fcmge.2d	v2, v4, v5
	uzp1.4s	v1, v1, v2
	uzp1.8h	v0, v0, v1
	mvn.16b	v0, v0
	xtn.8b	v0, v0
	umaxv.8b	b0, v0
	fmov	w9, s0
	tbz	w9, #0, LBB0_7
; %bb.18:                               ; %guard_exit457
                                        ;   in Loop: Header=BB0_7 Depth=3
	ldr	q0, [sp, #608]                  ; 16-byte Folded Reload
	stp	q0, q0, [sp, #752]
	stp	q0, q0, [sp, #720]
	add	x3, sp, #720
	mov	x0, x20
	mov	x1, x24
	mov	x2, x22
	str	q8, [sp, #672]                  ; 16-byte Folded Spill
	stp	q11, q9, [sp, #320]             ; 32-byte Folded Spill
	stp	q14, q13, [sp, #288]            ; 32-byte Folded Spill
	stp	q12, q15, [sp, #256]            ; 32-byte Folded Spill
	stp	q23, q25, [sp, #224]            ; 32-byte Folded Spill
	stp	q27, q26, [sp, #192]            ; 32-byte Folded Spill
	stp	q29, q28, [sp, #160]            ; 32-byte Folded Spill
	stp	q22, q30, [sp, #128]            ; 32-byte Folded Spill
	bl	_j_nrm2_has_small_4319
	ldp	q22, q30, [sp, #128]            ; 32-byte Folded Reload
	ldp	q29, q28, [sp, #160]            ; 32-byte Folded Reload
	ldp	q27, q26, [sp, #192]            ; 32-byte Folded Reload
	ldp	q23, q25, [sp, #224]            ; 32-byte Folded Reload
	ldp	q12, q15, [sp, #256]            ; 32-byte Folded Reload
	ldp	q14, q13, [sp, #288]            ; 32-byte Folded Reload
	ldp	q11, q9, [sp, #320]             ; 32-byte Folded Reload
	ldr	q8, [sp, #672]                  ; 16-byte Folded Reload
	mov	x12, #2305843009213693952       ; =0x2000000000000000
	mov	x11, #6795931837702078464       ; =0x5e50000000000000
	mov	w8, #1                          ; =0x1
	tbz	w0, #0, LBB0_7
LBB0_19:                                ; %L260.preheader
                                        ;   in Loop: Header=BB0_4 Depth=2
	lsl	x8, x24, #4
	ldp	q26, q25, [sp, #96]             ; 32-byte Folded Reload
	ldp	q28, q27, [sp, #64]             ; 32-byte Folded Reload
	ldp	q30, q29, [sp, #32]             ; 32-byte Folded Reload
	ldr	q12, [sp, #16]                  ; 16-byte Folded Reload
	ldp	q9, q8, [sp, #480]              ; 32-byte Folded Reload
	ldp	q23, q22, [sp, #448]            ; 32-byte Folded Reload
	ldp	q20, q24, [sp, #416]            ; 32-byte Folded Reload
	ldp	q16, q21, [sp, #384]            ; 32-byte Folded Reload
	ldp	q6, q19, [sp, #352]             ; 32-byte Folded Reload
	b	LBB0_22
LBB0_20:                                ; %guard_pass606
                                        ;   in Loop: Header=BB0_22 Depth=3
	ldr	q16, [sp, #656]                 ; 16-byte Folded Reload
	fcmgt.2d	v5, v3, v16
	fcmgt.2d	v6, v2, v16
	fcmgt.2d	v7, v1, v16
	fcmgt.2d	v16, v4, v16
	ldr	q20, [sp, #608]                 ; 16-byte Folded Reload
	fcmgt.2d	v17, v20, v3
	fcmgt.2d	v18, v20, v2
	fcmgt.2d	v19, v20, v1
	fcmgt.2d	v20, v20, v4
	orr.16b	v21, v16, v20
	orr.16b	v22, v7, v19
	orr.16b	v23, v6, v18
	mov.16b	v11, v24
	mov.16b	v31, v30
	mov.16b	v30, v29
	mov.16b	v29, v28
	mov.16b	v28, v27
	mov.16b	v27, v26
	mov.16b	v26, v25
	ldr	q14, [sp, #512]                 ; 16-byte Folded Reload
	fmul.2d	v24, v2, v14
	and.16b	v6, v24, v6
	fmul.2d	v24, v1, v14
	and.16b	v7, v24, v7
	fmul.2d	v24, v4, v14
	and.16b	v16, v24, v16
	fmul.2d	v24, v3, v14
	mov.16b	v26, v27
	mov.16b	v27, v28
	mov.16b	v28, v29
	mov.16b	v29, v30
	mov.16b	v30, v31
	and.16b	v24, v24, v5
	orr.16b	v5, v5, v17
	bic.16b	v5, v3, v5
	bic.16b	v23, v2, v23
	bic.16b	v22, v1, v22
	bic.16b	v21, v4, v21
	fmul.2d	v4, v4, v0
	fmul.2d	v1, v1, v0
	fmul.2d	v2, v2, v0
	fmul.2d	v0, v3, v0
	and.16b	v0, v0, v17
	and.16b	v2, v2, v18
	and.16b	v1, v1, v19
	and.16b	v3, v4, v20
	fmla.2d	v26, v3, v3
	fmla.2d	v25, v1, v1
	fmla.2d	v29, v2, v2
	fmla.2d	v30, v0, v0
	fmla.2d	v8, v21, v21
	ldr	q0, [sp, #624]                  ; 16-byte Folded Reload
	fmla.2d	v0, v22, v22
	str	q0, [sp, #624]                  ; 16-byte Folded Spill
	fmla.2d	v9, v23, v23
	ldr	q0, [sp, #640]                  ; 16-byte Folded Reload
	fmla.2d	v0, v5, v5
	str	q0, [sp, #640]                  ; 16-byte Folded Spill
	fmla.2d	v28, v16, v16
	fmla.2d	v27, v7, v7
	fmla.2d	v12, v6, v6
	ldr	q0, [sp, #576]                  ; 16-byte Folded Reload
	fmla.2d	v0, v24, v24
	str	q0, [sp, #576]                  ; 16-byte Folded Spill
	mov.16b	v24, v11
LBB0_21:                                ; %guard_exit517
                                        ;   in Loop: Header=BB0_22 Depth=3
	add	x24, x24, #8
	add	x8, x8, #128
	ldp	q23, q6, [sp, #624]             ; 32-byte Folded Reload
	mov.16b	v16, v8
	mov.16b	v19, v9
	ldr	q0, [sp, #592]                  ; 16-byte Folded Reload
	stp	q0, q24, [sp, #544]             ; 32-byte Folded Spill
	mov.16b	v20, v13
	str	q13, [sp, #528]                 ; 16-byte Folded Spill
	mov.16b	v21, v10
	mov.16b	v22, v10
LBB0_22:                                ; %L260
                                        ;   Parent Loop BB0_1 Depth=1
                                        ;     Parent Loop BB0_4 Depth=2
                                        ; =>    This Inner Loop Header: Depth=3
	add	x9, x24, #7
	cmp	x9, x22
	b.gt	LBB0_3
; %bb.23:                               ; %L288
                                        ;   in Loop: Header=BB0_22 Depth=3
	ldr	x9, [x20]
	add	x10, x9, x8
	ldp	q6, q5, [x10, #16]
	ldp	q16, q7, [x10, #-16]
	fabs.2d	v2, v16
	fabs.2d	v1, v7
	fabs.2d	v3, v6
	fabs.2d	v4, v5
	ldr	q18, [sp, #608]                 ; 16-byte Folded Reload
	fcmge.2d	v0, v4, v18
	fcmge.2d	v17, v3, v18
	uzp1.4s	v0, v17, v0
	fcmge.2d	v17, v1, v18
	fcmge.2d	v18, v2, v18
	uzp1.4s	v17, v18, v17
	uzp1.8h	v0, v17, v0
	fcmeq.2d	v17, v5, #0.0
	fcmeq.2d	v18, v6, #0.0
	uzp1.4s	v17, v18, v17
	fcmeq.2d	v18, v7, #0.0
	fcmeq.2d	v19, v16, #0.0
	uzp1.4s	v18, v19, v18
	uzp1.8h	v17, v18, v17
	orr.16b	v0, v0, v17
	ldr	q19, [sp, #656]                 ; 16-byte Folded Reload
	fcmge.2d	v17, v19, v4
	fcmge.2d	v18, v19, v3
	uzp1.4s	v17, v18, v17
	fcmge.2d	v18, v19, v1
	fcmge.2d	v19, v19, v2
	uzp1.4s	v18, v19, v18
	uzp1.8h	v17, v18, v17
	and.16b	v0, v0, v17
	xtn.8b	v0, v0
	shl.8b	v0, v0, #7
	cmlt.8b	v0, v0, #0
	uminv.8b	b0, v0
	fmov	w10, s0
	dup.2d	v0, x19
	tbnz	w10, #0, LBB0_25
; %bb.24:                               ; %guard_pass546
                                        ;   in Loop: Header=BB0_22 Depth=3
	ldr	q16, [sp, #656]                 ; 16-byte Folded Reload
	fcmgt.2d	v5, v4, v16
	fcmgt.2d	v6, v3, v16
	fcmgt.2d	v7, v2, v16
	fcmgt.2d	v16, v1, v16
	ldr	q22, [sp, #608]                 ; 16-byte Folded Reload
	fcmgt.2d	v17, v22, v4
	fcmgt.2d	v18, v22, v3
	fcmgt.2d	v19, v22, v2
	mov.16b	v13, v20
	fcmgt.2d	v20, v22, v1
	mov.16b	v10, v21
	ldr	q22, [sp, #512]                 ; 16-byte Folded Reload
	fmul.2d	v21, v4, v22
	and.16b	v21, v21, v5
	orr.16b	v5, v5, v17
	bic.16b	v5, v4, v5
	fmul.2d	v4, v4, v0
	and.16b	v4, v4, v17
	fmul.2d	v17, v3, v22
	and.16b	v17, v17, v6
	orr.16b	v6, v6, v18
	bic.16b	v6, v3, v6
	fmul.2d	v3, v3, v0
	and.16b	v3, v3, v18
	fmul.2d	v18, v2, v22
	and.16b	v18, v18, v7
	orr.16b	v7, v7, v19
	bic.16b	v7, v2, v7
	fmul.2d	v2, v2, v0
	and.16b	v2, v2, v19
	fmul.2d	v19, v1, v22
	and.16b	v19, v19, v16
	orr.16b	v16, v16, v20
	bic.16b	v16, v1, v16
	fmul.2d	v1, v1, v0
	and.16b	v1, v1, v20
	fmla.2d	v26, v1, v1
	fmla.2d	v25, v2, v2
	fmla.2d	v29, v3, v3
	fmla.2d	v30, v4, v4
	ldr	q1, [sp, #592]                  ; 16-byte Folded Reload
	fmla.2d	v1, v16, v16
	str	q1, [sp, #592]                  ; 16-byte Folded Spill
	fmla.2d	v24, v7, v7
	fmla.2d	v13, v6, v6
	fmla.2d	v10, v5, v5
	fmla.2d	v28, v19, v19
	fmla.2d	v27, v18, v18
	fmla.2d	v12, v17, v17
	ldr	q1, [sp, #576]                  ; 16-byte Folded Reload
	fmla.2d	v1, v21, v21
	str	q1, [sp, #576]                  ; 16-byte Folded Spill
	b	LBB0_26
LBB0_25:                                ; %guard_pass541
                                        ;   in Loop: Header=BB0_22 Depth=3
	fmla.2d	v24, v16, v16
	ldr	q1, [sp, #592]                  ; 16-byte Folded Reload
	fmla.2d	v1, v7, v7
	str	q1, [sp, #592]                  ; 16-byte Folded Spill
	fmla.2d	v20, v6, v6
	mov.16b	v13, v20
	fmla.2d	v21, v5, v5
	mov.16b	v10, v21
LBB0_26:                                ; %L368
                                        ;   in Loop: Header=BB0_22 Depth=3
	add	x9, x9, x8
	ldp	q6, q5, [x9, #80]
	ldp	q16, q7, [x9, #48]
	fabs.2d	v1, v16
	fabs.2d	v4, v7
	fabs.2d	v2, v6
	fabs.2d	v3, v5
	ldr	q19, [sp, #608]                 ; 16-byte Folded Reload
	fcmge.2d	v17, v3, v19
	fcmge.2d	v18, v2, v19
	uzp1.4s	v17, v18, v17
	fcmge.2d	v18, v4, v19
	fcmge.2d	v19, v1, v19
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
	ldr	q20, [sp, #656]                 ; 16-byte Folded Reload
	fcmge.2d	v18, v20, v3
	fcmge.2d	v19, v20, v2
	uzp1.4s	v18, v19, v18
	fcmge.2d	v19, v20, v4
	fcmge.2d	v20, v20, v1
	uzp1.4s	v19, v20, v19
	uzp1.8h	v18, v19, v18
	and.16b	v17, v17, v18
	xtn.8b	v17, v17
	shl.8b	v17, v17, #7
	cmlt.8b	v17, v17, #0
	uminv.8b	b17, v17
	fmov	w9, s17
	tbz	w9, #0, LBB0_20
; %bb.27:                               ; %guard_pass601
                                        ;   in Loop: Header=BB0_22 Depth=3
	ldr	q0, [sp, #624]                  ; 16-byte Folded Reload
	fmla.2d	v0, v16, v16
	str	q0, [sp, #624]                  ; 16-byte Folded Spill
	fmla.2d	v8, v7, v7
	fmla.2d	v9, v6, v6
	ldr	q0, [sp, #640]                  ; 16-byte Folded Reload
	fmla.2d	v0, v5, v5
	str	q0, [sp, #640]                  ; 16-byte Folded Spill
	b	LBB0_21
LBB0_28:                                ; %L466
                                        ;   in Loop: Header=BB0_1 Depth=1
	mov.16b	v18, v2
	mov	x8, #9191846839463182336        ; =0x7f90000000000000
	dup.2d	v0, x8
	ldp	q25, q24, [sp, #96]             ; 32-byte Folded Reload
	fcmgt.2d	v2, v25, v0
	fcmgt.2d	v3, v24, v0
	uzp1.4s	v5, v3, v2
	ldp	q29, q28, [sp, #32]             ; 32-byte Folded Reload
	fcmgt.2d	v4, v28, v0
	fcmgt.2d	v1, v29, v0
	uzp1.4s	v6, v4, v1
	uzp1.8h	v5, v5, v6
	xtn.8b	v5, v5
	umaxv.8b	b5, v5
	fmov	w8, s5
	ldr	x1, [sp, #8]                    ; 8-byte Folded Reload
	ldp	q27, q26, [sp, #64]             ; 32-byte Folded Reload
	ldr	q30, [sp, #16]                  ; 16-byte Folded Reload
	tbz	w8, #0, LBB0_30
; %bb.29:                               ; %guard_pass751
                                        ;   in Loop: Header=BB0_1 Depth=1
	mov	x8, #2188749418902061056        ; =0x1e60000000000000
	dup.2d	v5, x8
	fmul.2d	v6, v25, v5
	fmul.2d	v7, v24, v5
	fmul.2d	v16, v28, v5
	fmul.2d	v17, v29, v5
	and.16b	v17, v17, v1
	and.16b	v16, v16, v4
	and.16b	v7, v7, v3
	and.16b	v6, v6, v2
	fmla.2d	v13, v5, v6
	fmla.2d	v18, v5, v7
	fmla.2d	v20, v5, v16
	fmla.2d	v21, v5, v17
	bic.16b	v25, v25, v2
	bic.16b	v24, v24, v3
	bic.16b	v28, v28, v4
	stp	q13, q18, [sp, #544]            ; 32-byte Folded Spill
	str	q20, [sp, #528]                 ; 16-byte Folded Spill
	mov.16b	v22, v21
	bic.16b	v29, v29, v1
	ldp	q23, q7, [sp, #624]             ; 32-byte Folded Reload
	mov.16b	v16, v8
	mov.16b	v19, v9
LBB0_30:                                ; %guard_exit792
                                        ;   in Loop: Header=BB0_1 Depth=1
	fcmgt.2d	v1, v13, v0
	fcmgt.2d	v2, v18, v0
	uzp1.4s	v5, v2, v1
	fcmgt.2d	v3, v20, v0
	fcmgt.2d	v4, v21, v0
	uzp1.4s	v6, v3, v4
	uzp1.8h	v5, v5, v6
	xtn.8b	v5, v5
	umaxv.8b	b5, v5
	fmov	w8, s5
	tbz	w8, #0, LBB0_32
; %bb.31:                               ; %guard_pass831
                                        ;   in Loop: Header=BB0_1 Depth=1
	ldr	q19, [sp, #512]                 ; 16-byte Folded Reload
	fmul.2d	v5, v13, v19
	fmul.2d	v6, v18, v19
	fmul.2d	v7, v20, v19
	fmul.2d	v16, v21, v19
	and.16b	v16, v16, v4
	and.16b	v7, v7, v3
	and.16b	v6, v6, v2
	and.16b	v5, v5, v1
	fmla.2d	v27, v19, v5
	fmla.2d	v26, v19, v6
	fmla.2d	v30, v19, v7
	bic.16b	v10, v13, v1
	bic.16b	v17, v18, v2
	bic.16b	v20, v20, v3
	bic.16b	v22, v21, v4
	stp	q10, q17, [sp, #544]            ; 32-byte Folded Spill
	mov.16b	v13, v10
	str	q20, [sp, #528]                 ; 16-byte Folded Spill
	mov.16b	v21, v22
	ldr	q1, [sp, #576]                  ; 16-byte Folded Reload
	fmla.2d	v1, v19, v16
	str	q1, [sp, #576]                  ; 16-byte Folded Spill
	ldp	q23, q6, [sp, #624]             ; 32-byte Folded Reload
	mov.16b	v16, v8
	mov.16b	v19, v9
	b	LBB0_33
LBB0_32:                                ;   in Loop: Header=BB0_1 Depth=1
	mov.16b	v17, v18
	mov.16b	v6, v7
LBB0_33:                                ; %L554
                                        ;   in Loop: Header=BB0_1 Depth=1
	fcmgt.2d	v1, v8, v0
	ldp	q2, q5, [sp, #624]              ; 32-byte Folded Reload
	fcmgt.2d	v2, v2, v0
	uzp1.4s	v4, v2, v1
	fcmgt.2d	v3, v9, v0
	fcmgt.2d	v0, v5, v0
	uzp1.4s	v5, v3, v0
	uzp1.8h	v4, v4, v5
	xtn.8b	v4, v4
	umaxv.8b	b4, v4
	fmov	w8, s4
	tbz	w8, #0, LBB0_1
; %bb.34:                               ; %guard_pass831.1
                                        ;   in Loop: Header=BB0_1 Depth=1
	ldr	q18, [sp, #512]                 ; 16-byte Folded Reload
	fmul.2d	v4, v8, v18
	ldp	q23, q22, [sp, #624]            ; 32-byte Folded Reload
	fmul.2d	v5, v23, v18
	fmul.2d	v6, v9, v18
	fmul.2d	v7, v22, v18
	and.16b	v7, v7, v0
	and.16b	v6, v6, v3
	and.16b	v5, v5, v2
	and.16b	v4, v4, v1
	fmla.2d	v27, v18, v4
	fmla.2d	v26, v18, v5
	fmla.2d	v30, v18, v6
	bic.16b	v8, v8, v1
	bic.16b	v23, v23, v2
	bic.16b	v9, v9, v3
	bic.16b	v22, v22, v0
	stp	q23, q22, [sp, #624]            ; 32-byte Folded Spill
	mov.16b	v16, v8
	mov.16b	v19, v9
	mov.16b	v6, v22
	ldr	q0, [sp, #576]                  ; 16-byte Folded Reload
	fmla.2d	v0, v18, v7
	stp	q17, q0, [sp, #560]             ; 32-byte Folded Spill
	stp	q20, q13, [sp, #528]            ; 32-byte Folded Spill
	mov.16b	v22, v21
	b	LBB0_1
LBB0_35:                                ; %L577
	add	x8, x24, #3
	cmp	x8, x1
	b.gt	LBB0_39
; %bb.36:                               ; %L581
	mov.16b	v12, v6
	mov.16b	v10, v19
	mov.16b	v9, v16
	ldr	x8, [x20]
	add	x8, x8, x24, lsl #4
	ldp	q5, q4, [x8, #16]
	ldp	q7, q6, [x8, #-16]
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
	tbnz	w8, #0, LBB0_38
; %bb.37:                               ; %guard_pass846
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
	mov.16b	v31, v22
	orr.16b	v22, v5, v18
	mov.16b	v8, v23
	orr.16b	v23, v4, v17
	bic.16b	v23, v2, v23
	bic.16b	v22, v1, v22
	bic.16b	v21, v0, v21
	bic.16b	v20, v3, v20
	ldr	q11, [sp, #544]                 ; 16-byte Folded Reload
	fmla.2d	v11, v20, v20
	ldr	q20, [sp, #560]                 ; 16-byte Folded Reload
	fmla.2d	v20, v21, v21
	stp	q11, q20, [sp, #544]            ; 32-byte Folded Spill
	ldr	q20, [sp, #528]                 ; 16-byte Folded Reload
	fmla.2d	v20, v22, v22
	str	q20, [sp, #528]                 ; 16-byte Folded Spill
	fmla.2d	v31, v23, v23
	mov	x8, #7025615418697973760        ; =0x6180000000000000
	dup.2d	v20, x8
	fmul.2d	v21, v3, v20
	fmul.2d	v22, v0, v20
	fmul.2d	v23, v1, v20
	fmul.2d	v20, v2, v20
	and.16b	v17, v20, v17
	and.16b	v18, v23, v18
	mov.16b	v23, v8
	and.16b	v19, v22, v19
	mov.16b	v22, v31
	and.16b	v16, v21, v16
	fmla.2d	v25, v16, v16
	fmla.2d	v24, v19, v19
	fmla.2d	v28, v18, v18
	fmla.2d	v29, v17, v17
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
	fmla.2d	v27, v3, v3
	fmla.2d	v26, v0, v0
	fmla.2d	v30, v1, v1
	ldr	q0, [sp, #576]                  ; 16-byte Folded Reload
	fmla.2d	v0, v2, v2
	str	q0, [sp, #576]                  ; 16-byte Folded Spill
	mov.16b	v16, v9
	mov.16b	v19, v10
	mov.16b	v6, v12
	b	LBB0_39
LBB0_38:                                ; %guard_pass841
	ldr	q0, [sp, #560]                  ; 16-byte Folded Reload
	fmla.2d	v0, v7, v7
	str	q0, [sp, #560]                  ; 16-byte Folded Spill
	ldr	q0, [sp, #544]                  ; 16-byte Folded Reload
	fmla.2d	v0, v6, v6
	str	q0, [sp, #544]                  ; 16-byte Folded Spill
	ldr	q0, [sp, #528]                  ; 16-byte Folded Reload
	fmla.2d	v0, v5, v5
	str	q0, [sp, #528]                  ; 16-byte Folded Spill
	fmla.2d	v22, v4, v4
	mov.16b	v16, v9
	mov.16b	v19, v10
	mov.16b	v6, v12
LBB0_39:                                ; %pass256
	sub	x8, x1, x24
	add	x9, x8, #1
	add	x10, x8, #4
	cmp	x9, #0
	csinc	x8, x10, x8, lt
	and	x8, x8, #0xfffffffffffffffc
	add	x9, x8, x24
	subs	x8, x1, x9
	b.lt	LBB0_59
; %bb.40:                               ; %L715
	lsl	x8, x8, #1
	add	x8, x8, #2
	dup.2d	v0, x8
Lloh0:
	adrp	x8, lCPI0_0@PAGE
Lloh1:
	ldr	q1, [x8, lCPI0_0@PAGEOFF]
	cmgt.2d	v1, v0, v1
Lloh2:
	adrp	x8, lCPI0_1@PAGE
Lloh3:
	ldr	q2, [x8, lCPI0_1@PAGEOFF]
	cmgt.2d	v2, v0, v2
	uzp1.4s	v1, v2, v1
Lloh4:
	adrp	x8, lCPI0_2@PAGE
Lloh5:
	ldr	q2, [x8, lCPI0_2@PAGEOFF]
	cmgt.2d	v2, v0, v2
Lloh6:
	adrp	x8, lCPI0_3@PAGE
Lloh7:
	ldr	q3, [x8, lCPI0_3@PAGEOFF]
	cmgt.2d	v0, v0, v3
	uzp1.4s	v0, v0, v2
	uzp1.8h	v0, v0, v1
Lloh8:
	adrp	x8, lCPI0_4@PAGE
Lloh9:
	ldr	q1, [x8, lCPI0_4@PAGEOFF]
	and.16b	v0, v0, v1
	addv.8h	h0, v0
	fmov	w10, s0
	and	w8, w10, #0xff
	ldr	x11, [x20]
	add	x9, x11, x9, lsl #4
	sub	x9, x9, #16
	tbz	w10, #0, LBB0_42
; %bb.41:                               ; %cond.load
	ldr	d0, [x9]
	movi.2d	v1, #0000000000000000
	movi.2d	v2, #0000000000000000
	tbz	w8, #1, LBB0_44
	b	LBB0_43
LBB0_42:
	movi.2d	v0, #0000000000000000
	movi.2d	v1, #0000000000000000
	movi.2d	v2, #0000000000000000
	tbz	w8, #1, LBB0_44
LBB0_43:                                ; %cond.load15
	add	x10, x9, #8
	ld1.d	{ v0 }[1], [x10]
LBB0_44:                                ; %else16
	tbnz	w8, #2, LBB0_48
; %bb.45:                               ; %else19
	tbnz	w8, #3, LBB0_49
LBB0_46:                                ; %else22
	tbz	w8, #4, LBB0_50
LBB0_47:                                ; %cond.load24
	add	x10, x9, #32
	mov.16b	v3, v2
	ld1.d	{ v2 }[0], [x10]
	tbz	w8, #5, LBB0_52
	b	LBB0_51
LBB0_48:                                ; %cond.load18
	add	x10, x9, #16
	ld1.d	{ v1 }[0], [x10]
	tbz	w8, #3, LBB0_46
LBB0_49:                                ; %cond.load21
	add	x10, x9, #24
	ld1.d	{ v1 }[1], [x10]
	tbnz	w8, #4, LBB0_47
LBB0_50:
	mov.16b	v3, v2
	tbz	w8, #5, LBB0_52
LBB0_51:                                ; %cond.load27
	add	x10, x9, #40
	ld1.d	{ v2 }[1], [x10]
LBB0_52:                                ; %else28
	tbz	w8, #6, LBB0_54
; %bb.53:                               ; %cond.load30
	add	x10, x9, #48
	ld1.d	{ v3 }[0], [x10]
LBB0_54:                                ; %else31
	mov.16b	v12, v6
	mov.16b	v10, v19
	mov.16b	v9, v16
	tbz	w8, #7, LBB0_56
; %bb.55:                               ; %cond.load33
	add	x8, x9, #56
	ld1.d	{ v3 }[1], [x8]
LBB0_56:                                ; %else34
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
	tbnz	w8, #0, LBB0_58
; %bb.57:                               ; %guard_pass886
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
	mov.16b	v31, v22
	orr.16b	v22, v1, v18
	mov.16b	v8, v23
	orr.16b	v23, v0, v17
	bic.16b	v23, v4, v23
	bic.16b	v22, v5, v22
	bic.16b	v21, v6, v21
	bic.16b	v20, v7, v20
	ldr	q11, [sp, #544]                 ; 16-byte Folded Reload
	fmla.2d	v11, v20, v20
	ldr	q20, [sp, #560]                 ; 16-byte Folded Reload
	fmla.2d	v20, v21, v21
	stp	q11, q20, [sp, #544]            ; 32-byte Folded Spill
	ldr	q20, [sp, #528]                 ; 16-byte Folded Reload
	fmla.2d	v20, v22, v22
	str	q20, [sp, #528]                 ; 16-byte Folded Spill
	fmla.2d	v31, v23, v23
	mov	x8, #7025615418697973760        ; =0x6180000000000000
	dup.2d	v20, x8
	fmul.2d	v21, v7, v20
	fmul.2d	v22, v6, v20
	fmul.2d	v23, v5, v20
	fmul.2d	v20, v4, v20
	and.16b	v17, v20, v17
	and.16b	v18, v23, v18
	mov.16b	v23, v8
	and.16b	v19, v22, v19
	mov.16b	v22, v31
	and.16b	v16, v21, v16
	fmla.2d	v25, v16, v16
	fmla.2d	v24, v19, v19
	fmla.2d	v28, v18, v18
	fmla.2d	v29, v17, v17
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
	fmla.2d	v27, v3, v3
	fmla.2d	v26, v2, v2
	fmla.2d	v30, v1, v1
	ldr	q1, [sp, #576]                  ; 16-byte Folded Reload
	fmla.2d	v1, v0, v0
	str	q1, [sp, #576]                  ; 16-byte Folded Spill
	mov.16b	v16, v9
	mov.16b	v19, v10
	mov.16b	v6, v12
	b	LBB0_59
LBB0_58:                                ; %guard_pass881
	ldr	q4, [sp, #560]                  ; 16-byte Folded Reload
	fmla.2d	v4, v0, v0
	ldr	q0, [sp, #544]                  ; 16-byte Folded Reload
	fmla.2d	v0, v1, v1
	stp	q0, q4, [sp, #544]              ; 32-byte Folded Spill
	ldr	q0, [sp, #528]                  ; 16-byte Folded Reload
	fmla.2d	v0, v2, v2
	str	q0, [sp, #528]                  ; 16-byte Folded Spill
	fmla.2d	v22, v3, v3
	mov.16b	v16, v9
	mov.16b	v19, v10
	mov.16b	v6, v12
LBB0_59:                                ; %L772
	ldp	q0, q2, [sp, #544]              ; 32-byte Folded Reload
	fadd.2d	v0, v16, v0
	fadd.2d	v1, v6, v22
	fadd.2d	v2, v23, v2
	ldr	q3, [sp, #528]                  ; 16-byte Folded Reload
	fadd.2d	v3, v19, v3
	fadd.2d	v2, v2, v3
	fadd.2d	v0, v0, v1
	fadd.2d	v0, v2, v0
	faddp.2d	d1, v0
	fcmeq.2d	v0, v24, #0.0
	fcmeq.2d	v2, v25, #0.0
	uzp1.4s	v0, v0, v2
	fcmeq.2d	v2, v28, #0.0
	fcmeq.2d	v3, v29, #0.0
	uzp1.4s	v2, v2, v3
	uzp1.8h	v0, v0, v2
	mvn.16b	v0, v0
	fcmeq.2d	v2, v26, #0.0
	fcmeq.2d	v3, v27, #0.0
	uzp1.4s	v2, v2, v3
	fcmeq.2d	v3, v30, #0.0
	ldr	q4, [sp, #576]                  ; 16-byte Folded Reload
	fcmeq.2d	v4, v4, #0.0
	uzp1.4s	v3, v3, v4
	uzp1.8h	v2, v2, v3
	orn.16b	v0, v0, v2
	xtn.8b	v0, v0
	shl.8b	v0, v0, #7
	cmlt.8b	v0, v0, #0
	umaxv.8b	b0, v0
	fmov	w8, s0
	tbnz	w8, #0, LBB0_62
; %bb.60:                               ; %L810
	fcmp	d1, #0.0
	b.mi	LBB0_64
; %bb.61:                               ; %L814
	fsqrt	d0, d1
	b	LBB0_63
LBB0_62:                                ; %L817
	str	x1, [sp, #712]
	fadd.2d	v0, v24, v28
	fadd.2d	v2, v25, v29
	fadd.2d	v0, v0, v2
	faddp.2d	d0, v0
	fadd.2d	v2, v26, v30
	ldr	q3, [sp, #576]                  ; 16-byte Folded Reload
	fadd.2d	v3, v27, v3
	fadd.2d	v2, v2, v3
	faddp.2d	d2, v2
	mov	x8, #7025615418697973760        ; =0x6180000000000000
	fmov	d3, x8
	mov	x8, #2184245819274690560        ; =0x1e50000000000000
	fmov	d4, x8
	add	x0, sp, #712
	bl	_j_nrm2_combine_4398
LBB0_63:                                ; %common.ret
	add	sp, sp, #784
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
LBB0_64:                                ; %L812
Lloh10:
	adrp	x0, "l_jl_sym#sqrt#4403.jit"@PAGE
Lloh11:
	add	x0, x0, "l_jl_sym#sqrt#4403.jit"@PAGEOFF
	fmov	d0, d1
	bl	_j_throw_complex_domainerror_4402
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
	.p2align	3, 0x0                          ; @"+Core.Float64#4221"
"l_+Core.Float64#4221":
	.quad	"l_+Core.Float64#4221.jit"

.set "l_jl_sym#sqrt#4403.jit", 4364996256
.set "l_+Core.Tuple#4329.jit", 4562141392
.set "l_+Core.Float64#4221.jit", 4824572480
.subsections_via_symbols
