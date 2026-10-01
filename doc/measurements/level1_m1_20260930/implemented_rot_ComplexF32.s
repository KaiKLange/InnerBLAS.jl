	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	"_julia_rot_kernel!_10850"      ; -- Begin function julia_rot_kernel!_10850
	.p2align	2
"_julia_rot_kernel!_10850":             ; @"julia_rot_kernel!_10850"
; Function Signature: rot_kernel!(InnerBLAS.Vectorized{8, 2}, InnerBLAS.UnitStride, Float32, Base.Complex{Float32}, Array{Base.Complex{Float32}, 1}, Array{Base.Complex{Float32}, 1}, Int64)
; %bb.0:                                ; %top
	;DEBUG_VALUE: rot_kernel!:c <- $s0
	;DEBUG_VALUE: rot_kernel!:s <- [$x0+0]
	;DEBUG_VALUE: rot_kernel!:s <- [$x0+0]
	;DEBUG_VALUE: rot_kernel!:x <- [$x1+0]
	;DEBUG_VALUE: rot_kernel!:x <- [$x1+0]
	;DEBUG_VALUE: rot_kernel!:y <- [$x2+0]
	;DEBUG_VALUE: rot_kernel!:y <- [$x2+0]
	;DEBUG_VALUE: rot_kernel!:n <- $x3
	;DEBUG_VALUE: rot_kernel!:n <- $x3
	stp	x29, x30, [sp, #-16]!           ; 16-byte Folded Spill
                                        ; kill: def $s0 killed $s0 def $q0
	;DEBUG_VALUE: rot_kernel!:c <- $s0
	mov	x8, #4611686018427387904        ; =0x4000000000000000
	cmp	x3, x8
	b.ge	LBB0_17
; %bb.1:                                ; %L6
	ldr	x9, [x1]
	ldr	x8, [x2]
	cmp	x3, #16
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
	ldp	s1, s3, [x0]
	fneg	s4, s3
	mov.16b	v2, v4
	mov.s	v2[1], v3[0]
	mov.s	v2[2], v4[0]
	mov.s	v2[3], v3[0]
	ldp	q4, q3, [x12, #-32]
	ldp	q6, q5, [x12, #-64]
	ldp	q16, q7, [x10, #-32]
	ldp	q18, q17, [x10, #-64]
	fmul.4s	v19, v6, v0[0]
	fmul.4s	v20, v5, v0[0]
	fmul.4s	v21, v4, v0[0]
	fmul.4s	v22, v3, v0[0]
	rev64.4s	v23, v18
	rev64.4s	v24, v17
	rev64.4s	v25, v16
	rev64.4s	v26, v7
	fmla.4s	v22, v26, v2
	fmla.4s	v21, v25, v2
	fmla.4s	v20, v24, v2
	fmla.4s	v19, v23, v2
	fmla.4s	v19, v18, v1[0]
	fmla.4s	v20, v17, v1[0]
	fmla.4s	v21, v16, v1[0]
	fmla.4s	v22, v7, v1[0]
	stp	q21, q22, [x12, #-32]
	stp	q19, q20, [x12, #-64]
	fmul.4s	v17, v17, v0[0]
	fmul.4s	v18, v18, v0[0]
	fmul.4s	v7, v7, v0[0]
	fmul.4s	v16, v16, v0[0]
	rev64.4s	v19, v5
	rev64.4s	v20, v6
	rev64.4s	v21, v3
	rev64.4s	v22, v4
	fmla.4s	v16, v22, v2
	fmla.4s	v7, v21, v2
	fmla.4s	v18, v20, v2
	fmla.4s	v17, v19, v2
	fmls.4s	v17, v5, v1[0]
	fmls.4s	v18, v6, v1[0]
	fmls.4s	v7, v3, v1[0]
	fmls.4s	v16, v4, v1[0]
	stp	q16, q7, [x10, #-32]
	stp	q18, q17, [x10, #-64]
	ldp	q3, q4, [x12]
	ldp	q6, q5, [x12, #32]
	ldp	q7, q16, [x10]
	ldp	q18, q17, [x10, #32]
	fmul.4s	v19, v6, v0[0]
	fmul.4s	v20, v4, v0[0]
	fmul.4s	v21, v3, v0[0]
	fmul.4s	v22, v5, v0[0]
	rev64.4s	v23, v18
	rev64.4s	v24, v16
	rev64.4s	v25, v7
	rev64.4s	v26, v17
	fmla.4s	v22, v26, v2
	fmla.4s	v21, v25, v2
	fmla.4s	v20, v24, v2
	fmla.4s	v19, v23, v2
	fmla.4s	v19, v18, v1[0]
	fmla.4s	v20, v16, v1[0]
	fmla.4s	v21, v7, v1[0]
	fmla.4s	v22, v17, v1[0]
	stp	q21, q20, [x12]
	stp	q19, q22, [x12, #32]
	fmul.4s	v16, v16, v0[0]
	fmul.4s	v7, v7, v0[0]
	fmul.4s	v17, v17, v0[0]
	fmul.4s	v18, v18, v0[0]
	rev64.4s	v19, v4
	rev64.4s	v20, v3
	rev64.4s	v21, v5
	rev64.4s	v22, v6
	fmla.4s	v18, v22, v2
	fmla.4s	v17, v21, v2
	fmla.4s	v7, v20, v2
	fmla.4s	v16, v19, v2
	fmls.4s	v16, v4, v1[0]
	fmls.4s	v7, v3, v1[0]
	fmls.4s	v17, v5, v1[0]
	fmls.4s	v18, v6, v1[0]
	stp	q18, q17, [x10, #32]
	stp	q7, q16, [x10], #128
	add	x11, x11, #16
	add	x12, x12, #128
	cmp	x11, x3
	b.le	LBB0_4
; %bb.5:                                ; %L183.preheader.loopexit
	sub	x11, x11, #15
LBB0_6:                                 ; %L183.preheader
	add	x10, x11, #7
	cmp	x10, x3
	b.le	LBB0_8
; %bb.7:
	mov	x10, x11
	b	LBB0_10
LBB0_8:                                 ; %L188.lr.ph
	ldr	s2, [x0, #4]
	fneg	s3, s2
	mov.16b	v1, v3
	mov.s	v1[1], v2[0]
	mov.s	v1[2], v3[0]
	mov.s	v1[3], v2[0]
	ldr	s2, [x0]
	fneg	s3, s2
	lsl	x10, x11, #3
	sub	x10, x10, #8
	add	x12, x8, x10
	add	x13, x9, x10
LBB0_9:                                 ; %L188
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q4, q5, [x13]
	ldp	q6, q7, [x13, #32]
	ldp	q16, q17, [x12]
	ldp	q18, q19, [x12, #32]
	fmul.4s	v20, v7, v0[0]
	fmul.4s	v21, v6, v0[0]
	fmul.4s	v22, v5, v0[0]
	fmul.4s	v23, v4, v0[0]
	rev64.4s	v24, v19
	rev64.4s	v25, v18
	rev64.4s	v26, v17
	rev64.4s	v27, v16
	fmla.4s	v23, v27, v1
	fmla.4s	v22, v26, v1
	fmla.4s	v21, v25, v1
	fmla.4s	v20, v24, v1
	fmla.4s	v20, v19, v2[0]
	fmla.4s	v21, v18, v2[0]
	fmla.4s	v22, v17, v2[0]
	fmla.4s	v23, v16, v2[0]
	stp	q23, q22, [x13]
	stp	q21, q20, [x13, #32]
	fmul.4s	v17, v17, v0[0]
	fmul.4s	v16, v16, v0[0]
	fmul.4s	v19, v19, v0[0]
	fmul.4s	v18, v18, v0[0]
	rev64.4s	v20, v5
	rev64.4s	v21, v4
	rev64.4s	v22, v7
	rev64.4s	v23, v6
	fmla.4s	v18, v23, v1
	fmla.4s	v19, v22, v1
	fmla.4s	v16, v21, v1
	fmla.4s	v17, v20, v1
	fmla.4s	v17, v5, v3[0]
	fmla.4s	v16, v4, v3[0]
	fmla.4s	v19, v7, v3[0]
	fmla.4s	v18, v6, v3[0]
	stp	q18, q19, [x12, #32]
	add	x10, x11, #8
	add	x14, x11, #15
	stp	q16, q17, [x12], #64
	add	x13, x13, #64
	mov	x11, x10
	cmp	x14, x3
	b.le	LBB0_9
LBB0_10:                                ; %L333
	sub	x11, x3, x10
	add	x12, x11, #1
	cmp	x12, #4
	b.lt	LBB0_12
; %bb.11:                               ; %L337
	lsl	x12, x10, #3
	add	x13, x9, x12
	ldur	q1, [x13, #-8]
	ldur	q2, [x13, #8]
	add	x12, x8, x12
	ldur	q3, [x12, #-8]
	ldur	q4, [x12, #8]
	fmul.4s	v5, v2, v0[0]
	fmul.4s	v6, v1, v0[0]
	ldp	s7, s16, [x0]
	fneg	s17, s16
	mov.16b	v18, v17
	mov.s	v18[1], v16[0]
	mov.s	v18[2], v17[0]
	mov.s	v18[3], v16[0]
	rev64.4s	v16, v4
	rev64.4s	v17, v3
	fmla.4s	v6, v17, v18
	fmla.4s	v5, v16, v18
	fmla.4s	v5, v4, v7[0]
	fmla.4s	v6, v3, v7[0]
	stur	q6, [x13, #-8]
	stur	q5, [x13, #8]
	fmul.4s	v3, v3, v0[0]
	fmul.4s	v4, v4, v0[0]
	rev64.4s	v5, v1
	rev64.4s	v6, v2
	fmla.4s	v4, v6, v18
	fmla.4s	v3, v5, v18
	fmls.4s	v3, v1, v7[0]
	fmls.4s	v4, v2, v7[0]
	stur	q4, [x12, #8]
	stur	q3, [x12, #-8]
	add	x10, x10, #4
	sub	x12, x11, #3
LBB0_12:                                ; %L441
	cmp	x12, #2
	b.lt	LBB0_14
; %bb.13:                               ; %L446
	lsl	x11, x10, #3
	add	x12, x9, x11
	ldur	q1, [x12, #-8]
	add	x11, x8, x11
	ldur	q2, [x11, #-8]
	fmul.4s	v3, v1, v0[0]
	ldp	s4, s5, [x0]
	fneg	s6, s5
	mov.16b	v7, v6
	mov.s	v7[1], v5[0]
	mov.s	v7[2], v6[0]
	mov.s	v7[3], v5[0]
	rev64.4s	v5, v2
	fmla.4s	v3, v5, v7
	fmla.4s	v3, v2, v4[0]
	stur	q3, [x12, #-8]
	fmul.4s	v2, v2, v0[0]
	rev64.4s	v3, v1
	fmla.4s	v2, v3, v7
	fmls.4s	v2, v1, v4[0]
	stur	q2, [x11, #-8]
	add	x10, x10, #2
LBB0_14:                                ; %L530
	mov	x11, #9223372036854775806       ; =0x7ffffffffffffffe
	sub	x12, x3, x10
	cmp	x12, x11
	b.hi	LBB0_16
; %bb.15:                               ; %L1488
	lsl	x10, x10, #3
	add	x9, x9, x10
	ldp	s1, s2, [x9, #-8]
	add	x8, x8, x10
	ldp	s3, s4, [x8, #-8]
	fmul	s5, s2, s0
	fmul	s6, s1, s0
	ldp	s16, s7, [x0]
	fmsub	s6, s7, s4, s6
	fmadd	s6, s16, s3, s6
	fmadd	s5, s7, s3, s5
	fmadd	s5, s16, s4, s5
	stur	s6, [x9, #-8]
	stur	s5, [x9, #-4]
	fmul	s4, s4, s0
	fmul	s0, s3, s0
	fmsub	s0, s7, s2, s0
	fmsub	s0, s16, s1, s0
	fmadd	s1, s7, s1, s4
	fmsub	s1, s16, s2, s1
	stur	s0, [x8, #-8]
	stur	s1, [x8, #-4]
LBB0_16:                                ; %L1501
	ldp	x29, x30, [sp], #16             ; 16-byte Folded Reload
	ret
LBB0_17:                                ; %L4
Lloh0:
	adrp	x0, "l_jl_sym#rot!#10901.jit"@PAGE
Lloh1:
	add	x0, x0, "l_jl_sym#rot!#10901.jit"@PAGEOFF
	mov	x1, x3
	bl	_j_throw_vectorized_length_10900
	.loh AdrpAdd	Lloh0, Lloh1
                                        ; -- End function
.set "l_jl_sym#rot!#10901.jit", 4340915192
.subsections_via_symbols
