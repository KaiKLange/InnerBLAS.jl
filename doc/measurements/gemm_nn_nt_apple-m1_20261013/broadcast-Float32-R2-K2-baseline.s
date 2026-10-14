	.build_version macos, 14, 0
	.section	__TEXT,__text,regular,pure_instructions
	.globl	"_japi1_scheduled!_6166"        ; -- Begin function japi1_scheduled!_6166
	.p2align	2
"_japi1_scheduled!_6166":               ; @"japi1_scheduled!_6166"
; Function Signature: scheduled!(Base.Val{:baseline}, InnerBLAS.RegisterTile{16, 2, 3, 2}, Array{Float32, 2}, Array{Float32, 2}, Array{Float32, 2})
; %bb.0:                                ; %top
	;DEBUG_VALUE: scheduled!:A <- undef
	;DEBUG_VALUE: scheduled!:B <- undef
	;DEBUG_VALUE: scheduled!:C <- undef
	sub	sp, sp, #384
	stp	d15, d14, [sp, #288]            ; 16-byte Folded Spill
	stp	d13, d12, [sp, #304]            ; 16-byte Folded Spill
	stp	d11, d10, [sp, #320]            ; 16-byte Folded Spill
	stp	d9, d8, [sp, #336]              ; 16-byte Folded Spill
	stp	x28, x27, [sp, #352]            ; 16-byte Folded Spill
	stp	x29, x30, [sp, #368]            ; 16-byte Folded Spill
	add	x29, sp, #368
	stur	x1, [x29, #-88]
	ldp	x9, x8, [x1, #16]
	;DEBUG_VALUE: scheduled!:A <- [$x9+0]
	;DEBUG_VALUE: scheduled!:B <- [$x8+0]
	ldr	x0, [x1, #32]
	;DEBUG_VALUE: scheduled!:C <- [$x0+0]
	ldr	x11, [x9]
	ldr	x14, [x8]
	ldr	x13, [x8, #16]
	ldr	x8, [x0]
	ldp	x12, x9, [x9, #16]
	lsl	x10, x12, #2
	cmp	x9, #2
	b.ge	LBB0_2
; %bb.1:
	movi.2d	v27, #0000000000000000
	mov	w16, #1                         ; =0x1
	movi.2d	v23, #0000000000000000
	movi.2d	v2, #0000000000000000
	movi.2d	v26, #0000000000000000
	movi.2d	v0, #0000000000000000
	stp	q0, q0, [sp, #112]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #48]               ; 32-byte Folded Spill
	movi.2d	v28, #0000000000000000
	movi.2d	v31, #0000000000000000
	stp	q0, q0, [sp, #160]              ; 32-byte Folded Spill
	movi.2d	v4, #0000000000000000
	str	q0, [sp, #144]                  ; 16-byte Folded Spill
	str	q0, [sp, #80]                   ; 16-byte Folded Spill
	movi.2d	v24, #0000000000000000
	stur	q0, [x29, #-160]                ; 16-byte Folded Spill
	stur	q0, [x29, #-112]                ; 16-byte Folded Spill
	str	q0, [sp, #96]                   ; 16-byte Folded Spill
	movi.2d	v19, #0000000000000000
	stp	q0, q0, [x29, #-144]            ; 32-byte Folded Spill
	stur	q0, [x29, #-176]                ; 16-byte Folded Spill
	movi.2d	v7, #0000000000000000
	b	LBB0_4
LBB0_2:                                 ; %L53.preheader.lr.ph
	movi.2d	v0, #0000000000000000
	stp	q0, q0, [x29, #-144]            ; 32-byte Folded Spill
	lsl	x15, x12, #3
	add	x17, x14, #4
	stp	q0, q0, [x29, #-176]            ; 32-byte Folded Spill
	movi.2d	v7, #0000000000000000
	add	x1, x17, x13, lsl #3
	mov	w4, #1                          ; =0x1
	mov	x2, x11
	stur	q0, [x29, #-112]                ; 16-byte Folded Spill
	stp	q0, q0, [sp, #80]               ; 32-byte Folded Spill
	add	x3, x17, x13, lsl #2
	movi.2d	v19, #0000000000000000
	stp	q0, q0, [sp, #160]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #128]              ; 32-byte Folded Spill
	movi.2d	v24, #0000000000000000
	stp	q0, q0, [sp, #48]               ; 32-byte Folded Spill
	movi.2d	v4, #0000000000000000
	str	q0, [sp, #112]                  ; 16-byte Folded Spill
	movi.2d	v28, #0000000000000000
	movi.2d	v31, #0000000000000000
	movi.2d	v27, #0000000000000000
	movi.2d	v23, #0000000000000000
	movi.2d	v2, #0000000000000000
	movi.2d	v26, #0000000000000000
LBB0_3:                                 ; %L53.preheader
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q6, q0, [x2, #32]
	ldp	s11, s10, [x17, #-4]
	fmla.4s	v26, v0, v11[0]
	ldp	q13, q12, [x2]
	fmla.4s	v27, v13, v11[0]
	fmla.4s	v23, v12, v11[0]
	fmla.4s	v2, v6, v11[0]
	ldp	q14, q15, [x2, #96]
	ldur	q20, [x29, #-128]               ; 16-byte Folded Reload
	fmla.4s	v31, v15, v11[0]
	ldp	q8, q17, [x2, #64]
	ldp	q18, q30, [sp, #112]            ; 32-byte Folded Reload
	fmla.4s	v18, v8, v11[0]
	ldp	q25, q3, [sp, #64]              ; 32-byte Folded Reload
	fmla.4s	v25, v17, v11[0]
	fmla.4s	v28, v14, v11[0]
	ldp	s11, s9, [x3, #-4]
	fmla.4s	v4, v0, v11[0]
	str	q4, [sp]                        ; 16-byte Folded Spill
	ldp	q22, q21, [sp, #160]            ; 32-byte Folded Reload
	fmla.4s	v22, v13, v11[0]
	fmla.4s	v30, v12, v11[0]
	ldr	q4, [sp, #48]                   ; 16-byte Folded Reload
	fmla.4s	v4, v6, v11[0]
	fmla.4s	v24, v15, v11[0]
	str	q24, [sp, #32]                  ; 16-byte Folded Spill
	fmla.4s	v21, v8, v11[0]
	ldr	q24, [sp, #144]                 ; 16-byte Folded Reload
	fmla.4s	v24, v17, v11[0]
	fmla.4s	v3, v14, v11[0]
	ldp	s11, s1, [x1, #-4]
	fmla.4s	v19, v0, v11[0]
	ldur	q5, [x29, #-160]                ; 16-byte Folded Reload
	fmla.4s	v5, v13, v11[0]
	ldur	q16, [x29, #-112]               ; 16-byte Folded Reload
	fmla.4s	v16, v12, v11[0]
	ldr	q0, [sp, #96]                   ; 16-byte Folded Reload
	fmla.4s	v0, v6, v11[0]
	fmla.4s	v7, v15, v11[0]
	fmla.4s	v20, v8, v11[0]
	ldur	q6, [x29, #-144]                ; 16-byte Folded Reload
	fmla.4s	v6, v17, v11[0]
	ldur	q17, [x29, #-176]               ; 16-byte Folded Reload
	fmla.4s	v17, v14, v11[0]
	add	x16, x2, x10
	ldp	q8, q29, [x16, #32]
	fmla.4s	v2, v8, v10[0]
	ldp	q11, q12, [x16]
	fmla.4s	v23, v12, v10[0]
	fmla.4s	v27, v11, v10[0]
	fmla.4s	v26, v29, v10[0]
	ldp	q14, q13, [x16, #96]
	fmla.4s	v28, v14, v10[0]
	str	q28, [sp, #16]                  ; 16-byte Folded Spill
	mov.16b	v28, v23
	mov.16b	v23, v26
	mov.16b	v26, v2
	ldp	q15, q2, [x16, #64]
	fmla.4s	v25, v2, v10[0]
	fmla.4s	v18, v15, v10[0]
	fmla.4s	v31, v13, v10[0]
	fmla.4s	v4, v8, v9[0]
	stp	q4, q25, [sp, #48]              ; 32-byte Folded Spill
	ldr	q4, [sp]                        ; 16-byte Folded Reload
	fmla.4s	v30, v12, v9[0]
	stp	q18, q30, [sp, #112]            ; 32-byte Folded Spill
	fmla.4s	v22, v11, v9[0]
	fmla.4s	v4, v29, v9[0]
	fmla.4s	v3, v14, v9[0]
	fmla.4s	v24, v2, v9[0]
	stp	q24, q22, [sp, #144]            ; 32-byte Folded Spill
	ldr	q24, [sp, #32]                  ; 16-byte Folded Reload
	fmla.4s	v21, v15, v9[0]
	str	q21, [sp, #176]                 ; 16-byte Folded Spill
	fmla.4s	v24, v13, v9[0]
	fmla.4s	v0, v8, v1[0]
	stp	q3, q0, [sp, #80]               ; 32-byte Folded Spill
	fmla.4s	v16, v12, v1[0]
	stur	q16, [x29, #-112]               ; 16-byte Folded Spill
	fmla.4s	v5, v11, v1[0]
	fmla.4s	v19, v29, v1[0]
	fmla.4s	v17, v14, v1[0]
	stp	q17, q5, [x29, #-176]           ; 32-byte Folded Spill
	fmla.4s	v6, v2, v1[0]
	stur	q6, [x29, #-144]                ; 16-byte Folded Spill
	mov.16b	v2, v26
	mov.16b	v26, v23
	mov.16b	v23, v28
	ldr	q28, [sp, #16]                  ; 16-byte Folded Reload
	fmla.4s	v20, v15, v1[0]
	stur	q20, [x29, #-128]               ; 16-byte Folded Spill
	fmla.4s	v7, v13, v1[0]
	add	x16, x4, #2
	add	x5, x4, #3
	add	x2, x2, x15
	add	x1, x1, #8
	add	x17, x17, #8
	add	x3, x3, #8
	mov	x4, x16
	cmp	x5, x9
	b.le	LBB0_3
LBB0_4:                                 ; %L119.preheader
	mov.16b	v8, v26
	mov.16b	v15, v2
	mov.16b	v1, v23
	mov.16b	v30, v28
	ldp	q25, q29, [sp, #48]             ; 32-byte Folded Reload
	mov.16b	v28, v4
	ldp	q26, q23, [sp, #112]            ; 32-byte Folded Reload
	ldp	q22, q18, [sp, #80]             ; 32-byte Folded Reload
	ldp	q20, q21, [sp, #144]            ; 32-byte Folded Reload
	ldr	q17, [sp, #176]                 ; 16-byte Folded Reload
	ldur	q16, [x29, #-112]               ; 16-byte Folded Reload
	ldp	q5, q6, [x29, #-176]            ; 32-byte Folded Reload
	ldur	q3, [x29, #-144]                ; 16-byte Folded Reload
	ldr	x15, [x0, #16]
	cmp	x16, x9
	stur	q16, [x29, #-112]               ; 16-byte Folded Spill
	b.le	LBB0_6
; %bb.5:
	mov.16b	v9, v3
	mov.16b	v3, v5
	mov.16b	v5, v6
	mov.16b	v16, v17
	mov.16b	v17, v18
	mov.16b	v18, v19
	mov.16b	v19, v20
	mov.16b	v20, v21
	mov.16b	v21, v22
	mov.16b	v22, v23
	mov.16b	v23, v24
	mov.16b	v24, v25
	mov.16b	v25, v27
	mov.16b	v27, v28
	mov.16b	v28, v29
	mov.16b	v29, v30
	mov.16b	v30, v31
	mov.16b	v31, v1
	mov.16b	v4, v8
	b	LBB0_8
LBB0_6:                                 ; %L134.lr.ph
	sub	x14, x14, #4
	add	x17, x14, x13, lsl #2
	add	x13, x14, x13, lsl #3
	sub	x1, x16, #1
	mul	x12, x12, x1
	add	x11, x11, x12, lsl #2
	add	x11, x11, #64
	mov.16b	v9, v3
	mov.16b	v3, v5
	mov.16b	v5, v6
	mov.16b	v16, v17
	mov.16b	v17, v18
	mov.16b	v18, v19
	mov.16b	v19, v20
	mov.16b	v20, v21
	mov.16b	v21, v22
	mov.16b	v22, v23
	mov.16b	v23, v24
	mov.16b	v24, v25
	mov.16b	v25, v27
	mov.16b	v27, v28
	mov.16b	v28, v29
	mov.16b	v29, v30
	mov.16b	v30, v31
	mov.16b	v31, v1
	mov.16b	v4, v8
LBB0_7:                                 ; %L134
                                        ; =>This Inner Loop Header: Depth=1
	ldp	q1, q0, [x11, #-32]
	ldr	s2, [x14, x16, lsl #2]
	fmla.4s	v15, v1, v2[0]
	mov.16b	v6, v3
	mov.16b	v3, v9
	ldp	q8, q9, [x11, #-64]
	fmla.4s	v31, v9, v2[0]
	fmla.4s	v25, v8, v2[0]
	ldp	q10, q11, [x11]
	ldp	q13, q12, [x11, #32]
	fmla.4s	v4, v0, v2[0]
	fmla.4s	v29, v13, v2[0]
	fmla.4s	v28, v11, v2[0]
	fmla.4s	v26, v10, v2[0]
	fmla.4s	v30, v12, v2[0]
	ldr	s2, [x17, x16, lsl #2]
	fmla.4s	v24, v1, v2[0]
	fmla.4s	v22, v9, v2[0]
	fmla.4s	v20, v8, v2[0]
	fmla.4s	v27, v0, v2[0]
	fmla.4s	v21, v13, v2[0]
	fmla.4s	v19, v11, v2[0]
	fmla.4s	v16, v10, v2[0]
	ldr	s14, [x13, x16, lsl #2]
	fmla.4s	v23, v12, v2[0]
	fmla.4s	v17, v1, v14[0]
	ldur	q1, [x29, #-112]                ; 16-byte Folded Reload
	fmla.4s	v1, v9, v14[0]
	mov.16b	v9, v3
	mov.16b	v3, v6
	fmla.4s	v5, v8, v14[0]
	fmla.4s	v18, v0, v14[0]
	fmla.4s	v3, v13, v14[0]
	fmla.4s	v9, v11, v14[0]
	ldur	q0, [x29, #-128]                ; 16-byte Folded Reload
	fmla.4s	v0, v10, v14[0]
	stp	q0, q1, [x29, #-128]            ; 32-byte Folded Spill
	fmla.4s	v7, v12, v14[0]
	add	x16, x16, #1
	add	x11, x11, x10
	cmp	x16, x9
	b.le	LBB0_7
LBB0_8:                                 ; %L181
	stp	q25, q31, [x8]
	stp	q15, q4, [x8, #32]
	stp	q26, q28, [x8, #64]
	stp	q29, q30, [x8, #96]
	add	x9, x8, x15, lsl #2
	stp	q24, q27, [x9, #32]
	stp	q20, q22, [x9]
	stp	q21, q23, [x9, #96]
	stp	q16, q19, [x9, #64]
	add	x8, x8, x15, lsl #3
	stp	q17, q18, [x8, #32]
	ldp	q0, q1, [x29, #-128]            ; 32-byte Folded Reload
	stp	q5, q1, [x8]
	stp	q3, q7, [x8, #96]
	stp	q0, q9, [x8, #64]
	ldp	x29, x30, [sp, #368]            ; 16-byte Folded Reload
	ldp	x28, x27, [sp, #352]            ; 16-byte Folded Reload
	ldp	d9, d8, [sp, #336]              ; 16-byte Folded Reload
	ldp	d11, d10, [sp, #320]            ; 16-byte Folded Reload
	ldp	d13, d12, [sp, #304]            ; 16-byte Folded Reload
	ldp	d15, d14, [sp, #288]            ; 16-byte Folded Reload
	add	sp, sp, #384
	ret
                                        ; -- End function
.subsections_via_symbols
