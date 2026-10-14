	.file	"tile!"
	.section	.ltext,"axl",@progbits
	.globl	"julia_tile!_4750"              # -- Begin function julia_tile!_4750
	.p2align	4
	.type	"julia_tile!_4750",@function
"julia_tile!_4750":                     # @"julia_tile!_4750"
; Function Signature: tile!(Base.Val{:indexed}, InnerBLAS.RegisterTile{16, 2, 3, 2}, Array{Float32, 2}, Base.SubArray{Float32, 2, Array{Float32, 2}, Tuple{Base.UnitRange{Int64}, Base.Slice{Base.OneTo{Int64}}}, false}, Array{Float32, 2})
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
	lea	r10, [4*rsi]
	mov	rdx, qword ptr [rdi + 24]
	lea	rdi, [4*r11]
	cmp	rdx, 2
	jge	.LBB0_2
# %bb.1:
	vxorps	xmm2, xmm2, xmm2
	mov	esi, 1
	vxorps	xmm5, xmm5, xmm5
	vxorps	xmm4, xmm4, xmm4
	vxorps	xmm3, xmm3, xmm3
	vxorps	xmm1, xmm1, xmm1
	vxorps	xmm0, xmm0, xmm0
	jmp	.LBB0_5
.LBB0_2:                                # %L89.preheader.lr.ph
	lea	rbx, [r9 + 4*rsi]
	lea	r14, [rbx + 8*r11]
	add	r14, -4
	lea	r15, [r8 + 64]
	lea	rsi, [r10 + rdi]
	lea	r12, [r9 + rsi - 4]
	lea	r13, [8*rcx]
	vxorps	xmm0, xmm0, xmm0
	mov	esi, 2
	vxorps	xmm1, xmm1, xmm1
	vxorps	xmm3, xmm3, xmm3
	vxorps	xmm4, xmm4, xmm4
	vxorps	xmm5, xmm5, xmm5
	vxorps	xmm2, xmm2, xmm2
	.p2align	4
.LBB0_3:                                # %L89.preheader
                                        # =>This Inner Loop Header: Depth=1
	vmovups	zmm6, zmmword ptr [r15 - 64]
	vmovups	zmm7, zmmword ptr [r15]
	vbroadcastss	zmm8, dword ptr [rbx + 4*rsi - 12]
	vfmadd231ps	zmm2, zmm6, zmm8        # zmm2 = (zmm6 * zmm8) + zmm2
	vfmadd231ps	zmm5, zmm7, zmm8        # zmm5 = (zmm7 * zmm8) + zmm5
	vbroadcastss	zmm8, dword ptr [r12 + 4*rsi - 8]
	vfmadd231ps	zmm4, zmm6, zmm8        # zmm4 = (zmm6 * zmm8) + zmm4
	vfmadd231ps	zmm3, zmm7, zmm8        # zmm3 = (zmm7 * zmm8) + zmm3
	vbroadcastss	zmm8, dword ptr [r14 + 4*rsi - 8]
	vfmadd231ps	zmm1, zmm8, zmm6        # zmm1 = (zmm8 * zmm6) + zmm1
	vmovups	zmm6, zmmword ptr [r15 + 4*rcx - 64]
	vfmadd231ps	zmm0, zmm7, zmm8        # zmm0 = (zmm7 * zmm8) + zmm0
	vmovups	zmm7, zmmword ptr [r15 + 4*rcx]
	vbroadcastss	zmm8, dword ptr [rbx + 4*rsi - 8]
	vfmadd231ps	zmm2, zmm6, zmm8        # zmm2 = (zmm6 * zmm8) + zmm2
	vfmadd231ps	zmm5, zmm7, zmm8        # zmm5 = (zmm7 * zmm8) + zmm5
	vbroadcastss	zmm8, dword ptr [r12 + 4*rsi - 4]
	vfmadd231ps	zmm4, zmm6, zmm8        # zmm4 = (zmm6 * zmm8) + zmm4
	vbroadcastss	zmm9, dword ptr [r14 + 4*rsi - 4]
	vfmadd231ps	zmm3, zmm7, zmm8        # zmm3 = (zmm7 * zmm8) + zmm3
	vfmadd231ps	zmm1, zmm9, zmm6        # zmm1 = (zmm9 * zmm6) + zmm1
	vfmadd231ps	zmm0, zmm7, zmm9        # zmm0 = (zmm7 * zmm9) + zmm0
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
	shl	r11, 3
	lea	r15, [r10 + r9]
	add	r11, r15
	add	r11, -8
	add	rdi, r15
	add	rdi, -8
	add	r9, r10
	add	r9, -8
	lea	r10, [rsi - 1]
	imul	r10, rcx
	lea	r8, [r8 + 4*r10]
	add	r8, 64
	shl	rcx, 2
	.p2align	4
.LBB0_7:                                # %L155
                                        # =>This Inner Loop Header: Depth=1
	vmovups	zmm6, zmmword ptr [r8 - 64]
	vmovups	zmm7, zmmword ptr [r8]
	vbroadcastss	zmm8, dword ptr [r9 + 4*rsi]
	vfmadd231ps	zmm2, zmm6, zmm8        # zmm2 = (zmm6 * zmm8) + zmm2
	vfmadd231ps	zmm5, zmm7, zmm8        # zmm5 = (zmm7 * zmm8) + zmm5
	vbroadcastss	zmm8, dword ptr [rdi + 4*rsi]
	vfmadd231ps	zmm4, zmm6, zmm8        # zmm4 = (zmm6 * zmm8) + zmm4
	vbroadcastss	zmm9, dword ptr [r11 + 4*rsi]
	vfmadd231ps	zmm3, zmm7, zmm8        # zmm3 = (zmm7 * zmm8) + zmm3
	vfmadd231ps	zmm1, zmm9, zmm6        # zmm1 = (zmm9 * zmm6) + zmm1
	vfmadd231ps	zmm0, zmm7, zmm9        # zmm0 = (zmm7 * zmm9) + zmm0
	inc	rsi
	add	r8, rcx
	cmp	rsi, rdx
	jle	.LBB0_7
.LBB0_8:                                # %L188
	vmovups	zmmword ptr [rbx], zmm2
	vmovups	zmmword ptr [rbx + 64], zmm5
	vmovups	zmmword ptr [rbx + 4*r14], zmm4
	vmovups	zmmword ptr [rbx + 4*r14 + 64], zmm3
	vmovups	zmmword ptr [rbx + 8*r14], zmm1
	vmovups	zmmword ptr [rbx + 8*r14 + 64], zmm0
	pop	rbx
	pop	r12
	pop	r13
	pop	r14
	pop	r15
	pop	rbp
	vzeroupper
	ret
.Lfunc_end0:
	.size	"julia_tile!_4750", .Lfunc_end0-"julia_tile!_4750"
                                        # -- End function
	.section	".note.GNU-stack","",@progbits
