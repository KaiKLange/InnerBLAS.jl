	.file	"tile!"
	.section	.ltext,"axl",@progbits
	.globl	"julia_tile!_5118"              # -- Begin function julia_tile!_5118
	.p2align	4
	.type	"julia_tile!_5118",@function
"julia_tile!_5118":                     # @"julia_tile!_5118"
; Function Signature: tile!(Base.Val{:baseline}, InnerBLAS.RegisterTile{8, 1, 6, 1}, Array{Float64, 2}, Base.SubArray{Float64, 2, Array{Float64, 2}, Tuple{Base.UnitRange{Int64}, Base.Slice{Base.OneTo{Int64}}}, false}, Array{Float64, 2})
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
	mov	r8, qword ptr [rdi]
	mov	r9, qword ptr [rdi + 16]
	mov	r10, qword ptr [rcx]
	mov	rcx, qword ptr [rcx + 16]
	mov	r11, qword ptr [rsi + 8]
	mov	rdx, qword ptr [rdi + 24]
	test	rdx, rdx
	jle	.LBB0_1
# %bb.6:                                # %L73.lr.ph
	lea	rdi, [r10 + 8*r11]
	lea	rbx, [8*r9]
	lea	r14, [8*rcx]
	mov	r12d, 1
	vxorpd	xmm0, xmm0, xmm0
	mov	r15, r8
	vxorpd	xmm1, xmm1, xmm1
	vxorpd	xmm2, xmm2, xmm2
	vxorpd	xmm3, xmm3, xmm3
	vxorpd	xmm5, xmm5, xmm5
	vxorpd	xmm4, xmm4, xmm4
	.p2align	4
.LBB0_7:                                # %L73
                                        # =>This Inner Loop Header: Depth=1
	vmovupd	zmm6, zmmword ptr [r15]
	vfmadd231pd	zmm4, zmm6, qword ptr [rdi + 8*r12 - 16]{1to8} # zmm4 = (zmm6 * mem) + zmm4
	lea	rsi, [rdi + 8*r12]
	lea	r13, [rsi + 8*rcx]
	add	r13, -16
	vfmadd231pd	zmm5, zmm6, qword ptr [rsi + 8*rcx - 16]{1to8} # zmm5 = (zmm6 * mem) + zmm5
	vfmadd231pd	zmm3, zmm6, qword ptr [r14 + r13]{1to8} # zmm3 = (zmm6 * mem) + zmm3
	add	r13, r14
	vfmadd231pd	zmm2, zmm6, qword ptr [r14 + r13]{1to8} # zmm2 = (zmm6 * mem) + zmm2
	add	r13, r14
	vfmadd231pd	zmm1, zmm6, qword ptr [r14 + r13]{1to8} # zmm1 = (zmm6 * mem) + zmm1
	lea	rsi, [r12 + 1]
	add	r13, r14
	vfmadd231pd	zmm0, zmm6, qword ptr [r14 + r13]{1to8} # zmm0 = (zmm6 * mem) + zmm0
	add	r15, rbx
	mov	r12, rsi
	cmp	rsi, rdx
	jle	.LBB0_7
	jmp	.LBB0_2
.LBB0_1:
	vxorpd	xmm4, xmm4, xmm4
	mov	esi, 1
	vxorpd	xmm5, xmm5, xmm5
	vxorpd	xmm3, xmm3, xmm3
	vxorpd	xmm2, xmm2, xmm2
	vxorpd	xmm1, xmm1, xmm1
	vxorpd	xmm0, xmm0, xmm0
.LBB0_2:                                # %L137.preheader
	mov	rdi, qword ptr [rax]
	mov	rbx, qword ptr [rax + 16]
	cmp	rsi, rdx
	jg	.LBB0_5
# %bb.3:                                # %L152.lr.ph
	shl	r11, 3
	lea	r14, [8*r9]
	add	r10, r11
	add	r10, -16
	lea	r11, [rsi - 1]
	imul	r11, r9
	lea	r8, [r8 + 8*r11]
	lea	r9, [8*rcx]
	.p2align	4
.LBB0_4:                                # %L152
                                        # =>This Inner Loop Header: Depth=1
	vmovupd	zmm6, zmmword ptr [r8]
	vfmadd231pd	zmm4, zmm6, qword ptr [r10 + 8*rsi]{1to8} # zmm4 = (zmm6 * mem) + zmm4
	lea	r11, [r10 + 8*rsi]
	lea	r15, [r11 + 8*rcx]
	vfmadd231pd	zmm5, zmm6, qword ptr [r11 + 8*rcx]{1to8} # zmm5 = (zmm6 * mem) + zmm5
	vfmadd231pd	zmm3, zmm6, qword ptr [r9 + r15]{1to8} # zmm3 = (zmm6 * mem) + zmm3
	add	r15, r9
	vfmadd231pd	zmm2, zmm6, qword ptr [r9 + r15]{1to8} # zmm2 = (zmm6 * mem) + zmm2
	add	r15, r9
	vfmadd231pd	zmm1, zmm6, qword ptr [r9 + r15]{1to8} # zmm1 = (zmm6 * mem) + zmm1
	add	r15, r9
	vfmadd231pd	zmm0, zmm6, qword ptr [r9 + r15]{1to8} # zmm0 = (zmm6 * mem) + zmm0
	inc	rsi
	add	r8, r14
	cmp	rsi, rdx
	jle	.LBB0_4
.LBB0_5:                                # %L217
	vmovupd	zmmword ptr [rdi], zmm4
	vmovupd	zmmword ptr [rdi + 8*rbx], zmm5
	mov	rcx, rbx
	shl	rcx, 4
	vmovupd	zmmword ptr [rdi + rcx], zmm3
	lea	rcx, [rbx + 2*rbx]
	vmovupd	zmmword ptr [rdi + 8*rcx], zmm2
	lea	rcx, [rbx + 4*rbx]
	shl	rbx, 5
	vmovupd	zmmword ptr [rdi + rbx], zmm1
	vmovupd	zmmword ptr [rdi + 8*rcx], zmm0
	pop	rbx
	pop	r12
	pop	r13
	pop	r14
	pop	r15
	pop	rbp
	vzeroupper
	ret
.Lfunc_end0:
	.size	"julia_tile!_5118", .Lfunc_end0-"julia_tile!_5118"
                                        # -- End function
	.section	".note.GNU-stack","",@progbits
