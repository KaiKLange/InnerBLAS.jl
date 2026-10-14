	.build_version macos, 14, 0
	.section	__TEXT,__text,regular,pure_instructions
	.globl	_julia_load_chains_6544         ; -- Begin function julia_load_chains_6544
	.p2align	2
_julia_load_chains_6544:                ; @julia_load_chains_6544
; Function Signature: load_chains(Type{SIMD.Vec{8, Float32}}, Array{Float32, 1}, Int64, Base.Val{16}, Base.Val{true})
; %bb.0:                                ; %top
	;DEBUG_VALUE: load_chains:x <- [$x0+0]
	;DEBUG_VALUE: load_chains:x <- [$x0+0]
	;DEBUG_VALUE: load_chains:reps <- $x1
	;DEBUG_VALUE: load_chains:reps <- $x1
	sub	sp, sp, #112
	stp	d15, d14, [sp, #32]             ; 16-byte Folded Spill
	stp	d13, d12, [sp, #48]             ; 16-byte Folded Spill
	stp	d11, d10, [sp, #64]             ; 16-byte Folded Spill
	stp	d9, d8, [sp, #80]               ; 16-byte Folded Spill
	stp	x29, x30, [sp, #96]             ; 16-byte Folded Spill
	add	x29, sp, #96
	movi.2d	v0, #0000000000000000
	cmp	x1, #1
	b.lt	LBB0_6
; %bb.1:                                ; %L33.preheader
	ldr	x8, [x0, #16]
	movi.2d	v1, #0000000000000000
	movi.2d	v2, #0000000000000000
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
	cmp	x8, #128
	b.lt	LBB0_7
; %bb.2:                                ; %L33.preheader1
	bic	x9, x1, x1, asr #63
	ldr	x10, [x0]
	add	x10, x10, #256
	mov	w11, #1                         ; =0x1
LBB0_3:                                 ; %L33
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_4 Depth 2
	mov	x12, x10
	mov	w13, #128                       ; =0x80
LBB0_4:                                 ; %L105
                                        ;   Parent Loop BB0_3 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	str	q0, [sp, #16]                   ; 16-byte Folded Spill
	ldur	q0, [x12, #-240]
	add.4s	v15, v0, v15
	str	q15, [sp]                       ; 16-byte Folded Spill
	ldur	q0, [x12, #-256]
	add.4s	v15, v0, v14
	ldur	q0, [x12, #-208]
	add.4s	v14, v0, v13
	ldur	q0, [x12, #-224]
	add.4s	v12, v0, v12
	ldur	q0, [x12, #-176]
	add.4s	v11, v0, v11
	ldur	q0, [x12, #-192]
	add.4s	v10, v0, v10
	ldur	q0, [x12, #-144]
	add.4s	v9, v0, v9
	ldur	q0, [x12, #-160]
	add.4s	v8, v0, v8
	ldur	q0, [x12, #-112]
	add.4s	v31, v0, v31
	ldur	q0, [x12, #-128]
	add.4s	v29, v0, v29
	ldur	q0, [x12, #-80]
	add.4s	v30, v0, v30
	ldur	q0, [x12, #-96]
	add.4s	v28, v0, v28
	ldur	q0, [x12, #-48]
	add.4s	v27, v0, v27
	ldur	q0, [x12, #-64]
	add.4s	v26, v0, v26
	ldur	q0, [x12, #-16]
	add.4s	v25, v0, v25
	ldur	q0, [x12, #-32]
	add.4s	v24, v0, v24
	ldr	q0, [x12, #16]
	add.4s	v23, v0, v23
	ldr	q0, [x12]
	add.4s	v21, v0, v21
	ldr	q0, [x12, #48]
	add.4s	v22, v0, v22
	ldr	q0, [x12, #32]
	add.4s	v20, v0, v20
	ldr	q0, [x12, #80]
	add.4s	v19, v0, v19
	ldr	q0, [x12, #64]
	add.4s	v18, v0, v18
	ldr	q0, [x12, #112]
	add.4s	v17, v0, v17
	ldr	q0, [x12, #96]
	add.4s	v16, v0, v16
	ldr	q0, [x12, #144]
	add.4s	v7, v0, v7
	ldr	q0, [x12, #128]
	add.4s	v6, v0, v6
	ldr	q0, [x12, #176]
	add.4s	v5, v0, v5
	ldr	q0, [x12, #160]
	add.4s	v4, v0, v4
	ldr	q0, [x12, #208]
	add.4s	v3, v0, v3
	ldr	q0, [x12, #192]
	add.4s	v2, v0, v2
	ldr	q0, [x12, #240]
	add.4s	v1, v0, v1
	ldr	q0, [x12, #224]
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
	mov.16b	v5, v4
	mov.16b	v4, v3
	mov.16b	v3, v2
	mov.16b	v2, v1
	ldr	q1, [sp, #16]                   ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #16]                   ; 16-byte Folded Spill
	mov.16b	v1, v2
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
	ldp	q15, q0, [sp]                   ; 32-byte Folded Reload
	add	x13, x13, #128
	add	x12, x12, #512
	cmp	x13, x8
	b.le	LBB0_4
; %bb.5:                                ; %L66.L163_crit_edge
                                        ;   in Loop: Header=BB0_3 Depth=1
	add	x12, x11, #1
	cmp	x11, x9
	mov	x11, x12
	b.ne	LBB0_3
	b	LBB0_7
LBB0_6:
	movi.2d	v1, #0000000000000000
	movi.2d	v2, #0000000000000000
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
LBB0_7:                                 ; %L173
	add.4s	v0, v2, v0
	add.4s	v1, v3, v1
	add.4s	v2, v4, v6
	add.4s	v0, v0, v2
	add.4s	v2, v5, v7
	add.4s	v1, v1, v2
	add.4s	v2, v16, v18
	add.4s	v3, v17, v19
	add.4s	v3, v3, v22
	add.4s	v1, v1, v3
	add.4s	v2, v2, v20
	add.4s	v0, v0, v2
	add.4s	v2, v23, v25
	add.4s	v3, v21, v24
	add.4s	v3, v3, v26
	add.4s	v2, v2, v27
	add.4s	v2, v2, v30
	add.4s	v1, v1, v2
	add.4s	v2, v3, v28
	add.4s	v0, v0, v2
	add.4s	v2, v31, v9
	add.4s	v3, v29, v8
	add.4s	v3, v3, v10
	add.4s	v2, v2, v11
	add.4s	v2, v2, v13
	add.4s	v3, v3, v12
	add.4s	v3, v3, v14
	add.4s	v0, v0, v3
	add.4s	v2, v2, v15
	add.4s	v1, v1, v2
	add.4s	v0, v0, v1
	addv.4s	s0, v0
	fmov	w0, s0
	ldp	x29, x30, [sp, #96]             ; 16-byte Folded Reload
	ldp	d9, d8, [sp, #80]               ; 16-byte Folded Reload
	ldp	d11, d10, [sp, #64]             ; 16-byte Folded Reload
	ldp	d13, d12, [sp, #48]             ; 16-byte Folded Reload
	ldp	d15, d14, [sp, #32]             ; 16-byte Folded Reload
	add	sp, sp, #112
	ret
                                        ; -- End function
.subsections_via_symbols
