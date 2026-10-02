	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	"_julia_gemv_kernel!_11339"     ; -- Begin function julia_gemv_kernel!_11339
	.p2align	2
"_julia_gemv_kernel!_11339":            ; @"julia_gemv_kernel!_11339"
; Function Signature: gemv_kernel!(InnerBLAS.Vectorized{16, 4}, InnerBLAS.UnitStride, InnerBLAS.NoTrans, Float32, Array{Base.Complex{Float32}, 2}, Array{Base.Complex{Float32}, 1}, Float32, Array{Base.Complex{Float32}, 1}, Int64, Int64, Nothing)
; %bb.0:                                ; %top
	;DEBUG_VALUE: gemv_kernel!:α <- $s0
	;DEBUG_VALUE: gemv_kernel!:A <- [$x0+0]
	;DEBUG_VALUE: gemv_kernel!:x <- [$x1+0]
	;DEBUG_VALUE: gemv_kernel!:β <- $s1
	;DEBUG_VALUE: gemv_kernel!:y <- [$x2+0]
	;DEBUG_VALUE: gemv_kernel!:y <- [$x2+0]
	;DEBUG_VALUE: gemv_kernel!:m <- $x3
	;DEBUG_VALUE: gemv_kernel!:m <- $x3
	;DEBUG_VALUE: gemv_kernel!:n <- $x4
	;DEBUG_VALUE: gemv_kernel!:n <- $x4
	;DEBUG_VALUE: gemv_kernel!:β <- $s1
	;DEBUG_VALUE: gemv_kernel!:x <- [$x1+0]
	;DEBUG_VALUE: gemv_kernel!:A <- [$x0+0]
	;DEBUG_VALUE: gemv_kernel!:α <- $s0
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
	sub	sp, sp, #1280
	str	xzr, [sp]
	mov	x8, #4611686018427387904        ; =0x4000000000000000
	cmp	x3, x8
	b.ge	LBB0_132
; %bb.1:                                ; %L6
	;DEBUG_VALUE: gemv_kernel!:β <- $s1
	;DEBUG_VALUE: gemv_kernel!:α <- $s0
	cmp	x4, x8
	b.ge	LBB0_133
