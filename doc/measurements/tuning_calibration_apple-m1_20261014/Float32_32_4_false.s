	.build_version macos, 14, 0
	.section	__TEXT,__text,regular,pure_instructions
	.globl	_julia_load_chains_10824        ; -- Begin function julia_load_chains_10824
	.p2align	2
_julia_load_chains_10824:               ; @julia_load_chains_10824
; Function Signature: load_chains(Type{SIMD.Vec{8, Float32}}, Array{Float32, 1}, Int64, Base.Val{4}, Base.Val{false})
; %bb.0:                                ; %top
	;DEBUG_VALUE: load_chains:x <- [$x0+0]
	;DEBUG_VALUE: load_chains:x <- [$x0+0]
	;DEBUG_VALUE: load_chains:reps <- $x1
	;DEBUG_VALUE: load_chains:reps <- $x1
	movi.2d	v0, #0000000000000000
	cmp	x1, #1
	b.lt	LBB0_7
; %bb.1:                                ; %L21.preheader
	ldr	x8, [x0, #16]
	movi.2d	v1, #0000000000000000
	movi.2d	v2, #0000000000000000
	movi.2d	v3, #0000000000000000
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	movi.2d	v6, #0000000000000000
	movi.2d	v7, #0000000000000000
	cmp	x8, #32
	b.lt	LBB0_8
; %bb.2:                                ; %L21.preheader1
	stp	x29, x30, [sp, #-16]!           ; 16-byte Folded Spill
	mov	x29, sp
	bic	x9, x1, x1, asr #63
	movi.2d	v0, #0000000000000000
	movi.2d	v1, #0000000000000000
	ldr	x10, [x0]
	add	x10, x10, #64
	mov	w11, #1                         ; =0x1
	movi.2d	v2, #0000000000000000
	movi.2d	v3, #0000000000000000
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	movi.2d	v6, #0000000000000000
	movi.2d	v7, #0000000000000000
LBB0_3:                                 ; %L21
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_4 Depth 2
	mov	x12, x10
	mov	w13, #32                        ; =0x20
LBB0_4:                                 ; %L45
                                        ;   Parent Loop BB0_3 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	ldp	q16, q17, [x12, #-64]
	fadd.4s	v7, v7, v17
	fadd.4s	v6, v6, v16
	ldp	q16, q17, [x12, #-32]
	fadd.4s	v5, v5, v17
	fadd.4s	v4, v4, v16
	ldp	q16, q17, [x12]
	fadd.4s	v3, v3, v17
	fadd.4s	v2, v2, v16
	ldp	q16, q17, [x12, #32]
	fadd.4s	v1, v1, v17
	fadd.4s	v0, v0, v16
	add	x13, x13, #32
	add	x12, x12, #128
	cmp	x13, x8
	b.le	LBB0_4
; %bb.5:                                ; %L30.L67_crit_edge
                                        ;   in Loop: Header=BB0_3 Depth=1
	add	x12, x11, #1
	cmp	x11, x9
	mov	x11, x12
	b.ne	LBB0_3
; %bb.6:
	ldp	x29, x30, [sp], #16             ; 16-byte Folded Reload
	b	LBB0_8
LBB0_7:
	movi.2d	v1, #0000000000000000
	movi.2d	v2, #0000000000000000
	movi.2d	v3, #0000000000000000
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	movi.2d	v6, #0000000000000000
	movi.2d	v7, #0000000000000000
LBB0_8:                                 ; %L77
	fadd.4s	v4, v4, v6
	fadd.4s	v5, v5, v7
	fadd.4s	v3, v3, v5
	fadd.4s	v2, v2, v4
	fadd.4s	v0, v0, v2
	fadd.4s	v1, v1, v3
	fadd.4s	v0, v0, v1
	faddp.4s	v0, v0, v0
	faddp.2s	s0, v0
	movi	d1, #0000000000000000
	fadd	s0, s0, s1
	ret
                                        ; -- End function
.subsections_via_symbols
