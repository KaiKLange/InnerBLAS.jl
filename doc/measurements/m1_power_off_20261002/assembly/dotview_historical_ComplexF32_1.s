	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	_julia_vdot_7046                ; -- Begin function julia_vdot_7046
	.p2align	2
_julia_vdot_7046:                       ; @julia_vdot_7046
; Function Signature: vdot(Base.Val{16}, Base.Val{1}, Historical.InnerBLAS.UnitStride, Historical.InnerBLAS.ConjTrans, Base.SubArray{Base.Complex{Float32}, 1, Array{Base.Complex{Float32}, 1}, Tuple{Base.UnitRange{Int64}}, true}, Base.SubArray{Base.Complex{Float32}, 1, Array{Base.Complex{Float32}, 1}, Tuple{Base.UnitRange{Int64}}, true}, Int64)
; %bb.0:                                ; %guard_exit196
	;DEBUG_VALUE: vdot:x <- [$x0+0]
	;DEBUG_VALUE: vdot:x <- [$x0+0]
	;DEBUG_VALUE: vdot:y <- [$x2+0]
	;DEBUG_VALUE: vdot:y <- [$x2+0]
	;DEBUG_VALUE: vdot:n <- $x4
	;DEBUG_VALUE: vdot:n <- $x4
	mov	x13, #0                         ; =0x0
	ldr	x8, [x1]
	ldr	x9, [x3]
	ldr	x10, [x0, #24]
	movi	v0.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	ldr	x12, [x2, #24]
	lsl	x11, x10, #3
	lsl	x10, x12, #3
	movi	v2.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
LBB0_1:                                 ; %L7
                                        ; =>This Inner Loop Header: Depth=1
	add	x12, x13, #16
	cmp	x12, x4
	b.gt	LBB0_3
; %bb.2:                                ; %guard_exit201
                                        ;   in Loop: Header=BB0_1 Depth=1
	ldr	x13, [x8]
	add	x13, x13, x11
	mov	x14, x13
	ld2	{ v16.4s, v17.4s }, [x14], #32
	ld2	{ v18.4s, v19.4s }, [x14]
	add	x14, x13, #64
	add	x13, x13, #96
	ld2	{ v20.4s, v21.4s }, [x14]
	ld2	{ v22.4s, v23.4s }, [x13]
	ldr	x13, [x9]
	add	x13, x13, x10
	mov	x14, x13
	ld2	{ v24.4s, v25.4s }, [x14], #32
	ld2	{ v26.4s, v27.4s }, [x14]
	add	x14, x13, #64
	ld2	{ v28.4s, v29.4s }, [x14]
	add	x13, x13, #96
	ld2	{ v30.4s, v31.4s }, [x13]
	fmla	v1.4s, v26.4s, v18.4s
	fmla	v2.4s, v28.4s, v20.4s
	fmla	v3.4s, v30.4s, v22.4s
	fmla	v0.4s, v24.4s, v16.4s
	fmla	v0.4s, v25.4s, v17.4s
	fmla	v3.4s, v31.4s, v23.4s
	fmla	v2.4s, v29.4s, v21.4s
	fmla	v1.4s, v27.4s, v19.4s
	fmla	v5.4s, v27.4s, v18.4s
	fmla	v6.4s, v29.4s, v20.4s
	fmla	v7.4s, v31.4s, v22.4s
	fmla	v4.4s, v25.4s, v16.4s
	fmls	v4.4s, v24.4s, v17.4s
	fmls	v7.4s, v30.4s, v23.4s
	fmls	v6.4s, v28.4s, v21.4s
	fmls	v5.4s, v26.4s, v19.4s
	add	x11, x11, #128
	add	x10, x10, #128
	mov	x13, x12
	b	LBB0_1
LBB0_3:                                 ; %pass
	sub	x12, x4, x13
	add	x14, x12, #15
	cmp	x12, #0
	csel	x14, x14, x12, lt
	and	x12, x14, #0xfffffffffffffff0
	add	x12, x12, x13
	add	x12, x12, #1
	movi	d17, #0000000000000000
	movi	d16, #0000000000000000
	cmp	x12, x4
	b.gt	LBB0_6
; %bb.4:                                ; %L742.lr.ph
	asr	x13, x14, #4
	ldr	x8, [x8]
	ldr	x9, [x9]
	lsl	x13, x13, #7
	add	x8, x8, x11
	add	x8, x8, x13
	add	x9, x9, x10
	add	x9, x9, x13
LBB0_5:                                 ; %L742
                                        ; =>This Inner Loop Header: Depth=1
	ldp	s18, s19, [x8], #8
	ldp	s20, s21, [x9], #8
	fmadd	s17, s18, s20, s17
	fmadd	s17, s19, s21, s17
	fmadd	s16, s18, s21, s16
	fmsub	s16, s19, s20, s16
	add	x12, x12, #1
	cmp	x12, x4
	b.le	LBB0_5
LBB0_6:                                 ; %L744
	fadd	v4.4s, v4.4s, v6.4s
	fadd	v5.4s, v5.4s, v7.4s
	fadd	v4.4s, v4.4s, v5.4s
	ext	v5.16b, v4.16b, v4.16b, #8
	fadd	v4.2s, v4.2s, v5.2s
	dup	v5.2s, v4.s[1]
	fadd	v0.4s, v0.4s, v2.4s
	fadd	v1.4s, v1.4s, v3.4s
	fadd	v0.4s, v0.4s, v1.4s
	ext	v1.16b, v0.16b, v0.16b, #8
	fadd	v0.2s, v0.2s, v1.2s
	dup	v1.2s, v0.s[1]
	fadd	v2.2s, v4.2s, v5.2s
	fadd	v0.2s, v0.2s, v1.2s
	fadd	s0, s0, s17
	fadd	s1, s2, s16
	ret
                                        ; -- End function
	.section	__DATA,__const
	.p2align	3, 0x0                          ; @"+Main.Base.Complex#7048"
"l_+Main.Base.Complex#7048":
	.quad	"l_+Main.Base.Complex#7048.jit"

.set "l_+Main.Base.Complex#7048.jit", 5408244960
.subsections_via_symbols
