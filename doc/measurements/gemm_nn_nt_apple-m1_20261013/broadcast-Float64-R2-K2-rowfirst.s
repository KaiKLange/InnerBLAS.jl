	.build_version macos, 14, 0
	.section	__TEXT,__text,regular,pure_instructions
	.globl	"_japi1_scheduled!_7727"        ; -- Begin function japi1_scheduled!_7727
	.p2align	2
"_japi1_scheduled!_7727":               ; @"japi1_scheduled!_7727"
; Function Signature: scheduled!(Base.Val{:rowfirst}, InnerBLAS.RegisterTile{8, 2, 3, 2}, Array{Float64, 2}, Array{Float64, 2}, Array{Float64, 2})
; %bb.0:                                ; %top
	;DEBUG_VALUE: scheduled!:A <- undef
	;DEBUG_VALUE: scheduled!:B <- undef
	;DEBUG_VALUE: scheduled!:C <- undef
	sub	sp, sp, #128
	stp	d15, d14, [sp, #48]             ; 16-byte Folded Spill
	stp	d13, d12, [sp, #64]             ; 16-byte Folded Spill
	stp	d11, d10, [sp, #80]             ; 16-byte Folded Spill
	stp	d9, d8, [sp, #96]               ; 16-byte Folded Spill
	stp	x29, x30, [sp, #112]            ; 16-byte Folded Spill
	add	x29, sp, #112
	str	x1, [sp, #40]
	ldp	x9, x8, [x1, #16]
	;DEBUG_VALUE: scheduled!:A <- [$x9+0]
	;DEBUG_VALUE: scheduled!:B <- [$x8+0]
	ldr	x0, [x1, #32]
	;DEBUG_VALUE: scheduled!:C <- [$x0+0]
	ldr	x11, [x9]
	ldr	x14, [x8]
	ldr	x13, [x8, #16]
	ldr	x8, [x0]
	ldp	x12, x9, [x9, #16]
	lsl	x10, x12, #3
	cmp	x9, #2
	b.ge	LBB0_2
; %bb.1:
	movi.2d	v23, #0000000000000000
	mov	w15, #1                         ; =0x1
	movi.2d	v29, #0000000000000000
	movi.2d	v30, #0000000000000000
	movi.2d	v31, #0000000000000000
	movi.2d	v18, #0000000000000000
	movi.2d	v20, #0000000000000000
	movi.2d	v22, #0000000000000000
	movi.2d	v26, #0000000000000000
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	movi.2d	v16, #0000000000000000
	movi.2d	v17, #0000000000000000
	movi.2d	v24, #0000000000000000
	movi.2d	v25, #0000000000000000
	movi.2d	v27, #0000000000000000
	movi.2d	v28, #0000000000000000
	movi.2d	v6, #0000000000000000
	movi.2d	v7, #0000000000000000
	movi.2d	v19, #0000000000000000
	movi.2d	v21, #0000000000000000
	movi.2d	v15, #0000000000000000
	movi.2d	v2, #0000000000000000
	movi.2d	v14, #0000000000000000
	movi.2d	v3, #0000000000000000
	b	LBB0_4
LBB0_2:                                 ; %L53.preheader.lr.ph
	movi.2d	v15, #0000000000000000
	lsl	x16, x12, #4
	movi.2d	v2, #0000000000000000
	add	x17, x14, #8
	movi.2d	v14, #0000000000000000
	movi.2d	v3, #0000000000000000
	add	x1, x17, x13, lsl #4
	mov	w4, #1                          ; =0x1
	movi.2d	v6, #0000000000000000
	mov	x2, x11
	movi.2d	v7, #0000000000000000
	movi.2d	v19, #0000000000000000
	add	x3, x17, x13, lsl #3
	movi.2d	v21, #0000000000000000
	movi.2d	v24, #0000000000000000
	movi.2d	v25, #0000000000000000
	movi.2d	v27, #0000000000000000
	movi.2d	v28, #0000000000000000
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	movi.2d	v16, #0000000000000000
	movi.2d	v17, #0000000000000000
	movi.2d	v18, #0000000000000000
	movi.2d	v20, #0000000000000000
	movi.2d	v22, #0000000000000000
	movi.2d	v26, #0000000000000000
	movi.2d	v23, #0000000000000000
	movi.2d	v29, #0000000000000000
	movi.2d	v30, #0000000000000000
	movi.2d	v31, #0000000000000000
LBB0_3:                                 ; %L53.preheader
                                        ; =>This Inner Loop Header: Depth=1
	stp	q14, q2, [sp]                   ; 32-byte Folded Spill
	ldp	q9, q10, [x2, #32]
	ldp	d8, d12, [x17, #-8]
	fmla.2d	v31, v10, v8[0]
	mov.16b	v2, v15
	ldp	q15, q14, [x2]
	fmla.2d	v23, v15, v8[0]
	fmla.2d	v29, v14, v8[0]
	fmla.2d	v30, v9, v8[0]
	ldp	d0, d13, [x3, #-8]
	fmla.2d	v26, v10, v0[0]
	fmla.2d	v18, v15, v0[0]
	fmla.2d	v20, v14, v0[0]
	fmla.2d	v22, v9, v0[0]
	ldp	d1, d11, [x1, #-8]
	fmla.2d	v17, v10, v1[0]
	fmla.2d	v4, v15, v1[0]
	fmla.2d	v5, v14, v1[0]
	fmla.2d	v16, v9, v1[0]
	ldp	q9, q10, [x2, #96]
	fmla.2d	v28, v10, v8[0]
	ldp	q15, q14, [x2, #64]
	fmla.2d	v24, v15, v8[0]
	fmla.2d	v25, v14, v8[0]
	fmla.2d	v27, v9, v8[0]
	fmla.2d	v21, v10, v0[0]
	fmla.2d	v6, v15, v0[0]
	fmla.2d	v7, v14, v0[0]
	fmla.2d	v19, v9, v0[0]
	fmla.2d	v3, v10, v1[0]
	fmla.2d	v2, v15, v1[0]
	mov.16b	v15, v2
	ldr	q2, [sp, #16]                   ; 16-byte Folded Reload
	fmla.2d	v2, v14, v1[0]
	ldr	q14, [sp]                       ; 16-byte Folded Reload
	fmla.2d	v14, v9, v1[0]
	add	x15, x2, x10
	ldp	q0, q1, [x15]
	ldp	q9, q8, [x15, #32]
	fmla.2d	v30, v9, v12[0]
	fmla.2d	v29, v1, v12[0]
	fmla.2d	v23, v0, v12[0]
	fmla.2d	v31, v8, v12[0]
	fmla.2d	v22, v9, v13[0]
	fmla.2d	v20, v1, v13[0]
	fmla.2d	v18, v0, v13[0]
	fmla.2d	v26, v8, v13[0]
	fmla.2d	v16, v9, v11[0]
	fmla.2d	v5, v1, v11[0]
	fmla.2d	v4, v0, v11[0]
	fmla.2d	v17, v8, v11[0]
	ldp	q0, q1, [x15, #64]
	ldp	q9, q8, [x15, #96]
	fmla.2d	v27, v9, v12[0]
	fmla.2d	v25, v1, v12[0]
	fmla.2d	v24, v0, v12[0]
	fmla.2d	v28, v8, v12[0]
	fmla.2d	v19, v9, v13[0]
	fmla.2d	v7, v1, v13[0]
	fmla.2d	v6, v0, v13[0]
	fmla.2d	v21, v8, v13[0]
	add	x15, x4, #2
	fmla.2d	v14, v9, v11[0]
	add	x5, x4, #3
	add	x2, x2, x16
	fmla.2d	v2, v1, v11[0]
	add	x1, x1, #16
	add	x17, x17, #16
	fmla.2d	v15, v0, v11[0]
	add	x3, x3, #16
	mov	x4, x15
	fmla.2d	v3, v8, v11[0]
	cmp	x5, x9
	b.le	LBB0_3
LBB0_4:                                 ; %L143.preheader
	ldr	x16, [x0, #16]
	cmp	x15, x9
	b.gt	LBB0_7
; %bb.5:                                ; %L158.lr.ph
	sub	x14, x14, #8
	add	x17, x14, x13, lsl #3
	add	x13, x14, x13, lsl #4
	sub	x1, x15, #1
	mul	x12, x12, x1
	add	x11, x11, x12, lsl #3
	add	x11, x11, #64
LBB0_6:                                 ; %L158
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q0, q1, [x11, #-64]
	ldr	d8, [x14, x15, lsl #3]
	ldp	q10, q9, [x11, #-32]
	fmla.2d	v30, v10, v8[0]
	fmla.2d	v29, v1, v8[0]
	fmla.2d	v23, v0, v8[0]
	ldr	d11, [x17, x15, lsl #3]
	fmla.2d	v31, v9, v8[0]
	fmla.2d	v22, v10, v11[0]
	fmla.2d	v20, v1, v11[0]
	fmla.2d	v18, v0, v11[0]
	ldr	d12, [x13, x15, lsl #3]
	fmla.2d	v26, v9, v11[0]
	fmla.2d	v16, v10, v12[0]
	fmla.2d	v5, v1, v12[0]
	fmla.2d	v4, v0, v12[0]
	fmla.2d	v17, v9, v12[0]
	ldp	q0, q1, [x11]
	ldp	q10, q9, [x11, #32]
	fmla.2d	v27, v10, v8[0]
	fmla.2d	v25, v1, v8[0]
	fmla.2d	v24, v0, v8[0]
	fmla.2d	v28, v9, v8[0]
	fmla.2d	v19, v10, v11[0]
	fmla.2d	v7, v1, v11[0]
	fmla.2d	v6, v0, v11[0]
	fmla.2d	v21, v9, v11[0]
	fmla.2d	v14, v10, v12[0]
	fmla.2d	v2, v1, v12[0]
	fmla.2d	v15, v0, v12[0]
	add	x15, x15, #1
	add	x11, x11, x10
	fmla.2d	v3, v9, v12[0]
	cmp	x15, x9
	b.le	LBB0_6
LBB0_7:                                 ; %L228
	stp	q23, q29, [x8]
	stp	q30, q31, [x8, #32]
	stp	q24, q25, [x8, #64]
	stp	q27, q28, [x8, #96]
	add	x9, x8, x16, lsl #3
	stp	q22, q26, [x9, #32]
	stp	q18, q20, [x9]
	stp	q19, q21, [x9, #96]
	stp	q6, q7, [x9, #64]
	add	x8, x8, x16, lsl #4
	stp	q16, q17, [x8, #32]
	stp	q4, q5, [x8]
	stp	q14, q3, [x8, #96]
	stp	q15, q2, [x8, #64]
	ldp	x29, x30, [sp, #112]            ; 16-byte Folded Reload
	ldp	d9, d8, [sp, #96]               ; 16-byte Folded Reload
	ldp	d11, d10, [sp, #80]             ; 16-byte Folded Reload
	ldp	d13, d12, [sp, #64]             ; 16-byte Folded Reload
	ldp	d15, d14, [sp, #48]             ; 16-byte Folded Reload
	add	sp, sp, #128
	ret
                                        ; -- End function
.subsections_via_symbols
