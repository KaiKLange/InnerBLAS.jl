	.build_version macos, 14, 0
	.section	__TEXT,__text,regular,pure_instructions
	.globl	"_japi1_scheduled!_5140"        ; -- Begin function japi1_scheduled!_5140
	.p2align	2
"_japi1_scheduled!_5140":               ; @"japi1_scheduled!_5140"
; Function Signature: scheduled!(Base.Val{:preload}, InnerBLAS.RegisterTile{16, 1, 6, 1}, Array{Float32, 2}, Array{Float32, 2}, Array{Float32, 2})
; %bb.0:                                ; %top
	;DEBUG_VALUE: scheduled!:A <- undef
	;DEBUG_VALUE: scheduled!:B <- undef
	;DEBUG_VALUE: scheduled!:C <- undef
	sub	sp, sp, #112
	stp	d15, d14, [sp, #32]             ; 16-byte Folded Spill
	stp	d13, d12, [sp, #48]             ; 16-byte Folded Spill
	stp	d11, d10, [sp, #64]             ; 16-byte Folded Spill
	stp	d9, d8, [sp, #80]               ; 16-byte Folded Spill
	stp	x29, x30, [sp, #96]             ; 16-byte Folded Spill
	add	x29, sp, #96
	str	x1, [sp, #24]
	ldp	x10, x8, [x1, #16]
	;DEBUG_VALUE: scheduled!:A <- [$x10+0]
	;DEBUG_VALUE: scheduled!:B <- [$x8+0]
	ldr	x0, [x1, #32]
	;DEBUG_VALUE: scheduled!:C <- [$x0+0]
	ldr	x14, [x10]
	ldr	x15, [x8]
	ldr	x17, [x8, #16]
	ldr	x8, [x0]
	ldr	x9, [x0, #16]
	ldp	x16, x10, [x10, #16]
	lsl	x11, x16, #2
	lsl	x12, x17, #2
	cmp	x10, #1
	b.lt	LBB0_3
; %bb.1:                                ; %L52.lr.ph
	movi.2d	v0, #0000000000000000
	mov	w13, #1                         ; =0x1
	movi.2d	v9, #0000000000000000
	mov	x1, x15
	movi.2d	v2, #0000000000000000
	mov	x2, x14
	movi.2d	v3, #0000000000000000
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	movi.2d	v6, #0000000000000000
	movi.2d	v7, #0000000000000000
	movi.2d	v16, #0000000000000000
	movi.2d	v17, #0000000000000000
	movi.2d	v18, #0000000000000000
	movi.2d	v19, #0000000000000000
	movi.2d	v10, #0000000000000000
	movi.2d	v22, #0000000000000000
	movi.2d	v23, #0000000000000000
	movi.2d	v24, #0000000000000000
	movi.2d	v25, #0000000000000000
	movi.2d	v27, #0000000000000000
	movi.2d	v28, #0000000000000000
	movi.2d	v29, #0000000000000000
	movi.2d	v1, #0000000000000000
	movi.2d	v26, #0000000000000000
	movi.2d	v31, #0000000000000000
	movi.2d	v21, #0000000000000000
LBB0_2:                                 ; %L52
                                        ; =>This Inner Loop Header: Depth=1
	add	x3, x1, x17, lsl #2
	ld1r.4s	{ v8 }, [x1], #4
	mov.16b	v20, v19
	mov.16b	v19, v18
	mov.16b	v18, v17
	mov.16b	v17, v16
	mov.16b	v16, v7
	mov.16b	v7, v6
	mov.16b	v6, v5
	mov.16b	v5, v4
	mov.16b	v4, v3
	mov.16b	v3, v2
	mov.16b	v2, v9
	ld1r.4s	{ v9 }, [x3], x12
	mov.16b	v30, v10
	ld1r.4s	{ v10 }, [x3], x12
	ld1r.4s	{ v11 }, [x3], x12
	ld1r.4s	{ v12 }, [x3], x12
	ldp	q13, q14, [x2]
	fmla.4s	v26, v8, v14
	str	q26, [sp]                       ; 16-byte Folded Spill
	fmla.4s	v1, v8, v13
	mov.16b	v26, v1
	mov.16b	v1, v0
	ldp	q0, q15, [x2, #32]
	fmla.4s	v31, v8, v0
	fmla.4s	v21, v8, v15
	fmla.4s	v28, v9, v0
	fmla.4s	v27, v9, v14
	fmla.4s	v25, v9, v13
	fmla.4s	v29, v9, v15
	mov.16b	v9, v2
	mov.16b	v2, v3
	mov.16b	v3, v4
	mov.16b	v4, v5
	mov.16b	v5, v6
	mov.16b	v6, v7
	mov.16b	v7, v16
	mov.16b	v16, v17
	mov.16b	v17, v18
	mov.16b	v18, v19
	mov.16b	v19, v20
	fmla.4s	v24, v10, v15
	fmla.4s	v23, v10, v0
	fmla.4s	v22, v10, v14
	fmla.4s	v30, v10, v13
	mov.16b	v10, v30
	fmla.4s	v19, v11, v15
	fmla.4s	v18, v11, v0
	fmla.4s	v17, v11, v14
	fmla.4s	v16, v11, v13
	fmla.4s	v7, v12, v15
	fmla.4s	v6, v12, v0
	fmla.4s	v5, v12, v14
	fmla.4s	v4, v12, v13
	ldr	s8, [x3]
	fmla.4s	v3, v15, v8[0]
	fmla.4s	v2, v0, v8[0]
	mov.16b	v0, v1
	mov.16b	v1, v26
	ldr	q26, [sp]                       ; 16-byte Folded Reload
	fmla.4s	v9, v14, v8[0]
	fmla.4s	v0, v13, v8[0]
	add	x13, x13, #1
	add	x2, x2, x11
	cmp	x13, x10
	b.le	LBB0_2
	b	LBB0_4
LBB0_3:
	movi.2d	v1, #0000000000000000
	mov	w13, #1                         ; =0x1
	movi.2d	v26, #0000000000000000
	movi.2d	v31, #0000000000000000
	movi.2d	v21, #0000000000000000
	movi.2d	v25, #0000000000000000
	movi.2d	v27, #0000000000000000
	movi.2d	v28, #0000000000000000
	movi.2d	v29, #0000000000000000
	movi.2d	v10, #0000000000000000
	movi.2d	v22, #0000000000000000
	movi.2d	v23, #0000000000000000
	movi.2d	v24, #0000000000000000
	movi.2d	v16, #0000000000000000
	movi.2d	v17, #0000000000000000
	movi.2d	v18, #0000000000000000
	movi.2d	v19, #0000000000000000
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	movi.2d	v6, #0000000000000000
	movi.2d	v7, #0000000000000000
	movi.2d	v0, #0000000000000000
	movi.2d	v9, #0000000000000000
	movi.2d	v2, #0000000000000000
	movi.2d	v3, #0000000000000000
LBB0_4:                                 ; %L117.preheader
	mov.16b	v20, v21
	mov.16b	v30, v26
	mov.16b	v21, v10
	cmp	x13, x10
	str	q28, [sp]                       ; 16-byte Folded Spill
	b.le	LBB0_6
; %bb.5:
	mov.16b	v26, v1
	mov.16b	v28, v20
	b	LBB0_8
LBB0_6:                                 ; %L132.lr.ph
	sub	x17, x13, #1
	mul	x16, x16, x17
	add	x14, x14, x16, lsl #2
	sub	x15, x15, #4
	mov.16b	v26, v1
	mov.16b	v28, v20
LBB0_7:                                 ; %L132
                                        ; =>This Inner Loop Header: Depth=1
	add	x16, x15, x13, lsl #2
	mov.16b	v1, v0
	ld1r.4s	{ v0 }, [x16], x12
	ld1r.4s	{ v8 }, [x16], x12
	mov.16b	v20, v19
	mov.16b	v19, v18
	mov.16b	v18, v17
	mov.16b	v17, v16
	mov.16b	v16, v7
	mov.16b	v7, v6
	mov.16b	v6, v5
	mov.16b	v5, v4
	mov.16b	v4, v3
	mov.16b	v3, v2
	mov.16b	v2, v9
	ld1r.4s	{ v9 }, [x16], x12
	ld1r.4s	{ v10 }, [x16], x12
	ld1r.4s	{ v11 }, [x16], x12
	ldp	q13, q12, [x14, #32]
	fmla.4s	v31, v0, v13
	ldp	q14, q15, [x14]
	fmla.4s	v30, v0, v15
	fmla.4s	v26, v0, v14
	fmla.4s	v28, v0, v12
	fmla.4s	v29, v8, v12
	ldr	q0, [sp]                        ; 16-byte Folded Reload
	fmla.4s	v0, v8, v13
	str	q0, [sp]                        ; 16-byte Folded Spill
	fmla.4s	v27, v8, v15
	fmla.4s	v25, v8, v14
	fmla.4s	v24, v9, v12
	fmla.4s	v23, v9, v13
	fmla.4s	v22, v9, v15
	fmla.4s	v21, v9, v14
	mov.16b	v9, v2
	mov.16b	v2, v3
	mov.16b	v3, v4
	mov.16b	v4, v5
	mov.16b	v5, v6
	mov.16b	v6, v7
	mov.16b	v7, v16
	mov.16b	v16, v17
	mov.16b	v17, v18
	mov.16b	v18, v19
	mov.16b	v19, v20
	fmla.4s	v19, v10, v12
	fmla.4s	v18, v10, v13
	fmla.4s	v17, v10, v15
	fmla.4s	v16, v10, v14
	fmla.4s	v7, v11, v12
	fmla.4s	v6, v11, v13
	fmla.4s	v5, v11, v15
	fmla.4s	v4, v11, v14
	ldr	s0, [x16]
	fmla.4s	v3, v12, v0[0]
	fmla.4s	v2, v13, v0[0]
	fmla.4s	v9, v15, v0[0]
	fmla.4s	v1, v14, v0[0]
	mov.16b	v0, v1
	add	x13, x13, #1
	add	x14, x14, x11
	cmp	x13, x10
	b.le	LBB0_7
LBB0_8:                                 ; %L195
	stp	q26, q30, [x8]
	stp	q31, q28, [x8, #32]
	add	x10, x8, x9, lsl #2
	stp	q25, q27, [x10]
	ldr	q1, [sp]                        ; 16-byte Folded Reload
	stp	q1, q29, [x10, #32]
	add	x10, x8, x9, lsl #3
	stp	q21, q22, [x10]
	stp	q23, q24, [x10, #32]
	mov	w10, #12                        ; =0xc
	madd	x10, x9, x10, x8
	stp	q16, q17, [x10]
	stp	q18, q19, [x10, #32]
	add	x10, x8, x9, lsl #4
	stp	q4, q5, [x10]
	stp	q6, q7, [x10, #32]
	mov	w10, #20                        ; =0x14
	madd	x8, x9, x10, x8
	stp	q2, q3, [x8, #32]
	stp	q0, q9, [x8]
	ldp	x29, x30, [sp, #96]             ; 16-byte Folded Reload
	ldp	d9, d8, [sp, #80]               ; 16-byte Folded Reload
	ldp	d11, d10, [sp, #64]             ; 16-byte Folded Reload
	ldp	d13, d12, [sp, #48]             ; 16-byte Folded Reload
	ldp	d15, d14, [sp, #32]             ; 16-byte Folded Reload
	add	sp, sp, #112
	ret
                                        ; -- End function
.subsections_via_symbols
