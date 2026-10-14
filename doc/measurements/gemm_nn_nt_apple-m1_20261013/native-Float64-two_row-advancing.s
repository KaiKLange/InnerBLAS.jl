	.build_version macos, 14, 0
	.section	__TEXT,__text,regular,pure_instructions
	.globl	"_julia_tile!_5515"             ; -- Begin function julia_tile!_5515
	.p2align	2
"_julia_tile!_5515":                    ; @"julia_tile!_5515"
; Function Signature: tile!(Base.Val{:advancing}, InnerBLAS.RegisterTile{8, 2, 3, 2}, Array{Float64, 2}, Base.SubArray{Float64, 2, Array{Float64, 2}, Tuple{Base.UnitRange{Int64}, Base.Slice{Base.OneTo{Int64}}}, false}, Array{Float64, 2})
; %bb.0:                                ; %top
	;DEBUG_VALUE: tile!:A <- [$x0+0]
	;DEBUG_VALUE: tile!:A <- [$x0+0]
	;DEBUG_VALUE: tile!:B <- [$x1+0]
	;DEBUG_VALUE: tile!:B <- [$x1+0]
	;DEBUG_VALUE: tile!:C <- [$x3+0]
	;DEBUG_VALUE: tile!:C <- [$x3+0]
	sub	sp, sp, #288
	stp	d15, d14, [sp, #192]            ; 16-byte Folded Spill
	stp	d13, d12, [sp, #208]            ; 16-byte Folded Spill
	stp	d11, d10, [sp, #224]            ; 16-byte Folded Spill
	stp	d9, d8, [sp, #240]              ; 16-byte Folded Spill
	stp	x28, x27, [sp, #256]            ; 16-byte Folded Spill
	stp	x29, x30, [sp, #272]            ; 16-byte Folded Spill
	add	x29, sp, #272
	ldr	x8, [x2]
	ldr	x12, [x0]
	ldr	x9, [x8]
	ldr	x11, [x8, #16]
	ldr	x8, [x1, #8]
	add	x8, x9, x8, lsl #3
	sub	x13, x8, #8
	ldr	x8, [x3]
	ldr	x9, [x3, #16]
	lsl	x17, x11, #3
	ldp	x14, x10, [x0, #16]
	lsl	x16, x11, #4
	lsl	x11, x14, #3
	cmp	x10, #2
	b.ge	LBB0_2
; %bb.1:
	movi.2d	v20, #0000000000000000
	add	x17, x13, x17
	movi.2d	v28, #0000000000000000
	add	x16, x13, x16
	movi.2d	v31, #0000000000000000
	mov	x0, #-1                         ; =0xffffffffffffffff
	movi.2d	v16, #0000000000000000
	mov	w15, #1                         ; =0x1
	movi.2d	v25, #0000000000000000
	movi.2d	v26, #0000000000000000
	movi.2d	v29, #0000000000000000
	movi.2d	v30, #0000000000000000
	movi.2d	v19, #0000000000000000
	movi.2d	v22, #0000000000000000
	movi.2d	v24, #0000000000000000
	movi.2d	v27, #0000000000000000
	movi.2d	v12, #0000000000000000
	movi.2d	v2, #0000000000000000
	movi.2d	v21, #0000000000000000
	movi.2d	v23, #0000000000000000
	movi.2d	v7, #0000000000000000
	movi.2d	v17, #0000000000000000
	movi.2d	v4, #0000000000000000
	movi.2d	v18, #0000000000000000
	movi.2d	v1, #0000000000000000
	movi.2d	v15, #0000000000000000
	movi.2d	v5, #0000000000000000
	movi.2d	v6, #0000000000000000
	b	LBB0_5
LBB0_2:                                 ; %L109.preheader.lr.ph
	mov	x15, #0                         ; =0x0
	movi.2d	v0, #0000000000000000
	stur	q0, [x29, #-96]                 ; 16-byte Folded Spill
	stur	q0, [x29, #-128]                ; 16-byte Folded Spill
	lsl	x0, x14, #4
	stp	q0, q0, [sp, #112]              ; 32-byte Folded Spill
	mov	x1, x12
	stp	q0, q0, [sp, #80]               ; 32-byte Folded Spill
	str	q0, [sp, #64]                   ; 16-byte Folded Spill
	stur	q0, [x29, #-112]                ; 16-byte Folded Spill
	stp	q0, q0, [sp, #32]               ; 32-byte Folded Spill
	str	q0, [sp, #16]                   ; 16-byte Folded Spill
	movi.2d	v11, #0000000000000000
	movi.2d	v19, #0000000000000000
	movi.2d	v22, #0000000000000000
	movi.2d	v24, #0000000000000000
	movi.2d	v27, #0000000000000000
	movi.2d	v25, #0000000000000000
	movi.2d	v26, #0000000000000000
	movi.2d	v29, #0000000000000000
	movi.2d	v30, #0000000000000000
	movi.2d	v20, #0000000000000000
	movi.2d	v28, #0000000000000000
	movi.2d	v31, #0000000000000000
	movi.2d	v16, #0000000000000000
LBB0_3:                                 ; %L109.preheader
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q9, q8, [x1]
	ldp	q10, q4, [x1, #32]
	ldp	q13, q1, [x1, #64]
	ldp	q14, q15, [x1, #96]
	mov	x5, x13
	ld1r.2d	{ v0 }, [x5], #8
	fmla.2d	v16, v0, v4
	fmla.2d	v20, v0, v9
	fmla.2d	v28, v0, v8
	fmla.2d	v31, v0, v10
	add	x2, x13, x16
	fmla.2d	v30, v0, v15
	fmla.2d	v25, v0, v13
	add	x4, x13, x17
	fmla.2d	v26, v0, v1
	fmla.2d	v29, v0, v14
	ld1r.2d	{ v0 }, [x4], #8
	fmla.2d	v19, v0, v9
	fmla.2d	v22, v0, v8
	fmla.2d	v24, v0, v10
	fmla.2d	v27, v0, v4
	ldp	q7, q12, [sp, #32]              ; 32-byte Folded Reload
	fmla.2d	v12, v0, v13
	fmla.2d	v7, v0, v1
	ldr	q5, [sp, #16]                   ; 16-byte Folded Reload
	fmla.2d	v5, v0, v14
	fmla.2d	v11, v0, v15
	ld1r.2d	{ v0 }, [x2], #8
	ldp	q23, q18, [sp, #80]             ; 32-byte Folded Reload
	fmla.2d	v18, v0, v9
	fmla.2d	v23, v0, v8
	ldr	q3, [sp, #64]                   ; 16-byte Folded Reload
	fmla.2d	v3, v0, v10
	ldp	q2, q21, [x29, #-112]           ; 32-byte Folded Reload
	fmla.2d	v2, v0, v4
	fmla.2d	v21, v0, v13
	ldur	q6, [x29, #-128]                ; 16-byte Folded Reload
	fmla.2d	v6, v0, v1
	ldp	q1, q4, [sp, #112]              ; 32-byte Folded Reload
	fmla.2d	v4, v0, v14
	fmla.2d	v1, v0, v15
	add	x6, x1, x11
	ldp	q17, q8, [x6]
	ldp	q10, q9, [x6, #32]
	ldr	q0, [x6, #64]
	str	q0, [sp]                        ; 16-byte Folded Spill
	mov.16b	v0, v11
	ldp	q11, q14, [x6, #80]
	stur	q11, [x29, #-96]                ; 16-byte Folded Spill
	ldr	q13, [x6, #112]
	ldr	d15, [x5]
	fmla.2d	v31, v10, v15[0]
	fmla.2d	v28, v8, v15[0]
	fmla.2d	v20, v17, v15[0]
	fmla.2d	v16, v9, v15[0]
	fmla.2d	v29, v14, v15[0]
	fmla.2d	v26, v11, v15[0]
	mov.16b	v11, v0
	ldr	q0, [sp]                        ; 16-byte Folded Reload
	fmla.2d	v25, v0, v15[0]
	fmla.2d	v30, v13, v15[0]
	ldr	d15, [x4]
	fmla.2d	v27, v9, v15[0]
	fmla.2d	v24, v10, v15[0]
	fmla.2d	v22, v8, v15[0]
	fmla.2d	v19, v17, v15[0]
	fmla.2d	v11, v13, v15[0]
	fmla.2d	v5, v14, v15[0]
	str	q5, [sp, #16]                   ; 16-byte Folded Spill
	ldur	q5, [x29, #-96]                 ; 16-byte Folded Reload
	fmla.2d	v7, v5, v15[0]
	fmla.2d	v12, v0, v15[0]
	stp	q7, q12, [sp, #32]              ; 32-byte Folded Spill
	ldr	d15, [x2]
	fmla.2d	v2, v9, v15[0]
	stur	q2, [x29, #-112]                ; 16-byte Folded Spill
	fmla.2d	v3, v10, v15[0]
	fmla.2d	v23, v8, v15[0]
	stp	q3, q23, [sp, #64]              ; 32-byte Folded Spill
	fmla.2d	v18, v17, v15[0]
	fmla.2d	v1, v13, v15[0]
	stp	q18, q1, [sp, #96]              ; 32-byte Folded Spill
	fmla.2d	v4, v14, v15[0]
	str	q4, [sp, #128]                  ; 16-byte Folded Spill
	fmla.2d	v6, v5, v15[0]
	stur	q6, [x29, #-128]                ; 16-byte Folded Spill
	fmla.2d	v21, v0, v15[0]
	stur	q21, [x29, #-96]                ; 16-byte Folded Spill
	add	x13, x13, #16
	add	x2, x15, #2
	add	x4, x15, #4
	add	x1, x1, x0
	mov	x15, x2
	cmp	x4, x10
	b.le	LBB0_3
; %bb.4:                                ; %L164.preheader.loopexit
	mov.16b	v23, v11
	ldp	q21, q2, [sp, #16]              ; 32-byte Folded Reload
	ldp	q12, q4, [sp, #48]              ; 32-byte Folded Reload
	mvn	x0, x2
	add	x15, x2, #1
	add	x16, x13, x16
	add	x17, x13, x17
	ldp	q15, q18, [x29, #-128]          ; 32-byte Folded Reload
	ldp	q17, q7, [sp, #80]              ; 32-byte Folded Reload
	ldp	q6, q5, [sp, #112]              ; 32-byte Folded Reload
	ldur	q1, [x29, #-96]                 ; 16-byte Folded Reload
LBB0_5:                                 ; %L164.preheader
	cmp	x15, x10
	stur	q23, [x29, #-128]               ; 16-byte Folded Spill
	b.le	LBB0_7
; %bb.6:
	mov.16b	v0, v1
	mov.16b	v1, v12
	mov.16b	v3, v21
	b	LBB0_9
LBB0_7:                                 ; %L189.preheader
	lsl	x0, x0, #3
	add	x16, x16, x0
	add	x17, x17, x0
	add	x13, x13, x0
	sub	x0, x15, #1
	mul	x14, x14, x0
	add	x12, x12, x14, lsl #3
	add	x12, x12, #64
	mov.16b	v0, v1
	mov.16b	v1, v12
	mov.16b	v3, v21
LBB0_8:                                 ; %L189
                                        ; =>This Inner Loop Header: Depth=1
	stp	q18, q0, [x29, #-112]           ; 32-byte Folded Spill
	ldp	q0, q8, [x12, #-64]
	ldp	q10, q9, [x12, #-32]
	ldp	q11, q12, [x12]
	ldp	q14, q13, [x12, #32]
	mov.16b	v21, v7
	mov.16b	v7, v15
	ldr	d15, [x13, x15, lsl #3]
	fmla.2d	v31, v10, v15[0]
	fmla.2d	v28, v8, v15[0]
	fmla.2d	v20, v0, v15[0]
	fmla.2d	v16, v9, v15[0]
	fmla.2d	v29, v14, v15[0]
	fmla.2d	v26, v12, v15[0]
	fmla.2d	v25, v11, v15[0]
	fmla.2d	v30, v13, v15[0]
	ldr	d15, [x17, x15, lsl #3]
	fmla.2d	v24, v10, v15[0]
	fmla.2d	v22, v8, v15[0]
	fmla.2d	v19, v0, v15[0]
	fmla.2d	v27, v9, v15[0]
	fmla.2d	v3, v14, v15[0]
	fmla.2d	v2, v12, v15[0]
	fmla.2d	v1, v11, v15[0]
	mov.16b	v23, v19
	mov.16b	v19, v3
	mov.16b	v3, v2
	mov.16b	v2, v1
	ldr	d1, [x16, x15, lsl #3]
	ldur	q18, [x29, #-128]               ; 16-byte Folded Reload
	fmla.2d	v18, v13, v15[0]
	stur	q18, [x29, #-128]               ; 16-byte Folded Spill
	mov.16b	v15, v7
	mov.16b	v7, v21
	fmla.2d	v4, v10, v1[0]
	fmla.2d	v17, v8, v1[0]
	fmla.2d	v7, v0, v1[0]
	ldp	q18, q0, [x29, #-112]           ; 32-byte Folded Reload
	fmla.2d	v18, v9, v1[0]
	fmla.2d	v5, v14, v1[0]
	fmla.2d	v15, v12, v1[0]
	fmla.2d	v0, v11, v1[0]
	fmla.2d	v6, v13, v1[0]
	mov.16b	v1, v2
	mov.16b	v2, v3
	mov.16b	v3, v19
	mov.16b	v19, v23
	add	x15, x15, #1
	add	x12, x12, x11
	cmp	x15, x10
	b.le	LBB0_8
LBB0_9:                                 ; %L225
	stp	q20, q28, [x8]
	stp	q31, q16, [x8, #32]
	stp	q25, q26, [x8, #64]
	stp	q29, q30, [x8, #96]
	add	x10, x8, x9, lsl #3
	stp	q24, q27, [x10, #32]
	stp	q19, q22, [x10]
	ldur	q16, [x29, #-128]               ; 16-byte Folded Reload
	stp	q3, q16, [x10, #96]
	stp	q1, q2, [x10, #64]
	add	x8, x8, x9, lsl #4
	stp	q4, q18, [x8, #32]
	stp	q7, q17, [x8]
	stp	q5, q6, [x8, #96]
	stp	q0, q15, [x8, #64]
	mov	x0, x3
	ldp	x29, x30, [sp, #272]            ; 16-byte Folded Reload
	ldp	x28, x27, [sp, #256]            ; 16-byte Folded Reload
	ldp	d9, d8, [sp, #240]              ; 16-byte Folded Reload
	ldp	d11, d10, [sp, #224]            ; 16-byte Folded Reload
	ldp	d13, d12, [sp, #208]            ; 16-byte Folded Reload
	ldp	d15, d14, [sp, #192]            ; 16-byte Folded Reload
	add	sp, sp, #288
	ret
                                        ; -- End function
.subsections_via_symbols
