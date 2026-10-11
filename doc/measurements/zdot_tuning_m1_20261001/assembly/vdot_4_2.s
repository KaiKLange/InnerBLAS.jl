	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	_julia_vdot_4548                ; -- Begin function julia_vdot_4548
	.p2align	2
_julia_vdot_4548:                       ; @julia_vdot_4548
; Function Signature: vdot(Base.Val{4}, Base.Val{2}, InnerBLAS.UnitStride, InnerBLAS.ConjTrans, Array{Base.Complex{Float64}, 1}, Array{Base.Complex{Float64}, 1}, Int64)
; %bb.0:                                ; %guard_exit119
	;DEBUG_VALUE: vdot:x <- [$x0+0]
	;DEBUG_VALUE: vdot:x <- [$x0+0]
	;DEBUG_VALUE: vdot:y <- [$x1+0]
	;DEBUG_VALUE: vdot:y <- [$x1+0]
	;DEBUG_VALUE: vdot:n <- $x2
	;DEBUG_VALUE: vdot:n <- $x2
	mov	x10, #0                         ; =0x0
	mov	x9, #0                          ; =0x0
	movi	v0.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
LBB0_1:                                 ; %L11
                                        ; =>This Inner Loop Header: Depth=1
	add	x11, x10, #8
	cmp	x11, x2
	b.gt	LBB0_3
; %bb.2:                                ; %guard_exit124
                                        ;   in Loop: Header=BB0_1 Depth=1
	ldr	x10, [x0]
	add	x10, x10, x9
	mov	x12, x10
	ld2	{ v16.2d, v17.2d }, [x12], #32
	ldr	x13, [x1]
	ld2	{ v18.2d, v19.2d }, [x12]
	add	x12, x13, x9
	mov	x13, x12
	ld2	{ v20.2d, v21.2d }, [x13], #32
	add	x14, x10, #64
	add	x10, x10, #96
	ld2	{ v22.2d, v23.2d }, [x13]
	add	x13, x12, #64
	add	x12, x12, #96
	ld2	{ v24.2d, v25.2d }, [x14]
	fmla	v0.2d, v20.2d, v16.2d
	fmla	v0.2d, v21.2d, v17.2d
	ld2	{ v26.2d, v27.2d }, [x10]
	fmla	v4.2d, v21.2d, v16.2d
	fmls	v4.2d, v20.2d, v17.2d
	ld2	{ v16.2d, v17.2d }, [x13]
	fmla	v1.2d, v22.2d, v18.2d
	fmla	v1.2d, v23.2d, v19.2d
	ld2	{ v20.2d, v21.2d }, [x12]
	fmla	v5.2d, v23.2d, v18.2d
	fmls	v5.2d, v22.2d, v19.2d
	fmla	v2.2d, v16.2d, v24.2d
	fmla	v3.2d, v20.2d, v26.2d
	fmla	v3.2d, v21.2d, v27.2d
	fmla	v2.2d, v17.2d, v25.2d
	fmla	v6.2d, v17.2d, v24.2d
	fmla	v7.2d, v21.2d, v26.2d
	fmls	v7.2d, v20.2d, v27.2d
	fmls	v6.2d, v16.2d, v25.2d
	add	x9, x9, #128
	mov	x10, x11
	b	LBB0_1
LBB0_3:                                 ; %L126
	add	x11, x10, #4
	cmp	x11, x2
	b.gt	LBB0_5
; %bb.4:                                ; %guard_pass178
	ldr	x11, [x0]
	add	x11, x11, x9
	ld2	{ v16.2d, v17.2d }, [x11], #32
	ldr	x12, [x1]
	ld2	{ v18.2d, v19.2d }, [x11]
	add	x11, x12, x9
	ld2	{ v20.2d, v21.2d }, [x11], #32
	ld2	{ v22.2d, v23.2d }, [x11]
	fmla	v1.2d, v22.2d, v18.2d
	fmla	v0.2d, v20.2d, v16.2d
	fmla	v0.2d, v21.2d, v17.2d
	fmla	v1.2d, v23.2d, v19.2d
	fmla	v5.2d, v23.2d, v18.2d
	fmla	v4.2d, v21.2d, v16.2d
	fmls	v4.2d, v20.2d, v17.2d
	fmls	v5.2d, v22.2d, v19.2d
LBB0_5:                                 ; %pass
	sub	x11, x2, x10
	add	x12, x11, #3
	cmp	x11, #0
	csel	x11, x12, x11, lt
	and	x12, x11, #0xfffffffffffffffc
	add	x10, x12, x10
	add	x10, x10, #1
	movi	d17, #0000000000000000
	movi	d16, #0000000000000000
	cmp	x10, x2
	b.gt	LBB0_8
; %bb.6:                                ; %L336.lr.ph
	asr	x11, x11, #2
	ldr	x12, [x0]
	ldr	x13, [x1]
	lsl	x14, x11, #6
	add	x11, x13, x9
	add	x11, x11, x14
	add	x11, x11, #8
	add	x9, x12, x9
	add	x9, x9, x14
	add	x9, x9, #8
LBB0_7:                                 ; %L336
                                        ; =>This Inner Loop Header: Depth=1
	ldp	d18, d19, [x9, #-8]
	ldp	d20, d21, [x11, #-8]
	fmadd	d17, d18, d20, d17
	fmadd	d17, d19, d21, d17
	fmadd	d16, d18, d21, d16
	fmsub	d16, d19, d20, d16
	add	x10, x10, #1
	add	x11, x11, #16
	add	x9, x9, #16
	cmp	x10, x2
	b.le	LBB0_7
LBB0_8:                                 ; %L338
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
	.p2align	3, 0x0                          ; @"+Main.Base.Complex#4550"
"l_+Main.Base.Complex#4550":
	.quad	"l_+Main.Base.Complex#4550.jit"

.set "l_+Main.Base.Complex#4550.jit", 5131419376
.subsections_via_symbols
