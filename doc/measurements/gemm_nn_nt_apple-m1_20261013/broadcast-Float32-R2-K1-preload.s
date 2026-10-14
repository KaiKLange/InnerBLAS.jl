	.build_version macos, 14, 0
	.section	__TEXT,__text,regular,pure_instructions
	.globl	"_japi1_scheduled!_5852"        ; -- Begin function japi1_scheduled!_5852
	.p2align	2
"_japi1_scheduled!_5852":               ; @"japi1_scheduled!_5852"
; Function Signature: scheduled!(Base.Val{:preload}, InnerBLAS.RegisterTile{16, 2, 3, 1}, Array{Float32, 2}, Array{Float32, 2}, Array{Float32, 2})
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
	ldp	x14, x8, [x1, #16]
	;DEBUG_VALUE: scheduled!:A <- [$x14+0]
	;DEBUG_VALUE: scheduled!:B <- [$x8+0]
	ldr	x0, [x1, #32]
	;DEBUG_VALUE: scheduled!:C <- [$x0+0]
	ldr	x10, [x14]
	ldr	x11, [x8]
	ldr	x12, [x8, #16]
	ldr	x8, [x0]
	ldr	x9, [x0, #16]
	ldp	x13, x14, [x14, #16]
	add	x15, x10, #64
	cmp	x14, #1
	b.lt	LBB0_3
; %bb.1:                                ; %L52.lr.ph
	movi.2d	v0, #0000000000000000
	lsl	x17, x12, #3
	movi.2d	v2, #0000000000000000
	movi.2d	v3, #0000000000000000
	lsl	x1, x13, #2
	mov	w16, #1                         ; =0x1
	movi.2d	v6, #0000000000000000
	mov	x4, x11
	movi.2d	v4, #0000000000000000
	mov	x2, x15
	movi.2d	v5, #0000000000000000
	movi.2d	v16, #0000000000000000
	movi.2d	v18, #0000000000000000
	movi.2d	v7, #0000000000000000
	movi.2d	v17, #0000000000000000
	movi.2d	v20, #0000000000000000
	movi.2d	v22, #0000000000000000
	movi.2d	v19, #0000000000000000
	movi.2d	v21, #0000000000000000
	movi.2d	v23, #0000000000000000
	movi.2d	v27, #0000000000000000
	movi.2d	v25, #0000000000000000
	movi.2d	v26, #0000000000000000
	movi.2d	v28, #0000000000000000
	movi.2d	v29, #0000000000000000
	movi.2d	v24, #0000000000000000
	movi.2d	v30, #0000000000000000
	movi.2d	v31, #0000000000000000
	mov	x3, x11
	movi.2d	v1, #0000000000000000
LBB0_2:                                 ; %L52
                                        ; =>This Inner Loop Header: Depth=1
	str	q0, [sp]                        ; 16-byte Folded Spill
	ld1r.4s	{ v8 }, [x3], #4
	ldp	q10, q9, [x2, #-32]
	ldp	q11, q12, [x2, #-64]
	ldp	q14, q13, [x2, #32]
	ldp	q15, q0, [x2]
	fmla.4s	v30, v8, v12
	fmla.4s	v24, v8, v11
	fmla.4s	v31, v8, v10
	fmla.4s	v1, v8, v9
	fmla.4s	v26, v8, v0
	fmla.4s	v25, v8, v15
	fmla.4s	v28, v8, v14
	fmla.4s	v29, v8, v13
	ldr	s8, [x4, x12, lsl #2]
	fmla.4s	v23, v10, v8[0]
	fmla.4s	v21, v12, v8[0]
	fmla.4s	v19, v11, v8[0]
	fmla.4s	v27, v9, v8[0]
	fmla.4s	v20, v14, v8[0]
	fmla.4s	v17, v0, v8[0]
	fmla.4s	v7, v15, v8[0]
	fmla.4s	v22, v13, v8[0]
	ldr	s8, [x4, x17]
	fmla.4s	v16, v10, v8[0]
	fmla.4s	v5, v12, v8[0]
	fmla.4s	v4, v11, v8[0]
	fmla.4s	v18, v9, v8[0]
	fmla.4s	v3, v14, v8[0]
	fmla.4s	v2, v0, v8[0]
	ldr	q0, [sp]                        ; 16-byte Folded Reload
	fmla.4s	v0, v15, v8[0]
	fmla.4s	v6, v13, v8[0]
	add	x16, x16, #1
	add	x2, x2, x1
	mov	x4, x3
	cmp	x16, x14
	b.le	LBB0_2
	b	LBB0_4
LBB0_3:
	movi.2d	v24, #0000000000000000
	mov	w16, #1                         ; =0x1
	movi.2d	v30, #0000000000000000
	movi.2d	v31, #0000000000000000
	movi.2d	v1, #0000000000000000
	movi.2d	v25, #0000000000000000
	movi.2d	v26, #0000000000000000
	movi.2d	v28, #0000000000000000
	movi.2d	v29, #0000000000000000
	movi.2d	v19, #0000000000000000
	movi.2d	v21, #0000000000000000
	movi.2d	v23, #0000000000000000
	movi.2d	v27, #0000000000000000
	movi.2d	v7, #0000000000000000
	movi.2d	v17, #0000000000000000
	movi.2d	v20, #0000000000000000
	movi.2d	v22, #0000000000000000
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	movi.2d	v16, #0000000000000000
	movi.2d	v18, #0000000000000000
	movi.2d	v0, #0000000000000000
	movi.2d	v2, #0000000000000000
	movi.2d	v3, #0000000000000000
	movi.2d	v6, #0000000000000000
LBB0_4:                                 ; %L100.preheader
	mov.16b	v8, v1
	cmp	x16, x14
	b.le	LBB0_6
; %bb.5:
	mov.16b	v1, v2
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
	mov.16b	v20, v21
	mov.16b	v21, v22
	mov.16b	v22, v23
	mov.16b	v23, v24
	mov.16b	v24, v25
	mov.16b	v25, v26
	mov.16b	v26, v27
	mov.16b	v27, v28
	mov.16b	v28, v29
	mov.16b	v29, v30
	mov.16b	v30, v31
	mov.16b	v31, v8
	b	LBB0_8
LBB0_6:                                 ; %L115.lr.ph
	add	x17, x11, x12, lsl #3
	mov.16b	v1, v2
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
	mov.16b	v20, v21
	mov.16b	v21, v22
	mov.16b	v22, v23
	mov.16b	v23, v24
	mov.16b	v24, v25
	mov.16b	v25, v26
	mov.16b	v26, v27
	mov.16b	v27, v28
	mov.16b	v28, v29
	mov.16b	v29, v30
	mov.16b	v30, v31
	mov.16b	v31, v8
LBB0_7:                                 ; %L115
                                        ; =>This Inner Loop Header: Depth=1
	str	q0, [sp]                        ; 16-byte Folded Spill
	sub	x1, x16, #1
	mul	x2, x1, x13
	lsl	x2, x2, #2
	add	x3, x10, x2
	ldp	q0, q8, [x3]
	ldp	q9, q10, [x3, #32]
	ldr	s11, [x11, x1, lsl #2]
	add	x2, x15, x2
	ldp	q12, q13, [x2]
	ldp	q14, q15, [x2, #32]
	fmla.4s	v31, v10, v11[0]
	fmla.4s	v30, v9, v11[0]
	fmla.4s	v29, v8, v11[0]
	add	x2, x1, x12
	fmla.4s	v23, v0, v11[0]
	fmla.4s	v28, v15, v11[0]
	fmla.4s	v27, v14, v11[0]
	fmla.4s	v25, v13, v11[0]
	fmla.4s	v24, v12, v11[0]
	ldr	s11, [x11, x2, lsl #2]
	fmla.4s	v26, v10, v11[0]
	fmla.4s	v22, v9, v11[0]
	fmla.4s	v20, v8, v11[0]
	fmla.4s	v18, v0, v11[0]
	fmla.4s	v21, v15, v11[0]
	fmla.4s	v19, v14, v11[0]
	fmla.4s	v16, v13, v11[0]
	fmla.4s	v6, v12, v11[0]
	ldr	s11, [x17, x1, lsl #2]
	fmla.4s	v17, v10, v11[0]
	fmla.4s	v7, v9, v11[0]
	fmla.4s	v4, v8, v11[0]
	fmla.4s	v3, v0, v11[0]
	ldr	q0, [sp]                        ; 16-byte Folded Reload
	fmla.4s	v5, v15, v11[0]
	fmla.4s	v2, v14, v11[0]
	fmla.4s	v1, v13, v11[0]
	fmla.4s	v0, v12, v11[0]
	add	x16, x16, #1
	cmp	x16, x14
	b.le	LBB0_7
LBB0_8:                                 ; %L161
	stp	q23, q29, [x8]
	stp	q30, q31, [x8, #32]
	stp	q24, q25, [x8, #64]
	stp	q27, q28, [x8, #96]
	add	x10, x8, x9, lsl #2
	stp	q22, q26, [x10, #32]
	stp	q18, q20, [x10]
	stp	q19, q21, [x10, #96]
	stp	q6, q16, [x10, #64]
	add	x8, x8, x9, lsl #3
	stp	q7, q17, [x8, #32]
	stp	q3, q4, [x8]
	stp	q2, q5, [x8, #96]
	stp	q0, q1, [x8, #64]
	ldp	x29, x30, [sp, #96]             ; 16-byte Folded Reload
	ldp	d9, d8, [sp, #80]               ; 16-byte Folded Reload
	ldp	d11, d10, [sp, #64]             ; 16-byte Folded Reload
	ldp	d13, d12, [sp, #48]             ; 16-byte Folded Reload
	ldp	d15, d14, [sp, #32]             ; 16-byte Folded Reload
	add	sp, sp, #112
	ret
                                        ; -- End function
.subsections_via_symbols
