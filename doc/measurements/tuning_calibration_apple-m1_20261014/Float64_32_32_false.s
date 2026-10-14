	.build_version macos, 14, 0
	.section	__TEXT,__text,regular,pure_instructions
	.globl	_julia_load_chains_8395         ; -- Begin function julia_load_chains_8395
	.p2align	2
_julia_load_chains_8395:                ; @julia_load_chains_8395
; Function Signature: load_chains(Type{SIMD.Vec{4, Float64}}, Array{Float64, 1}, Int64, Base.Val{32}, Base.Val{false})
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
	sub	sp, sp, #560
	movi.2d	v0, #0000000000000000
	cmp	x1, #1
	b.lt	LBB0_6
; %bb.1:                                ; %L49.preheader
	str	q0, [sp, #48]                   ; 16-byte Folded Spill
	ldr	x8, [x0, #16]
	movi.2d	v1, #0000000000000000
	stp	q1, q1, [x29, #-112]            ; 32-byte Folded Spill
	stp	q1, q1, [x29, #-144]            ; 32-byte Folded Spill
	stp	q1, q1, [x29, #-176]            ; 32-byte Folded Spill
	stp	q1, q1, [x29, #-208]            ; 32-byte Folded Spill
	stp	q1, q1, [x29, #-240]            ; 32-byte Folded Spill
	stur	q1, [x29, #-256]                ; 16-byte Folded Spill
	stp	q1, q1, [sp, #352]              ; 32-byte Folded Spill
	stp	q1, q1, [sp, #320]              ; 32-byte Folded Spill
	stp	q1, q1, [sp, #288]              ; 32-byte Folded Spill
	stp	q1, q1, [sp, #256]              ; 32-byte Folded Spill
	stp	q1, q1, [sp, #224]              ; 32-byte Folded Spill
	stp	q1, q1, [sp, #192]              ; 32-byte Folded Spill
	stp	q1, q1, [sp, #160]              ; 32-byte Folded Spill
	stp	q1, q1, [sp, #128]              ; 32-byte Folded Spill
	stp	q1, q1, [sp, #96]               ; 32-byte Folded Spill
	stp	q1, q1, [sp, #64]               ; 32-byte Folded Spill
	str	q0, [sp, #16]                   ; 16-byte Folded Spill
	movi.2d	v3, #0000000000000000
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	movi.2d	v6, #0000000000000000
	movi.2d	v7, #0000000000000000
	movi.2d	v16, #0000000000000000
	movi.2d	v17, #0000000000000000
	movi.2d	v18, #0000000000000000
	movi.2d	v19, #0000000000000000
	movi.2d	v20, #0000000000000000
	movi.2d	v21, #0000000000000000
	movi.2d	v22, #0000000000000000
	movi.2d	v23, #0000000000000000
	movi.2d	v24, #0000000000000000
	movi.2d	v25, #0000000000000000
	movi.2d	v26, #0000000000000000
	movi.2d	v27, #0000000000000000
	movi.2d	v28, #0000000000000000
	movi.2d	v29, #0000000000000000
	movi.2d	v30, #0000000000000000
	movi.2d	v31, #0000000000000000
	movi.2d	v8, #0000000000000000
	movi.2d	v9, #0000000000000000
	movi.2d	v10, #0000000000000000
	movi.2d	v11, #0000000000000000
	movi.2d	v12, #0000000000000000
	movi.2d	v13, #0000000000000000
	movi.2d	v14, #0000000000000000
	movi.2d	v15, #0000000000000000
	str	q0, [sp, #32]                   ; 16-byte Folded Spill
	cmp	x8, #128
	b.lt	LBB0_7
; %bb.2:                                ; %L49.preheader1
	str	q0, [sp, #48]                   ; 16-byte Folded Spill
	stp	q1, q1, [x29, #-112]            ; 32-byte Folded Spill
	bic	x9, x1, x1, asr #63
	ldr	x10, [x0]
	mov	w11, #1                         ; =0x1
	stp	q1, q1, [x29, #-144]            ; 32-byte Folded Spill
	stp	q1, q1, [x29, #-176]            ; 32-byte Folded Spill
	stp	q1, q1, [x29, #-208]            ; 32-byte Folded Spill
	stp	q1, q1, [x29, #-240]            ; 32-byte Folded Spill
	stur	q1, [x29, #-256]                ; 16-byte Folded Spill
	stp	q1, q1, [sp, #352]              ; 32-byte Folded Spill
	stp	q1, q1, [sp, #320]              ; 32-byte Folded Spill
	stp	q1, q1, [sp, #288]              ; 32-byte Folded Spill
	stp	q1, q1, [sp, #256]              ; 32-byte Folded Spill
	stp	q1, q1, [sp, #224]              ; 32-byte Folded Spill
	stp	q1, q1, [sp, #192]              ; 32-byte Folded Spill
	stp	q1, q1, [sp, #160]              ; 32-byte Folded Spill
	stp	q1, q1, [sp, #128]              ; 32-byte Folded Spill
	stp	q1, q1, [sp, #96]               ; 32-byte Folded Spill
	stp	q1, q1, [sp, #64]               ; 32-byte Folded Spill
	stp	q0, q0, [sp, #16]               ; 32-byte Folded Spill
LBB0_3:                                 ; %L49
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_4 Depth 2
	mov	x12, x10
	mov	w13, #128                       ; =0x80
LBB0_4:                                 ; %L185
                                        ;   Parent Loop BB0_3 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	ldr	q0, [x12, #16]
	ldr	q2, [sp, #32]                   ; 16-byte Folded Reload
	fadd.2d	v2, v2, v0
	str	q2, [sp, #32]                   ; 16-byte Folded Spill
	ldr	q0, [x12]
	fadd.2d	v1, v1, v0
	str	q1, [sp]                        ; 16-byte Folded Spill
	ldp	q0, q1, [x12, #32]
	fadd.2d	v15, v15, v1
	fadd.2d	v14, v14, v0
	ldp	q0, q1, [x12, #64]
	fadd.2d	v13, v13, v1
	fadd.2d	v12, v12, v0
	ldp	q0, q1, [x12, #96]
	fadd.2d	v11, v11, v1
	fadd.2d	v10, v10, v0
	ldp	q0, q1, [x12, #128]
	fadd.2d	v9, v9, v1
	fadd.2d	v8, v8, v0
	ldp	q0, q1, [x12, #160]
	fadd.2d	v31, v31, v1
	fadd.2d	v30, v30, v0
	ldp	q0, q1, [x12, #192]
	fadd.2d	v29, v29, v1
	fadd.2d	v28, v28, v0
	ldp	q0, q1, [x12, #224]
	fadd.2d	v27, v27, v1
	fadd.2d	v26, v26, v0
	ldp	q0, q1, [x12, #256]
	fadd.2d	v25, v25, v1
	fadd.2d	v24, v24, v0
	ldp	q0, q1, [x12, #288]
	fadd.2d	v23, v23, v1
	fadd.2d	v22, v22, v0
	ldp	q0, q1, [x12, #320]
	fadd.2d	v21, v21, v1
	fadd.2d	v20, v20, v0
	ldp	q0, q1, [x12, #352]
	fadd.2d	v19, v19, v1
	fadd.2d	v18, v18, v0
	ldp	q0, q1, [x12, #384]
	fadd.2d	v17, v17, v1
	fadd.2d	v16, v16, v0
	ldp	q0, q1, [x12, #416]
	fadd.2d	v7, v7, v1
	fadd.2d	v6, v6, v0
	ldp	q0, q1, [x12, #448]
	fadd.2d	v5, v5, v1
	fadd.2d	v4, v4, v0
	ldp	q0, q1, [x12, #480]
	fadd.2d	v3, v3, v1
	ldr	q1, [sp, #16]                   ; 16-byte Folded Reload
	fadd.2d	v1, v1, v0
	str	q1, [sp, #16]                   ; 16-byte Folded Spill
	ldp	q0, q2, [x12, #512]
	ldr	q1, [sp, #64]                   ; 16-byte Folded Reload
	fadd.2d	v1, v1, v2
	str	q1, [sp, #64]                   ; 16-byte Folded Spill
	ldr	q1, [sp, #80]                   ; 16-byte Folded Reload
	fadd.2d	v2, v1, v0
	ldr	q0, [x12, #560]
	ldr	q1, [sp, #96]                   ; 16-byte Folded Reload
	fadd.2d	v1, v1, v0
	stp	q2, q1, [sp, #80]               ; 32-byte Folded Spill
	ldr	q0, [x12, #544]
	ldr	q1, [sp, #112]                  ; 16-byte Folded Reload
	fadd.2d	v2, v1, v0
	ldr	q0, [x12, #592]
	ldr	q1, [sp, #128]                  ; 16-byte Folded Reload
	fadd.2d	v1, v1, v0
	stp	q2, q1, [sp, #112]              ; 32-byte Folded Spill
	ldr	q0, [x12, #576]
	ldr	q1, [sp, #144]                  ; 16-byte Folded Reload
	fadd.2d	v2, v1, v0
	ldr	q0, [x12, #624]
	ldr	q1, [sp, #160]                  ; 16-byte Folded Reload
	fadd.2d	v1, v1, v0
	stp	q2, q1, [sp, #144]              ; 32-byte Folded Spill
	ldr	q0, [x12, #608]
	ldr	q1, [sp, #176]                  ; 16-byte Folded Reload
	fadd.2d	v2, v1, v0
	ldr	q0, [x12, #656]
	ldr	q1, [sp, #192]                  ; 16-byte Folded Reload
	fadd.2d	v1, v1, v0
	stp	q2, q1, [sp, #176]              ; 32-byte Folded Spill
	ldr	q0, [x12, #640]
	ldr	q1, [sp, #208]                  ; 16-byte Folded Reload
	fadd.2d	v2, v1, v0
	ldr	q0, [x12, #688]
	ldr	q1, [sp, #224]                  ; 16-byte Folded Reload
	fadd.2d	v1, v1, v0
	stp	q2, q1, [sp, #208]              ; 32-byte Folded Spill
	ldr	q0, [x12, #672]
	ldr	q1, [sp, #240]                  ; 16-byte Folded Reload
	fadd.2d	v2, v1, v0
	ldr	q0, [x12, #720]
	ldr	q1, [sp, #256]                  ; 16-byte Folded Reload
	fadd.2d	v1, v1, v0
	stp	q2, q1, [sp, #240]              ; 32-byte Folded Spill
	ldr	q0, [x12, #704]
	ldr	q1, [sp, #272]                  ; 16-byte Folded Reload
	fadd.2d	v2, v1, v0
	ldr	q0, [x12, #752]
	ldr	q1, [sp, #288]                  ; 16-byte Folded Reload
	fadd.2d	v1, v1, v0
	stp	q2, q1, [sp, #272]              ; 32-byte Folded Spill
	ldr	q0, [x12, #736]
	ldr	q1, [sp, #304]                  ; 16-byte Folded Reload
	fadd.2d	v2, v1, v0
	ldr	q0, [x12, #784]
	ldr	q1, [sp, #320]                  ; 16-byte Folded Reload
	fadd.2d	v1, v1, v0
	stp	q2, q1, [sp, #304]              ; 32-byte Folded Spill
	ldr	q0, [x12, #768]
	ldr	q1, [sp, #336]                  ; 16-byte Folded Reload
	fadd.2d	v2, v1, v0
	ldr	q0, [x12, #816]
	ldr	q1, [sp, #352]                  ; 16-byte Folded Reload
	fadd.2d	v1, v1, v0
	stp	q2, q1, [sp, #336]              ; 32-byte Folded Spill
	ldr	q0, [x12, #800]
	ldr	q1, [sp, #368]                  ; 16-byte Folded Reload
	fadd.2d	v1, v1, v0
	str	q1, [sp, #368]                  ; 16-byte Folded Spill
	ldp	q0, q2, [x12, #832]
	ldur	q1, [x29, #-256]                ; 16-byte Folded Reload
	fadd.2d	v1, v1, v2
	stur	q1, [x29, #-256]                ; 16-byte Folded Spill
	ldur	q1, [x29, #-240]                ; 16-byte Folded Reload
	fadd.2d	v2, v1, v0
	ldr	q0, [x12, #880]
	ldur	q1, [x29, #-224]                ; 16-byte Folded Reload
	fadd.2d	v1, v1, v0
	stp	q2, q1, [x29, #-240]            ; 32-byte Folded Spill
	ldr	q0, [x12, #864]
	ldur	q1, [x29, #-208]                ; 16-byte Folded Reload
	fadd.2d	v2, v1, v0
	ldr	q0, [x12, #912]
	ldur	q1, [x29, #-192]                ; 16-byte Folded Reload
	fadd.2d	v1, v1, v0
	stp	q2, q1, [x29, #-208]            ; 32-byte Folded Spill
	ldr	q0, [x12, #896]
	ldur	q1, [x29, #-176]                ; 16-byte Folded Reload
	fadd.2d	v2, v1, v0
	ldr	q0, [x12, #944]
	ldur	q1, [x29, #-160]                ; 16-byte Folded Reload
	fadd.2d	v1, v1, v0
	stp	q2, q1, [x29, #-176]            ; 32-byte Folded Spill
	ldr	q0, [x12, #928]
	ldur	q1, [x29, #-144]                ; 16-byte Folded Reload
	fadd.2d	v2, v1, v0
	ldr	q0, [x12, #976]
	ldur	q1, [x29, #-128]                ; 16-byte Folded Reload
	fadd.2d	v1, v1, v0
	stp	q2, q1, [x29, #-144]            ; 32-byte Folded Spill
	ldr	q0, [x12, #960]
	ldur	q1, [x29, #-112]                ; 16-byte Folded Reload
	fadd.2d	v2, v1, v0
	ldr	q0, [x12, #1008]
	ldur	q1, [x29, #-96]                 ; 16-byte Folded Reload
	fadd.2d	v1, v1, v0
	stp	q2, q1, [x29, #-112]            ; 32-byte Folded Spill
	ldr	q0, [x12, #992]
	mov.16b	v1, v15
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
	mov.16b	v16, v7
	mov.16b	v7, v6
	mov.16b	v6, v5
	ldr	q2, [sp, #48]                   ; 16-byte Folded Reload
	fadd.2d	v2, v2, v0
	str	q2, [sp, #48]                   ; 16-byte Folded Spill
	mov.16b	v5, v6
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
	mov.16b	v15, v1
	ldr	q1, [sp]                        ; 16-byte Folded Reload
	add	x13, x13, #128
	add	x12, x12, #1024
	cmp	x13, x8
	b.le	LBB0_4
; %bb.5:                                ; %L114.L291_crit_edge
                                        ;   in Loop: Header=BB0_3 Depth=1
	add	x12, x11, #1
	cmp	x11, x9
	mov	x11, x12
	b.ne	LBB0_3
	b	LBB0_7
LBB0_6:
	str	q0, [sp, #48]                   ; 16-byte Folded Spill
	movi.2d	v1, #0000000000000000
	stp	q1, q1, [x29, #-112]            ; 32-byte Folded Spill
	stp	q1, q1, [x29, #-144]            ; 32-byte Folded Spill
	stp	q1, q1, [x29, #-176]            ; 32-byte Folded Spill
	stp	q1, q1, [x29, #-208]            ; 32-byte Folded Spill
	stp	q1, q1, [x29, #-240]            ; 32-byte Folded Spill
	stur	q1, [x29, #-256]                ; 16-byte Folded Spill
	stp	q1, q1, [sp, #352]              ; 32-byte Folded Spill
	stp	q1, q1, [sp, #320]              ; 32-byte Folded Spill
	stp	q1, q1, [sp, #288]              ; 32-byte Folded Spill
	stp	q1, q1, [sp, #256]              ; 32-byte Folded Spill
	stp	q1, q1, [sp, #224]              ; 32-byte Folded Spill
	stp	q1, q1, [sp, #192]              ; 32-byte Folded Spill
	stp	q1, q1, [sp, #160]              ; 32-byte Folded Spill
	stp	q1, q1, [sp, #128]              ; 32-byte Folded Spill
	stp	q1, q1, [sp, #96]               ; 32-byte Folded Spill
	stp	q1, q1, [sp, #64]               ; 32-byte Folded Spill
	str	q0, [sp, #16]                   ; 16-byte Folded Spill
	movi.2d	v3, #0000000000000000
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	movi.2d	v6, #0000000000000000
	movi.2d	v7, #0000000000000000
	movi.2d	v16, #0000000000000000
	movi.2d	v17, #0000000000000000
	movi.2d	v18, #0000000000000000
	movi.2d	v19, #0000000000000000
	movi.2d	v20, #0000000000000000
	movi.2d	v21, #0000000000000000
	movi.2d	v22, #0000000000000000
	movi.2d	v23, #0000000000000000
	movi.2d	v24, #0000000000000000
	movi.2d	v25, #0000000000000000
	movi.2d	v26, #0000000000000000
	movi.2d	v27, #0000000000000000
	movi.2d	v28, #0000000000000000
	movi.2d	v29, #0000000000000000
	movi.2d	v30, #0000000000000000
	movi.2d	v31, #0000000000000000
	movi.2d	v8, #0000000000000000
	movi.2d	v9, #0000000000000000
	movi.2d	v10, #0000000000000000
	movi.2d	v11, #0000000000000000
	movi.2d	v12, #0000000000000000
	movi.2d	v13, #0000000000000000
	movi.2d	v14, #0000000000000000
	movi.2d	v15, #0000000000000000
	str	q0, [sp, #32]                   ; 16-byte Folded Spill
LBB0_7:                                 ; %L301
	fadd.2d	v0, v14, v1
	mov.16b	v14, v13
	mov.16b	v13, v12
	ldr	q1, [sp, #32]                   ; 16-byte Folded Reload
	fadd.2d	v12, v15, v1
	mov.16b	v1, v11
	fadd.2d	v11, v14, v12
	fadd.2d	v0, v13, v0
	fadd.2d	v0, v10, v0
	mov.16b	v10, v9
	mov.16b	v9, v8
	fadd.2d	v8, v1, v11
	mov.16b	v1, v31
	fadd.2d	v31, v10, v8
	fadd.2d	v0, v9, v0
	fadd.2d	v0, v30, v0
	mov.16b	v30, v29
	mov.16b	v29, v28
	fadd.2d	v28, v1, v31
	mov.16b	v1, v27
	fadd.2d	v27, v30, v28
	fadd.2d	v0, v29, v0
	fadd.2d	v0, v26, v0
	mov.16b	v26, v25
	mov.16b	v25, v24
	fadd.2d	v24, v1, v27
	mov.16b	v1, v23
	fadd.2d	v23, v26, v24
	fadd.2d	v0, v25, v0
	fadd.2d	v0, v22, v0
	mov.16b	v22, v21
	mov.16b	v21, v20
	fadd.2d	v20, v1, v23
	mov.16b	v1, v19
	fadd.2d	v19, v22, v20
	fadd.2d	v0, v21, v0
	fadd.2d	v0, v18, v0
	mov.16b	v18, v17
	mov.16b	v17, v16
	fadd.2d	v16, v1, v19
	mov.16b	v1, v7
	fadd.2d	v7, v18, v16
	fadd.2d	v0, v17, v0
	fadd.2d	v0, v6, v0
	mov.16b	v6, v5
	mov.16b	v5, v4
	fadd.2d	v4, v1, v7
	mov.16b	v1, v3
	fadd.2d	v3, v6, v4
	fadd.2d	v0, v5, v0
	ldr	q2, [sp, #16]                   ; 16-byte Folded Reload
	fadd.2d	v0, v2, v0
	fadd.2d	v1, v1, v3
	ldp	q3, q2, [sp, #64]               ; 32-byte Folded Reload
	fadd.2d	v1, v3, v1
	fadd.2d	v0, v2, v0
	ldp	q2, q3, [sp, #96]               ; 32-byte Folded Reload
	fadd.2d	v0, v3, v0
	fadd.2d	v1, v2, v1
	ldp	q3, q2, [sp, #128]              ; 32-byte Folded Reload
	fadd.2d	v1, v3, v1
	fadd.2d	v0, v2, v0
	ldp	q2, q3, [sp, #160]              ; 32-byte Folded Reload
	fadd.2d	v0, v3, v0
	fadd.2d	v1, v2, v1
	ldp	q3, q2, [sp, #192]              ; 32-byte Folded Reload
	fadd.2d	v1, v3, v1
	fadd.2d	v0, v2, v0
	ldp	q2, q3, [sp, #224]              ; 32-byte Folded Reload
	fadd.2d	v0, v3, v0
	fadd.2d	v1, v2, v1
	ldp	q3, q2, [sp, #256]              ; 32-byte Folded Reload
	fadd.2d	v1, v3, v1
	fadd.2d	v0, v2, v0
	ldp	q2, q3, [sp, #288]              ; 32-byte Folded Reload
	fadd.2d	v0, v3, v0
	fadd.2d	v1, v2, v1
	ldp	q3, q2, [sp, #320]              ; 32-byte Folded Reload
	fadd.2d	v1, v3, v1
	fadd.2d	v0, v2, v0
	ldp	q2, q3, [sp, #352]              ; 32-byte Folded Reload
	fadd.2d	v0, v3, v0
	fadd.2d	v1, v2, v1
	ldp	q3, q2, [x29, #-256]            ; 32-byte Folded Reload
	fadd.2d	v1, v3, v1
	fadd.2d	v0, v2, v0
	ldp	q2, q3, [x29, #-224]            ; 32-byte Folded Reload
	fadd.2d	v0, v3, v0
	fadd.2d	v1, v2, v1
	ldp	q3, q2, [x29, #-192]            ; 32-byte Folded Reload
	fadd.2d	v1, v3, v1
	fadd.2d	v0, v2, v0
	ldp	q2, q3, [x29, #-160]            ; 32-byte Folded Reload
	fadd.2d	v0, v3, v0
	fadd.2d	v1, v2, v1
	ldp	q3, q2, [x29, #-128]            ; 32-byte Folded Reload
	fadd.2d	v1, v3, v1
	fadd.2d	v0, v2, v0
	ldr	q2, [sp, #48]                   ; 16-byte Folded Reload
	fadd.2d	v0, v2, v0
	ldur	q2, [x29, #-96]                 ; 16-byte Folded Reload
	fadd.2d	v1, v2, v1
	fadd.2d	v0, v0, v1
	faddp.2d	d0, v0
	movi	d1, #0000000000000000
	fadd	d0, d0, d1
	add	sp, sp, #560
	ldp	x29, x30, [sp, #80]             ; 16-byte Folded Reload
	ldp	x28, x27, [sp, #64]             ; 16-byte Folded Reload
	ldp	d9, d8, [sp, #48]               ; 16-byte Folded Reload
	ldp	d11, d10, [sp, #32]             ; 16-byte Folded Reload
	ldp	d13, d12, [sp, #16]             ; 16-byte Folded Reload
	ldp	d15, d14, [sp], #96             ; 16-byte Folded Reload
	ret
                                        ; -- End function
	.section	__DATA,__const
	.p2align	3, 0x0                          ; @"+Core.Float64#8397"
"l_+Core.Float64#8397":
	.quad	"l_+Core.Float64#8397.jit"

.set "l_+Core.Float64#8397.jit", 4741214176
.subsections_via_symbols
