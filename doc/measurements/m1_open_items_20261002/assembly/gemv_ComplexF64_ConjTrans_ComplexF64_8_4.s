	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	"_julia_gemv_kernel!_7657"      ; -- Begin function julia_gemv_kernel!_7657
	.p2align	2
"_julia_gemv_kernel!_7657":             ; @"julia_gemv_kernel!_7657"
; Function Signature: gemv_kernel!(InnerBLAS.Vectorized{8, 4}, InnerBLAS.UnitStride, InnerBLAS.ConjTrans, Base.Complex{Float64}, Array{Base.Complex{Float64}, 2}, Array{Base.Complex{Float64}, 1}, Base.Complex{Float64}, Array{Base.Complex{Float64}, 1}, Int64, Int64, Nothing)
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
	lsl	x10, x13, #4
	cmp	x5, #4
	b.ge	LBB0_6
; %bb.3:
	mov	w11, #1                         ; =0x1
LBB0_4:                                 ; %L643.preheader
	cmp	x11, x5
	b.le	LBB0_19
LBB0_5:                                 ; %L876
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
	ldp	d0, d1, [x3]
	stp	d1, d0, [sp, #32]               ; 16-byte Folded Spill
	fcmp	d0, #0.0
	cset	w11, ne
	fcmp	d1, #0.0
	csinc	w14, w11, wzr, eq
	fneg	d0, d1
	ldp	d29, d28, [x0]
	fneg	d30, d28
	sub	x15, x12, #16
	sub	x16, x8, #8
	mov	w11, #1                         ; =0x1
	mov	x17, #1152921504606846975       ; =0xfffffffffffffff
	stp	d28, d0, [sp, #16]              ; 16-byte Folded Spill
	stp	d30, d29, [sp]                  ; 16-byte Folded Spill
	b	LBB0_9
LBB0_7:                                 ; %L540.preheader.split
                                        ;   in Loop: Header=BB0_9 Depth=1
	fmul	d21, d20, d30
	fmadd	d21, d29, d22, d21
	fmul	d22, d28, d22
	fmadd	d20, d29, d20, d22
	stur	d21, [x1, #-16]
	stur	d20, [x1, #-8]
	fadd	d4, d4, d19
	fadd	d5, d5, d18
	fmul	d18, d5, d30
	fmadd	d18, d29, d4, d18
	fmul	d4, d28, d4
	fmadd	d4, d29, d5, d4
	str	d18, [x1]
	str	d4, [x1, #8]
	fadd	d2, d2, d17
	fadd	d3, d3, d16
	fmul	d4, d3, d30
	fmadd	d4, d29, d2, d4
	fmul	d2, d28, d2
	fmadd	d2, d29, d3, d2
	str	d4, [x1, #16]
	str	d2, [x1, #24]
	fadd	d2, d0, d7
	fadd	d1, d1, d6
	fmul	d0, d1, d30
	fmadd	d0, d29, d2, d0
	fmul	d2, d28, d2
	fmadd	d1, d29, d1, d2
	add	x11, x11, #4
LBB0_8:                                 ; %L641
                                        ;   in Loop: Header=BB0_9 Depth=1
	add	x1, x9, x11, lsl #4
	stur	d0, [x1, #-32]
	stur	d1, [x1, #-24]
	add	x1, x11, #3
	cmp	x1, x5
	b.gt	LBB0_4
LBB0_9:                                 ; %L32
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_12 Depth 2
                                        ;     Child Loop BB0_16 Depth 2
	cmp	x6, #8
	b.ge	LBB0_11
; %bb.10:                               ;   in Loop: Header=BB0_9 Depth=1
	movi	v1.2d, #0000000000000000
	mov	w1, #1                          ; =0x1
	movi	v3.2d, #0000000000000000
	movi	v0.2d, #0000000000000000
	stp	q0, q0, [sp, #448]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #240]              ; 32-byte Folded Spill
	movi	v24.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	stp	q0, q0, [sp, #288]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #384]              ; 32-byte Folded Spill
	movi	v13.2d, #0000000000000000
	movi	v22.2d, #0000000000000000
	stp	q0, q0, [sp, #416]              ; 32-byte Folded Spill
	movi	v27.2d, #0000000000000000
	movi	v10.2d, #0000000000000000
	movi	v12.2d, #0000000000000000
	str	q0, [sp, #512]                  ; 16-byte Folded Spill
	str	q0, [sp, #224]                  ; 16-byte Folded Spill
	movi	v4.2d, #0000000000000000
	str	q0, [sp, #480]                  ; 16-byte Folded Spill
	str	q0, [sp, #272]                  ; 16-byte Folded Spill
	movi	v14.2d, #0000000000000000
	movi	v31.2d, #0000000000000000
	str	q0, [sp, #320]                  ; 16-byte Folded Spill
	movi	v23.2d, #0000000000000000
	movi	v11.2d, #0000000000000000
	movi	v25.2d, #0000000000000000
	movi	v8.2d, #0000000000000000
	movi	v9.2d, #0000000000000000
	b	LBB0_14
LBB0_11:                                ; %L69.lr.ph
                                        ;   in Loop: Header=BB0_9 Depth=1
	movi	v0.2d, #0000000000000000
	stp	q0, q0, [sp, #352]              ; 32-byte Folded Spill
	add	x7, x11, x17
	movi	v25.2d, #0000000000000000
	add	x1, x11, #2
	movi	v8.2d, #0000000000000000
	madd	x1, x10, x1, x12
	movi	v9.2d, #0000000000000000
	movi	v31.2d, #0000000000000000
	madd	x2, x10, x11, x10
	add	x2, x12, x2
	movi	v19.2d, #0000000000000000
	movi	v23.2d, #0000000000000000
	str	q0, [sp, #336]                  ; 16-byte Folded Spill
	madd	x4, x10, x11, x12
	movi	v16.2d, #0000000000000000
	movi	v29.2d, #0000000000000000
	movi	v26.2d, #0000000000000000
	madd	x7, x10, x7, x12
	mov	x20, x8
	mov	w19, #8                         ; =0x8
	movi	v2.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	stp	q0, q0, [sp, #400]              ; 32-byte Folded Spill
	movi	v27.2d, #0000000000000000
	movi	v10.2d, #0000000000000000
	movi	v12.2d, #0000000000000000
	movi	v13.2d, #0000000000000000
	str	q0, [sp, #384]                  ; 16-byte Folded Spill
	movi	v22.2d, #0000000000000000
	movi	v24.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	movi	v28.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
LBB0_12:                                ; %L69
                                        ;   Parent Loop BB0_9 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	stp	q17, q21, [sp, #432]            ; 32-byte Folded Spill
	stp	q20, q16, [sp, #464]            ; 32-byte Folded Spill
	stp	q23, q22, [sp, #176]            ; 32-byte Folded Spill
	stp	q13, q31, [sp, #208]            ; 32-byte Folded Spill
	stp	q12, q10, [sp, #240]            ; 32-byte Folded Spill
	stp	q9, q8, [sp, #272]              ; 32-byte Folded Spill
	stp	q27, q25, [sp, #304]            ; 32-byte Folded Spill
	mov	x21, x20
	ld2	{ v22.2d, v23.2d }, [x21], #32
	add	x22, x20, #64
	ld2	{ v16.2d, v17.2d }, [x22]
	add	x22, x20, #96
	ld2	{ v20.2d, v21.2d }, [x22]
	ld2	{ v6.2d, v7.2d }, [x21]
	mov	x21, x7
	ld2	{ v10.2d, v11.2d }, [x21], #32
	add	x22, x7, #64
	ld2	{ v30.2d, v31.2d }, [x22]
	add	x22, sp, #112
	st1	{ v30.2d, v31.2d }, [x22]       ; 32-byte Folded Spill
	add	x22, x7, #96
	ld2	{ v30.2d, v31.2d }, [x22]
	add	x22, sp, #80
	st1	{ v30.2d, v31.2d }, [x22]       ; 32-byte Folded Spill
	ld2	{ v30.2d, v31.2d }, [x21]
	add	x21, sp, #144
	st1	{ v30.2d, v31.2d }, [x21]       ; 32-byte Folded Spill
	mov	x21, x4
	ld2	{ v14.2d, v15.2d }, [x21], #32
	add	x22, x4, #64
	ld2	{ v30.2d, v31.2d }, [x22]
	add	x22, sp, #48
	st1	{ v30.2d, v31.2d }, [x22]       ; 32-byte Folded Spill
	fmla	v2.2d, v22.2d, v10.2d
	add	x22, x4, #96
	ld2	{ v8.2d, v9.2d }, [x22]
	fmla	v1.2d, v23.2d, v10.2d
	stp	q1, q2, [sp, #496]              ; 32-byte Folded Spill
	mov	x22, x2
	ld2	{ v30.2d, v31.2d }, [x21]
	ld2	{ v1.2d, v2.2d }, [x22], #32
	ldr	q25, [sp, #512]                 ; 16-byte Folded Reload
	fmla	v25.2d, v23.2d, v11.2d
	str	q25, [sp, #512]                 ; 16-byte Folded Spill
	ldr	q25, [sp, #496]                 ; 16-byte Folded Reload
	fmls	v25.2d, v22.2d, v11.2d
	str	q25, [sp, #496]                 ; 16-byte Folded Spill
	add	x21, x2, #64
	ld2	{ v10.2d, v11.2d }, [x21]
	ldr	q25, [sp, #336]                 ; 16-byte Folded Reload
	fmla	v25.2d, v22.2d, v14.2d
	add	x21, x2, #96
	ld2	{ v12.2d, v13.2d }, [x21]
	fmla	v25.2d, v23.2d, v15.2d
	str	q25, [sp, #336]                 ; 16-byte Folded Spill
	fmla	v24.2d, v23.2d, v14.2d
	fmls	v24.2d, v22.2d, v15.2d
	ldr	q25, [sp, #352]                 ; 16-byte Folded Reload
	fmla	v25.2d, v22.2d, v1.2d
	ldr	q27, [sp, #400]                 ; 16-byte Folded Reload
	fmla	v27.2d, v23.2d, v1.2d
	fmla	v25.2d, v23.2d, v2.2d
	str	q25, [sp, #352]                 ; 16-byte Folded Spill
	fmls	v27.2d, v22.2d, v2.2d
	str	q27, [sp, #400]                 ; 16-byte Folded Spill
	mov	x21, x1
	ld2	{ v14.2d, v15.2d }, [x22]
	ld2	{ v1.2d, v2.2d }, [x21], #32
	ldr	q25, [sp, #368]                 ; 16-byte Folded Reload
	fmla	v25.2d, v22.2d, v1.2d
	fmla	v25.2d, v23.2d, v2.2d
	str	q25, [sp, #368]                 ; 16-byte Folded Spill
	ldr	q25, [sp, #416]                 ; 16-byte Folded Reload
	fmla	v25.2d, v23.2d, v1.2d
	fmls	v25.2d, v22.2d, v2.2d
	str	q25, [sp, #416]                 ; 16-byte Folded Spill
	ldp	q23, q22, [sp, #176]            ; 32-byte Folded Reload
	add	x22, sp, #80
	ld1	{ v1.2d, v2.2d }, [x22]         ; 32-byte Folded Reload
	fmla	v18.2d, v20.2d, v1.2d
	fmla	v5.2d, v21.2d, v1.2d
	fmla	v18.2d, v21.2d, v2.2d
	fmls	v5.2d, v20.2d, v2.2d
	fmla	v26.2d, v20.2d, v8.2d
	fmla	v26.2d, v21.2d, v9.2d
	fmla	v28.2d, v21.2d, v8.2d
	fmls	v28.2d, v20.2d, v9.2d
	ldr	q9, [sp, #272]                  ; 16-byte Folded Reload
	ldp	q8, q27, [sp, #288]             ; 32-byte Folded Reload
	fmla	v23.2d, v20.2d, v12.2d
	add	x22, x1, #96
	ld2	{ v1.2d, v2.2d }, [x22]
	fmla	v23.2d, v21.2d, v13.2d
	fmla	v22.2d, v21.2d, v12.2d
	fmls	v22.2d, v20.2d, v13.2d
	ldr	q13, [sp, #208]                 ; 16-byte Folded Reload
	ldr	q12, [sp, #240]                 ; 16-byte Folded Reload
	fmla	v9.2d, v20.2d, v1.2d
	fmla	v9.2d, v21.2d, v2.2d
	fmla	v12.2d, v21.2d, v1.2d
	fmls	v12.2d, v20.2d, v2.2d
	ldp	q21, q20, [sp, #448]            ; 32-byte Folded Reload
	add	x22, sp, #112
	ld1	{ v1.2d, v2.2d }, [x22]         ; 32-byte Folded Reload
	fmla	v4.2d, v16.2d, v1.2d
	fmla	v4.2d, v17.2d, v2.2d
	fmla	v21.2d, v17.2d, v1.2d
	fmls	v21.2d, v16.2d, v2.2d
	ldr	q25, [sp, #320]                 ; 16-byte Folded Reload
	add	x22, sp, #48
	ld1	{ v1.2d, v2.2d }, [x22]         ; 32-byte Folded Reload
	fmla	v29.2d, v16.2d, v1.2d
	fmla	v29.2d, v17.2d, v2.2d
	fmla	v20.2d, v17.2d, v1.2d
	fmls	v20.2d, v16.2d, v2.2d
	fmla	v19.2d, v16.2d, v10.2d
	fmla	v19.2d, v17.2d, v11.2d
	ldr	q1, [sp, #384]                  ; 16-byte Folded Reload
	fmla	v1.2d, v17.2d, v10.2d
	fmls	v1.2d, v16.2d, v11.2d
	str	q1, [sp, #384]                  ; 16-byte Folded Spill
	ldr	q10, [sp, #256]                 ; 16-byte Folded Reload
	add	x22, x1, #64
	ld2	{ v1.2d, v2.2d }, [x22]
	fmla	v8.2d, v16.2d, v1.2d
	fmla	v8.2d, v17.2d, v2.2d
	fmla	v10.2d, v17.2d, v1.2d
	fmls	v10.2d, v16.2d, v2.2d
	ldr	q17, [sp, #432]                 ; 16-byte Folded Reload
	ldr	q16, [sp, #480]                 ; 16-byte Folded Reload
	add	x22, sp, #144
	ld1	{ v1.2d, v2.2d }, [x22]         ; 32-byte Folded Reload
	fmla	v17.2d, v6.2d, v1.2d
	fmla	v3.2d, v7.2d, v1.2d
	fmla	v17.2d, v7.2d, v2.2d
	fmls	v3.2d, v6.2d, v2.2d
	fmla	v16.2d, v6.2d, v30.2d
	fmla	v16.2d, v7.2d, v31.2d
	fmla	v0.2d, v7.2d, v30.2d
	fmls	v0.2d, v6.2d, v31.2d
	ldr	q31, [sp, #224]                 ; 16-byte Folded Reload
	fmla	v31.2d, v6.2d, v14.2d
	fmla	v13.2d, v7.2d, v14.2d
	ld2	{ v1.2d, v2.2d }, [x21]
	fmla	v31.2d, v7.2d, v15.2d
	fmls	v13.2d, v6.2d, v15.2d
	fmla	v25.2d, v6.2d, v1.2d
	fmla	v25.2d, v7.2d, v2.2d
	fmla	v27.2d, v7.2d, v1.2d
	fmls	v27.2d, v6.2d, v2.2d
	ldp	q1, q2, [sp, #496]              ; 32-byte Folded Reload
	add	x19, x19, #8
	add	x1, x1, #128
	add	x2, x2, #128
	add	x4, x4, #128
	add	x7, x7, #128
	add	x20, x20, #128
	cmp	x19, x6
	b.le	LBB0_12
; %bb.13:                               ; %L157.loopexit
                                        ;   in Loop: Header=BB0_9 Depth=1
	stp	q18, q4, [sp, #224]             ; 32-byte Folded Spill
	stp	q17, q21, [sp, #432]            ; 32-byte Folded Spill
	stp	q5, q26, [sp, #256]             ; 32-byte Folded Spill
	stp	q29, q28, [sp, #288]            ; 32-byte Folded Spill
	stp	q20, q16, [sp, #464]            ; 32-byte Folded Spill
	str	q19, [sp, #320]                 ; 16-byte Folded Spill
	sub	x1, x19, #7
	ldp	d29, d28, [sp, #8]              ; 16-byte Folded Reload
	ldr	d30, [sp]                       ; 8-byte Folded Reload
	ldp	q14, q11, [sp, #352]            ; 32-byte Folded Reload
	ldr	q4, [sp, #336]                  ; 16-byte Folded Reload
	mov	v5.16b, v0.16b
LBB0_14:                                ; %L157
                                        ;   in Loop: Header=BB0_9 Depth=1
	mov	v0.16b, v1.16b
	mov	v26.16b, v23.16b
	mov	v15.16b, v22.16b
	movi	d20, #0000000000000000
	movi	d21, #0000000000000000
	movi	d19, #0000000000000000
	movi	d18, #0000000000000000
	movi	d17, #0000000000000000
	movi	d16, #0000000000000000
	movi	d7, #0000000000000000
	movi	d6, #0000000000000000
	cmp	x1, x6
	b.gt	LBB0_17
; %bb.15:                               ; %guard_exit201.lr.ph
                                        ;   in Loop: Header=BB0_9 Depth=1
	add	x2, x11, x17
	lsl	x4, x1, #4
	madd	x2, x10, x2, x4
	add	x2, x15, x2
	add	x4, x16, x4
LBB0_16:                                ; %guard_exit201
                                        ;   Parent Loop BB0_9 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	ldp	d1, d2, [x4, #-8]
	ldp	d22, d23, [x2]
	fmadd	d20, d22, d1, d20
	fmadd	d20, d23, d2, d20
	fmadd	d21, d22, d2, d21
	fmsub	d21, d23, d1, d21
	add	x7, x2, x10
	add	x19, x7, x10
	ldp	d22, d23, [x7]
	fmadd	d19, d22, d1, d19
	fmadd	d19, d23, d2, d19
	fmadd	d18, d22, d2, d18
	fmsub	d18, d23, d1, d18
	ldp	d22, d23, [x19]
	fmadd	d17, d22, d1, d17
	fmadd	d17, d23, d2, d17
	fmadd	d16, d22, d2, d16
	fmsub	d16, d23, d1, d16
	add	x7, x19, x10
	ldp	d22, d23, [x7]
	fmadd	d7, d22, d1, d7
	fmadd	d7, d23, d2, d7
	fmadd	d2, d22, d2, d6
	fmsub	d6, d23, d1, d2
	add	x1, x1, #1
	add	x2, x2, #16
	add	x4, x4, #16
	cmp	x1, x6
	b.le	LBB0_16
LBB0_17:                                ; %L540.preheader
                                        ;   in Loop: Header=BB0_9 Depth=1
	ldr	q1, [sp, #512]                  ; 16-byte Folded Reload
	ldp	q22, q2, [sp, #224]             ; 32-byte Folded Reload
	fadd	v1.2d, v1.2d, v2.2d
	ldr	q2, [sp, #432]                  ; 16-byte Folded Reload
	fadd	v2.2d, v2.2d, v22.2d
	fadd	v1.2d, v1.2d, v2.2d
	faddp	d22, v1.2d
	ldr	q1, [sp, #448]                  ; 16-byte Folded Reload
	fadd	v1.2d, v0.2d, v1.2d
	ldp	q0, q2, [sp, #256]              ; 32-byte Folded Reload
	fadd	v0.2d, v3.2d, v0.2d
	fadd	v0.2d, v1.2d, v0.2d
	faddp	d23, v0.2d
	ldr	q0, [sp, #288]                  ; 16-byte Folded Reload
	fadd	v0.2d, v4.2d, v0.2d
	ldr	q1, [sp, #480]                  ; 16-byte Folded Reload
	fadd	v1.2d, v1.2d, v2.2d
	fadd	v0.2d, v0.2d, v1.2d
	faddp	d4, v0.2d
	ldr	q0, [sp, #464]                  ; 16-byte Folded Reload
	fadd	v0.2d, v24.2d, v0.2d
	ldr	q1, [sp, #304]                  ; 16-byte Folded Reload
	fadd	v1.2d, v5.2d, v1.2d
	fadd	v0.2d, v0.2d, v1.2d
	faddp	d5, v0.2d
	ldr	q0, [sp, #320]                  ; 16-byte Folded Reload
	fadd	v0.2d, v14.2d, v0.2d
	fadd	v1.2d, v31.2d, v26.2d
	fadd	v0.2d, v0.2d, v1.2d
	faddp	d2, v0.2d
	ldp	q1, q0, [sp, #384]              ; 32-byte Folded Reload
	fadd	v0.2d, v0.2d, v1.2d
	fadd	v1.2d, v13.2d, v15.2d
	fadd	v0.2d, v0.2d, v1.2d
	faddp	d3, v0.2d
	fadd	v0.2d, v11.2d, v8.2d
	fadd	v1.2d, v25.2d, v9.2d
	fadd	v0.2d, v0.2d, v1.2d
	faddp	d0, v0.2d
	ldr	q1, [sp, #416]                  ; 16-byte Folded Reload
	fadd	v1.2d, v1.2d, v10.2d
	fadd	v24.2d, v27.2d, v12.2d
	fadd	v1.2d, v1.2d, v24.2d
	faddp	d1, v1.2d
	fadd	d22, d22, d20
	fadd	d20, d23, d21
	add	x1, x9, x11, lsl #4
	cbz	w14, LBB0_7
; %bb.18:                               ; %L540.preheader.split.us
                                        ;   in Loop: Header=BB0_9 Depth=1
	ldp	d21, d23, [x1, #-16]
	ldp	d26, d25, [sp, #32]             ; 16-byte Folded Reload
	fmul	d24, d21, d25
	ldr	d27, [sp, #24]                  ; 8-byte Folded Reload
	fmadd	d24, d27, d23, d24
	fmul	d23, d23, d25
	fmadd	d21, d26, d21, d23
	fmadd	d23, d30, d20, d24
	fmadd	d23, d29, d22, d23
	fmadd	d21, d28, d22, d21
	fmadd	d20, d29, d20, d21
	stur	d23, [x1, #-16]
	stur	d20, [x1, #-8]
	fadd	d4, d4, d19
	fadd	d5, d5, d18
	ldp	d18, d19, [x1]
	fmul	d20, d18, d25
	fmadd	d20, d27, d19, d20
	fmul	d19, d19, d25
	fmadd	d18, d26, d18, d19
	fmadd	d19, d30, d5, d20
	fmadd	d19, d29, d4, d19
	fmadd	d4, d28, d4, d18
	fmadd	d4, d29, d5, d4
	str	d19, [x1]
	str	d4, [x1, #8]
	fadd	d2, d2, d17
	fadd	d3, d3, d16
	ldp	d4, d5, [x1, #16]
	fmul	d16, d4, d25
	fmadd	d16, d27, d5, d16
	fmul	d5, d5, d25
	fmadd	d4, d26, d4, d5
	fmadd	d5, d30, d3, d16
	fmadd	d5, d29, d2, d5
	fmadd	d2, d28, d2, d4
	fmadd	d2, d29, d3, d2
	str	d5, [x1, #16]
	str	d2, [x1, #24]
	fadd	d2, d0, d7
	fadd	d1, d1, d6
	ldp	d0, d3, [x1, #32]
	fmul	d4, d0, d25
	fmadd	d4, d27, d3, d4
	fmul	d3, d3, d25
	fmadd	d3, d26, d0, d3
	fmadd	d0, d30, d1, d4
	fmadd	d0, d29, d2, d0
	fmadd	d2, d28, d2, d3
	fmadd	d1, d29, d1, d2
	add	x11, x11, #4
	b	LBB0_8
LBB0_19:                                ; %L646.lr.ph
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
LBB0_20:                                ; %L822
                                        ;   in Loop: Header=BB0_22 Depth=1
	ldp	d25, d26, [x15, #-16]
	fmul	d24, d25, d0
	fmadd	d24, d2, d26, d24
	fmul	d26, d26, d0
	fmadd	d25, d1, d25, d26
LBB0_21:                                ; %L867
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
LBB0_22:                                ; %L646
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
LBB0_24:                                ; %L659.lr.ph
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
LBB0_25:                                ; %L659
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
; %bb.26:                               ; %L690.loopexit
                                        ;   in Loop: Header=BB0_22 Depth=1
	sub	x15, x16, #7
LBB0_27:                                ; %L690
                                        ;   in Loop: Header=BB0_22 Depth=1
	movi	d23, #0000000000000000
	movi	d22, #0000000000000000
	cmp	x15, x6
	b.gt	LBB0_30
; %bb.28:                               ; %L791.lr.ph
                                        ;   in Loop: Header=BB0_22 Depth=1
	lsl	x16, x15, #4
LBB0_29:                                ; %L791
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
LBB0_30:                                ; %L793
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
	adrp	x0, "l_jl_sym#gemv!#7797.jit"@PAGE
Lloh1:
	add	x0, x0, "l_jl_sym#gemv!#7797.jit"@PAGEOFF
	mov	x1, x5
	bl	_j_throw_vectorized_length_7796
LBB0_33:                                ; %L9
Lloh2:
	adrp	x0, "l_jl_sym#gemv!#7797.jit"@PAGE
Lloh3:
	add	x0, x0, "l_jl_sym#gemv!#7797.jit"@PAGEOFF
	mov	x1, x6
	bl	_j_throw_vectorized_length_7796
	.loh AdrpAdd	Lloh0, Lloh1
	.loh AdrpAdd	Lloh2, Lloh3
                                        ; -- End function
	.section	__TEXT,__const
	.p2align	3, 0x0                          ; @"_j_const#1"
"l__j_const#1":
	.space	64

.set "l_jl_sym#gemv!#7797.jit", 4379089112
.subsections_via_symbols
