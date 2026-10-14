	.build_version macos, 14, 0
	.section	__TEXT,__text,regular,pure_instructions
	.globl	"_julia_tile!_4773"             ; -- Begin function julia_tile!_4773
	.p2align	2
"_julia_tile!_4773":                    ; @"julia_tile!_4773"
; Function Signature: tile!(Base.Val{:advancing}, InnerBLAS.RegisterTile{16, 2, 3, 2}, Array{Float32, 2}, Base.SubArray{Float32, 2, Array{Float32, 2}, Tuple{Base.UnitRange{Int64}, Base.Slice{Base.OneTo{Int64}}}, false}, Array{Float32, 2})
; %bb.0:                                ; %top
	;DEBUG_VALUE: tile!:A <- [$x0+0]
	;DEBUG_VALUE: tile!:A <- [$x0+0]
	;DEBUG_VALUE: tile!:B <- [$x1+0]
	;DEBUG_VALUE: tile!:B <- [$x1+0]
	;DEBUG_VALUE: tile!:C <- [$x3+0]
	;DEBUG_VALUE: tile!:C <- [$x3+0]
	sub	sp, sp, #240
	stp	d15, d14, [sp, #160]            ; 16-byte Folded Spill
	stp	d13, d12, [sp, #176]            ; 16-byte Folded Spill
	stp	d11, d10, [sp, #192]            ; 16-byte Folded Spill
	stp	d9, d8, [sp, #208]              ; 16-byte Folded Spill
	stp	x29, x30, [sp, #224]            ; 16-byte Folded Spill
	add	x29, sp, #224
	ldr	x8, [x2]
	ldr	x12, [x0]
	ldr	x9, [x8]
	ldr	x11, [x8, #16]
	ldr	x8, [x1, #8]
	add	x8, x9, x8, lsl #2
	sub	x13, x8, #4
	ldr	x8, [x3]
	ldr	x9, [x3, #16]
	lsl	x17, x11, #2
	ldp	x14, x10, [x0, #16]
	lsl	x16, x11, #3
	lsl	x11, x14, #2
	cmp	x10, #2
	b.ge	LBB0_4
; %bb.1:
	movi.2d	v12, #0000000000000000
	add	x17, x13, x17
	movi.2d	v20, #0000000000000000
	add	x16, x13, x16
	movi.2d	v28, #0000000000000000
	mov	x0, #-1                         ; =0xffffffffffffffff
	movi.2d	v31, #0000000000000000
	mov	w15, #1                         ; =0x1
	movi.2d	v25, #0000000000000000
	movi.2d	v26, #0000000000000000
	movi.2d	v29, #0000000000000000
	movi.2d	v30, #0000000000000000
	movi.2d	v19, #0000000000000000
	movi.2d	v22, #0000000000000000
	movi.2d	v24, #0000000000000000
	movi.2d	v27, #0000000000000000
	movi.2d	v7, #0000000000000000
	movi.2d	v17, #0000000000000000
	movi.2d	v21, #0000000000000000
	movi.2d	v23, #0000000000000000
	movi.2d	v18, #0000000000000000
	movi.2d	v6, #0000000000000000
	movi.2d	v3, #0000000000000000
	movi.2d	v4, #0000000000000000
	movi.2d	v1, #0000000000000000
	movi.2d	v9, #0000000000000000
	movi.2d	v2, #0000000000000000
	movi.2d	v5, #0000000000000000
	cmp	x15, x10
	b.gt	LBB0_7
LBB0_2:                                 ; %L189.preheader
	lsl	x0, x0, #2
	add	x16, x16, x0
	add	x17, x17, x0
	add	x13, x13, x0
	sub	x0, x15, #1
	mul	x14, x14, x0
	add	x12, x12, x14, lsl #2
	add	x12, x12, #64
	mov.16b	v0, v1
LBB0_3:                                 ; %L189
                                        ; =>This Inner Loop Header: Depth=1
	stp	q9, q0, [x29, #-96]             ; 32-byte Folded Spill
	ldp	q8, q0, [x12, #-32]
	ldr	s9, [x13, x15, lsl #2]
	fmla.4s	v28, v8, v9[0]
	stp	q28, q4, [sp, #96]              ; 32-byte Folded Spill
	ldp	q10, q11, [x12, #-64]
	fmla.4s	v20, v11, v9[0]
	fmla.4s	v12, v10, v9[0]
	mov.16b	v28, v20
	mov.16b	v20, v12
	ldp	q12, q13, [x12]
	ldp	q15, q14, [x12, #32]
	fmla.4s	v31, v0, v9[0]
	fmla.4s	v29, v15, v9[0]
	fmla.4s	v26, v13, v9[0]
	fmla.4s	v25, v12, v9[0]
	fmla.4s	v30, v14, v9[0]
	ldr	s9, [x17, x15, lsl #2]
	fmla.4s	v24, v8, v9[0]
	fmla.4s	v22, v11, v9[0]
	fmla.4s	v19, v10, v9[0]
	fmla.4s	v27, v0, v9[0]
	fmla.4s	v21, v15, v9[0]
	fmla.4s	v17, v13, v9[0]
	fmla.4s	v7, v12, v9[0]
	ldr	s1, [x16, x15, lsl #2]
	fmla.4s	v23, v14, v9[0]
	fmla.4s	v3, v8, v1[0]
	ldr	q4, [sp, #112]                  ; 16-byte Folded Reload
	fmla.4s	v6, v11, v1[0]
	fmla.4s	v18, v10, v1[0]
	fmla.4s	v4, v0, v1[0]
	ldp	q9, q0, [x29, #-96]             ; 32-byte Folded Reload
	fmla.4s	v2, v15, v1[0]
	fmla.4s	v9, v13, v1[0]
	fmla.4s	v0, v12, v1[0]
	mov.16b	v12, v20
	mov.16b	v20, v28
	ldr	q28, [sp, #96]                  ; 16-byte Folded Reload
	fmla.4s	v5, v14, v1[0]
	add	x15, x15, #1
	add	x12, x12, x11
	cmp	x15, x10
	b.le	LBB0_3
	b	LBB0_8
LBB0_4:                                 ; %L109.preheader.lr.ph
	mov	x15, #0                         ; =0x0
	movi.2d	v0, #0000000000000000
	stp	q0, q0, [x29, #-96]             ; 32-byte Folded Spill
	lsl	x0, x14, #3
	stp	q0, q0, [sp, #80]               ; 32-byte Folded Spill
	mov	x1, x12
	stp	q0, q0, [sp, #48]               ; 32-byte Folded Spill
	stp	q0, q0, [sp, #16]               ; 32-byte Folded Spill
	str	q0, [sp, #112]                  ; 16-byte Folded Spill
	movi.2d	v7, #0000000000000000
	movi.2d	v17, #0000000000000000
	movi.2d	v21, #0000000000000000
	movi.2d	v19, #0000000000000000
	movi.2d	v22, #0000000000000000
	movi.2d	v24, #0000000000000000
	movi.2d	v27, #0000000000000000
	movi.2d	v25, #0000000000000000
	movi.2d	v26, #0000000000000000
	movi.2d	v29, #0000000000000000
	movi.2d	v30, #0000000000000000
	str	q0, [sp]                        ; 16-byte Folded Spill
	movi.2d	v20, #0000000000000000
	movi.2d	v28, #0000000000000000
	movi.2d	v31, #0000000000000000
LBB0_5:                                 ; %L109.preheader
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q9, q8, [x1]
	ldp	q10, q11, [x1, #32]
	ldp	q13, q5, [x1, #64]
	ldp	q14, q15, [x1, #96]
	mov	x5, x13
	ld1r.4s	{ v0 }, [x5], #4
	fmla.4s	v31, v0, v11
	ldp	q12, q23, [sp]                  ; 32-byte Folded Reload
	fmla.4s	v12, v0, v9
	fmla.4s	v20, v0, v8
	fmla.4s	v28, v0, v10
	fmla.4s	v30, v0, v15
	fmla.4s	v25, v0, v13
	fmla.4s	v26, v0, v5
	fmla.4s	v29, v0, v14
	add	x4, x13, x17
	ld1r.4s	{ v0 }, [x4], #4
	fmla.4s	v19, v0, v9
	fmla.4s	v22, v0, v8
	add	x2, x13, x16
	fmla.4s	v24, v0, v10
	fmla.4s	v27, v0, v11
	fmla.4s	v7, v0, v13
	fmla.4s	v17, v0, v5
	fmla.4s	v21, v0, v14
	fmla.4s	v23, v0, v15
	ld1r.4s	{ v0 }, [x2], #4
	ldp	q3, q6, [sp, #48]               ; 32-byte Folded Reload
	fmla.4s	v6, v0, v9
	fmla.4s	v3, v0, v8
	ldr	q4, [sp, #32]                   ; 16-byte Folded Reload
	fmla.4s	v4, v0, v10
	ldr	q16, [sp, #112]                 ; 16-byte Folded Reload
	fmla.4s	v16, v0, v11
	ldp	q2, q1, [x29, #-96]             ; 32-byte Folded Reload
	fmla.4s	v1, v0, v13
	fmla.4s	v2, v0, v5
	ldp	q18, q5, [sp, #80]              ; 32-byte Folded Reload
	fmla.4s	v5, v0, v14
	fmla.4s	v18, v0, v15
	add	x6, x1, x11
	ldp	q8, q0, [x6, #32]
	ldr	s9, [x5]
	fmla.4s	v28, v8, v9[0]
	ldp	q10, q11, [x6]
	fmla.4s	v20, v11, v9[0]
	fmla.4s	v12, v10, v9[0]
	str	q12, [sp]                       ; 16-byte Folded Spill
	fmla.4s	v31, v0, v9[0]
	ldp	q13, q12, [x6, #96]
	fmla.4s	v29, v13, v9[0]
	ldp	q14, q15, [x6, #64]
	fmla.4s	v26, v15, v9[0]
	fmla.4s	v25, v14, v9[0]
	fmla.4s	v30, v12, v9[0]
	ldr	s9, [x4]
	fmla.4s	v27, v0, v9[0]
	fmla.4s	v24, v8, v9[0]
	fmla.4s	v22, v11, v9[0]
	fmla.4s	v19, v10, v9[0]
	fmla.4s	v23, v12, v9[0]
	fmla.4s	v21, v13, v9[0]
	fmla.4s	v17, v15, v9[0]
	fmla.4s	v7, v14, v9[0]
	ldr	s9, [x2]
	fmla.4s	v16, v0, v9[0]
	fmla.4s	v4, v8, v9[0]
	stp	q23, q4, [sp, #16]              ; 32-byte Folded Spill
	fmla.4s	v3, v11, v9[0]
	fmla.4s	v6, v10, v9[0]
	stp	q3, q6, [sp, #48]               ; 32-byte Folded Spill
	fmla.4s	v18, v12, v9[0]
	str	q18, [sp, #80]                  ; 16-byte Folded Spill
	fmla.4s	v5, v13, v9[0]
	stp	q5, q16, [sp, #96]              ; 32-byte Folded Spill
	fmla.4s	v2, v15, v9[0]
	fmla.4s	v1, v14, v9[0]
	stp	q2, q1, [x29, #-96]             ; 32-byte Folded Spill
	add	x13, x13, #8
	add	x2, x15, #2
	add	x4, x15, #4
	add	x1, x1, x0
	mov	x15, x2
	cmp	x4, x10
	b.le	LBB0_5
; %bb.6:                                ; %L164.preheader.loopexit
	mvn	x0, x2
	add	x15, x2, #1
	add	x16, x13, x16
	add	x17, x13, x17
	ldp	q9, q1, [x29, #-96]             ; 32-byte Folded Reload
	ldp	q6, q18, [sp, #48]              ; 32-byte Folded Reload
	ldp	q5, q2, [sp, #80]               ; 32-byte Folded Reload
	ldp	q23, q3, [sp, #16]              ; 32-byte Folded Reload
	ldr	q4, [sp, #112]                  ; 16-byte Folded Reload
	ldr	q12, [sp]                       ; 16-byte Folded Reload
	cmp	x15, x10
	b.le	LBB0_2
LBB0_7:
	mov.16b	v0, v1
LBB0_8:                                 ; %L225
	stp	q12, q20, [x8]
	stp	q28, q31, [x8, #32]
	stp	q25, q26, [x8, #64]
	stp	q29, q30, [x8, #96]
	add	x10, x8, x9, lsl #2
	stp	q24, q27, [x10, #32]
	stp	q19, q22, [x10]
	stp	q21, q23, [x10, #96]
	stp	q7, q17, [x10, #64]
	add	x8, x8, x9, lsl #3
	stp	q3, q4, [x8, #32]
	stp	q18, q6, [x8]
	stp	q2, q5, [x8, #96]
	stp	q0, q9, [x8, #64]
	mov	x0, x3
	ldp	x29, x30, [sp, #224]            ; 16-byte Folded Reload
	ldp	d9, d8, [sp, #208]              ; 16-byte Folded Reload
	ldp	d11, d10, [sp, #192]            ; 16-byte Folded Reload
	ldp	d13, d12, [sp, #176]            ; 16-byte Folded Reload
	ldp	d15, d14, [sp, #160]            ; 16-byte Folded Reload
	add	sp, sp, #240
	ret
                                        ; -- End function
.subsections_via_symbols
