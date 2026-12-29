"julia_trmm_checked!_N":             
	push	rbp
	mov	rbp, rsp
	push	r15
	push	r14
	push	r13
	push	r12
	push	rbx
	sub	rsp, 88
	mov	qword ptr [rbp - 80], r9        
	vmovsd	qword ptr [rbp - 56], xmm0      
	mov	dword ptr [rbp - 48], edx       
	mov	dword ptr [rbp - 44], esi       
	mov	r13d, edi
	mov	r12, qword ptr [r8 + 16]
	mov	qword ptr [rbp - 72], r8        
	mov	r14, qword ptr [r8 + 24]
	test	r13b, 1
	mov	rdx, r14
	cmovne	rdx, r12
	mov	rax, qword ptr [rcx + 16]
	mov	qword ptr [rbp - 64], rcx       
	mov	rcx, qword ptr [rcx + 24]
	cmp	rax, rdx
	jne	.LBB0_N
	cmp	rcx, rdx
	jne	.LBB0_N
	mov	rbx, qword ptr [rbp + 16]
	test	r13b, 1
	mov	eax, 1275068416
	mov	edi, 1375731712
	cmovne	edi, eax
	add	rbx, 88
	movabs	rax, offset j_trmm_workspace_size_N
	mov	rsi, r12
	mov	rdx, r14
	mov	rcx, rbx
	call	rax
	mov	r15, rax
	test	r13b, 1
	je	.LBB0_N
	mov	rdi, qword ptr [rbp + 24]
	movabs	r8, offset ".Ljl_sym
	cmp	qword ptr [rdi], r8
	setne	al
	cmp	r12, 32
	setl	cl
	cmp	r12, 2048
	setae	dl
	or	dl, cl
	or	dl, al
	jne	.LBB0_N
	movabs	rax, offset j_trmm_workspace_size_N
	mov	edi, 1275068416
	mov	rsi, r12
	mov	rdx, r14
	mov	r14, r8
	call	rax
	mov	r8, r14
	mov	rdi, qword ptr [rbp + 24]
	cmp	rax, r15
	cmovg	r15, rax
	mov	r9, qword ptr [rbp - 80]        
	mov	rsi, qword ptr [r9 + 16]
	cmp	r15, rsi
	jg	.LBB0_N
	cmp	r12, 2048
	setae	al
	cmp	r12, 32
	setl	cl
	cmp	qword ptr [rdi], r8
	setne	dl
	or	cl, al
	or	cl, dl
	jne	.LBB0_N
	movzx	edi, r13b
	movzx	esi, byte ptr [rbp - 44]        
	movzx	edx, byte ptr [rbp - 48]        
	movabs	rax, offset "j_trmm_checked!_N"
	vmovsd	xmm0, qword ptr [rbp - 56]      
	mov	rcx, qword ptr [rbp - 64]       
	mov	r8, qword ptr [rbp - 72]        
	call	rax
	jmp	.LBB0_N
	mov	r9, qword ptr [rbp - 80]        
	mov	rsi, qword ptr [r9 + 16]
	cmp	r15, rsi
	jg	.LBB0_N
	mov	qword ptr [rsp], rbx
	movzx	edi, r13b
	movzx	esi, byte ptr [rbp - 44]        
	movzx	edx, byte ptr [rbp - 48]        
	movabs	rax, offset "j_trmm_checked!_N"
	vmovsd	xmm0, qword ptr [rbp - 56]      
	mov	rcx, qword ptr [rbp - 64]       
	mov	r8, qword ptr [rbp - 72]        
	call	rax
	add	rsp, 88
	pop	rbx
	pop	r12
	pop	r13
	pop	r14
	pop	r15
	pop	rbp
	ret
	mov	qword ptr [rbp - 112], rax
	mov	qword ptr [rbp - 104], rcx
	mov	qword ptr [rbp - 96], r12
	mov	qword ptr [rbp - 88], r14
	movzx	edi, r13b
	movabs	rax, offset j_throw_trmm_dims_N
	lea	rsi, [rbp - 112]
	lea	rdx, [rbp - 96]
	call	rax
	movabs	rdi, offset ".Ljl_sym
	movabs	rax, offset j_throw_workspace_size_N
	mov	rdx, r15
	call	rax
