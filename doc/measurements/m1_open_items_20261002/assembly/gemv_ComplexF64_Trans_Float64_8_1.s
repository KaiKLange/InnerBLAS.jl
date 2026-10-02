	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	"_julia_gemv_kernel!_4802"      ; -- Begin function julia_gemv_kernel!_4802
	.p2align	2
"_julia_gemv_kernel!_4802":             ; @"julia_gemv_kernel!_4802"
; Function Signature: gemv_kernel!(InnerBLAS.Vectorized{8, 1}, InnerBLAS.UnitStride, InnerBLAS.Trans, Float64, Array{Base.Complex{Float64}, 2}, Array{Base.Complex{Float64}, 1}, Float64, Array{Base.Complex{Float64}, 1}, Int64, Int64, Nothing)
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
	stp	d11, d10, [sp, #-48]!           ; 16-byte Folded Spill
	stp	d9, d8, [sp, #16]               ; 16-byte Folded Spill
	stp	x29, x30, [sp, #32]             ; 16-byte Folded Spill
                                        ; kill: def $d1 killed $d1 def $q1
	;DEBUG_VALUE: gemv_kernel!:β <- $d1
	;DEBUG_VALUE: gemv_kernel!:x <- [$x1+0]
	;DEBUG_VALUE: gemv_kernel!:A <- [$x0+0]
                                        ; kill: def $d0 killed $d0 def $q0
	;DEBUG_VALUE: gemv_kernel!:α <- $d0
	mov	x8, #4611686018427387904        ; =0x4000000000000000
	cmp	x3, x8
	b.ge	LBB0_37
; %bb.1:                                ; %L6
	cmp	x4, x8
	b.ge	LBB0_38
; %bb.2:                                ; %L11
	ldr	x12, [x0]
	ldr	x8, [x0, #16]
	ldr	x9, [x1]
	ldr	x10, [x2]
	cmp	x3, #1
	b.lt	LBB0_13
; %bb.3:                                ; %L32.lr.ph
	cmp	x4, #8
	b.ge	LBB0_27
; %bb.4:                                ; %L32.lr.ph.split.us
	add	x13, x12, #8
	lsl	x14, x8, #4
	mov	w11, #1                         ; =0x1
	movi	v2.2d, #0000000000000000
	fcmp	d1, #0.0
	b.ne	LBB0_6
	b	LBB0_10
LBB0_5:                                 ; %L178.us.us
                                        ;   in Loop: Header=BB0_6 Depth=1
	fadd	v3.2d, v3.2d, v2.2d
	add	x15, x10, x11, lsl #4
	ldur	q4, [x15, #-16]
	fmul	v4.2d, v4.2d, v1.d[0]
	fmla	v4.2d, v3.2d, v0.d[0]
	stur	q4, [x15, #-16]
	add	x11, x11, #1
	add	x13, x13, x14
	cmp	x11, x3
	b.gt	LBB0_14
LBB0_6:                                 ; %L32.us.us
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_8 Depth 2
	movi	v3.2d, #0000000000000000
	cmp	x4, #1
	b.lt	LBB0_5
; %bb.7:                                ; %L176.lr.ph.us.us
                                        ;   in Loop: Header=BB0_6 Depth=1
	mov	x16, #0                         ; =0x0
	mov	x15, x13
LBB0_8:                                 ; %L176.us.us
                                        ;   Parent Loop BB0_6 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	ldp	d4, d5, [x15, #-8]
	fneg	d6, d5
	ldr	q7, [x9, x16, lsl #4]
	ext	v16.16b, v7.16b, v7.16b, #8
	fmla	v3.2d, v7.2d, v4.d[0]
	mov	v6.d[1], v5.d[0]
	fmla	v3.2d, v16.2d, v6.2d
	add	x17, x16, #2
	add	x16, x16, #1
	add	x15, x15, #16
	cmp	x17, x4
	b.le	LBB0_8
	b	LBB0_5
LBB0_9:                                 ; %L178.us
                                        ;   in Loop: Header=BB0_10 Depth=1
	fadd	v3.2d, v3.2d, v2.2d
	add	x15, x10, x11, lsl #4
	fmul	v3.2d, v3.2d, v0.d[0]
	stur	q3, [x15, #-16]
	add	x11, x11, #1
	add	x13, x13, x14
	cmp	x11, x3
	b.gt	LBB0_14
LBB0_10:                                ; %L32.us
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_12 Depth 2
	movi	v3.2d, #0000000000000000
	cmp	x4, #1
	b.lt	LBB0_9
; %bb.11:                               ; %L176.lr.ph.us
                                        ;   in Loop: Header=BB0_10 Depth=1
	mov	x16, #0                         ; =0x0
	mov	x15, x13
LBB0_12:                                ; %L176.us
                                        ;   Parent Loop BB0_10 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	ldp	d4, d5, [x15, #-8]
	fneg	d6, d5
	ldr	q7, [x9, x16, lsl #4]
	ext	v16.16b, v7.16b, v7.16b, #8
	fmla	v3.2d, v7.2d, v4.d[0]
	mov	v6.d[1], v5.d[0]
	fmla	v3.2d, v16.2d, v6.2d
	add	x17, x16, #2
	add	x16, x16, #1
	add	x15, x15, #16
	cmp	x17, x4
	b.le	LBB0_12
	b	LBB0_9
LBB0_13:
	mov	w11, #1                         ; =0x1
LBB0_14:                                ; %L216.preheader
	cmp	x11, x3
	b.le	LBB0_16
LBB0_15:                                ; %L404
	ldp	x29, x30, [sp, #32]             ; 16-byte Folded Reload
	ldp	d9, d8, [sp, #16]               ; 16-byte Folded Reload
	ldp	d11, d10, [sp], #48             ; 16-byte Folded Reload
	ret
LBB0_16:                                ; %L219.lr.ph
	mov	x16, #1152921504606846975       ; =0xfffffffffffffff
	add	x13, x11, x16
	mul	x17, x8, x13
	add	x13, x12, x17, lsl #4
	lsl	x14, x8, #4
	sub	x15, x9, #16
	add	x12, x12, #8
	add	x16, x17, x16
	mov	x17, #-9223372036854775808      ; =0x8000000000000000
	dup	v2.2d, x17
	b	LBB0_18
LBB0_17:                                ; %L395
                                        ;   in Loop: Header=BB0_18 Depth=1
	fadd	v4.2d, v4.2d, v18.2d
	fadd	v7.2d, v7.2d, v19.2d
	fadd	v4.2d, v4.2d, v7.2d
	faddp	d4, v4.2d
	fadd	v5.2d, v5.2d, v16.2d
	fadd	v6.2d, v6.2d, v17.2d
	fadd	v5.2d, v5.2d, v6.2d
	faddp	d5, v5.2d
	mov	v4.d[1], v5.d[0]
	fadd	v3.2d, v4.2d, v3.2d
	fmla	v20.2d, v3.2d, v0.d[0]
	stur	q20, [x17, #-16]
	add	x11, x11, #1
	add	x13, x13, x14
	add	x16, x16, x8
	cmp	x11, x3
	b.gt	LBB0_15
LBB0_18:                                ; %L219
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_21 Depth 2
                                        ;     Child Loop BB0_24 Depth 2
	movi	v3.2d, #0000000000000000
	cmp	x4, #8
	b.ge	LBB0_20
; %bb.19:                               ;   in Loop: Header=BB0_18 Depth=1
	movi	v5.2d, #0000000000000000
	mov	w17, #1                         ; =0x1
	movi	v6.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	cmp	x17, x4
	b.gt	LBB0_25
	b	LBB0_23
LBB0_20:                                ; %L232.lr.ph
                                        ;   in Loop: Header=BB0_18 Depth=1
	movi	v4.2d, #0000000000000000
	mov	x17, x9
	movi	v7.2d, #0000000000000000
	mov	x1, x13
	mov	w0, #8                          ; =0x8
	movi	v18.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
LBB0_21:                                ; %L232
                                        ;   Parent Loop BB0_18 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	mov	x2, x17
	ld2	{ v20.2d, v21.2d }, [x2], #32
	ld2	{ v22.2d, v23.2d }, [x2]
	add	x2, x17, #64
	ld2	{ v24.2d, v25.2d }, [x2]
	add	x2, x17, #96
	ld2	{ v26.2d, v27.2d }, [x2]
	mov	x2, x1
	ld2	{ v28.2d, v29.2d }, [x2], #32
	ld2	{ v30.2d, v31.2d }, [x2]
	add	x2, x1, #64
	ld2	{ v8.2d, v9.2d }, [x2]
	add	x2, x1, #96
	ld2	{ v10.2d, v11.2d }, [x2]
	fmla	v7.2d, v22.2d, v30.2d
	fmla	v18.2d, v24.2d, v8.2d
	fmla	v19.2d, v26.2d, v10.2d
	fmla	v4.2d, v20.2d, v28.2d
	fmls	v4.2d, v21.2d, v29.2d
	fmls	v19.2d, v27.2d, v11.2d
	fmls	v18.2d, v25.2d, v9.2d
	fmls	v7.2d, v23.2d, v31.2d
	fmla	v6.2d, v23.2d, v30.2d
	fmla	v16.2d, v25.2d, v8.2d
	fmla	v17.2d, v27.2d, v10.2d
	fmla	v5.2d, v21.2d, v28.2d
	fmla	v5.2d, v20.2d, v29.2d
	fmla	v17.2d, v26.2d, v11.2d
	fmla	v16.2d, v24.2d, v9.2d
	fmla	v6.2d, v22.2d, v31.2d
	add	x0, x0, #8
	add	x1, x1, #128
	add	x17, x17, #128
	cmp	x0, x4
	b.le	LBB0_21
; %bb.22:                               ; %L263.loopexit
                                        ;   in Loop: Header=BB0_18 Depth=1
	sub	x17, x0, #7
	cmp	x17, x4
	b.gt	LBB0_25
LBB0_23:                                ; %L363.lr.ph
                                        ;   in Loop: Header=BB0_18 Depth=1
	add	x0, x17, x16
	add	x0, x12, x0, lsl #4
	movi	v3.2d, #0000000000000000
LBB0_24:                                ; %L363
                                        ;   Parent Loop BB0_18 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	ldp	d20, d21, [x0, #-8]
	fneg	d22, d21
	ldr	q23, [x15, x17, lsl #4]
	ext	v24.16b, v23.16b, v23.16b, #8
	fmla	v3.2d, v23.2d, v20.d[0]
	mov	v22.d[1], v21.d[0]
	fmla	v3.2d, v24.2d, v22.2d
	add	x17, x17, #1
	add	x0, x0, #16
	cmp	x17, x4
	b.le	LBB0_24
LBB0_25:                                ; %L365
                                        ;   in Loop: Header=BB0_18 Depth=1
	fcmp	d1, #0.0
	add	x17, x10, x11, lsl #4
	mov	v20.16b, v2.16b
	b.eq	LBB0_17
; %bb.26:                               ; %L370
                                        ;   in Loop: Header=BB0_18 Depth=1
	ldur	q20, [x17, #-16]
	fmul	v20.2d, v20.2d, v1.d[0]
	b	LBB0_17
LBB0_27:                                ; %L32.preheader
	lsl	x13, x8, #4
	mov	w11, #1                         ; =0x1
	mov	x14, #-9223372036854775808      ; =0x8000000000000000
	mov	x15, x12
	b	LBB0_31
LBB0_28:                                ; %L178
                                        ;   in Loop: Header=BB0_31 Depth=1
	fcmp	d1, #0.0
	add	x16, x10, x11, lsl #4
	b.eq	LBB0_36
; %bb.29:                               ; %L183
                                        ;   in Loop: Header=BB0_31 Depth=1
	ldur	q19, [x16, #-16]
	fmul	v19.2d, v19.2d, v1.d[0]
LBB0_30:                                ; %L208
                                        ;   in Loop: Header=BB0_31 Depth=1
	fadd	v2.2d, v2.2d, v6.2d
	fadd	v3.2d, v3.2d, v7.2d
	fadd	v2.2d, v2.2d, v3.2d
	faddp	d2, v2.2d
	fadd	v3.2d, v4.2d, v16.2d
	fadd	v4.2d, v5.2d, v17.2d
	fadd	v3.2d, v3.2d, v4.2d
	faddp	d3, v3.2d
	mov	v2.d[1], v3.d[0]
	fadd	v2.2d, v2.2d, v18.2d
	fmla	v19.2d, v2.2d, v0.d[0]
	stur	q19, [x16, #-16]
	add	x11, x11, #1
	add	x15, x15, x13
	cmp	x11, x3
	b.gt	LBB0_14
LBB0_31:                                ; %L32
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_32 Depth 2
                                        ;     Child Loop BB0_35 Depth 2
	movi	v2.2d, #0000000000000000
	mov	x16, x9
	movi	v3.2d, #0000000000000000
	mov	x17, x15
	mov	w0, #8                          ; =0x8
	movi	v6.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
LBB0_32:                                ; %L45
                                        ;   Parent Loop BB0_31 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	mov	x1, x16
	ld2	{ v18.2d, v19.2d }, [x1], #32
	ld2	{ v20.2d, v21.2d }, [x1]
	add	x1, x16, #64
	ld2	{ v22.2d, v23.2d }, [x1]
	add	x1, x16, #96
	ld2	{ v24.2d, v25.2d }, [x1]
	mov	x1, x17
	ld2	{ v26.2d, v27.2d }, [x1], #32
	ld2	{ v28.2d, v29.2d }, [x1]
	add	x1, x17, #64
	ld2	{ v30.2d, v31.2d }, [x1]
	add	x1, x17, #96
	ld2	{ v8.2d, v9.2d }, [x1]
	fmla	v3.2d, v20.2d, v28.2d
	fmla	v6.2d, v22.2d, v30.2d
	fmla	v7.2d, v24.2d, v8.2d
	fmla	v2.2d, v18.2d, v26.2d
	fmls	v2.2d, v19.2d, v27.2d
	fmls	v7.2d, v25.2d, v9.2d
	fmls	v6.2d, v23.2d, v31.2d
	fmls	v3.2d, v21.2d, v29.2d
	fmla	v5.2d, v21.2d, v28.2d
	fmla	v16.2d, v23.2d, v30.2d
	fmla	v17.2d, v25.2d, v8.2d
	fmla	v4.2d, v19.2d, v26.2d
	fmla	v4.2d, v18.2d, v27.2d
	fmla	v17.2d, v24.2d, v9.2d
	fmla	v16.2d, v22.2d, v31.2d
	fmla	v5.2d, v20.2d, v29.2d
	add	x0, x0, #8
	add	x17, x17, #128
	add	x16, x16, #128
	cmp	x0, x4
	b.le	LBB0_32
; %bb.33:                               ; %L34.L76_crit_edge
                                        ;   in Loop: Header=BB0_31 Depth=1
	sub	x0, x0, #7
	movi	v18.2d, #0000000000000000
	cmp	x0, x4
	b.gt	LBB0_28
; %bb.34:                               ; %L176.preheader
                                        ;   in Loop: Header=BB0_31 Depth=1
	mov	x1, #0                          ; =0x0
LBB0_35:                                ; %L176
                                        ;   Parent Loop BB0_31 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	add	x2, x17, x1
	ldp	d19, d20, [x2]
	fneg	d21, d20
	ldr	q22, [x16, x1]
	ext	v23.16b, v22.16b, v22.16b, #8
	fmla	v18.2d, v22.2d, v19.d[0]
	mov	v21.d[1], v20.d[0]
	fmla	v18.2d, v23.2d, v21.2d
	add	x0, x0, #1
	add	x1, x1, #16
	cmp	x0, x4
	b.le	LBB0_35
	b	LBB0_28
LBB0_36:                                ;   in Loop: Header=BB0_31 Depth=1
	dup	v19.2d, x14
	b	LBB0_30
LBB0_37:                                ; %L4
Lloh0:
	adrp	x0, "l_jl_sym#gemv!#4864.jit"@PAGE
Lloh1:
	add	x0, x0, "l_jl_sym#gemv!#4864.jit"@PAGEOFF
	mov	x1, x3
	bl	_j_throw_vectorized_length_4863
LBB0_38:                                ; %L9
Lloh2:
	adrp	x0, "l_jl_sym#gemv!#4864.jit"@PAGE
Lloh3:
	add	x0, x0, "l_jl_sym#gemv!#4864.jit"@PAGEOFF
	mov	x1, x4
	bl	_j_throw_vectorized_length_4863
	.loh AdrpAdd	Lloh0, Lloh1
	.loh AdrpAdd	Lloh2, Lloh3
                                        ; -- End function
.set "l_jl_sym#gemv!#4864.jit", 4379089112
.subsections_via_symbols
