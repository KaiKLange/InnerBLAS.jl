	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	_julia_vdot_6693                ; -- Begin function julia_vdot_6693
	.p2align	2
_julia_vdot_6693:                       ; @julia_vdot_6693
; Function Signature: vdot(Base.Val{8}, Base.Val{2}, Historical.InnerBLAS.UnitStride, Historical.InnerBLAS.ConjTrans, Base.SubArray{Base.Complex{Float64}, 1, Array{Base.Complex{Float64}, 1}, Tuple{Base.UnitRange{Int64}}, true}, Base.SubArray{Base.Complex{Float64}, 1, Array{Base.Complex{Float64}, 1}, Tuple{Base.UnitRange{Int64}}, true}, Int64)
; %bb.0:                                ; %guard_exit139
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
	mov	x14, #0                         ; =0x0
	mov	x9, #0                          ; =0x0
	movi	v0.2d, #0000000000000000
	ldr	x10, [x1]
	ldr	x11, [x3]
	ldr	x12, [x0, #24]
	movi	v2.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v10.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	stp	q4, q0, [sp, #16]               ; 32-byte Folded Spill
	movi	v17.2d, #0000000000000000
	ldr	x15, [x2, #24]
	lsl	x13, x12, #4
	lsl	x12, x15, #4
	movi	v18.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v22.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v23.2d, #0000000000000000
LBB0_1:                                 ; %L11
                                        ; =>This Inner Loop Header: Depth=1
	add	x15, x14, #16
	cmp	x15, x4
	b.gt	LBB0_3
; %bb.2:                                ; %guard_exit144
                                        ;   in Loop: Header=BB0_1 Depth=1
	ldr	x14, [x10]
	add	x16, x13, x9
	add	x14, x14, x16
	mov	x16, x14
	ld2	{ v28.2d, v29.2d }, [x16], #32
	ld2	{ v24.2d, v25.2d }, [x16]
	add	x16, x14, #64
	ld2	{ v26.2d, v27.2d }, [x16]
	add	x16, x14, #96
	add	x17, x14, #128
	ld2	{ v30.2d, v31.2d }, [x16]
	add	x16, x14, #160
	ldr	x0, [x11]
	add	x1, x12, x9
	add	x0, x0, x1
	add	x1, x0, #64
	add	x2, x0, #96
	mov	x3, x0
	ld2	{ v8.2d, v9.2d }, [x3], #32
	add	x5, x14, #192
	add	x14, x14, #224
	str	q10, [sp]                       ; 16-byte Folded Spill
	ld2	{ v10.2d, v11.2d }, [x3]
	add	x3, x0, #128
	add	x6, x0, #160
	ld2	{ v12.2d, v13.2d }, [x1]
	add	x1, x0, #192
	add	x0, x0, #224
	ld2	{ v14.2d, v15.2d }, [x2]
	ld2	{ v4.2d, v5.2d }, [x17]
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
	fmla	v0.2d, v8.2d, v28.2d
	fmla	v0.2d, v9.2d, v29.2d
	str	q0, [sp, #32]                   ; 16-byte Folded Spill
	mov	v0.16b, v6.16b
	mov	v6.16b, v1.16b
	mov	v1.16b, v7.16b
	mov	v7.16b, v2.16b
	mov	v2.16b, v3.16b
	mov	v3.16b, v16.16b
	ldr	q16, [sp, #16]                  ; 16-byte Folded Reload
	fmla	v16.2d, v9.2d, v28.2d
	fmls	v16.2d, v8.2d, v29.2d
	str	q16, [sp, #16]                  ; 16-byte Folded Spill
	mov	v16.16b, v21.16b
	mov	v21.16b, v17.16b
	mov	v17.16b, v22.16b
	mov	v22.16b, v18.16b
	mov	v18.16b, v23.16b
	mov	v23.16b, v19.16b
	mov	v19.16b, v20.16b
	ld2	{ v28.2d, v29.2d }, [x16]
	ld2	{ v8.2d, v9.2d }, [x5]
	fmla	v3.2d, v14.2d, v30.2d
	fmla	v3.2d, v15.2d, v31.2d
	fmla	v19.2d, v15.2d, v30.2d
	fmls	v19.2d, v14.2d, v31.2d
	ld2	{ v30.2d, v31.2d }, [x14]
	ld2	{ v14.2d, v15.2d }, [x3]
	fmla	v1.2d, v12.2d, v26.2d
	fmla	v1.2d, v13.2d, v27.2d
	fmla	v18.2d, v13.2d, v26.2d
	fmls	v18.2d, v12.2d, v27.2d
	ld2	{ v26.2d, v27.2d }, [x6]
	fmla	v2.2d, v10.2d, v24.2d
	fmla	v2.2d, v11.2d, v25.2d
	ld2	{ v12.2d, v13.2d }, [x1]
	fmla	v17.2d, v11.2d, v24.2d
	fmls	v17.2d, v10.2d, v25.2d
	ldr	q10, [sp]                       ; 16-byte Folded Reload
	ld2	{ v24.2d, v25.2d }, [x0]
	fmla	v0.2d, v14.2d, v4.2d
	fmla	v7.2d, v26.2d, v28.2d
	fmla	v6.2d, v12.2d, v8.2d
	fmla	v10.2d, v24.2d, v30.2d
	fmla	v10.2d, v25.2d, v31.2d
	fmla	v6.2d, v13.2d, v9.2d
	fmla	v7.2d, v27.2d, v29.2d
	fmla	v0.2d, v15.2d, v5.2d
	fmla	v16.2d, v15.2d, v4.2d
	fmla	v22.2d, v27.2d, v28.2d
	fmla	v21.2d, v13.2d, v8.2d
	fmla	v23.2d, v25.2d, v30.2d
	fmls	v23.2d, v24.2d, v31.2d
	fmls	v21.2d, v12.2d, v9.2d
	fmls	v22.2d, v26.2d, v29.2d
	fmls	v16.2d, v14.2d, v5.2d
	add	x9, x9, #256
	mov	x14, x15
	b	LBB0_1
LBB0_3:                                 ; %L138
	add	x15, x14, #8
	cmp	x15, x4
	b.le	LBB0_5
; %bb.4:
	ldp	q20, q14, [sp, #16]             ; 32-byte Folded Reload
	b	LBB0_6
LBB0_5:                                 ; %guard_pass198
	ldr	x15, [x10]
	add	x16, x13, x9
	add	x15, x15, x16
	mov	x16, x15
	ld2	{ v4.2d, v5.2d }, [x16], #32
	ld2	{ v24.2d, v25.2d }, [x16]
	add	x16, x15, #64
	ld2	{ v26.2d, v27.2d }, [x16]
	add	x15, x15, #96
	ld2	{ v28.2d, v29.2d }, [x15]
	ldr	x15, [x11]
	add	x16, x12, x9
	add	x15, x15, x16
	mov	x16, x15
	ld2	{ v30.2d, v31.2d }, [x16], #32
	ld2	{ v8.2d, v9.2d }, [x16]
	add	x16, x15, #64
	mov	v15.16b, v16.16b
	mov	v16.16b, v10.16b
	ld2	{ v10.2d, v11.2d }, [x16]
	add	x15, x15, #96
	ld2	{ v12.2d, v13.2d }, [x15]
	fmla	v2.2d, v8.2d, v24.2d
	fmla	v1.2d, v10.2d, v26.2d
	fmla	v3.2d, v12.2d, v28.2d
	ldp	q20, q14, [sp, #16]             ; 32-byte Folded Reload
	fmla	v14.2d, v30.2d, v4.2d
	fmla	v14.2d, v31.2d, v5.2d
	fmla	v3.2d, v13.2d, v29.2d
	fmla	v1.2d, v11.2d, v27.2d
	fmla	v2.2d, v9.2d, v25.2d
	fmla	v17.2d, v9.2d, v24.2d
	fmla	v18.2d, v11.2d, v26.2d
	fmla	v19.2d, v13.2d, v28.2d
	fmla	v20.2d, v31.2d, v4.2d
	fmls	v20.2d, v30.2d, v5.2d
	fmls	v19.2d, v12.2d, v29.2d
	fmls	v18.2d, v10.2d, v27.2d
	mov	v10.16b, v16.16b
	mov	v16.16b, v15.16b
	fmls	v17.2d, v8.2d, v25.2d
LBB0_6:                                 ; %pass
	sub	x15, x4, x14
	add	x16, x15, #7
	cmp	x15, #0
	csel	x15, x16, x15, lt
	and	x16, x15, #0xfffffffffffffff8
	add	x14, x16, x14
	add	x14, x14, #1
	movi	d25, #0000000000000000
	movi	d24, #0000000000000000
	cmp	x14, x4
	b.gt	LBB0_9
; %bb.7:                                ; %L412.lr.ph
	asr	x15, x15, #3
	ldr	x10, [x10]
	ldr	x11, [x11]
	lsl	x15, x15, #7
	add	x10, x10, x13
	add	x10, x10, x15
	add	x10, x10, x9
	add	x11, x11, x12
	add	x11, x11, x15
	add	x9, x11, x9
LBB0_8:                                 ; %L412
                                        ; =>This Inner Loop Header: Depth=1
	ldp	d26, d27, [x10], #16
	ldp	d28, d29, [x9], #16
	fmadd	d25, d26, d28, d25
	fmadd	d25, d27, d29, d25
	fmadd	d24, d26, d29, d24
	fmsub	d24, d27, d28, d24
	add	x14, x14, #1
	cmp	x14, x4
	b.le	LBB0_8
LBB0_9:                                 ; %L414
	fadd	v17.2d, v17.2d, v22.2d
	fadd	v19.2d, v19.2d, v23.2d
	fadd	v16.2d, v20.2d, v16.2d
	fadd	v18.2d, v18.2d, v21.2d
	fadd	v16.2d, v16.2d, v18.2d
	fadd	v17.2d, v17.2d, v19.2d
	fadd	v16.2d, v16.2d, v17.2d
	faddp	d16, v16.2d
	fadd	v2.2d, v2.2d, v7.2d
	fadd	v3.2d, v3.2d, v10.2d
	fadd	v0.2d, v14.2d, v0.2d
	fadd	v1.2d, v1.2d, v6.2d
	fadd	v0.2d, v0.2d, v1.2d
	fadd	v1.2d, v2.2d, v3.2d
	fadd	v0.2d, v0.2d, v1.2d
	faddp	d0, v0.2d
	fadd	d0, d0, d25
	fadd	d1, d16, d24
	stp	d0, d1, [x8]
	ldp	d9, d8, [sp, #96]               ; 16-byte Folded Reload
	ldp	d11, d10, [sp, #80]             ; 16-byte Folded Reload
	ldp	d13, d12, [sp, #64]             ; 16-byte Folded Reload
	ldp	d15, d14, [sp, #48]             ; 16-byte Folded Reload
	add	sp, sp, #112
	ret
                                        ; -- End function
	.section	__DATA,__const
	.p2align	3, 0x0                          ; @"+Main.Base.Complex#6695"
"l_+Main.Base.Complex#6695":
	.quad	"l_+Main.Base.Complex#6695.jit"

.set "l_+Main.Base.Complex#6695.jit", 5139807984
.subsections_via_symbols
