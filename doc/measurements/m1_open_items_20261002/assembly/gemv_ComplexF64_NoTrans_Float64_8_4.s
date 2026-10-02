	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	"_julia_gemv_kernel!_7007"      ; -- Begin function julia_gemv_kernel!_7007
	.p2align	2
"_julia_gemv_kernel!_7007":             ; @"julia_gemv_kernel!_7007"
; Function Signature: gemv_kernel!(InnerBLAS.Vectorized{8, 4}, InnerBLAS.UnitStride, InnerBLAS.NoTrans, Float64, Array{Base.Complex{Float64}, 2}, Array{Base.Complex{Float64}, 1}, Float64, Array{Base.Complex{Float64}, 1}, Int64, Int64, Nothing)
; %bb.0:                                ; %top
	;DEBUG_VALUE: gemv_kernel!:α <- $d0
	;DEBUG_VALUE: gemv_kernel!:A <- [$x0+0]
	;DEBUG_VALUE: gemv_kernel!:x <- [$x1+0]
	;DEBUG_VALUE: gemv_kernel!:β <- $d1
	;DEBUG_VALUE: gemv_kernel!:y <- [$x2+0]
	;DEBUG_VALUE: gemv_kernel!:y <- [$x2+0]
	;DEBUG_VALUE: gemv_kernel!:m <- $x3
	;DEBUG_VALUE: gemv_kernel!:m <- $x3
	;DEBUG_VALUE: gemv_kernel!:n <- $x4
	;DEBUG_VALUE: gemv_kernel!:n <- $x4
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
	sub	sp, sp, #1312
	str	xzr, [sp]
                                        ; kill: def $d1 killed $d1 def $q1
	;DEBUG_VALUE: gemv_kernel!:β <- $d1
	;DEBUG_VALUE: gemv_kernel!:x <- [$x1+0]
	;DEBUG_VALUE: gemv_kernel!:A <- [$x0+0]
	;DEBUG_VALUE: gemv_kernel!:α <- $d0
	mov	x8, #4611686018427387904        ; =0x4000000000000000
	cmp	x3, x8
	b.ge	LBB0_119
; %bb.1:                                ; %L6
	;DEBUG_VALUE: gemv_kernel!:α <- $d0
	cmp	x4, x8
	b.ge	LBB0_120
