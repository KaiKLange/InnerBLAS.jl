	.build_version macos, 14, 0
	.section	__TEXT,__text,regular,pure_instructions
	.globl	"_japi1_scheduled!_5817"        ; -- Begin function japi1_scheduled!_5817
	.p2align	2
"_japi1_scheduled!_5817":               ; @"japi1_scheduled!_5817"
; Function Signature: scheduled!(Base.Val{:baseline}, InnerBLAS.RegisterTile{16, 2, 3, 1}, Array{Float32, 2}, Array{Float32, 2}, Array{Float32, 2})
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
	lsl	x11, x14, #2
	cmp	x10, #1
	b.lt	LBB0_5
; %bb.1:                                ; %L52.lr.ph
	movi.2d	v1, #0000000000000000
	add	x17, x13, #64
	movi.2d	v8, #0000000000000000
	lsl	x1, x15, #3
	movi.2d	v3, #0000000000000000
	mov	w12, #1                         ; =0x1
	movi.2d	v5, #0000000000000000
	mov	x3, x16
	movi.2d	v2, #0000000000000000
	movi.2d	v4, #0000000000000000
	movi.2d	v7, #0000000000000000
	movi.2d	v17, #0000000000000000
	movi.2d	v6, #0000000000000000
	movi.2d	v16, #0000000000000000
	movi.2d	v19, #0000000000000000
	movi.2d	v21, #0000000000000000
	movi.2d	v18, #0000000000000000
	movi.2d	v20, #0000000000000000
	movi.2d	v22, #0000000000000000
	movi.2d	v26, #0000000000000000
	movi.2d	v24, #0000000000000000
	movi.2d	v25, #0000000000000000
	movi.2d	v27, #0000000000000000
	movi.2d	v28, #0000000000000000
	movi.2d	v23, #0000000000000000
	movi.2d	v29, #0000000000000000
	movi.2d	v30, #0000000000000000
	mov	x2, x16
	movi.2d	v31, #0000000000000000
