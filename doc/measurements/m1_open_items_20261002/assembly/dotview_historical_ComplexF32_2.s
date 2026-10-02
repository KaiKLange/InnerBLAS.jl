	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	_julia_vdot_7158                ; -- Begin function julia_vdot_7158
	.p2align	2
_julia_vdot_7158:                       ; @julia_vdot_7158
; Function Signature: vdot(Base.Val{16}, Base.Val{2}, Historical.InnerBLAS.UnitStride, Historical.InnerBLAS.ConjTrans, Base.SubArray{Base.Complex{Float32}, 1, Array{Base.Complex{Float32}, 1}, Tuple{Base.UnitRange{Int64}}, true}, Base.SubArray{Base.Complex{Float32}, 1, Array{Base.Complex{Float32}, 1}, Tuple{Base.UnitRange{Int64}}, true}, Int64)
; %bb.0:                                ; %guard_exit233
	;DEBUG_VALUE: vdot:x <- [$x0+0]
	;DEBUG_VALUE: vdot:x <- [$x0+0]
	;DEBUG_VALUE: vdot:y <- [$x2+0]
	;DEBUG_VALUE: vdot:y <- [$x2+0]
	;DEBUG_VALUE: vdot:n <- $x4
	;DEBUG_VALUE: vdot:n <- $x4
	sub	sp, sp, #112
	stp	d15, d14, [sp, #48]             ; 16-byte Folded Spill
	stp	d13, d12, [sp, #64]             ; 16-byte Folded Spill
	stp	d11, d10, [sp, #80]             ; 16-byte Folded Spill
	stp	d9, d8, [sp, #96]               ; 16-byte Folded Spill
	mov	x13, #0                         ; =0x0
	mov	x8, #0                          ; =0x0
	movi	v0.2d, #0000000000000000
	ldr	x9, [x1]
	ldr	x10, [x3]
	ldr	x11, [x0, #24]
	movi	v2.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v10.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	stp	q4, q0, [sp, #16]               ; 32-byte Folded Spill
	movi	v17.2d, #0000000000000000
	ldr	x14, [x2, #24]
	lsl	x12, x11, #3
	lsl	x11, x14, #3
	movi	v18.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v22.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v23.2d, #0000000000000000
LBB0_1:                                 ; %L11
                                        ; =>This Inner Loop Header: Depth=1
	add	x14, x13, #32
	cmp	x14, x4
	b.gt	LBB0_3
; %bb.2:                                ; %guard_exit238
                                        ;   in Loop: Header=BB0_1 Depth=1
	ldr	x13, [x9]
	add	x15, x12, x8
	add	x13, x13, x15
	mov	x15, x13
	ld2	{ v28.4s, v29.4s }, [x15], #32
	ld2	{ v24.4s, v25.4s }, [x15]
	add	x15, x13, #64
	ld2	{ v26.4s, v27.4s }, [x15]
	add	x15, x13, #96
	add	x16, x13, #128
	ld2	{ v30.4s, v31.4s }, [x15]
	add	x15, x13, #160
	ldr	x17, [x10]
	add	x0, x11, x8
	add	x17, x17, x0
	add	x0, x17, #64
	add	x1, x17, #96
	mov	x2, x17
	ld2	{ v8.4s, v9.4s }, [x2], #32
	add	x3, x13, #192
	add	x13, x13, #224
	str	q10, [sp]                       ; 16-byte Folded Spill
	ld2	{ v10.4s, v11.4s }, [x2]
	add	x2, x17, #128
	add	x5, x17, #160
	ld2	{ v12.4s, v13.4s }, [x0]
	add	x0, x17, #192
	add	x17, x17, #224
	ld2	{ v14.4s, v15.4s }, [x1]
	ld2	{ v4.4s, v5.4s }, [x16]
	mov	v20.16b, v19.16b
	mov	v19.16b, v23.16b
	mov	v23.16b, v18.16b
	mov	v18.16b, v22.16b
	mov	v22.16b, v17.16b
	mov	v17.16b, v21.16b
	mov	v21.16b, v16.16b
	mov	v16.16b, v3.16b
	mov	v3.16b, v2.16b
	mov	v2.16b, v7.16b
	mov	v7.16b, v1.16b
	mov	v1.16b, v6.16b
	mov	v6.16b, v0.16b
	ldr	q0, [sp, #32]                   ; 16-byte Folded Reload
	fmla	v0.4s, v8.4s, v28.4s
	fmla	v0.4s, v9.4s, v29.4s
	str	q0, [sp, #32]                   ; 16-byte Folded Spill
	mov	v0.16b, v6.16b
	mov	v6.16b, v1.16b
	mov	v1.16b, v7.16b
	mov	v7.16b, v2.16b
	mov	v2.16b, v3.16b
	mov	v3.16b, v16.16b
	ldr	q16, [sp, #16]                  ; 16-byte Folded Reload
	fmla	v16.4s, v9.4s, v28.4s
	fmls	v16.4s, v8.4s, v29.4s
	str	q16, [sp, #16]                  ; 16-byte Folded Spill
	mov	v16.16b, v21.16b
	mov	v21.16b, v17.16b
	mov	v17.16b, v22.16b
	mov	v22.16b, v18.16b
	mov	v18.16b, v23.16b
	mov	v23.16b, v19.16b
	mov	v19.16b, v20.16b
	ld2	{ v28.4s, v29.4s }, [x15]
	ld2	{ v8.4s, v9.4s }, [x3]
	fmla	v3.4s, v14.4s, v30.4s
	fmla	v3.4s, v15.4s, v31.4s
	fmla	v19.4s, v15.4s, v30.4s
	fmls	v19.4s, v14.4s, v31.4s
	ld2	{ v30.4s, v31.4s }, [x13]
	ld2	{ v14.4s, v15.4s }, [x2]
	fmla	v1.4s, v12.4s, v26.4s
	fmla	v1.4s, v13.4s, v27.4s
	fmla	v18.4s, v13.4s, v26.4s
	fmls	v18.4s, v12.4s, v27.4s
	ld2	{ v26.4s, v27.4s }, [x5]
	fmla	v2.4s, v10.4s, v24.4s
	fmla	v2.4s, v11.4s, v25.4s
	ld2	{ v12.4s, v13.4s }, [x0]
	fmla	v17.4s, v11.4s, v24.4s
	fmls	v17.4s, v10.4s, v25.4s
	ldr	q10, [sp]                       ; 16-byte Folded Reload
	ld2	{ v24.4s, v25.4s }, [x17]
	fmla	v0.4s, v14.4s, v4.4s
	fmla	v7.4s, v26.4s, v28.4s
	fmla	v6.4s, v12.4s, v8.4s
	fmla	v10.4s, v24.4s, v30.4s
	fmla	v10.4s, v25.4s, v31.4s
	fmla	v6.4s, v13.4s, v9.4s
	fmla	v7.4s, v27.4s, v29.4s
	fmla	v0.4s, v15.4s, v5.4s
	fmla	v16.4s, v15.4s, v4.4s
	fmla	v22.4s, v27.4s, v28.4s
	fmla	v21.4s, v13.4s, v8.4s
	fmla	v23.4s, v25.4s, v30.4s
	fmls	v23.4s, v24.4s, v31.4s
	fmls	v21.4s, v12.4s, v9.4s
	fmls	v22.4s, v26.4s, v29.4s
	fmls	v16.4s, v14.4s, v5.4s
	add	x8, x8, #256
	mov	x13, x14
	b	LBB0_1
LBB0_3:                                 ; %L138
	add	x14, x13, #16
	cmp	x14, x4
	b.le	LBB0_5
; %bb.4:
	ldp	q20, q14, [sp, #16]             ; 32-byte Folded Reload
	b	LBB0_6
LBB0_5:                                 ; %guard_pass292
	ldr	x14, [x9]
	add	x15, x12, x8
	add	x14, x14, x15
	mov	x15, x14
	ld2	{ v4.4s, v5.4s }, [x15], #32
	ld2	{ v24.4s, v25.4s }, [x15]
	add	x15, x14, #64
	ld2	{ v26.4s, v27.4s }, [x15]
	add	x14, x14, #96
	ld2	{ v28.4s, v29.4s }, [x14]
	ldr	x14, [x10]
	add	x15, x11, x8
	add	x14, x14, x15
	mov	x15, x14
	ld2	{ v30.4s, v31.4s }, [x15], #32
	ld2	{ v8.4s, v9.4s }, [x15]
	add	x15, x14, #64
	mov	v15.16b, v16.16b
	mov	v16.16b, v10.16b
	ld2	{ v10.4s, v11.4s }, [x15]
	add	x14, x14, #96
	ld2	{ v12.4s, v13.4s }, [x14]
	fmla	v2.4s, v8.4s, v24.4s
	fmla	v1.4s, v10.4s, v26.4s
	fmla	v3.4s, v12.4s, v28.4s
	ldp	q20, q14, [sp, #16]             ; 32-byte Folded Reload
	fmla	v14.4s, v30.4s, v4.4s
	fmla	v14.4s, v31.4s, v5.4s
	fmla	v3.4s, v13.4s, v29.4s
	fmla	v1.4s, v11.4s, v27.4s
	fmla	v2.4s, v9.4s, v25.4s
	fmla	v17.4s, v9.4s, v24.4s
	fmla	v18.4s, v11.4s, v26.4s
	fmla	v19.4s, v13.4s, v28.4s
	fmla	v20.4s, v31.4s, v4.4s
	fmls	v20.4s, v30.4s, v5.4s
	fmls	v19.4s, v12.4s, v29.4s
	fmls	v18.4s, v10.4s, v27.4s
	mov	v10.16b, v16.16b
	mov	v16.16b, v15.16b
	fmls	v17.4s, v8.4s, v25.4s
LBB0_6:                                 ; %pass
	sub	x14, x4, x13
	add	x15, x14, #15
	cmp	x14, #0
	csel	x14, x15, x14, lt
	and	x15, x14, #0xfffffffffffffff0
	add	x13, x15, x13
	add	x13, x13, #1
	movi	d25, #0000000000000000
	movi	d24, #0000000000000000
	cmp	x13, x4
	b.gt	LBB0_9
; %bb.7:                                ; %L856.lr.ph
	asr	x14, x14, #4
	ldr	x9, [x9]
	ldr	x10, [x10]
	lsl	x14, x14, #7
	add	x9, x9, x12
	add	x9, x9, x14
	add	x9, x9, x8
	add	x10, x10, x11
	add	x10, x10, x14
	add	x8, x10, x8
LBB0_8:                                 ; %L856
                                        ; =>This Inner Loop Header: Depth=1
	ldp	s26, s27, [x9], #8
	ldp	s28, s29, [x8], #8
	fmadd	s25, s26, s28, s25
	fmadd	s25, s27, s29, s25
	fmadd	s24, s26, s29, s24
	fmsub	s24, s27, s28, s24
	add	x13, x13, #1
	cmp	x13, x4
	b.le	LBB0_8
LBB0_9:                                 ; %L858
	fadd	v17.4s, v17.4s, v22.4s
	fadd	v19.4s, v19.4s, v23.4s
	fadd	v16.4s, v20.4s, v16.4s
	fadd	v18.4s, v18.4s, v21.4s
	fadd	v16.4s, v16.4s, v18.4s
	fadd	v17.4s, v17.4s, v19.4s
	fadd	v16.4s, v16.4s, v17.4s
	ext	v17.16b, v16.16b, v16.16b, #8
	fadd	v16.2s, v16.2s, v17.2s
	dup	v17.2s, v16.s[1]
	fadd	v2.4s, v2.4s, v7.4s
	fadd	v3.4s, v3.4s, v10.4s
	fadd	v0.4s, v14.4s, v0.4s
	fadd	v1.4s, v1.4s, v6.4s
	fadd	v0.4s, v0.4s, v1.4s
	fadd	v1.4s, v2.4s, v3.4s
	fadd	v0.4s, v0.4s, v1.4s
	ext	v1.16b, v0.16b, v0.16b, #8
	fadd	v0.2s, v0.2s, v1.2s
	dup	v1.2s, v0.s[1]
	fadd	v2.2s, v16.2s, v17.2s
	fadd	v0.2s, v0.2s, v1.2s
	fadd	s0, s0, s25
	fadd	s1, s2, s24
	ldp	d9, d8, [sp, #96]               ; 16-byte Folded Reload
	ldp	d11, d10, [sp, #80]             ; 16-byte Folded Reload
	ldp	d13, d12, [sp, #64]             ; 16-byte Folded Reload
	ldp	d15, d14, [sp, #48]             ; 16-byte Folded Reload
	add	sp, sp, #112
	ret
                                        ; -- End function
	.section	__DATA,__const
	.p2align	3, 0x0                          ; @"+Main.Base.Complex#7160"
"l_+Main.Base.Complex#7160":
	.quad	"l_+Main.Base.Complex#7160.jit"

.set "l_+Main.Base.Complex#7160.jit", 5139809504
.subsections_via_symbols
