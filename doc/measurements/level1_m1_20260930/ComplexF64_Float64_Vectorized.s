	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	"_julia_axpy_kernel!_9047"      ; -- Begin function julia_axpy_kernel!_9047
	.p2align	2
"_julia_axpy_kernel!_9047":             ; @"julia_axpy_kernel!_9047"
; Function Signature: axpy_kernel!(InnerBLAS.Vectorized{8, 2}, InnerBLAS.UnitStride, Float64, Array{Base.Complex{Float64}, 1}, Array{Base.Complex{Float64}, 1}, Int64)
; %bb.0:                                ; %top
	;DEBUG_VALUE: axpy_kernel!:α <- $d0
	;DEBUG_VALUE: axpy_kernel!:x <- [$x0+0]
	;DEBUG_VALUE: axpy_kernel!:x <- [$x0+0]
	;DEBUG_VALUE: axpy_kernel!:y <- [$x1+0]
	;DEBUG_VALUE: axpy_kernel!:y <- [$x1+0]
	;DEBUG_VALUE: axpy_kernel!:n <- $x2
	;DEBUG_VALUE: axpy_kernel!:n <- $x2
	stp	x29, x30, [sp, #-16]!           ; 16-byte Folded Spill
                                        ; kill: def $d0 killed $d0 def $q0
	;DEBUG_VALUE: axpy_kernel!:α <- $d0
	mov	x8, #4611686018427387904        ; =0x4000000000000000
	cmp	x2, x8
	b.ge	LBB0_17
; %bb.1:                                ; %L6
	ldr	x8, [x0]
	ldr	x9, [x1]
	cmp	x2, #16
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
	ld2.2d	{ v1, v2 }, [x13]
	sub	x13, x12, #96
	ld2.2d	{ v3, v4 }, [x13]
	sub	x13, x12, #64
	ld2.2d	{ v5, v6 }, [x13]
	sub	x13, x12, #32
	ld2.2d	{ v16, v17 }, [x13]
	sub	x13, x10, #128
	ld2.2d	{ v18, v19 }, [x13]
	sub	x14, x10, #96
	ld2.2d	{ v20, v21 }, [x14]
	sub	x15, x10, #64
	ld2.2d	{ v22, v23 }, [x15]
	sub	x16, x10, #32
	ld2.2d	{ v24, v25 }, [x16]
	fmla.2d	v18, v1, v0[0]
	fmla.2d	v19, v2, v0[0]
	st2.2d	{ v18, v19 }, [x13]
	fmla.2d	v20, v3, v0[0]
	fmla.2d	v21, v4, v0[0]
	st2.2d	{ v20, v21 }, [x14]
	fmla.2d	v22, v5, v0[0]
	fmla.2d	v23, v6, v0[0]
	st2.2d	{ v22, v23 }, [x15]
	fmla.2d	v24, v16, v0[0]
	fmla.2d	v25, v17, v0[0]
	st2.2d	{ v24, v25 }, [x16]
	mov	x13, x12
	ld2.2d	{ v1, v2 }, [x13], #32
	ld2.2d	{ v3, v4 }, [x13]
	add	x13, x12, #64
	ld2.2d	{ v5, v6 }, [x13]
	add	x13, x12, #96
	ld2.2d	{ v16, v17 }, [x13]
	mov	x13, x10
	ld2.2d	{ v18, v19 }, [x13], #32
	ld2.2d	{ v20, v21 }, [x13]
	add	x14, x10, #64
	ld2.2d	{ v22, v23 }, [x14]
	add	x15, x10, #96
	ld2.2d	{ v24, v25 }, [x15]
	fmla.2d	v18, v1, v0[0]
	fmla.2d	v19, v2, v0[0]
	st2.2d	{ v18, v19 }, [x10]
	fmla.2d	v20, v3, v0[0]
	fmla.2d	v21, v4, v0[0]
	st2.2d	{ v20, v21 }, [x13]
	fmla.2d	v22, v5, v0[0]
	fmla.2d	v23, v6, v0[0]
	st2.2d	{ v22, v23 }, [x14]
	fmla.2d	v24, v16, v0[0]
	fmla.2d	v25, v17, v0[0]
	st2.2d	{ v24, v25 }, [x15]
	add	x11, x11, #16
	add	x10, x10, #256
	add	x12, x12, #256
	cmp	x11, x2
	b.le	LBB0_4
; %bb.5:                                ; %L72.preheader.loopexit
	sub	x11, x11, #15
LBB0_6:                                 ; %L72.preheader
	add	x10, x11, #7
	cmp	x10, x2
	b.le	LBB0_8
; %bb.7:
	mov	x10, x11
	b	LBB0_10
LBB0_8:                                 ; %L77.lr.ph
	lsl	x10, x11, #4
	sub	x10, x10, #16
	add	x12, x9, x10
	add	x13, x8, x10
LBB0_9:                                 ; %L77
                                        ; =>This Inner Loop Header: Depth=1
	mov	x10, x13
	ld2.2d	{ v1, v2 }, [x10], #32
	ld2.2d	{ v3, v4 }, [x10]
	add	x10, x13, #64
	ld2.2d	{ v5, v6 }, [x10]
	add	x10, x13, #96
	ld2.2d	{ v16, v17 }, [x10]
	mov	x10, x12
	ld2.2d	{ v18, v19 }, [x10], #32
	ld2.2d	{ v20, v21 }, [x10]
	add	x14, x12, #64
	ld2.2d	{ v22, v23 }, [x14]
	add	x15, x12, #96
	ld2.2d	{ v24, v25 }, [x15]
	fmla.2d	v18, v1, v0[0]
	fmla.2d	v19, v2, v0[0]
	st2.2d	{ v18, v19 }, [x12]
	fmla.2d	v20, v3, v0[0]
	fmla.2d	v21, v4, v0[0]
	st2.2d	{ v20, v21 }, [x10]
	fmla.2d	v22, v5, v0[0]
	fmla.2d	v23, v6, v0[0]
	st2.2d	{ v22, v23 }, [x14]
	fmla.2d	v24, v16, v0[0]
	fmla.2d	v25, v17, v0[0]
	st2.2d	{ v24, v25 }, [x15]
	add	x10, x11, #8
	add	x14, x11, #15
	add	x12, x12, #128
	add	x13, x13, #128
	mov	x11, x10
	cmp	x14, x2
	b.le	LBB0_9
LBB0_10:                                ; %L111
	sub	x11, x2, x10
	add	x12, x11, #1
	cmp	x12, #4
	b.lt	LBB0_12
; %bb.11:                               ; %L115
	lsl	x12, x10, #4
	add	x13, x8, x12
	sub	x14, x13, #16
	ld2.2d	{ v1, v2 }, [x14]
	add	x13, x13, #16
	ld2.2d	{ v3, v4 }, [x13]
	add	x12, x9, x12
	sub	x13, x12, #16
	ld2.2d	{ v5, v6 }, [x13]
	add	x12, x12, #16
	ld2.2d	{ v16, v17 }, [x12]
	fmla.2d	v16, v3, v0[0]
	fmla.2d	v17, v4, v0[0]
	fmla.2d	v5, v1, v0[0]
	fmla.2d	v6, v2, v0[0]
	st2.2d	{ v5, v6 }, [x13]
	st2.2d	{ v16, v17 }, [x12]
	add	x10, x10, #4
	sub	x12, x11, #3
LBB0_12:                                ; %L148
	cmp	x12, #2
	b.lt	LBB0_14
; %bb.13:                               ; %L153
	lsl	x11, x10, #4
	add	x12, x8, x11
	sub	x12, x12, #16
	ld2.2d	{ v1, v2 }, [x12]
	add	x11, x9, x11
	sub	x11, x11, #16
	ld2.2d	{ v3, v4 }, [x11]
	fmla.2d	v3, v1, v0[0]
	fmla.2d	v4, v2, v0[0]
	st2.2d	{ v3, v4 }, [x11]
	add	x10, x10, #2
LBB0_14:                                ; %L186
	mov	x11, #9223372036854775806       ; =0x7ffffffffffffffe
	sub	x12, x2, x10
	cmp	x12, x11
	b.hi	LBB0_16
; %bb.15:                               ; %L210
	lsl	x10, x10, #4
	add	x8, x8, x10
	add	x9, x9, x10
	ldur	q1, [x9, #-16]
	ldur	q2, [x8, #-16]
	fmla.2d	v1, v2, v0[0]
	stur	q1, [x9, #-16]
LBB0_16:                                ; %L222
	mov	x0, x1
	ldp	x29, x30, [sp], #16             ; 16-byte Folded Reload
	ret
LBB0_17:                                ; %L4
Lloh0:
	adrp	x0, "l_jl_sym#axpy!#9087.jit"@PAGE
Lloh1:
	add	x0, x0, "l_jl_sym#axpy!#9087.jit"@PAGEOFF
	mov	x1, x2
	bl	_j_throw_vectorized_length_9086
	.loh AdrpAdd	Lloh0, Lloh1
                                        ; -- End function
.set "l_jl_sym#axpy!#9087.jit", 4310211016
.subsections_via_symbols
