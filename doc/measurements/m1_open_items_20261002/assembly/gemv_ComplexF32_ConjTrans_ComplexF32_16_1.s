	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	"_julia_gemv_kernel!_8971"      ; -- Begin function julia_gemv_kernel!_8971
	.p2align	2
"_julia_gemv_kernel!_8971":             ; @"julia_gemv_kernel!_8971"
; Function Signature: gemv_kernel!(InnerBLAS.Vectorized{16, 1}, InnerBLAS.UnitStride, InnerBLAS.ConjTrans, Base.Complex{Float32}, Array{Base.Complex{Float32}, 2}, Array{Base.Complex{Float32}, 1}, Base.Complex{Float32}, Array{Base.Complex{Float32}, 1}, Int64, Int64, Nothing)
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
	stp	d13, d12, [sp, #-64]!           ; 16-byte Folded Spill
	stp	d11, d10, [sp, #16]             ; 16-byte Folded Spill
	stp	d9, d8, [sp, #32]               ; 16-byte Folded Spill
	stp	x29, x30, [sp, #48]             ; 16-byte Folded Spill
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
	lsl	x10, x13, #3
	cmp	x5, #1
	b.lt	LBB0_16
; %bb.3:                                ; %L32.lr.ph
	ldp	s0, s1, [x3]
	fcmp	s0, #0.0
	cset	w11, ne
	fcmp	s1, #0.0
	csinc	w14, w11, wzr, eq
	fneg	s2, s1
	ldp	s4, s3, [x0]
	fneg	s5, s3
	sub	x15, x8, #4
	mov	w11, #1                         ; =0x1
	mov	x16, x12
	b	LBB0_6
LBB0_4:                                 ; %L761
                                        ;   in Loop: Header=BB0_6 Depth=1
	ldp	s25, s26, [x17, #-8]
	fmul	s24, s25, s0
	fmadd	s24, s2, s26, s24
	fmul	s26, s26, s0
	fmadd	s25, s1, s25, s26
LBB0_5:                                 ; %L1351
                                        ;   in Loop: Header=BB0_6 Depth=1
	fadd	v16.4s, v16.4s, v20.4s
	fadd	v19.4s, v19.4s, v21.4s
	fadd	v16.4s, v16.4s, v19.4s
	ext	v19.16b, v16.16b, v16.16b, #8
	fadd	v16.2s, v16.2s, v19.2s
	dup	v19.2s, v16.s[1]
	fadd	v16.2s, v16.2s, v19.2s
	fadd	v6.4s, v6.4s, v17.4s
	fadd	v7.4s, v7.4s, v18.4s
	fadd	v6.4s, v6.4s, v7.4s
	ext	v7.16b, v6.16b, v6.16b, #8
	fadd	v6.2s, v6.2s, v7.2s
	dup	v7.2s, v6.s[1]
	fadd	v6.2s, v6.2s, v7.2s
	fadd	s7, s16, s23
	fadd	s6, s6, s22
	fmadd	s16, s5, s6, s24
	fmadd	s16, s4, s7, s16
	fmadd	s7, s3, s7, s25
	fmadd	s6, s4, s6, s7
	stp	s16, s6, [x17, #-8]
	add	x11, x11, #1
	add	x16, x16, x10
	cmp	x11, x5
	b.gt	LBB0_17
LBB0_6:                                 ; %L32
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_9 Depth 2
                                        ;     Child Loop BB0_13 Depth 2
	cmp	x6, #16
	b.ge	LBB0_8
; %bb.7:                                ;   in Loop: Header=BB0_6 Depth=1
	movi	v6.2d, #0000000000000000
	mov	w17, #1                         ; =0x1
	movi	v7.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	b	LBB0_11
LBB0_8:                                 ; %L45.lr.ph
                                        ;   in Loop: Header=BB0_6 Depth=1
	movi	v16.2d, #0000000000000000
	mov	x17, x8
	movi	v19.2d, #0000000000000000
	mov	x2, x16
	mov	w1, #16                         ; =0x10
	movi	v20.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
LBB0_9:                                 ; %L45
                                        ;   Parent Loop BB0_6 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	mov	x4, x17
	ld2	{ v22.4s, v23.4s }, [x4], #32
	ld2	{ v24.4s, v25.4s }, [x4]
	add	x4, x17, #64
	ld2	{ v26.4s, v27.4s }, [x4]
	add	x4, x17, #96
	ld2	{ v28.4s, v29.4s }, [x4]
	mov	x4, x2
	ld2	{ v30.4s, v31.4s }, [x4], #32
	ld2	{ v8.4s, v9.4s }, [x4]
	add	x4, x2, #64
	ld2	{ v10.4s, v11.4s }, [x4]
	add	x4, x2, #96
	ld2	{ v12.4s, v13.4s }, [x4]
	fmla	v19.4s, v24.4s, v8.4s
	fmla	v20.4s, v26.4s, v10.4s
	fmla	v21.4s, v28.4s, v12.4s
	fmla	v16.4s, v22.4s, v30.4s
	fmla	v16.4s, v23.4s, v31.4s
	fmla	v21.4s, v29.4s, v13.4s
	fmla	v20.4s, v27.4s, v11.4s
	fmla	v19.4s, v25.4s, v9.4s
	fmla	v7.4s, v25.4s, v8.4s
	fmla	v17.4s, v27.4s, v10.4s
	fmla	v18.4s, v29.4s, v12.4s
	fmla	v6.4s, v23.4s, v30.4s
	fmls	v6.4s, v22.4s, v31.4s
	fmls	v18.4s, v28.4s, v13.4s
	fmls	v17.4s, v26.4s, v11.4s
	fmls	v7.4s, v24.4s, v9.4s
	add	x1, x1, #16
	add	x2, x2, #128
	add	x17, x17, #128
	cmp	x1, x6
	b.le	LBB0_9
; %bb.10:                               ; %L76.loopexit
                                        ;   in Loop: Header=BB0_6 Depth=1
	sub	x17, x1, #15
LBB0_11:                                ; %L76
                                        ;   in Loop: Header=BB0_6 Depth=1
	movi	d23, #0000000000000000
	movi	d22, #0000000000000000
	cmp	x17, x6
	b.gt	LBB0_14
; %bb.12:                               ; %L621.lr.ph
                                        ;   in Loop: Header=BB0_6 Depth=1
	lsl	x1, x17, #3
LBB0_13:                                ; %L621
                                        ;   Parent Loop BB0_6 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	add	x2, x15, x1
	ldp	s24, s25, [x2, #-4]
	add	x2, x16, x1
	ldp	s26, s27, [x2, #-8]
	fmadd	s23, s26, s24, s23
	fmadd	s23, s27, s25, s23
	fmadd	s22, s26, s25, s22
	fmsub	s22, s27, s24, s22
	add	x17, x17, #1
	add	x1, x1, #8
	cmp	x17, x6
	b.le	LBB0_13
LBB0_14:                                ; %L623
                                        ;   in Loop: Header=BB0_6 Depth=1
	add	x17, x9, x11, lsl #3
	cbnz	w14, LBB0_4
; %bb.15:                               ;   in Loop: Header=BB0_6 Depth=1
	movi	v24.2s, #128, lsl #24
	movi	v25.2s, #128, lsl #24
	b	LBB0_5
LBB0_16:
	mov	w11, #1                         ; =0x1
LBB0_17:                                ; %L1359.preheader
	cmp	x11, x5
	b.le	LBB0_19
LBB0_18:                                ; %L2690
	ldp	x29, x30, [sp, #48]             ; 16-byte Folded Reload
	ldp	d9, d8, [sp, #32]               ; 16-byte Folded Reload
	ldp	d11, d10, [sp, #16]             ; 16-byte Folded Reload
	ldp	d13, d12, [sp], #64             ; 16-byte Folded Reload
	ret
LBB0_19:                                ; %L1362.lr.ph
	ldp	s0, s1, [x3]
	fcmp	s0, #0.0
	cset	w14, ne
	fcmp	s1, #0.0
	csinc	w14, w14, wzr, eq
	fneg	s2, s1
	ldp	s4, s3, [x0]
	fneg	s5, s3
	sub	x15, x11, #1
	mul	x13, x13, x15
	add	x12, x12, x13, lsl #3
	sub	x13, x8, #4
	b	LBB0_22
LBB0_20:                                ; %L2091
                                        ;   in Loop: Header=BB0_22 Depth=1
	ldp	s25, s26, [x15, #-8]
	fmul	s24, s25, s0
	fmadd	s24, s2, s26, s24
	fmul	s26, s26, s0
	fmadd	s25, s1, s25, s26
LBB0_21:                                ; %L2681
                                        ;   in Loop: Header=BB0_22 Depth=1
	fadd	v16.4s, v16.4s, v20.4s
	fadd	v19.4s, v19.4s, v21.4s
	fadd	v16.4s, v16.4s, v19.4s
	ext	v19.16b, v16.16b, v16.16b, #8
	fadd	v16.2s, v16.2s, v19.2s
	dup	v19.2s, v16.s[1]
	fadd	v16.2s, v16.2s, v19.2s
	fadd	v6.4s, v6.4s, v17.4s
	fadd	v7.4s, v7.4s, v18.4s
	fadd	v6.4s, v6.4s, v7.4s
	ext	v7.16b, v6.16b, v6.16b, #8
	fadd	v6.2s, v6.2s, v7.2s
	dup	v7.2s, v6.s[1]
	fadd	v6.2s, v6.2s, v7.2s
	fadd	s7, s16, s23
	fadd	s6, s6, s22
	fmadd	s16, s5, s6, s24
	fmadd	s16, s4, s7, s16
	fmadd	s7, s3, s7, s25
	fmadd	s6, s4, s6, s7
	stp	s16, s6, [x15, #-8]
	add	x11, x11, #1
	add	x12, x12, x10
	cmp	x11, x5
	b.gt	LBB0_18
LBB0_22:                                ; %L1362
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_25 Depth 2
                                        ;     Child Loop BB0_29 Depth 2
	cmp	x6, #16
	b.ge	LBB0_24
; %bb.23:                               ;   in Loop: Header=BB0_22 Depth=1
	movi	v6.2d, #0000000000000000
	mov	w15, #1                         ; =0x1
	movi	v7.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	b	LBB0_27
LBB0_24:                                ; %L1375.lr.ph
                                        ;   in Loop: Header=BB0_22 Depth=1
	movi	v16.2d, #0000000000000000
	mov	x15, x8
	movi	v19.2d, #0000000000000000
	mov	x17, x12
	mov	w16, #16                        ; =0x10
	movi	v20.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
LBB0_25:                                ; %L1375
                                        ;   Parent Loop BB0_22 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	mov	x0, x15
	ld2	{ v22.4s, v23.4s }, [x0], #32
	ld2	{ v24.4s, v25.4s }, [x0]
	add	x0, x15, #64
	ld2	{ v26.4s, v27.4s }, [x0]
	add	x0, x15, #96
	ld2	{ v28.4s, v29.4s }, [x0]
	mov	x0, x17
	ld2	{ v30.4s, v31.4s }, [x0], #32
	ld2	{ v8.4s, v9.4s }, [x0]
	add	x0, x17, #64
	ld2	{ v10.4s, v11.4s }, [x0]
	add	x0, x17, #96
	ld2	{ v12.4s, v13.4s }, [x0]
	fmla	v19.4s, v24.4s, v8.4s
	fmla	v20.4s, v26.4s, v10.4s
	fmla	v21.4s, v28.4s, v12.4s
	fmla	v16.4s, v22.4s, v30.4s
	fmla	v16.4s, v23.4s, v31.4s
	fmla	v21.4s, v29.4s, v13.4s
	fmla	v20.4s, v27.4s, v11.4s
	fmla	v19.4s, v25.4s, v9.4s
	fmla	v7.4s, v25.4s, v8.4s
	fmla	v17.4s, v27.4s, v10.4s
	fmla	v18.4s, v29.4s, v12.4s
	fmla	v6.4s, v23.4s, v30.4s
	fmls	v6.4s, v22.4s, v31.4s
	fmls	v18.4s, v28.4s, v13.4s
	fmls	v17.4s, v26.4s, v11.4s
	fmls	v7.4s, v24.4s, v9.4s
	add	x16, x16, #16
	add	x17, x17, #128
	add	x15, x15, #128
	cmp	x16, x6
	b.le	LBB0_25
; %bb.26:                               ; %L1406.loopexit
                                        ;   in Loop: Header=BB0_22 Depth=1
	sub	x15, x16, #15
LBB0_27:                                ; %L1406
                                        ;   in Loop: Header=BB0_22 Depth=1
	movi	d23, #0000000000000000
	movi	d22, #0000000000000000
	cmp	x15, x6
	b.gt	LBB0_30
; %bb.28:                               ; %L1951.lr.ph
                                        ;   in Loop: Header=BB0_22 Depth=1
	lsl	x16, x15, #3
LBB0_29:                                ; %L1951
                                        ;   Parent Loop BB0_22 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	add	x17, x13, x16
	ldp	s24, s25, [x17, #-4]
	add	x17, x12, x16
	ldp	s26, s27, [x17, #-8]
	fmadd	s23, s26, s24, s23
	fmadd	s23, s27, s25, s23
	fmadd	s22, s26, s25, s22
	fmsub	s22, s27, s24, s22
	add	x15, x15, #1
	add	x16, x16, #8
	cmp	x15, x6
	b.le	LBB0_29
LBB0_30:                                ; %L1953
                                        ;   in Loop: Header=BB0_22 Depth=1
	add	x15, x9, x11, lsl #3
	cbnz	w14, LBB0_20
; %bb.31:                               ;   in Loop: Header=BB0_22 Depth=1
	movi	v24.2s, #128, lsl #24
	movi	v25.2s, #128, lsl #24
	b	LBB0_21
LBB0_32:                                ; %L4
Lloh0:
	adrp	x0, "l_jl_sym#gemv!#9044.jit"@PAGE
Lloh1:
	add	x0, x0, "l_jl_sym#gemv!#9044.jit"@PAGEOFF
	mov	x1, x5
	bl	_j_throw_vectorized_length_9043
LBB0_33:                                ; %L9
Lloh2:
	adrp	x0, "l_jl_sym#gemv!#9044.jit"@PAGE
Lloh3:
	add	x0, x0, "l_jl_sym#gemv!#9044.jit"@PAGEOFF
	mov	x1, x6
	bl	_j_throw_vectorized_length_9043
	.loh AdrpAdd	Lloh0, Lloh1
	.loh AdrpAdd	Lloh2, Lloh3
                                        ; -- End function
.set "l_jl_sym#gemv!#9044.jit", 4379089112
.subsections_via_symbols
