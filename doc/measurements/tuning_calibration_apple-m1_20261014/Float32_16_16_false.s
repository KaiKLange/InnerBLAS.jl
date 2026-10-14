	.build_version macos, 14, 0
	.section	__TEXT,__text,regular,pure_instructions
	.globl	_julia_load_chains_10182        ; -- Begin function julia_load_chains_10182
	.p2align	2
_julia_load_chains_10182:               ; @julia_load_chains_10182
; Function Signature: load_chains(Type{SIMD.Vec{4, Float32}}, Array{Float32, 1}, Int64, Base.Val{16}, Base.Val{false})
; %bb.0:                                ; %top
	;DEBUG_VALUE: load_chains:x <- [$x0+0]
	;DEBUG_VALUE: load_chains:x <- [$x0+0]
	;DEBUG_VALUE: load_chains:reps <- $x1
	;DEBUG_VALUE: load_chains:reps <- $x1
	movi.2d	v0, #0000000000000000
	movi.2d	v1, #0000000000000000
	cmp	x1, #1
	b.lt	LBB0_7
; %bb.1:                                ; %L33.preheader
	ldr	x8, [x0, #16]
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
	movi.2d	v21, #0000000000000000
	movi.2d	v22, #0000000000000000
	movi.2d	v23, #0000000000000000
	cmp	x8, #64
	b.lt	LBB0_8
; %bb.2:                                ; %L33.preheader1
	stp	x29, x30, [sp, #-16]!           ; 16-byte Folded Spill
	mov	x29, sp
	movi.2d	v0, #0000000000000000
	bic	x9, x1, x1, asr #63
	movi.2d	v1, #0000000000000000
	movi.2d	v2, #0000000000000000
	ldr	x10, [x0]
	add	x10, x10, #128
	movi.2d	v3, #0000000000000000
	mov	w11, #1                         ; =0x1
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
LBB0_3:                                 ; %L33
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_4 Depth 2
	mov	x12, x10
	mov	w13, #64                        ; =0x40
LBB0_4:                                 ; %L105
                                        ;   Parent Loop BB0_3 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	ldp	q24, q25, [x12, #-128]
	fadd.4s	v23, v23, v24
	fadd.4s	v22, v22, v25
	ldp	q24, q25, [x12, #-96]
	fadd.4s	v21, v21, v24
	fadd.4s	v20, v20, v25
	ldp	q24, q25, [x12, #-64]
	fadd.4s	v19, v19, v24
	fadd.4s	v18, v18, v25
	ldp	q24, q25, [x12, #-32]
	fadd.4s	v17, v17, v24
	fadd.4s	v16, v16, v25
	ldp	q24, q25, [x12]
	fadd.4s	v7, v7, v24
	fadd.4s	v6, v6, v25
	ldp	q24, q25, [x12, #32]
	fadd.4s	v5, v5, v24
	fadd.4s	v4, v4, v25
	ldp	q24, q25, [x12, #64]
	fadd.4s	v3, v3, v24
	fadd.4s	v2, v2, v25
	ldp	q24, q25, [x12, #96]
	fadd.4s	v1, v1, v24
	fadd.4s	v0, v0, v25
	add	x13, x13, #64
	add	x12, x12, #256
	cmp	x13, x8
	b.le	LBB0_4
; %bb.5:                                ; %L66.L163_crit_edge
                                        ;   in Loop: Header=BB0_3 Depth=1
	add	x12, x11, #1
	cmp	x11, x9
	mov	x11, x12
	b.ne	LBB0_3
; %bb.6:
	ldp	x29, x30, [sp], #16             ; 16-byte Folded Reload
	b	LBB0_8
LBB0_7:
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
	movi.2d	v21, #0000000000000000
	movi.2d	v22, #0000000000000000
	movi.2d	v23, #0000000000000000
LBB0_8:                                 ; %L173
	fadd.4s	v22, v22, v23
	fadd.4s	v21, v21, v22
	fadd.4s	v20, v20, v21
	fadd.4s	v19, v19, v20
	fadd.4s	v18, v18, v19
	fadd.4s	v17, v17, v18
	fadd.4s	v16, v16, v17
	fadd.4s	v7, v7, v16
	fadd.4s	v6, v6, v7
	fadd.4s	v5, v5, v6
	fadd.4s	v4, v4, v5
	fadd.4s	v3, v3, v4
	fadd.4s	v2, v2, v3
	fadd.4s	v1, v1, v2
	fadd.4s	v0, v0, v1
	faddp.4s	v0, v0, v0
	faddp.2s	s0, v0
	movi	d1, #0000000000000000
	fadd	s0, s0, s1
	ret
                                        ; -- End function
.subsections_via_symbols
