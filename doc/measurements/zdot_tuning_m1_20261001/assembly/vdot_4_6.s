	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	_julia_vdot_4904                ; -- Begin function julia_vdot_4904
	.p2align	2
_julia_vdot_4904:                       ; @julia_vdot_4904
; Function Signature: vdot(Base.Val{4}, Base.Val{6}, InnerBLAS.UnitStride, InnerBLAS.ConjTrans, Array{Base.Complex{Float64}, 1}, Array{Base.Complex{Float64}, 1}, Int64)
; %bb.0:                                ; %guard_exit259
	;DEBUG_VALUE: vdot:x <- [$x0+0]
	;DEBUG_VALUE: vdot:x <- [$x0+0]
	;DEBUG_VALUE: vdot:y <- [$x1+0]
	;DEBUG_VALUE: vdot:y <- [$x1+0]
	;DEBUG_VALUE: vdot:n <- $x2
	;DEBUG_VALUE: vdot:n <- $x2
	sub	sp, sp, #128
	stp	d15, d14, [sp, #64]             ; 16-byte Folded Spill
	stp	d13, d12, [sp, #80]             ; 16-byte Folded Spill
	stp	d11, d10, [sp, #96]             ; 16-byte Folded Spill
	stp	d9, d8, [sp, #112]              ; 16-byte Folded Spill
	mov	x10, #0                         ; =0x0
	movi	v0.2d, #0000000000000000
	stp	q0, q0, [sp, #32]               ; 32-byte Folded Spill
	movi	v16.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	mov	w9, #192                        ; =0xc0
	movi	v6.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	stp	q0, q0, [sp]                    ; 32-byte Folded Spill
	movi	v20.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v23.2d, #0000000000000000
	movi	v24.2d, #0000000000000000
	movi	v22.2d, #0000000000000000
	movi	v27.2d, #0000000000000000
	movi	v25.2d, #0000000000000000
	movi	v26.2d, #0000000000000000
	movi	v29.2d, #0000000000000000
	movi	v30.2d, #0000000000000000
	movi	v28.2d, #0000000000000000
	movi	v31.2d, #0000000000000000
LBB0_1:                                 ; %L27
                                        ; =>This Inner Loop Header: Depth=1
	add	x11, x10, #24
	cmp	x11, x2
	b.gt	LBB0_3
; %bb.2:                                ; %guard_exit264
                                        ;   in Loop: Header=BB0_1 Depth=1
	ldr	x10, [x0]
	add	x12, x10, x9
	sub	x10, x12, #192
	ld2	{ v8.2d, v9.2d }, [x10]
	sub	x10, x12, #160
	ld2	{ v10.2d, v11.2d }, [x10]
	ldr	x10, [x1]
	add	x10, x10, x9
	sub	x13, x10, #192
	ld2	{ v12.2d, v13.2d }, [x13]
	sub	x13, x10, #160
	ld2	{ v14.2d, v15.2d }, [x13]
	ldp	q1, q0, [sp, #32]               ; 32-byte Folded Reload
	fmla	v0.2d, v12.2d, v8.2d
	fmla	v1.2d, v14.2d, v10.2d
	fmla	v1.2d, v15.2d, v11.2d
	fmla	v0.2d, v13.2d, v9.2d
	stp	q1, q0, [sp, #32]               ; 32-byte Folded Spill
	fmla	v20.2d, v13.2d, v8.2d
	fmla	v21.2d, v15.2d, v10.2d
	fmls	v21.2d, v14.2d, v11.2d
	sub	x13, x12, #128
	ld2	{ v0.2d, v1.2d }, [x13]
	fmls	v20.2d, v12.2d, v9.2d
	sub	x13, x12, #96
	ld2	{ v10.2d, v11.2d }, [x13]
	sub	x13, x10, #128
	ld2	{ v2.2d, v3.2d }, [x13]
	sub	x13, x10, #96
	ld2	{ v14.2d, v15.2d }, [x13]
	fmla	v16.2d, v2.2d, v0.2d
	fmla	v4.2d, v14.2d, v10.2d
	fmla	v4.2d, v15.2d, v11.2d
	sub	x13, x12, #64
	ld2	{ v8.2d, v9.2d }, [x13]
	fmla	v24.2d, v15.2d, v10.2d
	sub	x13, x12, #32
	ld2	{ v12.2d, v13.2d }, [x13]
	fmls	v24.2d, v14.2d, v11.2d
	sub	x13, x10, #64
	ld2	{ v10.2d, v11.2d }, [x13]
	fmla	v16.2d, v3.2d, v1.2d
	sub	x13, x10, #32
	ld2	{ v14.2d, v15.2d }, [x13]
	fmla	v23.2d, v3.2d, v0.2d
	fmls	v23.2d, v2.2d, v1.2d
	add	x13, x12, #64
	add	x14, x12, #96
	add	x15, x12, #128
	add	x16, x12, #160
	ld2	{ v0.2d, v1.2d }, [x12], #32
	fmla	v5.2d, v14.2d, v12.2d
	fmla	v5.2d, v15.2d, v13.2d
	ld2	{ v2.2d, v3.2d }, [x12]
	fmla	v27.2d, v15.2d, v12.2d
	fmls	v27.2d, v14.2d, v13.2d
	add	x12, x10, #64
	add	x17, x10, #96
	add	x3, x10, #128
	add	x4, x10, #160
	ld2	{ v12.2d, v13.2d }, [x10], #32
	ld2	{ v14.2d, v15.2d }, [x10]
	fmla	v19.2d, v10.2d, v8.2d
	fmla	v19.2d, v11.2d, v9.2d
	fmla	v22.2d, v11.2d, v8.2d
	fmls	v22.2d, v10.2d, v9.2d
	ld2	{ v8.2d, v9.2d }, [x13]
	ld2	{ v10.2d, v11.2d }, [x14]
	fmla	v6.2d, v12.2d, v0.2d
	fmla	v6.2d, v13.2d, v1.2d
	fmla	v25.2d, v13.2d, v0.2d
	fmls	v25.2d, v12.2d, v1.2d
	ld2	{ v0.2d, v1.2d }, [x12]
	ld2	{ v12.2d, v13.2d }, [x17]
	fmla	v7.2d, v14.2d, v2.2d
	fmla	v7.2d, v15.2d, v3.2d
	fmla	v26.2d, v15.2d, v2.2d
	fmls	v26.2d, v14.2d, v3.2d
	ld2	{ v2.2d, v3.2d }, [x15]
	fmla	v18.2d, v12.2d, v10.2d
	fmla	v18.2d, v13.2d, v11.2d
	ld2	{ v14.2d, v15.2d }, [x16]
	fmla	v30.2d, v13.2d, v10.2d
	fmls	v30.2d, v12.2d, v11.2d
	ld2	{ v10.2d, v11.2d }, [x3]
	fmla	v17.2d, v0.2d, v8.2d
	fmla	v17.2d, v1.2d, v9.2d
	ld2	{ v12.2d, v13.2d }, [x4]
	fmla	v29.2d, v1.2d, v8.2d
	fmls	v29.2d, v0.2d, v9.2d
	ldp	q1, q0, [sp]                    ; 32-byte Folded Reload
	fmla	v0.2d, v10.2d, v2.2d
	fmla	v1.2d, v12.2d, v14.2d
	fmla	v1.2d, v13.2d, v15.2d
	fmla	v0.2d, v11.2d, v3.2d
	stp	q1, q0, [sp]                    ; 32-byte Folded Spill
	fmla	v28.2d, v11.2d, v2.2d
	fmla	v31.2d, v13.2d, v14.2d
	fmls	v31.2d, v12.2d, v15.2d
	fmls	v28.2d, v10.2d, v3.2d
	add	x9, x9, #384
	mov	x10, x11
	b	LBB0_1
LBB0_3:                                 ; %L346
	add	x11, x10, #4
	cmp	x11, x2
	b.le	LBB0_5
; %bb.4:
	ldp	q15, q14, [sp, #32]             ; 32-byte Folded Reload
	b	LBB0_6
LBB0_5:                                 ; %guard_pass398
	ldr	x11, [x0]
	add	x11, x11, x9
	sub	x12, x11, #192
	ld2	{ v0.2d, v1.2d }, [x12]
	sub	x11, x11, #160
	ld2	{ v2.2d, v3.2d }, [x11]
	ldr	x11, [x1]
	add	x11, x11, x9
	sub	x12, x11, #192
	ld2	{ v8.2d, v9.2d }, [x12]
	sub	x11, x11, #160
	ld2	{ v10.2d, v11.2d }, [x11]
	ldp	q15, q14, [sp, #32]             ; 32-byte Folded Reload
	fmla	v14.2d, v8.2d, v0.2d
	fmla	v15.2d, v10.2d, v2.2d
	fmla	v15.2d, v11.2d, v3.2d
	fmla	v14.2d, v9.2d, v1.2d
	fmla	v20.2d, v9.2d, v0.2d
	fmla	v21.2d, v11.2d, v2.2d
	fmls	v21.2d, v10.2d, v3.2d
	fmls	v20.2d, v8.2d, v1.2d
LBB0_6:                                 ; %L388
	add	x11, x10, #8
	cmp	x11, x2
	b.gt	LBB0_8
; %bb.7:                                ; %guard_pass418
	ldr	x11, [x0]
	add	x11, x11, x9
	sub	x12, x11, #128
	ld2	{ v0.2d, v1.2d }, [x12]
	sub	x11, x11, #96
	ld2	{ v2.2d, v3.2d }, [x11]
	ldr	x11, [x1]
	add	x11, x11, x9
	sub	x12, x11, #128
	ld2	{ v8.2d, v9.2d }, [x12]
	sub	x11, x11, #96
	ld2	{ v10.2d, v11.2d }, [x11]
	fmla	v16.2d, v8.2d, v0.2d
	fmla	v4.2d, v10.2d, v2.2d
	fmla	v4.2d, v11.2d, v3.2d
	fmla	v16.2d, v9.2d, v1.2d
	fmla	v23.2d, v9.2d, v0.2d
	fmla	v24.2d, v11.2d, v2.2d
	fmls	v24.2d, v10.2d, v3.2d
	fmls	v23.2d, v8.2d, v1.2d
LBB0_8:                                 ; %L433
	add	x11, x10, #12
	cmp	x11, x2
	b.gt	LBB0_10
; %bb.9:                                ; %guard_pass438
	ldr	x11, [x0]
	add	x11, x11, x9
	sub	x12, x11, #64
	ld2	{ v0.2d, v1.2d }, [x12]
	sub	x11, x11, #32
	ld2	{ v2.2d, v3.2d }, [x11]
	ldr	x11, [x1]
	add	x11, x11, x9
	sub	x12, x11, #64
	ld2	{ v8.2d, v9.2d }, [x12]
	sub	x11, x11, #32
	ld2	{ v10.2d, v11.2d }, [x11]
	fmla	v19.2d, v8.2d, v0.2d
	fmla	v5.2d, v10.2d, v2.2d
	fmla	v5.2d, v11.2d, v3.2d
	fmla	v19.2d, v9.2d, v1.2d
	fmla	v22.2d, v9.2d, v0.2d
	fmla	v27.2d, v11.2d, v2.2d
	fmls	v27.2d, v10.2d, v3.2d
	fmls	v22.2d, v8.2d, v1.2d
LBB0_10:                                ; %L478
	add	x11, x10, #16
	cmp	x11, x2
	b.gt	LBB0_12
; %bb.11:                               ; %guard_pass458
	ldr	x11, [x0]
	add	x11, x11, x9
	ld2	{ v0.2d, v1.2d }, [x11], #32
	ldr	x12, [x1]
	ld2	{ v2.2d, v3.2d }, [x11]
	add	x11, x12, x9
	ld2	{ v8.2d, v9.2d }, [x11], #32
	ld2	{ v10.2d, v11.2d }, [x11]
	fmla	v7.2d, v10.2d, v2.2d
	fmla	v6.2d, v8.2d, v0.2d
	fmla	v6.2d, v9.2d, v1.2d
	fmla	v7.2d, v11.2d, v3.2d
	fmla	v26.2d, v11.2d, v2.2d
	fmla	v25.2d, v9.2d, v0.2d
	fmls	v25.2d, v8.2d, v1.2d
	fmls	v26.2d, v10.2d, v3.2d
LBB0_12:                                ; %L523
	add	x11, x10, #20
	cmp	x11, x2
	b.gt	LBB0_14
; %bb.13:                               ; %guard_pass478
	ldr	x11, [x0]
	add	x11, x11, x9
	add	x12, x11, #64
	ld2	{ v0.2d, v1.2d }, [x12]
	add	x11, x11, #96
	ld2	{ v2.2d, v3.2d }, [x11]
	ldr	x11, [x1]
	add	x11, x11, x9
	add	x12, x11, #64
	ld2	{ v8.2d, v9.2d }, [x12]
	add	x11, x11, #96
	ld2	{ v10.2d, v11.2d }, [x11]
	fmla	v17.2d, v8.2d, v0.2d
	fmla	v18.2d, v10.2d, v2.2d
	fmla	v18.2d, v11.2d, v3.2d
	fmla	v17.2d, v9.2d, v1.2d
	fmla	v29.2d, v9.2d, v0.2d
	fmla	v30.2d, v11.2d, v2.2d
	fmls	v30.2d, v10.2d, v3.2d
	fmls	v29.2d, v8.2d, v1.2d
LBB0_14:                                ; %pass
	sub	x11, x2, x10
	add	x12, x11, #3
	cmp	x11, #0
	csel	x11, x12, x11, lt
	and	x12, x11, #0xfffffffffffffffc
	add	x10, x12, x10
	add	x10, x10, #1
	movi	d9, #0000000000000000
	movi	d8, #0000000000000000
	cmp	x10, x2
	b.gt	LBB0_17
; %bb.15:                               ; %L752.lr.ph
	asr	x11, x11, #2
	ldr	x12, [x0]
	ldr	x13, [x1]
	lsl	x14, x11, #6
	add	x11, x13, x9
	add	x11, x11, x14
	sub	x11, x11, #184
	add	x9, x12, x9
	add	x9, x9, x14
	sub	x9, x9, #184
LBB0_16:                                ; %L752
                                        ; =>This Inner Loop Header: Depth=1
	ldp	d10, d11, [x9, #-8]
	ldp	d12, d13, [x11, #-8]
	fmadd	d9, d10, d12, d9
	fmadd	d9, d11, d13, d9
	fmadd	d8, d10, d13, d8
	fmsub	d8, d11, d12, d8
	add	x10, x10, #1
	add	x11, x11, #16
	add	x9, x9, #16
	cmp	x10, x2
	b.le	LBB0_16
LBB0_17:                                ; %L754
	fadd	v20.2d, v20.2d, v23.2d
	fadd	v21.2d, v21.2d, v24.2d
	fadd	v21.2d, v21.2d, v27.2d
	fadd	v20.2d, v20.2d, v22.2d
	fadd	v22.2d, v25.2d, v29.2d
	fadd	v23.2d, v26.2d, v30.2d
	fadd	v23.2d, v23.2d, v31.2d
	fadd	v22.2d, v22.2d, v28.2d
	fadd	v20.2d, v20.2d, v22.2d
	fadd	v21.2d, v21.2d, v23.2d
	fadd	v20.2d, v20.2d, v21.2d
	faddp	d20, v20.2d
	fadd	v0.2d, v14.2d, v16.2d
	fadd	v1.2d, v15.2d, v4.2d
	fadd	v1.2d, v1.2d, v5.2d
	fadd	v0.2d, v0.2d, v19.2d
	fadd	v2.2d, v6.2d, v17.2d
	fadd	v3.2d, v7.2d, v18.2d
	ldp	q5, q4, [sp]                    ; 32-byte Folded Reload
	fadd	v3.2d, v3.2d, v5.2d
	fadd	v2.2d, v2.2d, v4.2d
	fadd	v0.2d, v0.2d, v2.2d
	fadd	v1.2d, v1.2d, v3.2d
	fadd	v0.2d, v0.2d, v1.2d
	faddp	d0, v0.2d
	fadd	d0, d0, d9
	fadd	d1, d20, d8
	stp	d0, d1, [x8]
	ldp	d9, d8, [sp, #112]              ; 16-byte Folded Reload
	ldp	d11, d10, [sp, #96]             ; 16-byte Folded Reload
	ldp	d13, d12, [sp, #80]             ; 16-byte Folded Reload
	ldp	d15, d14, [sp, #64]             ; 16-byte Folded Reload
	add	sp, sp, #128
	ret
                                        ; -- End function
	.section	__DATA,__const
	.p2align	3, 0x0                          ; @"+Main.Base.Complex#4906"
"l_+Main.Base.Complex#4906":
	.quad	"l_+Main.Base.Complex#4906.jit"

.set "l_+Main.Base.Complex#4906.jit", 5131419376
.subsections_via_symbols
