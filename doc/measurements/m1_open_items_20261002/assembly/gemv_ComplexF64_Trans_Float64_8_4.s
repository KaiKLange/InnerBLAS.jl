	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	"_julia_gemv_kernel!_7375"      ; -- Begin function julia_gemv_kernel!_7375
	.p2align	2
"_julia_gemv_kernel!_7375":             ; @"julia_gemv_kernel!_7375"
; Function Signature: gemv_kernel!(InnerBLAS.Vectorized{8, 4}, InnerBLAS.UnitStride, InnerBLAS.Trans, Float64, Array{Base.Complex{Float64}, 2}, Array{Base.Complex{Float64}, 1}, Float64, Array{Base.Complex{Float64}, 1}, Int64, Int64, Nothing)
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
	stp	d15, d14, [sp, #-96]!           ; 16-byte Folded Spill
	stp	d13, d12, [sp, #16]             ; 16-byte Folded Spill
	stp	d11, d10, [sp, #32]             ; 16-byte Folded Spill
	stp	d9, d8, [sp, #48]               ; 16-byte Folded Spill
	stp	x20, x19, [sp, #64]             ; 16-byte Folded Spill
	stp	x29, x30, [sp, #80]             ; 16-byte Folded Spill
	sub	sp, sp, #496
	mov	x8, #4611686018427387904        ; =0x4000000000000000
	cmp	x3, x8
	b.ge	LBB0_39
; %bb.1:                                ; %L6
	;DEBUG_VALUE: gemv_kernel!:β <- $d1
	;DEBUG_VALUE: gemv_kernel!:α <- $d0
	cmp	x4, x8
	b.ge	LBB0_40
; %bb.2:                                ; %L11
	fmov	d9, d1
	;DEBUG_VALUE: gemv_kernel!:β <- $d9
	fmov	d8, d0
	;DEBUG_VALUE: gemv_kernel!:α <- $d8
	ldr	x12, [x0]
	ldr	x11, [x0, #16]
	ldr	x8, [x1]
	ldr	x9, [x2]
	cmp	x3, #4
	b.ge	LBB0_6
; %bb.3:
	mov	w10, #1                         ; =0x1
LBB0_4:                                 ; %L595.preheader
	cmp	x10, x3
	b.le	LBB0_19
LBB0_5:                                 ; %L783
	add	sp, sp, #496
	ldp	x29, x30, [sp, #80]             ; 16-byte Folded Reload
	ldp	x20, x19, [sp, #64]             ; 16-byte Folded Reload
	ldp	d9, d8, [sp, #48]               ; 16-byte Folded Reload
	ldp	d11, d10, [sp, #32]             ; 16-byte Folded Reload
	ldp	d13, d12, [sp, #16]             ; 16-byte Folded Reload
	ldp	d15, d14, [sp], #96             ; 16-byte Folded Reload
	ret
LBB0_6:                                 ; %L32.lr.ph
	lsl	x13, x11, #4
	sub	x14, x12, #16
	sub	x15, x8, #8
	mov	w10, #1                         ; =0x1
	mov	x16, #1152921504606846975       ; =0xfffffffffffffff
	stp	q9, q8, [sp]                    ; 32-byte Folded Spill
	b	LBB0_9
LBB0_7:                                 ; %L536.preheader.split
                                        ;   in Loop: Header=BB0_9 Depth=1
	fmul	d19, d22, d8
	fmul	d18, d18, d8
	stp	d19, d18, [x17, #-16]
	fadd	d17, d20, d17
	fadd	d16, d21, d16
	fmul	d17, d17, d8
	fmul	d16, d16, d8
	stp	d17, d16, [x17]
	fadd	d2, d2, d6
	fadd	d5, d7, d5
	fmul	d2, d2, d8
	fmul	d5, d5, d8
	stp	d2, d5, [x17, #16]
	fadd	d0, d0, d4
	fadd	d1, d1, d3
	fmul	d0, d0, d8
	fmul	d1, d1, d8
	add	x10, x10, #4
LBB0_8:                                 ; %L593
                                        ;   in Loop: Header=BB0_9 Depth=1
	add	x17, x9, x10, lsl #4
	stp	d0, d1, [x17, #-32]
	add	x17, x10, #3
	cmp	x17, x3
	b.gt	LBB0_4
LBB0_9:                                 ; %L32
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_12 Depth 2
                                        ;     Child Loop BB0_16 Depth 2
	movi	v0.2d, #0000000000000000
	cmp	x4, #8
	b.ge	LBB0_11
; %bb.10:                               ;   in Loop: Header=BB0_9 Depth=1
	stp	q0, q0, [sp, #224]              ; 32-byte Folded Spill
	mov	w17, #1                         ; =0x1
	stp	q0, q0, [sp, #384]              ; 32-byte Folded Spill
	movi	v2.2d, #0000000000000000
	movi	v12.2d, #0000000000000000
	stp	q0, q0, [sp, #464]              ; 32-byte Folded Spill
	movi	v20.2d, #0000000000000000
	stp	q0, q0, [sp, #416]              ; 32-byte Folded Spill
	movi	v13.2d, #0000000000000000
	movi	v14.2d, #0000000000000000
	stp	q0, q0, [sp, #272]              ; 32-byte Folded Spill
	movi	v15.2d, #0000000000000000
	movi	v26.2d, #0000000000000000
	movi	v31.2d, #0000000000000000
	movi	v10.2d, #0000000000000000
	movi	v23.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	stp	q0, q0, [sp, #176]              ; 32-byte Folded Spill
	str	q0, [sp, #256]                  ; 16-byte Folded Spill
	str	q0, [sp, #448]                  ; 16-byte Folded Spill
	str	q0, [sp, #208]                  ; 16-byte Folded Spill
	movi	v24.2d, #0000000000000000
	movi	v28.2d, #0000000000000000
	movi	v11.2d, #0000000000000000
	movi	v25.2d, #0000000000000000
	movi	v27.2d, #0000000000000000
	movi	v30.2d, #0000000000000000
	b	LBB0_14
LBB0_11:                                ; %L69.lr.ph
                                        ;   in Loop: Header=BB0_9 Depth=1
	str	q0, [sp, #432]                  ; 16-byte Folded Spill
	add	x2, x10, x16
	movi	v25.2d, #0000000000000000
	add	x17, x10, #2
	movi	v27.2d, #0000000000000000
	madd	x17, x13, x17, x12
	movi	v30.2d, #0000000000000000
	stp	q0, q0, [sp, #352]              ; 32-byte Folded Spill
	movi	v28.2d, #0000000000000000
	madd	x0, x13, x10, x13
	add	x0, x12, x0
	movi	v15.2d, #0000000000000000
	movi	v24.2d, #0000000000000000
	madd	x1, x13, x10, x12
	movi	v18.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v22.2d, #0000000000000000
	madd	x2, x13, x2, x12
	mov	x6, x8
	mov	w5, #8                          ; =0x8
	stp	q0, q0, [sp, #320]              ; 32-byte Folded Spill
	movi	v19.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	movi	v26.2d, #0000000000000000
	movi	v31.2d, #0000000000000000
	movi	v10.2d, #0000000000000000
	movi	v13.2d, #0000000000000000
	movi	v14.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	str	q0, [sp, #304]                  ; 16-byte Folded Spill
	movi	v7.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	movi	v23.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	stp	q3, q0, [sp, #400]              ; 32-byte Folded Spill
	str	q3, [sp, #384]                  ; 16-byte Folded Spill
	movi	v16.2d, #0000000000000000
LBB0_12:                                ; %L69
                                        ;   Parent Loop BB0_9 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	stp	q19, q20, [sp, #128]            ; 32-byte Folded Spill
	stp	q21, q18, [sp, #448]            ; 32-byte Folded Spill
	str	q7, [sp, #480]                  ; 16-byte Folded Spill
	stp	q14, q13, [sp, #160]            ; 32-byte Folded Spill
	stp	q28, q10, [sp, #192]            ; 32-byte Folded Spill
	stp	q31, q30, [sp, #224]            ; 32-byte Folded Spill
	stp	q27, q26, [sp, #256]            ; 32-byte Folded Spill
	str	q25, [sp, #288]                 ; 16-byte Folded Spill
	mov	x7, x6
	ld2	{ v20.2d, v21.2d }, [x7], #32
	add	x19, x6, #64
	ld2	{ v5.2d, v6.2d }, [x19]
	add	x19, x6, #96
	ld2	{ v18.2d, v19.2d }, [x19]
	ld2	{ v3.2d, v4.2d }, [x7]
	mov	x7, x2
	ld2	{ v7.2d, v8.2d }, [x7], #32
	add	x19, x2, #64
	ld2	{ v25.2d, v26.2d }, [x19]
	add	x19, sp, #64
	st1	{ v25.2d, v26.2d }, [x19]       ; 32-byte Folded Spill
	add	x19, x2, #96
	ld2	{ v25.2d, v26.2d }, [x19]
	add	x19, sp, #32
	st1	{ v25.2d, v26.2d }, [x19]       ; 32-byte Folded Spill
	ld2	{ v25.2d, v26.2d }, [x7]
	add	x19, sp, #96
	st1	{ v25.2d, v26.2d }, [x19]       ; 32-byte Folded Spill
	mov	x7, x1
	ld2	{ v11.2d, v12.2d }, [x7], #32
	add	x19, x1, #64
	ld2	{ v26.2d, v27.2d }, [x19]
	ldr	q25, [sp, #336]                 ; 16-byte Folded Reload
	fmla	v25.2d, v20.2d, v7.2d
	add	x19, x1, #96
	ld2	{ v30.2d, v31.2d }, [x19]
	fmla	v0.2d, v21.2d, v7.2d
	mov	x19, x0
	ld2	{ v28.2d, v29.2d }, [x7]
	ld2	{ v13.2d, v14.2d }, [x19], #32
	fmls	v25.2d, v21.2d, v8.2d
	str	q25, [sp, #336]                 ; 16-byte Folded Spill
	fmla	v0.2d, v20.2d, v8.2d
	add	x7, x0, #64
	ld2	{ v7.2d, v8.2d }, [x7]
	fmla	v24.2d, v20.2d, v11.2d
	add	x7, x0, #96
	ld2	{ v9.2d, v10.2d }, [x7]
	fmls	v24.2d, v21.2d, v12.2d
	ldr	q25, [sp, #304]                 ; 16-byte Folded Reload
	fmla	v25.2d, v21.2d, v11.2d
	fmla	v25.2d, v20.2d, v12.2d
	str	q25, [sp, #304]                 ; 16-byte Folded Spill
	ldr	q25, [sp, #368]                 ; 16-byte Folded Reload
	fmla	v25.2d, v20.2d, v13.2d
	ldr	q11, [sp, #416]                 ; 16-byte Folded Reload
	fmla	v11.2d, v21.2d, v13.2d
	fmls	v25.2d, v21.2d, v14.2d
	str	q25, [sp, #368]                 ; 16-byte Folded Spill
	fmla	v11.2d, v20.2d, v14.2d
	str	q11, [sp, #416]                 ; 16-byte Folded Spill
	mov	x7, x17
	ld2	{ v11.2d, v12.2d }, [x19]
	ld2	{ v13.2d, v14.2d }, [x7], #32
	ldr	q25, [sp, #432]                 ; 16-byte Folded Reload
	fmla	v25.2d, v20.2d, v13.2d
	fmls	v25.2d, v21.2d, v14.2d
	str	q25, [sp, #432]                 ; 16-byte Folded Spill
	ldr	q25, [sp, #320]                 ; 16-byte Folded Reload
	fmla	v25.2d, v21.2d, v13.2d
	fmla	v25.2d, v20.2d, v14.2d
	str	q25, [sp, #320]                 ; 16-byte Folded Spill
	ldp	q14, q13, [sp, #160]            ; 32-byte Folded Reload
	add	x19, sp, #32
	ld1	{ v20.2d, v21.2d }, [x19]       ; 32-byte Folded Reload
	fmla	v1.2d, v18.2d, v20.2d
	fmla	v16.2d, v19.2d, v20.2d
	fmls	v1.2d, v19.2d, v21.2d
	fmla	v16.2d, v18.2d, v21.2d
	ldr	q25, [sp, #288]                 ; 16-byte Folded Reload
	fmla	v22.2d, v18.2d, v30.2d
	fmls	v22.2d, v19.2d, v31.2d
	fmla	v23.2d, v19.2d, v30.2d
	fmla	v23.2d, v18.2d, v31.2d
	ldp	q31, q30, [sp, #224]            ; 32-byte Folded Reload
	fmla	v15.2d, v18.2d, v9.2d
	add	x19, x17, #96
	ld2	{ v20.2d, v21.2d }, [x19]
	fmls	v15.2d, v19.2d, v10.2d
	fmla	v17.2d, v19.2d, v9.2d
	fmla	v17.2d, v18.2d, v10.2d
	ldr	q10, [sp, #208]                 ; 16-byte Folded Reload
	fmla	v30.2d, v18.2d, v20.2d
	fmls	v30.2d, v19.2d, v21.2d
	fmla	v10.2d, v19.2d, v20.2d
	fmla	v10.2d, v18.2d, v21.2d
	ldr	q21, [sp, #448]                 ; 16-byte Folded Reload
	ldr	q20, [sp, #144]                 ; 16-byte Folded Reload
	mov	v19.16b, v16.16b
	mov	v9.16b, v15.16b
	add	x19, sp, #64
	ld1	{ v15.2d, v16.2d }, [x19]       ; 32-byte Folded Reload
	fmla	v2.2d, v5.2d, v15.2d
	fmls	v2.2d, v6.2d, v16.2d
	ldr	q18, [sp, #384]                 ; 16-byte Folded Reload
	fmla	v18.2d, v6.2d, v15.2d
	fmla	v18.2d, v5.2d, v16.2d
	mov	v15.16b, v9.16b
	mov	v16.16b, v19.16b
	str	q18, [sp, #384]                 ; 16-byte Folded Spill
	fmla	v21.2d, v5.2d, v26.2d
	fmls	v21.2d, v6.2d, v27.2d
	fmla	v20.2d, v6.2d, v26.2d
	fmla	v20.2d, v5.2d, v27.2d
	ldp	q27, q26, [sp, #256]            ; 32-byte Folded Reload
	ldr	q18, [sp, #352]                 ; 16-byte Folded Reload
	fmla	v18.2d, v5.2d, v7.2d
	fmls	v18.2d, v6.2d, v8.2d
	str	q18, [sp, #352]                 ; 16-byte Folded Spill
	fmla	v14.2d, v6.2d, v7.2d
	fmla	v14.2d, v5.2d, v8.2d
	add	x19, x17, #64
	ld2	{ v18.2d, v19.2d }, [x19]
	fmla	v27.2d, v5.2d, v18.2d
	fmls	v27.2d, v6.2d, v19.2d
	fmla	v31.2d, v6.2d, v18.2d
	fmla	v31.2d, v5.2d, v19.2d
	ldr	q19, [sp, #128]                 ; 16-byte Folded Reload
	ldp	q18, q7, [sp, #464]             ; 32-byte Folded Reload
	add	x19, sp, #96
	ld1	{ v8.2d, v9.2d }, [x19]         ; 32-byte Folded Reload
	fmla	v19.2d, v3.2d, v8.2d
	ldr	q5, [sp, #400]                  ; 16-byte Folded Reload
	fmla	v5.2d, v4.2d, v8.2d
	fmls	v19.2d, v4.2d, v9.2d
	fmla	v5.2d, v3.2d, v9.2d
	str	q5, [sp, #400]                  ; 16-byte Folded Spill
	fmla	v18.2d, v3.2d, v28.2d
	fmls	v18.2d, v4.2d, v29.2d
	fmla	v7.2d, v4.2d, v28.2d
	fmla	v7.2d, v3.2d, v29.2d
	ldr	q28, [sp, #192]                 ; 16-byte Folded Reload
	fmla	v28.2d, v3.2d, v11.2d
	fmla	v13.2d, v4.2d, v11.2d
	ld2	{ v5.2d, v6.2d }, [x7]
	fmls	v28.2d, v4.2d, v12.2d
	fmla	v13.2d, v3.2d, v12.2d
	fmla	v25.2d, v3.2d, v5.2d
	fmls	v25.2d, v4.2d, v6.2d
	fmla	v26.2d, v4.2d, v5.2d
	fmla	v26.2d, v3.2d, v6.2d
	add	x5, x5, #8
	add	x17, x17, #128
	add	x0, x0, #128
	add	x1, x1, #128
	add	x2, x2, #128
	add	x6, x6, #128
	cmp	x5, x4
	b.le	LBB0_12
; %bb.13:                               ; %L157.loopexit
                                        ;   in Loop: Header=BB0_9 Depth=1
	stp	q1, q2, [sp, #176]              ; 32-byte Folded Spill
	stp	q22, q23, [sp, #208]            ; 32-byte Folded Spill
	stp	q21, q18, [sp, #448]            ; 32-byte Folded Spill
	stp	q0, q24, [sp, #240]             ; 32-byte Folded Spill
	str	q7, [sp, #480]                  ; 16-byte Folded Spill
	stp	q15, q17, [sp, #272]            ; 32-byte Folded Spill
	sub	x17, x5, #7
	ldp	q9, q8, [sp]                    ; 32-byte Folded Reload
	ldp	q15, q23, [sp, #320]            ; 32-byte Folded Reload
	ldp	q11, q24, [sp, #352]            ; 32-byte Folded Reload
	mov	v2.16b, v16.16b
	mov	v1.16b, v19.16b
	ldr	q12, [sp, #304]                 ; 16-byte Folded Reload
LBB0_14:                                ; %L157
                                        ;   in Loop: Header=BB0_9 Depth=1
	mov	v29.16b, v20.16b
	movi	d18, #0000000000000000
	movi	d19, #0000000000000000
	movi	d17, #0000000000000000
	movi	d16, #0000000000000000
	movi	d6, #0000000000000000
	movi	d5, #0000000000000000
	movi	d4, #0000000000000000
	movi	d3, #0000000000000000
	cmp	x17, x4
	b.gt	LBB0_17
; %bb.15:                               ; %guard_exit171.lr.ph
                                        ;   in Loop: Header=BB0_9 Depth=1
	add	x0, x10, x16
	lsl	x1, x17, #4
	madd	x0, x13, x0, x1
	add	x0, x14, x0
	add	x1, x15, x1
LBB0_16:                                ; %guard_exit171
                                        ;   Parent Loop BB0_9 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	ldp	d7, d20, [x1, #-8]
	ldp	d21, d22, [x0]
	fmadd	d18, d21, d7, d18
	fmsub	d18, d22, d20, d18
	fmadd	d19, d21, d20, d19
	fmadd	d19, d22, d7, d19
	add	x2, x0, x13
	add	x5, x2, x13
	ldp	d21, d22, [x2]
	fmadd	d17, d21, d7, d17
	fmsub	d17, d22, d20, d17
	fmadd	d16, d21, d20, d16
	fmadd	d16, d22, d7, d16
	ldp	d21, d22, [x5]
	fmadd	d6, d21, d7, d6
	fmsub	d6, d22, d20, d6
	fmadd	d5, d21, d20, d5
	fmadd	d5, d22, d7, d5
	add	x2, x5, x13
	ldp	d21, d22, [x2]
	fmadd	d4, d21, d7, d4
	fmsub	d4, d22, d20, d4
	fmadd	d3, d21, d20, d3
	fmadd	d3, d22, d7, d3
	add	x17, x17, #1
	add	x0, x0, #16
	add	x1, x1, #16
	cmp	x17, x4
	b.le	LBB0_16
LBB0_17:                                ; %L536.preheader
                                        ;   in Loop: Header=BB0_9 Depth=1
	ldp	q7, q0, [sp, #176]              ; 32-byte Folded Reload
	fadd	v0.2d, v23.2d, v0.2d
	fadd	v1.2d, v1.2d, v7.2d
	fadd	v0.2d, v0.2d, v1.2d
	faddp	d22, v0.2d
	ldp	q7, q0, [sp, #224]              ; 32-byte Folded Reload
	ldr	q1, [sp, #384]                  ; 16-byte Folded Reload
	fadd	v0.2d, v0.2d, v1.2d
	ldr	q1, [sp, #400]                  ; 16-byte Folded Reload
	fadd	v1.2d, v1.2d, v2.2d
	fadd	v0.2d, v0.2d, v1.2d
	faddp	d23, v0.2d
	ldr	q0, [sp, #256]                  ; 16-byte Folded Reload
	ldp	q2, q1, [sp, #448]              ; 32-byte Folded Reload
	fadd	v0.2d, v0.2d, v2.2d
	ldr	q2, [sp, #208]                  ; 16-byte Folded Reload
	fadd	v1.2d, v1.2d, v2.2d
	fadd	v0.2d, v0.2d, v1.2d
	faddp	d20, v0.2d
	fadd	v0.2d, v12.2d, v29.2d
	ldr	q1, [sp, #480]                  ; 16-byte Folded Reload
	fadd	v1.2d, v1.2d, v7.2d
	fadd	v0.2d, v0.2d, v1.2d
	faddp	d21, v0.2d
	fadd	v0.2d, v24.2d, v11.2d
	ldr	q1, [sp, #272]                  ; 16-byte Folded Reload
	fadd	v1.2d, v28.2d, v1.2d
	fadd	v0.2d, v0.2d, v1.2d
	faddp	d2, v0.2d
	ldr	q0, [sp, #416]                  ; 16-byte Folded Reload
	fadd	v0.2d, v0.2d, v14.2d
	ldr	q1, [sp, #288]                  ; 16-byte Folded Reload
	fadd	v1.2d, v13.2d, v1.2d
	fadd	v0.2d, v0.2d, v1.2d
	faddp	d7, v0.2d
	ldr	q0, [sp, #432]                  ; 16-byte Folded Reload
	fadd	v0.2d, v0.2d, v27.2d
	fadd	v1.2d, v25.2d, v30.2d
	fadd	v0.2d, v0.2d, v1.2d
	faddp	d0, v0.2d
	fadd	v1.2d, v15.2d, v31.2d
	fadd	v24.2d, v26.2d, v10.2d
	fadd	v1.2d, v1.2d, v24.2d
	faddp	d1, v1.2d
	fcmp	d9, #0.0
	fadd	d22, d22, d18
	fadd	d18, d23, d19
	add	x17, x9, x10, lsl #4
	b.eq	LBB0_7
; %bb.18:                               ; %L536.preheader.split.us
                                        ;   in Loop: Header=BB0_9 Depth=1
	ldp	d19, d23, [x17, #-16]
	fmul	d19, d19, d9
	fmul	d23, d23, d9
	fmadd	d19, d8, d22, d19
	fmadd	d18, d8, d18, d23
	stp	d19, d18, [x17, #-16]
	fadd	d17, d20, d17
	fadd	d16, d21, d16
	ldp	d18, d19, [x17]
	fmul	d18, d18, d9
	fmul	d19, d19, d9
	fmadd	d17, d8, d17, d18
	fmadd	d16, d8, d16, d19
	stp	d17, d16, [x17]
	fadd	d2, d2, d6
	fadd	d5, d7, d5
	ldp	d6, d7, [x17, #16]
	fmul	d6, d6, d9
	fmul	d7, d7, d9
	fmadd	d2, d8, d2, d6
	fmadd	d5, d8, d5, d7
	stp	d2, d5, [x17, #16]
	fadd	d0, d0, d4
	fadd	d1, d1, d3
	ldp	d2, d3, [x17, #32]
	fmul	d2, d2, d9
	fmul	d3, d3, d9
	fmadd	d0, d8, d0, d2
	fmadd	d1, d8, d1, d3
	add	x10, x10, #4
	b	LBB0_8
LBB0_19:                                ; %L598.lr.ph
	sub	x13, x10, #1
	cmp	x4, #8
	b.ge	LBB0_29
; %bb.20:                               ; %L598.lr.ph.split.us
	mul	x13, x11, x13
	add	x12, x12, x13, lsl #4
	add	x12, x12, #8
	lsl	x11, x11, #4
	movi	v0.2d, #0000000000000000
	fcmp	d9, #0.0
	b.ne	LBB0_22
	b	LBB0_26
LBB0_21:                                ; %L744.us.us
                                        ;   in Loop: Header=BB0_22 Depth=1
	fadd	v1.2d, v1.2d, v0.2d
	add	x13, x9, x10, lsl #4
	ldur	q2, [x13, #-16]
	fmul	v2.2d, v2.2d, v9.d[0]
	fmla	v2.2d, v1.2d, v8.d[0]
	stur	q2, [x13, #-16]
	add	x10, x10, #1
	add	x12, x12, x11
	cmp	x10, x3
	b.gt	LBB0_5
LBB0_22:                                ; %L598.us.us
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_24 Depth 2
	movi	v1.2d, #0000000000000000
	cmp	x4, #1
	b.lt	LBB0_21
; %bb.23:                               ; %L742.lr.ph.us.us
                                        ;   in Loop: Header=BB0_22 Depth=1
	mov	x14, #0                         ; =0x0
	mov	x13, x12
LBB0_24:                                ; %L742.us.us
                                        ;   Parent Loop BB0_22 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	ldp	d2, d3, [x13, #-8]
	fneg	d4, d3
	ldr	q5, [x8, x14, lsl #4]
	ext	v6.16b, v5.16b, v5.16b, #8
	fmla	v1.2d, v5.2d, v2.d[0]
	mov	v4.d[1], v3.d[0]
	fmla	v1.2d, v6.2d, v4.2d
	add	x15, x14, #2
	add	x14, x14, #1
	add	x13, x13, #16
	cmp	x15, x4
	b.le	LBB0_24
	b	LBB0_21
LBB0_25:                                ; %L744.us
                                        ;   in Loop: Header=BB0_26 Depth=1
	fadd	v1.2d, v1.2d, v0.2d
	add	x13, x9, x10, lsl #4
	fmul	v1.2d, v1.2d, v8.d[0]
	stur	q1, [x13, #-16]
	add	x10, x10, #1
	add	x12, x12, x11
	cmp	x10, x3
	b.gt	LBB0_5
LBB0_26:                                ; %L598.us
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_28 Depth 2
	movi	v1.2d, #0000000000000000
	cmp	x4, #1
	b.lt	LBB0_25
; %bb.27:                               ; %L742.lr.ph.us
                                        ;   in Loop: Header=BB0_26 Depth=1
	mov	x14, #0                         ; =0x0
	mov	x13, x12
LBB0_28:                                ; %L742.us
                                        ;   Parent Loop BB0_26 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	ldp	d2, d3, [x13, #-8]
	fneg	d4, d3
	ldr	q5, [x8, x14, lsl #4]
	ext	v6.16b, v5.16b, v5.16b, #8
	fmla	v1.2d, v5.2d, v2.d[0]
	mov	v4.d[1], v3.d[0]
	fmla	v1.2d, v6.2d, v4.2d
	add	x15, x14, #2
	add	x14, x14, #1
	add	x13, x13, #16
	cmp	x15, x4
	b.le	LBB0_28
	b	LBB0_25
LBB0_29:                                ; %L598.preheader
	mul	x13, x11, x13
	add	x12, x12, x13, lsl #4
	lsl	x11, x11, #4
	mov	x13, #-9223372036854775808      ; =0x8000000000000000
	b	LBB0_33
LBB0_30:                                ; %L744
                                        ;   in Loop: Header=BB0_33 Depth=1
	fcmp	d9, #0.0
	add	x14, x9, x10, lsl #4
	b.eq	LBB0_38
; %bb.31:                               ; %L749
                                        ;   in Loop: Header=BB0_33 Depth=1
	ldur	q17, [x14, #-16]
	fmul	v17.2d, v17.2d, v9.d[0]
LBB0_32:                                ; %L774
                                        ;   in Loop: Header=BB0_33 Depth=1
	fadd	v0.2d, v0.2d, v4.2d
	fadd	v1.2d, v1.2d, v5.2d
	fadd	v0.2d, v0.2d, v1.2d
	faddp	d0, v0.2d
	fadd	v1.2d, v2.2d, v6.2d
	fadd	v2.2d, v3.2d, v7.2d
	fadd	v1.2d, v1.2d, v2.2d
	faddp	d1, v1.2d
	mov	v0.d[1], v1.d[0]
	fadd	v0.2d, v0.2d, v16.2d
	fmla	v17.2d, v0.2d, v8.d[0]
	stur	q17, [x14, #-16]
	add	x10, x10, #1
	add	x12, x12, x11
	cmp	x10, x3
	b.gt	LBB0_5
LBB0_33:                                ; %L598
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_34 Depth 2
                                        ;     Child Loop BB0_37 Depth 2
	movi	v0.2d, #0000000000000000
	mov	x14, x8
	movi	v1.2d, #0000000000000000
	mov	x15, x12
	mov	w16, #8                         ; =0x8
	movi	v4.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
LBB0_34:                                ; %L611
                                        ;   Parent Loop BB0_33 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	mov	x17, x14
	ld2	{ v16.2d, v17.2d }, [x17], #32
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
	fmla	v1.2d, v18.2d, v26.2d
	fmla	v4.2d, v20.2d, v28.2d
	fmla	v5.2d, v22.2d, v30.2d
	fmla	v0.2d, v16.2d, v24.2d
	fmls	v0.2d, v17.2d, v25.2d
	fmls	v5.2d, v23.2d, v31.2d
	fmls	v4.2d, v21.2d, v29.2d
	fmls	v1.2d, v19.2d, v27.2d
	fmla	v3.2d, v19.2d, v26.2d
	fmla	v6.2d, v21.2d, v28.2d
	fmla	v7.2d, v23.2d, v30.2d
	fmla	v2.2d, v17.2d, v24.2d
	fmla	v2.2d, v16.2d, v25.2d
	fmla	v7.2d, v22.2d, v31.2d
	fmla	v6.2d, v20.2d, v29.2d
	fmla	v3.2d, v18.2d, v27.2d
	add	x16, x16, #8
	add	x15, x15, #128
	add	x14, x14, #128
	cmp	x16, x4
	b.le	LBB0_34
; %bb.35:                               ; %L600.L642_crit_edge
                                        ;   in Loop: Header=BB0_33 Depth=1
	sub	x16, x16, #7
	movi	v16.2d, #0000000000000000
	cmp	x16, x4
	b.gt	LBB0_30
; %bb.36:                               ; %L742.preheader
                                        ;   in Loop: Header=BB0_33 Depth=1
	mov	x17, #0                         ; =0x0
LBB0_37:                                ; %L742
                                        ;   Parent Loop BB0_33 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	add	x0, x15, x17
	ldp	d17, d18, [x0]
	fneg	d19, d18
	ldr	q20, [x14, x17]
	ext	v21.16b, v20.16b, v20.16b, #8
	fmla	v16.2d, v20.2d, v17.d[0]
	mov	v19.d[1], v18.d[0]
	fmla	v16.2d, v21.2d, v19.2d
	add	x16, x16, #1
	add	x17, x17, #16
	cmp	x16, x4
	b.le	LBB0_37
	b	LBB0_30
LBB0_38:                                ;   in Loop: Header=BB0_33 Depth=1
	dup	v17.2d, x13
	b	LBB0_32
LBB0_39:                                ; %L4
Lloh0:
	adrp	x0, "l_jl_sym#gemv!#7515.jit"@PAGE
Lloh1:
	add	x0, x0, "l_jl_sym#gemv!#7515.jit"@PAGEOFF
	mov	x1, x3
	bl	_j_throw_vectorized_length_7514
LBB0_40:                                ; %L9
Lloh2:
	adrp	x0, "l_jl_sym#gemv!#7515.jit"@PAGE
Lloh3:
	add	x0, x0, "l_jl_sym#gemv!#7515.jit"@PAGEOFF
	mov	x1, x4
	bl	_j_throw_vectorized_length_7514
	.loh AdrpAdd	Lloh0, Lloh1
	.loh AdrpAdd	Lloh2, Lloh3
                                        ; -- End function
	.section	__TEXT,__const
	.p2align	3, 0x0                          ; @"_j_const#1"
"l__j_const#1":
	.space	64

.set "l_jl_sym#gemv!#7515.jit", 4379089112
.subsections_via_symbols
