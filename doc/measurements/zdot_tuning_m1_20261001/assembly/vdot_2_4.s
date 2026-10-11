	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	_julia_vdot_5586                ; -- Begin function julia_vdot_5586
	.p2align	2
_julia_vdot_5586:                       ; @julia_vdot_5586
; Function Signature: vdot(Base.Val{2}, Base.Val{4}, InnerBLAS.UnitStride, InnerBLAS.ConjTrans, Array{Base.Complex{Float64}, 1}, Array{Base.Complex{Float64}, 1}, Int64)
; %bb.0:                                ; %guard_exit189
	;DEBUG_VALUE: vdot:x <- [$x0+0]
	;DEBUG_VALUE: vdot:x <- [$x0+0]
	;DEBUG_VALUE: vdot:y <- [$x1+0]
	;DEBUG_VALUE: vdot:y <- [$x1+0]
	;DEBUG_VALUE: vdot:n <- $x2
	;DEBUG_VALUE: vdot:n <- $x2
	mov	x10, #0                         ; =0x0
	movi	v0.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	mov	w9, #64                         ; =0x40
	movi	v2.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
LBB0_1:                                 ; %L19
                                        ; =>This Inner Loop Header: Depth=1
	add	x11, x10, #8
	cmp	x11, x2
	b.gt	LBB0_3
; %bb.2:                                ; %guard_exit194
                                        ;   in Loop: Header=BB0_1 Depth=1
	ldr	x10, [x0]
	add	x10, x10, x9
	sub	x12, x10, #64
	ld2	{ v16.2d, v17.2d }, [x12]
	ldr	x12, [x1]
	add	x12, x12, x9
	sub	x13, x12, #64
	ld2	{ v18.2d, v19.2d }, [x13]
	fmla	v0.2d, v18.2d, v16.2d
	fmla	v0.2d, v19.2d, v17.2d
	fmla	v4.2d, v19.2d, v16.2d
	fmls	v4.2d, v18.2d, v17.2d
	sub	x13, x10, #32
	ld2	{ v16.2d, v17.2d }, [x13]
	sub	x13, x12, #32
	ld2	{ v18.2d, v19.2d }, [x13]
	fmla	v1.2d, v18.2d, v16.2d
	fmla	v1.2d, v19.2d, v17.2d
	fmla	v5.2d, v19.2d, v16.2d
	ld2	{ v20.2d, v21.2d }, [x10], #32
	fmls	v5.2d, v18.2d, v17.2d
	ld2	{ v16.2d, v17.2d }, [x12], #32
	fmla	v2.2d, v16.2d, v20.2d
	fmla	v2.2d, v17.2d, v21.2d
	ld2	{ v18.2d, v19.2d }, [x10]
	fmla	v6.2d, v17.2d, v20.2d
	fmls	v6.2d, v16.2d, v21.2d
	ld2	{ v16.2d, v17.2d }, [x12]
	fmla	v3.2d, v16.2d, v18.2d
	fmla	v3.2d, v17.2d, v19.2d
	fmla	v7.2d, v17.2d, v18.2d
	fmls	v7.2d, v16.2d, v19.2d
	add	x9, x9, #128
	mov	x10, x11
	b	LBB0_1
LBB0_3:                                 ; %L236
	add	x11, x10, #2
	cmp	x11, x2
	b.gt	LBB0_5
; %bb.4:                                ; %guard_pass288
	ldr	x11, [x0]
	add	x11, x11, x9
	sub	x11, x11, #64
	ld2	{ v16.2d, v17.2d }, [x11]
	ldr	x11, [x1]
	add	x11, x11, x9
	sub	x11, x11, #64
	ld2	{ v18.2d, v19.2d }, [x11]
	fmla	v0.2d, v18.2d, v16.2d
	fmla	v0.2d, v19.2d, v17.2d
	fmla	v4.2d, v19.2d, v16.2d
	fmls	v4.2d, v18.2d, v17.2d
LBB0_5:                                 ; %L278
	add	x11, x10, #4
	cmp	x11, x2
	b.gt	LBB0_7
; %bb.6:                                ; %guard_pass308
	ldr	x11, [x0]
	add	x11, x11, x9
	sub	x11, x11, #32
	ld2	{ v16.2d, v17.2d }, [x11]
	ldr	x11, [x1]
	add	x11, x11, x9
	sub	x11, x11, #32
	ld2	{ v18.2d, v19.2d }, [x11]
	fmla	v1.2d, v18.2d, v16.2d
	fmla	v1.2d, v19.2d, v17.2d
	fmla	v5.2d, v19.2d, v16.2d
	fmls	v5.2d, v18.2d, v17.2d
LBB0_7:                                 ; %L323
	add	x11, x10, #6
	cmp	x11, x2
	b.gt	LBB0_9
; %bb.8:                                ; %guard_pass328
	ldr	x11, [x0]
	add	x11, x11, x9
	ld2	{ v16.2d, v17.2d }, [x11]
	ldr	x11, [x1]
	add	x11, x11, x9
	ld2	{ v18.2d, v19.2d }, [x11]
	fmla	v2.2d, v18.2d, v16.2d
	fmla	v2.2d, v19.2d, v17.2d
	fmla	v6.2d, v19.2d, v16.2d
	fmls	v6.2d, v18.2d, v17.2d
LBB0_9:                                 ; %pass
	sub	x11, x2, x10
	cmp	x11, #0
	cinc	x11, x11, lt
	and	x12, x11, #0xfffffffffffffffe
	add	x10, x12, x10
	add	x10, x10, #1
	movi	d17, #0000000000000000
	movi	d16, #0000000000000000
	cmp	x10, x2
	b.gt	LBB0_12
; %bb.10:                               ; %L536.lr.ph
	asr	x11, x11, #1
	ldr	x12, [x0]
	ldr	x13, [x1]
	lsl	x14, x11, #5
	add	x11, x13, x9
	add	x11, x11, x14
	sub	x11, x11, #56
	add	x9, x12, x9
	add	x9, x9, x14
	sub	x9, x9, #56
LBB0_11:                                ; %L536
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
	b.le	LBB0_11
LBB0_12:                                ; %L538
	fadd	v4.2d, v4.2d, v5.2d
	fadd	v5.2d, v6.2d, v7.2d
	fadd	v4.2d, v4.2d, v5.2d
	faddp	d4, v4.2d
	fadd	v0.2d, v0.2d, v1.2d
	fadd	v1.2d, v2.2d, v3.2d
	fadd	v0.2d, v0.2d, v1.2d
	faddp	d0, v0.2d
	fadd	d0, d0, d17
	fadd	d1, d4, d16
	stp	d0, d1, [x8]
	ret
                                        ; -- End function
	.section	__DATA,__const
	.p2align	3, 0x0                          ; @"+Main.Base.Complex#5588"
"l_+Main.Base.Complex#5588":
	.quad	"l_+Main.Base.Complex#5588.jit"

.set "l_+Main.Base.Complex#5588.jit", 5131419376
.subsections_via_symbols
