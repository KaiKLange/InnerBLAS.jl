"julia_trmm!_N":                     
	push	rbp
	mov	rbp, rsp
	push	r15
	push	r14
	push	r13
	push	r12
	push	rbx
	sub	rsp, 120
	mov	eax, esi
	and	eax, -536870913
	cmp	eax, 1275068416
	je	.LBB0_N
	mov	r10b, 1
	cmp	eax, 1426063360
	je	.LBB0_N
	movabs	rax, offset j_throw_uplo_flag_N
	mov	edi, esi
	call	rax
	xor	r10d, r10d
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
	mov	r11, qword ptr [rbp + 16]
	test	al, al
	je	.LBB0_N
	cmp	esi, 1308622848
	jne	.LBB0_N
	mov	rax, qword ptr [rbp + 32]
	mov	qword ptr [rsp + 8], rax
	mov	qword ptr [rsp], r12
	movzx	edi, r14b
	movzx	esi, r10b
	movzx	edx, bl
	movabs	rax, offset "j_trmm_checked!_N"
	mov	rcx, r8
	mov	r8, r9
	mov	r9, r11
	call	rax
	jmp	.LBB0_N
	mov	dword ptr [rbp - 44], ebx       
	mov	dword ptr [rbp - 48], r10d      
	vmovsd	qword ptr [rbp - 56], xmm0      
	mov	r15, qword ptr [r9 + 16]
	mov	qword ptr [rbp - 72], r9        
	mov	r13, qword ptr [r9 + 24]
	test	r14b, r14b
	mov	rdx, r13
	cmovne	rdx, r15
	mov	rax, qword ptr [r8 + 16]
	mov	qword ptr [rbp - 64], r8        
	mov	rcx, qword ptr [r8 + 24]
	cmp	rax, rdx
	jne	.LBB0_N
	cmp	rcx, rdx
	jne	.LBB0_N
	test	r14b, r14b
	mov	eax, 1275068416
	mov	edi, 1375731712
	cmovne	edi, eax
	add	r12, 88
	movabs	r8, offset ".Ljl_sym
	movabs	rax, offset j_trmm_workspace_bytes_N
	mov	rsi, r15
	mov	rdx, r13
	mov	rcx, r12
	call	rax
	mov	rbx, rax
	lea	rax, [r15 - 32]
	cmp	rax, 2016
	setb	al
	test	r14b, al
	je	.LBB0_N
	movabs	rcx, offset ".Ljl_sym
	movabs	rax, offset j_trmm_workspace_bytes_N
	mov	edi, 1275068416
	mov	rsi, r15
	mov	rdx, r13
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
	vmovsd	xmm0, qword ptr [rbp - 56]      
	mov	rcx, qword ptr [rbp - 64]       
	mov	r8, qword ptr [rbp - 72]        
	call	rax
	jmp	.LBB0_N
	mov	dword ptr [rbp - 44], ebx       
	mov	dword ptr [rbp - 48], r10d      
	vmovsd	qword ptr [rbp - 56], xmm0      
	mov	r15, qword ptr [r9 + 16]
	mov	qword ptr [rbp - 72], r9        
	mov	r13, qword ptr [r9 + 24]
	test	r14b, r14b
	mov	rdx, r13
	cmovne	rdx, r15
	mov	rax, qword ptr [r8 + 16]
	mov	qword ptr [rbp - 64], r8        
	mov	rcx, qword ptr [r8 + 24]
	cmp	rax, rdx
	jne	.LBB0_N
	cmp	rcx, rdx
	jne	.LBB0_N
	test	r14b, r14b
	mov	eax, 1275068416
	mov	edi, 1375731712
	cmovne	edi, eax
	add	r12, 88
	movabs	r8, offset ".Ljl_sym
	movabs	rax, offset j_trmm_workspace_bytes_N
	mov	rsi, r15
	mov	rdx, r13
	mov	rcx, r12
	call	rax
	mov	rbx, rax
	lea	rax, [r15 - 32]
	cmp	rax, 2016
	setb	al
	test	r14b, al
	je	.LBB0_N
	movabs	rcx, offset ".Ljl_sym
	movabs	rax, offset j_trmm_workspace_bytes_N
	mov	edi, 1275068416
	mov	rsi, r15
	mov	rdx, r13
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
	vmovsd	xmm0, qword ptr [rbp - 56]      
	mov	rcx, qword ptr [rbp - 64]       
	mov	r8, qword ptr [rbp - 72]        
	call	rax
	add	rsp, 120
	pop	rbx
	pop	r12
	pop	r13
	pop	r14
	pop	r15
	pop	rbp
	ret
	movabs	rax, offset j_throw_side_flag_N
	call	rax
	mov	qword ptr [rbp - 136], rax
	mov	qword ptr [rbp - 128], rcx
	mov	qword ptr [rbp - 120], r15
	mov	qword ptr [rbp - 112], r13
	movzx	edi, r14b
	movabs	rax, offset j_throw_trmm_dims_N
	lea	rsi, [rbp - 136]
	lea	rdx, [rbp - 120]
	call	rax
	movabs	rdi, offset ".Ljl_sym
	movabs	rax, offset j_throw_workspace_size_N
	mov	rdx, rbx
	call	rax
	mov	qword ptr [rbp - 104], rax
	mov	qword ptr [rbp - 96], rcx
	mov	qword ptr [rbp - 88], r15
	mov	qword ptr [rbp - 80], r13
	movzx	edi, r14b
	movabs	rax, offset j_throw_trmm_dims_N
	lea	rsi, [rbp - 104]
	lea	rdx, [rbp - 88]
	call	rax
	movabs	rdi, offset ".Ljl_sym
	movabs	rax, offset j_throw_workspace_size_N
	mov	rdx, rbx
	call	rax
	movabs	rax, offset j_throw_op_flag_N
	mov	edi, edx
	call	rax
