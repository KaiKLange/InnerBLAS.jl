	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	_julia_vdot_5788                ; -- Begin function julia_vdot_5788
	.p2align	2
_julia_vdot_5788:                       ; @julia_vdot_5788
; Function Signature: vdot(Base.Val{2}, Base.Val{6}, InnerBLAS.UnitStride, InnerBLAS.ConjTrans, Array{Base.Complex{Float64}, 1}, Array{Base.Complex{Float64}, 1}, Int64)
; %bb.0:                                ; %guard_exit259
	;DEBUG_VALUE: vdot:x <- [$x0+0]
	;DEBUG_VALUE: vdot:x <- [$x0+0]
	;DEBUG_VALUE: vdot:y <- [$x1+0]
	;DEBUG_VALUE: vdot:y <- [$x1+0]
	;DEBUG_VALUE: vdot:n <- $x2
	;DEBUG_VALUE: vdot:n <- $x2
	mov	x10, #0                         ; =0x0
	movi	v0.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	mov	w9, #96                         ; =0x60
	movi	v6.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
LBB0_1:                                 ; %L27
                                        ; =>This Inner Loop Header: Depth=1
	add	x11, x10, #12
	cmp	x11, x2
	b.gt	LBB0_3
; %bb.2:                                ; %guard_exit264
                                        ;   in Loop: Header=BB0_1 Depth=1
	ldr	x10, [x0]
	add	x10, x10, x9
	sub	x12, x10, #96
	ld2	{ v20.2d, v21.2d }, [x12]
	ldr	x12, [x1]
	add	x12, x12, x9
	sub	x13, x12, #96
	ld2	{ v22.2d, v23.2d }, [x13]
	fmla	v0.2d, v22.2d, v20.2d
	fmla	v0.2d, v23.2d, v21.2d
	fmla	v6.2d, v23.2d, v20.2d
	fmls	v6.2d, v22.2d, v21.2d
	sub	x13, x10, #64
	ld2	{ v20.2d, v21.2d }, [x13]
	sub	x13, x12, #64
	ld2	{ v22.2d, v23.2d }, [x13]
	fmla	v1.2d, v22.2d, v20.2d
	fmla	v1.2d, v23.2d, v21.2d
	fmla	v7.2d, v23.2d, v20.2d
	sub	x13, x10, #32
	ld2	{ v24.2d, v25.2d }, [x13]
	fmls	v7.2d, v22.2d, v21.2d
	sub	x13, x12, #32
	ld2	{ v20.2d, v21.2d }, [x13]
	fmla	v2.2d, v20.2d, v24.2d
	fmla	v2.2d, v21.2d, v25.2d
	fmla	v16.2d, v21.2d, v24.2d
	fmls	v16.2d, v20.2d, v25.2d
	add	x13, x10, #64
	ld2	{ v20.2d, v21.2d }, [x10], #32
	add	x14, x12, #64
	ld2	{ v22.2d, v23.2d }, [x12], #32
	fmla	v3.2d, v22.2d, v20.2d
	fmla	v3.2d, v23.2d, v21.2d
	ld2	{ v24.2d, v25.2d }, [x10]
	fmla	v17.2d, v23.2d, v20.2d
	fmls	v17.2d, v22.2d, v21.2d
	ld2	{ v20.2d, v21.2d }, [x12]
	fmla	v4.2d, v20.2d, v24.2d
	fmla	v4.2d, v21.2d, v25.2d
	ld2	{ v22.2d, v23.2d }, [x13]
	fmla	v18.2d, v21.2d, v24.2d
	fmls	v18.2d, v20.2d, v25.2d
	ld2	{ v20.2d, v21.2d }, [x14]
	fmla	v5.2d, v20.2d, v22.2d
	fmla	v5.2d, v21.2d, v23.2d
	fmla	v19.2d, v21.2d, v22.2d
	fmls	v19.2d, v20.2d, v23.2d
	add	x9, x9, #192
	mov	x10, x11
	b	LBB0_1
LBB0_3:                                 ; %L346
	add	x11, x10, #2
	cmp	x11, x2
	b.gt	LBB0_5
; %bb.4:                                ; %guard_pass398
	ldr	x11, [x0]
	add	x11, x11, x9
	sub	x11, x11, #96
	ld2	{ v20.2d, v21.2d }, [x11]
	ldr	x11, [x1]
	add	x11, x11, x9
	sub	x11, x11, #96
	ld2	{ v22.2d, v23.2d }, [x11]
	fmla	v0.2d, v22.2d, v20.2d
	fmla	v0.2d, v23.2d, v21.2d
	fmla	v6.2d, v23.2d, v20.2d
	fmls	v6.2d, v22.2d, v21.2d
LBB0_5:                                 ; %L388
	add	x11, x10, #4
	cmp	x11, x2
	b.gt	LBB0_7
