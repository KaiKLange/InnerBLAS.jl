	.build_version macos, 14, 0
	.section	__TEXT,__text,regular,pure_instructions
	.globl	"_japi1_scheduled!_7378"        ; -- Begin function japi1_scheduled!_7378
	.p2align	2
"_japi1_scheduled!_7378":               ; @"japi1_scheduled!_7378"
; Function Signature: scheduled!(Base.Val{:rowfirst}, InnerBLAS.RegisterTile{8, 2, 3, 1}, Array{Float64, 2}, Array{Float64, 2}, Array{Float64, 2})
; %bb.0:                                ; %top
	;DEBUG_VALUE: scheduled!:A <- undef
	;DEBUG_VALUE: scheduled!:B <- undef
	;DEBUG_VALUE: scheduled!:C <- undef
	sub	sp, sp, #96
	stp	d15, d14, [sp, #16]             ; 16-byte Folded Spill
	stp	d13, d12, [sp, #32]             ; 16-byte Folded Spill
	stp	d11, d10, [sp, #48]             ; 16-byte Folded Spill
	stp	d9, d8, [sp, #64]               ; 16-byte Folded Spill
	stp	x29, x30, [sp, #80]             ; 16-byte Folded Spill
	add	x29, sp, #80
	str	x1, [sp, #8]
	ldp	x10, x8, [x1, #16]
	;DEBUG_VALUE: scheduled!:A <- [$x10+0]
	;DEBUG_VALUE: scheduled!:B <- [$x8+0]
	ldr	x0, [x1, #32]
	;DEBUG_VALUE: scheduled!:C <- [$x0+0]
	ldr	x13, [x10]
	ldr	x16, [x8]
	ldr	x15, [x8, #16]
	ldr	x8, [x0]
	ldr	x9, [x0, #16]
	ldp	x14, x10, [x10, #16]
	lsl	x11, x14, #3
	cmp	x10, #1
	b.lt	LBB0_4
; %bb.1:                                ; %L52.lr.ph
	movi.2d	v0, #0000000000000000
	add	x17, x13, #64
	movi.2d	v1, #0000000000000000
	lsl	x1, x15, #4
	movi.2d	v3, #0000000000000000
	mov	w12, #1                         ; =0x1
	movi.2d	v5, #0000000000000000
	mov	x3, x16
	movi.2d	v6, #0000000000000000
	movi.2d	v17, #0000000000000000
	movi.2d	v19, #0000000000000000
	movi.2d	v21, #0000000000000000
	movi.2d	v24, #0000000000000000
	movi.2d	v26, #0000000000000000
	movi.2d	v27, #0000000000000000
	movi.2d	v28, #0000000000000000
	movi.2d	v2, #0000000000000000
	movi.2d	v4, #0000000000000000
	movi.2d	v7, #0000000000000000
	movi.2d	v16, #0000000000000000
	movi.2d	v18, #0000000000000000
	movi.2d	v20, #0000000000000000
	movi.2d	v22, #0000000000000000
	movi.2d	v25, #0000000000000000
	movi.2d	v23, #0000000000000000
	movi.2d	v29, #0000000000000000
	movi.2d	v30, #0000000000000000
	mov	x2, x16
	movi.2d	v31, #0000000000000000
LBB0_2:                                 ; %L52
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q10, q9, [x17, #-32]
	ldp	q11, q12, [x17, #-64]
	ld1r.2d	{ v13 }, [x2], #8
	add	x12, x12, #1
	fmla.2d	v29, v13, v12
	fmla.2d	v23, v13, v11
	fmla.2d	v30, v13, v10
	ldr	d14, [x3, x15, lsl #3]
	fmla.2d	v31, v13, v9
	fmla.2d	v22, v10, v14[0]
	fmla.2d	v20, v12, v14[0]
	fmla.2d	v18, v11, v14[0]
	ldr	d8, [x3, x1]
	fmla.2d	v25, v9, v14[0]
	fmla.2d	v7, v10, v8[0]
	fmla.2d	v4, v12, v8[0]
	fmla.2d	v2, v11, v8[0]
	fmla.2d	v16, v9, v8[0]
	ldp	q10, q9, [x17, #32]
	ldp	q11, q12, [x17]
	fmla.2d	v26, v13, v12
	fmla.2d	v24, v13, v11
	fmla.2d	v27, v13, v10
	fmla.2d	v28, v13, v9
	fmla.2d	v19, v10, v14[0]
	fmla.2d	v17, v12, v14[0]
	fmla.2d	v6, v11, v14[0]
	fmla.2d	v21, v9, v14[0]
	fmla.2d	v3, v10, v8[0]
	fmla.2d	v1, v12, v8[0]
	fmla.2d	v0, v11, v8[0]
	add	x17, x17, x11
	mov	x3, x2
	fmla.2d	v5, v9, v8[0]
	cmp	x12, x10
	b.le	LBB0_2
; %bb.3:                                ; %L124.preheader
	cmp	x12, x10
	b.gt	LBB0_7
	b	LBB0_5
LBB0_4:
	movi.2d	v23, #0000000000000000
	mov	w12, #1                         ; =0x1
	movi.2d	v29, #0000000000000000
	movi.2d	v30, #0000000000000000
	movi.2d	v31, #0000000000000000
	movi.2d	v18, #0000000000000000
	movi.2d	v20, #0000000000000000
	movi.2d	v22, #0000000000000000
	movi.2d	v25, #0000000000000000
	movi.2d	v2, #0000000000000000
	movi.2d	v4, #0000000000000000
	movi.2d	v7, #0000000000000000
	movi.2d	v16, #0000000000000000
	movi.2d	v24, #0000000000000000
	movi.2d	v26, #0000000000000000
	movi.2d	v27, #0000000000000000
	movi.2d	v28, #0000000000000000
	movi.2d	v6, #0000000000000000
	movi.2d	v17, #0000000000000000
	movi.2d	v19, #0000000000000000
	movi.2d	v21, #0000000000000000
	movi.2d	v0, #0000000000000000
	movi.2d	v1, #0000000000000000
	movi.2d	v3, #0000000000000000
	movi.2d	v5, #0000000000000000
	cmp	x12, x10
	b.gt	LBB0_7
LBB0_5:                                 ; %L139.lr.ph
	sub	x16, x16, #8
	add	x17, x16, x15, lsl #3
	add	x15, x16, x15, lsl #4
	sub	x1, x12, #1
	mul	x14, x14, x1
	add	x13, x13, x14, lsl #3
	add	x13, x13, #64
LBB0_6:                                 ; %L139
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q8, q9, [x13, #-64]
	ldr	d10, [x16, x12, lsl #3]
	ldp	q12, q11, [x13, #-32]
	fmla.2d	v30, v12, v10[0]
	fmla.2d	v29, v9, v10[0]
	fmla.2d	v23, v8, v10[0]
	ldr	d13, [x17, x12, lsl #3]
	fmla.2d	v31, v11, v10[0]
	fmla.2d	v22, v12, v13[0]
	fmla.2d	v20, v9, v13[0]
	fmla.2d	v18, v8, v13[0]
	ldr	d14, [x15, x12, lsl #3]
	fmla.2d	v25, v11, v13[0]
	fmla.2d	v7, v12, v14[0]
	fmla.2d	v4, v9, v14[0]
	fmla.2d	v2, v8, v14[0]
	fmla.2d	v16, v11, v14[0]
	ldp	q8, q9, [x13]
	ldp	q12, q11, [x13, #32]
	fmla.2d	v27, v12, v10[0]
	fmla.2d	v26, v9, v10[0]
	fmla.2d	v24, v8, v10[0]
	fmla.2d	v28, v11, v10[0]
	fmla.2d	v19, v12, v13[0]
	fmla.2d	v17, v9, v13[0]
	fmla.2d	v6, v8, v13[0]
	fmla.2d	v21, v11, v13[0]
	fmla.2d	v3, v12, v14[0]
	fmla.2d	v1, v9, v14[0]
	fmla.2d	v0, v8, v14[0]
	add	x12, x12, #1
	add	x13, x13, x11
	fmla.2d	v5, v11, v14[0]
	cmp	x12, x10
	b.le	LBB0_6
LBB0_7:                                 ; %L209
	stp	q23, q29, [x8]
	stp	q30, q31, [x8, #32]
	stp	q24, q26, [x8, #64]
	stp	q27, q28, [x8, #96]
	add	x10, x8, x9, lsl #3
	stp	q22, q25, [x10, #32]
	stp	q18, q20, [x10]
	stp	q19, q21, [x10, #96]
	stp	q6, q17, [x10, #64]
	add	x8, x8, x9, lsl #4
	stp	q7, q16, [x8, #32]
	stp	q2, q4, [x8]
	stp	q3, q5, [x8, #96]
	stp	q0, q1, [x8, #64]
	ldp	x29, x30, [sp, #80]             ; 16-byte Folded Reload
	ldp	d9, d8, [sp, #64]               ; 16-byte Folded Reload
	ldp	d11, d10, [sp, #48]             ; 16-byte Folded Reload
	ldp	d13, d12, [sp, #32]             ; 16-byte Folded Reload
	ldp	d15, d14, [sp, #16]             ; 16-byte Folded Reload
	add	sp, sp, #96
	ret
                                        ; -- End function
.subsections_via_symbols
