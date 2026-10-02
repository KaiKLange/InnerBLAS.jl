	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	"_julia_gemv_kernel!_8041"      ; -- Begin function julia_gemv_kernel!_8041
	.p2align	2
"_julia_gemv_kernel!_8041":             ; @"julia_gemv_kernel!_8041"
; Function Signature: gemv_kernel!(InnerBLAS.Vectorized{8, 4}, InnerBLAS.UnitStride, InnerBLAS.NoTrans, Base.Complex{Float64}, Array{Base.Complex{Float64}, 2}, Array{Base.Complex{Float64}, 1}, Base.Complex{Float64}, Array{Base.Complex{Float64}, 1}, Int64, Int64, Nothing)
; %bb.0:                                ; %top
	;DEBUG_VALUE: gemv_kernel!:α <- [$x0+0]
	;DEBUG_VALUE: gemv_kernel!:α <- [$x0+0]
	;DEBUG_VALUE: gemv_kernel!:A <- [$x1+0]
	;DEBUG_VALUE: gemv_kernel!:A <- [$x1+0]
	;DEBUG_VALUE: gemv_kernel!:x <- [$x2+0]
	;DEBUG_VALUE: gemv_kernel!:x <- [$x2+0]
	;DEBUG_VALUE: gemv_kernel!:β <- [$x3+0]
	;DEBUG_VALUE: gemv_kernel!:β <- [$x3+0]
	;DEBUG_VALUE: gemv_kernel!:y <- [$x4+0]
	;DEBUG_VALUE: gemv_kernel!:y <- [$x4+0]
	;DEBUG_VALUE: gemv_kernel!:m <- $x5
	;DEBUG_VALUE: gemv_kernel!:m <- $x5
	;DEBUG_VALUE: gemv_kernel!:n <- $x6
	;DEBUG_VALUE: gemv_kernel!:n <- $x6
	stp	d15, d14, [sp, #-160]!          ; 16-byte Folded Spill
	stp	d13, d12, [sp, #16]             ; 16-byte Folded Spill
	stp	d11, d10, [sp, #32]             ; 16-byte Folded Spill
	stp	d9, d8, [sp, #48]               ; 16-byte Folded Spill
	stp	x28, x27, [sp, #64]             ; 16-byte Folded Spill
	stp	x26, x25, [sp, #80]             ; 16-byte Folded Spill
	stp	x24, x23, [sp, #96]             ; 16-byte Folded Spill
	stp	x22, x21, [sp, #112]            ; 16-byte Folded Spill
	stp	x20, x19, [sp, #128]            ; 16-byte Folded Spill
	stp	x29, x30, [sp, #144]            ; 16-byte Folded Spill
	sub	sp, sp, #1552
	str	xzr, [sp]
	mov	x8, #4611686018427387904        ; =0x4000000000000000
	cmp	x5, x8
	b.ge	LBB0_125
; %bb.1:                                ; %L6
	cmp	x6, x8
	b.ge	LBB0_126
; %bb.2:                                ; %L11
	ldr	x9, [x1]
	ldr	x8, [x1, #16]
	mul	x10, x5, x6
	lsl	x10, x10, #4
	cmp	x10, #256, lsl #12              ; =1048576
	b.ge	LBB0_13
LBB0_3:                                 ; %L688
	ldr	x12, [x2]
	ldr	x10, [x4]
	bic	x11, x6, x6, asr #63
	cmp	x5, #32
	b.ge	LBB0_17
; %bb.4:
	mov	w4, #1                          ; =0x1
LBB0_5:                                 ; %L924.preheader
	add	x13, x4, #15
	cmp	x13, x5
	b.le	LBB0_28
; %bb.6:
	mov	x2, x4
LBB0_7:                                 ; %L1097.preheader
	add	x13, x2, #7
	cmp	x13, x5
	b.le	LBB0_39
; %bb.8:
	mov	x13, x2
LBB0_9:                                 ; %L1216
	add	x14, x13, #3
	cmp	x14, x5
	b.gt	LBB0_53
; %bb.10:                               ; %L1220
	cmp	x6, #1
	b.lt	LBB0_48
; %bb.11:                               ; %L1238.preheader
	add	x14, x9, x13, lsl #4
	sub	x14, x14, #16
	lsl	x15, x8, #4
	add	x16, x12, #8
	movi	v0.2d, #0000000000000000
	mov	x17, x11
	movi	v2.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
LBB0_12:                                ; %L1238
                                        ; =>This Inner Loop Header: Depth=1
	ldp	d4, d5, [x16, #-8]
	add	x1, x14, #32
	ld2	{ v6.2d, v7.2d }, [x14], x15
	ld2	{ v16.2d, v17.2d }, [x1]
	fmla	v3.2d, v16.2d, v4.d[0]
	fmla	v1.2d, v6.2d, v4.d[0]
	fmls	v1.2d, v7.2d, v5.d[0]
	fmls	v3.2d, v17.2d, v5.d[0]
	fmla	v2.2d, v16.2d, v5.d[0]
	fmla	v0.2d, v6.2d, v5.d[0]
	fmla	v0.2d, v7.2d, v4.d[0]
	fmla	v2.2d, v17.2d, v4.d[0]
	add	x16, x16, #16
	subs	x17, x17, #1
	b.ne	LBB0_12
	b	LBB0_49
LBB0_13:                                ; %L23
	ldr	d0, [x3]
	fcmp	d0, #0.0
	b.ne	LBB0_3
; %bb.14:                               ; %L23
	ldr	d0, [x3, #8]
	fcmp	d0, #0.0
	b.ne	LBB0_3
; %bb.15:                               ; %L29
	ldr	x12, [x2]
	ldr	x10, [x4]
	cmp	x5, #32
	b.ge	LBB0_73
; %bb.16:
	mov	w11, #1                         ; =0x1
	b	LBB0_76
LBB0_17:                                ; %L704.lr.ph
	add	x13, x12, #8
	add	x14, x9, #256
	lsl	x15, x8, #4
	mov	w2, #1                          ; =0x1
	mov	x16, #-9223372036854775808      ; =0x8000000000000000
	dup	v30.2d, x16
	add	x16, sp, #784
	add	x17, sp, #528
	mov	x1, x10
	str	q30, [sp, #16]                  ; 16-byte Folded Spill
	b	LBB0_19
LBB0_18:                                ; %L921
                                        ;   in Loop: Header=BB0_19 Depth=1
	add	x4, x2, #32
	add	x7, x2, #63
	add	x14, x14, #512
	add	x1, x1, #512
	mov	x2, x4
	cmp	x7, x5
	b.gt	LBB0_5
LBB0_19:                                ; %L704
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_21 Depth 2
                                        ;     Child Loop BB0_26 Depth 2
	movi	v20.2d, #0000000000000000
	cmp	x6, #1
	b.lt	LBB0_22
; %bb.20:                               ; %L738.preheader
                                        ;   in Loop: Header=BB0_19 Depth=1
	mov	x19, x14
	movi	v7.2d, #0000000000000000
	mov	x4, x13
	movi	v21.2d, #0000000000000000
	mov	x7, x11
	movi	v22.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	movi	v13.2d, #0000000000000000
	movi	v0.2d, #0000000000000000
	stp	q0, q0, [sp, #224]              ; 32-byte Folded Spill
	movi	v19.2d, #0000000000000000
	movi	v23.2d, #0000000000000000
	movi	v26.2d, #0000000000000000
	movi	v27.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v29.2d, #0000000000000000
	movi	v30.2d, #0000000000000000
	movi	v31.2d, #0000000000000000
	movi	v8.2d, #0000000000000000
	movi	v9.2d, #0000000000000000
	movi	v10.2d, #0000000000000000
	movi	v12.2d, #0000000000000000
	movi	v14.2d, #0000000000000000
	movi	v15.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	stp	q1, q1, [sp, #192]              ; 32-byte Folded Spill
	str	q1, [sp, #176]                  ; 16-byte Folded Spill
	movi	v17.2d, #0000000000000000
	movi	v24.2d, #0000000000000000
	movi	v11.2d, #0000000000000000
	mov	x20, x14
	movi	v28.2d, #0000000000000000
LBB0_21:                                ; %L738
                                        ;   Parent Loop BB0_19 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	stp	q24, q17, [sp, #32]             ; 32-byte Folded Spill
	stp	q29, q16, [sp, #64]             ; 32-byte Folded Spill
	stp	q6, q23, [sp, #96]              ; 32-byte Folded Spill
	str	q2, [sp, #256]                  ; 16-byte Folded Spill
	stp	q19, q18, [sp, #128]            ; 32-byte Folded Spill
	sub	x21, x19, #256
	ld2	{ v3.2d, v4.2d }, [x21]
	ldp	d1, d2, [x4, #-8]
	sub	x21, x19, #224
	ld2	{ v16.2d, v17.2d }, [x21]
	fmla	v30.2d, v3.2d, v1.d[0]
	sub	x21, x19, #192
	ld2	{ v5.2d, v6.2d }, [x21]
	fmla	v31.2d, v16.2d, v1.d[0]
	sub	x21, x19, #160
	ld2	{ v18.2d, v19.2d }, [x21]
	fmla	v8.2d, v5.2d, v1.d[0]
	fmla	v9.2d, v18.2d, v1.d[0]
	fmls	v9.2d, v19.2d, v2.d[0]
	fmls	v8.2d, v6.2d, v2.d[0]
	fmls	v31.2d, v17.2d, v2.d[0]
	fmls	v30.2d, v4.2d, v2.d[0]
	fmla	v20.2d, v3.2d, v2.d[0]
	fmla	v7.2d, v16.2d, v2.d[0]
	fmla	v21.2d, v5.2d, v2.d[0]
	fmla	v22.2d, v18.2d, v2.d[0]
	fmla	v22.2d, v19.2d, v1.d[0]
	str	q22, [sp, #160]                 ; 16-byte Folded Spill
	fmla	v21.2d, v6.2d, v1.d[0]
	sub	x21, x19, #128
	ld2	{ v5.2d, v6.2d }, [x21]
	fmla	v7.2d, v17.2d, v1.d[0]
	sub	x21, x19, #96
	ld2	{ v18.2d, v19.2d }, [x21]
	fmla	v20.2d, v4.2d, v1.d[0]
	sub	x21, x19, #32
	ld2	{ v16.2d, v17.2d }, [x21]
	fmla	v15.2d, v16.2d, v1.d[0]
	sub	x21, x19, #64
	mov	v4.16b, v8.16b
	mov	v8.16b, v26.16b
	mov	v29.16b, v13.16b
	mov	v26.16b, v7.16b
	mov	v7.16b, v20.16b
	mov	v13.16b, v28.16b
	mov	v28.16b, v11.16b
	mov	v11.16b, v21.16b
	ld2	{ v20.2d, v21.2d }, [x21]
	fmls	v15.2d, v17.2d, v2.d[0]
	ld2	{ v22.2d, v23.2d }, [x20], x15
	mov	v3.16b, v0.16b
	mov	v0.16b, v15.16b
	mov	v15.16b, v14.16b
	mov	v14.16b, v12.16b
	mov	v12.16b, v9.16b
	mov	v9.16b, v30.16b
	mov	v30.16b, v27.16b
	ldr	q27, [sp, #224]                 ; 16-byte Folded Reload
	fmla	v27.2d, v16.2d, v2.d[0]
	add	x21, x19, #32
	ld2	{ v24.2d, v25.2d }, [x21]
	fmla	v27.2d, v17.2d, v1.d[0]
	str	q27, [sp, #224]                 ; 16-byte Folded Spill
	mov	v27.16b, v30.16b
	mov	v30.16b, v9.16b
	mov	v9.16b, v12.16b
	mov	v12.16b, v14.16b
	mov	v14.16b, v15.16b
	mov	v15.16b, v0.16b
	mov	v0.16b, v3.16b
	fmla	v12.2d, v18.2d, v1.d[0]
	fmla	v14.2d, v20.2d, v1.d[0]
	add	x21, x19, #64
	fmls	v14.2d, v21.2d, v2.d[0]
	fmls	v12.2d, v19.2d, v2.d[0]
	ldr	q16, [sp, #240]                 ; 16-byte Folded Reload
	fmla	v16.2d, v20.2d, v2.d[0]
	fmla	v16.2d, v21.2d, v1.d[0]
	str	q16, [sp, #240]                 ; 16-byte Folded Spill
	mov	v21.16b, v11.16b
	mov	v11.16b, v28.16b
	mov	v28.16b, v13.16b
	mov	v20.16b, v7.16b
	mov	v7.16b, v26.16b
	mov	v13.16b, v29.16b
	mov	v26.16b, v8.16b
	ldr	q29, [sp, #64]                  ; 16-byte Folded Reload
	mov	v8.16b, v4.16b
	ld2	{ v16.2d, v17.2d }, [x21]
	fmla	v13.2d, v18.2d, v2.d[0]
	fmla	v13.2d, v19.2d, v1.d[0]
	ldp	q19, q18, [sp, #128]            ; 32-byte Folded Reload
	add	x21, x19, #96
	fmla	v10.2d, v5.2d, v1.d[0]
	fmls	v10.2d, v6.2d, v2.d[0]
	fmla	v18.2d, v5.2d, v2.d[0]
	fmla	v18.2d, v6.2d, v1.d[0]
	fmla	v0.2d, v22.2d, v1.d[0]
	ld2	{ v5.2d, v6.2d }, [x21]
	fmls	v0.2d, v23.2d, v2.d[0]
	fmla	v19.2d, v22.2d, v2.d[0]
	fmla	v19.2d, v23.2d, v1.d[0]
	ldr	q23, [sp, #112]                 ; 16-byte Folded Reload
	ldp	q22, q3, [sp, #160]             ; 32-byte Folded Reload
	add	x21, x19, #192
	fmla	v3.2d, v5.2d, v1.d[0]
	fmls	v3.2d, v6.2d, v2.d[0]
	str	q3, [sp, #176]                  ; 16-byte Folded Spill
	fmla	v27.2d, v5.2d, v2.d[0]
	fmla	v27.2d, v6.2d, v1.d[0]
	ld2	{ v5.2d, v6.2d }, [x21]
	add	x21, x19, #224
	ldp	q4, q3, [sp, #192]              ; 32-byte Folded Reload
	fmla	v3.2d, v24.2d, v1.d[0]
	fmla	v4.2d, v16.2d, v1.d[0]
	fmls	v4.2d, v17.2d, v2.d[0]
	fmls	v3.2d, v25.2d, v2.d[0]
	stp	q4, q3, [sp, #192]              ; 32-byte Folded Spill
	fmla	v23.2d, v24.2d, v2.d[0]
	fmla	v26.2d, v16.2d, v2.d[0]
	fmla	v26.2d, v17.2d, v1.d[0]
	ld2	{ v16.2d, v17.2d }, [x21]
	fmla	v23.2d, v25.2d, v1.d[0]
	add	x21, x19, #160
	fmla	v11.2d, v5.2d, v1.d[0]
	fmla	v28.2d, v16.2d, v1.d[0]
	fmls	v28.2d, v17.2d, v2.d[0]
	fmls	v11.2d, v6.2d, v2.d[0]
	fmla	v29.2d, v16.2d, v2.d[0]
	fmla	v29.2d, v17.2d, v1.d[0]
	ldp	q24, q17, [sp, #32]             ; 32-byte Folded Reload
	ldr	q16, [sp, #80]                  ; 16-byte Folded Reload
	ld2	{ v3.2d, v4.2d }, [x21]
	fmla	v16.2d, v5.2d, v2.d[0]
	fmla	v16.2d, v6.2d, v1.d[0]
	ldr	q6, [sp, #96]                   ; 16-byte Folded Reload
	add	x19, x19, #128
	fmla	v24.2d, v3.2d, v1.d[0]
	fmls	v24.2d, v4.2d, v2.d[0]
	fmla	v6.2d, v3.2d, v2.d[0]
	fmla	v6.2d, v4.2d, v1.d[0]
	ld2	{ v3.2d, v4.2d }, [x19]
	fmla	v17.2d, v3.2d, v1.d[0]
	fmls	v17.2d, v4.2d, v2.d[0]
	ldr	q5, [sp, #256]                  ; 16-byte Folded Reload
	fmla	v5.2d, v3.2d, v2.d[0]
	str	q5, [sp, #256]                  ; 16-byte Folded Spill
	ldr	q2, [sp, #256]                  ; 16-byte Folded Reload
	fmla	v2.2d, v4.2d, v1.d[0]
	add	x4, x4, #16
	mov	x19, x20
	subs	x7, x7, #1
	b.ne	LBB0_21
	b	LBB0_23
LBB0_22:                                ;   in Loop: Header=BB0_19 Depth=1
	movi	v7.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v22.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	movi	v13.2d, #0000000000000000
	movi	v0.2d, #0000000000000000
	stp	q0, q0, [sp, #224]              ; 32-byte Folded Spill
	movi	v19.2d, #0000000000000000
	movi	v23.2d, #0000000000000000
	movi	v26.2d, #0000000000000000
	movi	v27.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v29.2d, #0000000000000000
	movi	v30.2d, #0000000000000000
	movi	v31.2d, #0000000000000000
	movi	v8.2d, #0000000000000000
	movi	v9.2d, #0000000000000000
	movi	v10.2d, #0000000000000000
	movi	v12.2d, #0000000000000000
	movi	v14.2d, #0000000000000000
	movi	v15.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	stp	q1, q1, [sp, #192]              ; 32-byte Folded Spill
	str	q1, [sp, #176]                  ; 16-byte Folded Spill
	movi	v17.2d, #0000000000000000
	movi	v24.2d, #0000000000000000
	movi	v11.2d, #0000000000000000
	movi	v28.2d, #0000000000000000
LBB0_23:                                ; %L846
                                        ;   in Loop: Header=BB0_19 Depth=1
	mov	x4, #0                          ; =0x0
	stp	q20, q7, [sp, #784]
	stp	q21, q22, [sp, #816]
	stp	q18, q13, [sp, #848]
	ldp	q1, q3, [sp, #224]              ; 32-byte Folded Reload
	stp	q3, q1, [sp, #880]
	stp	q19, q23, [sp, #912]
	stp	q26, q27, [sp, #944]
	stp	q2, q6, [sp, #976]
	stp	q16, q29, [sp, #1008]
	stp	q30, q31, [sp, #528]
	stp	q8, q9, [sp, #560]
	stp	q10, q12, [sp, #592]
	stp	q14, q15, [sp, #624]
	str	q0, [sp, #656]
	ldp	q0, q1, [sp, #192]              ; 32-byte Folded Reload
	stp	q1, q0, [sp, #672]
	ldr	q0, [sp, #176]                  ; 16-byte Folded Reload
	stp	q0, q17, [sp, #704]
	stp	q24, q11, [sp, #736]
	ldp	d0, d1, [x3]
	fcmp	d0, #0.0
	cset	w7, ne
	fcmp	d1, #0.0
	csinc	w7, w7, wzr, eq
	dup	v2.2d, v1.d[0]
	fneg	v2.2d, v2.2d
	ldp	d3, d4, [x0]
	dup	v5.2d, v4.d[0]
	fneg	v5.2d, v5.2d
	str	q28, [sp, #768]
	ldr	q30, [sp, #16]                  ; 16-byte Folded Reload
	b	LBB0_26
LBB0_24:                                ; %L865
                                        ;   in Loop: Header=BB0_26 Depth=2
	mov	x20, x19
	ld2	{ v22.2d, v23.2d }, [x20], #32
	ld2	{ v24.2d, v25.2d }, [x20]
	add	x20, x19, #64
	ld2	{ v26.2d, v27.2d }, [x20]
	add	x20, x19, #96
	ld2	{ v28.2d, v29.2d }, [x20]
	fmul	v18.2d, v24.2d, v0.d[0]
	fmul	v16.2d, v26.2d, v0.d[0]
	fmul	v6.2d, v28.2d, v0.d[0]
	fmul	v20.2d, v22.2d, v0.d[0]
	fmla	v20.2d, v23.2d, v2.2d
	fmla	v6.2d, v29.2d, v2.2d
	fmla	v16.2d, v27.2d, v2.2d
	fmla	v18.2d, v25.2d, v2.2d
	fmul	v19.2d, v25.2d, v0.d[0]
	fmul	v17.2d, v27.2d, v0.d[0]
	fmul	v7.2d, v29.2d, v0.d[0]
	fmul	v21.2d, v23.2d, v0.d[0]
	fmla	v21.2d, v22.2d, v1.d[0]
	fmla	v7.2d, v28.2d, v1.d[0]
	fmla	v17.2d, v26.2d, v1.d[0]
	fmla	v19.2d, v24.2d, v1.d[0]
LBB0_25:                                ; %L884
                                        ;   in Loop: Header=BB0_26 Depth=2
	lsl	x20, x4, #6
	add	x21, x16, x20
	ldp	q23, q22, [x21, #32]
	ldp	q25, q24, [x21]
	fmla	v20.2d, v25.2d, v5.2d
	fmla	v18.2d, v24.2d, v5.2d
	fmla	v16.2d, v23.2d, v5.2d
	fmla	v6.2d, v22.2d, v5.2d
	add	x20, x17, x20
	ldp	q26, q27, [x20]
	ldp	q28, q29, [x20, #32]
	fmla	v6.2d, v29.2d, v3.d[0]
	fmla	v7.2d, v29.2d, v4.d[0]
	fmla	v7.2d, v22.2d, v3.d[0]
	fmla	v16.2d, v28.2d, v3.d[0]
	fmla	v17.2d, v28.2d, v4.d[0]
	fmla	v17.2d, v23.2d, v3.d[0]
	fmla	v18.2d, v27.2d, v3.d[0]
	fmla	v20.2d, v26.2d, v3.d[0]
	fmla	v21.2d, v26.2d, v4.d[0]
	fmla	v21.2d, v25.2d, v3.d[0]
	mov	x20, x19
	st2	{ v20.2d, v21.2d }, [x20], #32
	fmla	v19.2d, v27.2d, v4.d[0]
	fmla	v19.2d, v24.2d, v3.d[0]
	st2	{ v18.2d, v19.2d }, [x20]
	add	x20, x19, #64
	st2	{ v16.2d, v17.2d }, [x20]
	add	x19, x19, #96
	st2	{ v6.2d, v7.2d }, [x19]
	add	x4, x4, #1
	cmp	x4, #4
	b.eq	LBB0_18
LBB0_26:                                ; %pass202
                                        ;   Parent Loop BB0_19 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	add	x19, x1, x4, lsl #7
	tbnz	w7, #0, LBB0_24
; %bb.27:                               ;   in Loop: Header=BB0_26 Depth=2
	mov	v20.16b, v30.16b
	mov	v18.16b, v30.16b
	mov	v16.16b, v30.16b
	mov	v6.16b, v30.16b
	mov	v21.16b, v30.16b
	mov	v19.16b, v30.16b
	mov	v17.16b, v30.16b
	mov	v7.16b, v30.16b
	b	LBB0_25
LBB0_28:                                ; %L929.lr.ph
	lsl	x16, x4, #4
	add	x13, x16, x9
	add	x13, x13, #112
	lsl	x14, x8, #4
	add	x15, x12, #8
	add	x16, x16, x10
	sub	x16, x16, #16
	mov	x17, #-9223372036854775808      ; =0x8000000000000000
	dup	v0.2d, x17
	add	x17, sp, #400
	add	x1, sp, #272
	b	LBB0_30
LBB0_29:                                ; %L1094
                                        ;   in Loop: Header=BB0_30 Depth=1
	add	x2, x4, #16
	add	x7, x4, #31
	add	x13, x13, #256
	add	x16, x16, #256
	mov	x4, x2
	cmp	x7, x5
	b.gt	LBB0_7
LBB0_30:                                ; %L929
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_32 Depth 2
                                        ;     Child Loop BB0_37 Depth 2
	cmp	x6, #1
	b.lt	LBB0_33
; %bb.31:                               ; %L955.preheader
                                        ;   in Loop: Header=BB0_30 Depth=1
	movi	v5.2d, #0000000000000000
	mov	x2, x15
	movi	v21.2d, #0000000000000000
	mov	x20, x13
	movi	v23.2d, #0000000000000000
	mov	x7, x11
	movi	v24.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	movi	v22.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	mov	x19, x13
	movi	v7.2d, #0000000000000000
LBB0_32:                                ; %L955
                                        ;   Parent Loop BB0_30 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	sub	x21, x20, #128
	ld2	{ v27.2d, v28.2d }, [x21]
	ldp	d25, d26, [x2, #-8]
	sub	x21, x20, #96
	ld2	{ v29.2d, v30.2d }, [x21]
	sub	x21, x20, #64
	ld2	{ v8.2d, v9.2d }, [x21]
	sub	x21, x20, #32
	ld2	{ v10.2d, v11.2d }, [x21]
	fmla	v4.2d, v27.2d, v25.d[0]
	fmla	v6.2d, v29.2d, v25.d[0]
	fmla	v16.2d, v8.2d, v25.d[0]
	fmla	v17.2d, v10.2d, v25.d[0]
	fmls	v17.2d, v11.2d, v26.d[0]
	fmls	v16.2d, v9.2d, v26.d[0]
	fmls	v6.2d, v30.2d, v26.d[0]
	fmls	v4.2d, v28.2d, v26.d[0]
	fmla	v5.2d, v27.2d, v26.d[0]
	fmla	v21.2d, v29.2d, v26.d[0]
	fmla	v23.2d, v8.2d, v26.d[0]
	fmla	v24.2d, v10.2d, v26.d[0]
	fmla	v24.2d, v11.2d, v25.d[0]
	fmla	v23.2d, v9.2d, v25.d[0]
	ld2	{ v8.2d, v9.2d }, [x19], x14
	fmla	v21.2d, v30.2d, v25.d[0]
	add	x21, x20, #32
	ld2	{ v29.2d, v30.2d }, [x21]
	fmla	v5.2d, v28.2d, v25.d[0]
	add	x21, x20, #64
	ld2	{ v27.2d, v28.2d }, [x21]
	add	x20, x20, #96
	ld2	{ v10.2d, v11.2d }, [x20]
	fmla	v2.2d, v29.2d, v25.d[0]
	fmla	v3.2d, v27.2d, v25.d[0]
	fmla	v7.2d, v10.2d, v25.d[0]
	fmla	v1.2d, v8.2d, v25.d[0]
	fmls	v1.2d, v9.2d, v26.d[0]
	fmls	v7.2d, v11.2d, v26.d[0]
	fmls	v3.2d, v28.2d, v26.d[0]
	fmls	v2.2d, v30.2d, v26.d[0]
	fmla	v19.2d, v29.2d, v26.d[0]
	fmla	v20.2d, v27.2d, v26.d[0]
	add	x2, x2, #16
	mov	x20, x19
	fmla	v22.2d, v10.2d, v26.d[0]
	fmla	v18.2d, v8.2d, v26.d[0]
	fmla	v18.2d, v9.2d, v25.d[0]
	fmla	v22.2d, v11.2d, v25.d[0]
	fmla	v20.2d, v28.2d, v25.d[0]
	fmla	v19.2d, v30.2d, v25.d[0]
	subs	x7, x7, #1
	b.ne	LBB0_32
	b	LBB0_34
LBB0_33:                                ;   in Loop: Header=BB0_30 Depth=1
	movi	v1.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	movi	v22.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v23.2d, #0000000000000000
	movi	v24.2d, #0000000000000000
LBB0_34:                                ; %L1019
                                        ;   in Loop: Header=BB0_30 Depth=1
	mov	x2, #0                          ; =0x0
	stp	q5, q21, [sp, #400]
	stp	q23, q24, [sp, #432]
	stp	q18, q19, [sp, #464]
	stp	q20, q22, [sp, #496]
	stp	q4, q6, [sp, #272]
	stp	q16, q17, [sp, #304]
	stp	q1, q2, [sp, #336]
	stp	q3, q7, [sp, #368]
	ldp	d1, d2, [x3]
	fcmp	d1, #0.0
	cset	w7, ne
	fcmp	d2, #0.0
	csinc	w7, w7, wzr, eq
	dup	v3.2d, v2.d[0]
	fneg	v3.2d, v3.2d
	ldp	d4, d5, [x0]
	dup	v6.2d, v5.d[0]
	fneg	v6.2d, v6.2d
	b	LBB0_37
LBB0_35:                                ; %L1038
                                        ;   in Loop: Header=BB0_37 Depth=2
	mov	x20, x19
	ld2	{ v24.2d, v25.2d }, [x20], #32
	ld2	{ v26.2d, v27.2d }, [x20]
	add	x20, x19, #64
	ld2	{ v28.2d, v29.2d }, [x20]
	add	x20, x19, #96
	ld2	{ v30.2d, v31.2d }, [x20]
	fmul	v20.2d, v26.2d, v1.d[0]
	fmul	v18.2d, v28.2d, v1.d[0]
	fmul	v16.2d, v30.2d, v1.d[0]
	fmul	v22.2d, v24.2d, v1.d[0]
	fmla	v22.2d, v25.2d, v3.2d
	fmla	v16.2d, v31.2d, v3.2d
	fmla	v18.2d, v29.2d, v3.2d
	fmla	v20.2d, v27.2d, v3.2d
	fmul	v21.2d, v27.2d, v1.d[0]
	fmul	v19.2d, v29.2d, v1.d[0]
	fmul	v17.2d, v31.2d, v1.d[0]
	fmul	v23.2d, v25.2d, v1.d[0]
	fmla	v23.2d, v24.2d, v2.d[0]
	fmla	v17.2d, v30.2d, v2.d[0]
	fmla	v19.2d, v28.2d, v2.d[0]
	fmla	v21.2d, v26.2d, v2.d[0]
LBB0_36:                                ; %L1057
                                        ;   in Loop: Header=BB0_37 Depth=2
	lsl	x20, x2, #6
	add	x21, x17, x20
	ldp	q24, q7, [x21, #32]
	ldp	q26, q25, [x21]
	fmla	v22.2d, v26.2d, v6.2d
	fmla	v20.2d, v25.2d, v6.2d
	fmla	v18.2d, v24.2d, v6.2d
	fmla	v16.2d, v7.2d, v6.2d
	add	x20, x1, x20
	ldp	q27, q28, [x20]
	ldp	q29, q30, [x20, #32]
	fmla	v16.2d, v30.2d, v4.d[0]
	fmla	v17.2d, v30.2d, v5.d[0]
	fmla	v17.2d, v7.2d, v4.d[0]
	fmla	v18.2d, v29.2d, v4.d[0]
	fmla	v19.2d, v29.2d, v5.d[0]
	fmla	v19.2d, v24.2d, v4.d[0]
	fmla	v20.2d, v28.2d, v4.d[0]
	fmla	v22.2d, v27.2d, v4.d[0]
	fmla	v23.2d, v27.2d, v5.d[0]
	fmla	v23.2d, v26.2d, v4.d[0]
	mov	x20, x19
	st2	{ v22.2d, v23.2d }, [x20], #32
	fmla	v21.2d, v28.2d, v5.d[0]
	fmla	v21.2d, v25.2d, v4.d[0]
	st2	{ v20.2d, v21.2d }, [x20]
	add	x20, x19, #64
	st2	{ v18.2d, v19.2d }, [x20]
	add	x19, x19, #96
	st2	{ v16.2d, v17.2d }, [x19]
	add	x2, x2, #1
	cmp	x2, #2
	b.eq	LBB0_29
LBB0_37:                                ; %pass251
                                        ;   Parent Loop BB0_30 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	add	x19, x16, x2, lsl #7
	tbnz	w7, #0, LBB0_35
; %bb.38:                               ;   in Loop: Header=BB0_37 Depth=2
	mov	v22.16b, v0.16b
	mov	v20.16b, v0.16b
	mov	v18.16b, v0.16b
	mov	v16.16b, v0.16b
	mov	v23.16b, v0.16b
	mov	v21.16b, v0.16b
	mov	v19.16b, v0.16b
	mov	v17.16b, v0.16b
	b	LBB0_36
LBB0_39:                                ; %L1102.lr.ph
	ldp	d0, d1, [x3]
	fcmp	d0, #0.0
	cset	w13, ne
	fcmp	d1, #0.0
	csinc	w14, w13, wzr, eq
	sub	x15, x10, #16
	dup	v2.2d, v1.d[0]
	fneg	v2.2d, v2.2d
	ldp	d3, d4, [x0]
	dup	v5.2d, v4.d[0]
	fneg	v5.2d, v5.2d
	add	x13, x9, x2, lsl #4
	sub	x16, x13, #16
	lsl	x17, x8, #4
	add	x1, x12, #8
	mov	x13, #-9223372036854775808      ; =0x8000000000000000
	dup	v6.2d, x13
	b	LBB0_42
LBB0_40:                                ; %L1171
                                        ;   in Loop: Header=BB0_42 Depth=1
	add	x4, x15, x13
	mov	x7, x4
	ld2	{ v8.2d, v9.2d }, [x7], #32
	ld2	{ v10.2d, v11.2d }, [x7]
	add	x7, x4, #64
	ld2	{ v12.2d, v13.2d }, [x7]
	add	x4, x4, #96
	ld2	{ v14.2d, v15.2d }, [x4]
	fmul	v27.2d, v10.2d, v0.d[0]
	fmul	v25.2d, v12.2d, v0.d[0]
	fmul	v23.2d, v14.2d, v0.d[0]
	fmul	v29.2d, v8.2d, v0.d[0]
	fmla	v29.2d, v9.2d, v2.2d
	fmla	v23.2d, v15.2d, v2.2d
	fmla	v25.2d, v13.2d, v2.2d
	fmla	v27.2d, v11.2d, v2.2d
	fmul	v28.2d, v11.2d, v0.d[0]
	fmul	v26.2d, v13.2d, v0.d[0]
	fmul	v24.2d, v15.2d, v0.d[0]
	fmul	v30.2d, v9.2d, v0.d[0]
	fmla	v30.2d, v8.2d, v1.d[0]
	fmla	v24.2d, v14.2d, v1.d[0]
	fmla	v26.2d, v12.2d, v1.d[0]
	fmla	v28.2d, v10.2d, v1.d[0]
LBB0_41:                                ; %L1190
                                        ;   in Loop: Header=BB0_42 Depth=1
	fmla	v29.2d, v17.2d, v5.2d
	fmla	v27.2d, v18.2d, v5.2d
	fmla	v27.2d, v21.2d, v3.d[0]
	fmla	v29.2d, v22.2d, v3.d[0]
	fmla	v30.2d, v22.2d, v4.d[0]
	fmla	v30.2d, v17.2d, v3.d[0]
	add	x13, x15, x13
	mov	x4, x13
	st2	{ v29.2d, v30.2d }, [x4], #32
	fmla	v28.2d, v21.2d, v4.d[0]
	fmla	v28.2d, v18.2d, v3.d[0]
	st2	{ v27.2d, v28.2d }, [x4]
	add	x4, x13, #64
	add	x13, x13, #96
	fmla	v25.2d, v16.2d, v5.2d
	fmla	v23.2d, v7.2d, v5.2d
	fmla	v23.2d, v20.2d, v3.d[0]
	fmla	v25.2d, v19.2d, v3.d[0]
	fmla	v26.2d, v19.2d, v4.d[0]
	fmla	v26.2d, v16.2d, v3.d[0]
	st2	{ v25.2d, v26.2d }, [x4]
	fmla	v24.2d, v20.2d, v4.d[0]
	fmla	v24.2d, v7.2d, v3.d[0]
	st2	{ v23.2d, v24.2d }, [x13]
	add	x13, x2, #8
	add	x4, x2, #15
	add	x16, x16, #128
	mov	x2, x13
	cmp	x4, x5
	b.gt	LBB0_9
LBB0_42:                                ; %L1102
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_44 Depth 2
	movi	v17.2d, #0000000000000000
	cmp	x6, #1
	b.lt	LBB0_46
; %bb.43:                               ; %L1120.preheader
                                        ;   in Loop: Header=BB0_42 Depth=1
	mov	x13, x1
	movi	v18.2d, #0000000000000000
	mov	x19, x16
	mov	x4, x11
	movi	v16.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v22.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	mov	x7, x16
	movi	v20.2d, #0000000000000000
LBB0_44:                                ; %L1120
                                        ;   Parent Loop BB0_42 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	ldp	d23, d24, [x13, #-8]
	ld2	{ v25.2d, v26.2d }, [x7], x17
	add	x20, x19, #32
	ld2	{ v27.2d, v28.2d }, [x20]
	add	x20, x19, #64
	ld2	{ v29.2d, v30.2d }, [x20]
	add	x19, x19, #96
	ld2	{ v8.2d, v9.2d }, [x19]
	fmla	v21.2d, v27.2d, v23.d[0]
	fmla	v19.2d, v29.2d, v23.d[0]
	fmla	v20.2d, v8.2d, v23.d[0]
	fmla	v22.2d, v25.2d, v23.d[0]
	fmls	v22.2d, v26.2d, v24.d[0]
	fmls	v20.2d, v9.2d, v24.d[0]
	fmls	v19.2d, v30.2d, v24.d[0]
	fmls	v21.2d, v28.2d, v24.d[0]
	fmla	v18.2d, v27.2d, v24.d[0]
	fmla	v16.2d, v29.2d, v24.d[0]
	fmla	v7.2d, v8.2d, v24.d[0]
	fmla	v17.2d, v25.2d, v24.d[0]
	fmla	v17.2d, v26.2d, v23.d[0]
	fmla	v7.2d, v9.2d, v23.d[0]
	fmla	v16.2d, v30.2d, v23.d[0]
	fmla	v18.2d, v28.2d, v23.d[0]
	add	x13, x13, #16
	mov	x19, x7
	subs	x4, x4, #1
	b.ne	LBB0_44
; %bb.45:                               ; %L1158
                                        ;   in Loop: Header=BB0_42 Depth=1
	lsl	x13, x2, #4
	cbnz	w14, LBB0_40
	b	LBB0_47
LBB0_46:                                ;   in Loop: Header=BB0_42 Depth=1
	movi	v18.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v22.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	lsl	x13, x2, #4
	cbnz	w14, LBB0_40
LBB0_47:                                ;   in Loop: Header=BB0_42 Depth=1
	mov	v29.16b, v6.16b
	mov	v27.16b, v6.16b
	mov	v25.16b, v6.16b
	mov	v23.16b, v6.16b
	mov	v30.16b, v6.16b
	mov	v28.16b, v6.16b
	mov	v26.16b, v6.16b
	mov	v24.16b, v6.16b
	b	LBB0_41
LBB0_48:
	movi	v0.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
LBB0_49:                                ; %L1276
	ldp	d17, d16, [x3]
	lsl	x14, x13, #4
	fcmp	d17, #0.0
	b.ne	LBB0_51
; %bb.50:                               ; %L1276
	mov	x15, #-9223372036854775808      ; =0x8000000000000000
	dup	v4.2d, x15
	fcmp	d16, #0.0
	mov	v6.16b, v4.16b
	mov	v5.16b, v4.16b
	mov	v7.16b, v4.16b
	b.eq	LBB0_52
LBB0_51:                                ; %L1289
	add	x15, x10, x14
	sub	x16, x15, #16
	ld2	{ v18.2d, v19.2d }, [x16]
	add	x15, x15, #16
	ld2	{ v20.2d, v21.2d }, [x15]
	fmul	v4.2d, v18.2d, v17.d[0]
	fmul	v6.2d, v20.2d, v17.d[0]
	fmls	v6.2d, v21.2d, v16.d[0]
	fmls	v4.2d, v19.2d, v16.d[0]
	fmul	v5.2d, v19.2d, v17.d[0]
	fmul	v7.2d, v21.2d, v17.d[0]
	fmla	v7.2d, v20.2d, v16.d[0]
	fmla	v5.2d, v18.2d, v16.d[0]
LBB0_52:                                ; %L1308
	ldp	d16, d17, [x0]
	fmls	v4.2d, v0.2d, v17.d[0]
	fmls	v6.2d, v2.2d, v17.d[0]
	fmla	v6.2d, v3.2d, v16.d[0]
	fmla	v7.2d, v3.2d, v17.d[0]
	fmla	v7.2d, v2.2d, v16.d[0]
	fmla	v4.2d, v1.2d, v16.d[0]
	fmla	v5.2d, v1.2d, v17.d[0]
	fmla	v5.2d, v0.2d, v16.d[0]
	add	x14, x10, x14
	sub	x15, x14, #16
	st2	{ v4.2d, v5.2d }, [x15]
	add	x14, x14, #16
	st2	{ v6.2d, v7.2d }, [x14]
	add	x13, x13, #4
LBB0_53:                                ; %L1331
	add	x14, x13, #1
	cmp	x14, x5
	b.gt	LBB0_63
; %bb.54:                               ; %L1336
	cmp	x6, #1
	b.lt	LBB0_57
; %bb.55:                               ; %L1354.preheader
	add	x14, x9, x13, lsl #4
	sub	x14, x14, #16
	lsl	x15, x8, #4
	add	x16, x12, #8
	movi	v0.2d, #0000000000000000
	mov	x17, x11
	movi	v1.2d, #0000000000000000
LBB0_56:                                ; %L1354
                                        ; =>This Inner Loop Header: Depth=1
	ldp	d2, d3, [x16, #-8]
	ld2	{ v4.2d, v5.2d }, [x14], x15
	fmla	v1.2d, v4.2d, v2.d[0]
	fmls	v1.2d, v5.2d, v3.d[0]
	fmla	v0.2d, v4.2d, v3.d[0]
	fmla	v0.2d, v5.2d, v2.d[0]
	add	x16, x16, #16
	subs	x17, x17, #1
	b.ne	LBB0_56
	b	LBB0_58
LBB0_57:
	movi	v0.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
LBB0_58:                                ; %L1392
	ldp	d5, d4, [x3]
	lsl	x14, x13, #4
	fcmp	d5, #0.0
	b.ne	LBB0_61
; %bb.59:                               ; %L1392
	fcmp	d4, #0.0
	b.ne	LBB0_61
; %bb.60:
	mov	x15, #-9223372036854775808      ; =0x8000000000000000
	dup	v2.2d, x15
	mov	v3.16b, v2.16b
	b	LBB0_62
LBB0_61:                                ; %L1405
	add	x15, x10, x14
	sub	x15, x15, #16
	ld2	{ v6.2d, v7.2d }, [x15]
	fmul	v2.2d, v6.2d, v5.d[0]
	fmls	v2.2d, v7.2d, v4.d[0]
	fmul	v3.2d, v7.2d, v5.d[0]
	fmla	v3.2d, v6.2d, v4.d[0]
LBB0_62:                                ; %L1424
	ldr	q4, [x0]
	mov	x15, v4.d[1]
	fmov	d5, x15
	fmls	v2.2d, v0.2d, v5.d[0]
	fmla	v2.2d, v1.2d, v4.d[0]
	fmla	v3.2d, v1.2d, v5.d[0]
	fmla	v3.2d, v0.2d, v4.d[0]
	add	x14, x10, x14
	sub	x14, x14, #16
	st2	{ v2.2d, v3.2d }, [x14]
	add	x13, x13, #2
LBB0_63:                                ; %L1447
	cmp	x13, x5
	b.gt	LBB0_124
; %bb.64:                               ; %L1452
	cmp	x6, #1
	b.lt	LBB0_67
; %bb.65:                               ; %L1470.preheader
	add	x9, x9, x13, lsl #4
	sub	x9, x9, #16
	lsl	x8, x8, #4
	add	x12, x12, #8
	movi	d0, #0000000000000000
	movi	d1, #0000000000000000
LBB0_66:                                ; %L1470
                                        ; =>This Inner Loop Header: Depth=1
	ldp	d2, d3, [x12, #-8]
	ldr	q4, [x9]
	fmadd	d1, d4, d2, d1
	fmls	d1, d3, v4.d[1]
	fmadd	d0, d4, d3, d0
	fmla	d0, d2, v4.d[1]
	add	x9, x9, x8
	add	x12, x12, #16
	subs	x11, x11, #1
	b.ne	LBB0_66
	b	LBB0_68
LBB0_67:
	movi	d0, #0000000000000000
	movi	d1, #0000000000000000
LBB0_68:                                ; %L1508
	ldp	d4, d3, [x3]
	lsl	x8, x13, #4
	fcmp	d4, #0.0
	b.ne	LBB0_71
; %bb.69:                               ; %L1508
	fcmp	d3, #0.0
	b.ne	LBB0_71
; %bb.70:
	mov	x9, #-9223372036854775808       ; =0x8000000000000000
	fmov	d2, x9
	fmov	d3, d2
	b	LBB0_72
LBB0_71:                                ; %L1521
	add	x9, x10, x8
	ldur	q5, [x9, #-16]
	fmul	d2, d4, d5
	fmls	d2, d3, v5.d[1]
	fmul	d4, d4, v5.d[1]
	fmadd	d3, d3, d5, d4
LBB0_72:                                ; %L1540
	ldp	d5, d4, [x0]
	fmsub	d2, d4, d0, d2
	fmadd	d2, d5, d1, d2
	fmadd	d1, d4, d1, d3
	fmadd	d0, d5, d0, d1
	mov	v2.d[1], v0.d[0]
	add	x8, x10, x8
	stur	q2, [x8, #-16]
	b	LBB0_124
LBB0_73:                                ; %L44.preheader.preheader
	mov	w11, #32                        ; =0x20
	movi	v0.2d, #0000000000000000
	mov	x13, x10
LBB0_74:                                ; %L44.preheader
                                        ; =>This Inner Loop Header: Depth=1
	stp	q0, q0, [x13, #480]
	stp	q0, q0, [x13, #448]
	stp	q0, q0, [x13, #416]
	stp	q0, q0, [x13, #384]
	stp	q0, q0, [x13, #352]
	stp	q0, q0, [x13, #320]
	stp	q0, q0, [x13, #288]
	stp	q0, q0, [x13, #256]
	stp	q0, q0, [x13, #224]
	stp	q0, q0, [x13, #192]
	stp	q0, q0, [x13, #160]
	stp	q0, q0, [x13, #128]
	stp	q0, q0, [x13, #96]
	stp	q0, q0, [x13, #64]
	stp	q0, q0, [x13, #32]
	stp	q0, q0, [x13], #512
	add	x11, x11, #32
	cmp	x11, x5
	b.le	LBB0_74
; %bb.75:                               ; %L72.preheader.loopexit
	sub	x11, x11, #31
LBB0_76:                                ; %L72.preheader
	add	x13, x11, #7
	cmp	x13, x5
	b.le	LBB0_78
; %bb.77:
	mov	x13, x11
	b	LBB0_80
LBB0_78:                                ; %L77.lr.ph
	add	x13, x10, x11, lsl #4
	sub	x14, x13, #16
	movi	v0.2d, #0000000000000000
LBB0_79:                                ; %L77
                                        ; =>This Inner Loop Header: Depth=1
	stp	q0, q0, [x14, #96]
	stp	q0, q0, [x14, #64]
	stp	q0, q0, [x14, #32]
	add	x13, x11, #8
	add	x15, x11, #15
	stp	q0, q0, [x14], #128
	mov	x11, x13
	cmp	x15, x5
	b.le	LBB0_79
LBB0_80:                                ; %L90
	add	x11, x5, #1
	sub	x14, x11, x13
	cmp	x14, #4
	b.lt	LBB0_82
; %bb.81:                               ; %L94
	add	x14, x10, x13, lsl #4
	movi	v0.2d, #0000000000000000
	stp	q0, q0, [x14, #16]
	stp	q0, q0, [x14, #-16]
	sub	x14, x5, x13
	add	x13, x13, #4
	sub	x14, x14, #3
LBB0_82:                                ; %L106
	cmp	x14, #2
	b.lt	LBB0_84
; %bb.83:                               ; %L111
	add	x14, x10, x13, lsl #4
	movi	v0.2d, #0000000000000000
	stp	q0, q0, [x14, #-16]
	add	x13, x13, #2
LBB0_84:                                ; %L123
	mov	x14, #9223372036854775806       ; =0x7ffffffffffffffe
	sub	x15, x5, x13
	cmp	x15, x14
	b.hi	LBB0_86
; %bb.85:                               ; %L128
	add	x13, x10, x13, lsl #4
	stp	xzr, xzr, [x13, #-16]
LBB0_86:                                ; %L134
	lsl	x13, x8, #4
	cmp	x6, #4
	b.ge	LBB0_91
; %bb.87:
	mov	w21, #1                         ; =0x1
LBB0_88:                                ; %L339.preheader
	cmp	x21, x6
	b.le	LBB0_102
LBB0_89:                                ; %L464.preheader
	cmp	x5, #32
	b.ge	LBB0_111
; %bb.90:
	mov	w9, #1                          ; =0x1
	b	LBB0_114
LBB0_91:                                ; %L140.lr.ph
	sub	x14, x10, #16
	lsl	x15, x8, #6
	sub	x16, x10, #8
	add	x17, x9, #8
	add	x1, x8, x8, lsl #1
	mov	x2, #1152921504606846975        ; =0xfffffffffffffff
	add	x1, x1, x2
	lsl	x2, x8, #2
	neg	x3, x13
	mov	w20, #1                         ; =0x1
	add	x4, sp, #1296
	add	x7, sp, #1040
	mov	x19, x9
	b	LBB0_93
LBB0_92:                                ; %L337
                                        ;   in Loop: Header=BB0_93 Depth=1
	add	x21, x20, #4
	add	x22, x20, #7
	add	x19, x19, x15
	add	x1, x1, x2
	mov	x20, x21
	cmp	x22, x6
	b.gt	LBB0_88
LBB0_93:                                ; %L140
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_96 Depth 2
                                        ;       Child Loop BB0_97 Depth 3
                                        ;     Child Loop BB0_101 Depth 2
	add	x21, x12, x20, lsl #4
	sub	x22, x21, #16
	ld1r	{ v0.2d }, [x22]
	str	q0, [sp, #1344]
	str	q0, [sp, #1328]
	str	q0, [sp, #1312]
	str	q0, [sp, #1296]
	mov	x22, x21
	ld1r	{ v0.2d }, [x22], #8
	str	q0, [sp, #1408]
	str	q0, [sp, #1392]
	str	q0, [sp, #1376]
	str	q0, [sp, #1360]
	add	x23, x21, #16
	ld1r	{ v0.2d }, [x23]
	str	q0, [sp, #1472]
	str	q0, [sp, #1456]
	str	q0, [sp, #1440]
	str	q0, [sp, #1424]
	add	x23, x21, #32
	ld1r	{ v0.2d }, [x23]
	str	q0, [sp, #1536]
	str	q0, [sp, #1520]
	str	q0, [sp, #1504]
	str	q0, [sp, #1488]
	sub	x23, x21, #8
	ld1r	{ v0.2d }, [x23]
	str	q0, [sp, #1088]
	str	q0, [sp, #1072]
	str	q0, [sp, #1056]
	str	q0, [sp, #1040]
	ld1r	{ v0.2d }, [x22]
	str	q0, [sp, #1152]
	str	q0, [sp, #1136]
	str	q0, [sp, #1120]
	str	q0, [sp, #1104]
	add	x23, x21, #24
	ld1r	{ v0.2d }, [x23]
	str	q0, [sp, #1216]
	str	q0, [sp, #1200]
	add	x23, x21, #40
	ld1r	{ v1.2d }, [x23]
	str	q0, [sp, #1184]
	str	q0, [sp, #1168]
	str	q1, [sp, #1280]
	str	q1, [sp, #1264]
	str	q1, [sp, #1248]
	str	q1, [sp, #1232]
	cmp	x5, #8
	b.ge	LBB0_95
; %bb.94:                               ;   in Loop: Header=BB0_93 Depth=1
	mov	w25, #1                         ; =0x1
	b	LBB0_99
LBB0_95:                                ; %L195.lr.ph
                                        ;   in Loop: Header=BB0_93 Depth=1
	mov	x23, x19
	mov	w24, #1                         ; =0x1
LBB0_96:                                ; %L195
                                        ;   Parent Loop BB0_93 Depth=1
                                        ; =>  This Loop Header: Depth=2
                                        ;       Child Loop BB0_97 Depth 3
	mov	x26, #0                         ; =0x0
	add	x25, x14, x24, lsl #4
	mov	x27, x25
	ld2	{ v0.2d, v1.2d }, [x27], #32
	ld2	{ v2.2d, v3.2d }, [x27]
	add	x27, x25, #64
	ld2	{ v4.2d, v5.2d }, [x27]
	add	x27, x25, #96
	ld2	{ v6.2d, v7.2d }, [x27]
	mov	x28, x23
	mov	v19.16b, v1.16b
	mov	v18.16b, v3.16b
	mov	v17.16b, v5.16b
	mov	v16.16b, v7.16b
	mov	x27, x23
LBB0_97:                                ; %pass39
                                        ;   Parent Loop BB0_93 Depth=1
                                        ;     Parent Loop BB0_96 Depth=2
                                        ; =>    This Inner Loop Header: Depth=3
	ld2	{ v20.2d, v21.2d }, [x27], x13
	add	x30, x28, #32
	ld2	{ v22.2d, v23.2d }, [x30]
	add	x30, x28, #64
	ld2	{ v24.2d, v25.2d }, [x30]
	add	x28, x28, #96
	ld2	{ v26.2d, v27.2d }, [x28]
	add	x28, x4, x26
	add	x30, x7, x26
	ldp	q29, q28, [x28, #32]
	ldp	q31, q30, [x28]
	fmla	v0.2d, v31.2d, v20.2d
	fmla	v2.2d, v30.2d, v22.2d
	fmla	v4.2d, v29.2d, v24.2d
	fmla	v6.2d, v28.2d, v26.2d
	ldp	q8, q9, [x30, #32]
	ldp	q11, q10, [x30]
	fmls	v0.2d, v11.2d, v21.2d
	fmls	v6.2d, v9.2d, v27.2d
	fmls	v4.2d, v8.2d, v25.2d
	fmls	v2.2d, v10.2d, v23.2d
	fmla	v19.2d, v11.2d, v20.2d
	fmla	v18.2d, v10.2d, v22.2d
	fmla	v17.2d, v8.2d, v24.2d
	fmla	v16.2d, v9.2d, v26.2d
	fmla	v19.2d, v31.2d, v21.2d
	fmla	v16.2d, v28.2d, v27.2d
	fmla	v17.2d, v29.2d, v25.2d
	fmla	v18.2d, v30.2d, v23.2d
	add	x26, x26, #64
	mov	x28, x27
	cmp	x26, #256
	b.ne	LBB0_97
; %bb.98:                               ; %L248
                                        ;   in Loop: Header=BB0_96 Depth=2
	mov	v1.16b, v19.16b
	mov	x26, x25
	st2	{ v0.2d, v1.2d }, [x26], #32
	mov	v3.16b, v18.16b
	st2	{ v2.2d, v3.2d }, [x26]
	mov	v5.16b, v17.16b
	add	x26, x25, #64
	st2	{ v4.2d, v5.2d }, [x26]
	mov	v7.16b, v16.16b
	add	x25, x25, #96
	st2	{ v6.2d, v7.2d }, [x25]
	add	x25, x24, #8
	add	x26, x24, #15
	add	x23, x23, #128
	mov	x24, x25
	cmp	x26, x5
	b.le	LBB0_96
LBB0_99:                                ; %L260.preheader
                                        ;   in Loop: Header=BB0_93 Depth=1
	cmp	x25, x5
	b.gt	LBB0_92
; %bb.100:                              ; %L333.preheader
                                        ;   in Loop: Header=BB0_93 Depth=1
	add	x23, x16, x25, lsl #4
	add	x24, x25, x1
	add	x24, x17, x24, lsl #4
LBB0_101:                               ; %L333
                                        ;   Parent Loop BB0_93 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	add	x26, x24, x3
	add	x27, x26, x3
	ldp	d1, d0, [x26, #-8]
	ldp	d3, d2, [x24, #-8]
	ldp	d4, d5, [x21, #32]
	ldp	d6, d7, [x21, #16]
	ldp	d18, d16, [x27, #-8]
	ldp	d23, d17, [x21, #-8]
	ldr	d19, [x22]
	add	x26, x27, x3
	ldp	d21, d20, [x26, #-8]
	ldur	d22, [x21, #-16]
	ldp	d25, d24, [x23, #-8]
	fmadd	d24, d21, d23, d24
	fmadd	d24, d20, d22, d24
	fmadd	d24, d18, d19, d24
	fmadd	d24, d16, d17, d24
	fmadd	d24, d1, d7, d24
	fmadd	d24, d0, d6, d24
	fmadd	d24, d3, d5, d24
	fmadd	d24, d2, d4, d24
	fmadd	d21, d21, d22, d25
	fmsub	d20, d20, d23, d21
	fmadd	d17, d18, d17, d20
	fmsub	d16, d16, d19, d17
	fmadd	d1, d1, d6, d16
	fmsub	d0, d0, d7, d1
	fmadd	d0, d3, d4, d0
	fmsub	d0, d2, d5, d0
	stur	d0, [x23, #-8]
	str	d24, [x23], #16
	add	x25, x25, #1
	add	x24, x24, #16
	cmp	x25, x5
	b.le	LBB0_101
	b	LBB0_92
LBB0_102:                               ; %L342.lr.ph
	sub	x14, x21, #1
	mul	x8, x8, x14
	add	x8, x9, x8, lsl #4
	sub	x9, x10, #16
	b	LBB0_104
LBB0_103:                               ; %L461
                                        ;   in Loop: Header=BB0_104 Depth=1
	add	x21, x21, #1
	add	x8, x8, x13
	cmp	x21, x6
	b.gt	LBB0_89
LBB0_104:                               ; %L342
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_107 Depth 2
                                        ;     Child Loop BB0_110 Depth 2
	add	x14, x12, x21, lsl #4
	cmp	x5, #8
	b.ge	LBB0_106
; %bb.105:                              ;   in Loop: Header=BB0_104 Depth=1
	mov	w15, #1                         ; =0x1
	cmp	x15, x5
	b.gt	LBB0_103
	b	LBB0_109
LBB0_106:                               ; %L357.lr.ph
                                        ;   in Loop: Header=BB0_104 Depth=1
	ldp	d0, d1, [x14, #-16]
	mov	x15, x10
	mov	x17, x8
	mov	w16, #8                         ; =0x8
LBB0_107:                               ; %L357
                                        ;   Parent Loop BB0_104 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	mov	x1, x15
	ld2	{ v4.2d, v5.2d }, [x1], #32
	ld2	{ v2.2d, v3.2d }, [x1]
	add	x2, x15, #64
	ld2	{ v6.2d, v7.2d }, [x2]
	add	x3, x15, #96
	ld2	{ v16.2d, v17.2d }, [x3]
	mov	x4, x17
	ld2	{ v18.2d, v19.2d }, [x4], #32
	ld2	{ v20.2d, v21.2d }, [x4]
	add	x4, x17, #64
	ld2	{ v22.2d, v23.2d }, [x4]
	add	x4, x17, #96
	ld2	{ v24.2d, v25.2d }, [x4]
	fmla	v4.2d, v18.2d, v0.d[0]
	fmla	v2.2d, v20.2d, v0.d[0]
	fmla	v6.2d, v22.2d, v0.d[0]
	fmla	v16.2d, v24.2d, v0.d[0]
	fmls	v16.2d, v25.2d, v1.d[0]
	fmls	v6.2d, v23.2d, v1.d[0]
	fmls	v2.2d, v21.2d, v1.d[0]
	fmls	v4.2d, v19.2d, v1.d[0]
	fmla	v5.2d, v18.2d, v1.d[0]
	fmla	v5.2d, v19.2d, v0.d[0]
	st2	{ v4.2d, v5.2d }, [x15]
	fmla	v3.2d, v20.2d, v1.d[0]
	fmla	v3.2d, v21.2d, v0.d[0]
	st2	{ v2.2d, v3.2d }, [x1]
	fmla	v7.2d, v22.2d, v1.d[0]
	fmla	v7.2d, v23.2d, v0.d[0]
	st2	{ v6.2d, v7.2d }, [x2]
	fmla	v17.2d, v24.2d, v1.d[0]
	fmla	v17.2d, v25.2d, v0.d[0]
	st2	{ v16.2d, v17.2d }, [x3]
	add	x16, x16, #8
	add	x17, x17, #128
	add	x15, x15, #128
	cmp	x16, x5
	b.le	LBB0_107
; %bb.108:                              ; %L398.preheader.loopexit
                                        ;   in Loop: Header=BB0_104 Depth=1
	sub	x15, x16, #7
	cmp	x15, x5
	b.gt	LBB0_103
LBB0_109:                               ; %L455.lr.ph
                                        ;   in Loop: Header=BB0_104 Depth=1
	lsl	x16, x15, #4
LBB0_110:                               ; %L455
                                        ;   Parent Loop BB0_104 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	add	x17, x9, x16
	add	x1, x8, x16
	ldp	d0, d1, [x1, #-16]
	ldp	d2, d3, [x14, #-16]
	ldp	d5, d4, [x17]
	fmadd	d5, d0, d2, d5
	fmsub	d5, d1, d3, d5
	fmadd	d0, d0, d3, d4
	fmadd	d0, d1, d2, d0
	stp	d5, d0, [x17]
	add	x15, x15, #1
	add	x16, x16, #16
	cmp	x15, x5
	b.le	LBB0_110
	b	LBB0_103
LBB0_111:                               ; %L470.preheader.lr.ph
	add	x9, x10, #256
	mov	w8, #32                         ; =0x20
LBB0_112:                               ; %L470.preheader
                                        ; =>This Inner Loop Header: Depth=1
	ldp	d1, d0, [x0]
	sub	x14, x9, #256
	sub	x15, x9, #224
	ld2	{ v16.2d, v17.2d }, [x14]
	ld2	{ v18.2d, v19.2d }, [x15]
	dup	v2.2d, v0.d[0]
	sub	x13, x9, #192
	ld2	{ v20.2d, v21.2d }, [x13]
	sub	x12, x9, #160
	ld2	{ v22.2d, v23.2d }, [x12]
	fneg	v2.2d, v2.2d
	fmul	v24.2d, v17.2d, v2.2d
	fmul	v26.2d, v19.2d, v2.2d
	fmul	v5.2d, v21.2d, v2.2d
	fmul	v3.2d, v23.2d, v2.2d
	fmla	v3.2d, v22.2d, v1.d[0]
	fmul	v4.2d, v22.2d, v0.d[0]
	fmla	v5.2d, v20.2d, v1.d[0]
	fmul	v6.2d, v20.2d, v0.d[0]
	fmla	v26.2d, v18.2d, v1.d[0]
	fmul	v27.2d, v18.2d, v0.d[0]
	fmla	v24.2d, v16.2d, v1.d[0]
	fmul	v25.2d, v16.2d, v0.d[0]
	sub	x16, x9, #128
	ld2	{ v28.2d, v29.2d }, [x16]
	fmla	v4.2d, v23.2d, v1.d[0]
	sub	x17, x9, #96
	ld2	{ v22.2d, v23.2d }, [x17]
	fmla	v6.2d, v21.2d, v1.d[0]
	sub	x1, x9, #64
	ld2	{ v20.2d, v21.2d }, [x1]
	fmla	v27.2d, v19.2d, v1.d[0]
	sub	x2, x9, #32
	ld2	{ v18.2d, v19.2d }, [x2]
	fmla	v25.2d, v17.2d, v1.d[0]
	fmul	v16.2d, v29.2d, v2.2d
	fmul	v30.2d, v23.2d, v2.2d
	st2	{ v24.2d, v25.2d }, [x14]
	fmul	v24.2d, v21.2d, v2.2d
	fmul	v7.2d, v19.2d, v2.2d
	st2	{ v26.2d, v27.2d }, [x15]
	fmla	v7.2d, v18.2d, v1.d[0]
	fmla	v24.2d, v20.2d, v1.d[0]
	st2	{ v5.2d, v6.2d }, [x13]
	fmla	v30.2d, v22.2d, v1.d[0]
	fmla	v16.2d, v28.2d, v1.d[0]
	st2	{ v3.2d, v4.2d }, [x12]
	fmul	v17.2d, v28.2d, v0.d[0]
	fmla	v17.2d, v29.2d, v1.d[0]
	st2	{ v16.2d, v17.2d }, [x16]
	fmul	v31.2d, v22.2d, v0.d[0]
	fmla	v31.2d, v23.2d, v1.d[0]
	st2	{ v30.2d, v31.2d }, [x17]
	fmul	v25.2d, v20.2d, v0.d[0]
	fmla	v25.2d, v21.2d, v1.d[0]
	st2	{ v24.2d, v25.2d }, [x1]
	fmul	v8.2d, v18.2d, v0.d[0]
	fmla	v8.2d, v19.2d, v1.d[0]
	st2	{ v7.2d, v8.2d }, [x2]
	mov	x12, x9
	ld2	{ v20.2d, v21.2d }, [x12], #32
	add	x13, x9, #64
	ld2	{ v24.2d, v25.2d }, [x13]
	add	x14, x9, #96
	ld2	{ v26.2d, v27.2d }, [x14]
	ld2	{ v3.2d, v4.2d }, [x12]
	fmul	v18.2d, v21.2d, v2.2d
	fmul	v16.2d, v25.2d, v2.2d
	fmul	v5.2d, v27.2d, v2.2d
	fmla	v5.2d, v26.2d, v1.d[0]
	fmul	v6.2d, v26.2d, v0.d[0]
	fmla	v16.2d, v24.2d, v1.d[0]
	add	x15, x9, #128
	ld2	{ v28.2d, v29.2d }, [x15]
	fmul	v17.2d, v24.2d, v0.d[0]
	add	x16, x9, #160
	ld2	{ v30.2d, v31.2d }, [x16]
	fmul	v22.2d, v4.2d, v2.2d
	add	x17, x9, #192
	ld2	{ v7.2d, v8.2d }, [x17]
	fmla	v6.2d, v27.2d, v1.d[0]
	add	x1, x9, #224
	ld2	{ v26.2d, v27.2d }, [x1]
	fmla	v17.2d, v25.2d, v1.d[0]
	fmla	v18.2d, v20.2d, v1.d[0]
	fmul	v19.2d, v20.2d, v0.d[0]
	fmla	v19.2d, v21.2d, v1.d[0]
	fmul	v20.2d, v29.2d, v2.2d
	fmul	v24.2d, v31.2d, v2.2d
	fmla	v22.2d, v3.2d, v1.d[0]
	fmla	v20.2d, v28.2d, v1.d[0]
	fmul	v21.2d, v28.2d, v0.d[0]
	st2	{ v18.2d, v19.2d }, [x9]
	fmla	v21.2d, v29.2d, v1.d[0]
	fmul	v18.2d, v8.2d, v2.2d
	st2	{ v16.2d, v17.2d }, [x13]
	fmul	v16.2d, v27.2d, v2.2d
	fmla	v16.2d, v26.2d, v1.d[0]
	st2	{ v5.2d, v6.2d }, [x14]
	fmla	v18.2d, v7.2d, v1.d[0]
	fmla	v24.2d, v30.2d, v1.d[0]
	st2	{ v20.2d, v21.2d }, [x15]
	fmul	v25.2d, v30.2d, v0.d[0]
	fmla	v25.2d, v31.2d, v1.d[0]
	st2	{ v24.2d, v25.2d }, [x16]
	fmul	v19.2d, v7.2d, v0.d[0]
	fmla	v19.2d, v8.2d, v1.d[0]
	st2	{ v18.2d, v19.2d }, [x17]
	fmul	v17.2d, v26.2d, v0.d[0]
	fmla	v17.2d, v27.2d, v1.d[0]
	st2	{ v16.2d, v17.2d }, [x1]
	fmul	v23.2d, v3.2d, v0.d[0]
	fmla	v23.2d, v4.2d, v1.d[0]
	st2	{ v22.2d, v23.2d }, [x12]
	add	x8, x8, #32
	add	x9, x9, #512
	cmp	x8, x5
	b.le	LBB0_112
; %bb.113:                              ; %L516.preheader.loopexit
	sub	x9, x8, #31
LBB0_114:                               ; %L516.preheader
	add	x8, x9, #7
	cmp	x8, x5
	b.le	LBB0_116
; %bb.115:
	mov	x8, x9
	b	LBB0_118
LBB0_116:                               ; %L521.lr.ph
	ldp	d0, d1, [x0]
	dup	v2.2d, v1.d[0]
	fneg	v2.2d, v2.2d
	add	x8, x10, x9, lsl #4
	sub	x12, x8, #16
LBB0_117:                               ; %L521
                                        ; =>This Inner Loop Header: Depth=1
	mov	x8, x12
	ld2	{ v3.2d, v4.2d }, [x8], #32
	ld2	{ v5.2d, v6.2d }, [x8]
	add	x13, x12, #64
	ld2	{ v16.2d, v17.2d }, [x13]
	add	x14, x12, #96
	ld2	{ v18.2d, v19.2d }, [x14]
	fmul	v20.2d, v4.2d, v2.2d
	fmul	v22.2d, v6.2d, v2.2d
	fmul	v24.2d, v17.2d, v2.2d
	fmul	v26.2d, v19.2d, v2.2d
	fmla	v26.2d, v18.2d, v0.d[0]
	fmla	v24.2d, v16.2d, v0.d[0]
	fmla	v22.2d, v5.2d, v0.d[0]
	fmla	v20.2d, v3.2d, v0.d[0]
	fmul	v21.2d, v3.2d, v1.d[0]
	fmla	v21.2d, v4.2d, v0.d[0]
	st2	{ v20.2d, v21.2d }, [x12]
	fmul	v23.2d, v5.2d, v1.d[0]
	fmla	v23.2d, v6.2d, v0.d[0]
	st2	{ v22.2d, v23.2d }, [x8]
	fmul	v25.2d, v16.2d, v1.d[0]
	fmla	v25.2d, v17.2d, v0.d[0]
	st2	{ v24.2d, v25.2d }, [x13]
	fmul	v27.2d, v18.2d, v1.d[0]
	fmla	v27.2d, v19.2d, v0.d[0]
	st2	{ v26.2d, v27.2d }, [x14]
	add	x8, x9, #8
	add	x13, x9, #15
	add	x12, x12, #128
	mov	x9, x8
	cmp	x13, x5
	b.le	LBB0_117
LBB0_118:                               ; %L552
	sub	x9, x11, x8
	cmp	x9, #4
	b.lt	LBB0_120
; %bb.119:                              ; %L556
	add	x9, x10, x8, lsl #4
	sub	x11, x9, #16
	ld2	{ v0.2d, v1.2d }, [x11]
	add	x9, x9, #16
	ld2	{ v2.2d, v3.2d }, [x9]
	ldp	d6, d4, [x0]
	dup	v5.2d, v4.d[0]
	fneg	v5.2d, v5.2d
	fmul	v16.2d, v1.2d, v5.2d
	fmul	v18.2d, v3.2d, v5.2d
	fmla	v18.2d, v2.2d, v6.d[0]
	fmla	v16.2d, v0.2d, v6.d[0]
	fmul	v17.2d, v0.2d, v4.d[0]
	fmla	v17.2d, v1.2d, v6.d[0]
	st2	{ v16.2d, v17.2d }, [x11]
	fmul	v19.2d, v2.2d, v4.d[0]
	fmla	v19.2d, v3.2d, v6.d[0]
	st2	{ v18.2d, v19.2d }, [x9]
	sub	x9, x5, x8
	add	x8, x8, #4
	sub	x9, x9, #3
LBB0_120:                               ; %L586
	cmp	x9, #2
	b.lt	LBB0_122
; %bb.121:                              ; %L591
	add	x9, x10, x8, lsl #4
	sub	x9, x9, #16
	ld2	{ v0.2d, v1.2d }, [x9]
	ldr	q2, [x0]
	mov	x11, v2.d[1]
	fmov	d3, x11
	dup	v4.2d, v3.d[0]
	fneg	v4.2d, v4.2d
	fmul	v4.2d, v1.2d, v4.2d
	fmla	v4.2d, v0.2d, v2.d[0]
	fmul	v5.2d, v0.2d, v3.d[0]
	fmla	v5.2d, v1.2d, v2.d[0]
	st2	{ v4.2d, v5.2d }, [x9]
	add	x8, x8, #2
LBB0_122:                               ; %L621
	mov	x9, #9223372036854775806        ; =0x7ffffffffffffffe
	sub	x11, x5, x8
	cmp	x11, x9
	b.hi	LBB0_124
; %bb.123:                              ; %L674
	add	x8, x10, x8, lsl #4
	ldr	d0, [x0, #8]
	fneg	d1, d0
	ldr	q2, [x0]
	ldur	q3, [x8, #-16]
	mov	v0.d[1], v1.d[0]
	fmul	v0.2d, v3.2d, v0.2d
	ext	v0.16b, v0.16b, v0.16b, #8
	fmla	v0.2d, v3.2d, v2.d[0]
	stur	q0, [x8, #-16]
LBB0_124:                               ; %L1569
	add	sp, sp, #1552
	ldp	x29, x30, [sp, #144]            ; 16-byte Folded Reload
	ldp	x20, x19, [sp, #128]            ; 16-byte Folded Reload
	ldp	x22, x21, [sp, #112]            ; 16-byte Folded Reload
	ldp	x24, x23, [sp, #96]             ; 16-byte Folded Reload
	ldp	x26, x25, [sp, #80]             ; 16-byte Folded Reload
	ldp	x28, x27, [sp, #64]             ; 16-byte Folded Reload
	ldp	d9, d8, [sp, #48]               ; 16-byte Folded Reload
	ldp	d11, d10, [sp, #32]             ; 16-byte Folded Reload
	ldp	d13, d12, [sp, #16]             ; 16-byte Folded Reload
	ldp	d15, d14, [sp], #160            ; 16-byte Folded Reload
	ret
LBB0_125:                               ; %L4
Lloh0:
	adrp	x0, "l_jl_sym#gemv!#8283.jit"@PAGE
Lloh1:
	add	x0, x0, "l_jl_sym#gemv!#8283.jit"@PAGEOFF
	mov	x1, x5
	bl	_j_throw_vectorized_length_8282
LBB0_126:                               ; %L9
Lloh2:
	adrp	x0, "l_jl_sym#gemv!#8283.jit"@PAGE
Lloh3:
	add	x0, x0, "l_jl_sym#gemv!#8283.jit"@PAGEOFF
	mov	x1, x6
	bl	_j_throw_vectorized_length_8282
	.loh AdrpAdd	Lloh0, Lloh1
	.loh AdrpAdd	Lloh2, Lloh3
                                        ; -- End function
	.section	__TEXT,__literal16,16byte_literals
	.p2align	3, 0x0                          ; @"_j_const#1"
"l__j_const#1":
	.space	16

.set "l_jl_sym#gemv!#8283.jit", 4379089112
.set "l_+Core.Tuple#8179.jit", 4575975376
.set "l_+Core.Tuple#8073.jit", 4575981136
.subsections_via_symbols
