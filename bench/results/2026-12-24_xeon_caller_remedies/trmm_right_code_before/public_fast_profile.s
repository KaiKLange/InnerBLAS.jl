"julia_trmm!_N":                     
	push	rbp
	mov	rbp, rsp
	push	r15
	push	r14
	push	r13
	push	r12
	push	rbx
	sub	rsp, 136
	mov	eax, esi
	and	eax, -536870913
	cmp	eax, 1275068416
	je	.LBB0_N
	mov	r11b, 1
	cmp	eax, 1426063360
	je	.LBB0_N
	movabs	rax, offset j_throw_uplo_flag_N
	mov	edi, esi
	call	rax
	xor	r11d, r11d
	mov	esi, edi
	and	esi, -536870913
	mov	al, 1
	mov	r14b, 1
	cmp	esi, 1275068416
	je	.LBB0_N
	cmp	esi, 1375731712
	jne	.LBB0_N
	xor	r14d, r14d
	mov	esi, edx
	and	esi, -536870913
	cmp	edx, 1845493759
	jg	.LBB0_N
	cmp	edx, 1308622848
	je	.LBB0_N
	cmp	edx, 1409286144
	je	.LBB0_N
	jmp	.LBB0_N
	cmp	edx, 1845493760
	je	.LBB0_N
	cmp	edx, 1946157056
	je	.LBB0_N
	cmp	esi, 1124073472
	jne	.LBB0_N
	xor	eax, eax
	mov	edx, ecx
	and	edx, -536870913
	cmp	edx, 1308622848
	je	.LBB0_N
	mov	bl, 1
	cmp	edx, 1426063360
	je	.LBB0_N
	movabs	rax, offset j_throw_diag_flag_N
	mov	edi, ecx
	call	rax
	xor	ebx, ebx
	mov	r12, qword ptr [rbp + 24]
	mov	r13, qword ptr [r9 + 16]
	mov	r15, qword ptr [r9 + 24]
	test	r14b, r14b
	mov	rdi, r15
	cmovne	rdi, r13
	mov	rdx, qword ptr [r8 + 16]
	mov	rcx, qword ptr [r8 + 24]
	mov	r10, rdx
	xor	r10, rdi
	xor	rdi, rcx
	or	rdi, r10
	setne	dil
	test	al, al
	mov	qword ptr [rbp - 64], r9        
	mov	qword ptr [rbp - 56], r8        
	vmovsd	qword ptr [rbp - 72], xmm0      
	mov	dword ptr [rbp - 44], ebx       
	je	.LBB0_N
	cmp	esi, 1308622848
	jne	.LBB0_N
	test	dil, dil
	jne	.LBB0_N
	mov	ebx, r11d
	test	r14b, r14b
	mov	eax, 1275068416
	mov	edi, 1375731712
	cmovne	edi, eax
	add	r12, 88
	movabs	rax, offset j_trmm_workspace_size_N
	mov	rsi, r13
	mov	rdx, r15
	mov	rcx, r12
	call	rax
	mov	r8, rax
	test	r14b, r14b
	je	.LBB0_N
	movabs	rdi, offset ".Ljl_sym
	mov	rax, qword ptr [rbp + 32]
	cmp	qword ptr [rax], rdi
	setne	al
	cmp	r13, 32
	setl	cl
	cmp	r13, 2048
	setae	dl
	or	dl, cl
	or	dl, al
	jne	.LBB0_N
	movabs	rax, offset j_trmm_workspace_size_N
	mov	edi, 1275068416
	mov	rsi, r13
	mov	rdx, r15
	mov	r15, r8
	call	rax
	movabs	rdi, offset ".Ljl_sym
	mov	r8, r15
	cmp	rax, r15
	cmovg	r8, rax
	mov	r9, qword ptr [rbp + 16]
	mov	rsi, qword ptr [r9 + 16]
	cmp	r8, rsi
	vmovsd	xmm0, qword ptr [rbp - 72]      
	jg	.LBB0_N
	cmp	r13, 2048
	setae	al
	cmp	r13, 32
	setl	cl
	mov	rdx, qword ptr [rbp + 32]
	cmp	qword ptr [rdx], rdi
	setne	dl
	or	cl, al
	or	cl, dl
	jne	.LBB0_N
	movzx	edi, r14b
	movzx	esi, bl
	movzx	edx, byte ptr [rbp - 44]        
	movabs	rax, offset "j_trmm_checked!_N"
	mov	rcx, qword ptr [rbp - 56]       
	mov	r8, qword ptr [rbp - 64]        
	call	rax
	jmp	.LBB0_N
	mov	dword ptr [rbp - 48], r11d      
	test	dil, dil
	jne	.LBB0_N
	test	r14b, r14b
	mov	eax, 1275068416
	mov	edi, 1375731712
	cmovne	edi, eax
	add	r12, 88
	movabs	rax, offset j_trmm_workspace_size_N
	mov	rsi, r13
	mov	rdx, r15
	mov	rcx, r12
	call	rax
	mov	rbx, rax
	movabs	rax, offset ".Ljl_sym
	mov	rcx, qword ptr [rbp + 32]
	cmp	qword ptr [rcx], rax
	setne	al
	mov	ecx, r14d
	xor	cl, 1
	cmp	r13, 32
	setl	dl
	or	dl, cl
	cmp	r13, 2048
	setae	cl
	or	cl, dl
	or	cl, al
	jne	.LBB0_N
	movabs	rax, offset j_trmm_workspace_size_N
	mov	edi, 1275068416
	mov	rsi, r13
	mov	rdx, r15
	call	rax
	cmp	rax, rbx
	cmovg	rbx, rax
	mov	r9, qword ptr [rbp + 16]
	mov	rsi, qword ptr [r9 + 16]
	cmp	rbx, rsi
	jg	.LBB0_N
	mov	qword ptr [rsp], r12
	movzx	edi, r14b
	movzx	esi, byte ptr [rbp - 48]        
	movzx	edx, byte ptr [rbp - 44]        
	movabs	rax, offset "j_trmm_checked!_N"
	vmovsd	xmm0, qword ptr [rbp - 72]      
	mov	rcx, qword ptr [rbp - 56]       
	mov	r8, qword ptr [rbp - 64]        
	call	rax
	jmp	.LBB0_N
	mov	dword ptr [rbp - 48], r11d      
	test	dil, dil
	jne	.LBB0_N
	test	r14b, r14b
	mov	eax, 1275068416
	mov	edi, 1375731712
	cmovne	edi, eax
	add	r12, 88
	movabs	rax, offset j_trmm_workspace_size_N
	mov	rsi, r13
	mov	rdx, r15
	mov	rcx, r12
	call	rax
	mov	rbx, rax
	movabs	rax, offset ".Ljl_sym
	mov	rcx, qword ptr [rbp + 32]
	cmp	qword ptr [rcx], rax
	setne	al
	mov	ecx, r14d
	xor	cl, 1
	cmp	r13, 32
	setl	dl
	or	dl, cl
	cmp	r13, 2048
	setae	cl
	or	cl, dl
	or	cl, al
	jne	.LBB0_N
	movabs	rax, offset j_trmm_workspace_size_N
	mov	edi, 1275068416
	mov	rsi, r13
	mov	rdx, r15
	call	rax
	cmp	rax, rbx
	cmovg	rbx, rax
	mov	r9, qword ptr [rbp + 16]
	mov	rsi, qword ptr [r9 + 16]
	cmp	rbx, rsi
	jg	.LBB0_N
	mov	qword ptr [rsp], r12
	movzx	edi, r14b
	movzx	esi, byte ptr [rbp - 48]        
	movzx	edx, byte ptr [rbp - 44]        
	movabs	rax, offset "j_trmm_checked!_N"
	vmovsd	xmm0, qword ptr [rbp - 72]      
	mov	rcx, qword ptr [rbp - 56]       
	mov	r8, qword ptr [rbp - 64]        
	call	rax
	jmp	.LBB0_N
	mov	r9, qword ptr [rbp + 16]
	mov	rsi, qword ptr [r9 + 16]
	cmp	r8, rsi
	vmovsd	xmm0, qword ptr [rbp - 72]      
	jg	.LBB0_N
	mov	qword ptr [rsp], r12
	movzx	edi, r14b
	movzx	esi, bl
	movzx	edx, byte ptr [rbp - 44]        
	movabs	rax, offset "j_trmm_checked!_N"
	mov	rcx, qword ptr [rbp - 56]       
	mov	r8, qword ptr [rbp - 64]        
	call	rax
	add	rsp, 136
	pop	rbx
	pop	r12
	pop	r13
	pop	r14
	pop	r15
	pop	rbp
	ret
	movabs	rax, offset j_throw_side_flag_N
	call	rax
	mov	qword ptr [rbp - 168], rdx
	mov	qword ptr [rbp - 160], rcx
	mov	qword ptr [rbp - 152], r13
	mov	qword ptr [rbp - 144], r15
	movzx	edi, r14b
	movabs	rax, offset j_throw_trmm_dims_N
	lea	rsi, [rbp - 168]
	lea	rdx, [rbp - 152]
	call	rax
	movabs	rdi, offset ".Ljl_sym
	movabs	rax, offset j_throw_workspace_size_N
	mov	rdx, rbx
	call	rax
	mov	qword ptr [rbp - 136], rdx
	mov	qword ptr [rbp - 128], rcx
	mov	qword ptr [rbp - 120], r13
	mov	qword ptr [rbp - 112], r15
	movzx	edi, r14b
	movabs	rax, offset j_throw_trmm_dims_N
	lea	rsi, [rbp - 136]
	lea	rdx, [rbp - 120]
	call	rax
	mov	qword ptr [rbp - 104], rdx
	mov	qword ptr [rbp - 96], rcx
	mov	qword ptr [rbp - 88], r13
	mov	qword ptr [rbp - 80], r15
	movzx	edi, r14b
	movabs	rax, offset j_throw_trmm_dims_N
	lea	rsi, [rbp - 104]
	lea	rdx, [rbp - 88]
	call	rax
	movabs	rdi, offset ".Ljl_sym
	movabs	rax, offset j_throw_workspace_size_N
	mov	rdx, rbx
	call	rax
	movabs	rdi, offset ".Ljl_sym
	movabs	rax, offset j_throw_workspace_size_N
	mov	rdx, r8
	call	rax
	movabs	rax, offset j_throw_op_flag_N
	mov	edi, edx
	call	rax
