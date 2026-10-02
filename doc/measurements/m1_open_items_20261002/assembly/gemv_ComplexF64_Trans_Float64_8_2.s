	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	"_julia_gemv_kernel!_5896"      ; -- Begin function julia_gemv_kernel!_5896
	.p2align	2
"_julia_gemv_kernel!_5896":             ; @"julia_gemv_kernel!_5896"
; Function Signature: gemv_kernel!(InnerBLAS.Vectorized{8, 2}, InnerBLAS.UnitStride, InnerBLAS.Trans, Float64, Array{Base.Complex{Float64}, 2}, Array{Base.Complex{Float64}, 1}, Float64, Array{Base.Complex{Float64}, 1}, Int64, Int64, Nothing)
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
	;DEBUG_VALUE: gemv_kernel!:β <- $d1
	;DEBUG_VALUE: gemv_kernel!:x <- [$x1+0]
	;DEBUG_VALUE: gemv_kernel!:A <- [$x0+0]
	;DEBUG_VALUE: gemv_kernel!:α <- $d0
	sub	sp, sp, #144
	stp	d15, d14, [sp, #64]             ; 16-byte Folded Spill
	stp	d13, d12, [sp, #80]             ; 16-byte Folded Spill
	stp	d11, d10, [sp, #96]             ; 16-byte Folded Spill
	stp	d9, d8, [sp, #112]              ; 16-byte Folded Spill
	stp	x29, x30, [sp, #128]            ; 16-byte Folded Spill
	mov	x8, #4611686018427387904        ; =0x4000000000000000
	cmp	x3, x8
	b.ge	LBB0_41
; %bb.1:                                ; %L6
	;DEBUG_VALUE: gemv_kernel!:β <- $d1
	;DEBUG_VALUE: gemv_kernel!:α <- $d0
	cmp	x4, x8
	b.ge	LBB0_42
; %bb.2:                                ; %L11
	fmov	d9, d1
	;DEBUG_VALUE: gemv_kernel!:β <- $d9
	fmov	d8, d0
	;DEBUG_VALUE: gemv_kernel!:α <- $d8
	ldr	x12, [x0]
	ldr	x11, [x0, #16]
	ldr	x8, [x1]
	ldr	x9, [x2]
	cmp	x3, #2
	b.ge	LBB0_6
; %bb.3:
	mov	w10, #1                         ; =0x1
LBB0_4:                                 ; %L359.preheader
	cmp	x10, x3
	b.le	LBB0_19
LBB0_5:                                 ; %L547
	ldp	x29, x30, [sp, #128]            ; 16-byte Folded Reload
	ldp	d9, d8, [sp, #112]              ; 16-byte Folded Reload
	ldp	d11, d10, [sp, #96]             ; 16-byte Folded Reload
	ldp	d13, d12, [sp, #80]             ; 16-byte Folded Reload
	ldp	d15, d14, [sp, #64]             ; 16-byte Folded Reload
	add	sp, sp, #144
	ret
LBB0_6:                                 ; %L32.lr.ph
	lsl	x13, x11, #4
	sub	x14, x8, #8
	sub	x15, x12, #8
	mov	w10, #1                         ; =0x1
	mov	x16, #1152921504606846975       ; =0xfffffffffffffff
	stp	q9, q8, [sp]                    ; 32-byte Folded Spill
	b	LBB0_9
LBB0_7:                                 ; %L300.preheader.split
                                        ;   in Loop: Header=BB0_9 Depth=1
	fmul	d0, d5, d8
	fmul	d1, d4, d8
	stp	d0, d1, [x17, #-16]
	fadd	d0, d2, d27
	fadd	d1, d3, d26
	fmul	d2, d0, d8
	fmul	d3, d1, d8
	add	x10, x10, #2
LBB0_8:                                 ; %L357
                                        ;   in Loop: Header=BB0_9 Depth=1
	add	x17, x9, x10, lsl #4
	stp	d2, d3, [x17, #-32]
	add	x17, x10, #1
	cmp	x17, x3
	b.gt	LBB0_4
LBB0_9:                                 ; %L32
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_12 Depth 2
                                        ;     Child Loop BB0_16 Depth 2
	cmp	x4, #8
	b.ge	LBB0_11
; %bb.10:                               ;   in Loop: Header=BB0_9 Depth=1
	movi	v16.2d, #0000000000000000
	mov	w17, #1                         ; =0x1
	movi	v20.2d, #0000000000000000
	movi	v23.2d, #0000000000000000
	movi	v24.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v22.2d, #0000000000000000
	movi	v25.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v31.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	b	LBB0_14
LBB0_11:                                ; %L53.lr.ph
                                        ;   in Loop: Header=BB0_9 Depth=1
	movi	v3.2d, #0000000000000000
	add	x0, x10, x16
	madd	x17, x13, x10, x12
	movi	v4.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v22.2d, #0000000000000000
	madd	x0, x13, x0, x12
	mov	x2, x8
	mov	w1, #8                          ; =0x8
	movi	v25.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	movi	v23.2d, #0000000000000000
	movi	v24.2d, #0000000000000000
LBB0_12:                                ; %L53
                                        ;   Parent Loop BB0_9 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	stp	q7, q17, [sp, #32]              ; 32-byte Folded Spill
	mov	x5, x2
	ld2	{ v26.2d, v27.2d }, [x5], #32
	add	x6, x2, #64
	ld2	{ v30.2d, v31.2d }, [x6]
	add	x6, x2, #96
	ld2	{ v8.2d, v9.2d }, [x6]
	ld2	{ v28.2d, v29.2d }, [x5]
	mov	x5, x0
	ld2	{ v10.2d, v11.2d }, [x5], #32
	add	x6, x0, #64
	ld2	{ v12.2d, v13.2d }, [x6]
	add	x6, x0, #96
	ld2	{ v14.2d, v15.2d }, [x6]
	fmla	v21.2d, v26.2d, v10.2d
	fmla	v16.2d, v27.2d, v10.2d
	mov	x6, x17
	mov	v17.16b, v4.16b
	mov	v7.16b, v2.16b
	mov	v4.16b, v3.16b
	ld2	{ v2.2d, v3.2d }, [x5]
	ld2	{ v0.2d, v1.2d }, [x6], #32
	fmls	v21.2d, v27.2d, v11.2d
	fmla	v16.2d, v26.2d, v11.2d
	add	x5, x17, #64
	ld2	{ v10.2d, v11.2d }, [x5]
	fmla	v25.2d, v30.2d, v12.2d
	fmla	v6.2d, v8.2d, v14.2d
	fmls	v6.2d, v9.2d, v15.2d
	fmla	v23.2d, v31.2d, v12.2d
	fmla	v24.2d, v9.2d, v14.2d
	fmls	v25.2d, v31.2d, v13.2d
	fmla	v24.2d, v8.2d, v15.2d
	fmla	v23.2d, v30.2d, v13.2d
	ld2	{ v12.2d, v13.2d }, [x6]
	add	x5, x17, #96
	ld2	{ v14.2d, v15.2d }, [x5]
	fmla	v22.2d, v28.2d, v2.2d
	fmls	v22.2d, v29.2d, v3.2d
	fmla	v20.2d, v29.2d, v2.2d
	fmla	v20.2d, v28.2d, v3.2d
	mov	v3.16b, v4.16b
	mov	v2.16b, v7.16b
	mov	v4.16b, v17.16b
	ldp	q7, q17, [sp, #32]              ; 32-byte Folded Reload
	fmla	v18.2d, v30.2d, v10.2d
	fmla	v19.2d, v8.2d, v14.2d
	fmla	v4.2d, v28.2d, v12.2d
	fmla	v3.2d, v26.2d, v0.2d
	fmls	v3.2d, v27.2d, v1.2d
	fmls	v19.2d, v9.2d, v15.2d
	fmls	v18.2d, v31.2d, v11.2d
	fmla	v7.2d, v31.2d, v10.2d
	fmla	v2.2d, v29.2d, v12.2d
	fmla	v17.2d, v9.2d, v14.2d
	fmla	v5.2d, v27.2d, v0.2d
	fmla	v5.2d, v26.2d, v1.2d
	fmla	v17.2d, v8.2d, v15.2d
	fmla	v7.2d, v30.2d, v11.2d
	fmls	v4.2d, v29.2d, v13.2d
	add	x1, x1, #8
	fmla	v2.2d, v28.2d, v13.2d
	add	x17, x17, #128
	add	x0, x0, #128
	add	x2, x2, #128
	cmp	x1, x4
	b.le	LBB0_12
; %bb.13:                               ; %L103.loopexit
                                        ;   in Loop: Header=BB0_9 Depth=1
	sub	x17, x1, #7
	ldp	q9, q8, [sp]                    ; 32-byte Folded Reload
	mov	v31.16b, v3.16b
LBB0_14:                                ; %L103
                                        ;   in Loop: Header=BB0_9 Depth=1
	mov	v30.16b, v2.16b
	movi	d28, #0000000000000000
	movi	d29, #0000000000000000
	movi	d27, #0000000000000000
	movi	d26, #0000000000000000
	cmp	x17, x4
	b.gt	LBB0_17
; %bb.15:                               ; %guard_exit115.lr.ph
                                        ;   in Loop: Header=BB0_9 Depth=1
	add	x2, x10, x16
	lsl	x5, x17, #4
	add	x0, x14, x5
	madd	x1, x10, x11, x17
	add	x1, x15, x1, lsl #4
	madd	x2, x13, x2, x5
	add	x2, x15, x2
LBB0_16:                                ; %guard_exit115
                                        ;   Parent Loop BB0_9 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	ldp	d0, d1, [x0, #-8]
	ldp	d2, d3, [x2, #-8]
	fmadd	d28, d2, d0, d28
	fmsub	d28, d3, d1, d28
	fmadd	d2, d2, d1, d29
	fmadd	d29, d3, d0, d2
	ldp	d2, d3, [x1, #-8]
	fmadd	d27, d2, d0, d27
	fmsub	d27, d3, d1, d27
	fmadd	d1, d2, d1, d26
	add	x17, x17, #1
	fmadd	d26, d3, d0, d1
	add	x0, x0, #16
	add	x1, x1, #16
	add	x2, x2, #16
	cmp	x17, x4
	b.le	LBB0_16
LBB0_17:                                ; %L300.preheader
                                        ;   in Loop: Header=BB0_9 Depth=1
	fadd	v0.2d, v21.2d, v25.2d
	fadd	v1.2d, v22.2d, v6.2d
	fadd	v0.2d, v0.2d, v1.2d
	faddp	d0, v0.2d
	fadd	v1.2d, v16.2d, v23.2d
	fadd	v2.2d, v20.2d, v24.2d
	fadd	v1.2d, v1.2d, v2.2d
	faddp	d1, v1.2d
	fadd	v2.2d, v31.2d, v18.2d
	fadd	v3.2d, v4.2d, v19.2d
	fadd	v2.2d, v2.2d, v3.2d
	faddp	d2, v2.2d
	fadd	v3.2d, v5.2d, v7.2d
	fadd	v4.2d, v30.2d, v17.2d
	fadd	v3.2d, v3.2d, v4.2d
	faddp	d3, v3.2d
	fcmp	d9, #0.0
	add	x17, x9, x10, lsl #4
	fadd	d5, d0, d28
	fadd	d4, d1, d29
	b.eq	LBB0_7
; %bb.18:                               ; %L300.preheader.split.us
                                        ;   in Loop: Header=BB0_9 Depth=1
	ldp	d0, d1, [x17, #-16]
	fmul	d0, d0, d9
	fmul	d1, d1, d9
	fmadd	d0, d8, d5, d0
	fmadd	d1, d8, d4, d1
	stur	d0, [x17, #-16]
	stur	d1, [x17, #-8]
	fadd	d0, d2, d27
	fadd	d1, d3, d26
	ldp	d2, d3, [x17]
	fmul	d2, d2, d9
	fmul	d3, d3, d9
	fmadd	d2, d8, d0, d2
	fmadd	d3, d8, d1, d3
	add	x10, x10, #2
	b	LBB0_8
LBB0_19:                                ; %L362.lr.ph
	sub	x13, x10, #1
	cmp	x4, #8
	b.ge	LBB0_26
; %bb.20:                               ; %L362.lr.ph.split.us
	mul	x13, x11, x13
	add	x12, x12, x13, lsl #4
	add	x12, x12, #8
	lsl	x11, x11, #4
	fcmp	d9, #0.0
	b.eq	LBB0_36
; %bb.21:                               ; %L362.us.us.preheader
	movi	v2.2d, #0000000000000000
	b	LBB0_23
LBB0_22:                                ; %L508.us.us
                                        ;   in Loop: Header=BB0_23 Depth=1
	fadd	v3.2d, v3.2d, v2.2d
	add	x13, x9, x10, lsl #4
	ldur	q4, [x13, #-16]
	fmul	v4.2d, v4.2d, v9.d[0]
	fmla	v4.2d, v3.2d, v8.d[0]
	stur	q4, [x13, #-16]
	add	x10, x10, #1
	add	x12, x12, x11
	cmp	x10, x3
	b.gt	LBB0_5
LBB0_23:                                ; %L362.us.us
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_25 Depth 2
	movi	v3.2d, #0000000000000000
	cmp	x4, #1
	b.lt	LBB0_22
; %bb.24:                               ; %L506.lr.ph.us.us
                                        ;   in Loop: Header=BB0_23 Depth=1
	mov	x14, #0                         ; =0x0
	mov	x13, x12
LBB0_25:                                ; %L506.us.us
                                        ;   Parent Loop BB0_23 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	ldp	d4, d5, [x13, #-8]
	fneg	d6, d5
	ldr	q7, [x8, x14, lsl #4]
	ext	v16.16b, v7.16b, v7.16b, #8
	fmla	v3.2d, v7.2d, v4.d[0]
	mov	v6.d[1], v5.d[0]
	fmla	v3.2d, v16.2d, v6.2d
	add	x15, x14, #2
	add	x14, x14, #1
	add	x13, x13, #16
	cmp	x15, x4
	b.le	LBB0_25
	b	LBB0_22
LBB0_26:                                ; %L362.preheader
	mul	x13, x11, x13
	add	x12, x12, x13, lsl #4
	lsl	x11, x11, #4
	mov	x13, #-9223372036854775808      ; =0x8000000000000000
	b	LBB0_30
LBB0_27:                                ; %L508
                                        ;   in Loop: Header=BB0_30 Depth=1
	fcmp	d9, #0.0
	add	x14, x9, x10, lsl #4
	b.eq	LBB0_35
; %bb.28:                               ; %L513
                                        ;   in Loop: Header=BB0_30 Depth=1
	ldur	q0, [x14, #-16]
	fmul	v19.2d, v0.2d, v9.d[0]
LBB0_29:                                ; %L538
                                        ;   in Loop: Header=BB0_30 Depth=1
	fadd	v0.2d, v2.2d, v6.2d
	fadd	v1.2d, v3.2d, v7.2d
	fadd	v0.2d, v0.2d, v1.2d
	faddp	d0, v0.2d
	fadd	v1.2d, v4.2d, v16.2d
	fadd	v2.2d, v5.2d, v17.2d
	fadd	v1.2d, v1.2d, v2.2d
	faddp	d1, v1.2d
	mov	v0.d[1], v1.d[0]
	fadd	v0.2d, v0.2d, v18.2d
	fmla	v19.2d, v0.2d, v8.d[0]
	stur	q19, [x14, #-16]
	add	x10, x10, #1
	add	x12, x12, x11
	cmp	x10, x3
	b.gt	LBB0_5
LBB0_30:                                ; %L362
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_31 Depth 2
                                        ;     Child Loop BB0_34 Depth 2
	movi	v2.2d, #0000000000000000
	mov	x14, x8
	movi	v3.2d, #0000000000000000
	mov	x15, x12
	mov	w16, #8                         ; =0x8
	movi	v6.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
LBB0_31:                                ; %L375
                                        ;   Parent Loop BB0_30 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	mov	x17, x14
	ld2	{ v0.2d, v1.2d }, [x17], #32
	ld2	{ v18.2d, v19.2d }, [x17]
	add	x17, x14, #64
	ld2	{ v20.2d, v21.2d }, [x17]
	add	x17, x14, #96
	ld2	{ v22.2d, v23.2d }, [x17]
	mov	x17, x15
	ld2	{ v24.2d, v25.2d }, [x17], #32
	ld2	{ v26.2d, v27.2d }, [x17]
	add	x17, x15, #64
	ld2	{ v28.2d, v29.2d }, [x17]
	add	x17, x15, #96
	ld2	{ v30.2d, v31.2d }, [x17]
	fmla	v3.2d, v18.2d, v26.2d
	fmla	v6.2d, v20.2d, v28.2d
	fmla	v7.2d, v22.2d, v30.2d
	fmla	v2.2d, v0.2d, v24.2d
	fmls	v2.2d, v1.2d, v25.2d
	fmls	v7.2d, v23.2d, v31.2d
	fmls	v6.2d, v21.2d, v29.2d
	fmls	v3.2d, v19.2d, v27.2d
	fmla	v5.2d, v19.2d, v26.2d
	fmla	v16.2d, v21.2d, v28.2d
	fmla	v17.2d, v23.2d, v30.2d
	fmla	v4.2d, v1.2d, v24.2d
	fmla	v4.2d, v0.2d, v25.2d
	fmla	v17.2d, v22.2d, v31.2d
	fmla	v16.2d, v20.2d, v29.2d
	fmla	v5.2d, v18.2d, v27.2d
	add	x16, x16, #8
	add	x15, x15, #128
	add	x14, x14, #128
	cmp	x16, x4
	b.le	LBB0_31
; %bb.32:                               ; %L364.L406_crit_edge
                                        ;   in Loop: Header=BB0_30 Depth=1
	sub	x16, x16, #7
	movi	v18.2d, #0000000000000000
	cmp	x16, x4
	b.gt	LBB0_27
; %bb.33:                               ; %L506.preheader
                                        ;   in Loop: Header=BB0_30 Depth=1
	mov	x17, #0                         ; =0x0
LBB0_34:                                ; %L506
                                        ;   Parent Loop BB0_30 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	add	x0, x15, x17
	ldp	d0, d1, [x0]
	fneg	d19, d1
	ldr	q20, [x14, x17]
	ext	v21.16b, v20.16b, v20.16b, #8
	fmla	v18.2d, v20.2d, v0.d[0]
	mov	v19.d[1], v1.d[0]
	fmla	v18.2d, v21.2d, v19.2d
	add	x16, x16, #1
	add	x17, x17, #16
	cmp	x16, x4
	b.le	LBB0_34
	b	LBB0_27
LBB0_35:                                ;   in Loop: Header=BB0_30 Depth=1
	dup	v19.2d, x13
	b	LBB0_29
LBB0_36:                                ; %L362.us.preheader
	movi	v1.2d, #0000000000000000
	b	LBB0_38
LBB0_37:                                ; %L508.us
                                        ;   in Loop: Header=BB0_38 Depth=1
	fadd	v2.2d, v2.2d, v1.2d
	add	x13, x9, x10, lsl #4
	fmul	v2.2d, v2.2d, v8.d[0]
	stur	q2, [x13, #-16]
	add	x10, x10, #1
	add	x12, x12, x11
	cmp	x10, x3
	b.gt	LBB0_5
LBB0_38:                                ; %L362.us
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_40 Depth 2
	movi	v2.2d, #0000000000000000
	cmp	x4, #1
	b.lt	LBB0_37
; %bb.39:                               ; %L506.lr.ph.us
                                        ;   in Loop: Header=BB0_38 Depth=1
	mov	x14, #0                         ; =0x0
	mov	x13, x12
LBB0_40:                                ; %L506.us
                                        ;   Parent Loop BB0_38 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	ldp	d3, d4, [x13, #-8]
	fneg	d5, d4
	ldr	q6, [x8, x14, lsl #4]
	ext	v7.16b, v6.16b, v6.16b, #8
	fmla	v2.2d, v6.2d, v3.d[0]
	mov	v5.d[1], v4.d[0]
	fmla	v2.2d, v7.2d, v5.2d
	add	x15, x14, #2
	add	x14, x14, #1
	add	x13, x13, #16
	cmp	x15, x4
	b.le	LBB0_40
	b	LBB0_37
LBB0_41:                                ; %L4
Lloh0:
	adrp	x0, "l_jl_sym#gemv!#5984.jit"@PAGE
Lloh1:
	add	x0, x0, "l_jl_sym#gemv!#5984.jit"@PAGEOFF
	mov	x1, x3
	bl	_j_throw_vectorized_length_5983
LBB0_42:                                ; %L9
Lloh2:
	adrp	x0, "l_jl_sym#gemv!#5984.jit"@PAGE
Lloh3:
	add	x0, x0, "l_jl_sym#gemv!#5984.jit"@PAGEOFF
	mov	x1, x4
	bl	_j_throw_vectorized_length_5983
	.loh AdrpAdd	Lloh0, Lloh1
	.loh AdrpAdd	Lloh2, Lloh3
                                        ; -- End function
	.section	__TEXT,__const
	.p2align	3, 0x0                          ; @"_j_const#1"
"l__j_const#1":
	.space	32

.set "l_jl_sym#gemv!#5984.jit", 4379089112
.subsections_via_symbols
