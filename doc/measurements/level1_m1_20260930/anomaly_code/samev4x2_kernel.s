	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	"_julia_axpby_kernel!_6401"     ; -- Begin function julia_axpby_kernel!_6401
	.p2align	2
"_julia_axpby_kernel!_6401":            ; @"julia_axpby_kernel!_6401"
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
	sub	x13, x12, #64
	ld2	{ v4.2d, v5.2d }, [x13]
	ldp	d3, d2, [x2]
	sub	x13, x12, #32
	ld2	{ v6.2d, v7.2d }, [x13]
	sub	x13, x10, #64
	ld2	{ v16.2d, v17.2d }, [x13]
	ldp	d0, d1, [x0]
	sub	x14, x10, #32
	ld2	{ v18.2d, v19.2d }, [x14]
	fmul	v20.2d, v16.2d, v3.d[0]
	fmul	v22.2d, v18.2d, v3.d[0]
	fmls	v22.2d, v19.2d, v2.d[0]
	fmls	v20.2d, v17.2d, v2.d[0]
	fmul	v23.2d, v19.2d, v3.d[0]
	fmul	v21.2d, v17.2d, v3.d[0]
	fmla	v21.2d, v16.2d, v2.d[0]
	fmla	v23.2d, v18.2d, v2.d[0]
	fmls	v20.2d, v5.2d, v1.d[0]
	fmls	v22.2d, v7.2d, v1.d[0]
	fmla	v22.2d, v6.2d, v0.d[0]
	fmla	v20.2d, v4.2d, v0.d[0]
	fmla	v21.2d, v4.2d, v1.d[0]
	fmla	v21.2d, v5.2d, v0.d[0]
	st2	{ v20.2d, v21.2d }, [x13]
	fmla	v23.2d, v6.2d, v1.d[0]
	fmla	v23.2d, v7.2d, v0.d[0]
	st2	{ v22.2d, v23.2d }, [x14]
	mov	x13, x12
	ld2	{ v4.2d, v5.2d }, [x13], #32
	ld2	{ v6.2d, v7.2d }, [x13]
	mov	x13, x10
	ld2	{ v16.2d, v17.2d }, [x13], #32
	ld2	{ v18.2d, v19.2d }, [x13]
	fmul	v20.2d, v16.2d, v3.d[0]
	fmul	v22.2d, v18.2d, v3.d[0]
	fmls	v22.2d, v19.2d, v2.d[0]
	fmls	v20.2d, v17.2d, v2.d[0]
	fmul	v23.2d, v19.2d, v3.d[0]
	fmul	v21.2d, v17.2d, v3.d[0]
	fmla	v21.2d, v16.2d, v2.d[0]
	fmla	v23.2d, v18.2d, v2.d[0]
	fmls	v20.2d, v5.2d, v1.d[0]
	fmls	v22.2d, v7.2d, v1.d[0]
	fmla	v22.2d, v6.2d, v0.d[0]
	fmla	v20.2d, v4.2d, v0.d[0]
	fmla	v21.2d, v4.2d, v1.d[0]
	fmla	v21.2d, v5.2d, v0.d[0]
	st2	{ v20.2d, v21.2d }, [x10]
	fmla	v23.2d, v6.2d, v1.d[0]
	fmla	v23.2d, v7.2d, v0.d[0]
	st2	{ v22.2d, v23.2d }, [x13]
	add	x11, x11, #8
	add	x10, x10, #128
	add	x12, x12, #128
	cmp	x11, x4
	b.le	LBB0_4
; %bb.5:                                ; %L87.preheader.loopexit
	sub	x10, x11, #7
LBB0_6:                                 ; %L87.preheader
	add	x11, x10, #3
	cmp	x11, x4
	b.le	LBB0_8
; %bb.7:
	mov	x13, x10
	b	LBB0_10
LBB0_8:                                 ; %L92.lr.ph
	ldp	d0, d1, [x2]
	dup	v4.2d, v1.d[0]
	ldp	d2, d3, [x0]
	dup	v5.2d, v3.d[0]
	fneg	v4.2d, v4.2d
	fneg	v5.2d, v5.2d
	lsl	x11, x10, #4
	sub	x12, x11, #16
	add	x11, x8, x12
	add	x12, x9, x12