LBB0_2:                                 ; %L52
                                        ; =>This Inner Loop Header: Depth=1
	str	q8, [sp, #16]                   ; 16-byte Folded Spill
	ldp	q9, q8, [x17, #-32]
	ldp	q10, q11, [x17, #-64]
	ldp	q13, q12, [x17, #32]
	ldp	q14, q15, [x17]
	ld1r.4s	{ v0 }, [x2], #4
	fmla.4s	v29, v0, v11
	fmla.4s	v23, v0, v10
	fmla.4s	v30, v0, v9
	fmla.4s	v31, v0, v8
	fmla.4s	v25, v0, v15
	fmla.4s	v24, v0, v14
	fmla.4s	v27, v0, v13
	fmla.4s	v28, v0, v12
	ldr	s0, [x3, x15, lsl #2]
	fmla.4s	v22, v9, v0[0]
	fmla.4s	v20, v11, v0[0]
	fmla.4s	v18, v10, v0[0]
	fmla.4s	v26, v8, v0[0]
	fmla.4s	v19, v13, v0[0]
	fmla.4s	v16, v15, v0[0]
	fmla.4s	v6, v14, v0[0]
	fmla.4s	v21, v12, v0[0]
	ldr	s0, [x3, x1]
	fmla.4s	v7, v9, v0[0]
	fmla.4s	v4, v11, v0[0]
	fmla.4s	v2, v10, v0[0]
	fmla.4s	v17, v8, v0[0]
	ldr	q8, [sp, #16]                   ; 16-byte Folded Reload
	fmla.4s	v3, v13, v0[0]
	fmla.4s	v8, v15, v0[0]
	fmla.4s	v1, v14, v0[0]
	fmla.4s	v5, v12, v0[0]
	add	x12, x12, #1
	add	x17, x17, x11
	mov	x3, x2
	cmp	x12, x10
	b.le	LBB0_2
; %bb.3:                                ; %L99.preheader
	cmp	x12, x10
	b.le	LBB0_6
LBB0_4:
	mov.16b	v0, v1
	b	LBB0_8
LBB0_5:
	movi.2d	v23, #0000000000000000
	mov	w12, #1                         ; =0x1
	movi.2d	v29, #0000000000000000
	movi.2d	v30, #0000000000000000
	movi.2d	v31, #0000000000000000
	movi.2d	v24, #0000000000000000
	movi.2d	v25, #0000000000000000
	movi.2d	v27, #0000000000000000
	movi.2d	v28, #0000000000000000
	movi.2d	v18, #0000000000000000
	movi.2d	v20, #0000000000000000
	movi.2d	v22, #0000000000000000
	movi.2d	v26, #0000000000000000
	movi.2d	v6, #0000000000000000
	movi.2d	v16, #0000000000000000
	movi.2d	v19, #0000000000000000
	movi.2d	v21, #0000000000000000
	movi.2d	v2, #0000000000000000
	movi.2d	v4, #0000000000000000
	movi.2d	v7, #0000000000000000
	movi.2d	v17, #0000000000000000
	movi.2d	v1, #0000000000000000
	movi.2d	v8, #0000000000000000
	movi.2d	v3, #0000000000000000
	movi.2d	v5, #0000000000000000
	cmp	x12, x10
	b.gt	LBB0_4
LBB0_6:                                 ; %L114.lr.ph
	sub	x16, x16, #4
	add	x17, x16, x15, lsl #2
	add	x15, x16, x15, lsl #3
	sub	x1, x12, #1
	mul	x14, x14, x1
	add	x13, x13, x14, lsl #2
	add	x13, x13, #64
	mov.16b	v0, v1
LBB0_7:                                 ; %L114
                                        ; =>This Inner Loop Header: Depth=1
	stp	q0, q8, [sp]                    ; 32-byte Folded Spill
	ldp	q8, q0, [x13, #-32]
	ldr	s9, [x16, x12, lsl #2]
	fmla.4s	v30, v8, v9[0]
	ldp	q10, q11, [x13, #-64]
	fmla.4s	v29, v11, v9[0]
	fmla.4s	v23, v10, v9[0]
	ldp	q12, q13, [x13]
	ldp	q15, q14, [x13, #32]
	fmla.4s	v31, v0, v9[0]
	fmla.4s	v27, v15, v9[0]
	fmla.4s	v25, v13, v9[0]
	fmla.4s	v24, v12, v9[0]
	fmla.4s	v28, v14, v9[0]
	ldr	s9, [x17, x12, lsl #2]
	fmla.4s	v22, v8, v9[0]
	fmla.4s	v20, v11, v9[0]
	fmla.4s	v18, v10, v9[0]
	fmla.4s	v26, v0, v9[0]
	fmla.4s	v19, v15, v9[0]
	fmla.4s	v16, v13, v9[0]
	fmla.4s	v6, v12, v9[0]
	ldr	s1, [x15, x12, lsl #2]
	fmla.4s	v21, v14, v9[0]
	fmla.4s	v7, v8, v1[0]
	fmla.4s	v4, v11, v1[0]
	fmla.4s	v2, v10, v1[0]
	fmla.4s	v17, v0, v1[0]
	ldp	q0, q8, [sp]                    ; 32-byte Folded Reload
	fmla.4s	v3, v15, v1[0]
	fmla.4s	v8, v13, v1[0]
	fmla.4s	v0, v12, v1[0]
	fmla.4s	v5, v14, v1[0]
	add	x12, x12, #1
	add	x13, x13, x11
	cmp	x12, x10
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
	stp	q2, q4, [x8]
	stp	q3, q5, [x8, #96]
	stp	q0, q8, [x8, #64]
	ldp	x29, x30, [sp, #112]            ; 16-byte Folded Reload
	ldp	d9, d8, [sp, #96]               ; 16-byte Folded Reload
	ldp	d11, d10, [sp, #80]             ; 16-byte Folded Reload
	ldp	d13, d12, [sp, #64]             ; 16-byte Folded Reload
	ldp	d15, d14, [sp, #48]             ; 16-byte Folded Reload
	add	sp, sp, #128
	ret
                                        ; -- End function
.subsections_via_symbols
