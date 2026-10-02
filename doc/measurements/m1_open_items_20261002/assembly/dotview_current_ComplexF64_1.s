	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	_julia_vdot_6834                ; -- Begin function julia_vdot_6834
	.p2align	2
_julia_vdot_6834:                       ; @julia_vdot_6834
; Function Signature: vdot(Base.Val{8}, Base.Val{1}, InnerBLAS.UnitStride, InnerBLAS.ConjTrans, Base.SubArray{Base.Complex{Float64}, 1, Array{Base.Complex{Float64}, 1}, Tuple{Base.UnitRange{Int64}}, true}, Base.SubArray{Base.Complex{Float64}, 1, Array{Base.Complex{Float64}, 1}, Tuple{Base.UnitRange{Int64}}, true}, Int64)
; %bb.0:                                ; %top
	;DEBUG_VALUE: vdot:x <- [$x0+0]
	;DEBUG_VALUE: vdot:x <- [$x0+0]
	;DEBUG_VALUE: vdot:y <- [$x2+0]
	;DEBUG_VALUE: vdot:y <- [$x2+0]
	;DEBUG_VALUE: vdot:n <- $x4
	;DEBUG_VALUE: vdot:n <- $x4
	ldr	x9, [x1]
	ldr	x10, [x3]
	cmp	x4, #8
	b.ge	LBB0_2
; %bb.1:
	movi	v2.2d, #0000000000000000
	mov	w12, #1                         ; =0x1
	movi	v5.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v0.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	b	LBB0_5
LBB0_2:                                 ; %L76.lr.ph
	ldr	x12, [x0, #24]
	ldr	x11, [x2, #24]
	ldr	x13, [x9]
	movi	v0.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	ldr	x14, [x10]
	add	x11, x14, x11, lsl #4
	add	x13, x13, x12, lsl #4
	mov	w12, #8                         ; =0x8
	movi	v3.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
LBB0_3:                                 ; %L76
                                        ; =>This Inner Loop Header: Depth=1
	mov	x14, x13
	ld2	{ v16.2d, v17.2d }, [x14], #32
	ld2	{ v18.2d, v19.2d }, [x14]
	add	x14, x13, #64
	ld2	{ v20.2d, v21.2d }, [x14]
	add	x14, x13, #96
	ld2	{ v22.2d, v23.2d }, [x14]
	mov	x14, x11
	ld2	{ v24.2d, v25.2d }, [x14], #32
	ld2	{ v26.2d, v27.2d }, [x14]
	add	x14, x11, #64
	ld2	{ v28.2d, v29.2d }, [x14]
	add	x14, x11, #96
	ld2	{ v30.2d, v31.2d }, [x14]
	fmla	v1.2d, v26.2d, v18.2d
	fmla	v3.2d, v28.2d, v20.2d
	fmla	v4.2d, v30.2d, v22.2d
	fmla	v0.2d, v24.2d, v16.2d
	fmla	v0.2d, v25.2d, v17.2d
	fmla	v4.2d, v31.2d, v23.2d
	fmla	v3.2d, v29.2d, v21.2d
	fmla	v1.2d, v27.2d, v19.2d
	fmla	v5.2d, v27.2d, v18.2d
	fmla	v6.2d, v29.2d, v20.2d
	fmla	v7.2d, v31.2d, v22.2d
	fmla	v2.2d, v25.2d, v16.2d
	fmls	v2.2d, v24.2d, v17.2d
	fmls	v7.2d, v30.2d, v23.2d
	fmls	v6.2d, v28.2d, v21.2d
	fmls	v5.2d, v26.2d, v19.2d
	add	x12, x12, #8
	add	x11, x11, #128
	add	x13, x13, #128
	cmp	x12, x4
	b.le	LBB0_3
; %bb.4:                                ; %pass.loopexit
	sub	x12, x12, #7
LBB0_5:                                 ; %pass
	sub	x11, x4, x12
	add	x13, x11, #1
	add	x14, x11, #8
	cmp	x13, #0
	csinc	x11, x14, x11, lt
	and	x13, x11, #0xfffffffffffffff8
	movi	d17, #0000000000000000
	add	x11, x13, x12
	cmp	x11, x4
	movi	d16, #0000000000000000
	b.gt	LBB0_8
; %bb.6:                                ; %L297.lr.ph
	ldr	x14, [x0, #24]
	ldr	x9, [x9]
	ldr	x15, [x2, #24]
	ldr	x10, [x10]
	add	x14, x12, x14
	add	x14, x14, x13
	add	x9, x9, x14, lsl #4
	sub	x9, x9, #8
	add	x12, x12, x15
	add	x12, x12, x13
	add	x10, x10, x12, lsl #4
	sub	x10, x10, #8
LBB0_7:                                 ; %L297
                                        ; =>This Inner Loop Header: Depth=1
	ldp	d18, d19, [x9, #-8]
	ldp	d20, d21, [x10, #-8]
	fmadd	d17, d18, d20, d17
	fmadd	d17, d19, d21, d17
	fmadd	d16, d18, d21, d16
	fmsub	d16, d19, d20, d16
	add	x11, x11, #1
	add	x9, x9, #16
	add	x10, x10, #16
	cmp	x11, x4
	b.le	LBB0_7
LBB0_8:                                 ; %L299
	fadd	v2.2d, v2.2d, v6.2d
	fadd	v5.2d, v5.2d, v7.2d
	fadd	v2.2d, v2.2d, v5.2d
	faddp	d2, v2.2d
	fadd	v0.2d, v0.2d, v3.2d
	fadd	v1.2d, v1.2d, v4.2d
	fadd	v0.2d, v0.2d, v1.2d
	faddp	d0, v0.2d
	fadd	d0, d0, d17
	fadd	d1, d2, d16
	stp	d0, d1, [x8]
	ret
                                        ; -- End function
	.section	__DATA,__const
	.p2align	3, 0x0                          ; @"+Main.Base.Complex#6836"
"l_+Main.Base.Complex#6836":
	.quad	"l_+Main.Base.Complex#6836.jit"

.set "l_+Main.Base.Complex#6836.jit", 5139807984
.subsections_via_symbols
