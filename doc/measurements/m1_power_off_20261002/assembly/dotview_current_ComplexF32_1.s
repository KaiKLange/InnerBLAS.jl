	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	_julia_vdot_7269                ; -- Begin function julia_vdot_7269
	.p2align	2
_julia_vdot_7269:                       ; @julia_vdot_7269
; Function Signature: vdot(Base.Val{16}, Base.Val{1}, InnerBLAS.UnitStride, InnerBLAS.ConjTrans, Base.SubArray{Base.Complex{Float32}, 1, Array{Base.Complex{Float32}, 1}, Tuple{Base.UnitRange{Int64}}, true}, Base.SubArray{Base.Complex{Float32}, 1, Array{Base.Complex{Float32}, 1}, Tuple{Base.UnitRange{Int64}}, true}, Int64)
; %bb.0:                                ; %top
	;DEBUG_VALUE: vdot:x <- [$x0+0]
	;DEBUG_VALUE: vdot:x <- [$x0+0]
	;DEBUG_VALUE: vdot:y <- [$x2+0]
	;DEBUG_VALUE: vdot:y <- [$x2+0]
	;DEBUG_VALUE: vdot:n <- $x4
	;DEBUG_VALUE: vdot:n <- $x4
	ldr	x8, [x1]
	ldr	x9, [x3]
	cmp	x4, #16
	b.ge	LBB0_2
; %bb.1:
	movi	v4.2d, #0000000000000000
	mov	w11, #1                         ; =0x1
	movi	v5.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v0.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	b	LBB0_5
LBB0_2:                                 ; %L76.lr.ph
	ldr	x11, [x0, #24]
	ldr	x10, [x2, #24]
	ldr	x12, [x8]
	movi	v0.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	ldr	x13, [x9]
	add	x10, x13, x10, lsl #3
	add	x12, x12, x11, lsl #3
	mov	w11, #16                        ; =0x10
	movi	v2.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
LBB0_3:                                 ; %L76
                                        ; =>This Inner Loop Header: Depth=1
	mov	x13, x12
	ld2	{ v16.4s, v17.4s }, [x13], #32
	ld2	{ v18.4s, v19.4s }, [x13]
	add	x13, x12, #64
	ld2	{ v20.4s, v21.4s }, [x13]
	add	x13, x12, #96
	ld2	{ v22.4s, v23.4s }, [x13]
	mov	x13, x10
	ld2	{ v24.4s, v25.4s }, [x13], #32
	ld2	{ v26.4s, v27.4s }, [x13]
	add	x13, x10, #64
	ld2	{ v28.4s, v29.4s }, [x13]
	add	x13, x10, #96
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
	add	x11, x11, #16
	add	x10, x10, #128
	add	x12, x12, #128
	cmp	x11, x4
	b.le	LBB0_3
; %bb.4:                                ; %pass.loopexit
	sub	x11, x11, #15
LBB0_5:                                 ; %pass
	sub	x10, x4, x11
	add	x12, x10, #1
	add	x13, x10, #16
	cmp	x12, #0
	csinc	x10, x13, x10, lt
	and	x12, x10, #0xfffffffffffffff0
	movi	d17, #0000000000000000
	add	x10, x12, x11
	cmp	x10, x4
	movi	d16, #0000000000000000
	b.gt	LBB0_8
; %bb.6:                                ; %L741.lr.ph
	ldr	x13, [x0, #24]
	ldr	x8, [x8]
	ldr	x14, [x2, #24]
	ldr	x9, [x9]
	add	x13, x11, x13
	add	x13, x13, x12
	add	x8, x8, x13, lsl #3
	sub	x8, x8, #4
	add	x11, x11, x14
	add	x11, x11, x12
	add	x9, x9, x11, lsl #3
	sub	x9, x9, #4
LBB0_7:                                 ; %L741
                                        ; =>This Inner Loop Header: Depth=1
	ldp	s18, s19, [x8, #-4]
	ldp	s20, s21, [x9, #-4]
	fmadd	s17, s18, s20, s17
	fmadd	s17, s19, s21, s17
	fmadd	s16, s18, s21, s16
	fmsub	s16, s19, s20, s16
	add	x10, x10, #1
	add	x8, x8, #8
	add	x9, x9, #8
	cmp	x10, x4
	b.le	LBB0_7
LBB0_8:                                 ; %L743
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
	.p2align	3, 0x0                          ; @"+Main.Base.Complex#7271"
"l_+Main.Base.Complex#7271":
	.quad	"l_+Main.Base.Complex#7271.jit"

.set "l_+Main.Base.Complex#7271.jit", 5408244960
.subsections_via_symbols
