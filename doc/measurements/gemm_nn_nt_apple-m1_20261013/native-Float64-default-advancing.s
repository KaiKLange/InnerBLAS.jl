	.build_version macos, 14, 0
	.section	__TEXT,__text,regular,pure_instructions
	.globl	"_julia_tile!_5185"             ; -- Begin function julia_tile!_5185
	.p2align	2
"_julia_tile!_5185":                    ; @"julia_tile!_5185"
; Function Signature: tile!(Base.Val{:advancing}, InnerBLAS.RegisterTile{8, 1, 6, 1}, Array{Float64, 2}, Base.SubArray{Float64, 2, Array{Float64, 2}, Tuple{Base.UnitRange{Int64}, Base.Slice{Base.OneTo{Int64}}}, false}, Array{Float64, 2})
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
	ldr	x13, [x0]
	ldr	x9, [x8]
	ldr	x10, [x1, #8]
	add	x9, x9, x10, lsl #3
	ldr	x11, [x8, #16]
	sub	x14, x9, #8
	ldr	x8, [x3]
	ldr	x9, [x3, #16]
	lsl	x1, x11, #3
	lsl	x16, x11, #4
	add	x12, x11, x11, lsl #1
	ldp	x15, x10, [x0, #16]
	lsl	x17, x12, #3
	lsl	x0, x11, #5
	add	x11, x11, x11, lsl #2
	lsl	x2, x11, #3
	lsl	x11, x15, #3
	cmp	x10, #1
	b.lt	LBB0_4
; %bb.1:                                ; %L141.lr.ph
	movi.2d	v0, #0000000000000000
	mov	w12, #1                         ; =0x1
	movi.2d	v1, #0000000000000000
	mov	x4, x13
	movi.2d	v2, #0000000000000000
	movi.2d	v3, #0000000000000000
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	movi.2d	v6, #0000000000000000
	movi.2d	v7, #0000000000000000
	movi.2d	v16, #0000000000000000
	movi.2d	v17, #0000000000000000
	movi.2d	v18, #0000000000000000
	movi.2d	v19, #0000000000000000
	movi.2d	v21, #0000000000000000
	movi.2d	v22, #0000000000000000
	movi.2d	v23, #0000000000000000
	movi.2d	v25, #0000000000000000
	movi.2d	v24, #0000000000000000
	movi.2d	v26, #0000000000000000
	movi.2d	v27, #0000000000000000
	movi.2d	v30, #0000000000000000
	movi.2d	v20, #0000000000000000
	movi.2d	v28, #0000000000000000
	movi.2d	v29, #0000000000000000
	movi.2d	v31, #0000000000000000
LBB0_2:                                 ; %L141
                                        ; =>This Inner Loop Header: Depth=1
	add	x12, x12, #1
	ldp	q8, q10, [x4, #32]
	add	x5, x14, x1
	ldp	q9, q11, [x4]
	ld1r.2d	{ v12 }, [x14], #8
	fmla.2d	v28, v12, v11
	fmla.2d	v20, v12, v9
	fmla.2d	v29, v12, v8
	fmla.2d	v31, v12, v10
	ld1r.2d	{ v12 }, [x5], x1
	fmla.2d	v27, v12, v8
	fmla.2d	v26, v12, v11
	fmla.2d	v24, v12, v9
	fmla.2d	v30, v12, v10
	ld1r.2d	{ v12 }, [x5], x1
	fmla.2d	v25, v12, v10
	fmla.2d	v23, v12, v8
	fmla.2d	v22, v12, v11
	ld1r.2d	{ v13 }, [x5], x1
	fmla.2d	v21, v12, v9
	fmla.2d	v19, v13, v10
	fmla.2d	v18, v13, v8
	ld1r.2d	{ v12 }, [x5], x1
	fmla.2d	v17, v13, v11
	fmla.2d	v16, v13, v9
	fmla.2d	v7, v12, v10
	fmla.2d	v6, v12, v8
	fmla.2d	v5, v12, v11
	ldr	d13, [x5]
	fmla.2d	v4, v12, v9
	fmla.2d	v3, v10, v13[0]
	fmla.2d	v2, v8, v13[0]
	fmla.2d	v1, v11, v13[0]
	fmla.2d	v0, v9, v13[0]
	add	x4, x4, x11
	cmp	x12, x10
	b.le	LBB0_2
; %bb.3:                                ; %L182.preheader.loopexit
	neg	x7, x12
	add	x2, x14, x2
	add	x0, x14, x0
	add	x6, x14, x17
	add	x5, x14, x16
	add	x4, x14, x1
	cmp	x12, x10
	b.gt	LBB0_7
	b	LBB0_5
LBB0_4:
	movi.2d	v20, #0000000000000000
	add	x4, x14, x1
	movi.2d	v28, #0000000000000000
	add	x5, x14, x16
	movi.2d	v29, #0000000000000000
	add	x6, x14, x17
	movi.2d	v31, #0000000000000000
	add	x0, x14, x0
	movi.2d	v24, #0000000000000000
	add	x2, x14, x2
	movi.2d	v26, #0000000000000000
	mov	x7, #-1                         ; =0xffffffffffffffff
	movi.2d	v27, #0000000000000000
	mov	w12, #1                         ; =0x1
	movi.2d	v30, #0000000000000000
	movi.2d	v21, #0000000000000000
	movi.2d	v22, #0000000000000000
	movi.2d	v23, #0000000000000000
	movi.2d	v25, #0000000000000000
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
	cmp	x12, x10
	b.gt	LBB0_7
LBB0_5:                                 ; %L216.lr.ph
	lsl	x7, x7, #3
	add	x16, x2, x7
	add	x17, x0, x7
	add	x0, x6, x7
	add	x1, x5, x7
	add	x2, x4, x7
	add	x14, x14, x7
	sub	x4, x12, #1
	mul	x15, x15, x4
	add	x13, x13, x15, lsl #3
LBB0_6:                                 ; %L216
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q9, q10, [x13]
	ldp	q11, q8, [x13, #32]
	ldr	d12, [x14, x12, lsl #3]
	fmla.2d	v29, v11, v12[0]
	fmla.2d	v28, v10, v12[0]
	fmla.2d	v20, v9, v12[0]
	fmla.2d	v31, v8, v12[0]
	ldr	d12, [x2, x12, lsl #3]
	fmla.2d	v27, v11, v12[0]
	fmla.2d	v26, v10, v12[0]
	fmla.2d	v24, v9, v12[0]
	fmla.2d	v30, v8, v12[0]
	ldr	d12, [x1, x12, lsl #3]
	fmla.2d	v23, v11, v12[0]
	fmla.2d	v22, v10, v12[0]
	fmla.2d	v21, v9, v12[0]
	fmla.2d	v25, v8, v12[0]
	ldr	d12, [x0, x12, lsl #3]
	fmla.2d	v18, v11, v12[0]
	fmla.2d	v17, v10, v12[0]
	fmla.2d	v16, v9, v12[0]
	fmla.2d	v19, v8, v12[0]
	ldr	d12, [x17, x12, lsl #3]
	fmla.2d	v6, v11, v12[0]
	fmla.2d	v5, v10, v12[0]
	fmla.2d	v4, v9, v12[0]
	fmla.2d	v7, v8, v12[0]
	ldr	d12, [x16, x12, lsl #3]
	fmla.2d	v2, v11, v12[0]
	fmla.2d	v1, v10, v12[0]
	fmla.2d	v0, v9, v12[0]
	add	x12, x12, #1
	add	x13, x13, x11
	fmla.2d	v3, v8, v12[0]
	cmp	x12, x10
	b.le	LBB0_6
LBB0_7:                                 ; %L257
	stp	q20, q28, [x8]
	stp	q29, q31, [x8, #32]
	add	x10, x8, x9, lsl #3
	stp	q24, q26, [x10]
	stp	q27, q30, [x10, #32]
	add	x10, x8, x9, lsl #4
	stp	q21, q22, [x10]
	stp	q23, q25, [x10, #32]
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
