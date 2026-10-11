	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	_julia_vdot_5456                ; -- Begin function julia_vdot_5456
	.p2align	2
_julia_vdot_5456:                       ; @julia_vdot_5456
; Function Signature: vdot(Base.Val{2}, Base.Val{2}, InnerBLAS.UnitStride, InnerBLAS.ConjTrans, Array{Base.Complex{Float64}, 1}, Array{Base.Complex{Float64}, 1}, Int64)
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
LBB0_1:                                 ; %L11
                                        ; =>This Inner Loop Header: Depth=1
	add	x11, x10, #4
	cmp	x11, x2
	b.gt	LBB0_3
; %bb.2:                                ; %guard_exit124
                                        ;   in Loop: Header=BB0_1 Depth=1
	ldr	x10, [x0]
	add	x10, x10, x9
	ld2	{ v4.2d, v5.2d }, [x10], #32
	ldr	x12, [x1]
	add	x12, x12, x9
	ld2	{ v6.2d, v7.2d }, [x12], #32
	fmla	v0.2d, v6.2d, v4.2d
	fmla	v0.2d, v7.2d, v5.2d
	ld2	{ v16.2d, v17.2d }, [x10]
	fmla	v2.2d, v7.2d, v4.2d
	fmls	v2.2d, v6.2d, v5.2d
	ld2	{ v4.2d, v5.2d }, [x12]
	fmla	v1.2d, v4.2d, v16.2d
	fmla	v1.2d, v5.2d, v17.2d
	fmla	v3.2d, v5.2d, v16.2d
	fmls	v3.2d, v4.2d, v17.2d
	add	x9, x9, #64
	mov	x10, x11
	b	LBB0_1
LBB0_3:                                 ; %L126
	add	x11, x10, #2
	cmp	x11, x2
	b.gt	LBB0_5
; %bb.4:                                ; %guard_pass178
	ldr	x11, [x0]
	add	x11, x11, x9
	ld2	{ v4.2d, v5.2d }, [x11]
	ldr	x11, [x1]
	add	x11, x11, x9
	ld2	{ v6.2d, v7.2d }, [x11]
	fmla	v0.2d, v6.2d, v4.2d
	fmla	v0.2d, v7.2d, v5.2d
	fmla	v2.2d, v7.2d, v4.2d
	fmls	v2.2d, v6.2d, v5.2d
LBB0_5:                                 ; %pass
	sub	x11, x2, x10
	cmp	x11, #0
	cinc	x11, x11, lt
	and	x12, x11, #0xfffffffffffffffe
	add	x10, x12, x10
	add	x10, x10, #1
	movi	d5, #0000000000000000
	movi	d4, #0000000000000000
	cmp	x10, x2
	b.gt	LBB0_8
; %bb.6:                                ; %L328.lr.ph
	asr	x11, x11, #1
	ldr	x12, [x0]
	ldr	x13, [x1]
	lsl	x14, x11, #5
	add	x11, x13, x9
	add	x11, x11, x14
	add	x11, x11, #8
	add	x9, x12, x9
	add	x9, x9, x14
	add	x9, x9, #8
LBB0_7:                                 ; %L328
                                        ; =>This Inner Loop Header: Depth=1
	ldp	d6, d7, [x9, #-8]
	ldp	d16, d17, [x11, #-8]
	fmadd	d5, d6, d16, d5
	fmadd	d5, d7, d17, d5
	fmadd	d4, d6, d17, d4
	fmsub	d4, d7, d16, d4
	add	x10, x10, #1
	add	x11, x11, #16
	add	x9, x9, #16
	cmp	x10, x2
	b.le	LBB0_7
LBB0_8:                                 ; %L330
	fadd	v2.2d, v2.2d, v3.2d
	faddp	d2, v2.2d
	fadd	v0.2d, v0.2d, v1.2d
	faddp	d0, v0.2d
	fadd	d0, d0, d5
	fadd	d1, d2, d4
	stp	d0, d1, [x8]
	ret
                                        ; -- End function
	.section	__DATA,__const
	.p2align	3, 0x0                          ; @"+Main.Base.Complex#5458"
"l_+Main.Base.Complex#5458":
	.quad	"l_+Main.Base.Complex#5458.jit"

.set "l_+Main.Base.Complex#5458.jit", 5131419376
.subsections_via_symbols
