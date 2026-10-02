	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	"_julia_gemv_kernel!_10319"     ; -- Begin function julia_gemv_kernel!_10319
	.p2align	2
"_julia_gemv_kernel!_10319":            ; @"julia_gemv_kernel!_10319"
; Function Signature: gemv_kernel!(InnerBLAS.Vectorized{16, 2}, InnerBLAS.UnitStride, InnerBLAS.ConjTrans, Base.Complex{Float32}, Array{Base.Complex{Float32}, 2}, Array{Base.Complex{Float32}, 1}, Base.Complex{Float32}, Array{Base.Complex{Float32}, 1}, Int64, Int64, Nothing)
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
	sub	sp, sp, #192
	stp	d15, d14, [sp, #96]             ; 16-byte Folded Spill
	stp	d13, d12, [sp, #112]            ; 16-byte Folded Spill
	stp	d11, d10, [sp, #128]            ; 16-byte Folded Spill
	stp	d9, d8, [sp, #144]              ; 16-byte Folded Spill
	stp	x20, x19, [sp, #160]            ; 16-byte Folded Spill
	stp	x29, x30, [sp, #176]            ; 16-byte Folded Spill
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
	cmp	x5, #2
	b.ge	LBB0_6
; %bb.3:
	mov	w11, #1                         ; =0x1
LBB0_4:                                 ; %L1947.preheader
	cmp	x11, x5
	b.le	LBB0_19
LBB0_5:                                 ; %L3278
	ldp	x29, x30, [sp, #176]            ; 16-byte Folded Reload
	ldp	x20, x19, [sp, #160]            ; 16-byte Folded Reload
	ldp	d9, d8, [sp, #144]              ; 16-byte Folded Reload
	ldp	d11, d10, [sp, #128]            ; 16-byte Folded Reload
	ldp	d13, d12, [sp, #112]            ; 16-byte Folded Reload
	ldp	d15, d14, [sp, #96]             ; 16-byte Folded Reload
	add	sp, sp, #192
	ret
LBB0_6:                                 ; %L32.lr.ph
	ldp	s0, s1, [x3]
	stp	s1, s0, [sp, #24]               ; 8-byte Folded Spill
	fcmp	s0, #0.0
	cset	w11, ne
	fcmp	s1, #0.0
	csinc	w14, w11, wzr, eq
	fneg	s0, s1
	ldp	s11, s10, [x0]
	fneg	s12, s10
	sub	x15, x8, #4
	sub	x16, x12, #4
	mov	w11, #1                         ; =0x1
	mov	x17, #2305843009213693951       ; =0x1fffffffffffffff
	stp	s10, s0, [sp, #16]              ; 8-byte Folded Spill
	stp	s12, s11, [sp, #8]              ; 8-byte Folded Spill
	b	LBB0_9
LBB0_7:                                 ; %L1190.preheader.split
                                        ;   in Loop: Header=BB0_9 Depth=1
	fmul	s0, s16, s12
	fmadd	s0, s11, s17, s0
	fmul	s1, s10, s17
	fmadd	s1, s11, s16, s1
	stur	s0, [x1, #-8]
	stur	s1, [x1, #-4]
	fadd	s0, s6, s31
	fadd	s1, s7, s30
	fmul	s2, s1, s12
	fmadd	s6, s11, s0, s2
	fmul	s0, s10, s0
	fmadd	s7, s11, s1, s0
	add	x11, x11, #2
LBB0_8:                                 ; %L1945
                                        ;   in Loop: Header=BB0_9 Depth=1
	add	x1, x9, x11, lsl #3
	stur	s6, [x1, #-16]
	stur	s7, [x1, #-12]
	add	x1, x11, #1
	cmp	x1, x5
	b.gt	LBB0_4
LBB0_9:                                 ; %L32
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_12 Depth 2
                                        ;     Child Loop BB0_16 Depth 2
	cmp	x6, #16
	b.ge	LBB0_11
; %bb.10:                               ;   in Loop: Header=BB0_9 Depth=1
	movi	v22.2d, #0000000000000000
	mov	w1, #1                          ; =0x1
	movi	v23.2d, #0000000000000000
	movi	v24.2d, #0000000000000000
	movi	v25.2d, #0000000000000000
	movi	v15.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v0.2d, #0000000000000000
	movi	v26.2d, #0000000000000000
	movi	v27.2d, #0000000000000000
	movi	v28.2d, #0000000000000000
	movi	v29.2d, #0000000000000000
	movi	v14.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	b	LBB0_14
LBB0_11:                                ; %L53.lr.ph
                                        ;   in Loop: Header=BB0_9 Depth=1
	movi	v14.2d, #0000000000000000
	add	x2, x11, x17
	madd	x1, x10, x11, x12
	movi	v7.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v26.2d, #0000000000000000
	movi	v27.2d, #0000000000000000
	madd	x2, x10, x2, x12
	mov	x7, x8
	mov	w4, #16                         ; =0x10
	movi	v28.2d, #0000000000000000
	movi	v29.2d, #0000000000000000
	movi	v15.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v0.2d, #0000000000000000
	movi	v22.2d, #0000000000000000
	movi	v23.2d, #0000000000000000
	movi	v24.2d, #0000000000000000
	movi	v25.2d, #0000000000000000
LBB0_12:                                ; %L53
                                        ;   Parent Loop BB0_9 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	stp	q4, q3, [sp, #32]               ; 32-byte Folded Spill
	stp	q15, q14, [sp, #64]             ; 32-byte Folded Spill
	mov	x19, x7
	ld2	{ v30.4s, v31.4s }, [x19], #32
	add	x20, x7, #64
	ld2	{ v8.4s, v9.4s }, [x20]
	add	x20, x7, #96
	ld2	{ v12.4s, v13.4s }, [x20]
	ld2	{ v10.4s, v11.4s }, [x19]
	mov	x19, x2
	ld2	{ v1.4s, v2.4s }, [x19], #32
	add	x20, x2, #64
	ld2	{ v3.4s, v4.4s }, [x20]
	add	x20, x2, #96
	ld2	{ v5.4s, v6.4s }, [x20]
	ld2	{ v14.4s, v15.4s }, [x19]
	fmla	v28.4s, v8.4s, v3.4s
	fmla	v26.4s, v30.4s, v1.4s
	fmla	v29.4s, v12.4s, v5.4s
	fmla	v26.4s, v31.4s, v2.4s
	fmla	v29.4s, v13.4s, v6.4s
	fmla	v24.4s, v9.4s, v3.4s
	fmla	v25.4s, v13.4s, v5.4s
	mov	x19, x1
	fmla	v28.4s, v9.4s, v4.4s
	ld2	{ v16.4s, v17.4s }, [x19], #32
	fmla	v27.4s, v10.4s, v14.4s
	fmla	v22.4s, v31.4s, v1.4s
	fmls	v22.4s, v30.4s, v2.4s
	ld2	{ v1.4s, v2.4s }, [x19]
	add	x19, x1, #64
	ld2	{ v18.4s, v19.4s }, [x19]
	fmls	v25.4s, v12.4s, v6.4s
	add	x19, x1, #96
	ld2	{ v5.4s, v6.4s }, [x19]
	fmls	v24.4s, v8.4s, v4.4s
	ldp	q4, q3, [sp, #32]               ; 32-byte Folded Reload
	fmla	v27.4s, v11.4s, v15.4s
	fmla	v23.4s, v11.4s, v14.4s
	fmla	v7.4s, v10.4s, v1.4s
	fmla	v20.4s, v8.4s, v18.4s
	fmla	v21.4s, v12.4s, v5.4s
	fmls	v23.4s, v10.4s, v15.4s
	ldp	q15, q14, [sp, #64]             ; 32-byte Folded Reload
	fmla	v14.4s, v30.4s, v16.4s
	fmla	v14.4s, v31.4s, v17.4s
	fmla	v21.4s, v13.4s, v6.4s
	fmla	v20.4s, v9.4s, v19.4s
	fmla	v3.4s, v11.4s, v1.4s
	fmla	v7.4s, v11.4s, v2.4s
	fmla	v4.4s, v9.4s, v18.4s
	fmla	v0.4s, v13.4s, v5.4s
	fmla	v15.4s, v31.4s, v16.4s
	fmls	v15.4s, v30.4s, v17.4s
	fmls	v0.4s, v12.4s, v6.4s
	fmls	v4.4s, v8.4s, v19.4s
	add	x4, x4, #16
	fmls	v3.4s, v10.4s, v2.4s
	add	x1, x1, #128
	add	x2, x2, #128
	add	x7, x7, #128
	cmp	x4, x6
	b.le	LBB0_12
; %bb.13:                               ; %L103.loopexit
                                        ;   in Loop: Header=BB0_9 Depth=1
	sub	x1, x4, #15
	ldp	s11, s10, [sp, #12]             ; 8-byte Folded Reload
	ldr	s12, [sp, #8]                   ; 4-byte Folded Reload
LBB0_14:                                ; %L103
                                        ;   in Loop: Header=BB0_9 Depth=1
	mov	v17.16b, v4.16b
	mov	v16.16b, v3.16b
	movi	d8, #0000000000000000
	movi	d9, #0000000000000000
	movi	d31, #0000000000000000
	movi	d30, #0000000000000000
	cmp	x1, x6
	b.gt	LBB0_17
; %bb.15:                               ; %guard_exit723.lr.ph
                                        ;   in Loop: Header=BB0_9 Depth=1
	add	x7, x11, x17
	lsl	x19, x1, #3
	add	x2, x15, x19
	madd	x4, x11, x13, x1
	add	x4, x16, x4, lsl #3
	madd	x7, x10, x7, x19
	add	x7, x16, x7
LBB0_16:                                ; %guard_exit723
                                        ;   Parent Loop BB0_9 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	ldp	s1, s2, [x2, #-4]
	ldp	s3, s4, [x7, #-4]
	fmadd	s5, s3, s1, s8
	fmadd	s8, s4, s2, s5
	fmadd	s3, s3, s2, s9
	fmsub	s9, s4, s1, s3
	ldp	s3, s4, [x4, #-4]
	fmadd	s5, s3, s1, s31
	fmadd	s31, s4, s2, s5
	fmadd	s2, s3, s2, s30
	add	x1, x1, #1
	fmsub	s30, s4, s1, s2
	add	x2, x2, #8
	add	x4, x4, #8
	add	x7, x7, #8
	cmp	x1, x6
	b.le	LBB0_16
LBB0_17:                                ; %L1190.preheader
                                        ;   in Loop: Header=BB0_9 Depth=1
	fadd	v1.4s, v26.4s, v28.4s
	fadd	v2.4s, v27.4s, v29.4s
	fadd	v1.4s, v1.4s, v2.4s
	ext	v2.16b, v1.16b, v1.16b, #8
	fadd	v1.2s, v1.2s, v2.2s
	dup	v2.2s, v1.s[1]
	fadd	v1.2s, v1.2s, v2.2s
	fadd	v2.4s, v22.4s, v24.4s
	fadd	v3.4s, v23.4s, v25.4s
	fadd	v2.4s, v2.4s, v3.4s
	ext	v3.16b, v2.16b, v2.16b, #8
	fadd	v2.2s, v2.2s, v3.2s
	dup	v3.2s, v2.s[1]
	fadd	v2.2s, v2.2s, v3.2s
	fadd	v3.4s, v14.4s, v20.4s
	fadd	v4.4s, v7.4s, v21.4s
	fadd	v3.4s, v3.4s, v4.4s
	ext	v4.16b, v3.16b, v3.16b, #8
	fadd	v3.2s, v3.2s, v4.2s
	dup	v4.2s, v3.s[1]
	fadd	v6.2s, v3.2s, v4.2s
	fadd	v3.4s, v15.4s, v17.4s
	fadd	v0.4s, v16.4s, v0.4s
	fadd	v0.4s, v3.4s, v0.4s
	ext	v3.16b, v0.16b, v0.16b, #8
	fadd	v0.2s, v0.2s, v3.2s
	dup	v3.2s, v0.s[1]
	fadd	v7.2s, v0.2s, v3.2s
	add	x1, x9, x11, lsl #3
	fadd	s17, s1, s8
	fadd	s16, s2, s9
	cbz	w14, LBB0_7
; %bb.18:                               ; %L1190.preheader.split.us
                                        ;   in Loop: Header=BB0_9 Depth=1
	ldp	s0, s1, [x1, #-8]
	ldp	s18, s5, [sp, #24]              ; 8-byte Folded Reload
	fmul	s2, s0, s5
	ldr	s19, [sp, #20]                  ; 4-byte Folded Reload
	fmadd	s2, s19, s1, s2
	fmul	s1, s1, s5
	fmadd	s0, s18, s0, s1
	fmadd	s1, s12, s16, s2
	fmadd	s1, s11, s17, s1
	fmadd	s0, s10, s17, s0
	fmadd	s0, s11, s16, s0
	stur	s1, [x1, #-8]
	stur	s0, [x1, #-4]
	fadd	s0, s6, s31
	fadd	s1, s7, s30
	ldp	s2, s3, [x1]
	fmul	s4, s2, s5
	fmadd	s4, s19, s3, s4
	fmul	s3, s3, s5
	fmadd	s2, s18, s2, s3
	fmadd	s3, s12, s1, s4
	fmadd	s6, s11, s0, s3
	fmadd	s0, s10, s0, s2
	fmadd	s7, s11, s1, s0
	add	x11, x11, #2
	b	LBB0_8
LBB0_19:                                ; %L1950.lr.ph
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
LBB0_20:                                ; %L2679
                                        ;   in Loop: Header=BB0_22 Depth=1
	ldp	s25, s26, [x15, #-8]
	fmul	s24, s25, s0
	fmadd	s24, s2, s26, s24
	fmul	s26, s26, s0
	fmadd	s25, s1, s25, s26
LBB0_21:                                ; %L3269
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
	b.gt	LBB0_5
LBB0_22:                                ; %L1950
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
LBB0_24:                                ; %L1963.lr.ph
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
LBB0_25:                                ; %L1963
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
; %bb.26:                               ; %L1994.loopexit
                                        ;   in Loop: Header=BB0_22 Depth=1
	sub	x15, x16, #15
LBB0_27:                                ; %L1994
                                        ;   in Loop: Header=BB0_22 Depth=1
	movi	d23, #0000000000000000
	movi	d22, #0000000000000000
	cmp	x15, x6
	b.gt	LBB0_30
; %bb.28:                               ; %L2539.lr.ph
                                        ;   in Loop: Header=BB0_22 Depth=1
	lsl	x16, x15, #3
LBB0_29:                                ; %L2539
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
LBB0_30:                                ; %L2541
                                        ;   in Loop: Header=BB0_22 Depth=1
	add	x15, x9, x11, lsl #3
	cbnz	w14, LBB0_20
; %bb.31:                               ;   in Loop: Header=BB0_22 Depth=1
	movi	v24.2s, #128, lsl #24
	movi	v25.2s, #128, lsl #24
	b	LBB0_21
LBB0_32:                                ; %L4
Lloh0:
	adrp	x0, "l_jl_sym#gemv!#10424.jit"@PAGE
Lloh1:
	add	x0, x0, "l_jl_sym#gemv!#10424.jit"@PAGEOFF
	mov	x1, x5
	bl	_j_throw_vectorized_length_10423
LBB0_33:                                ; %L9
Lloh2:
	adrp	x0, "l_jl_sym#gemv!#10424.jit"@PAGE
Lloh3:
	add	x0, x0, "l_jl_sym#gemv!#10424.jit"@PAGEOFF
	mov	x1, x6
	bl	_j_throw_vectorized_length_10423
	.loh AdrpAdd	Lloh0, Lloh1
	.loh AdrpAdd	Lloh2, Lloh3
                                        ; -- End function
	.section	__TEXT,__literal16,16byte_literals
	.p2align	2, 0x0                          ; @"_j_const#1"
"l__j_const#1":
	.space	16

.set "l_jl_sym#gemv!#10424.jit", 4379089112
.subsections_via_symbols
