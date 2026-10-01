	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	"_julia_axpy_kernel!_9125"      ; -- Begin function julia_axpy_kernel!_9125
	.p2align	2
"_julia_axpy_kernel!_9125":             ; @"julia_axpy_kernel!_9125"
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
	stp	x29, x30, [sp, #-16]!           ; 16-byte Folded Spill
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
	sub	x13, x12, #128
	ld2.2d	{ v4, v5 }, [x13]
	sub	x13, x12, #96
	ld2.2d	{ v2, v3 }, [x13]
	sub	x13, x12, #64
	ld2.2d	{ v6, v7 }, [x13]
	sub	x13, x12, #32
	ld2.2d	{ v16, v17 }, [x13]
	sub	x13, x10, #128
	ld2.2d	{ v18, v19 }, [x13]
	ldp	d0, d1, [x0]
	sub	x14, x10, #96
	ld2.2d	{ v20, v21 }, [x14]
	sub	x15, x10, #64
	ld2.2d	{ v22, v23 }, [x15]
	sub	x16, x10, #32
	ld2.2d	{ v24, v25 }, [x16]
	fmls.2d	v18, v5, v1[0]
	fmls.2d	v20, v3, v1[0]
	fmls.2d	v22, v7, v1[0]
	fmls.2d	v24, v17, v1[0]
	fmla.2d	v24, v16, v0[0]
	fmla.2d	v22, v6, v0[0]
	fmla.2d	v20, v2, v0[0]
	fmla.2d	v18, v4, v0[0]
	fmla.2d	v19, v4, v1[0]
	fmla.2d	v19, v5, v0[0]
	st2.2d	{ v18, v19 }, [x13]
	fmla.2d	v21, v2, v1[0]
	fmla.2d	v21, v3, v0[0]
	st2.2d	{ v20, v21 }, [x14]
	fmla.2d	v23, v6, v1[0]
	fmla.2d	v23, v7, v0[0]
	st2.2d	{ v22, v23 }, [x15]
	fmla.2d	v25, v16, v1[0]
	fmla.2d	v25, v17, v0[0]
	st2.2d	{ v24, v25 }, [x16]
	mov	x13, x12
	ld2.2d	{ v6, v7 }, [x13], #32
	ld2.2d	{ v2, v3 }, [x13]
	add	x13, x12, #64
	ld2.2d	{ v4, v5 }, [x13]
	add	x13, x12, #96
	ld2.2d	{ v16, v17 }, [x13]
	mov	x13, x10
	ld2.2d	{ v18, v19 }, [x13], #32
	ld2.2d	{ v20, v21 }, [x13]
	add	x14, x10, #64
	ld2.2d	{ v22, v23 }, [x14]
	add	x15, x10, #96
	ld2.2d	{ v24, v25 }, [x15]
	fmls.2d	v18, v7, v1[0]
	fmls.2d	v20, v3, v1[0]
	fmls.2d	v22, v5, v1[0]
	fmls.2d	v24, v17, v1[0]
	fmla.2d	v24, v16, v0[0]
	fmla.2d	v22, v4, v0[0]
	fmla.2d	v20, v2, v0[0]
	fmla.2d	v18, v6, v0[0]
	fmla.2d	v19, v6, v1[0]
	fmla.2d	v19, v7, v0[0]
	st2.2d	{ v18, v19 }, [x10]
	fmla.2d	v21, v2, v1[0]
	fmla.2d	v21, v3, v0[0]
	st2.2d	{ v20, v21 }, [x13]
	fmla.2d	v23, v4, v1[0]
	fmla.2d	v23, v5, v0[0]
	st2.2d	{ v22, v23 }, [x14]
	fmla.2d	v25, v16, v1[0]
	fmla.2d	v25, v17, v0[0]
	st2.2d	{ v24, v25 }, [x15]
	add	x11, x11, #16
	add	x10, x10, #256
	add	x12, x12, #256
	cmp	x11, x3
	b.le	LBB0_4
; %bb.5:                                ; %L78.preheader.loopexit
	sub	x11, x11, #15
LBB0_6:                                 ; %L78.preheader
	add	x10, x11, #7
	cmp	x10, x3
	b.le	LBB0_8
; %bb.7:
	mov	x10, x11
	b	LBB0_10
LBB0_8:                                 ; %L83.lr.ph
	ldp	d1, d0, [x0]
	dup.2d	v2, v0[0]
	fneg.2d	v2, v2
	lsl	x10, x11, #4
	sub	x10, x10, #16
	add	x12, x9, x10
	add	x13, x8, x10
LBB0_9:                                 ; %L83
                                        ; =>This Inner Loop Header: Depth=1
	mov	x10, x13
	ld2.2d	{ v16, v17 }, [x10], #32
	ld2.2d	{ v3, v4 }, [x10]
	add	x10, x13, #64
	ld2.2d	{ v5, v6 }, [x10]
	add	x10, x13, #96
	ld2.2d	{ v18, v19 }, [x10]
	mov	x10, x12
	ld2.2d	{ v20, v21 }, [x10], #32
	ld2.2d	{ v22, v23 }, [x10]
	add	x14, x12, #64
	ld2.2d	{ v24, v25 }, [x14]
	add	x15, x12, #96
	ld2.2d	{ v26, v27 }, [x15]
	fmla.2d	v20, v17, v2
	fmla.2d	v22, v4, v2
	fmla.2d	v24, v6, v2
	fmla.2d	v26, v19, v2
	fmla.2d	v26, v18, v1[0]
	fmla.2d	v24, v5, v1[0]
	fmla.2d	v22, v3, v1[0]
	fmla.2d	v20, v16, v1[0]
	fmla.2d	v21, v16, v0[0]
	fmla.2d	v21, v17, v1[0]
	st2.2d	{ v20, v21 }, [x12]
	fmla.2d	v23, v3, v0[0]
	fmla.2d	v23, v4, v1[0]
	st2.2d	{ v22, v23 }, [x10]
	fmla.2d	v25, v5, v0[0]
	fmla.2d	v25, v6, v1[0]
	st2.2d	{ v24, v25 }, [x14]
	fmla.2d	v27, v18, v0[0]
	fmla.2d	v27, v19, v1[0]
	st2.2d	{ v26, v27 }, [x15]
	add	x10, x11, #8
	add	x14, x11, #15
	add	x12, x12, #128
	add	x13, x13, #128
	mov	x11, x10
	cmp	x14, x3
	b.le	LBB0_9
LBB0_10:                                ; %L123
	sub	x11, x3, x10
	add	x12, x11, #1
	cmp	x12, #4
	b.lt	LBB0_12
; %bb.11:                               ; %L127
	lsl	x12, x10, #4
	add	x13, x8, x12
	sub	x14, x13, #16
	ld2.2d	{ v0, v1 }, [x14]
	add	x13, x13, #16
	ld2.2d	{ v2, v3 }, [x13]
	add	x12, x9, x12
	sub	x13, x12, #16
	ld2.2d	{ v4, v5 }, [x13]
	add	x12, x12, #16
	ld2.2d	{ v6, v7 }, [x12]
	ldp	d16, d17, [x0]
	fmls.2d	v4, v1, v17[0]
	fmls.2d	v6, v3, v17[0]
	fmla.2d	v6, v2, v16[0]
	fmla.2d	v7, v2, v17[0]
	fmla.2d	v7, v3, v16[0]
	fmla.2d	v4, v0, v16[0]
	fmla.2d	v5, v0, v17[0]
	fmla.2d	v5, v1, v16[0]
	st2.2d	{ v4, v5 }, [x13]
	st2.2d	{ v6, v7 }, [x12]
	add	x10, x10, #4
	sub	x12, x11, #3
LBB0_12:                                ; %L166
	cmp	x12, #2
	b.lt	LBB0_14
; %bb.13:                               ; %L171
	lsl	x11, x10, #4
	add	x12, x8, x11
	sub	x12, x12, #16
	ld2.2d	{ v0, v1 }, [x12]
	add	x11, x9, x11
	sub	x11, x11, #16
	ld2.2d	{ v2, v3 }, [x11]
	ldr	q4, [x0]
	mov.d	x12, v4[1]
	fmov	d5, x12
	fmls.2d	v2, v1, v5[0]
	fmla.2d	v2, v0, v4[0]
	fmla.2d	v3, v0, v5[0]
	fmla.2d	v3, v1, v4[0]
	st2.2d	{ v2, v3 }, [x11]
	add	x10, x10, #2
LBB0_14:                                ; %L210
	mov	x11, #9223372036854775806       ; =0x7ffffffffffffffe
	sub	x12, x3, x10
	cmp	x12, x11
	b.hi	LBB0_16
; %bb.15:                               ; %L251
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
LBB0_16:                                ; %L263
	mov	x0, x2
	ldp	x29, x30, [sp], #16             ; 16-byte Folded Reload
	ret
LBB0_17:                                ; %L4
Lloh0:
	adrp	x0, "l_jl_sym#axpy!#9173.jit"@PAGE
Lloh1:
	add	x0, x0, "l_jl_sym#axpy!#9173.jit"@PAGEOFF
	mov	x1, x3
	bl	_j_throw_vectorized_length_9172
	.loh AdrpAdd	Lloh0, Lloh1
                                        ; -- End function
.set "l_jl_sym#axpy!#9173.jit", 4310211016
.subsections_via_symbols
