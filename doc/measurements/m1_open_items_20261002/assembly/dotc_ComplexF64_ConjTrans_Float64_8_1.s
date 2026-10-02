	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	_julia_vdot_3897                ; -- Begin function julia_vdot_3897
	.p2align	2
_julia_vdot_3897:                       ; @julia_vdot_3897
; Function Signature: vdot(Base.Val{8}, Base.Val{1}, InnerBLAS.UnitStride, InnerBLAS.ConjTrans, Array{Base.Complex{Float64}, 1}, Array{Base.Complex{Float64}, 1}, Int64)
; %bb.0:                                ; %top
	;DEBUG_VALUE: vdot:x <- [$x0+0]
	;DEBUG_VALUE: vdot:x <- [$x0+0]
	;DEBUG_VALUE: vdot:y <- [$x1+0]
	;DEBUG_VALUE: vdot:y <- [$x1+0]
	;DEBUG_VALUE: vdot:n <- $x2
	;DEBUG_VALUE: vdot:n <- $x2
	cmp	x2, #8
	b.ge	LBB0_2
; %bb.1:
	movi	v2.2d, #0000000000000000
	mov	w10, #1                         ; =0x1
	movi	v5.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v0.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	b	LBB0_5
LBB0_2:                                 ; %L70.lr.ph
	ldr	x9, [x0]
	movi	v0.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	ldr	x11, [x1]
	mov	w10, #8                         ; =0x8
	movi	v3.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
LBB0_3:                                 ; %L70
                                        ; =>This Inner Loop Header: Depth=1
	mov	x12, x9
	ld2	{ v16.2d, v17.2d }, [x12], #32
	ld2	{ v18.2d, v19.2d }, [x12]
	add	x12, x9, #64
	ld2	{ v20.2d, v21.2d }, [x12]
	add	x12, x9, #96
	ld2	{ v22.2d, v23.2d }, [x12]
	mov	x12, x11
	ld2	{ v24.2d, v25.2d }, [x12], #32
	ld2	{ v26.2d, v27.2d }, [x12]
	add	x12, x11, #64
	ld2	{ v28.2d, v29.2d }, [x12]
	add	x12, x11, #96
	ld2	{ v30.2d, v31.2d }, [x12]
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
	add	x10, x10, #8
	add	x11, x11, #128
	add	x9, x9, #128
	cmp	x10, x2
	b.le	LBB0_3
; %bb.4:                                ; %pass.loopexit
	sub	x10, x10, #7
LBB0_5:                                 ; %pass
	sub	x9, x2, x10
	add	x11, x9, #1
	add	x12, x9, #8
	cmp	x11, #0
	csinc	x11, x12, x9, lt
	and	x9, x11, #0xfffffffffffffff8
	movi	d17, #0000000000000000
	add	x9, x9, x10
	cmp	x9, x2
	movi	d16, #0000000000000000
	b.gt	LBB0_8
; %bb.6:                                ; %L241.lr.ph
	asr	x11, x11, #3
	ldr	x12, [x0]
	ldr	x13, [x1]
	lsl	x11, x11, #7
	add	x10, x11, x10, lsl #4
	sub	x11, x10, #8
	add	x10, x12, x11
	add	x11, x13, x11
LBB0_7:                                 ; %L241
                                        ; =>This Inner Loop Header: Depth=1
	ldp	d18, d19, [x10, #-8]
	ldp	d20, d21, [x11, #-8]
	fmadd	d17, d18, d20, d17
	fmadd	d17, d19, d21, d17
	fmadd	d16, d18, d21, d16
	fmsub	d16, d19, d20, d16
	add	x9, x9, #1
	add	x10, x10, #16
	add	x11, x11, #16
	cmp	x9, x2
	b.le	LBB0_7
LBB0_8:                                 ; %L243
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
	.p2align	3, 0x0                          ; @"+Main.Base.Complex#3899"
"l_+Main.Base.Complex#3899":
	.quad	"l_+Main.Base.Complex#3899.jit"

.set "l_+Main.Base.Complex#3899.jit", 4752441072
.subsections_via_symbols
