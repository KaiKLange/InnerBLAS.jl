	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	_julia_vdot_6933                ; -- Begin function julia_vdot_6933
	.p2align	2
_julia_vdot_6933:                       ; @julia_vdot_6933
; Function Signature: vdot(Base.Val{8}, Base.Val{2}, InnerBLAS.UnitStride, InnerBLAS.ConjTrans, Base.SubArray{Base.Complex{Float64}, 1, Array{Base.Complex{Float64}, 1}, Tuple{Base.UnitRange{Int64}}, true}, Base.SubArray{Base.Complex{Float64}, 1, Array{Base.Complex{Float64}, 1}, Tuple{Base.UnitRange{Int64}}, true}, Int64)
; %bb.0:                                ; %top
	;DEBUG_VALUE: vdot:x <- [$x0+0]
	;DEBUG_VALUE: vdot:x <- [$x0+0]
	;DEBUG_VALUE: vdot:y <- [$x2+0]
	;DEBUG_VALUE: vdot:y <- [$x2+0]
	;DEBUG_VALUE: vdot:n <- $x4
	;DEBUG_VALUE: vdot:n <- $x4
	sub	sp, sp, #96
	stp	d15, d14, [sp, #32]             ; 16-byte Folded Spill
	stp	d13, d12, [sp, #48]             ; 16-byte Folded Spill
	stp	d11, d10, [sp, #64]             ; 16-byte Folded Spill
	stp	d9, d8, [sp, #80]               ; 16-byte Folded Spill
	ldr	x9, [x1]
	ldr	x10, [x3]
	cmp	x4, #16
	b.ge	LBB0_2
; %bb.1:
	movi	v7.2d, #0000000000000000
	mov	w11, #1                         ; =0x1
	movi	v20.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	movi	v22.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	movi	v23.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v10.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v11.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	b	LBB0_5
LBB0_2:                                 ; %L132.lr.ph
	ldr	x12, [x0, #24]
	ldr	x11, [x2, #24]
	ldr	x13, [x9]
	movi	v10.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v11.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	ldr	x14, [x10]
	add	x11, x14, x11, lsl #4
	add	x11, x11, #128
	movi	v5.2d, #0000000000000000
	add	x12, x13, x12, lsl #4
	movi	v16.2d, #0000000000000000
	add	x12, x12, #128
	movi	v17.2d, #0000000000000000
	mov	w13, #16                        ; =0x10
	movi	v21.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	movi	v23.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	movi	v22.2d, #0000000000000000
LBB0_3:                                 ; %L132
                                        ; =>This Inner Loop Header: Depth=1
	stp	q11, q10, [sp]                  ; 32-byte Folded Spill
	sub	x14, x12, #128
	ld2	{ v24.2d, v25.2d }, [x14]
	sub	x14, x12, #96
	ld2	{ v26.2d, v27.2d }, [x14]
	sub	x14, x12, #64
	ld2	{ v30.2d, v31.2d }, [x14]
	sub	x14, x12, #32
	ld2	{ v8.2d, v9.2d }, [x14]
	sub	x14, x11, #128
	ld2	{ v28.2d, v29.2d }, [x14]
	sub	x14, x11, #96
	ld2	{ v10.2d, v11.2d }, [x14]
	sub	x14, x11, #64
	ld2	{ v12.2d, v13.2d }, [x14]
	sub	x14, x11, #32
	ld2	{ v14.2d, v15.2d }, [x14]
	fmla	v2.2d, v28.2d, v24.2d
	fmla	v3.2d, v10.2d, v26.2d
	fmla	v5.2d, v12.2d, v30.2d
	fmla	v16.2d, v14.2d, v8.2d
	fmla	v7.2d, v29.2d, v24.2d
	fmla	v20.2d, v11.2d, v26.2d
	fmla	v18.2d, v13.2d, v30.2d
	fmla	v22.2d, v15.2d, v8.2d
	mov	x14, x12
	fmla	v16.2d, v15.2d, v9.2d
	ld2	{ v0.2d, v1.2d }, [x14], #32
	fmls	v22.2d, v14.2d, v9.2d
	ld2	{ v8.2d, v9.2d }, [x14]
	add	x14, x12, #64
	fmla	v5.2d, v13.2d, v31.2d
	ld2	{ v14.2d, v15.2d }, [x14]
	add	x14, x12, #96
	fmls	v18.2d, v12.2d, v31.2d
	ld2	{ v30.2d, v31.2d }, [x14]
	mov	x14, x11
	fmla	v3.2d, v11.2d, v27.2d
	ld2	{ v12.2d, v13.2d }, [x14], #32
	fmls	v20.2d, v10.2d, v27.2d
	ldp	q11, q10, [sp]                  ; 32-byte Folded Reload
	add	x15, x11, #64
	ld2	{ v26.2d, v27.2d }, [x15]
	fmla	v2.2d, v29.2d, v25.2d
	fmls	v7.2d, v28.2d, v25.2d
	add	x15, x11, #96
	ld2	{ v24.2d, v25.2d }, [x14]
	ld2	{ v28.2d, v29.2d }, [x15]
	fmla	v11.2d, v26.2d, v14.2d
	fmla	v4.2d, v24.2d, v8.2d
	fmla	v6.2d, v28.2d, v30.2d
	fmla	v10.2d, v12.2d, v0.2d
	fmla	v10.2d, v13.2d, v1.2d
	fmla	v6.2d, v29.2d, v31.2d
	fmla	v11.2d, v27.2d, v15.2d
	fmla	v21.2d, v25.2d, v8.2d
	fmla	v19.2d, v27.2d, v14.2d
	fmla	v23.2d, v29.2d, v30.2d
	fmla	v17.2d, v13.2d, v0.2d
	fmls	v17.2d, v12.2d, v1.2d
	fmls	v23.2d, v28.2d, v31.2d
	fmla	v4.2d, v25.2d, v9.2d
	fmls	v19.2d, v26.2d, v15.2d
	fmls	v21.2d, v24.2d, v9.2d
	add	x13, x13, #16
	add	x11, x11, #256
	add	x12, x12, #256
	cmp	x13, x4
	b.le	LBB0_3
; %bb.4:                                ; %L134.loopexit
	sub	x11, x13, #15
LBB0_5:                                 ; %L134
	add	x12, x11, #7
	cmp	x12, x4
	b.gt	LBB0_7
; %bb.6:                                ; %L139
	ldr	x12, [x0, #24]
	add	x12, x12, x11
	ldr	x13, [x9]
	add	x12, x13, x12, lsl #4
	sub	x13, x12, #16
	ld2	{ v24.2d, v25.2d }, [x13]
	add	x13, x12, #16
	ld2	{ v0.2d, v1.2d }, [x13]
	add	x13, x12, #48
	ld2	{ v26.2d, v27.2d }, [x13]
	add	x12, x12, #80
	ld2	{ v28.2d, v29.2d }, [x12]
	ldr	x12, [x2, #24]
	add	x12, x12, x11
	ldr	x13, [x10]
	add	x12, x13, x12, lsl #4
	sub	x13, x12, #16
	ld2	{ v30.2d, v31.2d }, [x13]
	add	x13, x12, #16
	ld2	{ v8.2d, v9.2d }, [x13]
	add	x13, x12, #48
	mov	v14.16b, v10.16b
	mov	v15.16b, v11.16b
	ld2	{ v10.2d, v11.2d }, [x13]
	add	x12, x12, #80
	ld2	{ v12.2d, v13.2d }, [x12]
	fmla	v2.2d, v30.2d, v24.2d
	fmla	v3.2d, v8.2d, v0.2d
	fmla	v5.2d, v10.2d, v26.2d
	fmla	v16.2d, v12.2d, v28.2d
	fmla	v16.2d, v13.2d, v29.2d
	fmla	v5.2d, v11.2d, v27.2d
	fmla	v3.2d, v9.2d, v1.2d
	fmla	v2.2d, v31.2d, v25.2d
	fmla	v7.2d, v31.2d, v24.2d
	fmla	v20.2d, v9.2d, v0.2d
	fmla	v18.2d, v11.2d, v26.2d
	fmla	v22.2d, v13.2d, v28.2d
	fmls	v22.2d, v12.2d, v29.2d
	fmls	v18.2d, v10.2d, v27.2d
	mov	v11.16b, v15.16b
	mov	v10.16b, v14.16b
	fmls	v20.2d, v8.2d, v1.2d
	fmls	v7.2d, v30.2d, v25.2d
LBB0_7:                                 ; %pass
	sub	x12, x4, x11
	add	x13, x12, #1
	add	x14, x12, #8
	cmp	x13, #0
	csinc	x12, x14, x12, lt
	and	x13, x12, #0xfffffffffffffff8
	movi	d25, #0000000000000000
	add	x12, x13, x11
	cmp	x12, x4
	movi	d24, #0000000000000000
	b.gt	LBB0_10
; %bb.8:                                ; %L400.lr.ph
	ldr	x14, [x0, #24]
	ldr	x9, [x9]
	ldr	x15, [x2, #24]
	ldr	x10, [x10]
	add	x14, x11, x14
	add	x14, x14, x13
	add	x9, x9, x14, lsl #4
	sub	x9, x9, #8
	add	x11, x11, x15
	add	x11, x11, x13
	add	x10, x10, x11, lsl #4
	sub	x10, x10, #8
LBB0_9:                                 ; %L400
                                        ; =>This Inner Loop Header: Depth=1
	ldp	d0, d1, [x9, #-8]
	ldp	d26, d27, [x10, #-8]
	fmadd	d25, d0, d26, d25
	fmadd	d25, d1, d27, d25
	fmadd	d0, d0, d27, d24
	fmsub	d24, d1, d26, d0
	add	x12, x12, #1
	add	x9, x9, #16
	add	x10, x10, #16
	cmp	x12, x4
	b.le	LBB0_9
LBB0_10:                                ; %L402
	fadd	v0.2d, v20.2d, v21.2d
	fadd	v1.2d, v22.2d, v23.2d
	fadd	v7.2d, v7.2d, v17.2d
	fadd	v17.2d, v18.2d, v19.2d
	fadd	v7.2d, v7.2d, v17.2d
	fadd	v0.2d, v0.2d, v1.2d
	fadd	v0.2d, v7.2d, v0.2d
	faddp	d0, v0.2d
	fadd	v1.2d, v3.2d, v4.2d
	fadd	v3.2d, v16.2d, v6.2d
	fadd	v2.2d, v2.2d, v10.2d
	fadd	v4.2d, v5.2d, v11.2d
	fadd	v2.2d, v2.2d, v4.2d
	fadd	v1.2d, v1.2d, v3.2d
	fadd	v1.2d, v2.2d, v1.2d
	faddp	d1, v1.2d
	fadd	d1, d1, d25
	fadd	d0, d0, d24
	stp	d1, d0, [x8]
	ldp	d9, d8, [sp, #80]               ; 16-byte Folded Reload
	ldp	d11, d10, [sp, #64]             ; 16-byte Folded Reload
	ldp	d13, d12, [sp, #48]             ; 16-byte Folded Reload
	ldp	d15, d14, [sp, #32]             ; 16-byte Folded Reload
	add	sp, sp, #96
	ret
                                        ; -- End function
	.section	__DATA,__const
	.p2align	3, 0x0                          ; @"+Main.Base.Complex#6935"
"l_+Main.Base.Complex#6935":
	.quad	"l_+Main.Base.Complex#6935.jit"

.set "l_+Main.Base.Complex#6935.jit", 5139807984
.subsections_via_symbols
