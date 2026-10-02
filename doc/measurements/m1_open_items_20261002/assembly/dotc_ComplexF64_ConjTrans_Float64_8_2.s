	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	_julia_vdot_5382                ; -- Begin function julia_vdot_5382
	.p2align	2
_julia_vdot_5382:                       ; @julia_vdot_5382
; Function Signature: vdot(Base.Val{8}, Base.Val{2}, InnerBLAS.UnitStride, InnerBLAS.ConjTrans, Array{Base.Complex{Float64}, 1}, Array{Base.Complex{Float64}, 1}, Int64)
; %bb.0:                                ; %top
	;DEBUG_VALUE: vdot:x <- [$x0+0]
	;DEBUG_VALUE: vdot:x <- [$x0+0]
	;DEBUG_VALUE: vdot:y <- [$x1+0]
	;DEBUG_VALUE: vdot:y <- [$x1+0]
	;DEBUG_VALUE: vdot:n <- $x2
	;DEBUG_VALUE: vdot:n <- $x2
	sub	sp, sp, #96
	stp	d15, d14, [sp, #32]             ; 16-byte Folded Spill
	stp	d13, d12, [sp, #48]             ; 16-byte Folded Spill
	stp	d11, d10, [sp, #64]             ; 16-byte Folded Spill
	stp	d9, d8, [sp, #80]               ; 16-byte Folded Spill
	cmp	x2, #16
	b.ge	LBB0_2
; %bb.1:
	movi	v5.2d, #0000000000000000
	mov	w9, #1                          ; =0x1
	movi	v20.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	movi	v22.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	movi	v23.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v10.2d, #0000000000000000
	movi	v11.2d, #0000000000000000
	movi	v0.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	b	LBB0_5
LBB0_2:                                 ; %L120.lr.ph
	movi	v10.2d, #0000000000000000
	ldr	x10, [x0]
	movi	v11.2d, #0000000000000000
	movi	v0.2d, #0000000000000000
	ldr	x9, [x1]
	add	x9, x9, #128
	movi	v7.2d, #0000000000000000
	add	x10, x10, #128
	movi	v1.2d, #0000000000000000
	mov	w11, #16                        ; =0x10
	movi	v6.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	movi	v23.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	movi	v22.2d, #0000000000000000
LBB0_3:                                 ; %L120
                                        ; =>This Inner Loop Header: Depth=1
	stp	q11, q10, [sp]                  ; 32-byte Folded Spill
	sub	x12, x10, #128
	ld2	{ v24.2d, v25.2d }, [x12]
	sub	x12, x10, #96
	ld2	{ v26.2d, v27.2d }, [x12]
	sub	x12, x10, #64
	ld2	{ v30.2d, v31.2d }, [x12]
	sub	x12, x10, #32
	ld2	{ v8.2d, v9.2d }, [x12]
	sub	x12, x9, #128
	ld2	{ v28.2d, v29.2d }, [x12]
	sub	x12, x9, #96
	ld2	{ v10.2d, v11.2d }, [x12]
	sub	x12, x9, #64
	ld2	{ v12.2d, v13.2d }, [x12]
	sub	x12, x9, #32
	ld2	{ v14.2d, v15.2d }, [x12]
	fmla	v1.2d, v28.2d, v24.2d
	fmla	v6.2d, v10.2d, v26.2d
	fmla	v4.2d, v12.2d, v30.2d
	fmla	v16.2d, v14.2d, v8.2d
	fmla	v5.2d, v29.2d, v24.2d
	fmla	v20.2d, v11.2d, v26.2d
	fmla	v18.2d, v13.2d, v30.2d
	fmla	v22.2d, v15.2d, v8.2d
	mov	x12, x10
	fmla	v16.2d, v15.2d, v9.2d
	ld2	{ v2.2d, v3.2d }, [x12], #32
	fmls	v22.2d, v14.2d, v9.2d
	ld2	{ v8.2d, v9.2d }, [x12]
	add	x12, x10, #64
	fmla	v4.2d, v13.2d, v31.2d
	ld2	{ v14.2d, v15.2d }, [x12]
	add	x12, x10, #96
	fmls	v18.2d, v12.2d, v31.2d
	ld2	{ v30.2d, v31.2d }, [x12]
	mov	x12, x9
	fmla	v6.2d, v11.2d, v27.2d
	ld2	{ v12.2d, v13.2d }, [x12], #32
	fmls	v20.2d, v10.2d, v27.2d
	ldp	q11, q10, [sp]                  ; 32-byte Folded Reload
	add	x13, x9, #64
	ld2	{ v26.2d, v27.2d }, [x13]
	fmla	v1.2d, v29.2d, v25.2d
	fmls	v5.2d, v28.2d, v25.2d
	add	x13, x9, #96
	ld2	{ v24.2d, v25.2d }, [x12]
	ld2	{ v28.2d, v29.2d }, [x13]
	fmla	v0.2d, v26.2d, v14.2d
	fmla	v11.2d, v24.2d, v8.2d
	fmla	v7.2d, v28.2d, v30.2d
	fmla	v10.2d, v12.2d, v2.2d
	fmla	v10.2d, v13.2d, v3.2d
	fmla	v7.2d, v29.2d, v31.2d
	fmla	v0.2d, v27.2d, v15.2d
	fmla	v21.2d, v25.2d, v8.2d
	fmla	v19.2d, v27.2d, v14.2d
	fmla	v23.2d, v29.2d, v30.2d
	fmla	v17.2d, v13.2d, v2.2d
	fmls	v17.2d, v12.2d, v3.2d
	fmls	v23.2d, v28.2d, v31.2d
	fmla	v11.2d, v25.2d, v9.2d
	fmls	v19.2d, v26.2d, v15.2d
	fmls	v21.2d, v24.2d, v9.2d
	add	x11, x11, #16
	add	x9, x9, #256
	add	x10, x10, #256
	cmp	x11, x2
	b.le	LBB0_3
; %bb.4:                                ; %L122.loopexit
	sub	x9, x11, #15
LBB0_5:                                 ; %L122
	add	x10, x9, #7
	cmp	x10, x2
	b.gt	LBB0_7
; %bb.6:                                ; %L127
	ldr	x10, [x0]
	lsl	x11, x9, #4
	add	x10, x10, x11
	sub	x12, x10, #16
	ld2	{ v2.2d, v3.2d }, [x12]
	add	x12, x10, #16
	ld2	{ v24.2d, v25.2d }, [x12]
	add	x12, x10, #48
	ld2	{ v26.2d, v27.2d }, [x12]
	add	x10, x10, #80
	ld2	{ v28.2d, v29.2d }, [x10]
	ldr	x10, [x1]
	add	x10, x10, x11
	sub	x11, x10, #16
	ld2	{ v30.2d, v31.2d }, [x11]
	add	x11, x10, #16
	ld2	{ v8.2d, v9.2d }, [x11]
	add	x11, x10, #48
	mov	v14.16b, v10.16b
	mov	v15.16b, v11.16b
	ld2	{ v10.2d, v11.2d }, [x11]
	add	x10, x10, #80
	ld2	{ v12.2d, v13.2d }, [x10]
	fmla	v1.2d, v30.2d, v2.2d
	fmla	v6.2d, v8.2d, v24.2d
	fmla	v4.2d, v10.2d, v26.2d
	fmla	v16.2d, v12.2d, v28.2d
	fmla	v16.2d, v13.2d, v29.2d
	fmla	v4.2d, v11.2d, v27.2d
	fmla	v6.2d, v9.2d, v25.2d
	fmla	v1.2d, v31.2d, v3.2d
	fmla	v5.2d, v31.2d, v2.2d
	fmla	v20.2d, v9.2d, v24.2d
	fmla	v18.2d, v11.2d, v26.2d
	fmla	v22.2d, v13.2d, v28.2d
	fmls	v22.2d, v12.2d, v29.2d
	fmls	v18.2d, v10.2d, v27.2d
	mov	v11.16b, v15.16b
	mov	v10.16b, v14.16b
	fmls	v20.2d, v8.2d, v25.2d
	fmls	v5.2d, v30.2d, v3.2d
LBB0_7:                                 ; %pass
	sub	x10, x2, x9
	add	x11, x10, #1
	add	x12, x10, #8
	cmp	x11, #0
	csinc	x11, x12, x10, lt
	and	x10, x11, #0xfffffffffffffff8
	movi	d25, #0000000000000000
	add	x10, x10, x9
	cmp	x10, x2
	movi	d24, #0000000000000000
	b.gt	LBB0_10
; %bb.8:                                ; %L332.lr.ph
	asr	x11, x11, #3
	ldr	x12, [x0]
	ldr	x13, [x1]
	lsl	x11, x11, #7
	add	x9, x11, x9, lsl #4
	sub	x11, x9, #8
	add	x9, x12, x11
	add	x11, x13, x11
LBB0_9:                                 ; %L332
                                        ; =>This Inner Loop Header: Depth=1
	ldp	d2, d3, [x9, #-8]
	ldp	d26, d27, [x11, #-8]
	fmadd	d25, d2, d26, d25
	fmadd	d25, d3, d27, d25
	fmadd	d2, d2, d27, d24
	fmsub	d24, d3, d26, d2
	add	x10, x10, #1
	add	x9, x9, #16
	add	x11, x11, #16
	cmp	x10, x2
	b.le	LBB0_9
LBB0_10:                                ; %L334
	fadd	v2.2d, v20.2d, v21.2d
	fadd	v3.2d, v22.2d, v23.2d
	fadd	v5.2d, v5.2d, v17.2d
	fadd	v17.2d, v18.2d, v19.2d
	fadd	v5.2d, v5.2d, v17.2d
	fadd	v2.2d, v2.2d, v3.2d
	fadd	v2.2d, v5.2d, v2.2d
	faddp	d2, v2.2d
	fadd	v3.2d, v6.2d, v11.2d
	fadd	v5.2d, v16.2d, v7.2d
	fadd	v1.2d, v1.2d, v10.2d
	fadd	v0.2d, v4.2d, v0.2d
	fadd	v0.2d, v1.2d, v0.2d
	fadd	v1.2d, v3.2d, v5.2d
	fadd	v0.2d, v0.2d, v1.2d
	faddp	d0, v0.2d
	fadd	d0, d0, d25
	fadd	d1, d2, d24
	stp	d0, d1, [x8]
	ldp	d9, d8, [sp, #80]               ; 16-byte Folded Reload
	ldp	d11, d10, [sp, #64]             ; 16-byte Folded Reload
	ldp	d13, d12, [sp, #48]             ; 16-byte Folded Reload
	ldp	d15, d14, [sp, #32]             ; 16-byte Folded Reload
	add	sp, sp, #96
	ret
                                        ; -- End function
	.section	__DATA,__const
	.p2align	3, 0x0                          ; @"+Main.Base.Complex#5384"
"l_+Main.Base.Complex#5384":
	.quad	"l_+Main.Base.Complex#5384.jit"

.set "l_+Main.Base.Complex#5384.jit", 4752441072
.subsections_via_symbols
