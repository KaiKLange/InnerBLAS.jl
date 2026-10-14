	.build_version macos, 14, 0
	.section	__TEXT,__text,regular,pure_instructions
	.globl	_julia_load_chains_5294         ; -- Begin function julia_load_chains_5294
	.p2align	2
_julia_load_chains_5294:                ; @julia_load_chains_5294
; Function Signature: load_chains(Type{SIMD.Vec{8, Float32}}, Array{Float32, 1}, Int64, Base.Val{32}, Base.Val{true})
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
	sub	sp, sp, #1008
	movi.2d	v0, #0000000000000000
	cmp	x1, #1
	b.lt	LBB0_6
; %bb.1:                                ; %L49.preheader
	ldr	x8, [x0, #16]
	movi.2d	v1, #0000000000000000
	stp	q1, q1, [sp, #496]              ; 32-byte Folded Spill
	str	q1, [sp, #480]                  ; 16-byte Folded Spill
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	movi.2d	v6, #0000000000000000
	movi.2d	v7, #0000000000000000
	movi.2d	v16, #0000000000000000
	movi.2d	v17, #0000000000000000
	movi.2d	v18, #0000000000000000
	movi.2d	v19, #0000000000000000
	movi.2d	v20, #0000000000000000
	movi.2d	v22, #0000000000000000
	movi.2d	v21, #0000000000000000
	movi.2d	v23, #0000000000000000
	movi.2d	v24, #0000000000000000
	movi.2d	v25, #0000000000000000
	movi.2d	v26, #0000000000000000
	movi.2d	v27, #0000000000000000
	movi.2d	v28, #0000000000000000
	movi.2d	v30, #0000000000000000
	movi.2d	v29, #0000000000000000
	movi.2d	v31, #0000000000000000
	movi.2d	v8, #0000000000000000
	movi.2d	v9, #0000000000000000
	movi.2d	v10, #0000000000000000
	movi.2d	v11, #0000000000000000
	movi.2d	v12, #0000000000000000
	movi.2d	v13, #0000000000000000
	movi.2d	v14, #0000000000000000
	movi.2d	v15, #0000000000000000
	movi.2d	v2, #0000000000000000
	movi.2d	v3, #0000000000000000
	stp	q3, q1, [sp, #448]              ; 32-byte Folded Spill
	stp	q3, q3, [sp, #416]              ; 32-byte Folded Spill
	stp	q3, q3, [sp, #384]              ; 32-byte Folded Spill
	stp	q3, q3, [sp, #352]              ; 32-byte Folded Spill
	stp	q3, q3, [sp, #320]              ; 32-byte Folded Spill
	stp	q3, q3, [sp, #288]              ; 32-byte Folded Spill
	stp	q3, q3, [sp, #256]              ; 32-byte Folded Spill
	stp	q3, q3, [sp, #224]              ; 32-byte Folded Spill
	stp	q3, q3, [sp, #192]              ; 32-byte Folded Spill
	stp	q3, q3, [sp, #160]              ; 32-byte Folded Spill
	stp	q3, q3, [sp, #128]              ; 32-byte Folded Spill
	stp	q3, q3, [sp, #96]               ; 32-byte Folded Spill
	stp	q3, q3, [sp, #64]               ; 32-byte Folded Spill
	stp	q3, q3, [sp, #32]               ; 32-byte Folded Spill
	stp	q3, q3, [sp]                    ; 32-byte Folded Spill
	cmp	x8, #256
	b.lt	LBB0_7
; %bb.2:                                ; %L49.preheader1
	stp	q1, q1, [sp, #496]              ; 32-byte Folded Spill
	bic	x9, x1, x1, asr #63
	ldr	x10, [x0]
	mov	w11, #1                         ; =0x1
	stp	q1, q1, [sp, #464]              ; 32-byte Folded Spill
	stp	q3, q3, [sp, #432]              ; 32-byte Folded Spill
	stp	q3, q3, [sp, #400]              ; 32-byte Folded Spill
	stp	q3, q3, [sp, #368]              ; 32-byte Folded Spill
	stp	q3, q3, [sp, #336]              ; 32-byte Folded Spill
	stp	q3, q3, [sp, #304]              ; 32-byte Folded Spill
	stp	q3, q3, [sp, #272]              ; 32-byte Folded Spill
	stp	q3, q3, [sp, #240]              ; 32-byte Folded Spill
	stp	q3, q3, [sp, #208]              ; 32-byte Folded Spill
	stp	q3, q3, [sp, #176]              ; 32-byte Folded Spill
	stp	q3, q3, [sp, #144]              ; 32-byte Folded Spill
	stp	q3, q3, [sp, #112]              ; 32-byte Folded Spill
	stp	q3, q3, [sp, #80]               ; 32-byte Folded Spill
	stp	q3, q3, [sp, #48]               ; 32-byte Folded Spill
	stp	q3, q3, [sp, #16]               ; 32-byte Folded Spill
	str	q3, [sp]                        ; 16-byte Folded Spill
LBB0_3:                                 ; %L49
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_4 Depth 2
	stp	q2, q15, [sp, #528]             ; 32-byte Folded Spill
	stp	q14, q13, [sp, #560]            ; 32-byte Folded Spill
	stp	q12, q11, [sp, #592]            ; 32-byte Folded Spill
	stp	q10, q9, [sp, #624]             ; 32-byte Folded Spill
	stp	q8, q31, [sp, #656]             ; 32-byte Folded Spill
	stp	q30, q29, [sp, #688]            ; 32-byte Folded Spill
	stp	q28, q27, [sp, #720]            ; 32-byte Folded Spill
	stp	q26, q25, [sp, #752]            ; 32-byte Folded Spill
	stp	q24, q23, [sp, #784]            ; 32-byte Folded Spill
	str	q22, [sp, #816]                 ; 16-byte Folded Spill
	stp	q21, q20, [x29, #-256]          ; 32-byte Folded Spill
	stp	q19, q18, [x29, #-224]          ; 32-byte Folded Spill
	stp	q17, q16, [x29, #-192]          ; 32-byte Folded Spill
	stp	q7, q6, [x29, #-160]            ; 32-byte Folded Spill
	stp	q5, q4, [x29, #-128]            ; 32-byte Folded Spill
	mov	x12, x10
	mov	w13, #256                       ; =0x100
	mov.16b	v3, v1
	ldp	q5, q4, [sp, #432]              ; 32-byte Folded Reload
	ldp	q7, q6, [sp, #400]              ; 32-byte Folded Reload
	ldp	q17, q16, [sp, #368]            ; 32-byte Folded Reload
	ldp	q19, q18, [sp, #336]            ; 32-byte Folded Reload
	ldp	q21, q20, [sp, #304]            ; 32-byte Folded Reload
	ldp	q23, q22, [sp, #272]            ; 32-byte Folded Reload
	ldp	q25, q24, [sp, #240]            ; 32-byte Folded Reload
	ldp	q27, q26, [sp, #208]            ; 32-byte Folded Reload
	ldp	q29, q28, [sp, #176]            ; 32-byte Folded Reload
	ldp	q31, q30, [sp, #144]            ; 32-byte Folded Reload
	ldp	q9, q8, [sp, #112]              ; 32-byte Folded Reload
	ldp	q11, q10, [sp, #80]             ; 32-byte Folded Reload
	ldp	q13, q12, [sp, #48]             ; 32-byte Folded Reload
	ldp	q15, q14, [sp, #16]             ; 32-byte Folded Reload
	ldr	q2, [sp]                        ; 16-byte Folded Reload
LBB0_4:                                 ; %L185
                                        ;   Parent Loop BB0_3 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	stur	q0, [x29, #-96]                 ; 16-byte Folded Spill
	ldp	q0, q1, [x12]
	add.4s	v2, v1, v2
	add.4s	v15, v0, v15
	ldp	q0, q1, [x12, #32]
	add.4s	v14, v1, v14
	add.4s	v13, v0, v13
	ldp	q0, q1, [x12, #64]
	add.4s	v12, v1, v12
	add.4s	v10, v0, v10
	ldp	q0, q1, [x12, #96]
	add.4s	v11, v1, v11
	add.4s	v9, v0, v9
	ldp	q0, q1, [x12, #128]
	add.4s	v8, v1, v8
	add.4s	v31, v0, v31
	ldp	q0, q1, [x12, #160]
	add.4s	v30, v1, v30
	add.4s	v29, v0, v29
	ldp	q0, q1, [x12, #192]
	add.4s	v28, v1, v28
	add.4s	v27, v0, v27
	ldp	q0, q1, [x12, #224]
	add.4s	v26, v1, v26
	add.4s	v25, v0, v25
	ldp	q0, q1, [x12, #256]
	add.4s	v24, v1, v24
	add.4s	v23, v0, v23
	ldp	q0, q1, [x12, #288]
	add.4s	v22, v1, v22
	add.4s	v21, v0, v21
	ldp	q0, q1, [x12, #320]
	add.4s	v20, v1, v20
	add.4s	v19, v0, v19
	ldp	q0, q1, [x12, #352]
	add.4s	v18, v1, v18
	add.4s	v17, v0, v17
	ldp	q0, q1, [x12, #384]
	add.4s	v16, v1, v16
	add.4s	v7, v0, v7
	ldp	q0, q1, [x12, #416]
	add.4s	v6, v1, v6
	add.4s	v5, v0, v5
	ldp	q0, q1, [x12, #448]
	add.4s	v4, v1, v4
	add.4s	v3, v0, v3
	ldr	q0, [x12, #496]
	ldr	q1, [sp, #464]                  ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #464]                  ; 16-byte Folded Spill
	ldr	q0, [x12, #480]
	ldr	q1, [sp, #528]                  ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #528]                  ; 16-byte Folded Spill
	ldr	q0, [x12, #528]
	ldr	q1, [sp, #544]                  ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #544]                  ; 16-byte Folded Spill
	ldr	q0, [x12, #512]
	ldr	q1, [sp, #560]                  ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #560]                  ; 16-byte Folded Spill
	ldr	q0, [x12, #560]
	ldr	q1, [sp, #576]                  ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #576]                  ; 16-byte Folded Spill
	ldr	q0, [x12, #544]
	ldr	q1, [sp, #592]                  ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #592]                  ; 16-byte Folded Spill
	ldr	q0, [x12, #592]
	ldr	q1, [sp, #608]                  ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #608]                  ; 16-byte Folded Spill
	ldr	q0, [x12, #576]
	ldr	q1, [sp, #624]                  ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #624]                  ; 16-byte Folded Spill
	ldr	q0, [x12, #624]
	ldr	q1, [sp, #640]                  ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #640]                  ; 16-byte Folded Spill
	ldr	q0, [x12, #608]
	ldr	q1, [sp, #656]                  ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #656]                  ; 16-byte Folded Spill
	ldr	q0, [x12, #656]
	ldr	q1, [sp, #672]                  ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #672]                  ; 16-byte Folded Spill
	ldr	q0, [x12, #640]
	ldr	q1, [sp, #704]                  ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #704]                  ; 16-byte Folded Spill
	ldr	q0, [x12, #688]
	ldr	q1, [sp, #688]                  ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #688]                  ; 16-byte Folded Spill
	ldr	q0, [x12, #672]
	ldr	q1, [sp, #720]                  ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #720]                  ; 16-byte Folded Spill
	ldr	q0, [x12, #720]
	ldr	q1, [sp, #736]                  ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #736]                  ; 16-byte Folded Spill
	ldr	q0, [x12, #704]
	ldr	q1, [sp, #752]                  ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #752]                  ; 16-byte Folded Spill
	ldr	q0, [x12, #752]
	ldr	q1, [sp, #768]                  ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #768]                  ; 16-byte Folded Spill
	ldr	q0, [x12, #736]
	ldr	q1, [sp, #784]                  ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #784]                  ; 16-byte Folded Spill
	ldr	q0, [x12, #784]
	ldr	q1, [sp, #800]                  ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #800]                  ; 16-byte Folded Spill
	ldr	q0, [x12, #768]
	ldur	q1, [x29, #-256]                ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	stur	q1, [x29, #-256]                ; 16-byte Folded Spill
	ldr	q0, [x12, #816]
	ldr	q1, [sp, #816]                  ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #816]                  ; 16-byte Folded Spill
	ldr	q0, [x12, #800]
	ldur	q1, [x29, #-240]                ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	stur	q1, [x29, #-240]                ; 16-byte Folded Spill
	ldr	q0, [x12, #848]
	ldur	q1, [x29, #-224]                ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	stur	q1, [x29, #-224]                ; 16-byte Folded Spill
	ldr	q0, [x12, #832]
	ldur	q1, [x29, #-208]                ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	stur	q1, [x29, #-208]                ; 16-byte Folded Spill
	ldr	q0, [x12, #880]
	ldur	q1, [x29, #-192]                ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	stur	q1, [x29, #-192]                ; 16-byte Folded Spill
	ldr	q0, [x12, #864]
	ldur	q1, [x29, #-176]                ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	stur	q1, [x29, #-176]                ; 16-byte Folded Spill
	ldr	q0, [x12, #912]
	ldur	q1, [x29, #-160]                ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	stur	q1, [x29, #-160]                ; 16-byte Folded Spill
	ldr	q0, [x12, #896]
	ldur	q1, [x29, #-144]                ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	stur	q1, [x29, #-144]                ; 16-byte Folded Spill
	ldr	q0, [x12, #944]
	ldur	q1, [x29, #-128]                ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	stur	q1, [x29, #-128]                ; 16-byte Folded Spill
	ldr	q0, [x12, #928]
	ldur	q1, [x29, #-112]                ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	stur	q1, [x29, #-112]                ; 16-byte Folded Spill
	ldr	q0, [x12, #976]
	ldr	q1, [sp, #480]                  ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #480]                  ; 16-byte Folded Spill
	ldr	q0, [x12, #960]
	ldr	q1, [sp, #496]                  ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #496]                  ; 16-byte Folded Spill
	ldr	q0, [x12, #1008]
	ldr	q1, [sp, #512]                  ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #512]                  ; 16-byte Folded Spill
	ldr	q0, [x12, #992]
	ldur	q1, [x29, #-96]                 ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	stur	q1, [x29, #-96]                 ; 16-byte Folded Spill
	ldur	q0, [x29, #-96]                 ; 16-byte Folded Reload
	add	x13, x13, #256
	add	x12, x12, #1024
	cmp	x13, x8
	b.le	LBB0_4
; %bb.5:                                ; %L114.L291_crit_edge
                                        ;   in Loop: Header=BB0_3 Depth=1
	stp	q2, q15, [sp]                   ; 32-byte Folded Spill
	stp	q14, q13, [sp, #32]             ; 32-byte Folded Spill
	stp	q12, q11, [sp, #64]             ; 32-byte Folded Spill
	stp	q10, q9, [sp, #96]              ; 32-byte Folded Spill
	stp	q8, q31, [sp, #128]             ; 32-byte Folded Spill
	stp	q30, q29, [sp, #160]            ; 32-byte Folded Spill
	stp	q28, q27, [sp, #192]            ; 32-byte Folded Spill
	stp	q26, q25, [sp, #224]            ; 32-byte Folded Spill
	stp	q24, q23, [sp, #256]            ; 32-byte Folded Spill
	stp	q22, q21, [sp, #288]            ; 32-byte Folded Spill
	stp	q20, q19, [sp, #320]            ; 32-byte Folded Spill
	stp	q18, q17, [sp, #352]            ; 32-byte Folded Spill
	stp	q16, q7, [sp, #384]             ; 32-byte Folded Spill
	stp	q6, q5, [sp, #416]              ; 32-byte Folded Spill
	str	q4, [sp, #448]                  ; 16-byte Folded Spill
	mov.16b	v1, v3
	ldp	q2, q15, [sp, #528]             ; 32-byte Folded Reload
	ldp	q14, q13, [sp, #560]            ; 32-byte Folded Reload
	ldp	q12, q11, [sp, #592]            ; 32-byte Folded Reload
	ldp	q10, q9, [sp, #624]             ; 32-byte Folded Reload
	ldp	q8, q31, [sp, #656]             ; 32-byte Folded Reload
	ldp	q30, q29, [sp, #688]            ; 32-byte Folded Reload
	ldp	q28, q27, [sp, #720]            ; 32-byte Folded Reload
	ldp	q26, q25, [sp, #752]            ; 32-byte Folded Reload
	ldp	q24, q23, [sp, #784]            ; 32-byte Folded Reload
	ldr	q22, [sp, #816]                 ; 16-byte Folded Reload
	ldp	q21, q20, [x29, #-256]          ; 32-byte Folded Reload
	ldp	q19, q18, [x29, #-224]          ; 32-byte Folded Reload
	ldp	q17, q16, [x29, #-192]          ; 32-byte Folded Reload
	ldp	q7, q6, [x29, #-160]            ; 32-byte Folded Reload
	ldp	q5, q4, [x29, #-128]            ; 32-byte Folded Reload
	add	x12, x11, #1
	cmp	x11, x9
	mov	x11, x12
	b.ne	LBB0_3
	b	LBB0_7
LBB0_6:
	movi.2d	v1, #0000000000000000
	stp	q1, q1, [sp, #496]              ; 32-byte Folded Spill
	str	q1, [sp, #480]                  ; 16-byte Folded Spill
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	movi.2d	v6, #0000000000000000
	movi.2d	v7, #0000000000000000
	movi.2d	v16, #0000000000000000
	movi.2d	v17, #0000000000000000
	movi.2d	v18, #0000000000000000
	movi.2d	v19, #0000000000000000
	movi.2d	v20, #0000000000000000
	movi.2d	v22, #0000000000000000
	movi.2d	v21, #0000000000000000
	movi.2d	v23, #0000000000000000
	movi.2d	v24, #0000000000000000
	movi.2d	v25, #0000000000000000
	movi.2d	v26, #0000000000000000
	movi.2d	v27, #0000000000000000
	movi.2d	v28, #0000000000000000
	movi.2d	v30, #0000000000000000
	movi.2d	v29, #0000000000000000
	movi.2d	v31, #0000000000000000
	movi.2d	v8, #0000000000000000
	movi.2d	v9, #0000000000000000
	movi.2d	v10, #0000000000000000
	movi.2d	v11, #0000000000000000
	movi.2d	v12, #0000000000000000
	movi.2d	v13, #0000000000000000
	movi.2d	v14, #0000000000000000
	movi.2d	v15, #0000000000000000
	movi.2d	v2, #0000000000000000
	movi.2d	v3, #0000000000000000
	stp	q3, q1, [sp, #448]              ; 32-byte Folded Spill
	stp	q3, q3, [sp, #416]              ; 32-byte Folded Spill
	stp	q3, q3, [sp, #384]              ; 32-byte Folded Spill
	stp	q3, q3, [sp, #352]              ; 32-byte Folded Spill
	stp	q3, q3, [sp, #320]              ; 32-byte Folded Spill
	stp	q3, q3, [sp, #288]              ; 32-byte Folded Spill
	stp	q3, q3, [sp, #256]              ; 32-byte Folded Spill
	stp	q3, q3, [sp, #224]              ; 32-byte Folded Spill
	stp	q3, q3, [sp, #192]              ; 32-byte Folded Spill
	stp	q3, q3, [sp, #160]              ; 32-byte Folded Spill
	stp	q3, q3, [sp, #128]              ; 32-byte Folded Spill
	stp	q3, q3, [sp, #96]               ; 32-byte Folded Spill
	stp	q3, q3, [sp, #64]               ; 32-byte Folded Spill
	stp	q3, q3, [sp, #32]               ; 32-byte Folded Spill
	stp	q3, q3, [sp]                    ; 32-byte Folded Spill
LBB0_7:                                 ; %L301
	ldr	q3, [sp, #496]                  ; 16-byte Folded Reload
	add.4s	v0, v3, v0
	stur	q0, [x29, #-112]                ; 16-byte Folded Spill
	ldr	q0, [sp, #512]                  ; 16-byte Folded Reload
	ldr	q3, [sp, #480]                  ; 16-byte Folded Reload
	add.4s	v0, v3, v0
	stur	q0, [x29, #-96]                 ; 16-byte Folded Spill
	add.4s	v0, v4, v6
	ldp	q3, q4, [x29, #-112]            ; 32-byte Folded Reload
	add.4s	v3, v3, v0
	add.4s	v0, v5, v7
	add.4s	v4, v4, v0
	add.4s	v5, v16, v18
	add.4s	v0, v17, v19
	add.4s	v0, v0, v22
	add.4s	v4, v4, v0
	add.4s	v0, v5, v20
	add.4s	v5, v3, v0
	add.4s	v3, v23, v25
	add.4s	v0, v21, v24
	add.4s	v6, v0, v26
	add.4s	v0, v3, v27
	add.4s	v0, v0, v30
	add.4s	v3, v4, v0
	add.4s	v0, v6, v28
	add.4s	v4, v5, v0
	add.4s	v5, v31, v9
	add.4s	v0, v29, v8
	add.4s	v6, v0, v10
	add.4s	v0, v5, v11
	add.4s	v5, v0, v13
	add.4s	v0, v6, v12
	add.4s	v0, v0, v14
	add.4s	v4, v4, v0
	add.4s	v0, v5, v15
	add.4s	v0, v3, v0
	add.4s	v2, v2, v1
	ldp	q3, q1, [sp, #448]              ; 32-byte Folded Reload
	add.4s	v1, v1, v3
	ldp	q5, q3, [sp, #416]              ; 32-byte Folded Reload
	add.4s	v1, v1, v5
	add.4s	v2, v2, v3
	ldp	q3, q5, [sp, #384]              ; 32-byte Folded Reload
	add.4s	v2, v2, v5
	add.4s	v1, v1, v3
	ldp	q5, q3, [sp, #352]              ; 32-byte Folded Reload
	add.4s	v1, v1, v5
	add.4s	v2, v2, v3
	ldp	q3, q5, [sp, #320]              ; 32-byte Folded Reload
	add.4s	v2, v2, v5
	add.4s	v2, v4, v2
	add.4s	v1, v1, v3
	add.4s	v0, v0, v1
	ldr	q1, [sp, #304]                  ; 16-byte Folded Reload
	ldp	q4, q3, [sp, #272]              ; 32-byte Folded Reload
	add.4s	v1, v1, v4
	ldr	q4, [sp, #256]                  ; 16-byte Folded Reload
	add.4s	v3, v3, v4
	ldp	q5, q4, [sp, #224]              ; 32-byte Folded Reload
	add.4s	v3, v3, v5
	add.4s	v1, v1, v4
	ldp	q4, q5, [sp, #192]              ; 32-byte Folded Reload
	add.4s	v1, v1, v5
	add.4s	v3, v3, v4
	ldp	q5, q4, [sp, #160]              ; 32-byte Folded Reload
	add.4s	v3, v3, v5
	add.4s	v1, v1, v4
	ldp	q4, q5, [sp, #128]              ; 32-byte Folded Reload
	add.4s	v1, v1, v5
	add.4s	v3, v3, v4
	ldr	q4, [sp, #80]                   ; 16-byte Folded Reload
	add.4s	v3, v3, v4
	add.4s	v0, v0, v3
	ldr	q3, [sp, #112]                  ; 16-byte Folded Reload
	add.4s	v1, v1, v3
	add.4s	v1, v2, v1
	ldp	q4, q2, [sp, #48]               ; 32-byte Folded Reload
	ldr	q3, [sp, #32]                   ; 16-byte Folded Reload
	add.4s	v2, v2, v3
	ldr	q3, [sp, #96]                   ; 16-byte Folded Reload
	add.4s	v3, v3, v4
	ldr	q4, [sp, #16]                   ; 16-byte Folded Reload
	add.4s	v3, v3, v4
	add.4s	v1, v1, v3
	ldr	q3, [sp]                        ; 16-byte Folded Reload
	add.4s	v2, v2, v3
	add.4s	v0, v0, v2
	add.4s	v0, v1, v0
	addv.4s	s0, v0
	fmov	w0, s0
	add	sp, sp, #1008
	ldp	x29, x30, [sp, #80]             ; 16-byte Folded Reload
	ldp	x28, x27, [sp, #64]             ; 16-byte Folded Reload
	ldp	d9, d8, [sp, #48]               ; 16-byte Folded Reload
	ldp	d11, d10, [sp, #32]             ; 16-byte Folded Reload
	ldp	d13, d12, [sp, #16]             ; 16-byte Folded Reload
	ldp	d15, d14, [sp], #96             ; 16-byte Folded Reload
	ret
                                        ; -- End function
.subsections_via_symbols
