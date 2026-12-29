"julia_trmm_right!_N":               
	push	rbp
	mov	rbp, rsp
	mov	rax, r9
	mov	edi, esi
	mov	r9, qword ptr [rbp + 16]
	movabs	r10, offset "j_trmm_right!_N"
	mov	esi, edx
	mov	rdx, rcx
	mov	rcx, r8
	mov	r8, rax
	call	r10
	pop	rbp
	ret
