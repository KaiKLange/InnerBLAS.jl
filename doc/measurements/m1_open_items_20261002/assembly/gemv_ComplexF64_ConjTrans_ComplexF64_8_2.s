	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	"_julia_gemv_kernel!_6074"      ; -- Begin function julia_gemv_kernel!_6074
	.p2align	2
"_julia_gemv_kernel!_6074":             ; @"julia_gemv_kernel!_6074"
; Function Signature: gemv_kernel!(InnerBLAS.Vectorized{8, 2}, InnerBLAS.UnitStride, InnerBLAS.ConjTrans, Base.Complex{Float64}, Array{Base.Complex{Float64}, 2}, Array{Base.Complex{Float64}, 1}, Base.Complex{Float64}, Array{Base.Complex{Float64}, 1}, Int64, Int64, Nothing)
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
	sub	sp, sp, #176
	stp	d15, d14, [sp, #80]             ; 16-byte Folded Spill
	stp	d13, d12, [sp, #96]             ; 16-byte Folded Spill
	stp	d11, d10, [sp, #112]            ; 16-byte Folded Spill
	stp	d9, d8, [sp, #128]              ; 16-byte Folded Spill
	stp	x20, x19, [sp, #144]            ; 16-byte Folded Spill
	stp	x29, x30, [sp, #160]            ; 16-byte Folded Spill
	mov	x8, #4611686018427387904        ; =0x4000000000000000
	cmp	x5, x8
	b.ge	LBB0_32
; %bb.1:                                ; %L6
	cmp	x6, x8
	b.ge	LBB0_33
; %bb.2:                                ; %L11
	ldr	x12, [x1]
	ldr	x13, [x1, #16]
	ldr	x8, [x2]
	ldr	x9, [x4]
	lsl	x10, x13, #4
	cmp	x5, #2
	b.ge	LBB0_6
; %bb.3:
	mov	w11, #1                         ; =0x1
LBB0_4:                                 ; %L405.preheader
	cmp	x11, x5
	b.le	LBB0_19
LBB0_5:                                 ; %L638
	ldp	x29, x30, [sp, #160]            ; 16-byte Folded Reload
	ldp	x20, x19, [sp, #144]            ; 16-byte Folded Reload
	ldp	d9, d8, [sp, #128]              ; 16-byte Folded Reload
	ldp	d11, d10, [sp, #112]            ; 16-byte Folded Reload
	ldp	d13, d12, [sp, #96]             ; 16-byte Folded Reload
	ldp	d15, d14, [sp, #80]             ; 16-byte Folded Reload
	add	sp, sp, #176
	ret
LBB0_6:                                 ; %L32.lr.ph
	ldp	d0, d1, [x3]
	stp	d1, d0, [sp, #32]               ; 16-byte Folded Spill
	fcmp	d0, #0.0
	cset	w11, ne
	fcmp	d1, #0.0
	csinc	w14, w11, wzr, eq
	fneg	d0, d1
	ldp	d11, d10, [x0]
	fneg	d12, d10
	sub	x15, x8, #8
	sub	x16, x12, #8
	mov	w11, #1                         ; =0x1
	mov	x17, #1152921504606846975       ; =0xfffffffffffffff
	stp	d10, d0, [sp, #16]              ; 16-byte Folded Spill
	stp	d12, d11, [sp]                  ; 16-byte Folded Spill
	b	LBB0_9
LBB0_7:                                 ; %L302.preheader.split
                                        ;   in Loop: Header=BB0_9 Depth=1
	fmul	d0, d16, d12
	fmadd	d0, d11, d17, d0
	fmul	d1, d10, d17
	fmadd	d1, d11, d16, d1
	stur	d0, [x1, #-16]
	stur	d1, [x1, #-8]
	fadd	d0, d6, d31
	fadd	d1, d7, d30
	fmul	d2, d1, d12
	fmadd	d6, d11, d0, d2
	fmul	d0, d10, d0
	fmadd	d7, d11, d1, d0
	add	x11, x11, #2
LBB0_8:                                 ; %L403
                                        ;   in Loop: Header=BB0_9 Depth=1
	add	x1, x9, x11, lsl #4
	stur	d6, [x1, #-32]
	stur	d7, [x1, #-24]
	add	x1, x11, #1
	cmp	x1, x5
	b.gt	LBB0_4
LBB0_9:                                 ; %L32
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_12 Depth 2
                                        ;     Child Loop BB0_16 Depth 2
	cmp	x6, #8
	b.ge	LBB0_11
; %bb.10:                               ;   in Loop: Header=BB0_9 Depth=1
	movi	v19.2d, #0000000000000000
	mov	w1, #1                          ; =0x1
	movi	v24.2d, #0000000000000000
	movi	v27.2d, #0000000000000000
	movi	v23.2d, #0000000000000000
	movi	v0.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	movi	v25.2d, #0000000000000000
	movi	v26.2d, #0000000000000000
	movi	v28.2d, #0000000000000000
	movi	v29.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v22.2d, #0000000000000000
	b	LBB0_14
LBB0_11:                                ; %L53.lr.ph
                                        ;   in Loop: Header=BB0_9 Depth=1
	movi	v6.2d, #0000000000000000
	add	x2, x11, x17
	madd	x1, x10, x11, x12
	movi	v18.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v22.2d, #0000000000000000
	movi	v25.2d, #0000000000000000
	movi	v26.2d, #0000000000000000
	madd	x2, x10, x2, x12
	mov	x7, x8
	mov	w4, #8                          ; =0x8
	movi	v28.2d, #0000000000000000
	movi	v29.2d, #0000000000000000
	movi	v0.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	movi	v24.2d, #0000000000000000
	movi	v27.2d, #0000000000000000
	movi	v23.2d, #0000000000000000
LBB0_12:                                ; %L53
                                        ;   Parent Loop BB0_9 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	stp	q7, q18, [sp, #48]              ; 32-byte Folded Spill
	mov	x19, x7
	ld2	{ v30.2d, v31.2d }, [x19], #32
	add	x20, x7, #64
	ld2	{ v10.2d, v11.2d }, [x20]
	add	x20, x7, #96
	ld2	{ v12.2d, v13.2d }, [x20]
	ld2	{ v8.2d, v9.2d }, [x19]
	mov	x19, x2
	ld2	{ v14.2d, v15.2d }, [x19], #32
	add	x20, x2, #64
	ld2	{ v1.2d, v2.2d }, [x20]
	add	x20, x2, #96
	ld2	{ v3.2d, v4.2d }, [x20]
	fmla	v25.2d, v30.2d, v14.2d
	fmla	v19.2d, v31.2d, v14.2d
	mov	x20, x1
	mov	v18.16b, v0.16b
	mov	v7.16b, v6.16b
	mov	v0.16b, v22.16b
	mov	v22.16b, v21.16b
	mov	v21.16b, v20.16b
	mov	v20.16b, v5.16b
	ld2	{ v5.2d, v6.2d }, [x19]
	ld2	{ v16.2d, v17.2d }, [x20], #32
	fmla	v25.2d, v31.2d, v15.2d
	fmls	v19.2d, v30.2d, v15.2d
	add	x19, x1, #64
	ld2	{ v14.2d, v15.2d }, [x19]
	fmla	v28.2d, v10.2d, v1.2d
	fmla	v29.2d, v12.2d, v3.2d
	fmla	v29.2d, v13.2d, v4.2d
	fmla	v27.2d, v11.2d, v1.2d
	fmla	v23.2d, v13.2d, v3.2d
	fmla	v28.2d, v11.2d, v2.2d
	fmls	v23.2d, v12.2d, v4.2d
	fmls	v27.2d, v10.2d, v2.2d
	ld2	{ v1.2d, v2.2d }, [x20]
	add	x19, x1, #96
	ld2	{ v3.2d, v4.2d }, [x19]
	fmla	v26.2d, v8.2d, v5.2d
	fmla	v26.2d, v9.2d, v6.2d
	fmla	v24.2d, v9.2d, v5.2d
	fmls	v24.2d, v8.2d, v6.2d
	mov	v5.16b, v20.16b
	mov	v20.16b, v21.16b
	mov	v21.16b, v22.16b
	mov	v22.16b, v0.16b
	mov	v6.16b, v7.16b
	mov	v0.16b, v18.16b
	ldp	q7, q18, [sp, #48]              ; 32-byte Folded Reload
	fmla	v21.2d, v10.2d, v14.2d
	fmla	v22.2d, v12.2d, v3.2d
	fmla	v18.2d, v8.2d, v1.2d
	fmla	v6.2d, v30.2d, v16.2d
	fmla	v6.2d, v31.2d, v17.2d
	fmla	v22.2d, v13.2d, v4.2d
	fmla	v21.2d, v11.2d, v15.2d
	fmla	v5.2d, v11.2d, v14.2d
	fmla	v7.2d, v9.2d, v1.2d
	fmla	v20.2d, v13.2d, v3.2d
	fmla	v0.2d, v31.2d, v16.2d
	fmls	v0.2d, v30.2d, v17.2d
	fmls	v20.2d, v12.2d, v4.2d
	fmls	v5.2d, v10.2d, v15.2d
	fmla	v18.2d, v9.2d, v2.2d
	add	x4, x4, #8
	fmls	v7.2d, v8.2d, v2.2d
	add	x1, x1, #128
	add	x2, x2, #128
	add	x7, x7, #128
	cmp	x4, x6
	b.le	LBB0_12
; %bb.13:                               ; %L103.loopexit
                                        ;   in Loop: Header=BB0_9 Depth=1
	mov	v16.16b, v5.16b
	sub	x1, x4, #7
	ldp	d11, d10, [sp, #8]              ; 16-byte Folded Reload
	ldr	d12, [sp]                       ; 8-byte Folded Reload
LBB0_14:                                ; %L103
                                        ;   in Loop: Header=BB0_9 Depth=1
	movi	d8, #0000000000000000
	movi	d9, #0000000000000000
	movi	d31, #0000000000000000
	movi	d30, #0000000000000000
	cmp	x1, x6
	b.gt	LBB0_17
; %bb.15:                               ; %guard_exit149.lr.ph
                                        ;   in Loop: Header=BB0_9 Depth=1
	add	x7, x11, x17
	lsl	x19, x1, #4
	add	x2, x15, x19
	madd	x4, x11, x13, x1
	add	x4, x16, x4, lsl #4
	madd	x7, x10, x7, x19
	add	x7, x16, x7
LBB0_16:                                ; %guard_exit149
                                        ;   Parent Loop BB0_9 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	ldp	d1, d2, [x2, #-8]
	ldp	d3, d4, [x7, #-8]
	fmadd	d5, d3, d1, d8
	fmadd	d8, d4, d2, d5
	fmadd	d3, d3, d2, d9
	fmsub	d9, d4, d1, d3
	ldp	d3, d4, [x4, #-8]
	fmadd	d5, d3, d1, d31
	fmadd	d31, d4, d2, d5
	fmadd	d2, d3, d2, d30
	add	x1, x1, #1
	fmsub	d30, d4, d1, d2
	add	x2, x2, #16
	add	x4, x4, #16
	add	x7, x7, #16
	cmp	x1, x6
	b.le	LBB0_16
LBB0_17:                                ; %L302.preheader
                                        ;   in Loop: Header=BB0_9 Depth=1
	fadd	v1.2d, v25.2d, v28.2d
	fadd	v2.2d, v26.2d, v29.2d
	fadd	v1.2d, v1.2d, v2.2d
	faddp	d1, v1.2d
	fadd	v2.2d, v19.2d, v27.2d
	fadd	v3.2d, v24.2d, v23.2d
	fadd	v2.2d, v2.2d, v3.2d
	faddp	d2, v2.2d
	fadd	v3.2d, v6.2d, v21.2d
	fadd	v4.2d, v18.2d, v22.2d
	fadd	v3.2d, v3.2d, v4.2d
	faddp	d6, v3.2d
	fadd	v3.2d, v0.2d, v16.2d
	fadd	v0.2d, v7.2d, v20.2d
	fadd	v0.2d, v3.2d, v0.2d
	faddp	d7, v0.2d
	add	x1, x9, x11, lsl #4
	fadd	d17, d1, d8
	fadd	d16, d2, d9
	cbz	w14, LBB0_7
; %bb.18:                               ; %L302.preheader.split.us
                                        ;   in Loop: Header=BB0_9 Depth=1
	ldp	d0, d1, [x1, #-16]
	ldp	d18, d5, [sp, #32]              ; 16-byte Folded Reload
	fmul	d2, d0, d5
	ldr	d19, [sp, #24]                  ; 8-byte Folded Reload
	fmadd	d2, d19, d1, d2
	fmul	d1, d1, d5
	fmadd	d0, d18, d0, d1
	fmadd	d1, d12, d16, d2
	fmadd	d1, d11, d17, d1
	fmadd	d0, d10, d17, d0
	fmadd	d0, d11, d16, d0
	stp	d1, d0, [x1, #-16]
	fadd	d0, d6, d31
	fadd	d1, d7, d30
	ldp	d2, d3, [x1]
	fmul	d4, d2, d5
	fmadd	d4, d19, d3, d4
	fmul	d3, d3, d5
	fmadd	d2, d18, d2, d3
	fmadd	d3, d12, d1, d4
	fmadd	d6, d11, d0, d3
	fmadd	d0, d10, d0, d2
	fmadd	d7, d11, d1, d0
	add	x11, x11, #2
	b	LBB0_8
LBB0_19:                                ; %L408.lr.ph
	ldp	d0, d1, [x3]
	fcmp	d0, #0.0
	cset	w14, ne
	fcmp	d1, #0.0
	csinc	w14, w14, wzr, eq
	fneg	d2, d1
	ldp	d4, d3, [x0]
	fneg	d5, d3
	sub	x15, x11, #1
	mul	x13, x13, x15
	add	x12, x12, x13, lsl #4
	sub	x13, x8, #8
	b	LBB0_22
LBB0_20:                                ; %L584
                                        ;   in Loop: Header=BB0_22 Depth=1
	ldp	d25, d26, [x15, #-16]
	fmul	d24, d25, d0
	fmadd	d24, d2, d26, d24
	fmul	d26, d26, d0
	fmadd	d25, d1, d25, d26
LBB0_21:                                ; %L629
                                        ;   in Loop: Header=BB0_22 Depth=1
	fadd	v6.2d, v6.2d, v20.2d
	fadd	v17.2d, v17.2d, v21.2d
	fadd	v6.2d, v6.2d, v17.2d
	faddp	d6, v6.2d
	fadd	v7.2d, v7.2d, v18.2d
	fadd	v16.2d, v16.2d, v19.2d
	fadd	v7.2d, v7.2d, v16.2d
	faddp	d7, v7.2d
	fadd	d6, d6, d23
	fadd	d7, d7, d22
	fmadd	d16, d5, d7, d24
	fmadd	d16, d4, d6, d16
	fmadd	d6, d3, d6, d25
	fmadd	d6, d4, d7, d6
	stp	d16, d6, [x15, #-16]
	add	x11, x11, #1
	add	x12, x12, x10
	cmp	x11, x5
	b.gt	LBB0_5
LBB0_22:                                ; %L408
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_25 Depth 2
                                        ;     Child Loop BB0_29 Depth 2
	cmp	x6, #8
	b.ge	LBB0_24
; %bb.23:                               ;   in Loop: Header=BB0_22 Depth=1
	movi	v7.2d, #0000000000000000
	mov	w15, #1                         ; =0x1
	movi	v16.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	b	LBB0_27
LBB0_24:                                ; %L421.lr.ph
                                        ;   in Loop: Header=BB0_22 Depth=1
	movi	v6.2d, #0000000000000000
	mov	x15, x8
	movi	v17.2d, #0000000000000000
	mov	x17, x12
	mov	w16, #8                         ; =0x8
	movi	v20.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
LBB0_25:                                ; %L421
                                        ;   Parent Loop BB0_22 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	mov	x0, x15
	ld2	{ v22.2d, v23.2d }, [x0], #32
	ld2	{ v24.2d, v25.2d }, [x0]
	add	x0, x15, #64
	ld2	{ v26.2d, v27.2d }, [x0]
	add	x0, x15, #96
	ld2	{ v28.2d, v29.2d }, [x0]
	mov	x0, x17
	ld2	{ v30.2d, v31.2d }, [x0], #32
	ld2	{ v8.2d, v9.2d }, [x0]
	add	x0, x17, #64
	ld2	{ v10.2d, v11.2d }, [x0]
	add	x0, x17, #96
	ld2	{ v12.2d, v13.2d }, [x0]
	fmla	v17.2d, v24.2d, v8.2d
	fmla	v20.2d, v26.2d, v10.2d
	fmla	v21.2d, v28.2d, v12.2d
	fmla	v6.2d, v22.2d, v30.2d
	fmla	v6.2d, v23.2d, v31.2d
	fmla	v21.2d, v29.2d, v13.2d
	fmla	v20.2d, v27.2d, v11.2d
	fmla	v17.2d, v25.2d, v9.2d
	fmla	v16.2d, v25.2d, v8.2d
	fmla	v18.2d, v27.2d, v10.2d
	fmla	v19.2d, v29.2d, v12.2d
	fmla	v7.2d, v23.2d, v30.2d
	fmls	v7.2d, v22.2d, v31.2d
	fmls	v19.2d, v28.2d, v13.2d
	fmls	v18.2d, v26.2d, v11.2d
	fmls	v16.2d, v24.2d, v9.2d
	add	x16, x16, #8
	add	x17, x17, #128
	add	x15, x15, #128
	cmp	x16, x6
	b.le	LBB0_25
; %bb.26:                               ; %L452.loopexit
                                        ;   in Loop: Header=BB0_22 Depth=1
	sub	x15, x16, #7
LBB0_27:                                ; %L452
                                        ;   in Loop: Header=BB0_22 Depth=1
	movi	d23, #0000000000000000
	movi	d22, #0000000000000000
	cmp	x15, x6
	b.gt	LBB0_30
; %bb.28:                               ; %L553.lr.ph
                                        ;   in Loop: Header=BB0_22 Depth=1
	lsl	x16, x15, #4
LBB0_29:                                ; %L553
                                        ;   Parent Loop BB0_22 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	add	x17, x13, x16
	ldp	d24, d25, [x17, #-8]
	add	x17, x12, x16
	ldp	d26, d27, [x17, #-16]
	fmadd	d23, d26, d24, d23
	fmadd	d23, d27, d25, d23
	fmadd	d22, d26, d25, d22
	fmsub	d22, d27, d24, d22
	add	x15, x15, #1
	add	x16, x16, #16
	cmp	x15, x6
	b.le	LBB0_29
LBB0_30:                                ; %L555
                                        ;   in Loop: Header=BB0_22 Depth=1
	add	x15, x9, x11, lsl #4
	cbnz	w14, LBB0_20
; %bb.31:                               ;   in Loop: Header=BB0_22 Depth=1
	mov	x16, #-9223372036854775808      ; =0x8000000000000000
	fmov	d24, x16
	fmov	d25, d24
	b	LBB0_21
LBB0_32:                                ; %L4
Lloh0:
	adrp	x0, "l_jl_sym#gemv!#6162.jit"@PAGE
Lloh1:
	add	x0, x0, "l_jl_sym#gemv!#6162.jit"@PAGEOFF
	mov	x1, x5
	bl	_j_throw_vectorized_length_6161
LBB0_33:                                ; %L9
Lloh2:
	adrp	x0, "l_jl_sym#gemv!#6162.jit"@PAGE
Lloh3:
	add	x0, x0, "l_jl_sym#gemv!#6162.jit"@PAGEOFF
	mov	x1, x6
	bl	_j_throw_vectorized_length_6161
	.loh AdrpAdd	Lloh0, Lloh1
	.loh AdrpAdd	Lloh2, Lloh3
                                        ; -- End function
	.section	__TEXT,__const
	.p2align	3, 0x0                          ; @"_j_const#1"
"l__j_const#1":
	.space	32

.set "l_jl_sym#gemv!#6162.jit", 4379089112
.subsections_via_symbols
