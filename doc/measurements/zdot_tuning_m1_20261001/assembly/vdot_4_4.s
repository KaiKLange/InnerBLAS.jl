	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	_julia_vdot_4690                ; -- Begin function julia_vdot_4690
	.p2align	2
_julia_vdot_4690:                       ; @julia_vdot_4690
; Function Signature: vdot(Base.Val{4}, Base.Val{4}, InnerBLAS.UnitStride, InnerBLAS.ConjTrans, Array{Base.Complex{Float64}, 1}, Array{Base.Complex{Float64}, 1}, Int64)
; %bb.0:                                ; %guard_exit189
	;DEBUG_VALUE: vdot:x <- [$x0+0]
	;DEBUG_VALUE: vdot:x <- [$x0+0]
	;DEBUG_VALUE: vdot:y <- [$x1+0]
	;DEBUG_VALUE: vdot:y <- [$x1+0]
	;DEBUG_VALUE: vdot:n <- $x2
	;DEBUG_VALUE: vdot:n <- $x2
	stp	d11, d10, [sp, #-32]!           ; 16-byte Folded Spill
	stp	d9, d8, [sp, #16]               ; 16-byte Folded Spill
	mov	x10, #0                         ; =0x0
	mov	x9, #0                          ; =0x0
	movi	v0.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v22.2d, #0000000000000000
	movi	v23.2d, #0000000000000000
LBB0_1:                                 ; %L19
                                        ; =>This Inner Loop Header: Depth=1
	add	x11, x10, #16
	cmp	x11, x2
	b.gt	LBB0_3
; %bb.2:                                ; %guard_exit194
                                        ;   in Loop: Header=BB0_1 Depth=1
	ldr	x10, [x0]
	add	x10, x10, x9
	add	x12, x10, #64
	add	x13, x10, #96
	mov	x16, x10
	ld2	{ v24.2d, v25.2d }, [x16], #32
	add	x14, x10, #128
	add	x15, x10, #160
	ld2	{ v26.2d, v27.2d }, [x16]
	ldr	x16, [x1]
	add	x16, x16, x9
	add	x17, x16, #64
	add	x3, x16, #96
	add	x4, x16, #128
	add	x5, x16, #160
	mov	x6, x16
	ld2	{ v28.2d, v29.2d }, [x6], #32
	add	x7, x10, #192
	add	x10, x10, #224
	ld2	{ v30.2d, v31.2d }, [x6]
	add	x6, x16, #192
	add	x16, x16, #224
	ld2	{ v8.2d, v9.2d }, [x12]
	ld2	{ v10.2d, v11.2d }, [x13]
	fmla	v0.2d, v28.2d, v24.2d
	fmla	v0.2d, v29.2d, v25.2d
	fmla	v16.2d, v29.2d, v24.2d
	fmls	v16.2d, v28.2d, v25.2d
	ld2	{ v24.2d, v25.2d }, [x17]
	ld2	{ v28.2d, v29.2d }, [x3]
	fmla	v1.2d, v30.2d, v26.2d
	fmla	v1.2d, v31.2d, v27.2d
	fmla	v17.2d, v31.2d, v26.2d
	fmls	v17.2d, v30.2d, v27.2d
	ld2	{ v26.2d, v27.2d }, [x14]
	ld2	{ v30.2d, v31.2d }, [x15]
	fmla	v4.2d, v28.2d, v10.2d
	fmla	v4.2d, v29.2d, v11.2d
	fmla	v20.2d, v29.2d, v10.2d
	fmls	v20.2d, v28.2d, v11.2d
	ld2	{ v28.2d, v29.2d }, [x4]
	ld2	{ v10.2d, v11.2d }, [x5]
	fmla	v2.2d, v24.2d, v8.2d
	fmla	v2.2d, v25.2d, v9.2d
	fmla	v18.2d, v25.2d, v8.2d
	fmls	v18.2d, v24.2d, v9.2d
	ld2	{ v24.2d, v25.2d }, [x7]
	fmla	v5.2d, v10.2d, v30.2d
	fmla	v5.2d, v11.2d, v31.2d
	ld2	{ v8.2d, v9.2d }, [x10]
	fmla	v21.2d, v11.2d, v30.2d
	fmls	v21.2d, v10.2d, v31.2d
	ld2	{ v30.2d, v31.2d }, [x6]
	fmla	v3.2d, v28.2d, v26.2d
	fmla	v3.2d, v29.2d, v27.2d
	ld2	{ v10.2d, v11.2d }, [x16]
	fmla	v19.2d, v29.2d, v26.2d
	fmls	v19.2d, v28.2d, v27.2d
	fmla	v6.2d, v30.2d, v24.2d
	fmla	v7.2d, v10.2d, v8.2d
	fmla	v7.2d, v11.2d, v9.2d
	fmla	v6.2d, v31.2d, v25.2d
	fmla	v22.2d, v31.2d, v24.2d
	fmla	v23.2d, v11.2d, v8.2d
	fmls	v23.2d, v10.2d, v9.2d
	fmls	v22.2d, v30.2d, v25.2d
	add	x9, x9, #256
	mov	x10, x11
	b	LBB0_1
LBB0_3:                                 ; %L236
	add	x11, x10, #4
	cmp	x11, x2
	b.gt	LBB0_5
; %bb.4:                                ; %guard_pass288
	ldr	x11, [x0]
	add	x11, x11, x9
	ld2	{ v24.2d, v25.2d }, [x11], #32
	ldr	x12, [x1]
	ld2	{ v26.2d, v27.2d }, [x11]
	add	x11, x12, x9
	ld2	{ v28.2d, v29.2d }, [x11], #32
	ld2	{ v30.2d, v31.2d }, [x11]
	fmla	v1.2d, v30.2d, v26.2d
	fmla	v0.2d, v28.2d, v24.2d
	fmla	v0.2d, v29.2d, v25.2d
	fmla	v1.2d, v31.2d, v27.2d
	fmla	v17.2d, v31.2d, v26.2d
	fmla	v16.2d, v29.2d, v24.2d
	fmls	v16.2d, v28.2d, v25.2d
	fmls	v17.2d, v30.2d, v27.2d
LBB0_5:                                 ; %L278
	add	x11, x10, #8
	cmp	x11, x2
	b.gt	LBB0_7
; %bb.6:                                ; %guard_pass308
	ldr	x11, [x0]
	add	x11, x11, x9
	add	x12, x11, #64
	ld2	{ v24.2d, v25.2d }, [x12]
	add	x11, x11, #96
	ld2	{ v26.2d, v27.2d }, [x11]
	ldr	x11, [x1]
	add	x11, x11, x9
	add	x12, x11, #64
	ld2	{ v28.2d, v29.2d }, [x12]
	add	x11, x11, #96
	ld2	{ v30.2d, v31.2d }, [x11]
	fmla	v2.2d, v28.2d, v24.2d
	fmla	v4.2d, v30.2d, v26.2d
	fmla	v4.2d, v31.2d, v27.2d
	fmla	v2.2d, v29.2d, v25.2d
	fmla	v18.2d, v29.2d, v24.2d
	fmla	v20.2d, v31.2d, v26.2d
	fmls	v20.2d, v30.2d, v27.2d
	fmls	v18.2d, v28.2d, v25.2d
LBB0_7:                                 ; %L323
	add	x11, x10, #12
	cmp	x11, x2
	b.gt	LBB0_9
; %bb.8:                                ; %guard_pass328
	ldr	x11, [x0]
	add	x11, x11, x9
	add	x12, x11, #128
	ld2	{ v24.2d, v25.2d }, [x12]
	add	x11, x11, #160
	ld2	{ v26.2d, v27.2d }, [x11]
	ldr	x11, [x1]
	add	x11, x11, x9
	add	x12, x11, #128
	ld2	{ v28.2d, v29.2d }, [x12]
	add	x11, x11, #160
	ld2	{ v30.2d, v31.2d }, [x11]
	fmla	v3.2d, v28.2d, v24.2d
	fmla	v5.2d, v30.2d, v26.2d
	fmla	v5.2d, v31.2d, v27.2d
	fmla	v3.2d, v29.2d, v25.2d
	fmla	v19.2d, v29.2d, v24.2d
	fmla	v21.2d, v31.2d, v26.2d
	fmls	v21.2d, v30.2d, v27.2d
	fmls	v19.2d, v28.2d, v25.2d
LBB0_9:                                 ; %pass
	sub	x11, x2, x10
	add	x12, x11, #3
	cmp	x11, #0
	csel	x11, x12, x11, lt
	and	x12, x11, #0xfffffffffffffffc
	add	x10, x12, x10
	add	x10, x10, #1
	movi	d25, #0000000000000000
	movi	d24, #0000000000000000
	cmp	x10, x2
	b.gt	LBB0_12
; %bb.10:                               ; %L544.lr.ph
	asr	x11, x11, #2
	ldr	x12, [x0]
	ldr	x13, [x1]
	lsl	x14, x11, #6
	add	x11, x13, x9
	add	x11, x11, x14
	add	x11, x11, #8
	add	x9, x12, x9
	add	x9, x9, x14
	add	x9, x9, #8
LBB0_11:                                ; %L544
                                        ; =>This Inner Loop Header: Depth=1
	ldp	d26, d27, [x9, #-8]
	ldp	d28, d29, [x11, #-8]
	fmadd	d25, d26, d28, d25
	fmadd	d25, d27, d29, d25
	fmadd	d24, d26, d29, d24
	fmsub	d24, d27, d28, d24
	add	x10, x10, #1
	add	x11, x11, #16
	add	x9, x9, #16
	cmp	x10, x2
	b.le	LBB0_11
LBB0_12:                                ; %L546
	fadd	v17.2d, v17.2d, v20.2d
	fadd	v16.2d, v16.2d, v18.2d
	fadd	v18.2d, v21.2d, v23.2d
	fadd	v19.2d, v19.2d, v22.2d
	fadd	v16.2d, v16.2d, v19.2d
	fadd	v17.2d, v17.2d, v18.2d
	fadd	v16.2d, v16.2d, v17.2d
	faddp	d16, v16.2d
	fadd	v1.2d, v1.2d, v4.2d
	fadd	v0.2d, v0.2d, v2.2d
	fadd	v2.2d, v5.2d, v7.2d
	fadd	v3.2d, v3.2d, v6.2d
	fadd	v0.2d, v0.2d, v3.2d
	fadd	v1.2d, v1.2d, v2.2d
	fadd	v0.2d, v0.2d, v1.2d
	faddp	d0, v0.2d
	fadd	d0, d0, d25
	fadd	d1, d16, d24
	stp	d0, d1, [x8]
	ldp	d9, d8, [sp, #16]               ; 16-byte Folded Reload
	ldp	d11, d10, [sp], #32             ; 16-byte Folded Reload
	ret
                                        ; -- End function
	.section	__DATA,__const
	.p2align	3, 0x0                          ; @"+Main.Base.Complex#4692"
"l_+Main.Base.Complex#4692":
	.quad	"l_+Main.Base.Complex#4692.jit"

.set "l_+Main.Base.Complex#4692.jit", 5131419376
.subsections_via_symbols
