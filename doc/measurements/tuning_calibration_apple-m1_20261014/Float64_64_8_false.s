	.build_version macos, 14, 0
	.section	__TEXT,__text,regular,pure_instructions
	.globl	_julia_load_chains_10291        ; -- Begin function julia_load_chains_10291
	.p2align	2
_julia_load_chains_10291:               ; @julia_load_chains_10291
; Function Signature: load_chains(Type{SIMD.Vec{8, Float64}}, Array{Float64, 1}, Int64, Base.Val{8}, Base.Val{false})
; %bb.0:                                ; %top
	;DEBUG_VALUE: load_chains:x <- [$x0+0]
	;DEBUG_VALUE: load_chains:x <- [$x0+0]
	;DEBUG_VALUE: load_chains:reps <- $x1
	;DEBUG_VALUE: load_chains:reps <- $x1
	sub	sp, sp, #464
	stp	d15, d14, [sp, #368]            ; 16-byte Folded Spill
	stp	d13, d12, [sp, #384]            ; 16-byte Folded Spill
	stp	d11, d10, [sp, #400]            ; 16-byte Folded Spill
	stp	d9, d8, [sp, #416]              ; 16-byte Folded Spill
	stp	x28, x27, [sp, #432]            ; 16-byte Folded Spill
	stp	x29, x30, [sp, #448]            ; 16-byte Folded Spill
	add	x29, sp, #448
	cmp	x1, #1
	b.lt	LBB0_3
; %bb.1:                                ; %L25.preheader
	ldr	x8, [x0, #16]
	movi.2d	v0, #0000000000000000
	cmp	x8, #64
	b.ge	LBB0_4
; %bb.2:
	stur	q0, [x29, #-96]                 ; 16-byte Folded Spill
	stp	q0, q0, [x29, #-144]            ; 32-byte Folded Spill
	stp	q0, q0, [x29, #-176]            ; 32-byte Folded Spill
	stp	q0, q0, [x29, #-208]            ; 32-byte Folded Spill
	stp	q0, q0, [sp, #208]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #176]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #144]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #112]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #80]               ; 32-byte Folded Spill
	stp	q0, q0, [sp, #48]               ; 32-byte Folded Spill
	movi.2d	v29, #0000000000000000
	movi.2d	v30, #0000000000000000
	movi.2d	v31, #0000000000000000
	movi.2d	v8, #0000000000000000
	movi.2d	v9, #0000000000000000
	movi.2d	v10, #0000000000000000
	movi.2d	v1, #0000000000000000
	stp	q1, q0, [sp, #16]               ; 32-byte Folded Spill
	movi.2d	v12, #0000000000000000
	movi.2d	v13, #0000000000000000
	movi.2d	v14, #0000000000000000
	str	q1, [sp]                        ; 16-byte Folded Spill
	b	LBB0_8
LBB0_3:
	movi.2d	v0, #0000000000000000
	stur	q0, [x29, #-96]                 ; 16-byte Folded Spill
	stp	q0, q0, [x29, #-144]            ; 32-byte Folded Spill
	stp	q0, q0, [x29, #-176]            ; 32-byte Folded Spill
	stp	q0, q0, [x29, #-208]            ; 32-byte Folded Spill
	stp	q0, q0, [sp, #208]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #176]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #144]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #112]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #80]               ; 32-byte Folded Spill
	stp	q0, q0, [sp, #48]               ; 32-byte Folded Spill
	movi.2d	v29, #0000000000000000
	movi.2d	v30, #0000000000000000
	movi.2d	v31, #0000000000000000
	movi.2d	v8, #0000000000000000
	movi.2d	v9, #0000000000000000
	movi.2d	v10, #0000000000000000
	movi.2d	v1, #0000000000000000
	stp	q1, q0, [sp, #16]               ; 32-byte Folded Spill
	movi.2d	v12, #0000000000000000
	movi.2d	v13, #0000000000000000
	movi.2d	v14, #0000000000000000
	str	q1, [sp]                        ; 16-byte Folded Spill
	b	LBB0_8
LBB0_4:                                 ; %L25.preheader1
	stur	q0, [x29, #-96]                 ; 16-byte Folded Spill
	stp	q0, q0, [x29, #-144]            ; 32-byte Folded Spill
	bic	x9, x1, x1, asr #63
	ldr	x10, [x0]
	add	x10, x10, #256
	stp	q0, q0, [x29, #-176]            ; 32-byte Folded Spill
	mov	w11, #1                         ; =0x1
	stp	q0, q0, [x29, #-208]            ; 32-byte Folded Spill
	stp	q0, q0, [sp, #208]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #176]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #144]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #112]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #80]               ; 32-byte Folded Spill
	stp	q0, q0, [sp, #48]               ; 32-byte Folded Spill
	movi.2d	v29, #0000000000000000
	movi.2d	v30, #0000000000000000
	movi.2d	v31, #0000000000000000
	movi.2d	v8, #0000000000000000
	movi.2d	v9, #0000000000000000
	movi.2d	v10, #0000000000000000
	movi.2d	v1, #0000000000000000
	stp	q1, q0, [sp, #16]               ; 32-byte Folded Spill
	movi.2d	v12, #0000000000000000
	movi.2d	v13, #0000000000000000
	movi.2d	v14, #0000000000000000
	str	q1, [sp]                        ; 16-byte Folded Spill
LBB0_5:                                 ; %L25
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_6 Depth 2
	mov	x12, x10
	mov	w13, #64                        ; =0x40
	ldp	q3, q2, [x29, #-144]            ; 32-byte Folded Reload
	ldp	q5, q4, [x29, #-176]            ; 32-byte Folded Reload
	ldp	q7, q6, [x29, #-208]            ; 32-byte Folded Reload
	ldp	q17, q16, [sp, #208]            ; 32-byte Folded Reload
	ldp	q19, q18, [sp, #176]            ; 32-byte Folded Reload
	ldp	q21, q20, [sp, #144]            ; 32-byte Folded Reload
	ldp	q23, q22, [sp, #112]            ; 32-byte Folded Reload
	ldp	q25, q24, [sp, #80]             ; 32-byte Folded Reload
	ldp	q27, q26, [sp, #48]             ; 32-byte Folded Reload
	mov.16b	v11, v29
	mov.16b	v29, v30
	mov.16b	v30, v31
	mov.16b	v31, v8
	mov.16b	v8, v9
	mov.16b	v9, v10
	ldp	q10, q28, [sp, #16]             ; 32-byte Folded Reload
	mov.16b	v15, v12
	mov.16b	v12, v13
	mov.16b	v13, v14
	ldr	q14, [sp]                       ; 16-byte Folded Reload
	mov.16b	v1, v0
LBB0_6:                                 ; %L65
                                        ;   Parent Loop BB0_5 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	ldur	q0, [x12, #-240]
	fadd.2d	v13, v13, v0
	ldur	q0, [x12, #-256]
	fadd.2d	v12, v12, v0
	ldur	q0, [x12, #-224]
	fadd.2d	v14, v14, v0
	ldur	q0, [x12, #-208]
	fadd.2d	v1, v1, v0
	stur	q1, [x29, #-112]                ; 16-byte Folded Spill
	ldp	q0, q1, [x12, #-192]
	fadd.2d	v9, v9, v1
	fadd.2d	v8, v8, v0
	ldp	q1, q0, [x12, #-160]
	fadd.2d	v10, v10, v1
	fadd.2d	v15, v15, v0
	ldp	q0, q1, [x12, #-128]
	fadd.2d	v29, v29, v1
	fadd.2d	v11, v11, v0
	ldp	q1, q0, [x12, #-96]
	fadd.2d	v30, v30, v1
	fadd.2d	v31, v31, v0
	ldp	q0, q1, [x12, #-64]
	fadd.2d	v26, v26, v1
	fadd.2d	v25, v25, v0
	ldp	q1, q0, [x12, #-32]
	fadd.2d	v27, v27, v1
	fadd.2d	v28, v28, v0
	ldp	q0, q1, [x12]
	fadd.2d	v22, v22, v1
	fadd.2d	v21, v21, v0
	ldp	q1, q0, [x12, #32]
	fadd.2d	v23, v23, v1
	fadd.2d	v24, v24, v0
	ldp	q0, q1, [x12, #64]
	fadd.2d	v18, v18, v1
	fadd.2d	v17, v17, v0
	ldp	q1, q0, [x12, #96]
	fadd.2d	v19, v19, v1
	fadd.2d	v20, v20, v0
	ldp	q0, q1, [x12, #128]
	fadd.2d	v6, v6, v1
	fadd.2d	v5, v5, v0
	ldp	q1, q0, [x12, #160]
	fadd.2d	v7, v7, v1
	fadd.2d	v16, v16, v0
	ldp	q0, q1, [x12, #192]
	fadd.2d	v2, v2, v1
	mov.16b	v1, v14
	mov.16b	v14, v13
	mov.16b	v13, v12
	mov.16b	v12, v15
	mov.16b	v15, v10
	mov.16b	v10, v9
	mov.16b	v9, v8
	mov.16b	v8, v31
	mov.16b	v31, v30
	mov.16b	v30, v29
	mov.16b	v29, v11
	mov.16b	v11, v28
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
	mov.16b	v4, v3
	mov.16b	v3, v2
	ldur	q2, [x29, #-96]                 ; 16-byte Folded Reload
	fadd.2d	v2, v2, v0
	stur	q2, [x29, #-96]                 ; 16-byte Folded Spill
	mov.16b	v2, v3
	mov.16b	v3, v4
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
	mov.16b	v28, v11
	mov.16b	v11, v29
	mov.16b	v29, v30
	mov.16b	v30, v31
	mov.16b	v31, v8
	mov.16b	v8, v9
	mov.16b	v9, v10
	mov.16b	v10, v15
	mov.16b	v15, v12
	mov.16b	v12, v13
	mov.16b	v13, v14
	mov.16b	v14, v1
	ldur	q1, [x29, #-112]                ; 16-byte Folded Reload
	ldr	q0, [x12, #224]
	fadd.2d	v3, v3, v0
	ldr	q0, [x12, #240]
	fadd.2d	v4, v4, v0
	add	x13, x13, #64
	add	x12, x12, #512
	cmp	x13, x8
	b.le	LBB0_6
; %bb.7:                                ; %L42.L99_crit_edge
                                        ;   in Loop: Header=BB0_5 Depth=1
	mov.16b	v0, v1
	stp	q14, q10, [sp]                  ; 32-byte Folded Spill
	mov.16b	v14, v13
	mov.16b	v13, v12
	mov.16b	v12, v15
	mov.16b	v10, v9
	mov.16b	v9, v8
	mov.16b	v8, v31
	mov.16b	v31, v30
	mov.16b	v30, v29
	mov.16b	v29, v11
	stp	q28, q27, [sp, #32]             ; 32-byte Folded Spill
	stp	q26, q25, [sp, #64]             ; 32-byte Folded Spill
	stp	q24, q23, [sp, #96]             ; 32-byte Folded Spill
	stp	q22, q21, [sp, #128]            ; 32-byte Folded Spill
	stp	q20, q19, [sp, #160]            ; 32-byte Folded Spill
	stp	q18, q17, [sp, #192]            ; 32-byte Folded Spill
	str	q16, [sp, #224]                 ; 16-byte Folded Spill
	stp	q7, q6, [x29, #-208]            ; 32-byte Folded Spill
	stp	q5, q4, [x29, #-176]            ; 32-byte Folded Spill
	stp	q3, q2, [x29, #-144]            ; 32-byte Folded Spill
	add	x12, x11, #1
	cmp	x11, x9
	mov	x11, x12
	b.ne	LBB0_5
LBB0_8:                                 ; %L109
	fadd.2d	v1, v10, v14
	fadd.2d	v3, v12, v0
	fadd.2d	v0, v9, v13
	ldp	q4, q2, [sp]                    ; 32-byte Folded Reload
	fadd.2d	v10, v2, v4
	fadd.2d	v2, v31, v10
	fadd.2d	v28, v29, v0
	fadd.2d	v31, v8, v3
	fadd.2d	v0, v30, v1
	ldr	q1, [sp, #64]                   ; 16-byte Folded Reload
	fadd.2d	v0, v1, v0
	ldr	q1, [sp, #32]                   ; 16-byte Folded Reload
	fadd.2d	v25, v1, v31
	ldr	q1, [sp, #80]                   ; 16-byte Folded Reload
	fadd.2d	v24, v1, v28
	ldr	q1, [sp, #48]                   ; 16-byte Folded Reload
	fadd.2d	v26, v1, v2
	ldr	q1, [sp, #112]                  ; 16-byte Folded Reload
	fadd.2d	v22, v1, v26
	ldr	q1, [sp, #144]                  ; 16-byte Folded Reload
	fadd.2d	v20, v1, v24
	ldr	q1, [sp, #96]                   ; 16-byte Folded Reload
	fadd.2d	v23, v1, v25
	ldr	q1, [sp, #128]                  ; 16-byte Folded Reload
	fadd.2d	v0, v1, v0
	ldr	q1, [sp, #192]                  ; 16-byte Folded Reload
	fadd.2d	v0, v1, v0
	ldr	q1, [sp, #160]                  ; 16-byte Folded Reload
	fadd.2d	v17, v1, v23
	ldr	q1, [sp, #208]                  ; 16-byte Folded Reload
	fadd.2d	v16, v1, v20
	ldr	q1, [sp, #176]                  ; 16-byte Folded Reload
	fadd.2d	v18, v1, v22
	ldur	q1, [x29, #-208]                ; 16-byte Folded Reload
	fadd.2d	v6, v1, v18
	ldur	q1, [x29, #-176]                ; 16-byte Folded Reload
	fadd.2d	v4, v1, v16
	ldr	q1, [sp, #224]                  ; 16-byte Folded Reload
	fadd.2d	v7, v1, v17
	ldur	q1, [x29, #-192]                ; 16-byte Folded Reload
	fadd.2d	v0, v1, v0
	ldp	q2, q1, [x29, #-144]            ; 32-byte Folded Reload
	fadd.2d	v0, v1, v0
	ldur	q1, [x29, #-160]                ; 16-byte Folded Reload
	fadd.2d	v1, v1, v7
	ldur	q3, [x29, #-96]                 ; 16-byte Folded Reload
	fadd.2d	v3, v3, v4
	fadd.2d	v2, v2, v6
	fadd.2d	v2, v3, v2
	fadd.2d	v0, v0, v1
	fadd.2d	v0, v2, v0
	faddp.2d	d0, v0
	movi	d1, #0000000000000000
	fadd	d0, d0, d1
	ldp	x29, x30, [sp, #448]            ; 16-byte Folded Reload
	ldp	x28, x27, [sp, #432]            ; 16-byte Folded Reload
	ldp	d9, d8, [sp, #416]              ; 16-byte Folded Reload
	ldp	d11, d10, [sp, #400]            ; 16-byte Folded Reload
	ldp	d13, d12, [sp, #384]            ; 16-byte Folded Reload
	ldp	d15, d14, [sp, #368]            ; 16-byte Folded Reload
	add	sp, sp, #464
	ret
                                        ; -- End function
	.section	__DATA,__const
	.p2align	3, 0x0                          ; @"+Core.Float64#10293"
"l_+Core.Float64#10293":
	.quad	"l_+Core.Float64#10293.jit"

.set "l_+Core.Float64#10293.jit", 4741214176
.subsections_via_symbols
