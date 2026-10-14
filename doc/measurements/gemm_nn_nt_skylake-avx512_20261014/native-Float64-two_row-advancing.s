	.file	"tile!"
	.section	.ltext,"axl",@progbits
	.globl	"julia_tile!_5528"              # -- Begin function julia_tile!_5528
	.p2align	4
	.type	"julia_tile!_5528",@function
"julia_tile!_5528":                     # @"julia_tile!_5528"
; Function Signature: tile!(Base.Val{:advancing}, InnerBLAS.RegisterTile{8, 2, 3, 2}, Array{Float64, 2}, Base.SubArray{Float64, 2, Array{Float64, 2}, Tuple{Base.UnitRange{Int64}, Base.Slice{Base.OneTo{Int64}}}, false}, Array{Float64, 2})
# %bb.0:                                # %top
	#DEBUG_VALUE: tile!:A <- [$rdi+0]
	#DEBUG_VALUE: tile!:B <- [$rsi+0]
	#DEBUG_VALUE: tile!:C <- [$rcx+0]
	push	rbp
	mov	rbp, rsp
	push	r14
	push	rbx
	mov	rax, rcx
	mov	rdx, qword ptr [rdx]
	mov	r8, qword ptr [rdi]
	mov	rcx, qword ptr [rdi + 16]
	mov	r11, qword ptr [rdx]
	mov	r9, qword ptr [rdx + 16]
	mov	rsi, qword ptr [rsi + 8]
	lea	r10, [r11 + 8*rsi]
	add	r10, -8
	mov	rdx, qword ptr [rdi + 24]
	mov	rdi, r9
	shl	rdi, 4
	cmp	rdx, 2
	jge	.LBB0_2
# %bb.1:
	lea	rsi, [r11 + 8*rsi]
	lea	r9, [rsi + 8*r9]
	add	r9, -8
	lea	rdi, [rdi + rsi - 8]
	mov	r14, -1
	vxorpd	xmm2, xmm2, xmm2
	mov	esi, 1
	vxorpd	xmm5, xmm5, xmm5
	vxorpd	xmm4, xmm4, xmm4
	vxorpd	xmm3, xmm3, xmm3
	vxorpd	xmm1, xmm1, xmm1
	vxorpd	xmm0, xmm0, xmm0
	jmp	.LBB0_5
.LBB0_2:                                # %L109.preheader.lr.ph
	shl	r9, 3
	lea	r11, [r8 + 64]
	mov	rbx, rcx
	shl	rbx, 4
	vxorpd	xmm0, xmm0, xmm0
	mov	esi, 1
	mov	r14d, 2
	vxorpd	xmm1, xmm1, xmm1
	vxorpd	xmm3, xmm3, xmm3
	vxorpd	xmm4, xmm4, xmm4
	vxorpd	xmm5, xmm5, xmm5
	vxorpd	xmm2, xmm2, xmm2
	.p2align	4
