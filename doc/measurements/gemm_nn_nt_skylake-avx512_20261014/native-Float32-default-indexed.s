	.file	"tile!"
	.section	.ltext,"axl",@progbits
	.globl	"julia_tile!_4416"              # -- Begin function julia_tile!_4416
	.p2align	4
	.type	"julia_tile!_4416",@function
"julia_tile!_4416":                     # @"julia_tile!_4416"
; Function Signature: tile!(Base.Val{:indexed}, InnerBLAS.RegisterTile{16, 1, 6, 1}, Array{Float32, 2}, Base.SubArray{Float32, 2, Array{Float32, 2}, Tuple{Base.UnitRange{Int64}, Base.Slice{Base.OneTo{Int64}}}, false}, Array{Float32, 2})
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
	mov	rcx, qword ptr [rdx]
	mov	r12, qword ptr [rdi]
	mov	r9, qword ptr [rdi + 16]
	mov	r10, qword ptr [rcx]
	mov	rbx, qword ptr [rcx + 16]
	mov	r11, qword ptr [rsi + 8]
	mov	rcx, qword ptr [rdi + 24]
	lea	rdx, [4*rbx]
	test	rcx, rcx
	mov	qword ptr [rbp - 48], r12       # 8-byte Spill
	jle	.LBB0_1
# %bb.6:                                # %L103.lr.ph
	lea	rdi, [r10 + 4*r11]
	lea	r14, [4*r9]
	mov	r13d, 1
	vxorps	xmm0, xmm0, xmm0
	lea	r15, [rdx + rdx]
	vxorps	xmm1, xmm1, xmm1
	vxorps	xmm2, xmm2, xmm2
	vxorps	xmm4, xmm4, xmm4
	vxorps	xmm5, xmm5, xmm5
	vxorps	xmm3, xmm3, xmm3
	.p2align	4
.LBB0_7:                                # %L103
                                        # =>This Inner Loop Header: Depth=1
	vmovups	zmm6, zmmword ptr [r12]
	lea	rsi, [rdi + 4*r13]
	vfmadd231ps	zmm3, zmm6, dword ptr [rdi + 4*r13 - 8]{1to16} # zmm3 = (zmm6 * mem) + zmm3
	lea	r8, [rdx + rsi]
	add	r8, -8
	vfmadd231ps	zmm5, zmm6, dword ptr [rsi + 4*rbx - 8]{1to16} # zmm5 = (zmm6 * mem) + zmm5
	add	r8, rdx
	vfmadd231ps	zmm4, zmm6, dword ptr [rsi + 8*rbx - 8]{1to16} # zmm4 = (zmm6 * mem) + zmm4
	vfmadd231ps	zmm2, zmm6, dword ptr [r8 + 4*rbx]{1to16} # zmm2 = (zmm6 * mem) + zmm2
	vfmadd231ps	zmm1, zmm6, dword ptr [r8 + 8*rbx]{1to16} # zmm1 = (zmm6 * mem) + zmm1
	lea	rsi, [r13 + 1]
	add	r8, r15
	vfmadd231ps	zmm0, zmm6, dword ptr [r8 + 4*rbx]{1to16} # zmm0 = (zmm6 * mem) + zmm0
	add	r12, r14
	mov	r13, rsi
	cmp	rsi, rcx
	jle	.LBB0_7
	jmp	.LBB0_2
.LBB0_1:
	vxorps	xmm3, xmm3, xmm3
	mov	esi, 1
	vxorps	xmm5, xmm5, xmm5
	vxorps	xmm4, xmm4, xmm4
	vxorps	xmm2, xmm2, xmm2
	vxorps	xmm1, xmm1, xmm1
	vxorps	xmm0, xmm0, xmm0
.LBB0_2:                                # %L137.preheader
	mov	rdi, qword ptr [rax]
	mov	rbx, qword ptr [rax + 16]
	cmp	rsi, rcx
	jg	.LBB0_5
# %bb.3:                                # %L152.lr.ph
	shl	r11, 2
	lea	r14, [4*r9]
	add	r10, r11
	add	r10, -8
	lea	r11, [rsi - 1]
	imul	r11, r9
	mov	r8, qword ptr [rbp - 48]        # 8-byte Reload
	lea	r8, [r8 + 4*r11]
	.p2align	4
.LBB0_4:                                # %L152
                                        # =>This Inner Loop Header: Depth=1
	vmovups	zmm6, zmmword ptr [r8]
	vfmadd231ps	zmm3, zmm6, dword ptr [r10 + 4*rsi]{1to16} # zmm3 = (zmm6 * mem) + zmm3
	lea	r9, [r10 + 4*rsi]
	vfmadd231ps	zmm5, zmm6, dword ptr [rdx + r9]{1to16} # zmm5 = (zmm6 * mem) + zmm5
	add	r9, rdx
	vfmadd231ps	zmm4, zmm6, dword ptr [rdx + r9]{1to16} # zmm4 = (zmm6 * mem) + zmm4
	add	r9, rdx
	vfmadd231ps	zmm2, zmm6, dword ptr [rdx + r9]{1to16} # zmm2 = (zmm6 * mem) + zmm2
	add	r9, rdx
	vfmadd231ps	zmm1, zmm6, dword ptr [rdx + r9]{1to16} # zmm1 = (zmm6 * mem) + zmm1
	add	r9, rdx
	vfmadd231ps	zmm0, zmm6, dword ptr [rdx + r9]{1to16} # zmm0 = (zmm6 * mem) + zmm0
	inc	rsi
	add	r8, r14
	cmp	rsi, rcx
	jle	.LBB0_4
.LBB0_5:                                # %L187
	vmovups	zmmword ptr [rdi], zmm3
	vmovups	zmmword ptr [rdi + 4*rbx], zmm5
	vmovups	zmmword ptr [rdi + 8*rbx], zmm4
	lea	rcx, [rbx + 2*rbx]
	vmovups	zmmword ptr [rdi + 4*rcx], zmm2
	lea	rcx, [rbx + 4*rbx]
	shl	rbx, 4
	vmovups	zmmword ptr [rdi + rbx], zmm1
	vmovups	zmmword ptr [rdi + 4*rcx], zmm0
	pop	rbx
	pop	r12
	pop	r13
	pop	r14
	pop	r15
	pop	rbp
	vzeroupper
	ret
.Lfunc_end0:
	.size	"julia_tile!_4416", .Lfunc_end0-"julia_tile!_4416"
                                        # -- End function
	.section	".note.GNU-stack","",@progbits
