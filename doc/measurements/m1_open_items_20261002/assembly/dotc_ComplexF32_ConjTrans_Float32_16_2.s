	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	_julia_vdot_9509                ; -- Begin function julia_vdot_9509
	.p2align	2
_julia_vdot_9509:                       ; @julia_vdot_9509
; Function Signature: vdot(Base.Val{16}, Base.Val{2}, InnerBLAS.UnitStride, InnerBLAS.ConjTrans, Array{Base.Complex{Float32}, 1}, Array{Base.Complex{Float32}, 1}, Int64)
; %bb.0:                                ; %top
	;DEBUG_VALUE: vdot:x <- [$x0+0]
	;DEBUG_VALUE: vdot:x <- [$x0+0]
	;DEBUG_VALUE: vdot:y <- [$x1+0]
	;DEBUG_VALUE: vdot:y <- [$x1+0]
	;DEBUG_VALUE: vdot:n <- $x2
	;DEBUG_VALUE: vdot:n <- $x2
	sub	sp, sp, #192
	stp	d15, d14, [sp, #128]            ; 16-byte Folded Spill
	stp	d13, d12, [sp, #144]            ; 16-byte Folded Spill
	stp	d11, d10, [sp, #160]            ; 16-byte Folded Spill
	stp	d9, d8, [sp, #176]              ; 16-byte Folded Spill
	cmp	x2, #32
	b.ge	LBB0_2
; %bb.1:
	movi	v23.2d, #0000000000000000
	mov	w8, #1                          ; =0x1
	movi	v20.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	movi	v22.2d, #0000000000000000
	movi	v14.2d, #0000000000000000
	movi	v28.2d, #0000000000000000
	movi	v15.2d, #0000000000000000
	movi	v29.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v8.2d, #0000000000000000
	movi	v12.2d, #0000000000000000
	movi	v9.2d, #0000000000000000
	movi	v13.2d, #0000000000000000
	b	LBB0_5
LBB0_2:                                 ; %L120.lr.ph
	movi	v8.2d, #0000000000000000
	ldr	x9, [x0]
	movi	v12.2d, #0000000000000000
	movi	v9.2d, #0000000000000000
	ldr	x8, [x1]
	add	x8, x8, #128
	movi	v13.2d, #0000000000000000
	add	x9, x9, #128
	movi	v17.2d, #0000000000000000
	mov	w10, #32                        ; =0x20
	movi	v19.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v14.2d, #0000000000000000
	movi	v28.2d, #0000000000000000
	movi	v15.2d, #0000000000000000
	movi	v29.2d, #0000000000000000
	movi	v23.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	movi	v22.2d, #0000000000000000
LBB0_3:                                 ; %L120
                                        ; =>This Inner Loop Header: Depth=1
	stp	q29, q28, [sp]                  ; 32-byte Folded Spill
	stp	q15, q14, [sp, #32]             ; 32-byte Folded Spill
	stp	q13, q12, [sp, #64]             ; 32-byte Folded Spill
	stp	q9, q8, [sp, #96]               ; 32-byte Folded Spill
	sub	x11, x9, #128
	ld2	{ v24.4s, v25.4s }, [x11]
	sub	x11, x9, #96
	ld2	{ v26.4s, v27.4s }, [x11]
	sub	x11, x9, #64
	ld2	{ v30.4s, v31.4s }, [x11]
	sub	x11, x9, #32
	ld2	{ v10.4s, v11.4s }, [x11]
	sub	x11, x8, #128
	ld2	{ v28.4s, v29.4s }, [x11]
	sub	x11, x8, #96
	ld2	{ v8.4s, v9.4s }, [x11]
	sub	x11, x8, #64
	ld2	{ v12.4s, v13.4s }, [x11]
	sub	x11, x8, #32
	ld2	{ v14.4s, v15.4s }, [x11]
	fmla	v17.4s, v28.4s, v24.4s
	fmla	v19.4s, v8.4s, v26.4s
	fmla	v16.4s, v12.4s, v30.4s
	fmla	v21.4s, v14.4s, v10.4s
	fmla	v23.4s, v29.4s, v24.4s
	fmla	v20.4s, v9.4s, v26.4s
	fmla	v18.4s, v13.4s, v30.4s
	fmla	v22.4s, v15.4s, v10.4s
	mov	x11, x9
	fmla	v21.4s, v15.4s, v11.4s
	ld2	{ v2.4s, v3.4s }, [x11], #32
	fmla	v16.4s, v13.4s, v31.4s
	ld2	{ v0.4s, v1.4s }, [x11]
	add	x11, x9, #64
	fmla	v19.4s, v9.4s, v27.4s
	ld2	{ v4.4s, v5.4s }, [x11]
	add	x11, x9, #96
	fmla	v17.4s, v29.4s, v25.4s
	ld2	{ v6.4s, v7.4s }, [x11]
	mov	x11, x8
	fmls	v22.4s, v14.4s, v11.4s
	ldp	q15, q14, [sp, #32]             ; 32-byte Folded Reload
	ld2	{ v10.4s, v11.4s }, [x11], #32
	fmls	v18.4s, v12.4s, v31.4s
	ldp	q13, q12, [sp, #64]             ; 32-byte Folded Reload
	ld2	{ v30.4s, v31.4s }, [x11]
	add	x11, x8, #64
	fmls	v20.4s, v8.4s, v27.4s
	ldp	q9, q8, [sp, #96]               ; 32-byte Folded Reload
	ld2	{ v26.4s, v27.4s }, [x11]
	add	x11, x8, #96
	fmls	v23.4s, v28.4s, v25.4s
	ldp	q29, q28, [sp]                  ; 32-byte Folded Reload
	ld2	{ v24.4s, v25.4s }, [x11]
	fmla	v9.4s, v26.4s, v4.4s
	fmla	v12.4s, v30.4s, v0.4s
	fmla	v13.4s, v24.4s, v6.4s
	fmla	v8.4s, v10.4s, v2.4s
	fmla	v8.4s, v11.4s, v3.4s
	fmla	v13.4s, v25.4s, v7.4s
	fmla	v9.4s, v27.4s, v5.4s
	fmla	v12.4s, v31.4s, v1.4s
	fmla	v28.4s, v31.4s, v0.4s
	fmla	v15.4s, v27.4s, v4.4s
	fmla	v29.4s, v25.4s, v6.4s
	fmla	v14.4s, v11.4s, v2.4s
	fmls	v14.4s, v10.4s, v3.4s
	fmls	v29.4s, v24.4s, v7.4s
	fmls	v15.4s, v26.4s, v5.4s
	fmls	v28.4s, v30.4s, v1.4s
	add	x10, x10, #32
	add	x8, x8, #256
	add	x9, x9, #256
	cmp	x10, x2
	b.le	LBB0_3
; %bb.4:                                ; %L122.loopexit
	sub	x8, x10, #31
LBB0_5:                                 ; %L122
	add	x9, x8, #15
	cmp	x9, x2
	b.gt	LBB0_7
; %bb.6:                                ; %L127
	ldr	x9, [x0]
	lsl	x10, x8, #3
	add	x9, x9, x10
	sub	x11, x9, #8
	ld2	{ v0.4s, v1.4s }, [x11]
	add	x11, x9, #24
	ld2	{ v2.4s, v3.4s }, [x11]
	add	x11, x9, #56
	ld2	{ v4.4s, v5.4s }, [x11]
	add	x9, x9, #88
	ld2	{ v6.4s, v7.4s }, [x9]
	ldr	x9, [x1]
	add	x9, x9, x10
	sub	x10, x9, #8
	ld2	{ v24.4s, v25.4s }, [x10]
	add	x10, x9, #24
	ld2	{ v26.4s, v27.4s }, [x10]
	add	x10, x9, #56
	mov	v10.16b, v28.16b
	mov	v11.16b, v29.16b
	ld2	{ v28.4s, v29.4s }, [x10]
	add	x9, x9, #88
	ld2	{ v30.4s, v31.4s }, [x9]
	fmla	v17.4s, v24.4s, v0.4s
	fmla	v19.4s, v26.4s, v2.4s
	fmla	v16.4s, v28.4s, v4.4s
	fmla	v21.4s, v30.4s, v6.4s
	fmla	v21.4s, v31.4s, v7.4s
	fmla	v16.4s, v29.4s, v5.4s
	fmla	v19.4s, v27.4s, v3.4s
	fmla	v17.4s, v25.4s, v1.4s
	fmla	v23.4s, v25.4s, v0.4s
	fmla	v20.4s, v27.4s, v2.4s
	fmla	v18.4s, v29.4s, v4.4s
	fmla	v22.4s, v31.4s, v6.4s
	fmls	v22.4s, v30.4s, v7.4s
	fmls	v18.4s, v28.4s, v5.4s
	mov	v29.16b, v11.16b
	mov	v28.16b, v10.16b
	fmls	v20.4s, v26.4s, v3.4s
	fmls	v23.4s, v24.4s, v1.4s
LBB0_7:                                 ; %pass
	sub	x9, x2, x8
	add	x10, x9, #1
	add	x11, x9, #16
	cmp	x10, #0
	csinc	x10, x11, x9, lt
	and	x9, x10, #0xfffffffffffffff0
	movi	d25, #0000000000000000
	add	x9, x9, x8
	cmp	x9, x2
	movi	d24, #0000000000000000
	b.gt	LBB0_10
; %bb.8:                                ; %L776.lr.ph
	asr	x10, x10, #4
	ldr	x11, [x0]
	ldr	x12, [x1]
	lsl	x10, x10, #7
	add	x8, x10, x8, lsl #3
	sub	x10, x8, #4
	add	x8, x11, x10
	add	x10, x12, x10
LBB0_9:                                 ; %L776
                                        ; =>This Inner Loop Header: Depth=1
	ldp	s0, s1, [x8, #-4]
	ldp	s2, s3, [x10, #-4]
	fmadd	s4, s0, s2, s25
	fmadd	s25, s1, s3, s4
	fmadd	s0, s0, s3, s24
	fmsub	s24, s1, s2, s0
	add	x9, x9, #1
	add	x8, x8, #8
	add	x10, x10, #8
	cmp	x9, x2
	b.le	LBB0_9
LBB0_10:                                ; %L778
	fadd	v0.4s, v20.4s, v28.4s
	fadd	v1.4s, v22.4s, v29.4s
	fadd	v2.4s, v23.4s, v14.4s
	fadd	v3.4s, v18.4s, v15.4s
	fadd	v2.4s, v2.4s, v3.4s
	fadd	v0.4s, v0.4s, v1.4s
	fadd	v0.4s, v2.4s, v0.4s
	ext	v1.16b, v0.16b, v0.16b, #8
	fadd	v0.2s, v0.2s, v1.2s
	dup	v1.2s, v0.s[1]
	fadd	v2.4s, v19.4s, v12.4s
	fadd	v3.4s, v21.4s, v13.4s
	fadd	v4.4s, v17.4s, v8.4s
	fadd	v5.4s, v16.4s, v9.4s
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
	ldp	d9, d8, [sp, #176]              ; 16-byte Folded Reload
	ldp	d11, d10, [sp, #160]            ; 16-byte Folded Reload
	ldp	d13, d12, [sp, #144]            ; 16-byte Folded Reload
	ldp	d15, d14, [sp, #128]            ; 16-byte Folded Reload
	add	sp, sp, #192
	ret
                                        ; -- End function
	.section	__DATA,__const
	.p2align	3, 0x0                          ; @"+Main.Base.Complex#9511"
"l_+Main.Base.Complex#9511":
	.quad	"l_+Main.Base.Complex#9511.jit"

.set "l_+Main.Base.Complex#9511.jit", 4752442592
.subsections_via_symbols
