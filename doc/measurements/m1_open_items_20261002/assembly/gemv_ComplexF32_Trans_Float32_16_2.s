	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	"_julia_gemv_kernel!_10107"     ; -- Begin function julia_gemv_kernel!_10107
	.p2align	2
"_julia_gemv_kernel!_10107":            ; @"julia_gemv_kernel!_10107"
; Function Signature: gemv_kernel!(InnerBLAS.Vectorized{16, 2}, InnerBLAS.UnitStride, InnerBLAS.Trans, Float32, Array{Base.Complex{Float32}, 2}, Array{Base.Complex{Float32}, 1}, Float32, Array{Base.Complex{Float32}, 1}, Int64, Int64, Nothing)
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
	sub	sp, sp, #176
	stp	d15, d14, [sp, #96]             ; 16-byte Folded Spill
	stp	d13, d12, [sp, #112]            ; 16-byte Folded Spill
	stp	d11, d10, [sp, #128]            ; 16-byte Folded Spill
	stp	d9, d8, [sp, #144]              ; 16-byte Folded Spill
	stp	x29, x30, [sp, #160]            ; 16-byte Folded Spill
	mov	x8, #4611686018427387904        ; =0x4000000000000000
	cmp	x3, x8
	b.ge	LBB0_32
; %bb.1:                                ; %L6
	;DEBUG_VALUE: gemv_kernel!:β <- $s1
	;DEBUG_VALUE: gemv_kernel!:α <- $s0
	cmp	x4, x8
	b.ge	LBB0_33
; %bb.2:                                ; %L11
	fmov	s8, s1
	;DEBUG_VALUE: gemv_kernel!:β <- $s8
	fmov	s9, s0
	;DEBUG_VALUE: gemv_kernel!:α <- $s9
	ldr	x13, [x0]
	ldr	x8, [x0, #16]
	ldr	x9, [x1]
	ldr	x10, [x2]
	lsl	x11, x8, #3
	cmp	x3, #2
	b.ge	LBB0_6
; %bb.3:
	mov	w12, #1                         ; =0x1
LBB0_4:                                 ; %L1465.preheader
	cmp	x12, x3
	b.le	LBB0_19
LBB0_5:                                 ; %L2315
	ldp	x29, x30, [sp, #160]            ; 16-byte Folded Reload
	ldp	d9, d8, [sp, #144]              ; 16-byte Folded Reload
	ldp	d11, d10, [sp, #128]            ; 16-byte Folded Reload
	ldp	d13, d12, [sp, #112]            ; 16-byte Folded Reload
	ldp	d15, d14, [sp, #96]             ; 16-byte Folded Reload
	add	sp, sp, #176
	ret
LBB0_6:                                 ; %L32.lr.ph
	sub	x14, x9, #4
	sub	x15, x13, #4
	mov	w12, #1                         ; =0x1
	mov	x16, #2305843009213693951       ; =0x1fffffffffffffff
	stp	q9, q8, [sp]                    ; 32-byte Folded Spill
	b	LBB0_9
LBB0_7:                                 ; %L1188.preheader.split
                                        ;   in Loop: Header=BB0_9 Depth=1
	fmul	s0, s5, s9
	fmul	s1, s4, s9
	stp	s0, s1, [x17, #-8]
	fadd	s0, s3, s27
	fadd	s1, s2, s26
	fmul	s2, s0, s9
	fmul	s3, s1, s9
	add	x12, x12, #2
LBB0_8:                                 ; %L1463
                                        ;   in Loop: Header=BB0_9 Depth=1
	add	x17, x10, x12, lsl #3
	stp	s2, s3, [x17, #-16]
	add	x17, x12, #1
	cmp	x17, x3
	b.gt	LBB0_4
LBB0_9:                                 ; %L32
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_12 Depth 2
                                        ;     Child Loop BB0_16 Depth 2
	cmp	x4, #16
	b.ge	LBB0_11
; %bb.10:                               ;   in Loop: Header=BB0_9 Depth=1
	movi	v18.2d, #0000000000000000
	mov	w17, #1                         ; =0x1
	movi	v19.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v11.2d, #0000000000000000
	movi	v14.2d, #0000000000000000
	movi	v15.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v22.2d, #0000000000000000
	movi	v23.2d, #0000000000000000
	movi	v24.2d, #0000000000000000
	movi	v25.2d, #0000000000000000
	movi	v10.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	b	LBB0_14
LBB0_11:                                ; %L53.lr.ph
                                        ;   in Loop: Header=BB0_9 Depth=1
	movi	v10.2d, #0000000000000000
	add	x0, x12, x16
	madd	x17, x11, x12, x13
	movi	v7.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v22.2d, #0000000000000000
	movi	v23.2d, #0000000000000000
	madd	x0, x11, x0, x13
	mov	x2, x9
	mov	w1, #16                         ; =0x10
	movi	v24.2d, #0000000000000000
	movi	v25.2d, #0000000000000000
	movi	v11.2d, #0000000000000000
	movi	v14.2d, #0000000000000000
	movi	v15.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
LBB0_12:                                ; %L53
                                        ;   Parent Loop BB0_9 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	stp	q15, q14, [sp, #32]             ; 32-byte Folded Spill
	stp	q11, q10, [sp, #64]             ; 32-byte Folded Spill
	mov	x5, x2
	ld2	{ v26.4s, v27.4s }, [x5], #32
	add	x6, x2, #64
	ld2	{ v30.4s, v31.4s }, [x6]
	add	x6, x2, #96
	ld2	{ v8.4s, v9.4s }, [x6]
	ld2	{ v28.4s, v29.4s }, [x5]
	mov	x5, x0
	ld2	{ v12.4s, v13.4s }, [x5], #32
	add	x6, x0, #64
	ld2	{ v14.4s, v15.4s }, [x6]
	add	x6, x0, #96
	ld2	{ v2.4s, v3.4s }, [x6]
	ld2	{ v10.4s, v11.4s }, [x5]
	fmla	v24.4s, v30.4s, v14.4s
	fmla	v22.4s, v26.4s, v12.4s
	fmla	v25.4s, v8.4s, v2.4s
	fmla	v20.4s, v31.4s, v14.4s
	fmla	v21.4s, v9.4s, v2.4s
	fmla	v18.4s, v27.4s, v12.4s
	fmla	v18.4s, v26.4s, v13.4s
	mov	x5, x17
	fmls	v22.4s, v27.4s, v13.4s
	ld2	{ v12.4s, v13.4s }, [x5], #32
	fmla	v23.4s, v28.4s, v10.4s
	fmla	v21.4s, v8.4s, v3.4s
	fmla	v20.4s, v30.4s, v15.4s
	ld2	{ v0.4s, v1.4s }, [x5]
	add	x5, x17, #64
	ld2	{ v4.4s, v5.4s }, [x5]
	fmls	v25.4s, v9.4s, v3.4s
	add	x5, x17, #96
	ld2	{ v2.4s, v3.4s }, [x5]
	fmls	v24.4s, v31.4s, v15.4s
	ldp	q15, q14, [sp, #32]             ; 32-byte Folded Reload
	fmla	v19.4s, v29.4s, v10.4s
	fmla	v19.4s, v28.4s, v11.4s
	fmla	v7.4s, v28.4s, v0.4s
	fmla	v16.4s, v30.4s, v4.4s
	fmla	v17.4s, v8.4s, v2.4s
	fmls	v23.4s, v29.4s, v11.4s
	ldp	q11, q10, [sp, #64]             ; 32-byte Folded Reload
	fmla	v10.4s, v26.4s, v12.4s
	fmls	v10.4s, v27.4s, v13.4s
	fmls	v17.4s, v9.4s, v3.4s
	fmla	v14.4s, v29.4s, v0.4s
	fmla	v15.4s, v31.4s, v4.4s
	fmls	v16.4s, v31.4s, v5.4s
	fmla	v6.4s, v9.4s, v2.4s
	fmla	v11.4s, v27.4s, v12.4s
	fmla	v11.4s, v26.4s, v13.4s
	fmla	v6.4s, v8.4s, v3.4s
	fmla	v15.4s, v30.4s, v5.4s
	fmls	v7.4s, v29.4s, v1.4s
	add	x1, x1, #16
	fmla	v14.4s, v28.4s, v1.4s
	add	x17, x17, #128
	add	x0, x0, #128
	add	x2, x2, #128
	cmp	x1, x4
	b.le	LBB0_12
; %bb.13:                               ; %L103.loopexit
                                        ;   in Loop: Header=BB0_9 Depth=1
	sub	x17, x1, #15
	ldp	q9, q8, [sp]                    ; 32-byte Folded Reload
LBB0_14:                                ; %L103
                                        ;   in Loop: Header=BB0_9 Depth=1
	movi	d28, #0000000000000000
	movi	d29, #0000000000000000
	movi	d27, #0000000000000000
	movi	d26, #0000000000000000
	cmp	x17, x4
	b.gt	LBB0_17
; %bb.15:                               ; %guard_exit497.lr.ph
                                        ;   in Loop: Header=BB0_9 Depth=1
	add	x2, x12, x16
	lsl	x5, x17, #3
	add	x0, x14, x5
	madd	x1, x12, x8, x17
	add	x1, x15, x1, lsl #3
	madd	x2, x11, x2, x5
	add	x2, x15, x2
LBB0_16:                                ; %guard_exit497
                                        ;   Parent Loop BB0_9 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	ldp	s0, s1, [x0, #-4]
	ldp	s2, s3, [x2, #-4]
	fmadd	s4, s2, s0, s28
	fmsub	s28, s3, s1, s4
	fmadd	s2, s2, s1, s29
	fmadd	s29, s3, s0, s2
	ldp	s2, s3, [x1, #-4]
	fmadd	s4, s2, s0, s27
	fmsub	s27, s3, s1, s4
	fmadd	s1, s2, s1, s26
	add	x17, x17, #1
	fmadd	s26, s3, s0, s1
	add	x0, x0, #8
	add	x1, x1, #8
	add	x2, x2, #8
	cmp	x17, x4
	b.le	LBB0_16
LBB0_17:                                ; %L1188.preheader
                                        ;   in Loop: Header=BB0_9 Depth=1
	fadd	v0.4s, v22.4s, v24.4s
	fadd	v1.4s, v23.4s, v25.4s
	fadd	v0.4s, v0.4s, v1.4s
	ext	v1.16b, v0.16b, v0.16b, #8
	fadd	v0.2s, v0.2s, v1.2s
	dup	v1.2s, v0.s[1]
	fadd	v0.2s, v0.2s, v1.2s
	fadd	v1.4s, v18.4s, v20.4s
	fadd	v2.4s, v19.4s, v21.4s
	fadd	v1.4s, v1.4s, v2.4s
	ext	v2.16b, v1.16b, v1.16b, #8
	fadd	v1.2s, v1.2s, v2.2s
	dup	v2.2s, v1.s[1]
	fadd	v1.2s, v1.2s, v2.2s
	fadd	v2.4s, v10.4s, v16.4s
	fadd	v3.4s, v7.4s, v17.4s
	fadd	v2.4s, v2.4s, v3.4s
	ext	v3.16b, v2.16b, v2.16b, #8
	fadd	v2.2s, v2.2s, v3.2s
	dup	v3.2s, v2.s[1]
	fadd	v4.4s, v11.4s, v15.4s
	fadd	v5.4s, v14.4s, v6.4s
	fadd	v4.4s, v4.4s, v5.4s
	ext	v5.16b, v4.16b, v4.16b, #8
	fadd	v4.2s, v4.2s, v5.2s
	dup	v5.2s, v4.s[1]
	fadd	v3.2s, v2.2s, v3.2s
	fadd	v2.2s, v4.2s, v5.2s
	fcmp	s8, #0.0
	add	x17, x10, x12, lsl #3
	fadd	s5, s0, s28
	fadd	s4, s1, s29
	b.eq	LBB0_7
; %bb.18:                               ; %L1188.preheader.split.us
                                        ;   in Loop: Header=BB0_9 Depth=1
	ldp	s0, s1, [x17, #-8]
	fmul	s0, s0, s8
	fmul	s1, s1, s8
	fmadd	s0, s9, s5, s0
	fmadd	s1, s9, s4, s1
	stur	s0, [x17, #-8]
	stur	s1, [x17, #-4]
	fadd	s0, s3, s27
	fadd	s1, s2, s26
	ldp	s2, s3, [x17]
	fmul	s2, s2, s8
	fmul	s3, s3, s8
	fmadd	s2, s9, s0, s2
	fmadd	s3, s9, s1, s3
	add	x12, x12, #2
	b	LBB0_8
LBB0_19:                                ; %L1468.lr.ph
	mov	x16, #2305843009213693951       ; =0x1fffffffffffffff
	add	x14, x12, x16
	mul	x17, x8, x14
	add	x14, x13, x17, lsl #3
	sub	x15, x9, #8
	add	x13, x13, #4
	add	x16, x17, x16
	b	LBB0_23
LBB0_20:                                ; %L2058
                                        ;   in Loop: Header=BB0_23 Depth=1
	fcmp	s8, #0.0
	add	x17, x10, x12, lsl #3
	b.eq	LBB0_31
; %bb.21:                               ; %L2063
                                        ;   in Loop: Header=BB0_23 Depth=1
	ldur	d0, [x17, #-8]
	fmul	v19.2s, v0.2s, v8.s[0]
LBB0_22:                                ; %L2306
                                        ;   in Loop: Header=BB0_23 Depth=1
	fadd	v0.4s, v4.4s, v16.4s
	fadd	v1.4s, v7.4s, v17.4s
	fadd	v0.4s, v0.4s, v1.4s
	ext	v1.16b, v0.16b, v0.16b, #8
	fadd	v0.2s, v0.2s, v1.2s
	dup	v1.2s, v0.s[1]
	fadd	v0.2s, v0.2s, v1.2s
	fadd	v1.4s, v2.4s, v5.4s
	fadd	v2.4s, v3.4s, v6.4s
	fadd	v1.4s, v1.4s, v2.4s
	ext	v2.16b, v1.16b, v1.16b, #8
	fadd	v1.2s, v1.2s, v2.2s
	dup	v2.2s, v1.s[1]
	fadd	v1.2s, v1.2s, v2.2s
	zip1	v0.2s, v0.2s, v1.2s
	fadd	v0.2s, v0.2s, v18.2s
	fmla	v19.2s, v0.2s, v9.s[0]
	stur	d19, [x17, #-8]
	add	x12, x12, #1
	add	x14, x14, x11
	add	x16, x16, x8
	cmp	x12, x3
	b.gt	LBB0_5
LBB0_23:                                ; %L1468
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
LBB0_25:                                ; %L1481.lr.ph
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
LBB0_26:                                ; %L1481
                                        ;   Parent Loop BB0_23 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	mov	x2, x17
	ld2	{ v0.4s, v1.4s }, [x2], #32
	ld2	{ v18.4s, v19.4s }, [x2]
	add	x2, x17, #64
	ld2	{ v20.4s, v21.4s }, [x2]
	add	x2, x17, #96
	ld2	{ v22.4s, v23.4s }, [x2]
	mov	x2, x1
	ld2	{ v24.4s, v25.4s }, [x2], #32
	ld2	{ v26.4s, v27.4s }, [x2]
	add	x2, x1, #64
	ld2	{ v28.4s, v29.4s }, [x2]
	add	x2, x1, #96
	ld2	{ v30.4s, v31.4s }, [x2]
	fmla	v7.4s, v18.4s, v26.4s
	fmla	v16.4s, v20.4s, v28.4s
	fmla	v17.4s, v22.4s, v30.4s
	fmla	v4.4s, v0.4s, v24.4s
	fmls	v4.4s, v1.4s, v25.4s
	fmls	v17.4s, v23.4s, v31.4s
	fmls	v16.4s, v21.4s, v29.4s
	fmls	v7.4s, v19.4s, v27.4s
	fmla	v3.4s, v19.4s, v26.4s
	fmla	v5.4s, v21.4s, v28.4s
	fmla	v6.4s, v23.4s, v30.4s
	fmla	v2.4s, v1.4s, v24.4s
	fmla	v2.4s, v0.4s, v25.4s
	fmla	v6.4s, v22.4s, v31.4s
	fmla	v5.4s, v20.4s, v29.4s
	fmla	v3.4s, v18.4s, v27.4s
	add	x0, x0, #16
	add	x1, x1, #128
	add	x17, x17, #128
	cmp	x0, x4
	b.le	LBB0_26
; %bb.27:                               ; %L1512.loopexit
                                        ;   in Loop: Header=BB0_23 Depth=1
	sub	x17, x0, #15
LBB0_28:                                ; %L1512
                                        ;   in Loop: Header=BB0_23 Depth=1
	movi	d18, #0000000000000000
	cmp	x17, x4
	b.gt	LBB0_20
; %bb.29:                               ; %L2056.lr.ph
                                        ;   in Loop: Header=BB0_23 Depth=1
	add	x0, x17, x16
	add	x0, x13, x0, lsl #3
LBB0_30:                                ; %L2056
                                        ;   Parent Loop BB0_23 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	ldp	s0, s1, [x0, #-4]
	fneg	s19, s1
	ldr	d20, [x15, x17, lsl #3]
	rev64	v21.2s, v20.2s
	fmla	v18.2s, v20.2s, v0.s[0]
	mov	v19.s[1], v1.s[0]
	fmla	v18.2s, v21.2s, v19.2s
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
	adrp	x0, "l_jl_sym#gemv!#10212.jit"@PAGE
Lloh1:
	add	x0, x0, "l_jl_sym#gemv!#10212.jit"@PAGEOFF
	mov	x1, x3
	bl	_j_throw_vectorized_length_10211
LBB0_33:                                ; %L9
Lloh2:
	adrp	x0, "l_jl_sym#gemv!#10212.jit"@PAGE
Lloh3:
	add	x0, x0, "l_jl_sym#gemv!#10212.jit"@PAGEOFF
	mov	x1, x4
	bl	_j_throw_vectorized_length_10211
	.loh AdrpAdd	Lloh0, Lloh1
	.loh AdrpAdd	Lloh2, Lloh3
                                        ; -- End function
	.section	__TEXT,__literal16,16byte_literals
	.p2align	2, 0x0                          ; @"_j_const#1"
"l__j_const#1":
	.space	16

.set "l_jl_sym#gemv!#10212.jit", 4379089112
.subsections_via_symbols
