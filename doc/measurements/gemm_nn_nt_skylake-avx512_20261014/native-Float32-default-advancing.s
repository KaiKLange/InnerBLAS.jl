	.file	"tile!"
	.section	.ltext,"axl",@progbits
	.globl	"julia_tile!_4456"              # -- Begin function julia_tile!_4456
	.p2align	4
	.type	"julia_tile!_4456",@function
"julia_tile!_4456":                     # @"julia_tile!_4456"
; Function Signature: tile!(Base.Val{:advancing}, InnerBLAS.RegisterTile{16, 1, 6, 1}, Array{Float32, 2}, Base.SubArray{Float32, 2, Array{Float32, 2}, Tuple{Base.UnitRange{Int64}, Base.Slice{Base.OneTo{Int64}}}, false}, Array{Float32, 2})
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
	mov	r15, qword ptr [rdi]
	mov	r9, qword ptr [rdi + 16]
	mov	rdx, qword ptr [rcx]
	mov	r10, qword ptr [rcx + 16]
	mov	r8, qword ptr [rsi + 8]
	lea	rsi, [rdx + 4*r8 - 4]
	mov	rcx, qword ptr [rdi + 24]
	lea	rdi, [4*r10]
	lea	r11, [rdi + 2*rdi]
	mov	rbx, r10
	shl	rbx, 4
	lea	r14, [rdi + 4*rdi]
	test	rcx, rcx
	mov	qword ptr [rbp - 48], r15       # 8-byte Spill
	jle	.LBB0_1
# %bb.7:                                # %L141.lr.ph
	shl	r10, 3
	lea	r8, [4*r9]
	mov	edx, 1
	vxorps	xmm0, xmm0, xmm0
	vxorps	xmm1, xmm1, xmm1
	vxorps	xmm2, xmm2, xmm2
	vxorps	xmm4, xmm4, xmm4
	vxorps	xmm5, xmm5, xmm5
	vxorps	xmm3, xmm3, xmm3
	.p2align	4
.LBB0_8:                                # %L141
                                        # =>This Inner Loop Header: Depth=1
	vmovups	zmm6, zmmword ptr [r15]
	vfmadd231ps	zmm3, zmm6, dword ptr [rsi]{1to16} # zmm3 = (zmm6 * mem) + zmm3
	inc	rdx
	lea	r12, [rsi + rdi]
	vfmadd231ps	zmm5, zmm6, dword ptr [rsi + rdi]{1to16} # zmm5 = (zmm6 * mem) + zmm5
	vfmadd231ps	zmm4, zmm6, dword ptr [rdi + r12]{1to16} # zmm4 = (zmm6 * mem) + zmm4
	add	r12, rdi
	vfmadd231ps	zmm2, zmm6, dword ptr [rdi + r12]{1to16} # zmm2 = (zmm6 * mem) + zmm2
	add	r12, rdi
	vfmadd231ps	zmm1, zmm6, dword ptr [rdi + r12]{1to16} # zmm1 = (zmm6 * mem) + zmm1
	add	r12, rdi
	vfmadd231ps	zmm0, zmm6, dword ptr [rdi + r12]{1to16} # zmm0 = (zmm6 * mem) + zmm0
	add	rsi, 4
	add	r15, r8
	cmp	rdx, rcx
	jle	.LBB0_8
# %bb.2:                                # %L182.preheader.loopexit
	mov	r13, rdx
	neg	r13
	add	r14, rsi
	add	rbx, rsi
	add	r11, rsi
	add	r10, rsi
	add	rdi, rsi
	jmp	.LBB0_3
.LBB0_1:
	lea	rdx, [rdx + 4*r8]
	lea	rdi, [rdx + 4*r10]
	add	rdi, -4
	lea	r10, [rdx + 8*r10]
	add	r10, -4
	add	r11, rsi
	add	rbx, rdx
	add	rbx, -4
	add	r14, rsi
	mov	r13, -1
	vxorps	xmm3, xmm3, xmm3
	mov	edx, 1
	vxorps	xmm5, xmm5, xmm5
	vxorps	xmm4, xmm4, xmm4
	vxorps	xmm2, xmm2, xmm2
	vxorps	xmm1, xmm1, xmm1
	vxorps	xmm0, xmm0, xmm0
.LBB0_3:                                # %L182.preheader
	mov	r15, qword ptr [rax]
	mov	r12, qword ptr [rax + 16]
	cmp	rdx, rcx
	jg	.LBB0_6
# %bb.4:                                # %L216.lr.ph
	lea	r8, [4*r9]
	lea	r14, [r14 + 4*r13]
	lea	rbx, [rbx + 4*r13]
	lea	r11, [r11 + 4*r13]
	lea	r10, [r10 + 4*r13]
	lea	rdi, [rdi + 4*r13]
	lea	rsi, [rsi + 4*r13]
	lea	r13, [rdx - 1]
	imul	r13, r9
	mov	r9, qword ptr [rbp - 48]        # 8-byte Reload
	lea	r9, [r9 + 4*r13]
	.p2align	4
.LBB0_5:                                # %L216
                                        # =>This Inner Loop Header: Depth=1
	vmovups	zmm6, zmmword ptr [r9]
	vfmadd231ps	zmm3, zmm6, dword ptr [rsi + 4*rdx]{1to16} # zmm3 = (zmm6 * mem) + zmm3
	vfmadd231ps	zmm5, zmm6, dword ptr [rdi + 4*rdx]{1to16} # zmm5 = (zmm6 * mem) + zmm5
	vfmadd231ps	zmm4, zmm6, dword ptr [r10 + 4*rdx]{1to16} # zmm4 = (zmm6 * mem) + zmm4
	vfmadd231ps	zmm2, zmm6, dword ptr [r11 + 4*rdx]{1to16} # zmm2 = (zmm6 * mem) + zmm2
	vfmadd231ps	zmm1, zmm6, dword ptr [rbx + 4*rdx]{1to16} # zmm1 = (zmm6 * mem) + zmm1
	vfmadd231ps	zmm0, zmm6, dword ptr [r14 + 4*rdx]{1to16} # zmm0 = (zmm6 * mem) + zmm0
	inc	rdx
	add	r9, r8
	cmp	rdx, rcx
	jle	.LBB0_5
.LBB0_6:                                # %L257
	vmovups	zmmword ptr [r15], zmm3
	vmovups	zmmword ptr [r15 + 4*r12], zmm5
	vmovups	zmmword ptr [r15 + 8*r12], zmm4
	lea	rcx, [r12 + 2*r12]
	vmovups	zmmword ptr [r15 + 4*rcx], zmm2
	lea	rcx, [r12 + 4*r12]
	shl	r12, 4
	vmovups	zmmword ptr [r15 + r12], zmm1
	vmovups	zmmword ptr [r15 + 4*rcx], zmm0
	pop	rbx
	pop	r12
	pop	r13
	pop	r14
	pop	r15
	pop	rbp
	vzeroupper
	ret
.Lfunc_end0:
	.size	"julia_tile!_4456", .Lfunc_end0-"julia_tile!_4456"
                                        # -- End function
	.section	".note.GNU-stack","",@progbits
