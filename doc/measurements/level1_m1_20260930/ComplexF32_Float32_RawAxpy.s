	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	"_julia_axpy_kernel!_8911"      ; -- Begin function julia_axpy_kernel!_8911
	.p2align	2
"_julia_axpy_kernel!_8911":             ; @"julia_axpy_kernel!_8911"
; Function Signature: axpy_kernel!(RawAxpyPrototype.RawAxpy{16, 2}, InnerBLAS.UnitStride, Float32, Array{Base.Complex{Float32}, 1}, Array{Base.Complex{Float32}, 1}, Int64)
; %bb.0:                                ; %top
	;DEBUG_VALUE: axpy_kernel!:α <- $s0
	;DEBUG_VALUE: axpy_kernel!:x <- [$x0+0]
	;DEBUG_VALUE: axpy_kernel!:x <- [$x0+0]
	;DEBUG_VALUE: axpy_kernel!:y <- [$x1+0]
	;DEBUG_VALUE: axpy_kernel!:y <- [$x1+0]
	;DEBUG_VALUE: axpy_kernel!:n <- $x2
	;DEBUG_VALUE: axpy_kernel!:n <- $x2
	stp	x29, x30, [sp, #-16]!           ; 16-byte Folded Spill
                                        ; kill: def $s0 killed $s0 def $q0
	;DEBUG_VALUE: axpy_kernel!:α <- $s0
	mov	x8, #4611686018427387904        ; =0x4000000000000000
	cmp	x2, x8
	b.ge	LBB0_19
; %bb.1:                                ; %L6
	ldr	x8, [x0]
	ldr	x9, [x1]
	cmp	x2, #32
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
	ldp	q2, q1, [x12, #-64]
	ldp	q4, q3, [x12, #-96]
	ldp	q6, q5, [x12, #-128]
	ldp	q16, q7, [x12, #-32]
	ldp	q18, q17, [x10, #-64]
	ldp	q20, q19, [x10, #-96]
	ldp	q22, q21, [x10, #-128]
	ldp	q24, q23, [x10, #-32]
	fmla.4s	v24, v16, v0[0]
	fmla.4s	v22, v6, v0[0]
	fmla.4s	v21, v5, v0[0]
	fmla.4s	v20, v4, v0[0]
	fmla.4s	v19, v3, v0[0]
	fmla.4s	v18, v2, v0[0]
	fmla.4s	v17, v1, v0[0]
	fmla.4s	v23, v7, v0[0]
	stp	q18, q17, [x10, #-64]
	stp	q20, q19, [x10, #-96]
	stp	q22, q21, [x10, #-128]
	stp	q24, q23, [x10, #-32]
	ldp	q2, q1, [x12, #96]
	ldp	q4, q3, [x12, #64]
	ldp	q6, q5, [x12]
	ldp	q7, q16, [x12, #32]
	ldp	q18, q17, [x10, #96]
	ldp	q20, q19, [x10, #64]
	ldp	q22, q21, [x10]
	ldp	q23, q24, [x10, #32]
	fmla.4s	v24, v16, v0[0]
	fmla.4s	v22, v6, v0[0]
	fmla.4s	v21, v5, v0[0]
	fmla.4s	v23, v7, v0[0]
	fmla.4s	v20, v4, v0[0]
	fmla.4s	v19, v3, v0[0]
	fmla.4s	v18, v2, v0[0]
	fmla.4s	v17, v1, v0[0]
	stp	q18, q17, [x10, #96]
	stp	q20, q19, [x10, #64]
	stp	q22, q21, [x10]
	add	x11, x11, #32
	stp	q23, q24, [x10, #32]
	add	x10, x10, #256
	add	x12, x12, #256
	cmp	x11, x2
	b.le	LBB0_4
; %bb.5:                                ; %L66.preheader.loopexit
	sub	x11, x11, #31
LBB0_6:                                 ; %L66.preheader
	add	x10, x11, #15
	cmp	x10, x2
	b.le	LBB0_8
; %bb.7:
	mov	x10, x11
	b	LBB0_10
LBB0_8:                                 ; %L71.lr.ph
	lsl	x10, x11, #3
	sub	x10, x10, #8
	add	x12, x9, x10
	add	x13, x8, x10
LBB0_9:                                 ; %L71
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q2, q1, [x13, #64]
	ldp	q4, q3, [x13, #32]
	ldp	q6, q5, [x13]
	ldp	q16, q7, [x13, #96]
	ldp	q18, q17, [x12, #64]
	ldp	q20, q19, [x12, #32]
	ldp	q22, q21, [x12]
	ldp	q24, q23, [x12, #96]
	fmla.4s	v24, v16, v0[0]
	fmla.4s	v22, v6, v0[0]
	fmla.4s	v21, v5, v0[0]
	fmla.4s	v20, v4, v0[0]
	fmla.4s	v19, v3, v0[0]
	fmla.4s	v18, v2, v0[0]
	fmla.4s	v17, v1, v0[0]
	fmla.4s	v23, v7, v0[0]
	stp	q18, q17, [x12, #64]
	stp	q20, q19, [x12, #32]
	add	x10, x11, #16
	add	x14, x11, #31
	stp	q22, q21, [x12]
	stp	q24, q23, [x12, #96]
	add	x12, x12, #128
	add	x13, x13, #128
	mov	x11, x10
	cmp	x14, x2
	b.le	LBB0_9
LBB0_10:                                ; %L99
	sub	x11, x2, x10
	add	x12, x11, #1
	cmp	x12, #8
	b.ge	LBB0_17
; %bb.11:                               ; %L130
	cmp	x12, #4
	b.ge	LBB0_18
LBB0_12:                                ; %L162
	cmp	x12, #2
	b.lt	LBB0_14
LBB0_13:                                ; %L167
	lsl	x11, x10, #3
	add	x12, x8, x11
	ldur	q1, [x12, #-8]
	add	x11, x9, x11
	ldur	q2, [x11, #-8]
	fmla.4s	v2, v1, v0[0]
	stur	q2, [x11, #-8]
	add	x10, x10, #2
LBB0_14:                                ; %L194
	mov	x11, #9223372036854775806       ; =0x7ffffffffffffffe
	sub	x12, x2, x10
	cmp	x12, x11
	b.hi	LBB0_16
; %bb.15:                               ; %L436
	lsl	x10, x10, #3
	add	x8, x8, x10
	add	x9, x9, x10
	ldur	d1, [x9, #-8]
	ldur	d2, [x8, #-8]
	fmla.2s	v1, v2, v0[0]
	stur	d1, [x9, #-8]
LBB0_16:                                ; %L449
	mov	x0, x1
	ldp	x29, x30, [sp], #16             ; 16-byte Folded Reload
	ret
LBB0_17:                                ; %L103
	lsl	x12, x10, #3
	add	x13, x8, x12
	ldur	q1, [x13, #24]
	ldur	q2, [x13, #40]
	ldur	q3, [x13, #-8]
	ldur	q4, [x13, #8]
	add	x12, x9, x12
	ldur	q5, [x12, #24]
	ldur	q6, [x12, #40]
	ldur	q7, [x12, #-8]
	ldur	q16, [x12, #8]
	fmla.4s	v16, v4, v0[0]
	fmla.4s	v7, v3, v0[0]
	fmla.4s	v6, v2, v0[0]
	fmla.4s	v5, v1, v0[0]
	stur	q5, [x12, #24]
	stur	q6, [x12, #40]
	stur	q7, [x12, #-8]
	stur	q16, [x12, #8]
	add	x10, x10, #8
	sub	x12, x11, #7
	cmp	x12, #4
	b.lt	LBB0_12
LBB0_18:                                ; %L135
	lsl	x11, x10, #3
	add	x12, x8, x11
	ldur	q1, [x12, #-8]
	ldur	q2, [x12, #8]
	add	x11, x9, x11
	ldur	q3, [x11, #-8]
	ldur	q4, [x11, #8]
	fmla.4s	v4, v2, v0[0]
	fmla.4s	v3, v1, v0[0]
	stur	q3, [x11, #-8]
	stur	q4, [x11, #8]
	sub	x11, x2, x10
	add	x10, x10, #4
	sub	x12, x11, #3
	cmp	x12, #2
	b.lt	LBB0_14
	b	LBB0_13
LBB0_19:                                ; %L4
Lloh0:
	adrp	x0, "l_jl_sym#axpy!#8934.jit"@PAGE
Lloh1:
	add	x0, x0, "l_jl_sym#axpy!#8934.jit"@PAGEOFF
	mov	x1, x2
	bl	_j_throw_vectorized_length_8933
	.loh AdrpAdd	Lloh0, Lloh1
                                        ; -- End function
.set "l_jl_sym#axpy!#8934.jit", 4310211016
.subsections_via_symbols
