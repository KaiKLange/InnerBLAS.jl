	.file	"tile!"
	.section	.ltext,"axl",@progbits
	.globl	"julia_tile!_5492"              # -- Begin function julia_tile!_5492
	.p2align	4
	.type	"julia_tile!_5492",@function
"julia_tile!_5492":                     # @"julia_tile!_5492"
; Function Signature: tile!(Base.Val{:indexed}, InnerBLAS.RegisterTile{8, 2, 3, 2}, Array{Float64, 2}, Base.SubArray{Float64, 2, Array{Float64, 2}, Tuple{Base.UnitRange{Int64}, Base.Slice{Base.OneTo{Int64}}}, false}, Array{Float64, 2})
# %bb.0:                                # %top
	#DEBUG_VALUE: tile!:A <- [$rdi+0]
	#DEBUG_VALUE: tile!:B <- [$rsi+0]
	#DEBUG_VALUE: tile!:C <- [$rcx+0]
	push	rbp
	mov	rbp, rsp
	push	r15
	push	r14
	push	r13
	push	r12
	push	rbx
	mov	rax, rcx
	mov	rdx, qword ptr [rdx]
	mov	r8, qword ptr [rdi]
	mov	rcx, qword ptr [rdi + 16]
	mov	r9, qword ptr [rdx]
	mov	r11, qword ptr [rdx + 16]
	mov	rsi, qword ptr [rsi + 8]
	lea	r10, [8*rsi]
	mov	rdx, qword ptr [rdi + 24]
	lea	rdi, [8*r11]
	shl	r11, 4
	cmp	rdx, 2
	jge	.LBB0_2
# %bb.1:
	vxorpd	xmm2, xmm2, xmm2
	mov	esi, 1
	vxorpd	xmm5, xmm5, xmm5
	vxorpd	xmm4, xmm4, xmm4
	vxorpd	xmm3, xmm3, xmm3
	vxorpd	xmm1, xmm1, xmm1
	vxorpd	xmm0, xmm0, xmm0
	jmp	.LBB0_5
.LBB0_2:                                # %L89.preheader.lr.ph
	lea	rbx, [r9 + 8*rsi]
	lea	r14, [r11 + rbx]
	add	r14, -8
	lea	r15, [r8 + 64]
	lea	rsi, [r10 + rdi]
	lea	r12, [r9 + rsi]
	add	r12, -8
	mov	r13, rcx
	shl	r13, 4
	vxorpd	xmm0, xmm0, xmm0
	mov	esi, 2
	vxorpd	xmm1, xmm1, xmm1
	vxorpd	xmm3, xmm3, xmm3
	vxorpd	xmm4, xmm4, xmm4
	vxorpd	xmm5, xmm5, xmm5
	vxorpd	xmm2, xmm2, xmm2
	.p2align	4
.LBB0_3:                                # %L89.preheader
                                        # =>This Inner Loop Header: Depth=1
	vmovupd	zmm6, zmmword ptr [r15 - 64]
	vmovupd	zmm7, zmmword ptr [r15]
	vbroadcastsd	zmm8, qword ptr [rbx + 8*rsi - 24]
	vfmadd231pd	zmm2, zmm6, zmm8        # zmm2 = (zmm6 * zmm8) + zmm2
	vfmadd231pd	zmm5, zmm7, zmm8        # zmm5 = (zmm7 * zmm8) + zmm5
	vbroadcastsd	zmm8, qword ptr [r12 + 8*rsi - 16]
	vfmadd231pd	zmm4, zmm6, zmm8        # zmm4 = (zmm6 * zmm8) + zmm4
	vfmadd231pd	zmm3, zmm7, zmm8        # zmm3 = (zmm7 * zmm8) + zmm3
	vbroadcastsd	zmm8, qword ptr [r14 + 8*rsi - 16]
	vfmadd231pd	zmm1, zmm8, zmm6        # zmm1 = (zmm8 * zmm6) + zmm1
	vmovupd	zmm6, zmmword ptr [r15 + 8*rcx - 64]
	vfmadd231pd	zmm0, zmm7, zmm8        # zmm0 = (zmm7 * zmm8) + zmm0
	vmovupd	zmm7, zmmword ptr [r15 + 8*rcx]
	vbroadcastsd	zmm8, qword ptr [rbx + 8*rsi - 16]
	vfmadd231pd	zmm2, zmm6, zmm8        # zmm2 = (zmm6 * zmm8) + zmm2
	vfmadd231pd	zmm5, zmm7, zmm8        # zmm5 = (zmm7 * zmm8) + zmm5
	vbroadcastsd	zmm8, qword ptr [r12 + 8*rsi - 8]
	vfmadd231pd	zmm4, zmm6, zmm8        # zmm4 = (zmm6 * zmm8) + zmm4
	vbroadcastsd	zmm9, qword ptr [r14 + 8*rsi - 8]
	vfmadd231pd	zmm3, zmm7, zmm8        # zmm3 = (zmm7 * zmm8) + zmm3
	vfmadd231pd	zmm1, zmm9, zmm6        # zmm1 = (zmm9 * zmm6) + zmm1
	vfmadd231pd	zmm0, zmm7, zmm9        # zmm0 = (zmm7 * zmm9) + zmm0
	add	rsi, 2
	add	r15, r13
	cmp	rsi, rdx
	jle	.LBB0_3
