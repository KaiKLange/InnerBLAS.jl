"julia_trmm_arrays!_N":              
	push	rbp
	mov	rbp, rsp
	push	r14
	push	rbx
	mov	rax, qword ptr [rbp + 16]
	vxorpd	xmm1, xmm1, xmm1
	vucomisd	xmm0, xmm1
	jne	.LBB0_N
	jnp	.LBB0_N
	test	dil, 1
	je	.LBB0_N
	cmp	r9, 2047
	jg	.LBB0_N
	movzx	edi, sil
	movzx	esi, dl
	movabs	r10, offset "j_trmm_left!_N"
	mov	rdx, rcx
	mov	rcx, r8
	mov	r8, r9
	mov	r9, rax
	call	r10
	jmp	.LBB0_N
	movabs	rcx, offset "j_scale_columns!_N"
	mov	rdi, r8
	mov	rsi, r9
	mov	rdx, rax
	call	rcx
	jmp	.LBB0_N
	cmp	r9, 128
	jl	.LBB0_N
	cmp	rax, 400
	jl	.LBB0_N
	mov	r10, qword ptr [r8 + 8]
	mov	r11, r10
	shl	r11, 4
	test	r11, r11
	jle	.LBB0_N
	movzx	r10d, r10b
	test	r10, r10
	jne	.LBB0_N
	sub	rsp, 8
	movzx	r10d, dil
	movzx	r11d, sil
	movzx	ebx, dl
	movabs	rdi, offset ".L_j_const
	movabs	r14, offset "j_trmm_packed!_N"
	mov	esi, r10d
	mov	edx, r11d
	mov	r10, rcx
	mov	ecx, ebx
	mov	r11, r8
	mov	r8, r10
	mov	r10, r9
	mov	r9, r11
	push	qword ptr [rbp + 24]
	push	rax
	push	r10
	call	r14
	add	rsp, 32
	jmp	.LBB0_N
	cmp	r9, 128
	setl	r10b
	cmp	rax, 448
	setl	r11b
	or	r11b, r10b
	jne	.LBB0_N
	movabs	r10, 1099511627776
	cmp	r9, r10
	mov	rbx, r10
	cmovb	rbx, r9
	cmp	rax, r10
	cmovb	r10, rax
	mov	r11d, edx
	mov	rdx, r10
	mulx	rbx, r10, rbx
	mov	edx, r11d
	cmp	r10, 114688
	sbb	rbx, 0
	jae	.LBB0_N
	movzx	edi, sil
	movzx	esi, dl
	movabs	r10, offset "j_trmm_right!_N"
	mov	rdx, rcx
	mov	rcx, r8
	mov	r8, r9
	mov	r9, rax
	call	r10
	pop	rbx
	pop	r14
	pop	rbp
	ret
".L_j_const
