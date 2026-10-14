	.file	"tile!"
	.section	.ltext,"axl",@progbits
	.globl	"julia_tile!_5456"              # -- Begin function julia_tile!_5456
	.p2align	4
	.type	"julia_tile!_5456",@function
"julia_tile!_5456":                     # @"julia_tile!_5456"
; Function Signature: tile!(Base.Val{:baseline}, InnerBLAS.RegisterTile{8, 2, 3, 2}, Array{Float64, 2}, Base.SubArray{Float64, 2, Array{Float64, 2}, Tuple{Base.UnitRange{Int64}, Base.Slice{Base.OneTo{Int64}}}, false}, Array{Float64, 2})
# %bb.0:                                # %top
	#DEBUG_VALUE: tile!:A <- [$rdi+0]
	#DEBUG_VALUE: tile!:B <- [$rsi+0]
	#DEBUG_VALUE: tile!:C <- [$rcx+0]
	push	rbp
	mov	rbp, rsp
	push	r15
	push	r14
	push	r12
	push	rbx
	mov	rax, rcx
	mov	rdx, qword ptr [rdx]
	mov	r8, qword ptr [rdi]
	mov	rcx, qword ptr [rdi + 16]
	mov	r9, qword ptr [rdx]
	mov	r10, qword ptr [rdx + 16]
	mov	rsi, qword ptr [rsi + 8]
	lea	r11, [8*rsi]
	mov	rdx, qword ptr [rdi + 24]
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
.LBB0_2:                                # %L74.preheader.lr.ph
	lea	rdi, [r9 + 8*rsi]
	lea	rsi, [r9 + 8*rsi]
	add	rsi, -8
	lea	rbx, [r8 + 64]
	mov	r14, r10
	shl	r14, 4
	add	r14, rsi
	lea	rsi, [r11 + 8*r10]
	lea	r15, [r9 + rsi]
	add	r15, -8
	mov	r12, rcx
	shl	r12, 4
	vxorpd	xmm0, xmm0, xmm0
	mov	esi, 2
	vxorpd	xmm1, xmm1, xmm1
	vxorpd	xmm3, xmm3, xmm3
	vxorpd	xmm4, xmm4, xmm4
	vxorpd	xmm5, xmm5, xmm5
	vxorpd	xmm2, xmm2, xmm2
	.p2align	4
.LBB0_3:                                # %L74.preheader
                                        # =>This Inner Loop Header: Depth=1
	vmovupd	zmm6, zmmword ptr [rbx - 64]
	vmovupd	zmm7, zmmword ptr [rbx]
	vbroadcastsd	zmm8, qword ptr [rdi + 8*rsi - 24]
	vfmadd231pd	zmm2, zmm6, zmm8        # zmm2 = (zmm6 * zmm8) + zmm2
	vfmadd231pd	zmm5, zmm7, zmm8        # zmm5 = (zmm7 * zmm8) + zmm5
	vbroadcastsd	zmm8, qword ptr [r15 + 8*rsi - 16]
	vfmadd231pd	zmm4, zmm6, zmm8        # zmm4 = (zmm6 * zmm8) + zmm4
	vfmadd231pd	zmm3, zmm7, zmm8        # zmm3 = (zmm7 * zmm8) + zmm3
	vbroadcastsd	zmm8, qword ptr [r14 + 8*rsi - 16]
	vfmadd231pd	zmm1, zmm8, zmm6        # zmm1 = (zmm8 * zmm6) + zmm1
	vmovupd	zmm6, zmmword ptr [rbx + 8*rcx - 64]
	vfmadd231pd	zmm0, zmm7, zmm8        # zmm0 = (zmm7 * zmm8) + zmm0
	vmovupd	zmm7, zmmword ptr [rbx + 8*rcx]
	vbroadcastsd	zmm8, qword ptr [rdi + 8*rsi - 16]
	vfmadd231pd	zmm2, zmm6, zmm8        # zmm2 = (zmm6 * zmm8) + zmm2
	vfmadd231pd	zmm5, zmm7, zmm8        # zmm5 = (zmm7 * zmm8) + zmm5
	vbroadcastsd	zmm8, qword ptr [r15 + 8*rsi - 8]
	vfmadd231pd	zmm4, zmm6, zmm8        # zmm4 = (zmm6 * zmm8) + zmm4
	vbroadcastsd	zmm9, qword ptr [r14 + 8*rsi - 8]
	vfmadd231pd	zmm3, zmm7, zmm8        # zmm3 = (zmm7 * zmm8) + zmm3
	vfmadd231pd	zmm1, zmm9, zmm6        # zmm1 = (zmm9 * zmm6) + zmm1
	vfmadd231pd	zmm0, zmm7, zmm9        # zmm0 = (zmm7 * zmm9) + zmm0
	add	rsi, 2
	add	rbx, r12
	cmp	rsi, rdx
	jle	.LBB0_3
# %bb.4:                                # %L140.preheader.loopexit
	dec	rsi
.LBB0_5:                                # %L140.preheader
	mov	rdi, qword ptr [rax]
	mov	rbx, qword ptr [rax + 16]
	cmp	rsi, rdx
	jg	.LBB0_8
# %bb.6:                                # %L155.lr.ph
	lea	r15, [r11 + r9]
	lea	r14, [r15 + 8*r10]
	add	r14, -16
	shl	r10, 4
	add	r10, r15
	add	r10, -16
	add	r9, r11
	add	r9, -16
	lea	r11, [rsi - 1]
	imul	r11, rcx
	lea	r8, [r8 + 8*r11]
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
	vbroadcastsd	zmm8, qword ptr [r14 + 8*rsi]
	vfmadd231pd	zmm4, zmm6, zmm8        # zmm4 = (zmm6 * zmm8) + zmm4
	vbroadcastsd	zmm9, qword ptr [r10 + 8*rsi]
	vfmadd231pd	zmm3, zmm7, zmm8        # zmm3 = (zmm7 * zmm8) + zmm3
	vfmadd231pd	zmm1, zmm9, zmm6        # zmm1 = (zmm9 * zmm6) + zmm1
	vfmadd231pd	zmm0, zmm7, zmm9        # zmm0 = (zmm7 * zmm9) + zmm0
	inc	rsi
	add	r8, rcx
	cmp	rsi, rdx
	jle	.LBB0_7
.LBB0_8:                                # %L203
	vmovupd	zmmword ptr [rdi], zmm2
	vmovupd	zmmword ptr [rdi + 64], zmm5
	vmovupd	zmmword ptr [rdi + 8*rbx], zmm4
	vmovupd	zmmword ptr [rdi + 8*rbx + 64], zmm3
	shl	rbx, 4
	vmovupd	zmmword ptr [rdi + rbx], zmm1
	vmovupd	zmmword ptr [rdi + rbx + 64], zmm0
	pop	rbx
	pop	r12
	pop	r14
	pop	r15
	pop	rbp
	vzeroupper
	ret
.Lfunc_end0:
	.size	"julia_tile!_5456", .Lfunc_end0-"julia_tile!_5456"
                                        # -- End function
	.section	".note.GNU-stack","",@progbits
