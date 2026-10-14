	.build_version macos, 14, 0
	.section	__TEXT,__text,regular,pure_instructions
	.globl	_julia_load_chains_6280         ; -- Begin function julia_load_chains_6280
	.p2align	2
_julia_load_chains_6280:                ; @julia_load_chains_6280
; Function Signature: load_chains(Type{SIMD.Vec{16, Float32}}, Array{Float32, 1}, Int64, Base.Val{16}, Base.Val{true})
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
	sub	sp, sp, #1024
	cmp	x1, #1
	b.lt	LBB0_3
; %bb.1:                                ; %L33.preheader
	ldr	x8, [x0, #16]
	movi.2d	v1, #0000000000000000
	movi.2d	v3, #0000000000000000
	movi.2d	v2, #0000000000000000
	cmp	x8, #256
	b.ge	LBB0_4
; %bb.2:
	stp	q2, q2, [x29, #-256]            ; 32-byte Folded Spill
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	movi.2d	v6, #0000000000000000
	movi.2d	v0, #0000000000000000
	stp	q2, q2, [sp, #816]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #784]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #752]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #704]              ; 32-byte Folded Spill
	str	q2, [sp, #736]                  ; 16-byte Folded Spill
	stp	q2, q2, [sp, #672]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #640]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #608]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #560]              ; 32-byte Folded Spill
	str	q2, [sp, #592]                  ; 16-byte Folded Spill
	stp	q2, q2, [sp, #368]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #400]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #336]              ; 32-byte Folded Spill
	stur	q2, [x29, #-192]                ; 16-byte Folded Spill
	stp	q2, q2, [sp, #528]              ; 32-byte Folded Spill
	str	q2, [sp, #512]                  ; 16-byte Folded Spill
	stur	q2, [x29, #-208]                ; 16-byte Folded Spill
	stp	q2, q2, [sp, #480]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #448]              ; 32-byte Folded Spill
	stur	q2, [x29, #-224]                ; 16-byte Folded Spill
	stp	q2, q2, [sp, #288]              ; 32-byte Folded Spill
	str	q2, [sp, #432]                  ; 16-byte Folded Spill
	str	q2, [sp, #320]                  ; 16-byte Folded Spill
	stp	q2, q2, [sp, #256]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #224]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #192]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #160]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #128]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #96]               ; 32-byte Folded Spill
	stp	q2, q2, [sp, #48]               ; 32-byte Folded Spill
	str	q2, [sp, #80]                   ; 16-byte Folded Spill
	stp	q2, q2, [sp, #16]               ; 32-byte Folded Spill
	str	q2, [sp]                        ; 16-byte Folded Spill
	b	LBB0_8
LBB0_3:
	movi.2d	v1, #0000000000000000
	movi.2d	v3, #0000000000000000
	movi.2d	v2, #0000000000000000
	stp	q2, q2, [x29, #-256]            ; 32-byte Folded Spill
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	movi.2d	v6, #0000000000000000
	movi.2d	v0, #0000000000000000
	stp	q2, q2, [sp, #816]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #784]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #752]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #704]              ; 32-byte Folded Spill
	str	q2, [sp, #736]                  ; 16-byte Folded Spill
	stp	q2, q2, [sp, #672]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #640]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #608]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #560]              ; 32-byte Folded Spill
	str	q2, [sp, #592]                  ; 16-byte Folded Spill
	stp	q2, q2, [sp, #368]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #400]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #336]              ; 32-byte Folded Spill
	stur	q2, [x29, #-192]                ; 16-byte Folded Spill
	stp	q2, q2, [sp, #528]              ; 32-byte Folded Spill
	str	q2, [sp, #512]                  ; 16-byte Folded Spill
	stur	q2, [x29, #-208]                ; 16-byte Folded Spill
	stp	q2, q2, [sp, #480]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #448]              ; 32-byte Folded Spill
	stur	q2, [x29, #-224]                ; 16-byte Folded Spill
	stp	q2, q2, [sp, #288]              ; 32-byte Folded Spill
	str	q2, [sp, #432]                  ; 16-byte Folded Spill
	str	q2, [sp, #320]                  ; 16-byte Folded Spill
	stp	q2, q2, [sp, #256]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #224]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #192]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #160]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #128]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #96]               ; 32-byte Folded Spill
	stp	q2, q2, [sp, #48]               ; 32-byte Folded Spill
	str	q2, [sp, #80]                   ; 16-byte Folded Spill
	stp	q2, q2, [sp, #16]               ; 32-byte Folded Spill
	str	q2, [sp]                        ; 16-byte Folded Spill
	b	LBB0_8
LBB0_4:                                 ; %L33.preheader1
	stp	q2, q2, [x29, #-256]            ; 32-byte Folded Spill
	bic	x9, x1, x1, asr #63
	ldr	x10, [x0]
	mov	w11, #1                         ; =0x1
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	movi.2d	v6, #0000000000000000
	movi.2d	v0, #0000000000000000
	stp	q2, q2, [sp, #816]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #784]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #752]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #704]              ; 32-byte Folded Spill
	str	q2, [sp, #736]                  ; 16-byte Folded Spill
	stp	q2, q2, [sp, #672]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #640]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #608]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #560]              ; 32-byte Folded Spill
	str	q2, [sp, #592]                  ; 16-byte Folded Spill
	stp	q2, q2, [sp, #368]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #400]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #336]              ; 32-byte Folded Spill
	stur	q2, [x29, #-192]                ; 16-byte Folded Spill
	stp	q2, q2, [sp, #528]              ; 32-byte Folded Spill
	str	q2, [sp, #512]                  ; 16-byte Folded Spill
	stur	q2, [x29, #-208]                ; 16-byte Folded Spill
	stp	q2, q2, [sp, #480]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #448]              ; 32-byte Folded Spill
	stur	q2, [x29, #-224]                ; 16-byte Folded Spill
	stp	q2, q2, [sp, #288]              ; 32-byte Folded Spill
	str	q2, [sp, #432]                  ; 16-byte Folded Spill
	str	q2, [sp, #320]                  ; 16-byte Folded Spill
	stp	q2, q2, [sp, #256]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #224]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #192]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #160]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #128]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #96]               ; 32-byte Folded Spill
	stp	q2, q2, [sp, #48]               ; 32-byte Folded Spill
	str	q2, [sp, #80]                   ; 16-byte Folded Spill
	stp	q2, q2, [sp, #16]               ; 32-byte Folded Spill
	str	q2, [sp]                        ; 16-byte Folded Spill
LBB0_5:                                 ; %L33
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_6 Depth 2
	stp	q0, q5, [x29, #-176]            ; 32-byte Folded Spill
	stp	q6, q4, [x29, #-144]            ; 32-byte Folded Spill
	stp	q1, q3, [x29, #-112]            ; 32-byte Folded Spill
	mov	x12, x10
	mov	w13, #256                       ; =0x100
	ldp	q11, q12, [sp, #400]            ; 32-byte Folded Reload
	ldp	q13, q14, [sp, #368]            ; 32-byte Folded Reload
	ldp	q15, q2, [sp, #336]             ; 32-byte Folded Reload
	ldp	q3, q1, [x29, #-208]            ; 32-byte Folded Reload
	ldur	q7, [x29, #-224]                ; 16-byte Folded Reload
	ldp	q5, q4, [sp, #304]              ; 32-byte Folded Reload
	ldp	q16, q6, [sp, #272]             ; 32-byte Folded Reload
	ldp	q18, q17, [sp, #240]            ; 32-byte Folded Reload
	ldp	q20, q19, [sp, #208]            ; 32-byte Folded Reload
	ldp	q22, q21, [sp, #176]            ; 32-byte Folded Reload
	ldp	q24, q23, [sp, #144]            ; 32-byte Folded Reload
	ldp	q26, q25, [sp, #112]            ; 32-byte Folded Reload
	ldp	q28, q27, [sp, #80]             ; 32-byte Folded Reload
	ldp	q30, q29, [sp, #48]             ; 32-byte Folded Reload
	ldp	q8, q31, [sp, #16]              ; 32-byte Folded Reload
	ldr	q10, [sp]                       ; 16-byte Folded Reload
LBB0_6:                                 ; %L105
                                        ;   Parent Loop BB0_5 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	ldr	q0, [x12, #16]
	add.4s	v9, v0, v8
	ldr	q0, [x12]
	add.4s	v28, v0, v28
	ldr	q0, [x12, #32]
	add.4s	v8, v0, v31
	ldr	q0, [x12, #48]
	add.4s	v10, v0, v10
	ldr	q0, [x12, #80]
	add.4s	v27, v0, v27
	ldr	q0, [x12, #64]
	add.4s	v25, v0, v25
	ldr	q0, [x12, #96]
	add.4s	v29, v0, v29
	ldr	q0, [x12, #112]
	add.4s	v30, v0, v30
	ldr	q0, [x12, #144]
	add.4s	v23, v0, v23
	ldr	q0, [x12, #128]
	add.4s	v21, v0, v21
	ldr	q0, [x12, #160]
	add.4s	v24, v0, v24
	ldr	q0, [x12, #176]
	add.4s	v26, v0, v26
	ldr	q0, [x12, #208]
	add.4s	v19, v0, v19
	ldr	q0, [x12, #192]
	add.4s	v18, v0, v18
	ldr	q0, [x12, #224]
	add.4s	v20, v0, v20
	ldr	q0, [x12, #240]
	add.4s	v22, v0, v22
	ldr	q0, [x12, #272]
	add.4s	v4, v0, v4
	ldr	q0, [x12, #256]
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
	ldr	q4, [sp, #432]                  ; 16-byte Folded Reload
	add.4s	v4, v0, v4
	str	q4, [sp, #432]                  ; 16-byte Folded Spill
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
	ldr	q0, [x12, #288]
	add.4s	v16, v0, v16
	ldr	q0, [x12, #304]
	add.4s	v17, v0, v17
	ldr	q0, [x12, #336]
	add.4s	v7, v0, v7
	stur	q7, [x29, #-224]                ; 16-byte Folded Spill
	ldr	q0, [x12, #320]
	ldr	q7, [sp, #464]                  ; 16-byte Folded Reload
	add.4s	v7, v0, v7
	str	q7, [sp, #464]                  ; 16-byte Folded Spill
	ldp	q7, q0, [x12, #352]
	add.4s	v6, v7, v6
	add.4s	v5, v0, v5
	ldr	q0, [x12, #400]
	ldr	q7, [sp, #496]                  ; 16-byte Folded Reload
	add.4s	v7, v0, v7
	str	q7, [sp, #496]                  ; 16-byte Folded Spill
	ldr	q0, [x12, #384]
	add.4s	v3, v0, v3
	stur	q3, [x29, #-208]                ; 16-byte Folded Spill
	ldp	q7, q0, [x12, #416]
	ldr	q3, [sp, #480]                  ; 16-byte Folded Reload
	add.4s	v3, v7, v3
	str	q3, [sp, #480]                  ; 16-byte Folded Spill
	ldr	q3, [sp, #448]                  ; 16-byte Folded Reload
	add.4s	v3, v0, v3
	str	q3, [sp, #448]                  ; 16-byte Folded Spill
	ldp	q0, q7, [x12, #448]
	ldr	q3, [sp, #544]                  ; 16-byte Folded Reload
	add.4s	v3, v7, v3
	str	q3, [sp, #544]                  ; 16-byte Folded Spill
	add.4s	v1, v0, v1
	stur	q1, [x29, #-192]                ; 16-byte Folded Spill
	ldp	q3, q0, [x12, #480]
	ldr	q1, [sp, #528]                  ; 16-byte Folded Reload
	add.4s	v7, v3, v1
	ldr	q1, [sp, #512]                  ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	stp	q1, q7, [sp, #512]              ; 32-byte Folded Spill
	ldp	q0, q1, [x12, #512]
	add.4s	v11, v1, v11
	add.4s	v12, v0, v12
	ldp	q1, q0, [x12, #544]
	add.4s	v2, v1, v2
	add.4s	v15, v0, v15
	ldp	q0, q3, [x12, #576]
	ldr	q1, [sp, #592]                  ; 16-byte Folded Reload
	add.4s	v7, v3, v1
	ldr	q1, [sp, #576]                  ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	stp	q1, q7, [sp, #576]              ; 32-byte Folded Spill
	ldp	q1, q0, [x12, #608]
	add.4s	v13, v1, v13
	add.4s	v14, v0, v14
	ldp	q0, q3, [x12, #640]
	ldr	q1, [sp, #624]                  ; 16-byte Folded Reload
	add.4s	v7, v3, v1
	ldr	q1, [sp, #640]                  ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	stp	q7, q1, [sp, #624]              ; 32-byte Folded Spill
	ldp	q3, q0, [x12, #672]
	ldr	q1, [sp, #608]                  ; 16-byte Folded Reload
	add.4s	v1, v3, v1
	str	q1, [sp, #608]                  ; 16-byte Folded Spill
	ldr	q1, [sp, #560]                  ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #560]                  ; 16-byte Folded Spill
	ldp	q0, q3, [x12, #704]
	ldr	q1, [sp, #688]                  ; 16-byte Folded Reload
	add.4s	v7, v3, v1
	ldr	q1, [sp, #736]                  ; 16-byte Folded Reload
	add.4s	v3, v0, v1
	ldr	q0, [x12, #736]
	ldr	q1, [sp, #672]                  ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	stp	q1, q7, [sp, #672]              ; 32-byte Folded Spill
	ldr	q0, [x12, #752]
	ldr	q1, [sp, #656]                  ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #656]                  ; 16-byte Folded Spill
	ldp	q0, q7, [x12, #768]
	ldr	q1, [sp, #720]                  ; 16-byte Folded Reload
	add.4s	v1, v7, v1
	stp	q1, q3, [sp, #720]              ; 32-byte Folded Spill
	ldr	q1, [sp, #768]                  ; 16-byte Folded Reload
	add.4s	v3, v0, v1
	ldp	q7, q0, [x12, #800]
	ldr	q1, [sp, #752]                  ; 16-byte Folded Reload
	add.4s	v1, v7, v1
	stp	q1, q3, [sp, #752]              ; 32-byte Folded Spill
	ldr	q1, [sp, #704]                  ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #704]                  ; 16-byte Folded Spill
	ldp	q0, q3, [x12, #832]
	ldr	q1, [sp, #800]                  ; 16-byte Folded Reload
	add.4s	v7, v3, v1
	ldr	q1, [sp, #832]                  ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #832]                  ; 16-byte Folded Spill
	ldp	q3, q0, [x12, #864]
	ldr	q1, [sp, #816]                  ; 16-byte Folded Reload
	add.4s	v1, v3, v1
	stp	q7, q1, [sp, #800]              ; 32-byte Folded Spill
	ldr	q1, [sp, #784]                  ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #784]                  ; 16-byte Folded Spill
	ldp	q0, q3, [x12, #896]
	ldur	q1, [x29, #-144]                ; 16-byte Folded Reload
	add.4s	v7, v3, v1
	ldur	q1, [x29, #-160]                ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	stp	q1, q7, [x29, #-160]            ; 32-byte Folded Spill
	ldp	q3, q0, [x12, #928]
	ldp	q1, q7, [x29, #-256]            ; 32-byte Folded Reload
	add.4s	v1, v3, v1
	stur	q1, [x29, #-256]                ; 16-byte Folded Spill
	ldur	q1, [x29, #-176]                ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	stur	q1, [x29, #-176]                ; 16-byte Folded Spill
	ldr	q0, [x12, #976]
	mov.16b	v1, v2
	mov.16b	v2, v15
	mov.16b	v15, v14
	mov.16b	v14, v13
	ldur	q3, [x29, #-96]                 ; 16-byte Folded Reload
	add.4s	v3, v0, v3
	stur	q3, [x29, #-96]                 ; 16-byte Folded Spill
	ldr	q0, [x12, #960]
	ldur	q3, [x29, #-112]                ; 16-byte Folded Reload
	add.4s	v3, v0, v3
	stur	q3, [x29, #-112]                ; 16-byte Folded Spill
	ldur	q3, [x29, #-128]                ; 16-byte Folded Reload
	mov.16b	v13, v14
	mov.16b	v14, v15
	mov.16b	v15, v2
	mov.16b	v2, v1
	ldr	q0, [x12, #992]
	add.4s	v7, v0, v7
	stur	q7, [x29, #-240]                ; 16-byte Folded Spill
	ldur	q7, [x29, #-224]                ; 16-byte Folded Reload
	ldr	q0, [x12, #1008]
	add.4s	v3, v0, v3
	stur	q3, [x29, #-128]                ; 16-byte Folded Spill
	ldp	q3, q1, [x29, #-208]            ; 32-byte Folded Reload
	add	x13, x13, #256
	add	x12, x12, #1024
	cmp	x13, x8
	b.le	LBB0_6
; %bb.7:                                ; %L66.L163_crit_edge
                                        ;   in Loop: Header=BB0_5 Depth=1
	stp	q10, q8, [sp]                   ; 32-byte Folded Spill
	stp	q31, q30, [sp, #32]             ; 32-byte Folded Spill
	stp	q29, q28, [sp, #64]             ; 32-byte Folded Spill
	stp	q27, q26, [sp, #96]             ; 32-byte Folded Spill
	stp	q25, q24, [sp, #128]            ; 32-byte Folded Spill
	stp	q23, q22, [sp, #160]            ; 32-byte Folded Spill
	stp	q21, q20, [sp, #192]            ; 32-byte Folded Spill
	stp	q19, q18, [sp, #224]            ; 32-byte Folded Spill
	stp	q17, q16, [sp, #256]            ; 32-byte Folded Spill
	stp	q6, q5, [sp, #288]              ; 32-byte Folded Spill
	stp	q4, q15, [sp, #320]             ; 32-byte Folded Spill
	stp	q2, q13, [sp, #352]             ; 32-byte Folded Spill
	stp	q14, q11, [sp, #384]            ; 32-byte Folded Spill
	str	q12, [sp, #416]                 ; 16-byte Folded Spill
	ldp	q0, q5, [x29, #-176]            ; 32-byte Folded Reload
	ldp	q6, q4, [x29, #-144]            ; 32-byte Folded Reload
	ldp	q1, q3, [x29, #-112]            ; 32-byte Folded Reload
	add	x12, x11, #1
	cmp	x11, x9
	mov	x11, x12
	b.ne	LBB0_5
LBB0_8:                                 ; %L173
	add.4s	v2, v6, v3
	add.4s	v3, v0, v4
	add.4s	v4, v5, v1
	ldp	q1, q0, [x29, #-256]            ; 32-byte Folded Reload
	add.4s	v5, v1, v0
	ldr	q0, [sp, #800]                  ; 16-byte Folded Reload
	ldp	q1, q6, [sp, #704]              ; 32-byte Folded Reload
	add.4s	v0, v0, v6
	add.4s	v2, v2, v0
	ldr	q0, [sp, #784]                  ; 16-byte Folded Reload
	add.4s	v0, v0, v1
	add.4s	v3, v3, v0
	ldr	q0, [sp, #832]                  ; 16-byte Folded Reload
	ldp	q1, q6, [sp, #752]              ; 32-byte Folded Reload
	add.4s	v0, v0, v6
	add.4s	v4, v4, v0
	ldr	q0, [sp, #816]                  ; 16-byte Folded Reload
	add.4s	v0, v0, v1
	add.4s	v5, v5, v0
	ldr	q0, [sp, #688]                  ; 16-byte Folded Reload
	ldr	q1, [sp, #624]                  ; 16-byte Folded Reload
	add.4s	v16, v0, v1
	ldr	q0, [sp, #656]                  ; 16-byte Folded Reload
	ldr	q1, [sp, #560]                  ; 16-byte Folded Reload
	add.4s	v7, v0, v1
	ldr	q0, [sp, #736]                  ; 16-byte Folded Reload
	ldr	q1, [sp, #640]                  ; 16-byte Folded Reload
	add.4s	v6, v0, v1
	ldr	q0, [sp, #672]                  ; 16-byte Folded Reload
	ldr	q1, [sp, #608]                  ; 16-byte Folded Reload
	add.4s	v0, v0, v1
	ldr	q1, [sp, #368]                  ; 16-byte Folded Reload
	add.4s	v0, v0, v1
	add.4s	v5, v5, v0
	ldr	q0, [sp, #576]                  ; 16-byte Folded Reload
	add.4s	v0, v6, v0
	add.4s	v6, v4, v0
	ldr	q0, [sp, #384]                  ; 16-byte Folded Reload
	add.4s	v0, v7, v0
	add.4s	v7, v3, v0
	ldr	q0, [sp, #592]                  ; 16-byte Folded Reload
	add.4s	v0, v16, v0
	add.4s	v16, v2, v0
	ldr	q0, [sp, #352]                  ; 16-byte Folded Reload
	ldp	q3, q1, [sp, #512]              ; 32-byte Folded Reload
	add.4s	v2, v0, v1
	ldr	q0, [sp, #416]                  ; 16-byte Folded Reload
	ldur	q1, [x29, #-192]                ; 16-byte Folded Reload
	add.4s	v0, v0, v1
	ldr	q1, [sp, #336]                  ; 16-byte Folded Reload
	add.4s	v4, v1, v3
	ldr	q1, [sp, #400]                  ; 16-byte Folded Reload
	ldr	q3, [sp, #544]                  ; 16-byte Folded Reload
	add.4s	v1, v1, v3
	ldr	q3, [sp, #496]                  ; 16-byte Folded Reload
	add.4s	v1, v1, v3
	ldr	q3, [sp, #448]                  ; 16-byte Folded Reload
	add.4s	v4, v4, v3
	ldur	q3, [x29, #-208]                ; 16-byte Folded Reload
	add.4s	v0, v0, v3
	ldr	q3, [sp, #480]                  ; 16-byte Folded Reload
	add.4s	v2, v2, v3
	ldr	q3, [sp, #288]                  ; 16-byte Folded Reload
	add.4s	v2, v2, v3
	add.4s	v2, v5, v2
	ldr	q3, [sp, #464]                  ; 16-byte Folded Reload
	add.4s	v0, v0, v3
	add.4s	v0, v6, v0
	ldr	q3, [sp, #304]                  ; 16-byte Folded Reload
	add.4s	v3, v4, v3
	add.4s	v3, v7, v3
	ldur	q4, [x29, #-224]                ; 16-byte Folded Reload
	add.4s	v1, v1, v4
	add.4s	v1, v16, v1
	ldr	q4, [sp, #272]                  ; 16-byte Folded Reload
	ldp	q5, q16, [sp, #208]             ; 32-byte Folded Reload
	add.4s	v4, v4, v5
	ldr	q5, [sp, #432]                  ; 16-byte Folded Reload
	ldp	q7, q6, [sp, #240]              ; 32-byte Folded Reload
	add.4s	v5, v5, v7
	ldr	q7, [sp, #176]                  ; 16-byte Folded Reload
	add.4s	v6, v6, v7
	ldr	q7, [sp, #320]                  ; 16-byte Folded Reload
	add.4s	v7, v7, v16
	ldr	q16, [sp, #160]                 ; 16-byte Folded Reload
	add.4s	v7, v7, v16
	ldr	q16, [sp, #112]                 ; 16-byte Folded Reload
	add.4s	v6, v6, v16
	ldr	q16, [sp, #192]                 ; 16-byte Folded Reload
	add.4s	v5, v5, v16
	ldr	q16, [sp, #144]                 ; 16-byte Folded Reload
	add.4s	v4, v4, v16
	ldr	q16, [sp, #64]                  ; 16-byte Folded Reload
	add.4s	v4, v4, v16
	ldr	q16, [sp, #128]                 ; 16-byte Folded Reload
	add.4s	v5, v5, v16
	ldr	q16, [sp, #48]                  ; 16-byte Folded Reload
	add.4s	v6, v6, v16
	ldr	q16, [sp, #96]                  ; 16-byte Folded Reload
	add.4s	v7, v7, v16
	ldr	q16, [sp, #16]                  ; 16-byte Folded Reload
	add.4s	v7, v7, v16
	add.4s	v1, v1, v7
	ldr	q7, [sp]                        ; 16-byte Folded Reload
	add.4s	v6, v6, v7
	add.4s	v3, v3, v6
	ldr	q6, [sp, #80]                   ; 16-byte Folded Reload
	add.4s	v5, v5, v6
	add.4s	v0, v0, v5
	ldr	q5, [sp, #32]                   ; 16-byte Folded Reload
	add.4s	v4, v4, v5
	add.4s	v2, v2, v4
	add.4s	v0, v0, v2
	add.4s	v1, v1, v3
	add.4s	v0, v0, v1
	addv.4s	s0, v0
	fmov	w0, s0
	add	sp, sp, #1024
	ldp	x29, x30, [sp, #80]             ; 16-byte Folded Reload
	ldp	x28, x27, [sp, #64]             ; 16-byte Folded Reload
	ldp	d9, d8, [sp, #48]               ; 16-byte Folded Reload
	ldp	d11, d10, [sp, #32]             ; 16-byte Folded Reload
	ldp	d13, d12, [sp, #16]             ; 16-byte Folded Reload
	ldp	d15, d14, [sp], #96             ; 16-byte Folded Reload
	ret
                                        ; -- End function
.subsections_via_symbols
