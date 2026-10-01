	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	"_julia_axpby_kernel!_10751"    ; -- Begin function julia_axpby_kernel!_10751
	.p2align	2
"_julia_axpby_kernel!_10751":           ; @"julia_axpby_kernel!_10751"
; Function Signature: axpby_kernel!(InnerBLAS.Vectorized{8, 2}, InnerBLAS.UnitStride, Base.Complex{Float32}, Array{Base.Complex{Float32}, 1}, Base.Complex{Float32}, Array{Base.Complex{Float32}, 1}, Int64)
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
	b.ge	LBB0_17
; %bb.1:                                ; %L6
	ldr	x9, [x1]
	ldr	x8, [x3]
	cmp	x4, #16
	b.ge	LBB0_3
; %bb.2:
	mov	w11, #1                         ; =0x1
	b	LBB0_6
LBB0_3:                                 ; %L23.preheader.lr.ph
	add	x10, x8, #64
	add	x12, x9, #64
	mov	w11, #16                        ; =0x10
LBB0_4:                                 ; %L23.preheader
                                        ; =>This Inner Loop Header: Depth=1
	ldr	s0, [x2, #4]
	fneg	s2, s0
	mov.16b	v1, v2
	mov.s	v1[1], v0[0]
	mov.s	v1[2], v2[0]
	mov.s	v1[3], v0[0]
	ldr	d3, [x2]
	ldr	d0, [x0]
	mov	s2, v0[1]
	fneg	s4, s2
	mov.16b	v2, v4
	mov.s	v2[1], v0[1]
	mov.s	v2[2], v4[0]
	mov.s	v2[3], v0[1]
	ldp	q5, q4, [x12, #-32]
	ldp	q7, q6, [x12, #-64]
	ldp	q16, q17, [x10, #-64]
	ldp	q18, q19, [x10, #-32]
	rev64.4s	v20, v19
	rev64.4s	v21, v18
	rev64.4s	v22, v17
	rev64.4s	v23, v16
	fmul.4s	v19, v19, v3[0]
	fmul.4s	v18, v18, v3[0]
	fmul.4s	v17, v17, v3[0]
	fmul.4s	v16, v16, v3[0]
	fmla.4s	v16, v23, v1
	fmla.4s	v17, v22, v1
	fmla.4s	v18, v21, v1
	fmla.4s	v19, v20, v1
	rev64.4s	v20, v7
	rev64.4s	v21, v6
	rev64.4s	v22, v5
	rev64.4s	v23, v4
	fmla.4s	v19, v23, v2
	fmla.4s	v18, v22, v2
	fmla.4s	v17, v21, v2
	fmla.4s	v16, v20, v2
	fmla.4s	v16, v7, v0[0]
	fmla.4s	v17, v6, v0[0]
	fmla.4s	v18, v5, v0[0]
	fmla.4s	v19, v4, v0[0]
	stp	q18, q19, [x10, #-32]
	stp	q16, q17, [x10, #-64]
	ldp	q4, q5, [x12, #32]
	ldp	q6, q7, [x12], #128
	ldp	q17, q16, [x10]
	ldp	q19, q18, [x10, #32]
	rev64.4s	v20, v19
	rev64.4s	v21, v18
	rev64.4s	v22, v17
	rev64.4s	v23, v16
	fmul.4s	v19, v19, v3[0]
	fmul.4s	v18, v18, v3[0]
	fmul.4s	v17, v17, v3[0]
	fmul.4s	v3, v16, v3[0]
	fmla.4s	v3, v23, v1
	fmla.4s	v17, v22, v1
	fmla.4s	v18, v21, v1
	fmla.4s	v19, v20, v1
	rev64.4s	v1, v7
	rev64.4s	v16, v6
	rev64.4s	v20, v5
	rev64.4s	v21, v4
	fmla.4s	v19, v21, v2
	fmla.4s	v18, v20, v2
	fmla.4s	v17, v16, v2
	fmla.4s	v3, v1, v2
	fmla.4s	v3, v7, v0[0]
	fmla.4s	v17, v6, v0[0]
	fmla.4s	v18, v5, v0[0]
	fmla.4s	v19, v4, v0[0]
	stp	q19, q18, [x10, #32]
	stp	q17, q3, [x10], #128
	add	x11, x11, #16
	cmp	x11, x4
	b.le	LBB0_4
; %bb.5:                                ; %L168.preheader.loopexit
	sub	x11, x11, #15
LBB0_6:                                 ; %L168.preheader
	add	x10, x11, #7
	cmp	x10, x4
	b.le	LBB0_8
; %bb.7:
	mov	x10, x11
	b	LBB0_10
LBB0_8:                                 ; %L173.lr.ph
	ldr	s1, [x2, #4]
	fneg	s2, s1
	mov.16b	v0, v2
	mov.s	v0[1], v1[0]
	mov.s	v0[2], v2[0]
	mov.s	v0[3], v1[0]
	ldr	d1, [x2]
	ldr	d2, [x0]
	mov	s3, v2[1]
	fneg	s4, s3
	mov.16b	v3, v4
	mov.s	v3[1], v2[1]
	mov.s	v3[2], v4[0]
	mov.s	v3[3], v2[1]
	lsl	x10, x11, #3
	sub	x10, x10, #8
	add	x12, x8, x10
	add	x13, x9, x10
LBB0_9:                                 ; %L173
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q4, q5, [x13]
	ldp	q6, q7, [x13, #32]
	ldp	q17, q16, [x12, #32]
	ldp	q19, q18, [x12]
	rev64.4s	v20, v19
	rev64.4s	v21, v18
	rev64.4s	v22, v17
	rev64.4s	v23, v16
	fmul.4s	v19, v19, v1[0]
	fmul.4s	v18, v18, v1[0]
	fmul.4s	v17, v17, v1[0]
	fmul.4s	v16, v16, v1[0]
	fmla.4s	v16, v23, v0
	fmla.4s	v17, v22, v0
	fmla.4s	v18, v21, v0
	fmla.4s	v19, v20, v0
	rev64.4s	v20, v7
	rev64.4s	v21, v6
	rev64.4s	v22, v5
	rev64.4s	v23, v4
	fmla.4s	v19, v23, v3
	fmla.4s	v18, v22, v3
	fmla.4s	v17, v21, v3
	fmla.4s	v16, v20, v3
	fmla.4s	v16, v7, v2[0]
	fmla.4s	v17, v6, v2[0]
	fmla.4s	v18, v5, v2[0]
	fmla.4s	v19, v4, v2[0]
	stp	q19, q18, [x12]
	add	x10, x11, #8
	add	x14, x11, #15
	stp	q17, q16, [x12, #32]
	add	x12, x12, #64
	add	x13, x13, #64
	mov	x11, x10
	cmp	x14, x4
	b.le	LBB0_9
LBB0_10:                                ; %L303
	sub	x11, x4, x10
	add	x12, x11, #1
	cmp	x12, #4
	b.lt	LBB0_12
; %bb.11:                               ; %L307
	lsl	x12, x10, #3
	add	x13, x9, x12
	ldur	q0, [x13, #-8]
	ldur	q1, [x13, #8]
	add	x12, x8, x12
	ldur	q2, [x12, #8]
	ldr	s3, [x2, #4]
	fneg	s4, s3
	mov.16b	v5, v4
	mov.s	v5[1], v3[0]
	mov.s	v5[2], v4[0]
	ldur	q4, [x12, #-8]
	mov.s	v5[3], v3[0]
	rev64.4s	v3, v4
	rev64.4s	v6, v2
	ldr	d7, [x2]
	fmul.4s	v4, v4, v7[0]
	fmul.4s	v2, v2, v7[0]
	fmla.4s	v2, v6, v5
	fmla.4s	v4, v3, v5
	ldr	d3, [x0]
	mov	s5, v3[1]
	fneg	s5, s5
	mov.16b	v6, v5
	mov.s	v6[1], v3[1]
	mov.s	v6[2], v5[0]
	mov.s	v6[3], v3[1]
	rev64.4s	v5, v1
	rev64.4s	v7, v0
	fmla.4s	v4, v7, v6
	fmla.4s	v2, v5, v6
	fmla.4s	v2, v1, v3[0]
	fmla.4s	v4, v0, v3[0]
	stur	q4, [x12, #-8]
	stur	q2, [x12, #8]
	add	x10, x10, #4
	sub	x12, x11, #3
LBB0_12:                                ; %L396
	cmp	x12, #2
	b.lt	LBB0_14
; %bb.13:                               ; %L401
	lsl	x11, x10, #3
	add	x12, x9, x11
	add	x11, x8, x11
	ldur	q0, [x11, #-8]
	ldr	s1, [x2, #4]
	fneg	s2, s1
	mov.16b	v3, v2
	mov.s	v3[1], v1[0]
	mov.s	v3[2], v2[0]
	mov.s	v3[3], v1[0]
	rev64.4s	v1, v0
	ldr	d2, [x2]
	fmul.4s	v0, v0, v2[0]
	fmla.4s	v0, v1, v3
	ldr	d1, [x0]
	mov	s2, v1[1]
	fneg	s2, s2
	mov.16b	v3, v2
	mov.s	v3[1], v1[1]
	mov.s	v3[2], v2[0]
	mov.s	v3[3], v1[1]
	ldur	q2, [x12, #-8]
	rev64.4s	v4, v2
	fmla.4s	v0, v4, v3
	fmla.4s	v0, v2, v1[0]
	stur	q0, [x11, #-8]
	add	x10, x10, #2
LBB0_14:                                ; %L470
	mov	x11, #9223372036854775806       ; =0x7ffffffffffffffe
	sub	x12, x4, x10
	cmp	x12, x11
	b.hi	LBB0_16
; %bb.15:                               ; %L1185
	lsl	x10, x10, #3
	add	x9, x9, x10
	ldp	s0, s1, [x9, #-8]
	add	x8, x8, x10
	ldp	s2, s3, [x8, #-8]
	ldp	s4, s5, [x2]
	fmul	s6, s2, s4
	fmsub	s6, s5, s3, s6
	fmul	s3, s3, s4
	fmadd	s2, s5, s2, s3
	ldp	s4, s3, [x0]
	fmsub	s5, s3, s1, s6
	fmadd	s5, s4, s0, s5
	fmadd	s0, s3, s0, s2
	fmadd	s0, s4, s1, s0
	stp	s5, s0, [x8, #-8]
LBB0_16:                                ; %L1197
	mov	x0, x3
	ldp	x29, x30, [sp], #16             ; 16-byte Folded Reload
	ret
LBB0_17:                                ; %L4
Lloh0:
	adrp	x0, "l_jl_sym#axpby!#10786.jit"@PAGE
Lloh1:
	add	x0, x0, "l_jl_sym#axpby!#10786.jit"@PAGEOFF
	mov	x1, x4
	bl	_j_throw_vectorized_length_10785
	.loh AdrpAdd	Lloh0, Lloh1
                                        ; -- End function
.set "l_jl_sym#axpby!#10786.jit", 4340914552
.subsections_via_symbols
