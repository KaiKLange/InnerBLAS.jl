	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	"_julia_axpy_kernel!_10902"     ; -- Begin function julia_axpy_kernel!_10902
	.p2align	2
"_julia_axpy_kernel!_10902":            ; @"julia_axpy_kernel!_10902"
; Function Signature: axpy_kernel!(InnerBLAS.Vectorized{8, 2}, InnerBLAS.UnitStride, Base.Complex{Float64}, Array{Base.Complex{Float64}, 1}, Array{Base.Complex{Float64}, 1}, Int64)
; %bb.0:                                ; %top
	;DEBUG_VALUE: axpy_kernel!:α <- [$x0+0]
	;DEBUG_VALUE: axpy_kernel!:α <- [$x0+0]
	;DEBUG_VALUE: axpy_kernel!:x <- [$x1+0]
	;DEBUG_VALUE: axpy_kernel!:x <- [$x1+0]
	;DEBUG_VALUE: axpy_kernel!:y <- [$x2+0]
	;DEBUG_VALUE: axpy_kernel!:y <- [$x2+0]
	;DEBUG_VALUE: axpy_kernel!:n <- $x3
	;DEBUG_VALUE: axpy_kernel!:n <- $x3
	stp	d9, d8, [sp, #-32]!             ; 16-byte Folded Spill
	stp	x29, x30, [sp, #16]             ; 16-byte Folded Spill
	mov	x8, #4611686018427387904        ; =0x4000000000000000
	cmp	x3, x8
	b.ge	LBB0_17
; %bb.1:                                ; %L6
	ldr	x8, [x1]
	ldr	x9, [x2]
	cmp	x3, #16
	b.ge	LBB0_3
; %bb.2:
	mov	w11, #1                         ; =0x1
	b	LBB0_6
LBB0_3:                                 ; %L23.preheader.lr.ph
	add	x10, x9, #128
	add	x12, x8, #128
	mov	w11, #16                        ; =0x10
LBB0_4:                                 ; %L23.preheader
                                        ; =>This Inner Loop Header: Depth=1
	ldp	d0, d2, [x0]
	fneg	d1, d2
	mov.d	v1[1], v2[0]
	ldp	q3, q2, [x12, #-64]
	ldp	q5, q4, [x12, #-96]
	ldp	q7, q6, [x12, #-128]
	ldp	q16, q17, [x12, #-32]
	ldp	q19, q18, [x10, #-32]
	ldp	q20, q21, [x10, #-128]
	ldp	q22, q23, [x10, #-96]
	ldp	q24, q25, [x10, #-64]
	ext.16b	v26, v17, v17, #8
	ext.16b	v27, v16, v16, #8
	ext.16b	v28, v7, v7, #8
	ext.16b	v29, v6, v6, #8
	ext.16b	v30, v5, v5, #8
	ext.16b	v31, v4, v4, #8
	ext.16b	v8, v3, v3, #8
	ext.16b	v9, v2, v2, #8
	fmla.2d	v25, v9, v1
	fmla.2d	v24, v8, v1
	fmla.2d	v23, v31, v1
	fmla.2d	v22, v30, v1
	fmla.2d	v21, v29, v1
	fmla.2d	v20, v28, v1
	fmla.2d	v19, v27, v1
	fmla.2d	v18, v26, v1
	fmla.2d	v18, v17, v0[0]
	fmla.2d	v19, v16, v0[0]
	fmla.2d	v20, v7, v0[0]
	fmla.2d	v21, v6, v0[0]
	fmla.2d	v22, v5, v0[0]
	fmla.2d	v23, v4, v0[0]
	fmla.2d	v24, v3, v0[0]
	fmla.2d	v25, v2, v0[0]
	stp	q24, q25, [x10, #-64]
	stp	q22, q23, [x10, #-96]
	stp	q20, q21, [x10, #-128]
	stp	q19, q18, [x10, #-32]
	ldp	q3, q2, [x12, #64]
	ldp	q5, q4, [x12, #32]
	ldp	q7, q6, [x12]
	ldp	q17, q16, [x12, #96]
	ldp	q18, q19, [x10]
	ldp	q20, q21, [x10, #32]
	ldp	q22, q23, [x10, #64]
	ldp	q24, q25, [x10, #96]
	ext.16b	v26, v17, v17, #8
	ext.16b	v27, v7, v7, #8
	ext.16b	v28, v6, v6, #8
	ext.16b	v29, v5, v5, #8
	ext.16b	v30, v4, v4, #8
	ext.16b	v31, v3, v3, #8
	ext.16b	v8, v2, v2, #8
	ext.16b	v9, v16, v16, #8
	fmla.2d	v25, v9, v1
	fmla.2d	v23, v8, v1
	fmla.2d	v22, v31, v1
	fmla.2d	v21, v30, v1
	fmla.2d	v20, v29, v1
	fmla.2d	v19, v28, v1
	fmla.2d	v18, v27, v1
	fmla.2d	v24, v26, v1
	fmla.2d	v24, v17, v0[0]
	fmla.2d	v18, v7, v0[0]
	fmla.2d	v19, v6, v0[0]
	fmla.2d	v20, v5, v0[0]
	fmla.2d	v21, v4, v0[0]
	fmla.2d	v22, v3, v0[0]
	fmla.2d	v23, v2, v0[0]
	fmla.2d	v25, v16, v0[0]
	stp	q22, q23, [x10, #64]
	stp	q20, q21, [x10, #32]
	stp	q18, q19, [x10]
	stp	q24, q25, [x10, #96]
	add	x11, x11, #16
	add	x10, x10, #256
	add	x12, x12, #256
	cmp	x11, x3
	b.le	LBB0_4
; %bb.5:                                ; %L117.preheader.loopexit
	sub	x11, x11, #15
LBB0_6:                                 ; %L117.preheader
	add	x10, x11, #7
	cmp	x10, x3
	b.le	LBB0_8
; %bb.7:
	mov	x10, x11
	b	LBB0_10
LBB0_8:                                 ; %L122.lr.ph
	ldp	d0, d2, [x0]
	fneg	d1, d2
	mov.d	v1[1], v2[0]
	lsl	x10, x11, #4
	sub	x10, x10, #16
	add	x12, x9, x10
	add	x13, x8, x10
LBB0_9:                                 ; %L122
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q3, q2, [x13]
	ldp	q4, q5, [x13, #32]
	ldp	q6, q7, [x13, #64]
	ldp	q16, q17, [x13, #96]
	ldp	q19, q18, [x12, #96]
	ldp	q21, q20, [x12, #64]
	ldp	q22, q23, [x12]
	ldp	q25, q24, [x12, #32]
	ext.16b	v26, v17, v17, #8
	ext.16b	v27, v16, v16, #8
	ext.16b	v28, v7, v7, #8
	ext.16b	v29, v6, v6, #8
	ext.16b	v30, v5, v5, #8
	ext.16b	v31, v3, v3, #8
	ext.16b	v8, v2, v2, #8
	ext.16b	v9, v4, v4, #8
	fmla.2d	v25, v9, v1
	fmla.2d	v23, v8, v1
	fmla.2d	v22, v31, v1
	fmla.2d	v24, v30, v1
	fmla.2d	v21, v29, v1
	fmla.2d	v20, v28, v1
	fmla.2d	v19, v27, v1
	fmla.2d	v18, v26, v1
	fmla.2d	v18, v17, v0[0]
	fmla.2d	v19, v16, v0[0]
	fmla.2d	v20, v7, v0[0]
	fmla.2d	v21, v6, v0[0]
	fmla.2d	v24, v5, v0[0]
	fmla.2d	v22, v3, v0[0]
	fmla.2d	v23, v2, v0[0]
	fmla.2d	v25, v4, v0[0]
	stp	q22, q23, [x12]
	stp	q25, q24, [x12, #32]
	stp	q21, q20, [x12, #64]
	add	x10, x11, #8
	add	x14, x11, #15
	stp	q19, q18, [x12, #96]
	add	x12, x12, #128
	add	x13, x13, #128
	mov	x11, x10
	cmp	x14, x3
	b.le	LBB0_9
LBB0_10:                                ; %L201
	sub	x11, x3, x10
	add	x12, x11, #1
	cmp	x12, #4
	b.lt	LBB0_12
; %bb.11:                               ; %L205
	lsl	x12, x10, #4
	add	x13, x8, x12
	ldp	q0, q1, [x13, #16]
	ldp	q2, q3, [x13, #-16]
	add	x12, x9, x12
	ldp	q5, q4, [x12, #-16]
	ldp	q7, q6, [x12, #16]
	ldp	d16, d17, [x0]
	fneg	d18, d17
	mov.d	v18[1], v17[0]
	ext.16b	v17, v3, v3, #8
	ext.16b	v19, v2, v2, #8
	ext.16b	v20, v1, v1, #8
	ext.16b	v21, v0, v0, #8
	fmla.2d	v7, v21, v18
	fmla.2d	v6, v20, v18
	fmla.2d	v5, v19, v18
	fmla.2d	v4, v17, v18
	fmla.2d	v4, v3, v16[0]
	fmla.2d	v5, v2, v16[0]
	fmla.2d	v6, v1, v16[0]
	fmla.2d	v7, v0, v16[0]
	stp	q7, q6, [x12, #16]
	stp	q5, q4, [x12, #-16]
	add	x10, x10, #4
	sub	x12, x11, #3
LBB0_12:                                ; %L263
	cmp	x12, #2
	b.lt	LBB0_14
; %bb.13:                               ; %L268
	lsl	x11, x10, #4
	add	x12, x8, x11
	ldp	q0, q1, [x12, #-16]
	add	x11, x9, x11
	ldp	q3, q2, [x11, #-16]
	ldp	d4, d5, [x0]
	fneg	d6, d5
	mov.d	v6[1], v5[0]
	ext.16b	v5, v1, v1, #8
	ext.16b	v7, v0, v0, #8
	fmla.2d	v3, v7, v6
	fmla.2d	v2, v5, v6
	fmla.2d	v2, v1, v4[0]
	fmla.2d	v3, v0, v4[0]
	stp	q3, q2, [x11, #-16]
	add	x10, x10, #2
LBB0_14:                                ; %L316
	mov	x11, #9223372036854775806       ; =0x7ffffffffffffffe
	sub	x12, x3, x10
	cmp	x12, x11
	b.hi	LBB0_16
; %bb.15:                               ; %L357
	lsl	x10, x10, #4
	add	x8, x8, x10
	add	x9, x9, x10
	ldr	d0, [x0, #8]
	fneg	d1, d0
	ldr	q2, [x0]
	ldur	q3, [x8, #-16]
	ldur	q4, [x9, #-16]
	mov.d	v1[1], v0[0]
	ext.16b	v0, v3, v3, #8
	fmla.2d	v4, v0, v1
	fmla.2d	v4, v3, v2[0]
	stur	q4, [x9, #-16]
LBB0_16:                                ; %L369
	mov	x0, x2
	ldp	x29, x30, [sp, #16]             ; 16-byte Folded Reload
	ldp	d9, d8, [sp], #32               ; 16-byte Folded Reload
	ret
LBB0_17:                                ; %L4
Lloh0:
	adrp	x0, "l_jl_sym#axpy!#10926.jit"@PAGE
Lloh1:
	add	x0, x0, "l_jl_sym#axpy!#10926.jit"@PAGEOFF
	mov	x1, x3
	bl	_j_throw_vectorized_length_10925
	.loh AdrpAdd	Lloh0, Lloh1
                                        ; -- End function
.set "l_jl_sym#axpy!#10926.jit", 4340914632
.subsections_via_symbols
