	.build_version macos, 14, 0
	.section	__TEXT,__text,regular,pure_instructions
	.globl	_julia_load_chains_10705        ; -- Begin function julia_load_chains_10705
	.p2align	2
_julia_load_chains_10705:               ; @julia_load_chains_10705
; Function Signature: load_chains(Type{SIMD.Vec{8, Float64}}, Array{Float64, 1}, Int64, Base.Val{4}, Base.Val{false})
; %bb.0:                                ; %top
	;DEBUG_VALUE: load_chains:x <- [$x0+0]
	;DEBUG_VALUE: load_chains:x <- [$x0+0]
	;DEBUG_VALUE: load_chains:reps <- $x1
	;DEBUG_VALUE: load_chains:reps <- $x1
	cmp	x1, #1
	b.lt	LBB0_3
; %bb.1:                                ; %L21.preheader
	ldr	x8, [x0, #16]
	cmp	x8, #32
	b.ge	LBB0_4
; %bb.2:
	movi.2d	v0, #0000000000000000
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
	movi.2d	v21, #0000000000000000
	movi.2d	v22, #0000000000000000
	movi.2d	v23, #0000000000000000
	b	LBB0_9
LBB0_3:
	movi.2d	v0, #0000000000000000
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
	movi.2d	v21, #0000000000000000
	movi.2d	v22, #0000000000000000
	movi.2d	v23, #0000000000000000
	b	LBB0_9
LBB0_4:                                 ; %L21.preheader1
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
LBB0_5:                                 ; %L21
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_6 Depth 2
	mov	x12, x10
	mov	w13, #32                        ; =0x20
LBB0_6:                                 ; %L45
                                        ;   Parent Loop BB0_5 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	ldp	q25, q24, [x12, #-96]
	ldp	q26, q27, [x12, #-128]
	fadd.2d	v21, v21, v27
	fadd.2d	v20, v20, v26
	fadd.2d	v22, v22, v25
	fadd.2d	v23, v23, v24
	ldp	q25, q24, [x12, #-32]
	ldp	q26, q27, [x12, #-64]
	fadd.2d	v17, v17, v27
	fadd.2d	v16, v16, v26
	fadd.2d	v18, v18, v25
	fadd.2d	v19, v19, v24
	ldp	q24, q25, [x12]
	fadd.2d	v5, v5, v25
	ldp	q26, q25, [x12, #32]
	fadd.2d	v4, v4, v24
	fadd.2d	v6, v6, v26
	fadd.2d	v7, v7, v25
	ldp	q24, q25, [x12, #64]
	fadd.2d	v1, v1, v25
	fadd.2d	v0, v0, v24
	ldp	q25, q24, [x12, #96]
	fadd.2d	v2, v2, v25
	fadd.2d	v3, v3, v24
	add	x13, x13, #32
	add	x12, x12, #256
	cmp	x13, x8
	b.le	LBB0_6
; %bb.7:                                ; %L30.L67_crit_edge
                                        ;   in Loop: Header=BB0_5 Depth=1
	add	x12, x11, #1
	cmp	x11, x9
	mov	x11, x12
	b.ne	LBB0_5
; %bb.8:
	ldp	x29, x30, [sp], #16             ; 16-byte Folded Reload
LBB0_9:                                 ; %L77
	fadd.2d	v17, v17, v21
	fadd.2d	v19, v19, v23
	fadd.2d	v16, v16, v20
	fadd.2d	v18, v18, v22
	fadd.2d	v6, v6, v18
	fadd.2d	v4, v4, v16
	fadd.2d	v7, v7, v19
	fadd.2d	v5, v5, v17
	fadd.2d	v1, v1, v5
	fadd.2d	v3, v3, v7
	fadd.2d	v0, v0, v4
	fadd.2d	v2, v2, v6
	fadd.2d	v0, v0, v2
	fadd.2d	v1, v1, v3
	fadd.2d	v0, v0, v1
	faddp.2d	d0, v0
	movi	d1, #0000000000000000
	fadd	d0, d0, d1
	ret
                                        ; -- End function
	.section	__DATA,__const
	.p2align	3, 0x0                          ; @"+Core.Float64#10707"
"l_+Core.Float64#10707":
	.quad	"l_+Core.Float64#10707.jit"

.set "l_+Core.Float64#10707.jit", 4741214176
.subsections_via_symbols
