"julia_trmm_arrays!_N":              
	push	rbp
	mov	rbp, rsp
	push	r15
	push	r14
	push	r13
	push	r12
	push	rbx
	sub	rsp, 24
	mov	r10, qword ptr [rbp + 24]
	mov	r11, qword ptr [rbp + 16]
	vxorpd	xmm1, xmm1, xmm1
	vucomisd	xmm0, xmm1
	jne	.LBB0_N
	jnp	.LBB0_N
	test	sil, 1
	je	.LBB0_N
	cmp	r11, 2047
	jle	.LBB0_N
	cmp	r10, r11
	mov	rbx, r11
	cmovl	rbx, r10
	mov	rax, r11
	cmovg	rax, r10
	cmp	qword ptr [rdi + 904], rbx
	jg	.LBB0_N
	cmp	rax, qword ptr [rdi + 912]
	jg	.LBB0_N
	mov	rax, qword ptr [rdi + 880]
	test	rax, rax
	jle	.LBB0_N
	mov	r14, qword ptr [rdi + 24]
	test	r14, r14
	je	.LBB0_N
	mov	ebx, edx
	shr	rax, 8
	mov	rdx, rax
	or	rdx, r14
	shr	rdx, 32
	je	.LBB0_N
	xor	edx, edx
	idiv	r14
	jmp	.LBB0_N
	movabs	rax, offset "j_scale_columns!_N"
	mov	rsi, r9
	mov	rdx, r11
	mov	rcx, r10
	call	rax
	jmp	.LBB0_N
	cmp	r11, 128
	jl	.LBB0_N
	cmp	r10, 400
	jl	.LBB0_N
	mov	rax, qword ptr [r9 + 8]
	mov	rbx, rax
	shl	rbx, 4
	test	rbx, rbx
	jle	.LBB0_N
	movzx	eax, al
	test	rax, rax
	jne	.LBB0_N
	mov	r14, qword ptr [rdi + 16]
	mov	rax, qword ptr [rdi + 32]
	jmp	.LBB0_N
	movabs	rax, offset ".Ljl_sym
	cmp	qword ptr [rbp + 40], rax
	sete	al
	cmp	r11, 960
	setge	bl
	and	bl, al
	cmp	bl, 1
	jne	.LBB0_N
	mov	rax, r11
	shr	rax, 2
	mov	ebx, r11d
	and	ebx, 3
	cmp	rbx, 1
	sbb	rax, -1
	cmp	rax, r10
	jle	.LBB0_N
	sub	rsp, 8
	movzx	eax, dl
	movzx	esi, cl
	movabs	rbx, offset "j_trmm_left!_N"
	mov	r14, rdi
	mov	edi, eax
	mov	rdx, r8
	mov	rcx, r9
	mov	r8, r11
	mov	r9, r10
	push	r14
	call	rbx
	add	rsp, 16
	jmp	.LBB0_N
	cmp	r11, 128
	setl	al
	cmp	r10, 448
	setl	bl
	or	bl, al
	jne	.LBB0_N
	movabs	rax, 1099511627776
	cmp	r11, rax
	mov	r14, rax
	cmovb	r14, r11
	cmp	r10, rax
	cmovb	rax, r10
	mov	ebx, edx
	mov	rdx, rax
	mulx	rax, r14, r14
	mov	edx, ebx
	xor	ebx, ebx
	mov	r15d, 114687
	cmp	r15, r14
	sbb	rbx, rax
	jb	.LBB0_N
	movzx	edi, dl
	movzx	esi, cl
	movabs	rax, offset "j_trmm_right!_N"
	mov	rdx, r8
	mov	rcx, r9
	mov	r8, r11
	mov	r9, r10
	call	rax
	jmp	.LBB0_N
	mov	r14, qword ptr [rdi + 16]
	mov	rax, qword ptr [rdi + 32]
	jmp	.LBB0_N
	mov	r14, qword ptr [rdi + 16]
	jmp	.LBB0_N
	xor	edx, edx
	div	r14d
	cmp	rax, 2
	mov	r14d, 1
	cmovge	r14, rax
	shl	r14, 4
	mov	rax, qword ptr [rdi + 16]
	cmp	r14, rax
	cmovge	r14, rax
	mov	edx, ebx
	mov	rbx, qword ptr [rdi + 888]
	test	rbx, rbx
	jle	.LBB0_N
	mov	r15d, edx
	mov	rax, r10
	or	rax, rbx
	shr	rax, 32
	je	.LBB0_N
	mov	rax, r10
	cqo
	idiv	rbx
	jmp	.LBB0_N
	mov	rax, qword ptr [rdi + 32]
	jmp	.LBB0_N
	mov	eax, r10d
	xor	edx, edx
	div	ebx
	movabs	rdx, -9223372036854775808
	xor	rdx, r10
	test	r10, r10
	setg	r12b
	imul	rbx, rax
	cmp	rbx, r10
	setne	bl
	and	bl, r12b
	movzx	ebx, bl
	add	rbx, rax
	mov	rax, qword ptr [rdi + 896]
	cmp	rbx, rax
	cmovle	rbx, rax
	mov	rax, rbx
	not	rax
	or	rax, rdx
	setne	al
	test	rbx, rbx
	je	.LBB0_N
	test	al, al
	je	.LBB0_N
	mov	rax, r10
	or	rax, rbx
	shr	rax, 32
	je	.LBB0_N
	mov	rax, r10
	cqo
	idiv	rbx
	jmp	.LBB0_N
	mov	eax, r10d
	xor	edx, edx
	div	ebx
	test	r10, r10
	setg	dl
	test	rbx, rbx
	setle	r12b
	xor	r12b, dl
	imul	rbx, rax
	cmp	rbx, r10
	setne	dl
	and	dl, r12b
	movzx	ebx, dl
	add	rbx, rax
	movabs	r12, 3074457345618258603
	mov	rax, rbx
	imul	r12
	mov	rax, rdx
	shr	rax, 63
	add	rax, rdx
	test	rbx, rbx
	setg	dl
	lea	r13, [rax + rax]
	lea	r13, [r13 + 2*r13]
	cmp	r13, rbx
	setne	bl
	and	bl, dl
	movzx	edx, bl
	add	rdx, rax
	cmp	rdx, 2
	mov	r13d, 1
	cmovge	r13, rdx
	mov	rbx, qword ptr [rdi + 32]
	mov	rax, rbx
	imul	r12
	mov	rax, rdx
	shr	rax, 63
	add	rax, rdx
	test	rbx, rbx
	setg	dl
	lea	r12, [rax + rax]
	lea	r12, [r12 + 2*r12]
	cmp	r12, rbx
	setne	r12b
	and	r12b, dl
	movzx	edx, r12b
	add	rdx, rax
	lea	rax, [2*r13]
	cmp	r13, rdx
	lea	rax, [rax + 2*rax]
	cmovge	rax, rbx
	mov	edx, r15d
	mov	rbx, qword ptr [rbp + 32]
	mov	rdi, qword ptr [rdi + 24]
	mov	qword ptr [rbp - 64], r14
	mov	qword ptr [rbp - 56], rdi
	mov	qword ptr [rbp - 48], rax
	sub	rsp, 8
	movzx	esi, sil
	movzx	edx, dl
	movzx	ecx, cl
	movabs	rax, offset "j_trmm_packed!_N"
	lea	rdi, [rbp - 64]
	push	rbx
	push	r10
	push	r11
	call	rax
	add	rsp, 32
	add	rsp, 24
	pop	rbx
	pop	r12
	pop	r13
	pop	r14
	pop	r15
	pop	rbp
	ret
	movabs	rax, offset jl_diverror_exception
	mov	rdi, qword ptr [rax]
	movabs	rax, offset ijl_throw
	call	rax
	movabs	rax, offset jl_diverror_exception
	mov	rdi, qword ptr [rax]
	movabs	rax, offset ijl_throw
	call	rax
