	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	_julia_vdot_4292                ; -- Begin function julia_vdot_4292
	.p2align	2
_julia_vdot_4292:                       ; @julia_vdot_4292
; Function Signature: vdot(Base.Val{8}, Base.Val{6}, InnerBLAS.UnitStride, InnerBLAS.ConjTrans, Array{Base.Complex{Float64}, 1}, Array{Base.Complex{Float64}, 1}, Int64)
; %bb.0:                                ; %guard_exit259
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
	sub	sp, sp, #960
	mov	x10, #0                         ; =0x0
	movi	v0.2d, #0000000000000000
	stp	q0, q0, [sp, #880]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #528]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #928]              ; 32-byte Folded Spill
	str	q0, [sp, #912]                  ; 16-byte Folded Spill
	mov	w9, #384                        ; =0x180
	stp	q0, q0, [sp, #784]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #848]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #816]              ; 32-byte Folded Spill
	movi	v15.2d, #0000000000000000
	movi	v9.2d, #0000000000000000
	stp	q0, q0, [sp, #752]              ; 32-byte Folded Spill
	movi	v27.2d, #0000000000000000
	stp	q0, q0, [sp, #720]              ; 32-byte Folded Spill
	movi	v12.2d, #0000000000000000
	movi	v24.2d, #0000000000000000
	movi	v25.2d, #0000000000000000
	movi	v26.2d, #0000000000000000
	movi	v29.2d, #0000000000000000
	stp	q0, q0, [sp, #688]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #656]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #560]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #592]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #496]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #624]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #464]              ; 32-byte Folded Spill
	str	q0, [sp, #448]                  ; 16-byte Folded Spill
	movi	v28.2d, #0000000000000000
	stp	q0, q0, [sp, #368]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #400]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #320]              ; 32-byte Folded Spill
	str	q0, [sp, #352]                  ; 16-byte Folded Spill
LBB0_1:                                 ; %L27
                                        ; =>This Inner Loop Header: Depth=1
	add	x11, x10, #48
	cmp	x11, x2
	str	q28, [sp, #432]                 ; 16-byte Folded Spill
	b.gt	LBB0_3
; %bb.2:                                ; %guard_exit264
                                        ;   in Loop: Header=BB0_1 Depth=1
	ldr	x10, [x0]
	add	x10, x10, x9
	sub	x12, x10, #384
	mov	x13, x12
	ld2	{ v5.2d, v6.2d }, [x13], #32
	str	q12, [sp, #208]                 ; 16-byte Folded Spill
	ld2	{ v0.2d, v1.2d }, [x13]
	add	x13, sp, #32
	st1	{ v0.2d, v1.2d }, [x13]         ; 32-byte Folded Spill
	add	x13, x12, #64
	ld2	{ v30.2d, v31.2d }, [x13]
	add	x12, x12, #96
	stp	q24, q25, [sp, #256]            ; 32-byte Folded Spill
	ld2	{ v24.2d, v25.2d }, [x12]
	ldr	x12, [x1]
	add	x12, x12, x9
	sub	x13, x12, #384
	mov	x14, x13
	ld2	{ v20.2d, v21.2d }, [x14], #32
	str	q27, [sp, #240]                 ; 16-byte Folded Spill
	str	q26, [sp, #192]                 ; 16-byte Folded Spill
	ld2	{ v26.2d, v27.2d }, [x14]
	add	x14, x13, #64
	ld2	{ v16.2d, v17.2d }, [x14]
	add	x13, x13, #96
	str	q15, [sp, #304]                 ; 16-byte Folded Spill
	ld2	{ v13.2d, v14.2d }, [x13]
	sub	x13, x10, #256
	ld2	{ v0.2d, v1.2d }, [x13]
	add	x13, sp, #128
	st1	{ v0.2d, v1.2d }, [x13]         ; 32-byte Folded Spill
	sub	x13, x10, #224
	str	q9, [sp, #288]                  ; 16-byte Folded Spill
	ld2	{ v9.2d, v10.2d }, [x13]
	sub	x13, x10, #192
	str	q29, [sp, #224]                 ; 16-byte Folded Spill
	ld2	{ v28.2d, v29.2d }, [x13]
	sub	x13, x10, #160
	ld2	{ v2.2d, v3.2d }, [x13]
	sub	x13, x12, #256
	ld2	{ v0.2d, v1.2d }, [x13]
	add	x13, sp, #96
	st1	{ v0.2d, v1.2d }, [x13]         ; 32-byte Folded Spill
	sub	x13, x12, #224
	ld2	{ v22.2d, v23.2d }, [x13]
	sub	x13, x12, #192
	ld2	{ v11.2d, v12.2d }, [x13]
	sub	x13, x12, #160
	ld2	{ v0.2d, v1.2d }, [x13]
	ldr	q15, [sp, #896]                 ; 16-byte Folded Reload
	fmla	v15.2d, v20.2d, v5.2d
	sub	x13, x10, #128
	ld2	{ v7.2d, v8.2d }, [x13]
	add	x13, sp, #160
	st1	{ v7.2d, v8.2d }, [x13]         ; 32-byte Folded Spill
	fmla	v15.2d, v21.2d, v6.2d
	str	q15, [sp, #896]                 ; 16-byte Folded Spill
	ldp	q15, q7, [sp, #528]             ; 32-byte Folded Reload
	sub	x13, x10, #96
	ld2	{ v18.2d, v19.2d }, [x13]
	add	x13, sp, #64
	st1	{ v18.2d, v19.2d }, [x13]       ; 32-byte Folded Spill
	ldr	q4, [sp, #720]                  ; 16-byte Folded Reload
	fmla	v4.2d, v21.2d, v5.2d
	fmls	v4.2d, v20.2d, v6.2d
	str	q4, [sp, #720]                  ; 16-byte Folded Spill
	ldr	q4, [sp, #880]                  ; 16-byte Folded Reload
	fmla	v4.2d, v13.2d, v24.2d
	fmla	v4.2d, v14.2d, v25.2d
	str	q4, [sp, #880]                  ; 16-byte Folded Spill
	ldr	q4, [sp, #672]                  ; 16-byte Folded Reload
	fmla	v4.2d, v14.2d, v24.2d
	fmls	v4.2d, v13.2d, v25.2d
	str	q4, [sp, #672]                  ; 16-byte Folded Spill
	sub	x13, x10, #64
	ld2	{ v24.2d, v25.2d }, [x13]
	sub	x13, x10, #32
	ld2	{ v20.2d, v21.2d }, [x13]
	fmla	v7.2d, v16.2d, v30.2d
	fmla	v7.2d, v17.2d, v31.2d
	str	q7, [sp, #544]                  ; 16-byte Folded Spill
	ldr	q4, [sp, #704]                  ; 16-byte Folded Reload
	fmla	v4.2d, v17.2d, v30.2d
	sub	x13, x12, #128
	ld2	{ v5.2d, v6.2d }, [x13]
	mov	x13, sp
	st1	{ v5.2d, v6.2d }, [x13]         ; 32-byte Folded Spill
	fmls	v4.2d, v16.2d, v31.2d
	str	q4, [sp, #704]                  ; 16-byte Folded Spill
	sub	x13, x12, #96
	ld2	{ v30.2d, v31.2d }, [x13]
	add	x13, sp, #32
	ld1	{ v4.2d, v5.2d }, [x13]         ; 32-byte Folded Reload
	fmla	v15.2d, v26.2d, v4.2d
	sub	x13, x12, #64
	ld2	{ v16.2d, v17.2d }, [x13]
	fmla	v15.2d, v27.2d, v5.2d
	sub	x13, x12, #32
	ld2	{ v7.2d, v8.2d }, [x13]
	ldr	q6, [sp, #688]                  ; 16-byte Folded Reload
	fmla	v6.2d, v27.2d, v4.2d
	fmls	v6.2d, v26.2d, v5.2d
	str	q6, [sp, #688]                  ; 16-byte Folded Spill
	ldr	q6, [sp, #800]                  ; 16-byte Folded Reload
	fmla	v6.2d, v0.2d, v2.2d
	fmla	v6.2d, v1.2d, v3.2d
	str	q6, [sp, #800]                  ; 16-byte Folded Spill
	ldr	q6, [sp, #512]                  ; 16-byte Folded Reload
	fmla	v6.2d, v1.2d, v2.2d
	fmls	v6.2d, v0.2d, v3.2d
	stp	q6, q15, [sp, #512]             ; 32-byte Folded Spill
	mov	x13, x10
	ld2	{ v18.2d, v19.2d }, [x13], #32
	add	x14, x10, #64
	add	x15, x10, #96
	ld2	{ v0.2d, v1.2d }, [x13]
	add	x13, sp, #32
	st1	{ v0.2d, v1.2d }, [x13]         ; 32-byte Folded Spill
	ldp	q1, q0, [sp, #912]              ; 32-byte Folded Reload
	fmla	v1.2d, v22.2d, v9.2d
	fmla	v0.2d, v11.2d, v28.2d
	fmla	v0.2d, v12.2d, v29.2d
	fmla	v1.2d, v23.2d, v10.2d
	stp	q1, q0, [sp, #912]              ; 32-byte Folded Spill
	ldr	q1, [sp, #560]                  ; 16-byte Folded Reload
	fmla	v1.2d, v23.2d, v9.2d
	ldr	q0, [sp, #608]                  ; 16-byte Folded Reload
	fmla	v0.2d, v12.2d, v28.2d
	fmls	v0.2d, v11.2d, v29.2d
	str	q0, [sp, #608]                  ; 16-byte Folded Spill
	fmls	v1.2d, v22.2d, v10.2d
	str	q1, [sp, #560]                  ; 16-byte Folded Spill
	ld2	{ v26.2d, v27.2d }, [x14]
	ld2	{ v28.2d, v29.2d }, [x15]
	add	x13, x12, #64
	add	x14, x12, #96
	mov	x15, x12
	ld2	{ v5.2d, v6.2d }, [x15], #32
	ld2	{ v11.2d, v12.2d }, [x15]
	ldr	q2, [sp, #944]                  ; 16-byte Folded Reload
	add	x15, sp, #128
	ld1	{ v22.2d, v23.2d }, [x15]       ; 32-byte Folded Reload
	add	x15, sp, #96
	ld1	{ v0.2d, v1.2d }, [x15]         ; 32-byte Folded Reload
	fmla	v2.2d, v0.2d, v22.2d
	fmla	v2.2d, v1.2d, v23.2d
	str	q2, [sp, #944]                  ; 16-byte Folded Spill
	ldr	q2, [sp, #656]                  ; 16-byte Folded Reload
	fmla	v2.2d, v1.2d, v22.2d
	fmls	v2.2d, v0.2d, v23.2d
	str	q2, [sp, #656]                  ; 16-byte Folded Spill
	ld2	{ v9.2d, v10.2d }, [x13]
	add	x13, x10, #128
	ldr	q22, [sp, #816]                 ; 16-byte Folded Reload
	fmla	v22.2d, v7.2d, v20.2d
	ld2	{ v2.2d, v3.2d }, [x14]
	fmla	v22.2d, v8.2d, v21.2d
	str	q22, [sp, #816]                 ; 16-byte Folded Spill
	ldr	q15, [sp, #464]                 ; 16-byte Folded Reload
	fmla	v15.2d, v8.2d, v20.2d
	ld2	{ v13.2d, v14.2d }, [x13]
	fmls	v15.2d, v7.2d, v21.2d
	str	q15, [sp, #464]                 ; 16-byte Folded Spill
	add	x13, x10, #160
	add	x14, x10, #192
	ldr	q20, [sp, #864]                 ; 16-byte Folded Reload
	add	x15, sp, #64
	ld1	{ v0.2d, v1.2d }, [x15]         ; 32-byte Folded Reload
	fmla	v20.2d, v30.2d, v0.2d
	ldr	q4, [sp, #784]                  ; 16-byte Folded Reload
	fmla	v4.2d, v16.2d, v24.2d
	fmla	v4.2d, v17.2d, v25.2d
	str	q4, [sp, #784]                  ; 16-byte Folded Spill
	ldp	q8, q4, [sp, #480]              ; 32-byte Folded Reload
	fmla	v4.2d, v17.2d, v24.2d
	fmls	v4.2d, v16.2d, v25.2d
	str	q4, [sp, #496]                  ; 16-byte Folded Spill
	ld2	{ v22.2d, v23.2d }, [x13]
	fmla	v20.2d, v31.2d, v1.2d
	str	q20, [sp, #864]                 ; 16-byte Folded Spill
	ldr	q20, [sp, #640]                 ; 16-byte Folded Reload
	fmla	v20.2d, v31.2d, v0.2d
	ld2	{ v16.2d, v17.2d }, [x14]
	fmls	v20.2d, v30.2d, v1.2d
	str	q20, [sp, #640]                 ; 16-byte Folded Spill
	add	x13, x10, #224
	add	x14, x12, #128
	ldr	q20, [sp, #848]                 ; 16-byte Folded Reload
	add	x15, sp, #160
	ld1	{ v24.2d, v25.2d }, [x15]       ; 32-byte Folded Reload
	mov	x15, sp
	ld1	{ v0.2d, v1.2d }, [x15]         ; 32-byte Folded Reload
	fmla	v20.2d, v0.2d, v24.2d
	fmla	v20.2d, v1.2d, v25.2d
	str	q20, [sp, #848]                 ; 16-byte Folded Spill
	ldr	q20, [sp, #592]                 ; 16-byte Folded Reload
	fmla	v20.2d, v1.2d, v24.2d
	fmls	v20.2d, v0.2d, v25.2d
	str	q20, [sp, #592]                 ; 16-byte Folded Spill
	ldr	q1, [sp, #832]                  ; 16-byte Folded Reload
	ldr	q15, [sp, #304]                 ; 16-byte Folded Reload
	fmla	v15.2d, v5.2d, v18.2d
	ld2	{ v20.2d, v21.2d }, [x13]
	fmla	v15.2d, v6.2d, v19.2d
	ldr	q24, [sp, #624]                 ; 16-byte Folded Reload
	fmla	v24.2d, v6.2d, v18.2d
	ld2	{ v30.2d, v31.2d }, [x14]
	fmls	v24.2d, v5.2d, v19.2d
	str	q24, [sp, #624]                 ; 16-byte Folded Spill
	add	x13, x12, #160
	add	x14, x12, #192
	fmla	v1.2d, v9.2d, v26.2d
	ldr	q0, [sp, #768]                  ; 16-byte Folded Reload
	fmla	v0.2d, v2.2d, v28.2d
	fmla	v0.2d, v3.2d, v29.2d
	str	q0, [sp, #768]                  ; 16-byte Folded Spill
	ldr	q0, [sp, #448]                  ; 16-byte Folded Reload
	fmla	v0.2d, v3.2d, v28.2d
	fmls	v0.2d, v2.2d, v29.2d
	ldr	q28, [sp, #432]                 ; 16-byte Folded Reload
	str	q0, [sp, #448]                  ; 16-byte Folded Spill
	ld2	{ v6.2d, v7.2d }, [x13]
	fmla	v1.2d, v10.2d, v27.2d
	str	q1, [sp, #832]                  ; 16-byte Folded Spill
	ldr	q0, [sp, #576]                  ; 16-byte Folded Reload
	fmla	v0.2d, v10.2d, v26.2d
	ld2	{ v24.2d, v25.2d }, [x14]
	fmls	v0.2d, v9.2d, v27.2d
	str	q0, [sp, #576]                  ; 16-byte Folded Spill
	ldp	q29, q27, [sp, #224]            ; 32-byte Folded Reload
	ldr	q9, [sp, #288]                  ; 16-byte Folded Reload
	add	x13, x12, #224
	add	x14, x10, #288
	add	x15, sp, #32
	ld1	{ v0.2d, v1.2d }, [x15]         ; 32-byte Folded Reload
	fmla	v9.2d, v11.2d, v0.2d
	fmla	v9.2d, v12.2d, v1.2d
	fmla	v8.2d, v12.2d, v0.2d
	fmls	v8.2d, v11.2d, v1.2d
	str	q8, [sp, #480]                  ; 16-byte Folded Spill
	ldp	q26, q12, [sp, #192]            ; 32-byte Folded Reload
	ld2	{ v2.2d, v3.2d }, [x13]
	fmla	v12.2d, v2.2d, v20.2d
	fmla	v12.2d, v3.2d, v21.2d
	ldr	q18, [sp, #336]                 ; 16-byte Folded Reload
	fmla	v18.2d, v3.2d, v20.2d
	ld2	{ v0.2d, v1.2d }, [x14]
	fmls	v18.2d, v2.2d, v21.2d
	str	q18, [sp, #336]                 ; 16-byte Folded Spill
	add	x13, x10, #320
	add	x14, x10, #352
	fmla	v27.2d, v6.2d, v22.2d
	ldp	q2, q4, [sp, #736]              ; 32-byte Folded Reload
	fmla	v2.2d, v24.2d, v16.2d
	fmla	v2.2d, v25.2d, v17.2d
	str	q2, [sp, #736]                  ; 16-byte Folded Spill
	ldr	q2, [sp, #400]                  ; 16-byte Folded Reload
	fmla	v2.2d, v25.2d, v16.2d
	fmls	v2.2d, v24.2d, v17.2d
	str	q2, [sp, #400]                  ; 16-byte Folded Spill
	ldp	q24, q25, [sp, #256]            ; 32-byte Folded Reload
	ld2	{ v2.2d, v3.2d }, [x13]
	fmla	v27.2d, v7.2d, v23.2d
	ldr	q18, [sp, #368]                 ; 16-byte Folded Reload
	fmla	v18.2d, v7.2d, v22.2d
	ld2	{ v16.2d, v17.2d }, [x14]
	fmls	v18.2d, v6.2d, v23.2d
	str	q18, [sp, #368]                 ; 16-byte Folded Spill
	add	x13, x12, #320
	add	x14, x12, #352
	fmla	v4.2d, v30.2d, v13.2d
	fmla	v4.2d, v31.2d, v14.2d
	str	q4, [sp, #752]                  ; 16-byte Folded Spill
	fmla	v28.2d, v31.2d, v13.2d
	fmls	v28.2d, v30.2d, v14.2d
	ld2	{ v4.2d, v5.2d }, [x14]
	fmla	v29.2d, v4.2d, v16.2d
	fmla	v29.2d, v5.2d, v17.2d
	ldr	q18, [sp, #352]                 ; 16-byte Folded Reload
	fmla	v18.2d, v5.2d, v16.2d
	ld2	{ v6.2d, v7.2d }, [x13]
	fmls	v18.2d, v4.2d, v17.2d
	str	q18, [sp, #352]                 ; 16-byte Folded Spill
	add	x10, x10, #256
	add	x13, x12, #288
	fmla	v26.2d, v6.2d, v2.2d
	fmla	v26.2d, v7.2d, v3.2d
	ldr	q4, [sp, #320]                  ; 16-byte Folded Reload
	fmla	v4.2d, v7.2d, v2.2d
	fmls	v4.2d, v6.2d, v3.2d
	str	q4, [sp, #320]                  ; 16-byte Folded Spill
	ld2	{ v2.2d, v3.2d }, [x13]
	fmla	v25.2d, v2.2d, v0.2d
	fmla	v25.2d, v3.2d, v1.2d
	ldr	q6, [sp, #416]                  ; 16-byte Folded Reload
	fmla	v6.2d, v3.2d, v0.2d
	ld2	{ v4.2d, v5.2d }, [x10]
	fmls	v6.2d, v2.2d, v1.2d
	str	q6, [sp, #416]                  ; 16-byte Folded Spill
	add	x10, x12, #256
	ld2	{ v0.2d, v1.2d }, [x10]
	fmla	v24.2d, v0.2d, v4.2d
	fmla	v24.2d, v1.2d, v5.2d
	ldr	q2, [sp, #384]                  ; 16-byte Folded Reload
	fmla	v2.2d, v1.2d, v4.2d
	fmls	v2.2d, v0.2d, v5.2d
	str	q2, [sp, #384]                  ; 16-byte Folded Spill
	add	x9, x9, #768
	mov	x10, x11
	b	LBB0_1
LBB0_3:                                 ; %L346
	add	x11, x10, #8
	cmp	x11, x2
	b.le	LBB0_5
; %bb.4:
	ldp	q31, q28, [sp, #928]            ; 32-byte Folded Reload
	ldr	q8, [sp, #848]                  ; 16-byte Folded Reload
	ldr	q11, [sp, #912]                 ; 16-byte Folded Reload
	ldr	q30, [sp, #768]                 ; 16-byte Folded Reload
	b	LBB0_6
LBB0_5:                                 ; %guard_pass398
	ldr	x11, [x0]
	add	x11, x11, x9
	sub	x11, x11, #384
	mov	x12, x11
	ld2	{ v0.2d, v1.2d }, [x12], #32
	ld2	{ v2.2d, v3.2d }, [x12]
	add	x12, x11, #64
	ld2	{ v4.2d, v5.2d }, [x12]
	add	x11, x11, #96
	ld2	{ v6.2d, v7.2d }, [x11]
	ldr	x11, [x1]
	add	x11, x11, x9
	sub	x11, x11, #384
	mov	x12, x11
	ld2	{ v16.2d, v17.2d }, [x12], #32
	ld2	{ v18.2d, v19.2d }, [x12]
	add	x12, x11, #64
	ld2	{ v20.2d, v21.2d }, [x12]
	add	x11, x11, #96
	ld2	{ v22.2d, v23.2d }, [x11]
	ldp	q30, q28, [sp, #528]            ; 32-byte Folded Reload
	fmla	v30.2d, v18.2d, v2.2d
	fmla	v28.2d, v20.2d, v4.2d
	ldp	q31, q8, [sp, #880]             ; 32-byte Folded Reload
	fmla	v31.2d, v22.2d, v6.2d
	fmla	v8.2d, v16.2d, v0.2d
	fmla	v8.2d, v17.2d, v1.2d
	fmla	v31.2d, v23.2d, v7.2d
	stp	q31, q8, [sp, #880]             ; 32-byte Folded Spill
	fmla	v28.2d, v21.2d, v5.2d
	fmla	v30.2d, v19.2d, v3.2d
	stp	q30, q28, [sp, #528]            ; 32-byte Folded Spill
	ldp	q31, q30, [sp, #688]            ; 32-byte Folded Reload
	fmla	v31.2d, v19.2d, v2.2d
	fmla	v30.2d, v21.2d, v4.2d
	ldr	q10, [sp, #672]                 ; 16-byte Folded Reload
	fmla	v10.2d, v23.2d, v6.2d
	ldr	q28, [sp, #720]                 ; 16-byte Folded Reload
	fmla	v28.2d, v17.2d, v0.2d
	fmls	v28.2d, v16.2d, v1.2d
	fmls	v10.2d, v22.2d, v7.2d
	fmls	v30.2d, v20.2d, v5.2d
	stp	q30, q28, [sp, #704]            ; 32-byte Folded Spill
	fmls	v31.2d, v18.2d, v3.2d
	stp	q10, q31, [sp, #672]            ; 32-byte Folded Spill
	ldp	q31, q28, [sp, #928]            ; 32-byte Folded Reload
	ldr	q8, [sp, #848]                  ; 16-byte Folded Reload
	ldr	q11, [sp, #912]                 ; 16-byte Folded Reload
	ldr	q30, [sp, #768]                 ; 16-byte Folded Reload
LBB0_6:                                 ; %L388
	add	x11, x10, #16
	cmp	x11, x2
	b.le	LBB0_8
; %bb.7:
	stp	q11, q31, [sp, #912]            ; 32-byte Folded Spill
	str	q28, [sp, #944]                 ; 16-byte Folded Spill
	ldr	q10, [sp, #464]                 ; 16-byte Folded Reload
	b	LBB0_9
LBB0_8:                                 ; %guard_pass418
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
	fmla	v28.2d, v16.2d, v0.2d
	fmla	v11.2d, v18.2d, v2.2d
	fmla	v31.2d, v20.2d, v4.2d
	ldr	q10, [sp, #800]                 ; 16-byte Folded Reload
	fmla	v10.2d, v22.2d, v6.2d
	fmla	v10.2d, v23.2d, v7.2d
	str	q10, [sp, #800]                 ; 16-byte Folded Spill
	fmla	v31.2d, v21.2d, v5.2d
	fmla	v11.2d, v19.2d, v3.2d
	stp	q11, q31, [sp, #912]            ; 32-byte Folded Spill
	fmla	v28.2d, v17.2d, v1.2d
	str	q28, [sp, #944]                 ; 16-byte Folded Spill
	ldr	q28, [sp, #656]                 ; 16-byte Folded Reload
	fmla	v28.2d, v17.2d, v0.2d
	ldr	q11, [sp, #560]                 ; 16-byte Folded Reload
	fmla	v11.2d, v19.2d, v2.2d
	ldr	q31, [sp, #608]                 ; 16-byte Folded Reload
	fmla	v31.2d, v21.2d, v4.2d
	ldr	q10, [sp, #512]                 ; 16-byte Folded Reload
	fmla	v10.2d, v23.2d, v6.2d
	fmls	v10.2d, v22.2d, v7.2d
	str	q10, [sp, #512]                 ; 16-byte Folded Spill
	fmls	v31.2d, v20.2d, v5.2d
	str	q31, [sp, #608]                 ; 16-byte Folded Spill
	fmls	v11.2d, v18.2d, v3.2d
	str	q11, [sp, #560]                 ; 16-byte Folded Spill
	fmls	v28.2d, v16.2d, v1.2d
	str	q28, [sp, #656]                 ; 16-byte Folded Spill
	ldr	q10, [sp, #464]                 ; 16-byte Folded Reload
LBB0_9:                                 ; %L433
	add	x11, x10, #24
	cmp	x11, x2
	b.le	LBB0_11
; %bb.10:
	ldr	q11, [sp, #448]                 ; 16-byte Folded Reload
	b	LBB0_12
LBB0_11:                                ; %guard_pass438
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
	fmla	v8.2d, v16.2d, v0.2d
	mov	v11.16b, v10.16b
	ldr	q10, [sp, #864]                 ; 16-byte Folded Reload
	fmla	v10.2d, v18.2d, v2.2d
	ldr	q31, [sp, #784]                 ; 16-byte Folded Reload
	fmla	v31.2d, v20.2d, v4.2d
	ldr	q28, [sp, #816]                 ; 16-byte Folded Reload
	fmla	v28.2d, v22.2d, v6.2d
	fmla	v28.2d, v23.2d, v7.2d
	str	q28, [sp, #816]                 ; 16-byte Folded Spill
	fmla	v31.2d, v21.2d, v5.2d
	str	q31, [sp, #784]                 ; 16-byte Folded Spill
	fmla	v10.2d, v19.2d, v3.2d
	str	q10, [sp, #864]                 ; 16-byte Folded Spill
	mov	v10.16b, v11.16b
	fmla	v8.2d, v17.2d, v1.2d
	ldr	q31, [sp, #592]                 ; 16-byte Folded Reload
	fmla	v31.2d, v17.2d, v0.2d
	ldr	q28, [sp, #640]                 ; 16-byte Folded Reload
	fmla	v28.2d, v19.2d, v2.2d
	mov	v11.16b, v30.16b
	ldr	q30, [sp, #496]                 ; 16-byte Folded Reload
	fmla	v30.2d, v21.2d, v4.2d
	fmla	v10.2d, v23.2d, v6.2d
	fmls	v10.2d, v22.2d, v7.2d
	fmls	v30.2d, v20.2d, v5.2d
	str	q30, [sp, #496]                 ; 16-byte Folded Spill
	mov	v30.16b, v11.16b
	fmls	v28.2d, v18.2d, v3.2d
	str	q28, [sp, #640]                 ; 16-byte Folded Spill
	fmls	v31.2d, v16.2d, v1.2d
	str	q31, [sp, #592]                 ; 16-byte Folded Spill
	ldr	q11, [sp, #448]                 ; 16-byte Folded Reload
LBB0_12:                                ; %L478
	add	x11, x10, #32
	cmp	x11, x2
	b.gt	LBB0_14
; %bb.13:                               ; %guard_pass458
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
	fmla	v9.2d, v18.2d, v2.2d
	ldr	q28, [sp, #832]                 ; 16-byte Folded Reload
	fmla	v28.2d, v20.2d, v4.2d
	fmla	v30.2d, v22.2d, v6.2d
	fmla	v15.2d, v16.2d, v0.2d
	fmla	v15.2d, v17.2d, v1.2d
	fmla	v30.2d, v23.2d, v7.2d
	fmla	v28.2d, v21.2d, v5.2d
	str	q28, [sp, #832]                 ; 16-byte Folded Spill
	fmla	v9.2d, v19.2d, v3.2d
	ldr	q13, [sp, #480]                 ; 16-byte Folded Reload
	fmla	v13.2d, v19.2d, v2.2d
	ldr	q31, [sp, #576]                 ; 16-byte Folded Reload
	fmla	v31.2d, v21.2d, v4.2d
	fmla	v11.2d, v23.2d, v6.2d
	ldr	q28, [sp, #624]                 ; 16-byte Folded Reload
	fmla	v28.2d, v17.2d, v0.2d
	fmls	v28.2d, v16.2d, v1.2d
	str	q28, [sp, #624]                 ; 16-byte Folded Spill
	fmls	v11.2d, v22.2d, v7.2d
	fmls	v31.2d, v20.2d, v5.2d
	str	q31, [sp, #576]                 ; 16-byte Folded Spill
	fmls	v13.2d, v18.2d, v3.2d
	str	q13, [sp, #480]                 ; 16-byte Folded Spill
LBB0_14:                                ; %L523
	add	x11, x10, #40
	cmp	x11, x2
	b.le	LBB0_16
; %bb.15:
	ldr	q28, [sp, #432]                 ; 16-byte Folded Reload
	ldr	q31, [sp, #400]                 ; 16-byte Folded Reload
	ldr	q7, [sp, #368]                  ; 16-byte Folded Reload
	ldr	q22, [sp, #336]                 ; 16-byte Folded Reload
	ldr	q19, [sp, #912]                 ; 16-byte Folded Reload
	b	LBB0_17
LBB0_16:                                ; %guard_pass478
	ldr	x11, [x0]
	add	x11, x11, x9
	add	x12, x11, #128
	ld2	{ v0.2d, v1.2d }, [x12]
	add	x12, x11, #160
	ld2	{ v2.2d, v3.2d }, [x12]
	add	x12, x11, #192
	ld2	{ v4.2d, v5.2d }, [x12]
	add	x11, x11, #224
	str	q30, [sp, #768]                 ; 16-byte Folded Spill
	str	q8, [sp, #848]                  ; 16-byte Folded Spill
	mov	v8.16b, v10.16b
	mov	v30.16b, v11.16b
	ld2	{ v10.2d, v11.2d }, [x11]
	ldr	x11, [x1]
	add	x11, x11, x9
	add	x12, x11, #128
	ld2	{ v16.2d, v17.2d }, [x12]
	add	x12, x11, #160
	ld2	{ v18.2d, v19.2d }, [x12]
	add	x12, x11, #192
	ld2	{ v20.2d, v21.2d }, [x12]
	add	x11, x11, #224
	ld2	{ v22.2d, v23.2d }, [x11]
	mov	v31.16b, v29.16b
	mov	v29.16b, v24.16b
	mov	v24.16b, v25.16b
	ldr	q25, [sp, #752]                 ; 16-byte Folded Reload
	fmla	v25.2d, v16.2d, v0.2d
	fmla	v27.2d, v18.2d, v2.2d
	mov	v28.16b, v26.16b
	mov	v26.16b, v27.16b
	ldr	q27, [sp, #736]                 ; 16-byte Folded Reload
	fmla	v27.2d, v20.2d, v4.2d
	fmla	v12.2d, v22.2d, v10.2d
	fmla	v12.2d, v23.2d, v11.2d
	fmla	v27.2d, v21.2d, v5.2d
	str	q27, [sp, #736]                 ; 16-byte Folded Spill
	mov	v27.16b, v26.16b
	mov	v26.16b, v28.16b
	fmla	v27.2d, v19.2d, v3.2d
	fmla	v25.2d, v17.2d, v1.2d
	str	q25, [sp, #752]                 ; 16-byte Folded Spill
	mov	v25.16b, v24.16b
	mov	v24.16b, v29.16b
	mov	v29.16b, v31.16b
	ldr	q28, [sp, #432]                 ; 16-byte Folded Reload
	fmla	v28.2d, v17.2d, v0.2d
	ldr	q7, [sp, #368]                  ; 16-byte Folded Reload
	fmla	v7.2d, v19.2d, v2.2d
	ldr	q31, [sp, #400]                 ; 16-byte Folded Reload
	fmla	v31.2d, v21.2d, v4.2d
	ldr	q6, [sp, #336]                  ; 16-byte Folded Reload
	fmla	v6.2d, v23.2d, v10.2d
	fmls	v6.2d, v22.2d, v11.2d
	mov	v11.16b, v30.16b
	mov	v10.16b, v8.16b
	ldr	q8, [sp, #848]                  ; 16-byte Folded Reload
	ldr	q30, [sp, #768]                 ; 16-byte Folded Reload
	mov	v22.16b, v6.16b
	fmls	v31.2d, v20.2d, v5.2d
	fmls	v7.2d, v18.2d, v3.2d
	fmls	v28.2d, v16.2d, v1.2d
	ldr	q19, [sp, #912]                 ; 16-byte Folded Reload
LBB0_17:                                ; %pass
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
	b.gt	LBB0_20
; %bb.18:                               ; %L760.lr.ph
	asr	x11, x11, #3
	ldr	x12, [x0]
	ldr	x13, [x1]
	lsl	x14, x11, #7
	add	x11, x13, x9
	add	x11, x11, x14
	sub	x11, x11, #376
	add	x9, x12, x9
	add	x9, x9, x14
	sub	x9, x9, #376
LBB0_19:                                ; %L760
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
LBB0_20:                                ; %L762
	ldr	q2, [sp, #688]                  ; 16-byte Folded Reload
	ldr	q3, [sp, #560]                  ; 16-byte Folded Reload
	fadd	v2.2d, v2.2d, v3.2d
	ldp	q5, q3, [sp, #656]              ; 32-byte Folded Reload
	ldr	q4, [sp, #512]                  ; 16-byte Folded Reload
	fadd	v3.2d, v3.2d, v4.2d
	ldr	q4, [sp, #720]                  ; 16-byte Folded Reload
	fadd	v4.2d, v4.2d, v5.2d
	ldr	q5, [sp, #704]                  ; 16-byte Folded Reload
	ldp	q6, q16, [sp, #608]             ; 32-byte Folded Reload
	fadd	v5.2d, v5.2d, v6.2d
	ldr	q6, [sp, #496]                  ; 16-byte Folded Reload
	fadd	v5.2d, v5.2d, v6.2d
	ldp	q17, q6, [sp, #576]             ; 32-byte Folded Reload
	fadd	v4.2d, v4.2d, v6.2d
	fadd	v3.2d, v3.2d, v10.2d
	ldr	q6, [sp, #640]                  ; 16-byte Folded Reload
	fadd	v2.2d, v2.2d, v6.2d
	ldr	q6, [sp, #480]                  ; 16-byte Folded Reload
	fadd	v6.2d, v6.2d, v7.2d
	fadd	v7.2d, v11.2d, v22.2d
	fadd	v16.2d, v16.2d, v28.2d
	fadd	v17.2d, v17.2d, v31.2d
	ldr	q18, [sp, #320]                 ; 16-byte Folded Reload
	fadd	v17.2d, v17.2d, v18.2d
	ldr	q18, [sp, #384]                 ; 16-byte Folded Reload
	fadd	v16.2d, v16.2d, v18.2d
	ldr	q18, [sp, #352]                 ; 16-byte Folded Reload
	fadd	v7.2d, v7.2d, v18.2d
	ldr	q18, [sp, #416]                 ; 16-byte Folded Reload
	fadd	v6.2d, v6.2d, v18.2d
	fadd	v2.2d, v2.2d, v6.2d
	fadd	v3.2d, v3.2d, v7.2d
	fadd	v4.2d, v4.2d, v16.2d
	fadd	v5.2d, v5.2d, v17.2d
	fadd	v4.2d, v4.2d, v5.2d
	fadd	v2.2d, v2.2d, v3.2d
	fadd	v2.2d, v4.2d, v2.2d
	faddp	d2, v2.2d
	ldr	q3, [sp, #528]                  ; 16-byte Folded Reload
	fadd	v3.2d, v3.2d, v19.2d
	ldr	q4, [sp, #880]                  ; 16-byte Folded Reload
	ldr	q5, [sp, #800]                  ; 16-byte Folded Reload
	fadd	v4.2d, v4.2d, v5.2d
	ldr	q5, [sp, #896]                  ; 16-byte Folded Reload
	ldp	q7, q6, [sp, #928]              ; 32-byte Folded Reload
	fadd	v5.2d, v5.2d, v6.2d
	ldr	q6, [sp, #544]                  ; 16-byte Folded Reload
	fadd	v6.2d, v6.2d, v7.2d
	ldr	q7, [sp, #784]                  ; 16-byte Folded Reload
	fadd	v6.2d, v6.2d, v7.2d
	fadd	v5.2d, v5.2d, v8.2d
	ldp	q7, q19, [sp, #816]             ; 32-byte Folded Reload
	fadd	v4.2d, v4.2d, v7.2d
	ldr	q7, [sp, #864]                  ; 16-byte Folded Reload
	fadd	v3.2d, v3.2d, v7.2d
	fadd	v7.2d, v9.2d, v27.2d
	fadd	v16.2d, v30.2d, v12.2d
	ldp	q18, q17, [sp, #736]            ; 32-byte Folded Reload
	fadd	v17.2d, v15.2d, v17.2d
	fadd	v18.2d, v19.2d, v18.2d
	fadd	v18.2d, v18.2d, v26.2d
	fadd	v17.2d, v17.2d, v24.2d
	fadd	v16.2d, v16.2d, v29.2d
	fadd	v7.2d, v7.2d, v25.2d
	fadd	v3.2d, v3.2d, v7.2d
	fadd	v4.2d, v4.2d, v16.2d
	fadd	v5.2d, v5.2d, v17.2d
	fadd	v6.2d, v6.2d, v18.2d
	fadd	v5.2d, v5.2d, v6.2d
	fadd	v3.2d, v3.2d, v4.2d
	fadd	v3.2d, v5.2d, v3.2d
	faddp	d3, v3.2d
	fadd	d1, d3, d1
	fadd	d0, d2, d0
	stp	d1, d0, [x8]
	add	sp, sp, #960
	ldp	x28, x27, [sp, #64]             ; 16-byte Folded Reload
	ldp	d9, d8, [sp, #48]               ; 16-byte Folded Reload
	ldp	d11, d10, [sp, #32]             ; 16-byte Folded Reload
	ldp	d13, d12, [sp, #16]             ; 16-byte Folded Reload
	ldp	d15, d14, [sp], #80             ; 16-byte Folded Reload
	ret
                                        ; -- End function
	.section	__DATA,__const
	.p2align	3, 0x0                          ; @"+Main.Base.Complex#4294"
"l_+Main.Base.Complex#4294":
	.quad	"l_+Main.Base.Complex#4294.jit"

.set "l_+Main.Base.Complex#4294.jit", 5131419376
.subsections_via_symbols
