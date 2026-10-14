	.build_version macos, 14, 0
	.section	__TEXT,__text,regular,pure_instructions
	.globl	"_japi1_scheduled!_7657"        ; -- Begin function japi1_scheduled!_7657
	.p2align	2
"_japi1_scheduled!_7657":               ; @"japi1_scheduled!_7657"
; Function Signature: scheduled!(Base.Val{:baseline}, InnerBLAS.RegisterTile{8, 2, 3, 2}, Array{Float64, 2}, Array{Float64, 2}, Array{Float64, 2})
; %bb.0:                                ; %top
	;DEBUG_VALUE: scheduled!:A <- undef
	;DEBUG_VALUE: scheduled!:B <- undef
	;DEBUG_VALUE: scheduled!:C <- undef
	sub	sp, sp, #192
	stp	d15, d14, [sp, #112]            ; 16-byte Folded Spill
	stp	d13, d12, [sp, #128]            ; 16-byte Folded Spill
	stp	d11, d10, [sp, #144]            ; 16-byte Folded Spill
	stp	d9, d8, [sp, #160]              ; 16-byte Folded Spill
	stp	x29, x30, [sp, #176]            ; 16-byte Folded Spill
	add	x29, sp, #176
	stur	x1, [x29, #-72]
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
	movi.2d	v31, #0000000000000000
	mov	w16, #1                         ; =0x1
	movi.2d	v28, #0000000000000000
	movi.2d	v14, #0000000000000000
	movi.2d	v3, #0000000000000000
	movi.2d	v0, #0000000000000000
	stp	q0, q0, [sp, #32]               ; 32-byte Folded Spill
	movi.2d	v30, #0000000000000000
	movi.2d	v20, #0000000000000000
	movi.2d	v23, #0000000000000000
	movi.2d	v16, #0000000000000000
	movi.2d	v29, #0000000000000000
	movi.2d	v25, #0000000000000000
	movi.2d	v21, #0000000000000000
	movi.2d	v26, #0000000000000000
	movi.2d	v22, #0000000000000000
	movi.2d	v24, #0000000000000000
	movi.2d	v5, #0000000000000000
	movi.2d	v27, #0000000000000000
	movi.2d	v18, #0000000000000000
	movi.2d	v19, #0000000000000000
	movi.2d	v4, #0000000000000000
	movi.2d	v6, #0000000000000000
	movi.2d	v17, #0000000000000000
	str	q0, [sp, #80]                   ; 16-byte Folded Spill
	b	LBB0_4
LBB0_2:                                 ; %L53.preheader.lr.ph
	movi.2d	v4, #0000000000000000
	lsl	x15, x12, #4
	movi.2d	v6, #0000000000000000
	add	x17, x14, #8
	movi.2d	v17, #0000000000000000
	movi.2d	v0, #0000000000000000
	str	q0, [sp, #80]                   ; 16-byte Folded Spill
	add	x1, x17, x13, lsl #4
	mov	w4, #1                          ; =0x1
	movi.2d	v5, #0000000000000000
	mov	x2, x11
	movi.2d	v27, #0000000000000000
	movi.2d	v18, #0000000000000000
	add	x3, x17, x13, lsl #3
	movi.2d	v19, #0000000000000000
	movi.2d	v21, #0000000000000000
	movi.2d	v26, #0000000000000000
	movi.2d	v22, #0000000000000000
	movi.2d	v24, #0000000000000000
	movi.2d	v16, #0000000000000000
	movi.2d	v29, #0000000000000000
	movi.2d	v25, #0000000000000000
	stp	q0, q0, [sp, #32]               ; 32-byte Folded Spill
	movi.2d	v30, #0000000000000000
	movi.2d	v20, #0000000000000000
	movi.2d	v23, #0000000000000000
	movi.2d	v31, #0000000000000000
	movi.2d	v28, #0000000000000000
	movi.2d	v14, #0000000000000000
	movi.2d	v3, #0000000000000000
LBB0_3:                                 ; %L53.preheader
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q2, q1, [x2, #32]
	ldp	d11, d10, [x17, #-8]
	fmla.2d	v3, v1, v11[0]
	ldp	q13, q12, [x2]
	fmla.2d	v31, v13, v11[0]
	fmla.2d	v28, v12, v11[0]
	fmla.2d	v14, v2, v11[0]
	str	q14, [sp, #64]                  ; 16-byte Folded Spill
	ldp	q14, q15, [x2, #96]
	fmla.2d	v23, v15, v11[0]
	str	q23, [sp]                       ; 16-byte Folded Spill
	ldp	q8, q0, [x2, #64]
	ldp	q23, q7, [sp, #32]              ; 32-byte Folded Reload
	fmla.2d	v23, v8, v11[0]
	fmla.2d	v30, v0, v11[0]
	fmla.2d	v20, v14, v11[0]
	str	q20, [sp, #32]                  ; 16-byte Folded Spill
	ldp	d11, d9, [x3, #-8]
	mov.16b	v20, v1
	fmla.2d	v7, v1, v11[0]
	fmla.2d	v16, v13, v11[0]
	fmla.2d	v29, v12, v11[0]
	fmla.2d	v25, v2, v11[0]
	fmla.2d	v24, v15, v11[0]
	fmla.2d	v21, v8, v11[0]
	fmla.2d	v26, v0, v11[0]
	fmla.2d	v22, v14, v11[0]
	ldp	d11, d1, [x1, #-8]
	fmla.2d	v19, v20, v11[0]
	str	q19, [sp, #16]                  ; 16-byte Folded Spill
	fmla.2d	v5, v13, v11[0]
	fmla.2d	v27, v12, v11[0]
	fmla.2d	v18, v2, v11[0]
	ldr	q2, [sp, #80]                   ; 16-byte Folded Reload
	fmla.2d	v2, v15, v11[0]
	str	q2, [sp, #80]                   ; 16-byte Folded Spill
	fmla.2d	v4, v8, v11[0]
	fmla.2d	v6, v0, v11[0]
	fmla.2d	v17, v14, v11[0]
	add	x16, x2, x10
	ldp	q0, q8, [x16]
	ldp	q12, q11, [x16, #32]
	ldp	q13, q14, [x16, #64]
	ldp	q2, q15, [x16, #96]
	mov.16b	v20, v28
	mov.16b	v28, v24
	mov.16b	v24, v25
	mov.16b	v25, v22
	mov.16b	v22, v18
	mov.16b	v19, v29
	mov.16b	v29, v26
	mov.16b	v18, v16
	mov.16b	v26, v3
	ldr	q3, [sp, #64]                   ; 16-byte Folded Reload
	fmla.2d	v3, v12, v10[0]
	str	q3, [sp, #64]                   ; 16-byte Folded Spill
	mov.16b	v3, v26
	mov.16b	v16, v18
	mov.16b	v26, v29
	mov.16b	v29, v19
	mov.16b	v18, v22
	mov.16b	v22, v25
	mov.16b	v25, v24
	mov.16b	v24, v28
	mov.16b	v28, v20
	ldp	q19, q20, [sp, #16]             ; 32-byte Folded Reload
	fmla.2d	v28, v8, v10[0]
	fmla.2d	v31, v0, v10[0]
	fmla.2d	v3, v11, v10[0]
	fmla.2d	v20, v2, v10[0]
	fmla.2d	v30, v14, v10[0]
	fmla.2d	v23, v13, v10[0]
	str	q23, [sp, #32]                  ; 16-byte Folded Spill
	ldr	q23, [sp]                       ; 16-byte Folded Reload
	fmla.2d	v23, v15, v10[0]
	fmla.2d	v25, v12, v9[0]
	fmla.2d	v29, v8, v9[0]
	fmla.2d	v16, v0, v9[0]
	fmla.2d	v7, v11, v9[0]
	str	q7, [sp, #48]                   ; 16-byte Folded Spill
	fmla.2d	v22, v2, v9[0]
	fmla.2d	v26, v14, v9[0]
	fmla.2d	v21, v13, v9[0]
	fmla.2d	v24, v15, v9[0]
	fmla.2d	v18, v12, v1[0]
	fmla.2d	v27, v8, v1[0]
	fmla.2d	v5, v0, v1[0]
	fmla.2d	v19, v11, v1[0]
	fmla.2d	v17, v2, v1[0]
	fmla.2d	v6, v14, v1[0]
	ldp	q14, q0, [sp, #64]              ; 32-byte Folded Reload
	fmla.2d	v4, v13, v1[0]
	fmla.2d	v0, v15, v1[0]
	str	q0, [sp, #80]                   ; 16-byte Folded Spill
	add	x16, x4, #2
	add	x5, x4, #3
	add	x2, x2, x15
	add	x1, x1, #16
	add	x17, x17, #16
	add	x3, x3, #16
	mov	x4, x16
	cmp	x5, x9
	b.le	LBB0_3
LBB0_4:                                 ; %L119.preheader
	mov.16b	v2, v3
	mov.16b	v0, v28
	mov.16b	v12, v23
	mov.16b	v11, v20
	ldp	q9, q28, [sp, #32]              ; 32-byte Folded Reload
	mov.16b	v8, v16
	mov.16b	v16, v21
	mov.16b	v7, v27
	mov.16b	v3, v5
	ldr	x15, [x0, #16]
	cmp	x16, x9
	str	q4, [sp, #64]                   ; 16-byte Folded Spill
	b.le	LBB0_6
; %bb.5:
	mov.16b	v5, v17
	mov.16b	v17, v18
	mov.16b	v4, v19
	mov.16b	v19, v26
	mov.16b	v20, v8
	mov.16b	v21, v22
	mov.16b	v22, v29
	mov.16b	v23, v24
	mov.16b	v24, v25
	mov.16b	v25, v31
	mov.16b	v26, v9
	mov.16b	v27, v28
	mov.16b	v28, v30
	mov.16b	v29, v11
	mov.16b	v30, v12
	mov.16b	v31, v0
	mov.16b	v18, v2
	b	LBB0_8
LBB0_6:                                 ; %L134.lr.ph
	sub	x14, x14, #8
	add	x17, x14, x13, lsl #3
	add	x13, x14, x13, lsl #4
	sub	x1, x16, #1
	mul	x12, x12, x1
	add	x11, x11, x12, lsl #3
	add	x11, x11, #64
	mov.16b	v5, v17
	mov.16b	v17, v18
	mov.16b	v4, v19
	mov.16b	v19, v26
	mov.16b	v20, v8
	mov.16b	v21, v22
	mov.16b	v22, v29
	mov.16b	v23, v24
	mov.16b	v24, v25
	mov.16b	v25, v31
	mov.16b	v26, v9
	mov.16b	v27, v28
	mov.16b	v28, v30
	mov.16b	v29, v11
	mov.16b	v30, v12
	mov.16b	v31, v0
	mov.16b	v18, v2
LBB0_7:                                 ; %L134
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q0, q1, [x11, #-64]
	ldp	q8, q2, [x11, #-32]
	ldp	q9, q10, [x11]
	ldp	q12, q11, [x11, #32]
	ldr	d13, [x14, x16, lsl #3]
	fmla.2d	v14, v8, v13[0]
	fmla.2d	v31, v1, v13[0]
	fmla.2d	v25, v0, v13[0]
	fmla.2d	v18, v2, v13[0]
	fmla.2d	v29, v12, v13[0]
	fmla.2d	v28, v10, v13[0]
	fmla.2d	v26, v9, v13[0]
	fmla.2d	v30, v11, v13[0]
	ldr	d13, [x17, x16, lsl #3]
	fmla.2d	v24, v8, v13[0]
	fmla.2d	v22, v1, v13[0]
	fmla.2d	v20, v0, v13[0]
	fmla.2d	v27, v2, v13[0]
	fmla.2d	v21, v12, v13[0]
	fmla.2d	v19, v10, v13[0]
	fmla.2d	v16, v9, v13[0]
	mov.16b	v15, v14
	ldr	d14, [x13, x16, lsl #3]
	fmla.2d	v23, v11, v13[0]
	fmla.2d	v17, v8, v14[0]
	fmla.2d	v7, v1, v14[0]
	fmla.2d	v3, v0, v14[0]
	fmla.2d	v4, v2, v14[0]
	fmla.2d	v5, v12, v14[0]
	fmla.2d	v6, v10, v14[0]
	ldr	q0, [sp, #64]                   ; 16-byte Folded Reload
	fmla.2d	v0, v9, v14[0]
	str	q0, [sp, #64]                   ; 16-byte Folded Spill
	ldr	q0, [sp, #80]                   ; 16-byte Folded Reload
	fmla.2d	v0, v11, v14[0]
	str	q0, [sp, #80]                   ; 16-byte Folded Spill
	mov.16b	v14, v15
	add	x16, x16, #1
	add	x11, x11, x10
	cmp	x16, x9
	b.le	LBB0_7
LBB0_8:                                 ; %L181
	stp	q25, q31, [x8]
	stp	q14, q18, [x8, #32]
	stp	q26, q28, [x8, #64]
	stp	q29, q30, [x8, #96]
	add	x9, x8, x15, lsl #3
	stp	q24, q27, [x9, #32]
	stp	q20, q22, [x9]
	stp	q21, q23, [x9, #96]
	stp	q16, q19, [x9, #64]
	add	x8, x8, x15, lsl #4
	stp	q17, q4, [x8, #32]
	stp	q3, q7, [x8]
	ldp	q0, q1, [sp, #64]               ; 32-byte Folded Reload
	stp	q5, q1, [x8, #96]
	stp	q0, q6, [x8, #64]
	ldp	x29, x30, [sp, #176]            ; 16-byte Folded Reload
	ldp	d9, d8, [sp, #160]              ; 16-byte Folded Reload
	ldp	d11, d10, [sp, #144]            ; 16-byte Folded Reload
	ldp	d13, d12, [sp, #128]            ; 16-byte Folded Reload
	ldp	d15, d14, [sp, #112]            ; 16-byte Folded Reload
	add	sp, sp, #192
	ret
                                        ; -- End function
.subsections_via_symbols
