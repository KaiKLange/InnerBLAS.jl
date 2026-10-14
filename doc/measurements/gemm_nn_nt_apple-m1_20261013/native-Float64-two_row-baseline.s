	.build_version macos, 14, 0
	.section	__TEXT,__text,regular,pure_instructions
	.globl	"_julia_tile!_5443"             ; -- Begin function julia_tile!_5443
	.p2align	2
"_julia_tile!_5443":                    ; @"julia_tile!_5443"
; Function Signature: tile!(Base.Val{:baseline}, InnerBLAS.RegisterTile{8, 2, 3, 2}, Array{Float64, 2}, Base.SubArray{Float64, 2, Array{Float64, 2}, Tuple{Base.UnitRange{Int64}, Base.Slice{Base.OneTo{Int64}}}, false}, Array{Float64, 2})
; %bb.0:                                ; %top
	;DEBUG_VALUE: tile!:A <- [$x0+0]
	;DEBUG_VALUE: tile!:A <- [$x0+0]
	;DEBUG_VALUE: tile!:B <- [$x1+0]
	;DEBUG_VALUE: tile!:B <- [$x1+0]
	;DEBUG_VALUE: tile!:C <- [$x3+0]
	;DEBUG_VALUE: tile!:C <- [$x3+0]
	sub	sp, sp, #208
	stp	d15, d14, [sp, #96]             ; 16-byte Folded Spill
	stp	d13, d12, [sp, #112]            ; 16-byte Folded Spill
	stp	d11, d10, [sp, #128]            ; 16-byte Folded Spill
	stp	d9, d8, [sp, #144]              ; 16-byte Folded Spill
	stp	x22, x21, [sp, #160]            ; 16-byte Folded Spill
	stp	x20, x19, [sp, #176]            ; 16-byte Folded Spill
	stp	x29, x30, [sp, #192]            ; 16-byte Folded Spill
	add	x29, sp, #192
	ldr	x8, [x2]
	ldr	x13, [x0]
	ldr	x14, [x8]
	ldr	x17, [x8, #16]
	ldr	x1, [x1, #8]
	lsl	x16, x1, #3
	ldr	x8, [x3]
	ldr	x9, [x3, #16]
	ldp	x15, x10, [x0, #16]
	lsl	x11, x17, #4
	lsl	x12, x15, #3
	movi.2d	v0, #0000000000000000
	cmp	x10, #2
	b.ge	LBB0_2
; %bb.1:
	stp	q0, q0, [sp, #32]               ; 32-byte Folded Spill
	mov	w0, #1                          ; =0x1
	stp	q0, q0, [sp, #64]               ; 32-byte Folded Spill
	movi.2d	v4, #0000000000000000
	movi.2d	v29, #0000000000000000
	movi.2d	v30, #0000000000000000
	movi.2d	v28, #0000000000000000
	movi.2d	v15, #0000000000000000
	movi.2d	v23, #0000000000000000
	movi.2d	v25, #0000000000000000
	movi.2d	v27, #0000000000000000
	movi.2d	v31, #0000000000000000
	movi.2d	v19, #0000000000000000
	movi.2d	v21, #0000000000000000
	movi.2d	v24, #0000000000000000
	movi.2d	v26, #0000000000000000
	movi.2d	v7, #0000000000000000
	movi.2d	v17, #0000000000000000
	movi.2d	v20, #0000000000000000
	movi.2d	v22, #0000000000000000
	movi.2d	v6, #0000000000000000
	movi.2d	v16, #0000000000000000
	movi.2d	v18, #0000000000000000
	cmp	x0, x10
	b.gt	LBB0_7
	b	LBB0_5
LBB0_2:                                 ; %L74.preheader.lr.ph
	str	q0, [sp, #64]                   ; 16-byte Folded Spill
	add	x0, x14, x16
	movi.2d	v6, #0000000000000000
	lsl	x2, x15, #4
	movi.2d	v16, #0000000000000000
	sub	x4, x11, #8
	movi.2d	v18, #0000000000000000
	lsl	x5, x17, #3
	movi.2d	v7, #0000000000000000
	sub	x5, x5, #8
	movi.2d	v17, #0000000000000000
	mov	w6, #2                          ; =0x2
	movi.2d	v20, #0000000000000000
	mov	x7, x13
	movi.2d	v22, #0000000000000000
	movi.2d	v19, #0000000000000000
	movi.2d	v21, #0000000000000000
	movi.2d	v24, #0000000000000000
	movi.2d	v26, #0000000000000000
	movi.2d	v23, #0000000000000000
	movi.2d	v25, #0000000000000000
	movi.2d	v27, #0000000000000000
	movi.2d	v31, #0000000000000000
	movi.2d	v29, #0000000000000000
	movi.2d	v30, #0000000000000000
	movi.2d	v28, #0000000000000000
	movi.2d	v15, #0000000000000000
	stp	q0, q0, [sp, #32]               ; 32-byte Folded Spill
	str	q0, [sp, #80]                   ; 16-byte Folded Spill
	movi.2d	v4, #0000000000000000
LBB0_3:                                 ; %L74.preheader
                                        ; =>This Inner Loop Header: Depth=1
	stp	q28, q15, [sp]                  ; 32-byte Folded Spill
	ldp	q9, q8, [x7]
	ldp	q10, q11, [x7, #32]
	ldp	q13, q12, [x7, #64]
	ldp	q5, q28, [sp, #32]              ; 32-byte Folded Reload
	ldp	q14, q15, [x7, #96]
	ldp	q3, q1, [sp, #64]               ; 32-byte Folded Reload
	ldur	d0, [x0, #-8]
	fmla.2d	v4, v11, v0[0]
	fmla.2d	v28, v9, v0[0]
	fmla.2d	v1, v8, v0[0]
	str	q1, [sp, #80]                   ; 16-byte Folded Spill
	fmla.2d	v5, v10, v0[0]
	ldr	q1, [sp, #16]                   ; 16-byte Folded Reload
	fmla.2d	v1, v15, v0[0]
	str	q1, [sp, #16]                   ; 16-byte Folded Spill
	fmla.2d	v29, v13, v0[0]
	fmla.2d	v30, v12, v0[0]
	ldr	q1, [sp]                        ; 16-byte Folded Reload
	fmla.2d	v1, v14, v0[0]
	str	q1, [sp]                        ; 16-byte Folded Spill
	add	x19, x0, x5
	ld1r.2d	{ v0 }, [x19], #8
	fmla.2d	v23, v0, v9
	fmla.2d	v25, v0, v8
	fmla.2d	v27, v0, v10
	fmla.2d	v31, v0, v11
	fmla.2d	v19, v0, v13
	fmla.2d	v21, v0, v12
	fmla.2d	v24, v0, v14
	mov	x20, x0
	ld1r.2d	{ v1 }, [x20], x4
	ld1r.2d	{ v2 }, [x20], #8
	fmla.2d	v26, v0, v15
	fmla.2d	v7, v2, v9
	fmla.2d	v17, v2, v8
	fmla.2d	v20, v2, v10
	fmla.2d	v22, v2, v11
	fmla.2d	v3, v2, v13
	fmla.2d	v6, v2, v12
	fmla.2d	v16, v2, v14
	mov.16b	v14, v5
	fmla.2d	v18, v2, v15
	mov.16b	v5, v3
	ldp	q3, q15, [sp]                   ; 32-byte Folded Reload
	add	x21, x7, x12
	ldp	q0, q2, [x21]
	ldp	q9, q8, [x21, #32]
	ldp	q10, q11, [x21, #64]
	ldp	q13, q12, [x21, #96]
	fmla.2d	v14, v1, v9
	str	q14, [sp, #32]                  ; 16-byte Folded Spill
	ldr	q14, [sp, #80]                  ; 16-byte Folded Reload
	fmla.2d	v14, v1, v2
	str	q14, [sp, #80]                  ; 16-byte Folded Spill
	fmla.2d	v28, v1, v0
	str	q28, [sp, #48]                  ; 16-byte Folded Spill
	fmla.2d	v4, v1, v8
	fmla.2d	v3, v1, v13
	mov.16b	v28, v3
	fmla.2d	v30, v1, v11
	fmla.2d	v29, v1, v10
	fmla.2d	v15, v1, v12
	ldr	d1, [x19]
	fmla.2d	v31, v8, v1[0]
	fmla.2d	v27, v9, v1[0]
	fmla.2d	v25, v2, v1[0]
	fmla.2d	v23, v0, v1[0]
	fmla.2d	v26, v12, v1[0]
	fmla.2d	v24, v13, v1[0]
	fmla.2d	v21, v11, v1[0]
	fmla.2d	v19, v10, v1[0]
	ldr	d1, [x20]
	fmla.2d	v22, v8, v1[0]
	fmla.2d	v20, v9, v1[0]
	fmla.2d	v17, v2, v1[0]
	fmla.2d	v7, v0, v1[0]
	fmla.2d	v18, v12, v1[0]
	fmla.2d	v16, v13, v1[0]
	fmla.2d	v6, v11, v1[0]
	fmla.2d	v5, v10, v1[0]
	str	q5, [sp, #64]                   ; 16-byte Folded Spill
	add	x6, x6, #2
	add	x7, x7, x2
	add	x0, x0, #16
	cmp	x6, x10
	b.le	LBB0_3
; %bb.4:                                ; %L140.preheader.loopexit
	sub	x0, x6, #1
	cmp	x0, x10
	b.gt	LBB0_7
LBB0_5:                                 ; %L155.lr.ph
	add	x1, x0, x1
	add	x17, x1, x17
	add	x17, x14, x17, lsl #3
	sub	x17, x17, #16
	add	x16, x16, x0, lsl #3
	add	x14, x16, x14
	sub	x16, x14, #16
	sub	x14, x0, #1
	mul	x14, x15, x14
	add	x13, x13, x14, lsl #3
	add	x13, x13, #64
	mov	x14, x16
LBB0_6:                                 ; %L155
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q1, q0, [x13, #-32]
	ldp	q2, q8, [x13, #-64]
	ldp	q10, q9, [x13, #32]
	ldp	q11, q12, [x13]
	ld1r.2d	{ v13 }, [x14], #8
	ldr	q5, [sp, #80]                   ; 16-byte Folded Reload
	fmla.2d	v5, v13, v8
	str	q5, [sp, #80]                   ; 16-byte Folded Spill
	ldr	q5, [sp, #48]                   ; 16-byte Folded Reload
	fmla.2d	v5, v13, v2
	str	q5, [sp, #48]                   ; 16-byte Folded Spill
	ldr	q5, [sp, #32]                   ; 16-byte Folded Reload
	fmla.2d	v5, v13, v1
	str	q5, [sp, #32]                   ; 16-byte Folded Spill
	fmla.2d	v4, v13, v0
	fmla.2d	v30, v13, v12
	fmla.2d	v29, v13, v11
	ld1r.2d	{ v14 }, [x17], #8
	fmla.2d	v28, v13, v10
	fmla.2d	v15, v13, v9
	fmla.2d	v25, v14, v8
	fmla.2d	v23, v14, v2
	fmla.2d	v27, v14, v1
	fmla.2d	v31, v14, v0
	fmla.2d	v21, v14, v12
	fmla.2d	v19, v14, v11
	fmla.2d	v24, v14, v10
	fmla.2d	v26, v14, v9
	ldr	d13, [x16, x11]
	fmla.2d	v20, v1, v13[0]
	fmla.2d	v17, v8, v13[0]
	fmla.2d	v7, v2, v13[0]
	fmla.2d	v22, v0, v13[0]
	fmla.2d	v16, v10, v13[0]
	fmla.2d	v6, v12, v13[0]
	ldr	q0, [sp, #64]                   ; 16-byte Folded Reload
	fmla.2d	v0, v11, v13[0]
	str	q0, [sp, #64]                   ; 16-byte Folded Spill
	fmla.2d	v18, v9, v13[0]
	add	x0, x0, #1
	add	x13, x13, x12
	mov	x16, x14
	cmp	x0, x10
	b.le	LBB0_6
LBB0_7:                                 ; %L203
	ldr	q1, [sp, #48]                   ; 16-byte Folded Reload
	ldr	q0, [sp, #80]                   ; 16-byte Folded Reload
	stp	q1, q0, [x8]
	ldr	q0, [sp, #32]                   ; 16-byte Folded Reload
	stp	q0, q4, [x8, #32]
	stp	q29, q30, [x8, #64]
	stp	q28, q15, [x8, #96]
	add	x10, x8, x9, lsl #3
	stp	q27, q31, [x10, #32]
	stp	q23, q25, [x10]
	stp	q24, q26, [x10, #96]
	stp	q19, q21, [x10, #64]
	add	x8, x8, x9, lsl #4
	stp	q20, q22, [x8, #32]
	stp	q7, q17, [x8]
	stp	q16, q18, [x8, #96]
	ldr	q0, [sp, #64]                   ; 16-byte Folded Reload
	stp	q0, q6, [x8, #64]
	mov	x0, x3
	ldp	x29, x30, [sp, #192]            ; 16-byte Folded Reload
	ldp	x20, x19, [sp, #176]            ; 16-byte Folded Reload
	ldp	x22, x21, [sp, #160]            ; 16-byte Folded Reload
	ldp	d9, d8, [sp, #144]              ; 16-byte Folded Reload
	ldp	d11, d10, [sp, #128]            ; 16-byte Folded Reload
	ldp	d13, d12, [sp, #112]            ; 16-byte Folded Reload
	ldp	d15, d14, [sp, #96]             ; 16-byte Folded Reload
	add	sp, sp, #208
	ret
                                        ; -- End function
.subsections_via_symbols