# %bb.4:                                # %L140.preheader.loopexit
	dec	rsi
.LBB0_5:                                # %L140.preheader
	mov	rbx, qword ptr [rax]
	mov	r14, qword ptr [rax + 16]
	cmp	rsi, rdx
	jg	.LBB0_8
# %bb.6:                                # %L155.preheader
	lea	r15, [r10 + r9]
	add	r11, r15
	add	r11, -16
	add	rdi, r15
	add	rdi, -16
	add	r9, r10
	add	r9, -16
	lea	r10, [rsi - 1]
	imul	r10, rcx
	lea	r8, [r8 + 8*r10]
	add	r8, 64
	shl	rcx, 3
	.p2align	4
.LBB0_7:                                # %L155
                                        # =>This Inner Loop Header: Depth=1
	vmovupd	zmm6, zmmword ptr [r8 - 64]
	vmovupd	zmm7, zmmword ptr [r8]
	vbroadcastsd	zmm8, qword ptr [r9 + 8*rsi]
	vfmadd231pd	zmm2, zmm6, zmm8        # zmm2 = (zmm6 * zmm8) + zmm2
	vfmadd231pd	zmm5, zmm7, zmm8        # zmm5 = (zmm7 * zmm8) + zmm5
	vbroadcastsd	zmm8, qword ptr [rdi + 8*rsi]
	vfmadd231pd	zmm4, zmm6, zmm8        # zmm4 = (zmm6 * zmm8) + zmm4
	vbroadcastsd	zmm9, qword ptr [r11 + 8*rsi]
	vfmadd231pd	zmm3, zmm7, zmm8        # zmm3 = (zmm7 * zmm8) + zmm3
	vfmadd231pd	zmm1, zmm9, zmm6        # zmm1 = (zmm9 * zmm6) + zmm1
	vfmadd231pd	zmm0, zmm7, zmm9        # zmm0 = (zmm7 * zmm9) + zmm0
	inc	rsi
	add	r8, rcx
	cmp	rsi, rdx
	jle	.LBB0_7
.LBB0_8:                                # %L188
	vmovupd	zmmword ptr [rbx], zmm2
	vmovupd	zmmword ptr [rbx + 64], zmm5
	vmovupd	zmmword ptr [rbx + 8*r14], zmm4
	vmovupd	zmmword ptr [rbx + 8*r14 + 64], zmm3
	shl	r14, 4
	vmovupd	zmmword ptr [rbx + r14], zmm1
	vmovupd	zmmword ptr [rbx + r14 + 64], zmm0
	pop	rbx
	pop	r12
	pop	r13
	pop	r14
	pop	r15
	pop	rbp
	vzeroupper
	ret
.Lfunc_end0:
	.size	"julia_tile!_5492", .Lfunc_end0-"julia_tile!_5492"
                                        # -- End function
	.section	".note.GNU-stack","",@progbits
