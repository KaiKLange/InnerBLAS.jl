"julia_trmm_checked!_N":             
	push	rbp
	mov	rbp, rsp
	push	r15
	push	r14
	push	r13
	push	r12
	push	rbx
	sub	rsp, 56
	vmovsd	qword ptr [rbp - 64], xmm0      
	mov	dword ptr [rbp - 48], edx       
	mov	dword ptr [rbp - 44], esi       
	mov	r13d, edi
	mov	r15, qword ptr [r8 + 16]
	mov	r14, qword ptr [r8 + 24]
	test	r13b, 1
	mov	rdx, r14
	cmovne	rdx, r15
	mov	rax, qword ptr [rcx + 16]
	mov	qword ptr [rbp - 56], rcx       
	mov	rcx, qword ptr [rcx + 24]
	cmp	rax, rdx
	jne	.LBB0_N
	cmp	rcx, rdx
	jne	.LBB0_N
	mov	r12, r9
	mov	rbx, r8
	test	r13b, 1
	mov	eax, 1275068416
	mov	edi, 1375731712
	cmovne	edi, eax
	movabs	rcx, offset ".Ljl_sym
	movabs	rax, offset j_trmm_workspace_bytes_N
	mov	rsi, r15
	mov	rdx, r14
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
	vmovsd	xmm1, qword ptr [rbp - 64]      
	vucomisd	xmm1, xmm0
	vmovapd	xmm0, xmm1
	jne	.LBB0_N
	jnp	.LBB0_N
	test	r13b, 1
	je	.LBB0_N
	cmp	r15, 2047
	jg	.LBB0_N
	movzx	edi, byte ptr [rbp - 44]        
	movzx	esi, byte ptr [rbp - 48]        
	movabs	rax, offset "j_trmm_left!_N"
	mov	rdx, qword ptr [rbp - 56]       
	mov	rcx, rbx
	mov	r8, r15
	mov	r9, r14
	call	rax
	jmp	.LBB0_N
	movabs	rax, offset "j_scale_columns!_N"
	mov	rdi, rbx
	mov	rsi, r15
	mov	rdx, r14
	call	rax
	jmp	.LBB0_N
	cmp	r15, 128
	jl	.LBB0_N
	cmp	r14, 400
	jl	.LBB0_N
	mov	rax, qword ptr [rbx + 16]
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
	sub	rsp, 8
	movzx	esi, r13b
	movzx	edx, byte ptr [rbp - 44]        
	movzx	ecx, byte ptr [rbp - 48]        
	movabs	rdi, offset ".L_j_const
	movabs	rax, offset "j_trmm_packed!_N"
	mov	r8, qword ptr [rbp - 56]        
	mov	r9, rbx
	push	r12
	push	r14
	push	r15
	call	rax
	add	rsp, 32
	mov	rax, rbx
	add	rsp, 56
	pop	rbx
	pop	r12
	pop	r13
	pop	r14
	pop	r15
	pop	rbp
	ret
	movzx	edi, byte ptr [rbp - 44]        
	movzx	esi, byte ptr [rbp - 48]        
	movabs	rax, offset "j_trmm_right!_N"
	mov	rdx, qword ptr [rbp - 56]       
	mov	rcx, rbx
	mov	r8, r15
	mov	r9, r14
	call	rax
	jmp	.LBB0_N
	mov	qword ptr [rbp - 96], rax
	mov	qword ptr [rbp - 88], rcx
	mov	qword ptr [rbp - 80], r15
	mov	qword ptr [rbp - 72], r14
	movzx	edi, r13b
	movabs	rax, offset j_throw_trmm_dims_N
	lea	rsi, [rbp - 96]
	lea	rdx, [rbp - 80]
	call	rax
	movabs	rdi, offset ".Ljl_sym
	movabs	rcx, offset j_throw_workspace_size_N
	mov	rdx, rax
	call	rcx
".L_j_const