; %bb.2:                                ; %L11
	fmov	d12, d0
	;DEBUG_VALUE: gemv_kernel!:α <- $d12
	ldr	x11, [x0]
	ldr	x10, [x0, #16]
	mul	x8, x3, x4
	lsl	x12, x8, #4
	ldr	x9, [x1]
	ldr	x8, [x2]
	cmp	x12, #256, lsl #12              ; =1048576
	b.lt	LBB0_6
; %bb.3:                                ; %L11
	fcmp	d1, #0.0
	b.ne	LBB0_6
; %bb.4:                                ; %L25
	cmp	x3, #32
	b.ge	LBB0_44
; %bb.5:
	mov	w12, #1                         ; =0x1
	b	LBB0_47
LBB0_6:                                 ; %L645
	cmp	x3, #32
	b.ge	LBB0_16
; %bb.7:
	mov	w2, #1                          ; =0x1
LBB0_8:                                 ; %L865.preheader
	add	x13, x2, #15
	bic	x12, x4, x4, asr #63
	cmp	x13, x3
	b.le	LBB0_26
; %bb.9:
	mov	x17, x2
LBB0_10:                                ; %L1022.preheader
	add	x13, x17, #7
	cmp	x13, x3
	b.le	LBB0_35
; %bb.11:
	mov	x13, x17
LBB0_12:                                ; %L1125
	add	x14, x13, #3
	cmp	x14, x3
	b.gt	LBB0_100
; %bb.13:                               ; %L1129
	cmp	x4, #1
	b.lt	LBB0_95
; %bb.14:                               ; %L1147.preheader
	add	x14, x11, x13, lsl #4
	sub	x14, x14, #16
	lsl	x15, x10, #4
	add	x16, x9, #8
	movi	v0.2d, #0000000000000000
	mov	x17, x12
	movi	v2.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
LBB0_15:                                ; %L1147
                                        ; =>This Inner Loop Header: Depth=1
	ldp	d4, d5, [x16, #-8]
	add	x0, x14, #32
	ld2	{ v6.2d, v7.2d }, [x14], x15
	ld2	{ v16.2d, v17.2d }, [x0]
	fmla	v3.2d, v16.2d, v4.d[0]
	fmla	v20.2d, v6.2d, v4.d[0]
	fmls	v20.2d, v7.2d, v5.d[0]
	fmls	v3.2d, v17.2d, v5.d[0]
	fmla	v2.2d, v16.2d, v5.d[0]
	fmla	v0.2d, v6.2d, v5.d[0]
	fmla	v0.2d, v7.2d, v4.d[0]
	fmla	v2.2d, v17.2d, v4.d[0]
	add	x16, x16, #16
	subs	x17, x17, #1
	b.ne	LBB0_15
	b	LBB0_96
LBB0_16:                                ; %L661.lr.ph
	sub	x12, x8, #16
	add	x13, x9, #8
	add	x14, x11, #256
	lsl	x15, x10, #4
	mov	w1, #1                          ; =0x1
	add	x16, sp, #288
	add	x17, sp, #544
	mov	x0, x8
	stp	q12, q1, [sp, #16]              ; 32-byte Folded Spill
	b	LBB0_19
LBB0_17:                                ; %pass183.3
                                        ;   in Loop: Header=BB0_19 Depth=1
	ldr	q3, [sp, #16]                   ; 16-byte Folded Reload
	str	q0, [sp, #208]                  ; 16-byte Folded Spill
	ldr	q0, [sp, #256]                  ; 16-byte Folded Reload
	fmul	v0.2d, v0.2d, v3.d[0]
	fmul	v1.2d, v31.2d, v3.d[0]
	add	x2, x12, x1, lsl #4
	mov	x5, x2
	st2	{ v0.2d, v1.2d }, [x5], #32
	ldr	q0, [sp, #272]                  ; 16-byte Folded Reload
	fmul	v0.2d, v0.2d, v3.d[0]
	fmul	v1.2d, v10.2d, v3.d[0]
	st2	{ v0.2d, v1.2d }, [x5]
	fmul	v0.2d, v5.2d, v3.d[0]
	fmul	v1.2d, v8.2d, v3.d[0]
	add	x5, x2, #64
	st2	{ v0.2d, v1.2d }, [x5]
	fmul	v0.2d, v25.2d, v3.d[0]
	fmul	v1.2d, v30.2d, v3.d[0]
	add	x5, x2, #96
	st2	{ v0.2d, v1.2d }, [x5]
	fmul	v0.2d, v24.2d, v3.d[0]
	fmul	v1.2d, v28.2d, v3.d[0]
	add	x5, x2, #128
	st2	{ v0.2d, v1.2d }, [x5]
	ldr	q0, [sp, #208]                  ; 16-byte Folded Reload
	fmul	v0.2d, v0.2d, v3.d[0]
	fmul	v1.2d, v12.2d, v3.d[0]
	mov	v12.16b, v3.16b
	add	x5, x2, #160
	st2	{ v0.2d, v1.2d }, [x5]
	fmul	v0.2d, v2.2d, v3.d[0]
	fmul	v1.2d, v27.2d, v3.d[0]
	add	x5, x2, #192
	st2	{ v0.2d, v1.2d }, [x5]
	fmul	v0.2d, v15.2d, v3.d[0]
	fmul	v1.2d, v4.2d, v3.d[0]
	add	x5, x2, #224
	st2	{ v0.2d, v1.2d }, [x5]
	fmul	v0.2d, v13.2d, v3.d[0]
	fmul	v1.2d, v14.2d, v3.d[0]
	add	x5, x2, #256
	st2	{ v0.2d, v1.2d }, [x5]
	fmul	v0.2d, v11.2d, v3.d[0]
	fmul	v1.2d, v21.2d, v3.d[0]
	add	x5, x2, #288
	st2	{ v0.2d, v1.2d }, [x5]
	fmul	v0.2d, v9.2d, v3.d[0]
	fmul	v1.2d, v20.2d, v3.d[0]
	add	x5, x2, #320
	st2	{ v0.2d, v1.2d }, [x5]
	fmul	v0.2d, v29.2d, v3.d[0]
	fmul	v1.2d, v19.2d, v3.d[0]
	add	x5, x2, #352
	st2	{ v0.2d, v1.2d }, [x5]
	fmul	v0.2d, v26.2d, v3.d[0]
	fmul	v1.2d, v7.2d, v3.d[0]
	add	x5, x2, #384
	st2	{ v0.2d, v1.2d }, [x5]
	fmul	v0.2d, v17.2d, v3.d[0]
	fmul	v1.2d, v6.2d, v3.d[0]
	add	x5, x2, #416
	st2	{ v0.2d, v1.2d }, [x5]
	fmul	v0.2d, v23.2d, v3.d[0]
	fmul	v1.2d, v16.2d, v3.d[0]
	add	x5, x2, #448
	st2	{ v0.2d, v1.2d }, [x5]
	fmul	v0.2d, v22.2d, v3.d[0]
	fmul	v1.2d, v18.2d, v3.d[0]
	add	x2, x2, #480
	st2	{ v0.2d, v1.2d }, [x2]
	ldr	q1, [sp, #32]                   ; 16-byte Folded Reload
LBB0_18:                                ; %L862
                                        ;   in Loop: Header=BB0_19 Depth=1
	add	x2, x1, #32
	add	x5, x1, #63
	add	x14, x14, #512
	add	x0, x0, #512
	mov	x1, x2
	cmp	x5, x3
	b.gt	LBB0_8
LBB0_19:                                ; %L661
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_21 Depth 2
                                        ;     Child Loop BB0_25 Depth 2
	movi	v31.2d, #0000000000000000
	cmp	x4, #1
	b.lt	LBB0_22
; %bb.20:                               ; %L695.preheader
                                        ;   in Loop: Header=BB0_19 Depth=1
	mov	x6, x14
	movi	v10.2d, #0000000000000000
	mov	x2, x13
	movi	v8.2d, #0000000000000000
	mov	x5, x4
	movi	v30.2d, #0000000000000000
	movi	v28.2d, #0000000000000000
	movi	v12.2d, #0000000000000000
	movi	v27.2d, #0000000000000000
	movi	v0.2d, #0000000000000000
	stp	q0, q0, [sp, #240]              ; 32-byte Folded Spill
	movi	v14.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	str	q0, [sp, #272]                  ; 16-byte Folded Spill
	movi	v24.2d, #0000000000000000
	movi	v25.2d, #0000000000000000
	str	q0, [sp, #224]                  ; 16-byte Folded Spill
	movi	v2.2d, #0000000000000000
	movi	v15.2d, #0000000000000000
	movi	v13.2d, #0000000000000000
	movi	v11.2d, #0000000000000000
	movi	v9.2d, #0000000000000000
	movi	v29.2d, #0000000000000000
	movi	v26.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v23.2d, #0000000000000000
	mov	x7, x14
	movi	v22.2d, #0000000000000000
LBB0_21:                                ; %L695
                                        ;   Parent Loop BB0_19 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	stp	q17, q23, [sp, #96]             ; 32-byte Folded Spill
	stp	q22, q19, [sp, #128]            ; 32-byte Folded Spill
	stp	q7, q6, [sp, #160]              ; 32-byte Folded Spill
	stp	q16, q18, [sp, #192]            ; 32-byte Folded Spill
	sub	x19, x6, #256
	ld2	{ v4.2d, v5.2d }, [x19]
	ldp	d1, d3, [x2, #-8]
	sub	x19, x6, #224
	ld2	{ v16.2d, v17.2d }, [x19]
	ldp	q23, q22, [sp, #256]            ; 32-byte Folded Reload
	fmla	v23.2d, v4.2d, v1.d[0]
	sub	x19, x6, #192
	ld2	{ v6.2d, v7.2d }, [x19]
	fmla	v22.2d, v16.2d, v1.d[0]
	sub	x19, x6, #160
	ld2	{ v18.2d, v19.2d }, [x19]
	fmla	v24.2d, v6.2d, v1.d[0]
	fmla	v25.2d, v18.2d, v1.d[0]
	fmls	v25.2d, v19.2d, v3.d[0]
	fmls	v24.2d, v7.2d, v3.d[0]
	stp	q24, q25, [sp, #48]             ; 32-byte Folded Spill
	fmls	v22.2d, v17.2d, v3.d[0]
	fmls	v23.2d, v5.2d, v3.d[0]
	stp	q23, q22, [sp, #256]            ; 32-byte Folded Spill
	fmla	v31.2d, v4.2d, v3.d[0]
	fmla	v10.2d, v16.2d, v3.d[0]
	fmla	v8.2d, v6.2d, v3.d[0]
	fmla	v30.2d, v18.2d, v3.d[0]
	fmla	v30.2d, v19.2d, v1.d[0]
	str	q30, [sp, #80]                  ; 16-byte Folded Spill
	fmla	v8.2d, v7.2d, v1.d[0]
	sub	x19, x6, #128
	ld2	{ v6.2d, v7.2d }, [x19]
	fmla	v10.2d, v17.2d, v1.d[0]
	sub	x19, x6, #96
	ld2	{ v18.2d, v19.2d }, [x19]
	fmla	v31.2d, v5.2d, v1.d[0]
	sub	x19, x6, #32
	ld2	{ v16.2d, v17.2d }, [x19]
	fmla	v15.2d, v16.2d, v1.d[0]
	sub	x19, x6, #64
	mov	v5.16b, v9.16b
	mov	v9.16b, v26.16b
	mov	v30.16b, v14.16b
	mov	v26.16b, v20.16b
	mov	v14.16b, v12.16b
	mov	v12.16b, v21.16b
	ld2	{ v20.2d, v21.2d }, [x19]
	fmls	v15.2d, v17.2d, v3.d[0]
	ld2	{ v22.2d, v23.2d }, [x7], x15
	mov	v4.16b, v0.16b
	mov	v0.16b, v2.16b
	mov	v2.16b, v15.16b
	mov	v15.16b, v13.16b
	mov	v13.16b, v10.16b
	mov	v10.16b, v31.16b
	mov	v31.16b, v28.16b
	mov	v28.16b, v27.16b
	ldr	q27, [sp, #240]                 ; 16-byte Folded Reload
	fmla	v27.2d, v16.2d, v3.d[0]
	add	x19, x6, #32
	ld2	{ v24.2d, v25.2d }, [x19]
	fmla	v27.2d, v17.2d, v1.d[0]
	str	q27, [sp, #240]                 ; 16-byte Folded Spill
	mov	v27.16b, v28.16b
	mov	v28.16b, v31.16b
	mov	v31.16b, v10.16b
	mov	v10.16b, v13.16b
	mov	v13.16b, v15.16b
	mov	v15.16b, v2.16b
	mov	v2.16b, v0.16b
	mov	v0.16b, v4.16b
	fmla	v0.2d, v18.2d, v1.d[0]
	fmla	v2.2d, v20.2d, v1.d[0]
	add	x19, x6, #64
	fmls	v2.2d, v21.2d, v3.d[0]
	fmls	v0.2d, v19.2d, v3.d[0]
	fmla	v27.2d, v20.2d, v3.d[0]
	fmla	v27.2d, v21.2d, v1.d[0]
	mov	v21.16b, v12.16b
	mov	v12.16b, v14.16b
	mov	v20.16b, v26.16b
	mov	v14.16b, v30.16b
	mov	v26.16b, v9.16b
	ldr	q30, [sp, #80]                  ; 16-byte Folded Reload
	mov	v9.16b, v5.16b
	ld2	{ v16.2d, v17.2d }, [x19]
	fmla	v12.2d, v18.2d, v3.d[0]
	fmla	v12.2d, v19.2d, v1.d[0]
	ldp	q18, q4, [sp, #208]             ; 32-byte Folded Reload
	add	x19, x6, #96
	fmla	v4.2d, v6.2d, v1.d[0]
	fmls	v4.2d, v7.2d, v3.d[0]
	str	q4, [sp, #224]                  ; 16-byte Folded Spill
	fmla	v28.2d, v6.2d, v3.d[0]
	fmla	v28.2d, v7.2d, v1.d[0]
	fmla	v13.2d, v22.2d, v1.d[0]
	ld2	{ v6.2d, v7.2d }, [x19]
	fmls	v13.2d, v23.2d, v3.d[0]
	fmla	v14.2d, v22.2d, v3.d[0]
	fmla	v14.2d, v23.2d, v1.d[0]
	ldr	q23, [sp, #112]                 ; 16-byte Folded Reload
	ldp	q22, q19, [sp, #128]            ; 32-byte Folded Reload
	add	x19, x6, #192
	fmla	v29.2d, v6.2d, v1.d[0]
	fmls	v29.2d, v7.2d, v3.d[0]
	fmla	v19.2d, v6.2d, v3.d[0]
	fmla	v19.2d, v7.2d, v1.d[0]
	ld2	{ v6.2d, v7.2d }, [x19]
	add	x19, x6, #224
	fmla	v11.2d, v24.2d, v1.d[0]
	fmla	v9.2d, v16.2d, v1.d[0]
	fmls	v9.2d, v17.2d, v3.d[0]
	fmls	v11.2d, v25.2d, v3.d[0]
	fmla	v21.2d, v24.2d, v3.d[0]
	fmla	v20.2d, v16.2d, v3.d[0]
	fmla	v20.2d, v17.2d, v1.d[0]
	ld2	{ v16.2d, v17.2d }, [x19]
	fmla	v21.2d, v25.2d, v1.d[0]
	ldp	q24, q25, [sp, #48]             ; 32-byte Folded Reload
	add	x19, x6, #160
	fmla	v23.2d, v6.2d, v1.d[0]
	fmla	v22.2d, v16.2d, v1.d[0]
	fmls	v22.2d, v17.2d, v3.d[0]
	fmls	v23.2d, v7.2d, v3.d[0]
	fmla	v18.2d, v16.2d, v3.d[0]
	fmla	v18.2d, v17.2d, v1.d[0]
	ldr	q17, [sp, #96]                  ; 16-byte Folded Reload
	ldr	q16, [sp, #192]                 ; 16-byte Folded Reload
	ld2	{ v4.2d, v5.2d }, [x19]
	fmla	v16.2d, v6.2d, v3.d[0]
	fmla	v16.2d, v7.2d, v1.d[0]
	ldp	q7, q6, [sp, #160]              ; 32-byte Folded Reload
	add	x6, x6, #128
	fmla	v17.2d, v4.2d, v1.d[0]
	fmls	v17.2d, v5.2d, v3.d[0]
	fmla	v6.2d, v4.2d, v3.d[0]
	fmla	v6.2d, v5.2d, v1.d[0]
	ld2	{ v4.2d, v5.2d }, [x6]
	fmla	v26.2d, v4.2d, v1.d[0]
	fmls	v26.2d, v5.2d, v3.d[0]
	fmla	v7.2d, v4.2d, v3.d[0]
	fmla	v7.2d, v5.2d, v1.d[0]
	add	x2, x2, #16
	mov	x6, x7
	subs	x5, x5, #1
	b.ne	LBB0_21
	b	LBB0_23
LBB0_22:                                ;   in Loop: Header=BB0_19 Depth=1
	movi	v10.2d, #0000000000000000
	movi	v8.2d, #0000000000000000
	movi	v30.2d, #0000000000000000
	movi	v28.2d, #0000000000000000
	movi	v12.2d, #0000000000000000
	movi	v27.2d, #0000000000000000
	movi	v0.2d, #0000000000000000
	stp	q0, q0, [sp, #240]              ; 32-byte Folded Spill
	movi	v14.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	str	q0, [sp, #272]                  ; 16-byte Folded Spill
	movi	v24.2d, #0000000000000000
	movi	v25.2d, #0000000000000000
	str	q0, [sp, #224]                  ; 16-byte Folded Spill
	movi	v2.2d, #0000000000000000
	movi	v15.2d, #0000000000000000
	movi	v13.2d, #0000000000000000
	movi	v11.2d, #0000000000000000
	movi	v9.2d, #0000000000000000
	movi	v29.2d, #0000000000000000
	movi	v26.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v23.2d, #0000000000000000
	movi	v22.2d, #0000000000000000
LBB0_23:                                ; %L803
                                        ;   in Loop: Header=BB0_19 Depth=1
	stp	q31, q10, [sp, #544]
	stp	q8, q30, [sp, #576]
	stp	q28, q12, [sp, #608]
	ldp	q4, q3, [sp, #240]              ; 32-byte Folded Reload
	stp	q27, q4, [sp, #640]
	stp	q14, q21, [sp, #672]
	stp	q20, q19, [sp, #704]
	stp	q7, q6, [sp, #736]
	stp	q16, q18, [sp, #768]
	ldr	q1, [sp, #272]                  ; 16-byte Folded Reload
	stp	q3, q1, [sp, #288]
	mov	v5.16b, v24.16b
	stp	q24, q25, [sp, #320]
	ldr	q24, [sp, #224]                 ; 16-byte Folded Reload
	stp	q24, q0, [sp, #352]
	stp	q2, q15, [sp, #384]
	stp	q13, q11, [sp, #416]
	stp	q9, q29, [sp, #448]
	stp	q26, q17, [sp, #480]
	ldr	q1, [sp, #32]                   ; 16-byte Folded Reload
	fcmp	d1, #0.0
	stp	q23, q22, [sp, #512]
	b.eq	LBB0_17
; %bb.24:                               ; %pass183.us.preheader
                                        ;   in Loop: Header=BB0_19 Depth=1
	mov	x2, #0                          ; =0x0
	ldp	q12, q1, [sp, #16]              ; 32-byte Folded Reload
LBB0_25:                                ; %pass183.us
                                        ;   Parent Loop BB0_19 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	add	x6, x0, x2, lsl #7
	mov	x5, x6
	ld2	{ v24.2d, v25.2d }, [x5], #32
	add	x7, x6, #64
	ld2	{ v2.2d, v3.2d }, [x7]
	lsl	x19, x2, #6
	add	x20, x16, x19
	ld2	{ v4.2d, v5.2d }, [x5]
	add	x21, x6, #96
	ld2	{ v6.2d, v7.2d }, [x21]
	fmul	v16.2d, v24.2d, v1.d[0]
	fmul	v18.2d, v4.2d, v1.d[0]
	fmul	v20.2d, v2.2d, v1.d[0]
	fmul	v22.2d, v6.2d, v1.d[0]
	fmul	v17.2d, v25.2d, v1.d[0]
	fmul	v21.2d, v3.2d, v1.d[0]
	fmul	v19.2d, v5.2d, v1.d[0]
	fmul	v23.2d, v7.2d, v1.d[0]
	ldp	q0, q5, [x20]
	ldp	q2, q3, [x20, #32]
	add	x19, x17, x19
	fmla	v22.2d, v3.2d, v12.d[0]
	ldp	q4, q3, [x19, #32]
	fmla	v16.2d, v0.2d, v12.d[0]
	fmla	v23.2d, v3.2d, v12.d[0]
	ldp	q3, q0, [x19]
	fmla	v17.2d, v3.2d, v12.d[0]
	st2	{ v16.2d, v17.2d }, [x6]
	fmla	v20.2d, v2.2d, v12.d[0]
	fmla	v21.2d, v4.2d, v12.d[0]
	st2	{ v20.2d, v21.2d }, [x7]
	fmla	v18.2d, v5.2d, v12.d[0]
	fmla	v19.2d, v0.2d, v12.d[0]
	st2	{ v18.2d, v19.2d }, [x5]
	st2	{ v22.2d, v23.2d }, [x21]
	add	x2, x2, #1
	cmp	x2, #4
	b.ne	LBB0_25
	b	LBB0_18
LBB0_26:                                ; %L870.lr.ph
	sub	x13, x8, #16
	add	x14, x11, x2, lsl #4
	add	x14, x14, #112
	lsl	x15, x10, #4
	add	x16, x9, #8
	b	LBB0_29
LBB0_27:                                ; %pass224.1
                                        ;   in Loop: Header=BB0_29 Depth=1
	fmul	v23.2d, v23.2d, v12.d[0]
	fmul	v24.2d, v21.2d, v12.d[0]
	mov	x1, x17
	st2	{ v23.2d, v24.2d }, [x1], #32
	fmul	v21.2d, v22.2d, v12.d[0]
	fmul	v22.2d, v20.2d, v12.d[0]
	st2	{ v21.2d, v22.2d }, [x1]
	fmul	v19.2d, v19.2d, v12.d[0]
	fmul	v20.2d, v18.2d, v12.d[0]
	add	x1, x17, #64
	st2	{ v19.2d, v20.2d }, [x1]
	fmul	v17.2d, v17.2d, v12.d[0]
	fmul	v18.2d, v16.2d, v12.d[0]
	fmul	v16.2d, v7.2d, v12.d[0]
	fmul	v19.2d, v5.2d, v12.d[0]
	fmul	v7.2d, v6.2d, v12.d[0]
	fmul	v4.2d, v4.2d, v12.d[0]
	fmul	v20.2d, v3.2d, v12.d[0]
	fmul	v0.2d, v0.2d, v12.d[0]
	zip2	v3.2d, v4.2d, v0.2d
	fmul	v21.2d, v10.2d, v12.d[0]
	fmul	v2.2d, v2.2d, v12.d[0]
	add	x17, x17, #96
	zip1	v6.2d, v4.2d, v0.2d
	zip2	v5.2d, v7.2d, v2.2d
	zip1	v7.2d, v7.2d, v2.2d
	zip2	v2.2d, v19.2d, v21.2d
	zip1	v4.2d, v19.2d, v21.2d
	zip2	v0.2d, v16.2d, v20.2d
	zip1	v19.2d, v16.2d, v20.2d
	st2	{ v17.2d, v18.2d }, [x17]
LBB0_28:                                ; %L1019
                                        ;   in Loop: Header=BB0_29 Depth=1
	stp	q6, q3, [x0]
	stp	q7, q5, [x0, #32]
	stp	q4, q2, [x0, #64]
	add	x17, x2, #16
	add	x1, x2, #31
	add	x14, x14, #256
	mov	x2, x17
	stp	q19, q0, [x0, #96]
	cmp	x1, x3
	b.gt	LBB0_10
LBB0_29:                                ; %L870
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_31 Depth 2
	cmp	x4, #1
	b.lt	LBB0_32
; %bb.30:                               ; %L896.preheader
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
	movi	v10.2d, #0000000000000000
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
LBB0_31:                                ; %L896
                                        ;   Parent Loop BB0_29 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	sub	x6, x5, #128
	ld2	{ v26.2d, v27.2d }, [x6]
	ldp	d24, d25, [x17, #-8]
	sub	x6, x5, #96
	ld2	{ v28.2d, v29.2d }, [x6]
	sub	x6, x5, #64
	ld2	{ v30.2d, v31.2d }, [x6]
	sub	x6, x5, #32
	ld2	{ v8.2d, v9.2d }, [x6]
	fmla	v23.2d, v26.2d, v24.d[0]
	fmla	v22.2d, v28.2d, v24.d[0]
	fmla	v19.2d, v30.2d, v24.d[0]
	fmla	v17.2d, v8.2d, v24.d[0]
	fmls	v17.2d, v9.2d, v25.d[0]
	fmls	v19.2d, v31.2d, v25.d[0]
	fmls	v22.2d, v29.2d, v25.d[0]
	fmls	v23.2d, v27.2d, v25.d[0]
	fmla	v21.2d, v26.2d, v25.d[0]
	fmla	v20.2d, v28.2d, v25.d[0]
	fmla	v18.2d, v30.2d, v25.d[0]
	fmla	v16.2d, v8.2d, v25.d[0]
	fmla	v16.2d, v9.2d, v24.d[0]
	fmla	v18.2d, v31.2d, v24.d[0]
	ld2	{ v30.2d, v31.2d }, [x1], x15
	fmla	v20.2d, v29.2d, v24.d[0]
	add	x6, x5, #32
	ld2	{ v28.2d, v29.2d }, [x6]
	fmla	v21.2d, v27.2d, v24.d[0]
	add	x6, x5, #64
	ld2	{ v26.2d, v27.2d }, [x6]
	add	x5, x5, #96
	ld2	{ v8.2d, v9.2d }, [x5]
	fmla	v6.2d, v28.2d, v24.d[0]
	fmla	v5.2d, v26.2d, v24.d[0]
	fmla	v7.2d, v8.2d, v24.d[0]
	fmla	v4.2d, v30.2d, v24.d[0]
	fmls	v4.2d, v31.2d, v25.d[0]
	fmls	v7.2d, v9.2d, v25.d[0]
	fmls	v5.2d, v27.2d, v25.d[0]
	fmls	v6.2d, v29.2d, v25.d[0]
	fmla	v2.2d, v28.2d, v25.d[0]
	fmla	v10.2d, v26.2d, v25.d[0]
	add	x17, x17, #16
	mov	x5, x1
	fmla	v3.2d, v8.2d, v25.d[0]
	fmla	v0.2d, v30.2d, v25.d[0]
	fmla	v0.2d, v31.2d, v24.d[0]
	fmla	v3.2d, v9.2d, v24.d[0]
	fmla	v10.2d, v27.2d, v24.d[0]
	fmla	v2.2d, v29.2d, v24.d[0]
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
	movi	v10.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
LBB0_33:                                ; %L960
                                        ;   in Loop: Header=BB0_29 Depth=1
	add	x17, x13, x2, lsl #4
	add	x0, x17, #128
	fcmp	d1, #0.0
	b.eq	LBB0_27
; %bb.34:                               ; %pass224.us.1
                                        ;   in Loop: Header=BB0_29 Depth=1
	mov	x1, x17
	ld2	{ v24.2d, v25.2d }, [x1], #32
	ld2	{ v26.2d, v27.2d }, [x1]
	add	x5, x17, #64
	ld2	{ v28.2d, v29.2d }, [x5]
	add	x6, x17, #96
	ld2	{ v30.2d, v31.2d }, [x6]
	fmul	v8.2d, v24.2d, v1.d[0]
	fmul	v9.2d, v25.2d, v1.d[0]
	fmul	v24.2d, v26.2d, v1.d[0]
	fmul	v25.2d, v27.2d, v1.d[0]
	fmul	v26.2d, v28.2d, v1.d[0]
	fmul	v27.2d, v29.2d, v1.d[0]
	fmul	v28.2d, v30.2d, v1.d[0]
	fmul	v29.2d, v31.2d, v1.d[0]
	fmla	v8.2d, v23.2d, v12.d[0]
	fmla	v9.2d, v21.2d, v12.d[0]
	st2	{ v8.2d, v9.2d }, [x17]
	fmla	v24.2d, v22.2d, v12.d[0]
	fmla	v25.2d, v20.2d, v12.d[0]
	st2	{ v24.2d, v25.2d }, [x1]
	fmla	v26.2d, v19.2d, v12.d[0]
	fmla	v27.2d, v18.2d, v12.d[0]
	st2	{ v26.2d, v27.2d }, [x5]
	fmla	v28.2d, v17.2d, v12.d[0]
	fmla	v29.2d, v16.2d, v12.d[0]
	st2	{ v28.2d, v29.2d }, [x6]
	mov	x17, x0
	ld2	{ v16.2d, v17.2d }, [x17], #32
	ld2	{ v18.2d, v19.2d }, [x17]
	add	x17, x0, #64
	ld2	{ v20.2d, v21.2d }, [x17]
	add	x17, x0, #96
	ld2	{ v22.2d, v23.2d }, [x17]
	fmul	v24.2d, v22.2d, v1.d[0]
	fmul	v22.2d, v23.2d, v1.d[0]
	fmul	v23.2d, v20.2d, v1.d[0]
	fmul	v20.2d, v21.2d, v1.d[0]
	fmul	v21.2d, v16.2d, v1.d[0]
	fmul	v16.2d, v17.2d, v1.d[0]
	fmul	v17.2d, v18.2d, v1.d[0]
	fmul	v18.2d, v19.2d, v1.d[0]
	fmla	v17.2d, v6.2d, v12.d[0]
	fmla	v21.2d, v4.2d, v12.d[0]
	fmla	v23.2d, v5.2d, v12.d[0]
	fmla	v24.2d, v7.2d, v12.d[0]
	fmla	v18.2d, v2.2d, v12.d[0]
	fmla	v16.2d, v0.2d, v12.d[0]
	fmla	v20.2d, v10.2d, v12.d[0]
	fmla	v22.2d, v3.2d, v12.d[0]
	zip2	v0.2d, v24.2d, v22.2d
	zip1	v19.2d, v24.2d, v22.2d
	zip2	v2.2d, v23.2d, v20.2d
	zip1	v4.2d, v23.2d, v20.2d
	zip2	v3.2d, v21.2d, v16.2d
	zip1	v6.2d, v21.2d, v16.2d
	zip2	v5.2d, v17.2d, v18.2d
	zip1	v7.2d, v17.2d, v18.2d
	b	LBB0_28
LBB0_35:                                ; %L1027.lr.ph
	sub	x14, x8, #16
	add	x13, x11, x17, lsl #4
	sub	x15, x13, #16
	lsl	x16, x10, #4
	add	x0, x9, #8
	mov	x13, #-9223372036854775808      ; =0x8000000000000000
	dup	v0.2d, x13
	b	LBB0_38
LBB0_36:                                ; %L1090
                                        ;   in Loop: Header=BB0_38 Depth=1
	add	x1, x14, x13
	mov	x2, x1
	ld2	{ v25.2d, v26.2d }, [x2], #32
	ld2	{ v27.2d, v28.2d }, [x2]
	add	x2, x1, #64
	add	x1, x1, #96
	ld2	{ v29.2d, v30.2d }, [x2]
	ld2	{ v8.2d, v9.2d }, [x1]
	fmul	v21.2d, v25.2d, v1.d[0]
	fmul	v17.2d, v8.2d, v1.d[0]
	fmul	v19.2d, v29.2d, v1.d[0]
	fmul	v23.2d, v27.2d, v1.d[0]
	fmul	v22.2d, v26.2d, v1.d[0]
	fmul	v18.2d, v9.2d, v1.d[0]
	fmul	v20.2d, v30.2d, v1.d[0]
	fmul	v24.2d, v28.2d, v1.d[0]
LBB0_37:                                ; %L1104
                                        ;   in Loop: Header=BB0_38 Depth=1
	fmla	v21.2d, v16.2d, v12.d[0]
	fmla	v22.2d, v4.2d, v12.d[0]
	add	x13, x14, x13
	add	x1, x13, #64
	add	x2, x13, #96
	st2	{ v21.2d, v22.2d }, [x13], #32
	fmla	v23.2d, v6.2d, v12.d[0]
	fmla	v24.2d, v31.2d, v12.d[0]
	st2	{ v23.2d, v24.2d }, [x13]
	fmla	v19.2d, v5.2d, v12.d[0]
	fmla	v20.2d, v3.2d, v12.d[0]
	st2	{ v19.2d, v20.2d }, [x1]
	fmla	v17.2d, v7.2d, v12.d[0]
	fmla	v18.2d, v2.2d, v12.d[0]
	st2	{ v17.2d, v18.2d }, [x2]
	add	x13, x17, #8
	add	x1, x17, #15
	add	x15, x15, #128
	mov	x17, x13
	cmp	x1, x3
	b.gt	LBB0_12
LBB0_38:                                ; %L1027
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_40 Depth 2
	movi	v4.2d, #0000000000000000
	cmp	x4, #1
	b.lt	LBB0_41
; %bb.39:                               ; %L1045.preheader
                                        ;   in Loop: Header=BB0_38 Depth=1
	mov	x13, x0
	movi	v31.2d, #0000000000000000
	mov	x5, x15
	mov	x1, x12
	movi	v3.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	mov	x2, x15
	movi	v7.2d, #0000000000000000
LBB0_40:                                ; %L1045
                                        ;   Parent Loop BB0_38 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	ldp	d17, d18, [x13, #-8]
	ld2	{ v19.2d, v20.2d }, [x2], x16
	add	x6, x5, #32
	ld2	{ v21.2d, v22.2d }, [x6]
	add	x6, x5, #64
	ld2	{ v23.2d, v24.2d }, [x6]
	add	x5, x5, #96
	ld2	{ v25.2d, v26.2d }, [x5]
	fmla	v6.2d, v21.2d, v17.d[0]
	fmla	v5.2d, v23.2d, v17.d[0]
	fmla	v7.2d, v25.2d, v17.d[0]
	fmla	v16.2d, v19.2d, v17.d[0]
	fmls	v16.2d, v20.2d, v18.d[0]
	fmls	v7.2d, v26.2d, v18.d[0]
	fmls	v5.2d, v24.2d, v18.d[0]
	fmls	v6.2d, v22.2d, v18.d[0]
	fmla	v31.2d, v21.2d, v18.d[0]
	fmla	v3.2d, v23.2d, v18.d[0]
	fmla	v2.2d, v25.2d, v18.d[0]
	fmla	v4.2d, v19.2d, v18.d[0]
	fmla	v4.2d, v20.2d, v17.d[0]
	fmla	v2.2d, v26.2d, v17.d[0]
	fmla	v3.2d, v24.2d, v17.d[0]
	fmla	v31.2d, v22.2d, v17.d[0]
	add	x13, x13, #16
	mov	x5, x2
	subs	x1, x1, #1
	b.ne	LBB0_40
	b	LBB0_42
LBB0_41:                                ;   in Loop: Header=BB0_38 Depth=1
	movi	v31.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
LBB0_42:                                ; %L1083
                                        ;   in Loop: Header=BB0_38 Depth=1
	lsl	x13, x17, #4
	fcmp	d1, #0.0
	b.ne	LBB0_36
; %bb.43:                               ;   in Loop: Header=BB0_38 Depth=1
	mov	v21.16b, v0.16b
	mov	v23.16b, v0.16b
	mov	v19.16b, v0.16b
	mov	v17.16b, v0.16b
	mov	v22.16b, v0.16b
	mov	v24.16b, v0.16b
	mov	v20.16b, v0.16b
	mov	v18.16b, v0.16b
	b	LBB0_37
LBB0_44:                                ; %L40.preheader.preheader
	mov	w12, #32                        ; =0x20
	movi	v0.2d, #0000000000000000
	mov	x13, x8
LBB0_45:                                ; %L40.preheader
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
	add	x12, x12, #32
	cmp	x12, x3
	b.le	LBB0_45
; %bb.46:                               ; %L68.preheader.loopexit
	sub	x12, x12, #31
LBB0_47:                                ; %L68.preheader
	add	x13, x12, #7
	cmp	x13, x3
	b.le	LBB0_49
; %bb.48:
	mov	x13, x12
	b	LBB0_51
LBB0_49:                                ; %L73.lr.ph
	add	x13, x8, x12, lsl #4
	sub	x14, x13, #16
	movi	v0.2d, #0000000000000000
LBB0_50:                                ; %L73
                                        ; =>This Inner Loop Header: Depth=1
	stp	q0, q0, [x14, #96]
	stp	q0, q0, [x14, #64]
	stp	q0, q0, [x14, #32]
	add	x13, x12, #8
	add	x15, x12, #15
	stp	q0, q0, [x14], #128
	mov	x12, x13
	cmp	x15, x3
	b.le	LBB0_50
LBB0_51:                                ; %L86
	add	x12, x3, #1
	sub	x14, x12, x13
	cmp	x14, #4
	b.lt	LBB0_53
; %bb.52:                               ; %L90
	add	x14, x8, x13, lsl #4
	movi	v0.2d, #0000000000000000
	stp	q0, q0, [x14, #16]
	stp	q0, q0, [x14, #-16]
	sub	x14, x3, x13
	add	x13, x13, #4
	sub	x14, x14, #3
LBB0_53:                                ; %L102
	cmp	x14, #2
	b.lt	LBB0_55
; %bb.54:                               ; %L107
	add	x14, x8, x13, lsl #4
	movi	v0.2d, #0000000000000000
	stp	q0, q0, [x14, #-16]
	add	x13, x13, #2
LBB0_55:                                ; %L119
	mov	x14, #9223372036854775806       ; =0x7ffffffffffffffe
	sub	x15, x3, x13
	cmp	x15, x14
	b.hi	LBB0_57
; %bb.56:                               ; %L124
	add	x13, x8, x13, lsl #4
	stp	xzr, xzr, [x13, #-16]
LBB0_57:                                ; %L130
	lsl	x13, x10, #4
	cmp	x4, #4
	b.ge	LBB0_62
; %bb.58:
	mov	w20, #1                         ; =0x1
LBB0_59:                                ; %L335.preheader
	cmp	x20, x4
	b.le	LBB0_73
LBB0_60:                                ; %L460.preheader
	cmp	x3, #32
	b.ge	LBB0_82
; %bb.61:
	mov	w10, #1                         ; =0x1
	b	LBB0_85
LBB0_62:                                ; %L136.lr.ph
	sub	x14, x8, #16
	lsl	x15, x10, #6
	sub	x16, x8, #8
	add	x17, x11, #8
	add	x0, x10, x10, lsl #1
	mov	x1, #1152921504606846975        ; =0xfffffffffffffff
	add	x0, x0, x1
	lsl	x1, x10, #2
	neg	x2, x13
	mov	w19, #1                         ; =0x1
	add	x5, sp, #1056
	add	x6, sp, #800
	mov	x7, x11
	b	LBB0_64
LBB0_63:                                ; %L333
                                        ;   in Loop: Header=BB0_64 Depth=1
	add	x20, x19, #4
	add	x21, x19, #7
	add	x7, x7, x15
	add	x0, x0, x1
	mov	x19, x20
	cmp	x21, x4
	b.gt	LBB0_59
LBB0_64:                                ; %L136
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_67 Depth 2
                                        ;       Child Loop BB0_68 Depth 3
                                        ;     Child Loop BB0_72 Depth 2
	add	x20, x9, x19, lsl #4
	sub	x21, x20, #16
	ld1r	{ v0.2d }, [x21]
	str	q0, [sp, #1104]
	str	q0, [sp, #1088]
	str	q0, [sp, #1072]
	str	q0, [sp, #1056]
	mov	x21, x20
	ld1r	{ v0.2d }, [x21], #8
	str	q0, [sp, #1168]
	str	q0, [sp, #1152]
	str	q0, [sp, #1136]
	str	q0, [sp, #1120]
	add	x22, x20, #16
	ld1r	{ v0.2d }, [x22]
	str	q0, [sp, #1232]
	str	q0, [sp, #1216]
	str	q0, [sp, #1200]
	str	q0, [sp, #1184]
	add	x22, x20, #32
	ld1r	{ v0.2d }, [x22]
	str	q0, [sp, #1296]
	str	q0, [sp, #1280]
	str	q0, [sp, #1264]
	str	q0, [sp, #1248]
	sub	x22, x20, #8
	ld1r	{ v0.2d }, [x22]
	stp	q0, q0, [sp, #832]
	stp	q0, q0, [sp, #800]
	ld1r	{ v0.2d }, [x21]
	stp	q0, q0, [sp, #896]
	stp	q0, q0, [sp, #864]
	add	x22, x20, #24
	ld1r	{ v0.2d }, [x22]
	stp	q0, q0, [sp, #960]
	add	x22, x20, #40
	ld1r	{ v1.2d }, [x22]
	stp	q0, q0, [sp, #928]
	str	q1, [sp, #1040]
	stp	q1, q1, [sp, #1008]
	str	q1, [sp, #992]
	cmp	x3, #8
	b.ge	LBB0_66
; %bb.65:                               ;   in Loop: Header=BB0_64 Depth=1
	mov	w24, #1                         ; =0x1
	b	LBB0_70
LBB0_66:                                ; %L191.lr.ph
                                        ;   in Loop: Header=BB0_64 Depth=1
	mov	x22, x7
	mov	w23, #1                         ; =0x1
LBB0_67:                                ; %L191
                                        ;   Parent Loop BB0_64 Depth=1
                                        ; =>  This Loop Header: Depth=2
                                        ;       Child Loop BB0_68 Depth 3
	mov	x25, #0                         ; =0x0
	add	x24, x14, x23, lsl #4
	mov	x26, x24
	ld2	{ v0.2d, v1.2d }, [x26], #32
	ld2	{ v2.2d, v3.2d }, [x26]
	add	x26, x24, #64
	ld2	{ v4.2d, v5.2d }, [x26]
	add	x26, x24, #96
	ld2	{ v6.2d, v7.2d }, [x26]
	mov	x27, x22
	mov	v19.16b, v1.16b
	mov	v18.16b, v3.16b
	mov	v17.16b, v5.16b
	mov	v16.16b, v7.16b
	mov	x26, x22
LBB0_68:                                ; %pass39
                                        ;   Parent Loop BB0_64 Depth=1
                                        ;     Parent Loop BB0_67 Depth=2
                                        ; =>    This Inner Loop Header: Depth=3
	ld2	{ v20.2d, v21.2d }, [x26], x13
	add	x28, x27, #32
	ld2	{ v22.2d, v23.2d }, [x28]
	add	x28, x27, #64
	ld2	{ v24.2d, v25.2d }, [x28]
	add	x27, x27, #96
	ld2	{ v26.2d, v27.2d }, [x27]
	add	x27, x5, x25
	add	x28, x6, x25
	ldp	q29, q28, [x27, #32]
	ldp	q31, q30, [x27]
	fmla	v0.2d, v31.2d, v20.2d
	fmla	v2.2d, v30.2d, v22.2d
	fmla	v4.2d, v29.2d, v24.2d
	fmla	v6.2d, v28.2d, v26.2d
	ldp	q8, q9, [x28, #32]
	ldp	q11, q10, [x28]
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
	add	x25, x25, #64
	mov	x27, x26
	cmp	x25, #256
	b.ne	LBB0_68
; %bb.69:                               ; %L244
                                        ;   in Loop: Header=BB0_67 Depth=2
	mov	v1.16b, v19.16b
	mov	x25, x24
	st2	{ v0.2d, v1.2d }, [x25], #32
	mov	v3.16b, v18.16b
	st2	{ v2.2d, v3.2d }, [x25]
	mov	v5.16b, v17.16b
	add	x25, x24, #64
	st2	{ v4.2d, v5.2d }, [x25]
	mov	v7.16b, v16.16b
	add	x24, x24, #96
	st2	{ v6.2d, v7.2d }, [x24]
	add	x24, x23, #8
	add	x25, x23, #15
	add	x22, x22, #128
	mov	x23, x24
	cmp	x25, x3
	b.le	LBB0_67
LBB0_70:                                ; %L256.preheader
                                        ;   in Loop: Header=BB0_64 Depth=1
	cmp	x24, x3
	b.gt	LBB0_63
; %bb.71:                               ; %L329.preheader
                                        ;   in Loop: Header=BB0_64 Depth=1
	add	x22, x16, x24, lsl #4
	add	x23, x24, x0
	add	x23, x17, x23, lsl #4
LBB0_72:                                ; %L329
                                        ;   Parent Loop BB0_64 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	add	x25, x23, x2
	add	x26, x25, x2
	ldp	d1, d0, [x25, #-8]
	ldp	d3, d2, [x23, #-8]
	ldp	d4, d5, [x20, #32]
	ldp	d6, d7, [x20, #16]
	ldp	d18, d16, [x26, #-8]
	ldp	d23, d17, [x20, #-8]
	ldr	d19, [x21]
	add	x25, x26, x2
	ldp	d21, d20, [x25, #-8]
	ldur	d22, [x20, #-16]
	ldp	d25, d24, [x22, #-8]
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
	stur	d0, [x22, #-8]
	str	d24, [x22], #16
	add	x24, x24, #1
	add	x23, x23, #16
	cmp	x24, x3
	b.le	LBB0_72
	b	LBB0_63
LBB0_73:                                ; %L338.lr.ph
	sub	x14, x20, #1
	mul	x10, x10, x14
	add	x10, x11, x10, lsl #4
	sub	x11, x8, #16
	b	LBB0_75
LBB0_74:                                ; %L457
                                        ;   in Loop: Header=BB0_75 Depth=1
	add	x20, x20, #1
	add	x10, x10, x13
	cmp	x20, x4
	b.gt	LBB0_60
LBB0_75:                                ; %L338
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_78 Depth 2
                                        ;     Child Loop BB0_81 Depth 2
	add	x14, x9, x20, lsl #4
	cmp	x3, #8
	b.ge	LBB0_77
; %bb.76:                               ;   in Loop: Header=BB0_75 Depth=1
	mov	w15, #1                         ; =0x1
	cmp	x15, x3
	b.gt	LBB0_74
	b	LBB0_80
LBB0_77:                                ; %L353.lr.ph
                                        ;   in Loop: Header=BB0_75 Depth=1
	ldp	d0, d1, [x14, #-16]
	mov	x15, x8
	mov	x17, x10
	mov	w16, #8                         ; =0x8
LBB0_78:                                ; %L353
                                        ;   Parent Loop BB0_75 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	mov	x0, x15
	ld2	{ v4.2d, v5.2d }, [x0], #32
	ld2	{ v2.2d, v3.2d }, [x0]
	add	x1, x15, #64
	ld2	{ v6.2d, v7.2d }, [x1]
	add	x2, x15, #96
	ld2	{ v16.2d, v17.2d }, [x2]
	mov	x5, x17
	ld2	{ v18.2d, v19.2d }, [x5], #32
	ld2	{ v20.2d, v21.2d }, [x5]
	add	x5, x17, #64
	ld2	{ v22.2d, v23.2d }, [x5]
	add	x5, x17, #96
	ld2	{ v24.2d, v25.2d }, [x5]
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
	st2	{ v2.2d, v3.2d }, [x0]
	fmla	v7.2d, v22.2d, v1.d[0]
	fmla	v7.2d, v23.2d, v0.d[0]
	st2	{ v6.2d, v7.2d }, [x1]
	fmla	v17.2d, v24.2d, v1.d[0]
	fmla	v17.2d, v25.2d, v0.d[0]
	st2	{ v16.2d, v17.2d }, [x2]
	add	x16, x16, #8
	add	x17, x17, #128
	add	x15, x15, #128
	cmp	x16, x3
	b.le	LBB0_78
; %bb.79:                               ; %L394.preheader.loopexit
                                        ;   in Loop: Header=BB0_75 Depth=1
	sub	x15, x16, #7
	cmp	x15, x3
	b.gt	LBB0_74
LBB0_80:                                ; %L451.lr.ph
                                        ;   in Loop: Header=BB0_75 Depth=1
	lsl	x16, x15, #4
LBB0_81:                                ; %L451
                                        ;   Parent Loop BB0_75 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	add	x17, x11, x16
	add	x0, x10, x16
	ldp	d0, d1, [x0, #-16]
	ldp	d2, d3, [x14, #-16]
	ldp	d5, d4, [x17]
	fmadd	d5, d0, d2, d5
	fmsub	d5, d1, d3, d5
	fmadd	d0, d0, d3, d4
	fmadd	d0, d1, d2, d0
	stp	d5, d0, [x17]
	add	x15, x15, #1
	add	x16, x16, #16
	cmp	x15, x3
	b.le	LBB0_81
	b	LBB0_74
LBB0_82:                                ; %L466.preheader.lr.ph
	add	x10, x8, #256
	mov	w9, #32                         ; =0x20
LBB0_83:                                ; %L466.preheader
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q0, q1, [x10, #-256]
	ldp	q2, q3, [x10, #-224]
	ldp	q4, q5, [x10, #-192]
	ldp	q6, q7, [x10, #-160]
	fmul	v7.2d, v7.2d, v12.d[0]
	fmul	v6.2d, v6.2d, v12.d[0]
	fmul	v5.2d, v5.2d, v12.d[0]
	fmul	v4.2d, v4.2d, v12.d[0]
	fmul	v3.2d, v3.2d, v12.d[0]
	fmul	v2.2d, v2.2d, v12.d[0]
	fmul	v1.2d, v1.2d, v12.d[0]
	fmul	v0.2d, v0.2d, v12.d[0]
	stp	q0, q1, [x10, #-256]
	stp	q2, q3, [x10, #-224]
	stp	q4, q5, [x10, #-192]
	stp	q6, q7, [x10, #-160]
	ldp	q0, q1, [x10, #-128]
	ldp	q2, q3, [x10, #-96]
	ldp	q4, q5, [x10, #-64]
	ldp	q6, q7, [x10, #-32]
	fmul	v7.2d, v7.2d, v12.d[0]
	fmul	v6.2d, v6.2d, v12.d[0]
	fmul	v5.2d, v5.2d, v12.d[0]
	fmul	v4.2d, v4.2d, v12.d[0]
	fmul	v3.2d, v3.2d, v12.d[0]
	fmul	v2.2d, v2.2d, v12.d[0]
	fmul	v1.2d, v1.2d, v12.d[0]
	fmul	v0.2d, v0.2d, v12.d[0]
	stp	q0, q1, [x10, #-128]
	stp	q2, q3, [x10, #-96]
	stp	q4, q5, [x10, #-64]
	stp	q6, q7, [x10, #-32]
	ldp	q0, q1, [x10]
	ldp	q2, q3, [x10, #32]
	ldp	q4, q5, [x10, #64]
	ldp	q6, q7, [x10, #96]
	fmul	v7.2d, v7.2d, v12.d[0]
	fmul	v6.2d, v6.2d, v12.d[0]
	fmul	v5.2d, v5.2d, v12.d[0]
	fmul	v4.2d, v4.2d, v12.d[0]
	fmul	v3.2d, v3.2d, v12.d[0]
	fmul	v2.2d, v2.2d, v12.d[0]
	fmul	v1.2d, v1.2d, v12.d[0]
	fmul	v0.2d, v0.2d, v12.d[0]
	stp	q0, q1, [x10]
	stp	q2, q3, [x10, #32]
	stp	q4, q5, [x10, #64]
	stp	q6, q7, [x10, #96]
	ldp	q0, q1, [x10, #128]
	ldp	q2, q3, [x10, #160]
	ldp	q4, q5, [x10, #192]
	ldp	q6, q7, [x10, #224]
	fmul	v7.2d, v7.2d, v12.d[0]
	fmul	v6.2d, v6.2d, v12.d[0]
	fmul	v5.2d, v5.2d, v12.d[0]
	fmul	v4.2d, v4.2d, v12.d[0]
	fmul	v3.2d, v3.2d, v12.d[0]
	fmul	v2.2d, v2.2d, v12.d[0]
	fmul	v1.2d, v1.2d, v12.d[0]
	fmul	v0.2d, v0.2d, v12.d[0]
	stp	q0, q1, [x10, #128]
	stp	q2, q3, [x10, #160]
	stp	q4, q5, [x10, #192]
	add	x9, x9, #32
	stp	q6, q7, [x10, #224]
	add	x10, x10, #512
	cmp	x9, x3
	b.le	LBB0_83
; %bb.84:                               ; %L507.preheader.loopexit
	sub	x10, x9, #31
LBB0_85:                                ; %L507.preheader
	add	x9, x10, #7
	cmp	x9, x3
	b.le	LBB0_87
; %bb.86:
	mov	x9, x10
	b	LBB0_89
LBB0_87:                                ; %L512.lr.ph
	add	x9, x8, x10, lsl #4
	sub	x11, x9, #16
LBB0_88:                                ; %L512
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q0, q1, [x11]
	ldp	q2, q3, [x11, #32]
	ldp	q4, q5, [x11, #64]
	ldp	q6, q7, [x11, #96]
	fmul	v7.2d, v7.2d, v12.d[0]
	fmul	v6.2d, v6.2d, v12.d[0]
	fmul	v5.2d, v5.2d, v12.d[0]
	fmul	v4.2d, v4.2d, v12.d[0]
	fmul	v3.2d, v3.2d, v12.d[0]
	fmul	v2.2d, v2.2d, v12.d[0]
	fmul	v1.2d, v1.2d, v12.d[0]
	fmul	v0.2d, v0.2d, v12.d[0]
	stp	q0, q1, [x11]
	stp	q2, q3, [x11, #32]
	stp	q4, q5, [x11, #64]
	stp	q6, q7, [x11, #96]
	add	x9, x10, #8
	add	x13, x10, #15
	add	x11, x11, #128
	mov	x10, x9
	cmp	x13, x3
	b.le	LBB0_88
LBB0_89:                                ; %L538
	sub	x10, x12, x9
	cmp	x10, #4
	b.lt	LBB0_91
; %bb.90:                               ; %L542
	add	x10, x8, x9, lsl #4
	ldp	q0, q1, [x10, #16]
	ldp	q2, q3, [x10, #-16]
	fmul	v3.2d, v3.2d, v12.d[0]
	fmul	v2.2d, v2.2d, v12.d[0]
	fmul	v1.2d, v1.2d, v12.d[0]
	fmul	v0.2d, v0.2d, v12.d[0]
	stp	q0, q1, [x10, #16]
	stp	q2, q3, [x10, #-16]
	sub	x10, x3, x9
	add	x9, x9, #4
	sub	x10, x10, #3
LBB0_91:                                ; %L567
	cmp	x10, #2
	b.lt	LBB0_93
; %bb.92:                               ; %L572
	add	x10, x8, x9, lsl #4
	ldp	q0, q1, [x10, #-16]
	fmul	v1.2d, v1.2d, v12.d[0]
	fmul	v0.2d, v0.2d, v12.d[0]
	stp	q0, q1, [x10, #-16]
	add	x9, x9, #2
LBB0_93:                                ; %L597
	mov	x10, #9223372036854775806       ; =0x7ffffffffffffffe
	sub	x11, x3, x9
	cmp	x11, x10
	b.hi	LBB0_118
; %bb.94:                               ; %L631
	add	x8, x8, x9, lsl #4
	ldur	q0, [x8, #-16]
	fmul	v0.2d, v0.2d, v12.d[0]
	stur	q0, [x8, #-16]
	b	LBB0_118
LBB0_95:
	movi	v0.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
LBB0_96:                                ; %L1185
	lsl	x14, x13, #4
	fcmp	d1, #0.0
	b.eq	LBB0_98
; %bb.97:                               ; %L1192
	add	x15, x8, x14
	sub	x16, x15, #16
	ld2	{ v16.2d, v17.2d }, [x16]
	add	x15, x15, #16
	ld2	{ v18.2d, v19.2d }, [x15]
	fmul	v4.2d, v18.2d, v1.d[0]
	fmul	v6.2d, v16.2d, v1.d[0]
	fmul	v5.2d, v19.2d, v1.d[0]
	fmul	v7.2d, v17.2d, v1.d[0]
	b	LBB0_99
LBB0_98:
	mov	x15, #-9223372036854775808      ; =0x8000000000000000
	dup	v6.2d, x15
	mov	v4.16b, v6.16b
	mov	v7.16b, v6.16b
	mov	v5.16b, v6.16b
LBB0_99:                                ; %L1206
	fmla	v4.2d, v3.2d, v12.d[0]
	fmla	v5.2d, v2.2d, v12.d[0]
	fmla	v6.2d, v20.2d, v12.d[0]
	fmla	v7.2d, v0.2d, v12.d[0]
	add	x14, x8, x14
	sub	x15, x14, #16
	st2	{ v6.2d, v7.2d }, [x15]
	add	x14, x14, #16
	st2	{ v4.2d, v5.2d }, [x14]
	add	x13, x13, #4
LBB0_100:                               ; %L1224
	add	x14, x13, #1
	cmp	x14, x3
	b.gt	LBB0_109
; %bb.101:                              ; %L1229
	cmp	x4, #1
	b.lt	LBB0_104
; %bb.102:                              ; %L1247.preheader
	add	x14, x11, x13, lsl #4
	sub	x14, x14, #16
	lsl	x15, x10, #4
	add	x16, x9, #8
	movi	v0.2d, #0000000000000000
	mov	x17, x12
	movi	v6.2d, #0000000000000000
LBB0_103:                               ; %L1247
                                        ; =>This Inner Loop Header: Depth=1
	ldp	d2, d3, [x16, #-8]
	ld2	{ v4.2d, v5.2d }, [x14], x15
	fmla	v6.2d, v4.2d, v2.d[0]
	fmls	v6.2d, v5.2d, v3.d[0]
	fmla	v0.2d, v4.2d, v3.d[0]
	fmla	v0.2d, v5.2d, v2.d[0]
	add	x16, x16, #16
	subs	x17, x17, #1
	b.ne	LBB0_103
	b	LBB0_105
LBB0_104:
	movi	v0.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
LBB0_105:                               ; %L1285
	lsl	x14, x13, #4
	fcmp	d1, #0.0
	b.eq	LBB0_107
; %bb.106:                              ; %L1292
	add	x15, x8, x14
	sub	x15, x15, #16
	ld2	{ v4.2d, v5.2d }, [x15]
	fmul	v2.2d, v4.2d, v1.d[0]
	fmul	v3.2d, v5.2d, v1.d[0]
	b	LBB0_108
LBB0_107:
	mov	x15, #-9223372036854775808      ; =0x8000000000000000
	dup	v2.2d, x15
	mov	v3.16b, v2.16b
LBB0_108:                               ; %L1306
	fmla	v2.2d, v6.2d, v12.d[0]
	fmla	v3.2d, v0.2d, v12.d[0]
	add	x14, x8, x14
	sub	x14, x14, #16
	st2	{ v2.2d, v3.2d }, [x14]
	add	x13, x13, #2
LBB0_109:                               ; %L1324
	cmp	x13, x3
	b.gt	LBB0_118
; %bb.110:                              ; %L1329
	cmp	x4, #1
	b.lt	LBB0_113
; %bb.111:                              ; %L1347.preheader
	add	x11, x11, x13, lsl #4
	sub	x11, x11, #16
	lsl	x10, x10, #4
	add	x9, x9, #8
	movi	d0, #0000000000000000
	movi	d5, #0000000000000000
LBB0_112:                               ; %L1347
                                        ; =>This Inner Loop Header: Depth=1
	ldp	d2, d3, [x9, #-8]
	ldr	q4, [x11]
	fmadd	d5, d4, d2, d5
	fmls	d5, d3, v4.d[1]
	fmadd	d0, d4, d3, d0
	fmla	d0, d2, v4.d[1]
	add	x11, x11, x10
	add	x9, x9, #16
	subs	x12, x12, #1
	b.ne	LBB0_112
	b	LBB0_114
LBB0_113:
	movi	d0, #0000000000000000
	movi	d5, #0000000000000000
LBB0_114:                               ; %L1385
	lsl	x9, x13, #4
	fcmp	d1, #0.0
	b.eq	LBB0_116
; %bb.115:                              ; %L1392
	add	x10, x8, x9
	ldur	q3, [x10, #-16]
	fmul	d2, d1, d3
	fmul	d3, d1, v3.d[1]
	b	LBB0_117
LBB0_116:
	mov	x10, #-9223372036854775808      ; =0x8000000000000000
	fmov	d2, x10
	fmov	d3, d2
LBB0_117:                               ; %L1406
	fmadd	d1, d12, d5, d2
	fmadd	d0, d12, d0, d3
	mov	v1.d[1], v0.d[0]
	add	x8, x8, x9
	stur	q1, [x8, #-16]
LBB0_118:                               ; %L1430
	add	sp, sp, #1312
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
LBB0_119:                               ; %L4
Lloh0:
	adrp	x0, "l_jl_sym#gemv!#7233.jit"@PAGE
Lloh1:
	add	x0, x0, "l_jl_sym#gemv!#7233.jit"@PAGEOFF
	mov	x1, x3
	bl	_j_throw_vectorized_length_7232
LBB0_120:                               ; %L9
Lloh2:
	adrp	x0, "l_jl_sym#gemv!#7233.jit"@PAGE
Lloh3:
	add	x0, x0, "l_jl_sym#gemv!#7233.jit"@PAGEOFF
	mov	x1, x4
	bl	_j_throw_vectorized_length_7232
	.loh AdrpAdd	Lloh0, Lloh1
	.loh AdrpAdd	Lloh2, Lloh3
                                        ; -- End function
	.section	__TEXT,__literal16,16byte_literals
	.p2align	3, 0x0                          ; @"_j_const#1"
"l__j_const#1":
	.space	16

.set "l_jl_sym#gemv!#7233.jit", 4379089112
.set "l_+Core.Tuple#7139.jit", 4575975376
.set "l_+Core.Tuple#7039.jit", 4575981136
.subsections_via_symbols
