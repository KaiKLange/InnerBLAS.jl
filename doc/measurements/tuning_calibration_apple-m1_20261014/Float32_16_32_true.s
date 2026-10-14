	.build_version macos, 14, 0
	.section	__TEXT,__text,regular,pure_instructions
	.globl	_julia_load_chains_5936         ; -- Begin function julia_load_chains_5936
	.p2align	2
_julia_load_chains_5936:                ; @julia_load_chains_5936
; Function Signature: load_chains(Type{SIMD.Vec{4, Float32}}, Array{Float32, 1}, Int64, Base.Val{32}, Base.Val{true})
; %bb.0:                                ; %top
	;DEBUG_VALUE: load_chains:x <- [$x0+0]
	;DEBUG_VALUE: load_chains:x <- [$x0+0]
	;DEBUG_VALUE: load_chains:reps <- $x1
	;DEBUG_VALUE: load_chains:reps <- $x1
	sub	sp, sp, #304
	stp	d15, d14, [sp, #208]            ; 16-byte Folded Spill
	stp	d13, d12, [sp, #224]            ; 16-byte Folded Spill
	stp	d11, d10, [sp, #240]            ; 16-byte Folded Spill
	stp	d9, d8, [sp, #256]              ; 16-byte Folded Spill
	stp	x28, x27, [sp, #272]            ; 16-byte Folded Spill
	stp	x29, x30, [sp, #288]            ; 16-byte Folded Spill
	add	x29, sp, #288
	movi.2d	v0, #0000000000000000
	movi.2d	v1, #0000000000000000
	cmp	x1, #1
	b.lt	LBB0_6
; %bb.1:                                ; %L49.preheader
	ldr	x8, [x0, #16]
	movi.2d	v2, #0000000000000000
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
	movi.2d	v3, #0000000000000000
	stur	q3, [x29, #-128]                ; 16-byte Folded Spill
	stp	q3, q3, [sp, #128]              ; 32-byte Folded Spill
	stp	q3, q3, [sp, #96]               ; 32-byte Folded Spill
	stp	q3, q3, [sp, #64]               ; 32-byte Folded Spill
	stp	q3, q3, [sp, #32]               ; 32-byte Folded Spill
	stp	q3, q3, [sp]                    ; 32-byte Folded Spill
	stur	q3, [x29, #-112]                ; 16-byte Folded Spill
	cmp	x8, #128
	b.lt	LBB0_7
; %bb.2:                                ; %L49.preheader1
	bic	x9, x1, x1, asr #63
	ldr	x10, [x0]
	add	x10, x10, #256
	mov	w11, #1                         ; =0x1
	stur	q3, [x29, #-128]                ; 16-byte Folded Spill
	stp	q3, q3, [sp, #128]              ; 32-byte Folded Spill
	stp	q3, q3, [sp, #96]               ; 32-byte Folded Spill
	stp	q3, q3, [sp, #64]               ; 32-byte Folded Spill
	stp	q3, q3, [sp, #32]               ; 32-byte Folded Spill
	stp	q3, q3, [sp]                    ; 32-byte Folded Spill
	stur	q3, [x29, #-112]                ; 16-byte Folded Spill
LBB0_3:                                 ; %L49
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_4 Depth 2
	stur	q1, [x29, #-96]                 ; 16-byte Folded Spill
	mov	x12, x10
	mov	w13, #128                       ; =0x80
	mov.16b	v29, v2
	mov.16b	v2, v4
	mov.16b	v4, v5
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
	ldp	q28, q3, [x29, #-128]           ; 32-byte Folded Reload
	ldp	q31, q30, [sp, #128]            ; 32-byte Folded Reload
	ldp	q9, q8, [sp, #96]               ; 32-byte Folded Reload
	ldp	q11, q10, [sp, #64]             ; 32-byte Folded Reload
	ldp	q13, q12, [sp, #32]             ; 32-byte Folded Reload
	ldp	q15, q14, [sp]                  ; 32-byte Folded Reload
LBB0_4:                                 ; %L185
                                        ;   Parent Loop BB0_3 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	stur	q0, [x29, #-128]                ; 16-byte Folded Spill
	ldp	q0, q1, [x12, #-256]
	add.4s	v3, v0, v3
	stur	q3, [x29, #-112]                ; 16-byte Folded Spill
	add.4s	v3, v1, v15
	ldp	q0, q1, [x12, #-224]
	add.4s	v15, v0, v14
	add.4s	v13, v1, v13
	ldp	q0, q1, [x12, #-192]
	add.4s	v12, v0, v12
	add.4s	v11, v1, v11
	ldp	q0, q1, [x12, #-160]
	add.4s	v10, v0, v10
	add.4s	v9, v1, v9
	ldp	q0, q1, [x12, #-128]
	add.4s	v8, v0, v8
	add.4s	v31, v1, v31
	ldp	q0, q1, [x12, #-96]
	add.4s	v30, v0, v30
	add.4s	v28, v1, v28
	ldp	q0, q1, [x12, #-64]
	add.4s	v27, v0, v27
	add.4s	v26, v1, v26
	ldp	q0, q1, [x12, #-32]
	add.4s	v25, v0, v25
	add.4s	v24, v1, v24
	ldp	q0, q1, [x12]
	add.4s	v23, v0, v23
	add.4s	v22, v1, v22
	ldp	q0, q1, [x12, #32]
	add.4s	v21, v0, v21
	add.4s	v20, v1, v20
	ldp	q0, q1, [x12, #64]
	add.4s	v19, v0, v19
	add.4s	v18, v1, v18
	ldp	q0, q1, [x12, #96]
	add.4s	v17, v0, v17
	add.4s	v16, v1, v16
	ldp	q0, q1, [x12, #128]
	add.4s	v7, v0, v7
	add.4s	v6, v1, v6
	ldp	q0, q1, [x12, #160]
	add.4s	v5, v0, v5
	add.4s	v4, v1, v4
	ldp	q0, q1, [x12, #192]
	add.4s	v2, v0, v2
	add.4s	v29, v1, v29
	ldp	q0, q1, [x12, #224]
	mov.16b	v14, v13
	mov.16b	v13, v12
	mov.16b	v12, v11
	mov.16b	v11, v10
	mov.16b	v10, v9
	mov.16b	v9, v8
	mov.16b	v8, v31
	mov.16b	v31, v30
	mov.16b	v30, v28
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
	mov.16b	v5, v4
	mov.16b	v4, v2
	mov.16b	v2, v29
	ldur	q29, [x29, #-96]                ; 16-byte Folded Reload
	add.4s	v29, v0, v29
	stur	q29, [x29, #-96]                ; 16-byte Folded Spill
	mov.16b	v29, v2
	mov.16b	v2, v4
	mov.16b	v4, v5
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
	mov.16b	v28, v30
	mov.16b	v30, v31
	mov.16b	v31, v8
	mov.16b	v8, v9
	mov.16b	v9, v10
	mov.16b	v10, v11
	mov.16b	v11, v12
	mov.16b	v12, v13
	mov.16b	v13, v14
	mov.16b	v14, v15
	mov.16b	v15, v3
	ldp	q0, q3, [x29, #-128]            ; 32-byte Folded Reload
	add.4s	v0, v1, v0
	add	x13, x13, #128
	add	x12, x12, #512
	cmp	x13, x8
	b.le	LBB0_4
; %bb.5:                                ; %L114.L291_crit_edge
                                        ;   in Loop: Header=BB0_3 Depth=1
	stp	q15, q14, [sp]                  ; 32-byte Folded Spill
	stp	q13, q12, [sp, #32]             ; 32-byte Folded Spill
	stp	q11, q10, [sp, #64]             ; 32-byte Folded Spill
	stp	q9, q8, [sp, #96]               ; 32-byte Folded Spill
	stp	q31, q30, [sp, #128]            ; 32-byte Folded Spill
	stur	q28, [x29, #-128]               ; 16-byte Folded Spill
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
	mov.16b	v5, v4
	mov.16b	v4, v2
	mov.16b	v2, v29
	ldur	q1, [x29, #-96]                 ; 16-byte Folded Reload
	add	x12, x11, #1
	cmp	x11, x9
	mov	x11, x12
	b.ne	LBB0_3
	b	LBB0_7
LBB0_6:
	movi.2d	v2, #0000000000000000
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
	movi.2d	v3, #0000000000000000
	stur	q3, [x29, #-128]                ; 16-byte Folded Spill
	stp	q3, q3, [sp, #128]              ; 32-byte Folded Spill
	stp	q3, q3, [sp, #96]               ; 32-byte Folded Spill
	stp	q3, q3, [sp, #64]               ; 32-byte Folded Spill
	stp	q3, q3, [sp, #32]               ; 32-byte Folded Spill
	stp	q3, q3, [sp]                    ; 32-byte Folded Spill
	stur	q3, [x29, #-112]                ; 16-byte Folded Spill
LBB0_7:                                 ; %L301
	add.4s	v0, v1, v0
	add.4s	v1, v2, v4
	add.4s	v0, v0, v1
	add.4s	v1, v5, v6
	add.4s	v1, v1, v7
	add.4s	v0, v0, v1
	add.4s	v1, v16, v17
	add.4s	v1, v1, v18
	add.4s	v1, v1, v19
	add.4s	v0, v0, v1
	add.4s	v1, v20, v21
	add.4s	v1, v1, v22
	add.4s	v1, v1, v23
	add.4s	v1, v1, v24
	add.4s	v0, v0, v1
	add.4s	v1, v25, v26
	add.4s	v1, v1, v27
	add.4s	v1, v1, v28
	ldur	q2, [x29, #-128]                ; 16-byte Folded Reload
	add.4s	v1, v1, v2
	ldr	q2, [sp, #144]                  ; 16-byte Folded Reload
	add.4s	v1, v1, v2
	add.4s	v0, v0, v1
	ldp	q2, q1, [sp, #112]              ; 32-byte Folded Reload
	add.4s	v1, v1, v2
	ldp	q2, q3, [sp, #80]               ; 32-byte Folded Reload
	add.4s	v1, v1, v3
	add.4s	v1, v1, v2
	ldp	q2, q3, [sp, #48]               ; 32-byte Folded Reload
	add.4s	v1, v1, v3
	add.4s	v1, v1, v2
	ldr	q2, [sp, #32]                   ; 16-byte Folded Reload
	add.4s	v1, v1, v2
	add.4s	v0, v0, v1
	ldp	q2, q1, [sp]                    ; 32-byte Folded Reload
	add.4s	v1, v1, v2
	ldur	q2, [x29, #-112]                ; 16-byte Folded Reload
	add.4s	v1, v1, v2
	add.4s	v0, v0, v1
	addv.4s	s0, v0
	fmov	w0, s0
	ldp	x29, x30, [sp, #288]            ; 16-byte Folded Reload
	ldp	x28, x27, [sp, #272]            ; 16-byte Folded Reload
	ldp	d9, d8, [sp, #256]              ; 16-byte Folded Reload
	ldp	d11, d10, [sp, #240]            ; 16-byte Folded Reload
	ldp	d13, d12, [sp, #224]            ; 16-byte Folded Reload
	ldp	d15, d14, [sp, #208]            ; 16-byte Folded Reload
	add	sp, sp, #304
	ret
                                        ; -- End function
.subsections_via_symbols
