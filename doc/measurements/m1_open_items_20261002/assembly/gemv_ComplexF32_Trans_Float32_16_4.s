	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	"_julia_gemv_kernel!_11767"     ; -- Begin function julia_gemv_kernel!_11767
	.p2align	2
"_julia_gemv_kernel!_11767":            ; @"julia_gemv_kernel!_11767"
; Function Signature: gemv_kernel!(InnerBLAS.Vectorized{16, 4}, InnerBLAS.UnitStride, InnerBLAS.Trans, Float32, Array{Base.Complex{Float32}, 2}, Array{Base.Complex{Float32}, 1}, Float32, Array{Base.Complex{Float32}, 1}, Int64, Int64, Nothing)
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
	stp	d15, d14, [sp, #-96]!           ; 16-byte Folded Spill
	stp	d13, d12, [sp, #16]             ; 16-byte Folded Spill
	stp	d11, d10, [sp, #32]             ; 16-byte Folded Spill
	stp	d9, d8, [sp, #48]               ; 16-byte Folded Spill
	stp	x20, x19, [sp, #64]             ; 16-byte Folded Spill
	stp	x29, x30, [sp, #80]             ; 16-byte Folded Spill
	sub	sp, sp, #560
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
	cmp	x3, #4
	b.ge	LBB0_6
; %bb.3:
	mov	w12, #1                         ; =0x1
LBB0_4:                                 ; %L2589.preheader
	cmp	x12, x3
	b.le	LBB0_19
LBB0_5:                                 ; %L3439
	add	sp, sp, #560
	ldp	x29, x30, [sp, #80]             ; 16-byte Folded Reload
	ldp	x20, x19, [sp, #64]             ; 16-byte Folded Reload
	ldp	d9, d8, [sp, #48]               ; 16-byte Folded Reload
	ldp	d11, d10, [sp, #32]             ; 16-byte Folded Reload
	ldp	d13, d12, [sp, #16]             ; 16-byte Folded Reload
	ldp	d15, d14, [sp], #96             ; 16-byte Folded Reload
	ret
LBB0_6:                                 ; %L32.lr.ph
	sub	x14, x13, #8
	sub	x15, x9, #4
	mov	w12, #1                         ; =0x1
	mov	x16, #2305843009213693951       ; =0x1fffffffffffffff
	stp	q9, q8, [sp]                    ; 32-byte Folded Spill
	b	LBB0_9
LBB0_7:                                 ; %L2312.preheader.split
                                        ;   in Loop: Header=BB0_9 Depth=1
	fmul	s2, s17, s9
	fmul	s1, s1, s9
	stp	s2, s1, [x17, #-8]
	fadd	s0, s0, s16
	fadd	s1, s20, s6
	fmul	s0, s0, s9
	fmul	s1, s1, s9
	stp	s0, s1, [x17]
	fadd	s0, s7, s5
	fadd	s1, s19, s4
	fmul	s0, s0, s9
	fmul	s1, s1, s9
	stp	s0, s1, [x17, #8]
	fadd	s0, s22, s3
	fadd	s1, s21, s15
	fmul	s0, s0, s9
	fmul	s1, s1, s9
	add	x12, x12, #4
LBB0_8:                                 ; %L2587
                                        ;   in Loop: Header=BB0_9 Depth=1
	add	x17, x10, x12, lsl #3
	stp	s0, s1, [x17, #-16]
	add	x17, x12, #3
	cmp	x17, x3
	b.gt	LBB0_4
LBB0_9:                                 ; %L32
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_12 Depth 2
                                        ;     Child Loop BB0_16 Depth 2
	cmp	x4, #16
	b.ge	LBB0_11
; %bb.10:                               ;   in Loop: Header=BB0_9 Depth=1
	movi	v2.2d, #0000000000000000
	mov	w17, #1                         ; =0x1
	movi	v0.2d, #0000000000000000
	stp	q0, q0, [sp, #432]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #288]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #384]              ; 32-byte Folded Spill
	movi	v12.2d, #0000000000000000
	stp	q0, q0, [sp, #528]              ; 32-byte Folded Spill
	movi	v29.2d, #0000000000000000
	movi	v31.2d, #0000000000000000
	str	q0, [sp, #368]                  ; 16-byte Folded Spill
	movi	v14.2d, #0000000000000000
	movi	v24.2d, #0000000000000000
	movi	v23.2d, #0000000000000000
	movi	v25.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	movi	v11.2d, #0000000000000000
	movi	v28.2d, #0000000000000000
	stp	q0, q0, [sp, #480]              ; 32-byte Folded Spill
	str	q0, [sp, #464]                  ; 16-byte Folded Spill
	str	q0, [sp, #416]                  ; 16-byte Folded Spill
	movi	v21.2d, #0000000000000000
	str	q0, [sp, #512]                  ; 16-byte Folded Spill
	movi	v22.2d, #0000000000000000
	movi	v10.2d, #0000000000000000
	movi	v13.2d, #0000000000000000
	movi	v26.2d, #0000000000000000
	movi	v27.2d, #0000000000000000
	movi	v30.2d, #0000000000000000
	b	LBB0_14
LBB0_11:                                ; %L69.lr.ph
                                        ;   in Loop: Header=BB0_9 Depth=1
	movi	v13.2d, #0000000000000000
	add	x2, x12, x16
	movi	v26.2d, #0000000000000000
	add	x17, x12, #2
	movi	v27.2d, #0000000000000000
	madd	x17, x11, x17, x13
	movi	v30.2d, #0000000000000000
	movi	v0.2d, #0000000000000000
	stp	q0, q0, [sp, #336]              ; 32-byte Folded Spill
	movi	v9.2d, #0000000000000000
	madd	x0, x11, x12, x11
	add	x0, x13, x0
	movi	v22.2d, #0000000000000000
	str	q0, [sp, #480]                  ; 16-byte Folded Spill
	madd	x1, x11, x12, x13
	movi	v5.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	madd	x2, x11, x2, x13
	mov	x6, x9
	mov	w5, #16                         ; =0x10
	movi	v16.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v28.2d, #0000000000000000
	movi	v14.2d, #0000000000000000
	movi	v24.2d, #0000000000000000
	movi	v23.2d, #0000000000000000
	movi	v25.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	stp	q1, q0, [sp, #400]              ; 32-byte Folded Spill
	movi	v29.2d, #0000000000000000
	movi	v31.2d, #0000000000000000
	stp	q1, q1, [sp, #368]              ; 32-byte Folded Spill
	movi	v12.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	str	q1, [sp, #320]                  ; 16-byte Folded Spill
	movi	v6.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	movi	v15.2d, #0000000000000000
LBB0_12:                                ; %L69
                                        ;   Parent Loop BB0_9 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	stp	q5, q9, [sp, #496]              ; 32-byte Folded Spill
	stp	q19, q6, [sp, #432]             ; 32-byte Folded Spill
	str	q21, [sp, #464]                 ; 16-byte Folded Spill
	str	q18, [sp, #528]                 ; 16-byte Folded Spill
	stp	q12, q22, [sp, #128]            ; 32-byte Folded Spill
	stp	q31, q29, [sp, #160]            ; 32-byte Folded Spill
	stp	q30, q27, [sp, #192]            ; 32-byte Folded Spill
	stp	q26, q25, [sp, #224]            ; 32-byte Folded Spill
	stp	q23, q24, [sp, #256]            ; 32-byte Folded Spill
	stp	q14, q13, [sp, #288]            ; 32-byte Folded Spill
	mov	x7, x6
	ld2	{ v20.4s, v21.4s }, [x7], #32
	add	x19, x6, #64
	ld2	{ v5.4s, v6.4s }, [x19]
	add	x19, x6, #96
	ld2	{ v18.4s, v19.4s }, [x19]
	ld2	{ v3.4s, v4.4s }, [x7]
	mov	x7, x2
	ld2	{ v7.4s, v8.4s }, [x7], #32
	add	x19, x2, #64
	ld2	{ v22.4s, v23.4s }, [x19]
	add	x19, sp, #64
	st1	{ v22.2d, v23.2d }, [x19]       ; 32-byte Folded Spill
	add	x19, x2, #96
	ld2	{ v24.4s, v25.4s }, [x19]
	ld2	{ v22.4s, v23.4s }, [x7]
	add	x19, sp, #96
	st1	{ v22.2d, v23.2d }, [x19]       ; 32-byte Folded Spill
	mov	x7, x1
	ld2	{ v13.4s, v14.4s }, [x7], #32
	add	x19, x1, #64
	ld2	{ v26.4s, v27.4s }, [x19]
	fmla	v0.4s, v20.4s, v7.4s
	str	q0, [sp, #544]                  ; 16-byte Folded Spill
	add	x19, x1, #96
	ld2	{ v30.4s, v31.4s }, [x19]
	ldr	q22, [sp, #320]                 ; 16-byte Folded Reload
	fmla	v22.4s, v21.4s, v7.4s
	mov	x19, x0
	ld2	{ v0.4s, v1.4s }, [x7]
	add	x20, sp, #32
	st1	{ v0.2d, v1.2d }, [x20]         ; 32-byte Folded Spill
	ld2	{ v0.4s, v1.4s }, [x19], #32
	ldr	q9, [sp, #544]                  ; 16-byte Folded Reload
	fmls	v9.4s, v21.4s, v8.4s
	str	q9, [sp, #544]                  ; 16-byte Folded Spill
	fmla	v22.4s, v20.4s, v8.4s
	str	q22, [sp, #320]                 ; 16-byte Folded Spill
	add	x7, x0, #64
	ld2	{ v9.4s, v10.4s }, [x7]
	ldr	q7, [sp, #480]                  ; 16-byte Folded Reload
	fmla	v7.4s, v20.4s, v13.4s
	add	x7, x0, #96
	ld2	{ v11.4s, v12.4s }, [x7]
	fmls	v7.4s, v21.4s, v14.4s
	str	q7, [sp, #480]                  ; 16-byte Folded Spill
	ldr	q22, [sp, #384]                 ; 16-byte Folded Reload
	fmla	v22.4s, v21.4s, v13.4s
	ld2	{ v7.4s, v8.4s }, [x19]
	fmla	v22.4s, v20.4s, v14.4s
	str	q22, [sp, #384]                 ; 16-byte Folded Spill
	ldp	q14, q13, [sp, #288]            ; 32-byte Folded Reload
	ldr	q29, [sp, #352]                 ; 16-byte Folded Reload
	fmla	v29.4s, v20.4s, v0.4s
	ldr	q22, [sp, #400]                 ; 16-byte Folded Reload
	fmla	v22.4s, v21.4s, v0.4s
	fmla	v22.4s, v20.4s, v1.4s
	str	q22, [sp, #400]                 ; 16-byte Folded Spill
	mov	x7, x17
	fmls	v29.4s, v21.4s, v1.4s
	str	q29, [sp, #352]                 ; 16-byte Folded Spill
	ld2	{ v0.4s, v1.4s }, [x7], #32
	fmla	v13.4s, v20.4s, v0.4s
	fmls	v13.4s, v21.4s, v1.4s
	fmla	v14.4s, v21.4s, v0.4s
	fmla	v14.4s, v20.4s, v1.4s
	fmla	v28.4s, v18.4s, v24.4s
	fmla	v15.4s, v19.4s, v24.4s
	fmls	v28.4s, v19.4s, v25.4s
	fmla	v15.4s, v18.4s, v25.4s
	ldr	q25, [sp, #240]                 ; 16-byte Folded Reload
	ldr	q24, [sp, #272]                 ; 16-byte Folded Reload
	ldr	q0, [sp, #416]                  ; 16-byte Folded Reload
	fmla	v0.4s, v18.4s, v30.4s
	fmla	v2.4s, v19.4s, v30.4s
	fmla	v2.4s, v18.4s, v31.4s
	ldr	q20, [sp, #336]                 ; 16-byte Folded Reload
	fmla	v20.4s, v18.4s, v11.4s
	fmls	v0.4s, v19.4s, v31.4s
	str	q0, [sp, #416]                  ; 16-byte Folded Spill
	ldr	q31, [sp, #160]                 ; 16-byte Folded Reload
	ldr	q30, [sp, #192]                 ; 16-byte Folded Reload
	add	x19, x17, #96
	ld2	{ v0.4s, v1.4s }, [x19]
	fmls	v20.4s, v19.4s, v12.4s
	str	q20, [sp, #336]                 ; 16-byte Folded Spill
	ldr	q20, [sp, #368]                 ; 16-byte Folded Reload
	fmla	v20.4s, v19.4s, v11.4s
	fmla	v20.4s, v18.4s, v12.4s
	str	q20, [sp, #368]                 ; 16-byte Folded Spill
	ldp	q12, q22, [sp, #128]            ; 32-byte Folded Reload
	fmla	v30.4s, v18.4s, v0.4s
	fmla	v25.4s, v19.4s, v0.4s
	fmla	v25.4s, v18.4s, v1.4s
	fmls	v30.4s, v19.4s, v1.4s
	ldr	q19, [sp, #432]                 ; 16-byte Folded Reload
	ldr	q21, [sp, #464]                 ; 16-byte Folded Reload
	ldr	q18, [sp, #528]                 ; 16-byte Folded Reload
	add	x19, sp, #64
	ld1	{ v0.2d, v1.2d }, [x19]         ; 32-byte Folded Reload
	fmla	v17.4s, v5.4s, v0.4s
	fmls	v17.4s, v6.4s, v1.4s
	fmla	v19.4s, v6.4s, v0.4s
	fmla	v19.4s, v5.4s, v1.4s
	ldr	q23, [sp, #256]                 ; 16-byte Folded Reload
	fmla	v21.4s, v5.4s, v26.4s
	fmls	v21.4s, v6.4s, v27.4s
	fmla	v18.4s, v6.4s, v26.4s
	fmla	v18.4s, v5.4s, v27.4s
	ldp	q27, q26, [sp, #208]            ; 32-byte Folded Reload
	fmla	v22.4s, v5.4s, v9.4s
	fmla	v31.4s, v6.4s, v9.4s
	fmla	v31.4s, v5.4s, v10.4s
	fmls	v22.4s, v6.4s, v10.4s
	add	x19, x17, #64
	ld2	{ v0.4s, v1.4s }, [x19]
	fmla	v27.4s, v5.4s, v0.4s
	fmls	v27.4s, v6.4s, v1.4s
	fmla	v23.4s, v6.4s, v0.4s
	fmla	v23.4s, v5.4s, v1.4s
	ldr	q6, [sp, #448]                  ; 16-byte Folded Reload
	ldp	q5, q9, [sp, #496]              ; 32-byte Folded Reload
	add	x19, sp, #96
	ld1	{ v0.2d, v1.2d }, [x19]         ; 32-byte Folded Reload
	fmla	v16.4s, v3.4s, v0.4s
	fmla	v6.4s, v4.4s, v0.4s
	fmls	v16.4s, v4.4s, v1.4s
	fmla	v6.4s, v3.4s, v1.4s
	add	x19, sp, #32
	ld1	{ v0.2d, v1.2d }, [x19]         ; 32-byte Folded Reload
	fmla	v5.4s, v3.4s, v0.4s
	fmla	v12.4s, v4.4s, v0.4s
	fmla	v12.4s, v3.4s, v1.4s
	fmla	v9.4s, v3.4s, v7.4s
	fmls	v5.4s, v4.4s, v1.4s
	ldr	q29, [sp, #176]                 ; 16-byte Folded Reload
	fmla	v29.4s, v4.4s, v7.4s
	ld2	{ v0.4s, v1.4s }, [x7]
	fmls	v9.4s, v4.4s, v8.4s
	fmla	v29.4s, v3.4s, v8.4s
	fmla	v26.4s, v3.4s, v0.4s
	fmls	v26.4s, v4.4s, v1.4s
	fmla	v24.4s, v4.4s, v0.4s
	fmla	v24.4s, v3.4s, v1.4s
	ldr	q0, [sp, #544]                  ; 16-byte Folded Reload
	add	x5, x5, #16
	add	x17, x17, #128
	add	x0, x0, #128
	add	x1, x1, #128
	add	x2, x2, #128
	add	x6, x6, #128
	cmp	x5, x4
	b.le	LBB0_12
; %bb.13:                               ; %L157.loopexit
                                        ;   in Loop: Header=BB0_9 Depth=1
	mov	v11.16b, v17.16b
	mov	v20.16b, v16.16b
	stp	q15, q2, [sp, #288]             ; 32-byte Folded Spill
	stp	q19, q6, [sp, #432]             ; 32-byte Folded Spill
	str	q21, [sp, #464]                 ; 16-byte Folded Spill
	stp	q5, q9, [sp, #496]              ; 32-byte Folded Spill
	str	q18, [sp, #528]                 ; 16-byte Folded Spill
	sub	x17, x5, #15
	ldp	q9, q8, [sp]                    ; 32-byte Folded Reload
	ldp	q10, q21, [sp, #336]            ; 32-byte Folded Reload
	ldr	q2, [sp, #320]                  ; 16-byte Folded Reload
LBB0_14:                                ; %L157
                                        ;   in Loop: Header=BB0_9 Depth=1
	movi	d17, #0000000000000000
	movi	d18, #0000000000000000
	movi	d16, #0000000000000000
	movi	d6, #0000000000000000
	movi	d5, #0000000000000000
	movi	d4, #0000000000000000
	movi	d3, #0000000000000000
	movi	d15, #0000000000000000
	cmp	x17, x4
	b.gt	LBB0_17
; %bb.15:                               ; %guard_exit745.lr.ph
                                        ;   in Loop: Header=BB0_9 Depth=1
	add	x0, x12, x16
	lsl	x1, x17, #3
	madd	x0, x11, x0, x1
	add	x0, x14, x0
	add	x1, x15, x1
LBB0_16:                                ; %guard_exit745
                                        ;   Parent Loop BB0_9 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	ldp	s0, s1, [x1, #-4]
	ldp	s7, s19, [x0]
	fmadd	s17, s7, s0, s17
	fmsub	s17, s19, s1, s17
	fmadd	s7, s7, s1, s18
	fmadd	s18, s19, s0, s7
	add	x2, x0, x11
	add	x5, x2, x11
	ldp	s7, s19, [x2]
	fmadd	s16, s7, s0, s16
	fmsub	s16, s19, s1, s16
	fmadd	s6, s7, s1, s6
	fmadd	s6, s19, s0, s6
	ldp	s7, s19, [x5]
	fmadd	s5, s7, s0, s5
	fmsub	s5, s19, s1, s5
	fmadd	s4, s7, s1, s4
	fmadd	s4, s19, s0, s4
	add	x2, x5, x11
	ldp	s7, s19, [x2]
	fmadd	s3, s7, s0, s3
	fmsub	s3, s19, s1, s3
	fmadd	s1, s7, s1, s15
	fmadd	s15, s19, s0, s1
	add	x17, x17, #1
	add	x0, x0, #8
	add	x1, x1, #8
	cmp	x17, x4
	b.le	LBB0_16
LBB0_17:                                ; %L2312.preheader
                                        ;   in Loop: Header=BB0_9 Depth=1
	ldr	q0, [sp, #544]                  ; 16-byte Folded Reload
	fadd	v0.4s, v0.4s, v11.4s
	fadd	v1.4s, v20.4s, v28.4s
	fadd	v0.4s, v0.4s, v1.4s
	ext	v1.16b, v0.16b, v0.16b, #8
	fadd	v0.2s, v0.2s, v1.2s
	dup	v1.2s, v0.s[1]
	ldr	q7, [sp, #432]                  ; 16-byte Folded Reload
	fadd	v2.4s, v2.4s, v7.4s
	ldr	q7, [sp, #448]                  ; 16-byte Folded Reload
	ldr	q19, [sp, #288]                 ; 16-byte Folded Reload
	fadd	v7.4s, v7.4s, v19.4s
	fadd	v2.4s, v2.4s, v7.4s
	ext	v7.16b, v2.16b, v2.16b, #8
	fadd	v2.2s, v2.2s, v7.2s
	dup	v7.2s, v2.s[1]
	fadd	v1.2s, v0.2s, v1.2s
	fadd	v2.2s, v2.2s, v7.2s
	ldp	q7, q0, [sp, #464]              ; 32-byte Folded Reload
	fadd	v0.4s, v0.4s, v7.4s
	ldr	q7, [sp, #496]                  ; 16-byte Folded Reload
	ldr	q19, [sp, #416]                 ; 16-byte Folded Reload
	fadd	v7.4s, v7.4s, v19.4s
	fadd	v0.4s, v0.4s, v7.4s
	ext	v7.16b, v0.16b, v0.16b, #8
	fadd	v0.2s, v0.2s, v7.2s
	dup	v7.2s, v0.s[1]
	fadd	v0.2s, v0.2s, v7.2s
	ldr	q7, [sp, #528]                  ; 16-byte Folded Reload
	ldr	q19, [sp, #384]                 ; 16-byte Folded Reload
	fadd	v7.4s, v19.4s, v7.4s
	ldr	q19, [sp, #304]                 ; 16-byte Folded Reload
	fadd	v19.4s, v12.4s, v19.4s
	fadd	v7.4s, v7.4s, v19.4s
	ext	v19.16b, v7.16b, v7.16b, #8
	fadd	v7.2s, v7.2s, v19.2s
	dup	v19.2s, v7.s[1]
	fadd	v20.4s, v21.4s, v22.4s
	ldr	q21, [sp, #512]                 ; 16-byte Folded Reload
	fadd	v21.4s, v21.4s, v10.4s
	fadd	v20.4s, v20.4s, v21.4s
	ext	v21.16b, v20.16b, v20.16b, #8
	fadd	v21.2s, v20.2s, v21.2s
	dup	v22.2s, v21.s[1]
	fadd	v20.2s, v7.2s, v19.2s
	fadd	v7.2s, v21.2s, v22.2s
	ldr	q19, [sp, #400]                 ; 16-byte Folded Reload
	fadd	v19.4s, v19.4s, v31.4s
	ldr	q21, [sp, #368]                 ; 16-byte Folded Reload
	fadd	v21.4s, v29.4s, v21.4s
	fadd	v19.4s, v19.4s, v21.4s
	ext	v21.16b, v19.16b, v19.16b, #8
	fadd	v19.2s, v19.2s, v21.2s
	dup	v21.2s, v19.s[1]
	fadd	v19.2s, v19.2s, v21.2s
	fadd	v21.4s, v13.4s, v27.4s
	fadd	v22.4s, v26.4s, v30.4s
	fadd	v21.4s, v21.4s, v22.4s
	ext	v22.16b, v21.16b, v21.16b, #8
	fadd	v21.2s, v21.2s, v22.2s
	dup	v22.2s, v21.s[1]
	fadd	v23.4s, v14.4s, v23.4s
	fadd	v24.4s, v24.4s, v25.4s
	fadd	v23.4s, v23.4s, v24.4s
	ext	v24.16b, v23.16b, v23.16b, #8
	fadd	v23.2s, v23.2s, v24.2s
	dup	v24.2s, v23.s[1]
	fadd	v22.2s, v21.2s, v22.2s
	fadd	v21.2s, v23.2s, v24.2s
	fcmp	s8, #0.0
	fadd	s17, s1, s17
	fadd	s1, s2, s18
	add	x17, x10, x12, lsl #3
	b.eq	LBB0_7
; %bb.18:                               ; %L2312.preheader.split.us
                                        ;   in Loop: Header=BB0_9 Depth=1
	ldp	s2, s18, [x17, #-8]
	fmul	s2, s2, s8
	fmul	s18, s18, s8
	fmadd	s2, s9, s17, s2
	fmadd	s1, s9, s1, s18
	stp	s2, s1, [x17, #-8]
	fadd	s0, s0, s16
	fadd	s1, s20, s6
	ldp	s2, s6, [x17]
	fmul	s2, s2, s8
	fmul	s6, s6, s8
	fmadd	s0, s9, s0, s2
	fmadd	s1, s9, s1, s6
	stp	s0, s1, [x17]
	fadd	s0, s7, s5
	fadd	s1, s19, s4
	ldp	s2, s4, [x17, #8]
	fmul	s2, s2, s8
	fmul	s4, s4, s8
	fmadd	s0, s9, s0, s2
	fmadd	s1, s9, s1, s4
	stp	s0, s1, [x17, #8]
	fadd	s0, s22, s3
	fadd	s1, s21, s15
	ldp	s2, s3, [x17, #16]
	fmul	s2, s2, s8
	fmul	s3, s3, s8
	fmadd	s0, s9, s0, s2
	fmadd	s1, s9, s1, s3
	add	x12, x12, #4
	b	LBB0_8
LBB0_19:                                ; %L2592.lr.ph
	mov	x16, #2305843009213693951       ; =0x1fffffffffffffff
	add	x14, x12, x16
	mul	x17, x8, x14
	add	x14, x13, x17, lsl #3
	sub	x15, x9, #8
	add	x13, x13, #4
	add	x16, x17, x16
	b	LBB0_23
LBB0_20:                                ; %L3182
                                        ;   in Loop: Header=BB0_23 Depth=1
	fcmp	s8, #0.0
	add	x17, x10, x12, lsl #3
	b.eq	LBB0_31
; %bb.21:                               ; %L3187
                                        ;   in Loop: Header=BB0_23 Depth=1
	ldur	d17, [x17, #-8]
	fmul	v17.2s, v17.2s, v8.s[0]
LBB0_22:                                ; %L3430
                                        ;   in Loop: Header=BB0_23 Depth=1
	fadd	v2.4s, v2.4s, v6.4s
	fadd	v5.4s, v5.4s, v7.4s
	fadd	v2.4s, v2.4s, v5.4s
	ext	v5.16b, v2.16b, v2.16b, #8
	fadd	v2.2s, v2.2s, v5.2s
	dup	v5.2s, v2.s[1]
	fadd	v2.2s, v2.2s, v5.2s
	fadd	v0.4s, v0.4s, v3.4s
	fadd	v1.4s, v1.4s, v4.4s
	fadd	v0.4s, v0.4s, v1.4s
	ext	v1.16b, v0.16b, v0.16b, #8
	fadd	v0.2s, v0.2s, v1.2s
	dup	v1.2s, v0.s[1]
	fadd	v0.2s, v0.2s, v1.2s
	zip1	v0.2s, v2.2s, v0.2s
	fadd	v0.2s, v0.2s, v16.2s
	fmla	v17.2s, v0.2s, v9.s[0]
	stur	d17, [x17, #-8]
	add	x12, x12, #1
	add	x14, x14, x11
	add	x16, x16, x8
	cmp	x12, x3
	b.gt	LBB0_5
LBB0_23:                                ; %L2592
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_26 Depth 2
                                        ;     Child Loop BB0_30 Depth 2
	cmp	x4, #16
	b.ge	LBB0_25
; %bb.24:                               ;   in Loop: Header=BB0_23 Depth=1
	movi	v0.2d, #0000000000000000
	mov	w17, #1                         ; =0x1
	movi	v1.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	b	LBB0_28
LBB0_25:                                ; %L2605.lr.ph
                                        ;   in Loop: Header=BB0_23 Depth=1
	movi	v2.2d, #0000000000000000
	mov	x17, x9
	movi	v5.2d, #0000000000000000
	mov	x1, x14
	mov	w0, #16                         ; =0x10
	movi	v6.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v0.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
LBB0_26:                                ; %L2605
                                        ;   Parent Loop BB0_23 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	mov	x2, x17
	ld2	{ v16.4s, v17.4s }, [x2], #32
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
	fmla	v5.4s, v18.4s, v26.4s
	fmla	v6.4s, v20.4s, v28.4s
	fmla	v7.4s, v22.4s, v30.4s
	fmla	v2.4s, v16.4s, v24.4s
	fmls	v2.4s, v17.4s, v25.4s
	fmls	v7.4s, v23.4s, v31.4s
	fmls	v6.4s, v21.4s, v29.4s
	fmls	v5.4s, v19.4s, v27.4s
	fmla	v1.4s, v19.4s, v26.4s
	fmla	v3.4s, v21.4s, v28.4s
	fmla	v4.4s, v23.4s, v30.4s
	fmla	v0.4s, v17.4s, v24.4s
	fmla	v0.4s, v16.4s, v25.4s
	fmla	v4.4s, v22.4s, v31.4s
	fmla	v3.4s, v20.4s, v29.4s
	fmla	v1.4s, v18.4s, v27.4s
	add	x0, x0, #16
	add	x1, x1, #128
	add	x17, x17, #128
	cmp	x0, x4
	b.le	LBB0_26
; %bb.27:                               ; %L2636.loopexit
                                        ;   in Loop: Header=BB0_23 Depth=1
	sub	x17, x0, #15
LBB0_28:                                ; %L2636
                                        ;   in Loop: Header=BB0_23 Depth=1
	movi	d16, #0000000000000000
	cmp	x17, x4
	b.gt	LBB0_20
; %bb.29:                               ; %L3180.lr.ph
                                        ;   in Loop: Header=BB0_23 Depth=1
	add	x0, x17, x16
	add	x0, x13, x0, lsl #3
LBB0_30:                                ; %L3180
                                        ;   Parent Loop BB0_23 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	ldp	s17, s18, [x0, #-4]
	fneg	s19, s18
	ldr	d20, [x15, x17, lsl #3]
	rev64	v21.2s, v20.2s
	fmla	v16.2s, v20.2s, v17.s[0]
	mov	v19.s[1], v18.s[0]
	fmla	v16.2s, v21.2s, v19.2s
	add	x17, x17, #1
	add	x0, x0, #8
	cmp	x17, x4
	b.le	LBB0_30
	b	LBB0_20
LBB0_31:                                ;   in Loop: Header=BB0_23 Depth=1
	movi	v17.2s, #128, lsl #24
	b	LBB0_22
LBB0_32:                                ; %L4
Lloh0:
	adrp	x0, "l_jl_sym#gemv!#11936.jit"@PAGE
Lloh1:
	add	x0, x0, "l_jl_sym#gemv!#11936.jit"@PAGEOFF
	mov	x1, x3
	bl	_j_throw_vectorized_length_11935
LBB0_33:                                ; %L9
Lloh2:
	adrp	x0, "l_jl_sym#gemv!#11936.jit"@PAGE
Lloh3:
	add	x0, x0, "l_jl_sym#gemv!#11936.jit"@PAGEOFF
	mov	x1, x4
	bl	_j_throw_vectorized_length_11935
	.loh AdrpAdd	Lloh0, Lloh1
	.loh AdrpAdd	Lloh2, Lloh3
                                        ; -- End function
	.section	__TEXT,__const
	.p2align	2, 0x0                          ; @"_j_const#1"
"l__j_const#1":
	.space	32

.set "l_jl_sym#gemv!#11936.jit", 4379089112
.subsections_via_symbols
