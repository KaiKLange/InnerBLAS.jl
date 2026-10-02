	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	_julia_vdot_10985               ; -- Begin function julia_vdot_10985
	.p2align	2
_julia_vdot_10985:                      ; @julia_vdot_10985
; Function Signature: vdot(Base.Val{16}, Base.Val{4}, InnerBLAS.UnitStride, InnerBLAS.ConjTrans, Array{Base.Complex{Float32}, 1}, Array{Base.Complex{Float32}, 1}, Int64)
; %bb.0:                                ; %top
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
	sub	sp, sp, #480
	cmp	x2, #64
	b.ge	LBB0_2
; %bb.1:
	movi	v2.2d, #0000000000000000
	mov	w8, #1                          ; =0x1
	movi	v0.2d, #0000000000000000
	stp	q0, q0, [sp, #384]              ; 32-byte Folded Spill
	movi	v25.2d, #0000000000000000
	movi	v30.2d, #0000000000000000
	stp	q0, q0, [sp, #128]              ; 32-byte Folded Spill
	movi	v20.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	str	q1, [sp, #112]                  ; 16-byte Folded Spill
	stp	q1, q1, [sp, #288]              ; 32-byte Folded Spill
	movi	v4.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	str	q1, [sp, #176]                  ; 16-byte Folded Spill
	movi	v13.2d, #0000000000000000
	movi	v29.2d, #0000000000000000
	stp	q1, q1, [sp, #256]              ; 32-byte Folded Spill
	stp	q1, q1, [sp, #448]              ; 32-byte Folded Spill
	movi	v22.2d, #0000000000000000
	stp	q1, q0, [sp, #352]              ; 32-byte Folded Spill
	movi	v26.2d, #0000000000000000
	movi	v8.2d, #0000000000000000
	movi	v11.2d, #0000000000000000
	movi	v10.2d, #0000000000000000
	movi	v23.2d, #0000000000000000
	movi	v27.2d, #0000000000000000
	movi	v9.2d, #0000000000000000
	b	LBB0_5
LBB0_2:                                 ; %L232.lr.ph
	movi	v10.2d, #0000000000000000
	ldr	x8, [x0]
	movi	v23.2d, #0000000000000000
	movi	v27.2d, #0000000000000000
	ldr	x9, [x1]
	add	x8, x8, #256
	movi	v9.2d, #0000000000000000
	add	x9, x9, #256
	movi	v0.2d, #0000000000000000
	str	q0, [sp, #288]                  ; 16-byte Folded Spill
	mov	w10, #64                        ; =0x40
	movi	v26.2d, #0000000000000000
	movi	v8.2d, #0000000000000000
	movi	v11.2d, #0000000000000000
	stp	q0, q0, [sp, #448]              ; 32-byte Folded Spill
	movi	v22.2d, #0000000000000000
	stp	q0, q0, [sp, #336]              ; 32-byte Folded Spill
	str	q0, [sp, #320]                  ; 16-byte Folded Spill
	movi	v31.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v25.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	movi	v30.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v12.2d, #0000000000000000
	movi	v14.2d, #0000000000000000
	movi	v13.2d, #0000000000000000
	movi	v24.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	stp	q2, q2, [sp, #400]              ; 32-byte Folded Spill
	stp	q0, q2, [sp, #368]              ; 32-byte Folded Spill
LBB0_3:                                 ; %L232
                                        ; =>This Inner Loop Header: Depth=1
	stp	q10, q26, [sp, #64]             ; 32-byte Folded Spill
	stp	q27, q9, [sp, #96]              ; 32-byte Folded Spill
	stp	q25, q17, [sp, #160]            ; 32-byte Folded Spill
	str	q21, [sp, #304]                 ; 16-byte Folded Spill
	stp	q16, q5, [sp, #192]             ; 32-byte Folded Spill
	stp	q4, q20, [sp, #224]             ; 32-byte Folded Spill
	stp	q22, q8, [sp, #128]             ; 32-byte Folded Spill
	sub	x11, x8, #256
	mov	v29.16b, v24.16b
	ld2	{ v24.4s, v25.4s }, [x11]
	sub	x11, x8, #224
	ld2	{ v6.4s, v7.4s }, [x11]
	sub	x11, x8, #192
	ld2	{ v18.4s, v19.4s }, [x11]
	sub	x11, x8, #160
	ld2	{ v16.4s, v17.4s }, [x11]
	sub	x11, x9, #256
	ld2	{ v2.4s, v3.4s }, [x11]
	sub	x11, x9, #224
	ld2	{ v20.4s, v21.4s }, [x11]
	sub	x11, x9, #192
	mov	v10.16b, v23.16b
	ld2	{ v27.4s, v28.4s }, [x11]
	sub	x11, x9, #160
	ld2	{ v22.4s, v23.4s }, [x11]
	sub	x11, x8, #128
	ld2	{ v4.4s, v5.4s }, [x11]
	add	x11, sp, #32
	st1	{ v4.2d, v5.2d }, [x11]         ; 32-byte Folded Spill
	mov	v26.16b, v14.16b
	ldr	q14, [sp, #336]                 ; 16-byte Folded Reload
	fmla	v14.4s, v2.4s, v24.4s
	mov	v5.16b, v13.16b
	mov	v13.16b, v30.16b
	ldr	q30, [sp, #320]                 ; 16-byte Folded Reload
	fmla	v30.4s, v20.4s, v6.4s
	fmla	v31.4s, v27.4s, v18.4s
	fmla	v1.4s, v22.4s, v16.4s
	fmla	v1.4s, v23.4s, v17.4s
	str	q1, [sp, #256]                  ; 16-byte Folded Spill
	ldp	q0, q15, [sp, #384]             ; 32-byte Folded Reload
	fmla	v15.4s, v21.4s, v6.4s
	fmla	v0.4s, v28.4s, v18.4s
	ldr	q1, [sp, #368]                  ; 16-byte Folded Reload
	fmla	v1.4s, v23.4s, v16.4s
	fmls	v1.4s, v22.4s, v17.4s
	str	q1, [sp, #368]                  ; 16-byte Folded Spill
	sub	x11, x8, #96
	ld2	{ v16.4s, v17.4s }, [x11]
	mov	x11, sp
	st1	{ v16.2d, v17.2d }, [x11]       ; 32-byte Folded Spill
	fmla	v31.4s, v28.4s, v19.4s
	str	q31, [sp, #272]                 ; 16-byte Folded Spill
	sub	x11, x8, #64
	ld2	{ v16.4s, v17.4s }, [x11]
	fmls	v0.4s, v27.4s, v19.4s
	sub	x11, x8, #32
	ld2	{ v27.4s, v28.4s }, [x11]
	fmla	v30.4s, v21.4s, v7.4s
	str	q30, [sp, #320]                 ; 16-byte Folded Spill
	mov	v30.16b, v13.16b
	mov	v13.16b, v5.16b
	sub	x11, x9, #128
	ld2	{ v18.4s, v19.4s }, [x11]
	fmls	v15.4s, v20.4s, v7.4s
	stp	q0, q15, [sp, #384]             ; 32-byte Folded Spill
	sub	x11, x9, #96
	ld2	{ v6.4s, v7.4s }, [x11]
	ldr	q22, [sp, #416]                 ; 16-byte Folded Reload
	fmla	v22.4s, v3.4s, v24.4s
	sub	x11, x9, #32
	ld2	{ v20.4s, v21.4s }, [x11]
	fmla	v14.4s, v3.4s, v25.4s
	str	q14, [sp, #336]                 ; 16-byte Folded Spill
	mov	v14.16b, v26.16b
	fmls	v22.4s, v2.4s, v25.4s
	mov	v24.16b, v29.16b
	str	q22, [sp, #416]                 ; 16-byte Folded Spill
	sub	x11, x9, #64
	ldr	q2, [sp, #352]                  ; 16-byte Folded Reload
	fmla	v2.4s, v20.4s, v27.4s
	fmla	v2.4s, v21.4s, v28.4s
	str	q2, [sp, #352]                  ; 16-byte Folded Spill
	fmla	v24.4s, v21.4s, v27.4s
	fmls	v24.4s, v20.4s, v28.4s
	ldr	q26, [sp, #288]                 ; 16-byte Folded Reload
	ldp	q29, q31, [sp, #80]             ; 32-byte Folded Reload
	ldp	q15, q22, [sp, #112]            ; 32-byte Folded Reload
	ldp	q0, q1, [sp, #448]              ; 32-byte Folded Reload
	ldr	q23, [sp, #144]                 ; 16-byte Folded Reload
	ld2	{ v2.4s, v3.4s }, [x11]
	add	x11, sp, #32
	ld1	{ v4.2d, v5.2d }, [x11]         ; 32-byte Folded Reload
	fmla	v0.4s, v18.4s, v4.4s
	mov	x11, sp
	ld1	{ v20.2d, v21.2d }, [x11]       ; 32-byte Folded Reload
	fmla	v22.4s, v6.4s, v20.4s
	fmla	v1.4s, v2.4s, v16.4s
	fmla	v12.4s, v19.4s, v4.4s
	fmla	v14.4s, v7.4s, v20.4s
	fmla	v13.4s, v3.4s, v16.4s
	mov	x11, x8
	fmla	v1.4s, v3.4s, v17.4s
	str	q1, [sp, #464]                  ; 16-byte Folded Spill
	ld2	{ v8.4s, v9.4s }, [x11], #32
	fmls	v13.4s, v2.4s, v17.4s
	ld2	{ v27.4s, v28.4s }, [x11]
	add	x11, x8, #64
	fmla	v22.4s, v7.4s, v21.4s
	ld2	{ v2.4s, v3.4s }, [x11]
	add	x11, x8, #96
	fmls	v14.4s, v6.4s, v21.4s
	ld2	{ v6.4s, v7.4s }, [x11]
	mov	x11, x9
	fmla	v0.4s, v19.4s, v5.4s
	str	q0, [sp, #448]                  ; 16-byte Folded Spill
	ld2	{ v16.4s, v17.4s }, [x11], #32
	fmls	v12.4s, v18.4s, v5.4s
	ldr	q25, [sp, #160]                 ; 16-byte Folded Reload
	add	x12, x9, #64
	add	x13, x9, #96
	ld2	{ v18.4s, v19.4s }, [x12]
	ld2	{ v0.4s, v1.4s }, [x13]
	fmla	v26.4s, v16.4s, v8.4s
	fmla	v26.4s, v17.4s, v9.4s
	str	q26, [sp, #288]                 ; 16-byte Folded Spill
	fmla	v25.4s, v17.4s, v8.4s
	fmls	v25.4s, v16.4s, v9.4s
	ldr	q21, [sp, #304]                 ; 16-byte Folded Reload
	ldr	q20, [sp, #240]                 ; 16-byte Folded Reload
	ld2	{ v16.4s, v17.4s }, [x11]
	fmla	v23.4s, v18.4s, v2.4s
	fmla	v11.4s, v0.4s, v6.4s
	fmla	v11.4s, v1.4s, v7.4s
	fmla	v30.4s, v19.4s, v2.4s
	fmla	v21.4s, v1.4s, v6.4s
	fmls	v21.4s, v0.4s, v7.4s
	add	x11, x8, #160
	ld2	{ v0.4s, v1.4s }, [x11]
	fmla	v23.4s, v19.4s, v3.4s
	mov	v8.16b, v23.16b
	add	x11, x8, #192
	ld2	{ v6.4s, v7.4s }, [x11]
	fmls	v30.4s, v18.4s, v3.4s
	add	x11, x8, #224
	ld2	{ v2.4s, v3.4s }, [x11]
	fmla	v29.4s, v16.4s, v27.4s
	add	x11, x9, #224
	ld2	{ v18.4s, v19.4s }, [x11]
	fmla	v29.4s, v17.4s, v28.4s
	mov	v26.16b, v29.16b
	fmla	v20.4s, v17.4s, v27.4s
	fmls	v20.4s, v16.4s, v28.4s
	ldp	q17, q16, [sp, #176]            ; 32-byte Folded Reload
	add	x11, x9, #160
	add	x12, x9, #192
	fmla	v15.4s, v18.4s, v2.4s
	fmla	v15.4s, v19.4s, v3.4s
	mov	v9.16b, v15.16b
	fmla	v17.4s, v19.4s, v2.4s
	fmls	v17.4s, v18.4s, v3.4s
	ld2	{ v2.4s, v3.4s }, [x11]
	ld2	{ v4.4s, v5.4s }, [x12]
	fmla	v31.4s, v4.4s, v6.4s
	fmla	v31.4s, v5.4s, v7.4s
	mov	v27.16b, v31.16b
	fmla	v16.4s, v5.4s, v6.4s
	fmls	v16.4s, v4.4s, v7.4s
	ldp	q5, q4, [sp, #208]              ; 32-byte Folded Reload
	add	x11, x8, #128
	add	x12, x9, #128
	fmla	v10.4s, v2.4s, v0.4s
	fmla	v10.4s, v3.4s, v1.4s
	mov	v23.16b, v10.16b
	fmla	v5.4s, v3.4s, v0.4s
	fmls	v5.4s, v2.4s, v1.4s
	ld2	{ v0.4s, v1.4s }, [x11]
	ld2	{ v2.4s, v3.4s }, [x12]
	ldr	q10, [sp, #64]                  ; 16-byte Folded Reload
	fmla	v10.4s, v2.4s, v0.4s
	fmla	v10.4s, v3.4s, v1.4s
	fmla	v4.4s, v3.4s, v0.4s
	fmls	v4.4s, v2.4s, v1.4s
	ldp	q1, q31, [sp, #256]             ; 32-byte Folded Reload
	add	x10, x10, #64
	add	x8, x8, #512
	add	x9, x9, #512
	cmp	x10, x2
	b.le	LBB0_3
; %bb.4:                                ; %L234.loopexit
	stp	q24, q13, [sp, #128]            ; 32-byte Folded Spill
	str	q17, [sp, #176]                 ; 16-byte Folded Spill
	str	q30, [sp, #112]                 ; 16-byte Folded Spill
	sub	x8, x10, #63
	ldp	q29, q13, [sp, #320]            ; 32-byte Folded Reload
	ldr	q2, [sp, #416]                  ; 16-byte Folded Reload
	mov	v0.16b, v25.16b
	mov	v25.16b, v12.16b
	mov	v30.16b, v14.16b
	str	q21, [sp, #304]                 ; 16-byte Folded Spill
LBB0_5:                                 ; %L234
	add	x10, x8, #15
	lsl	x9, x8, #3
	cmp	x10, x2
	stp	q4, q20, [sp, #224]             ; 32-byte Folded Spill
	stp	q16, q5, [sp, #192]             ; 32-byte Folded Spill
	str	q0, [sp, #160]                  ; 16-byte Folded Spill
	b.le	LBB0_7
; %bb.6:
	stp	q29, q13, [sp, #320]            ; 32-byte Folded Spill
	ldr	q12, [sp, #400]                 ; 16-byte Folded Reload
	b	LBB0_8
LBB0_7:                                 ; %L239
	ldr	x10, [x0]
	add	x10, x10, x9
	sub	x11, x10, #8
	mov	v24.16b, v2.16b
	ld2	{ v14.4s, v15.4s }, [x11]
	add	x11, sp, #416
	st1	{ v14.2d, v15.2d }, [x11]       ; 32-byte Folded Spill
	add	x11, x10, #24
	ld2	{ v2.4s, v3.4s }, [x11]
	add	x11, x10, #56
	ld2	{ v4.4s, v5.4s }, [x11]
	add	x10, x10, #88
	ld2	{ v6.4s, v7.4s }, [x10]
	ldr	x10, [x1]
	add	x10, x10, x9
	sub	x11, x10, #8
	ld2	{ v16.4s, v17.4s }, [x11]
	add	x11, x10, #24
	ld2	{ v18.4s, v19.4s }, [x11]
	add	x11, x10, #56
	ld2	{ v20.4s, v21.4s }, [x11]
	add	x10, x10, #88
	ld2	{ v0.4s, v1.4s }, [x10]
	fmla	v13.4s, v16.4s, v14.4s
	fmla	v29.4s, v18.4s, v2.4s
	mov	v28.16b, v30.16b
	ldp	q30, q15, [sp, #256]            ; 32-byte Folded Reload
	fmla	v15.4s, v20.4s, v4.4s
	fmla	v30.4s, v0.4s, v6.4s
	fmla	v30.4s, v1.4s, v7.4s
	str	q30, [sp, #256]                 ; 16-byte Folded Spill
	mov	v30.16b, v28.16b
	fmla	v15.4s, v21.4s, v5.4s
	str	q15, [sp, #272]                 ; 16-byte Folded Spill
	fmla	v29.4s, v19.4s, v3.4s
	str	q29, [sp, #320]                 ; 16-byte Folded Spill
	add	x10, sp, #416
	ld1	{ v28.2d, v29.2d }, [x10]       ; 32-byte Folded Reload
	fmla	v13.4s, v17.4s, v29.4s
	str	q13, [sp, #336]                 ; 16-byte Folded Spill
	fmla	v24.4s, v17.4s, v28.4s
	ldp	q31, q12, [sp, #384]            ; 32-byte Folded Reload
	fmla	v12.4s, v19.4s, v2.4s
	fmla	v31.4s, v21.4s, v4.4s
	ldr	q15, [sp, #368]                 ; 16-byte Folded Reload
	fmla	v15.4s, v1.4s, v6.4s
	fmls	v15.4s, v0.4s, v7.4s
	fmls	v31.4s, v20.4s, v5.4s
	stp	q15, q31, [sp, #368]            ; 32-byte Folded Spill
	fmls	v12.4s, v18.4s, v3.4s
	fmls	v24.4s, v16.4s, v29.4s
	mov	v2.16b, v24.16b
LBB0_8:                                 ; %L275
	add	x10, x8, #31
	cmp	x10, x2
	str	q2, [sp, #416]                  ; 16-byte Folded Spill
	b.le	LBB0_10
; %bb.9:
	ldr	q24, [sp, #144]                 ; 16-byte Folded Reload
	b	LBB0_11
LBB0_10:                                ; %L280
	ldr	x10, [x0]
	add	x10, x10, x9
	add	x11, x10, #120
	ld2	{ v0.4s, v1.4s }, [x11]
	add	x11, x10, #152
	ld2	{ v2.4s, v3.4s }, [x11]
	add	x11, x10, #184
	ld2	{ v4.4s, v5.4s }, [x11]
	add	x10, x10, #216
	ld2	{ v6.4s, v7.4s }, [x10]
	ldr	x10, [x1]
	add	x10, x10, x9
	add	x11, x10, #120
	ld2	{ v16.4s, v17.4s }, [x11]
	add	x11, x10, #152
	ld2	{ v18.4s, v19.4s }, [x11]
	add	x11, x10, #184
	ld2	{ v20.4s, v21.4s }, [x11]
	add	x10, x10, #216
	ld2	{ v13.4s, v14.4s }, [x10]
	ldp	q24, q28, [sp, #448]            ; 32-byte Folded Reload
	fmla	v24.4s, v16.4s, v0.4s
	fmla	v22.4s, v18.4s, v2.4s
	fmla	v28.4s, v20.4s, v4.4s
	ldr	q29, [sp, #352]                 ; 16-byte Folded Reload
	fmla	v29.4s, v13.4s, v6.4s
	fmla	v29.4s, v14.4s, v7.4s
	str	q29, [sp, #352]                 ; 16-byte Folded Spill
	fmla	v28.4s, v21.4s, v5.4s
	fmla	v22.4s, v19.4s, v3.4s
	fmla	v24.4s, v17.4s, v1.4s
	stp	q24, q28, [sp, #448]            ; 32-byte Folded Spill
	fmla	v25.4s, v17.4s, v0.4s
	fmla	v30.4s, v19.4s, v2.4s
	ldp	q31, q24, [sp, #128]            ; 32-byte Folded Reload
	fmla	v24.4s, v21.4s, v4.4s
	fmla	v31.4s, v14.4s, v6.4s
	fmls	v31.4s, v13.4s, v7.4s
	str	q31, [sp, #128]                 ; 16-byte Folded Spill
	fmls	v24.4s, v20.4s, v5.4s
	fmls	v30.4s, v18.4s, v3.4s
	fmls	v25.4s, v16.4s, v1.4s
LBB0_11:                                ; %L316
	add	x10, x8, #47
	cmp	x10, x2
	b.le	LBB0_13
; %bb.12:
	ldp	q31, q16, [sp, #160]            ; 32-byte Folded Reload
	ldr	q17, [sp, #240]                 ; 16-byte Folded Reload
	ldp	q6, q20, [sp, #112]             ; 32-byte Folded Reload
	ldr	q7, [sp, #192]                  ; 16-byte Folded Reload
	ldp	q19, q18, [sp, #368]            ; 32-byte Folded Reload
	ldr	q21, [sp, #336]                 ; 16-byte Folded Reload
	b	LBB0_14
LBB0_13:                                ; %L321
	ldr	x10, [x0]
	add	x10, x10, x9
	add	x10, x10, #248
	mov	x11, x10
	ldr	q7, [sp, #304]                  ; 16-byte Folded Reload
	mov	v0.16b, v30.16b
	ld2	{ v15.4s, v16.4s }, [x11], #32
	str	q12, [sp, #400]                 ; 16-byte Folded Spill
	str	q24, [sp, #144]                 ; 16-byte Folded Spill
	mov	v24.16b, v30.16b
	ld2	{ v30.4s, v31.4s }, [x11]
	add	x11, x10, #64
	ld2	{ v4.4s, v5.4s }, [x11]
	add	x10, x10, #96
	ld2	{ v2.4s, v3.4s }, [x10]
	ldr	x10, [x1]
	add	x9, x10, x9
	add	x9, x9, #248
	mov	x10, x9
	ld2	{ v0.4s, v1.4s }, [x10], #32
	ld2	{ v18.4s, v19.4s }, [x10]
	add	x10, x9, #64
	ld2	{ v20.4s, v21.4s }, [x10]
	add	x9, x9, #96
	ld2	{ v13.4s, v14.4s }, [x9]
	fmla	v26.4s, v18.4s, v30.4s
	fmla	v8.4s, v20.4s, v4.4s
	fmla	v11.4s, v13.4s, v2.4s
	ldr	q6, [sp, #288]                  ; 16-byte Folded Reload
	fmla	v6.4s, v0.4s, v15.4s
	fmla	v6.4s, v1.4s, v16.4s
	str	q6, [sp, #288]                  ; 16-byte Folded Spill
	fmla	v11.4s, v14.4s, v3.4s
	fmla	v8.4s, v21.4s, v5.4s
	fmla	v26.4s, v19.4s, v31.4s
	ldr	q17, [sp, #240]                 ; 16-byte Folded Reload
	fmla	v17.4s, v19.4s, v30.4s
	mov	v29.16b, v30.16b
	mov	v30.16b, v31.16b
	ldr	q6, [sp, #112]                  ; 16-byte Folded Reload
	fmla	v6.4s, v21.4s, v4.4s
	fmla	v7.4s, v14.4s, v2.4s
	ldr	q31, [sp, #160]                 ; 16-byte Folded Reload
	fmla	v31.4s, v1.4s, v15.4s
	fmls	v31.4s, v0.4s, v16.4s
	fmls	v7.4s, v13.4s, v3.4s
	str	q7, [sp, #304]                  ; 16-byte Folded Spill
	fmls	v6.4s, v20.4s, v5.4s
	fmls	v17.4s, v18.4s, v30.4s
	mov	v30.16b, v24.16b
	ldp	q20, q24, [sp, #128]            ; 32-byte Folded Reload
	ldp	q18, q12, [sp, #384]            ; 32-byte Folded Reload
	ldp	q16, q7, [sp, #176]             ; 32-byte Folded Reload
	ldr	q19, [sp, #368]                 ; 16-byte Folded Reload
	ldr	q21, [sp, #336]                 ; 16-byte Folded Reload
LBB0_14:                                ; %pass
	sub	x9, x2, x8
	add	x10, x9, #1
	add	x11, x9, #16
	cmp	x10, #0
	csinc	x10, x11, x9, lt
	and	x9, x10, #0xfffffffffffffff0
	movi	d0, #0000000000000000
	add	x9, x9, x8
	cmp	x9, x2
	movi	d1, #0000000000000000
	b.gt	LBB0_17
; %bb.15:                               ; %L974.lr.ph
	asr	x10, x10, #4
	ldr	x11, [x0]
	ldr	x12, [x1]
	lsl	x10, x10, #7
	add	x8, x10, x8, lsl #3
	sub	x10, x8, #4
	add	x8, x11, x10
	add	x10, x12, x10
LBB0_16:                                ; %L974
                                        ; =>This Inner Loop Header: Depth=1
	ldp	s2, s3, [x8, #-4]
	ldp	s4, s5, [x10, #-4]
	fmadd	s0, s2, s4, s0
	fmadd	s0, s3, s5, s0
	fmadd	s1, s2, s5, s1
	fmsub	s1, s3, s4, s1
	add	x9, x9, #1
	add	x8, x8, #8
	add	x10, x10, #8
	cmp	x9, x2
	b.le	LBB0_16
LBB0_17:                                ; %L976
	fadd	v2.4s, v18.4s, v24.4s
	ldr	q3, [sp, #416]                  ; 16-byte Folded Reload
	fadd	v3.4s, v3.4s, v25.4s
	fadd	v4.4s, v19.4s, v20.4s
	fadd	v5.4s, v12.4s, v30.4s
	fadd	v6.4s, v6.4s, v7.4s
	ldr	q7, [sp, #224]                  ; 16-byte Folded Reload
	fadd	v7.4s, v31.4s, v7.4s
	ldr	q18, [sp, #304]                 ; 16-byte Folded Reload
	fadd	v16.4s, v18.4s, v16.4s
	ldr	q18, [sp, #208]                 ; 16-byte Folded Reload
	fadd	v17.4s, v17.4s, v18.4s
	fadd	v5.4s, v5.4s, v17.4s
	fadd	v4.4s, v4.4s, v16.4s
	fadd	v3.4s, v3.4s, v7.4s
	fadd	v2.4s, v2.4s, v6.4s
	fadd	v2.4s, v3.4s, v2.4s
	fadd	v3.4s, v5.4s, v4.4s
	fadd	v2.4s, v2.4s, v3.4s
	ext	v3.16b, v2.16b, v2.16b, #8
	fadd	v2.2s, v2.2s, v3.2s
	dup	v3.2s, v2.s[1]
	ldp	q6, q4, [sp, #256]              ; 32-byte Folded Reload
	ldp	q5, q7, [sp, #448]              ; 32-byte Folded Reload
	fadd	v4.4s, v4.4s, v7.4s
	fadd	v5.4s, v21.4s, v5.4s
	ldr	q7, [sp, #352]                  ; 16-byte Folded Reload
	fadd	v6.4s, v6.4s, v7.4s
	ldr	q7, [sp, #320]                  ; 16-byte Folded Reload
	fadd	v7.4s, v7.4s, v22.4s
	fadd	v16.4s, v8.4s, v27.4s
	ldr	q17, [sp, #288]                 ; 16-byte Folded Reload
	fadd	v17.4s, v17.4s, v10.4s
	fadd	v18.4s, v11.4s, v9.4s
	fadd	v19.4s, v26.4s, v23.4s
	fadd	v7.4s, v7.4s, v19.4s
	fadd	v6.4s, v6.4s, v18.4s
	fadd	v5.4s, v5.4s, v17.4s
	fadd	v4.4s, v4.4s, v16.4s
	fadd	v4.4s, v5.4s, v4.4s
	fadd	v5.4s, v7.4s, v6.4s
	fadd	v4.4s, v4.4s, v5.4s
	ext	v5.16b, v4.16b, v4.16b, #8
	fadd	v4.2s, v4.2s, v5.2s
	dup	v5.2s, v4.s[1]
	fadd	v2.2s, v2.2s, v3.2s
	fadd	v3.2s, v4.2s, v5.2s
	fadd	s0, s3, s0
	fadd	s1, s2, s1
	add	sp, sp, #480
	ldp	x28, x27, [sp, #64]             ; 16-byte Folded Reload
	ldp	d9, d8, [sp, #48]               ; 16-byte Folded Reload
	ldp	d11, d10, [sp, #32]             ; 16-byte Folded Reload
	ldp	d13, d12, [sp, #16]             ; 16-byte Folded Reload
	ldp	d15, d14, [sp], #80             ; 16-byte Folded Reload
	ret
                                        ; -- End function
	.section	__DATA,__const
	.p2align	3, 0x0                          ; @"+Main.Base.Complex#10987"
"l_+Main.Base.Complex#10987":
	.quad	"l_+Main.Base.Complex#10987.jit"

.set "l_+Main.Base.Complex#10987.jit", 4752442592
.subsections_via_symbols
