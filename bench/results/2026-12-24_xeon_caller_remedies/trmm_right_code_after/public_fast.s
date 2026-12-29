"julia_trmm!_N":                     
	push	rbp
	mov	rbp, rsp
	push	r15
	push	r14
	push	r13
	push	r12
	push	rbx
	sub	rsp, 104
	mov	rbx, r9
	mov	r14, r8
	mov	eax, esi
	and	eax, -536870913
	cmp	eax, 1275068416
	je	.LBB0_N
	mov	r15b, 1
	cmp	eax, 1426063360
	je	.LBB0_N
	movabs	rax, offset j_throw_uplo_flag_N
	mov	edi, esi
	call	rax
	xor	r15d, r15d
	mov	esi, edi
	and	esi, -536870913
	mov	al, 1
	mov	r13b, 1
	cmp	esi, 1275068416
	je	.LBB0_N
	cmp	esi, 1375731712
	jne	.LBB0_N
	xor	r13d, r13d
	mov	edi, edx
	and	edi, -536870913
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
	cmp	edi, 1124073472
	jne	.LBB0_N
	xor	eax, eax
	mov	edx, ecx
	and	edx, -536870913
	cmp	edx, 1308622848
	je	.LBB0_N
	mov	r12b, 1
	cmp	edx, 1426063360
	je	.LBB0_N
	movabs	rax, offset j_throw_diag_flag_N
	mov	edi, ecx
	call	rax
	xor	r12d, r12d
	mov	rsi, qword ptr [rbx + 16]
	mov	rdx, qword ptr [rbx + 24]
	test	r13b, r13b
	mov	r9, rdx
	cmovne	r9, rsi
	mov	r8, qword ptr [r14 + 16]
	mov	rcx, qword ptr [r14 + 24]
	mov	r10, r8
	xor	r10, r9
	xor	r9, rcx
	or	r9, r10
	setne	r9b
	test	al, al
	vmovsd	qword ptr [rbp - 48], xmm0      
	je	.LBB0_N
	cmp	edi, 1308622848
	jne	.LBB0_N
	test	r9b, r9b
	jne	.LBB0_N
	test	r13b, r13b
	mov	eax, 1275068416
	mov	edi, 1375731712
	cmovne	edi, eax
	movabs	rcx, offset ".Ljl_sym
	movabs	rax, offset j_trmm_workspace_bytes_N
	call	rax
	mov	r9, qword ptr [rbp + 16]
	mov	rsi, qword ptr [r9 + 16]
	cmp	rax, rsi
	jg	.LBB0_N
	movzx	edi, r13b
	movzx	esi, r15b
	movzx	edx, r12b
	movabs	rax, offset "j_trmm_checked!_N"
	vmovsd	xmm0, qword ptr [rbp - 48]      
	mov	rcx, r14
	mov	r8, rbx
	call	rax
	jmp	.LBB0_N
	test	r9b, r9b
	jne	.LBB0_N
	test	r13b, r13b
	mov	eax, 1275068416
	mov	edi, 1375731712
	cmovne	edi, eax
	movabs	rcx, offset ".Ljl_sym
	movabs	rax, offset j_trmm_workspace_bytes_N
	call	rax
	mov	r9, qword ptr [rbp + 16]
	mov	rsi, qword ptr [r9 + 16]
	cmp	rax, rsi
	jg	.LBB0_N
	movzx	edi, r13b
	movzx	esi, r15b
	movzx	edx, r12b
	movabs	rax, offset "j_trmm_checked!_N"
	vmovsd	xmm0, qword ptr [rbp - 48]      
	mov	rcx, r14
	mov	r8, rbx
	call	rax
	jmp	.LBB0_N
	test	r9b, r9b
	jne	.LBB0_N
	test	r13b, r13b
	mov	eax, 1275068416
	mov	edi, 1375731712
	cmovne	edi, eax
	movabs	rcx, offset ".Ljl_sym
	movabs	rax, offset j_trmm_workspace_bytes_N
	call	rax
	mov	r9, qword ptr [rbp + 16]
	mov	rsi, qword ptr [r9 + 16]
	cmp	rax, rsi
	jg	.LBB0_N
	movzx	edi, r13b
	movzx	esi, r15b
	movzx	edx, r12b
	movabs	rax, offset "j_trmm_checked!_N"
	vmovsd	xmm0, qword ptr [rbp - 48]      
	mov	rcx, r14
	mov	r8, rbx
	call	rax
	add	rsp, 104
	pop	rbx
	pop	r12
	pop	r13
	pop	r14
	pop	r15
	pop	rbp
	ret
	movabs	rax, offset j_throw_side_flag_N
	call	rax
	mov	qword ptr [rbp - 144], r8
	mov	qword ptr [rbp - 136], rcx
	mov	qword ptr [rbp - 128], rsi
	mov	qword ptr [rbp - 120], rdx
	movzx	edi, r13b
	movabs	rax, offset j_throw_trmm_dims_N
	lea	rsi, [rbp - 144]
	lea	rdx, [rbp - 128]
	call	rax
	movabs	rdi, offset ".Ljl_sym
	movabs	rcx, offset j_throw_workspace_size_N
	mov	rdx, rax
	call	rcx
	mov	qword ptr [rbp - 112], r8
	mov	qword ptr [rbp - 104], rcx
	mov	qword ptr [rbp - 96], rsi
	mov	qword ptr [rbp - 88], rdx
	movzx	edi, r13b
	movabs	rax, offset j_throw_trmm_dims_N
	lea	rsi, [rbp - 112]
	lea	rdx, [rbp - 96]
	call	rax
	mov	qword ptr [rbp - 80], r8
	mov	qword ptr [rbp - 72], rcx
	mov	qword ptr [rbp - 64], rsi
	mov	qword ptr [rbp - 56], rdx
	movzx	edi, r13b
	movabs	rax, offset j_throw_trmm_dims_N
	lea	rsi, [rbp - 80]
	lea	rdx, [rbp - 64]
	call	rax
	movabs	rdi, offset ".Ljl_sym
	movabs	rcx, offset j_throw_workspace_size_N
	mov	rdx, rax
	call	rcx
	movabs	rdi, offset ".Ljl_sym
	movabs	rcx, offset j_throw_workspace_size_N
	mov	rdx, rax
	call	rcx
	movabs	rax, offset j_throw_op_flag_N
	mov	edi, edx
	call	rax
