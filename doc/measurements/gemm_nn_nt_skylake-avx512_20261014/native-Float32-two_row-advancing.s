	.file	"tile!"
	.section	.ltext,"axl",@progbits
	.globl	"julia_tile!_4786"              # -- Begin function julia_tile!_4786
	.p2align	4
	.type	"julia_tile!_4786",@function
"julia_tile!_4786":                     # @"julia_tile!_4786"
; Function Signature: tile!(Base.Val{:advancing}, InnerBLAS.RegisterTile{16, 2, 3, 2}, Array{Float32, 2}, Base.SubArray{Float32, 2, Array{Float32, 2}, Tuple{Base.UnitRange{Int64}, Base.Slice{Base.OneTo{Int64}}}, false}, Array{Float32, 2})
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
	mov	r10, qword ptr [rdx + 16]
	mov	rsi, qword ptr [rsi + 8]
	lea	r9, [r11 + 4*rsi]
	add	r9, -4
	mov	rdx, qword ptr [rdi + 24]
	cmp	rdx, 2
	jge	.LBB0_2
# %bb.1:
	lea	rsi, [r11 + 4*rsi]
	lea	rdi, [rsi + 4*r10]
	add	rdi, -4
	lea	r10, [rsi + 8*r10 - 4]
	mov	r14, -1
	vxorps	xmm2, xmm2, xmm2
	mov	esi, 1
	vxorps	xmm5, xmm5, xmm5
	vxorps	xmm4, xmm4, xmm4
	vxorps	xmm3, xmm3, xmm3
	vxorps	xmm1, xmm1, xmm1
	vxorps	xmm0, xmm0, xmm0
	jmp	.LBB0_5
.LBB0_2:                                # %L109.preheader.lr.ph
	lea	rdi, [4*r10]
	shl	r10, 3
	lea	r11, [r8 + 64]
	lea	rbx, [8*rcx]
	vxorps	xmm0, xmm0, xmm0
	mov	esi, 1
	mov	r14d, 2
	vxorps	xmm1, xmm1, xmm1
	vxorps	xmm3, xmm3, xmm3
	vxorps	xmm4, xmm4, xmm4
	vxorps	xmm5, xmm5, xmm5
	vxorps	xmm2, xmm2, xmm2
	.p2align	4
.LBB0_3:                                # %L109.preheader
                                        # =>This Inner Loop Header: Depth=1
	vmovups	zmm6, zmmword ptr [r11 - 64]
	vmovups	zmm7, zmmword ptr [r11]
	vbroadcastss	zmm8, dword ptr [r9]
	vfmadd231ps	zmm2, zmm6, zmm8        # zmm2 = (zmm6 * zmm8) + zmm2
	vfmadd231ps	zmm5, zmm7, zmm8        # zmm5 = (zmm7 * zmm8) + zmm5
	vbroadcastss	zmm8, dword ptr [r9 + rdi]
	vfmadd231ps	zmm4, zmm6, zmm8        # zmm4 = (zmm6 * zmm8) + zmm4
	vbroadcastss	zmm9, dword ptr [r9 + r10]
	vfmadd231ps	zmm3, zmm7, zmm8        # zmm3 = (zmm7 * zmm8) + zmm3
	vfmadd231ps	zmm1, zmm9, zmm6        # zmm1 = (zmm9 * zmm6) + zmm1
	vmovups	zmm6, zmmword ptr [r11 + 4*rcx - 64]
	vmovups	zmm8, zmmword ptr [r11 + 4*rcx]
	vfmadd231ps	zmm0, zmm7, zmm9        # zmm0 = (zmm7 * zmm9) + zmm0
	vbroadcastss	zmm7, dword ptr [r9 + 4]
	vfmadd231ps	zmm2, zmm6, zmm7        # zmm2 = (zmm6 * zmm7) + zmm2
	vbroadcastss	zmm9, dword ptr [r9 + rdi + 4]
	vfmadd231ps	zmm5, zmm8, zmm7        # zmm5 = (zmm8 * zmm7) + zmm5
	vfmadd231ps	zmm4, zmm6, zmm9        # zmm4 = (zmm6 * zmm9) + zmm4
	vfmadd231ps	zmm3, zmm8, zmm9        # zmm3 = (zmm8 * zmm9) + zmm3
	vbroadcastss	zmm7, dword ptr [r9 + r10 + 4]
	vfmadd231ps	zmm1, zmm7, zmm6        # zmm1 = (zmm7 * zmm6) + zmm1
	vfmadd231ps	zmm0, zmm8, zmm7        # zmm0 = (zmm8 * zmm7) + zmm0
	add	r9, 8
	add	rsi, 2
	add	r14, 2
	add	r11, rbx
	cmp	r14, rdx
	jle	.LBB0_3
# %bb.4:                                # %L164.preheader.loopexit
	mov	r14, rsi
	neg	r14
	add	r10, r9
	add	rdi, r9
.LBB0_5:                                # %L164.preheader
	mov	r11, qword ptr [rax]
	mov	rbx, qword ptr [rax + 16]
	cmp	rsi, rdx
	jg	.LBB0_8
# %bb.6:                                # %L189.preheader
	lea	r10, [r10 + 4*r14]
	lea	rdi, [rdi + 4*r14]
	lea	r9, [r9 + 4*r14]
	lea	r14, [rsi - 1]
	imul	r14, rcx
	lea	r8, [r8 + 4*r14]
	add	r8, 64
	shl	rcx, 2
	.p2align	4
.LBB0_7:                                # %L189
                                        # =>This Inner Loop Header: Depth=1
	vmovups	zmm6, zmmword ptr [r8 - 64]
	vmovups	zmm7, zmmword ptr [r8]
	vbroadcastss	zmm8, dword ptr [r9 + 4*rsi]
	vfmadd231ps	zmm2, zmm6, zmm8        # zmm2 = (zmm6 * zmm8) + zmm2
	vfmadd231ps	zmm5, zmm7, zmm8        # zmm5 = (zmm7 * zmm8) + zmm5
	vbroadcastss	zmm8, dword ptr [rdi + 4*rsi]
	vfmadd231ps	zmm4, zmm6, zmm8        # zmm4 = (zmm6 * zmm8) + zmm4
	vbroadcastss	zmm9, dword ptr [r10 + 4*rsi]
	vfmadd231ps	zmm3, zmm7, zmm8        # zmm3 = (zmm7 * zmm8) + zmm3
	vfmadd231ps	zmm1, zmm9, zmm6        # zmm1 = (zmm9 * zmm6) + zmm1
	vfmadd231ps	zmm0, zmm7, zmm9        # zmm0 = (zmm7 * zmm9) + zmm0
	inc	rsi
	add	r8, rcx
	cmp	rsi, rdx
	jle	.LBB0_7
.LBB0_8:                                # %L225
	vmovups	zmmword ptr [r11], zmm2
	vmovups	zmmword ptr [r11 + 64], zmm5
	vmovups	zmmword ptr [r11 + 4*rbx], zmm4
	vmovups	zmmword ptr [r11 + 4*rbx + 64], zmm3
	vmovups	zmmword ptr [r11 + 8*rbx], zmm1
	vmovups	zmmword ptr [r11 + 8*rbx + 64], zmm0
	pop	rbx
	pop	r14
	pop	rbp
	vzeroupper
	ret
.Lfunc_end0:
	.size	"julia_tile!_4786", .Lfunc_end0-"julia_tile!_4786"
                                        # -- End function
	.section	".note.GNU-stack","",@progbits
