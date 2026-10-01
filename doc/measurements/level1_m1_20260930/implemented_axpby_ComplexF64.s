	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	"_julia_axpby_kernel!_10927"    ; -- Begin function julia_axpby_kernel!_10927
	.p2align	2
"_julia_axpby_kernel!_10927":           ; @"julia_axpby_kernel!_10927"
; Function Signature: axpby_kernel!(InnerBLAS.Vectorized{4, 2}, InnerBLAS.UnitStride, Base.Complex{Float64}, Array{Base.Complex{Float64}, 1}, Base.Complex{Float64}, Array{Base.Complex{Float64}, 1}, Int64)
; %bb.0:                                ; %top
	;DEBUG_VALUE: axpby_kernel!:α <- [$x0+0]
	;DEBUG_VALUE: axpby_kernel!:α <- [$x0+0]
	;DEBUG_VALUE: axpby_kernel!:x <- [$x1+0]
	;DEBUG_VALUE: axpby_kernel!:x <- [$x1+0]
	;DEBUG_VALUE: axpby_kernel!:β <- [$x2+0]
	;DEBUG_VALUE: axpby_kernel!:β <- [$x2+0]
	;DEBUG_VALUE: axpby_kernel!:y <- [$x3+0]
	;DEBUG_VALUE: axpby_kernel!:y <- [$x3+0]
	;DEBUG_VALUE: axpby_kernel!:n <- $x4
	;DEBUG_VALUE: axpby_kernel!:n <- $x4
	stp	x29, x30, [sp, #-16]!           ; 16-byte Folded Spill
	mov	x8, #4611686018427387904        ; =0x4000000000000000
	cmp	x4, x8
	b.ge	LBB0_15
; %bb.1:                                ; %L6
	ldr	x9, [x1]
	ldr	x8, [x3]
	cmp	x4, #8
	b.ge	LBB0_3
; %bb.2:
	mov	w10, #1                         ; =0x1
	b	LBB0_6
LBB0_3:                                 ; %L23.preheader.lr.ph
	add	x10, x8, #64
	add	x12, x9, #64
	mov	w11, #8                         ; =0x8
LBB0_4:                                 ; %L23.preheader
                                        ; =>This Inner Loop Header: Depth=1
	ldp	d3, d0, [x2]
	fneg	d2, d0
	mov.d	v2[1], v0[0]
	ldp	d0, d4, [x0]
	fneg	d1, d4
	mov.d	v1[1], v4[0]
	ldp	q5, q4, [x12, #-32]
	ldp	q7, q6, [x12, #-64]
	ldp	q16, q17, [x10, #-64]
	ldp	q18, q19, [x10, #-32]
	ext.16b	v20, v19, v19, #8
	ext.16b	v21, v18, v18, #8
	ext.16b	v22, v17, v17, #8
	ext.16b	v23, v16, v16, #8
	fmul.2d	v19, v19, v3[0]
	fmul.2d	v18, v18, v3[0]
	fmul.2d	v17, v17, v3[0]
	fmul.2d	v16, v16, v3[0]
	fmla.2d	v16, v23, v2
	fmla.2d	v17, v22, v2
	fmla.2d	v18, v21, v2
	fmla.2d	v19, v20, v2
	ext.16b	v20, v7, v7, #8
	ext.16b	v21, v6, v6, #8
	ext.16b	v22, v5, v5, #8
	ext.16b	v23, v4, v4, #8
	fmla.2d	v19, v23, v1
	fmla.2d	v18, v22, v1
	fmla.2d	v17, v21, v1
	fmla.2d	v16, v20, v1
	fmla.2d	v16, v7, v0[0]
	fmla.2d	v17, v6, v0[0]
	fmla.2d	v18, v5, v0[0]
	fmla.2d	v19, v4, v0[0]
	stp	q18, q19, [x10, #-32]
	stp	q16, q17, [x10, #-64]
	ldp	q4, q5, [x12, #32]
	ldp	q6, q7, [x12], #128
	ldp	q17, q16, [x10]
	ldp	q19, q18, [x10, #32]
	ext.16b	v20, v19, v19, #8
	ext.16b	v21, v18, v18, #8
	ext.16b	v22, v17, v17, #8
	ext.16b	v23, v16, v16, #8
	fmul.2d	v19, v19, v3[0]
	fmul.2d	v18, v18, v3[0]
	fmul.2d	v17, v17, v3[0]
	fmul.2d	v3, v16, v3[0]
	fmla.2d	v3, v23, v2
	fmla.2d	v17, v22, v2
	fmla.2d	v18, v21, v2
	fmla.2d	v19, v20, v2
	ext.16b	v2, v7, v7, #8
	ext.16b	v16, v6, v6, #8
	ext.16b	v20, v5, v5, #8
	ext.16b	v21, v4, v4, #8
	fmla.2d	v19, v21, v1
	fmla.2d	v18, v20, v1
	fmla.2d	v17, v16, v1
	fmla.2d	v3, v2, v1
	fmla.2d	v3, v7, v0[0]
	fmla.2d	v17, v6, v0[0]
	fmla.2d	v18, v5, v0[0]
	fmla.2d	v19, v4, v0[0]
	stp	q19, q18, [x10, #32]
	stp	q17, q3, [x10], #128
	add	x11, x11, #8
	cmp	x11, x4
	b.le	LBB0_4
; %bb.5:                                ; %L128.preheader.loopexit
	sub	x10, x11, #7
LBB0_6:                                 ; %L128.preheader
	add	x11, x10, #3
	cmp	x11, x4
	b.le	LBB0_8
; %bb.7:
	mov	x11, x10
	b	LBB0_10
LBB0_8:                                 ; %L133.lr.ph
	ldp	d0, d2, [x2]
	fneg	d1, d2
	mov.d	v1[1], v2[0]
	ldp	d2, d4, [x0]
	fneg	d3, d4
	mov.d	v3[1], v4[0]
	lsl	x11, x10, #4
	sub	x11, x11, #16
	add	x12, x8, x11
	add	x13, x9, x11
LBB0_9:                                 ; %L133
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q4, q5, [x13]
	ldp	q6, q7, [x13, #32]
	ldp	q17, q16, [x12, #32]
	ldp	q19, q18, [x12]
	ext.16b	v20, v19, v19, #8
	ext.16b	v21, v18, v18, #8
	ext.16b	v22, v17, v17, #8
	ext.16b	v23, v16, v16, #8
	fmul.2d	v19, v19, v0[0]
	fmul.2d	v18, v18, v0[0]
	fmul.2d	v17, v17, v0[0]
	fmul.2d	v16, v16, v0[0]
	fmla.2d	v16, v23, v1
	fmla.2d	v17, v22, v1
	fmla.2d	v18, v21, v1
	fmla.2d	v19, v20, v1
	ext.16b	v20, v7, v7, #8
	ext.16b	v21, v6, v6, #8
	ext.16b	v22, v5, v5, #8
	ext.16b	v23, v4, v4, #8
	fmla.2d	v19, v23, v3
	fmla.2d	v18, v22, v3
	fmla.2d	v17, v21, v3
	fmla.2d	v16, v20, v3
	fmla.2d	v16, v7, v2[0]
	fmla.2d	v17, v6, v2[0]
	fmla.2d	v18, v5, v2[0]
	fmla.2d	v19, v4, v2[0]
	stp	q19, q18, [x12]
	add	x11, x10, #4
	add	x14, x10, #7
	stp	q17, q16, [x12, #32]
	add	x12, x12, #64
	add	x13, x13, #64
	mov	x10, x11
	cmp	x14, x4
	b.le	LBB0_9
LBB0_10:                                ; %L223
	sub	x10, x4, x11
	add	x10, x10, #1
	cmp	x10, #2
	b.lt	LBB0_12
; %bb.11:                               ; %L227
	lsl	x10, x11, #4
	add	x12, x9, x10
	ldp	q0, q1, [x12, #-16]
	add	x10, x8, x10
	ldp	q3, q2, [x10, #-16]
	ldp	d5, d4, [x2]
	fneg	d6, d4
	mov.d	v6[1], v4[0]
	ext.16b	v4, v3, v3, #8
	ext.16b	v7, v2, v2, #8
	fmul.2d	v3, v3, v5[0]
	fmul.2d	v2, v2, v5[0]
	fmla.2d	v2, v7, v6
	fmla.2d	v3, v4, v6
	ldp	d4, d5, [x0]
	fneg	d6, d5
	mov.d	v6[1], v5[0]
	ext.16b	v5, v1, v1, #8
	ext.16b	v7, v0, v0, #8
	fmla.2d	v3, v7, v6
	fmla.2d	v2, v5, v6
	fmla.2d	v2, v1, v4[0]
	fmla.2d	v3, v0, v4[0]
	stp	q3, q2, [x10, #-16]
	add	x11, x11, #2
LBB0_12:                                ; %L296
	mov	x10, #9223372036854775806       ; =0x7ffffffffffffffe
	sub	x12, x4, x11
	cmp	x12, x10
	b.hi	LBB0_14
; %bb.13:                               ; %L357
	lsl	x10, x11, #4
	add	x9, x9, x10
	ldp	d0, d1, [x9, #-16]
	add	x8, x8, x10
	ldp	d2, d3, [x8, #-16]
	ldp	d4, d5, [x2]
	fmul	d6, d2, d4
	fmsub	d6, d5, d3, d6
	fmul	d3, d3, d4
	fmadd	d2, d5, d2, d3
	ldp	d4, d3, [x0]
	fmsub	d5, d3, d1, d6
	fmadd	d5, d4, d0, d5
	fmadd	d0, d3, d0, d2
	fmadd	d0, d4, d1, d0
	stp	d5, d0, [x8, #-16]
LBB0_14:                                ; %L368
	mov	x0, x3
	ldp	x29, x30, [sp], #16             ; 16-byte Folded Reload
	ret
LBB0_15:                                ; %L4
Lloh0:
	adrp	x0, "l_jl_sym#axpby!#10955.jit"@PAGE
Lloh1:
	add	x0, x0, "l_jl_sym#axpby!#10955.jit"@PAGEOFF
	mov	x1, x4
	bl	_j_throw_vectorized_length_10954
	.loh AdrpAdd	Lloh0, Lloh1
                                        ; -- End function
.set "l_jl_sym#axpby!#10955.jit", 4340914552
.subsections_via_symbols
