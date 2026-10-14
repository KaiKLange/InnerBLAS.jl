	.build_version macos, 14, 0
	.section	__TEXT,__text,regular,pure_instructions
	.globl	_julia_load_chains_6992         ; -- Begin function julia_load_chains_6992
	.p2align	2
_julia_load_chains_6992:                ; @julia_load_chains_6992
; Function Signature: load_chains(Type{SIMD.Vec{16, Float32}}, Array{Float32, 1}, Int64, Base.Val{8}, Base.Val{true})
; %bb.0:                                ; %top
	;DEBUG_VALUE: load_chains:x <- [$x0+0]
	;DEBUG_VALUE: load_chains:x <- [$x0+0]
	;DEBUG_VALUE: load_chains:reps <- $x1
	;DEBUG_VALUE: load_chains:reps <- $x1
	stp	d15, d14, [sp, #-96]!           ; 16-byte Folded Spill
	stp	d13, d12, [sp, #16]             ; 16-byte Folded Spill
	stp	d11, d10, [sp, #32]             ; 16-byte Folded Spill
	stp	d9, d8, [sp, #48]               ; 16-byte Folded Spill
	stp	x28, x27, [sp, #64]             ; 16-byte Folded Spill
	stp	x29, x30, [sp, #80]             ; 16-byte Folded Spill
	add	x29, sp, #80
	sub	sp, sp, #432
	cmp	x1, #1
	b.lt	LBB0_3
; %bb.1:                                ; %L25.preheader
	ldr	x8, [x0, #16]
	movi.2d	v1, #0000000000000000
	movi.2d	v3, #0000000000000000
	movi.2d	v2, #0000000000000000
	cmp	x8, #128
	b.ge	LBB0_4
; %bb.2:
	stp	q2, q2, [x29, #-144]            ; 32-byte Folded Spill
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	movi.2d	v6, #0000000000000000
	movi.2d	v0, #0000000000000000
	stp	q2, q2, [x29, #-176]            ; 32-byte Folded Spill
	stp	q2, q2, [x29, #-208]            ; 32-byte Folded Spill
	stur	q2, [x29, #-224]                ; 16-byte Folded Spill
	str	q2, [sp, #240]                  ; 16-byte Folded Spill
	stur	q2, [x29, #-240]                ; 16-byte Folded Spill
	stp	q2, q2, [sp, #208]              ; 32-byte Folded Spill
	str	q2, [sp, #256]                  ; 16-byte Folded Spill
	stp	q2, q2, [sp, #176]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #144]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #112]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #80]               ; 32-byte Folded Spill
	stp	q2, q2, [sp, #32]               ; 32-byte Folded Spill
	str	q2, [sp, #64]                   ; 16-byte Folded Spill
	stp	q2, q2, [sp]                    ; 32-byte Folded Spill
	stur	q2, [x29, #-112]                ; 16-byte Folded Spill
	b	LBB0_8
LBB0_3:
	movi.2d	v1, #0000000000000000
	movi.2d	v3, #0000000000000000
	movi.2d	v2, #0000000000000000
	stp	q2, q2, [x29, #-144]            ; 32-byte Folded Spill
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	movi.2d	v6, #0000000000000000
	movi.2d	v0, #0000000000000000
	stp	q2, q2, [x29, #-176]            ; 32-byte Folded Spill
	stp	q2, q2, [x29, #-208]            ; 32-byte Folded Spill
	stur	q2, [x29, #-224]                ; 16-byte Folded Spill
	str	q2, [sp, #240]                  ; 16-byte Folded Spill
	stur	q2, [x29, #-240]                ; 16-byte Folded Spill
	stp	q2, q2, [sp, #208]              ; 32-byte Folded Spill
	str	q2, [sp, #256]                  ; 16-byte Folded Spill
	stp	q2, q2, [sp, #176]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #144]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #112]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #80]               ; 32-byte Folded Spill
	stp	q2, q2, [sp, #32]               ; 32-byte Folded Spill
	str	q2, [sp, #64]                   ; 16-byte Folded Spill
	stp	q2, q2, [sp]                    ; 32-byte Folded Spill
	stur	q2, [x29, #-112]                ; 16-byte Folded Spill
	b	LBB0_8
LBB0_4:                                 ; %L25.preheader1
	stp	q2, q2, [x29, #-144]            ; 32-byte Folded Spill
	bic	x9, x1, x1, asr #63
	ldr	x10, [x0]
	add	x10, x10, #256
	movi.2d	v4, #0000000000000000
	mov	w11, #1                         ; =0x1
	movi.2d	v5, #0000000000000000
	movi.2d	v6, #0000000000000000
	movi.2d	v0, #0000000000000000
	stp	q2, q2, [x29, #-176]            ; 32-byte Folded Spill
	stp	q2, q2, [x29, #-208]            ; 32-byte Folded Spill
	stur	q2, [x29, #-224]                ; 16-byte Folded Spill
	str	q2, [sp, #240]                  ; 16-byte Folded Spill
	stur	q2, [x29, #-240]                ; 16-byte Folded Spill
	stp	q2, q2, [sp, #208]              ; 32-byte Folded Spill
	str	q2, [sp, #256]                  ; 16-byte Folded Spill
	stp	q2, q2, [sp, #176]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #144]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #112]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #80]               ; 32-byte Folded Spill
	stp	q2, q2, [sp, #32]               ; 32-byte Folded Spill
	str	q2, [sp, #64]                   ; 16-byte Folded Spill
	stp	q2, q2, [sp]                    ; 32-byte Folded Spill
	stur	q2, [x29, #-112]                ; 16-byte Folded Spill
LBB0_5:                                 ; %L25
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_6 Depth 2
	stur	q1, [x29, #-96]                 ; 16-byte Folded Spill
	mov	x12, x10
	mov	w13, #128                       ; =0x80
	mov.16b	v1, v3
	mov.16b	v7, v4
	mov.16b	v4, v5
	mov.16b	v5, v6
	ldp	q6, q3, [x29, #-144]            ; 32-byte Folded Reload
	ldp	q18, q16, [x29, #-176]          ; 32-byte Folded Reload
	mov.16b	v17, v0
	ldp	q20, q19, [x29, #-208]          ; 32-byte Folded Reload
	ldp	q22, q21, [x29, #-240]          ; 32-byte Folded Reload
	ldp	q24, q23, [sp, #240]            ; 32-byte Folded Reload
	ldp	q26, q25, [sp, #208]            ; 32-byte Folded Reload
	ldp	q28, q27, [sp, #176]            ; 32-byte Folded Reload
	ldp	q30, q29, [sp, #144]            ; 32-byte Folded Reload
	ldp	q8, q31, [sp, #112]             ; 32-byte Folded Reload
	ldp	q10, q9, [sp, #80]              ; 32-byte Folded Reload
	ldp	q12, q11, [sp, #48]             ; 32-byte Folded Reload
	ldp	q14, q13, [sp, #16]             ; 32-byte Folded Reload
	ldr	q15, [sp]                       ; 16-byte Folded Reload
	ldur	q2, [x29, #-112]                ; 16-byte Folded Reload
LBB0_6:                                 ; %L65
                                        ;   Parent Loop BB0_5 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	ldur	q0, [x12, #-240]
	add.4s	v14, v0, v14
	ldur	q0, [x12, #-256]
	add.4s	v11, v0, v11
	ldur	q0, [x12, #-224]
	add.4s	v15, v0, v15
	ldur	q0, [x12, #-208]
	add.4s	v2, v0, v2
	stur	q2, [x29, #-112]                ; 16-byte Folded Spill
	ldp	q0, q2, [x12, #-192]
	add.4s	v8, v2, v8
	add.4s	v9, v0, v9
	ldp	q2, q0, [x12, #-160]
	add.4s	v13, v2, v13
	add.4s	v12, v0, v12
	ldp	q0, q2, [x12, #-128]
	add.4s	v30, v2, v30
	add.4s	v29, v0, v29
	ldp	q2, q0, [x12, #-96]
	add.4s	v31, v2, v31
	add.4s	v10, v0, v10
	ldp	q0, q2, [x12, #-64]
	add.4s	v26, v2, v26
	add.4s	v23, v0, v23
	ldp	q2, q0, [x12, #-32]
	add.4s	v27, v2, v27
	add.4s	v28, v0, v28
	ldp	q0, q2, [x12]
	add.4s	v24, v2, v24
	add.4s	v21, v0, v21
	ldp	q2, q0, [x12, #32]
	add.4s	v22, v2, v22
	add.4s	v25, v0, v25
	ldp	q0, q2, [x12, #64]
	add.4s	v19, v2, v19
	add.4s	v16, v0, v16
	ldp	q2, q0, [x12, #96]
	add.4s	v18, v2, v18
	add.4s	v20, v0, v20
	ldp	q0, q2, [x12, #128]
	add.4s	v5, v2, v5
	add.4s	v4, v0, v4
	ldp	q2, q0, [x12, #160]
	add.4s	v6, v2, v6
	add.4s	v17, v0, v17
	ldp	q0, q2, [x12, #192]
	add.4s	v1, v2, v1
	mov.16b	v2, v15
	mov.16b	v15, v14
	mov.16b	v14, v13
	mov.16b	v13, v12
	mov.16b	v12, v11
	mov.16b	v11, v10
	mov.16b	v10, v9
	mov.16b	v9, v8
	mov.16b	v8, v31
	mov.16b	v31, v30
	mov.16b	v30, v29
	mov.16b	v29, v28
	mov.16b	v28, v27
	mov.16b	v27, v26
	mov.16b	v26, v25
	mov.16b	v25, v24
	mov.16b	v24, v23
	mov.16b	v23, v22
	mov.16b	v22, v21
	mov.16b	v21, v20
	mov.16b	v20, v19
	mov.16b	v19, v18
	mov.16b	v18, v17
	mov.16b	v17, v16
	mov.16b	v16, v6
	mov.16b	v6, v5
	mov.16b	v5, v4
	mov.16b	v4, v7
	mov.16b	v7, v3
	mov.16b	v3, v1
	ldur	q1, [x29, #-96]                 ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	stur	q1, [x29, #-96]                 ; 16-byte Folded Spill
	mov.16b	v1, v3
	mov.16b	v3, v7
	mov.16b	v7, v4
	mov.16b	v4, v5
	mov.16b	v5, v6
	mov.16b	v6, v16
	mov.16b	v16, v17
	mov.16b	v17, v18
	mov.16b	v18, v19
	mov.16b	v19, v20
	mov.16b	v20, v21
	mov.16b	v21, v22
	mov.16b	v22, v23
	mov.16b	v23, v24
	mov.16b	v24, v25
	mov.16b	v25, v26
	mov.16b	v26, v27
	mov.16b	v27, v28
	mov.16b	v28, v29
	mov.16b	v29, v30
	mov.16b	v30, v31
	mov.16b	v31, v8
	mov.16b	v8, v9
	mov.16b	v9, v10
	mov.16b	v10, v11
	mov.16b	v11, v12
	mov.16b	v12, v13
	mov.16b	v13, v14
	mov.16b	v14, v15
	mov.16b	v15, v2
	ldur	q2, [x29, #-112]                ; 16-byte Folded Reload
	ldr	q0, [x12, #224]
	add.4s	v3, v0, v3
	ldr	q0, [x12, #240]
	add.4s	v7, v0, v7
	add	x13, x13, #128
	add	x12, x12, #512
	cmp	x13, x8
	b.le	LBB0_6
; %bb.7:                                ; %L42.L99_crit_edge
                                        ;   in Loop: Header=BB0_5 Depth=1
	stp	q15, q14, [sp]                  ; 32-byte Folded Spill
	stp	q13, q12, [sp, #32]             ; 32-byte Folded Spill
	stp	q11, q10, [sp, #64]             ; 32-byte Folded Spill
	stp	q9, q8, [sp, #96]               ; 32-byte Folded Spill
	stp	q31, q30, [sp, #128]            ; 32-byte Folded Spill
	stp	q29, q28, [sp, #160]            ; 32-byte Folded Spill
	stp	q27, q26, [sp, #192]            ; 32-byte Folded Spill
	stp	q25, q24, [sp, #224]            ; 32-byte Folded Spill
	str	q23, [sp, #256]                 ; 16-byte Folded Spill
	stp	q22, q21, [x29, #-240]          ; 32-byte Folded Spill
	stp	q20, q19, [x29, #-208]          ; 32-byte Folded Spill
	stp	q18, q16, [x29, #-176]          ; 32-byte Folded Spill
	mov.16b	v0, v17
	stp	q6, q3, [x29, #-144]            ; 32-byte Folded Spill
	mov.16b	v6, v5
	mov.16b	v5, v4
	mov.16b	v4, v7
	mov.16b	v3, v1
	ldur	q1, [x29, #-96]                 ; 16-byte Folded Reload
	add	x12, x11, #1
	cmp	x11, x9
	mov	x11, x12
	b.ne	LBB0_5
LBB0_8:                                 ; %L109
	add.4s	v6, v6, v3
	add.4s	v16, v0, v4
	add.4s	v3, v5, v1
	ldp	q1, q0, [x29, #-144]            ; 32-byte Folded Reload
	add.4s	v2, v1, v0
	ldur	q0, [x29, #-192]                ; 16-byte Folded Reload
	ldr	q1, [sp, #240]                  ; 16-byte Folded Reload
	add.4s	v4, v0, v1
	add.4s	v0, v6, v4
	ldp	q5, q1, [x29, #-224]            ; 32-byte Folded Reload
	ldr	q4, [sp, #224]                  ; 16-byte Folded Reload
	add.4s	v4, v1, v4
	add.4s	v1, v16, v4
	ldur	q4, [x29, #-160]                ; 16-byte Folded Reload
	add.4s	v4, v4, v5
	add.4s	v3, v3, v4
	ldur	q4, [x29, #-176]                ; 16-byte Folded Reload
	ldur	q5, [x29, #-240]                ; 16-byte Folded Reload
	add.4s	v4, v4, v5
	add.4s	v2, v2, v4
	ldr	q4, [sp, #208]                  ; 16-byte Folded Reload
	ldp	q5, q7, [sp, #144]              ; 32-byte Folded Reload
	add.4s	v4, v4, v5
	ldr	q5, [sp, #176]                  ; 16-byte Folded Reload
	ldr	q6, [sp, #80]                   ; 16-byte Folded Reload
	add.4s	v5, v5, v6
	ldr	q6, [sp, #256]                  ; 16-byte Folded Reload
	add.4s	v6, v6, v7
	ldr	q7, [sp, #192]                  ; 16-byte Folded Reload
	ldr	q16, [sp, #128]                 ; 16-byte Folded Reload
	add.4s	v7, v7, v16
	ldr	q16, [sp, #32]                  ; 16-byte Folded Reload
	add.4s	v7, v7, v16
	add.4s	v2, v2, v7
	ldr	q7, [sp, #96]                   ; 16-byte Folded Reload
	add.4s	v6, v6, v7
	add.4s	v3, v3, v6
	ldr	q6, [sp, #48]                   ; 16-byte Folded Reload
	add.4s	v5, v5, v6
	add.4s	v1, v1, v5
	ldr	q5, [sp, #112]                  ; 16-byte Folded Reload
	add.4s	v4, v4, v5
	add.4s	v0, v0, v4
	ldr	q4, [sp, #16]                   ; 16-byte Folded Reload
	add.4s	v0, v0, v4
	ldur	q4, [x29, #-112]                ; 16-byte Folded Reload
	add.4s	v1, v1, v4
	ldr	q4, [sp, #64]                   ; 16-byte Folded Reload
	add.4s	v3, v3, v4
	ldr	q4, [sp]                        ; 16-byte Folded Reload
	add.4s	v2, v2, v4
	add.4s	v2, v3, v2
	add.4s	v0, v0, v1
	add.4s	v0, v2, v0
	addv.4s	s0, v0
	fmov	w0, s0
	add	sp, sp, #432
	ldp	x29, x30, [sp, #80]             ; 16-byte Folded Reload
	ldp	x28, x27, [sp, #64]             ; 16-byte Folded Reload
	ldp	d9, d8, [sp, #48]               ; 16-byte Folded Reload
	ldp	d11, d10, [sp, #32]             ; 16-byte Folded Reload
	ldp	d13, d12, [sp, #16]             ; 16-byte Folded Reload
	ldp	d15, d14, [sp], #96             ; 16-byte Folded Reload
	ret
                                        ; -- End function
.subsections_via_symbols
