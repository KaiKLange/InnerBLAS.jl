	.build_version macos, 14, 0
	.section	__TEXT,__text,regular,pure_instructions
	.globl	"_japi1_scheduled!_6992"        ; -- Begin function japi1_scheduled!_6992
	.p2align	2
"_japi1_scheduled!_6992":               ; @"japi1_scheduled!_6992"
; Function Signature: scheduled!(Base.Val{:preload}, InnerBLAS.RegisterTile{8, 1, 6, 2}, Array{Float64, 2}, Array{Float64, 2}, Array{Float64, 2})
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
	ldr	x12, [x8, #16]
	ldr	x8, [x0]
	ldr	x9, [x0, #16]
	ldp	x16, x10, [x10, #16]
	lsl	x11, x16, #3
	lsl	x12, x12, #3
	cmp	x10, #2
	b.ge	LBB0_2
; %bb.1:
	movi.2d	v27, #0000000000000000
	mov	w13, #1                         ; =0x1
	movi.2d	v29, #0000000000000000
	movi.2d	v30, #0000000000000000
	movi.2d	v31, #0000000000000000
	movi.2d	v2, #0000000000000000
	movi.2d	v25, #0000000000000000
	movi.2d	v26, #0000000000000000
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
	movi.2d	v9, #0000000000000000
	movi.2d	v3, #0000000000000000
	b	LBB0_6
LBB0_2:                                 ; %L53.preheader.lr.ph
	movi.2d	v0, #0000000000000000
	lsl	x17, x16, #4
	movi.2d	v1, #0000000000000000
	mov	w4, #3                          ; =0x3
	movi.2d	v9, #0000000000000000
	mov	x1, x15
	movi.2d	v3, #0000000000000000
	mov	x2, x14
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
	movi.2d	v2, #0000000000000000
	movi.2d	v25, #0000000000000000
	movi.2d	v26, #0000000000000000
	movi.2d	v28, #0000000000000000
	movi.2d	v27, #0000000000000000
	movi.2d	v29, #0000000000000000
	movi.2d	v30, #0000000000000000
	movi.2d	v31, #0000000000000000
LBB0_3:                                 ; %L53.preheader
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_4 Depth 2
	mov	x3, #0                          ; =0x0
	mov	x13, x4
	mov	x4, x2
LBB0_4:                                 ; %L53
                                        ;   Parent Loop BB0_3 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	str	q1, [sp]                        ; 16-byte Folded Spill
	add	x5, x1, x3
	ld1r.2d	{ v8 }, [x5], x12
	mov.16b	v24, v23
	mov.16b	v23, v22
	mov.16b	v22, v21
	mov.16b	v21, v20
	mov.16b	v20, v19
	mov.16b	v19, v18
	mov.16b	v18, v17
	mov.16b	v17, v16
	mov.16b	v16, v7
	mov.16b	v7, v6
	mov.16b	v6, v5
	mov.16b	v5, v4
	mov.16b	v4, v3
	mov.16b	v3, v9
	ld1r.2d	{ v9 }, [x5], x12
	ld1r.2d	{ v10 }, [x5], x12
	ld1r.2d	{ v11 }, [x5], x12
	ld1r.2d	{ v12 }, [x5], x12
	ldp	q13, q14, [x4]
	mov.16b	v1, v0
	ldp	q0, q15, [x4, #32]
	fmla.2d	v30, v8, v0
	fmla.2d	v29, v8, v14
	fmla.2d	v27, v8, v13
	fmla.2d	v31, v8, v15
	fmla.2d	v28, v9, v15
	fmla.2d	v26, v9, v0
	fmla.2d	v25, v9, v14
	fmla.2d	v2, v9, v13
	mov.16b	v9, v3
	mov.16b	v3, v4
	mov.16b	v4, v5
	mov.16b	v5, v6
	mov.16b	v6, v7
	mov.16b	v7, v16
	mov.16b	v16, v17
	mov.16b	v17, v18
	mov.16b	v18, v19
	mov.16b	v19, v20
	mov.16b	v20, v21
	mov.16b	v21, v22
	mov.16b	v22, v23
	mov.16b	v23, v24
	fmla.2d	v23, v10, v15
	fmla.2d	v22, v10, v0
	fmla.2d	v21, v10, v14
	fmla.2d	v20, v10, v13
	fmla.2d	v19, v11, v15
	fmla.2d	v18, v11, v0
	fmla.2d	v17, v11, v14
	fmla.2d	v16, v11, v13
	fmla.2d	v7, v12, v15
	fmla.2d	v6, v12, v0
	fmla.2d	v5, v12, v14
	fmla.2d	v4, v12, v13
	ldr	d8, [x5]
	fmla.2d	v3, v15, v8[0]
	fmla.2d	v9, v0, v8[0]
	mov.16b	v0, v1
	ldr	q1, [sp]                        ; 16-byte Folded Reload
	fmla.2d	v1, v14, v8[0]
	fmla.2d	v0, v13, v8[0]
	add	x3, x3, #8
	add	x4, x4, x11
	cmp	x3, #16
	b.ne	LBB0_4
; %bb.5:                                ; %L134
                                        ;   in Loop: Header=BB0_3 Depth=1
	add	x4, x13, #2
	add	x3, x13, #1
	add	x2, x2, x17
	add	x1, x1, #16
	cmp	x3, x10
	b.le	LBB0_3
LBB0_6:                                 ; %L136.preheader
	cmp	x13, x10
	b.le	LBB0_8
; %bb.7:
	mov.16b	v24, v2
	b	LBB0_10
LBB0_8:                                 ; %L151.lr.ph
	sub	x17, x13, #1
	mul	x16, x16, x17
	add	x14, x14, x16, lsl #3
	sub	x15, x15, #8
	mov.16b	v24, v2
LBB0_9:                                 ; %L151
                                        ; =>This Inner Loop Header: Depth=1
	str	q0, [sp]                        ; 16-byte Folded Spill
	add	x16, x15, x13, lsl #3
	ld1r.2d	{ v0 }, [x16], x12
	ld1r.2d	{ v8 }, [x16], x12
	mov.16b	v2, v9
	ld1r.2d	{ v9 }, [x16], x12
	ld1r.2d	{ v10 }, [x16], x12
	ld1r.2d	{ v11 }, [x16], x12
	ldp	q12, q13, [x14]
	ldp	q15, q14, [x14, #32]
	fmla.2d	v30, v0, v15
	fmla.2d	v29, v0, v13
	fmla.2d	v27, v0, v12
	fmla.2d	v31, v0, v14
	fmla.2d	v28, v8, v14
	fmla.2d	v26, v8, v15
	fmla.2d	v25, v8, v13
	fmla.2d	v24, v8, v12
	fmla.2d	v23, v9, v14
	fmla.2d	v22, v9, v15
	fmla.2d	v21, v9, v13
	fmla.2d	v20, v9, v12
	mov.16b	v9, v2
	fmla.2d	v19, v10, v14
	fmla.2d	v18, v10, v15
	fmla.2d	v17, v10, v13
	fmla.2d	v16, v10, v12
	fmla.2d	v7, v11, v14
	fmla.2d	v6, v11, v15
	fmla.2d	v5, v11, v13
	fmla.2d	v4, v11, v12
	ldr	d0, [x16]
	fmla.2d	v3, v14, v0[0]
	fmla.2d	v9, v15, v0[0]
	fmla.2d	v1, v13, v0[0]
	mov.16b	v2, v1
	ldr	q1, [sp]                        ; 16-byte Folded Reload
	fmla.2d	v1, v12, v0[0]
	str	q1, [sp]                        ; 16-byte Folded Spill
	mov.16b	v1, v2
	ldr	q0, [sp]                        ; 16-byte Folded Reload
	add	x13, x13, #1
	add	x14, x14, x11
	cmp	x13, x10
	b.le	LBB0_9
LBB0_10:                                ; %L214
	stp	q27, q29, [x8]
	stp	q30, q31, [x8, #32]
	add	x10, x8, x9, lsl #3
	stp	q24, q25, [x10]
	stp	q26, q28, [x10, #32]
	add	x10, x8, x9, lsl #4
	stp	q20, q21, [x10]
	stp	q22, q23, [x10, #32]
	mov	w10, #24                        ; =0x18
	madd	x10, x9, x10, x8
	stp	q16, q17, [x10]
	stp	q18, q19, [x10, #32]
	add	x10, x8, x9, lsl #5
	stp	q4, q5, [x10]
	stp	q6, q7, [x10, #32]
	mov	w10, #40                        ; =0x28
	madd	x8, x9, x10, x8
	stp	q9, q3, [x8, #32]
	stp	q0, q1, [x8]
	ldp	x29, x30, [sp, #96]             ; 16-byte Folded Reload
	ldp	d9, d8, [sp, #80]               ; 16-byte Folded Reload
	ldp	d11, d10, [sp, #64]             ; 16-byte Folded Reload
	ldp	d13, d12, [sp, #48]             ; 16-byte Folded Reload
	ldp	d15, d14, [sp, #32]             ; 16-byte Folded Reload
	add	sp, sp, #112
	ret
                                        ; -- End function
.subsections_via_symbols
