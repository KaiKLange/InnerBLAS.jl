	.build_version macos, 14, 0
	.section	__TEXT,__text,regular,pure_instructions
	.globl	_julia_load_chains_9509         ; -- Begin function julia_load_chains_9509
	.p2align	2
_julia_load_chains_9509:                ; @julia_load_chains_9509
; Function Signature: load_chains(Type{SIMD.Vec{8, Float64}}, Array{Float64, 1}, Int64, Base.Val{16}, Base.Val{false})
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
	sub	sp, sp, #896
	cmp	x1, #1
	b.lt	LBB0_3
; %bb.1:                                ; %L33.preheader
	ldr	x8, [x0, #16]
	movi.2d	v0, #0000000000000000
	cmp	x8, #128
	b.ge	LBB0_4
; %bb.2:
	stp	q0, q0, [x29, #-128]            ; 32-byte Folded Spill
	stp	q0, q0, [sp, #304]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #272]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #240]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #208]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #176]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #144]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #112]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #80]               ; 32-byte Folded Spill
	stp	q0, q0, [sp, #48]               ; 32-byte Folded Spill
	stur	q0, [x29, #-144]                ; 16-byte Folded Spill
	str	q0, [sp, #32]                   ; 16-byte Folded Spill
	stp	q0, q0, [x29, #-176]            ; 32-byte Folded Spill
	stp	q0, q0, [x29, #-208]            ; 32-byte Folded Spill
	stp	q0, q0, [x29, #-240]            ; 32-byte Folded Spill
	stur	q0, [x29, #-256]                ; 16-byte Folded Spill
	stp	q0, q0, [sp, #688]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #656]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #624]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #592]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #560]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #528]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #496]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #464]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #432]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #400]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #368]              ; 32-byte Folded Spill
	str	q0, [sp, #352]                  ; 16-byte Folded Spill
	movi.2d	v30, #0000000000000000
	movi.2d	v31, #0000000000000000
	movi.2d	v8, #0000000000000000
	movi.2d	v9, #0000000000000000
	movi.2d	v10, #0000000000000000
	movi.2d	v11, #0000000000000000
	movi.2d	v1, #0000000000000000
	stp	q1, q1, [sp]                    ; 32-byte Folded Spill
	movi.2d	v13, #0000000000000000
	movi.2d	v14, #0000000000000000
	movi.2d	v15, #0000000000000000
	b	LBB0_8
LBB0_3:
	movi.2d	v0, #0000000000000000
	stp	q0, q0, [x29, #-128]            ; 32-byte Folded Spill
	stp	q0, q0, [sp, #304]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #272]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #240]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #208]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #176]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #144]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #112]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #80]               ; 32-byte Folded Spill
	stp	q0, q0, [sp, #48]               ; 32-byte Folded Spill
	stur	q0, [x29, #-144]                ; 16-byte Folded Spill
	str	q0, [sp, #32]                   ; 16-byte Folded Spill
	stp	q0, q0, [x29, #-176]            ; 32-byte Folded Spill
	stp	q0, q0, [x29, #-208]            ; 32-byte Folded Spill
	stp	q0, q0, [x29, #-240]            ; 32-byte Folded Spill
	stur	q0, [x29, #-256]                ; 16-byte Folded Spill
	stp	q0, q0, [sp, #688]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #656]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #624]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #592]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #560]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #528]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #496]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #464]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #432]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #400]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #368]              ; 32-byte Folded Spill
	str	q0, [sp, #352]                  ; 16-byte Folded Spill
	movi.2d	v30, #0000000000000000
	movi.2d	v31, #0000000000000000
	movi.2d	v8, #0000000000000000
	movi.2d	v9, #0000000000000000
	movi.2d	v10, #0000000000000000
	movi.2d	v11, #0000000000000000
	movi.2d	v1, #0000000000000000
	stp	q1, q1, [sp]                    ; 32-byte Folded Spill
	movi.2d	v13, #0000000000000000
	movi.2d	v14, #0000000000000000
	movi.2d	v15, #0000000000000000
	b	LBB0_8
LBB0_4:                                 ; %L33.preheader1
	stp	q0, q0, [x29, #-128]            ; 32-byte Folded Spill
	stp	q0, q0, [sp, #304]              ; 32-byte Folded Spill
	bic	x9, x1, x1, asr #63
	ldr	x10, [x0]
	mov	w11, #1                         ; =0x1
	stp	q0, q0, [sp, #272]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #240]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #208]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #176]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #144]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #112]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #80]               ; 32-byte Folded Spill
	stp	q0, q0, [sp, #48]               ; 32-byte Folded Spill
	stur	q0, [x29, #-144]                ; 16-byte Folded Spill
	str	q0, [sp, #32]                   ; 16-byte Folded Spill
	stp	q0, q0, [x29, #-176]            ; 32-byte Folded Spill
	stp	q0, q0, [x29, #-208]            ; 32-byte Folded Spill
	stp	q0, q0, [x29, #-240]            ; 32-byte Folded Spill
	stur	q0, [x29, #-256]                ; 16-byte Folded Spill
	stp	q0, q0, [sp, #688]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #656]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #624]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #592]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #560]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #528]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #496]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #464]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #432]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #400]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #368]              ; 32-byte Folded Spill
	str	q0, [sp, #352]                  ; 16-byte Folded Spill
	movi.2d	v30, #0000000000000000
	movi.2d	v31, #0000000000000000
	movi.2d	v8, #0000000000000000
	movi.2d	v9, #0000000000000000
	movi.2d	v10, #0000000000000000
	movi.2d	v11, #0000000000000000
	movi.2d	v1, #0000000000000000
	stp	q1, q1, [sp]                    ; 32-byte Folded Spill
	movi.2d	v13, #0000000000000000
	movi.2d	v14, #0000000000000000
	movi.2d	v15, #0000000000000000
LBB0_5:                                 ; %L33
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_6 Depth 2
	stur	q31, [x29, #-96]                ; 16-byte Folded Spill
	mov	x12, x10
	mov	w13, #128                       ; =0x80
	ldp	q4, q5, [sp, #304]              ; 32-byte Folded Reload
	ldp	q6, q7, [sp, #272]              ; 32-byte Folded Reload
	ldp	q16, q17, [sp, #240]            ; 32-byte Folded Reload
	ldp	q18, q19, [sp, #208]            ; 32-byte Folded Reload
	ldp	q20, q21, [sp, #176]            ; 32-byte Folded Reload
	ldp	q22, q23, [sp, #144]            ; 32-byte Folded Reload
	ldp	q24, q25, [sp, #112]            ; 32-byte Folded Reload
	ldp	q26, q27, [sp, #80]             ; 32-byte Folded Reload
	ldp	q28, q29, [sp, #48]             ; 32-byte Folded Reload
	mov.16b	v31, v8
	mov.16b	v8, v9
	mov.16b	v9, v10
	mov.16b	v10, v11
	ldp	q11, q12, [sp, #16]             ; 32-byte Folded Reload
	mov.16b	v1, v13
	mov.16b	v13, v14
	mov.16b	v14, v15
	ldr	q15, [sp]                       ; 16-byte Folded Reload
	mov.16b	v2, v0
LBB0_6:                                 ; %L105
                                        ;   Parent Loop BB0_5 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	ldp	q0, q3, [x12]
	fadd.2d	v14, v14, v3
	fadd.2d	v13, v13, v0
	ldp	q3, q0, [x12, #32]
	fadd.2d	v15, v15, v3
	fadd.2d	v3, v2, v0
	ldp	q0, q2, [x12, #64]
	fadd.2d	v10, v10, v2
	fadd.2d	v9, v9, v0
	ldp	q2, q0, [x12, #96]
	fadd.2d	v11, v11, v2
	fadd.2d	v1, v1, v0
	ldr	q0, [x12, #144]
	mov.16b	v2, v15
	mov.16b	v15, v14
	mov.16b	v14, v13
	mov.16b	v13, v1
	mov.16b	v1, v11
	mov.16b	v11, v10
	mov.16b	v10, v9
	mov.16b	v9, v8
	mov.16b	v8, v31
	ldur	q31, [x29, #-96]                ; 16-byte Folded Reload
	fadd.2d	v31, v31, v0
	stur	q31, [x29, #-96]                ; 16-byte Folded Spill
	mov.16b	v31, v8
	mov.16b	v8, v9
	mov.16b	v9, v10
	mov.16b	v10, v11
	mov.16b	v11, v1
	mov.16b	v1, v13
	mov.16b	v13, v14
	mov.16b	v14, v15
	mov.16b	v15, v2
	mov.16b	v2, v3
	ldr	q0, [x12, #128]
	fadd.2d	v30, v30, v0
	str	q30, [sp, #336]                 ; 16-byte Folded Spill
	ldr	q0, [x12, #160]
	fadd.2d	v31, v31, v0
	ldr	q0, [x12, #176]
	fadd.2d	v8, v8, v0
	ldr	q0, [x12, #208]
	ldr	q30, [sp, #384]                 ; 16-byte Folded Reload
	fadd.2d	v30, v30, v0
	str	q30, [sp, #384]                 ; 16-byte Folded Spill
	ldr	q0, [x12, #192]
	ldr	q30, [sp, #400]                 ; 16-byte Folded Reload
	fadd.2d	v30, v30, v0
	str	q30, [sp, #400]                 ; 16-byte Folded Spill
	ldr	q0, [x12, #224]
	ldr	q30, [sp, #368]                 ; 16-byte Folded Reload
	fadd.2d	v30, v30, v0
	str	q30, [sp, #368]                 ; 16-byte Folded Spill
	ldr	q0, [x12, #240]
	ldr	q30, [sp, #352]                 ; 16-byte Folded Reload
	fadd.2d	v30, v30, v0
	str	q30, [sp, #352]                 ; 16-byte Folded Spill
	ldr	q0, [x12, #272]
	ldr	q30, [sp, #448]                 ; 16-byte Folded Reload
	fadd.2d	v30, v30, v0
	str	q30, [sp, #448]                 ; 16-byte Folded Spill
	ldr	q0, [x12, #256]
	ldr	q30, [sp, #464]                 ; 16-byte Folded Reload
	fadd.2d	v30, v30, v0
	str	q30, [sp, #464]                 ; 16-byte Folded Spill
	ldr	q0, [x12, #288]
	ldr	q30, [sp, #432]                 ; 16-byte Folded Reload
	fadd.2d	v30, v30, v0
	str	q30, [sp, #432]                 ; 16-byte Folded Spill
	ldr	q0, [x12, #304]
	ldr	q30, [sp, #416]                 ; 16-byte Folded Reload
	fadd.2d	v30, v30, v0
	str	q30, [sp, #416]                 ; 16-byte Folded Spill
	ldr	q0, [x12, #336]
	ldr	q30, [sp, #512]                 ; 16-byte Folded Reload
	fadd.2d	v30, v30, v0
	str	q30, [sp, #512]                 ; 16-byte Folded Spill
	ldr	q0, [x12, #320]
	ldr	q30, [sp, #528]                 ; 16-byte Folded Reload
	fadd.2d	v30, v30, v0
	str	q30, [sp, #528]                 ; 16-byte Folded Spill
	ldr	q0, [x12, #352]
	ldr	q30, [sp, #496]                 ; 16-byte Folded Reload
	fadd.2d	v30, v30, v0
	str	q30, [sp, #496]                 ; 16-byte Folded Spill
	ldr	q0, [x12, #368]
	ldr	q30, [sp, #480]                 ; 16-byte Folded Reload
	fadd.2d	v30, v30, v0
	str	q30, [sp, #480]                 ; 16-byte Folded Spill
	ldr	q0, [x12, #400]
	ldr	q30, [sp, #576]                 ; 16-byte Folded Reload
	fadd.2d	v30, v30, v0
	str	q30, [sp, #576]                 ; 16-byte Folded Spill
	ldr	q0, [x12, #384]
	ldr	q30, [sp, #592]                 ; 16-byte Folded Reload
	fadd.2d	v30, v30, v0
	str	q30, [sp, #592]                 ; 16-byte Folded Spill
	ldr	q0, [x12, #416]
	ldr	q30, [sp, #560]                 ; 16-byte Folded Reload
	fadd.2d	v30, v30, v0
	str	q30, [sp, #560]                 ; 16-byte Folded Spill
	ldr	q0, [x12, #432]
	ldr	q30, [sp, #544]                 ; 16-byte Folded Reload
	fadd.2d	v30, v30, v0
	str	q30, [sp, #544]                 ; 16-byte Folded Spill
	ldr	q0, [x12, #464]
	ldr	q30, [sp, #640]                 ; 16-byte Folded Reload
	fadd.2d	v30, v30, v0
	str	q30, [sp, #640]                 ; 16-byte Folded Spill
	ldr	q0, [x12, #448]
	ldr	q30, [sp, #656]                 ; 16-byte Folded Reload
	fadd.2d	v30, v30, v0
	str	q30, [sp, #656]                 ; 16-byte Folded Spill
	ldr	q0, [x12, #480]
	ldr	q30, [sp, #624]                 ; 16-byte Folded Reload
	fadd.2d	v30, v30, v0
	str	q30, [sp, #624]                 ; 16-byte Folded Spill
	ldr	q0, [x12, #496]
	ldr	q30, [sp, #608]                 ; 16-byte Folded Reload
	fadd.2d	v30, v30, v0
	str	q30, [sp, #608]                 ; 16-byte Folded Spill
	ldr	q0, [x12, #528]
	ldr	q30, [sp, #704]                 ; 16-byte Folded Reload
	fadd.2d	v30, v30, v0
	str	q30, [sp, #704]                 ; 16-byte Folded Spill
	ldr	q0, [x12, #512]
	ldur	q30, [x29, #-256]               ; 16-byte Folded Reload
	fadd.2d	v30, v30, v0
	stur	q30, [x29, #-256]               ; 16-byte Folded Spill
	ldr	q0, [x12, #544]
	ldr	q30, [sp, #688]                 ; 16-byte Folded Reload
	fadd.2d	v30, v30, v0
	str	q30, [sp, #688]                 ; 16-byte Folded Spill
	ldr	q0, [x12, #560]
	ldr	q30, [sp, #672]                 ; 16-byte Folded Reload
	fadd.2d	v30, v30, v0
	str	q30, [sp, #672]                 ; 16-byte Folded Spill
	ldr	q0, [x12, #592]
	ldur	q30, [x29, #-208]               ; 16-byte Folded Reload
	fadd.2d	v30, v30, v0
	stur	q30, [x29, #-208]               ; 16-byte Folded Spill
	ldr	q0, [x12, #576]
	ldur	q30, [x29, #-192]               ; 16-byte Folded Reload
	fadd.2d	v30, v30, v0
	stur	q30, [x29, #-192]               ; 16-byte Folded Spill
	ldr	q0, [x12, #608]
	ldur	q30, [x29, #-224]               ; 16-byte Folded Reload
	fadd.2d	v30, v30, v0
	stur	q30, [x29, #-224]               ; 16-byte Folded Spill
	ldr	q0, [x12, #624]
	ldur	q30, [x29, #-240]               ; 16-byte Folded Reload
	fadd.2d	v30, v30, v0
	stur	q30, [x29, #-240]               ; 16-byte Folded Spill
	ldr	q0, [x12, #656]
	fadd.2d	v12, v12, v0
	ldr	q0, [x12, #640]
	ldur	q30, [x29, #-144]               ; 16-byte Folded Reload
	fadd.2d	v30, v30, v0
	stur	q30, [x29, #-144]               ; 16-byte Folded Spill
	ldr	q0, [x12, #672]
	ldur	q30, [x29, #-160]               ; 16-byte Folded Reload
	fadd.2d	v30, v30, v0
	stur	q30, [x29, #-160]               ; 16-byte Folded Spill
	ldr	q0, [x12, #688]
	ldur	q30, [x29, #-176]               ; 16-byte Folded Reload
	fadd.2d	v30, v30, v0
	stur	q30, [x29, #-176]               ; 16-byte Folded Spill
	ldr	q0, [x12, #720]
	fadd.2d	v26, v26, v0
	ldr	q0, [x12, #704]
	fadd.2d	v27, v27, v0
	ldr	q0, [x12, #736]
	fadd.2d	v29, v29, v0
	ldr	q0, [x12, #752]
	fadd.2d	v28, v28, v0
	ldr	q0, [x12, #784]
	fadd.2d	v22, v22, v0
	ldr	q0, [x12, #768]
	fadd.2d	v23, v23, v0
	ldr	q0, [x12, #800]
	fadd.2d	v25, v25, v0
	ldr	q0, [x12, #816]
	fadd.2d	v24, v24, v0
	ldr	q0, [x12, #848]
	fadd.2d	v18, v18, v0
	ldr	q0, [x12, #832]
	fadd.2d	v19, v19, v0
	ldr	q0, [x12, #864]
	fadd.2d	v21, v21, v0
	ldr	q0, [x12, #880]
	fadd.2d	v20, v20, v0
	ldr	q0, [x12, #912]
	fadd.2d	v6, v6, v0
	ldr	q0, [x12, #896]
	fadd.2d	v7, v7, v0
	ldr	q0, [x12, #928]
	fadd.2d	v17, v17, v0
	ldr	q0, [x12, #944]
	fadd.2d	v16, v16, v0
	ldr	q0, [x12, #976]
	mov.16b	v30, v12
	mov.16b	v12, v29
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
	mov.16b	v16, v7
	mov.16b	v7, v6
	ldur	q3, [x29, #-128]                ; 16-byte Folded Reload
	fadd.2d	v3, v3, v0
	stur	q3, [x29, #-128]                ; 16-byte Folded Spill
	ldur	q3, [x29, #-112]                ; 16-byte Folded Reload
	mov.16b	v6, v7
	mov.16b	v7, v16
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
	mov.16b	v29, v12
	mov.16b	v12, v30
	ldr	q30, [sp, #336]                 ; 16-byte Folded Reload
	ldr	q0, [x12, #960]
	fadd.2d	v3, v3, v0
	stur	q3, [x29, #-112]                ; 16-byte Folded Spill
	ldp	q3, q0, [x12, #992]
	fadd.2d	v5, v5, v3
	fadd.2d	v4, v4, v0
	add	x13, x13, #128
	add	x12, x12, #1024
	cmp	x13, x8
	b.le	LBB0_6
; %bb.7:                                ; %L66.L163_crit_edge
                                        ;   in Loop: Header=BB0_5 Depth=1
	mov.16b	v0, v2
	stp	q15, q11, [sp]                  ; 32-byte Folded Spill
	mov.16b	v15, v14
	mov.16b	v14, v13
	mov.16b	v13, v1
	mov.16b	v11, v10
	mov.16b	v10, v9
	mov.16b	v9, v8
	mov.16b	v8, v31
	ldur	q31, [x29, #-96]                ; 16-byte Folded Reload
	stp	q12, q28, [sp, #32]             ; 32-byte Folded Spill
	stp	q29, q26, [sp, #64]             ; 32-byte Folded Spill
	stp	q27, q24, [sp, #96]             ; 32-byte Folded Spill
	stp	q25, q22, [sp, #128]            ; 32-byte Folded Spill
	stp	q23, q20, [sp, #160]            ; 32-byte Folded Spill
	stp	q21, q18, [sp, #192]            ; 32-byte Folded Spill
	stp	q19, q16, [sp, #224]            ; 32-byte Folded Spill
	stp	q17, q6, [sp, #256]             ; 32-byte Folded Spill
	stp	q7, q4, [sp, #288]              ; 32-byte Folded Spill
	str	q5, [sp, #320]                  ; 16-byte Folded Spill
	add	x12, x11, #1
	cmp	x11, x9
	mov	x11, x12
	b.ne	LBB0_5
LBB0_8:                                 ; %L173
	fadd.2d	v1, v11, v15
	fadd.2d	v4, v13, v0
	fadd.2d	v3, v10, v14
	ldp	q2, q0, [sp]                    ; 32-byte Folded Reload
	fadd.2d	v10, v0, v2
	fadd.2d	v2, v8, v10
	fadd.2d	v28, v30, v3
	fadd.2d	v3, v9, v4
	fadd.2d	v0, v31, v1
	ldr	q1, [sp, #384]                  ; 16-byte Folded Reload
	fadd.2d	v0, v1, v0
	ldr	q1, [sp, #352]                  ; 16-byte Folded Reload
	fadd.2d	v25, v1, v3
	ldr	q1, [sp, #400]                  ; 16-byte Folded Reload
	fadd.2d	v24, v1, v28
	ldr	q1, [sp, #368]                  ; 16-byte Folded Reload
	fadd.2d	v26, v1, v2
	ldr	q1, [sp, #432]                  ; 16-byte Folded Reload
	fadd.2d	v22, v1, v26
	ldr	q1, [sp, #464]                  ; 16-byte Folded Reload
	fadd.2d	v20, v1, v24
	ldr	q1, [sp, #416]                  ; 16-byte Folded Reload
	fadd.2d	v23, v1, v25
	ldr	q1, [sp, #448]                  ; 16-byte Folded Reload
	fadd.2d	v0, v1, v0
	ldr	q1, [sp, #512]                  ; 16-byte Folded Reload
	fadd.2d	v0, v1, v0
	ldr	q1, [sp, #480]                  ; 16-byte Folded Reload
	fadd.2d	v17, v1, v23
	ldr	q1, [sp, #528]                  ; 16-byte Folded Reload
	fadd.2d	v16, v1, v20
	ldr	q1, [sp, #496]                  ; 16-byte Folded Reload
	fadd.2d	v18, v1, v22
	ldr	q1, [sp, #560]                  ; 16-byte Folded Reload
	fadd.2d	v6, v1, v18
	ldr	q1, [sp, #592]                  ; 16-byte Folded Reload
	fadd.2d	v4, v1, v16
	ldr	q1, [sp, #544]                  ; 16-byte Folded Reload
	fadd.2d	v7, v1, v17
	ldr	q1, [sp, #576]                  ; 16-byte Folded Reload
	fadd.2d	v0, v1, v0
	ldp	q1, q2, [sp, #640]              ; 32-byte Folded Reload
	fadd.2d	v0, v1, v0
	ldr	q1, [sp, #608]                  ; 16-byte Folded Reload
	fadd.2d	v1, v1, v7
	fadd.2d	v3, v2, v4
	ldr	q2, [sp, #624]                  ; 16-byte Folded Reload
	fadd.2d	v2, v2, v6
	ldr	q4, [sp, #688]                  ; 16-byte Folded Reload
	fadd.2d	v2, v4, v2
	ldur	q4, [x29, #-256]                ; 16-byte Folded Reload
	fadd.2d	v3, v4, v3
	ldr	q4, [sp, #672]                  ; 16-byte Folded Reload
	fadd.2d	v1, v4, v1
	ldr	q4, [sp, #704]                  ; 16-byte Folded Reload
	fadd.2d	v0, v4, v0
	ldur	q4, [x29, #-208]                ; 16-byte Folded Reload
	fadd.2d	v0, v4, v0
	ldur	q4, [x29, #-240]                ; 16-byte Folded Reload
	fadd.2d	v1, v4, v1
	ldur	q4, [x29, #-192]                ; 16-byte Folded Reload
	fadd.2d	v3, v4, v3
	ldur	q4, [x29, #-224]                ; 16-byte Folded Reload
	fadd.2d	v2, v4, v2
	ldp	q5, q4, [x29, #-160]            ; 32-byte Folded Reload
	fadd.2d	v2, v5, v2
	fadd.2d	v3, v4, v3
	ldur	q4, [x29, #-176]                ; 16-byte Folded Reload
	fadd.2d	v1, v4, v1
	ldr	q4, [sp, #32]                   ; 16-byte Folded Reload
	fadd.2d	v0, v4, v0
	ldr	q4, [sp, #80]                   ; 16-byte Folded Reload
	fadd.2d	v0, v4, v0
	ldr	q4, [sp, #48]                   ; 16-byte Folded Reload
	fadd.2d	v1, v4, v1
	ldr	q4, [sp, #96]                   ; 16-byte Folded Reload
	fadd.2d	v3, v4, v3
	ldr	q4, [sp, #64]                   ; 16-byte Folded Reload
	fadd.2d	v2, v4, v2
	ldr	q4, [sp, #128]                  ; 16-byte Folded Reload
	fadd.2d	v2, v4, v2
	ldr	q4, [sp, #160]                  ; 16-byte Folded Reload
	fadd.2d	v3, v4, v3
	ldr	q4, [sp, #112]                  ; 16-byte Folded Reload
	fadd.2d	v1, v4, v1
	ldr	q4, [sp, #144]                  ; 16-byte Folded Reload
	fadd.2d	v0, v4, v0
	ldr	q4, [sp, #208]                  ; 16-byte Folded Reload
	fadd.2d	v0, v4, v0
	ldr	q4, [sp, #176]                  ; 16-byte Folded Reload
	fadd.2d	v1, v4, v1
	ldr	q4, [sp, #224]                  ; 16-byte Folded Reload
	fadd.2d	v3, v4, v3
	ldr	q4, [sp, #192]                  ; 16-byte Folded Reload
	fadd.2d	v2, v4, v2
	ldr	q4, [sp, #256]                  ; 16-byte Folded Reload
	fadd.2d	v2, v4, v2
	ldr	q4, [sp, #288]                  ; 16-byte Folded Reload
	fadd.2d	v3, v4, v3
	ldr	q4, [sp, #240]                  ; 16-byte Folded Reload
	fadd.2d	v1, v4, v1
	ldr	q4, [sp, #272]                  ; 16-byte Folded Reload
	fadd.2d	v0, v4, v0
	ldur	q4, [x29, #-128]                ; 16-byte Folded Reload
	fadd.2d	v0, v4, v0
	ldr	q4, [sp, #304]                  ; 16-byte Folded Reload
	fadd.2d	v1, v4, v1
	ldur	q4, [x29, #-112]                ; 16-byte Folded Reload
	fadd.2d	v3, v4, v3
	ldr	q4, [sp, #320]                  ; 16-byte Folded Reload
	fadd.2d	v2, v4, v2
	fadd.2d	v2, v3, v2
	fadd.2d	v0, v0, v1
	fadd.2d	v0, v2, v0
	faddp.2d	d0, v0
	movi	d1, #0000000000000000
	fadd	d0, d0, d1
	add	sp, sp, #896
	ldp	x29, x30, [sp, #80]             ; 16-byte Folded Reload
	ldp	x28, x27, [sp, #64]             ; 16-byte Folded Reload
	ldp	d9, d8, [sp, #48]               ; 16-byte Folded Reload
	ldp	d11, d10, [sp, #32]             ; 16-byte Folded Reload
	ldp	d13, d12, [sp, #16]             ; 16-byte Folded Reload
	ldp	d15, d14, [sp], #96             ; 16-byte Folded Reload
	ret
                                        ; -- End function
	.section	__DATA,__const
	.p2align	3, 0x0                          ; @"+Core.Float64#9511"
"l_+Core.Float64#9511":
	.quad	"l_+Core.Float64#9511.jit"

.set "l_+Core.Float64#9511.jit", 4741214176
.subsections_via_symbols
