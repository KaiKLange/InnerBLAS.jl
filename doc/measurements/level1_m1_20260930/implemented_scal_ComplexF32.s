	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	"_julia_scal_kernel!_10804"     ; -- Begin function julia_scal_kernel!_10804
	.p2align	2
"_julia_scal_kernel!_10804":            ; @"julia_scal_kernel!_10804"
; Function Signature: scal_kernel!(InnerBLAS.Vectorized{16, 2}, InnerBLAS.UnitStride, Base.Complex{Float32}, Array{Base.Complex{Float32}, 1}, Int64)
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
	b.ge	LBB0_19
; %bb.1:                                ; %L6
	ldr	x8, [x1]
	cmp	x2, #32
	b.ge	LBB0_3
; %bb.2:
	mov	w10, #1                         ; =0x1
	b	LBB0_6
LBB0_3:                                 ; %L18.preheader.lr.ph
	add	x10, x8, #128
	mov	w9, #32                         ; =0x20
LBB0_4:                                 ; %L18.preheader
                                        ; =>This Inner Loop Header: Depth=1
	ldr	s1, [x0, #4]
	fneg	s2, s1
	mov.16b	v0, v2
	mov.s	v0[1], v1[0]
	mov.s	v0[2], v2[0]
	mov.s	v0[3], v1[0]
	ldp	q3, q2, [x10, #-32]
	rev64.4s	v18, v3
	ldr	d1, [x0]
	ldp	q21, q19, [x10, #-128]
	rev64.4s	v20, v2
	ldp	q5, q4, [x10, #-96]
	ldp	q7, q6, [x10, #-64]
	rev64.4s	v22, v7
	rev64.4s	v23, v6
	rev64.4s	v24, v5
	rev64.4s	v25, v4
	rev64.4s	v26, v21
	rev64.4s	v27, v19
	fmul.4s	v17, v3, v1[0]
	fmul.4s	v16, v2, v1[0]
	fmul.4s	v7, v7, v1[0]
	fmul.4s	v6, v6, v1[0]
	fmul.4s	v5, v5, v1[0]
	fmul.4s	v4, v4, v1[0]
	fmul.4s	v3, v21, v1[0]
	fmul.4s	v2, v19, v1[0]
	fmla.4s	v2, v27, v0
	fmla.4s	v3, v26, v0
	fmla.4s	v4, v25, v0
	fmla.4s	v5, v24, v0
	fmla.4s	v6, v23, v0
	fmla.4s	v7, v22, v0
	ldp	q21, q19, [x10]
	ldp	q23, q22, [x10, #32]
	fmla.4s	v16, v20, v0
	ldp	q24, q20, [x10, #64]
	ldp	q26, q25, [x10, #96]
	rev64.4s	v27, v26
	fmla.4s	v17, v18, v0
	rev64.4s	v18, v25
	rev64.4s	v28, v24
	rev64.4s	v29, v21
	rev64.4s	v30, v19
	fmul.4s	v19, v19, v1[0]
	fmla.4s	v19, v30, v0
	fmul.4s	v21, v21, v1[0]
	fmla.4s	v21, v29, v0
	rev64.4s	v29, v22
	fmul.4s	v22, v22, v1[0]
	stp	q17, q16, [x10, #-32]
	fmla.4s	v22, v29, v0
	rev64.4s	v16, v20
	fmul.4s	v17, v26, v1[0]
	fmul.4s	v25, v25, v1[0]
	stp	q7, q6, [x10, #-64]
	fmul.4s	v6, v24, v1[0]
	fmul.4s	v7, v20, v1[0]
	fmul.4s	v1, v23, v1[0]
	rev64.4s	v20, v23
	stp	q5, q4, [x10, #-96]
	fmla.4s	v7, v16, v0
	fmla.4s	v6, v28, v0
	fmla.4s	v25, v18, v0
	fmla.4s	v17, v27, v0
	stp	q3, q2, [x10, #-128]
	stp	q17, q25, [x10, #96]
	stp	q6, q7, [x10, #64]
	fmla.4s	v1, v20, v0
	stp	q1, q22, [x10, #32]
	stp	q21, q19, [x10], #256
	add	x9, x9, #32
	cmp	x9, x2
	b.le	LBB0_4
; %bb.5:                                ; %L144.preheader.loopexit
	sub	x10, x9, #31
LBB0_6:                                 ; %L144.preheader
	add	x9, x10, #15
	cmp	x9, x2
	b.le	LBB0_8
; %bb.7:
	mov	x9, x10
	b	LBB0_10
LBB0_8:                                 ; %L149.lr.ph
	ldr	s1, [x0, #4]
	fneg	s2, s1
	mov.16b	v0, v2
	mov.s	v0[1], v1[0]
	mov.s	v0[2], v2[0]
	mov.s	v0[3], v1[0]
	ldr	d1, [x0]
	add	x9, x8, x10, lsl #3
	sub	x11, x9, #8
LBB0_9:                                 ; %L149
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q3, q2, [x11, #96]
	ldp	q5, q4, [x11, #64]
	ldp	q7, q6, [x11, #32]
	ldp	q17, q16, [x11]
	rev64.4s	v18, v17
	rev64.4s	v19, v16
	rev64.4s	v20, v7
	rev64.4s	v21, v6
	rev64.4s	v22, v5
	rev64.4s	v23, v4
	rev64.4s	v24, v3
	rev64.4s	v25, v2
	fmul.4s	v17, v17, v1[0]
	fmul.4s	v16, v16, v1[0]
	fmul.4s	v7, v7, v1[0]
	fmul.4s	v6, v6, v1[0]
	fmul.4s	v5, v5, v1[0]
	fmul.4s	v4, v4, v1[0]
	fmul.4s	v3, v3, v1[0]
	fmul.4s	v2, v2, v1[0]
	fmla.4s	v2, v25, v0
	fmla.4s	v3, v24, v0
	fmla.4s	v4, v23, v0
	fmla.4s	v6, v21, v0
	fmla.4s	v7, v20, v0
	fmla.4s	v16, v19, v0
	fmla.4s	v17, v18, v0
	stp	q17, q16, [x11]
	stp	q7, q6, [x11, #32]
	fmla.4s	v5, v22, v0
	stp	q5, q4, [x11, #64]
	stp	q3, q2, [x11, #96]
	add	x9, x10, #16
	add	x12, x10, #31
	add	x11, x11, #128
	mov	x10, x9
	cmp	x12, x2
	b.le	LBB0_9
LBB0_10:                                ; %L260
	sub	x10, x2, x9
	add	x11, x10, #1
	cmp	x11, #8
	b.ge	LBB0_17
; %bb.11:                               ; %L334
	cmp	x11, #4
	b.ge	LBB0_18
LBB0_12:                                ; %L389
	cmp	x11, #2
	b.lt	LBB0_14
LBB0_13:                                ; %L394
	add	x10, x8, x9, lsl #3
	ldur	q0, [x10, #-8]
	ldr	s1, [x0, #4]
	fneg	s2, s1
	mov.16b	v3, v2
	mov.s	v3[1], v1[0]
	mov.s	v3[2], v2[0]
	mov.s	v3[3], v1[0]
	rev64.4s	v1, v0
	ldr	d2, [x0]
	fmul.4s	v0, v0, v2[0]
	fmla.4s	v0, v1, v3
	stur	q0, [x10, #-8]
	add	x9, x9, #2
LBB0_14:                                ; %L434
	mov	x10, #9223372036854775806       ; =0x7ffffffffffffffe
	sub	x11, x2, x9
	cmp	x11, x10
	b.hi	LBB0_16
; %bb.15:                               ; %L678
	add	x8, x8, x9, lsl #3
	ldp	s0, s1, [x8, #-8]
	ldp	s2, s3, [x0]
	fmul	s4, s0, s2
	fmsub	s4, s3, s1, s4
	fmul	s1, s1, s2
	fmadd	s0, s3, s0, s1
	stp	s4, s0, [x8, #-8]
LBB0_16:                                ; %L691
	mov	x0, x1
	ldp	x29, x30, [sp], #16             ; 16-byte Folded Reload
	ret
LBB0_17:                                ; %L264
	add	x11, x8, x9, lsl #3
	ldur	q0, [x11, #8]
	ldur	q1, [x11, #-8]
	ldur	q2, [x11, #40]
	ldr	s3, [x0, #4]
	fneg	s4, s3
	mov.16b	v5, v4
	mov.s	v5[1], v3[0]
	ldur	q6, [x11, #24]
	mov.s	v5[2], v4[0]
	mov.s	v5[3], v3[0]
	rev64.4s	v3, v6
	rev64.4s	v4, v2
	rev64.4s	v7, v1
	rev64.4s	v16, v0
	ldr	d17, [x0]
	fmul.4s	v6, v6, v17[0]
	fmul.4s	v2, v2, v17[0]
	fmul.4s	v1, v1, v17[0]
	fmul.4s	v0, v0, v17[0]
	fmla.4s	v0, v16, v5
	fmla.4s	v1, v7, v5
	fmla.4s	v6, v3, v5
	stur	q6, [x11, #24]
	fmla.4s	v2, v4, v5
	stur	q2, [x11, #40]
	stur	q1, [x11, #-8]
	stur	q0, [x11, #8]
	add	x9, x9, #8
	sub	x11, x10, #7
	cmp	x11, #4
	b.lt	LBB0_12
LBB0_18:                                ; %L339
	add	x10, x8, x9, lsl #3
	ldur	q0, [x10, #8]
	ldr	s1, [x0, #4]
	fneg	s2, s1
	mov.16b	v3, v2
	mov.s	v3[1], v1[0]
	ldur	q4, [x10, #-8]
	mov.s	v3[2], v2[0]
	mov.s	v3[3], v1[0]
	rev64.4s	v1, v4
	rev64.4s	v2, v0
	ldr	d5, [x0]
	fmul.4s	v4, v4, v5[0]
	fmul.4s	v0, v0, v5[0]
	fmla.4s	v0, v2, v3
	fmla.4s	v4, v1, v3
	stur	q4, [x10, #-8]
	stur	q0, [x10, #8]
	sub	x10, x2, x9
	add	x9, x9, #4
	sub	x11, x10, #3
	cmp	x11, #2
	b.lt	LBB0_14
	b	LBB0_13
LBB0_19:                                ; %L4
Lloh0:
	adrp	x0, "l_jl_sym#scal!#10832.jit"@PAGE
Lloh1:
	add	x0, x0, "l_jl_sym#scal!#10832.jit"@PAGEOFF
	mov	x1, x2
	bl	_j_throw_vectorized_length_10831
	.loh AdrpAdd	Lloh0, Lloh1
                                        ; -- End function
.set "l_jl_sym#scal!#10832.jit", 4340915112
.subsections_via_symbols
