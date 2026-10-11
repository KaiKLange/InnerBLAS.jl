	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	_julia_vdot_4460                ; -- Begin function julia_vdot_4460
	.p2align	2
_julia_vdot_4460:                       ; @julia_vdot_4460
; Function Signature: vdot(Base.Val{4}, Base.Val{1}, InnerBLAS.UnitStride, InnerBLAS.ConjTrans, Array{Base.Complex{Float64}, 1}, Array{Base.Complex{Float64}, 1}, Int64)
; %bb.0:                                ; %guard_exit86
	;DEBUG_VALUE: vdot:x <- [$x0+0]
	;DEBUG_VALUE: vdot:x <- [$x0+0]
	;DEBUG_VALUE: vdot:y <- [$x1+0]
	;DEBUG_VALUE: vdot:y <- [$x1+0]
	;DEBUG_VALUE: vdot:n <- $x2
	;DEBUG_VALUE: vdot:n <- $x2
	mov	x11, #0                         ; =0x0
	mov	x9, #0                          ; =0x0
	movi	v0.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
LBB0_1:                                 ; %L7
                                        ; =>This Inner Loop Header: Depth=1
	add	x10, x11, #4
	cmp	x10, x2
	b.gt	LBB0_3
; %bb.2:                                ; %guard_exit91
                                        ;   in Loop: Header=BB0_1 Depth=1
	ldr	x11, [x0]
	add	x11, x11, x9
	ld2	{ v4.2d, v5.2d }, [x11], #32
	ldr	x12, [x1]
	ld2	{ v6.2d, v7.2d }, [x11]
	add	x11, x12, x9
	ld2	{ v16.2d, v17.2d }, [x11], #32
	ld2	{ v18.2d, v19.2d }, [x11]
	fmla	v1.2d, v18.2d, v6.2d
	fmla	v0.2d, v16.2d, v4.2d
	fmla	v0.2d, v17.2d, v5.2d
	fmla	v1.2d, v19.2d, v7.2d
	fmla	v3.2d, v19.2d, v6.2d
	fmla	v2.2d, v17.2d, v4.2d
	fmls	v2.2d, v16.2d, v5.2d
	fmls	v3.2d, v18.2d, v7.2d
	add	x9, x9, #64
	mov	x11, x10
	b	LBB0_1
LBB0_3:                                 ; %pass
	sub	x10, x2, x11
	add	x12, x10, #3
	cmp	x10, #0
	csel	x12, x12, x10, lt
	and	x10, x12, #0xfffffffffffffffc
	add	x10, x10, x11
	add	x10, x10, #1
	movi	d5, #0000000000000000
	movi	d4, #0000000000000000
	cmp	x10, x2
	b.gt	LBB0_6
; %bb.4:                                ; %L234.lr.ph
	asr	x11, x12, #2
	ldr	x12, [x0]
	ldr	x13, [x1]
	lsl	x14, x11, #6
	add	x11, x13, x9
	add	x11, x11, x14
	add	x11, x11, #8
	add	x9, x12, x9
	add	x9, x9, x14
	add	x9, x9, #8
LBB0_5:                                 ; %L234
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
	b.le	LBB0_5
LBB0_6:                                 ; %L236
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
	.p2align	3, 0x0                          ; @"+Main.Base.Complex#4462"
"l_+Main.Base.Complex#4462":
	.quad	"l_+Main.Base.Complex#4462.jit"

.set "l_+Main.Base.Complex#4462.jit", 5131419376
.subsections_via_symbols
