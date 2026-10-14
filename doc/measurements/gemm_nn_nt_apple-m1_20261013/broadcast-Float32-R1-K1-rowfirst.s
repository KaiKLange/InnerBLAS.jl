	.build_version macos, 14, 0
	.section	__TEXT,__text,regular,pure_instructions
	.globl	"_japi1_scheduled!_5179"        ; -- Begin function japi1_scheduled!_5179
	.p2align	2
"_japi1_scheduled!_5179":               ; @"japi1_scheduled!_5179"
; Function Signature: scheduled!(Base.Val{:rowfirst}, InnerBLAS.RegisterTile{16, 1, 6, 1}, Array{Float32, 2}, Array{Float32, 2}, Array{Float32, 2})
; %bb.0:                                ; %top
	;DEBUG_VALUE: scheduled!:A <- undef
	;DEBUG_VALUE: scheduled!:B <- undef
	;DEBUG_VALUE: scheduled!:C <- undef
	sub	sp, sp, #80
	stp	d13, d12, [sp, #16]             ; 16-byte Folded Spill
	stp	d11, d10, [sp, #32]             ; 16-byte Folded Spill
	stp	d9, d8, [sp, #48]               ; 16-byte Folded Spill
	stp	x29, x30, [sp, #64]             ; 16-byte Folded Spill
	add	x29, sp, #64
	str	x1, [sp, #8]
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
	b.lt	LBB0_4
; %bb.1:                                ; %L52.lr.ph
	movi.2d	v0, #0000000000000000
	mov	w13, #1                         ; =0x1
	movi.2d	v1, #0000000000000000
	mov	x1, x14
	movi.2d	v2, #0000000000000000
	mov	x2, x15
	movi.2d	v3, #0000000000000000
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	movi.2d	v6, #0000000000000000
	movi.2d	v7, #0000000000000000
	movi.2d	v16, #0000000000000000
	movi.2d	v17, #0000000000000000
	movi.2d	v18, #0000000000000000
	movi.2d	v19, #0000000000000000
	movi.2d	v20, #0000000000000000
	movi.2d	v21, #0000000000000000
	movi.2d	v22, #0000000000000000
	movi.2d	v23, #0000000000000000
	movi.2d	v24, #0000000000000000
	movi.2d	v26, #0000000000000000
	movi.2d	v27, #0000000000000000
	movi.2d	v28, #0000000000000000
	movi.2d	v25, #0000000000000000
	movi.2d	v29, #0000000000000000
	movi.2d	v30, #0000000000000000
	movi.2d	v31, #0000000000000000
LBB0_2:                                 ; %L52
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q9, q8, [x1, #32]
	ldp	q10, q11, [x1]
	add	x3, x2, x17, lsl #2
	ld1r.4s	{ v12 }, [x2], #4
	fmla.4s	v29, v12, v11
	fmla.4s	v25, v12, v10
	fmla.4s	v30, v12, v9
	fmla.4s	v31, v12, v8
	ld1r.4s	{ v12 }, [x3], x12
	fmla.4s	v27, v12, v9
	fmla.4s	v26, v12, v11
	fmla.4s	v24, v12, v10
	fmla.4s	v28, v12, v8
	ld1r.4s	{ v12 }, [x3], x12
	fmla.4s	v23, v12, v8
	fmla.4s	v22, v12, v9
	fmla.4s	v21, v12, v11
	fmla.4s	v20, v12, v10
	ld1r.4s	{ v12 }, [x3], x12
	fmla.4s	v19, v12, v8
	fmla.4s	v18, v12, v9
	fmla.4s	v17, v12, v11
	ld1r.4s	{ v13 }, [x3], x12
	fmla.4s	v16, v12, v10
	fmla.4s	v7, v13, v8
	fmla.4s	v6, v13, v9
	fmla.4s	v5, v13, v11
	fmla.4s	v4, v13, v10
	ldr	s12, [x3]
	add	x13, x13, #1
	fmla.4s	v3, v8, v12[0]
	fmla.4s	v2, v9, v12[0]
	fmla.4s	v1, v11, v12[0]
	fmla.4s	v0, v10, v12[0]
	add	x1, x1, x11
	cmp	x13, x10
	b.le	LBB0_2
; %bb.3:                                ; %L117.preheader
	cmp	x13, x10
	b.gt	LBB0_7
	b	LBB0_5
LBB0_4:
	movi.2d	v25, #0000000000000000
	mov	w13, #1                         ; =0x1
	movi.2d	v29, #0000000000000000
	movi.2d	v30, #0000000000000000
	movi.2d	v31, #0000000000000000
	movi.2d	v24, #0000000000000000
	movi.2d	v26, #0000000000000000
	movi.2d	v27, #0000000000000000
	movi.2d	v28, #0000000000000000
	movi.2d	v20, #0000000000000000
	movi.2d	v21, #0000000000000000
	movi.2d	v22, #0000000000000000
	movi.2d	v23, #0000000000000000
	movi.2d	v16, #0000000000000000
	movi.2d	v17, #0000000000000000
	movi.2d	v18, #0000000000000000
	movi.2d	v19, #0000000000000000
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	movi.2d	v6, #0000000000000000
	movi.2d	v7, #0000000000000000
	movi.2d	v0, #0000000000000000
	movi.2d	v1, #0000000000000000
	movi.2d	v2, #0000000000000000
	movi.2d	v3, #0000000000000000
	cmp	x13, x10
	b.gt	LBB0_7
LBB0_5:                                 ; %L132.lr.ph
	sub	x15, x15, #4
	sub	x17, x13, #1
	mul	x16, x16, x17
	add	x14, x14, x16, lsl #2
LBB0_6:                                 ; %L132
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q8, q9, [x14]
	ldp	q11, q10, [x14, #32]
	add	x16, x15, x13, lsl #2
	ld1r.4s	{ v12 }, [x16], x12
	fmla.4s	v30, v12, v11
	fmla.4s	v29, v12, v9
	fmla.4s	v25, v12, v8
	fmla.4s	v31, v12, v10
	ld1r.4s	{ v12 }, [x16], x12
	fmla.4s	v28, v12, v10
	fmla.4s	v27, v12, v11
	fmla.4s	v26, v12, v9
	fmla.4s	v24, v12, v8
	ld1r.4s	{ v12 }, [x16], x12
	fmla.4s	v23, v12, v10
	fmla.4s	v22, v12, v11
	fmla.4s	v21, v12, v9
	fmla.4s	v20, v12, v8
	ld1r.4s	{ v12 }, [x16], x12
	fmla.4s	v19, v12, v10
	fmla.4s	v18, v12, v11
	fmla.4s	v17, v12, v9
	ld1r.4s	{ v13 }, [x16], x12
	fmla.4s	v16, v12, v8
	fmla.4s	v7, v13, v10
	fmla.4s	v6, v13, v11
	fmla.4s	v5, v13, v9
	fmla.4s	v4, v13, v8
	ldr	s12, [x16]
	fmla.4s	v3, v10, v12[0]
	fmla.4s	v2, v11, v12[0]
	fmla.4s	v1, v9, v12[0]
	fmla.4s	v0, v8, v12[0]
	add	x13, x13, #1
	add	x14, x14, x11
	cmp	x13, x10
	b.le	LBB0_6
LBB0_7:                                 ; %L195
	stp	q25, q29, [x8]
	stp	q30, q31, [x8, #32]
	add	x10, x8, x9, lsl #2
	stp	q24, q26, [x10]
	stp	q27, q28, [x10, #32]
	add	x10, x8, x9, lsl #3
	stp	q20, q21, [x10]
	stp	q22, q23, [x10, #32]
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
	stp	q0, q1, [x8]
	ldp	x29, x30, [sp, #64]             ; 16-byte Folded Reload
	ldp	d9, d8, [sp, #48]               ; 16-byte Folded Reload
	ldp	d11, d10, [sp, #32]             ; 16-byte Folded Reload
	ldp	d13, d12, [sp, #16]             ; 16-byte Folded Reload
	add	sp, sp, #80
	ret
                                        ; -- End function
.subsections_via_symbols
