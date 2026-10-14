	.build_version macos, 14, 0
	.section	__TEXT,__text,regular,pure_instructions
	.globl	_julia_load_chains_7196         ; -- Begin function julia_load_chains_7196
	.p2align	2
_julia_load_chains_7196:                ; @julia_load_chains_7196
; Function Signature: load_chains(Type{SIMD.Vec{2, Float64}}, Array{Float64, 1}, Int64, Base.Val{8}, Base.Val{true})
; %bb.0:                                ; %top
	;DEBUG_VALUE: load_chains:x <- [$x0+0]
	;DEBUG_VALUE: load_chains:x <- [$x0+0]
	;DEBUG_VALUE: load_chains:reps <- $x1
	;DEBUG_VALUE: load_chains:reps <- $x1
	movi.2d	v0, #0000000000000000
	movi.2d	v1, #0000000000000000
	cmp	x1, #1
	b.lt	LBB0_7
; %bb.1:                                ; %L25.preheader
	ldr	x8, [x0, #16]
	movi.2d	v2, #0000000000000000
	movi.2d	v3, #0000000000000000
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	movi.2d	v6, #0000000000000000
	movi.2d	v7, #0000000000000000
	cmp	x8, #16
	b.lt	LBB0_8
; %bb.2:                                ; %L25.preheader1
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
LBB0_3:                                 ; %L25
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_4 Depth 2
	mov	x12, x10
	mov	w13, #16                        ; =0x10
LBB0_4:                                 ; %L65
                                        ;   Parent Loop BB0_3 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	ldp	q16, q17, [x12, #-64]
	add.2d	v7, v16, v7
	add.2d	v6, v17, v6
	ldp	q16, q17, [x12, #-32]
	add.2d	v5, v16, v5
	add.2d	v4, v17, v4
	ldp	q16, q17, [x12]
	add.2d	v3, v16, v3
	add.2d	v2, v17, v2
	ldp	q16, q17, [x12, #32]
	add.2d	v1, v16, v1
	add.2d	v0, v17, v0
	add	x13, x13, #16
	add	x12, x12, #128
	cmp	x13, x8
	b.le	LBB0_4
; %bb.5:                                ; %L42.L99_crit_edge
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
LBB0_8:                                 ; %L109
	add.2d	v0, v1, v0
	add.2d	v1, v2, v3
	add.2d	v0, v0, v1
	add.2d	v1, v4, v5
	add.2d	v1, v1, v6
	add.2d	v0, v0, v1
	add.2d	v0, v0, v7
	addp.2d	d0, v0
	fmov	x0, d0
	ret
                                        ; -- End function
.subsections_via_symbols
