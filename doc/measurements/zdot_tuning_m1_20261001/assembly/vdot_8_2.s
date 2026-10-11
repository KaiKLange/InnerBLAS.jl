	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	_julia_vdot_3873                ; -- Begin function julia_vdot_3873
	.p2align	2
_julia_vdot_3873:                       ; @julia_vdot_3873
; Function Signature: vdot(Base.Val{8}, Base.Val{2}, InnerBLAS.UnitStride, InnerBLAS.ConjTrans, Array{Base.Complex{Float64}, 1}, Array{Base.Complex{Float64}, 1}, Int64)
; %bb.0:                                ; %guard_exit119
	;DEBUG_VALUE: vdot:x <- [$x0+0]
	;DEBUG_VALUE: vdot:x <- [$x0+0]
	;DEBUG_VALUE: vdot:y <- [$x1+0]
	;DEBUG_VALUE: vdot:y <- [$x1+0]
	;DEBUG_VALUE: vdot:n <- $x2
	;DEBUG_VALUE: vdot:n <- $x2
	sub	sp, sp, #176
	stp	d15, d14, [sp, #96]             ; 16-byte Folded Spill
	stp	d13, d12, [sp, #112]            ; 16-byte Folded Spill
	stp	d11, d10, [sp, #128]            ; 16-byte Folded Spill
	stp	d9, d8, [sp, #144]              ; 16-byte Folded Spill
	stp	x28, x27, [sp, #160]            ; 16-byte Folded Spill
	mov	x10, #0                         ; =0x0
	mov	x9, #0                          ; =0x0
	movi	v0.2d, #0000000000000000
	stp	q0, q0, [sp, #32]               ; 32-byte Folded Spill
	stp	q0, q0, [sp, #64]               ; 32-byte Folded Spill
	movi	v7.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v23.2d, #0000000000000000
	movi	v22.2d, #0000000000000000
	movi	v10.2d, #0000000000000000
LBB0_1:                                 ; %L11
                                        ; =>This Inner Loop Header: Depth=1
	add	x11, x10, #16
	cmp	x11, x2
	b.gt	LBB0_3
; %bb.2:                                ; %guard_exit124
                                        ;   in Loop: Header=BB0_1 Depth=1
	ldr	x10, [x0]
	add	x10, x10, x9
	mov	x12, x10
	ld2	{ v28.2d, v29.2d }, [x12], #32
	ld2	{ v2.2d, v3.2d }, [x12]
	mov	x12, sp
	st1	{ v2.2d, v3.2d }, [x12]         ; 32-byte Folded Spill
	add	x12, x10, #64
	ld2	{ v26.2d, v27.2d }, [x12]
	add	x12, x10, #96
	ld2	{ v30.2d, v31.2d }, [x12]
	add	x12, x10, #128
	add	x13, x10, #160
	ldr	x14, [x1]
	add	x14, x14, x9
	add	x15, x14, #64
	add	x16, x14, #96
	mov	x17, x14
	ld2	{ v8.2d, v9.2d }, [x17], #32
	add	x3, x10, #192
	add	x10, x10, #224
	mov	v25.16b, v10.16b
	ld2	{ v10.2d, v11.2d }, [x17]
	add	x17, x14, #128
	add	x4, x14, #160
	ld2	{ v12.2d, v13.2d }, [x15]
	add	x15, x14, #192
	add	x14, x14, #224
	ld2	{ v14.2d, v15.2d }, [x16]
	ld2	{ v4.2d, v5.2d }, [x12]
	mov	v24.16b, v19.16b
	mov	v19.16b, v18.16b
	mov	v18.16b, v23.16b
	mov	v23.16b, v17.16b
	mov	v17.16b, v22.16b
	mov	v22.16b, v16.16b
	mov	v16.16b, v21.16b
	mov	v21.16b, v20.16b
	mov	v2.16b, v7.16b
	mov	v7.16b, v1.16b
	mov	v6.16b, v0.16b
	ldp	q0, q1, [sp, #32]               ; 32-byte Folded Reload
	fmla	v0.2d, v8.2d, v28.2d
	fmla	v0.2d, v9.2d, v29.2d
	str	q0, [sp, #32]                   ; 16-byte Folded Spill
	ldp	q3, q0, [sp, #64]               ; 32-byte Folded Reload
	mov	v21.16b, v16.16b
	mov	v16.16b, v22.16b
	mov	v22.16b, v17.16b
	mov	v17.16b, v23.16b
	mov	v23.16b, v18.16b
	mov	v18.16b, v19.16b
	mov	v19.16b, v24.16b
	fmla	v16.2d, v9.2d, v28.2d
	fmls	v16.2d, v8.2d, v29.2d
	ld2	{ v28.2d, v29.2d }, [x13]
	ld2	{ v8.2d, v9.2d }, [x3]
	fmla	v1.2d, v14.2d, v30.2d
	fmla	v1.2d, v15.2d, v31.2d
	str	q1, [sp, #48]                   ; 16-byte Folded Spill
	fmla	v19.2d, v15.2d, v30.2d
	fmls	v19.2d, v14.2d, v31.2d
	ld2	{ v30.2d, v31.2d }, [x10]
	ld2	{ v14.2d, v15.2d }, [x17]
	fmla	v0.2d, v12.2d, v26.2d
	fmla	v0.2d, v13.2d, v27.2d
	str	q0, [sp, #80]                   ; 16-byte Folded Spill
	fmla	v17.2d, v13.2d, v26.2d
	fmls	v17.2d, v12.2d, v27.2d
	ld2	{ v26.2d, v27.2d }, [x4]
	mov	x10, sp
	ld1	{ v0.2d, v1.2d }, [x10]         ; 32-byte Folded Reload
	fmla	v3.2d, v10.2d, v0.2d
	fmla	v3.2d, v11.2d, v1.2d
	str	q3, [sp, #64]                   ; 16-byte Folded Spill
	ld2	{ v12.2d, v13.2d }, [x15]
	fmla	v18.2d, v11.2d, v0.2d
	fmls	v18.2d, v10.2d, v1.2d
	mov	v10.16b, v25.16b
	ld2	{ v24.2d, v25.2d }, [x14]
	fmla	v6.2d, v14.2d, v4.2d
	fmla	v2.2d, v26.2d, v28.2d
	fmla	v7.2d, v12.2d, v8.2d
	fmla	v20.2d, v24.2d, v30.2d
	fmla	v20.2d, v25.2d, v31.2d
	fmla	v7.2d, v13.2d, v9.2d
	mov	v1.16b, v7.16b
	fmla	v2.2d, v27.2d, v29.2d
	mov	v7.16b, v2.16b
	fmla	v6.2d, v15.2d, v5.2d
	mov	v0.16b, v6.16b
	fmla	v21.2d, v15.2d, v4.2d
	fmla	v23.2d, v27.2d, v28.2d
	fmla	v22.2d, v13.2d, v8.2d
	fmla	v10.2d, v25.2d, v30.2d
	fmls	v10.2d, v24.2d, v31.2d
	fmls	v22.2d, v12.2d, v9.2d
	fmls	v23.2d, v26.2d, v29.2d
	fmls	v21.2d, v14.2d, v5.2d
	add	x9, x9, #256
	mov	x10, x11
	b	LBB0_1
LBB0_3:                                 ; %L126
	add	x11, x10, #8
	cmp	x11, x2
	b.le	LBB0_5
; %bb.4:
	ldr	q14, [sp, #32]                  ; 16-byte Folded Reload
	b	LBB0_6
LBB0_5:                                 ; %guard_pass178
	ldr	x11, [x0]
	add	x11, x11, x9
	mov	x12, x11
	ld2	{ v4.2d, v5.2d }, [x12], #32
	ld2	{ v24.2d, v25.2d }, [x12]
	add	x12, x11, #64
	add	x11, x11, #96
	ld2	{ v26.2d, v27.2d }, [x12]
	ld2	{ v28.2d, v29.2d }, [x11]
	ldr	x11, [x1]
	add	x11, x11, x9
	mov	x12, x11
	ld2	{ v30.2d, v31.2d }, [x12], #32
	ld2	{ v8.2d, v9.2d }, [x12]
	add	x12, x11, #64
	mov	v15.16b, v10.16b
	ld2	{ v10.2d, v11.2d }, [x12]
	add	x11, x11, #96
	ld2	{ v12.2d, v13.2d }, [x11]
	ldp	q2, q3, [sp, #64]               ; 32-byte Folded Reload
	fmla	v2.2d, v8.2d, v24.2d
	fmla	v3.2d, v10.2d, v26.2d
	ldp	q14, q6, [sp, #32]              ; 32-byte Folded Reload
	fmla	v6.2d, v12.2d, v28.2d
	fmla	v14.2d, v30.2d, v4.2d
	fmla	v14.2d, v31.2d, v5.2d
	fmla	v6.2d, v13.2d, v29.2d
	fmla	v3.2d, v11.2d, v27.2d
	str	q3, [sp, #80]                   ; 16-byte Folded Spill
	fmla	v2.2d, v9.2d, v25.2d
	stp	q6, q2, [sp, #48]               ; 32-byte Folded Spill
	fmla	v18.2d, v9.2d, v24.2d
	fmla	v17.2d, v11.2d, v26.2d
	fmla	v19.2d, v13.2d, v28.2d
	fmla	v16.2d, v31.2d, v4.2d
	fmls	v16.2d, v30.2d, v5.2d
	fmls	v19.2d, v12.2d, v29.2d
	fmls	v17.2d, v10.2d, v27.2d
	mov	v10.16b, v15.16b
	fmls	v18.2d, v8.2d, v25.2d
LBB0_6:                                 ; %pass
	sub	x11, x2, x10
	add	x12, x11, #7
	cmp	x11, #0
	csel	x11, x12, x11, lt
	and	x12, x11, #0xfffffffffffffff8
	add	x10, x12, x10
	add	x10, x10, #1
	movi	d25, #0000000000000000
	movi	d24, #0000000000000000
	cmp	x10, x2
	b.gt	LBB0_9
; %bb.7:                                ; %L344.lr.ph
	asr	x11, x11, #3
	ldr	x12, [x0]
	ldr	x13, [x1]
	lsl	x14, x11, #7
	add	x11, x13, x9
	add	x11, x11, x14
	add	x11, x11, #8
	add	x9, x12, x9
	add	x9, x9, x14
	add	x9, x9, #8
LBB0_8:                                 ; %L344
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
	b.le	LBB0_8
LBB0_9:                                 ; %L346
	fadd	v18.2d, v18.2d, v23.2d
	fadd	v19.2d, v19.2d, v10.2d
	fadd	v16.2d, v16.2d, v21.2d
	fadd	v17.2d, v17.2d, v22.2d
	fadd	v16.2d, v16.2d, v17.2d
	fadd	v17.2d, v18.2d, v19.2d
	fadd	v16.2d, v16.2d, v17.2d
	faddp	d16, v16.2d
	ldp	q3, q2, [sp, #48]               ; 32-byte Folded Reload
	fadd	v2.2d, v2.2d, v7.2d
	fadd	v3.2d, v3.2d, v20.2d
	fadd	v0.2d, v14.2d, v0.2d
	ldr	q4, [sp, #80]                   ; 16-byte Folded Reload
	fadd	v1.2d, v4.2d, v1.2d
	fadd	v0.2d, v0.2d, v1.2d
	fadd	v1.2d, v2.2d, v3.2d
	fadd	v0.2d, v0.2d, v1.2d
	faddp	d0, v0.2d
	fadd	d0, d0, d25
	fadd	d1, d16, d24
	stp	d0, d1, [x8]
	ldp	x28, x27, [sp, #160]            ; 16-byte Folded Reload
	ldp	d9, d8, [sp, #144]              ; 16-byte Folded Reload
	ldp	d11, d10, [sp, #128]            ; 16-byte Folded Reload
	ldp	d13, d12, [sp, #112]            ; 16-byte Folded Reload
	ldp	d15, d14, [sp, #96]             ; 16-byte Folded Reload
	add	sp, sp, #176
	ret
                                        ; -- End function
	.section	__DATA,__const
	.p2align	3, 0x0                          ; @"+Main.Base.Complex#3875"
"l_+Main.Base.Complex#3875":
	.quad	"l_+Main.Base.Complex#3875.jit"

.set "l_+Main.Base.Complex#3875.jit", 5131419376
.subsections_via_symbols
