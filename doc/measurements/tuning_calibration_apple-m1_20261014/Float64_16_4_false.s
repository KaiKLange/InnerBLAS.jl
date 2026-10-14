	.build_version macos, 14, 0
	.section	__TEXT,__text,regular,pure_instructions
	.globl	_julia_load_chains_10861        ; -- Begin function julia_load_chains_10861
	.p2align	2
_julia_load_chains_10861:               ; @julia_load_chains_10861
; Function Signature: load_chains(Type{SIMD.Vec{2, Float64}}, Array{Float64, 1}, Int64, Base.Val{4}, Base.Val{false})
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
	cmp	x8, #8
	b.lt	LBB0_8
; %bb.2:                                ; %L21.preheader1
	stp	x29, x30, [sp, #-16]!           ; 16-byte Folded Spill
	mov	x29, sp
	bic	x9, x1, x1, asr #63
	ldr	x10, [x0]
	add	x10, x10, #32
	movi.2d	v0, #0000000000000000
	mov	w11, #1                         ; =0x1
	movi.2d	v1, #0000000000000000
	movi.2d	v2, #0000000000000000
	movi.2d	v3, #0000000000000000
LBB0_3:                                 ; %L21
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_4 Depth 2
	mov	x12, x10
	mov	w13, #8                         ; =0x8
LBB0_4:                                 ; %L45
                                        ;   Parent Loop BB0_3 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	ldp	q4, q5, [x12, #-32]
	fadd.2d	v3, v3, v4
	fadd.2d	v2, v2, v5
	ldp	q4, q5, [x12], #64
	fadd.2d	v1, v1, v4
	fadd.2d	v0, v0, v5
	add	x13, x13, #8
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
LBB0_8:                                 ; %L77
	fadd.2d	v2, v2, v3
	fadd.2d	v1, v1, v2
	fadd.2d	v0, v0, v1
	faddp.2d	d0, v0
	movi	d1, #0000000000000000
	fadd	d0, d0, d1
	ret
                                        ; -- End function
	.section	__DATA,__const
	.p2align	3, 0x0                          ; @"+Core.Float64#10863"
"l_+Core.Float64#10863":
	.quad	"l_+Core.Float64#10863.jit"

.set "l_+Core.Float64#10863.jit", 4741214176
.subsections_via_symbols
