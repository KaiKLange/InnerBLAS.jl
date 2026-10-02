	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	"_julia_gemv_kernel!_8823"      ; -- Begin function julia_gemv_kernel!_8823
	.p2align	2
"_julia_gemv_kernel!_8823":             ; @"julia_gemv_kernel!_8823"
; Function Signature: gemv_kernel!(InnerBLAS.Vectorized{16, 1}, InnerBLAS.UnitStride, InnerBLAS.Trans, Float32, Array{Base.Complex{Float32}, 2}, Array{Base.Complex{Float32}, 1}, Float32, Array{Base.Complex{Float32}, 1}, Int64, Int64, Nothing)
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
	stp	d9, d8, [sp, #-32]!             ; 16-byte Folded Spill
	stp	x29, x30, [sp, #16]             ; 16-byte Folded Spill
                                        ; kill: def $s1 killed $s1 def $q1
	;DEBUG_VALUE: gemv_kernel!:β <- $s1
	;DEBUG_VALUE: gemv_kernel!:x <- [$x1+0]
	;DEBUG_VALUE: gemv_kernel!:A <- [$x0+0]
                                        ; kill: def $s0 killed $s0 def $q0
	;DEBUG_VALUE: gemv_kernel!:α <- $s0
	mov	x8, #4611686018427387904        ; =0x4000000000000000
	cmp	x3, x8
	b.ge	LBB0_32
; %bb.1:                                ; %L6
	cmp	x4, x8
	b.ge	LBB0_33
; %bb.2:                                ; %L11
	ldr	x13, [x0]
	ldr	x8, [x0, #16]
	ldr	x9, [x1]
	ldr	x10, [x2]
	lsl	x11, x8, #3
	cmp	x3, #1
	b.lt	LBB0_16
; %bb.3:                                ; %L32.lr.ph
	sub	x14, x9, #8
	add	x15, x13, #4
	mov	x12, #2305843009213693951       ; =0x1fffffffffffffff
	orr	x16, x12, x8, lsl #61
	mov	w12, #1                         ; =0x1
	mov	x17, x13
	b	LBB0_7
LBB0_4:                                 ; %L622
                                        ;   in Loop: Header=BB0_7 Depth=1
	fcmp	s1, #0.0
	add	x0, x10, x12, lsl #3
	b.eq	LBB0_15
; %bb.5:                                ; %L627
                                        ;   in Loop: Header=BB0_7 Depth=1
	ldur	d19, [x0, #-8]
	fmul	v19.2s, v19.2s, v1.s[0]
LBB0_6:                                 ; %L870
                                        ;   in Loop: Header=BB0_7 Depth=1
	fadd	v4.4s, v4.4s, v16.4s
	fadd	v7.4s, v7.4s, v17.4s
	fadd	v4.4s, v4.4s, v7.4s
	ext	v7.16b, v4.16b, v4.16b, #8
	fadd	v4.2s, v4.2s, v7.2s
	dup	v7.2s, v4.s[1]
	fadd	v4.2s, v4.2s, v7.2s
	fadd	v2.4s, v2.4s, v5.4s
	fadd	v3.4s, v3.4s, v6.4s
	fadd	v2.4s, v2.4s, v3.4s
	ext	v3.16b, v2.16b, v2.16b, #8
	fadd	v2.2s, v2.2s, v3.2s
	dup	v3.2s, v2.s[1]
	fadd	v2.2s, v2.2s, v3.2s
	zip1	v2.2s, v4.2s, v2.2s
	fadd	v2.2s, v2.2s, v18.2s
	fmla	v19.2s, v2.2s, v0.s[0]
	stur	d19, [x0, #-8]
	add	x12, x12, #1
	add	x17, x17, x11
	add	x16, x16, x8
	cmp	x12, x3
	b.gt	LBB0_17
LBB0_7:                                 ; %L32
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_10 Depth 2
                                        ;     Child Loop BB0_14 Depth 2
	cmp	x4, #16
	b.ge	LBB0_9
; %bb.8:                                ;   in Loop: Header=BB0_7 Depth=1
	movi	v2.2d, #0000000000000000
	mov	w0, #1                          ; =0x1
	movi	v3.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	b	LBB0_12
LBB0_9:                                 ; %L45.lr.ph
                                        ;   in Loop: Header=BB0_7 Depth=1
	movi	v4.2d, #0000000000000000
	mov	x0, x9
	movi	v7.2d, #0000000000000000
	mov	x2, x17
	mov	w1, #16                         ; =0x10
	movi	v16.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
LBB0_10:                                ; %L45
                                        ;   Parent Loop BB0_7 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	mov	x5, x0
	ld2	{ v18.4s, v19.4s }, [x5], #32
	ld2	{ v20.4s, v21.4s }, [x5]
	add	x5, x0, #64
	ld2	{ v22.4s, v23.4s }, [x5]
	add	x5, x0, #96
	ld2	{ v24.4s, v25.4s }, [x5]
	mov	x5, x2
	ld2	{ v26.4s, v27.4s }, [x5], #32
	ld2	{ v28.4s, v29.4s }, [x5]
	add	x5, x2, #64
	ld2	{ v30.4s, v31.4s }, [x5]
	add	x5, x2, #96
	ld2	{ v8.4s, v9.4s }, [x5]
	fmla	v7.4s, v20.4s, v28.4s
	fmla	v16.4s, v22.4s, v30.4s
	fmla	v17.4s, v24.4s, v8.4s
	fmla	v4.4s, v18.4s, v26.4s
	fmls	v4.4s, v19.4s, v27.4s
	fmls	v17.4s, v25.4s, v9.4s
	fmls	v16.4s, v23.4s, v31.4s
	fmls	v7.4s, v21.4s, v29.4s
	fmla	v3.4s, v21.4s, v28.4s
	fmla	v5.4s, v23.4s, v30.4s
	fmla	v6.4s, v25.4s, v8.4s
	fmla	v2.4s, v19.4s, v26.4s
	fmla	v2.4s, v18.4s, v27.4s
	fmla	v6.4s, v24.4s, v9.4s
	fmla	v5.4s, v22.4s, v31.4s
	fmla	v3.4s, v20.4s, v29.4s
	add	x1, x1, #16
	add	x2, x2, #128
	add	x0, x0, #128
	cmp	x1, x4
	b.le	LBB0_10
; %bb.11:                               ; %L76.loopexit
                                        ;   in Loop: Header=BB0_7 Depth=1
	sub	x0, x1, #15
LBB0_12:                                ; %L76
                                        ;   in Loop: Header=BB0_7 Depth=1
	movi	d18, #0000000000000000
	cmp	x0, x4
	b.gt	LBB0_4
; %bb.13:                               ; %L620.lr.ph
                                        ;   in Loop: Header=BB0_7 Depth=1
	add	x1, x0, x16
	add	x1, x15, x1, lsl #3
LBB0_14:                                ; %L620
                                        ;   Parent Loop BB0_7 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	ldp	s19, s20, [x1, #-4]
	fneg	s21, s20
	ldr	d22, [x14, x0, lsl #3]
	rev64	v23.2s, v22.2s
	fmla	v18.2s, v22.2s, v19.s[0]
	mov	v21.s[1], v20.s[0]
	fmla	v18.2s, v23.2s, v21.2s
	add	x0, x0, #1
	add	x1, x1, #8
	cmp	x0, x4
	b.le	LBB0_14
	b	LBB0_4
LBB0_15:                                ;   in Loop: Header=BB0_7 Depth=1
	movi	v19.2s, #128, lsl #24
	b	LBB0_6
LBB0_16:
	mov	w12, #1                         ; =0x1
LBB0_17:                                ; %L878.preheader
	cmp	x12, x3
	b.le	LBB0_19
LBB0_18:                                ; %L1728
	ldp	x29, x30, [sp, #16]             ; 16-byte Folded Reload
	ldp	d9, d8, [sp], #32               ; 16-byte Folded Reload
	ret
LBB0_19:                                ; %L881.lr.ph
	mov	x16, #2305843009213693951       ; =0x1fffffffffffffff
	add	x14, x12, x16
	mul	x17, x8, x14
	add	x14, x13, x17, lsl #3
	sub	x15, x9, #8
	add	x13, x13, #4
	add	x16, x17, x16
	b	LBB0_23
LBB0_20:                                ; %L1471
                                        ;   in Loop: Header=BB0_23 Depth=1
	fcmp	s1, #0.0
	add	x17, x10, x12, lsl #3
	b.eq	LBB0_31
; %bb.21:                               ; %L1476
                                        ;   in Loop: Header=BB0_23 Depth=1
	ldur	d19, [x17, #-8]
	fmul	v19.2s, v19.2s, v1.s[0]
LBB0_22:                                ; %L1719
                                        ;   in Loop: Header=BB0_23 Depth=1
	fadd	v4.4s, v4.4s, v16.4s
	fadd	v7.4s, v7.4s, v17.4s
	fadd	v4.4s, v4.4s, v7.4s
	ext	v7.16b, v4.16b, v4.16b, #8
	fadd	v4.2s, v4.2s, v7.2s
	dup	v7.2s, v4.s[1]
	fadd	v4.2s, v4.2s, v7.2s
	fadd	v2.4s, v2.4s, v5.4s
	fadd	v3.4s, v3.4s, v6.4s
	fadd	v2.4s, v2.4s, v3.4s
	ext	v3.16b, v2.16b, v2.16b, #8
	fadd	v2.2s, v2.2s, v3.2s
	dup	v3.2s, v2.s[1]
	fadd	v2.2s, v2.2s, v3.2s
	zip1	v2.2s, v4.2s, v2.2s
	fadd	v2.2s, v2.2s, v18.2s
	fmla	v19.2s, v2.2s, v0.s[0]
	stur	d19, [x17, #-8]
	add	x12, x12, #1
	add	x14, x14, x11
	add	x16, x16, x8
	cmp	x12, x3
	b.gt	LBB0_18
LBB0_23:                                ; %L881
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_26 Depth 2
                                        ;     Child Loop BB0_30 Depth 2
	cmp	x4, #16
	b.ge	LBB0_25
; %bb.24:                               ;   in Loop: Header=BB0_23 Depth=1
	movi	v2.2d, #0000000000000000
	mov	w17, #1                         ; =0x1
	movi	v3.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	b	LBB0_28
LBB0_25:                                ; %L894.lr.ph
                                        ;   in Loop: Header=BB0_23 Depth=1
	movi	v4.2d, #0000000000000000
	mov	x17, x9
	movi	v7.2d, #0000000000000000
	mov	x1, x14
	mov	w0, #16                         ; =0x10
	movi	v16.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
LBB0_26:                                ; %L894
                                        ;   Parent Loop BB0_23 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	mov	x2, x17
	ld2	{ v18.4s, v19.4s }, [x2], #32
	ld2	{ v20.4s, v21.4s }, [x2]
	add	x2, x17, #64
	ld2	{ v22.4s, v23.4s }, [x2]
	add	x2, x17, #96
	ld2	{ v24.4s, v25.4s }, [x2]
	mov	x2, x1
	ld2	{ v26.4s, v27.4s }, [x2], #32
	ld2	{ v28.4s, v29.4s }, [x2]
	add	x2, x1, #64
	ld2	{ v30.4s, v31.4s }, [x2]
	add	x2, x1, #96
	ld2	{ v8.4s, v9.4s }, [x2]
	fmla	v7.4s, v20.4s, v28.4s
	fmla	v16.4s, v22.4s, v30.4s
	fmla	v17.4s, v24.4s, v8.4s
	fmla	v4.4s, v18.4s, v26.4s
	fmls	v4.4s, v19.4s, v27.4s
	fmls	v17.4s, v25.4s, v9.4s
	fmls	v16.4s, v23.4s, v31.4s
	fmls	v7.4s, v21.4s, v29.4s
	fmla	v3.4s, v21.4s, v28.4s
	fmla	v5.4s, v23.4s, v30.4s
	fmla	v6.4s, v25.4s, v8.4s
	fmla	v2.4s, v19.4s, v26.4s
	fmla	v2.4s, v18.4s, v27.4s
	fmla	v6.4s, v24.4s, v9.4s
	fmla	v5.4s, v22.4s, v31.4s
	fmla	v3.4s, v20.4s, v29.4s
	add	x0, x0, #16
	add	x1, x1, #128
	add	x17, x17, #128
	cmp	x0, x4
	b.le	LBB0_26
; %bb.27:                               ; %L925.loopexit
                                        ;   in Loop: Header=BB0_23 Depth=1
	sub	x17, x0, #15
LBB0_28:                                ; %L925
                                        ;   in Loop: Header=BB0_23 Depth=1
	movi	d18, #0000000000000000
	cmp	x17, x4
	b.gt	LBB0_20
; %bb.29:                               ; %L1469.lr.ph
                                        ;   in Loop: Header=BB0_23 Depth=1
	add	x0, x17, x16
	add	x0, x13, x0, lsl #3
LBB0_30:                                ; %L1469
                                        ;   Parent Loop BB0_23 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	ldp	s19, s20, [x0, #-4]
	fneg	s21, s20
	ldr	d22, [x15, x17, lsl #3]
	rev64	v23.2s, v22.2s
	fmla	v18.2s, v22.2s, v19.s[0]
	mov	v21.s[1], v20.s[0]
	fmla	v18.2s, v23.2s, v21.2s
	add	x17, x17, #1
	add	x0, x0, #8
	cmp	x17, x4
	b.le	LBB0_30
	b	LBB0_20
LBB0_31:                                ;   in Loop: Header=BB0_23 Depth=1
	movi	v19.2s, #128, lsl #24
	b	LBB0_22
LBB0_32:                                ; %L4
Lloh0:
	adrp	x0, "l_jl_sym#gemv!#8896.jit"@PAGE
Lloh1:
	add	x0, x0, "l_jl_sym#gemv!#8896.jit"@PAGEOFF
	mov	x1, x3
	bl	_j_throw_vectorized_length_8895
LBB0_33:                                ; %L9
Lloh2:
	adrp	x0, "l_jl_sym#gemv!#8896.jit"@PAGE
Lloh3:
	add	x0, x0, "l_jl_sym#gemv!#8896.jit"@PAGEOFF
	mov	x1, x4
	bl	_j_throw_vectorized_length_8895
	.loh AdrpAdd	Lloh0, Lloh1
	.loh AdrpAdd	Lloh2, Lloh3
                                        ; -- End function
.set "l_jl_sym#gemv!#8896.jit", 4379089112
.subsections_via_symbols
