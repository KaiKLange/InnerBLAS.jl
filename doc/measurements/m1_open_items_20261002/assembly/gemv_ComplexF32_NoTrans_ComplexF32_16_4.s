	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	"_julia_gemv_kernel!_12554"     ; -- Begin function julia_gemv_kernel!_12554
	.p2align	2
"_julia_gemv_kernel!_12554":            ; @"julia_gemv_kernel!_12554"
; Function Signature: gemv_kernel!(InnerBLAS.Vectorized{16, 4}, InnerBLAS.UnitStride, InnerBLAS.NoTrans, Base.Complex{Float32}, Array{Base.Complex{Float32}, 2}, Array{Base.Complex{Float32}, 1}, Base.Complex{Float32}, Array{Base.Complex{Float32}, 1}, Int64, Int64, Nothing)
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
	sub	sp, sp, #1520
	str	xzr, [sp]
	mov	x8, #4611686018427387904        ; =0x4000000000000000
	cmp	x5, x8
	b.ge	LBB0_136
; %bb.1:                                ; %L6
	cmp	x6, x8
	b.ge	LBB0_137
; %bb.2:                                ; %L11
	ldr	x9, [x1]
	ldr	x8, [x1, #16]
	mul	x10, x5, x6
	lsl	x10, x10, #3
	cmp	x10, #256, lsl #12              ; =1048576
	b.ge	LBB0_13
LBB0_3:                                 ; %L2050
	ldr	x12, [x2]
	ldr	x10, [x4]
	bic	x11, x6, x6, asr #63
	cmp	x5, #64
	b.ge	LBB0_17
; %bb.4:
	mov	w4, #1                          ; =0x1
LBB0_5:                                 ; %L2286.preheader
	add	x13, x4, #31
	cmp	x13, x5
	b.le	LBB0_28
; %bb.6:
	mov	x2, x4
LBB0_7:                                 ; %L2459.preheader
	add	x13, x2, #15
	cmp	x13, x5
	b.le	LBB0_39
; %bb.8:
	mov	x13, x2
LBB0_9:                                 ; %L2578
	add	x14, x13, #7
	cmp	x14, x5
	b.gt	LBB0_53
; %bb.10:                               ; %L2582
	cmp	x6, #1
	b.lt	LBB0_48
; %bb.11:                               ; %L2600.preheader
	add	x14, x9, x13, lsl #3
	sub	x14, x14, #8
	lsl	x15, x8, #3
	add	x16, x12, #4
	movi	v0.2d, #0000000000000000
	mov	x17, x11
	movi	v2.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
LBB0_12:                                ; %L2600
                                        ; =>This Inner Loop Header: Depth=1
	ldp	s4, s5, [x16, #-4]
	add	x1, x14, #32
	ld2	{ v6.4s, v7.4s }, [x14], x15
	ld2	{ v16.4s, v17.4s }, [x1]
	fmla	v3.4s, v16.4s, v4.s[0]
	fmla	v1.4s, v6.4s, v4.s[0]
	fmls	v1.4s, v7.4s, v5.s[0]
	fmls	v3.4s, v17.4s, v5.s[0]
	fmla	v2.4s, v16.4s, v5.s[0]
	fmla	v0.4s, v6.4s, v5.s[0]
	fmla	v0.4s, v7.4s, v4.s[0]
	fmla	v2.4s, v17.4s, v4.s[0]
	add	x16, x16, #8
	subs	x17, x17, #1
	b.ne	LBB0_12
	b	LBB0_49
LBB0_13:                                ; %L23
	ldr	s0, [x3]
	fcmp	s0, #0.0
	b.ne	LBB0_3
; %bb.14:                               ; %L23
	ldr	s0, [x3, #4]
	fcmp	s0, #0.0
	b.ne	LBB0_3
; %bb.15:                               ; %L29
	ldr	x12, [x2]
	ldr	x10, [x4]
	cmp	x5, #64
	b.ge	LBB0_80
; %bb.16:
	mov	w11, #1                         ; =0x1
	b	LBB0_83
LBB0_17:                                ; %L2066.lr.ph
	add	x13, x12, #4
	add	x14, x9, #256
	lsl	x15, x8, #3
	mov	w2, #1                          ; =0x1
	add	x16, sp, #752
	add	x17, sp, #496
	mov	x1, x10
	b	LBB0_19
LBB0_18:                                ; %L2283
                                        ;   in Loop: Header=BB0_19 Depth=1
	add	x4, x2, #64
	add	x7, x2, #127
	add	x14, x14, #512
	add	x1, x1, #512
	mov	x2, x4
	cmp	x7, x5
	b.gt	LBB0_5
LBB0_19:                                ; %L2066
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_21 Depth 2
                                        ;     Child Loop BB0_26 Depth 2
	movi	v0.2d, #0000000000000000
	cmp	x6, #1
	b.lt	LBB0_22
; %bb.20:                               ; %L2100.preheader
                                        ;   in Loop: Header=BB0_19 Depth=1
	stp	q0, q0, [sp, #192]              ; 32-byte Folded Spill
	mov	x19, x14
	mov	x4, x13
	stp	q0, q0, [sp, #160]              ; 32-byte Folded Spill
	mov	x7, x11
	movi	v18.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v22.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v23.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	movi	v24.2d, #0000000000000000
	movi	v26.2d, #0000000000000000
	movi	v27.2d, #0000000000000000
	movi	v28.2d, #0000000000000000
	movi	v29.2d, #0000000000000000
	movi	v30.2d, #0000000000000000
	movi	v31.2d, #0000000000000000
	movi	v8.2d, #0000000000000000
	movi	v9.2d, #0000000000000000
	movi	v10.2d, #0000000000000000
	movi	v11.2d, #0000000000000000
	movi	v12.2d, #0000000000000000
	movi	v13.2d, #0000000000000000
	movi	v14.2d, #0000000000000000
	movi	v15.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	str	q0, [sp, #144]                  ; 16-byte Folded Spill
	movi	v5.2d, #0000000000000000
	mov	x20, x14
	movi	v25.2d, #0000000000000000
LBB0_21:                                ; %L2100
                                        ;   Parent Loop BB0_19 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	stp	q6, q15, [sp, #16]              ; 32-byte Folded Spill
	stp	q14, q26, [sp, #48]             ; 32-byte Folded Spill
	stp	q10, q5, [sp, #80]              ; 32-byte Folded Spill
	str	q1, [sp, #224]                  ; 16-byte Folded Spill
	stp	q17, q16, [sp, #112]            ; 32-byte Folded Spill
	sub	x21, x19, #256
	ld2	{ v14.4s, v15.4s }, [x21]
	sub	x21, x19, #224
	ld2	{ v4.4s, v5.4s }, [x21]
	sub	x21, x19, #192
	ld2	{ v6.4s, v7.4s }, [x21]
	sub	x21, x19, #160
	ld2	{ v16.4s, v17.4s }, [x21]
	ldp	s0, s1, [x4, #-4]
	fmla	v28.4s, v14.4s, v0.s[0]
	fmla	v29.4s, v4.4s, v0.s[0]
	fmla	v30.4s, v6.4s, v0.s[0]
	fmla	v31.4s, v16.4s, v0.s[0]
	fmls	v31.4s, v17.4s, v1.s[0]
	fmls	v30.4s, v7.4s, v1.s[0]
	fmls	v29.4s, v5.4s, v1.s[0]
	fmls	v28.4s, v15.4s, v1.s[0]
	mov	v3.16b, v30.16b
	mov	v10.16b, v22.16b
	mov	v26.16b, v18.16b
	ldr	q18, [sp, #208]                 ; 16-byte Folded Reload
	fmla	v18.4s, v14.4s, v1.s[0]
	mov	v30.16b, v11.16b
	mov	v11.16b, v31.16b
	mov	v31.16b, v27.16b
	mov	v27.16b, v23.16b
	mov	v23.16b, v19.16b
	ldr	q19, [sp, #192]                 ; 16-byte Folded Reload
	fmla	v19.4s, v4.4s, v1.s[0]
	mov	v22.16b, v12.16b
	mov	v12.16b, v8.16b
	mov	v8.16b, v28.16b
	mov	v28.16b, v24.16b
	mov	v24.16b, v20.16b
	ldr	q20, [sp, #176]                 ; 16-byte Folded Reload
	fmla	v20.4s, v6.4s, v1.s[0]
	mov	v2.16b, v13.16b
	mov	v13.16b, v9.16b
	mov	v9.16b, v29.16b
	mov	v29.16b, v25.16b
	mov	v25.16b, v21.16b
	ldr	q21, [sp, #160]                 ; 16-byte Folded Reload
	fmla	v21.4s, v16.4s, v1.s[0]
	fmla	v21.4s, v17.4s, v0.s[0]
	str	q21, [sp, #160]                 ; 16-byte Folded Spill
	mov	v21.16b, v25.16b
	mov	v25.16b, v29.16b
	mov	v29.16b, v9.16b
	mov	v9.16b, v13.16b
	mov	v13.16b, v2.16b
	fmla	v20.4s, v7.4s, v0.s[0]
	str	q20, [sp, #176]                 ; 16-byte Folded Spill
	mov	v20.16b, v24.16b
	mov	v24.16b, v28.16b
	mov	v28.16b, v8.16b
	mov	v8.16b, v12.16b
	mov	v12.16b, v22.16b
	sub	x21, x19, #128
	ld2	{ v6.4s, v7.4s }, [x21]
	fmla	v19.4s, v5.4s, v0.s[0]
	str	q19, [sp, #192]                 ; 16-byte Folded Spill
	mov	v19.16b, v23.16b
	mov	v23.16b, v27.16b
	mov	v27.16b, v31.16b
	mov	v31.16b, v11.16b
	mov	v11.16b, v30.16b
	sub	x21, x19, #96
	ld2	{ v4.4s, v5.4s }, [x21]
	fmla	v18.4s, v15.4s, v0.s[0]
	ldp	q15, q14, [sp, #32]             ; 32-byte Folded Reload
	str	q18, [sp, #208]                 ; 16-byte Folded Spill
	mov	v18.16b, v26.16b
	mov	v22.16b, v10.16b
	ldp	q26, q10, [sp, #64]             ; 32-byte Folded Reload
	mov	v30.16b, v3.16b
	sub	x21, x19, #64
	ld2	{ v2.4s, v3.4s }, [x21]
	sub	x21, x19, #32
	ld2	{ v16.4s, v17.4s }, [x21]
	fmla	v8.4s, v6.4s, v0.s[0]
	fmla	v9.4s, v4.4s, v0.s[0]
	fmla	v10.4s, v2.4s, v0.s[0]
	fmla	v11.4s, v16.4s, v0.s[0]
	fmls	v11.4s, v17.4s, v1.s[0]
	fmls	v10.4s, v3.4s, v1.s[0]
	fmls	v9.4s, v5.4s, v1.s[0]
	fmls	v8.4s, v7.4s, v1.s[0]
	fmla	v18.4s, v6.4s, v1.s[0]
	fmla	v19.4s, v4.4s, v1.s[0]
	fmla	v20.4s, v2.4s, v1.s[0]
	fmla	v21.4s, v16.4s, v1.s[0]
	fmla	v21.4s, v17.4s, v0.s[0]
	fmla	v20.4s, v3.4s, v0.s[0]
	ld2	{ v16.4s, v17.4s }, [x20], x15
	fmla	v19.4s, v5.4s, v0.s[0]
	add	x21, x19, #32
	ld2	{ v2.4s, v3.4s }, [x21]
	fmla	v18.4s, v7.4s, v0.s[0]
	add	x21, x19, #64
	ld2	{ v4.4s, v5.4s }, [x21]
	add	x21, x19, #96
	ld2	{ v6.4s, v7.4s }, [x21]
	fmla	v12.4s, v16.4s, v0.s[0]
	fmls	v12.4s, v17.4s, v1.s[0]
	fmla	v22.4s, v16.4s, v1.s[0]
	fmla	v22.4s, v17.4s, v0.s[0]
	ldp	q17, q16, [sp, #112]            ; 32-byte Folded Reload
	fmla	v13.4s, v2.4s, v0.s[0]
	fmla	v14.4s, v4.4s, v0.s[0]
	fmla	v15.4s, v6.4s, v0.s[0]
	fmls	v15.4s, v7.4s, v1.s[0]
	fmls	v14.4s, v5.4s, v1.s[0]
	fmls	v13.4s, v3.4s, v1.s[0]
	fmla	v16.4s, v2.4s, v1.s[0]
	fmla	v17.4s, v4.4s, v1.s[0]
	fmla	v23.4s, v6.4s, v1.s[0]
	fmla	v23.4s, v7.4s, v0.s[0]
	add	x21, x19, #160
	ld2	{ v6.4s, v7.4s }, [x21]
	fmla	v17.4s, v5.4s, v0.s[0]
	add	x21, x19, #224
	ld2	{ v4.4s, v5.4s }, [x21]
	fmla	v16.4s, v3.4s, v0.s[0]
	add	x21, x19, #192
	fmla	v25.4s, v4.4s, v0.s[0]
	fmls	v25.4s, v5.4s, v1.s[0]
	fmla	v27.4s, v4.4s, v1.s[0]
	fmla	v27.4s, v5.4s, v0.s[0]
	ldr	q5, [sp, #96]                   ; 16-byte Folded Reload
	ld2	{ v2.4s, v3.4s }, [x21]
	fmla	v5.4s, v2.4s, v0.s[0]
	fmls	v5.4s, v3.4s, v1.s[0]
	fmla	v26.4s, v2.4s, v1.s[0]
	fmla	v26.4s, v3.4s, v0.s[0]
	add	x19, x19, #128
	ldr	q2, [sp, #144]                  ; 16-byte Folded Reload
	fmla	v2.4s, v6.4s, v0.s[0]
	fmls	v2.4s, v7.4s, v1.s[0]
	str	q2, [sp, #144]                  ; 16-byte Folded Spill
	fmla	v24.4s, v6.4s, v1.s[0]
	fmla	v24.4s, v7.4s, v0.s[0]
	ldr	q6, [sp, #16]                   ; 16-byte Folded Reload
	ld2	{ v2.4s, v3.4s }, [x19]
	fmla	v6.4s, v2.4s, v0.s[0]
	fmls	v6.4s, v3.4s, v1.s[0]
	ldr	q4, [sp, #224]                  ; 16-byte Folded Reload
	fmla	v4.4s, v2.4s, v1.s[0]
	str	q4, [sp, #224]                  ; 16-byte Folded Spill
	ldr	q1, [sp, #224]                  ; 16-byte Folded Reload
	fmla	v1.4s, v3.4s, v0.s[0]
	add	x4, x4, #8
	mov	x19, x20
	subs	x7, x7, #1
	b.ne	LBB0_21
	b	LBB0_23
LBB0_22:                                ;   in Loop: Header=BB0_19 Depth=1
	stp	q0, q0, [sp, #192]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #160]              ; 32-byte Folded Spill
	movi	v18.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v22.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v23.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	movi	v24.2d, #0000000000000000
	movi	v26.2d, #0000000000000000
	movi	v27.2d, #0000000000000000
	movi	v28.2d, #0000000000000000
	movi	v29.2d, #0000000000000000
	movi	v30.2d, #0000000000000000
	movi	v31.2d, #0000000000000000
	movi	v8.2d, #0000000000000000
	movi	v9.2d, #0000000000000000
	movi	v10.2d, #0000000000000000
	movi	v11.2d, #0000000000000000
	movi	v12.2d, #0000000000000000
	movi	v13.2d, #0000000000000000
	movi	v14.2d, #0000000000000000
	movi	v15.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	str	q0, [sp, #144]                  ; 16-byte Folded Spill
	movi	v5.2d, #0000000000000000
	movi	v25.2d, #0000000000000000
LBB0_23:                                ; %L2208
                                        ;   in Loop: Header=BB0_19 Depth=1
	mov	x4, #0                          ; =0x0
	ldp	q0, q2, [sp, #192]              ; 32-byte Folded Reload
	stp	q2, q0, [sp, #752]
	ldp	q0, q2, [sp, #160]              ; 32-byte Folded Reload
	stp	q2, q0, [sp, #784]
	stp	q18, q19, [sp, #816]
	stp	q20, q21, [sp, #848]
	stp	q22, q16, [sp, #880]
	stp	q17, q23, [sp, #912]
	stp	q1, q24, [sp, #944]
	stp	q26, q27, [sp, #976]
	stp	q28, q29, [sp, #496]
	stp	q30, q31, [sp, #528]
	stp	q8, q9, [sp, #560]
	stp	q10, q11, [sp, #592]
	stp	q12, q13, [sp, #624]
	stp	q14, q15, [sp, #656]
	ldr	q0, [sp, #144]                  ; 16-byte Folded Reload
	stp	q6, q0, [sp, #688]
	ldp	s0, s1, [x3]
	fcmp	s0, #0.0
	cset	w7, ne
	fcmp	s1, #0.0
	csinc	w7, w7, wzr, eq
	dup	v2.4s, v1.s[0]
	fneg	v2.4s, v2.4s
	ldr	d3, [x0]
	dup	v4.4s, v3.s[1]
	fneg	v4.4s, v4.4s
	stp	q5, q25, [sp, #720]
	b	LBB0_26
LBB0_24:                                ; %L2227
                                        ;   in Loop: Header=BB0_26 Depth=2
	mov	x20, x19
	ld2	{ v22.4s, v23.4s }, [x20], #32
	ld2	{ v24.4s, v25.4s }, [x20]
	add	x20, x19, #64
	ld2	{ v26.4s, v27.4s }, [x20]
	add	x20, x19, #96
	ld2	{ v28.4s, v29.4s }, [x20]
	fmul	v18.4s, v24.4s, v0.s[0]
	fmul	v16.4s, v26.4s, v0.s[0]
	fmul	v5.4s, v28.4s, v0.s[0]
	fmul	v20.4s, v22.4s, v0.s[0]
	fmla	v20.4s, v23.4s, v2.4s
	fmla	v5.4s, v29.4s, v2.4s
	fmla	v16.4s, v27.4s, v2.4s
	fmla	v18.4s, v25.4s, v2.4s
	fmul	v19.4s, v25.4s, v0.s[0]
	fmul	v17.4s, v27.4s, v0.s[0]
	fmul	v6.4s, v29.4s, v0.s[0]
	fmul	v21.4s, v23.4s, v0.s[0]
	fmla	v21.4s, v22.4s, v1.s[0]
	fmla	v6.4s, v28.4s, v1.s[0]
	fmla	v17.4s, v26.4s, v1.s[0]
	fmla	v19.4s, v24.4s, v1.s[0]
LBB0_25:                                ; %L2246
                                        ;   in Loop: Header=BB0_26 Depth=2
	lsl	x20, x4, #6
	add	x21, x16, x20
	ldp	q22, q7, [x21, #32]
	ldp	q24, q23, [x21]
	fmla	v20.4s, v24.4s, v4.4s
	fmla	v18.4s, v23.4s, v4.4s
	fmla	v16.4s, v22.4s, v4.4s
	fmla	v5.4s, v7.4s, v4.4s
	add	x20, x17, x20
	ldp	q25, q26, [x20]
	ldp	q27, q28, [x20, #32]
	fmla	v5.4s, v28.4s, v3.s[0]
	fmla	v6.4s, v28.4s, v3.s[1]
	fmla	v6.4s, v7.4s, v3.s[0]
	fmla	v16.4s, v27.4s, v3.s[0]
	fmla	v17.4s, v27.4s, v3.s[1]
	fmla	v17.4s, v22.4s, v3.s[0]
	fmla	v18.4s, v26.4s, v3.s[0]
	fmla	v20.4s, v25.4s, v3.s[0]
	fmla	v21.4s, v25.4s, v3.s[1]
	fmla	v21.4s, v24.4s, v3.s[0]
	mov	x20, x19
	st2	{ v20.4s, v21.4s }, [x20], #32
	fmla	v19.4s, v26.4s, v3.s[1]
	fmla	v19.4s, v23.4s, v3.s[0]
	st2	{ v18.4s, v19.4s }, [x20]
	add	x20, x19, #64
	st2	{ v16.4s, v17.4s }, [x20]
	add	x19, x19, #96
	st2	{ v5.4s, v6.4s }, [x19]
	add	x4, x4, #1
	cmp	x4, #4
	b.eq	LBB0_18
LBB0_26:                                ; %pass504
                                        ;   Parent Loop BB0_19 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	add	x19, x1, x4, lsl #7
	tbnz	w7, #0, LBB0_24
; %bb.27:                               ;   in Loop: Header=BB0_26 Depth=2
	movi	v20.4s, #128, lsl #24
	movi	v18.4s, #128, lsl #24
	movi	v16.4s, #128, lsl #24
	movi	v5.4s, #128, lsl #24
	mov	v21.16b, v20.16b
	mov	v19.16b, v20.16b
	mov	v17.16b, v20.16b
	mov	v6.16b, v20.16b
	b	LBB0_25
LBB0_28:                                ; %L2291.lr.ph
	lsl	x16, x4, #3
	add	x13, x16, x9
	add	x13, x13, #120
	lsl	x14, x8, #3
	add	x15, x12, #4
	add	x16, x16, x10
	sub	x16, x16, #8
	add	x17, sp, #368
	add	x1, sp, #240
	b	LBB0_30
LBB0_29:                                ; %L2456
                                        ;   in Loop: Header=BB0_30 Depth=1
	add	x2, x4, #32
	add	x7, x4, #63
	add	x13, x13, #256
	add	x16, x16, #256
	mov	x4, x2
	cmp	x7, x5
	b.gt	LBB0_7
LBB0_30:                                ; %L2291
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_32 Depth 2
                                        ;     Child Loop BB0_37 Depth 2
	cmp	x6, #1
	b.lt	LBB0_33
; %bb.31:                               ; %L2317.preheader
                                        ;   in Loop: Header=BB0_30 Depth=1
	movi	v4.2d, #0000000000000000
	mov	x2, x15
	movi	v20.2d, #0000000000000000
	mov	x20, x13
	movi	v22.2d, #0000000000000000
	mov	x7, x11
	movi	v23.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v0.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	mov	x19, x13
	movi	v6.2d, #0000000000000000
LBB0_32:                                ; %L2317
                                        ;   Parent Loop BB0_30 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	sub	x21, x20, #128
	ld2	{ v26.4s, v27.4s }, [x21]
	sub	x21, x20, #96
	ld2	{ v28.4s, v29.4s }, [x21]
	sub	x21, x20, #64
	ld2	{ v30.4s, v31.4s }, [x21]
	sub	x21, x20, #32
	ld2	{ v8.4s, v9.4s }, [x21]
	ldp	s24, s25, [x2, #-4]
	fmla	v3.4s, v26.4s, v24.s[0]
	fmla	v5.4s, v28.4s, v24.s[0]
	fmla	v7.4s, v30.4s, v24.s[0]
	fmla	v16.4s, v8.4s, v24.s[0]
	fmls	v16.4s, v9.4s, v25.s[0]
	fmls	v7.4s, v31.4s, v25.s[0]
	fmls	v5.4s, v29.4s, v25.s[0]
	fmls	v3.4s, v27.4s, v25.s[0]
	fmla	v4.4s, v26.4s, v25.s[0]
	fmla	v20.4s, v28.4s, v25.s[0]
	fmla	v22.4s, v30.4s, v25.s[0]
	fmla	v23.4s, v8.4s, v25.s[0]
	fmla	v23.4s, v9.4s, v24.s[0]
	fmla	v22.4s, v31.4s, v24.s[0]
	ld2	{ v30.4s, v31.4s }, [x19], x14
	fmla	v20.4s, v29.4s, v24.s[0]
	add	x21, x20, #32
	ld2	{ v28.4s, v29.4s }, [x21]
	fmla	v4.4s, v27.4s, v24.s[0]
	add	x21, x20, #64
	ld2	{ v26.4s, v27.4s }, [x21]
	add	x20, x20, #96
	ld2	{ v8.4s, v9.4s }, [x20]
	fmla	v1.4s, v28.4s, v24.s[0]
	fmla	v2.4s, v26.4s, v24.s[0]
	fmla	v6.4s, v8.4s, v24.s[0]
	fmla	v0.4s, v30.4s, v24.s[0]
	fmls	v0.4s, v31.4s, v25.s[0]
	fmls	v6.4s, v9.4s, v25.s[0]
	fmls	v2.4s, v27.4s, v25.s[0]
	fmls	v1.4s, v29.4s, v25.s[0]
	fmla	v18.4s, v28.4s, v25.s[0]
	fmla	v19.4s, v26.4s, v25.s[0]
	fmla	v21.4s, v8.4s, v25.s[0]
	fmla	v17.4s, v30.4s, v25.s[0]
	fmla	v17.4s, v31.4s, v24.s[0]
	fmla	v21.4s, v9.4s, v24.s[0]
	add	x2, x2, #8
	fmla	v19.4s, v27.4s, v24.s[0]
	mov	x20, x19
	fmla	v18.4s, v29.4s, v24.s[0]
	subs	x7, x7, #1
	b.ne	LBB0_32
	b	LBB0_34
LBB0_33:                                ;   in Loop: Header=BB0_30 Depth=1
	movi	v0.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	movi	v22.2d, #0000000000000000
	movi	v23.2d, #0000000000000000
LBB0_34:                                ; %L2381
                                        ;   in Loop: Header=BB0_30 Depth=1
	mov	x2, #0                          ; =0x0
	stp	q4, q20, [sp, #368]
	stp	q22, q23, [sp, #400]
	stp	q17, q18, [sp, #432]
	stp	q19, q21, [sp, #464]
	stp	q3, q5, [sp, #240]
	stp	q7, q16, [sp, #272]
	stp	q0, q1, [sp, #304]
	stp	q2, q6, [sp, #336]
	ldp	s0, s1, [x3]
	fcmp	s0, #0.0
	cset	w7, ne
	fcmp	s1, #0.0
	dup	v2.4s, v1.s[0]
	csinc	w7, w7, wzr, eq
	fneg	v2.4s, v2.4s
	ldr	d3, [x0]
	dup	v4.4s, v3.s[1]
	fneg	v4.4s, v4.4s
	b	LBB0_37
LBB0_35:                                ; %L2400
                                        ;   in Loop: Header=BB0_37 Depth=2
	mov	x20, x19
	ld2	{ v22.4s, v23.4s }, [x20], #32
	ld2	{ v24.4s, v25.4s }, [x20]
	add	x20, x19, #64
	ld2	{ v26.4s, v27.4s }, [x20]
	add	x20, x19, #96
	ld2	{ v28.4s, v29.4s }, [x20]
	fmul	v18.4s, v24.4s, v0.s[0]
	fmul	v16.4s, v26.4s, v0.s[0]
	fmul	v5.4s, v28.4s, v0.s[0]
	fmul	v20.4s, v22.4s, v0.s[0]
	fmla	v20.4s, v23.4s, v2.4s
	fmla	v5.4s, v29.4s, v2.4s
	fmla	v16.4s, v27.4s, v2.4s
	fmla	v18.4s, v25.4s, v2.4s
	fmul	v19.4s, v25.4s, v0.s[0]
	fmul	v17.4s, v27.4s, v0.s[0]
	fmul	v6.4s, v29.4s, v0.s[0]
	fmul	v21.4s, v23.4s, v0.s[0]
	fmla	v21.4s, v22.4s, v1.s[0]
	fmla	v6.4s, v28.4s, v1.s[0]
	fmla	v17.4s, v26.4s, v1.s[0]
	fmla	v19.4s, v24.4s, v1.s[0]
LBB0_36:                                ; %L2419
                                        ;   in Loop: Header=BB0_37 Depth=2
	lsl	x20, x2, #6
	add	x21, x17, x20
	ldp	q22, q7, [x21, #32]
	ldp	q24, q23, [x21]
	fmla	v20.4s, v24.4s, v4.4s
	fmla	v18.4s, v23.4s, v4.4s
	fmla	v16.4s, v22.4s, v4.4s
	fmla	v5.4s, v7.4s, v4.4s
	add	x20, x1, x20
	ldp	q25, q26, [x20]
	ldp	q27, q28, [x20, #32]
	fmla	v5.4s, v28.4s, v3.s[0]
	fmla	v6.4s, v28.4s, v3.s[1]
	fmla	v6.4s, v7.4s, v3.s[0]
	fmla	v16.4s, v27.4s, v3.s[0]
	fmla	v17.4s, v27.4s, v3.s[1]
	fmla	v17.4s, v22.4s, v3.s[0]
	fmla	v18.4s, v26.4s, v3.s[0]
	fmla	v20.4s, v25.4s, v3.s[0]
	fmla	v21.4s, v25.4s, v3.s[1]
	fmla	v21.4s, v24.4s, v3.s[0]
	mov	x20, x19
	st2	{ v20.4s, v21.4s }, [x20], #32
	fmla	v19.4s, v26.4s, v3.s[1]
	fmla	v19.4s, v23.4s, v3.s[0]
	st2	{ v18.4s, v19.4s }, [x20]
	add	x20, x19, #64
	st2	{ v16.4s, v17.4s }, [x20]
	add	x19, x19, #96
	st2	{ v5.4s, v6.4s }, [x19]
	add	x2, x2, #1
	cmp	x2, #2
	b.eq	LBB0_29
LBB0_37:                                ; %pass553
                                        ;   Parent Loop BB0_30 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	add	x19, x16, x2, lsl #7
	tbnz	w7, #0, LBB0_35
; %bb.38:                               ;   in Loop: Header=BB0_37 Depth=2
	movi	v20.4s, #128, lsl #24
	movi	v18.4s, #128, lsl #24
	movi	v16.4s, #128, lsl #24
	movi	v5.4s, #128, lsl #24
	mov	v21.16b, v20.16b
	mov	v19.16b, v20.16b
	mov	v17.16b, v20.16b
	mov	v6.16b, v20.16b
	b	LBB0_36
LBB0_39:                                ; %L2464.lr.ph
	ldp	s0, s1, [x3]
	fcmp	s0, #0.0
	cset	w13, ne
	fcmp	s1, #0.0
	csinc	w14, w13, wzr, eq
	sub	x15, x10, #8
	dup	v3.4s, v1.s[0]
	ldr	d2, [x0]
	dup	v4.4s, v2.s[1]
	fneg	v3.4s, v3.4s
	fneg	v4.4s, v4.4s
	add	x13, x9, x2, lsl #3
	sub	x16, x13, #8
	lsl	x17, x8, #3
	add	x1, x12, #4
	b	LBB0_42
LBB0_40:                                ; %L2533
                                        ;   in Loop: Header=BB0_42 Depth=1
	add	x4, x15, x13
	mov	x7, x4
	ld2	{ v29.4s, v30.4s }, [x7], #32
	ld2	{ v8.4s, v9.4s }, [x7]
	add	x7, x4, #64
	ld2	{ v10.4s, v11.4s }, [x7]
	add	x4, x4, #96
	ld2	{ v12.4s, v13.4s }, [x4]
	fmul	v25.4s, v8.4s, v0.s[0]
	fmul	v23.4s, v10.4s, v0.s[0]
	fmul	v21.4s, v12.4s, v0.s[0]
	fmul	v27.4s, v29.4s, v0.s[0]
	fmla	v27.4s, v30.4s, v3.4s
	fmla	v21.4s, v13.4s, v3.4s
	fmla	v23.4s, v11.4s, v3.4s
	fmla	v25.4s, v9.4s, v3.4s
	fmul	v26.4s, v9.4s, v0.s[0]
	fmul	v24.4s, v11.4s, v0.s[0]
	fmul	v22.4s, v13.4s, v0.s[0]
	fmul	v28.4s, v30.4s, v0.s[0]
	fmla	v28.4s, v29.4s, v1.s[0]
	fmla	v22.4s, v12.4s, v1.s[0]
	fmla	v24.4s, v10.4s, v1.s[0]
	fmla	v26.4s, v8.4s, v1.s[0]
LBB0_41:                                ; %L2552
                                        ;   in Loop: Header=BB0_42 Depth=1
	fmla	v27.4s, v7.4s, v4.4s
	fmla	v25.4s, v16.4s, v4.4s
	fmla	v25.4s, v19.4s, v2.s[0]
	fmla	v27.4s, v20.4s, v2.s[0]
	fmla	v28.4s, v20.4s, v2.s[1]
	fmla	v28.4s, v7.4s, v2.s[0]
	add	x13, x15, x13
	mov	x4, x13
	st2	{ v27.4s, v28.4s }, [x4], #32
	fmla	v26.4s, v19.4s, v2.s[1]
	fmla	v26.4s, v16.4s, v2.s[0]
	st2	{ v25.4s, v26.4s }, [x4]
	add	x4, x13, #64
	add	x13, x13, #96
	fmla	v23.4s, v6.4s, v4.4s
	fmla	v21.4s, v5.4s, v4.4s
	fmla	v21.4s, v18.4s, v2.s[0]
	fmla	v23.4s, v17.4s, v2.s[0]
	fmla	v24.4s, v17.4s, v2.s[1]
	fmla	v24.4s, v6.4s, v2.s[0]
	st2	{ v23.4s, v24.4s }, [x4]
	fmla	v22.4s, v18.4s, v2.s[1]
	fmla	v22.4s, v5.4s, v2.s[0]
	st2	{ v21.4s, v22.4s }, [x13]
	add	x13, x2, #16
	add	x4, x2, #31
	add	x16, x16, #128
	mov	x2, x13
	cmp	x4, x5
	b.gt	LBB0_9
LBB0_42:                                ; %L2464
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_44 Depth 2
	movi	v7.2d, #0000000000000000
	cmp	x6, #1
	b.lt	LBB0_46
; %bb.43:                               ; %L2482.preheader
                                        ;   in Loop: Header=BB0_42 Depth=1
	mov	x13, x1
	movi	v16.2d, #0000000000000000
	mov	x19, x16
	mov	x4, x11
	movi	v6.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	mov	x7, x16
	movi	v18.2d, #0000000000000000
LBB0_44:                                ; %L2482
                                        ;   Parent Loop BB0_42 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	ldp	s21, s22, [x13, #-4]
	ld2	{ v23.4s, v24.4s }, [x7], x17
	add	x20, x19, #32
	ld2	{ v25.4s, v26.4s }, [x20]
	add	x20, x19, #64
	ld2	{ v27.4s, v28.4s }, [x20]
	add	x19, x19, #96
	ld2	{ v29.4s, v30.4s }, [x19]
	fmla	v19.4s, v25.4s, v21.s[0]
	fmla	v17.4s, v27.4s, v21.s[0]
	fmla	v18.4s, v29.4s, v21.s[0]
	fmla	v20.4s, v23.4s, v21.s[0]
	fmls	v20.4s, v24.4s, v22.s[0]
	fmls	v18.4s, v30.4s, v22.s[0]
	fmls	v17.4s, v28.4s, v22.s[0]
	fmls	v19.4s, v26.4s, v22.s[0]
	fmla	v16.4s, v25.4s, v22.s[0]
	fmla	v6.4s, v27.4s, v22.s[0]
	fmla	v5.4s, v29.4s, v22.s[0]
	fmla	v7.4s, v23.4s, v22.s[0]
	fmla	v7.4s, v24.4s, v21.s[0]
	fmla	v5.4s, v30.4s, v21.s[0]
	fmla	v6.4s, v28.4s, v21.s[0]
	fmla	v16.4s, v26.4s, v21.s[0]
	add	x13, x13, #8
	mov	x19, x7
	subs	x4, x4, #1
	b.ne	LBB0_44
; %bb.45:                               ; %L2520
                                        ;   in Loop: Header=BB0_42 Depth=1
	lsl	x13, x2, #3
	cbnz	w14, LBB0_40
	b	LBB0_47
LBB0_46:                                ;   in Loop: Header=BB0_42 Depth=1
	movi	v16.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	lsl	x13, x2, #3
	cbnz	w14, LBB0_40
LBB0_47:                                ;   in Loop: Header=BB0_42 Depth=1
	movi	v27.4s, #128, lsl #24
	movi	v25.4s, #128, lsl #24
	movi	v23.4s, #128, lsl #24
	movi	v21.4s, #128, lsl #24
	mov	v28.16b, v27.16b
	mov	v26.16b, v27.16b
	mov	v24.16b, v27.16b
	mov	v22.16b, v27.16b
	b	LBB0_41
LBB0_48:
	movi	v0.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
LBB0_49:                                ; %L2638
	ldp	s17, s16, [x3]
	lsl	x14, x13, #3
	fcmp	s17, #0.0
	b.ne	LBB0_51
; %bb.50:                               ; %L2638
	movi	v4.4s, #128, lsl #24
	fcmp	s16, #0.0
	movi	v6.4s, #128, lsl #24
	movi	v5.4s, #128, lsl #24
	movi	v7.4s, #128, lsl #24
	b.eq	LBB0_52
LBB0_51:                                ; %L2651
	add	x15, x10, x14
	sub	x16, x15, #8
	ld2	{ v18.4s, v19.4s }, [x16]
	add	x15, x15, #24
	ld2	{ v20.4s, v21.4s }, [x15]
	fmul	v4.4s, v18.4s, v17.s[0]
	fmul	v6.4s, v20.4s, v17.s[0]
	fmls	v6.4s, v21.4s, v16.s[0]
	fmls	v4.4s, v19.4s, v16.s[0]
	fmul	v5.4s, v19.4s, v17.s[0]
	fmul	v7.4s, v21.4s, v17.s[0]
	fmla	v7.4s, v20.4s, v16.s[0]
	fmla	v5.4s, v18.4s, v16.s[0]
LBB0_52:                                ; %L2670
	ldr	d16, [x0]
	fmls	v4.4s, v0.4s, v16.s[1]
	fmls	v6.4s, v2.4s, v16.s[1]
	fmla	v6.4s, v3.4s, v16.s[0]
	fmla	v7.4s, v3.4s, v16.s[1]
	fmla	v7.4s, v2.4s, v16.s[0]
	fmla	v4.4s, v1.4s, v16.s[0]
	fmla	v5.4s, v1.4s, v16.s[1]
	fmla	v5.4s, v0.4s, v16.s[0]
	add	x14, x10, x14
	sub	x15, x14, #8
	st2	{ v4.4s, v5.4s }, [x15]
	add	x14, x14, #24
	st2	{ v6.4s, v7.4s }, [x14]
	add	x13, x13, #8
LBB0_53:                                ; %L2693
	add	x14, x13, #3
	cmp	x14, x5
	b.gt	LBB0_62
; %bb.54:                               ; %L2698
	cmp	x6, #1
	b.lt	LBB0_57
; %bb.55:                               ; %L2716.preheader
	add	x14, x9, x13, lsl #3
	sub	x14, x14, #8
	lsl	x15, x8, #3
	add	x16, x12, #4
	movi	v0.2d, #0000000000000000
	mov	x17, x11
	movi	v1.2d, #0000000000000000
LBB0_56:                                ; %L2716
                                        ; =>This Inner Loop Header: Depth=1
	ldp	s2, s3, [x16, #-4]
	ld2	{ v4.4s, v5.4s }, [x14], x15
	fmla	v1.4s, v4.4s, v2.s[0]
	fmls	v1.4s, v5.4s, v3.s[0]
	fmla	v0.4s, v4.4s, v3.s[0]
	fmla	v0.4s, v5.4s, v2.s[0]
	add	x16, x16, #8
	subs	x17, x17, #1
	b.ne	LBB0_56
	b	LBB0_58
LBB0_57:
	movi	v0.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
LBB0_58:                                ; %L2754
	ldp	s5, s4, [x3]
	lsl	x14, x13, #3
	fcmp	s5, #0.0
	b.ne	LBB0_60
; %bb.59:                               ; %L2754
	movi	v2.4s, #128, lsl #24
	fcmp	s4, #0.0
	movi	v3.4s, #128, lsl #24
	b.eq	LBB0_61
LBB0_60:                                ; %L2767
	add	x15, x10, x14
	sub	x15, x15, #8
	ld2	{ v6.4s, v7.4s }, [x15]
	fmul	v2.4s, v6.4s, v5.s[0]
	fmls	v2.4s, v7.4s, v4.s[0]
	fmul	v3.4s, v7.4s, v5.s[0]
	fmla	v3.4s, v6.4s, v4.s[0]
LBB0_61:                                ; %L2786
	ldr	d4, [x0]
	fmls	v2.4s, v0.4s, v4.s[1]
	fmla	v2.4s, v1.4s, v4.s[0]
	fmla	v3.4s, v1.4s, v4.s[1]
	fmla	v3.4s, v0.4s, v4.s[0]
	add	x14, x10, x14
	sub	x14, x14, #8
	st2	{ v2.4s, v3.4s }, [x14]
	add	x13, x13, #4
LBB0_62:                                ; %L2809
	add	x14, x13, #1
	cmp	x14, x5
	b.gt	LBB0_71
; %bb.63:                               ; %L2814
	cmp	x6, #1
	b.lt	LBB0_66
; %bb.64:                               ; %L2832.preheader
	add	x14, x9, x13, lsl #3
	sub	x14, x14, #8
	lsl	x15, x8, #3
	add	x16, x12, #4
	movi	d0, #0000000000000000
	mov	x17, x11
	movi	d1, #0000000000000000
LBB0_65:                                ; %L2832
                                        ; =>This Inner Loop Header: Depth=1
	ldp	s2, s3, [x16, #-4]
	ld2	{ v4.2s, v5.2s }, [x14], x15
	fmla	v1.2s, v4.2s, v2.s[0]
	fmls	v1.2s, v5.2s, v3.s[0]
	fmla	v0.2s, v4.2s, v3.s[0]
	fmla	v0.2s, v5.2s, v2.s[0]
	add	x16, x16, #8
	subs	x17, x17, #1
	b.ne	LBB0_65
	b	LBB0_67
LBB0_66:
	movi	d0, #0000000000000000
	movi	d1, #0000000000000000
LBB0_67:                                ; %L2870
	ldp	s5, s4, [x3]
	lsl	x14, x13, #3
	fcmp	s5, #0.0
	b.ne	LBB0_69
; %bb.68:                               ; %L2870
	movi	v2.2s, #128, lsl #24
	fcmp	s4, #0.0
	movi	v3.2s, #128, lsl #24
	b.eq	LBB0_70
LBB0_69:                                ; %L2883
	add	x15, x10, x14
	sub	x15, x15, #8
	ld2	{ v6.2s, v7.2s }, [x15]
	fmul	v2.2s, v6.2s, v5.s[0]
	fmls	v2.2s, v7.2s, v4.s[0]
	fmul	v3.2s, v7.2s, v5.s[0]
	fmla	v3.2s, v6.2s, v4.s[0]
LBB0_70:                                ; %L2902
	ldr	d4, [x0]
	fmls	v2.2s, v0.2s, v4.s[1]
	fmla	v2.2s, v1.2s, v4.s[0]
	fmla	v3.2s, v1.2s, v4.s[1]
	fmla	v3.2s, v0.2s, v4.s[0]
	add	x14, x10, x14
	sub	x14, x14, #8
	st2	{ v2.2s, v3.2s }, [x14]
	add	x13, x13, #2
LBB0_71:                                ; %L2925
	cmp	x13, x5
	b.gt	LBB0_133
; %bb.72:                               ; %L2930
	cmp	x6, #1
	b.lt	LBB0_75
; %bb.73:                               ; %L2948.preheader
	add	x9, x9, x13, lsl #3
	sub	x9, x9, #8
	lsl	x8, x8, #3
	add	x12, x12, #4
	movi	d0, #0000000000000000
	movi	d1, #0000000000000000
LBB0_74:                                ; %L2948
                                        ; =>This Inner Loop Header: Depth=1
	ldp	s2, s3, [x12, #-4]
	ldr	d4, [x9]
	fmla	v1.2s, v2.2s, v4.2s
	fmls	v1.2s, v3.2s, v4.s[1]
	fmla	v0.2s, v3.2s, v4.2s
	fmla	v0.2s, v2.2s, v4.s[1]
	add	x9, x9, x8
	add	x12, x12, #8
	subs	x11, x11, #1
	b.ne	LBB0_74
	b	LBB0_76
LBB0_75:
	movi	d0, #0000000000000000
	movi	d1, #0000000000000000
LBB0_76:                                ; %L2986
	ldp	s4, s3, [x3]
	lsl	x8, x13, #3
	fcmp	s4, #0.0
	b.ne	LBB0_78
; %bb.77:                               ; %L2986
	movi	v2.2s, #128, lsl #24
	fcmp	s3, #0.0
	movi	v5.2s, #128, lsl #24
	b.eq	LBB0_79
LBB0_78:                                ; %L2999
	add	x9, x10, x8
	ldur	d6, [x9, #-8]
	fmul	v2.2s, v6.2s, v4.2s
	fmls	v2.2s, v3.2s, v6.s[1]
	fmul	v5.2s, v4.2s, v6.s[1]
	fmla	v5.2s, v6.2s, v3.2s
LBB0_79:                                ; %L3018
	ldr	d3, [x0]
	fmls	v2.2s, v0.2s, v3.s[1]
	fmla	v2.2s, v1.2s, v3.2s
	fmla	v5.2s, v1.2s, v3.s[1]
	fmla	v5.2s, v0.2s, v3.2s
	zip1	v0.2s, v2.2s, v5.2s
	add	x8, x10, x8
	stur	d0, [x8, #-8]
	b	LBB0_133
LBB0_80:                                ; %L44.preheader.preheader
	mov	x11, #0                         ; =0x0
	movi	v0.2d, #0000000000000000
LBB0_81:                                ; %L44.preheader
                                        ; =>This Inner Loop Header: Depth=1
	add	x14, x10, x11, lsl #3
	stp	q0, q0, [x14, #480]
	stp	q0, q0, [x14, #448]
	stp	q0, q0, [x14, #416]
	stp	q0, q0, [x14, #384]
	stp	q0, q0, [x14, #352]
	stp	q0, q0, [x14, #320]
	stp	q0, q0, [x14, #288]
	stp	q0, q0, [x14, #256]
	stp	q0, q0, [x14, #224]
	stp	q0, q0, [x14, #192]
	stp	q0, q0, [x14, #160]
	stp	q0, q0, [x14, #128]
	stp	q0, q0, [x14, #96]
	stp	q0, q0, [x14, #64]
	stp	q0, q0, [x14, #32]
	add	x13, x11, #64
	add	x15, x11, #128
	stp	q0, q0, [x14]
	mov	x11, x13
	cmp	x15, x5
	b.le	LBB0_81
; %bb.82:                               ; %L72.preheader.loopexit
	add	x11, x13, #1
LBB0_83:                                ; %L72.preheader
	add	x13, x11, #15
	cmp	x13, x5
	b.le	LBB0_85
; %bb.84:
	mov	x13, x11
	b	LBB0_87
LBB0_85:                                ; %L77.lr.ph
	add	x13, x10, x11, lsl #3
	sub	x14, x13, #8
	movi	v0.2d, #0000000000000000
LBB0_86:                                ; %L77
                                        ; =>This Inner Loop Header: Depth=1
	stp	q0, q0, [x14, #96]
	stp	q0, q0, [x14, #64]
	stp	q0, q0, [x14, #32]
	add	x13, x11, #16
	add	x15, x11, #31
	stp	q0, q0, [x14], #128
	mov	x11, x13
	cmp	x15, x5
	b.le	LBB0_86
LBB0_87:                                ; %L90
	add	x11, x5, #1
	sub	x14, x11, x13
	cmp	x14, #8
	b.ge	LBB0_98
; %bb.88:                               ; %L106
	cmp	x14, #4
	b.ge	LBB0_99
LBB0_89:                                ; %L123
	cmp	x14, #2
	b.lt	LBB0_91
LBB0_90:                                ; %L128
	add	x14, x10, x13, lsl #3
	stp	xzr, xzr, [x14, #-8]
	add	x13, x13, #2
LBB0_91:                                ; %L140
	mov	x14, #9223372036854775806       ; =0x7ffffffffffffffe
	sub	x15, x5, x13
	cmp	x15, x14
	b.hi	LBB0_93
; %bb.92:                               ; %L145
	add	x13, x10, x13, lsl #3
	stur	xzr, [x13, #-8]
LBB0_93:                                ; %L152
	lsl	x13, x8, #3
	cmp	x6, #4
	b.ge	LBB0_100
; %bb.94:
	mov	w20, #1                         ; =0x1
LBB0_95:                                ; %L793.preheader
	cmp	x20, x6
	b.le	LBB0_111
LBB0_96:                                ; %L1354.preheader
	cmp	x5, #64
	b.ge	LBB0_120
; %bb.97:
	mov	w9, #1                          ; =0x1
	b	LBB0_123
LBB0_98:                                ; %L94
	add	x14, x10, x13, lsl #3
	movi	v0.2d, #0000000000000000
	stur	q0, [x14, #40]
	stur	q0, [x14, #24]
	stur	q0, [x14, #8]
	stur	q0, [x14, #-8]
	sub	x14, x5, x13
	add	x13, x13, #8
	sub	x14, x14, #7
	cmp	x14, #4
	b.lt	LBB0_89
LBB0_99:                                ; %L111
	add	x14, x10, x13, lsl #3
	movi	v0.2d, #0000000000000000
	stur	q0, [x14, #8]
	stur	q0, [x14, #-8]
	sub	x14, x5, x13
	add	x13, x13, #4
	sub	x14, x14, #3
	cmp	x14, #2
	b.lt	LBB0_91
	b	LBB0_90
LBB0_100:                               ; %L158.lr.ph
	add	x17, x8, x8, lsl #1
	sub	x14, x10, #8
	lsl	x15, x8, #5
	add	x16, x9, #4
	mov	x1, #2305843009213693951        ; =0x1fffffffffffffff
	add	x17, x17, x1
	lsl	x1, x8, #2
	neg	x2, x13
	mov	w19, #1                         ; =0x1
	add	x3, sp, #1264
	add	x4, sp, #1008
	mov	x7, x9
	b	LBB0_102
LBB0_101:                               ; %L791
                                        ;   in Loop: Header=BB0_102 Depth=1
	add	x20, x19, #4
	add	x21, x19, #7
	add	x7, x7, x15
	add	x17, x17, x1
	mov	x19, x20
	cmp	x21, x6
	b.gt	LBB0_95
LBB0_102:                               ; %L158
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_105 Depth 2
                                        ;       Child Loop BB0_106 Depth 3
                                        ;     Child Loop BB0_110 Depth 2
	add	x20, x12, x19, lsl #3
	sub	x21, x20, #8
	ld1r	{ v0.4s }, [x21]
	str	q0, [sp, #1312]
	str	q0, [sp, #1296]
	str	q0, [sp, #1280]
	str	q0, [sp, #1264]
	mov	x21, x20
	ld1r	{ v0.4s }, [x21], #4
	str	q0, [sp, #1376]
	str	q0, [sp, #1360]
	str	q0, [sp, #1344]
	str	q0, [sp, #1328]
	add	x22, x20, #8
	ld1r	{ v0.4s }, [x22]
	str	q0, [sp, #1440]
	str	q0, [sp, #1424]
	str	q0, [sp, #1408]
	str	q0, [sp, #1392]
	add	x22, x20, #16
	ld1r	{ v0.4s }, [x22]
	str	q0, [sp, #1504]
	str	q0, [sp, #1488]
	str	q0, [sp, #1472]
	str	q0, [sp, #1456]
	sub	x22, x20, #4
	ld1r	{ v0.4s }, [x22]
	str	q0, [sp, #1056]
	str	q0, [sp, #1040]
	stp	q0, q0, [sp, #1008]
	ld1r	{ v0.4s }, [x21]
	str	q0, [sp, #1120]
	str	q0, [sp, #1104]
	str	q0, [sp, #1088]
	str	q0, [sp, #1072]
	add	x22, x20, #12
	ld1r	{ v0.4s }, [x22]
	str	q0, [sp, #1184]
	str	q0, [sp, #1168]
	add	x22, x20, #20
	ld1r	{ v1.4s }, [x22]
	str	q0, [sp, #1152]
	str	q0, [sp, #1136]
	str	q1, [sp, #1248]
	str	q1, [sp, #1232]
	str	q1, [sp, #1216]
	str	q1, [sp, #1200]
	cmp	x5, #16
	b.ge	LBB0_104
; %bb.103:                              ;   in Loop: Header=BB0_102 Depth=1
	mov	w24, #1                         ; =0x1
	b	LBB0_108
LBB0_104:                               ; %L213.lr.ph
                                        ;   in Loop: Header=BB0_102 Depth=1
	mov	x22, x7
	mov	w23, #1                         ; =0x1
LBB0_105:                               ; %L213
                                        ;   Parent Loop BB0_102 Depth=1
                                        ; =>  This Loop Header: Depth=2
                                        ;       Child Loop BB0_106 Depth 3
	mov	x25, #0                         ; =0x0
	add	x24, x14, x23, lsl #3
	mov	x26, x24
	ld2	{ v0.4s, v1.4s }, [x26], #32
	ld2	{ v2.4s, v3.4s }, [x26]
	add	x26, x24, #64
	ld2	{ v4.4s, v5.4s }, [x26]
	add	x26, x24, #96
	ld2	{ v6.4s, v7.4s }, [x26]
	mov	x27, x22
	mov	v19.16b, v1.16b
	mov	v18.16b, v3.16b
	mov	v17.16b, v5.16b
	mov	v16.16b, v7.16b
	mov	x26, x22
LBB0_106:                               ; %pass40
                                        ;   Parent Loop BB0_102 Depth=1
                                        ;     Parent Loop BB0_105 Depth=2
                                        ; =>    This Inner Loop Header: Depth=3
	ld2	{ v20.4s, v21.4s }, [x26], x13
	add	x28, x27, #32
	ld2	{ v22.4s, v23.4s }, [x28]
	add	x28, x27, #64
	ld2	{ v24.4s, v25.4s }, [x28]
	add	x27, x27, #96
	ld2	{ v26.4s, v27.4s }, [x27]
	add	x27, x3, x25
	add	x28, x4, x25
	ldp	q29, q28, [x27, #32]
	ldp	q31, q30, [x27]
	fmla	v0.4s, v31.4s, v20.4s
	fmla	v2.4s, v30.4s, v22.4s
	fmla	v4.4s, v29.4s, v24.4s
	fmla	v6.4s, v28.4s, v26.4s
	ldp	q8, q9, [x28, #32]
	ldp	q11, q10, [x28]
	fmls	v0.4s, v11.4s, v21.4s
	fmls	v6.4s, v9.4s, v27.4s
	fmls	v4.4s, v8.4s, v25.4s
	fmls	v2.4s, v10.4s, v23.4s
	fmla	v19.4s, v11.4s, v20.4s
	fmla	v18.4s, v10.4s, v22.4s
	fmla	v17.4s, v8.4s, v24.4s
	fmla	v16.4s, v9.4s, v26.4s
	fmla	v19.4s, v31.4s, v21.4s
	fmla	v16.4s, v28.4s, v27.4s
	fmla	v17.4s, v29.4s, v25.4s
	fmla	v18.4s, v30.4s, v23.4s
	add	x25, x25, #64
	mov	x27, x26
	cmp	x25, #256
	b.ne	LBB0_106
; %bb.107:                              ; %L266
                                        ;   in Loop: Header=BB0_105 Depth=2
	mov	v1.16b, v19.16b
	mov	x25, x24
	st2	{ v0.4s, v1.4s }, [x25], #32
	mov	v3.16b, v18.16b
	st2	{ v2.4s, v3.4s }, [x25]
	mov	v5.16b, v17.16b
	add	x25, x24, #64
	st2	{ v4.4s, v5.4s }, [x25]
	mov	v7.16b, v16.16b
	add	x24, x24, #96
	st2	{ v6.4s, v7.4s }, [x24]
	add	x24, x23, #16
	add	x25, x23, #31
	add	x22, x22, #128
	mov	x23, x24
	cmp	x25, x5
	b.le	LBB0_105
LBB0_108:                               ; %L278.preheader
                                        ;   in Loop: Header=BB0_102 Depth=1
	cmp	x24, x5
	b.gt	LBB0_101
; %bb.109:                              ; %L787.preheader
                                        ;   in Loop: Header=BB0_102 Depth=1
	add	x22, x14, x24, lsl #3
	add	x23, x24, x17
	add	x23, x16, x23, lsl #3
LBB0_110:                               ; %L787
                                        ;   Parent Loop BB0_102 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	add	x25, x23, x2
	add	x26, x25, x2
	ldp	s1, s0, [x25, #-4]
	ldp	s3, s2, [x23, #-4]
	ldp	s4, s5, [x20, #16]
	ldp	s6, s7, [x20, #8]
	ldp	s18, s16, [x26, #-4]
	ldp	s23, s17, [x20, #-4]
	ldr	s19, [x21]
	add	x25, x26, x2
	ldp	s21, s20, [x25, #-4]
	ldur	s22, [x20, #-8]
	ldp	s25, s24, [x22]
	fmadd	s24, s21, s23, s24
	fmadd	s24, s20, s22, s24
	fmadd	s24, s18, s19, s24
	fmadd	s24, s16, s17, s24
	fmadd	s24, s1, s7, s24
	fmadd	s24, s0, s6, s24
	fmadd	s24, s3, s5, s24
	fmadd	s24, s2, s4, s24
	fmadd	s21, s21, s22, s25
	fmsub	s20, s20, s23, s21
	fmadd	s17, s18, s17, s20
	fmsub	s16, s16, s19, s17
	fmadd	s1, s1, s6, s16
	fmsub	s0, s0, s7, s1
	fmadd	s0, s3, s4, s0
	fmsub	s0, s2, s5, s0
	str	s0, [x22]
	str	s24, [x22, #4]
	add	x24, x24, #1
	add	x22, x22, #8
	add	x23, x23, #8
	cmp	x24, x5
	b.le	LBB0_110
	b	LBB0_101
LBB0_111:                               ; %L796.lr.ph
	sub	x14, x20, #1
	mul	x8, x8, x14
	add	x8, x9, x8, lsl #3
	sub	x9, x10, #8
	b	LBB0_113
LBB0_112:                               ; %L1351
                                        ;   in Loop: Header=BB0_113 Depth=1
	add	x20, x20, #1
	add	x8, x8, x13
	cmp	x20, x6
	b.gt	LBB0_96
LBB0_113:                               ; %L796
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_116 Depth 2
                                        ;     Child Loop BB0_119 Depth 2
	add	x14, x12, x20, lsl #3
	cmp	x5, #16
	b.ge	LBB0_115
; %bb.114:                              ;   in Loop: Header=BB0_113 Depth=1
	mov	w15, #1                         ; =0x1
	cmp	x15, x5
	b.gt	LBB0_112
	b	LBB0_118
LBB0_115:                               ; %L811.lr.ph
                                        ;   in Loop: Header=BB0_113 Depth=1
	ldp	s0, s1, [x14, #-8]
	mov	x15, x10
	mov	x17, x8
	mov	w16, #16                        ; =0x10
LBB0_116:                               ; %L811
                                        ;   Parent Loop BB0_113 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	mov	x1, x15
	ld2	{ v4.4s, v5.4s }, [x1], #32
	ld2	{ v2.4s, v3.4s }, [x1]
	add	x2, x15, #64
	ld2	{ v6.4s, v7.4s }, [x2]
	add	x3, x15, #96
	ld2	{ v16.4s, v17.4s }, [x3]
	mov	x4, x17
	ld2	{ v18.4s, v19.4s }, [x4], #32
	ld2	{ v20.4s, v21.4s }, [x4]
	add	x4, x17, #64
	ld2	{ v22.4s, v23.4s }, [x4]
	add	x4, x17, #96
	ld2	{ v24.4s, v25.4s }, [x4]
	fmla	v4.4s, v18.4s, v0.s[0]
	fmla	v2.4s, v20.4s, v0.s[0]
	fmla	v6.4s, v22.4s, v0.s[0]
	fmla	v16.4s, v24.4s, v0.s[0]
	fmls	v16.4s, v25.4s, v1.s[0]
	fmls	v6.4s, v23.4s, v1.s[0]
	fmls	v2.4s, v21.4s, v1.s[0]
	fmls	v4.4s, v19.4s, v1.s[0]
	fmla	v5.4s, v18.4s, v1.s[0]
	fmla	v5.4s, v19.4s, v0.s[0]
	st2	{ v4.4s, v5.4s }, [x15]
	fmla	v3.4s, v20.4s, v1.s[0]
	fmla	v3.4s, v21.4s, v0.s[0]
	st2	{ v2.4s, v3.4s }, [x1]
	fmla	v7.4s, v22.4s, v1.s[0]
	fmla	v7.4s, v23.4s, v0.s[0]
	st2	{ v6.4s, v7.4s }, [x2]
	fmla	v17.4s, v24.4s, v1.s[0]
	fmla	v17.4s, v25.4s, v0.s[0]
	st2	{ v16.4s, v17.4s }, [x3]
	add	x16, x16, #16
	add	x17, x17, #128
	add	x15, x15, #128
	cmp	x16, x5
	b.le	LBB0_116
; %bb.117:                              ; %L852.preheader.loopexit
                                        ;   in Loop: Header=BB0_113 Depth=1
	sub	x15, x16, #15
	cmp	x15, x5
	b.gt	LBB0_112
LBB0_118:                               ; %L1345.lr.ph
                                        ;   in Loop: Header=BB0_113 Depth=1
	lsl	x16, x15, #3
LBB0_119:                               ; %L1345
                                        ;   Parent Loop BB0_113 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	add	x17, x9, x16
	add	x1, x8, x16
	ldp	s0, s1, [x1, #-8]
	ldp	s2, s3, [x14, #-8]
	ldp	s5, s4, [x17]
	fmadd	s5, s0, s2, s5
	fmsub	s5, s1, s3, s5
	fmadd	s0, s0, s3, s4
	fmadd	s0, s1, s2, s0
	stp	s5, s0, [x17]
	add	x15, x15, #1
	add	x16, x16, #8
	cmp	x15, x5
	b.le	LBB0_119
	b	LBB0_112
LBB0_120:                               ; %L1360.preheader.lr.ph
	add	x9, x10, #256
	mov	w8, #64                         ; =0x40
LBB0_121:                               ; %L1360.preheader
                                        ; =>This Inner Loop Header: Depth=1
	sub	x14, x9, #256
	ld2	{ v4.4s, v5.4s }, [x14]
	sub	x15, x9, #224
	ld2	{ v16.4s, v17.4s }, [x15]
	sub	x13, x9, #192
	ld2	{ v18.4s, v19.4s }, [x13]
	sub	x12, x9, #160
	ld2	{ v20.4s, v21.4s }, [x12]
	ldr	d0, [x0]
	dup	v1.4s, v0.s[1]
	fneg	v1.4s, v1.4s
	fmul	v22.4s, v5.4s, v1.4s
	fmul	v24.4s, v17.4s, v1.4s
	fmul	v6.4s, v19.4s, v1.4s
	fmul	v2.4s, v21.4s, v1.4s
	fmla	v2.4s, v20.4s, v0.s[0]
	fmul	v3.4s, v20.4s, v0.s[1]
	fmla	v6.4s, v18.4s, v0.s[0]
	fmul	v7.4s, v18.4s, v0.s[1]
	fmla	v24.4s, v16.4s, v0.s[0]
	fmul	v25.4s, v16.4s, v0.s[1]
	fmla	v22.4s, v4.4s, v0.s[0]
	fmul	v23.4s, v4.4s, v0.s[1]
	sub	x16, x9, #128
	ld2	{ v26.4s, v27.4s }, [x16]
	fmla	v3.4s, v21.4s, v0.s[0]
	sub	x17, x9, #96
	ld2	{ v20.4s, v21.4s }, [x17]
	fmla	v7.4s, v19.4s, v0.s[0]
	sub	x1, x9, #64
	ld2	{ v18.4s, v19.4s }, [x1]
	fmla	v25.4s, v17.4s, v0.s[0]
	sub	x2, x9, #32
	ld2	{ v16.4s, v17.4s }, [x2]
	fmla	v23.4s, v5.4s, v0.s[0]
	fmul	v4.4s, v27.4s, v1.4s
	fmul	v28.4s, v21.4s, v1.4s
	st2	{ v22.4s, v23.4s }, [x14]
	fmul	v22.4s, v19.4s, v1.4s
	fmul	v30.4s, v17.4s, v1.4s
	st2	{ v24.4s, v25.4s }, [x15]
	fmla	v30.4s, v16.4s, v0.s[0]
	fmla	v22.4s, v18.4s, v0.s[0]
	st2	{ v6.4s, v7.4s }, [x13]
	fmla	v28.4s, v20.4s, v0.s[0]
	fmla	v4.4s, v26.4s, v0.s[0]
	st2	{ v2.4s, v3.4s }, [x12]
	fmul	v5.4s, v26.4s, v0.s[1]
	fmla	v5.4s, v27.4s, v0.s[0]
	st2	{ v4.4s, v5.4s }, [x16]
	fmul	v29.4s, v20.4s, v0.s[1]
	fmla	v29.4s, v21.4s, v0.s[0]
	st2	{ v28.4s, v29.4s }, [x17]
	fmul	v23.4s, v18.4s, v0.s[1]
	fmla	v23.4s, v19.4s, v0.s[0]
	st2	{ v22.4s, v23.4s }, [x1]
	fmul	v31.4s, v16.4s, v0.s[1]
	fmla	v31.4s, v17.4s, v0.s[0]
	st2	{ v30.4s, v31.4s }, [x2]
	mov	x12, x9
	ld2	{ v6.4s, v7.4s }, [x12], #32
	add	x14, x9, #64
	ld2	{ v4.4s, v5.4s }, [x14]
	add	x13, x9, #96
	ld2	{ v16.4s, v17.4s }, [x13]
	ld2	{ v2.4s, v3.4s }, [x12]
	fmul	v18.4s, v7.4s, v1.4s
	fmla	v18.4s, v6.4s, v0.s[0]
	fmul	v20.4s, v5.4s, v1.4s
	add	x16, x9, #128
	ld2	{ v22.4s, v23.4s }, [x16]
	fmul	v24.4s, v17.4s, v1.4s
	fmul	v19.4s, v6.4s, v0.s[1]
	fmla	v19.4s, v7.4s, v0.s[0]
	st2	{ v18.4s, v19.4s }, [x9]
	add	x17, x9, #160
	ld2	{ v6.4s, v7.4s }, [x17]
	fmla	v24.4s, v16.4s, v0.s[0]
	add	x1, x9, #192
	ld2	{ v18.4s, v19.4s }, [x1]
	fmul	v25.4s, v16.4s, v0.s[1]
	add	x15, x9, #224
	ld2	{ v26.4s, v27.4s }, [x15]
	fmla	v25.4s, v17.4s, v0.s[0]
	fmla	v20.4s, v4.4s, v0.s[0]
	fmul	v21.4s, v4.4s, v0.s[1]
	fmul	v16.4s, v23.4s, v1.4s
	fmul	v28.4s, v7.4s, v1.4s
	fmul	v30.4s, v19.4s, v1.4s
	fmla	v21.4s, v5.4s, v0.s[0]
	fmla	v30.4s, v18.4s, v0.s[0]
	fmul	v31.4s, v18.4s, v0.s[1]
	st2	{ v20.4s, v21.4s }, [x14]
	fmla	v28.4s, v6.4s, v0.s[0]
	fmla	v16.4s, v22.4s, v0.s[0]
	st2	{ v24.4s, v25.4s }, [x13]
	fmul	v17.4s, v22.4s, v0.s[1]
	fmla	v17.4s, v23.4s, v0.s[0]
	st2	{ v16.4s, v17.4s }, [x16]
	fmul	v29.4s, v6.4s, v0.s[1]
	fmla	v29.4s, v7.4s, v0.s[0]
	st2	{ v28.4s, v29.4s }, [x17]
	fmla	v31.4s, v19.4s, v0.s[0]
	st2	{ v30.4s, v31.4s }, [x1]
	fmul	v4.4s, v3.4s, v1.4s
	fmla	v4.4s, v2.4s, v0.s[0]
	fmul	v5.4s, v2.4s, v0.s[1]
	fmul	v6.4s, v27.4s, v1.4s
	add	x8, x8, #64
	add	x9, x9, #512
	fmla	v5.4s, v3.4s, v0.s[0]
	fmla	v6.4s, v26.4s, v0.s[0]
	fmul	v7.4s, v26.4s, v0.s[1]
	st2	{ v4.4s, v5.4s }, [x12]
	fmla	v7.4s, v27.4s, v0.s[0]
	st2	{ v6.4s, v7.4s }, [x15]
	cmp	x8, x5
	b.le	LBB0_121
; %bb.122:                              ; %L1406.preheader.loopexit
	sub	x9, x8, #63
LBB0_123:                               ; %L1406.preheader
	add	x8, x9, #15
	cmp	x8, x5
	b.le	LBB0_125
; %bb.124:
	mov	x8, x9
	b	LBB0_127
LBB0_125:                               ; %L1411.lr.ph
	ldr	d0, [x0]
	dup	v1.4s, v0.s[1]
	fneg	v1.4s, v1.4s
	add	x8, x10, x9, lsl #3
	sub	x12, x8, #8
LBB0_126:                               ; %L1411
                                        ; =>This Inner Loop Header: Depth=1
	mov	x8, x12
	ld2	{ v2.4s, v3.4s }, [x8], #32
	ld2	{ v4.4s, v5.4s }, [x8]
	add	x13, x12, #64
	ld2	{ v6.4s, v7.4s }, [x13]
	add	x14, x12, #96
	ld2	{ v16.4s, v17.4s }, [x14]
	fmul	v18.4s, v3.4s, v1.4s
	fmul	v20.4s, v5.4s, v1.4s
	fmul	v22.4s, v7.4s, v1.4s
	fmul	v24.4s, v17.4s, v1.4s
	fmla	v24.4s, v16.4s, v0.s[0]
	fmla	v22.4s, v6.4s, v0.s[0]
	fmla	v20.4s, v4.4s, v0.s[0]
	fmla	v18.4s, v2.4s, v0.s[0]
	fmul	v19.4s, v2.4s, v0.s[1]
	fmla	v19.4s, v3.4s, v0.s[0]
	st2	{ v18.4s, v19.4s }, [x12]
	fmul	v21.4s, v4.4s, v0.s[1]
	fmla	v21.4s, v5.4s, v0.s[0]
	st2	{ v20.4s, v21.4s }, [x8]
	fmul	v23.4s, v6.4s, v0.s[1]
	fmla	v23.4s, v7.4s, v0.s[0]
	st2	{ v22.4s, v23.4s }, [x13]
	fmul	v25.4s, v16.4s, v0.s[1]
	fmla	v25.4s, v17.4s, v0.s[0]
	st2	{ v24.4s, v25.4s }, [x14]
	add	x8, x9, #16
	add	x13, x9, #31
	add	x12, x12, #128
	mov	x9, x8
	cmp	x13, x5
	b.le	LBB0_126
LBB0_127:                               ; %L1442
	sub	x9, x11, x8
	cmp	x9, #8
	b.ge	LBB0_134
; %bb.128:                              ; %L1476
	cmp	x9, #4
	b.ge	LBB0_135
LBB0_129:                               ; %L1511
	cmp	x9, #2
	b.lt	LBB0_131
LBB0_130:                               ; %L1516
	add	x9, x10, x8, lsl #3
	sub	x9, x9, #8
	ld2	{ v0.2s, v1.2s }, [x9]
	ldr	d2, [x0]
	dup	v3.2s, v2.s[1]
	fneg	v3.2s, v3.2s
	fmul	v3.2s, v1.2s, v3.2s
	fmla	v3.2s, v0.2s, v2.s[0]
	fmul	v4.2s, v0.2s, v2.s[1]
	fmla	v4.2s, v1.2s, v2.s[0]
	st2	{ v3.2s, v4.2s }, [x9]
	add	x8, x8, #2
LBB0_131:                               ; %L1546
	mov	x9, #9223372036854775806        ; =0x7ffffffffffffffe
	sub	x11, x5, x8
	cmp	x11, x9
	b.hi	LBB0_133
; %bb.132:                              ; %L2035
	add	x8, x10, x8, lsl #3
	ldr	s0, [x0, #4]
	fneg	s1, s0
	ldr	d2, [x0]
	ldur	d3, [x8, #-8]
	mov	v0.s[1], v1.s[0]
	fmul	v0.2s, v3.2s, v0.2s
	rev64	v0.2s, v0.2s
	fmla	v0.2s, v3.2s, v2.s[0]
	stur	d0, [x8, #-8]
LBB0_133:                               ; %L3048
	add	sp, sp, #1520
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
LBB0_134:                               ; %L1446
	add	x9, x10, x8, lsl #3
	sub	x11, x9, #8
	ld2	{ v0.4s, v1.4s }, [x11]
	add	x9, x9, #24
	ld2	{ v2.4s, v3.4s }, [x9]
	ldr	d4, [x0]
	dup	v5.4s, v4.s[1]
	fneg	v5.4s, v5.4s
	fmul	v6.4s, v1.4s, v5.4s
	fmul	v16.4s, v3.4s, v5.4s
	fmla	v16.4s, v2.4s, v4.s[0]
	fmla	v6.4s, v0.4s, v4.s[0]
	fmul	v7.4s, v0.4s, v4.s[1]
	fmla	v7.4s, v1.4s, v4.s[0]
	st2	{ v6.4s, v7.4s }, [x11]
	fmul	v17.4s, v2.4s, v4.s[1]
	fmla	v17.4s, v3.4s, v4.s[0]
	st2	{ v16.4s, v17.4s }, [x9]
	sub	x9, x5, x8
	add	x8, x8, #8
	sub	x9, x9, #7
	cmp	x9, #4
	b.lt	LBB0_129
LBB0_135:                               ; %L1481
	add	x9, x10, x8, lsl #3
	sub	x9, x9, #8
	ld2	{ v0.4s, v1.4s }, [x9]
	ldr	d2, [x0]
	dup	v3.4s, v2.s[1]
	fneg	v3.4s, v3.4s
	fmul	v3.4s, v1.4s, v3.4s
	fmla	v3.4s, v0.4s, v2.s[0]
	fmul	v4.4s, v0.4s, v2.s[1]
	fmla	v4.4s, v1.4s, v2.s[0]
	st2	{ v3.4s, v4.4s }, [x9]
	sub	x9, x5, x8
	add	x8, x8, #4
	sub	x9, x9, #3
	cmp	x9, #2
	b.lt	LBB0_131
	b	LBB0_130
LBB0_136:                               ; %L4
Lloh0:
	adrp	x0, "l_jl_sym#gemv!#12830.jit"@PAGE
Lloh1:
	add	x0, x0, "l_jl_sym#gemv!#12830.jit"@PAGEOFF
	mov	x1, x5
	bl	_j_throw_vectorized_length_12829
LBB0_137:                               ; %L9
Lloh2:
	adrp	x0, "l_jl_sym#gemv!#12830.jit"@PAGE
Lloh3:
	add	x0, x0, "l_jl_sym#gemv!#12830.jit"@PAGEOFF
	mov	x1, x6
	bl	_j_throw_vectorized_length_12829
	.loh AdrpAdd	Lloh0, Lloh1
	.loh AdrpAdd	Lloh2, Lloh3
                                        ; -- End function
.set "l_jl_sym#gemv!#12830.jit", 4379089112
.set "l_+Core.Tuple#12704.jit", 4575974864
.set "l_+Core.Tuple#12590.jit", 4575981072
.subsections_via_symbols
