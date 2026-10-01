	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	"_julia_axpby!_6377"            ; -- Begin function julia_axpby!_6377
	.p2align	2
"_julia_axpby!_6377":                   ; @"julia_axpby!_6377"
; Function Signature: axpby!(Base.Complex{Float64}, Array{Base.Complex{Float64}, 1}, Base.Complex{Float64}, Array{Base.Complex{Float64}, 1}, InnerBLAS.Vectorized{4, 2})
; %bb.0:                                ; %top
	;DEBUG_VALUE: axpby!:α <- [$x0+0]
	;DEBUG_VALUE: axpby!:x <- [$x1+0]
	;DEBUG_VALUE: axpby!:β <- [$x2+0]
	;DEBUG_VALUE: axpby!:y <- [$x3+0]
	;DEBUG_VALUE: axpby!:y <- [$x3+0]
	;DEBUG_VALUE: axpby!:β <- [$x2+0]
	;DEBUG_VALUE: axpby!:x <- [$x1+0]
	;DEBUG_VALUE: axpby!:α <- [$x0+0]
	stp	x20, x19, [sp, #-32]!           ; 16-byte Folded Spill
	stp	x29, x30, [sp, #16]             ; 16-byte Folded Spill
	ldr	x4, [x1, #16]
	ldr	x8, [x3, #16]
	cmp	x4, x8
	b.ne	LBB0_21
; %bb.1:                                ; %L12
	mov	x19, x3
	;DEBUG_VALUE: axpby!:y <- [$x19+0]
	cbz	x4, LBB0_20
; %bb.2:                                ; %L15
	ldr	d2, [x0]
	ldp	d1, d0, [x2]
	fcmp	d1, #0.0
	cset	w8, ne
	fcmp	d0, #0.0
	csinc	w8, w8, wzr, eq
	fcmp	d2, #0.0
	b.ne	LBB0_9
; %bb.3:                                ; %L15
	ldr	d2, [x0, #8]
	fcmp	d2, #0.0
	b.ne	LBB0_9
; %bb.4:                                ; %L21
	tbz	w8, #0, LBB0_14
; %bb.5:                                ; %L49
	fmov	d2, #1.00000000
	fcmp	d1, d2
	b.ne	LBB0_7
; %bb.6:                                ; %L49
	fcmp	d0, #0.0
	b.eq	LBB0_20
LBB0_7:                                 ; %L56
	ldrb	w8, [x19]
	mov	x0, x2
	mov	x1, x19
	mov	x2, x4
	tst	w8, #0x7
	b.eq	LBB0_19
; %bb.8:                                ; %L70
	bl	"_j_scal_kernel!_6381"
	b	LBB0_20
LBB0_9:                                 ; %L79
	ldr	w9, [x1]
	ldr	w10, [x19]
	orr	w9, w10, w9
	tst	x9, #0x7
	cset	w9, eq
	tbz	w8, #0, LBB0_12
; %bb.10:                               ; %L135
	mov	x3, x19
	tbz	w9, #0, LBB0_16
; %bb.11:                               ; %L180
	bl	"_j_axpby_kernel!_6386"
	b	LBB0_20
LBB0_12:                                ; %L85
	mov	x2, x19
	mov	x3, x4
	tbz	w9, #0, LBB0_17
; %bb.13:                               ; %L130
	bl	"_j_scale_copy_kernel!_6384"
	b	LBB0_20
LBB0_14:                                ; %L27
	ldrb	w8, [x19]
Lloh0:
	adrp	x0, "l__j_const#1"@PAGE
Lloh1:
	add	x0, x0, "l__j_const#1"@PAGEOFF
	mov	x1, x19
	mov	x2, x4
	tst	w8, #0x7
	b.eq	LBB0_18
; %bb.15:                               ; %L41
	bl	"_j_fill_kernel!_6379"
	b	LBB0_20
LBB0_16:                                ; %L177
	bl	"_j_axpby_kernel!_6385"
	b	LBB0_20
LBB0_17:                                ; %L127
	bl	"_j_scale_copy_kernel!_6383"
	b	LBB0_20
LBB0_18:                                ; %L44
	bl	"_j_fill_kernel!_6380"
	b	LBB0_20
LBB0_19:                                ; %L73
	bl	"_j_scal_kernel!_6382"
LBB0_20:                                ; %common.ret
	mov	x0, x19
	ldp	x29, x30, [sp, #16]             ; 16-byte Folded Reload
	ldp	x20, x19, [sp], #32             ; 16-byte Folded Reload
	ret
LBB0_21:                                ; %L10
Lloh2:
	adrp	x0, "l_jl_sym#axpby!#6388.jit"@PAGE
Lloh3:
	add	x0, x0, "l_jl_sym#axpby!#6388.jit"@PAGEOFF
	mov	x1, x4
	mov	x2, x8
	bl	_j_throw_lengths_6387
	.loh AdrpAdd	Lloh0, Lloh1
	.loh AdrpAdd	Lloh2, Lloh3
                                        ; -- End function
	.section	__TEXT,__literal16,16byte_literals
	.p2align	3, 0x0                          ; @"_j_const#1"
"l__j_const#1":
	.space	16

.set "l_jl_sym#axpby!#6388.jit", 4371192184
.subsections_via_symbols
