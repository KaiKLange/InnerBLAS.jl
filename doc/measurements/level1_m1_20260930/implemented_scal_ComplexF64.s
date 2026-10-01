	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	"_julia_scal_kernel!_10956"     ; -- Begin function julia_scal_kernel!_10956
	.p2align	2
"_julia_scal_kernel!_10956":            ; @"julia_scal_kernel!_10956"
; Function Signature: scal_kernel!(InnerBLAS.Vectorized{8, 2}, InnerBLAS.UnitStride, Base.Complex{Float64}, Array{Base.Complex{Float64}, 1}, Int64)
; %bb.0:                                ; %top
	;DEBUG_VALUE: scal_kernel!:α <- [$x0+0]
	;DEBUG_VALUE: scal_kernel!:α <- [$x0+0]
	;DEBUG_VALUE: scal_kernel!:x <- [$x1+0]
	;DEBUG_VALUE: scal_kernel!:x <- [$x1+0]
	;DEBUG_VALUE: scal_kernel!:n <- $x2
	;DEBUG_VALUE: scal_kernel!:n <- $x2
	stp	x29, x30, [sp, #-16]!           ; 16-byte Folded Spill
	mov	x8, #4611686018427387904        ; =0x4000000000000000
	cmp	x2, x8
	b.ge	LBB0_17
; %bb.1:                                ; %L6
	ldr	x8, [x1]
	cmp	x2, #16
	b.ge	LBB0_3
; %bb.2:
	mov	w10, #1                         ; =0x1
	b	LBB0_6
LBB0_3:                                 ; %L18.preheader.lr.ph
	add	x10, x8, #128
	mov	w9, #16                         ; =0x10
LBB0_4:                                 ; %L18.preheader
                                        ; =>This Inner Loop Header: Depth=1
	ldp	d1, d2, [x0]
	fneg	d0, d2
	mov.d	v0[1], v2[0]
	ldp	q3, q2, [x10, #-128]
	ldp	q5, q4, [x10, #-96]
	ldp	q7, q6, [x10, #-64]
	ldp	q17, q16, [x10, #-32]
	ext.16b	v18, v17, v17, #8
	ext.16b	v19, v16, v16, #8
	ext.16b	v20, v7, v7, #8
	ext.16b	v21, v6, v6, #8
	ext.16b	v22, v5, v5, #8
	ext.16b	v23, v4, v4, #8
	ext.16b	v24, v3, v3, #8
	ext.16b	v25, v2, v2, #8
	fmul.2d	v17, v17, v1[0]
	fmul.2d	v16, v16, v1[0]
	fmul.2d	v7, v7, v1[0]
	fmul.2d	v6, v6, v1[0]
	fmul.2d	v5, v5, v1[0]
	fmul.2d	v4, v4, v1[0]
	fmul.2d	v3, v3, v1[0]
	fmul.2d	v2, v2, v1[0]
	fmla.2d	v2, v25, v0
	fmla.2d	v3, v24, v0
	fmla.2d	v4, v23, v0
	fmla.2d	v5, v22, v0
	fmla.2d	v6, v21, v0
	fmla.2d	v7, v20, v0
	fmla.2d	v16, v19, v0
	fmla.2d	v17, v18, v0
	stp	q17, q16, [x10, #-32]
	stp	q7, q6, [x10, #-64]
	stp	q5, q4, [x10, #-96]
	stp	q3, q2, [x10, #-128]
	ldp	q3, q2, [x10]
	ldp	q5, q4, [x10, #32]
	ldp	q7, q6, [x10, #64]
	ldp	q17, q16, [x10, #96]
	ext.16b	v18, v17, v17, #8
	ext.16b	v19, v16, v16, #8
	ext.16b	v20, v7, v7, #8
	ext.16b	v21, v6, v6, #8
	ext.16b	v22, v5, v5, #8
	ext.16b	v23, v4, v4, #8
	ext.16b	v24, v3, v3, #8
	ext.16b	v25, v2, v2, #8
	fmul.2d	v17, v17, v1[0]
	fmul.2d	v16, v16, v1[0]
	fmul.2d	v7, v7, v1[0]
	fmul.2d	v6, v6, v1[0]
	fmul.2d	v5, v5, v1[0]
	fmul.2d	v4, v4, v1[0]
	fmul.2d	v3, v3, v1[0]
	fmul.2d	v1, v2, v1[0]
	fmla.2d	v1, v25, v0
	fmla.2d	v3, v24, v0
	fmla.2d	v4, v23, v0
	fmla.2d	v6, v21, v0
	fmla.2d	v7, v20, v0
	fmla.2d	v16, v19, v0
	fmla.2d	v17, v18, v0
	stp	q17, q16, [x10, #96]
	stp	q7, q6, [x10, #64]
	fmla.2d	v5, v22, v0
	stp	q5, q4, [x10, #32]
	stp	q3, q1, [x10], #256
	add	x9, x9, #16
	cmp	x9, x2
	b.le	LBB0_4
; %bb.5:                                ; %L104.preheader.loopexit
	sub	x10, x9, #15
LBB0_6:                                 ; %L104.preheader
	add	x9, x10, #7
	cmp	x9, x2
	b.le	LBB0_8
; %bb.7:
	mov	x9, x10
	b	LBB0_10
LBB0_8:                                 ; %L109.lr.ph
	ldp	d0, d2, [x0]
	fneg	d1, d2
	mov.d	v1[1], v2[0]
	add	x9, x8, x10, lsl #4
	sub	x11, x9, #16
LBB0_9:                                 ; %L109
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q3, q2, [x11, #96]
	ldp	q5, q4, [x11, #64]
	ldp	q7, q6, [x11, #32]
	ldp	q17, q16, [x11]
	ext.16b	v18, v17, v17, #8
	ext.16b	v19, v16, v16, #8
	ext.16b	v20, v7, v7, #8
	ext.16b	v21, v6, v6, #8
	ext.16b	v22, v5, v5, #8
	ext.16b	v23, v4, v4, #8
	ext.16b	v24, v3, v3, #8
	ext.16b	v25, v2, v2, #8
	fmul.2d	v17, v17, v0[0]
	fmul.2d	v16, v16, v0[0]
	fmul.2d	v7, v7, v0[0]
	fmul.2d	v6, v6, v0[0]
	fmul.2d	v5, v5, v0[0]
	fmul.2d	v4, v4, v0[0]
	fmul.2d	v3, v3, v0[0]
	fmul.2d	v2, v2, v0[0]
	fmla.2d	v2, v25, v1
	fmla.2d	v3, v24, v1
	fmla.2d	v4, v23, v1
	fmla.2d	v6, v21, v1
	fmla.2d	v7, v20, v1
	fmla.2d	v16, v19, v1
	fmla.2d	v17, v18, v1
	stp	q17, q16, [x11]
	stp	q7, q6, [x11, #32]
	fmla.2d	v5, v22, v1
	stp	q5, q4, [x11, #64]
	stp	q3, q2, [x11, #96]
	add	x9, x10, #8
	add	x12, x10, #15
	add	x11, x11, #128
	mov	x10, x9
	cmp	x12, x2
	b.le	LBB0_9
LBB0_10:                                ; %L180
	sub	x10, x2, x9
	add	x11, x10, #1
	cmp	x11, #4
	b.lt	LBB0_12
; %bb.11:                               ; %L184
	add	x11, x8, x9, lsl #4
	ldp	q1, q0, [x11, #-16]
	ldp	q3, q2, [x11, #16]
	ldp	d5, d4, [x0]
	fneg	d6, d4
	mov.d	v6[1], v4[0]
	ext.16b	v4, v3, v3, #8
	ext.16b	v7, v2, v2, #8
	ext.16b	v16, v1, v1, #8
	ext.16b	v17, v0, v0, #8
	fmul.2d	v3, v3, v5[0]
	fmul.2d	v2, v2, v5[0]
	fmul.2d	v1, v1, v5[0]
	fmul.2d	v0, v0, v5[0]
	fmla.2d	v0, v17, v6
	fmla.2d	v1, v16, v6
	fmla.2d	v2, v7, v6
	stp	q1, q0, [x11, #-16]
	fmla.2d	v3, v4, v6
	stp	q3, q2, [x11, #16]
	add	x9, x9, #4
	sub	x11, x10, #3
LBB0_12:                                ; %L234
	cmp	x11, #2
	b.lt	LBB0_14
; %bb.13:                               ; %L239
	add	x10, x8, x9, lsl #4
	ldp	q1, q0, [x10, #-16]
	ldp	d3, d2, [x0]
	fneg	d4, d2
	mov.d	v4[1], v2[0]
	ext.16b	v2, v1, v1, #8
	ext.16b	v5, v0, v0, #8
	fmul.2d	v1, v1, v3[0]
	fmul.2d	v0, v0, v3[0]
	fmla.2d	v0, v5, v4
	fmla.2d	v1, v2, v4
	stp	q1, q0, [x10, #-16]
	add	x9, x9, #2
LBB0_14:                                ; %L279
	mov	x10, #9223372036854775806       ; =0x7ffffffffffffffe
	sub	x11, x2, x9
	cmp	x11, x10
	b.hi	LBB0_16
; %bb.15:                               ; %L305
	add	x8, x8, x9, lsl #4
	ldp	d0, d1, [x8, #-16]
	ldp	d2, d3, [x0]
	fmul	d4, d0, d2
	fmsub	d4, d3, d1, d4
	fmul	d1, d1, d2
	fmadd	d0, d3, d0, d1
	stp	d4, d0, [x8, #-16]
LBB0_16:                                ; %L317
	mov	x0, x1
	ldp	x29, x30, [sp], #16             ; 16-byte Folded Reload
	ret
LBB0_17:                                ; %L4
Lloh0:
	adrp	x0, "l_jl_sym#scal!#10980.jit"@PAGE
Lloh1:
	add	x0, x0, "l_jl_sym#scal!#10980.jit"@PAGEOFF
	mov	x1, x2
	bl	_j_throw_vectorized_length_10979
	.loh AdrpAdd	Lloh0, Lloh1
                                        ; -- End function
.set "l_jl_sym#scal!#10980.jit", 4340915112
.subsections_via_symbols
