	.file	"tile!"
	.section	.ltext,"axl",@progbits
	.globl	"julia_tile!_5198"              # -- Begin function julia_tile!_5198
	.p2align	4
	.type	"julia_tile!_5198",@function
"julia_tile!_5198":                     # @"julia_tile!_5198"
; Function Signature: tile!(Base.Val{:advancing}, InnerBLAS.RegisterTile{8, 1, 6, 1}, Array{Float64, 2}, Base.SubArray{Float64, 2, Array{Float64, 2}, Tuple{Base.UnitRange{Int64}, Base.Slice{Base.OneTo{Int64}}}, false}, Array{Float64, 2})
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
	mov	rdx, qword ptr [rcx]
	mov	r8, qword ptr [rcx + 16]
	mov	r15, qword ptr [rsi + 8]
	lea	rsi, [rdx + 8*r15 - 8]
	mov	rcx, qword ptr [rdi + 24]
	lea	r10, [8*r8]
	mov	rdi, r8
	shl	rdi, 4
	lea	r11, [r10 + 2*r10]
	mov	rbx, r8
	shl	rbx, 5
	lea	r14, [r10 + 4*r10]
	test	rcx, rcx
	mov	qword ptr [rbp - 48], r12       # 8-byte Spill
	jle	.LBB0_1
# %bb.7:                                # %L141.lr.ph
	lea	r8, [8*r9]
	mov	edx, 1
	vxorpd	xmm0, xmm0, xmm0
	mov	r15, r12
	vxorpd	xmm1, xmm1, xmm1
	vxorpd	xmm2, xmm2, xmm2
	vxorpd	xmm3, xmm3, xmm3
	vxorpd	xmm5, xmm5, xmm5
	vxorpd	xmm4, xmm4, xmm4
	.p2align	4
.LBB0_8:                                # %L141
                                        # =>This Inner Loop Header: Depth=1
	vmovupd	zmm6, zmmword ptr [r15]
	vfmadd231pd	zmm4, zmm6, qword ptr [rsi]{1to8} # zmm4 = (zmm6 * mem) + zmm4
	inc	rdx
	lea	r12, [rsi + r10]
	vfmadd231pd	zmm5, zmm6, qword ptr [rsi + r10]{1to8} # zmm5 = (zmm6 * mem) + zmm5
	vfmadd231pd	zmm3, zmm6, qword ptr [r10 + r12]{1to8} # zmm3 = (zmm6 * mem) + zmm3
	add	r12, r10
	vfmadd231pd	zmm2, zmm6, qword ptr [r10 + r12]{1to8} # zmm2 = (zmm6 * mem) + zmm2
	add	r12, r10
	vfmadd231pd	zmm1, zmm6, qword ptr [r10 + r12]{1to8} # zmm1 = (zmm6 * mem) + zmm1
	add	r12, r10
	vfmadd231pd	zmm0, zmm6, qword ptr [r10 + r12]{1to8} # zmm0 = (zmm6 * mem) + zmm0
	add	rsi, 8
	add	r15, r8
	cmp	rdx, rcx
	jle	.LBB0_8
# %bb.2:                                # %L182.preheader.loopexit
	mov	r13, rdx
	neg	r13
	add	r14, rsi
	add	rbx, rsi
	add	r11, rsi
	add	rdi, rsi
	add	r10, rsi
	jmp	.LBB0_3
.LBB0_1:
	lea	rdx, [rdx + 8*r15]
	lea	r10, [rdx + 8*r8]
	add	r10, -8
	add	rdi, rdx
	add	rdi, -8
	add	r11, rsi
	add	rbx, rdx
	add	rbx, -8
	add	r14, rsi
	mov	r13, -1
	vxorpd	xmm4, xmm4, xmm4
	mov	edx, 1
	vxorpd	xmm5, xmm5, xmm5
	vxorpd	xmm3, xmm3, xmm3
	vxorpd	xmm2, xmm2, xmm2
	vxorpd	xmm1, xmm1, xmm1
	vxorpd	xmm0, xmm0, xmm0
.LBB0_3:                                # %L182.preheader
	mov	r15, qword ptr [rax]
	mov	r12, qword ptr [rax + 16]
	cmp	rdx, rcx
	jg	.LBB0_6
# %bb.4:                                # %L216.lr.ph
	lea	r8, [8*r9]
	lea	r14, [r14 + 8*r13]
	lea	rbx, [rbx + 8*r13]
	lea	r11, [r11 + 8*r13]
	lea	rdi, [rdi + 8*r13]
	lea	r10, [r10 + 8*r13]
	lea	rsi, [rsi + 8*r13]
	lea	r13, [rdx - 1]
	imul	r13, r9
	mov	r9, qword ptr [rbp - 48]        # 8-byte Reload
	lea	r9, [r9 + 8*r13]
	.p2align	4
.LBB0_5:                                # %L216
                                        # =>This Inner Loop Header: Depth=1
	vmovupd	zmm6, zmmword ptr [r9]
	vfmadd231pd	zmm4, zmm6, qword ptr [rsi + 8*rdx]{1to8} # zmm4 = (zmm6 * mem) + zmm4
	vfmadd231pd	zmm5, zmm6, qword ptr [r10 + 8*rdx]{1to8} # zmm5 = (zmm6 * mem) + zmm5
	vfmadd231pd	zmm3, zmm6, qword ptr [rdi + 8*rdx]{1to8} # zmm3 = (zmm6 * mem) + zmm3
	vfmadd231pd	zmm2, zmm6, qword ptr [r11 + 8*rdx]{1to8} # zmm2 = (zmm6 * mem) + zmm2
	vfmadd231pd	zmm1, zmm6, qword ptr [rbx + 8*rdx]{1to8} # zmm1 = (zmm6 * mem) + zmm1
	vfmadd231pd	zmm0, zmm6, qword ptr [r14 + 8*rdx]{1to8} # zmm0 = (zmm6 * mem) + zmm0
	inc	rdx
	add	r9, r8
	cmp	rdx, rcx
	jle	.LBB0_5
.LBB0_6:                                # %L257
	vmovupd	zmmword ptr [r15], zmm4
	vmovupd	zmmword ptr [r15 + 8*r12], zmm5
	mov	rcx, r12
	shl	rcx, 4
	vmovupd	zmmword ptr [r15 + rcx], zmm3
	lea	rcx, [r12 + 2*r12]
	vmovupd	zmmword ptr [r15 + 8*rcx], zmm2
	lea	rcx, [r12 + 4*r12]
	shl	r12, 5
	vmovupd	zmmword ptr [r15 + r12], zmm1
	vmovupd	zmmword ptr [r15 + 8*rcx], zmm0
	pop	rbx
	pop	r12
	pop	r13
	pop	r14
	pop	r15
	pop	rbp
	vzeroupper
	ret
.Lfunc_end0:
	.size	"julia_tile!_5198", .Lfunc_end0-"julia_tile!_5198"
                                        # -- End function
	.section	".note.GNU-stack","",@progbits
