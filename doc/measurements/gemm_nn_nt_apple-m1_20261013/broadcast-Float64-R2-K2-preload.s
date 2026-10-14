	.build_version macos, 14, 0
	.section	__TEXT,__text,regular,pure_instructions
	.globl	"_japi1_scheduled!_7692"        ; -- Begin function japi1_scheduled!_7692
	.p2align	2
"_japi1_scheduled!_7692":               ; @"japi1_scheduled!_7692"
; Function Signature: scheduled!(Base.Val{:preload}, InnerBLAS.RegisterTile{8, 2, 3, 2}, Array{Float64, 2}, Array{Float64, 2}, Array{Float64, 2})
; %bb.0:                                ; %top
	;DEBUG_VALUE: scheduled!:A <- undef
	;DEBUG_VALUE: scheduled!:B <- undef
	;DEBUG_VALUE: scheduled!:C <- undef
	sub	sp, sp, #416
	stp	d15, d14, [sp, #320]            ; 16-byte Folded Spill
	stp	d13, d12, [sp, #336]            ; 16-byte Folded Spill
	stp	d11, d10, [sp, #352]            ; 16-byte Folded Spill
	stp	d9, d8, [sp, #368]              ; 16-byte Folded Spill
	stp	x28, x27, [sp, #384]            ; 16-byte Folded Spill
	stp	x29, x30, [sp, #400]            ; 16-byte Folded Spill
	add	x29, sp, #400
	stur	x1, [x29, #-88]
	ldp	x13, x8, [x1, #16]
	;DEBUG_VALUE: scheduled!:A <- [$x13+0]
	;DEBUG_VALUE: scheduled!:B <- [$x8+0]
	ldr	x0, [x1, #32]
	;DEBUG_VALUE: scheduled!:C <- [$x0+0]
	ldr	x9, [x13]
	ldr	x10, [x8]
	ldr	x11, [x8, #16]
	ldr	x8, [x0]
	ldp	x12, x13, [x13, #16]
	cmp	x13, #2
	b.ge	LBB0_2
; %bb.1:
	movi.2d	v0, #0000000000000000
	stur	q0, [x29, #-176]                ; 16-byte Folded Spill
	mov	w14, #1                         ; =0x1
	str	q0, [sp, #80]                   ; 16-byte Folded Spill
	movi.2d	v14, #0000000000000000
	movi.2d	v6, #0000000000000000
	str	q0, [sp, #192]                  ; 16-byte Folded Spill
	str	q0, [sp, #128]                  ; 16-byte Folded Spill
	str	q0, [sp, #48]                   ; 16-byte Folded Spill
	movi.2d	v25, #0000000000000000
	stur	q0, [x29, #-192]                ; 16-byte Folded Spill
	str	q0, [sp, #144]                  ; 16-byte Folded Spill
	str	q0, [sp, #64]                   ; 16-byte Folded Spill
	movi.2d	v29, #0000000000000000
	stur	q0, [x29, #-160]                ; 16-byte Folded Spill
	str	q0, [sp, #160]                  ; 16-byte Folded Spill
	str	q0, [sp, #96]                   ; 16-byte Folded Spill
	movi.2d	v18, #0000000000000000
	stur	q0, [x29, #-144]                ; 16-byte Folded Spill
	stur	q0, [x29, #-112]                ; 16-byte Folded Spill
	str	q0, [sp, #112]                  ; 16-byte Folded Spill
	movi.2d	v16, #0000000000000000
	movi.2d	v15, #0000000000000000
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	str	q0, [sp, #176]                  ; 16-byte Folded Spill
	b	LBB0_4
LBB0_2:                                 ; %L53.preheader.lr.ph
	movi.2d	v15, #0000000000000000
	lsl	x15, x12, #4
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	lsl	x16, x12, #3
	add	x17, x10, #8
	movi.2d	v0, #0000000000000000
	str	q0, [sp, #176]                  ; 16-byte Folded Spill
	stur	q0, [x29, #-144]                ; 16-byte Folded Spill
	stur	q0, [x29, #-112]                ; 16-byte Folded Spill
	add	x1, x17, x11, lsl #3
	mov	w4, #1                          ; =0x1
	mov	x2, x9
	str	q0, [sp, #112]                  ; 16-byte Folded Spill
	movi.2d	v16, #0000000000000000
	stur	q0, [x29, #-160]                ; 16-byte Folded Spill
	add	x3, x17, x11, lsl #4
	str	q0, [sp, #160]                  ; 16-byte Folded Spill
	str	q0, [sp, #96]                   ; 16-byte Folded Spill
	movi.2d	v18, #0000000000000000
	stur	q0, [x29, #-192]                ; 16-byte Folded Spill
	stp	q0, q0, [sp, #128]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #48]               ; 32-byte Folded Spill
	movi.2d	v29, #0000000000000000
	str	q0, [sp, #192]                  ; 16-byte Folded Spill
	movi.2d	v25, #0000000000000000
	stur	q0, [x29, #-176]                ; 16-byte Folded Spill
	str	q0, [sp, #80]                   ; 16-byte Folded Spill
	movi.2d	v14, #0000000000000000
	movi.2d	v6, #0000000000000000
LBB0_3:                                 ; %L53.preheader
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q8, q9, [x2, #32]
	ldp	d10, d11, [x17, #-8]
	fmla.2d	v6, v9, v10[0]
	str	q6, [sp, #32]                   ; 16-byte Folded Spill
	ldp	q13, q12, [x2]
	ldur	q22, [x29, #-176]               ; 16-byte Folded Reload
	fmla.2d	v22, v13, v10[0]
	ldr	q31, [sp, #80]                  ; 16-byte Folded Reload
	fmla.2d	v31, v12, v10[0]
	fmla.2d	v14, v8, v10[0]
	stur	q14, [x29, #-128]               ; 16-byte Folded Spill
	mov.16b	v6, v5
	mov.16b	v5, v4
	mov.16b	v4, v15
	ldp	q14, q15, [x2, #96]
	fmla.2d	v25, v15, v10[0]
	ldp	q1, q0, [x2, #64]
	ldr	q7, [sp, #192]                  ; 16-byte Folded Reload
	fmla.2d	v7, v1, v10[0]
	ldp	q30, q24, [sp, #128]            ; 32-byte Folded Reload
	fmla.2d	v30, v0, v10[0]
	ldp	q20, q26, [sp, #48]             ; 32-byte Folded Reload
	fmla.2d	v20, v14, v10[0]
	ldp	d10, d2, [x1, #-8]
	fmla.2d	v29, v9, v10[0]
	ldur	q28, [x29, #-192]               ; 16-byte Folded Reload
	fmla.2d	v28, v13, v10[0]
	fmla.2d	v24, v12, v10[0]
	fmla.2d	v26, v8, v10[0]
	fmla.2d	v18, v15, v10[0]
	str	q18, [sp]                       ; 16-byte Folded Spill
	ldur	q18, [x29, #-160]               ; 16-byte Folded Reload
	fmla.2d	v18, v1, v10[0]
	ldp	q21, q17, [sp, #160]            ; 32-byte Folded Reload
	fmla.2d	v21, v0, v10[0]
	ldp	q23, q19, [sp, #96]             ; 32-byte Folded Reload
	fmla.2d	v23, v14, v10[0]
	ldp	d3, d10, [x3, #-8]
	fmla.2d	v16, v9, v3[0]
	str	q16, [sp, #16]                  ; 16-byte Folded Spill
	ldur	q27, [x29, #-144]               ; 16-byte Folded Reload
	fmla.2d	v27, v13, v3[0]
	ldur	q16, [x29, #-112]               ; 16-byte Folded Reload
	fmla.2d	v16, v12, v3[0]
	fmla.2d	v19, v8, v3[0]
	fmla.2d	v17, v15, v3[0]
	mov.16b	v15, v4
	mov.16b	v4, v5
	mov.16b	v5, v6
	fmla.2d	v15, v1, v3[0]
	fmla.2d	v4, v0, v3[0]
	fmla.2d	v5, v14, v3[0]
	add	x14, x2, x16
	ldp	q0, q1, [x14]
	ldp	q8, q3, [x14, #32]
	ldp	q9, q12, [x14, #64]
	ldp	q14, q13, [x14, #96]
	ldur	q6, [x29, #-128]                ; 16-byte Folded Reload
	fmla.2d	v6, v8, v11[0]
	stur	q6, [x29, #-128]                ; 16-byte Folded Spill
	ldr	q6, [sp, #32]                   ; 16-byte Folded Reload
	fmla.2d	v31, v1, v11[0]
	str	q31, [sp, #80]                  ; 16-byte Folded Spill
	fmla.2d	v22, v0, v11[0]
	stur	q22, [x29, #-176]               ; 16-byte Folded Spill
	fmla.2d	v6, v3, v11[0]
	fmla.2d	v20, v14, v11[0]
	fmla.2d	v30, v12, v11[0]
	fmla.2d	v7, v9, v11[0]
	str	q7, [sp, #192]                  ; 16-byte Folded Spill
	fmla.2d	v25, v13, v11[0]
	fmla.2d	v26, v8, v2[0]
	stp	q20, q26, [sp, #48]             ; 32-byte Folded Spill
	fmla.2d	v24, v1, v2[0]
	stp	q30, q24, [sp, #128]            ; 32-byte Folded Spill
	fmla.2d	v28, v0, v2[0]
	stur	q28, [x29, #-192]               ; 16-byte Folded Spill
	fmla.2d	v29, v3, v2[0]
	fmla.2d	v23, v14, v2[0]
	str	q23, [sp, #96]                  ; 16-byte Folded Spill
	fmla.2d	v21, v12, v2[0]
	str	q21, [sp, #160]                 ; 16-byte Folded Spill
	fmla.2d	v18, v9, v2[0]
	stur	q18, [x29, #-160]               ; 16-byte Folded Spill
	ldr	q18, [sp]                       ; 16-byte Folded Reload
	fmla.2d	v18, v13, v2[0]
	fmla.2d	v19, v8, v10[0]
	str	q19, [sp, #112]                 ; 16-byte Folded Spill
	fmla.2d	v16, v1, v10[0]
	stur	q16, [x29, #-112]               ; 16-byte Folded Spill
	ldr	q16, [sp, #16]                  ; 16-byte Folded Reload
	fmla.2d	v27, v0, v10[0]
	stur	q27, [x29, #-144]               ; 16-byte Folded Spill
	fmla.2d	v16, v3, v10[0]
	fmla.2d	v5, v14, v10[0]
	ldur	q14, [x29, #-128]               ; 16-byte Folded Reload
	fmla.2d	v4, v12, v10[0]
	fmla.2d	v15, v9, v10[0]
	fmla.2d	v17, v13, v10[0]
	str	q17, [sp, #176]                 ; 16-byte Folded Spill
	add	x14, x4, #2
	add	x5, x4, #3
	add	x2, x2, x15
	add	x1, x1, #16
	add	x3, x3, #16
	add	x17, x17, #16
	mov	x4, x14
	cmp	x5, x13
	b.le	LBB0_3
LBB0_4:                                 ; %L119.preheader
	mov.16b	v2, v6
	ldp	q26, q13, [sp, #64]             ; 32-byte Folded Reload
	mov.16b	v1, v25
	ldr	q31, [sp, #48]                  ; 16-byte Folded Reload
	ldp	q30, q24, [sp, #128]            ; 32-byte Folded Reload
	ldp	q17, q28, [sp, #176]            ; 32-byte Folded Reload
	ldp	q22, q0, [x29, #-192]           ; 32-byte Folded Reload
	mov.16b	v25, v18
	ldp	q23, q19, [sp, #96]             ; 32-byte Folded Reload
	ldr	q21, [sp, #160]                 ; 16-byte Folded Reload
	mov.16b	v20, v16
	ldp	q18, q6, [x29, #-160]           ; 32-byte Folded Reload
	ldur	q16, [x29, #-112]               ; 16-byte Folded Reload
	ldr	x15, [x0, #16]
	cmp	x14, x13
	b.le	LBB0_6
; %bb.5:
	mov.16b	v7, v16
	mov.16b	v3, v17
	mov.16b	v17, v18
	mov.16b	v18, v19
	mov.16b	v19, v20
	mov.16b	v20, v21
	mov.16b	v21, v22
	mov.16b	v22, v23
	mov.16b	v23, v24
	mov.16b	v24, v25
	mov.16b	v25, v26
	mov.16b	v26, v0
	mov.16b	v27, v28
	mov.16b	v28, v29
	mov.16b	v29, v30
	mov.16b	v30, v31
	mov.16b	v31, v1
	mov.16b	v16, v2
	b	LBB0_8
LBB0_6:                                 ; %L134.lr.ph
	add	x16, x9, #64
	add	x17, x10, x11, lsl #4
	mov.16b	v7, v16
	mov.16b	v3, v17
	mov.16b	v17, v18
	mov.16b	v18, v19
	mov.16b	v19, v20
	mov.16b	v20, v21
	mov.16b	v21, v22
	mov.16b	v22, v23
	mov.16b	v23, v24
	mov.16b	v24, v25
	mov.16b	v25, v26
	mov.16b	v26, v0
	mov.16b	v27, v28
	mov.16b	v28, v29
	mov.16b	v29, v30
	mov.16b	v30, v31
	mov.16b	v31, v1
	mov.16b	v16, v2
LBB0_7:                                 ; %L134
                                        ; =>This Inner Loop Header: Depth=1
	stur	q7, [x29, #-112]                ; 16-byte Folded Spill
	sub	x1, x14, #1
	mul	x2, x1, x12
	lsl	x2, x2, #3
	add	x3, x9, x2
	ldp	q0, q1, [x3]
	mov.16b	v7, v3
	ldp	q2, q3, [x3, #32]
	ldr	d8, [x10, x1, lsl #3]
	add	x2, x16, x2
	ldp	q9, q10, [x2]
	ldp	q11, q12, [x2, #32]
	add	x2, x1, x11
	fmla.2d	v16, v3, v8[0]
	fmla.2d	v14, v2, v8[0]
	fmla.2d	v13, v1, v8[0]
	fmla.2d	v26, v0, v8[0]
	fmla.2d	v31, v12, v8[0]
	fmla.2d	v30, v11, v8[0]
	fmla.2d	v29, v10, v8[0]
	fmla.2d	v27, v9, v8[0]
	ldr	d8, [x10, x2, lsl #3]
	fmla.2d	v28, v3, v8[0]
	fmla.2d	v25, v2, v8[0]
	fmla.2d	v23, v1, v8[0]
	fmla.2d	v21, v0, v8[0]
	fmla.2d	v24, v12, v8[0]
	fmla.2d	v22, v11, v8[0]
	fmla.2d	v20, v10, v8[0]
	fmla.2d	v17, v9, v8[0]
	ldr	d8, [x17, x1, lsl #3]
	fmla.2d	v19, v3, v8[0]
	mov.16b	v3, v7
	ldur	q7, [x29, #-112]                ; 16-byte Folded Reload
	fmla.2d	v18, v2, v8[0]
	fmla.2d	v7, v1, v8[0]
	fmla.2d	v6, v0, v8[0]
	fmla.2d	v3, v12, v8[0]
	fmla.2d	v5, v11, v8[0]
	fmla.2d	v4, v10, v8[0]
	fmla.2d	v15, v9, v8[0]
	add	x14, x14, #1
	cmp	x14, x13
	b.le	LBB0_7
LBB0_8:                                 ; %L180
	stp	q26, q13, [x8]
	stp	q14, q16, [x8, #32]
	stp	q27, q29, [x8, #64]
	stp	q30, q31, [x8, #96]
	add	x9, x8, x15, lsl #3
	stp	q25, q28, [x9, #32]
	stp	q21, q23, [x9]
	stp	q22, q24, [x9, #96]
	stp	q17, q20, [x9, #64]
	add	x8, x8, x15, lsl #4
	stp	q18, q19, [x8, #32]
	stp	q6, q7, [x8]
	stp	q5, q3, [x8, #96]
	stp	q15, q4, [x8, #64]
	ldp	x29, x30, [sp, #400]            ; 16-byte Folded Reload
	ldp	x28, x27, [sp, #384]            ; 16-byte Folded Reload
	ldp	d9, d8, [sp, #368]              ; 16-byte Folded Reload
	ldp	d11, d10, [sp, #352]            ; 16-byte Folded Reload
	ldp	d13, d12, [sp, #336]            ; 16-byte Folded Reload
	ldp	d15, d14, [sp, #320]            ; 16-byte Folded Reload
	add	sp, sp, #416
	ret
                                        ; -- End function
.subsections_via_symbols
