	.build_version macos, 14, 0
	.section	__TEXT,__text,regular,pure_instructions
	.globl	"_julia_tile!_4737"             ; -- Begin function julia_tile!_4737
	.p2align	2
"_julia_tile!_4737":                    ; @"julia_tile!_4737"
; Function Signature: tile!(Base.Val{:indexed}, InnerBLAS.RegisterTile{16, 2, 3, 2}, Array{Float32, 2}, Base.SubArray{Float32, 2, Array{Float32, 2}, Tuple{Base.UnitRange{Int64}, Base.Slice{Base.OneTo{Int64}}}, false}, Array{Float32, 2})
; %bb.0:                                ; %top
	;DEBUG_VALUE: tile!:A <- [$x0+0]
	;DEBUG_VALUE: tile!:A <- [$x0+0]
	;DEBUG_VALUE: tile!:B <- [$x1+0]
	;DEBUG_VALUE: tile!:B <- [$x1+0]
	;DEBUG_VALUE: tile!:C <- [$x3+0]
	;DEBUG_VALUE: tile!:C <- [$x3+0]
	sub	sp, sp, #176
	stp	d15, d14, [sp, #80]             ; 16-byte Folded Spill
	stp	d13, d12, [sp, #96]             ; 16-byte Folded Spill
	stp	d11, d10, [sp, #112]            ; 16-byte Folded Spill
	stp	d9, d8, [sp, #128]              ; 16-byte Folded Spill
	stp	x20, x19, [sp, #144]            ; 16-byte Folded Spill
	stp	x29, x30, [sp, #160]            ; 16-byte Folded Spill
	add	x29, sp, #160
	ldr	x8, [x2]
	ldr	x12, [x0]
	ldr	x13, [x8]
	ldr	x11, [x8, #16]
	ldr	x8, [x1, #8]
	lsl	x16, x8, #2
	ldr	x8, [x3]
	ldr	x9, [x3, #16]
	lsl	x15, x11, #2
	ldp	x14, x10, [x0, #16]
	lsl	x17, x11, #3
	lsl	x11, x14, #2
	cmp	x10, #2
	b.ge	LBB0_2
; %bb.1:
	movi.2d	v24, #0000000000000000
	mov	w0, #1                          ; =0x1
	movi.2d	v30, #0000000000000000
	movi.2d	v31, #0000000000000000
	movi.2d	v5, #0000000000000000
	movi.2d	v25, #0000000000000000
	movi.2d	v26, #0000000000000000
	movi.2d	v28, #0000000000000000
	movi.2d	v29, #0000000000000000
	movi.2d	v19, #0000000000000000
	movi.2d	v21, #0000000000000000
	movi.2d	v23, #0000000000000000
	movi.2d	v27, #0000000000000000
	movi.2d	v15, #0000000000000000
	movi.2d	v17, #0000000000000000
	movi.2d	v20, #0000000000000000
	movi.2d	v22, #0000000000000000
	movi.2d	v6, #0000000000000000
	movi.2d	v3, #0000000000000000
	movi.2d	v16, #0000000000000000
	movi.2d	v18, #0000000000000000
	movi.2d	v0, #0000000000000000
	str	q0, [sp, #64]                   ; 16-byte Folded Spill
	movi.2d	v14, #0000000000000000
	movi.2d	v7, #0000000000000000
	movi.2d	v4, #0000000000000000
	cmp	x0, x10
	b.gt	LBB0_7
	b	LBB0_5
LBB0_2:                                 ; %L89.preheader.lr.ph
	movi.2d	v0, #0000000000000000
	str	q0, [sp, #64]                   ; 16-byte Folded Spill
	add	x0, x13, x16
	movi.2d	v14, #0000000000000000
	lsl	x1, x14, #3
	movi.2d	v7, #0000000000000000
	sub	x2, x15, #4
	movi.2d	v4, #0000000000000000
	sub	x4, x17, #4
	movi.2d	v6, #0000000000000000
	mov	w5, #2                          ; =0x2
	movi.2d	v3, #0000000000000000
	mov	x6, x12
	movi.2d	v16, #0000000000000000
	movi.2d	v18, #0000000000000000
	movi.2d	v15, #0000000000000000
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
	movi.2d	v5, #0000000000000000
LBB0_3:                                 ; %L89.preheader
                                        ; =>This Inner Loop Header: Depth=1
	stp	q7, q3, [sp, #32]               ; 32-byte Folded Spill
	str	q4, [sp, #16]                   ; 16-byte Folded Spill
	ldp	q9, q8, [x6]
	ldp	q10, q11, [x6, #32]
	ldp	q13, q12, [x6, #64]
	mov.16b	v3, v14
	ldp	q14, q7, [x6, #96]
	ldur	s0, [x0, #-4]
	fmla.4s	v5, v11, v0[0]
	fmla.4s	v24, v9, v0[0]
	fmla.4s	v30, v8, v0[0]
	fmla.4s	v31, v10, v0[0]
	fmla.4s	v29, v7, v0[0]
	fmla.4s	v25, v13, v0[0]
	fmla.4s	v26, v12, v0[0]
	fmla.4s	v28, v14, v0[0]
	add	x7, x0, x2
	ld1r.4s	{ v0 }, [x7], #4
	fmla.4s	v19, v0, v9
	fmla.4s	v21, v0, v8
	fmla.4s	v23, v0, v10
	fmla.4s	v27, v0, v11
	fmla.4s	v15, v0, v13
	fmla.4s	v17, v0, v12
	fmla.4s	v20, v0, v14
	mov	x19, x0
	ld1r.4s	{ v1 }, [x19], x4
	ld1r.4s	{ v2 }, [x19], #4
	fmla.4s	v22, v0, v7
	fmla.4s	v6, v2, v9
	ldr	q0, [sp, #48]                   ; 16-byte Folded Reload
	fmla.4s	v0, v2, v8
	str	q0, [sp, #48]                   ; 16-byte Folded Spill
	fmla.4s	v16, v2, v10
	fmla.4s	v18, v2, v11
	ldr	q0, [sp, #64]                   ; 16-byte Folded Reload
	fmla.4s	v0, v2, v13
	str	q0, [sp, #64]                   ; 16-byte Folded Spill
	fmla.4s	v3, v2, v12
	str	q3, [sp]                        ; 16-byte Folded Spill
	ldp	q0, q3, [sp, #32]               ; 32-byte Folded Reload
	fmla.4s	v0, v2, v14
	str	q0, [sp, #32]                   ; 16-byte Folded Spill
	ldp	q4, q14, [sp, #16]              ; 32-byte Folded Reload
	fmla.4s	v4, v2, v7
	add	x20, x6, x11
	ldp	q0, q2, [x20]
	ldp	q9, q8, [x20, #32]
	ldp	q10, q11, [x20, #64]
	ldp	q13, q12, [x20, #96]
	fmla.4s	v31, v1, v9
	fmla.4s	v30, v1, v2
	fmla.4s	v24, v1, v0
	fmla.4s	v5, v1, v8
	fmla.4s	v28, v1, v13
	fmla.4s	v26, v1, v11
	fmla.4s	v25, v1, v10
	fmla.4s	v29, v1, v12
	ldr	s1, [x7]
	fmla.4s	v27, v8, v1[0]
	fmla.4s	v23, v9, v1[0]
	fmla.4s	v21, v2, v1[0]
	fmla.4s	v19, v0, v1[0]
	fmla.4s	v22, v12, v1[0]
	fmla.4s	v20, v13, v1[0]
	fmla.4s	v17, v11, v1[0]
	fmla.4s	v15, v10, v1[0]
	ldr	s1, [x19]
	fmla.4s	v18, v8, v1[0]
	fmla.4s	v16, v9, v1[0]
	fmla.4s	v3, v2, v1[0]
	fmla.4s	v6, v0, v1[0]
	fmla.4s	v4, v12, v1[0]
	fmla.4s	v14, v13, v1[0]
	mov.16b	v7, v14
	ldr	q14, [sp]                       ; 16-byte Folded Reload
	fmla.4s	v14, v11, v1[0]
	ldr	q0, [sp, #64]                   ; 16-byte Folded Reload
	fmla.4s	v0, v10, v1[0]
	str	q0, [sp, #64]                   ; 16-byte Folded Spill
	add	x5, x5, #2
	add	x6, x6, x1
	add	x0, x0, #8
	cmp	x5, x10
	b.le	LBB0_3
; %bb.4:                                ; %L140.preheader.loopexit
	sub	x0, x5, #1
	cmp	x0, x10
	b.gt	LBB0_7
LBB0_5:                                 ; %L155.preheader
	mov	x1, #0                          ; =0x0
	add	x2, x16, x0, lsl #2
	add	x4, x2, x13
	add	x16, x4, x17
	sub	x16, x16, #8
	add	x15, x4, x15
	sub	x15, x15, #8
	add	x13, x13, x2
	sub	x17, x0, #1
	mul	x14, x14, x17
	add	x12, x12, x14, lsl #2
	add	x12, x12, #64
LBB0_6:                                 ; %L155
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q0, q1, [x12, #-32]
	lsl	x14, x1, #2
	add	x17, x13, x14
	ldur	s2, [x17, #-8]
	fmla.4s	v5, v1, v2[0]
	fmla.4s	v31, v0, v2[0]
	ldp	q8, q9, [x12, #-64]
	fmla.4s	v30, v9, v2[0]
	ldp	q10, q11, [x12]
	ldp	q12, q13, [x12, #32]
	fmla.4s	v24, v8, v2[0]
	fmla.4s	v29, v13, v2[0]
	fmla.4s	v28, v12, v2[0]
	fmla.4s	v26, v11, v2[0]
	fmla.4s	v25, v10, v2[0]
	ldr	s2, [x15, x14]
	fmla.4s	v27, v1, v2[0]
	fmla.4s	v23, v0, v2[0]
	fmla.4s	v21, v9, v2[0]
	fmla.4s	v19, v8, v2[0]
	fmla.4s	v22, v13, v2[0]
	fmla.4s	v20, v12, v2[0]
	fmla.4s	v17, v11, v2[0]
	fmla.4s	v15, v10, v2[0]
	ldr	s2, [x16, x14]
	fmla.4s	v18, v1, v2[0]
	fmla.4s	v16, v0, v2[0]
	fmla.4s	v3, v9, v2[0]
	fmla.4s	v6, v8, v2[0]
	fmla.4s	v4, v13, v2[0]
	fmla.4s	v7, v12, v2[0]
	fmla.4s	v14, v11, v2[0]
	ldr	q0, [sp, #64]                   ; 16-byte Folded Reload
	fmla.4s	v0, v10, v2[0]
	str	q0, [sp, #64]                   ; 16-byte Folded Spill
	add	x1, x1, #1
	add	x12, x12, x11
	add	x14, x0, x1
	cmp	x14, x10
	b.le	LBB0_6
LBB0_7:                                 ; %L188
	stp	q24, q30, [x8]
	stp	q31, q5, [x8, #32]
	stp	q25, q26, [x8, #64]
	stp	q28, q29, [x8, #96]
	add	x10, x8, x9, lsl #2
	stp	q23, q27, [x10, #32]
	stp	q19, q21, [x10]
	stp	q20, q22, [x10, #96]
	stp	q15, q17, [x10, #64]
	add	x8, x8, x9, lsl #3
	stp	q16, q18, [x8, #32]
	stp	q6, q3, [x8]
	stp	q7, q4, [x8, #96]
	ldr	q0, [sp, #64]                   ; 16-byte Folded Reload
	stp	q0, q14, [x8, #64]
	mov	x0, x3
	ldp	x29, x30, [sp, #160]            ; 16-byte Folded Reload
	ldp	x20, x19, [sp, #144]            ; 16-byte Folded Reload
	ldp	d9, d8, [sp, #128]              ; 16-byte Folded Reload
	ldp	d11, d10, [sp, #112]            ; 16-byte Folded Reload
	ldp	d13, d12, [sp, #96]             ; 16-byte Folded Reload
	ldp	d15, d14, [sp, #80]             ; 16-byte Folded Reload
	add	sp, sp, #176
	ret
                                        ; -- End function
.subsections_via_symbols
