	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	"_julia_gemv_kernel!_4928"      ; -- Begin function julia_gemv_kernel!_4928
	.p2align	2
"_julia_gemv_kernel!_4928":             ; @"julia_gemv_kernel!_4928"
; Function Signature: gemv_kernel!(InnerBLAS.Vectorized{8, 1}, InnerBLAS.UnitStride, InnerBLAS.ConjTrans, Base.Complex{Float64}, Array{Base.Complex{Float64}, 2}, Array{Base.Complex{Float64}, 1}, Base.Complex{Float64}, Array{Base.Complex{Float64}, 1}, Int64, Int64, Nothing)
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
	lsl	x10, x13, #4
	cmp	x5, #1
	b.lt	LBB0_16
; %bb.3:                                ; %L32.lr.ph
	ldp	d0, d1, [x3]
	fcmp	d0, #0.0
	cset	w11, ne
	fcmp	d1, #0.0
	csinc	w14, w11, wzr, eq
	fneg	d2, d1
	ldp	d4, d3, [x0]
	fneg	d5, d3
	sub	x15, x8, #8
	mov	w11, #1                         ; =0x1
	mov	x16, x12
	b	LBB0_6
LBB0_4:                                 ; %L208
                                        ;   in Loop: Header=BB0_6 Depth=1
	ldp	d25, d26, [x17, #-16]
	fmul	d24, d25, d0
	fmadd	d24, d2, d26, d24
	fmul	d26, d26, d0
	fmadd	d25, d1, d25, d26
LBB0_5:                                 ; %L253
                                        ;   in Loop: Header=BB0_6 Depth=1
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
	stp	d16, d6, [x17, #-16]
	add	x11, x11, #1
	add	x16, x16, x10
	cmp	x11, x5
	b.gt	LBB0_17
LBB0_6:                                 ; %L32
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_9 Depth 2
                                        ;     Child Loop BB0_13 Depth 2
	cmp	x6, #8
	b.ge	LBB0_8
; %bb.7:                                ;   in Loop: Header=BB0_6 Depth=1
	movi	v7.2d, #0000000000000000
	mov	w17, #1                         ; =0x1
	movi	v16.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	b	LBB0_11
LBB0_8:                                 ; %L45.lr.ph
                                        ;   in Loop: Header=BB0_6 Depth=1
	movi	v6.2d, #0000000000000000
	mov	x17, x8
	movi	v17.2d, #0000000000000000
	mov	x2, x16
	mov	w1, #8                          ; =0x8
	movi	v20.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
LBB0_9:                                 ; %L45
                                        ;   Parent Loop BB0_6 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	mov	x4, x17
	ld2	{ v22.2d, v23.2d }, [x4], #32
	ld2	{ v24.2d, v25.2d }, [x4]
	add	x4, x17, #64
	ld2	{ v26.2d, v27.2d }, [x4]
	add	x4, x17, #96
	ld2	{ v28.2d, v29.2d }, [x4]
	mov	x4, x2
	ld2	{ v30.2d, v31.2d }, [x4], #32
	ld2	{ v8.2d, v9.2d }, [x4]
	add	x4, x2, #64
	ld2	{ v10.2d, v11.2d }, [x4]
	add	x4, x2, #96
	ld2	{ v12.2d, v13.2d }, [x4]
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
	add	x1, x1, #8
	add	x2, x2, #128
	add	x17, x17, #128
	cmp	x1, x6
	b.le	LBB0_9
; %bb.10:                               ; %L76.loopexit
                                        ;   in Loop: Header=BB0_6 Depth=1
	sub	x17, x1, #7
LBB0_11:                                ; %L76
                                        ;   in Loop: Header=BB0_6 Depth=1
	movi	d23, #0000000000000000
	movi	d22, #0000000000000000
	cmp	x17, x6
	b.gt	LBB0_14
; %bb.12:                               ; %L177.lr.ph
                                        ;   in Loop: Header=BB0_6 Depth=1
	lsl	x1, x17, #4
LBB0_13:                                ; %L177
                                        ;   Parent Loop BB0_6 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	add	x2, x15, x1
	ldp	d24, d25, [x2, #-8]
	add	x2, x16, x1
	ldp	d26, d27, [x2, #-16]
	fmadd	d23, d26, d24, d23
	fmadd	d23, d27, d25, d23
	fmadd	d22, d26, d25, d22
	fmsub	d22, d27, d24, d22
	add	x17, x17, #1
	add	x1, x1, #16
	cmp	x17, x6
	b.le	LBB0_13
LBB0_14:                                ; %L179
                                        ;   in Loop: Header=BB0_6 Depth=1
	add	x17, x9, x11, lsl #4
	cbnz	w14, LBB0_4
; %bb.15:                               ;   in Loop: Header=BB0_6 Depth=1
	mov	x1, #-9223372036854775808       ; =0x8000000000000000
	fmov	d24, x1
	fmov	d25, d24
	b	LBB0_5
LBB0_16:
	mov	w11, #1                         ; =0x1
LBB0_17:                                ; %L261.preheader
	cmp	x11, x5
	b.le	LBB0_19
LBB0_18:                                ; %L494
	ldp	x29, x30, [sp, #48]             ; 16-byte Folded Reload
	ldp	d9, d8, [sp, #32]               ; 16-byte Folded Reload
	ldp	d11, d10, [sp, #16]             ; 16-byte Folded Reload
	ldp	d13, d12, [sp], #64             ; 16-byte Folded Reload
	ret
LBB0_19:                                ; %L264.lr.ph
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
LBB0_20:                                ; %L440
                                        ;   in Loop: Header=BB0_22 Depth=1
	ldp	d25, d26, [x15, #-16]
	fmul	d24, d25, d0
	fmadd	d24, d2, d26, d24
	fmul	d26, d26, d0
	fmadd	d25, d1, d25, d26
LBB0_21:                                ; %L485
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
	b.gt	LBB0_18
LBB0_22:                                ; %L264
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
LBB0_24:                                ; %L277.lr.ph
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
LBB0_25:                                ; %L277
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
; %bb.26:                               ; %L308.loopexit
                                        ;   in Loop: Header=BB0_22 Depth=1
	sub	x15, x16, #7
LBB0_27:                                ; %L308
                                        ;   in Loop: Header=BB0_22 Depth=1
	movi	d23, #0000000000000000
	movi	d22, #0000000000000000
	cmp	x15, x6
	b.gt	LBB0_30
; %bb.28:                               ; %L409.lr.ph
                                        ;   in Loop: Header=BB0_22 Depth=1
	lsl	x16, x15, #4
LBB0_29:                                ; %L409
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
LBB0_30:                                ; %L411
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
	adrp	x0, "l_jl_sym#gemv!#4990.jit"@PAGE
Lloh1:
	add	x0, x0, "l_jl_sym#gemv!#4990.jit"@PAGEOFF
	mov	x1, x5
	bl	_j_throw_vectorized_length_4989
LBB0_33:                                ; %L9
Lloh2:
	adrp	x0, "l_jl_sym#gemv!#4990.jit"@PAGE
Lloh3:
	add	x0, x0, "l_jl_sym#gemv!#4990.jit"@PAGEOFF
	mov	x1, x6
	bl	_j_throw_vectorized_length_4989
	.loh AdrpAdd	Lloh0, Lloh1
	.loh AdrpAdd	Lloh2, Lloh3
                                        ; -- End function
.set "l_jl_sym#gemv!#4990.jit", 4379089112
.subsections_via_symbols
