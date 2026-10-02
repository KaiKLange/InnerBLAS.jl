	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	"_julia_gemv_kernel!_5623"      ; -- Begin function julia_gemv_kernel!_5623
	.p2align	2
"_julia_gemv_kernel!_5623":             ; @"julia_gemv_kernel!_5623"
; Function Signature: gemv_kernel!(InnerBLAS.Vectorized{8, 2}, InnerBLAS.UnitStride, InnerBLAS.NoTrans, Float64, Array{Base.Complex{Float64}, 2}, Array{Base.Complex{Float64}, 1}, Float64, Array{Base.Complex{Float64}, 1}, Int64, Int64, Nothing)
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
	stp	d11, d10, [sp, #-96]!           ; 16-byte Folded Spill
	stp	d9, d8, [sp, #16]               ; 16-byte Folded Spill
	stp	x24, x23, [sp, #32]             ; 16-byte Folded Spill
	stp	x22, x21, [sp, #48]             ; 16-byte Folded Spill
	stp	x20, x19, [sp, #64]             ; 16-byte Folded Spill
	stp	x29, x30, [sp, #80]             ; 16-byte Folded Spill
                                        ; kill: def $d1 killed $d1 def $q1
	;DEBUG_VALUE: gemv_kernel!:β <- $d1
	;DEBUG_VALUE: gemv_kernel!:x <- [$x1+0]
	;DEBUG_VALUE: gemv_kernel!:A <- [$x0+0]
                                        ; kill: def $d0 killed $d0 def $q0
	;DEBUG_VALUE: gemv_kernel!:α <- $d0
	mov	x8, #4611686018427387904        ; =0x4000000000000000
	cmp	x3, x8
	b.ge	LBB0_105
; %bb.1:                                ; %L6
	cmp	x4, x8
	b.ge	LBB0_106
; %bb.2:                                ; %L11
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
	cmp	x3, #16
	b.ge	LBB0_32
; %bb.5:
	mov	w12, #1                         ; =0x1
	b	LBB0_35
LBB0_6:                                 ; %L621
	cmp	x3, #16
	b.ge	LBB0_14
; %bb.7:
	mov	w17, #1                         ; =0x1
LBB0_8:                                 ; %L789.preheader
	add	x12, x17, #7
	cmp	x12, x3
	b.le	LBB0_23
; %bb.9:
	mov	x12, x17
LBB0_10:                                ; %L891
	add	x13, x12, #3
	cmp	x13, x3
	b.gt	LBB0_86
; %bb.11:                               ; %L895
	cmp	x4, #1
	b.lt	LBB0_81
; %bb.12:                               ; %L913.preheader
	bic	x13, x4, x4, asr #63
	add	x14, x11, x12, lsl #4
	sub	x14, x14, #16
	lsl	x15, x10, #4
	add	x16, x9, #8
	movi	v2.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
LBB0_13:                                ; %L913
                                        ; =>This Inner Loop Header: Depth=1
	ldp	d6, d7, [x16, #-8]
	add	x17, x14, #32
	ld2	{ v16.2d, v17.2d }, [x14], x15
	ld2	{ v18.2d, v19.2d }, [x17]
	fmla	v5.2d, v18.2d, v6.d[0]
	fmla	v3.2d, v16.2d, v6.d[0]
	fmls	v3.2d, v17.2d, v7.d[0]
	fmls	v5.2d, v19.2d, v7.d[0]
	fmla	v4.2d, v18.2d, v7.d[0]
	fmla	v2.2d, v16.2d, v7.d[0]
	fmla	v2.2d, v17.2d, v6.d[0]
	fmla	v4.2d, v19.2d, v6.d[0]
	add	x16, x16, #16
	subs	x13, x13, #1
	b.ne	LBB0_13
	b	LBB0_82
LBB0_14:                                ; %L637.lr.ph
	sub	x12, x8, #16
	add	x13, x11, #128
	lsl	x14, x10, #4
	add	x15, x9, #8
	mov	w16, #1                         ; =0x1
	b	LBB0_17
LBB0_15:                                ; %pass159.us.1
                                        ;   in Loop: Header=BB0_17 Depth=1
	mov	x1, x17
	ld2	{ v26.2d, v27.2d }, [x1], #32
	ld2	{ v28.2d, v29.2d }, [x1]
	add	x2, x17, #64
	ld2	{ v30.2d, v31.2d }, [x2]
	add	x5, x17, #96
	ld2	{ v8.2d, v9.2d }, [x5]
	fmul	v10.2d, v26.2d, v1.d[0]
	fmul	v11.2d, v27.2d, v1.d[0]
	fmul	v26.2d, v28.2d, v1.d[0]
	fmul	v27.2d, v29.2d, v1.d[0]
	fmul	v28.2d, v30.2d, v1.d[0]
	fmul	v29.2d, v31.2d, v1.d[0]
	fmul	v30.2d, v8.2d, v1.d[0]
	fmul	v31.2d, v9.2d, v1.d[0]
	fmla	v10.2d, v25.2d, v0.d[0]
	fmla	v11.2d, v22.2d, v0.d[0]
	st2	{ v10.2d, v11.2d }, [x17]
	fmla	v26.2d, v24.2d, v0.d[0]
	fmla	v27.2d, v20.2d, v0.d[0]
	st2	{ v26.2d, v27.2d }, [x1]
	fmla	v28.2d, v23.2d, v0.d[0]
	fmla	v29.2d, v19.2d, v0.d[0]
	st2	{ v28.2d, v29.2d }, [x2]
	fmla	v30.2d, v21.2d, v0.d[0]
	fmla	v31.2d, v18.2d, v0.d[0]
	st2	{ v30.2d, v31.2d }, [x5]
	mov	x17, x0
	ld2	{ v18.2d, v19.2d }, [x17], #32
	ld2	{ v20.2d, v21.2d }, [x17]
	add	x17, x0, #64
	ld2	{ v22.2d, v23.2d }, [x17]
	add	x17, x0, #96
	ld2	{ v24.2d, v25.2d }, [x17]
	fmul	v26.2d, v24.2d, v1.d[0]
	fmul	v24.2d, v25.2d, v1.d[0]
	fmul	v25.2d, v22.2d, v1.d[0]
	fmul	v22.2d, v23.2d, v1.d[0]
	fmul	v23.2d, v18.2d, v1.d[0]
	fmul	v18.2d, v19.2d, v1.d[0]
	fmul	v19.2d, v20.2d, v1.d[0]
	fmul	v20.2d, v21.2d, v1.d[0]
	fmla	v19.2d, v16.2d, v0.d[0]
	fmla	v23.2d, v6.2d, v0.d[0]
	fmla	v25.2d, v7.2d, v0.d[0]
	fmla	v26.2d, v17.2d, v0.d[0]
	fmla	v20.2d, v4.2d, v0.d[0]
	fmla	v18.2d, v2.2d, v0.d[0]
	fmla	v22.2d, v3.2d, v0.d[0]
	fmla	v24.2d, v5.2d, v0.d[0]
	zip2	v2.2d, v26.2d, v24.2d
	zip1	v3.2d, v26.2d, v24.2d
	zip2	v4.2d, v25.2d, v22.2d
	zip1	v6.2d, v25.2d, v22.2d
	zip2	v5.2d, v23.2d, v18.2d
	zip1	v16.2d, v23.2d, v18.2d
	zip2	v7.2d, v19.2d, v20.2d
	zip1	v17.2d, v19.2d, v20.2d
LBB0_16:                                ; %L786
                                        ;   in Loop: Header=BB0_17 Depth=1
	stp	q16, q5, [x0]
	stp	q17, q7, [x0, #32]
	stp	q6, q4, [x0, #64]
	add	x17, x16, #16
	add	x1, x16, #31
	add	x13, x13, #256
	mov	x16, x17
	stp	q3, q2, [x0, #96]
	cmp	x1, x3
	b.gt	LBB0_8
LBB0_17:                                ; %L637
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_19 Depth 2
	cmp	x4, #1
	b.lt	LBB0_20
; %bb.18:                               ; %L663.preheader
                                        ;   in Loop: Header=BB0_17 Depth=1
	movi	v22.2d, #0000000000000000
	mov	x17, x15
	movi	v20.2d, #0000000000000000
	mov	x2, x13
	movi	v19.2d, #0000000000000000
	mov	x0, x4
	movi	v18.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	movi	v25.2d, #0000000000000000
	movi	v24.2d, #0000000000000000
	movi	v23.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	mov	x1, x13
	movi	v17.2d, #0000000000000000
LBB0_19:                                ; %L663
                                        ;   Parent Loop BB0_17 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	sub	x5, x2, #128
	ld2	{ v28.2d, v29.2d }, [x5]
	ldp	d26, d27, [x17, #-8]
	sub	x5, x2, #96
	ld2	{ v30.2d, v31.2d }, [x5]
	sub	x5, x2, #64
	ld2	{ v8.2d, v9.2d }, [x5]
	sub	x5, x2, #32
	ld2	{ v10.2d, v11.2d }, [x5]
	fmla	v25.2d, v28.2d, v26.d[0]
	fmla	v24.2d, v30.2d, v26.d[0]
	fmla	v23.2d, v8.2d, v26.d[0]
	fmla	v21.2d, v10.2d, v26.d[0]
	fmls	v21.2d, v11.2d, v27.d[0]
	fmls	v23.2d, v9.2d, v27.d[0]
	fmls	v24.2d, v31.2d, v27.d[0]
	fmls	v25.2d, v29.2d, v27.d[0]
	fmla	v22.2d, v28.2d, v27.d[0]
	fmla	v20.2d, v30.2d, v27.d[0]
	fmla	v19.2d, v8.2d, v27.d[0]
	fmla	v18.2d, v10.2d, v27.d[0]
	fmla	v18.2d, v11.2d, v26.d[0]
	fmla	v19.2d, v9.2d, v26.d[0]
	ld2	{ v8.2d, v9.2d }, [x1], x14
	fmla	v20.2d, v31.2d, v26.d[0]
	add	x5, x2, #32
	ld2	{ v30.2d, v31.2d }, [x5]
	fmla	v22.2d, v29.2d, v26.d[0]
	add	x5, x2, #64
	ld2	{ v28.2d, v29.2d }, [x5]
	add	x2, x2, #96
	ld2	{ v10.2d, v11.2d }, [x2]
	fmla	v16.2d, v30.2d, v26.d[0]
	fmla	v7.2d, v28.2d, v26.d[0]
	fmla	v17.2d, v10.2d, v26.d[0]
	fmla	v6.2d, v8.2d, v26.d[0]
	fmls	v6.2d, v9.2d, v27.d[0]
	fmls	v17.2d, v11.2d, v27.d[0]
	fmls	v7.2d, v29.2d, v27.d[0]
	fmls	v16.2d, v31.2d, v27.d[0]
	fmla	v4.2d, v30.2d, v27.d[0]
	fmla	v3.2d, v28.2d, v27.d[0]
	add	x17, x17, #16
	mov	x2, x1
	fmla	v5.2d, v10.2d, v27.d[0]
	fmla	v2.2d, v8.2d, v27.d[0]
	fmla	v2.2d, v9.2d, v26.d[0]
	fmla	v5.2d, v11.2d, v26.d[0]
	fmla	v3.2d, v29.2d, v26.d[0]
	fmla	v4.2d, v31.2d, v26.d[0]
	subs	x0, x0, #1
	b.ne	LBB0_19
	b	LBB0_21
LBB0_20:                                ;   in Loop: Header=BB0_17 Depth=1
	movi	v2.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	movi	v22.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	movi	v25.2d, #0000000000000000
	movi	v24.2d, #0000000000000000
	movi	v23.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
LBB0_21:                                ; %L727
                                        ;   in Loop: Header=BB0_17 Depth=1
	add	x17, x12, x16, lsl #4
	add	x0, x17, #128
	fcmp	d1, #0.0
	b.ne	LBB0_15
; %bb.22:                               ; %pass159.1
                                        ;   in Loop: Header=BB0_17 Depth=1
	fmul	v25.2d, v25.2d, v0.d[0]
	fmul	v26.2d, v22.2d, v0.d[0]
	mov	x1, x17
	st2	{ v25.2d, v26.2d }, [x1], #32
	fmul	v24.2d, v24.2d, v0.d[0]
	fmul	v25.2d, v20.2d, v0.d[0]
	st2	{ v24.2d, v25.2d }, [x1]
	fmul	v22.2d, v23.2d, v0.d[0]
	fmul	v23.2d, v19.2d, v0.d[0]
	add	x1, x17, #64
	st2	{ v22.2d, v23.2d }, [x1]
	fmul	v19.2d, v21.2d, v0.d[0]
	fmul	v20.2d, v18.2d, v0.d[0]
	fmul	v18.2d, v17.2d, v0.d[0]
	fmul	v21.2d, v7.2d, v0.d[0]
	fmul	v17.2d, v16.2d, v0.d[0]
	fmul	v6.2d, v6.2d, v0.d[0]
	fmul	v22.2d, v5.2d, v0.d[0]
	fmul	v2.2d, v2.2d, v0.d[0]
	zip2	v5.2d, v6.2d, v2.2d
	fmul	v3.2d, v3.2d, v0.d[0]
	fmul	v4.2d, v4.2d, v0.d[0]
	add	x17, x17, #96
	zip1	v16.2d, v6.2d, v2.2d
	zip2	v7.2d, v17.2d, v4.2d
	zip1	v17.2d, v17.2d, v4.2d
	zip2	v4.2d, v21.2d, v3.2d
	zip1	v6.2d, v21.2d, v3.2d
	zip2	v2.2d, v18.2d, v22.2d
	zip1	v3.2d, v18.2d, v22.2d
	st2	{ v19.2d, v20.2d }, [x17]
	b	LBB0_16
LBB0_23:                                ; %L794.lr.ph
	bic	x13, x4, x4, asr #63
	sub	x14, x8, #16
	add	x12, x11, x17, lsl #4
	sub	x15, x12, #16
	lsl	x16, x10, #4
	add	x0, x9, #8
	mov	x12, #-9223372036854775808      ; =0x8000000000000000
	dup	v2.2d, x12
	b	LBB0_26
LBB0_24:                                ; %L857
                                        ;   in Loop: Header=BB0_26 Depth=1
	add	x1, x14, x12
	mov	x2, x1
	ld2	{ v27.2d, v28.2d }, [x2], #32
	ld2	{ v29.2d, v30.2d }, [x2]
	add	x2, x1, #64
	add	x1, x1, #96
	ld2	{ v8.2d, v9.2d }, [x2]
	ld2	{ v10.2d, v11.2d }, [x1]
	fmul	v23.2d, v27.2d, v1.d[0]
	fmul	v19.2d, v10.2d, v1.d[0]
	fmul	v21.2d, v8.2d, v1.d[0]
	fmul	v25.2d, v29.2d, v1.d[0]
	fmul	v24.2d, v28.2d, v1.d[0]
	fmul	v20.2d, v11.2d, v1.d[0]
	fmul	v22.2d, v9.2d, v1.d[0]
	fmul	v26.2d, v30.2d, v1.d[0]
LBB0_25:                                ; %L871
                                        ;   in Loop: Header=BB0_26 Depth=1
	fmla	v23.2d, v18.2d, v0.d[0]
	fmla	v24.2d, v6.2d, v0.d[0]
	add	x12, x14, x12
	add	x1, x12, #64
	add	x2, x12, #96
	st2	{ v23.2d, v24.2d }, [x12], #32
	fmla	v25.2d, v16.2d, v0.d[0]
	fmla	v26.2d, v3.2d, v0.d[0]
	st2	{ v25.2d, v26.2d }, [x12]
	fmla	v21.2d, v7.2d, v0.d[0]
	fmla	v22.2d, v5.2d, v0.d[0]
	st2	{ v21.2d, v22.2d }, [x1]
	fmla	v19.2d, v17.2d, v0.d[0]
	fmla	v20.2d, v4.2d, v0.d[0]
	st2	{ v19.2d, v20.2d }, [x2]
	add	x12, x17, #8
	add	x1, x17, #15
	add	x15, x15, #128
	mov	x17, x12
	cmp	x1, x3
	b.gt	LBB0_10
LBB0_26:                                ; %L794
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_28 Depth 2
	movi	v6.2d, #0000000000000000
	cmp	x4, #1
	b.lt	LBB0_29
; %bb.27:                               ; %L812.preheader
                                        ;   in Loop: Header=BB0_26 Depth=1
	mov	x12, x0
	movi	v3.2d, #0000000000000000
	mov	x5, x15
	mov	x1, x13
	movi	v5.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	mov	x2, x15
	movi	v17.2d, #0000000000000000
LBB0_28:                                ; %L812
                                        ;   Parent Loop BB0_26 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	ldp	d19, d20, [x12, #-8]
	ld2	{ v21.2d, v22.2d }, [x2], x16
	add	x6, x5, #32
	ld2	{ v23.2d, v24.2d }, [x6]
	add	x6, x5, #64
	ld2	{ v25.2d, v26.2d }, [x6]
	add	x5, x5, #96
	ld2	{ v27.2d, v28.2d }, [x5]
	fmla	v16.2d, v23.2d, v19.d[0]
	fmla	v7.2d, v25.2d, v19.d[0]
	fmla	v17.2d, v27.2d, v19.d[0]
	fmla	v18.2d, v21.2d, v19.d[0]
	fmls	v18.2d, v22.2d, v20.d[0]
	fmls	v17.2d, v28.2d, v20.d[0]
	fmls	v7.2d, v26.2d, v20.d[0]
	fmls	v16.2d, v24.2d, v20.d[0]
	fmla	v3.2d, v23.2d, v20.d[0]
	fmla	v5.2d, v25.2d, v20.d[0]
	fmla	v4.2d, v27.2d, v20.d[0]
	fmla	v6.2d, v21.2d, v20.d[0]
	fmla	v6.2d, v22.2d, v19.d[0]
	fmla	v4.2d, v28.2d, v19.d[0]
	fmla	v5.2d, v26.2d, v19.d[0]
	fmla	v3.2d, v24.2d, v19.d[0]
	add	x12, x12, #16
	mov	x5, x2
	subs	x1, x1, #1
	b.ne	LBB0_28
	b	LBB0_30
LBB0_29:                                ;   in Loop: Header=BB0_26 Depth=1
	movi	v3.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
LBB0_30:                                ; %L850
                                        ;   in Loop: Header=BB0_26 Depth=1
	lsl	x12, x17, #4
	fcmp	d1, #0.0
	b.ne	LBB0_24
; %bb.31:                               ;   in Loop: Header=BB0_26 Depth=1
	mov	v23.16b, v2.16b
	mov	v25.16b, v2.16b
	mov	v21.16b, v2.16b
	mov	v19.16b, v2.16b
	mov	v24.16b, v2.16b
	mov	v26.16b, v2.16b
	mov	v22.16b, v2.16b
	mov	v20.16b, v2.16b
	b	LBB0_25
LBB0_32:                                ; %L40.preheader.preheader
	mov	w12, #16                        ; =0x10
	movi	v1.2d, #0000000000000000
	mov	x13, x8
LBB0_33:                                ; %L40.preheader
                                        ; =>This Inner Loop Header: Depth=1
	stp	q1, q1, [x13, #224]
	stp	q1, q1, [x13, #192]
	stp	q1, q1, [x13, #160]
	stp	q1, q1, [x13, #128]
	stp	q1, q1, [x13, #96]
	stp	q1, q1, [x13, #64]
	stp	q1, q1, [x13, #32]
	stp	q1, q1, [x13], #256
	add	x12, x12, #16
	cmp	x12, x3
	b.le	LBB0_33
; %bb.34:                               ; %L68.preheader.loopexit
	sub	x12, x12, #15
LBB0_35:                                ; %L68.preheader
	add	x13, x12, #7
	cmp	x13, x3
	b.le	LBB0_37
; %bb.36:
	mov	x13, x12
	b	LBB0_39
LBB0_37:                                ; %L73.lr.ph
	add	x13, x8, x12, lsl #4
	sub	x14, x13, #16
	movi	v1.2d, #0000000000000000
LBB0_38:                                ; %L73
                                        ; =>This Inner Loop Header: Depth=1
	stp	q1, q1, [x14, #96]
	stp	q1, q1, [x14, #64]
	stp	q1, q1, [x14, #32]
	add	x13, x12, #8
	add	x15, x12, #15
	stp	q1, q1, [x14], #128
	mov	x12, x13
	cmp	x15, x3
	b.le	LBB0_38
LBB0_39:                                ; %L86
	add	x12, x3, #1
	sub	x14, x12, x13
	cmp	x14, #4
	b.lt	LBB0_41
; %bb.40:                               ; %L90
	add	x14, x8, x13, lsl #4
	movi	v1.2d, #0000000000000000
	stp	q1, q1, [x14, #16]
	stp	q1, q1, [x14, #-16]
	sub	x14, x3, x13
	add	x13, x13, #4
	sub	x14, x14, #3
LBB0_41:                                ; %L102
	cmp	x14, #2
	b.lt	LBB0_43
; %bb.42:                               ; %L107
	add	x14, x8, x13, lsl #4
	movi	v1.2d, #0000000000000000
	stp	q1, q1, [x14, #-16]
	add	x13, x13, #2
LBB0_43:                                ; %L119
	mov	x14, #9223372036854775806       ; =0x7ffffffffffffffe
	sub	x15, x3, x13
	cmp	x15, x14
	b.hi	LBB0_45
; %bb.44:                               ; %L124
	add	x13, x8, x13, lsl #4
	stp	xzr, xzr, [x13, #-16]
LBB0_45:                                ; %L130
	lsl	x13, x10, #4
	cmp	x4, #2
	b.ge	LBB0_50
; %bb.46:
	mov	w1, #1                          ; =0x1
LBB0_47:                                ; %L311.preheader
	cmp	x1, x4
	b.le	LBB0_59
LBB0_48:                                ; %L436.preheader
	cmp	x3, #16
	b.ge	LBB0_68
; %bb.49:
	mov	w10, #1                         ; =0x1
	b	LBB0_71
LBB0_50:                                ; %L136.lr.ph
	sub	x14, x8, #16
	lsl	x15, x10, #5
	add	x16, x13, x11
	sub	x16, x16, #16
	mov	w0, #1                          ; =0x1
	mov	x17, x11
	b	LBB0_52
LBB0_51:                                ; %L309
                                        ;   in Loop: Header=BB0_52 Depth=1
	add	x1, x0, #2
	add	x2, x0, #3
	add	x17, x17, x15
	add	x16, x16, x15
	mov	x0, x1
	cmp	x2, x4
	b.gt	LBB0_47
LBB0_52:                                ; %L136
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_55 Depth 2
                                        ;     Child Loop BB0_58 Depth 2
	add	x1, x9, x0, lsl #4
	cmp	x3, #8
	b.ge	LBB0_54
; %bb.53:                               ;   in Loop: Header=BB0_52 Depth=1
	mov	w2, #1                          ; =0x1
	cmp	x2, x3
	b.gt	LBB0_51
	b	LBB0_57
LBB0_54:                                ; %pass27.1.preheader
                                        ;   in Loop: Header=BB0_52 Depth=1
	ldp	d1, d2, [x1, #-16]
	mov	x2, x8
	mov	x6, x17
	mov	w5, #8                          ; =0x8
	ldp	d3, d4, [x1]
LBB0_55:                                ; %pass27.1
                                        ;   Parent Loop BB0_52 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	mov	x21, x6
	ld2	{ v28.2d, v29.2d }, [x21], x13
	add	x7, x6, #32
	ld2	{ v26.2d, v27.2d }, [x7]
	add	x7, x6, #64
	ld2	{ v22.2d, v23.2d }, [x7]
	add	x7, x6, #96
	ld2	{ v24.2d, v25.2d }, [x7]
	mov	x7, x2
	ld2	{ v16.2d, v17.2d }, [x7], #32
	ld2	{ v5.2d, v6.2d }, [x7]
	add	x19, x2, #64
	ld2	{ v18.2d, v19.2d }, [x19]
	add	x20, x2, #96
	ld2	{ v20.2d, v21.2d }, [x20]
	fmla	v5.2d, v26.2d, v1.d[0]
	fmla	v16.2d, v28.2d, v1.d[0]
	fmls	v5.2d, v27.2d, v2.d[0]
	fmls	v16.2d, v29.2d, v2.d[0]
	fmla	v17.2d, v28.2d, v2.d[0]
	fmla	v17.2d, v29.2d, v1.d[0]
	add	x22, x21, #64
	add	x23, x21, #96
	ld2	{ v28.2d, v29.2d }, [x21], #32
	fmla	v6.2d, v26.2d, v2.d[0]
	fmla	v6.2d, v27.2d, v1.d[0]
	ld2	{ v26.2d, v27.2d }, [x21]
	fmla	v18.2d, v22.2d, v1.d[0]
	fmla	v20.2d, v24.2d, v1.d[0]
	fmls	v20.2d, v25.2d, v2.d[0]
	fmls	v18.2d, v23.2d, v2.d[0]
	fmla	v21.2d, v24.2d, v2.d[0]
	fmla	v19.2d, v22.2d, v2.d[0]
	fmla	v19.2d, v23.2d, v1.d[0]
	fmla	v21.2d, v25.2d, v1.d[0]
	ld2	{ v22.2d, v23.2d }, [x22]
	ld2	{ v24.2d, v25.2d }, [x23]
	fmla	v16.2d, v28.2d, v3.d[0]
	fmla	v5.2d, v26.2d, v3.d[0]
	fmla	v18.2d, v22.2d, v3.d[0]
	fmla	v20.2d, v24.2d, v3.d[0]
	fmls	v20.2d, v25.2d, v4.d[0]
	fmls	v18.2d, v23.2d, v4.d[0]
	fmls	v5.2d, v27.2d, v4.d[0]
	fmls	v16.2d, v29.2d, v4.d[0]
	fmla	v17.2d, v28.2d, v4.d[0]
	fmla	v17.2d, v29.2d, v3.d[0]
	st2	{ v16.2d, v17.2d }, [x2]
	fmla	v6.2d, v26.2d, v4.d[0]
	fmla	v6.2d, v27.2d, v3.d[0]
	st2	{ v5.2d, v6.2d }, [x7]
	fmla	v19.2d, v22.2d, v4.d[0]
	fmla	v19.2d, v23.2d, v3.d[0]
	st2	{ v18.2d, v19.2d }, [x19]
	fmla	v21.2d, v24.2d, v4.d[0]
	fmla	v21.2d, v25.2d, v3.d[0]
	st2	{ v20.2d, v21.2d }, [x20]
	add	x5, x5, #8
	add	x6, x6, #128
	add	x2, x2, #128
	cmp	x5, x3
	b.le	LBB0_55
; %bb.56:                               ; %L232.preheader.loopexit
                                        ;   in Loop: Header=BB0_52 Depth=1
	sub	x2, x5, #7
	cmp	x2, x3
	b.gt	LBB0_51
LBB0_57:                                ; %L305.preheader
                                        ;   in Loop: Header=BB0_52 Depth=1
	lsl	x5, x2, #4
LBB0_58:                                ; %L305
                                        ;   Parent Loop BB0_52 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	add	x6, x16, x5
	add	x7, x17, x5
	ldp	d2, d1, [x6]
	ldp	d4, d3, [x7, #-16]
	lsl	x6, x2, #4
	ldp	q6, q5, [x1, #-16]
	fneg	d7, d3
	ext	v16.16b, v6.16b, v6.16b, #8
	ldr	q17, [x14, x6]
	mov	v7.d[1], v3.d[0]
	fneg	d3, d1
	fmla	v17.2d, v6.2d, v4.d[0]
	fmla	v17.2d, v16.2d, v7.2d
	fmla	v17.2d, v5.2d, v2.d[0]
	mov	v3.d[1], v1.d[0]
	ext	v1.16b, v5.16b, v5.16b, #8
	fmla	v17.2d, v1.2d, v3.2d
	str	q17, [x14, x6]
	add	x2, x2, #1
	add	x5, x5, #16
	cmp	x2, x3
	b.le	LBB0_58
	b	LBB0_51
LBB0_59:                                ; %L314.lr.ph
	sub	x14, x1, #1
	mul	x10, x10, x14
	add	x10, x11, x10, lsl #4
	sub	x11, x8, #16
	b	LBB0_61
LBB0_60:                                ; %L433
                                        ;   in Loop: Header=BB0_61 Depth=1
	add	x1, x1, #1
	add	x10, x10, x13
	cmp	x1, x4
	b.gt	LBB0_48
LBB0_61:                                ; %L314
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_64 Depth 2
                                        ;     Child Loop BB0_67 Depth 2
	add	x14, x9, x1, lsl #4
	cmp	x3, #8
	b.ge	LBB0_63
; %bb.62:                               ;   in Loop: Header=BB0_61 Depth=1
	mov	w15, #1                         ; =0x1
	cmp	x15, x3
	b.gt	LBB0_60
	b	LBB0_66
LBB0_63:                                ; %L329.lr.ph
                                        ;   in Loop: Header=BB0_61 Depth=1
	ldp	d1, d2, [x14, #-16]
	mov	x15, x8
	mov	x17, x10
	mov	w16, #8                         ; =0x8
LBB0_64:                                ; %L329
                                        ;   Parent Loop BB0_61 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	mov	x0, x15
	ld2	{ v5.2d, v6.2d }, [x0], #32
	ld2	{ v3.2d, v4.2d }, [x0]
	add	x2, x15, #64
	ld2	{ v16.2d, v17.2d }, [x2]
	add	x5, x15, #96
	ld2	{ v18.2d, v19.2d }, [x5]
	mov	x6, x17
	ld2	{ v20.2d, v21.2d }, [x6], #32
	ld2	{ v22.2d, v23.2d }, [x6]
	add	x6, x17, #64
	ld2	{ v24.2d, v25.2d }, [x6]
	add	x6, x17, #96
	ld2	{ v26.2d, v27.2d }, [x6]
	fmla	v5.2d, v20.2d, v1.d[0]
	fmla	v3.2d, v22.2d, v1.d[0]
	fmla	v16.2d, v24.2d, v1.d[0]
	fmla	v18.2d, v26.2d, v1.d[0]
	fmls	v18.2d, v27.2d, v2.d[0]
	fmls	v16.2d, v25.2d, v2.d[0]
	fmls	v3.2d, v23.2d, v2.d[0]
	fmls	v5.2d, v21.2d, v2.d[0]
	fmla	v6.2d, v20.2d, v2.d[0]
	fmla	v6.2d, v21.2d, v1.d[0]
	st2	{ v5.2d, v6.2d }, [x15]
	fmla	v4.2d, v22.2d, v2.d[0]
	fmla	v4.2d, v23.2d, v1.d[0]
	st2	{ v3.2d, v4.2d }, [x0]
	fmla	v17.2d, v24.2d, v2.d[0]
	fmla	v17.2d, v25.2d, v1.d[0]
	st2	{ v16.2d, v17.2d }, [x2]
	fmla	v19.2d, v26.2d, v2.d[0]
	fmla	v19.2d, v27.2d, v1.d[0]
	st2	{ v18.2d, v19.2d }, [x5]
	add	x16, x16, #8
	add	x17, x17, #128
	add	x15, x15, #128
	cmp	x16, x3
	b.le	LBB0_64
; %bb.65:                               ; %L370.preheader.loopexit
                                        ;   in Loop: Header=BB0_61 Depth=1
	sub	x15, x16, #7
	cmp	x15, x3
	b.gt	LBB0_60
LBB0_66:                                ; %L427.lr.ph
                                        ;   in Loop: Header=BB0_61 Depth=1
	lsl	x16, x15, #4
LBB0_67:                                ; %L427
                                        ;   Parent Loop BB0_61 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	add	x17, x11, x16
	add	x0, x10, x16
	ldp	d1, d2, [x0, #-16]
	ldp	d3, d4, [x14, #-16]
	ldp	d6, d5, [x17]
	fmadd	d6, d1, d3, d6
	fmsub	d6, d2, d4, d6
	fmadd	d1, d1, d4, d5
	fmadd	d1, d2, d3, d1
	stp	d6, d1, [x17]
	add	x15, x15, #1
	add	x16, x16, #16
	cmp	x15, x3
	b.le	LBB0_67
	b	LBB0_60
LBB0_68:                                ; %L442.preheader.lr.ph
	add	x10, x8, #128
	mov	w9, #16                         ; =0x10
LBB0_69:                                ; %L442.preheader
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q1, q2, [x10, #-128]
	ldp	q3, q4, [x10, #-96]
	ldp	q5, q6, [x10, #-64]
	ldp	q7, q16, [x10, #-32]
	fmul	v16.2d, v16.2d, v0.d[0]
	fmul	v7.2d, v7.2d, v0.d[0]
	fmul	v6.2d, v6.2d, v0.d[0]
	fmul	v5.2d, v5.2d, v0.d[0]
	fmul	v4.2d, v4.2d, v0.d[0]
	fmul	v3.2d, v3.2d, v0.d[0]
	fmul	v2.2d, v2.2d, v0.d[0]
	fmul	v1.2d, v1.2d, v0.d[0]
	stp	q1, q2, [x10, #-128]
	stp	q3, q4, [x10, #-96]
	stp	q5, q6, [x10, #-64]
	stp	q7, q16, [x10, #-32]
	ldp	q1, q2, [x10]
	ldp	q3, q4, [x10, #32]
	ldp	q5, q6, [x10, #64]
	ldp	q7, q16, [x10, #96]
	fmul	v16.2d, v16.2d, v0.d[0]
	fmul	v7.2d, v7.2d, v0.d[0]
	fmul	v6.2d, v6.2d, v0.d[0]
	fmul	v5.2d, v5.2d, v0.d[0]
	fmul	v4.2d, v4.2d, v0.d[0]
	fmul	v3.2d, v3.2d, v0.d[0]
	fmul	v2.2d, v2.2d, v0.d[0]
	fmul	v1.2d, v1.2d, v0.d[0]
	stp	q1, q2, [x10]
	stp	q3, q4, [x10, #32]
	stp	q5, q6, [x10, #64]
	add	x9, x9, #16
	stp	q7, q16, [x10, #96]
	add	x10, x10, #256
	cmp	x9, x3
	b.le	LBB0_69
; %bb.70:                               ; %L483.preheader.loopexit
	sub	x10, x9, #15
LBB0_71:                                ; %L483.preheader
	add	x9, x10, #7
	cmp	x9, x3
	b.le	LBB0_73
; %bb.72:
	mov	x9, x10
	b	LBB0_75
LBB0_73:                                ; %L488.lr.ph
	add	x9, x8, x10, lsl #4
	sub	x11, x9, #16
LBB0_74:                                ; %L488
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q1, q2, [x11]
	ldp	q3, q4, [x11, #32]
	ldp	q5, q6, [x11, #64]
	ldp	q7, q16, [x11, #96]
	fmul	v16.2d, v16.2d, v0.d[0]
	fmul	v7.2d, v7.2d, v0.d[0]
	fmul	v6.2d, v6.2d, v0.d[0]
	fmul	v5.2d, v5.2d, v0.d[0]
	fmul	v4.2d, v4.2d, v0.d[0]
	fmul	v3.2d, v3.2d, v0.d[0]
	fmul	v2.2d, v2.2d, v0.d[0]
	fmul	v1.2d, v1.2d, v0.d[0]
	stp	q1, q2, [x11]
	stp	q3, q4, [x11, #32]
	stp	q5, q6, [x11, #64]
	stp	q7, q16, [x11, #96]
	add	x9, x10, #8
	add	x13, x10, #15
	add	x11, x11, #128
	mov	x10, x9
	cmp	x13, x3
	b.le	LBB0_74
LBB0_75:                                ; %L514
	sub	x10, x12, x9
	cmp	x10, #4
	b.lt	LBB0_77
; %bb.76:                               ; %L518
	add	x10, x8, x9, lsl #4
	ldp	q1, q2, [x10, #16]
	ldp	q3, q4, [x10, #-16]
	fmul	v4.2d, v4.2d, v0.d[0]
	fmul	v3.2d, v3.2d, v0.d[0]
	fmul	v2.2d, v2.2d, v0.d[0]
	fmul	v1.2d, v1.2d, v0.d[0]
	stp	q1, q2, [x10, #16]
	stp	q3, q4, [x10, #-16]
	sub	x10, x3, x9
	add	x9, x9, #4
	sub	x10, x10, #3
LBB0_77:                                ; %L543
	cmp	x10, #2
	b.lt	LBB0_79
; %bb.78:                               ; %L548
	add	x10, x8, x9, lsl #4
	ldp	q1, q2, [x10, #-16]
	fmul	v2.2d, v2.2d, v0.d[0]
	fmul	v1.2d, v1.2d, v0.d[0]
	stp	q1, q2, [x10, #-16]
	add	x9, x9, #2
LBB0_79:                                ; %L573
	mov	x10, #9223372036854775806       ; =0x7ffffffffffffffe
	sub	x11, x3, x9
	cmp	x11, x10
	b.hi	LBB0_104
; %bb.80:                               ; %L607
	add	x8, x8, x9, lsl #4
	ldur	q1, [x8, #-16]
	fmul	v0.2d, v1.2d, v0.d[0]
	stur	q0, [x8, #-16]
	b	LBB0_104
LBB0_81:
	movi	v2.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
LBB0_82:                                ; %L951
	lsl	x13, x12, #4
	fcmp	d1, #0.0
	b.eq	LBB0_84
; %bb.83:                               ; %L958
	add	x14, x8, x13
	sub	x15, x14, #16
	ld2	{ v18.2d, v19.2d }, [x15]
	add	x14, x14, #16
	ld2	{ v20.2d, v21.2d }, [x14]
	fmul	v6.2d, v20.2d, v1.d[0]
	fmul	v16.2d, v18.2d, v1.d[0]
	fmul	v7.2d, v21.2d, v1.d[0]
	fmul	v17.2d, v19.2d, v1.d[0]
	b	LBB0_85
LBB0_84:
	mov	x14, #-9223372036854775808      ; =0x8000000000000000
	dup	v16.2d, x14
	mov	v6.16b, v16.16b
	mov	v17.16b, v16.16b
	mov	v7.16b, v16.16b
LBB0_85:                                ; %L972
	fmla	v6.2d, v5.2d, v0.d[0]
	fmla	v7.2d, v4.2d, v0.d[0]
	fmla	v16.2d, v3.2d, v0.d[0]
	fmla	v17.2d, v2.2d, v0.d[0]
	add	x13, x8, x13
	sub	x14, x13, #16
	st2	{ v16.2d, v17.2d }, [x14]
	add	x13, x13, #16
	st2	{ v6.2d, v7.2d }, [x13]
	add	x12, x12, #4
LBB0_86:                                ; %L990
	add	x13, x12, #1
	cmp	x13, x3
	b.gt	LBB0_95
; %bb.87:                               ; %L995
	cmp	x4, #1
	b.lt	LBB0_90
; %bb.88:                               ; %L1013.preheader
	bic	x13, x4, x4, asr #63
	add	x14, x11, x12, lsl #4
	sub	x14, x14, #16
	lsl	x15, x10, #4
	add	x16, x9, #8
	movi	v2.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
LBB0_89:                                ; %L1013
                                        ; =>This Inner Loop Header: Depth=1
	ldp	d4, d5, [x16, #-8]
	ld2	{ v6.2d, v7.2d }, [x14], x15
	fmla	v3.2d, v6.2d, v4.d[0]
	fmls	v3.2d, v7.2d, v5.d[0]
	fmla	v2.2d, v6.2d, v5.d[0]
	fmla	v2.2d, v7.2d, v4.d[0]
	add	x16, x16, #16
	subs	x13, x13, #1
	b.ne	LBB0_89
	b	LBB0_91
LBB0_90:
	movi	v2.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
LBB0_91:                                ; %L1051
	lsl	x13, x12, #4
	fcmp	d1, #0.0
	b.eq	LBB0_93
; %bb.92:                               ; %L1058
	add	x14, x8, x13
	sub	x14, x14, #16
	ld2	{ v6.2d, v7.2d }, [x14]
	fmul	v4.2d, v6.2d, v1.d[0]
	fmul	v5.2d, v7.2d, v1.d[0]
	b	LBB0_94
LBB0_93:
	mov	x14, #-9223372036854775808      ; =0x8000000000000000
	dup	v4.2d, x14
	mov	v5.16b, v4.16b
LBB0_94:                                ; %L1072
	fmla	v4.2d, v3.2d, v0.d[0]
	fmla	v5.2d, v2.2d, v0.d[0]
	add	x13, x8, x13
	sub	x13, x13, #16
	st2	{ v4.2d, v5.2d }, [x13]
	add	x12, x12, #2
LBB0_95:                                ; %L1090
	cmp	x12, x3
	b.gt	LBB0_104
; %bb.96:                               ; %L1095
	cmp	x4, #1
	b.lt	LBB0_99
; %bb.97:                               ; %L1113.preheader
	bic	x13, x4, x4, asr #63
	add	x11, x11, x12, lsl #4
	sub	x11, x11, #16
	lsl	x10, x10, #4
	add	x9, x9, #8
	movi	d2, #0000000000000000
	movi	d3, #0000000000000000
LBB0_98:                                ; %L1113
                                        ; =>This Inner Loop Header: Depth=1
	ldp	d4, d5, [x9, #-8]
	ldr	q6, [x11]
	fmadd	d3, d6, d4, d3
	fmls	d3, d5, v6.d[1]
	fmadd	d2, d6, d5, d2
	fmla	d2, d4, v6.d[1]
	add	x11, x11, x10
	add	x9, x9, #16
	subs	x13, x13, #1
	b.ne	LBB0_98
	b	LBB0_100
LBB0_99:
	movi	d2, #0000000000000000
	movi	d3, #0000000000000000
LBB0_100:                               ; %L1151
	lsl	x9, x12, #4
	fcmp	d1, #0.0
	b.eq	LBB0_102
; %bb.101:                              ; %L1158
	add	x10, x8, x9
	ldur	q5, [x10, #-16]
	fmul	d4, d1, d5
	fmul	d1, d1, v5.d[1]
	b	LBB0_103
LBB0_102:
	mov	x10, #-9223372036854775808      ; =0x8000000000000000
	fmov	d4, x10
	fmov	d1, d4
LBB0_103:                               ; %L1172
	fmadd	d3, d0, d3, d4
	fmadd	d0, d0, d2, d1
	mov	v3.d[1], v0.d[0]
	add	x8, x8, x9
	stur	q3, [x8, #-16]
LBB0_104:                               ; %L1196
	ldp	x29, x30, [sp, #80]             ; 16-byte Folded Reload
	ldp	x20, x19, [sp, #64]             ; 16-byte Folded Reload
	ldp	x22, x21, [sp, #48]             ; 16-byte Folded Reload
	ldp	x24, x23, [sp, #32]             ; 16-byte Folded Reload
	ldp	d9, d8, [sp, #16]               ; 16-byte Folded Reload
	ldp	d11, d10, [sp], #96             ; 16-byte Folded Reload
	ret
LBB0_105:                               ; %L4
Lloh0:
	adrp	x0, "l_jl_sym#gemv!#5806.jit"@PAGE
Lloh1:
	add	x0, x0, "l_jl_sym#gemv!#5806.jit"@PAGEOFF
	mov	x1, x3
	bl	_j_throw_vectorized_length_5805
LBB0_106:                               ; %L9
Lloh2:
	adrp	x0, "l_jl_sym#gemv!#5806.jit"@PAGE
Lloh3:
	add	x0, x0, "l_jl_sym#gemv!#5806.jit"@PAGEOFF
	mov	x1, x4
	bl	_j_throw_vectorized_length_5805
	.loh AdrpAdd	Lloh0, Lloh1
	.loh AdrpAdd	Lloh2, Lloh3
                                        ; -- End function
	.section	__TEXT,__literal16,16byte_literals
	.p2align	3, 0x0                          ; @"_j_const#1"
"l__j_const#1":
	.space	16

.set "l_jl_sym#gemv!#5806.jit", 4379089112
.set "l_+Core.Tuple#5651.jit", 4575975376
.subsections_via_symbols
