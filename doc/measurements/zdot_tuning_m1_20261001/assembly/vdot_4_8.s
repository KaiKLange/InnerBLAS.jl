	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	_julia_vdot_5190                ; -- Begin function julia_vdot_5190
	.p2align	2
_julia_vdot_5190:                       ; @julia_vdot_5190
; Function Signature: vdot(Base.Val{4}, Base.Val{8}, InnerBLAS.UnitStride, InnerBLAS.ConjTrans, Array{Base.Complex{Float64}, 1}, Array{Base.Complex{Float64}, 1}, Int64)
; %bb.0:                                ; %guard_exit329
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
	sub	sp, sp, #864
	mov	x10, #0                         ; =0x0
	movi	v0.2d, #0000000000000000
	stp	q0, q0, [sp, #192]              ; 32-byte Folded Spill
	movi	v18.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	mov	w9, #256                        ; =0x100
	movi	v24.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v22.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v27.2d, #0000000000000000
	movi	v28.2d, #0000000000000000
	movi	v29.2d, #0000000000000000
	movi	v13.2d, #0000000000000000
	movi	v12.2d, #0000000000000000
	movi	v30.2d, #0000000000000000
	movi	v31.2d, #0000000000000000
	movi	v8.2d, #0000000000000000
	movi	v9.2d, #0000000000000000
	movi	v10.2d, #0000000000000000
	movi	v11.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	movi	v25.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	movi	v23.2d, #0000000000000000
	movi	v26.2d, #0000000000000000
	movi	v15.2d, #0000000000000000
	movi	v14.2d, #0000000000000000
LBB0_1:                                 ; %L35
                                        ; =>This Inner Loop Header: Depth=1
	stp	q30, q31, [sp, #608]
	stp	q8, q9, [sp, #640]
	stp	q10, q11, [sp, #672]
	stp	q21, q4, [sp, #704]
	stp	q2, q20, [sp, #736]
	stp	q25, q5, [sp, #768]
	stp	q23, q26, [sp, #800]
	stp	q15, q14, [sp, #832]
	stp	q18, q19, [sp, #384]
	stp	q0, q1, [sp, #416]
	stp	q24, q7, [sp, #448]
	stp	q22, q3, [sp, #480]
	stp	q17, q27, [sp, #512]
	stp	q28, q29, [sp, #544]
	add	x11, x10, #32
	stp	q13, q12, [sp, #576]
	cmp	x11, x2
	stp	q1, q0, [sp, #320]              ; 32-byte Folded Spill
	stp	q3, q22, [sp, #288]             ; 32-byte Folded Spill
	stp	q7, q24, [sp, #256]             ; 32-byte Folded Spill
	stp	q27, q17, [sp, #224]            ; 32-byte Folded Spill
	b.gt	LBB0_3
; %bb.2:                                ; %guard_exit334
                                        ;   in Loop: Header=BB0_1 Depth=1
	ldr	x10, [x0]
	add	x12, x10, x9
	sub	x10, x12, #256
	ld2	{ v0.2d, v1.2d }, [x10]
	sub	x10, x12, #224
	mov	v27.16b, v2.16b
	ld2	{ v2.2d, v3.2d }, [x10]
	ldr	x10, [x1]
	add	x10, x10, x9
	sub	x13, x10, #256
	mov	v24.16b, v4.16b
	mov	v22.16b, v5.16b
	ld2	{ v4.2d, v5.2d }, [x13]
	sub	x13, x10, #224
	ld2	{ v12.2d, v13.2d }, [x13]
	sub	x13, x12, #192
	ld2	{ v14.2d, v15.2d }, [x13]
	ldp	q7, q6, [sp, #192]              ; 32-byte Folded Reload
	fmla	v6.2d, v4.2d, v0.2d
	fmla	v7.2d, v12.2d, v2.2d
	fmla	v7.2d, v13.2d, v3.2d
	fmla	v6.2d, v5.2d, v1.2d
	stp	q7, q6, [sp, #192]              ; 32-byte Folded Spill
	fmla	v30.2d, v5.2d, v0.2d
	fmla	v31.2d, v13.2d, v2.2d
	fmls	v31.2d, v12.2d, v3.2d
	fmls	v30.2d, v4.2d, v1.2d
	sub	x13, x12, #160
	ld2	{ v0.2d, v1.2d }, [x13]
	sub	x13, x10, #192
	ld2	{ v2.2d, v3.2d }, [x13]
	sub	x13, x10, #160
	ld2	{ v4.2d, v5.2d }, [x13]
	fmla	v18.2d, v2.2d, v14.2d
	fmla	v19.2d, v4.2d, v0.2d
	fmla	v19.2d, v5.2d, v1.2d
	sub	x13, x12, #128
	ld2	{ v6.2d, v7.2d }, [x13]
	fmla	v9.2d, v5.2d, v0.2d
	sub	x13, x12, #96
	ld2	{ v16.2d, v17.2d }, [x13]
	fmls	v9.2d, v4.2d, v1.2d
	sub	x13, x10, #128
	ld2	{ v4.2d, v5.2d }, [x13]
	fmla	v18.2d, v3.2d, v15.2d
	sub	x13, x10, #96
	ld2	{ v0.2d, v1.2d }, [x13]
	fmla	v8.2d, v3.2d, v14.2d
	fmls	v8.2d, v2.2d, v15.2d
	ldr	q2, [sp, #336]                  ; 16-byte Folded Reload
	fmla	v2.2d, v4.2d, v6.2d
	str	q2, [sp, #336]                  ; 16-byte Folded Spill
	ldr	q2, [sp, #320]                  ; 16-byte Folded Reload
	fmla	v2.2d, v0.2d, v16.2d
	str	q2, [sp, #320]                  ; 16-byte Folded Spill
	ldr	q2, [sp, #320]                  ; 16-byte Folded Reload
	fmla	v2.2d, v1.2d, v17.2d
	str	q2, [sp, #320]                  ; 16-byte Folded Spill
	ldr	q2, [sp, #336]                  ; 16-byte Folded Reload
	fmla	v2.2d, v5.2d, v7.2d
	str	q2, [sp, #336]                  ; 16-byte Folded Spill
	fmla	v11.2d, v1.2d, v16.2d
	sub	x13, x12, #64
	ld2	{ v12.2d, v13.2d }, [x13]
	fmls	v11.2d, v0.2d, v17.2d
	sub	x13, x12, #32
	ld2	{ v0.2d, v1.2d }, [x13]
	fmla	v10.2d, v5.2d, v6.2d
	sub	x13, x10, #64
	ld2	{ v14.2d, v15.2d }, [x13]
	fmls	v10.2d, v4.2d, v7.2d
	sub	x13, x10, #32
	ld2	{ v2.2d, v3.2d }, [x13]
	ldr	q4, [sp, #256]                  ; 16-byte Folded Reload
	fmla	v4.2d, v2.2d, v0.2d
	str	q4, [sp, #256]                  ; 16-byte Folded Spill
	ldr	q4, [sp, #256]                  ; 16-byte Folded Reload
	fmla	v4.2d, v3.2d, v1.2d
	str	q4, [sp, #256]                  ; 16-byte Folded Spill
	add	x14, x12, #64
	add	x13, x12, #96
	add	x15, x12, #128
	add	x16, x12, #160
	mov	x17, x12
	ld2	{ v4.2d, v5.2d }, [x17], #32
	fmla	v24.2d, v3.2d, v0.2d
	fmls	v24.2d, v2.2d, v1.2d
	ld2	{ v0.2d, v1.2d }, [x17]
	ldr	q2, [sp, #272]                  ; 16-byte Folded Reload
	fmla	v2.2d, v14.2d, v12.2d
	str	q2, [sp, #272]                  ; 16-byte Folded Spill
	ldr	q2, [sp, #272]                  ; 16-byte Folded Reload
	fmla	v2.2d, v15.2d, v13.2d
	str	q2, [sp, #272]                  ; 16-byte Folded Spill
	add	x17, x10, #64
	add	x3, x10, #96
	add	x4, x10, #128
	add	x5, x10, #160
	mov	x6, x10
	ld2	{ v2.2d, v3.2d }, [x6], #32
	fmla	v21.2d, v15.2d, v12.2d
	fmls	v21.2d, v14.2d, v13.2d
	ld2	{ v6.2d, v7.2d }, [x6]
	ld2	{ v16.2d, v17.2d }, [x14]
	ldr	q12, [sp, #304]                 ; 16-byte Folded Reload
	fmla	v12.2d, v2.2d, v4.2d
	str	q12, [sp, #304]                 ; 16-byte Folded Spill
	ldr	q12, [sp, #304]                 ; 16-byte Folded Reload
	fmla	v12.2d, v3.2d, v5.2d
	str	q12, [sp, #304]                 ; 16-byte Folded Spill
	fmla	v27.2d, v3.2d, v4.2d
	fmls	v27.2d, v2.2d, v5.2d
	ld2	{ v2.2d, v3.2d }, [x13]
	ld2	{ v4.2d, v5.2d }, [x17]
	ldr	q12, [sp, #288]                 ; 16-byte Folded Reload
	fmla	v12.2d, v6.2d, v0.2d
	str	q12, [sp, #288]                 ; 16-byte Folded Spill
	ldr	q12, [sp, #288]                 ; 16-byte Folded Reload
	fmla	v12.2d, v7.2d, v1.2d
	str	q12, [sp, #288]                 ; 16-byte Folded Spill
	fmla	v20.2d, v7.2d, v0.2d
	fmls	v20.2d, v6.2d, v1.2d
	ld2	{ v0.2d, v1.2d }, [x3]
	ld2	{ v6.2d, v7.2d }, [x15]
	ldr	q12, [sp, #224]                 ; 16-byte Folded Reload
	fmla	v12.2d, v0.2d, v2.2d
	str	q12, [sp, #224]                 ; 16-byte Folded Spill
	ldr	q12, [sp, #224]                 ; 16-byte Folded Reload
	fmla	v12.2d, v1.2d, v3.2d
	str	q12, [sp, #224]                 ; 16-byte Folded Spill
	fmla	v22.2d, v1.2d, v2.2d
	fmls	v22.2d, v0.2d, v3.2d
	ld2	{ v0.2d, v1.2d }, [x16]
	ld2	{ v2.2d, v3.2d }, [x4]
	ldr	q12, [sp, #240]                 ; 16-byte Folded Reload
	fmla	v12.2d, v4.2d, v16.2d
	str	q12, [sp, #240]                 ; 16-byte Folded Spill
	ldr	q12, [sp, #240]                 ; 16-byte Folded Reload
	fmla	v12.2d, v5.2d, v17.2d
	str	q12, [sp, #240]                 ; 16-byte Folded Spill
	fmla	v25.2d, v5.2d, v16.2d
	fmls	v25.2d, v4.2d, v17.2d
	ld2	{ v4.2d, v5.2d }, [x5]
	add	x13, x12, #192
	add	x12, x12, #224
	ld2	{ v16.2d, v17.2d }, [x12]
	add	x12, x10, #224
	fmla	v28.2d, v2.2d, v6.2d
	fmla	v29.2d, v4.2d, v0.2d
	fmla	v29.2d, v5.2d, v1.2d
	fmla	v28.2d, v3.2d, v7.2d
	fmla	v23.2d, v3.2d, v6.2d
	fmla	v26.2d, v5.2d, v0.2d
	fmls	v26.2d, v4.2d, v1.2d
	mov	v5.16b, v22.16b
	mov	v4.16b, v24.16b
	ld2	{ v0.2d, v1.2d }, [x12]
	fmls	v23.2d, v2.2d, v7.2d
	ldp	q13, q12, [sp, #576]
	fmla	v12.2d, v0.2d, v16.2d
	fmla	v12.2d, v1.2d, v17.2d
	ldp	q15, q14, [sp, #832]
	fmla	v14.2d, v1.2d, v16.2d
	ld2	{ v2.2d, v3.2d }, [x13]
	fmls	v14.2d, v0.2d, v17.2d
	add	x10, x10, #192
	ld2	{ v0.2d, v1.2d }, [x10]
	fmla	v13.2d, v0.2d, v2.2d
	fmla	v13.2d, v1.2d, v3.2d
	fmla	v15.2d, v1.2d, v2.2d
	fmls	v15.2d, v0.2d, v3.2d
	mov	v2.16b, v27.16b
	ldp	q27, q17, [sp, #224]            ; 32-byte Folded Reload
	ldp	q7, q24, [sp, #256]             ; 32-byte Folded Reload
	ldp	q3, q22, [sp, #288]             ; 32-byte Folded Reload
	ldp	q1, q0, [sp, #320]              ; 32-byte Folded Reload
	add	x9, x9, #512
	mov	x10, x11
	b	LBB0_1
LBB0_3:                                 ; %L456
	stp	q25, q21, [sp]                  ; 32-byte Folded Spill
	stp	q20, q10, [sp, #32]             ; 32-byte Folded Spill
	stp	q9, q8, [sp, #64]               ; 32-byte Folded Spill
	stp	q31, q30, [sp, #96]             ; 32-byte Folded Spill
	stp	q19, q18, [sp, #160]            ; 32-byte Folded Spill
	add	x11, x10, #4
	cmp	x11, x2
	ldp	q25, q16, [sp, #192]            ; 32-byte Folded Reload
	stp	q29, q28, [sp, #128]            ; 32-byte Folded Spill
	mov	v21.16b, v5.16b
	mov	v20.16b, v4.16b
	mov	v31.16b, v2.16b
	b.gt	LBB0_5
; %bb.4:                                ; %guard_pass508
	ldr	x11, [x0]
	add	x11, x11, x9
	sub	x12, x11, #256
	ld2	{ v0.2d, v1.2d }, [x12]
	sub	x11, x11, #224
	ld2	{ v2.2d, v3.2d }, [x11]
	ldr	x11, [x1]
	add	x11, x11, x9
	sub	x12, x11, #256
	ld2	{ v4.2d, v5.2d }, [x12]
	sub	x11, x11, #224
	ld2	{ v6.2d, v7.2d }, [x11]
	fmla	v16.2d, v4.2d, v0.2d
	fmla	v25.2d, v6.2d, v2.2d
	fmla	v25.2d, v7.2d, v3.2d
	fmla	v16.2d, v5.2d, v1.2d
	ldp	q19, q18, [sp, #96]             ; 32-byte Folded Reload
	fmla	v18.2d, v5.2d, v0.2d
	fmla	v19.2d, v7.2d, v2.2d
	fmls	v19.2d, v6.2d, v3.2d
	fmls	v18.2d, v4.2d, v1.2d
	stp	q19, q18, [sp, #96]             ; 32-byte Folded Spill
LBB0_5:                                 ; %L498
	add	x11, x10, #8
	cmp	x11, x2
	b.gt	LBB0_7
; %bb.6:                                ; %guard_pass528
	ldr	x11, [x0]
	add	x11, x11, x9
	sub	x12, x11, #192
	ld2	{ v0.2d, v1.2d }, [x12]
	sub	x11, x11, #160
	ld2	{ v2.2d, v3.2d }, [x11]
	ldr	x11, [x1]
	add	x11, x11, x9
	sub	x12, x11, #192
	ld2	{ v4.2d, v5.2d }, [x12]
	sub	x11, x11, #160
	ld2	{ v6.2d, v7.2d }, [x11]
	ldp	q19, q18, [sp, #160]            ; 32-byte Folded Reload
	fmla	v18.2d, v4.2d, v0.2d
	fmla	v19.2d, v6.2d, v2.2d
	fmla	v19.2d, v7.2d, v3.2d
	fmla	v18.2d, v5.2d, v1.2d
	stp	q19, q18, [sp, #160]            ; 32-byte Folded Spill
	ldp	q19, q18, [sp, #64]             ; 32-byte Folded Reload
	fmla	v18.2d, v5.2d, v0.2d
	fmla	v19.2d, v7.2d, v2.2d
	fmls	v19.2d, v6.2d, v3.2d
	fmls	v18.2d, v4.2d, v1.2d
	stp	q19, q18, [sp, #64]             ; 32-byte Folded Spill
LBB0_7:                                 ; %L543
	add	x11, x10, #12
	cmp	x11, x2
	b.gt	LBB0_9
; %bb.8:                                ; %guard_pass548
	ldr	x11, [x0]
	add	x11, x11, x9
	sub	x12, x11, #128
	ld2	{ v0.2d, v1.2d }, [x12]
	sub	x11, x11, #96
	ld2	{ v2.2d, v3.2d }, [x11]
	ldr	x11, [x1]
	add	x11, x11, x9
	sub	x12, x11, #128
	ld2	{ v4.2d, v5.2d }, [x12]
	sub	x11, x11, #96
	ld2	{ v6.2d, v7.2d }, [x11]
	ldp	q19, q18, [sp, #320]            ; 32-byte Folded Reload
	fmla	v18.2d, v4.2d, v0.2d
	fmla	v19.2d, v6.2d, v2.2d
	fmla	v19.2d, v7.2d, v3.2d
	fmla	v18.2d, v5.2d, v1.2d
	stp	q19, q18, [sp, #320]            ; 32-byte Folded Spill
	ldr	q18, [sp, #48]                  ; 16-byte Folded Reload
	fmla	v18.2d, v5.2d, v0.2d
	fmla	v11.2d, v7.2d, v2.2d
	fmls	v11.2d, v6.2d, v3.2d
	fmls	v18.2d, v4.2d, v1.2d
	str	q18, [sp, #48]                  ; 16-byte Folded Spill
LBB0_9:                                 ; %L588
	add	x11, x10, #16
	cmp	x11, x2
	b.gt	LBB0_11
; %bb.10:                               ; %guard_pass568
	ldr	x11, [x0]
	add	x11, x11, x9
	sub	x12, x11, #64
	ld2	{ v0.2d, v1.2d }, [x12]
	sub	x11, x11, #32
	ld2	{ v2.2d, v3.2d }, [x11]
	ldr	x11, [x1]
	add	x11, x11, x9
	sub	x12, x11, #64
	ld2	{ v4.2d, v5.2d }, [x12]
	sub	x11, x11, #32
	ld2	{ v6.2d, v7.2d }, [x11]
	ldp	q19, q18, [sp, #256]            ; 32-byte Folded Reload
	fmla	v18.2d, v4.2d, v0.2d
	fmla	v19.2d, v6.2d, v2.2d
	fmla	v19.2d, v7.2d, v3.2d
	fmla	v18.2d, v5.2d, v1.2d
	stp	q19, q18, [sp, #256]            ; 32-byte Folded Spill
	ldr	q18, [sp, #16]                  ; 16-byte Folded Reload
	fmla	v18.2d, v5.2d, v0.2d
	fmla	v20.2d, v7.2d, v2.2d
	fmls	v20.2d, v6.2d, v3.2d
	fmls	v18.2d, v4.2d, v1.2d
	str	q18, [sp, #16]                  ; 16-byte Folded Spill
LBB0_11:                                ; %L633
	add	x11, x10, #20
	cmp	x11, x2
	b.gt	LBB0_13
; %bb.12:                               ; %guard_pass588
	ldr	x11, [x0]
	add	x11, x11, x9
	ld2	{ v0.2d, v1.2d }, [x11], #32
	ldr	x12, [x1]
	ld2	{ v2.2d, v3.2d }, [x11]
	add	x11, x12, x9
	ld2	{ v4.2d, v5.2d }, [x11], #32
	ld2	{ v6.2d, v7.2d }, [x11]
	ldp	q19, q18, [sp, #288]            ; 32-byte Folded Reload
	fmla	v19.2d, v6.2d, v2.2d
	fmla	v18.2d, v4.2d, v0.2d
	fmla	v18.2d, v5.2d, v1.2d
	fmla	v19.2d, v7.2d, v3.2d
	stp	q19, q18, [sp, #288]            ; 32-byte Folded Spill
	ldr	q18, [sp, #32]                  ; 16-byte Folded Reload
	fmla	v18.2d, v7.2d, v2.2d
	fmla	v31.2d, v5.2d, v0.2d
	fmls	v31.2d, v4.2d, v1.2d
	fmls	v18.2d, v6.2d, v3.2d
	str	q18, [sp, #32]                  ; 16-byte Folded Spill
LBB0_13:                                ; %L678
	add	x11, x10, #24
	cmp	x11, x2
	b.gt	LBB0_15
; %bb.14:                               ; %guard_pass608
	ldr	x11, [x0]
	add	x11, x11, x9
	add	x12, x11, #64
	ld2	{ v0.2d, v1.2d }, [x12]
	add	x11, x11, #96
	ld2	{ v2.2d, v3.2d }, [x11]
	ldr	x11, [x1]
	add	x11, x11, x9
	add	x12, x11, #64
	ld2	{ v4.2d, v5.2d }, [x12]
	add	x11, x11, #96
	ld2	{ v6.2d, v7.2d }, [x11]
	ldp	q19, q18, [sp, #224]            ; 32-byte Folded Reload
	fmla	v18.2d, v4.2d, v0.2d
	fmla	v19.2d, v6.2d, v2.2d
	fmla	v19.2d, v7.2d, v3.2d
	fmla	v18.2d, v5.2d, v1.2d
	stp	q19, q18, [sp, #224]            ; 32-byte Folded Spill
	ldr	q18, [sp]                       ; 16-byte Folded Reload
	fmla	v18.2d, v5.2d, v0.2d
	fmla	v21.2d, v7.2d, v2.2d
	fmls	v21.2d, v6.2d, v3.2d
	fmls	v18.2d, v4.2d, v1.2d
	str	q18, [sp]                       ; 16-byte Folded Spill
LBB0_15:                                ; %L723
	add	x11, x10, #28
	cmp	x11, x2
	b.gt	LBB0_17
; %bb.16:                               ; %guard_pass628
	ldr	x11, [x0]
	add	x11, x11, x9
	add	x12, x11, #128
	ld2	{ v0.2d, v1.2d }, [x12]
	add	x11, x11, #160
	ld2	{ v2.2d, v3.2d }, [x11]
	ldr	x11, [x1]
	add	x11, x11, x9
	add	x12, x11, #128
	ld2	{ v4.2d, v5.2d }, [x12]
	add	x11, x11, #160
	ld2	{ v6.2d, v7.2d }, [x11]
	ldp	q19, q18, [sp, #128]            ; 32-byte Folded Reload
	fmla	v18.2d, v4.2d, v0.2d
	fmla	v19.2d, v6.2d, v2.2d
	fmla	v19.2d, v7.2d, v3.2d
	fmla	v18.2d, v5.2d, v1.2d
	stp	q19, q18, [sp, #128]            ; 32-byte Folded Spill
	fmla	v23.2d, v5.2d, v0.2d
	fmla	v26.2d, v7.2d, v2.2d
	fmls	v26.2d, v6.2d, v3.2d
	fmls	v23.2d, v4.2d, v1.2d
LBB0_17:                                ; %pass
	sub	x11, x2, x10
	add	x12, x11, #3
	cmp	x11, #0
	csel	x11, x12, x11, lt
	and	x12, x11, #0xfffffffffffffffc
	add	x10, x12, x10
	add	x10, x10, #1
	movi	d1, #0000000000000000
	movi	d0, #0000000000000000
	cmp	x10, x2
	b.gt	LBB0_20
; %bb.18:                               ; %L960.lr.ph
	asr	x11, x11, #2
	ldr	x12, [x0]
	ldr	x13, [x1]
	lsl	x14, x11, #6
	add	x11, x13, x9
	add	x11, x11, x14
	sub	x11, x11, #248
	add	x9, x12, x9
	add	x9, x9, x14
	sub	x9, x9, #248
LBB0_19:                                ; %L960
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
	b.le	LBB0_19
LBB0_20:                                ; %L962
	ldr	q2, [sp, #112]                  ; 16-byte Folded Reload
	ldp	q4, q3, [sp, #80]               ; 32-byte Folded Reload
	fadd	v2.2d, v2.2d, v4.2d
	ldp	q4, q5, [sp, #48]               ; 32-byte Folded Reload
	fadd	v3.2d, v3.2d, v5.2d
	ldr	q5, [sp, #16]                   ; 16-byte Folded Reload
	fadd	v4.2d, v4.2d, v5.2d
	fadd	v5.2d, v11.2d, v20.2d
	fadd	v3.2d, v3.2d, v5.2d
	fadd	v2.2d, v2.2d, v4.2d
	ldr	q4, [sp]                        ; 16-byte Folded Reload
	fadd	v4.2d, v31.2d, v4.2d
	ldr	q5, [sp, #32]                   ; 16-byte Folded Reload
	fadd	v5.2d, v5.2d, v21.2d
	fadd	v22.2d, v23.2d, v15.2d
	fadd	v23.2d, v26.2d, v14.2d
	fadd	v5.2d, v5.2d, v23.2d
	fadd	v4.2d, v4.2d, v22.2d
	fadd	v2.2d, v2.2d, v4.2d
	fadd	v3.2d, v3.2d, v5.2d
	fadd	v2.2d, v2.2d, v3.2d
	faddp	d2, v2.2d
	ldp	q4, q3, [sp, #160]              ; 32-byte Folded Reload
	fadd	v3.2d, v16.2d, v3.2d
	fadd	v4.2d, v25.2d, v4.2d
	ldr	q5, [sp, #336]                  ; 16-byte Folded Reload
	ldp	q7, q6, [sp, #256]              ; 32-byte Folded Reload
	fadd	v5.2d, v5.2d, v6.2d
	ldr	q6, [sp, #320]                  ; 16-byte Folded Reload
	fadd	v16.2d, v6.2d, v7.2d
	fadd	v4.2d, v4.2d, v16.2d
	fadd	v3.2d, v3.2d, v5.2d
	ldr	q5, [sp, #304]                  ; 16-byte Folded Reload
	ldp	q7, q6, [sp, #224]              ; 32-byte Folded Reload
	fadd	v5.2d, v5.2d, v6.2d
	ldr	q6, [sp, #288]                  ; 16-byte Folded Reload
	fadd	v6.2d, v6.2d, v7.2d
	ldp	q16, q7, [sp, #128]             ; 32-byte Folded Reload
	fadd	v7.2d, v7.2d, v13.2d
	fadd	v16.2d, v16.2d, v12.2d
	fadd	v6.2d, v6.2d, v16.2d
	fadd	v5.2d, v5.2d, v7.2d
	fadd	v3.2d, v3.2d, v5.2d
	fadd	v4.2d, v4.2d, v6.2d
	fadd	v3.2d, v3.2d, v4.2d
	faddp	d3, v3.2d
	fadd	d1, d3, d1
	fadd	d0, d2, d0
	str	d1, [x8]
	str	d0, [x8, #8]
	add	sp, sp, #864
	ldp	x28, x27, [sp, #64]             ; 16-byte Folded Reload
	ldp	d9, d8, [sp, #48]               ; 16-byte Folded Reload
	ldp	d11, d10, [sp, #32]             ; 16-byte Folded Reload
	ldp	d13, d12, [sp, #16]             ; 16-byte Folded Reload
	ldp	d15, d14, [sp], #80             ; 16-byte Folded Reload
	ret
                                        ; -- End function
	.section	__DATA,__const
	.p2align	3, 0x0                          ; @"+Main.Base.Complex#5192"
"l_+Main.Base.Complex#5192":
	.quad	"l_+Main.Base.Complex#5192.jit"

.set "l_+Main.Base.Complex#5192.jit", 5131419376
.subsections_via_symbols
