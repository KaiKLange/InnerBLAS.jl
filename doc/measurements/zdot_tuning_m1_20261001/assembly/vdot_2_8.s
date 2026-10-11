	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	_julia_vdot_6062                ; -- Begin function julia_vdot_6062
	.p2align	2
_julia_vdot_6062:                       ; @julia_vdot_6062
; Function Signature: vdot(Base.Val{2}, Base.Val{8}, InnerBLAS.UnitStride, InnerBLAS.ConjTrans, Array{Base.Complex{Float64}, 1}, Array{Base.Complex{Float64}, 1}, Int64)
; %bb.0:                                ; %guard_exit329
	;DEBUG_VALUE: vdot:x <- [$x0+0]
	;DEBUG_VALUE: vdot:x <- [$x0+0]
	;DEBUG_VALUE: vdot:y <- [$x1+0]
	;DEBUG_VALUE: vdot:y <- [$x1+0]
	;DEBUG_VALUE: vdot:n <- $x2
	;DEBUG_VALUE: vdot:n <- $x2
	sub	sp, sp, #288
	stp	x28, x27, [sp, #256]            ; 16-byte Folded Spill
	stp	x20, x19, [sp, #272]            ; 16-byte Folded Spill
	mov	x10, #0                         ; =0x0
	mov	x9, #0                          ; =0x0
	movi	v0.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v22.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v23.2d, #0000000000000000
LBB0_1:                                 ; %L35
                                        ; =>This Inner Loop Header: Depth=1
	stp	q7, q16, [sp, #128]
	stp	q17, q19, [sp, #160]
	stp	q18, q20, [sp, #192]
	stp	q21, q23, [sp, #224]
	stp	q1, q2, [sp, #16]
	stp	q4, q3, [sp, #48]
	stp	q5, q6, [sp, #80]
	add	x11, x10, #16
	str	q22, [sp, #112]
	cmp	x11, x2
	b.gt	LBB0_3
; %bb.2:                                ; %guard_exit334
                                        ;   in Loop: Header=BB0_1 Depth=1
	ldr	x10, [x0]
	add	x10, x10, x9
	add	x12, x10, #64
	add	x13, x10, #96
	add	x14, x10, #128
	add	x15, x10, #160
	mov	x17, x10
	ld2	{ v22.2d, v23.2d }, [x17], #32
	ldr	x16, [x1]
	add	x3, x16, x9
	add	x4, x3, #64
	add	x5, x3, #96
	add	x6, x3, #128
	add	x16, x3, #160
	mov	x7, x3
	ld2	{ v24.2d, v25.2d }, [x7], #32
	add	x19, x10, #192
	add	x20, x3, #192
	ld2	{ v26.2d, v27.2d }, [x17]
	add	x10, x10, #224
	add	x17, x3, #224
	ld2	{ v28.2d, v29.2d }, [x7]
	ld2	{ v30.2d, v31.2d }, [x12]
	fmla	v0.2d, v24.2d, v22.2d
	fmla	v0.2d, v25.2d, v23.2d
	fmla	v7.2d, v25.2d, v22.2d
	fmls	v7.2d, v24.2d, v23.2d
	ld2	{ v22.2d, v23.2d }, [x4]
	ld2	{ v24.2d, v25.2d }, [x13]
	fmla	v1.2d, v28.2d, v26.2d
	fmla	v1.2d, v29.2d, v27.2d
	fmla	v16.2d, v29.2d, v26.2d
	fmls	v16.2d, v28.2d, v27.2d
	ld2	{ v26.2d, v27.2d }, [x5]
	ld2	{ v28.2d, v29.2d }, [x14]
	fmla	v2.2d, v22.2d, v30.2d
	fmla	v2.2d, v23.2d, v31.2d
	fmla	v17.2d, v23.2d, v30.2d
	fmls	v17.2d, v22.2d, v31.2d
	ld2	{ v22.2d, v23.2d }, [x6]
	ld2	{ v30.2d, v31.2d }, [x15]
	fmla	v4.2d, v26.2d, v24.2d
	fmla	v4.2d, v27.2d, v25.2d
	fmla	v19.2d, v27.2d, v24.2d
	fmls	v19.2d, v26.2d, v25.2d
	fmla	v3.2d, v22.2d, v28.2d
	fmla	v3.2d, v23.2d, v29.2d
	fmla	v18.2d, v23.2d, v28.2d
	fmls	v18.2d, v22.2d, v29.2d
	ld2	{ v22.2d, v23.2d }, [x16]
	fmla	v5.2d, v22.2d, v30.2d
	fmla	v5.2d, v23.2d, v31.2d
	fmla	v20.2d, v23.2d, v30.2d
	fmls	v20.2d, v22.2d, v31.2d
	ld2	{ v22.2d, v23.2d }, [x19]
	ld2	{ v24.2d, v25.2d }, [x20]
	fmla	v6.2d, v24.2d, v22.2d
	fmla	v6.2d, v25.2d, v23.2d
	fmla	v21.2d, v25.2d, v22.2d
	fmls	v21.2d, v24.2d, v23.2d
	ld2	{ v24.2d, v25.2d }, [x10]
	ld2	{ v26.2d, v27.2d }, [x17]
	ldr	q22, [sp, #112]
	fmla	v22.2d, v26.2d, v24.2d
	fmla	v22.2d, v27.2d, v25.2d
	ldr	q23, [sp, #240]
	fmla	v23.2d, v27.2d, v24.2d
	fmls	v23.2d, v26.2d, v25.2d
	add	x9, x9, #256
	mov	x10, x11
	b	LBB0_1
LBB0_3:                                 ; %L456
	add	x11, x10, #2
	cmp	x11, x2
	b.gt	LBB0_5
; %bb.4:                                ; %guard_pass508
	ldr	x11, [x0]
	add	x11, x11, x9
	ld2	{ v24.2d, v25.2d }, [x11]
	ldr	x11, [x1]
	add	x11, x11, x9
	ld2	{ v26.2d, v27.2d }, [x11]
	fmla	v0.2d, v26.2d, v24.2d
	fmla	v0.2d, v27.2d, v25.2d
	fmla	v7.2d, v27.2d, v24.2d
	fmls	v7.2d, v26.2d, v25.2d
LBB0_5:                                 ; %L498
	add	x11, x10, #4
	cmp	x11, x2
	b.gt	LBB0_7
; %bb.6:                                ; %guard_pass528
	ldr	x11, [x0]
	add	x11, x11, x9
	add	x11, x11, #32
	ld2	{ v24.2d, v25.2d }, [x11]
	ldr	x11, [x1]
	add	x11, x11, x9
	add	x11, x11, #32
	ld2	{ v26.2d, v27.2d }, [x11]
	fmla	v1.2d, v26.2d, v24.2d
	fmla	v1.2d, v27.2d, v25.2d
	fmla	v16.2d, v27.2d, v24.2d
	fmls	v16.2d, v26.2d, v25.2d
LBB0_7:                                 ; %L543
	add	x11, x10, #6
	cmp	x11, x2
	b.gt	LBB0_9
; %bb.8:                                ; %guard_pass548
	ldr	x11, [x0]
	add	x11, x11, x9
	add	x11, x11, #64
	ld2	{ v24.2d, v25.2d }, [x11]
	ldr	x11, [x1]
	add	x11, x11, x9
	add	x11, x11, #64
	ld2	{ v26.2d, v27.2d }, [x11]
	fmla	v2.2d, v26.2d, v24.2d
	fmla	v2.2d, v27.2d, v25.2d
	fmla	v17.2d, v27.2d, v24.2d
	fmls	v17.2d, v26.2d, v25.2d
LBB0_9:                                 ; %L588
	add	x11, x10, #8
	cmp	x11, x2
	b.gt	LBB0_11
; %bb.10:                               ; %guard_pass568
	ldr	x11, [x0]
	add	x11, x11, x9
	add	x11, x11, #96
	ld2	{ v24.2d, v25.2d }, [x11]
	ldr	x11, [x1]
	add	x11, x11, x9
	add	x11, x11, #96
	ld2	{ v26.2d, v27.2d }, [x11]
	fmla	v4.2d, v26.2d, v24.2d
	fmla	v4.2d, v27.2d, v25.2d
	fmla	v19.2d, v27.2d, v24.2d
	fmls	v19.2d, v26.2d, v25.2d
LBB0_11:                                ; %L633
	add	x11, x10, #10
	cmp	x11, x2
	b.gt	LBB0_13
; %bb.12:                               ; %guard_pass588
	ldr	x11, [x0]
	add	x11, x11, x9
	add	x11, x11, #128
	ld2	{ v24.2d, v25.2d }, [x11]
	ldr	x11, [x1]
	add	x11, x11, x9
	add	x11, x11, #128
	ld2	{ v26.2d, v27.2d }, [x11]
	fmla	v3.2d, v26.2d, v24.2d
	fmla	v3.2d, v27.2d, v25.2d
	fmla	v18.2d, v27.2d, v24.2d
	fmls	v18.2d, v26.2d, v25.2d
LBB0_13:                                ; %L678
	add	x11, x10, #12
	cmp	x11, x2
	b.gt	LBB0_15
; %bb.14:                               ; %guard_pass608
	ldr	x11, [x0]
	add	x11, x11, x9
	add	x11, x11, #160
	ld2	{ v24.2d, v25.2d }, [x11]
	ldr	x11, [x1]
	add	x11, x11, x9
	add	x11, x11, #160
	ld2	{ v26.2d, v27.2d }, [x11]
	fmla	v5.2d, v26.2d, v24.2d
	fmla	v5.2d, v27.2d, v25.2d
	fmla	v20.2d, v27.2d, v24.2d
	fmls	v20.2d, v26.2d, v25.2d
LBB0_15:                                ; %L723
	add	x11, x10, #14
	cmp	x11, x2
	b.gt	LBB0_17
; %bb.16:                               ; %guard_pass628
	ldr	x11, [x0]
	add	x11, x11, x9
	add	x11, x11, #192
	ld2	{ v24.2d, v25.2d }, [x11]
	ldr	x11, [x1]
	add	x11, x11, x9
	add	x11, x11, #192
	ld2	{ v26.2d, v27.2d }, [x11]
	fmla	v6.2d, v26.2d, v24.2d
	fmla	v6.2d, v27.2d, v25.2d
	fmla	v21.2d, v27.2d, v24.2d
	fmls	v21.2d, v26.2d, v25.2d
LBB0_17:                                ; %pass
	sub	x11, x2, x10
	cmp	x11, #0
	cinc	x11, x11, lt
	and	x12, x11, #0xfffffffffffffffe
	add	x10, x12, x10
	add	x10, x10, #1
	movi	d25, #0000000000000000
	movi	d24, #0000000000000000
	cmp	x10, x2
	b.gt	LBB0_20
; %bb.18:                               ; %L952.lr.ph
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
LBB0_19:                                ; %L952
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
	b.le	LBB0_19
LBB0_20:                                ; %L954
	fadd	v7.2d, v7.2d, v16.2d
	fadd	v16.2d, v17.2d, v19.2d
	fadd	v7.2d, v7.2d, v16.2d
	fadd	v16.2d, v18.2d, v20.2d
	fadd	v17.2d, v21.2d, v23.2d
	fadd	v16.2d, v16.2d, v17.2d
	fadd	v7.2d, v7.2d, v16.2d
	faddp	d7, v7.2d
	fadd	v0.2d, v0.2d, v1.2d
	fadd	v1.2d, v2.2d, v4.2d
	fadd	v0.2d, v0.2d, v1.2d
	fadd	v1.2d, v3.2d, v5.2d
	fadd	v2.2d, v6.2d, v22.2d
	fadd	v1.2d, v1.2d, v2.2d
	fadd	v0.2d, v0.2d, v1.2d
	faddp	d0, v0.2d
	fadd	d0, d0, d25
	fadd	d1, d7, d24
	stp	d0, d1, [x8]
	ldp	x20, x19, [sp, #272]            ; 16-byte Folded Reload
	ldp	x28, x27, [sp, #256]            ; 16-byte Folded Reload
	add	sp, sp, #288
	ret
                                        ; -- End function
	.section	__DATA,__const
	.p2align	3, 0x0                          ; @"+Main.Base.Complex#6064"
"l_+Main.Base.Complex#6064":
	.quad	"l_+Main.Base.Complex#6064.jit"

.set "l_+Main.Base.Complex#6064.jit", 5131419376
.subsections_via_symbols
