	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	_julia_vdot_6574                ; -- Begin function julia_vdot_6574
	.p2align	2
_julia_vdot_6574:                       ; @julia_vdot_6574
; Function Signature: vdot(Base.Val{8}, Base.Val{1}, Historical.InnerBLAS.UnitStride, Historical.InnerBLAS.ConjTrans, Base.SubArray{Base.Complex{Float64}, 1, Array{Base.Complex{Float64}, 1}, Tuple{Base.UnitRange{Int64}}, true}, Base.SubArray{Base.Complex{Float64}, 1, Array{Base.Complex{Float64}, 1}, Tuple{Base.UnitRange{Int64}}, true}, Int64)
; %bb.0:                                ; %guard_exit102
	;DEBUG_VALUE: vdot:x <- [$x0+0]
	;DEBUG_VALUE: vdot:x <- [$x0+0]
	;DEBUG_VALUE: vdot:y <- [$x2+0]
	;DEBUG_VALUE: vdot:y <- [$x2+0]
	;DEBUG_VALUE: vdot:n <- $x4
	;DEBUG_VALUE: vdot:n <- $x4
	mov	x14, #0                         ; =0x0
	ldr	x9, [x1]
	ldr	x10, [x3]
	ldr	x11, [x0, #24]
	movi	v0.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	ldr	x13, [x2, #24]
	lsl	x12, x11, #4
	lsl	x11, x13, #4
	movi	v2.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
LBB0_1:                                 ; %L7
                                        ; =>This Inner Loop Header: Depth=1
	add	x13, x14, #8
	cmp	x13, x4
	b.gt	LBB0_3
; %bb.2:                                ; %guard_exit107
                                        ;   in Loop: Header=BB0_1 Depth=1
	ldr	x14, [x9]
	add	x14, x14, x12
	mov	x15, x14
	ld2	{ v16.2d, v17.2d }, [x15], #32
	ld2	{ v18.2d, v19.2d }, [x15]
	add	x15, x14, #64
	add	x14, x14, #96
	ld2	{ v20.2d, v21.2d }, [x15]
	ld2	{ v22.2d, v23.2d }, [x14]
	ldr	x14, [x10]
	add	x14, x14, x11
	mov	x15, x14
	ld2	{ v24.2d, v25.2d }, [x15], #32
	ld2	{ v26.2d, v27.2d }, [x15]
	add	x15, x14, #64
	ld2	{ v28.2d, v29.2d }, [x15]
	add	x14, x14, #96
	ld2	{ v30.2d, v31.2d }, [x14]
	fmla	v1.2d, v26.2d, v18.2d
	fmla	v2.2d, v28.2d, v20.2d
	fmla	v3.2d, v30.2d, v22.2d
	fmla	v0.2d, v24.2d, v16.2d
	fmla	v0.2d, v25.2d, v17.2d
	fmla	v3.2d, v31.2d, v23.2d
	fmla	v2.2d, v29.2d, v21.2d
	fmla	v1.2d, v27.2d, v19.2d
	fmla	v5.2d, v27.2d, v18.2d
	fmla	v6.2d, v29.2d, v20.2d
	fmla	v7.2d, v31.2d, v22.2d
	fmla	v4.2d, v25.2d, v16.2d
	fmls	v4.2d, v24.2d, v17.2d
	fmls	v7.2d, v30.2d, v23.2d
	fmls	v6.2d, v28.2d, v21.2d
	fmls	v5.2d, v26.2d, v19.2d
	add	x12, x12, #128
	add	x11, x11, #128
	mov	x14, x13
	b	LBB0_1
LBB0_3:                                 ; %pass
	sub	x13, x4, x14
	add	x15, x13, #7
	cmp	x13, #0
	csel	x15, x15, x13, lt
	and	x13, x15, #0xfffffffffffffff8
	add	x13, x13, x14
	add	x13, x13, #1
	movi	d17, #0000000000000000
	movi	d16, #0000000000000000
	cmp	x13, x4
	b.gt	LBB0_6
; %bb.4:                                ; %L298.lr.ph
	asr	x14, x15, #3
	ldr	x9, [x9]
	ldr	x10, [x10]
	lsl	x14, x14, #7
	add	x9, x9, x12
	add	x9, x9, x14
	add	x10, x10, x11
	add	x10, x10, x14
LBB0_5:                                 ; %L298
                                        ; =>This Inner Loop Header: Depth=1
	ldp	d18, d19, [x9], #16
	ldp	d20, d21, [x10], #16
	fmadd	d17, d18, d20, d17
	fmadd	d17, d19, d21, d17
	fmadd	d16, d18, d21, d16
	fmsub	d16, d19, d20, d16
	add	x13, x13, #1
	cmp	x13, x4
	b.le	LBB0_5
LBB0_6:                                 ; %L300
	fadd	v4.2d, v4.2d, v6.2d
	fadd	v5.2d, v5.2d, v7.2d
	fadd	v4.2d, v4.2d, v5.2d
	faddp	d4, v4.2d
	fadd	v0.2d, v0.2d, v2.2d
	fadd	v1.2d, v1.2d, v3.2d
	fadd	v0.2d, v0.2d, v1.2d
	faddp	d0, v0.2d
	fadd	d0, d0, d17
	fadd	d1, d4, d16
	stp	d0, d1, [x8]
	ret
                                        ; -- End function
	.section	__DATA,__const
	.p2align	3, 0x0                          ; @"+Main.Base.Complex#6576"
"l_+Main.Base.Complex#6576":
	.quad	"l_+Main.Base.Complex#6576.jit"

.set "l_+Main.Base.Complex#6576.jit", 5408243440
.subsections_via_symbols
