	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	_julia_vdot_6689                ; -- Begin function julia_vdot_6689
	.p2align	2
_julia_vdot_6689:                       ; @julia_vdot_6689
; Function Signature: vdot(Base.Val{8}, Base.Val{4}, InnerBLAS.UnitStride, InnerBLAS.ConjTrans, Array{Base.Complex{Float64}, 1}, Array{Base.Complex{Float64}, 1}, Int64)
; %bb.0:                                ; %top
	;DEBUG_VALUE: vdot:x <- [$x0+0]
	;DEBUG_VALUE: vdot:x <- [$x0+0]
	;DEBUG_VALUE: vdot:y <- [$x1+0]
	;DEBUG_VALUE: vdot:y <- [$x1+0]
	;DEBUG_VALUE: vdot:n <- $x2
	;DEBUG_VALUE: vdot:n <- $x2
	sub	sp, sp, #480
	stp	d15, d14, [sp, #400]            ; 16-byte Folded Spill
	stp	d13, d12, [sp, #416]            ; 16-byte Folded Spill
	stp	d11, d10, [sp, #432]            ; 16-byte Folded Spill
	stp	d9, d8, [sp, #448]              ; 16-byte Folded Spill
	stp	x28, x27, [sp, #464]            ; 16-byte Folded Spill
	cmp	x2, #32
	b.ge	LBB0_2
; %bb.1:
	movi	v13.2d, #0000000000000000
	mov	w9, #1                          ; =0x1
	movi	v0.2d, #0000000000000000
	str	q0, [sp, #128]                  ; 16-byte Folded Spill
	movi	v30.2d, #0000000000000000
	stp	q0, q0, [sp, #96]               ; 32-byte Folded Spill
	movi	v19.2d, #0000000000000000
	str	q0, [sp, #288]                  ; 16-byte Folded Spill
	movi	v10.2d, #0000000000000000
	stp	q0, q0, [sp]                    ; 32-byte Folded Spill
	stp	q0, q0, [sp, #48]               ; 32-byte Folded Spill
	str	q0, [sp, #32]                   ; 16-byte Folded Spill
	movi	v5.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v25.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	movi	v8.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v22.2d, #0000000000000000
	movi	v12.2d, #0000000000000000
	movi	v9.2d, #0000000000000000
	str	q0, [sp, #384]                  ; 16-byte Folded Spill
	movi	v11.2d, #0000000000000000
	str	q0, [sp, #80]                   ; 16-byte Folded Spill
	str	q0, [sp, #240]                  ; 16-byte Folded Spill
	movi	v18.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	b	LBB0_5
LBB0_2:                                 ; %L232.lr.ph
	movi	v18.2d, #0000000000000000
	ldr	x9, [x0]
	movi	v20.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	ldr	x10, [x1]
	add	x9, x9, #256
	movi	v16.2d, #0000000000000000
	add	x10, x10, #256
	movi	v0.2d, #0000000000000000
	str	q0, [sp, #384]                  ; 16-byte Folded Spill
	mov	w11, #32                        ; =0x20
	movi	v11.2d, #0000000000000000
	movi	v12.2d, #0000000000000000
	str	q0, [sp, #240]                  ; 16-byte Folded Spill
	movi	v22.2d, #0000000000000000
	stp	q0, q0, [sp, #144]              ; 32-byte Folded Spill
	movi	v9.2d, #0000000000000000
	stp	q0, q0, [sp, #336]              ; 32-byte Folded Spill
	movi	v8.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v14.2d, #0000000000000000
	movi	v15.2d, #0000000000000000
	movi	v26.2d, #0000000000000000
	movi	v25.2d, #0000000000000000
	movi	v10.2d, #0000000000000000
	movi	v29.2d, #0000000000000000
	stp	q0, q0, [sp, #304]              ; 32-byte Folded Spill
	movi	v31.2d, #0000000000000000
	movi	v24.2d, #0000000000000000
	movi	v30.2d, #0000000000000000
	movi	v13.2d, #0000000000000000
LBB0_3:                                 ; %L232
                                        ; =>This Inner Loop Header: Depth=1
	stp	q16, q29, [sp, #272]            ; 32-byte Folded Spill
	str	q22, [sp, #368]                 ; 16-byte Folded Spill
	stp	q17, q20, [sp, #64]             ; 32-byte Folded Spill
	stp	q7, q6, [sp, #192]              ; 32-byte Folded Spill
	stp	q11, q18, [sp, #96]             ; 32-byte Folded Spill
	str	q5, [sp, #224]                  ; 16-byte Folded Spill
	str	q21, [sp, #128]                 ; 16-byte Folded Spill
	sub	x12, x9, #256
	ld2	{ v0.2d, v1.2d }, [x12]
	sub	x12, x9, #224
	ld2	{ v16.2d, v17.2d }, [x12]
	sub	x12, x9, #192
	ld2	{ v18.2d, v19.2d }, [x12]
	sub	x12, x9, #160
	ld2	{ v2.2d, v3.2d }, [x12]
	sub	x12, x10, #256
	ld2	{ v6.2d, v7.2d }, [x12]
	sub	x12, x10, #224
	ld2	{ v20.2d, v21.2d }, [x12]
	sub	x12, x10, #192
	sub	x13, x10, #160
	ld2	{ v22.2d, v23.2d }, [x12]
	ld2	{ v27.2d, v28.2d }, [x13]
	ldr	q29, [sp, #336]                 ; 16-byte Folded Reload
	fmla	v29.2d, v6.2d, v0.2d
	mov	v11.16b, v12.16b
	ldr	q12, [sp, #352]                 ; 16-byte Folded Reload
	fmla	v12.2d, v20.2d, v16.2d
	fmla	v8.2d, v22.2d, v18.2d
	fmla	v4.2d, v27.2d, v2.2d
	fmla	v24.2d, v21.2d, v16.2d
	fmla	v30.2d, v23.2d, v18.2d
	fmla	v13.2d, v28.2d, v2.2d
	fmla	v4.2d, v28.2d, v3.2d
	str	q4, [sp, #256]                  ; 16-byte Folded Spill
	sub	x12, x9, #128
	ld2	{ v4.2d, v5.2d }, [x12]
	fmls	v13.2d, v27.2d, v3.2d
	sub	x12, x9, #96
	ld2	{ v2.2d, v3.2d }, [x12]
	fmla	v8.2d, v23.2d, v19.2d
	sub	x12, x9, #64
	ld2	{ v27.2d, v28.2d }, [x12]
	fmls	v30.2d, v22.2d, v19.2d
	str	q30, [sp, #176]                 ; 16-byte Folded Spill
	sub	x12, x9, #32
	ld2	{ v22.2d, v23.2d }, [x12]
	fmla	v12.2d, v21.2d, v17.2d
	str	q12, [sp, #352]                 ; 16-byte Folded Spill
	mov	v12.16b, v11.16b
	sub	x12, x10, #128
	ld2	{ v18.2d, v19.2d }, [x12]
	fmls	v24.2d, v20.2d, v17.2d
	sub	x12, x10, #96
	ld2	{ v16.2d, v17.2d }, [x12]
	ldr	q30, [sp, #320]                 ; 16-byte Folded Reload
	fmla	v30.2d, v7.2d, v0.2d
	sub	x12, x10, #32
	ld2	{ v20.2d, v21.2d }, [x12]
	fmla	v29.2d, v7.2d, v1.2d
	str	q29, [sp, #336]                 ; 16-byte Folded Spill
	ldr	q29, [sp, #288]                 ; 16-byte Folded Reload
	fmls	v30.2d, v6.2d, v1.2d
	str	q30, [sp, #320]                 ; 16-byte Folded Spill
	sub	x12, x10, #64
	fmla	v9.2d, v20.2d, v22.2d
	fmla	v9.2d, v21.2d, v23.2d
	fmla	v31.2d, v21.2d, v22.2d
	fmls	v31.2d, v20.2d, v23.2d
	ldr	q22, [sp, #368]                 ; 16-byte Folded Reload
	ld2	{ v0.2d, v1.2d }, [x12]
	fmla	v22.2d, v18.2d, v4.2d
	ldp	q20, q7, [sp, #144]             ; 32-byte Folded Reload
	fmla	v7.2d, v16.2d, v2.2d
	fmla	v20.2d, v0.2d, v27.2d
	fmla	v10.2d, v19.2d, v4.2d
	fmla	v29.2d, v17.2d, v2.2d
	ldr	q6, [sp, #304]                  ; 16-byte Folded Reload
	fmla	v6.2d, v1.2d, v27.2d
	mov	x12, x9
	fmla	v20.2d, v1.2d, v28.2d
	str	q20, [sp, #144]                 ; 16-byte Folded Spill
	ld2	{ v20.2d, v21.2d }, [x12], #32
	fmls	v6.2d, v0.2d, v28.2d
	str	q6, [sp, #304]                  ; 16-byte Folded Spill
	ldp	q23, q30, [sp, #80]             ; 32-byte Folded Reload
	ldp	q28, q27, [sp, #112]            ; 32-byte Folded Reload
	ldr	q11, [sp, #384]                 ; 16-byte Folded Reload
	ld2	{ v0.2d, v1.2d }, [x12]
	add	x12, x9, #64
	fmla	v7.2d, v17.2d, v3.2d
	str	q7, [sp, #160]                  ; 16-byte Folded Spill
	ld2	{ v6.2d, v7.2d }, [x12]
	add	x12, x9, #96
	fmls	v29.2d, v16.2d, v3.2d
	ld2	{ v2.2d, v3.2d }, [x12]
	mov	x12, x10
	fmla	v22.2d, v19.2d, v5.2d
	ld2	{ v16.2d, v17.2d }, [x12], #32
	fmls	v10.2d, v18.2d, v5.2d
	add	x13, x10, #64
	add	x14, x10, #96
	ld2	{ v4.2d, v5.2d }, [x13]
	ld2	{ v18.2d, v19.2d }, [x14]
	fmla	v11.2d, v16.2d, v20.2d
	fmla	v11.2d, v17.2d, v21.2d
	str	q11, [sp, #384]                 ; 16-byte Folded Spill
	fmla	v14.2d, v17.2d, v20.2d
	fmls	v14.2d, v16.2d, v21.2d
	ld2	{ v16.2d, v17.2d }, [x12]
	fmla	v12.2d, v4.2d, v6.2d
	ldr	q20, [sp, #240]                 ; 16-byte Folded Reload
	fmla	v20.2d, v18.2d, v2.2d
	fmla	v20.2d, v19.2d, v3.2d
	str	q20, [sp, #240]                 ; 16-byte Folded Spill
	fmla	v26.2d, v5.2d, v6.2d
	fmla	v25.2d, v19.2d, v2.2d
	fmls	v25.2d, v18.2d, v3.2d
	add	x12, x9, #160
	ld2	{ v2.2d, v3.2d }, [x12]
	fmla	v12.2d, v5.2d, v7.2d
	add	x12, x9, #192
	ld2	{ v18.2d, v19.2d }, [x12]
	fmls	v26.2d, v4.2d, v7.2d
	add	x12, x9, #224
	ld2	{ v4.2d, v5.2d }, [x12]
	fmla	v30.2d, v16.2d, v0.2d
	add	x12, x10, #224
	ld2	{ v6.2d, v7.2d }, [x12]
	fmla	v30.2d, v17.2d, v1.2d
	mov	v11.16b, v30.16b
	fmla	v15.2d, v17.2d, v0.2d
	fmls	v15.2d, v16.2d, v1.2d
	ldr	q17, [sp, #64]                  ; 16-byte Folded Reload
	ldr	q16, [sp, #272]                 ; 16-byte Folded Reload
	add	x12, x10, #160
	add	x13, x10, #192
	fmla	v16.2d, v6.2d, v4.2d
	fmla	v16.2d, v7.2d, v5.2d
	fmla	v17.2d, v7.2d, v4.2d
	fmls	v17.2d, v6.2d, v5.2d
	ldp	q30, q7, [sp, #176]             ; 32-byte Folded Reload
	ldr	q6, [sp, #208]                  ; 16-byte Folded Reload
	ld2	{ v0.2d, v1.2d }, [x13]
	fmla	v27.2d, v0.2d, v18.2d
	ld2	{ v4.2d, v5.2d }, [x12]
	fmla	v27.2d, v1.2d, v19.2d
	mov	v21.16b, v27.16b
	fmla	v7.2d, v1.2d, v18.2d
	fmls	v7.2d, v0.2d, v19.2d
	add	x12, x9, #128
	add	x13, x10, #128
	fmla	v23.2d, v4.2d, v2.2d
	fmla	v23.2d, v5.2d, v3.2d
	mov	v20.16b, v23.16b
	fmla	v6.2d, v5.2d, v2.2d
	fmls	v6.2d, v4.2d, v3.2d
	ldr	q5, [sp, #224]                  ; 16-byte Folded Reload
	ldr	q4, [sp, #256]                  ; 16-byte Folded Reload
	ld2	{ v0.2d, v1.2d }, [x12]
	ld2	{ v2.2d, v3.2d }, [x13]
	fmla	v28.2d, v2.2d, v0.2d
	fmla	v28.2d, v3.2d, v1.2d
	mov	v18.16b, v28.16b
	fmla	v5.2d, v3.2d, v0.2d
	fmls	v5.2d, v2.2d, v1.2d
	add	x11, x11, #32
	add	x9, x9, #512
	add	x10, x10, #512
	cmp	x11, x2
	b.le	LBB0_3
; %bb.4:                                ; %L234.loopexit
	stp	q31, q25, [sp]                  ; 32-byte Folded Spill
	stp	q13, q9, [sp, #96]              ; 32-byte Folded Spill
	stp	q26, q15, [sp, #32]             ; 32-byte Folded Spill
	mov	v19.16b, v10.16b
	str	q24, [sp, #128]                 ; 16-byte Folded Spill
	stp	q14, q12, [sp, #64]             ; 32-byte Folded Spill
	ldp	q9, q12, [sp, #144]             ; 32-byte Folded Reload
	sub	x9, x11, #31
	ldp	q25, q1, [sp, #336]             ; 32-byte Folded Reload
	ldp	q10, q13, [sp, #304]            ; 32-byte Folded Reload
	str	q29, [sp, #288]                 ; 16-byte Folded Spill
LBB0_5:                                 ; %L234
	add	x11, x9, #7
	lsl	x10, x9, #4
	cmp	x11, x2
	str	q16, [sp, #272]                 ; 16-byte Folded Spill
	str	q22, [sp, #368]                 ; 16-byte Folded Spill
	stp	q7, q6, [sp, #192]              ; 32-byte Folded Spill
	b.le	LBB0_7
; %bb.6:
	str	q30, [sp, #176]                 ; 16-byte Folded Spill
	mov	v24.16b, v17.16b
	str	q4, [sp, #256]                  ; 16-byte Folded Spill
	stp	q25, q1, [sp, #336]             ; 32-byte Folded Spill
	b	LBB0_8
LBB0_7:                                 ; %L239
	mov	v24.16b, v17.16b
	ldr	x11, [x0]
	add	x11, x11, x10
	sub	x12, x11, #16
	mov	v26.16b, v1.16b
	ld2	{ v14.2d, v15.2d }, [x12]
	add	x12, x11, #16
	mov	v31.16b, v30.16b
	ld2	{ v29.2d, v30.2d }, [x12]
	add	x12, x11, #48
	ld2	{ v2.2d, v3.2d }, [x12]
	add	x11, x11, #80
	ld2	{ v6.2d, v7.2d }, [x11]
	ldr	x11, [x1]
	add	x11, x11, x10
	sub	x12, x11, #16
	ld2	{ v16.2d, v17.2d }, [x12]
	add	x12, x11, #16
	ld2	{ v22.2d, v23.2d }, [x12]
	add	x12, x11, #48
	ld2	{ v27.2d, v28.2d }, [x12]
	add	x11, x11, #80
	ld2	{ v0.2d, v1.2d }, [x11]
	fmla	v25.2d, v16.2d, v14.2d
	fmla	v26.2d, v22.2d, v29.2d
	fmla	v8.2d, v27.2d, v2.2d
	fmla	v4.2d, v0.2d, v6.2d
	fmla	v4.2d, v1.2d, v7.2d
	str	q4, [sp, #256]                  ; 16-byte Folded Spill
	fmla	v8.2d, v28.2d, v3.2d
	fmla	v26.2d, v23.2d, v30.2d
	fmla	v25.2d, v17.2d, v15.2d
	stp	q25, q26, [sp, #336]            ; 32-byte Folded Spill
	fmla	v13.2d, v17.2d, v14.2d
	ldr	q4, [sp, #128]                  ; 16-byte Folded Reload
	fmla	v4.2d, v23.2d, v29.2d
	fmla	v31.2d, v28.2d, v2.2d
	ldr	q25, [sp, #96]                  ; 16-byte Folded Reload
	fmla	v25.2d, v1.2d, v6.2d
	fmls	v25.2d, v0.2d, v7.2d
	str	q25, [sp, #96]                  ; 16-byte Folded Spill
	fmls	v31.2d, v27.2d, v3.2d
	str	q31, [sp, #176]                 ; 16-byte Folded Spill
	fmls	v4.2d, v22.2d, v30.2d
	str	q4, [sp, #128]                  ; 16-byte Folded Spill
	fmls	v13.2d, v16.2d, v15.2d
LBB0_8:                                 ; %L275
	add	x11, x9, #15
	cmp	x11, x2
	str	q5, [sp, #224]                  ; 16-byte Folded Spill
	str	q13, [sp, #320]                 ; 16-byte Folded Spill
	b.le	LBB0_10
; %bb.9:
	str	q10, [sp, #304]                 ; 16-byte Folded Spill
	ldp	q14, q13, [sp, #64]             ; 32-byte Folded Reload
	ldr	q10, [sp, #240]                 ; 16-byte Folded Reload
	ldr	q15, [sp, #48]                  ; 16-byte Folded Reload
	mov	v17.16b, v24.16b
	ldr	q30, [sp]                       ; 16-byte Folded Reload
	b	LBB0_11
LBB0_10:                                ; %L280
	ldr	x11, [x0]
	add	x11, x11, x10
	add	x12, x11, #112
	ld2	{ v25.2d, v26.2d }, [x12]
	add	x12, x11, #144
	ld2	{ v2.2d, v3.2d }, [x12]
	add	x12, x11, #176
	ld2	{ v4.2d, v5.2d }, [x12]
	add	x11, x11, #208
	ld2	{ v6.2d, v7.2d }, [x11]
	ldr	x11, [x1]
	add	x11, x11, x10
	add	x12, x11, #112
	ld2	{ v16.2d, v17.2d }, [x12]
	add	x12, x11, #144
	ld2	{ v22.2d, v23.2d }, [x12]
	add	x12, x11, #176
	ld2	{ v27.2d, v28.2d }, [x12]
	add	x11, x11, #208
	ld2	{ v30.2d, v31.2d }, [x11]
	ldr	q0, [sp, #368]                  ; 16-byte Folded Reload
	fmla	v0.2d, v16.2d, v25.2d
	fmla	v12.2d, v22.2d, v2.2d
	fmla	v9.2d, v27.2d, v4.2d
	ldr	q1, [sp, #112]                  ; 16-byte Folded Reload
	fmla	v1.2d, v30.2d, v6.2d
	fmla	v1.2d, v31.2d, v7.2d
	str	q1, [sp, #112]                  ; 16-byte Folded Spill
	fmla	v9.2d, v28.2d, v5.2d
	fmla	v12.2d, v23.2d, v3.2d
	fmla	v0.2d, v17.2d, v26.2d
	str	q0, [sp, #368]                  ; 16-byte Folded Spill
	fmla	v19.2d, v17.2d, v25.2d
	ldr	q1, [sp, #288]                  ; 16-byte Folded Reload
	fmla	v1.2d, v23.2d, v2.2d
	fmla	v10.2d, v28.2d, v4.2d
	ldr	q0, [sp]                        ; 16-byte Folded Reload
	fmla	v0.2d, v31.2d, v6.2d
	fmls	v0.2d, v30.2d, v7.2d
	mov	v30.16b, v0.16b
	fmls	v10.2d, v27.2d, v5.2d
	fmls	v1.2d, v22.2d, v3.2d
	stp	q1, q10, [sp, #288]             ; 32-byte Folded Spill
	fmls	v19.2d, v16.2d, v26.2d
	ldp	q14, q13, [sp, #64]             ; 32-byte Folded Reload
	ldr	q10, [sp, #240]                 ; 16-byte Folded Reload
	ldr	q15, [sp, #48]                  ; 16-byte Folded Reload
	mov	v17.16b, v24.16b
LBB0_11:                                ; %L316
	add	x11, x9, #23
	cmp	x11, x2
	b.le	LBB0_13
; %bb.12:
	ldr	q22, [sp, #368]                 ; 16-byte Folded Reload
	mov	v29.16b, v12.16b
	ldp	q12, q24, [sp, #112]            ; 32-byte Folded Reload
	ldp	q16, q6, [sp, #16]              ; 32-byte Folded Reload
	ldp	q23, q7, [sp, #176]             ; 32-byte Folded Reload
	ldr	q25, [sp, #96]                  ; 16-byte Folded Reload
	b	LBB0_14
LBB0_13:                                ; %L321
	ldr	x11, [x0]
	add	x11, x11, x10
	add	x11, x11, #240
	mov	x12, x11
	ld2	{ v0.2d, v1.2d }, [x12], #32
	ld2	{ v2.2d, v3.2d }, [x12]
	add	x12, x11, #64
	ld2	{ v4.2d, v5.2d }, [x12]
	add	x11, x11, #96
	ld2	{ v6.2d, v7.2d }, [x11]
	ldr	x11, [x1]
	add	x10, x11, x10
	add	x10, x10, #240
	mov	x11, x10
	mov	v24.16b, v30.16b
	ld2	{ v30.2d, v31.2d }, [x11], #32
	ld2	{ v22.2d, v23.2d }, [x11]
	add	x11, x10, #64
	ld2	{ v27.2d, v28.2d }, [x11]
	add	x10, x10, #96
	ld2	{ v25.2d, v26.2d }, [x10]
	fmla	v11.2d, v22.2d, v2.2d
	fmla	v13.2d, v27.2d, v4.2d
	fmla	v10.2d, v25.2d, v6.2d
	ldr	q29, [sp, #384]                 ; 16-byte Folded Reload
	fmla	v29.2d, v30.2d, v0.2d
	fmla	v29.2d, v31.2d, v1.2d
	str	q29, [sp, #384]                 ; 16-byte Folded Spill
	fmla	v10.2d, v26.2d, v7.2d
	fmla	v13.2d, v28.2d, v5.2d
	fmla	v11.2d, v23.2d, v3.2d
	fmla	v15.2d, v23.2d, v2.2d
	ldp	q16, q29, [sp, #16]             ; 32-byte Folded Reload
	fmla	v29.2d, v28.2d, v4.2d
	fmla	v16.2d, v26.2d, v6.2d
	fmla	v14.2d, v31.2d, v0.2d
	fmls	v14.2d, v30.2d, v1.2d
	mov	v30.16b, v24.16b
	fmls	v16.2d, v25.2d, v7.2d
	mov	v6.16b, v29.16b
	fmls	v6.2d, v27.2d, v5.2d
	fmls	v15.2d, v22.2d, v3.2d
	ldr	q22, [sp, #368]                 ; 16-byte Folded Reload
	mov	v29.16b, v12.16b
	ldp	q12, q24, [sp, #112]            ; 32-byte Folded Reload
	ldp	q23, q7, [sp, #176]             ; 32-byte Folded Reload
	ldr	q25, [sp, #96]                  ; 16-byte Folded Reload
LBB0_14:                                ; %pass
	sub	x10, x2, x9
	add	x11, x10, #1
	add	x12, x10, #8
	cmp	x11, #0
	csinc	x11, x12, x10, lt
	and	x10, x11, #0xfffffffffffffff8
	movi	d1, #0000000000000000
	add	x10, x10, x9
	cmp	x10, x2
	movi	d0, #0000000000000000
	b.gt	LBB0_17
; %bb.15:                               ; %L530.lr.ph
	asr	x11, x11, #3
	ldr	x12, [x0]
	ldr	x13, [x1]
	lsl	x11, x11, #7
	add	x9, x11, x9, lsl #4
	sub	x11, x9, #8
	add	x9, x12, x11
	add	x11, x13, x11
LBB0_16:                                ; %L530
                                        ; =>This Inner Loop Header: Depth=1
	ldp	d2, d3, [x9, #-8]
	ldp	d4, d5, [x11, #-8]
	fmadd	d1, d2, d4, d1
	fmadd	d1, d3, d5, d1
	fmadd	d0, d2, d5, d0
	fmsub	d0, d3, d4, d0
	add	x10, x10, #1
	add	x9, x9, #16
	add	x11, x11, #16
	cmp	x10, x2
	b.le	LBB0_16
LBB0_17:                                ; %L532
	ldp	q2, q3, [sp, #304]              ; 32-byte Folded Reload
	fadd	v2.2d, v23.2d, v2.2d
	fadd	v3.2d, v3.2d, v19.2d
	fadd	v4.2d, v25.2d, v30.2d
	ldr	q5, [sp, #288]                  ; 16-byte Folded Reload
	fadd	v5.2d, v24.2d, v5.2d
	fadd	v6.2d, v6.2d, v7.2d
	ldr	q7, [sp, #224]                  ; 16-byte Folded Reload
	fadd	v7.2d, v14.2d, v7.2d
	fadd	v16.2d, v16.2d, v17.2d
	ldr	q17, [sp, #208]                 ; 16-byte Folded Reload
	fadd	v17.2d, v15.2d, v17.2d
	fadd	v5.2d, v5.2d, v17.2d
	fadd	v4.2d, v4.2d, v16.2d
	fadd	v3.2d, v3.2d, v7.2d
	fadd	v2.2d, v2.2d, v6.2d
	fadd	v2.2d, v3.2d, v2.2d
	fadd	v3.2d, v5.2d, v4.2d
	fadd	v2.2d, v2.2d, v3.2d
	faddp	d2, v2.2d
	fadd	v3.2d, v8.2d, v9.2d
	ldp	q4, q6, [sp, #336]              ; 32-byte Folded Reload
	fadd	v4.2d, v4.2d, v22.2d
	ldp	q5, q17, [sp, #256]             ; 32-byte Folded Reload
	fadd	v5.2d, v5.2d, v12.2d
	fadd	v6.2d, v6.2d, v29.2d
	fadd	v7.2d, v13.2d, v21.2d
	ldr	q16, [sp, #384]                 ; 16-byte Folded Reload
	fadd	v16.2d, v16.2d, v18.2d
	fadd	v17.2d, v10.2d, v17.2d
	fadd	v18.2d, v11.2d, v20.2d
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
	ldp	x28, x27, [sp, #464]            ; 16-byte Folded Reload
	ldp	d9, d8, [sp, #448]              ; 16-byte Folded Reload
	ldp	d11, d10, [sp, #432]            ; 16-byte Folded Reload
	ldp	d13, d12, [sp, #416]            ; 16-byte Folded Reload
	ldp	d15, d14, [sp, #400]            ; 16-byte Folded Reload
	add	sp, sp, #480
	ret
                                        ; -- End function
	.section	__DATA,__const
	.p2align	3, 0x0                          ; @"+Main.Base.Complex#6691"
"l_+Main.Base.Complex#6691":
	.quad	"l_+Main.Base.Complex#6691.jit"

.set "l_+Main.Base.Complex#6691.jit", 4752441072
.subsections_via_symbols
