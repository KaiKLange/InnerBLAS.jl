	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	_julia_vdot_7378                ; -- Begin function julia_vdot_7378
	.p2align	2
_julia_vdot_7378:                       ; @julia_vdot_7378
; Function Signature: vdot(Base.Val{16}, Base.Val{2}, InnerBLAS.UnitStride, InnerBLAS.ConjTrans, Base.SubArray{Base.Complex{Float32}, 1, Array{Base.Complex{Float32}, 1}, Tuple{Base.UnitRange{Int64}}, true}, Base.SubArray{Base.Complex{Float32}, 1, Array{Base.Complex{Float32}, 1}, Tuple{Base.UnitRange{Int64}}, true}, Int64)
; %bb.0:                                ; %top
	;DEBUG_VALUE: vdot:x <- [$x0+0]
	;DEBUG_VALUE: vdot:x <- [$x0+0]
	;DEBUG_VALUE: vdot:y <- [$x2+0]
	;DEBUG_VALUE: vdot:y <- [$x2+0]
	;DEBUG_VALUE: vdot:n <- $x4
	;DEBUG_VALUE: vdot:n <- $x4
	sub	sp, sp, #256
	stp	d15, d14, [sp, #176]            ; 16-byte Folded Spill
	stp	d13, d12, [sp, #192]            ; 16-byte Folded Spill
	stp	d11, d10, [sp, #208]            ; 16-byte Folded Spill
	stp	d9, d8, [sp, #224]              ; 16-byte Folded Spill
	stp	x28, x27, [sp, #240]            ; 16-byte Folded Spill
	ldr	x8, [x1]
	ldr	x9, [x3]
	cmp	x4, #32
	b.ge	LBB0_2
; %bb.1:
	movi	v21.2d, #0000000000000000
	mov	w10, #1                         ; =0x1
	movi	v22.2d, #0000000000000000
	movi	v23.2d, #0000000000000000
	movi	v28.2d, #0000000000000000
	movi	v11.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	movi	v15.2d, #0000000000000000
	movi	v0.2d, #0000000000000000
	str	q0, [sp, #160]                  ; 16-byte Folded Spill
	movi	v13.2d, #0000000000000000
	movi	v14.2d, #0000000000000000
	movi	v10.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	movi	v8.2d, #0000000000000000
	movi	v29.2d, #0000000000000000
	movi	v9.2d, #0000000000000000
	movi	v12.2d, #0000000000000000
	b	LBB0_5
LBB0_2:                                 ; %L132.lr.ph
	ldr	x11, [x0, #24]
	ldr	x10, [x2, #24]
	ldr	x12, [x8]
	movi	v8.2d, #0000000000000000
	movi	v29.2d, #0000000000000000
	movi	v9.2d, #0000000000000000
	movi	v12.2d, #0000000000000000
	movi	v0.2d, #0000000000000000
	stp	q0, q0, [sp, #144]              ; 32-byte Folded Spill
	movi	v4.2d, #0000000000000000
	ldr	x13, [x9]
	add	x10, x13, x10, lsl #3
	add	x10, x10, #128
	movi	v17.2d, #0000000000000000
	add	x11, x12, x11, lsl #3
	movi	v16.2d, #0000000000000000
	add	x11, x11, #128
	movi	v11.2d, #0000000000000000
	mov	w12, #32                        ; =0x20
	movi	v18.2d, #0000000000000000
	movi	v15.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v22.2d, #0000000000000000
	movi	v23.2d, #0000000000000000
	movi	v28.2d, #0000000000000000
LBB0_3:                                 ; %L132
                                        ; =>This Inner Loop Header: Depth=1
	stp	q15, q11, [sp, #48]             ; 32-byte Folded Spill
	stp	q12, q29, [sp, #80]             ; 32-byte Folded Spill
	stp	q9, q8, [sp, #112]              ; 32-byte Folded Spill
	sub	x13, x11, #128
	ld2	{ v0.4s, v1.4s }, [x13]
	sub	x13, x11, #96
	ld2	{ v26.4s, v27.4s }, [x13]
	sub	x13, x11, #64
	ld2	{ v30.4s, v31.4s }, [x13]
	sub	x13, x11, #32
	ld2	{ v10.4s, v11.4s }, [x13]
	sub	x13, x10, #128
	ld2	{ v24.4s, v25.4s }, [x13]
	sub	x13, x10, #96
	ld2	{ v8.4s, v9.4s }, [x13]
	sub	x13, x10, #64
	ld2	{ v12.4s, v13.4s }, [x13]
	sub	x13, x10, #32
	ld2	{ v14.4s, v15.4s }, [x13]
	ldr	q29, [sp, #144]                 ; 16-byte Folded Reload
	fmla	v29.4s, v24.4s, v0.4s
	fmla	v4.4s, v8.4s, v26.4s
	fmla	v17.4s, v12.4s, v30.4s
	fmla	v16.4s, v14.4s, v10.4s
	fmla	v21.4s, v25.4s, v0.4s
	mov	v6.16b, v0.16b
	mov	v7.16b, v1.16b
	add	x13, sp, #16
	st1	{ v0.2d, v1.2d }, [x13]         ; 32-byte Folded Spill
	fmla	v22.4s, v9.4s, v26.4s
	fmla	v23.4s, v13.4s, v30.4s
	fmla	v28.4s, v15.4s, v10.4s
	mov	x13, x11
	fmla	v16.4s, v15.4s, v11.4s
	ld2	{ v2.4s, v3.4s }, [x13], #32
	fmla	v17.4s, v13.4s, v31.4s
	ld2	{ v19.4s, v20.4s }, [x13]
	add	x13, x11, #64
	fmla	v4.4s, v9.4s, v27.4s
	str	q4, [sp]                        ; 16-byte Folded Spill
	ld2	{ v4.4s, v5.4s }, [x13]
	add	x13, x11, #96
	fmla	v29.4s, v25.4s, v7.4s
	str	q29, [sp, #144]                 ; 16-byte Folded Spill
	ld2	{ v6.4s, v7.4s }, [x13]
	mov	x13, x10
	fmls	v28.4s, v14.4s, v11.4s
	ldp	q15, q11, [sp, #48]             ; 32-byte Folded Reload
	ld2	{ v0.4s, v1.4s }, [x13], #32
	fmls	v23.4s, v12.4s, v31.4s
	ldp	q29, q14, [sp, #80]             ; 32-byte Folded Reload
	ld2	{ v30.4s, v31.4s }, [x13]
	add	x13, x10, #64
	fmls	v22.4s, v8.4s, v27.4s
	ldp	q9, q8, [sp, #112]              ; 32-byte Folded Reload
	ld2	{ v26.4s, v27.4s }, [x13]
	add	x13, x10, #96
	add	x14, sp, #16
	ld1	{ v12.2d, v13.2d }, [x14]       ; 32-byte Folded Reload
	fmls	v21.4s, v24.4s, v13.4s
	ld2	{ v24.4s, v25.4s }, [x13]
	fmla	v9.4s, v26.4s, v4.4s
	fmla	v14.4s, v30.4s, v19.4s
	fmla	v29.4s, v24.4s, v6.4s
	fmla	v8.4s, v0.4s, v2.4s
	fmla	v8.4s, v1.4s, v3.4s
	fmla	v29.4s, v25.4s, v7.4s
	mov	v12.16b, v29.16b
	fmla	v9.4s, v27.4s, v5.4s
	fmla	v14.4s, v31.4s, v20.4s
	mov	v29.16b, v14.16b
	fmla	v18.4s, v31.4s, v19.4s
	fmla	v15.4s, v27.4s, v4.4s
	ldr	q10, [sp, #160]                 ; 16-byte Folded Reload
	fmla	v10.4s, v25.4s, v6.4s
	fmla	v11.4s, v1.4s, v2.4s
	fmls	v11.4s, v0.4s, v3.4s
	fmls	v10.4s, v24.4s, v7.4s
	str	q10, [sp, #160]                 ; 16-byte Folded Spill
	fmls	v15.4s, v26.4s, v5.4s
	ldr	q4, [sp]                        ; 16-byte Folded Reload
	fmls	v18.4s, v30.4s, v20.4s
	add	x12, x12, #32
	add	x10, x10, #256
	add	x11, x11, #256
	cmp	x12, x4
	b.le	LBB0_3
; %bb.4:                                ; %L134.loopexit
	sub	x10, x12, #31
	ldr	q13, [sp, #144]                 ; 16-byte Folded Reload
	mov	v14.16b, v4.16b
	mov	v10.16b, v17.16b
	mov	v19.16b, v16.16b
LBB0_5:                                 ; %L134
	add	x11, x10, #15
	cmp	x11, x4
	b.gt	LBB0_7
; %bb.6:                                ; %L139
	ldr	x11, [x0, #24]
	add	x11, x11, x10
	ldr	x12, [x8]
	add	x11, x12, x11, lsl #3
	sub	x12, x11, #8
	ld2	{ v24.4s, v25.4s }, [x12]
	add	x12, x11, #24
	ld2	{ v0.4s, v1.4s }, [x12]
	add	x12, x11, #56
	ld2	{ v2.4s, v3.4s }, [x12]
	add	x11, x11, #88
	ld2	{ v4.4s, v5.4s }, [x11]
	ldr	x11, [x2, #24]
	add	x11, x11, x10
	ldr	x12, [x9]
	add	x11, x12, x11, lsl #3
	sub	x12, x11, #8
	ld2	{ v6.4s, v7.4s }, [x12]
	add	x12, x11, #24
	ld2	{ v26.4s, v27.4s }, [x12]
	add	x12, x11, #56
	ld2	{ v16.4s, v17.4s }, [x12]
	add	x11, x11, #88
	ld2	{ v30.4s, v31.4s }, [x11]
	fmla	v13.4s, v6.4s, v24.4s
	fmla	v14.4s, v26.4s, v0.4s
	fmla	v10.4s, v16.4s, v2.4s
	fmla	v19.4s, v30.4s, v4.4s
	fmla	v19.4s, v31.4s, v5.4s
	fmla	v10.4s, v17.4s, v3.4s
	fmla	v14.4s, v27.4s, v1.4s
	fmla	v13.4s, v7.4s, v25.4s
	fmla	v21.4s, v7.4s, v24.4s
	fmla	v22.4s, v27.4s, v0.4s
	fmla	v23.4s, v17.4s, v2.4s
	fmla	v28.4s, v31.4s, v4.4s
	fmls	v28.4s, v30.4s, v5.4s
	fmls	v23.4s, v16.4s, v3.4s
	fmls	v22.4s, v26.4s, v1.4s
	fmls	v21.4s, v6.4s, v25.4s
LBB0_7:                                 ; %pass
	sub	x11, x4, x10
	add	x12, x11, #1
	add	x13, x11, #16
	cmp	x12, #0
	csinc	x11, x13, x11, lt
	and	x12, x11, #0xfffffffffffffff0
	movi	d25, #0000000000000000
	add	x11, x12, x10
	cmp	x11, x4
	movi	d24, #0000000000000000
	b.gt	LBB0_10
; %bb.8:                                ; %L844.lr.ph
	ldr	x13, [x0, #24]
	ldr	x8, [x8]
	ldr	x14, [x2, #24]
	ldr	x9, [x9]
	add	x13, x10, x13
	add	x13, x13, x12
	add	x8, x8, x13, lsl #3
	sub	x8, x8, #4
	add	x10, x10, x14
	add	x10, x10, x12
	add	x9, x9, x10, lsl #3
	sub	x9, x9, #4
LBB0_9:                                 ; %L844
                                        ; =>This Inner Loop Header: Depth=1
	ldp	s0, s1, [x8, #-4]
	ldp	s2, s3, [x9, #-4]
	fmadd	s4, s0, s2, s25
	fmadd	s25, s1, s3, s4
	fmadd	s0, s0, s3, s24
	fmsub	s24, s1, s2, s0
	add	x11, x11, #1
	add	x8, x8, #8
	add	x9, x9, #8
	cmp	x11, x4
	b.le	LBB0_9
LBB0_10:                                ; %L846
	fadd	v0.4s, v22.4s, v18.4s
	ldr	q1, [sp, #160]                  ; 16-byte Folded Reload
	fadd	v1.4s, v28.4s, v1.4s
	fadd	v2.4s, v21.4s, v11.4s
	fadd	v3.4s, v23.4s, v15.4s
	fadd	v2.4s, v2.4s, v3.4s
	fadd	v0.4s, v0.4s, v1.4s
	fadd	v0.4s, v2.4s, v0.4s
	ext	v1.16b, v0.16b, v0.16b, #8
	fadd	v0.2s, v0.2s, v1.2s
	dup	v1.2s, v0.s[1]
	fadd	v2.4s, v14.4s, v29.4s
	fadd	v3.4s, v19.4s, v12.4s
	fadd	v4.4s, v13.4s, v8.4s
	fadd	v5.4s, v10.4s, v9.4s
	fadd	v4.4s, v4.4s, v5.4s
	fadd	v2.4s, v2.4s, v3.4s
	fadd	v2.4s, v4.4s, v2.4s
	ext	v3.16b, v2.16b, v2.16b, #8
	fadd	v2.2s, v2.2s, v3.2s
	dup	v3.2s, v2.s[1]
	fadd	v1.2s, v0.2s, v1.2s
	fadd	v0.2s, v2.2s, v3.2s
	fadd	s0, s0, s25
	fadd	s1, s1, s24
	ldp	x28, x27, [sp, #240]            ; 16-byte Folded Reload
	ldp	d9, d8, [sp, #224]              ; 16-byte Folded Reload
	ldp	d11, d10, [sp, #208]            ; 16-byte Folded Reload
	ldp	d13, d12, [sp, #192]            ; 16-byte Folded Reload
	ldp	d15, d14, [sp, #176]            ; 16-byte Folded Reload
	add	sp, sp, #256
	ret
                                        ; -- End function
	.section	__DATA,__const
	.p2align	3, 0x0                          ; @"+Main.Base.Complex#7380"
"l_+Main.Base.Complex#7380":
	.quad	"l_+Main.Base.Complex#7380.jit"

.set "l_+Main.Base.Complex#7380.jit", 5408244960
.subsections_via_symbols
