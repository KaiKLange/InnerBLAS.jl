	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	"_julia_gemv_kernel!_9786"      ; -- Begin function julia_gemv_kernel!_9786
	.p2align	2
"_julia_gemv_kernel!_9786":             ; @"julia_gemv_kernel!_9786"
; Function Signature: gemv_kernel!(InnerBLAS.Vectorized{16, 2}, InnerBLAS.UnitStride, InnerBLAS.NoTrans, Float32, Array{Base.Complex{Float32}, 2}, Array{Base.Complex{Float32}, 1}, Float32, Array{Base.Complex{Float32}, 1}, Int64, Int64, Nothing)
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
	stp	d11, d10, [sp, #-96]!           ; 16-byte Folded Spill
	stp	d9, d8, [sp, #16]               ; 16-byte Folded Spill
	stp	x24, x23, [sp, #32]             ; 16-byte Folded Spill
	stp	x22, x21, [sp, #48]             ; 16-byte Folded Spill
	stp	x20, x19, [sp, #64]             ; 16-byte Folded Spill
	stp	x29, x30, [sp, #80]             ; 16-byte Folded Spill
                                        ; kill: def $s1 killed $s1 def $q1
	;DEBUG_VALUE: gemv_kernel!:β <- $s1
	;DEBUG_VALUE: gemv_kernel!:x <- [$x1+0]
	;DEBUG_VALUE: gemv_kernel!:A <- [$x0+0]
                                        ; kill: def $s0 killed $s0 def $q0
	;DEBUG_VALUE: gemv_kernel!:α <- $s0
	mov	x8, #4611686018427387904        ; =0x4000000000000000
	cmp	x3, x8
	b.ge	LBB0_118
; %bb.1:                                ; %L6
	cmp	x4, x8
	b.ge	LBB0_119
; %bb.2:                                ; %L11
	ldr	x11, [x0]
	ldr	x10, [x0, #16]
	mul	x8, x3, x4
	lsl	x12, x8, #3
	ldr	x9, [x1]
	ldr	x8, [x2]
	cmp	x12, #256, lsl #12              ; =1048576
	b.lt	LBB0_6
; %bb.3:                                ; %L11
	fcmp	s1, #0.0
	b.ne	LBB0_6
; %bb.4:                                ; %L25
	cmp	x3, #32
	b.ge	LBB0_32
; %bb.5:
	mov	w12, #1                         ; =0x1
	b	LBB0_35
LBB0_6:                                 ; %L1760
	cmp	x3, #32
	b.ge	LBB0_14
; %bb.7:
	mov	w17, #1                         ; =0x1
LBB0_8:                                 ; %L1928.preheader
	add	x12, x17, #15
	cmp	x12, x3
	b.le	LBB0_23
; %bb.9:
	mov	x12, x17
LBB0_10:                                ; %L2030
	add	x13, x12, #7
	cmp	x13, x3
	b.gt	LBB0_90
; %bb.11:                               ; %L2034
	cmp	x4, #1
	b.lt	LBB0_85
; %bb.12:                               ; %L2052.preheader
	bic	x13, x4, x4, asr #63
	add	x14, x11, x12, lsl #3
	sub	x14, x14, #8
	lsl	x15, x10, #3
	add	x16, x9, #4
	movi	v2.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
LBB0_13:                                ; %L2052
                                        ; =>This Inner Loop Header: Depth=1
	ldp	s6, s7, [x16, #-4]
	add	x17, x14, #32
	ld2	{ v16.4s, v17.4s }, [x14], x15
	ld2	{ v18.4s, v19.4s }, [x17]
	fmla	v5.4s, v18.4s, v6.s[0]
	fmla	v3.4s, v16.4s, v6.s[0]
	fmls	v3.4s, v17.4s, v7.s[0]
	fmls	v5.4s, v19.4s, v7.s[0]
	fmla	v4.4s, v18.4s, v7.s[0]
	fmla	v2.4s, v16.4s, v7.s[0]
	fmla	v2.4s, v17.4s, v6.s[0]
	fmla	v4.4s, v19.4s, v6.s[0]
	add	x16, x16, #8
	subs	x13, x13, #1
	b.ne	LBB0_13
	b	LBB0_86
LBB0_14:                                ; %L1776.lr.ph
	sub	x12, x8, #8
	add	x13, x11, #128
	lsl	x14, x10, #3
	add	x15, x9, #4
	mov	w16, #1                         ; =0x1
	b	LBB0_17
LBB0_15:                                ; %pass411.us.1
                                        ;   in Loop: Header=BB0_17 Depth=1
	mov	x1, x17
	ld2	{ v26.4s, v27.4s }, [x1], #32
	ld2	{ v28.4s, v29.4s }, [x1]
	add	x2, x17, #64
	ld2	{ v30.4s, v31.4s }, [x2]
	add	x5, x17, #96
	ld2	{ v8.4s, v9.4s }, [x5]
	fmul	v10.4s, v26.4s, v1.s[0]
	fmul	v11.4s, v27.4s, v1.s[0]
	fmul	v26.4s, v28.4s, v1.s[0]
	fmul	v27.4s, v29.4s, v1.s[0]
	fmul	v28.4s, v30.4s, v1.s[0]
	fmul	v29.4s, v31.4s, v1.s[0]
	fmul	v30.4s, v8.4s, v1.s[0]
	fmul	v31.4s, v9.4s, v1.s[0]
	fmla	v10.4s, v25.4s, v0.s[0]
	fmla	v11.4s, v24.4s, v0.s[0]
	st2	{ v10.4s, v11.4s }, [x17]
	fmla	v26.4s, v23.4s, v0.s[0]
	fmla	v27.4s, v22.4s, v0.s[0]
	st2	{ v26.4s, v27.4s }, [x1]
	fmla	v28.4s, v20.4s, v0.s[0]
	fmla	v29.4s, v21.4s, v0.s[0]
	st2	{ v28.4s, v29.4s }, [x2]
	fmla	v30.4s, v18.4s, v0.s[0]
	fmla	v31.4s, v19.4s, v0.s[0]
	st2	{ v30.4s, v31.4s }, [x5]
	mov	x17, x0
	ld2	{ v18.4s, v19.4s }, [x17], #32
	ld2	{ v20.4s, v21.4s }, [x17]
	add	x17, x0, #64
	ld2	{ v22.4s, v23.4s }, [x17]
	add	x17, x0, #96
	ld2	{ v24.4s, v25.4s }, [x17]
	fmul	v26.4s, v24.4s, v1.s[0]
	fmul	v24.4s, v25.4s, v1.s[0]
	fmul	v25.4s, v22.4s, v1.s[0]
	fmul	v22.4s, v23.4s, v1.s[0]
	fmul	v23.4s, v18.4s, v1.s[0]
	fmul	v18.4s, v19.4s, v1.s[0]
	fmul	v19.4s, v20.4s, v1.s[0]
	fmul	v20.4s, v21.4s, v1.s[0]
	fmla	v19.4s, v16.4s, v0.s[0]
	fmla	v23.4s, v6.4s, v0.s[0]
	fmla	v25.4s, v7.4s, v0.s[0]
	fmla	v26.4s, v17.4s, v0.s[0]
	fmla	v20.4s, v4.4s, v0.s[0]
	fmla	v18.4s, v2.4s, v0.s[0]
	fmla	v22.4s, v3.4s, v0.s[0]
	fmla	v24.4s, v5.4s, v0.s[0]
	zip2	v2.4s, v26.4s, v24.4s
	zip1	v3.4s, v26.4s, v24.4s
	zip2	v4.4s, v25.4s, v22.4s
	zip1	v6.4s, v25.4s, v22.4s
	zip2	v5.4s, v23.4s, v18.4s
	zip1	v16.4s, v23.4s, v18.4s
	zip2	v7.4s, v19.4s, v20.4s
	zip1	v17.4s, v19.4s, v20.4s
LBB0_16:                                ; %L1925
                                        ;   in Loop: Header=BB0_17 Depth=1
	stp	q16, q5, [x0]
	stp	q17, q7, [x0, #32]
	stp	q6, q4, [x0, #64]
	add	x17, x16, #32
	add	x1, x16, #63
	add	x13, x13, #256
	mov	x16, x17
	stp	q3, q2, [x0, #96]
	cmp	x1, x3
	b.gt	LBB0_8
LBB0_17:                                ; %L1776
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_19 Depth 2
	cmp	x4, #1
	b.lt	LBB0_20
; %bb.18:                               ; %L1802.preheader
                                        ;   in Loop: Header=BB0_17 Depth=1
	movi	v24.2d, #0000000000000000
	mov	x17, x15
	movi	v22.2d, #0000000000000000
	mov	x2, x13
	movi	v21.2d, #0000000000000000
	mov	x0, x4
	movi	v19.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	movi	v25.2d, #0000000000000000
	movi	v23.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	mov	x1, x13
	movi	v17.2d, #0000000000000000
LBB0_19:                                ; %L1802
                                        ;   Parent Loop BB0_17 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	sub	x5, x2, #128
	ld2	{ v28.4s, v29.4s }, [x5]
	sub	x5, x2, #96
	ld2	{ v30.4s, v31.4s }, [x5]
	sub	x5, x2, #64
	ld2	{ v8.4s, v9.4s }, [x5]
	sub	x5, x2, #32
	ld2	{ v10.4s, v11.4s }, [x5]
	ldp	s26, s27, [x17, #-4]
	fmla	v25.4s, v28.4s, v26.s[0]
	fmla	v23.4s, v30.4s, v26.s[0]
	fmla	v20.4s, v8.4s, v26.s[0]
	fmla	v18.4s, v10.4s, v26.s[0]
	fmls	v18.4s, v11.4s, v27.s[0]
	fmls	v20.4s, v9.4s, v27.s[0]
	fmls	v23.4s, v31.4s, v27.s[0]
	fmls	v25.4s, v29.4s, v27.s[0]
	fmla	v24.4s, v28.4s, v27.s[0]
	fmla	v22.4s, v30.4s, v27.s[0]
	fmla	v21.4s, v8.4s, v27.s[0]
	fmla	v19.4s, v10.4s, v27.s[0]
	fmla	v19.4s, v11.4s, v26.s[0]
	fmla	v21.4s, v9.4s, v26.s[0]
	ld2	{ v8.4s, v9.4s }, [x1], x14
	fmla	v22.4s, v31.4s, v26.s[0]
	add	x5, x2, #32
	ld2	{ v30.4s, v31.4s }, [x5]
	fmla	v24.4s, v29.4s, v26.s[0]
	add	x5, x2, #64
	ld2	{ v28.4s, v29.4s }, [x5]
	add	x2, x2, #96
	ld2	{ v10.4s, v11.4s }, [x2]
	fmla	v16.4s, v30.4s, v26.s[0]
	fmla	v7.4s, v28.4s, v26.s[0]
	fmla	v17.4s, v10.4s, v26.s[0]
	fmla	v6.4s, v8.4s, v26.s[0]
	fmls	v6.4s, v9.4s, v27.s[0]
	fmls	v17.4s, v11.4s, v27.s[0]
	fmls	v7.4s, v29.4s, v27.s[0]
	fmls	v16.4s, v31.4s, v27.s[0]
	fmla	v4.4s, v30.4s, v27.s[0]
	fmla	v3.4s, v28.4s, v27.s[0]
	fmla	v5.4s, v10.4s, v27.s[0]
	fmla	v2.4s, v8.4s, v27.s[0]
	fmla	v2.4s, v9.4s, v26.s[0]
	fmla	v5.4s, v11.4s, v26.s[0]
	add	x17, x17, #8
	fmla	v3.4s, v29.4s, v26.s[0]
	mov	x2, x1
	fmla	v4.4s, v31.4s, v26.s[0]
	subs	x0, x0, #1
	b.ne	LBB0_19
	b	LBB0_21
LBB0_20:                                ;   in Loop: Header=BB0_17 Depth=1
	movi	v25.2d, #0000000000000000
	movi	v23.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	movi	v24.2d, #0000000000000000
	movi	v22.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
LBB0_21:                                ; %L1866
                                        ;   in Loop: Header=BB0_17 Depth=1
	add	x17, x12, x16, lsl #3
	add	x0, x17, #128
	fcmp	s1, #0.0
	b.ne	LBB0_15
; %bb.22:                               ; %pass411.1
                                        ;   in Loop: Header=BB0_17 Depth=1
	fmul	v25.4s, v25.4s, v0.s[0]
	fmul	v26.4s, v24.4s, v0.s[0]
	mov	x1, x17
	st2	{ v25.4s, v26.4s }, [x1], #32
	fmul	v23.4s, v23.4s, v0.s[0]
	fmul	v24.4s, v22.4s, v0.s[0]
	st2	{ v23.4s, v24.4s }, [x1]
	fmul	v22.4s, v20.4s, v0.s[0]
	fmul	v23.4s, v21.4s, v0.s[0]
	add	x1, x17, #64
	st2	{ v22.4s, v23.4s }, [x1]
	fmul	v20.4s, v18.4s, v0.s[0]
	fmul	v21.4s, v19.4s, v0.s[0]
	add	x17, x17, #96
	fmul	v18.4s, v17.4s, v0.s[0]
	fmul	v19.4s, v7.4s, v0.s[0]
	fmul	v17.4s, v16.4s, v0.s[0]
	fmul	v6.4s, v6.4s, v0.s[0]
	fmul	v22.4s, v5.4s, v0.s[0]
	fmul	v3.4s, v3.4s, v0.s[0]
	fmul	v4.4s, v4.4s, v0.s[0]
	fmul	v2.4s, v2.4s, v0.s[0]
	zip2	v5.4s, v6.4s, v2.4s
	zip1	v16.4s, v6.4s, v2.4s
	zip2	v7.4s, v17.4s, v4.4s
	zip1	v17.4s, v17.4s, v4.4s
	zip2	v4.4s, v19.4s, v3.4s
	zip1	v6.4s, v19.4s, v3.4s
	zip2	v2.4s, v18.4s, v22.4s
	zip1	v3.4s, v18.4s, v22.4s
	st2	{ v20.4s, v21.4s }, [x17]
	b	LBB0_16
LBB0_23:                                ; %L1933.lr.ph
	bic	x13, x4, x4, asr #63
	sub	x14, x8, #8
	add	x12, x11, x17, lsl #3
	sub	x15, x12, #8
	lsl	x16, x10, #3
	add	x0, x9, #4
	b	LBB0_26
LBB0_24:                                ; %L1996
                                        ;   in Loop: Header=BB0_26 Depth=1
	add	x1, x14, x12
	mov	x2, x1
	ld2	{ v26.4s, v27.4s }, [x2], #32
	ld2	{ v28.4s, v29.4s }, [x2]
	add	x2, x1, #64
	add	x1, x1, #96
	ld2	{ v30.4s, v31.4s }, [x2]
	ld2	{ v8.4s, v9.4s }, [x1]
	fmul	v22.4s, v26.4s, v1.s[0]
	fmul	v18.4s, v8.4s, v1.s[0]
	fmul	v20.4s, v30.4s, v1.s[0]
	fmul	v24.4s, v28.4s, v1.s[0]
	fmul	v23.4s, v27.4s, v1.s[0]
	fmul	v19.4s, v9.4s, v1.s[0]
	fmul	v21.4s, v31.4s, v1.s[0]
	fmul	v25.4s, v29.4s, v1.s[0]
LBB0_25:                                ; %L2010
                                        ;   in Loop: Header=BB0_26 Depth=1
	fmla	v22.4s, v17.4s, v0.s[0]
	fmla	v23.4s, v5.4s, v0.s[0]
	add	x12, x14, x12
	add	x1, x12, #64
	add	x2, x12, #96
	st2	{ v22.4s, v23.4s }, [x12], #32
	fmla	v24.4s, v7.4s, v0.s[0]
	fmla	v25.4s, v2.4s, v0.s[0]
	st2	{ v24.4s, v25.4s }, [x12]
	fmla	v20.4s, v6.4s, v0.s[0]
	fmla	v21.4s, v4.4s, v0.s[0]
	st2	{ v20.4s, v21.4s }, [x1]
	fmla	v18.4s, v16.4s, v0.s[0]
	fmla	v19.4s, v3.4s, v0.s[0]
	st2	{ v18.4s, v19.4s }, [x2]
	add	x12, x17, #16
	add	x1, x17, #31
	add	x15, x15, #128
	mov	x17, x12
	cmp	x1, x3
	b.gt	LBB0_10
LBB0_26:                                ; %L1933
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_28 Depth 2
	movi	v5.2d, #0000000000000000
	cmp	x4, #1
	b.lt	LBB0_29
; %bb.27:                               ; %L1951.preheader
                                        ;   in Loop: Header=BB0_26 Depth=1
	mov	x12, x0
	movi	v2.2d, #0000000000000000
	mov	x5, x15
	mov	x1, x13
	movi	v4.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	mov	x2, x15
	movi	v16.2d, #0000000000000000
LBB0_28:                                ; %L1951
                                        ;   Parent Loop BB0_26 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	ldp	s18, s19, [x12, #-4]
	ld2	{ v20.4s, v21.4s }, [x2], x16
	add	x6, x5, #32
	ld2	{ v22.4s, v23.4s }, [x6]
	add	x6, x5, #64
	ld2	{ v24.4s, v25.4s }, [x6]
	add	x5, x5, #96
	ld2	{ v26.4s, v27.4s }, [x5]
	fmla	v7.4s, v22.4s, v18.s[0]
	fmla	v6.4s, v24.4s, v18.s[0]
	fmla	v16.4s, v26.4s, v18.s[0]
	fmla	v17.4s, v20.4s, v18.s[0]
	fmls	v17.4s, v21.4s, v19.s[0]
	fmls	v16.4s, v27.4s, v19.s[0]
	fmls	v6.4s, v25.4s, v19.s[0]
	fmls	v7.4s, v23.4s, v19.s[0]
	fmla	v2.4s, v22.4s, v19.s[0]
	fmla	v4.4s, v24.4s, v19.s[0]
	fmla	v3.4s, v26.4s, v19.s[0]
	fmla	v5.4s, v20.4s, v19.s[0]
	fmla	v5.4s, v21.4s, v18.s[0]
	fmla	v3.4s, v27.4s, v18.s[0]
	fmla	v4.4s, v25.4s, v18.s[0]
	fmla	v2.4s, v23.4s, v18.s[0]
	add	x12, x12, #8
	mov	x5, x2
	subs	x1, x1, #1
	b.ne	LBB0_28
	b	LBB0_30
LBB0_29:                                ;   in Loop: Header=BB0_26 Depth=1
	movi	v2.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
LBB0_30:                                ; %L1989
                                        ;   in Loop: Header=BB0_26 Depth=1
	lsl	x12, x17, #3
	fcmp	s1, #0.0
	b.ne	LBB0_24
; %bb.31:                               ;   in Loop: Header=BB0_26 Depth=1
	movi	v22.4s, #128, lsl #24
	movi	v24.4s, #128, lsl #24
	movi	v20.4s, #128, lsl #24
	movi	v18.4s, #128, lsl #24
	mov	v23.16b, v22.16b
	mov	v25.16b, v22.16b
	mov	v21.16b, v22.16b
	mov	v19.16b, v22.16b
	b	LBB0_25
LBB0_32:                                ; %L40.preheader.preheader
	mov	x12, #0                         ; =0x0
	movi	v1.2d, #0000000000000000
LBB0_33:                                ; %L40.preheader
                                        ; =>This Inner Loop Header: Depth=1
	add	x14, x8, x12, lsl #3
	stp	q1, q1, [x14, #224]
	stp	q1, q1, [x14, #192]
	stp	q1, q1, [x14, #160]
	stp	q1, q1, [x14, #128]
	stp	q1, q1, [x14, #96]
	stp	q1, q1, [x14, #64]
	stp	q1, q1, [x14, #32]
	add	x13, x12, #32
	add	x15, x12, #64
	stp	q1, q1, [x14]
	mov	x12, x13
	cmp	x15, x3
	b.le	LBB0_33
; %bb.34:                               ; %L68.preheader.loopexit
	add	x12, x13, #1
LBB0_35:                                ; %L68.preheader
	add	x13, x12, #15
	cmp	x13, x3
	b.le	LBB0_37
; %bb.36:
	mov	x13, x12
	b	LBB0_39
LBB0_37:                                ; %L73.lr.ph
	add	x13, x8, x12, lsl #3
	sub	x14, x13, #8
	movi	v1.2d, #0000000000000000
LBB0_38:                                ; %L73
                                        ; =>This Inner Loop Header: Depth=1
	stp	q1, q1, [x14, #96]
	stp	q1, q1, [x14, #64]
	stp	q1, q1, [x14, #32]
	add	x13, x12, #16
	add	x15, x12, #31
	stp	q1, q1, [x14], #128
	mov	x12, x13
	cmp	x15, x3
	b.le	LBB0_38
LBB0_39:                                ; %L86
	add	x12, x3, #1
	sub	x14, x12, x13
	cmp	x14, #8
	b.ge	LBB0_50
; %bb.40:                               ; %L102
	cmp	x14, #4
	b.ge	LBB0_51
LBB0_41:                                ; %L119
	cmp	x14, #2
	b.lt	LBB0_43
LBB0_42:                                ; %L124
	add	x14, x8, x13, lsl #3
	stp	xzr, xzr, [x14, #-8]
	add	x13, x13, #2
LBB0_43:                                ; %L136
	mov	x14, #9223372036854775806       ; =0x7ffffffffffffffe
	sub	x15, x3, x13
	cmp	x15, x14
	b.hi	LBB0_45
; %bb.44:                               ; %L141
	add	x13, x8, x13, lsl #3
	stur	xzr, [x13, #-8]
LBB0_45:                                ; %L148
	lsl	x13, x10, #3
	cmp	x4, #2
	b.ge	LBB0_52
; %bb.46:
	mov	w0, #1                          ; =0x1
LBB0_47:                                ; %L765.preheader
	cmp	x0, x4
	b.le	LBB0_61
LBB0_48:                                ; %L1326.preheader
	cmp	x3, #32
	b.ge	LBB0_70
; %bb.49:
	mov	w10, #1                         ; =0x1
	b	LBB0_73
LBB0_50:                                ; %L90
	add	x14, x8, x13, lsl #3
	movi	v1.2d, #0000000000000000
	stur	q1, [x14, #40]
	stur	q1, [x14, #24]
	stur	q1, [x14, #8]
	stur	q1, [x14, #-8]
	sub	x14, x3, x13
	add	x13, x13, #8
	sub	x14, x14, #7
	cmp	x14, #4
	b.lt	LBB0_41
LBB0_51:                                ; %L107
	add	x14, x8, x13, lsl #3
	movi	v1.2d, #0000000000000000
	stur	q1, [x14, #8]
	stur	q1, [x14, #-8]
	sub	x14, x3, x13
	add	x13, x13, #4
	sub	x14, x14, #3
	cmp	x14, #2
	b.lt	LBB0_43
	b	LBB0_42
LBB0_52:                                ; %L154.lr.ph
	lsl	x14, x10, #4
	add	x15, x13, x11
	sub	x15, x15, #8
	mov	w17, #1                         ; =0x1
	mov	x16, x11
	b	LBB0_54
LBB0_53:                                ; %L763
                                        ;   in Loop: Header=BB0_54 Depth=1
	add	x0, x17, #2
	add	x1, x17, #3
	add	x16, x16, x14
	add	x15, x15, x14
	mov	x17, x0
	cmp	x1, x4
	b.gt	LBB0_47
LBB0_54:                                ; %L154
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_57 Depth 2
                                        ;     Child Loop BB0_60 Depth 2
	add	x0, x9, x17, lsl #3
	mov	x1, x0
	ldr	s1, [x1, #4]!
	cmp	x3, #16
	b.ge	LBB0_56
; %bb.55:                               ;   in Loop: Header=BB0_54 Depth=1
	mov	w2, #1                          ; =0x1
	cmp	x2, x3
	b.gt	LBB0_53
	b	LBB0_59
LBB0_56:                                ; %pass28.1.preheader
                                        ;   in Loop: Header=BB0_54 Depth=1
	ldp	s4, s2, [x0, #-4]
	mov	x2, x8
	mov	x6, x16
	mov	w5, #16                         ; =0x10
	ldur	s3, [x0, #-8]
LBB0_57:                                ; %pass28.1
                                        ;   Parent Loop BB0_54 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	mov	x21, x6
	ld2	{ v28.4s, v29.4s }, [x21], x13
	add	x7, x6, #32
	ld2	{ v26.4s, v27.4s }, [x7]
	add	x7, x6, #64
	ld2	{ v22.4s, v23.4s }, [x7]
	add	x7, x6, #96
	ld2	{ v24.4s, v25.4s }, [x7]
	mov	x7, x2
	ld2	{ v16.4s, v17.4s }, [x7], #32
	ld2	{ v5.4s, v6.4s }, [x7]
	add	x19, x2, #64
	ld2	{ v18.4s, v19.4s }, [x19]
	add	x20, x2, #96
	ld2	{ v20.4s, v21.4s }, [x20]
	fmla	v5.4s, v26.4s, v3.s[0]
	fmla	v16.4s, v28.4s, v3.s[0]
	fmls	v5.4s, v27.4s, v4.s[0]
	fmls	v16.4s, v29.4s, v4.s[0]
	fmla	v17.4s, v28.4s, v4.s[0]
	fmla	v17.4s, v29.4s, v3.s[0]
	add	x22, x21, #64
	add	x23, x21, #96
	ld2	{ v28.4s, v29.4s }, [x21], #32
	fmla	v6.4s, v26.4s, v4.s[0]
	fmla	v6.4s, v27.4s, v3.s[0]
	ld2	{ v26.4s, v27.4s }, [x21]
	fmla	v18.4s, v22.4s, v3.s[0]
	fmla	v20.4s, v24.4s, v3.s[0]
	fmls	v20.4s, v25.4s, v4.s[0]
	fmls	v18.4s, v23.4s, v4.s[0]
	fmla	v21.4s, v24.4s, v4.s[0]
	fmla	v19.4s, v22.4s, v4.s[0]
	fmla	v19.4s, v23.4s, v3.s[0]
	fmla	v21.4s, v25.4s, v3.s[0]
	ld2	{ v22.4s, v23.4s }, [x22]
	ld2	{ v24.4s, v25.4s }, [x23]
	fmla	v16.4s, v28.4s, v2.s[0]
	fmla	v5.4s, v26.4s, v2.s[0]
	fmla	v18.4s, v22.4s, v2.s[0]
	fmla	v20.4s, v24.4s, v2.s[0]
	fmls	v20.4s, v25.4s, v1.s[0]
	fmls	v18.4s, v23.4s, v1.s[0]
	fmls	v5.4s, v27.4s, v1.s[0]
	fmls	v16.4s, v29.4s, v1.s[0]
	fmla	v17.4s, v28.4s, v1.s[0]
	fmla	v17.4s, v29.4s, v2.s[0]
	st2	{ v16.4s, v17.4s }, [x2]
	fmla	v6.4s, v26.4s, v1.s[0]
	fmla	v6.4s, v27.4s, v2.s[0]
	st2	{ v5.4s, v6.4s }, [x7]
	fmla	v19.4s, v22.4s, v1.s[0]
	fmla	v19.4s, v23.4s, v2.s[0]
	st2	{ v18.4s, v19.4s }, [x19]
	fmla	v21.4s, v24.4s, v1.s[0]
	fmla	v21.4s, v25.4s, v2.s[0]
	st2	{ v20.4s, v21.4s }, [x20]
	add	x5, x5, #16
	add	x6, x6, #128
	add	x2, x2, #128
	cmp	x5, x3
	b.le	LBB0_57
; %bb.58:                               ; %L250.preheader.loopexit
                                        ;   in Loop: Header=BB0_54 Depth=1
	sub	x2, x5, #15
	cmp	x2, x3
	b.gt	LBB0_53
LBB0_59:                                ; %L759.preheader
                                        ;   in Loop: Header=BB0_54 Depth=1
	lsl	x5, x2, #3
LBB0_60:                                ; %L759
                                        ;   Parent Loop BB0_54 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	add	x6, x15, x5
	ldp	s16, s1, [x0, #-4]
	ldp	s3, s2, [x6]
	ldr	s4, [x1]
	add	x6, x16, x5
	ldp	s6, s5, [x6, #-8]
	ldur	s7, [x0, #-8]
	add	x6, x8, x5
	ldp	s18, s17, [x6, #-8]
	fmadd	s17, s6, s16, s17
	fmadd	s17, s5, s7, s17
	fmadd	s17, s3, s4, s17
	fmadd	s6, s6, s7, s18
	fmsub	s5, s5, s16, s6
	fmadd	s3, s3, s1, s5
	fmadd	s1, s2, s1, s17
	fmsub	s2, s2, s4, s3
	stp	s2, s1, [x6, #-8]
	add	x2, x2, #1
	add	x5, x5, #8
	cmp	x2, x3
	b.le	LBB0_60
	b	LBB0_53
LBB0_61:                                ; %L768.lr.ph
	sub	x14, x0, #1
	mul	x10, x10, x14
	add	x10, x11, x10, lsl #3
	sub	x11, x8, #8
	b	LBB0_63
LBB0_62:                                ; %L1323
                                        ;   in Loop: Header=BB0_63 Depth=1
	add	x0, x0, #1
	add	x10, x10, x13
	cmp	x0, x4
	b.gt	LBB0_48
LBB0_63:                                ; %L768
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_66 Depth 2
                                        ;     Child Loop BB0_69 Depth 2
	add	x14, x9, x0, lsl #3
	cmp	x3, #16
	b.ge	LBB0_65
; %bb.64:                               ;   in Loop: Header=BB0_63 Depth=1
	mov	w15, #1                         ; =0x1
	cmp	x15, x3
	b.gt	LBB0_62
	b	LBB0_68
LBB0_65:                                ; %L783.lr.ph
                                        ;   in Loop: Header=BB0_63 Depth=1
	ldp	s1, s2, [x14, #-8]
	mov	x15, x8
	mov	x17, x10
	mov	w16, #16                        ; =0x10
LBB0_66:                                ; %L783
                                        ;   Parent Loop BB0_63 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	mov	x1, x15
	ld2	{ v5.4s, v6.4s }, [x1], #32
	ld2	{ v3.4s, v4.4s }, [x1]
	add	x2, x15, #64
	ld2	{ v16.4s, v17.4s }, [x2]
	add	x5, x15, #96
	ld2	{ v18.4s, v19.4s }, [x5]
	mov	x6, x17
	ld2	{ v20.4s, v21.4s }, [x6], #32
	ld2	{ v22.4s, v23.4s }, [x6]
	add	x6, x17, #64
	ld2	{ v24.4s, v25.4s }, [x6]
	add	x6, x17, #96
	ld2	{ v26.4s, v27.4s }, [x6]
	fmla	v5.4s, v20.4s, v1.s[0]
	fmla	v3.4s, v22.4s, v1.s[0]
	fmla	v16.4s, v24.4s, v1.s[0]
	fmla	v18.4s, v26.4s, v1.s[0]
	fmls	v18.4s, v27.4s, v2.s[0]
	fmls	v16.4s, v25.4s, v2.s[0]
	fmls	v3.4s, v23.4s, v2.s[0]
	fmls	v5.4s, v21.4s, v2.s[0]
	fmla	v6.4s, v20.4s, v2.s[0]
	fmla	v6.4s, v21.4s, v1.s[0]
	st2	{ v5.4s, v6.4s }, [x15]
	fmla	v4.4s, v22.4s, v2.s[0]
	fmla	v4.4s, v23.4s, v1.s[0]
	st2	{ v3.4s, v4.4s }, [x1]
	fmla	v17.4s, v24.4s, v2.s[0]
	fmla	v17.4s, v25.4s, v1.s[0]
	st2	{ v16.4s, v17.4s }, [x2]
	fmla	v19.4s, v26.4s, v2.s[0]
	fmla	v19.4s, v27.4s, v1.s[0]
	st2	{ v18.4s, v19.4s }, [x5]
	add	x16, x16, #16
	add	x17, x17, #128
	add	x15, x15, #128
	cmp	x16, x3
	b.le	LBB0_66
; %bb.67:                               ; %L824.preheader.loopexit
                                        ;   in Loop: Header=BB0_63 Depth=1
	sub	x15, x16, #15
	cmp	x15, x3
	b.gt	LBB0_62
LBB0_68:                                ; %L1317.lr.ph
                                        ;   in Loop: Header=BB0_63 Depth=1
	lsl	x16, x15, #3
LBB0_69:                                ; %L1317
                                        ;   Parent Loop BB0_63 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	add	x17, x11, x16
	add	x1, x10, x16
	ldp	s1, s2, [x1, #-8]
	ldp	s3, s4, [x14, #-8]
	ldp	s6, s5, [x17]
	fmadd	s6, s1, s3, s6
	fmsub	s6, s2, s4, s6
	fmadd	s1, s1, s4, s5
	fmadd	s1, s2, s3, s1
	stp	s6, s1, [x17]
	add	x15, x15, #1
	add	x16, x16, #8
	cmp	x15, x3
	b.le	LBB0_69
	b	LBB0_62
LBB0_70:                                ; %L1332.preheader.lr.ph
	add	x10, x8, #128
	mov	w9, #32                         ; =0x20
LBB0_71:                                ; %L1332.preheader
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q1, q2, [x10, #-128]
	ldp	q3, q4, [x10, #-96]
	ldp	q5, q6, [x10, #-64]
	ldp	q7, q16, [x10, #-32]
	fmul	v16.4s, v16.4s, v0.s[0]
	fmul	v7.4s, v7.4s, v0.s[0]
	fmul	v6.4s, v6.4s, v0.s[0]
	fmul	v5.4s, v5.4s, v0.s[0]
	fmul	v4.4s, v4.4s, v0.s[0]
	fmul	v3.4s, v3.4s, v0.s[0]
	fmul	v2.4s, v2.4s, v0.s[0]
	fmul	v1.4s, v1.4s, v0.s[0]
	stp	q1, q2, [x10, #-128]
	stp	q3, q4, [x10, #-96]
	stp	q5, q6, [x10, #-64]
	stp	q7, q16, [x10, #-32]
	ldp	q1, q2, [x10]
	ldp	q3, q4, [x10, #32]
	ldp	q5, q6, [x10, #64]
	ldp	q7, q16, [x10, #96]
	fmul	v16.4s, v16.4s, v0.s[0]
	fmul	v7.4s, v7.4s, v0.s[0]
	fmul	v6.4s, v6.4s, v0.s[0]
	fmul	v5.4s, v5.4s, v0.s[0]
	fmul	v4.4s, v4.4s, v0.s[0]
	fmul	v3.4s, v3.4s, v0.s[0]
	fmul	v2.4s, v2.4s, v0.s[0]
	fmul	v1.4s, v1.4s, v0.s[0]
	stp	q1, q2, [x10]
	stp	q3, q4, [x10, #32]
	stp	q5, q6, [x10, #64]
	add	x9, x9, #32
	stp	q7, q16, [x10, #96]
	add	x10, x10, #256
	cmp	x9, x3
	b.le	LBB0_71
; %bb.72:                               ; %L1373.preheader.loopexit
	sub	x10, x9, #31
LBB0_73:                                ; %L1373.preheader
	add	x9, x10, #15
	cmp	x9, x3
	b.le	LBB0_75
; %bb.74:
	mov	x9, x10
	b	LBB0_77
LBB0_75:                                ; %L1378.lr.ph
	add	x9, x8, x10, lsl #3
	sub	x11, x9, #8
LBB0_76:                                ; %L1378
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q1, q2, [x11]
	ldp	q3, q4, [x11, #32]
	ldp	q5, q6, [x11, #64]
	ldp	q7, q16, [x11, #96]
	fmul	v16.4s, v16.4s, v0.s[0]
	fmul	v7.4s, v7.4s, v0.s[0]
	fmul	v6.4s, v6.4s, v0.s[0]
	fmul	v5.4s, v5.4s, v0.s[0]
	fmul	v4.4s, v4.4s, v0.s[0]
	fmul	v3.4s, v3.4s, v0.s[0]
	fmul	v2.4s, v2.4s, v0.s[0]
	fmul	v1.4s, v1.4s, v0.s[0]
	stp	q1, q2, [x11]
	stp	q3, q4, [x11, #32]
	stp	q5, q6, [x11, #64]
	add	x9, x10, #16
	add	x13, x10, #31
	stp	q7, q16, [x11, #96]
	add	x11, x11, #128
	mov	x10, x9
	cmp	x13, x3
	b.le	LBB0_76
LBB0_77:                                ; %L1404
	sub	x10, x12, x9
	cmp	x10, #8
	b.ge	LBB0_83
; %bb.78:                               ; %L1433
	cmp	x10, #4
	b.ge	LBB0_84
LBB0_79:                                ; %L1463
	cmp	x10, #2
	b.lt	LBB0_81
LBB0_80:                                ; %L1468
	add	x10, x8, x9, lsl #3
	ldur	q1, [x10, #-8]
	fmul	v1.4s, v1.4s, v0.s[0]
	stur	q1, [x10, #-8]
	add	x9, x9, #2
LBB0_81:                                ; %L1493
	mov	x10, #9223372036854775806       ; =0x7ffffffffffffffe
	sub	x11, x3, x9
	cmp	x11, x10
	b.hi	LBB0_117
; %bb.82:                               ; %L1745
	add	x8, x8, x9, lsl #3
	ldur	d1, [x8, #-8]
	fmul	v0.2s, v1.2s, v0.s[0]
	stur	d0, [x8, #-8]
	b	LBB0_117
LBB0_83:                                ; %L1408
	add	x10, x8, x9, lsl #3
	ldur	q1, [x10, #24]
	ldur	q2, [x10, #40]
	ldur	q3, [x10, #-8]
	ldur	q4, [x10, #8]
	fmul	v4.4s, v4.4s, v0.s[0]
	fmul	v3.4s, v3.4s, v0.s[0]
	fmul	v2.4s, v2.4s, v0.s[0]
	fmul	v1.4s, v1.4s, v0.s[0]
	stur	q1, [x10, #24]
	stur	q2, [x10, #40]
	stur	q3, [x10, #-8]
	stur	q4, [x10, #8]
	sub	x10, x3, x9
	add	x9, x9, #8
	sub	x10, x10, #7
	cmp	x10, #4
	b.lt	LBB0_79
LBB0_84:                                ; %L1438
	add	x10, x8, x9, lsl #3
	ldur	q1, [x10, #-8]
	ldur	q2, [x10, #8]
	fmul	v2.4s, v2.4s, v0.s[0]
	fmul	v1.4s, v1.4s, v0.s[0]
	stur	q1, [x10, #-8]
	stur	q2, [x10, #8]
	sub	x10, x3, x9
	add	x9, x9, #4
	sub	x10, x10, #3
	cmp	x10, #2
	b.lt	LBB0_81
	b	LBB0_80
LBB0_85:
	movi	v2.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
LBB0_86:                                ; %L2090
	lsl	x13, x12, #3
	fcmp	s1, #0.0
	b.eq	LBB0_88
; %bb.87:                               ; %L2097
	add	x14, x8, x13
	sub	x15, x14, #8
	ld2	{ v18.4s, v19.4s }, [x15]
	add	x14, x14, #24
	ld2	{ v20.4s, v21.4s }, [x14]
	fmul	v6.4s, v20.4s, v1.s[0]
	fmul	v16.4s, v18.4s, v1.s[0]
	fmul	v7.4s, v21.4s, v1.s[0]
	fmul	v17.4s, v19.4s, v1.s[0]
	b	LBB0_89
LBB0_88:
	movi	v16.4s, #128, lsl #24
	movi	v6.4s, #128, lsl #24
	mov	v17.16b, v16.16b
	mov	v7.16b, v16.16b
LBB0_89:                                ; %L2111
	fmla	v6.4s, v5.4s, v0.s[0]
	fmla	v7.4s, v4.4s, v0.s[0]
	fmla	v16.4s, v3.4s, v0.s[0]
	fmla	v17.4s, v2.4s, v0.s[0]
	add	x13, x8, x13
	sub	x14, x13, #8
	st2	{ v16.4s, v17.4s }, [x14]
	add	x13, x13, #24
	st2	{ v6.4s, v7.4s }, [x13]
	add	x12, x12, #8
LBB0_90:                                ; %L2129
	add	x13, x12, #3
	cmp	x13, x3
	b.gt	LBB0_99
; %bb.91:                               ; %L2134
	cmp	x4, #1
	b.lt	LBB0_94
; %bb.92:                               ; %L2152.preheader
	bic	x13, x4, x4, asr #63
	add	x14, x11, x12, lsl #3
	sub	x14, x14, #8
	lsl	x15, x10, #3
	add	x16, x9, #4
	movi	v2.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
LBB0_93:                                ; %L2152
                                        ; =>This Inner Loop Header: Depth=1
	ldp	s4, s5, [x16, #-4]
	ld2	{ v6.4s, v7.4s }, [x14], x15
	fmla	v3.4s, v6.4s, v4.s[0]
	fmls	v3.4s, v7.4s, v5.s[0]
	fmla	v2.4s, v6.4s, v5.s[0]
	fmla	v2.4s, v7.4s, v4.s[0]
	add	x16, x16, #8
	subs	x13, x13, #1
	b.ne	LBB0_93
	b	LBB0_95
LBB0_94:
	movi	v2.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
LBB0_95:                                ; %L2190
	lsl	x13, x12, #3
	fcmp	s1, #0.0
	b.eq	LBB0_97
; %bb.96:                               ; %L2197
	add	x14, x8, x13
	sub	x14, x14, #8
	ld2	{ v6.4s, v7.4s }, [x14]
	fmul	v4.4s, v6.4s, v1.s[0]
	fmul	v5.4s, v7.4s, v1.s[0]
	b	LBB0_98
LBB0_97:
	movi	v4.4s, #128, lsl #24
	mov	v5.16b, v4.16b
LBB0_98:                                ; %L2211
	fmla	v4.4s, v3.4s, v0.s[0]
	fmla	v5.4s, v2.4s, v0.s[0]
	add	x13, x8, x13
	sub	x13, x13, #8
	st2	{ v4.4s, v5.4s }, [x13]
	add	x12, x12, #4
LBB0_99:                                ; %L2229
	add	x13, x12, #1
	cmp	x13, x3
	b.gt	LBB0_108
; %bb.100:                              ; %L2234
	cmp	x4, #1
	b.lt	LBB0_103
; %bb.101:                              ; %L2252.preheader
	bic	x13, x4, x4, asr #63
	add	x14, x11, x12, lsl #3
	sub	x14, x14, #8
	lsl	x15, x10, #3
	add	x16, x9, #4
	movi	d2, #0000000000000000
	movi	d3, #0000000000000000
LBB0_102:                               ; %L2252
                                        ; =>This Inner Loop Header: Depth=1
	ldp	s4, s5, [x16, #-4]
	ld2	{ v6.2s, v7.2s }, [x14], x15
	fmla	v3.2s, v6.2s, v4.s[0]
	fmls	v3.2s, v7.2s, v5.s[0]
	fmla	v2.2s, v6.2s, v5.s[0]
	fmla	v2.2s, v7.2s, v4.s[0]
	add	x16, x16, #8
	subs	x13, x13, #1
	b.ne	LBB0_102
	b	LBB0_104
LBB0_103:
	movi	d2, #0000000000000000
	movi	d3, #0000000000000000
LBB0_104:                               ; %L2290
	lsl	x13, x12, #3
	fcmp	s1, #0.0
	b.eq	LBB0_106
; %bb.105:                              ; %L2297
	add	x14, x8, x13
	sub	x14, x14, #8
	ld2	{ v6.2s, v7.2s }, [x14]
	fmul	v4.2s, v6.2s, v1.s[0]
	fmul	v5.2s, v7.2s, v1.s[0]
	b	LBB0_107
LBB0_106:
	movi	v4.2s, #128, lsl #24
	fmov	d5, d4
LBB0_107:                               ; %L2311
	fmla	v4.2s, v3.2s, v0.s[0]
	fmla	v5.2s, v2.2s, v0.s[0]
	add	x13, x8, x13
	sub	x13, x13, #8
	st2	{ v4.2s, v5.2s }, [x13]
	add	x12, x12, #2
LBB0_108:                               ; %L2329
	cmp	x12, x3
	b.gt	LBB0_117
; %bb.109:                              ; %L2334
	cmp	x4, #1
	b.lt	LBB0_112
; %bb.110:                              ; %L2352.preheader
	bic	x13, x4, x4, asr #63
	add	x11, x11, x12, lsl #3
	sub	x11, x11, #8
	lsl	x10, x10, #3
	add	x9, x9, #4
	movi	d2, #0000000000000000
	movi	d3, #0000000000000000
LBB0_111:                               ; %L2352
                                        ; =>This Inner Loop Header: Depth=1
	ldp	s4, s5, [x9, #-4]
	ldr	d6, [x11]
	fmla	v3.2s, v4.2s, v6.2s
	fmls	v3.2s, v5.2s, v6.s[1]
	fmla	v2.2s, v5.2s, v6.2s
	fmla	v2.2s, v4.2s, v6.s[1]
	add	x11, x11, x10
	add	x9, x9, #8
	subs	x13, x13, #1
	b.ne	LBB0_111
	b	LBB0_113
LBB0_112:
	movi	d2, #0000000000000000
	movi	d3, #0000000000000000
LBB0_113:                               ; %L2390
	lsl	x9, x12, #3
	fcmp	s1, #0.0
	b.eq	LBB0_115
; %bb.114:                              ; %L2397
	add	x10, x8, x9
	ldur	d5, [x10, #-8]
	fmul	v4.2s, v1.2s, v5.2s
	fmul	v1.2s, v1.2s, v5.s[1]
	b	LBB0_116
LBB0_115:
	movi	v4.2s, #128, lsl #24
	movi	v1.2s, #128, lsl #24
LBB0_116:                               ; %L2411
	fmla	v4.2s, v3.2s, v0.2s
	fmla	v1.2s, v2.2s, v0.2s
	zip1	v0.2s, v4.2s, v1.2s
	add	x8, x8, x9
	stur	d0, [x8, #-8]
LBB0_117:                               ; %L2436
	ldp	x29, x30, [sp, #80]             ; 16-byte Folded Reload
	ldp	x20, x19, [sp, #64]             ; 16-byte Folded Reload
	ldp	x22, x21, [sp, #48]             ; 16-byte Folded Reload
	ldp	x24, x23, [sp, #32]             ; 16-byte Folded Reload
	ldp	d9, d8, [sp, #16]               ; 16-byte Folded Reload
	ldp	d11, d10, [sp], #96             ; 16-byte Folded Reload
	ret
LBB0_118:                               ; %L4
Lloh0:
	adrp	x0, "l_jl_sym#gemv!#10000.jit"@PAGE
Lloh1:
	add	x0, x0, "l_jl_sym#gemv!#10000.jit"@PAGEOFF
	mov	x1, x3
	bl	_j_throw_vectorized_length_9999
LBB0_119:                               ; %L9
Lloh2:
	adrp	x0, "l_jl_sym#gemv!#10000.jit"@PAGE
Lloh3:
	add	x0, x0, "l_jl_sym#gemv!#10000.jit"@PAGEOFF
	mov	x1, x4
	bl	_j_throw_vectorized_length_9999
	.loh AdrpAdd	Lloh0, Lloh1
	.loh AdrpAdd	Lloh2, Lloh3
                                        ; -- End function
.set "l_jl_sym#gemv!#10000.jit", 4379089112
.set "l_+Core.Tuple#9818.jit", 4575974864
.subsections_via_symbols
