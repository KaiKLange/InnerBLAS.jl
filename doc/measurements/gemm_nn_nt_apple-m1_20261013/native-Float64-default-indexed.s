	.build_version macos, 14, 0
	.section	__TEXT,__text,regular,pure_instructions
	.globl	"_julia_tile!_5145"             ; -- Begin function julia_tile!_5145
	.p2align	2
"_julia_tile!_5145":                    ; @"julia_tile!_5145"
; Function Signature: tile!(Base.Val{:indexed}, InnerBLAS.RegisterTile{8, 1, 6, 1}, Array{Float64, 2}, Base.SubArray{Float64, 2, Array{Float64, 2}, Tuple{Base.UnitRange{Int64}, Base.Slice{Base.OneTo{Int64}}}, false}, Array{Float64, 2})
; %bb.0:                                ; %top
	;DEBUG_VALUE: tile!:A <- [$x0+0]
	;DEBUG_VALUE: tile!:A <- [$x0+0]
	;DEBUG_VALUE: tile!:B <- [$x1+0]
	;DEBUG_VALUE: tile!:B <- [$x1+0]
	;DEBUG_VALUE: tile!:C <- [$x3+0]
	;DEBUG_VALUE: tile!:C <- [$x3+0]
	stp	d13, d12, [sp, #-64]!           ; 16-byte Folded Spill
	stp	d11, d10, [sp, #16]             ; 16-byte Folded Spill
	stp	d9, d8, [sp, #32]               ; 16-byte Folded Spill
	stp	x29, x30, [sp, #48]             ; 16-byte Folded Spill
	add	x29, sp, #48
	ldr	x8, [x2]
	ldr	x14, [x0]
	ldr	x15, [x8]
	ldr	x2, [x8, #16]
	ldr	x8, [x1, #8]
	lsl	x17, x8, #3
	ldr	x8, [x3]
	ldr	x9, [x3, #16]
	ldp	x16, x10, [x0, #16]
	lsl	x11, x2, #3
	lsl	x12, x16, #3
	cmp	x10, #1
	b.lt	LBB0_4
; %bb.1:                                ; %L103.lr.ph
	movi.2d	v0, #0000000000000000
	add	x13, x15, x17
	movi.2d	v1, #0000000000000000
	sub	x0, x13, #8
	movi.2d	v2, #0000000000000000
	mov	w13, #1                         ; =0x1
	movi.2d	v3, #0000000000000000
	mov	x1, x14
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
	movi.2d	v24, #0000000000000000
	movi.2d	v26, #0000000000000000
	movi.2d	v27, #0000000000000000
	movi.2d	v28, #0000000000000000
	movi.2d	v25, #0000000000000000
	movi.2d	v29, #0000000000000000
	movi.2d	v30, #0000000000000000
	movi.2d	v31, #0000000000000000
LBB0_2:                                 ; %L103
                                        ; =>This Inner Loop Header: Depth=1
	add	x13, x13, #1
	ldp	q8, q10, [x1, #32]
	add	x4, x0, x2, lsl #3
	ldp	q9, q11, [x1]
	ld1r.2d	{ v12 }, [x0], #8
	fmla.2d	v29, v12, v11
	fmla.2d	v25, v12, v9
	fmla.2d	v30, v12, v8
	fmla.2d	v31, v12, v10
	ld1r.2d	{ v12 }, [x4], x11
	fmla.2d	v27, v12, v8
	fmla.2d	v26, v12, v11
	fmla.2d	v24, v12, v9
	fmla.2d	v28, v12, v10
	ld1r.2d	{ v12 }, [x4], x11
	fmla.2d	v23, v12, v10
	fmla.2d	v22, v12, v8
	fmla.2d	v21, v12, v11
	ld1r.2d	{ v13 }, [x4], x11
	fmla.2d	v20, v12, v9
	fmla.2d	v19, v13, v10
	fmla.2d	v18, v13, v8
	ld1r.2d	{ v12 }, [x4], x11
	fmla.2d	v17, v13, v11
	fmla.2d	v16, v13, v9
	fmla.2d	v7, v12, v10
	fmla.2d	v6, v12, v8
	fmla.2d	v5, v12, v11
	ldr	d13, [x4]
	fmla.2d	v4, v12, v9
	fmla.2d	v3, v10, v13[0]
	fmla.2d	v2, v8, v13[0]
	fmla.2d	v1, v11, v13[0]
	fmla.2d	v0, v9, v13[0]
	add	x1, x1, x12
	cmp	x13, x10
	b.le	LBB0_2
; %bb.3:                                ; %L137.preheader
	cmp	x13, x10
	b.gt	LBB0_7
	b	LBB0_5
LBB0_4:
	movi.2d	v25, #0000000000000000
	mov	w13, #1                         ; =0x1
	movi.2d	v29, #0000000000000000
	movi.2d	v30, #0000000000000000
	movi.2d	v31, #0000000000000000
	movi.2d	v24, #0000000000000000
	movi.2d	v26, #0000000000000000
	movi.2d	v27, #0000000000000000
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
	movi.2d	v2, #0000000000000000
	movi.2d	v3, #0000000000000000
	cmp	x13, x10
	b.gt	LBB0_7
LBB0_5:                                 ; %L152.lr.ph
	add	x15, x17, x15
	sub	x15, x15, #16
	sub	x17, x13, #1
	mul	x16, x16, x17
	add	x14, x14, x16, lsl #3
LBB0_6:                                 ; %L152
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q8, q9, [x14]
	ldp	q11, q10, [x14, #32]
	add	x16, x15, x13, lsl #3
	ld1r.2d	{ v12 }, [x16], x11
	fmla.2d	v30, v12, v11
	fmla.2d	v29, v12, v9
	fmla.2d	v25, v12, v8
	fmla.2d	v31, v12, v10
	ld1r.2d	{ v12 }, [x16], x11
	fmla.2d	v28, v12, v10
	fmla.2d	v27, v12, v11
	fmla.2d	v26, v12, v9
	fmla.2d	v24, v12, v8
	ld1r.2d	{ v12 }, [x16], x11
	fmla.2d	v23, v12, v10
	fmla.2d	v22, v12, v11
	fmla.2d	v21, v12, v9
	fmla.2d	v20, v12, v8
	ld1r.2d	{ v12 }, [x16], x11
	fmla.2d	v19, v12, v10
	fmla.2d	v18, v12, v11
	fmla.2d	v17, v12, v9
	ld1r.2d	{ v13 }, [x16], x11
	fmla.2d	v16, v12, v8
	fmla.2d	v7, v13, v10
	fmla.2d	v6, v13, v11
	fmla.2d	v5, v13, v9
	fmla.2d	v4, v13, v8
	ldr	d12, [x16]
	fmla.2d	v3, v10, v12[0]
	fmla.2d	v2, v11, v12[0]
	fmla.2d	v1, v9, v12[0]
	fmla.2d	v0, v8, v12[0]
	add	x13, x13, #1
	add	x14, x14, x12
	cmp	x13, x10
	b.le	LBB0_6
LBB0_7:                                 ; %L187
	stp	q25, q29, [x8]
	stp	q30, q31, [x8, #32]
	add	x10, x8, x9, lsl #3
	stp	q24, q26, [x10]
	stp	q27, q28, [x10, #32]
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
	stp	q2, q3, [x8, #32]
	stp	q0, q1, [x8]
	mov	x0, x3
	ldp	x29, x30, [sp, #48]             ; 16-byte Folded Reload
	ldp	d9, d8, [sp, #32]               ; 16-byte Folded Reload
	ldp	d11, d10, [sp, #16]             ; 16-byte Folded Reload
	ldp	d13, d12, [sp], #64             ; 16-byte Folded Reload
	ret
                                        ; -- End function
.subsections_via_symbols