; %bb.2:                                ; %L11
	fmov	s10, s1
	;DEBUG_VALUE: gemv_kernel!:β <- $s10
	fmov	s12, s0
	;DEBUG_VALUE: gemv_kernel!:α <- $s12
	ldr	x11, [x0]
	ldr	x10, [x0, #16]
	mul	x8, x3, x4
	lsl	x12, x8, #3
	ldr	x9, [x1]
	ldr	x8, [x2]
	cmp	x12, #256, lsl #12              ; =1048576
	b.lt	LBB0_6
; %bb.3:                                ; %L11
	fcmp	s10, #0.0
	b.ne	LBB0_6
; %bb.4:                                ; %L25
	cmp	x3, #64
	b.ge	LBB0_44
; %bb.5:
	mov	w12, #1                         ; =0x1
	b	LBB0_47
LBB0_6:                                 ; %L1784
	cmp	x3, #64
	b.ge	LBB0_16
; %bb.7:
	mov	w2, #1                          ; =0x1
LBB0_8:                                 ; %L2004.preheader
	add	x13, x2, #31
	bic	x12, x4, x4, asr #63
	cmp	x13, x3
	b.le	LBB0_26
; %bb.9:
	mov	x17, x2
LBB0_10:                                ; %L2161.preheader
	add	x13, x17, #15
	cmp	x13, x3
	b.le	LBB0_35
; %bb.11:
	mov	x13, x17
LBB0_12:                                ; %L2264
	add	x14, x13, #7
	cmp	x14, x3
	b.gt	LBB0_104
; %bb.13:                               ; %L2268
	cmp	x4, #1
	b.lt	LBB0_99
; %bb.14:                               ; %L2286.preheader
	add	x14, x11, x13, lsl #3
	sub	x14, x14, #8
	lsl	x15, x10, #3
	add	x16, x9, #4
	movi	v0.2d, #0000000000000000
	mov	x17, x12
	movi	v2.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
LBB0_15:                                ; %L2286
                                        ; =>This Inner Loop Header: Depth=1
	ldp	s4, s5, [x16, #-4]
	add	x0, x14, #32
	ld2	{ v6.4s, v7.4s }, [x14], x15
	ld2	{ v16.4s, v17.4s }, [x0]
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
	b.ne	LBB0_15
	b	LBB0_100
LBB0_16:                                ; %L1800.lr.ph
	sub	x12, x8, #8
	add	x13, x9, #4
	add	x14, x11, #256
	lsl	x15, x10, #3
	mov	w1, #1                          ; =0x1
	add	x16, sp, #256
	add	x17, sp, #512
	mov	x0, x8
	stp	q12, q10, [sp]                  ; 32-byte Folded Spill
	b	LBB0_19
LBB0_17:                                ; %pass435.3
                                        ;   in Loop: Header=BB0_19 Depth=1
	ldr	q3, [sp]                        ; 16-byte Folded Reload
	mov	v5.16b, v0.16b
	ldr	q0, [sp, #176]                  ; 16-byte Folded Reload
	fmul	v0.4s, v0.4s, v3.s[0]
	fmul	v1.4s, v31.4s, v3.s[0]
	add	x2, x12, x1, lsl #3
	mov	x5, x2
	st2	{ v0.4s, v1.4s }, [x5], #32
	ldr	q0, [sp, #208]                  ; 16-byte Folded Reload
	fmul	v0.4s, v0.4s, v3.s[0]
	fmul	v1.4s, v10.4s, v3.s[0]
	st2	{ v0.4s, v1.4s }, [x5]
	ldr	q0, [sp, #240]                  ; 16-byte Folded Reload
	fmul	v0.4s, v0.4s, v3.s[0]
	fmul	v1.4s, v8.4s, v3.s[0]
	add	x5, x2, #64
	st2	{ v0.4s, v1.4s }, [x5]
	fmul	v0.4s, v5.4s, v3.s[0]
	fmul	v1.4s, v30.4s, v3.s[0]
	add	x5, x2, #96
	st2	{ v0.4s, v1.4s }, [x5]
	fmul	v0.4s, v2.4s, v3.s[0]
	fmul	v1.4s, v28.4s, v3.s[0]
	add	x5, x2, #128
	st2	{ v0.4s, v1.4s }, [x5]
	fmul	v0.4s, v15.4s, v3.s[0]
	mov	v2.16b, v12.16b
	mov	v12.16b, v3.16b
	fmul	v1.4s, v27.4s, v3.s[0]
	add	x5, x2, #160
	st2	{ v0.4s, v1.4s }, [x5]
	fmul	v0.4s, v14.4s, v3.s[0]
	fmul	v1.4s, v25.4s, v3.s[0]
	add	x5, x2, #192
	st2	{ v0.4s, v1.4s }, [x5]
	fmul	v0.4s, v13.4s, v3.s[0]
	ldr	q3, [sp, #160]                  ; 16-byte Folded Reload
	fmul	v1.4s, v3.4s, v12.s[0]
	add	x5, x2, #224
	st2	{ v0.4s, v1.4s }, [x5]
	fmul	v0.4s, v2.4s, v12.s[0]
	ldr	q2, [sp, #192]                  ; 16-byte Folded Reload
	fmul	v1.4s, v2.4s, v12.s[0]
	add	x5, x2, #256
	st2	{ v0.4s, v1.4s }, [x5]
	fmul	v0.4s, v11.4s, v12.s[0]
	ldr	q2, [sp, #224]                  ; 16-byte Folded Reload
	fmul	v1.4s, v2.4s, v12.s[0]
	add	x5, x2, #288
	st2	{ v0.4s, v1.4s }, [x5]
	fmul	v0.4s, v9.4s, v12.s[0]
	fmul	v1.4s, v4.4s, v12.s[0]
	add	x5, x2, #320
	st2	{ v0.4s, v1.4s }, [x5]
	fmul	v0.4s, v29.4s, v12.s[0]
	fmul	v1.4s, v19.4s, v12.s[0]
	add	x5, x2, #352
	st2	{ v0.4s, v1.4s }, [x5]
	fmul	v0.4s, v17.4s, v12.s[0]
	fmul	v1.4s, v16.4s, v12.s[0]
	add	x5, x2, #384
	st2	{ v0.4s, v1.4s }, [x5]
	fmul	v0.4s, v26.4s, v12.s[0]
	fmul	v1.4s, v7.4s, v12.s[0]
	add	x5, x2, #416
	st2	{ v0.4s, v1.4s }, [x5]
	fmul	v0.4s, v24.4s, v12.s[0]
	fmul	v1.4s, v6.4s, v12.s[0]
	add	x5, x2, #448
	st2	{ v0.4s, v1.4s }, [x5]
	fmul	v0.4s, v23.4s, v12.s[0]
	fmul	v1.4s, v18.4s, v12.s[0]
	add	x2, x2, #480
	st2	{ v0.4s, v1.4s }, [x2]
	ldr	q10, [sp, #16]                  ; 16-byte Folded Reload
LBB0_18:                                ; %L2001
                                        ;   in Loop: Header=BB0_19 Depth=1
	add	x2, x1, #64
	add	x5, x1, #127
	add	x14, x14, #512
	add	x0, x0, #512
	mov	x1, x2
	cmp	x5, x3
	b.gt	LBB0_8
LBB0_19:                                ; %L1800
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_21 Depth 2
                                        ;     Child Loop BB0_25 Depth 2
	movi	v31.2d, #0000000000000000
	cmp	x4, #1
	b.lt	LBB0_22
; %bb.20:                               ; %L1834.preheader
                                        ;   in Loop: Header=BB0_19 Depth=1
	mov	x6, x14
	movi	v10.2d, #0000000000000000
	mov	x2, x13
	movi	v8.2d, #0000000000000000
	mov	x5, x4
	movi	v30.2d, #0000000000000000
	movi	v28.2d, #0000000000000000
	movi	v27.2d, #0000000000000000
	movi	v25.2d, #0000000000000000
	movi	v0.2d, #0000000000000000
	stp	q0, q0, [sp, #144]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #176]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #208]              ; 32-byte Folded Spill
	movi	v19.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	str	q0, [sp, #240]                  ; 16-byte Folded Spill
	movi	v2.2d, #0000000000000000
	movi	v15.2d, #0000000000000000
	movi	v14.2d, #0000000000000000
	movi	v13.2d, #0000000000000000
	movi	v12.2d, #0000000000000000
	movi	v11.2d, #0000000000000000
	movi	v9.2d, #0000000000000000
	movi	v29.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v26.2d, #0000000000000000
	movi	v24.2d, #0000000000000000
	mov	x7, x14
	movi	v23.2d, #0000000000000000
LBB0_21:                                ; %L1834
                                        ;   Parent Loop BB0_19 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	stp	q17, q19, [sp, #48]             ; 32-byte Folded Spill
	stp	q16, q7, [sp, #80]              ; 32-byte Folded Spill
	stp	q6, q18, [sp, #112]             ; 32-byte Folded Spill
	sub	x19, x6, #256
	ld2	{ v4.4s, v5.4s }, [x19]
	sub	x19, x6, #224
	ld2	{ v6.4s, v7.4s }, [x19]
	sub	x19, x6, #192
	ld2	{ v16.4s, v17.4s }, [x19]
	sub	x19, x6, #160
	ld2	{ v18.4s, v19.4s }, [x19]
	ldp	s1, s3, [x2, #-4]
	ldr	q22, [sp, #176]                 ; 16-byte Folded Reload
	fmla	v22.4s, v4.4s, v1.s[0]
	ldr	q21, [sp, #208]                 ; 16-byte Folded Reload
	fmla	v21.4s, v6.4s, v1.s[0]
	ldr	q20, [sp, #240]                 ; 16-byte Folded Reload
	fmla	v20.4s, v16.4s, v1.s[0]
	fmla	v0.4s, v18.4s, v1.s[0]
	fmls	v0.4s, v19.4s, v3.s[0]
	str	q0, [sp, #32]                   ; 16-byte Folded Spill
	fmls	v20.4s, v17.4s, v3.s[0]
	str	q20, [sp, #240]                 ; 16-byte Folded Spill
	fmls	v21.4s, v7.4s, v3.s[0]
	str	q21, [sp, #208]                 ; 16-byte Folded Spill
	fmls	v22.4s, v5.4s, v3.s[0]
	str	q22, [sp, #176]                 ; 16-byte Folded Spill
	fmla	v31.4s, v4.4s, v3.s[0]
	fmla	v10.4s, v6.4s, v3.s[0]
	fmla	v8.4s, v16.4s, v3.s[0]
	fmla	v30.4s, v18.4s, v3.s[0]
	fmla	v30.4s, v19.4s, v1.s[0]
	fmla	v8.4s, v17.4s, v1.s[0]
	sub	x19, x6, #128
	ld2	{ v16.4s, v17.4s }, [x19]
	fmla	v10.4s, v7.4s, v1.s[0]
	sub	x19, x6, #96
	ld2	{ v6.4s, v7.4s }, [x19]
	fmla	v31.4s, v5.4s, v1.s[0]
	sub	x19, x6, #64
	ld2	{ v4.4s, v5.4s }, [x19]
	sub	x19, x6, #32
	ld2	{ v18.4s, v19.4s }, [x19]
	fmla	v2.4s, v16.4s, v1.s[0]
	fmla	v15.4s, v6.4s, v1.s[0]
	fmla	v14.4s, v4.4s, v1.s[0]
	fmla	v13.4s, v18.4s, v1.s[0]
	fmls	v13.4s, v19.4s, v3.s[0]
	fmls	v14.4s, v5.4s, v3.s[0]
	fmls	v15.4s, v7.4s, v3.s[0]
	fmls	v2.4s, v17.4s, v3.s[0]
	fmla	v28.4s, v16.4s, v3.s[0]
	fmla	v27.4s, v6.4s, v3.s[0]
	fmla	v25.4s, v4.4s, v3.s[0]
	ldr	q0, [sp, #160]                  ; 16-byte Folded Reload
	fmla	v0.4s, v18.4s, v3.s[0]
	fmla	v0.4s, v19.4s, v1.s[0]
	str	q0, [sp, #160]                  ; 16-byte Folded Spill
	fmla	v25.4s, v5.4s, v1.s[0]
	ld2	{ v18.4s, v19.4s }, [x7], x15
	fmla	v27.4s, v7.4s, v1.s[0]
	add	x19, x6, #32
	ld2	{ v4.4s, v5.4s }, [x19]
	fmla	v28.4s, v17.4s, v1.s[0]
	add	x19, x6, #64
	ld2	{ v6.4s, v7.4s }, [x19]
	add	x19, x6, #96
	ld2	{ v16.4s, v17.4s }, [x19]
	fmla	v12.4s, v18.4s, v1.s[0]
	fmls	v12.4s, v19.4s, v3.s[0]
	ldr	q0, [sp, #192]                  ; 16-byte Folded Reload
	fmla	v0.4s, v18.4s, v3.s[0]
	fmla	v0.4s, v19.4s, v1.s[0]
	str	q0, [sp, #192]                  ; 16-byte Folded Spill
	ldr	q19, [sp, #64]                  ; 16-byte Folded Reload
	ldr	q18, [sp, #128]                 ; 16-byte Folded Reload
	fmla	v11.4s, v4.4s, v1.s[0]
	fmla	v9.4s, v6.4s, v1.s[0]
	fmla	v29.4s, v16.4s, v1.s[0]
	fmls	v29.4s, v17.4s, v3.s[0]
	fmls	v9.4s, v7.4s, v3.s[0]
	fmls	v11.4s, v5.4s, v3.s[0]
	ldr	q21, [sp, #224]                 ; 16-byte Folded Reload
	fmla	v21.4s, v4.4s, v3.s[0]
	mov	v0.16b, v2.16b
	mov	v2.16b, v15.16b
	mov	v15.16b, v14.16b
	mov	v14.16b, v13.16b
	mov	v13.16b, v12.16b
	mov	v12.16b, v11.16b
	mov	v11.16b, v10.16b
	mov	v10.16b, v9.16b
	mov	v9.16b, v8.16b
	mov	v8.16b, v31.16b
	mov	v31.16b, v30.16b
	mov	v30.16b, v29.16b
	mov	v29.16b, v28.16b
	mov	v28.16b, v27.16b
	mov	v27.16b, v26.16b
	mov	v26.16b, v25.16b
	mov	v25.16b, v24.16b
	mov	v24.16b, v23.16b
	ldr	q20, [sp, #144]                 ; 16-byte Folded Reload
	fmla	v20.4s, v6.4s, v3.s[0]
	fmla	v19.4s, v16.4s, v3.s[0]
	fmla	v19.4s, v17.4s, v1.s[0]
	add	x19, x6, #160
	ld2	{ v16.4s, v17.4s }, [x19]
	fmla	v20.4s, v7.4s, v1.s[0]
	str	q20, [sp, #144]                 ; 16-byte Folded Spill
	mov	v24.16b, v25.16b
	mov	v25.16b, v26.16b
	mov	v26.16b, v27.16b
	mov	v27.16b, v28.16b
	mov	v28.16b, v29.16b
	mov	v29.16b, v30.16b
	mov	v30.16b, v31.16b
	mov	v31.16b, v8.16b
	mov	v8.16b, v9.16b
	mov	v9.16b, v10.16b
	mov	v10.16b, v11.16b
	mov	v11.16b, v12.16b
	mov	v12.16b, v13.16b
	mov	v13.16b, v14.16b
	mov	v14.16b, v15.16b
	mov	v15.16b, v2.16b
	mov	v2.16b, v0.16b
	ldr	q0, [sp, #32]                   ; 16-byte Folded Reload
	add	x19, x6, #224
	ld2	{ v6.4s, v7.4s }, [x19]
	fmla	v21.4s, v5.4s, v1.s[0]
	str	q21, [sp, #224]                 ; 16-byte Folded Spill
	add	x19, x6, #192
	fmla	v23.4s, v6.4s, v1.s[0]
	fmls	v23.4s, v7.4s, v3.s[0]
	fmla	v18.4s, v6.4s, v3.s[0]
	fmla	v18.4s, v7.4s, v1.s[0]
	ldp	q7, q6, [sp, #96]               ; 32-byte Folded Reload
	ld2	{ v4.4s, v5.4s }, [x19]
	fmla	v24.4s, v4.4s, v1.s[0]
	fmls	v24.4s, v5.4s, v3.s[0]
	fmla	v6.4s, v4.4s, v3.s[0]
	fmla	v6.4s, v5.4s, v1.s[0]
	add	x6, x6, #128
	fmla	v26.4s, v16.4s, v1.s[0]
	fmls	v26.4s, v17.4s, v3.s[0]
	fmla	v7.4s, v16.4s, v3.s[0]
	fmla	v7.4s, v17.4s, v1.s[0]
	ldr	q17, [sp, #48]                  ; 16-byte Folded Reload
	ldr	q16, [sp, #80]                  ; 16-byte Folded Reload
	ld2	{ v4.4s, v5.4s }, [x6]
	fmla	v17.4s, v4.4s, v1.s[0]
	fmls	v17.4s, v5.4s, v3.s[0]
	fmla	v16.4s, v4.4s, v3.s[0]
	fmla	v16.4s, v5.4s, v1.s[0]
	add	x2, x2, #8
	mov	x6, x7
	subs	x5, x5, #1
	b.ne	LBB0_21
	b	LBB0_23
LBB0_22:                                ;   in Loop: Header=BB0_19 Depth=1
	movi	v10.2d, #0000000000000000
	movi	v8.2d, #0000000000000000
	movi	v30.2d, #0000000000000000
	movi	v28.2d, #0000000000000000
	movi	v27.2d, #0000000000000000
	movi	v25.2d, #0000000000000000
	movi	v0.2d, #0000000000000000
	stp	q0, q0, [sp, #144]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #176]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #208]              ; 32-byte Folded Spill
	movi	v19.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	str	q0, [sp, #240]                  ; 16-byte Folded Spill
	movi	v2.2d, #0000000000000000
	movi	v15.2d, #0000000000000000
	movi	v14.2d, #0000000000000000
	movi	v13.2d, #0000000000000000
	movi	v12.2d, #0000000000000000
	movi	v11.2d, #0000000000000000
	movi	v9.2d, #0000000000000000
	movi	v29.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v26.2d, #0000000000000000
	movi	v24.2d, #0000000000000000
	movi	v23.2d, #0000000000000000
LBB0_23:                                ; %L1942
                                        ;   in Loop: Header=BB0_19 Depth=1
	stp	q31, q10, [sp, #512]
	stp	q8, q30, [sp, #544]
	stp	q28, q27, [sp, #576]
	ldp	q4, q1, [sp, #144]              ; 32-byte Folded Reload
	stp	q25, q1, [sp, #608]
	ldr	q3, [sp, #192]                  ; 16-byte Folded Reload
	ldr	q1, [sp, #224]                  ; 16-byte Folded Reload
	stp	q3, q1, [sp, #640]
	stp	q4, q19, [sp, #672]
	stp	q16, q7, [sp, #704]
	stp	q6, q18, [sp, #736]
	ldr	q3, [sp, #176]                  ; 16-byte Folded Reload
	ldr	q1, [sp, #208]                  ; 16-byte Folded Reload
	stp	q3, q1, [sp, #256]
	ldr	q1, [sp, #240]                  ; 16-byte Folded Reload
	stp	q1, q0, [sp, #288]
	stp	q2, q15, [sp, #320]
	stp	q14, q13, [sp, #352]
	stp	q12, q11, [sp, #384]
	stp	q9, q29, [sp, #416]
	stp	q17, q26, [sp, #448]
	ldr	q1, [sp, #16]                   ; 16-byte Folded Reload
	fcmp	s1, #0.0
	stp	q24, q23, [sp, #480]
	b.eq	LBB0_17
; %bb.24:                               ; %pass435.us.preheader
                                        ;   in Loop: Header=BB0_19 Depth=1
	mov	x2, #0                          ; =0x0
	ldp	q12, q10, [sp]                  ; 32-byte Folded Reload
LBB0_25:                                ; %pass435.us
                                        ;   Parent Loop BB0_19 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	add	x6, x0, x2, lsl #7
	mov	x5, x6
	ld2	{ v0.4s, v1.4s }, [x5], #32
	lsl	x7, x2, #6
	ld2	{ v2.4s, v3.4s }, [x5]
	add	x19, x16, x7
	add	x20, x6, #64
	ld2	{ v4.4s, v5.4s }, [x20]
	add	x7, x17, x7
	add	x21, x6, #96
	ld2	{ v6.4s, v7.4s }, [x21]
	fmul	v16.4s, v0.4s, v10.s[0]
	fmul	v18.4s, v2.4s, v10.s[0]
	fmul	v20.4s, v4.4s, v10.s[0]
	fmul	v22.4s, v6.4s, v10.s[0]
	fmul	v17.4s, v1.4s, v10.s[0]
	fmul	v19.4s, v3.4s, v10.s[0]
	fmul	v21.4s, v5.4s, v10.s[0]
	fmul	v23.4s, v7.4s, v10.s[0]
	ldp	q0, q1, [x19]
	ldp	q2, q3, [x19, #32]
	fmla	v22.4s, v3.4s, v12.s[0]
	ldp	q4, q3, [x7, #32]
	fmla	v23.4s, v3.4s, v12.s[0]
	fmla	v16.4s, v0.4s, v12.s[0]
	ldp	q3, q0, [x7]
	fmla	v17.4s, v3.4s, v12.s[0]
	st2	{ v16.4s, v17.4s }, [x6]
	fmla	v18.4s, v1.4s, v12.s[0]
	fmla	v19.4s, v0.4s, v12.s[0]
	st2	{ v18.4s, v19.4s }, [x5]
	fmla	v20.4s, v2.4s, v12.s[0]
	fmla	v21.4s, v4.4s, v12.s[0]
	st2	{ v20.4s, v21.4s }, [x20]
	st2	{ v22.4s, v23.4s }, [x21]
	add	x2, x2, #1
	cmp	x2, #4
	b.ne	LBB0_25
	b	LBB0_18
LBB0_26:                                ; %L2009.lr.ph
	sub	x13, x8, #8
	add	x14, x11, x2, lsl #3
	add	x14, x14, #120
	lsl	x15, x10, #3
	add	x16, x9, #4
	b	LBB0_29
LBB0_27:                                ; %pass476.1
                                        ;   in Loop: Header=BB0_29 Depth=1
	fmul	v23.4s, v23.4s, v12.s[0]
	fmul	v24.4s, v21.4s, v12.s[0]
	mov	x1, x17
	st2	{ v23.4s, v24.4s }, [x1], #32
	fmul	v21.4s, v22.4s, v12.s[0]
	fmul	v22.4s, v20.4s, v12.s[0]
	st2	{ v21.4s, v22.4s }, [x1]
	fmul	v19.4s, v19.4s, v12.s[0]
	fmul	v20.4s, v18.4s, v12.s[0]
	add	x1, x17, #64
	st2	{ v19.4s, v20.4s }, [x1]
	fmul	v17.4s, v17.4s, v12.s[0]
	fmul	v18.4s, v16.4s, v12.s[0]
	add	x17, x17, #96
	fmul	v16.4s, v7.4s, v12.s[0]
	fmul	v19.4s, v5.4s, v12.s[0]
	fmul	v7.4s, v6.4s, v12.s[0]
	fmul	v4.4s, v4.4s, v12.s[0]
	fmul	v20.4s, v3.4s, v12.s[0]
	fmul	v1.4s, v1.4s, v12.s[0]
	fmul	v2.4s, v2.4s, v12.s[0]
	fmul	v0.4s, v0.4s, v12.s[0]
	zip2	v3.4s, v4.4s, v0.4s
	zip1	v6.4s, v4.4s, v0.4s
	zip2	v5.4s, v7.4s, v2.4s
	zip1	v7.4s, v7.4s, v2.4s
	zip2	v2.4s, v19.4s, v1.4s
	zip1	v4.4s, v19.4s, v1.4s
	zip2	v0.4s, v16.4s, v20.4s
	zip1	v1.4s, v16.4s, v20.4s
	st2	{ v17.4s, v18.4s }, [x17]
LBB0_28:                                ; %L2158
                                        ;   in Loop: Header=BB0_29 Depth=1
	stp	q6, q3, [x0]
	stp	q7, q5, [x0, #32]
	stp	q4, q2, [x0, #64]
	add	x17, x2, #32
	add	x1, x2, #63
	add	x14, x14, #256
	mov	x2, x17
	stp	q1, q0, [x0, #96]
	cmp	x1, x3
	b.gt	LBB0_10
LBB0_29:                                ; %L2009
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_31 Depth 2
	cmp	x4, #1
	b.lt	LBB0_32
; %bb.30:                               ; %L2035.preheader
                                        ;   in Loop: Header=BB0_29 Depth=1
	movi	v21.2d, #0000000000000000
	mov	x17, x16
	movi	v20.2d, #0000000000000000
	mov	x5, x14
	movi	v18.2d, #0000000000000000
	mov	x0, x12
	movi	v16.2d, #0000000000000000
	movi	v0.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v23.2d, #0000000000000000
	movi	v22.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	mov	x1, x14
	movi	v7.2d, #0000000000000000
LBB0_31:                                ; %L2035
                                        ;   Parent Loop BB0_29 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	sub	x6, x5, #128
	ld2	{ v26.4s, v27.4s }, [x6]
	sub	x6, x5, #96
	ld2	{ v28.4s, v29.4s }, [x6]
	sub	x6, x5, #64
	ld2	{ v30.4s, v31.4s }, [x6]
	sub	x6, x5, #32
	ld2	{ v8.4s, v9.4s }, [x6]
	ldp	s24, s25, [x17, #-4]
	fmla	v23.4s, v26.4s, v24.s[0]
	fmla	v22.4s, v28.4s, v24.s[0]
	fmla	v19.4s, v30.4s, v24.s[0]
	fmla	v17.4s, v8.4s, v24.s[0]
	fmls	v17.4s, v9.4s, v25.s[0]
	fmls	v19.4s, v31.4s, v25.s[0]
	fmls	v22.4s, v29.4s, v25.s[0]
	fmls	v23.4s, v27.4s, v25.s[0]
	fmla	v21.4s, v26.4s, v25.s[0]
	fmla	v20.4s, v28.4s, v25.s[0]
	fmla	v18.4s, v30.4s, v25.s[0]
	fmla	v16.4s, v8.4s, v25.s[0]
	fmla	v16.4s, v9.4s, v24.s[0]
	fmla	v18.4s, v31.4s, v24.s[0]
	ld2	{ v30.4s, v31.4s }, [x1], x15
	fmla	v20.4s, v29.4s, v24.s[0]
	add	x6, x5, #32
	ld2	{ v28.4s, v29.4s }, [x6]
	fmla	v21.4s, v27.4s, v24.s[0]
	add	x6, x5, #64
	ld2	{ v26.4s, v27.4s }, [x6]
	add	x5, x5, #96
	ld2	{ v8.4s, v9.4s }, [x5]
	fmla	v6.4s, v28.4s, v24.s[0]
	fmla	v5.4s, v26.4s, v24.s[0]
	fmla	v7.4s, v8.4s, v24.s[0]
	fmla	v4.4s, v30.4s, v24.s[0]
	fmls	v4.4s, v31.4s, v25.s[0]
	fmls	v7.4s, v9.4s, v25.s[0]
	fmls	v5.4s, v27.4s, v25.s[0]
	fmls	v6.4s, v29.4s, v25.s[0]
	fmla	v2.4s, v28.4s, v25.s[0]
	fmla	v1.4s, v26.4s, v25.s[0]
	fmla	v3.4s, v8.4s, v25.s[0]
	fmla	v0.4s, v30.4s, v25.s[0]
	fmla	v0.4s, v31.4s, v24.s[0]
	fmla	v3.4s, v9.4s, v24.s[0]
	add	x17, x17, #8
	fmla	v1.4s, v27.4s, v24.s[0]
	mov	x5, x1
	fmla	v2.4s, v29.4s, v24.s[0]
	subs	x0, x0, #1
	b.ne	LBB0_31
	b	LBB0_33
LBB0_32:                                ;   in Loop: Header=BB0_29 Depth=1
	movi	v4.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v23.2d, #0000000000000000
	movi	v22.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v0.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
LBB0_33:                                ; %L2099
                                        ;   in Loop: Header=BB0_29 Depth=1
	add	x17, x13, x2, lsl #3
	add	x0, x17, #128
	fcmp	s10, #0.0
	b.eq	LBB0_27
; %bb.34:                               ; %pass476.us.1
                                        ;   in Loop: Header=BB0_29 Depth=1
	mov	x1, x17
	ld2	{ v24.4s, v25.4s }, [x1], #32
	ld2	{ v26.4s, v27.4s }, [x1]
	add	x5, x17, #64
	ld2	{ v28.4s, v29.4s }, [x5]
	add	x6, x17, #96
	ld2	{ v30.4s, v31.4s }, [x6]
	fmul	v8.4s, v24.4s, v10.s[0]
	fmul	v9.4s, v25.4s, v10.s[0]
	fmul	v24.4s, v26.4s, v10.s[0]
	fmul	v25.4s, v27.4s, v10.s[0]
	fmul	v26.4s, v28.4s, v10.s[0]
	fmul	v27.4s, v29.4s, v10.s[0]
	fmul	v28.4s, v30.4s, v10.s[0]
	fmul	v29.4s, v31.4s, v10.s[0]
	fmla	v8.4s, v23.4s, v12.s[0]
	fmla	v9.4s, v21.4s, v12.s[0]
	st2	{ v8.4s, v9.4s }, [x17]
	fmla	v24.4s, v22.4s, v12.s[0]
	fmla	v25.4s, v20.4s, v12.s[0]
	st2	{ v24.4s, v25.4s }, [x1]
	fmla	v26.4s, v19.4s, v12.s[0]
	fmla	v27.4s, v18.4s, v12.s[0]
	st2	{ v26.4s, v27.4s }, [x5]
	fmla	v28.4s, v17.4s, v12.s[0]
	fmla	v29.4s, v16.4s, v12.s[0]
	st2	{ v28.4s, v29.4s }, [x6]
	mov	x17, x0
	ld2	{ v16.4s, v17.4s }, [x17], #32
	ld2	{ v18.4s, v19.4s }, [x17]
	add	x17, x0, #64
	ld2	{ v20.4s, v21.4s }, [x17]
	add	x17, x0, #96
	ld2	{ v22.4s, v23.4s }, [x17]
	fmul	v24.4s, v22.4s, v10.s[0]
	fmul	v22.4s, v23.4s, v10.s[0]
	fmul	v23.4s, v20.4s, v10.s[0]
	fmul	v20.4s, v21.4s, v10.s[0]
	fmul	v21.4s, v16.4s, v10.s[0]
	fmul	v16.4s, v17.4s, v10.s[0]
	fmul	v17.4s, v18.4s, v10.s[0]
	fmul	v18.4s, v19.4s, v10.s[0]
	fmla	v17.4s, v6.4s, v12.s[0]
	fmla	v21.4s, v4.4s, v12.s[0]
	fmla	v23.4s, v5.4s, v12.s[0]
	fmla	v24.4s, v7.4s, v12.s[0]
	fmla	v18.4s, v2.4s, v12.s[0]
	fmla	v16.4s, v0.4s, v12.s[0]
	fmla	v20.4s, v1.4s, v12.s[0]
	fmla	v22.4s, v3.4s, v12.s[0]
	zip2	v0.4s, v24.4s, v22.4s
	zip1	v1.4s, v24.4s, v22.4s
	zip2	v2.4s, v23.4s, v20.4s
	zip1	v4.4s, v23.4s, v20.4s
	zip2	v3.4s, v21.4s, v16.4s
	zip1	v6.4s, v21.4s, v16.4s
	zip2	v5.4s, v17.4s, v18.4s
	zip1	v7.4s, v17.4s, v18.4s
	b	LBB0_28
LBB0_35:                                ; %L2166.lr.ph
	sub	x14, x8, #8
	add	x13, x11, x17, lsl #3
	sub	x15, x13, #8
	lsl	x16, x10, #3
	add	x0, x9, #4
	b	LBB0_38
LBB0_36:                                ; %L2229
                                        ;   in Loop: Header=BB0_38 Depth=1
	add	x1, x14, x13
	mov	x2, x1
	ld2	{ v24.4s, v25.4s }, [x2], #32
	ld2	{ v26.4s, v27.4s }, [x2]
	add	x2, x1, #64
	add	x1, x1, #96
	ld2	{ v28.4s, v29.4s }, [x2]
	ld2	{ v30.4s, v31.4s }, [x1]
	fmul	v20.4s, v24.4s, v10.s[0]
	fmul	v16.4s, v30.4s, v10.s[0]
	fmul	v18.4s, v28.4s, v10.s[0]
	fmul	v22.4s, v26.4s, v10.s[0]
	fmul	v21.4s, v25.4s, v10.s[0]
	fmul	v17.4s, v31.4s, v10.s[0]
	fmul	v19.4s, v29.4s, v10.s[0]
	fmul	v23.4s, v27.4s, v10.s[0]
LBB0_37:                                ; %L2243
                                        ;   in Loop: Header=BB0_38 Depth=1
	fmla	v20.4s, v7.4s, v12.s[0]
	fmla	v21.4s, v3.4s, v12.s[0]
	add	x13, x14, x13
	add	x1, x13, #64
	add	x2, x13, #96
	st2	{ v20.4s, v21.4s }, [x13], #32
	fmla	v22.4s, v5.4s, v12.s[0]
	fmla	v23.4s, v0.4s, v12.s[0]
	st2	{ v22.4s, v23.4s }, [x13]
	fmla	v18.4s, v4.4s, v12.s[0]
	fmla	v19.4s, v2.4s, v12.s[0]
	st2	{ v18.4s, v19.4s }, [x1]
	fmla	v16.4s, v6.4s, v12.s[0]
	fmla	v17.4s, v1.4s, v12.s[0]
	st2	{ v16.4s, v17.4s }, [x2]
	add	x13, x17, #16
	add	x1, x17, #31
	add	x15, x15, #128
	mov	x17, x13
	cmp	x1, x3
	b.gt	LBB0_12
LBB0_38:                                ; %L2166
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_40 Depth 2
	movi	v3.2d, #0000000000000000
	cmp	x4, #1
	b.lt	LBB0_41
; %bb.39:                               ; %L2184.preheader
                                        ;   in Loop: Header=BB0_38 Depth=1
	mov	x13, x0
	movi	v0.2d, #0000000000000000
	mov	x5, x15
	mov	x1, x12
	movi	v2.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	mov	x2, x15
	movi	v6.2d, #0000000000000000
LBB0_40:                                ; %L2184
                                        ;   Parent Loop BB0_38 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	ldp	s16, s17, [x13, #-4]
	ld2	{ v18.4s, v19.4s }, [x2], x16
	add	x6, x5, #32
	ld2	{ v20.4s, v21.4s }, [x6]
	add	x6, x5, #64
	ld2	{ v22.4s, v23.4s }, [x6]
	add	x5, x5, #96
	ld2	{ v24.4s, v25.4s }, [x5]
	fmla	v5.4s, v20.4s, v16.s[0]
	fmla	v4.4s, v22.4s, v16.s[0]
	fmla	v6.4s, v24.4s, v16.s[0]
	fmla	v7.4s, v18.4s, v16.s[0]
	fmls	v7.4s, v19.4s, v17.s[0]
	fmls	v6.4s, v25.4s, v17.s[0]
	fmls	v4.4s, v23.4s, v17.s[0]
	fmls	v5.4s, v21.4s, v17.s[0]
	fmla	v0.4s, v20.4s, v17.s[0]
	fmla	v2.4s, v22.4s, v17.s[0]
	fmla	v1.4s, v24.4s, v17.s[0]
	fmla	v3.4s, v18.4s, v17.s[0]
	fmla	v3.4s, v19.4s, v16.s[0]
	fmla	v1.4s, v25.4s, v16.s[0]
	fmla	v2.4s, v23.4s, v16.s[0]
	fmla	v0.4s, v21.4s, v16.s[0]
	add	x13, x13, #8
	mov	x5, x2
	subs	x1, x1, #1
	b.ne	LBB0_40
	b	LBB0_42
LBB0_41:                                ;   in Loop: Header=BB0_38 Depth=1
	movi	v0.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
LBB0_42:                                ; %L2222
                                        ;   in Loop: Header=BB0_38 Depth=1
	lsl	x13, x17, #3
	fcmp	s10, #0.0
	b.ne	LBB0_36
; %bb.43:                               ;   in Loop: Header=BB0_38 Depth=1
	movi	v20.4s, #128, lsl #24
	movi	v22.4s, #128, lsl #24
	movi	v18.4s, #128, lsl #24
	movi	v16.4s, #128, lsl #24
	mov	v21.16b, v20.16b
	mov	v23.16b, v20.16b
	mov	v19.16b, v20.16b
	mov	v17.16b, v20.16b
	b	LBB0_37
LBB0_44:                                ; %L40.preheader.preheader
	mov	x12, #0                         ; =0x0
	movi	v0.2d, #0000000000000000
LBB0_45:                                ; %L40.preheader
                                        ; =>This Inner Loop Header: Depth=1
	add	x14, x8, x12, lsl #3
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
	add	x13, x12, #64
	add	x15, x12, #128
	stp	q0, q0, [x14]
	mov	x12, x13
	cmp	x15, x3
	b.le	LBB0_45
; %bb.46:                               ; %L68.preheader.loopexit
	add	x12, x13, #1
LBB0_47:                                ; %L68.preheader
	add	x13, x12, #15
	cmp	x13, x3
	b.le	LBB0_49
; %bb.48:
	mov	x13, x12
	b	LBB0_51
LBB0_49:                                ; %L73.lr.ph
	add	x13, x8, x12, lsl #3
	sub	x14, x13, #8
	movi	v0.2d, #0000000000000000
LBB0_50:                                ; %L73
                                        ; =>This Inner Loop Header: Depth=1
	stp	q0, q0, [x14, #96]
	stp	q0, q0, [x14, #64]
	stp	q0, q0, [x14, #32]
	add	x13, x12, #16
	add	x15, x12, #31
	stp	q0, q0, [x14], #128
	mov	x12, x13
	cmp	x15, x3
	b.le	LBB0_50
LBB0_51:                                ; %L86
	add	x12, x3, #1
	sub	x14, x12, x13
	cmp	x14, #8
	b.ge	LBB0_62
; %bb.52:                               ; %L102
	cmp	x14, #4
	b.ge	LBB0_63
LBB0_53:                                ; %L119
	cmp	x14, #2
	b.lt	LBB0_55
LBB0_54:                                ; %L124
	add	x14, x8, x13, lsl #3
	stp	xzr, xzr, [x14, #-8]
	add	x13, x13, #2
LBB0_55:                                ; %L136
	mov	x14, #9223372036854775806       ; =0x7ffffffffffffffe
	sub	x15, x3, x13
	cmp	x15, x14
	b.hi	LBB0_57
; %bb.56:                               ; %L141
	add	x13, x8, x13, lsl #3
	stur	xzr, [x13, #-8]
LBB0_57:                                ; %L148
	lsl	x13, x10, #3
	cmp	x4, #4
	b.ge	LBB0_64
; %bb.58:
	mov	w19, #1                         ; =0x1
LBB0_59:                                ; %L789.preheader
	cmp	x19, x4
	b.le	LBB0_75
LBB0_60:                                ; %L1350.preheader
	cmp	x3, #64
	b.ge	LBB0_84
; %bb.61:
	mov	w10, #1                         ; =0x1
	b	LBB0_87
LBB0_62:                                ; %L90
	add	x14, x8, x13, lsl #3
	movi	v0.2d, #0000000000000000
	stur	q0, [x14, #40]
	stur	q0, [x14, #24]
	stur	q0, [x14, #8]
	stur	q0, [x14, #-8]
	sub	x14, x3, x13
	add	x13, x13, #8
	sub	x14, x14, #7
	cmp	x14, #4
	b.lt	LBB0_53
LBB0_63:                                ; %L107
	add	x14, x8, x13, lsl #3
	movi	v0.2d, #0000000000000000
	stur	q0, [x14, #8]
	stur	q0, [x14, #-8]
	sub	x14, x3, x13
	add	x13, x13, #4
	sub	x14, x14, #3
	cmp	x14, #2
	b.lt	LBB0_55
	b	LBB0_54
LBB0_64:                                ; %L154.lr.ph
	add	x17, x10, x10, lsl #1
	sub	x14, x8, #8
	lsl	x15, x10, #5
	add	x16, x11, #4
	mov	x0, #2305843009213693951        ; =0x1fffffffffffffff
	add	x17, x17, x0
	lsl	x0, x10, #2
	neg	x1, x13
	mov	w7, #1                          ; =0x1
	add	x2, sp, #1024
	add	x5, sp, #768
	mov	x6, x11
	b	LBB0_66
LBB0_65:                                ; %L787
                                        ;   in Loop: Header=BB0_66 Depth=1
	add	x19, x7, #4
	add	x20, x7, #7
	add	x6, x6, x15
	add	x17, x17, x0
	mov	x7, x19
	cmp	x20, x4
	b.gt	LBB0_59
LBB0_66:                                ; %L154
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_69 Depth 2
                                        ;       Child Loop BB0_70 Depth 3
                                        ;     Child Loop BB0_74 Depth 2
	add	x19, x9, x7, lsl #3
	sub	x20, x19, #8
	ld1r	{ v0.4s }, [x20]
	str	q0, [sp, #1072]
	str	q0, [sp, #1056]
	str	q0, [sp, #1040]
	str	q0, [sp, #1024]
	mov	x20, x19
	ld1r	{ v0.4s }, [x20], #4
	str	q0, [sp, #1136]
	str	q0, [sp, #1120]
	str	q0, [sp, #1104]
	str	q0, [sp, #1088]
	add	x21, x19, #8
	ld1r	{ v0.4s }, [x21]
	str	q0, [sp, #1200]
	str	q0, [sp, #1184]
	str	q0, [sp, #1168]
	str	q0, [sp, #1152]
	add	x21, x19, #16
	ld1r	{ v0.4s }, [x21]
	str	q0, [sp, #1264]
	str	q0, [sp, #1248]
	str	q0, [sp, #1232]
	str	q0, [sp, #1216]
	sub	x21, x19, #4
	ld1r	{ v0.4s }, [x21]
	stp	q0, q0, [sp, #800]
	stp	q0, q0, [sp, #768]
	ld1r	{ v0.4s }, [x20]
	stp	q0, q0, [sp, #864]
	stp	q0, q0, [sp, #832]
	add	x21, x19, #12
	ld1r	{ v0.4s }, [x21]
	stp	q0, q0, [sp, #928]
	add	x21, x19, #20
	ld1r	{ v1.4s }, [x21]
	stp	q0, q0, [sp, #896]
	stp	q1, q1, [sp, #992]
	stp	q1, q1, [sp, #960]
	cmp	x3, #16
	b.ge	LBB0_68
; %bb.67:                               ;   in Loop: Header=BB0_66 Depth=1
	mov	w23, #1                         ; =0x1
	b	LBB0_72
LBB0_68:                                ; %L209.lr.ph
                                        ;   in Loop: Header=BB0_66 Depth=1
	mov	x21, x6
	mov	w22, #1                         ; =0x1
LBB0_69:                                ; %L209
                                        ;   Parent Loop BB0_66 Depth=1
                                        ; =>  This Loop Header: Depth=2
                                        ;       Child Loop BB0_70 Depth 3
	mov	x24, #0                         ; =0x0
	add	x23, x14, x22, lsl #3
	mov	x25, x23
	ld2	{ v0.4s, v1.4s }, [x25], #32
	ld2	{ v2.4s, v3.4s }, [x25]
	add	x25, x23, #64
	ld2	{ v4.4s, v5.4s }, [x25]
	add	x25, x23, #96
	ld2	{ v6.4s, v7.4s }, [x25]
	mov	x26, x21
	mov	v19.16b, v1.16b
	mov	v18.16b, v3.16b
	mov	v17.16b, v5.16b
	mov	v16.16b, v7.16b
	mov	x25, x21
LBB0_70:                                ; %pass40
                                        ;   Parent Loop BB0_66 Depth=1
                                        ;     Parent Loop BB0_69 Depth=2
                                        ; =>    This Inner Loop Header: Depth=3
	ld2	{ v20.4s, v21.4s }, [x25], x13
	add	x27, x26, #32
	ld2	{ v22.4s, v23.4s }, [x27]
	add	x27, x26, #64
	ld2	{ v24.4s, v25.4s }, [x27]
	add	x26, x26, #96
	ld2	{ v26.4s, v27.4s }, [x26]
	add	x26, x2, x24
	add	x27, x5, x24
	ldp	q29, q28, [x26, #32]
	ldp	q31, q30, [x26]
	fmla	v0.4s, v31.4s, v20.4s
	fmla	v2.4s, v30.4s, v22.4s
	fmla	v4.4s, v29.4s, v24.4s
	fmla	v6.4s, v28.4s, v26.4s
	ldp	q8, q9, [x27, #32]
	ldp	q11, q10, [x27]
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
	add	x24, x24, #64
	mov	x26, x25
	cmp	x24, #256
	b.ne	LBB0_70
; %bb.71:                               ; %L262
                                        ;   in Loop: Header=BB0_69 Depth=2
	mov	v1.16b, v19.16b
	mov	x24, x23
	st2	{ v0.4s, v1.4s }, [x24], #32
	mov	v3.16b, v18.16b
	st2	{ v2.4s, v3.4s }, [x24]
	mov	v5.16b, v17.16b
	add	x24, x23, #64
	st2	{ v4.4s, v5.4s }, [x24]
	mov	v7.16b, v16.16b
	add	x23, x23, #96
	st2	{ v6.4s, v7.4s }, [x23]
	add	x23, x22, #16
	add	x24, x22, #31
	add	x21, x21, #128
	mov	x22, x23
	cmp	x24, x3
	b.le	LBB0_69
LBB0_72:                                ; %L274.preheader
                                        ;   in Loop: Header=BB0_66 Depth=1
	cmp	x23, x3
	b.gt	LBB0_65
; %bb.73:                               ; %L783.preheader
                                        ;   in Loop: Header=BB0_66 Depth=1
	add	x21, x14, x23, lsl #3
	add	x22, x23, x17
	add	x22, x16, x22, lsl #3
LBB0_74:                                ; %L783
                                        ;   Parent Loop BB0_66 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	add	x24, x22, x1
	add	x25, x24, x1
	ldp	s1, s0, [x24, #-4]
	ldp	s3, s2, [x22, #-4]
	ldp	s4, s5, [x19, #16]
	ldp	s6, s7, [x19, #8]
	ldp	s18, s16, [x25, #-4]
	ldp	s23, s17, [x19, #-4]
	ldr	s19, [x20]
	add	x24, x25, x1
	ldp	s21, s20, [x24, #-4]
	ldur	s22, [x19, #-8]
	ldp	s25, s24, [x21]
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
	str	s0, [x21]
	str	s24, [x21, #4]
	add	x23, x23, #1
	add	x21, x21, #8
	add	x22, x22, #8
	cmp	x23, x3
	b.le	LBB0_74
	b	LBB0_65
LBB0_75:                                ; %L792.lr.ph
	sub	x14, x19, #1
	mul	x10, x10, x14
	add	x10, x11, x10, lsl #3
	sub	x11, x8, #8
	b	LBB0_77
LBB0_76:                                ; %L1347
                                        ;   in Loop: Header=BB0_77 Depth=1
	add	x19, x19, #1
	add	x10, x10, x13
	cmp	x19, x4
	b.gt	LBB0_60
LBB0_77:                                ; %L792
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_80 Depth 2
                                        ;     Child Loop BB0_83 Depth 2
	add	x14, x9, x19, lsl #3
	cmp	x3, #16
	b.ge	LBB0_79
; %bb.78:                               ;   in Loop: Header=BB0_77 Depth=1
	mov	w15, #1                         ; =0x1
	cmp	x15, x3
	b.gt	LBB0_76
	b	LBB0_82
LBB0_79:                                ; %L807.lr.ph
                                        ;   in Loop: Header=BB0_77 Depth=1
	ldp	s0, s1, [x14, #-8]
	mov	x15, x8
	mov	x17, x10
	mov	w16, #16                        ; =0x10
LBB0_80:                                ; %L807
                                        ;   Parent Loop BB0_77 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	mov	x0, x15
	ld2	{ v4.4s, v5.4s }, [x0], #32
	ld2	{ v2.4s, v3.4s }, [x0]
	add	x1, x15, #64
	ld2	{ v6.4s, v7.4s }, [x1]
	add	x2, x15, #96
	ld2	{ v16.4s, v17.4s }, [x2]
	mov	x5, x17
	ld2	{ v18.4s, v19.4s }, [x5], #32
	ld2	{ v20.4s, v21.4s }, [x5]
	add	x5, x17, #64
	ld2	{ v22.4s, v23.4s }, [x5]
	add	x5, x17, #96
	ld2	{ v24.4s, v25.4s }, [x5]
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
	st2	{ v2.4s, v3.4s }, [x0]
	fmla	v7.4s, v22.4s, v1.s[0]
	fmla	v7.4s, v23.4s, v0.s[0]
	st2	{ v6.4s, v7.4s }, [x1]
	fmla	v17.4s, v24.4s, v1.s[0]
	fmla	v17.4s, v25.4s, v0.s[0]
	st2	{ v16.4s, v17.4s }, [x2]
	add	x16, x16, #16
	add	x17, x17, #128
	add	x15, x15, #128
	cmp	x16, x3
	b.le	LBB0_80
; %bb.81:                               ; %L848.preheader.loopexit
                                        ;   in Loop: Header=BB0_77 Depth=1
	sub	x15, x16, #15
	cmp	x15, x3
	b.gt	LBB0_76
LBB0_82:                                ; %L1341.lr.ph
                                        ;   in Loop: Header=BB0_77 Depth=1
	lsl	x16, x15, #3
LBB0_83:                                ; %L1341
                                        ;   Parent Loop BB0_77 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	add	x17, x11, x16
	add	x0, x10, x16
	ldp	s0, s1, [x0, #-8]
	ldp	s2, s3, [x14, #-8]
	ldp	s5, s4, [x17]
	fmadd	s5, s0, s2, s5
	fmsub	s5, s1, s3, s5
	fmadd	s0, s0, s3, s4
	fmadd	s0, s1, s2, s0
	stp	s5, s0, [x17]
	add	x15, x15, #1
	add	x16, x16, #8
	cmp	x15, x3
	b.le	LBB0_83
	b	LBB0_76
LBB0_84:                                ; %L1356.preheader.lr.ph
	add	x10, x8, #256
	mov	w9, #64                         ; =0x40
LBB0_85:                                ; %L1356.preheader
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q0, q1, [x10, #-256]
	ldp	q2, q3, [x10, #-224]
	ldp	q4, q5, [x10, #-192]
	ldp	q6, q7, [x10, #-160]
	fmul	v7.4s, v7.4s, v12.s[0]
	fmul	v6.4s, v6.4s, v12.s[0]
	fmul	v5.4s, v5.4s, v12.s[0]
	fmul	v4.4s, v4.4s, v12.s[0]
	fmul	v3.4s, v3.4s, v12.s[0]
	fmul	v2.4s, v2.4s, v12.s[0]
	fmul	v1.4s, v1.4s, v12.s[0]
	fmul	v0.4s, v0.4s, v12.s[0]
	stp	q0, q1, [x10, #-256]
	stp	q2, q3, [x10, #-224]
	stp	q4, q5, [x10, #-192]
	stp	q6, q7, [x10, #-160]
	ldp	q0, q1, [x10, #-128]
	ldp	q2, q3, [x10, #-96]
	ldp	q4, q5, [x10, #-64]
	ldp	q6, q7, [x10, #-32]
	fmul	v7.4s, v7.4s, v12.s[0]
	fmul	v6.4s, v6.4s, v12.s[0]
	fmul	v5.4s, v5.4s, v12.s[0]
	fmul	v4.4s, v4.4s, v12.s[0]
	fmul	v3.4s, v3.4s, v12.s[0]
	fmul	v2.4s, v2.4s, v12.s[0]
	fmul	v1.4s, v1.4s, v12.s[0]
	fmul	v0.4s, v0.4s, v12.s[0]
	stp	q0, q1, [x10, #-128]
	stp	q2, q3, [x10, #-96]
	stp	q4, q5, [x10, #-64]
	stp	q6, q7, [x10, #-32]
	ldp	q0, q1, [x10]
	ldp	q2, q3, [x10, #32]
	ldp	q4, q5, [x10, #64]
	ldp	q6, q7, [x10, #96]
	fmul	v7.4s, v7.4s, v12.s[0]
	fmul	v6.4s, v6.4s, v12.s[0]
	fmul	v5.4s, v5.4s, v12.s[0]
	fmul	v4.4s, v4.4s, v12.s[0]
	fmul	v3.4s, v3.4s, v12.s[0]
	fmul	v2.4s, v2.4s, v12.s[0]
	fmul	v1.4s, v1.4s, v12.s[0]
	fmul	v0.4s, v0.4s, v12.s[0]
	stp	q0, q1, [x10]
	stp	q2, q3, [x10, #32]
	stp	q4, q5, [x10, #64]
	stp	q6, q7, [x10, #96]
	ldp	q0, q1, [x10, #128]
	ldp	q2, q3, [x10, #160]
	ldp	q4, q5, [x10, #192]
	ldp	q6, q7, [x10, #224]
	fmul	v7.4s, v7.4s, v12.s[0]
	fmul	v6.4s, v6.4s, v12.s[0]
	fmul	v5.4s, v5.4s, v12.s[0]
	fmul	v4.4s, v4.4s, v12.s[0]
	fmul	v3.4s, v3.4s, v12.s[0]
	fmul	v2.4s, v2.4s, v12.s[0]
	fmul	v1.4s, v1.4s, v12.s[0]
	fmul	v0.4s, v0.4s, v12.s[0]
	stp	q0, q1, [x10, #128]
	stp	q2, q3, [x10, #160]
	stp	q4, q5, [x10, #192]
	add	x9, x9, #64
	stp	q6, q7, [x10, #224]
	add	x10, x10, #512
	cmp	x9, x3
	b.le	LBB0_85
; %bb.86:                               ; %L1397.preheader.loopexit
	sub	x10, x9, #63
LBB0_87:                                ; %L1397.preheader
	add	x9, x10, #15
	cmp	x9, x3
	b.le	LBB0_89
; %bb.88:
	mov	x9, x10
	b	LBB0_91
LBB0_89:                                ; %L1402.lr.ph
	add	x9, x8, x10, lsl #3
	sub	x11, x9, #8
LBB0_90:                                ; %L1402
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q0, q1, [x11]
	ldp	q2, q3, [x11, #32]
	ldp	q4, q5, [x11, #64]
	ldp	q6, q7, [x11, #96]
	fmul	v7.4s, v7.4s, v12.s[0]
	fmul	v6.4s, v6.4s, v12.s[0]
	fmul	v5.4s, v5.4s, v12.s[0]
	fmul	v4.4s, v4.4s, v12.s[0]
	fmul	v3.4s, v3.4s, v12.s[0]
	fmul	v2.4s, v2.4s, v12.s[0]
	fmul	v1.4s, v1.4s, v12.s[0]
	fmul	v0.4s, v0.4s, v12.s[0]
	stp	q0, q1, [x11]
	stp	q2, q3, [x11, #32]
	stp	q4, q5, [x11, #64]
	add	x9, x10, #16
	add	x13, x10, #31
	stp	q6, q7, [x11, #96]
	add	x11, x11, #128
	mov	x10, x9
	cmp	x13, x3
	b.le	LBB0_90
LBB0_91:                                ; %L1428
	sub	x10, x12, x9
	cmp	x10, #8
	b.ge	LBB0_97
; %bb.92:                               ; %L1457
	cmp	x10, #4
	b.ge	LBB0_98
LBB0_93:                                ; %L1487
	cmp	x10, #2
	b.lt	LBB0_95
LBB0_94:                                ; %L1492
	add	x10, x8, x9, lsl #3
	ldur	q0, [x10, #-8]
	fmul	v0.4s, v0.4s, v12.s[0]
	stur	q0, [x10, #-8]
	add	x9, x9, #2
LBB0_95:                                ; %L1517
	mov	x10, #9223372036854775806       ; =0x7ffffffffffffffe
	sub	x11, x3, x9
	cmp	x11, x10
	b.hi	LBB0_131
; %bb.96:                               ; %L1769
	add	x8, x8, x9, lsl #3
	ldur	d0, [x8, #-8]
	fmul	v0.2s, v0.2s, v12.s[0]
	stur	d0, [x8, #-8]
	b	LBB0_131
LBB0_97:                                ; %L1432
	add	x10, x8, x9, lsl #3
	ldur	q0, [x10, #24]
	ldur	q1, [x10, #40]
	ldur	q2, [x10, #-8]
	ldur	q3, [x10, #8]
	fmul	v3.4s, v3.4s, v12.s[0]
	fmul	v2.4s, v2.4s, v12.s[0]
	fmul	v1.4s, v1.4s, v12.s[0]
	fmul	v0.4s, v0.4s, v12.s[0]
	stur	q0, [x10, #24]
	stur	q1, [x10, #40]
	stur	q2, [x10, #-8]
	stur	q3, [x10, #8]
	sub	x10, x3, x9
	add	x9, x9, #8
	sub	x10, x10, #7
	cmp	x10, #4
	b.lt	LBB0_93
LBB0_98:                                ; %L1462
	add	x10, x8, x9, lsl #3
	ldur	q0, [x10, #-8]
	ldur	q1, [x10, #8]
	fmul	v1.4s, v1.4s, v12.s[0]
	fmul	v0.4s, v0.4s, v12.s[0]
	stur	q0, [x10, #-8]
	stur	q1, [x10, #8]
	sub	x10, x3, x9
	add	x9, x9, #4
	sub	x10, x10, #3
	cmp	x10, #2
	b.lt	LBB0_95
	b	LBB0_94
LBB0_99:
	movi	v0.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
LBB0_100:                               ; %L2324
	lsl	x14, x13, #3
	fcmp	s10, #0.0
	b.eq	LBB0_102
; %bb.101:                              ; %L2331
	add	x15, x8, x14
	sub	x16, x15, #8
	ld2	{ v16.4s, v17.4s }, [x16]
	add	x15, x15, #24
	ld2	{ v18.4s, v19.4s }, [x15]
	fmul	v4.4s, v18.4s, v10.s[0]
	fmul	v6.4s, v16.4s, v10.s[0]
	fmul	v5.4s, v19.4s, v10.s[0]
	fmul	v7.4s, v17.4s, v10.s[0]
	b	LBB0_103
LBB0_102:
	movi	v6.4s, #128, lsl #24
	movi	v4.4s, #128, lsl #24
	mov	v7.16b, v6.16b
	mov	v5.16b, v6.16b
LBB0_103:                               ; %L2345
	fmla	v4.4s, v3.4s, v12.s[0]
	fmla	v5.4s, v2.4s, v12.s[0]
	fmla	v6.4s, v1.4s, v12.s[0]
	fmla	v7.4s, v0.4s, v12.s[0]
	add	x14, x8, x14
	sub	x15, x14, #8
	st2	{ v6.4s, v7.4s }, [x15]
	add	x14, x14, #24
	st2	{ v4.4s, v5.4s }, [x14]
	add	x13, x13, #8
LBB0_104:                               ; %L2363
	add	x14, x13, #3
	cmp	x14, x3
	b.gt	LBB0_113
; %bb.105:                              ; %L2368
	cmp	x4, #1
	b.lt	LBB0_108
; %bb.106:                              ; %L2386.preheader
	add	x14, x11, x13, lsl #3
	sub	x14, x14, #8
	lsl	x15, x10, #3
	add	x16, x9, #4
	movi	v0.2d, #0000000000000000
	mov	x17, x12
	movi	v1.2d, #0000000000000000
LBB0_107:                               ; %L2386
                                        ; =>This Inner Loop Header: Depth=1
	ldp	s2, s3, [x16, #-4]
	ld2	{ v4.4s, v5.4s }, [x14], x15
	fmla	v1.4s, v4.4s, v2.s[0]
	fmls	v1.4s, v5.4s, v3.s[0]
	fmla	v0.4s, v4.4s, v3.s[0]
	fmla	v0.4s, v5.4s, v2.s[0]
	add	x16, x16, #8
	subs	x17, x17, #1
	b.ne	LBB0_107
	b	LBB0_109
LBB0_108:
	movi	v0.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
LBB0_109:                               ; %L2424
	lsl	x14, x13, #3
	fcmp	s10, #0.0
	b.eq	LBB0_111
; %bb.110:                              ; %L2431
	add	x15, x8, x14
	sub	x15, x15, #8
	ld2	{ v4.4s, v5.4s }, [x15]
	fmul	v2.4s, v4.4s, v10.s[0]
	fmul	v3.4s, v5.4s, v10.s[0]
	b	LBB0_112
LBB0_111:
	movi	v2.4s, #128, lsl #24
	mov	v3.16b, v2.16b
LBB0_112:                               ; %L2445
	fmla	v2.4s, v1.4s, v12.s[0]
	fmla	v3.4s, v0.4s, v12.s[0]
	add	x14, x8, x14
	sub	x14, x14, #8
	st2	{ v2.4s, v3.4s }, [x14]
	add	x13, x13, #4
LBB0_113:                               ; %L2463
	add	x14, x13, #1
	cmp	x14, x3
	b.gt	LBB0_122
; %bb.114:                              ; %L2468
	cmp	x4, #1
	b.lt	LBB0_117
; %bb.115:                              ; %L2486.preheader
	add	x14, x11, x13, lsl #3
	sub	x14, x14, #8
	lsl	x15, x10, #3
	add	x16, x9, #4
	movi	d0, #0000000000000000
	mov	x17, x12
	movi	d1, #0000000000000000
LBB0_116:                               ; %L2486
                                        ; =>This Inner Loop Header: Depth=1
	ldp	s2, s3, [x16, #-4]
	ld2	{ v4.2s, v5.2s }, [x14], x15
	fmla	v1.2s, v4.2s, v2.s[0]
	fmls	v1.2s, v5.2s, v3.s[0]
	fmla	v0.2s, v4.2s, v3.s[0]
	fmla	v0.2s, v5.2s, v2.s[0]
	add	x16, x16, #8
	subs	x17, x17, #1
	b.ne	LBB0_116
	b	LBB0_118
LBB0_117:
	movi	d0, #0000000000000000
	movi	d1, #0000000000000000
LBB0_118:                               ; %L2524
	lsl	x14, x13, #3
	fcmp	s10, #0.0
	b.eq	LBB0_120
; %bb.119:                              ; %L2531
	add	x15, x8, x14
	sub	x15, x15, #8
	ld2	{ v4.2s, v5.2s }, [x15]
	fmul	v2.2s, v4.2s, v10.s[0]
	fmul	v3.2s, v5.2s, v10.s[0]
	b	LBB0_121
LBB0_120:
	movi	v2.2s, #128, lsl #24
	fmov	d3, d2
LBB0_121:                               ; %L2545
	fmla	v2.2s, v1.2s, v12.s[0]
	fmla	v3.2s, v0.2s, v12.s[0]
	add	x14, x8, x14
	sub	x14, x14, #8
	st2	{ v2.2s, v3.2s }, [x14]
	add	x13, x13, #2
LBB0_122:                               ; %L2563
	cmp	x13, x3
	b.gt	LBB0_131
; %bb.123:                              ; %L2568
	cmp	x4, #1
	b.lt	LBB0_126
; %bb.124:                              ; %L2586.preheader
	add	x11, x11, x13, lsl #3
	sub	x11, x11, #8
	lsl	x10, x10, #3
	add	x9, x9, #4
	movi	d0, #0000000000000000
	movi	d1, #0000000000000000
LBB0_125:                               ; %L2586
                                        ; =>This Inner Loop Header: Depth=1
	ldp	s2, s3, [x9, #-4]
	ldr	d4, [x11]
	fmla	v1.2s, v2.2s, v4.2s
	fmls	v1.2s, v3.2s, v4.s[1]
	fmla	v0.2s, v3.2s, v4.2s
	fmla	v0.2s, v2.2s, v4.s[1]
	add	x11, x11, x10
	add	x9, x9, #8
	subs	x12, x12, #1
	b.ne	LBB0_125
	b	LBB0_127
LBB0_126:
	movi	d0, #0000000000000000
	movi	d1, #0000000000000000
LBB0_127:                               ; %L2624
	lsl	x9, x13, #3
	fcmp	s10, #0.0
	b.eq	LBB0_129
; %bb.128:                              ; %L2631
	add	x10, x8, x9
	ldur	d3, [x10, #-8]
	fmul	v2.2s, v10.2s, v3.2s
	fmul	v3.2s, v10.2s, v3.s[1]
	b	LBB0_130
LBB0_129:
	movi	v2.2s, #128, lsl #24
	movi	v3.2s, #128, lsl #24
LBB0_130:                               ; %L2645
	fmla	v2.2s, v1.2s, v12.2s
	fmla	v3.2s, v0.2s, v12.2s
	zip1	v0.2s, v2.2s, v3.2s
	add	x8, x8, x9
	stur	d0, [x8, #-8]
LBB0_131:                               ; %L2670
	add	sp, sp, #1280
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
LBB0_132:                               ; %L4
Lloh0:
	adrp	x0, "l_jl_sym#gemv!#11596.jit"@PAGE
Lloh1:
	add	x0, x0, "l_jl_sym#gemv!#11596.jit"@PAGEOFF
	mov	x1, x3
	bl	_j_throw_vectorized_length_11595
LBB0_133:                               ; %L9
Lloh2:
	adrp	x0, "l_jl_sym#gemv!#11596.jit"@PAGE
Lloh3:
	add	x0, x0, "l_jl_sym#gemv!#11596.jit"@PAGEOFF
	mov	x1, x4
	bl	_j_throw_vectorized_length_11595
	.loh AdrpAdd	Lloh0, Lloh1
	.loh AdrpAdd	Lloh2, Lloh3
                                        ; -- End function
.set "l_jl_sym#gemv!#11596.jit", 4379089112
.set "l_+Core.Tuple#11482.jit", 4575974864
.set "l_+Core.Tuple#11375.jit", 4575981072
.subsections_via_symbols
