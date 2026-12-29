"julia_trmm_checked!_N":             
	push	rbp
	mov	rbp, rsp
	push	r15
	push	r14
	push	r13
	push	r12
	push	rbx
	sub	rsp, 88
	vmovsd	qword ptr [rbp - 72], xmm0      
	mov	dword ptr [rbp - 48], edx       
	mov	dword ptr [rbp - 44], esi       
	mov	r15, qword ptr [r8 + 16]
	mov	qword ptr [rbp - 56], r8        
	mov	r14, qword ptr [r8 + 24]
	test	dil, 1
	mov	rdx, r14
	cmovne	rdx, r15
	mov	rax, qword ptr [rcx + 16]
	mov	qword ptr [rbp - 64], rcx       
	mov	rcx, qword ptr [rcx + 24]
	cmp	rax, rdx
	jne	.LBB0_N
	cmp	rcx, rdx
	jne	.LBB0_N
	mov	r12, r9
	mov	rcx, qword ptr [rbp + 16]
	mov	ebx, edi
	test	dil, 1
	mov	eax, 1275068416
	mov	edi, 1375731712
	cmovne	edi, eax
	movabs	r8, offset ".Ljl_sym
	movabs	rax, offset j_trmm_workspace_bytes_N
	mov	rsi, r15
	mov	rdx, r14
	mov	r13, rcx
	call	rax
	mov	rsi, qword ptr [r12 + 16]
	cmp	rax, rsi
	jg	.LBB0_N
	test	r15, r15
	sete	al
	test	r14, r14
	sete	cl
	or	cl, al
	jne	.LBB0_N
	vxorpd	xmm0, xmm0, xmm0
	vmovsd	xmm1, qword ptr [rbp - 72]      
	vucomisd	xmm1, xmm0
	vmovapd	xmm0, xmm1
	jne	.LBB0_N
	jnp	.LBB0_N
	test	bl, 1
	je	.LBB0_N
	cmp	r15, 2047
	jle	.LBB0_N
	cmp	r14, r15
	mov	rcx, r15
	cmovl	rcx, r14
	mov	rax, r15
	cmovg	rax, r14
	cmp	qword ptr [r13 + 904], rcx
	jg	.LBB0_N
	cmp	rax, qword ptr [r13 + 912]
	jg	.LBB0_N
	mov	rax, qword ptr [r13 + 880]
	test	rax, rax
	jle	.LBB0_N
	mov	rcx, qword ptr [r13 + 24]
	test	rcx, rcx
	je	.LBB0_N
	shr	rax, 8
	mov	rdx, rax
	or	rdx, rcx
	shr	rdx, 32
	je	.LBB0_N
	xor	edx, edx
	idiv	rcx
	jmp	.LBB0_N
	movabs	rax, offset "j_scale_columns!_N"
	mov	rdi, r13
	mov	rsi, qword ptr [rbp - 56]       
	mov	rdx, r15
	mov	rcx, r14
	call	rax
	jmp	.LBB0_N
	cmp	r15, 128
	jl	.LBB0_N
	cmp	r14, 400
	jl	.LBB0_N
	mov	rax, qword ptr [rbp - 56]       
	mov	rax, qword ptr [rax + 16]
	mov	rcx, rax
	shl	rcx, 4
	test	rcx, rcx
	jle	.LBB0_N
	movzx	eax, al
	test	rax, rax
	je	.LBB0_N
	movabs	rax, 1099511627776
	cmp	r15, rax
	mov	rcx, rax
	cmovl	rcx, r15
	cmp	r14, rax
	cmovl	rax, r14
	imul	rcx
	cmp	r14, 448
	jl	.LBB0_N
	cmp	r15, 128
	jl	.LBB0_N
	shl	rdx, 4
	sar	rdx, 4
	cmp	rax, 114688
	sbb	rdx, 0
	jl	.LBB0_N
	mov	rsi, qword ptr [r13 + 16]
	mov	rax, qword ptr [r13 + 32]
	jmp	.LBB0_N
	cmp	r15, 960
	jl	.LBB0_N
	mov	rax, r15
	shr	rax, 2
	mov	ecx, r15d
	and	ecx, 3
	cmp	rcx, 1
	sbb	rax, -1
	cmp	rax, r14
	jle	.LBB0_N
	sub	rsp, 8
	movzx	edi, byte ptr [rbp - 44]        
	movzx	esi, byte ptr [rbp - 48]        
	movabs	rax, offset "j_trmm_left!_N"
	mov	rdx, qword ptr [rbp - 64]       
	mov	rcx, qword ptr [rbp - 56]       
	mov	r8, r15
	mov	r9, r14
	push	r13
	call	rax
	add	rsp, 16
	jmp	.LBB0_N
	mov	rsi, qword ptr [r13 + 16]
	mov	rax, qword ptr [r13 + 32]
	jmp	.LBB0_N
	movzx	edi, byte ptr [rbp - 44]        
	movzx	esi, byte ptr [rbp - 48]        
	movabs	rax, offset "j_trmm_right!_N"
	mov	rdx, qword ptr [rbp - 64]       
	mov	rcx, qword ptr [rbp - 56]       
	mov	r8, r15
	mov	r9, r14
	call	rax
	jmp	.LBB0_N
	mov	rsi, qword ptr [r13 + 16]
	jmp	.LBB0_N
	xor	edx, edx
	div	ecx
	cmp	rax, 2
	mov	esi, 1
	cmovge	rsi, rax
	shl	rsi, 4
	mov	rax, qword ptr [r13 + 16]
	cmp	rsi, rax
	cmovge	rsi, rax
	mov	rcx, qword ptr [r13 + 888]
	test	rcx, rcx
	jle	.LBB0_N
	mov	rax, r14
	or	rax, rcx
	shr	rax, 32
	je	.LBB0_N
	mov	rax, r14
	cqo
	idiv	rcx
	jmp	.LBB0_N
	mov	rax, qword ptr [r13 + 32]
	jmp	.LBB0_N
	mov	eax, r14d
	xor	edx, edx
	div	ecx
	movabs	rdx, -9223372036854775808
	xor	rdx, r14
	test	r14, r14
	setg	dil
	imul	rcx, rax
	cmp	rcx, r14
	setne	cl
	and	cl, dil
	movzx	ecx, cl
	add	rcx, rax
	mov	rax, qword ptr [r13 + 896]
	cmp	rcx, rax
	cmovle	rcx, rax
	mov	rax, rcx
	not	rax
	or	rax, rdx
	setne	al
	test	rcx, rcx
	je	.LBB0_N
	test	al, al
	je	.LBB0_N
	mov	rax, r14
	or	rax, rcx
	shr	rax, 32
	je	.LBB0_N
	mov	rax, r14
	cqo
	idiv	rcx
	jmp	.LBB0_N
	mov	eax, r14d
	xor	edx, edx
	div	ecx
	test	r14, r14
	setg	dl
	test	rcx, rcx
	setle	dil
	xor	dil, dl
	imul	rcx, rax
	cmp	rcx, r14
	setne	cl
	and	cl, dil
	movzx	ecx, cl
	add	rcx, rax
	movabs	rdi, 3074457345618258603
	mov	rax, rcx
	imul	rdi
	mov	rax, rdx
	shr	rax, 63
	add	rax, rdx
	test	rcx, rcx
	setg	dl
	lea	r8, [rax + rax]
	lea	r8, [r8 + 2*r8]
	cmp	r8, rcx
	setne	cl
	and	cl, dl
	movzx	ecx, cl
	add	rcx, rax
	cmp	rcx, 2
	mov	r8d, 1
	cmovge	r8, rcx
	mov	rcx, qword ptr [r13 + 32]
	mov	rax, rcx
	imul	rdi
	mov	rax, rdx
	shr	rax, 63
	add	rax, rdx
	test	rcx, rcx
	setg	dl
	lea	rdi, [rax + rax]
	lea	rdi, [rdi + 2*rdi]
	cmp	rdi, rcx
	setne	dil
	and	dil, dl
	movzx	edx, dil
	add	rdx, rax
	lea	rax, [r8 + r8]
	cmp	r8, rdx
	lea	rax, [rax + 2*rax]
	cmovge	rax, rcx
	mov	rcx, qword ptr [r13 + 24]
	mov	qword ptr [rbp - 128], rsi
	mov	qword ptr [rbp - 120], rcx
	mov	qword ptr [rbp - 112], rax
	sub	rsp, 8
	movzx	esi, bl
	movzx	edx, byte ptr [rbp - 44]        
	movzx	ecx, byte ptr [rbp - 48]        
	movabs	rax, offset "j_trmm_packed!_N"
	lea	rdi, [rbp - 128]
	mov	r8, qword ptr [rbp - 64]        
	mov	r9, qword ptr [rbp - 56]        
	push	r12
	push	r14
	push	r15
	call	rax
	add	rsp, 32
	mov	rax, qword ptr [rbp - 56]       
	add	rsp, 88
	pop	rbx
	pop	r12
	pop	r13
	pop	r14
	pop	r15
	pop	rbp
	ret
	mov	qword ptr [rbp - 104], rax
	mov	qword ptr [rbp - 96], rcx
	mov	qword ptr [rbp - 88], r15
	mov	qword ptr [rbp - 80], r14
	movzx	edi, dil
	movabs	rax, offset j_throw_trmm_dims_N
	lea	rsi, [rbp - 104]
	lea	rdx, [rbp - 88]
	call	rax
	movabs	rdi, offset ".Ljl_sym
	movabs	rcx, offset j_throw_workspace_size_N
	mov	rdx, rax
	call	rcx
	movabs	rax, offset jl_diverror_exception
	mov	rdi, qword ptr [rax]
	movabs	rax, offset ijl_throw
	call	rax
	movabs	rax, offset jl_diverror_exception
	mov	rdi, qword ptr [rax]
	movabs	rax, offset ijl_throw
	call	rax