.LBB0_3:                                # %L109.preheader
                                        # =>This Inner Loop Header: Depth=1
	vmovupd	zmm6, zmmword ptr [r11 - 64]
	vmovupd	zmm7, zmmword ptr [r11]
	vbroadcastsd	zmm8, qword ptr [r10]
	vfmadd231pd	zmm2, zmm6, zmm8        # zmm2 = (zmm6 * zmm8) + zmm2
	vfmadd231pd	zmm5, zmm7, zmm8        # zmm5 = (zmm7 * zmm8) + zmm5
	vbroadcastsd	zmm8, qword ptr [r10 + r9]
	vfmadd231pd	zmm4, zmm6, zmm8        # zmm4 = (zmm6 * zmm8) + zmm4
	vbroadcastsd	zmm9, qword ptr [r10 + rdi]
	vfmadd231pd	zmm3, zmm7, zmm8        # zmm3 = (zmm7 * zmm8) + zmm3
	vfmadd231pd	zmm1, zmm9, zmm6        # zmm1 = (zmm9 * zmm6) + zmm1
	vmovupd	zmm6, zmmword ptr [r11 + 8*rcx - 64]
	vmovupd	zmm8, zmmword ptr [r11 + 8*rcx]
	vfmadd231pd	zmm0, zmm7, zmm9        # zmm0 = (zmm7 * zmm9) + zmm0
	vbroadcastsd	zmm7, qword ptr [r10 + 8]
	vfmadd231pd	zmm2, zmm6, zmm7        # zmm2 = (zmm6 * zmm7) + zmm2
	vbroadcastsd	zmm9, qword ptr [r10 + r9 + 8]
	vfmadd231pd	zmm5, zmm8, zmm7        # zmm5 = (zmm8 * zmm7) + zmm5
	vfmadd231pd	zmm4, zmm6, zmm9        # zmm4 = (zmm6 * zmm9) + zmm4
	vfmadd231pd	zmm3, zmm8, zmm9        # zmm3 = (zmm8 * zmm9) + zmm3
	vbroadcastsd	zmm7, qword ptr [r10 + rdi + 8]
	vfmadd231pd	zmm1, zmm7, zmm6        # zmm1 = (zmm7 * zmm6) + zmm1
	vfmadd231pd	zmm0, zmm8, zmm7        # zmm0 = (zmm8 * zmm7) + zmm0
	add	r10, 16
	add	rsi, 2
	add	r14, 2
	add	r11, rbx
	cmp	r14, rdx
	jle	.LBB0_3
# %bb.4:                                # %L164.preheader.loopexit
	mov	r14, rsi
	neg	r14
	add	rdi, r10
	add	r9, r10
.LBB0_5:                                # %L164.preheader
	mov	r11, qword ptr [rax]
	mov	rbx, qword ptr [rax + 16]
	cmp	rsi, rdx
	jg	.LBB0_8
# %bb.6:                                # %L189.preheader
	lea	rdi, [rdi + 8*r14]
	lea	r9, [r9 + 8*r14]
	lea	r10, [r10 + 8*r14]
	lea	r14, [rsi - 1]
	imul	r14, rcx
	lea	r8, [r8 + 8*r14]
	add	r8, 64
	shl	rcx, 3
	.p2align	4
.LBB0_7:                                # %L189
                                        # =>This Inner Loop Header: Depth=1
	vmovupd	zmm6, zmmword ptr [r8 - 64]
	vmovupd	zmm7, zmmword ptr [r8]
	vbroadcastsd	zmm8, qword ptr [r10 + 8*rsi]
	vfmadd231pd	zmm2, zmm6, zmm8        # zmm2 = (zmm6 * zmm8) + zmm2
	vfmadd231pd	zmm5, zmm7, zmm8        # zmm5 = (zmm7 * zmm8) + zmm5
	vbroadcastsd	zmm8, qword ptr [r9 + 8*rsi]
	vfmadd231pd	zmm4, zmm6, zmm8        # zmm4 = (zmm6 * zmm8) + zmm4
	vbroadcastsd	zmm9, qword ptr [rdi + 8*rsi]
	vfmadd231pd	zmm3, zmm7, zmm8        # zmm3 = (zmm7 * zmm8) + zmm3
	vfmadd231pd	zmm1, zmm9, zmm6        # zmm1 = (zmm9 * zmm6) + zmm1
	vfmadd231pd	zmm0, zmm7, zmm9        # zmm0 = (zmm7 * zmm9) + zmm0
	inc	rsi
	add	r8, rcx
	cmp	rsi, rdx
	jle	.LBB0_7
.LBB0_8:                                # %L225
	vmovupd	zmmword ptr [r11], zmm2
	vmovupd	zmmword ptr [r11 + 64], zmm5
	vmovupd	zmmword ptr [r11 + 8*rbx], zmm4
	vmovupd	zmmword ptr [r11 + 8*rbx + 64], zmm3
	shl	rbx, 4
	vmovupd	zmmword ptr [r11 + rbx], zmm1
	vmovupd	zmmword ptr [r11 + rbx + 64], zmm0
	pop	rbx
	pop	r14
	pop	rbp
	vzeroupper
	ret
.Lfunc_end0:
	.size	"julia_tile!_5528", .Lfunc_end0-"julia_tile!_5528"
                                        # -- End function
	.section	".note.GNU-stack","",@progbits
