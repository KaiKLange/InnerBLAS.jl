	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	_julia_vdot_4066                ; -- Begin function julia_vdot_4066
	.p2align	2
_julia_vdot_4066:                       ; @julia_vdot_4066
; Function Signature: vdot(Base.Val{8}, Base.Val{4}, InnerBLAS.UnitStride, InnerBLAS.ConjTrans, Array{Base.Complex{Float64}, 1}, Array{Base.Complex{Float64}, 1}, Int64)
; %bb.0:                                ; %guard_exit189
	;DEBUG_VALUE: vdot:x <- [$x0+0]
	;DEBUG_VALUE: vdot:x <- [$x0+0]
	;DEBUG_VALUE: vdot:y <- [$x1+0]
	;DEBUG_VALUE: vdot:y <- [$x1+0]
	;DEBUG_VALUE: vdot:n <- $x2
	;DEBUG_VALUE: vdot:n <- $x2
	stp	d15, d14, [sp, #-80]!           ; 16-byte Folded Spill
	stp	d13, d12, [sp, #16]             ; 16-byte Folded Spill
	stp	d11, d10, [sp, #32]             ; 16-byte Folded Spill
	stp	d9, d8, [sp, #48]               ; 16-byte Folded Spill
	stp	x28, x27, [sp, #64]             ; 16-byte Folded Spill
	sub	sp, sp, #432
	mov	x10, #0                         ; =0x0
	movi	v0.2d, #0000000000000000
	stp	q0, q0, [sp, #400]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #208]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #256]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #176]              ; 32-byte Folded Spill
	mov	w9, #256                        ; =0x100
	stp	q0, q0, [sp, #144]              ; 32-byte Folded Spill
	movi	v30.2d, #0000000000000000
	stp	q0, q0, [sp, #368]              ; 32-byte Folded Spill
	movi	v13.2d, #0000000000000000
	movi	v28.2d, #0000000000000000
	movi	v15.2d, #0000000000000000
	movi	v11.2d, #0000000000000000
	movi	v10.2d, #0000000000000000
	stp	q0, q0, [sp, #336]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #304]              ; 32-byte Folded Spill
	str	q0, [sp, #288]                  ; 16-byte Folded Spill
	str	q0, [sp, #240]                  ; 16-byte Folded Spill
	movi	v24.2d, #0000000000000000
	movi	v29.2d, #0000000000000000
	stp	q0, q0, [sp, #112]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #80]               ; 32-byte Folded Spill
	stp	q0, q0, [sp, #48]               ; 32-byte Folded Spill
LBB0_1:                                 ; %L19
                                        ; =>This Inner Loop Header: Depth=1
	add	x11, x10, #32
	cmp	x11, x2
	b.gt	LBB0_3
; %bb.2:                                ; %guard_exit194
                                        ;   in Loop: Header=BB0_1 Depth=1
	ldr	x10, [x0]
	add	x10, x10, x9
	sub	x12, x10, #256
	ld2	{ v22.2d, v23.2d }, [x12]
	sub	x12, x10, #224
	ld2	{ v16.2d, v17.2d }, [x12]
	sub	x12, x10, #192
	ld2	{ v18.2d, v19.2d }, [x12]
	sub	x12, x10, #160
	ld2	{ v0.2d, v1.2d }, [x12]
	ldr	x12, [x1]
	add	x12, x12, x9
	sub	x13, x12, #256
	ld2	{ v2.2d, v3.2d }, [x13]
	sub	x13, x12, #224
	ld2	{ v26.2d, v27.2d }, [x13]
	sub	x13, x12, #192
	mov	v9.16b, v24.16b
	ld2	{ v24.2d, v25.2d }, [x13]
	sub	x13, x12, #160
	mov	v8.16b, v13.16b
	ld2	{ v12.2d, v13.2d }, [x13]
	ldp	q5, q4, [sp, #400]              ; 32-byte Folded Reload
	fmla	v4.2d, v2.2d, v22.2d
	fmla	v5.2d, v26.2d, v16.2d
	ldp	q7, q6, [sp, #208]              ; 32-byte Folded Reload
	fmla	v7.2d, v24.2d, v18.2d
	fmla	v6.2d, v12.2d, v0.2d
	fmla	v6.2d, v13.2d, v1.2d
	fmla	v7.2d, v25.2d, v19.2d
	stp	q7, q6, [sp, #208]              ; 32-byte Folded Spill
	fmla	v5.2d, v27.2d, v17.2d
	sub	x13, x10, #128
	ld2	{ v20.2d, v21.2d }, [x13]
	fmla	v4.2d, v3.2d, v23.2d
	stp	q5, q4, [sp, #400]              ; 32-byte Folded Spill
	sub	x13, x10, #96
	ld2	{ v4.2d, v5.2d }, [x13]
	ldr	q31, [sp, #336]                 ; 16-byte Folded Reload
	fmla	v31.2d, v13.2d, v0.2d
	sub	x13, x10, #64
	ld2	{ v6.2d, v7.2d }, [x13]
	fmls	v31.2d, v12.2d, v1.2d
	str	q31, [sp, #336]                 ; 16-byte Folded Spill
	sub	x13, x10, #32
	stp	q10, q11, [sp, #16]             ; 32-byte Folded Spill
	mov	v11.16b, v28.16b
	mov	v10.16b, v15.16b
	ld2	{ v14.2d, v15.2d }, [x13]
	ldr	q31, [sp, #320]                 ; 16-byte Folded Reload
	fmla	v31.2d, v25.2d, v18.2d
	sub	x13, x12, #128
	ld2	{ v0.2d, v1.2d }, [x13]
	fmls	v31.2d, v24.2d, v19.2d
	str	q31, [sp, #320]                 ; 16-byte Folded Spill
	sub	x13, x12, #96
	ld2	{ v12.2d, v13.2d }, [x13]
	ldr	q18, [sp, #368]                 ; 16-byte Folded Reload
	fmla	v18.2d, v27.2d, v16.2d
	sub	x13, x12, #64
	ld2	{ v24.2d, v25.2d }, [x13]
	fmls	v18.2d, v26.2d, v17.2d
	str	q18, [sp, #368]                 ; 16-byte Folded Spill
	sub	x13, x12, #32
	ld2	{ v26.2d, v27.2d }, [x13]
	mov	x13, x10
	ld2	{ v16.2d, v17.2d }, [x13], #32
	ldr	q18, [sp, #352]                 ; 16-byte Folded Reload
	fmla	v18.2d, v3.2d, v22.2d
	fmls	v18.2d, v2.2d, v23.2d
	str	q18, [sp, #352]                 ; 16-byte Folded Spill
	ld2	{ v22.2d, v23.2d }, [x13]
	add	x13, x10, #64
	add	x14, x10, #96
	mov	v31.16b, v30.16b
	ldp	q2, q28, [sp, #176]             ; 32-byte Folded Reload
	fmla	v28.2d, v12.2d, v4.2d
	ldr	q3, [sp, #160]                  ; 16-byte Folded Reload
	fmla	v3.2d, v24.2d, v6.2d
	fmla	v2.2d, v26.2d, v14.2d
	fmla	v2.2d, v27.2d, v15.2d
	fmla	v3.2d, v25.2d, v7.2d
	stp	q3, q2, [sp, #160]              ; 32-byte Folded Spill
	ldr	q2, [sp, #144]                  ; 16-byte Folded Reload
	fmla	v2.2d, v27.2d, v14.2d
	ld2	{ v18.2d, v19.2d }, [x13]
	fmls	v2.2d, v26.2d, v15.2d
	str	q2, [sp, #144]                  ; 16-byte Folded Spill
	ld2	{ v14.2d, v15.2d }, [x14]
	add	x13, x12, #64
	mov	x14, x12
	ld2	{ v26.2d, v27.2d }, [x14], #32
	ldr	q2, [sp, #240]                  ; 16-byte Folded Reload
	fmla	v2.2d, v25.2d, v6.2d
	fmls	v2.2d, v24.2d, v7.2d
	str	q2, [sp, #240]                  ; 16-byte Folded Spill
	ld2	{ v2.2d, v3.2d }, [x14]
	fmla	v28.2d, v13.2d, v5.2d
	str	q28, [sp, #192]                 ; 16-byte Folded Spill
	ldp	q25, q28, [sp, #256]            ; 32-byte Folded Reload
	ldr	q24, [sp, #304]                 ; 16-byte Folded Reload
	fmla	v24.2d, v13.2d, v4.2d
	ld2	{ v6.2d, v7.2d }, [x13]
	fmls	v24.2d, v12.2d, v5.2d
	str	q24, [sp, #304]                 ; 16-byte Folded Spill
	mov	v24.16b, v9.16b
	mov	v13.16b, v8.16b
	add	x13, x12, #96
	add	x14, x10, #160
	fmla	v28.2d, v0.2d, v20.2d
	fmla	v28.2d, v1.2d, v21.2d
	ldr	q4, [sp, #288]                  ; 16-byte Folded Reload
	fmla	v4.2d, v1.2d, v20.2d
	fmls	v4.2d, v0.2d, v21.2d
	stp	q28, q4, [sp, #272]             ; 32-byte Folded Spill
	ld2	{ v4.2d, v5.2d }, [x13]
	fmla	v30.2d, v26.2d, v16.2d
	fmla	v30.2d, v27.2d, v17.2d
	fmla	v24.2d, v27.2d, v16.2d
	ld2	{ v0.2d, v1.2d }, [x14]
	fmls	v24.2d, v26.2d, v17.2d
	add	x13, x10, #192
	add	x14, x10, #224
	ldr	q16, [sp, #384]                 ; 16-byte Folded Reload
	fmla	v16.2d, v6.2d, v18.2d
	fmla	v13.2d, v4.2d, v14.2d
	fmla	v13.2d, v5.2d, v15.2d
	ldp	q20, q17, [sp, #112]            ; 32-byte Folded Reload
	fmla	v17.2d, v5.2d, v14.2d
	fmls	v17.2d, v4.2d, v15.2d
	str	q17, [sp, #128]                 ; 16-byte Folded Spill
	mov	v15.16b, v10.16b
	mov	v28.16b, v11.16b
	ldp	q10, q11, [sp, #16]             ; 32-byte Folded Reload
	ld2	{ v4.2d, v5.2d }, [x13]
	fmla	v16.2d, v7.2d, v19.2d
	str	q16, [sp, #384]                 ; 16-byte Folded Spill
	fmla	v20.2d, v7.2d, v18.2d
	ld2	{ v16.2d, v17.2d }, [x14]
	fmls	v20.2d, v6.2d, v19.2d
	str	q20, [sp, #112]                 ; 16-byte Folded Spill
	add	x13, x12, #192
	add	x14, x12, #224
	fmla	v25.2d, v2.2d, v22.2d
	fmla	v25.2d, v3.2d, v23.2d
	str	q25, [sp, #256]                 ; 16-byte Folded Spill
	fmla	v29.2d, v3.2d, v22.2d
	fmls	v29.2d, v2.2d, v23.2d
	ld2	{ v2.2d, v3.2d }, [x14]
	fmla	v10.2d, v2.2d, v16.2d
	fmla	v10.2d, v3.2d, v17.2d
	ldr	q18, [sp, #64]                  ; 16-byte Folded Reload
	fmla	v18.2d, v3.2d, v16.2d
	ld2	{ v6.2d, v7.2d }, [x13]
	fmls	v18.2d, v2.2d, v17.2d
	add	x10, x10, #128
	add	x13, x12, #160
	fmla	v11.2d, v6.2d, v4.2d
	fmla	v11.2d, v7.2d, v5.2d
	ldr	q2, [sp, #48]                   ; 16-byte Folded Reload
	fmla	v2.2d, v7.2d, v4.2d
	fmls	v2.2d, v6.2d, v5.2d
	stp	q2, q18, [sp, #48]              ; 32-byte Folded Spill
	ld2	{ v2.2d, v3.2d }, [x13]
	fmla	v15.2d, v2.2d, v0.2d
	fmla	v15.2d, v3.2d, v1.2d
	ldr	q6, [sp, #96]                   ; 16-byte Folded Reload
	fmla	v6.2d, v3.2d, v0.2d
	ld2	{ v4.2d, v5.2d }, [x10]
	fmls	v6.2d, v2.2d, v1.2d
	add	x10, x12, #128
	ld2	{ v0.2d, v1.2d }, [x10]
	fmla	v28.2d, v0.2d, v4.2d
	fmla	v28.2d, v1.2d, v5.2d
	ldr	q2, [sp, #80]                   ; 16-byte Folded Reload
	fmla	v2.2d, v1.2d, v4.2d
	fmls	v2.2d, v0.2d, v5.2d
	stp	q2, q6, [sp, #80]               ; 32-byte Folded Spill
	add	x9, x9, #512
	mov	x10, x11
	b	LBB0_1
LBB0_3:                                 ; %L236
	add	x11, x10, #8
	cmp	x11, x2
	str	q29, [sp]                       ; 16-byte Folded Spill
	b.le	LBB0_5
; %bb.4:
	ldp	q27, q26, [sp, #208]            ; 32-byte Folded Reload
	ldp	q31, q12, [sp, #176]            ; 32-byte Folded Reload
	ldp	q9, q8, [sp, #144]              ; 32-byte Folded Reload
	b	LBB0_6
LBB0_5:                                 ; %guard_pass288
	ldr	x11, [x0]
	add	x11, x11, x9
	sub	x12, x11, #256
	ld2	{ v0.2d, v1.2d }, [x12]
	sub	x12, x11, #224
	ld2	{ v2.2d, v3.2d }, [x12]
	sub	x12, x11, #192
	ld2	{ v4.2d, v5.2d }, [x12]
	sub	x11, x11, #160
	ld2	{ v6.2d, v7.2d }, [x11]
	ldr	x11, [x1]
	add	x11, x11, x9
	sub	x12, x11, #256
	ld2	{ v16.2d, v17.2d }, [x12]
	sub	x12, x11, #224
	ld2	{ v18.2d, v19.2d }, [x12]
	sub	x12, x11, #192
	ld2	{ v20.2d, v21.2d }, [x12]
	sub	x11, x11, #160
	ld2	{ v22.2d, v23.2d }, [x11]
	ldp	q29, q25, [sp, #400]            ; 32-byte Folded Reload
	fmla	v25.2d, v16.2d, v0.2d
	fmla	v29.2d, v18.2d, v2.2d
	ldp	q27, q26, [sp, #208]            ; 32-byte Folded Reload
	fmla	v27.2d, v20.2d, v4.2d
	fmla	v26.2d, v22.2d, v6.2d
	fmla	v26.2d, v23.2d, v7.2d
	fmla	v27.2d, v21.2d, v5.2d
	fmla	v29.2d, v19.2d, v3.2d
	fmla	v25.2d, v17.2d, v1.2d
	stp	q29, q25, [sp, #400]            ; 32-byte Folded Spill
	ldp	q8, q31, [sp, #352]             ; 32-byte Folded Reload
	fmla	v8.2d, v17.2d, v0.2d
	fmla	v31.2d, v19.2d, v2.2d
	ldp	q14, q12, [sp, #320]            ; 32-byte Folded Reload
	fmla	v14.2d, v21.2d, v4.2d
	fmla	v12.2d, v23.2d, v6.2d
	fmls	v12.2d, v22.2d, v7.2d
	fmls	v14.2d, v20.2d, v5.2d
	stp	q14, q12, [sp, #320]            ; 32-byte Folded Spill
	fmls	v31.2d, v18.2d, v3.2d
	fmls	v8.2d, v16.2d, v1.2d
	stp	q8, q31, [sp, #352]             ; 32-byte Folded Spill
	ldp	q31, q12, [sp, #176]            ; 32-byte Folded Reload
	ldp	q9, q8, [sp, #144]              ; 32-byte Folded Reload
LBB0_6:                                 ; %L278
	add	x11, x10, #16
	cmp	x11, x2
	b.le	LBB0_8
; %bb.7:
	ldr	q25, [sp, #112]                 ; 16-byte Folded Reload
	b	LBB0_9
LBB0_8:                                 ; %guard_pass308
	ldr	x11, [x0]
	add	x11, x11, x9
	sub	x12, x11, #128
	ld2	{ v0.2d, v1.2d }, [x12]
	sub	x12, x11, #96
	ld2	{ v2.2d, v3.2d }, [x12]
	sub	x12, x11, #64
	ld2	{ v4.2d, v5.2d }, [x12]
	sub	x11, x11, #32
	ld2	{ v6.2d, v7.2d }, [x11]
	ldr	x11, [x1]
	add	x11, x11, x9
	sub	x12, x11, #128
	ld2	{ v16.2d, v17.2d }, [x12]
	sub	x12, x11, #96
	ld2	{ v18.2d, v19.2d }, [x12]
	sub	x12, x11, #64
	ld2	{ v20.2d, v21.2d }, [x12]
	sub	x11, x11, #32
	ld2	{ v22.2d, v23.2d }, [x11]
	ldr	q29, [sp, #272]                 ; 16-byte Folded Reload
	fmla	v29.2d, v16.2d, v0.2d
	fmla	v12.2d, v18.2d, v2.2d
	fmla	v8.2d, v20.2d, v4.2d
	fmla	v31.2d, v22.2d, v6.2d
	fmla	v31.2d, v23.2d, v7.2d
	fmla	v8.2d, v21.2d, v5.2d
	fmla	v12.2d, v19.2d, v3.2d
	fmla	v29.2d, v17.2d, v1.2d
	str	q29, [sp, #272]                 ; 16-byte Folded Spill
	mov	v29.16b, v24.16b
	ldp	q24, q14, [sp, #288]            ; 32-byte Folded Reload
	fmla	v24.2d, v17.2d, v0.2d
	fmla	v14.2d, v19.2d, v2.2d
	ldr	q25, [sp, #240]                 ; 16-byte Folded Reload
	fmla	v25.2d, v21.2d, v4.2d
	fmla	v9.2d, v23.2d, v6.2d
	fmls	v9.2d, v22.2d, v7.2d
	fmls	v25.2d, v20.2d, v5.2d
	str	q25, [sp, #240]                 ; 16-byte Folded Spill
	fmls	v14.2d, v18.2d, v3.2d
	fmls	v24.2d, v16.2d, v1.2d
	stp	q24, q14, [sp, #288]            ; 32-byte Folded Spill
	mov	v24.16b, v29.16b
	ldr	q25, [sp, #112]                 ; 16-byte Folded Reload
LBB0_9:                                 ; %L323
	add	x11, x10, #24
	cmp	x11, x2
	b.le	LBB0_11
; %bb.10:
	ldr	q14, [sp]                       ; 16-byte Folded Reload
	ldr	q29, [sp, #128]                 ; 16-byte Folded Reload
	b	LBB0_12
LBB0_11:                                ; %guard_pass328
	ldr	x11, [x0]
	add	x11, x11, x9
	mov	x12, x11
	ld2	{ v0.2d, v1.2d }, [x12], #32
	ld2	{ v2.2d, v3.2d }, [x12]
	add	x12, x11, #64
	add	x11, x11, #96
	ld2	{ v4.2d, v5.2d }, [x12]
	ld2	{ v6.2d, v7.2d }, [x11]
	ldr	x11, [x1]
	add	x11, x11, x9
	mov	x12, x11
	ld2	{ v16.2d, v17.2d }, [x12], #32
	ld2	{ v18.2d, v19.2d }, [x12]
	add	x12, x11, #64
	ld2	{ v20.2d, v21.2d }, [x12]
	add	x11, x11, #96
	ld2	{ v22.2d, v23.2d }, [x11]
	ldr	q29, [sp, #256]                 ; 16-byte Folded Reload
	fmla	v29.2d, v18.2d, v2.2d
	ldr	q14, [sp, #384]                 ; 16-byte Folded Reload
	fmla	v14.2d, v20.2d, v4.2d
	fmla	v13.2d, v22.2d, v6.2d
	fmla	v30.2d, v16.2d, v0.2d
	fmla	v30.2d, v17.2d, v1.2d
	fmla	v13.2d, v23.2d, v7.2d
	fmla	v14.2d, v21.2d, v5.2d
	str	q14, [sp, #384]                 ; 16-byte Folded Spill
	fmla	v29.2d, v19.2d, v3.2d
	str	q29, [sp, #256]                 ; 16-byte Folded Spill
	ldr	q14, [sp]                       ; 16-byte Folded Reload
	fmla	v14.2d, v19.2d, v2.2d
	fmla	v25.2d, v21.2d, v4.2d
	ldr	q29, [sp, #128]                 ; 16-byte Folded Reload
	fmla	v29.2d, v23.2d, v6.2d
	fmla	v24.2d, v17.2d, v0.2d
	fmls	v24.2d, v16.2d, v1.2d
	fmls	v29.2d, v22.2d, v7.2d
	fmls	v25.2d, v20.2d, v5.2d
	fmls	v14.2d, v18.2d, v3.2d
LBB0_12:                                ; %pass
	sub	x11, x2, x10
	add	x12, x11, #7
	cmp	x11, #0
	csel	x11, x12, x11, lt
	and	x12, x11, #0xfffffffffffffff8
	add	x10, x12, x10
	add	x10, x10, #1
	movi	d1, #0000000000000000
	movi	d0, #0000000000000000
	cmp	x10, x2
	b.gt	LBB0_15
; %bb.13:                               ; %L552.lr.ph
	asr	x11, x11, #3
	ldr	x12, [x0]
	ldr	x13, [x1]
	lsl	x14, x11, #7
	add	x11, x13, x9
	add	x11, x11, x14
	sub	x11, x11, #248
	add	x9, x12, x9
	add	x9, x9, x14
	sub	x9, x9, #248
LBB0_14:                                ; %L552
                                        ; =>This Inner Loop Header: Depth=1
	ldp	d2, d3, [x9, #-8]
	ldp	d4, d5, [x11, #-8]
	fmadd	d1, d2, d4, d1
	fmadd	d1, d3, d5, d1
	fmadd	d0, d2, d5, d0
	fmsub	d0, d3, d4, d0
	add	x10, x10, #1
	add	x11, x11, #16
	add	x9, x9, #16
	cmp	x10, x2
	b.le	LBB0_14
LBB0_15:                                ; %L554
	ldp	q6, q2, [sp, #304]              ; 32-byte Folded Reload
	ldr	q3, [sp, #240]                  ; 16-byte Folded Reload
	fadd	v2.2d, v2.2d, v3.2d
	ldp	q3, q5, [sp, #352]              ; 32-byte Folded Reload
	ldr	q4, [sp, #288]                  ; 16-byte Folded Reload
	fadd	v3.2d, v3.2d, v4.2d
	ldr	q4, [sp, #336]                  ; 16-byte Folded Reload
	fadd	v4.2d, v4.2d, v9.2d
	fadd	v5.2d, v5.2d, v6.2d
	ldp	q6, q16, [sp, #48]              ; 32-byte Folded Reload
	fadd	v6.2d, v25.2d, v6.2d
	ldp	q7, q17, [sp, #80]              ; 32-byte Folded Reload
	fadd	v7.2d, v24.2d, v7.2d
	fadd	v16.2d, v29.2d, v16.2d
	fadd	v17.2d, v14.2d, v17.2d
	fadd	v5.2d, v5.2d, v17.2d
	fadd	v4.2d, v4.2d, v16.2d
	fadd	v3.2d, v3.2d, v7.2d
	fadd	v2.2d, v2.2d, v6.2d
	fadd	v2.2d, v3.2d, v2.2d
	fadd	v3.2d, v5.2d, v4.2d
	fadd	v2.2d, v2.2d, v3.2d
	faddp	d2, v2.2d
	fadd	v3.2d, v27.2d, v8.2d
	ldp	q18, q4, [sp, #256]             ; 32-byte Folded Reload
	ldp	q6, q5, [sp, #400]              ; 32-byte Folded Reload
	fadd	v4.2d, v5.2d, v4.2d
	fadd	v5.2d, v26.2d, v31.2d
	fadd	v6.2d, v6.2d, v12.2d
	ldr	q7, [sp, #384]                  ; 16-byte Folded Reload
	fadd	v7.2d, v7.2d, v11.2d
	fadd	v16.2d, v30.2d, v28.2d
	fadd	v17.2d, v13.2d, v10.2d
	fadd	v18.2d, v18.2d, v15.2d
	fadd	v6.2d, v6.2d, v18.2d
	fadd	v5.2d, v5.2d, v17.2d
	fadd	v4.2d, v4.2d, v16.2d
	fadd	v3.2d, v3.2d, v7.2d
	fadd	v3.2d, v4.2d, v3.2d
	fadd	v4.2d, v6.2d, v5.2d
	fadd	v3.2d, v3.2d, v4.2d
	faddp	d3, v3.2d
	fadd	d1, d3, d1
	fadd	d0, d2, d0
	str	d1, [x8]
	str	d0, [x8, #8]
	add	sp, sp, #432
	ldp	x28, x27, [sp, #64]             ; 16-byte Folded Reload
	ldp	d9, d8, [sp, #48]               ; 16-byte Folded Reload
	ldp	d11, d10, [sp, #32]             ; 16-byte Folded Reload
	ldp	d13, d12, [sp, #16]             ; 16-byte Folded Reload
	ldp	d15, d14, [sp], #80             ; 16-byte Folded Reload
	ret
                                        ; -- End function
	.section	__DATA,__const
	.p2align	3, 0x0                          ; @"+Main.Base.Complex#4068"
"l_+Main.Base.Complex#4068":
	.quad	"l_+Main.Base.Complex#4068.jit"

.set "l_+Main.Base.Complex#4068.jit", 5131419376
.subsections_via_symbols
