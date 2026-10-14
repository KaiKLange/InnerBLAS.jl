	.build_version macos, 14, 0
	.section	__TEXT,__text,regular,pure_instructions
	.globl	_julia_load_chains_8996         ; -- Begin function julia_load_chains_8996
	.p2align	2
_julia_load_chains_8996:                ; @julia_load_chains_8996
; Function Signature: load_chains(Type{SIMD.Vec{2, Float64}}, Array{Float64, 1}, Int64, Base.Val{32}, Base.Val{false})
; %bb.0:                                ; %top
	;DEBUG_VALUE: load_chains:x <- [$x0+0]
	;DEBUG_VALUE: load_chains:x <- [$x0+0]
	;DEBUG_VALUE: load_chains:reps <- $x1
	;DEBUG_VALUE: load_chains:reps <- $x1
	sub	sp, sp, #128
	stp	d15, d14, [sp, #48]             ; 16-byte Folded Spill
	stp	d13, d12, [sp, #64]             ; 16-byte Folded Spill
	stp	d11, d10, [sp, #80]             ; 16-byte Folded Spill
	stp	d9, d8, [sp, #96]               ; 16-byte Folded Spill
	stp	x29, x30, [sp, #112]            ; 16-byte Folded Spill
	add	x29, sp, #112
	movi.2d	v1, #0000000000000000
	movi.2d	v0, #0000000000000000
	cmp	x1, #1
	b.lt	LBB0_6
; %bb.1:                                ; %L49.preheader
	ldr	x8, [x0, #16]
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
	movi.2d	v2, #0000000000000000
	cmp	x8, #64
	b.lt	LBB0_7
; %bb.2:                                ; %L49.preheader1
	bic	x9, x1, x1, asr #63
	ldr	x10, [x0]
	add	x10, x10, #256
	mov	w11, #1                         ; =0x1
LBB0_3:                                 ; %L49
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_4 Depth 2
	str	q10, [sp, #16]                  ; 16-byte Folded Spill
	mov	x12, x10
	mov	w13, #64                        ; =0x40
	mov.16b	v10, v11
	mov.16b	v11, v12
LBB0_4:                                 ; %L185
                                        ;   Parent Loop BB0_3 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	str	q0, [sp, #32]                   ; 16-byte Folded Spill
	mov.16b	v12, v1
	ldp	q0, q1, [x12, #-256]
	fadd.2d	v2, v2, v0
	fadd.2d	v15, v15, v1
	str	q15, [sp]                       ; 16-byte Folded Spill
	ldp	q0, q1, [x12, #-224]
	fadd.2d	v14, v14, v0
	fadd.2d	v13, v13, v1
	ldp	q0, q1, [x12, #-192]
	fadd.2d	v11, v11, v0
	fadd.2d	v10, v10, v1
	ldp	q0, q1, [x12, #-160]
	ldr	q15, [sp, #16]                  ; 16-byte Folded Reload
	fadd.2d	v15, v15, v0
	str	q15, [sp, #16]                  ; 16-byte Folded Spill
	fadd.2d	v9, v9, v1
	ldp	q0, q1, [x12, #-128]
	fadd.2d	v8, v8, v0
	fadd.2d	v31, v31, v1
	ldp	q0, q1, [x12, #-96]
	fadd.2d	v30, v30, v0
	fadd.2d	v29, v29, v1
	ldp	q0, q1, [x12, #-64]
	fadd.2d	v28, v28, v0
	fadd.2d	v27, v27, v1
	ldp	q0, q1, [x12, #-32]
	fadd.2d	v26, v26, v0
	fadd.2d	v25, v25, v1
	ldp	q0, q1, [x12]
	fadd.2d	v24, v24, v0
	fadd.2d	v23, v23, v1
	ldp	q0, q1, [x12, #32]
	fadd.2d	v22, v22, v0
	fadd.2d	v21, v21, v1
	ldp	q0, q1, [x12, #64]
	fadd.2d	v20, v20, v0
	fadd.2d	v19, v19, v1
	ldp	q0, q1, [x12, #96]
	fadd.2d	v18, v18, v0
	fadd.2d	v17, v17, v1
	ldp	q0, q1, [x12, #128]
	fadd.2d	v16, v16, v0
	fadd.2d	v7, v7, v1
	ldp	q0, q1, [x12, #160]
	fadd.2d	v6, v6, v0
	fadd.2d	v5, v5, v1
	ldp	q0, q1, [x12, #192]
	fadd.2d	v4, v4, v0
	fadd.2d	v3, v3, v1
	mov.16b	v15, v14
	mov.16b	v14, v13
	mov.16b	v13, v11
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
	ldp	q3, q1, [x12, #224]
	mov.16b	v0, v2
	ldr	q2, [sp, #32]                   ; 16-byte Folded Reload
	fadd.2d	v2, v2, v3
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
	mov.16b	v11, v13
	mov.16b	v13, v14
	mov.16b	v14, v15
	ldr	q15, [sp]                       ; 16-byte Folded Reload
	str	q2, [sp, #32]                   ; 16-byte Folded Spill
	mov.16b	v2, v0
	ldr	q0, [sp, #32]                   ; 16-byte Folded Reload
	fadd.2d	v1, v12, v1
	add	x13, x13, #64
	add	x12, x12, #512
	cmp	x13, x8
	b.le	LBB0_4
; %bb.5:                                ; %L114.L291_crit_edge
                                        ;   in Loop: Header=BB0_3 Depth=1
	mov.16b	v12, v11
	mov.16b	v11, v10
	ldr	q10, [sp, #16]                  ; 16-byte Folded Reload
	add	x12, x11, #1
	cmp	x11, x9
	mov	x11, x12
	b.ne	LBB0_3
	b	LBB0_7
LBB0_6:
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
	movi.2d	v2, #0000000000000000
LBB0_7:                                 ; %L301
	str	q0, [sp, #32]                   ; 16-byte Folded Spill
	fadd.2d	v0, v15, v2
	fadd.2d	v0, v14, v0
	fadd.2d	v0, v13, v0
	fadd.2d	v0, v12, v0
	fadd.2d	v0, v11, v0
	fadd.2d	v0, v10, v0
	fadd.2d	v0, v9, v0
	fadd.2d	v0, v8, v0
	fadd.2d	v0, v31, v0
	fadd.2d	v0, v30, v0
	fadd.2d	v0, v29, v0
	fadd.2d	v0, v28, v0
	fadd.2d	v0, v27, v0
	fadd.2d	v0, v26, v0
	fadd.2d	v0, v25, v0
	fadd.2d	v0, v24, v0
	fadd.2d	v0, v23, v0
	fadd.2d	v0, v22, v0
	fadd.2d	v0, v21, v0
	fadd.2d	v0, v20, v0
	fadd.2d	v0, v19, v0
	fadd.2d	v0, v18, v0
	fadd.2d	v0, v17, v0
	fadd.2d	v0, v16, v0
	fadd.2d	v0, v7, v0
	fadd.2d	v0, v6, v0
	fadd.2d	v0, v5, v0
	fadd.2d	v0, v4, v0
	fadd.2d	v0, v3, v0
	ldr	q2, [sp, #32]                   ; 16-byte Folded Reload
	fadd.2d	v0, v2, v0
	fadd.2d	v0, v1, v0
	faddp.2d	d0, v0
	movi	d1, #0000000000000000
	fadd	d0, d0, d1
	ldp	x29, x30, [sp, #112]            ; 16-byte Folded Reload
	ldp	d9, d8, [sp, #96]               ; 16-byte Folded Reload
	ldp	d11, d10, [sp, #80]             ; 16-byte Folded Reload
	ldp	d13, d12, [sp, #64]             ; 16-byte Folded Reload
	ldp	d15, d14, [sp, #48]             ; 16-byte Folded Reload
	add	sp, sp, #128
	ret
                                        ; -- End function
	.section	__DATA,__const
	.p2align	3, 0x0                          ; @"+Core.Float64#8998"
"l_+Core.Float64#8998":
	.quad	"l_+Core.Float64#8998.jit"

.set "l_+Core.Float64#8998.jit", 4741214176
.subsections_via_symbols
