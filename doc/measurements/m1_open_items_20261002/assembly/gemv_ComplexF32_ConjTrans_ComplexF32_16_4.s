	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	"_julia_gemv_kernel!_12107"     ; -- Begin function julia_gemv_kernel!_12107
	.p2align	2
"_julia_gemv_kernel!_12107":            ; @"julia_gemv_kernel!_12107"
; Function Signature: gemv_kernel!(InnerBLAS.Vectorized{16, 4}, InnerBLAS.UnitStride, InnerBLAS.ConjTrans, Base.Complex{Float32}, Array{Base.Complex{Float32}, 2}, Array{Base.Complex{Float32}, 1}, Base.Complex{Float32}, Array{Base.Complex{Float32}, 1}, Int64, Int64, Nothing)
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
	stp	d15, d14, [sp, #-128]!          ; 16-byte Folded Spill
	stp	d13, d12, [sp, #16]             ; 16-byte Folded Spill
	stp	d11, d10, [sp, #32]             ; 16-byte Folded Spill
	stp	d9, d8, [sp, #48]               ; 16-byte Folded Spill
	stp	x28, x27, [sp, #64]             ; 16-byte Folded Spill
	stp	x22, x21, [sp, #80]             ; 16-byte Folded Spill
	stp	x20, x19, [sp, #96]             ; 16-byte Folded Spill
	stp	x29, x30, [sp, #112]            ; 16-byte Folded Spill
	sub	sp, sp, #528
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
	cmp	x5, #4
	b.ge	LBB0_6
; %bb.3:
	mov	w11, #1                         ; =0x1
LBB0_4:                                 ; %L3073.preheader
	cmp	x11, x5
	b.le	LBB0_19
LBB0_5:                                 ; %L4404
	add	sp, sp, #528
	ldp	x29, x30, [sp, #112]            ; 16-byte Folded Reload
	ldp	x20, x19, [sp, #96]             ; 16-byte Folded Reload
	ldp	x22, x21, [sp, #80]             ; 16-byte Folded Reload
	ldp	x28, x27, [sp, #64]             ; 16-byte Folded Reload
	ldp	d9, d8, [sp, #48]               ; 16-byte Folded Reload
	ldp	d11, d10, [sp, #32]             ; 16-byte Folded Reload
	ldp	d13, d12, [sp, #16]             ; 16-byte Folded Reload
	ldp	d15, d14, [sp], #128            ; 16-byte Folded Reload
	ret
LBB0_6:                                 ; %L32.lr.ph
	ldp	s0, s1, [x3]
	stp	s1, s0, [sp, #24]               ; 8-byte Folded Spill
	fcmp	s0, #0.0
	cset	w11, ne
	fcmp	s1, #0.0
	csinc	w14, w11, wzr, eq
	fneg	s0, s1
	ldp	s27, s31, [x0]
	fneg	s13, s31
	sub	x15, x12, #8
	sub	x16, x8, #4
	mov	w11, #1                         ; =0x1
	mov	x17, #2305843009213693951       ; =0x1fffffffffffffff
	stp	s31, s0, [sp, #16]              ; 8-byte Folded Spill
	stp	s13, s27, [sp, #8]              ; 8-byte Folded Spill
	b	LBB0_9
LBB0_7:                                 ; %L2316.preheader.split
                                        ;   in Loop: Header=BB0_9 Depth=1
	fmul	s19, s3, s13
	fmadd	s19, s27, s18, s19
	fmul	s18, s31, s18
	fmadd	s3, s27, s3, s18
	stur	s19, [x1, #-8]
	stur	s3, [x1, #-4]
	fadd	s0, s0, s17
	fadd	s3, s4, s16
	fmul	s4, s3, s13
	fmadd	s4, s27, s0, s4
	fmul	s0, s31, s0
	fmadd	s0, s27, s3, s0
	str	s4, [x1]
	str	s0, [x1, #4]
	fadd	s0, s1, s7
	fadd	s1, s5, s6
	fmul	s3, s1, s13
	fmadd	s3, s27, s0, s3
	fmul	s0, s31, s0
	fmadd	s0, s27, s1, s0
	str	s3, [x1, #8]
	str	s0, [x1, #12]
	fadd	s1, s2, s10
	fadd	s2, s21, s11
	fmul	s0, s2, s13
	fmadd	s0, s27, s1, s0
	fmul	s1, s31, s1
	fmadd	s1, s27, s2, s1
	add	x11, x11, #4
LBB0_8:                                 ; %L3071
                                        ;   in Loop: Header=BB0_9 Depth=1
	add	x1, x9, x11, lsl #3
	stur	s0, [x1, #-16]
	stur	s1, [x1, #-12]
	add	x1, x11, #3
	cmp	x1, x5
	b.gt	LBB0_4
LBB0_9:                                 ; %L32
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_12 Depth 2
                                        ;     Child Loop BB0_16 Depth 2
	movi	v0.2d, #0000000000000000
	cmp	x6, #16
	b.ge	LBB0_11
; %bb.10:                               ;   in Loop: Header=BB0_9 Depth=1
	str	q0, [sp, #512]                  ; 16-byte Folded Spill
	mov	w1, #1                          ; =0x1
	stp	q0, q0, [sp, #464]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #256]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #368]              ; 32-byte Folded Spill
	movi	v3.2d, #0000000000000000
	stp	q0, q0, [sp, #304]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #400]              ; 32-byte Folded Spill
	str	q0, [sp, #336]                  ; 16-byte Folded Spill
	movi	v14.2d, #0000000000000000
	movi	v23.2d, #0000000000000000
	movi	v24.2d, #0000000000000000
	movi	v8.2d, #0000000000000000
	str	q0, [sp, #240]                  ; 16-byte Folded Spill
	movi	v26.2d, #0000000000000000
	movi	v28.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	stp	q0, q0, [sp, #432]              ; 32-byte Folded Spill
	str	q0, [sp, #496]                  ; 16-byte Folded Spill
	movi	v22.2d, #0000000000000000
	str	q0, [sp, #288]                  ; 16-byte Folded Spill
	movi	v12.2d, #0000000000000000
	movi	v15.2d, #0000000000000000
	movi	v25.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v29.2d, #0000000000000000
	movi	v9.2d, #0000000000000000
	b	LBB0_14
LBB0_11:                                ; %L69.lr.ph
                                        ;   in Loop: Header=BB0_9 Depth=1
	stp	q0, q0, [sp, #432]              ; 32-byte Folded Spill
	add	x7, x11, x17
	movi	v21.2d, #0000000000000000
	add	x1, x11, #2
	movi	v29.2d, #0000000000000000
	madd	x1, x10, x1, x12
	movi	v9.2d, #0000000000000000
	movi	v27.2d, #0000000000000000
	movi	v12.2d, #0000000000000000
	madd	x2, x10, x11, x10
	add	x2, x12, x2
	movi	v15.2d, #0000000000000000
	stp	q0, q0, [sp, #352]              ; 32-byte Folded Spill
	madd	x4, x10, x11, x12
	movi	v16.2d, #0000000000000000
	movi	v22.2d, #0000000000000000
	movi	v25.2d, #0000000000000000
	madd	x7, x10, x7, x12
	mov	x20, x8
	mov	w19, #16                        ; =0x10
	movi	v31.2d, #0000000000000000
	movi	v26.2d, #0000000000000000
	movi	v28.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	stp	q0, q0, [sp, #400]              ; 32-byte Folded Spill
	movi	v23.2d, #0000000000000000
	movi	v24.2d, #0000000000000000
	movi	v8.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	movi	v14.2d, #0000000000000000
	str	q0, [sp, #384]                  ; 16-byte Folded Spill
	movi	v3.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v30.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
LBB0_12:                                ; %L69
                                        ;   Parent Loop BB0_9 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	stp	q20, q17, [sp, #464]            ; 32-byte Folded Spill
	stp	q22, q15, [sp, #192]            ; 32-byte Folded Spill
	str	q16, [sp, #496]                 ; 16-byte Folded Spill
	stp	q12, q14, [sp, #224]            ; 32-byte Folded Spill
	stp	q9, q29, [sp, #256]             ; 32-byte Folded Spill
	stp	q21, q8, [sp, #288]             ; 32-byte Folded Spill
	stp	q24, q23, [sp, #320]            ; 32-byte Folded Spill
	mov	x21, x20
	ld2	{ v22.4s, v23.4s }, [x21], #32
	add	x22, x20, #64
	ld2	{ v16.4s, v17.4s }, [x22]
	add	x22, x20, #96
	ld2	{ v20.4s, v21.4s }, [x22]
	ld2	{ v6.4s, v7.4s }, [x21]
	mov	x21, x7
	ld2	{ v10.4s, v11.4s }, [x21], #32
	add	x22, x7, #64
	ld2	{ v1.4s, v2.4s }, [x22]
	add	x22, sp, #128
	st1	{ v1.2d, v2.2d }, [x22]         ; 32-byte Folded Spill
	add	x22, x7, #96
	ld2	{ v1.4s, v2.4s }, [x22]
	add	x22, sp, #96
	st1	{ v1.2d, v2.2d }, [x22]         ; 32-byte Folded Spill
	ld2	{ v1.4s, v2.4s }, [x21]
	add	x21, sp, #160
	st1	{ v1.2d, v2.2d }, [x21]         ; 32-byte Folded Spill
	mov	x21, x4
	ld2	{ v1.4s, v2.4s }, [x21], #32
	add	x22, x4, #64
	ld2	{ v8.4s, v9.4s }, [x22]
	add	x22, sp, #64
	st1	{ v8.2d, v9.2d }, [x22]         ; 32-byte Folded Spill
	fmla	v31.4s, v22.4s, v10.4s
	add	x22, x4, #96
	ld2	{ v8.4s, v9.4s }, [x22]
	fmla	v30.4s, v23.4s, v10.4s
	str	q30, [sp, #512]                 ; 16-byte Folded Spill
	mov	x22, x2
	ld2	{ v29.4s, v30.4s }, [x21]
	add	x21, sp, #32
	st1	{ v29.2d, v30.2d }, [x21]       ; 32-byte Folded Spill
	mov	v29.16b, v3.16b
	mov	v24.16b, v4.16b
	ld2	{ v3.4s, v4.4s }, [x22], #32
	fmla	v31.4s, v23.4s, v11.4s
	ldr	q12, [sp, #512]                 ; 16-byte Folded Reload
	fmls	v12.4s, v22.4s, v11.4s
	str	q12, [sp, #512]                 ; 16-byte Folded Spill
	add	x21, x2, #64
	ld2	{ v12.4s, v13.4s }, [x21]
	ldr	q30, [sp, #448]                 ; 16-byte Folded Reload
	fmla	v30.4s, v22.4s, v1.4s
	add	x21, x2, #96
	ld2	{ v14.4s, v15.4s }, [x21]
	fmla	v30.4s, v23.4s, v2.4s
	str	q30, [sp, #448]                 ; 16-byte Folded Spill
	mov	v30.16b, v27.16b
	ldr	q27, [sp, #368]                 ; 16-byte Folded Reload
	fmla	v27.4s, v23.4s, v1.4s
	ld2	{ v10.4s, v11.4s }, [x22]
	fmls	v27.4s, v22.4s, v2.4s
	str	q27, [sp, #368]                 ; 16-byte Folded Spill
	mov	v27.16b, v30.16b
	fmla	v27.4s, v22.4s, v3.4s
	fmla	v27.4s, v23.4s, v4.4s
	ldr	q1, [sp, #400]                  ; 16-byte Folded Reload
	fmla	v1.4s, v23.4s, v3.4s
	mov	x21, x1
	fmls	v1.4s, v22.4s, v4.4s
	str	q1, [sp, #400]                  ; 16-byte Folded Spill
	mov	v4.16b, v24.16b
	mov	v3.16b, v29.16b
	ld2	{ v1.4s, v2.4s }, [x21], #32
	ldr	q24, [sp, #432]                 ; 16-byte Folded Reload
	fmla	v24.4s, v22.4s, v1.4s
	fmla	v24.4s, v23.4s, v2.4s
	str	q24, [sp, #432]                 ; 16-byte Folded Spill
	ldr	q24, [sp, #416]                 ; 16-byte Folded Reload
	fmla	v24.4s, v23.4s, v1.4s
	fmls	v24.4s, v22.4s, v2.4s
	str	q24, [sp, #416]                 ; 16-byte Folded Spill
	ldp	q23, q22, [sp, #336]            ; 32-byte Folded Reload
	add	x22, sp, #96
	ld1	{ v1.2d, v2.2d }, [x22]         ; 32-byte Folded Reload
	fmla	v5.4s, v20.4s, v1.4s
	fmla	v18.4s, v21.4s, v1.4s
	fmla	v5.4s, v21.4s, v2.4s
	fmls	v18.4s, v20.4s, v2.4s
	fmla	v25.4s, v20.4s, v8.4s
	fmla	v25.4s, v21.4s, v9.4s
	fmla	v0.4s, v21.4s, v8.4s
	fmla	v22.4s, v20.4s, v14.4s
	fmls	v0.4s, v20.4s, v9.4s
	ldr	q8, [sp, #304]                  ; 16-byte Folded Reload
	add	x22, x1, #96
	ld2	{ v1.4s, v2.4s }, [x22]
	fmla	v22.4s, v21.4s, v15.4s
	str	q22, [sp, #352]                 ; 16-byte Folded Spill
	ldr	q22, [sp, #384]                 ; 16-byte Folded Reload
	fmla	v22.4s, v21.4s, v14.4s
	fmls	v22.4s, v20.4s, v15.4s
	str	q22, [sp, #384]                 ; 16-byte Folded Spill
	ldp	q22, q15, [sp, #192]            ; 32-byte Folded Reload
	ldp	q14, q9, [sp, #240]             ; 32-byte Folded Reload
	fmla	v9.4s, v20.4s, v1.4s
	fmla	v9.4s, v21.4s, v2.4s
	fmla	v8.4s, v21.4s, v1.4s
	fmls	v8.4s, v20.4s, v2.4s
	ldr	q20, [sp, #464]                 ; 16-byte Folded Reload
	add	x22, sp, #128
	ld1	{ v1.2d, v2.2d }, [x22]         ; 32-byte Folded Reload
	fmla	v28.4s, v16.4s, v1.4s
	fmla	v28.4s, v17.4s, v2.4s
	fmla	v20.4s, v17.4s, v1.4s
	fmls	v20.4s, v16.4s, v2.4s
	ldp	q29, q21, [sp, #272]            ; 32-byte Folded Reload
	ldr	q24, [sp, #320]                 ; 16-byte Folded Reload
	add	x22, sp, #64
	ld1	{ v1.2d, v2.2d }, [x22]         ; 32-byte Folded Reload
	fmla	v22.4s, v16.4s, v1.4s
	fmla	v22.4s, v17.4s, v2.4s
	fmla	v4.4s, v17.4s, v1.4s
	fmls	v4.4s, v16.4s, v2.4s
	fmla	v15.4s, v16.4s, v12.4s
	fmla	v15.4s, v17.4s, v13.4s
	fmla	v14.4s, v17.4s, v12.4s
	fmls	v14.4s, v16.4s, v13.4s
	ldr	q12, [sp, #224]                 ; 16-byte Folded Reload
	add	x22, x1, #64
	ld2	{ v1.4s, v2.4s }, [x22]
	fmla	v29.4s, v16.4s, v1.4s
	fmla	v29.4s, v17.4s, v2.4s
	fmla	v24.4s, v17.4s, v1.4s
	fmls	v24.4s, v16.4s, v2.4s
	ldp	q17, q16, [sp, #480]            ; 32-byte Folded Reload
	add	x22, sp, #160
	ld1	{ v1.2d, v2.2d }, [x22]         ; 32-byte Folded Reload
	fmla	v26.4s, v6.4s, v1.4s
	fmla	v17.4s, v7.4s, v1.4s
	fmla	v26.4s, v7.4s, v2.4s
	fmls	v17.4s, v6.4s, v2.4s
	add	x22, sp, #32
	ld1	{ v1.2d, v2.2d }, [x22]         ; 32-byte Folded Reload
	fmla	v16.4s, v6.4s, v1.4s
	fmla	v16.4s, v7.4s, v2.4s
	fmla	v3.4s, v7.4s, v1.4s
	fmla	v12.4s, v6.4s, v10.4s
	fmls	v3.4s, v6.4s, v2.4s
	ldr	q30, [sp, #512]                 ; 16-byte Folded Reload
	fmla	v19.4s, v7.4s, v10.4s
	ld2	{ v1.4s, v2.4s }, [x21]
	fmla	v12.4s, v7.4s, v11.4s
	fmls	v19.4s, v6.4s, v11.4s
	fmla	v21.4s, v6.4s, v1.4s
	fmla	v21.4s, v7.4s, v2.4s
	fmla	v23.4s, v7.4s, v1.4s
	fmls	v23.4s, v6.4s, v2.4s
	add	x19, x19, #16
	add	x1, x1, #128
	add	x2, x2, #128
	add	x4, x4, #128
	add	x7, x7, #128
	add	x20, x20, #128
	cmp	x19, x6
	b.le	LBB0_12
; %bb.13:                               ; %L157.loopexit
                                        ;   in Loop: Header=BB0_9 Depth=1
	stp	q31, q25, [sp, #240]            ; 32-byte Folded Spill
	stp	q18, q27, [sp, #272]            ; 32-byte Folded Spill
	stp	q20, q17, [sp, #464]            ; 32-byte Folded Spill
	str	q16, [sp, #496]                 ; 16-byte Folded Spill
	stp	q4, q0, [sp, #304]              ; 32-byte Folded Spill
	str	q19, [sp, #336]                 ; 16-byte Folded Spill
	sub	x1, x19, #15
	ldp	s27, s31, [sp, #12]             ; 8-byte Folded Reload
	ldr	s13, [sp, #8]                   ; 4-byte Folded Reload
	ldr	q25, [sp, #352]                 ; 16-byte Folded Reload
LBB0_14:                                ; %L157
                                        ;   in Loop: Header=BB0_9 Depth=1
	mov	v30.16b, v3.16b
	movi	d18, #0000000000000000
	movi	d19, #0000000000000000
	movi	d17, #0000000000000000
	movi	d16, #0000000000000000
	movi	d7, #0000000000000000
	movi	d6, #0000000000000000
	movi	d10, #0000000000000000
	movi	d11, #0000000000000000
	cmp	x1, x6
	b.gt	LBB0_17
; %bb.15:                               ; %guard_exit967.lr.ph
                                        ;   in Loop: Header=BB0_9 Depth=1
	add	x2, x11, x17
	lsl	x4, x1, #3
	madd	x2, x10, x2, x4
	add	x2, x15, x2
	add	x4, x16, x4
LBB0_16:                                ; %guard_exit967
                                        ;   Parent Loop BB0_9 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	ldp	s1, s2, [x4, #-4]
	ldp	s3, s4, [x2]
	fmadd	s18, s3, s1, s18
	fmadd	s18, s4, s2, s18
	fmadd	s3, s3, s2, s19
	fmsub	s19, s4, s1, s3
	add	x7, x2, x10
	add	x19, x7, x10
	ldp	s3, s4, [x7]
	fmadd	s17, s3, s1, s17
	fmadd	s17, s4, s2, s17
	fmadd	s3, s3, s2, s16
	fmsub	s16, s4, s1, s3
	ldp	s3, s4, [x19]
	fmadd	s7, s3, s1, s7
	fmadd	s7, s4, s2, s7
	fmadd	s3, s3, s2, s6
	fmsub	s6, s4, s1, s3
	add	x7, x19, x10
	ldp	s3, s4, [x7]
	fmadd	s20, s3, s1, s10
	fmadd	s10, s4, s2, s20
	fmadd	s2, s3, s2, s11
	fmsub	s11, s4, s1, s2
	add	x1, x1, #1
	add	x2, x2, #8
	add	x4, x4, #8
	cmp	x1, x6
	b.le	LBB0_16
LBB0_17:                                ; %L2316.preheader
                                        ;   in Loop: Header=BB0_9 Depth=1
	ldr	q0, [sp, #240]                  ; 16-byte Folded Reload
	fadd	v0.4s, v0.4s, v28.4s
	fadd	v1.4s, v26.4s, v5.4s
	fadd	v0.4s, v0.4s, v1.4s
	ext	v1.16b, v0.16b, v0.16b, #8
	fadd	v0.2s, v0.2s, v1.2s
	dup	v1.2s, v0.s[1]
	fadd	v3.2s, v0.2s, v1.2s
	ldr	q0, [sp, #512]                  ; 16-byte Folded Reload
	ldp	q2, q1, [sp, #464]              ; 32-byte Folded Reload
	fadd	v0.4s, v0.4s, v2.4s
	ldp	q2, q4, [sp, #256]              ; 32-byte Folded Reload
	fadd	v1.4s, v1.4s, v4.4s
	fadd	v0.4s, v0.4s, v1.4s
	ext	v1.16b, v0.16b, v0.16b, #8
	fadd	v0.2s, v0.2s, v1.2s
	dup	v1.2s, v0.s[1]
	fadd	v20.2s, v0.2s, v1.2s
	ldr	q0, [sp, #448]                  ; 16-byte Folded Reload
	fadd	v0.4s, v0.4s, v22.4s
	ldr	q1, [sp, #496]                  ; 16-byte Folded Reload
	fadd	v1.4s, v1.4s, v2.4s
	fadd	v0.4s, v0.4s, v1.4s
	ext	v1.16b, v0.16b, v0.16b, #8
	fadd	v0.2s, v0.2s, v1.2s
	dup	v1.2s, v0.s[1]
	fadd	v0.2s, v0.2s, v1.2s
	ldr	q1, [sp, #304]                  ; 16-byte Folded Reload
	ldp	q2, q22, [sp, #368]             ; 32-byte Folded Reload
	fadd	v1.4s, v2.4s, v1.4s
	ldp	q2, q5, [sp, #320]              ; 32-byte Folded Reload
	fadd	v2.4s, v30.4s, v2.4s
	fadd	v1.4s, v1.4s, v2.4s
	ext	v2.16b, v1.16b, v1.16b, #8
	fadd	v1.2s, v1.2s, v2.2s
	dup	v2.2s, v1.s[1]
	fadd	v4.2s, v1.2s, v2.2s
	ldr	q1, [sp, #288]                  ; 16-byte Folded Reload
	fadd	v1.4s, v1.4s, v15.4s
	fadd	v2.4s, v12.4s, v25.4s
	fadd	v1.4s, v1.4s, v2.4s
	ext	v2.16b, v1.16b, v1.16b, #8
	fadd	v1.2s, v1.2s, v2.2s
	dup	v2.2s, v1.s[1]
	fadd	v1.2s, v1.2s, v2.2s
	ldr	q2, [sp, #400]                  ; 16-byte Folded Reload
	fadd	v2.4s, v2.4s, v14.4s
	fadd	v5.4s, v5.4s, v22.4s
	fadd	v2.4s, v2.4s, v5.4s
	ext	v5.16b, v2.16b, v2.16b, #8
	fadd	v2.2s, v2.2s, v5.2s
	dup	v5.2s, v2.s[1]
	fadd	v5.2s, v2.2s, v5.2s
	ldr	q2, [sp, #432]                  ; 16-byte Folded Reload
	fadd	v2.4s, v2.4s, v29.4s
	fadd	v21.4s, v21.4s, v9.4s
	fadd	v2.4s, v2.4s, v21.4s
	ext	v21.16b, v2.16b, v2.16b, #8
	fadd	v2.2s, v2.2s, v21.2s
	dup	v21.2s, v2.s[1]
	fadd	v2.2s, v2.2s, v21.2s
	ldr	q21, [sp, #416]                 ; 16-byte Folded Reload
	fadd	v21.4s, v21.4s, v24.4s
	fadd	v22.4s, v23.4s, v8.4s
	fadd	v21.4s, v21.4s, v22.4s
	ext	v22.16b, v21.16b, v21.16b, #8
	fadd	v21.2s, v21.2s, v22.2s
	dup	v22.2s, v21.s[1]
	fadd	v21.2s, v21.2s, v22.2s
	fadd	s18, s3, s18
	fadd	s3, s20, s19
	add	x1, x9, x11, lsl #3
	cbz	w14, LBB0_7
; %bb.18:                               ; %L2316.preheader.split.us
                                        ;   in Loop: Header=BB0_9 Depth=1
	ldp	s19, s20, [x1, #-8]
	ldp	s24, s23, [sp, #24]             ; 8-byte Folded Reload
	fmul	s22, s19, s23
	ldr	s25, [sp, #20]                  ; 4-byte Folded Reload
	fmadd	s22, s25, s20, s22
	fmul	s20, s20, s23
	fmadd	s19, s24, s19, s20
	fmadd	s20, s13, s3, s22
	fmadd	s20, s27, s18, s20
	fmadd	s18, s31, s18, s19
	fmadd	s3, s27, s3, s18
	stur	s20, [x1, #-8]
	stur	s3, [x1, #-4]
	fadd	s0, s0, s17
	fadd	s3, s4, s16
	ldp	s4, s16, [x1]
	fmul	s17, s4, s23
	fmadd	s17, s25, s16, s17
	fmul	s16, s16, s23
	fmadd	s4, s24, s4, s16
	fmadd	s16, s13, s3, s17
	fmadd	s16, s27, s0, s16
	fmadd	s0, s31, s0, s4
	fmadd	s0, s27, s3, s0
	str	s16, [x1]
	str	s0, [x1, #4]
	fadd	s0, s1, s7
	fadd	s1, s5, s6
	ldp	s3, s4, [x1, #8]
	fmul	s5, s3, s23
	fmadd	s5, s25, s4, s5
	fmul	s4, s4, s23
	fmadd	s3, s24, s3, s4
	fmadd	s4, s13, s1, s5
	fmadd	s4, s27, s0, s4
	fmadd	s0, s31, s0, s3
	fmadd	s0, s27, s1, s0
	str	s4, [x1, #8]
	str	s0, [x1, #12]
	fadd	s1, s2, s10
	fadd	s2, s21, s11
	ldp	s0, s3, [x1, #16]
	fmul	s4, s0, s23
	fmadd	s4, s25, s3, s4
	fmul	s3, s3, s23
	fmadd	s3, s24, s0, s3
	fmadd	s0, s13, s2, s4
	fmadd	s0, s27, s1, s0
	fmadd	s1, s31, s1, s3
	fmadd	s1, s27, s2, s1
	add	x11, x11, #4
	b	LBB0_8
LBB0_19:                                ; %L3076.lr.ph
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
LBB0_20:                                ; %L3805
                                        ;   in Loop: Header=BB0_22 Depth=1
	ldp	s25, s26, [x15, #-8]
	fmul	s24, s25, s0
	fmadd	s24, s2, s26, s24
	fmul	s26, s26, s0
	fmadd	s25, s1, s25, s26
LBB0_21:                                ; %L4395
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
LBB0_22:                                ; %L3076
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
LBB0_24:                                ; %L3089.lr.ph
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
LBB0_25:                                ; %L3089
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
; %bb.26:                               ; %L3120.loopexit
                                        ;   in Loop: Header=BB0_22 Depth=1
	sub	x15, x16, #15
LBB0_27:                                ; %L3120
                                        ;   in Loop: Header=BB0_22 Depth=1
	movi	d23, #0000000000000000
	movi	d22, #0000000000000000
	cmp	x15, x6
	b.gt	LBB0_30
; %bb.28:                               ; %L3665.lr.ph
                                        ;   in Loop: Header=BB0_22 Depth=1
	lsl	x16, x15, #3
LBB0_29:                                ; %L3665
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
LBB0_30:                                ; %L3667
                                        ;   in Loop: Header=BB0_22 Depth=1
	add	x15, x9, x11, lsl #3
	cbnz	w14, LBB0_20
; %bb.31:                               ;   in Loop: Header=BB0_22 Depth=1
	movi	v24.2s, #128, lsl #24
	movi	v25.2s, #128, lsl #24
	b	LBB0_21
LBB0_32:                                ; %L4
Lloh0:
	adrp	x0, "l_jl_sym#gemv!#12276.jit"@PAGE
Lloh1:
	add	x0, x0, "l_jl_sym#gemv!#12276.jit"@PAGEOFF
	mov	x1, x5
	bl	_j_throw_vectorized_length_12275
LBB0_33:                                ; %L9
Lloh2:
	adrp	x0, "l_jl_sym#gemv!#12276.jit"@PAGE
Lloh3:
	add	x0, x0, "l_jl_sym#gemv!#12276.jit"@PAGEOFF
	mov	x1, x6
	bl	_j_throw_vectorized_length_12275
	.loh AdrpAdd	Lloh0, Lloh1
	.loh AdrpAdd	Lloh2, Lloh3
                                        ; -- End function
	.section	__TEXT,__const
	.p2align	2, 0x0                          ; @"_j_const#1"
"l__j_const#1":
	.space	32

.set "l_jl_sym#gemv!#12276.jit", 4379089112
.subsections_via_symbols
