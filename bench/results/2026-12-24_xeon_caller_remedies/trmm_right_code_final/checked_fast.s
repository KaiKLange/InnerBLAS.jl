"julia_trmm_checked!_N":             
	push	rbp
	mov	rbp, rsp
	push	r15
	push	r14
	push	r13
	push	r12
	push	rbx
	sub	rsp, 56
	mov	r15, rcx
	vmovsd	qword ptr [rbp - 56], xmm0      
	mov	dword ptr [rbp - 44], edx       
	mov	r13d, esi
	mov	r12d, edi
	mov	rsi, qword ptr [r8 + 16]
	mov	rdx, qword ptr [r8 + 24]
	test	r12b, 1
	mov	rdi, rdx
	cmovne	rdi, rsi
	mov	rax, qword ptr [rcx + 16]
	mov	rcx, qword ptr [rcx + 24]
	cmp	rax, rdi
	jne	.LBB0_N
	cmp	rcx, rdi
	jne	.LBB0_N
	mov	rbx, r9
	mov	r14, r8
	test	r12b, 1
	mov	eax, 1275068416
	mov	edi, 1375731712
	cmovne	edi, eax
	movabs	rcx, offset ".Ljl_sym
	movabs	rax, offset j_trmm_workspace_bytes_N
	call	rax
	mov	rsi, qword ptr [rbx + 16]
	cmp	rax, rsi
	jg	.LBB0_N
	movzx	edi, r12b
	movzx	esi, r13b
	movzx	edx, byte ptr [rbp - 44]        
	movabs	rax, offset "j_trmm_checked!_N"
	vmovsd	xmm0, qword ptr [rbp - 56]      
	mov	rcx, r15
	mov	r8, r14
	mov	r9, rbx
	call	rax
	add	rsp, 56
	pop	rbx
	pop	r12
	pop	r13
	pop	r14
	pop	r15
	pop	rbp
	ret
	mov	qword ptr [rbp - 88], rax
	mov	qword ptr [rbp - 80], rcx
	mov	qword ptr [rbp - 72], rsi
	mov	qword ptr [rbp - 64], rdx
	movzx	edi, r12b
	movabs	rax, offset j_throw_trmm_dims_N
	lea	rsi, [rbp - 88]
	lea	rdx, [rbp - 72]
	call	rax
	movabs	rdi, offset ".Ljl_sym
	movabs	rcx, offset j_throw_workspace_size_N
	mov	rdx, rax
	call	rcx
