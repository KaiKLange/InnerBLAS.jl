	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	"_julia_rot_kernel!_10981"      ; -- Begin function julia_rot_kernel!_10981
	.p2align	2
"_julia_rot_kernel!_10981":             ; @"julia_rot_kernel!_10981"
; Function Signature: rot_kernel!(InnerBLAS.Vectorized{4, 2}, InnerBLAS.UnitStride, Float64, Base.Complex{Float64}, Array{Base.Complex{Float64}, 1}, Array{Base.Complex{Float64}, 1}, Int64)
; %bb.0:                                ; %top
	;DEBUG_VALUE: rot_kernel!:c <- $d0
	;DEBUG_VALUE: rot_kernel!:s <- [$x0+0]
	;DEBUG_VALUE: rot_kernel!:s <- [$x0+0]
	;DEBUG_VALUE: rot_kernel!:x <- [$x1+0]
	;DEBUG_VALUE: rot_kernel!:x <- [$x1+0]
	;DEBUG_VALUE: rot_kernel!:y <- [$x2+0]
	;DEBUG_VALUE: rot_kernel!:y <- [$x2+0]
	;DEBUG_VALUE: rot_kernel!:n <- $x3
	;DEBUG_VALUE: rot_kernel!:n <- $x3
	stp	x29, x30, [sp, #-16]!           ; 16-byte Folded Spill
                                        ; kill: def $d0 killed $d0 def $q0
	;DEBUG_VALUE: rot_kernel!:c <- $d0
	mov	x8, #4611686018427387904        ; =0x4000000000000000
	cmp	x3, x8
	b.ge	LBB0_15
; %bb.1:                                ; %L6
	ldr	x9, [x1]
	ldr	x8, [x2]
	cmp	x3, #8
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
	ldp	d1, d3, [x0]
	fneg	d2, d3
	mov.d	v2[1], v3[0]
	ldp	q4, q3, [x12, #-32]
	ldp	q6, q5, [x12, #-64]
	ldp	q16, q7, [x10, #-32]
	ldp	q18, q17, [x10, #-64]
	fmul.2d	v19, v6, v0[0]
	fmul.2d	v20, v5, v0[0]
	fmul.2d	v21, v4, v0[0]
	fmul.2d	v22, v3, v0[0]
	ext.16b	v23, v18, v18, #8
	ext.16b	v24, v17, v17, #8
	ext.16b	v25, v16, v16, #8
	ext.16b	v26, v7, v7, #8
	fmla.2d	v22, v26, v2
	fmla.2d	v21, v25, v2
	fmla.2d	v20, v24, v2
	fmla.2d	v19, v23, v2
	fmla.2d	v19, v18, v1[0]
	fmla.2d	v20, v17, v1[0]
	fmla.2d	v21, v16, v1[0]
	fmla.2d	v22, v7, v1[0]
	stp	q21, q22, [x12, #-32]
	stp	q19, q20, [x12, #-64]
	fmul.2d	v17, v17, v0[0]
	fmul.2d	v18, v18, v0[0]
	fmul.2d	v7, v7, v0[0]
	fmul.2d	v16, v16, v0[0]
	ext.16b	v19, v5, v5, #8
	ext.16b	v20, v6, v6, #8
	ext.16b	v21, v3, v3, #8
	ext.16b	v22, v4, v4, #8
	fmla.2d	v16, v22, v2
	fmla.2d	v7, v21, v2
	fmla.2d	v18, v20, v2
	fmla.2d	v17, v19, v2
	fmls.2d	v17, v5, v1[0]
	fmls.2d	v18, v6, v1[0]
	fmls.2d	v7, v3, v1[0]
	fmls.2d	v16, v4, v1[0]
	stp	q16, q7, [x10, #-32]
	stp	q18, q17, [x10, #-64]
	ldp	q3, q4, [x12]
	ldp	q6, q5, [x12, #32]
	ldp	q7, q16, [x10]
	ldp	q18, q17, [x10, #32]
	fmul.2d	v19, v6, v0[0]
	fmul.2d	v20, v4, v0[0]
	fmul.2d	v21, v3, v0[0]
	fmul.2d	v22, v5, v0[0]
	ext.16b	v23, v18, v18, #8
	ext.16b	v24, v16, v16, #8
	ext.16b	v25, v7, v7, #8
	ext.16b	v26, v17, v17, #8
	fmla.2d	v22, v26, v2
	fmla.2d	v21, v25, v2
	fmla.2d	v20, v24, v2
	fmla.2d	v19, v23, v2
	fmla.2d	v19, v18, v1[0]
	fmla.2d	v20, v16, v1[0]
	fmla.2d	v21, v7, v1[0]
	fmla.2d	v22, v17, v1[0]
	stp	q21, q20, [x12]
	stp	q19, q22, [x12, #32]
	fmul.2d	v16, v16, v0[0]
	fmul.2d	v7, v7, v0[0]
	fmul.2d	v17, v17, v0[0]
	fmul.2d	v18, v18, v0[0]
	ext.16b	v19, v4, v4, #8
	ext.16b	v20, v3, v3, #8
	ext.16b	v21, v5, v5, #8
	ext.16b	v22, v6, v6, #8
	fmla.2d	v18, v22, v2
	fmla.2d	v17, v21, v2
	fmla.2d	v7, v20, v2
	fmla.2d	v16, v19, v2
	fmls.2d	v16, v4, v1[0]
	fmls.2d	v7, v3, v1[0]
	fmls.2d	v17, v5, v1[0]
	fmls.2d	v18, v6, v1[0]
	stp	q18, q17, [x10, #32]
	stp	q7, q16, [x10], #128
	add	x11, x11, #8
	add	x12, x12, #128
	cmp	x11, x3
	b.le	LBB0_4
; %bb.5:                                ; %L143.preheader.loopexit
	sub	x10, x11, #7
LBB0_6:                                 ; %L143.preheader
	add	x11, x10, #3
	cmp	x11, x3
	b.le	LBB0_8
; %bb.7:
	mov	x13, x10
	b	LBB0_10
LBB0_8:                                 ; %L148.lr.ph
	ldr	d2, [x0, #8]
	fneg	d1, d2
	mov.d	v1[1], v2[0]
	ldr	d2, [x0]
	fneg	d3, d2
	lsl	x11, x10, #4
	sub	x12, x11, #16
	add	x11, x8, x12
	add	x12, x9, x12
LBB0_9:                                 ; %L148
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q4, q5, [x12]
	ldp	q6, q7, [x12, #32]
	ldp	q16, q17, [x11]
	ldp	q18, q19, [x11, #32]
	fmul.2d	v20, v7, v0[0]
	fmul.2d	v21, v6, v0[0]
	fmul.2d	v22, v5, v0[0]
	fmul.2d	v23, v4, v0[0]
	ext.16b	v24, v19, v19, #8
	ext.16b	v25, v18, v18, #8
	ext.16b	v26, v17, v17, #8
	ext.16b	v27, v16, v16, #8
	fmla.2d	v23, v27, v1
	fmla.2d	v22, v26, v1
	fmla.2d	v21, v25, v1
	fmla.2d	v20, v24, v1
	fmla.2d	v20, v19, v2[0]
	fmla.2d	v21, v18, v2[0]
	fmla.2d	v22, v17, v2[0]
	fmla.2d	v23, v16, v2[0]
	stp	q23, q22, [x12]
	stp	q21, q20, [x12, #32]
	fmul.2d	v17, v17, v0[0]
	fmul.2d	v16, v16, v0[0]
	fmul.2d	v19, v19, v0[0]
	fmul.2d	v18, v18, v0[0]
	ext.16b	v20, v5, v5, #8
	ext.16b	v21, v4, v4, #8
	ext.16b	v22, v7, v7, #8
	ext.16b	v23, v6, v6, #8
	fmla.2d	v18, v23, v1
	fmla.2d	v19, v22, v1
	fmla.2d	v16, v21, v1
	fmla.2d	v17, v20, v1
	fmla.2d	v17, v5, v3[0]
	fmla.2d	v16, v4, v3[0]
	fmla.2d	v19, v7, v3[0]
	fmla.2d	v18, v6, v3[0]
	stp	q18, q19, [x11, #32]
	add	x13, x10, #4
	add	x14, x10, #7
	stp	q16, q17, [x11], #64
	add	x12, x12, #64
	mov	x10, x13
	cmp	x14, x3
	b.le	LBB0_9
LBB0_10:                                ; %L253
	sub	x10, x3, x13
	add	x10, x10, #1
	cmp	x10, #2
	b.lt	LBB0_12
; %bb.11:                               ; %L257
	lsl	x10, x13, #4
	add	x11, x9, x10
	ldp	q1, q2, [x11, #-16]
	add	x10, x8, x10
	ldp	q3, q4, [x10, #-16]
	fmul.2d	v5, v2, v0[0]
	fmul.2d	v6, v1, v0[0]
	ldp	d7, d16, [x0]
	fneg	d17, d16
	mov.d	v17[1], v16[0]
	ext.16b	v16, v4, v4, #8
	ext.16b	v18, v3, v3, #8
	fmla.2d	v6, v18, v17
	fmla.2d	v5, v16, v17
	fmla.2d	v5, v4, v7[0]
	fmla.2d	v6, v3, v7[0]
	stp	q6, q5, [x11, #-16]
	fmul.2d	v3, v3, v0[0]
	fmul.2d	v4, v4, v0[0]
	ext.16b	v5, v1, v1, #8
	ext.16b	v6, v2, v2, #8
	fmla.2d	v4, v6, v17
	fmla.2d	v3, v5, v17
	fmls.2d	v3, v1, v7[0]
	fmls.2d	v4, v2, v7[0]
	stp	q3, q4, [x10, #-16]
	add	x13, x13, #2
LBB0_12:                                ; %L341
	mov	x10, #9223372036854775806       ; =0x7ffffffffffffffe
	sub	x11, x3, x13
	cmp	x11, x10
	b.hi	LBB0_14
; %bb.13:                               ; %L427
	lsl	x10, x13, #4
	add	x9, x9, x10
	ldp	d1, d2, [x9, #-16]
	add	x8, x8, x10
	ldp	d3, d4, [x8, #-16]
	fmul	d5, d2, d0
	fmul	d6, d1, d0
	ldp	d16, d7, [x0]
	fmsub	d6, d7, d4, d6
	fmadd	d6, d16, d3, d6
	fmadd	d5, d7, d3, d5
	fmadd	d5, d16, d4, d5
	stp	d6, d5, [x9, #-16]
	fmul	d4, d4, d0
	fmul	d0, d3, d0
	fmsub	d0, d7, d2, d0
	fmsub	d0, d16, d1, d0
	fmadd	d1, d7, d1, d4
	fmsub	d1, d16, d2, d1
	stp	d0, d1, [x8, #-16]
LBB0_14:                                ; %L439
	ldp	x29, x30, [sp], #16             ; 16-byte Folded Reload
	ret
LBB0_15:                                ; %L4
Lloh0:
	adrp	x0, "l_jl_sym#rot!#11021.jit"@PAGE
Lloh1:
	add	x0, x0, "l_jl_sym#rot!#11021.jit"@PAGEOFF
	mov	x1, x3
	bl	_j_throw_vectorized_length_11020
	.loh AdrpAdd	Lloh0, Lloh1
                                        ; -- End function
.set "l_jl_sym#rot!#11021.jit", 4340915192
.subsections_via_symbols
