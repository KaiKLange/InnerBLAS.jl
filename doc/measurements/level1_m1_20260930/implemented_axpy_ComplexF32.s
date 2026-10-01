	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	"_julia_axpy_kernel!_10705"     ; -- Begin function julia_axpy_kernel!_10705
	.p2align	2
"_julia_axpy_kernel!_10705":            ; @"julia_axpy_kernel!_10705"
; Function Signature: axpy_kernel!(InnerBLAS.Vectorized{16, 2}, InnerBLAS.UnitStride, Base.Complex{Float32}, Array{Base.Complex{Float32}, 1}, Array{Base.Complex{Float32}, 1}, Int64)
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
	b.ge	LBB0_19
; %bb.1:                                ; %L6
	ldr	x8, [x1]
	ldr	x9, [x2]
	cmp	x3, #32
	b.ge	LBB0_3
; %bb.2:
	mov	w11, #1                         ; =0x1
	b	LBB0_6
LBB0_3:                                 ; %L23.preheader.lr.ph
	add	x10, x9, #128
	add	x12, x8, #128
	mov	w11, #32                        ; =0x20
LBB0_4:                                 ; %L23.preheader
                                        ; =>This Inner Loop Header: Depth=1
	ldr	d0, [x0]
	mov	s1, v0[1]
	fneg	s2, s1
	mov.16b	v1, v2
	mov.s	v1[1], v0[1]
	mov.s	v1[2], v2[0]
	mov.s	v1[3], v0[1]
	ldp	q3, q2, [x12, #-64]
	ldp	q5, q4, [x12, #-96]
	ldp	q7, q6, [x12, #-128]
	ldp	q16, q17, [x12, #-32]
	ldp	q19, q18, [x10, #-32]
	ldp	q20, q21, [x10, #-128]
	ldp	q22, q23, [x10, #-96]
	ldp	q24, q25, [x10, #-64]
	rev64.4s	v26, v17
	rev64.4s	v27, v16
	rev64.4s	v28, v7
	rev64.4s	v29, v6
	rev64.4s	v30, v5
	rev64.4s	v31, v4
	rev64.4s	v8, v3
	rev64.4s	v9, v2
	fmla.4s	v25, v9, v1
	fmla.4s	v24, v8, v1
	fmla.4s	v23, v31, v1
	fmla.4s	v22, v30, v1
	fmla.4s	v21, v29, v1
	fmla.4s	v20, v28, v1
	fmla.4s	v19, v27, v1
	fmla.4s	v18, v26, v1
	fmla.4s	v18, v17, v0[0]
	fmla.4s	v19, v16, v0[0]
	fmla.4s	v20, v7, v0[0]
	fmla.4s	v21, v6, v0[0]
	fmla.4s	v22, v5, v0[0]
	fmla.4s	v23, v4, v0[0]
	fmla.4s	v24, v3, v0[0]
	fmla.4s	v25, v2, v0[0]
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
	rev64.4s	v26, v17
	rev64.4s	v27, v7
	rev64.4s	v28, v6
	rev64.4s	v29, v5
	rev64.4s	v30, v4
	rev64.4s	v31, v3
	rev64.4s	v8, v2
	rev64.4s	v9, v16
	fmla.4s	v25, v9, v1
	fmla.4s	v23, v8, v1
	fmla.4s	v22, v31, v1
	fmla.4s	v21, v30, v1
	fmla.4s	v20, v29, v1
	fmla.4s	v19, v28, v1
	fmla.4s	v18, v27, v1
	fmla.4s	v24, v26, v1
	fmla.4s	v24, v17, v0[0]
	fmla.4s	v18, v7, v0[0]
	fmla.4s	v19, v6, v0[0]
	fmla.4s	v20, v5, v0[0]
	fmla.4s	v21, v4, v0[0]
	fmla.4s	v22, v3, v0[0]
	fmla.4s	v23, v2, v0[0]
	fmla.4s	v25, v16, v0[0]
	stp	q22, q23, [x10, #64]
	stp	q20, q21, [x10, #32]
	stp	q18, q19, [x10]
	stp	q24, q25, [x10, #96]
	add	x11, x11, #32
	add	x10, x10, #256
	add	x12, x12, #256
	cmp	x11, x3
	b.le	LBB0_4
; %bb.5:                                ; %L157.preheader.loopexit
	sub	x11, x11, #31
LBB0_6:                                 ; %L157.preheader
	add	x10, x11, #15
	cmp	x10, x3
	b.le	LBB0_8
; %bb.7:
	mov	x10, x11
	b	LBB0_10
LBB0_8:                                 ; %L162.lr.ph
	ldr	d0, [x0]
	mov	s1, v0[1]
	fneg	s2, s1
	mov.16b	v1, v2
	mov.s	v1[1], v0[1]
	mov.s	v1[2], v2[0]
	mov.s	v1[3], v0[1]
	lsl	x10, x11, #3
	sub	x10, x10, #8
	add	x12, x9, x10
	add	x13, x8, x10
LBB0_9:                                 ; %L162
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q3, q2, [x13]
	ldp	q4, q5, [x13, #32]
	ldp	q6, q7, [x13, #64]
	ldp	q16, q17, [x13, #96]
	ldp	q19, q18, [x12, #96]
	ldp	q21, q20, [x12, #64]
	ldp	q22, q23, [x12]
	ldp	q25, q24, [x12, #32]
	rev64.4s	v26, v17
	rev64.4s	v27, v16
	rev64.4s	v28, v7
	rev64.4s	v29, v6
	rev64.4s	v30, v5
	rev64.4s	v31, v3
	rev64.4s	v8, v2
	rev64.4s	v9, v4
	fmla.4s	v25, v9, v1
	fmla.4s	v23, v8, v1
	fmla.4s	v22, v31, v1
	fmla.4s	v24, v30, v1
	fmla.4s	v21, v29, v1
	fmla.4s	v20, v28, v1
	fmla.4s	v19, v27, v1
	fmla.4s	v18, v26, v1
	fmla.4s	v18, v17, v0[0]
	fmla.4s	v19, v16, v0[0]
	fmla.4s	v20, v7, v0[0]
	fmla.4s	v21, v6, v0[0]
	fmla.4s	v24, v5, v0[0]
	fmla.4s	v22, v3, v0[0]
	fmla.4s	v23, v2, v0[0]
	fmla.4s	v25, v4, v0[0]
	stp	q22, q23, [x12]
	stp	q25, q24, [x12, #32]
	stp	q21, q20, [x12, #64]
	add	x10, x11, #16
	add	x14, x11, #31
	stp	q19, q18, [x12, #96]
	add	x12, x12, #128
	add	x13, x13, #128
	mov	x11, x10
	cmp	x14, x3
	b.le	LBB0_9
LBB0_10:                                ; %L281
	sub	x11, x3, x10
	add	x12, x11, #1
	cmp	x12, #8
	b.ge	LBB0_17
; %bb.11:                               ; %L363
	cmp	x12, #4
	b.ge	LBB0_18
LBB0_12:                                ; %L426
	cmp	x12, #2
	b.lt	LBB0_14
LBB0_13:                                ; %L431
	lsl	x11, x10, #3
	add	x12, x8, x11
	ldur	q0, [x12, #-8]
	add	x11, x9, x11
	ldr	d1, [x0]
	mov	s2, v1[1]
	fneg	s2, s2
	mov.16b	v3, v2
	mov.s	v3[1], v1[1]
	mov.s	v3[2], v2[0]
	mov.s	v3[3], v1[1]
	ldur	q2, [x11, #-8]
	rev64.4s	v4, v0
	fmla.4s	v2, v4, v3
	fmla.4s	v2, v0, v1[0]
	stur	q2, [x11, #-8]
	add	x10, x10, #2
LBB0_14:                                ; %L479
	mov	x11, #9223372036854775806       ; =0x7ffffffffffffffe
	sub	x12, x3, x10
	cmp	x12, x11
	b.hi	LBB0_16
; %bb.15:                               ; %L956
	lsl	x10, x10, #3
	add	x8, x8, x10
	add	x9, x9, x10
	ldr	s0, [x0, #4]
	fneg	s1, s0
	ldr	d2, [x0]
	ldur	d3, [x8, #-8]
	ldur	d4, [x9, #-8]
	mov.s	v1[1], v0[0]
	rev64.2s	v0, v3
	fmla.2s	v4, v0, v1
	fmla.2s	v4, v3, v2[0]
	stur	d4, [x9, #-8]
LBB0_16:                                ; %L969
	mov	x0, x2
	ldp	x29, x30, [sp, #16]             ; 16-byte Folded Reload
	ldp	d9, d8, [sp], #32               ; 16-byte Folded Reload
	ret
LBB0_17:                                ; %L285
	lsl	x12, x10, #3
	add	x13, x8, x12
	ldur	q0, [x13, #24]
	ldur	q1, [x13, #40]
	ldur	q2, [x13, #-8]
	ldur	q3, [x13, #8]
	add	x12, x9, x12
	ldur	q4, [x12, #8]
	ldur	q5, [x12, #-8]
	ldur	q6, [x12, #40]
	ldur	q7, [x12, #24]
	ldr	d16, [x0]
	mov	s17, v16[1]
	fneg	s17, s17
	mov.16b	v18, v17
	mov.s	v18[1], v16[1]
	mov.s	v18[2], v17[0]
	mov.s	v18[3], v16[1]
	rev64.4s	v17, v3
	rev64.4s	v19, v2
	rev64.4s	v20, v1
	rev64.4s	v21, v0
	fmla.4s	v7, v21, v18
	fmla.4s	v6, v20, v18
	fmla.4s	v5, v19, v18
	fmla.4s	v4, v17, v18
	fmla.4s	v4, v3, v16[0]
	fmla.4s	v5, v2, v16[0]
	fmla.4s	v6, v1, v16[0]
	fmla.4s	v7, v0, v16[0]
	stur	q7, [x12, #24]
	stur	q6, [x12, #40]
	stur	q5, [x12, #-8]
	stur	q4, [x12, #8]
	add	x10, x10, #8
	sub	x12, x11, #7
	cmp	x12, #4
	b.lt	LBB0_12
LBB0_18:                                ; %L368
	lsl	x11, x10, #3
	add	x12, x8, x11
	ldur	q0, [x12, #-8]
	ldur	q1, [x12, #8]
	add	x11, x9, x11
	ldur	q2, [x11, #8]
	ldur	q3, [x11, #-8]
	ldr	d4, [x0]
	mov	s5, v4[1]
	fneg	s5, s5
	mov.16b	v6, v5
	mov.s	v6[1], v4[1]
	mov.s	v6[2], v5[0]
	mov.s	v6[3], v4[1]
	rev64.4s	v5, v1
	rev64.4s	v7, v0
	fmla.4s	v3, v7, v6
	fmla.4s	v2, v5, v6
	fmla.4s	v2, v1, v4[0]
	fmla.4s	v3, v0, v4[0]
	stur	q3, [x11, #-8]
	stur	q2, [x11, #8]
	sub	x11, x3, x10
	add	x10, x10, #4
	sub	x12, x11, #3
	cmp	x12, #2
	b.lt	LBB0_14
	b	LBB0_13
LBB0_19:                                ; %L4
Lloh0:
	adrp	x0, "l_jl_sym#axpy!#10733.jit"@PAGE
Lloh1:
	add	x0, x0, "l_jl_sym#axpy!#10733.jit"@PAGEOFF
	mov	x1, x3
	bl	_j_throw_vectorized_length_10732
	.loh AdrpAdd	Lloh0, Lloh1
                                        ; -- End function
.set "l_jl_sym#axpy!#10733.jit", 4340914632
.subsections_via_symbols