LBB0_9:                                 ; %L92
                                        ; =>This Inner Loop Header: Depth=1
	mov	x13, x12
	ld2	{ v6.2d, v7.2d }, [x13], #32
	ld2	{ v16.2d, v17.2d }, [x13]
	mov	x13, x11
	ld2	{ v18.2d, v19.2d }, [x13], #32
	ld2	{ v20.2d, v21.2d }, [x13]
	fmul	v22.2d, v18.2d, v0.d[0]
	fmul	v24.2d, v20.2d, v0.d[0]
	fmla	v24.2d, v21.2d, v4.2d
	fmla	v22.2d, v19.2d, v4.2d
	fmul	v25.2d, v21.2d, v0.d[0]
	fmul	v23.2d, v19.2d, v0.d[0]
	fmla	v23.2d, v18.2d, v1.d[0]
	fmla	v25.2d, v20.2d, v1.d[0]
	fmla	v22.2d, v7.2d, v5.2d
	fmla	v24.2d, v17.2d, v5.2d
	fmla	v24.2d, v16.2d, v2.d[0]
	fmla	v22.2d, v6.2d, v2.d[0]
	fmla	v23.2d, v6.2d, v3.d[0]
	fmla	v23.2d, v7.2d, v2.d[0]
	st2	{ v22.2d, v23.2d }, [x11]
	fmla	v25.2d, v16.2d, v3.d[0]
	fmla	v25.2d, v17.2d, v2.d[0]
	st2	{ v24.2d, v25.2d }, [x13]
	add	x13, x10, #4
	add	x14, x10, #7
	add	x11, x11, #64
	add	x12, x12, #64
	mov	x10, x13
	cmp	x14, x4
	b.le	LBB0_9
LBB0_10:                                ; %L141
	sub	x10, x4, x13
	add	x10, x10, #1
	cmp	x10, #2
	b.lt	LBB0_12
; %bb.11:                               ; %L145
	lsl	x10, x13, #4
	add	x11, x9, x10
	sub	x11, x11, #16
	ld2	{ v0.2d, v1.2d }, [x11]
	add	x10, x8, x10
	sub	x10, x10, #16
	ld2	{ v2.2d, v3.2d }, [x10]
	ldr	q4, [x2]
	mov	x11, v4.d[1]
	fmov	d5, x11
	fmul	v6.2d, v2.2d, v4.d[0]
	fmls	v6.2d, v3.2d, v5.d[0]
	fmul	v7.2d, v3.2d, v4.d[0]
	fmla	v7.2d, v2.2d, v5.d[0]
	ldr	q2, [x0]
	mov	x11, v2.d[1]
	fmov	d3, x11
	fmls	v6.2d, v1.2d, v3.d[0]
	fmla	v6.2d, v0.2d, v2.d[0]
	fmla	v7.2d, v0.2d, v3.d[0]
	fmla	v7.2d, v1.2d, v2.d[0]
	st2	{ v6.2d, v7.2d }, [x10]
	add	x13, x13, #2
LBB0_12:                                ; %L193
	mov	x10, #9223372036854775806       ; =0x7ffffffffffffffe
	sub	x11, x4, x13
	cmp	x11, x10
	b.hi	LBB0_14
; %bb.13:                               ; %L254
	lsl	x10, x13, #4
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
LBB0_14:                                ; %L265
	mov	x0, x3
	ldp	x29, x30, [sp], #16             ; 16-byte Folded Reload
	ret
LBB0_15:                                ; %L4
Lloh0:
	adrp	x0, "l_jl_sym#axpby!#6453.jit"@PAGE
Lloh1:
	add	x0, x0, "l_jl_sym#axpby!#6453.jit"@PAGEOFF
	mov	x1, x4
	bl	_j_throw_vectorized_length_6452
	.loh AdrpAdd	Lloh0, Lloh1
                                        ; -- End function
.set "l_jl_sym#axpby!#6453.jit", 4371192184
.subsections_via_symbols