; %bb.6:                                ; %guard_pass418
	ldr	x11, [x0]
	add	x11, x11, x9
	sub	x11, x11, #64
	ld2	{ v20.2d, v21.2d }, [x11]
	ldr	x11, [x1]
	add	x11, x11, x9
	sub	x11, x11, #64
	ld2	{ v22.2d, v23.2d }, [x11]
	fmla	v1.2d, v22.2d, v20.2d
	fmla	v1.2d, v23.2d, v21.2d
	fmla	v7.2d, v23.2d, v20.2d
	fmls	v7.2d, v22.2d, v21.2d
LBB0_7:                                 ; %L433
	add	x11, x10, #6
	cmp	x11, x2
	b.gt	LBB0_9
; %bb.8:                                ; %guard_pass438
	ldr	x11, [x0]
	add	x11, x11, x9
	sub	x11, x11, #32
	ld2	{ v20.2d, v21.2d }, [x11]
	ldr	x11, [x1]
	add	x11, x11, x9
	sub	x11, x11, #32
	ld2	{ v22.2d, v23.2d }, [x11]
	fmla	v2.2d, v22.2d, v20.2d
	fmla	v2.2d, v23.2d, v21.2d
	fmla	v16.2d, v23.2d, v20.2d
	fmls	v16.2d, v22.2d, v21.2d
LBB0_9:                                 ; %L478
	add	x11, x10, #8
	cmp	x11, x2
	b.gt	LBB0_11
; %bb.10:                               ; %guard_pass458
	ldr	x11, [x0]
	add	x11, x11, x9
	ld2	{ v20.2d, v21.2d }, [x11]
	ldr	x11, [x1]
	add	x11, x11, x9
	ld2	{ v22.2d, v23.2d }, [x11]
	fmla	v3.2d, v22.2d, v20.2d
	fmla	v3.2d, v23.2d, v21.2d
	fmla	v17.2d, v23.2d, v20.2d
	fmls	v17.2d, v22.2d, v21.2d
LBB0_11:                                ; %L523
	add	x11, x10, #10
	cmp	x11, x2
	b.gt	LBB0_13
; %bb.12:                               ; %guard_pass478
	ldr	x11, [x0]
	add	x11, x11, x9
	add	x11, x11, #32
	ld2	{ v20.2d, v21.2d }, [x11]
	ldr	x11, [x1]
	add	x11, x11, x9
	add	x11, x11, #32
	ld2	{ v22.2d, v23.2d }, [x11]
	fmla	v4.2d, v22.2d, v20.2d
	fmla	v4.2d, v23.2d, v21.2d
	fmla	v18.2d, v23.2d, v20.2d
	fmls	v18.2d, v22.2d, v21.2d
LBB0_13:                                ; %pass
	sub	x11, x2, x10
	cmp	x11, #0
	cinc	x11, x11, lt
	and	x12, x11, #0xfffffffffffffffe
	add	x10, x12, x10
	add	x10, x10, #1
	movi	d21, #0000000000000000
	movi	d20, #0000000000000000
	cmp	x10, x2
	b.gt	LBB0_16
; %bb.14:                               ; %L744.lr.ph
	asr	x11, x11, #1
	ldr	x12, [x0]
	ldr	x13, [x1]
	lsl	x14, x11, #5
	add	x11, x13, x9
	add	x11, x11, x14
	sub	x11, x11, #88
	add	x9, x12, x9
	add	x9, x9, x14
	sub	x9, x9, #88
LBB0_15:                                ; %L744
                                        ; =>This Inner Loop Header: Depth=1
	ldp	d22, d23, [x9, #-8]
	ldp	d24, d25, [x11, #-8]
	fmadd	d21, d22, d24, d21
	fmadd	d21, d23, d25, d21
	fmadd	d20, d22, d25, d20
	fmsub	d20, d23, d24, d20
	add	x10, x10, #1
	add	x11, x11, #16
	add	x9, x9, #16
	cmp	x10, x2
	b.le	LBB0_15
LBB0_16:                                ; %L746
	fadd	v6.2d, v6.2d, v7.2d
	fadd	v6.2d, v6.2d, v16.2d
	fadd	v7.2d, v17.2d, v18.2d
	fadd	v7.2d, v7.2d, v19.2d
	fadd	v6.2d, v6.2d, v7.2d
	faddp	d6, v6.2d
	fadd	v0.2d, v0.2d, v1.2d
	fadd	v0.2d, v0.2d, v2.2d
	fadd	v1.2d, v3.2d, v4.2d
	fadd	v1.2d, v1.2d, v5.2d
	fadd	v0.2d, v0.2d, v1.2d
	faddp	d0, v0.2d
	fadd	d0, d0, d21
	fadd	d1, d6, d20
	stp	d0, d1, [x8]
	ret
                                        ; -- End function
	.section	__DATA,__const
	.p2align	3, 0x0                          ; @"+Main.Base.Complex#5790"
"l_+Main.Base.Complex#5790":
	.quad	"l_+Main.Base.Complex#5790.jit"

.set "l_+Main.Base.Complex#5790.jit", 5131419376
.subsections_via_symbols
