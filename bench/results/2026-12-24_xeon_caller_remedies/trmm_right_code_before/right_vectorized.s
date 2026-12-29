"julia_trmm_right!_N":               
	push	rbp
	mov	rbp, rsp
	push	r15
	push	r14
	push	r13
	push	r12
	push	rbx
	and	rsp, -64
	sub	rsp, 832
	vmovsd	qword ptr [rsp + 40], xmm0      
	lea	rax, [r9 + 3]
	test	r9, r9
	cmovns	rax, r9
	and	rax, -4
	mov	r10, qword ptr [rdx]
	mov	qword ptr [rsp + 136], rdx      
	mov	rdx, qword ptr [rdx + 8]
	mov	qword ptr [rsp + 240], r10      
	mov	qword ptr [rsp + 648], r10
	mov	qword ptr [rsp + 656], 1
	mov	qword ptr [rsp + 232], rdx      
	mov	qword ptr [rsp + 664], rdx
	mov	rdx, qword ptr [rcx]
	mov	qword ptr [rsp + 56], rcx       
	mov	rbx, qword ptr [rcx + 8]
	mov	qword ptr [rsp + 48], rdx       
	mov	qword ptr [rsp + 624], rdx
	mov	qword ptr [rsp + 632], 1
	mov	qword ptr [rsp + 640], rbx
	mov	qword ptr [rsp + 32], rax       
	mov	qword ptr [rsp], rax
	mov	dword ptr [rsp + 92], edi       
	and	edi, 1
	movabs	rax, offset "j_trmm_right_blocks!_N"
	lea	rdx, [rsp + 648]
	lea	rcx, [rsp + 624]
	mov	dword ptr [rsp + 88], esi       
	mov	qword ptr [rsp + 8], r8         
	mov	qword ptr [rsp + 96], r9        
	call	rax
	mov	rdi, rbx
	movabs	rax, offset .LCPI0_N
	vmovsd	xmm0, qword ptr [rsp + 40]      
	vucomisd	xmm0, qword ptr [rax]
	mov	qword ptr [rsp + 72], rbx       
	jne	.LBB0_N
	jnp	.LBB0_N
	xor	r14d, r14d
	cmp	qword ptr [rsp + 96], 4         
	cmovge	r14, qword ptr [rsp + 32]       
	test	r14, r14
	jle	.LBB0_N
	mov	rcx, qword ptr [rsp + 56]       
	mov	rax, qword ptr [rcx + 24]
	mov	qword ptr [rsp + 608], rax
	mov	rdx, qword ptr [rcx + 32]
	mov	rcx, rax
	sar	rcx, 63
	andn	rsi, rcx, rax
	test	byte ptr [rsp + 92], 1          
	mov	qword ptr [rsp + 24], rdx       
	je	.LBB0_N
	mov	r15, rsi
	mov	r13, qword ptr [rsp + 96]       
	lea	r12, [r13 - 1]
	imul	r12, rdi
	lea	rbx, [r13 - 1]
	cmp	rbx, rdx
	jae	.LBB0_N
	mov	qword ptr [rsp + 360], 1
	mov	qword ptr [rsp + 368], r15
	mov	qword ptr [rsp + 376], r13
	mov	rax, qword ptr [rsp + 56]       
	vmovups	xmm0, xmmword ptr [rax]
	vmovaps	xmmword ptr [rsp + 336], xmm0
	mov	rax, qword ptr [rax + 16]
	mov	qword ptr [rsp + 352], rax
	mov	qword ptr [rsp + 384], r12
	mov	qword ptr [rsp + 392], 1
	vmovsd	xmm0, qword ptr [rsp + 40]      
	lea	rdi, [rsp + 336]
	mov	rsi, qword ptr [rsp + 8]        
	movabs	rax, offset "j_scal_kernel!_N"
	call	rax
	mov	rdi, qword ptr [rsp + 72]       
	sub	r12, rdi
	mov	r13, rbx
	dec	r14
	mov	rdx, qword ptr [rsp + 24]       
	jne	.LBB0_N
	jmp	.LBB0_N
	mov	rax, rdx
	sar	rax, 63
	and	rax, rdx
	mov	rcx, rdx
	sub	rcx, rax
	test	rax, rax
	mov	r8, -1
	cmovns	r8, rax
	inc	r8
	imul	r8, rcx
	test	r8, r8
	je	.LBB0_N
	cmp	r14, r8
	mov	qword ptr [rsp + 184], r8       
	cmovb	r8, r14
	lea	r13, [r8 + 1]
	neg	r8
	mov	qword ptr [rsp + 128], r8       
	mov	r15d, 1
	xor	r12d, r12d
	mov	rbx, qword ptr [rsp + 56]       
	mov	qword ptr [rsp + 80], rsi       
	mov	qword ptr [rsp + 360], 1
	mov	rax, qword ptr [rsp + 80]       
	mov	qword ptr [rsp + 368], rax
	mov	qword ptr [rsp + 376], r15
	vmovups	xmm0, xmmword ptr [rbx]
	vmovaps	xmmword ptr [rsp + 336], xmm0
	mov	rax, qword ptr [rbx + 16]
	mov	qword ptr [rsp + 352], rax
	mov	qword ptr [rsp + 384], r12
	mov	qword ptr [rsp + 392], 1
	vmovsd	xmm0, qword ptr [rsp + 40]      
	lea	rdi, [rsp + 336]
	mov	rsi, qword ptr [rsp + 8]        
	movabs	rax, offset "j_scal_kernel!_N"
	call	rax
	mov	rdi, qword ptr [rsp + 72]       
	mov	rax, qword ptr [rsp + 128]      
	add	rax, r15
	inc	rax
	inc	r15
	add	r12, rdi
	cmp	rax, 1
	jne	.LBB0_N
	mov	rbx, qword ptr [rsp + 80]       
	cmp	qword ptr [rsp + 184], r14      
	mov	rdx, qword ptr [rsp + 24]       
	jb	.LBB0_N
	jmp	.LBB0_N
	mov	rbx, rsi
	mov	r13d, 1
	inc	r14
	lea	r15, [r13 - 1]
	imul	r15, rdi
	movabs	r12, offset "j_scal_kernel!_N"
	lea	rax, [r13 - 1]
	cmp	rax, rdx
	jae	.LBB0_N
	mov	qword ptr [rsp + 360], 1
	mov	qword ptr [rsp + 368], rbx
	mov	qword ptr [rsp + 376], r13
	mov	rax, qword ptr [rsp + 56]       
	vmovups	xmm0, xmmword ptr [rax]
	vmovaps	xmmword ptr [rsp + 336], xmm0
	mov	rax, qword ptr [rax + 16]
	mov	qword ptr [rsp + 352], rax
	mov	qword ptr [rsp + 384], r15
	mov	qword ptr [rsp + 392], 1
	vmovsd	xmm0, qword ptr [rsp + 40]      
	lea	rdi, [rsp + 336]
	mov	rsi, qword ptr [rsp + 8]        
	call	r12
	inc	r13
	mov	rdi, qword ptr [rsp + 72]       
	add	r15, rdi
	cmp	r14, r13
	mov	rdx, qword ptr [rsp + 24]       
	jne	.LBB0_N
	test	byte ptr [rsp + 92], 1          
	je	.LBB0_N
	mov	r12, qword ptr [rsp + 96]       
	sub	r12, qword ptr [rsp + 32]       
	test	r12, r12
	mov	rbx, qword ptr [rsp + 56]       
	vmovsd	xmm0, qword ptr [rsp + 40]      
	mov	r15d, dword ptr [rsp + 88]      
	jle	.LBB0_N
	mov	rax, qword ptr [rsp + 136]      
	mov	rdx, qword ptr [rax + 24]
	mov	rsi, qword ptr [rax + 32]
	add	rax, 32
	mov	qword ptr [rsp + 112], rax      
	mov	rax, qword ptr [rbx + 24]
	mov	rcx, rax
	sar	rcx, 63
	andn	rax, rcx, rax
	mov	qword ptr [rsp + 160], rax      
	mov	rcx, qword ptr [rsp + 8]        
	test	rcx, rcx
	jle	.LBB0_N
	mov	rax, rsi
	mov	esi, 1
	mov	qword ptr [rsp + 248], rsi      
	mov	r9, -1
	mov	r10, r12
	jmp	.LBB0_N
	mov	rax, qword ptr [rsp + 96]       
	mov	rcx, rax
	mov	r10, qword ptr [rsp + 32]       
	cmp	r10, rax
	cmovg	rcx, r10
	mov	qword ptr [rsp + 248], rcx      
	mov	rbx, qword ptr [rsp + 56]       
	vmovsd	xmm0, qword ptr [rsp + 40]      
	mov	r15d, dword ptr [rsp + 88]      
	jge	.LBB0_N
	or	r10, 1
	mov	rax, qword ptr [rsp + 136]      
	mov	rdx, qword ptr [rax + 24]
	mov	rsi, qword ptr [rax + 32]
	add	rax, 32
	mov	qword ptr [rsp + 112], rax      
	mov	rax, qword ptr [rbx + 24]
	mov	rcx, rax
	sar	rcx, 63
	andn	rax, rcx, rax
	mov	qword ptr [rsp + 160], rax      
	mov	rcx, qword ptr [rsp + 8]        
	test	rcx, rcx
	jle	.LBB0_N
	mov	rax, rsi
	mov	r9d, 1
	mov	r12, r10
	mov	qword ptr [rsp + 168], rdx      
	cmp	rdx, rax
	cmovb	rax, rdx
	mov	qword ptr [rsp + 120], rax      
	movabs	rdx, 1152921504606846974
	lea	r14, [r12 + rdx]
	imul	r14, rdi
	shl	r14, 4
	mov	rax, r9
	imul	rax, rdi
	mov	qword ptr [rsp + 536], rax      
	mov	r8, rax
	shl	r8, 4
	mov	rax, rdi
	shl	rax, 4
	mov	qword ptr [rsp + 80], rax       
	neg	rax
	mov	qword ptr [rsp + 128], rax      
	lea	rax, [r12 - 1]
	mov	r11, rdi
	mov	qword ptr [rsp + 496], rax      
	imul	r11, rax
	mov	r13, r11
	shl	r13, 4
	mov	rax, rcx
	shl	rax, 4
	mov	qword ptr [rsp + 264], rax      
	movabs	rax, offset .LCPI0_N
	vmovaps	xmm1, xmmword ptr [rax]
	vmovaps	xmmword ptr [rsp + 672], xmm1   
	movabs	rax, offset .LCPI0_N
	vmovddup	xmm13, qword ptr [rax]          
	movabs	rax, offset .LCPI0_N
	vmovapd	zmm14, zmmword ptr [rax]
	mov	rsi, r12
	imul	rsi, rdi
	shl	rsi, 4
	movabs	rax, offset .LCPI0_N
	vmovsd	xmm1, qword ptr [rax]           
	vmovsd	qword ptr [rsp + 520], xmm1     
	mov	rax, r12
	not	rax
	mov	qword ptr [rsp + 480], rax      
	mov	rax, rcx
	and	rax, -8
	mov	qword ptr [rsp + 144], rax      
	lea	rax, [rcx - 1]
	mov	qword ptr [rsp + 24], rax       
	shl	rax, 4
	mov	qword ptr [rsp + 456], rax      
	inc	rdx
	mov	qword ptr [rsp + 184], rdx      
	and	rcx, -4
	mov	qword ptr [rsp + 176], rcx      
	lea	rdx, [r12 - 2]
	imul	rdx, rdi
	shl	rdx, 4
	lea	rcx, [r13 + 8]
	mov	rax, qword ptr [rsp + 48]       
	add	rcx, rax
	mov	qword ptr [rsp + 560], rcx      
	lea	rcx, [rsi + 8]
	add	rcx, rax
	mov	qword ptr [rsp + 472], rcx      
	mov	qword ptr [rsp + 504], r14      
	lea	rcx, [r14 + 8]
	add	rcx, rax
	mov	qword ptr [rsp + 464], rcx      
	vxorpd	xmm15, xmm15, xmm15
	vxorpd	xmm16, xmm16, xmm16
	vxorpd	xmm17, xmm17, xmm17
	lea	rcx, [rax + r13 + 64]
	mov	qword ptr [rsp + 256], rcx      
	lea	rcx, [rsi + rax + 16]
	mov	qword ptr [rsp + 424], rcx      
	lea	r14, [rax + r13]
	mov	qword ptr [rsp + 432], rdx      
	lea	rcx, [rdx + rax + 16]
	mov	qword ptr [rsp + 416], rcx      
	mov	qword ptr [rsp + 440], 0        
	add	rax, r13
	mov	qword ptr [rsp + 552], rax      
	mov	qword ptr [rsp + 488], rsi      
	mov	qword ptr [rsp + 408], rsi      
	mov	qword ptr [rsp + 544], r9       
	mov	qword ptr [rsp + 528], r8       
	vmovapd	xmmword ptr [rsp + 688], xmm13  
	vmovapd	zmmword ptr [rsp + 704], zmm14  
	jmp	.LBB0_N
	inc	qword ptr [rsp + 440]           
	mov	r8, qword ptr [rsp + 528]       
	add	qword ptr [rsp + 256], r8       
	mov	r11, qword ptr [rsp + 568]      
	add	r11, qword ptr [rsp + 536]      
	add	qword ptr [rsp + 408], r8       
	add	r13, r8
	add	qword ptr [rsp + 424], r8       
	add	r14, r8
	add	qword ptr [rsp + 432], r8       
	add	qword ptr [rsp + 416], r8       
	mov	rax, qword ptr [rsp + 32]       
	cmp	rax, qword ptr [rsp + 248]      
	mov	r9, qword ptr [rsp + 544]       
	lea	r10, [rax + r9]
	mov	rbx, qword ptr [rsp + 56]       
	mov	r15d, dword ptr [rsp + 88]      
	mov	rdi, qword ptr [rsp + 72]       
	je	.LBB0_N
	lea	rax, [r10 - 1]
	test	r15b, 1
	je	.LBB0_N
	vmovapd	xmm1, xmmword ptr [rsp + 672]   
	vunpcklpd	xmm1, xmm1, xmm18       
	mov	rsi, qword ptr [rsp + 8]        
	jmp	.LBB0_N
	cmp	rax, qword ptr [rsp + 120]      
	jae	.LBB0_N
	mov	rcx, rax
	imul	rcx, qword ptr [rsp + 232]      
	mov	rdx, r10
	shl	rdx, 4
	add	rdx, qword ptr [rsp + 240]      
	shl	rcx, 4
	vmovupd	xmm1, xmmword ptr [rcx + rdx - 16]
	mov	rsi, qword ptr [rsp + 8]        
	mov	qword ptr [rsp + 296], 1
	mov	rcx, qword ptr [rsp + 160]      
	mov	qword ptr [rsp + 304], rcx
	mov	qword ptr [rsp + 312], r10
	mov	rdx, rax
	imul	rdx, rdi
	vmovupd	xmm2, xmmword ptr [rbx]
	vmovapd	xmmword ptr [rsp + 272], xmm2
	mov	rcx, qword ptr [rbx + 16]
	mov	qword ptr [rsp + 288], rcx
	mov	qword ptr [rsp + 448], rdx      
	mov	qword ptr [rsp + 320], rdx
	mov	qword ptr [rsp + 328], 1
	vshufpd	xmm18, xmm1, xmm1, 1            
	vmovddup	xmm12, xmm1                     
	test	r15b, 1
	je	.LBB0_N
	cmp	rsi, 8
	jae	.LBB0_N
	xor	edi, edi
	jmp	.LBB0_N
	vxorpd	xmm2, xmm18, xmm13
	cmp	rsi, 7
	ja	.LBB0_N
	xor	edi, edi
	jmp	.LBB0_N
	vbroadcastsd	zmm1, xmm1
	mov	rcx, qword ptr [rsp + 256]      
	mov	rdx, qword ptr [rsp + 144]      
	vmovupd	zmm2, zmmword ptr [rcx - 64]
	vfmadd213pd	zmm2, zmm1, zmm16       
	vmovupd	zmmword ptr [rcx - 64], zmm2
	vmovupd	zmm2, zmmword ptr [rcx]
	vfmadd213pd	zmm2, zmm1, zmm16       
	vmovupd	zmmword ptr [rcx], zmm2
	sub	rcx, -128
	add	rdx, -8
	jne	.LBB0_N
	mov	rcx, qword ptr [rsp + 144]      
	mov	rdi, rcx
	cmp	rsi, rcx
	je	.LBB0_N
	lea	rcx, [rdi + r11]
	shl	rcx, 4
	add	rcx, qword ptr [rsp + 48]       
	mov	rdx, rsi
	sub	rdx, rdi
	vmovupd	xmm1, xmmword ptr [rcx]
	vfmadd213pd	xmm1, xmm12, xmm15      
	vmovupd	xmmword ptr [rcx], xmm1
	add	rcx, 16
	dec	rdx
	jne	.LBB0_N
	jmp	.LBB0_N
	vbroadcastsd	ymm3, xmm1
	vbroadcastsd	ymm4, xmm2
	vpermpd	ymm5, ymm1, 85                  
	mov	rcx, qword ptr [rsp + 256]      
	mov	rdx, qword ptr [rsp + 144]      
	vmovupd	ymm6, ymmword ptr [rcx - 64]
	vmovupd	ymm7, ymmword ptr [rcx - 32]
	vmovupd	ymm8, ymmword ptr [rcx]
	vmovupd	ymm9, ymmword ptr [rcx + 32]
	vperm2f128	ymm10, ymm6, ymm7, 49   
	vperm2f128	ymm6, ymm6, ymm7, 32    
	vunpcklpd	ymm7, ymm6, ymm10       
	vunpckhpd	ymm6, ymm6, ymm10       
	vperm2f128	ymm10, ymm8, ymm9, 49   
	vperm2f128	ymm8, ymm8, ymm9, 32    
	vunpcklpd	ymm9, ymm8, ymm10       
	vunpckhpd	ymm8, ymm8, ymm10       
	vmovapd	ymm10, ymm7
	vfmadd213pd	ymm10, ymm3, ymm17      
	vmovapd	ymm11, ymm9
	vfmadd213pd	ymm11, ymm3, ymm17      
	vfmadd231pd	ymm10, ymm4, ymm6       
	vfmadd231pd	ymm11, ymm4, ymm8       
	vfmadd213pd	ymm6, ymm3, ymm17       
	vfmadd213pd	ymm8, ymm3, ymm17       
	vfmadd231pd	ymm6, ymm5, ymm7        
	vpermt2pd	zmm10, zmm14, zmm6
	vmovupd	zmmword ptr [rcx - 64], zmm10
	vfmadd231pd	ymm8, ymm5, ymm9        
	vpermt2pd	zmm11, zmm14, zmm8
	vmovupd	zmmword ptr [rcx], zmm11
	sub	rcx, -128
	add	rdx, -8
	jne	.LBB0_N
	mov	rcx, qword ptr [rsp + 144]      
	mov	rdi, rcx
	cmp	rsi, rcx
	je	.LBB0_N
	lea	rcx, [rdi + r11]
	shl	rcx, 4
	add	rcx, qword ptr [rsp + 48]       
	mov	rdx, rsi
	sub	rdx, rdi
	vblendpd	xmm1, xmm1, xmm2, 1             
	vmovupd	xmm2, xmmword ptr [rcx]
	vshufpd	xmm3, xmm2, xmm2, 1             
	vfmadd213pd	xmm2, xmm12, xmm15      
	vfmadd231pd	xmm2, xmm1, xmm3        
	vmovupd	xmmword ptr [rcx], xmm2
	add	rcx, 16
	dec	rdx
	jne	.LBB0_N
	mov	qword ptr [rsp + 568], r11      
	mov	r11, qword ptr [rsp + 440]      
	imul	r8, r11
	mov	rcx, qword ptr [rsp + 552]      
	add	rcx, r8
	mov	rdx, qword ptr [rsp + 264]      
	lea	rdi, [rdx + rcx - 8]
	mov	qword ptr [rsp + 152], rdi      
	mov	rdi, qword ptr [rsp + 560]      
	lea	r15, [rdi + r8]
	add	rdx, rcx
	mov	qword ptr [rsp + 64], rdx       
	imul	r9, r11
	test	byte ptr [rsp + 92], 1          
	mov	qword ptr [rsp + 32], r10       
	je	.LBB0_N
	test	rax, rax
	mov	edx, 1
	cmovle	rdx, r10
	cmp	rax, 1
	cmove	rdx, rax
	mov	qword ptr [rsp + 192], rdx      
	cmp	rax, rdx
	mov	rdx, qword ptr [rsp + 168]      
	jl	.LBB0_N
	mov	rdi, qword ptr [rsp + 112]      
	cmp	rax, qword ptr [rdi]
	jae	.LBB0_N
	mov	rdi, qword ptr [rsp + 48]       
	mov	r10, qword ptr [rsp + 504]      
	lea	r12, [rdi + r10]
	add	r12, r8
	mov	rdi, qword ptr [rsp + 264]      
	lea	rbx, [rdi + r12]
	add	rbx, -8
	add	r9, qword ptr [rsp + 496]       
	add	r8, qword ptr [rsp + 464]       
	lea	r10, [r12 + rdi]
	mov	rdi, rax
	imul	rdi, qword ptr [rsp + 232]      
	shl	rdi, 4
	add	rdi, qword ptr [rsp + 240]      
	mov	r11, qword ptr [rsp + 128]      
	test	r11, r11
	sets	byte ptr [rsp + 104]            
	sub	r9, qword ptr [rsp + 192]       
	imul	r9, r11
	add	rbx, r9
	mov	r11, rbx
	mov	qword ptr [rsp + 224], rbx      
	add	r9, r10
	cmp	rcx, qword ptr [rsp + 64]       
	setb	byte ptr [rsp + 216]            
	mov	qword ptr [rsp + 512], r15      
	mov	rbx, qword ptr [rsp + 152]      
	cmp	r15, rbx
	setb	r10b
	and	r10b, byte ptr [rsp + 216]      
	cmp	rcx, rbx
	setb	r15b
	or	r15b, r10b
	cmp	rcx, r11
	setb	r10b
	cmp	r12, rbx
	setb	r11b
	and	r11b, r10b
	or	r11b, byte ptr [rsp + 104]      
	cmp	rcx, r9
	setb	cl
	cmp	r8, rbx
	setb	r10b
	and	r10b, cl
	or	r10b, r15b
	or	r10b, r11b
	mov	r15, qword ptr [rsp + 64]       
	mov	rcx, qword ptr [rsp + 512]      
	cmp	rcx, r15
	setb	byte ptr [rsp + 152]            
	cmp	rcx, qword ptr [rsp + 224]      
	setb	r11b
	mov	qword ptr [rsp + 104], r12      
	cmp	r12, r15
	setb	bl
	and	bl, r11b
	or	bl, byte ptr [rsp + 152]        
	cmp	rcx, r9
	setb	cl
	cmp	r8, r15
	setb	r8b
	and	r8b, cl
	or	r8b, bl
	or	r8b, r10b
	mov	byte ptr [rsp + 64], r8b        
	mov	r9, qword ptr [rsp + 416]       
	mov	r10, qword ptr [rsp + 432]      
	xor	r11d, r11d
	jmp	.LBB0_N
	inc	r11
	sub	r10, qword ptr [rsp + 80]       
	add	r9, qword ptr [rsp + 128]       
	cmp	rbx, qword ptr [rsp + 192]      
	je	.LBB0_N
	mov	r12, rax
	dec	rax
	cmp	rax, rdx
	jae	.LBB0_N
	mov	rcx, qword ptr [rsp + 24]       
	cmp	rcx, qword ptr [rsp + 184]      
	seta	cl
	cmp	rsi, 24
	setb	r15b
	mov	rbx, r12
	mov	r12, qword ptr [rsp + 128]      
	imul	r12, r11
	add	r12, qword ptr [rsp + 104]      
	mov	r8, rbx
	shl	rbx, 4
	vmovsd	xmm11, qword ptr [rdi + rbx - 16] 
	vmovsd	xmm1, qword ptr [rdi + rbx - 8] 
	vxorpd	xmm2, xmm13, xmm1
	mov	rsi, qword ptr [rsp + 456]      
	lea	rbx, [r12 + rsi]
	cmp	rbx, r12
	setb	bl
	or	r15b, cl
	or	r15b, byte ptr [rsp + 64]       
	or	r15b, bl
	test	r15b, 1
	je	.LBB0_N
	xor	r15d, r15d
	mov	rsi, qword ptr [rsp + 8]        
	mov	rbx, r8
	jmp	.LBB0_N
	vbroadcastsd	ymm3, xmm11
	vbroadcastsd	ymm4, xmm2
	vbroadcastsd	ymm5, xmm1
	mov	rcx, qword ptr [rsp + 48]       
	mov	r15, qword ptr [rsp + 176]      
	vmovupd	ymm6, ymmword ptr [rcx + r13]
	vmovupd	ymm7, ymmword ptr [rcx + r13 + 32]
	vperm2f128	ymm8, ymm6, ymm7, 49    
	vperm2f128	ymm6, ymm6, ymm7, 32    
	vunpcklpd	ymm7, ymm6, ymm8        
	vunpckhpd	ymm6, ymm6, ymm8        
	vmovupd	ymm8, ymmword ptr [rcx + r10]
	vmovupd	ymm9, ymmword ptr [rcx + r10 + 32]
	vperm2f128	ymm10, ymm8, ymm9, 49   
	vperm2f128	ymm8, ymm8, ymm9, 32    
	vunpcklpd	ymm9, ymm8, ymm10       
	vunpckhpd	ymm8, ymm8, ymm10       
	vfmadd231pd	ymm7, ymm3, ymm9        
	vfmadd231pd	ymm7, ymm4, ymm8        
	vfmadd231pd	ymm6, ymm3, ymm8        
	vfmadd231pd	ymm6, ymm5, ymm9        
	vpermt2pd	zmm7, zmm14, zmm6
	vmovupd	zmmword ptr [rcx + r13], zmm7
	add	rcx, 64
	add	r15, -4
	jne	.LBB0_N
	mov	rcx, qword ptr [rsp + 176]      
	mov	r15, rcx
	mov	rsi, qword ptr [rsp + 8]        
	cmp	rsi, rcx
	mov	rbx, r8
	je	.LBB0_N
	mov	rcx, r15
	test	sil, 1
	je	.LBB0_N
	mov	rbx, rax
	imul	rbx, qword ptr [rsp + 72]       
	shl	rbx, 4
	mov	rdx, qword ptr [rsp + 48]       
	add	rbx, rdx
	mov	rcx, r15
	or	rcx, 1
	mov	rsi, qword ptr [rsp + 448]      
	lea	r12, [r15 + rsi]
	mov	rsi, r15
	shl	rsi, 4
	shl	r12, 4
	vmovupd	xmm3, xmmword ptr [rbx + rsi]
	vshufpd	xmm4, xmm3, xmm3, 1             
	vmovddup	xmm5, xmm11                     
	vfmadd213pd	xmm5, xmm3, xmmword ptr [rdx + r12] 
	vunpcklpd	xmm3, xmm2, xmm1        
	vfmadd213pd	xmm3, xmm4, xmm5        
	vmovupd	xmmword ptr [rdx + r12], xmm3
	mov	rbx, r8
	mov	rdx, qword ptr [rsp + 168]      
	mov	rsi, qword ptr [rsp + 8]        
	cmp	qword ptr [rsp + 24], r15       
	je	.LBB0_N
	mov	r15, rsi
	sub	r15, rcx
	shl	rcx, 4
	vmovddup	xmm4, xmm11                     
	vunpcklpd	xmm1, xmm2, xmm1        
	vmovupd	xmm2, xmmword ptr [r9 + rcx - 16]
	vshufpd	xmm3, xmm2, xmm2, 1             
	vfmadd213pd	xmm2, xmm4, xmmword ptr [r14 + rcx] 
	vfmadd231pd	xmm2, xmm1, xmm3        
	vmovupd	xmmword ptr [r14 + rcx], xmm2
	vmovupd	xmm2, xmmword ptr [r9 + rcx]
	vshufpd	xmm3, xmm2, xmm2, 1             
	vfmadd213pd	xmm2, xmm4, xmmword ptr [r14 + rcx + 16] 
	vfmadd231pd	xmm2, xmm1, xmm3        
	vmovupd	xmmword ptr [r14 + rcx + 16], xmm2
	add	rcx, 32
	add	r15, -2
	jne	.LBB0_N
	jmp	.LBB0_N
	lea	r12, [r10 + 1]
	mov	rdx, qword ptr [rsp + 96]       
	cmp	r12, rdx
	cmovg	rdx, r10
	mov	qword ptr [rsp + 192], rdx      
	cmp	rdx, r12
	mov	rdx, qword ptr [rsp + 168]      
	jge	.LBB0_N
	vucomisd	xmm0, qword ptr [rsp + 520]     
	jne	.LBB0_N
	jnp	.LBB0_N
	lea	rdi, [rsp + 272]
	movabs	rax, offset "j_scal_kernel!_N"
	vmovapd	xmmword ptr [rsp + 192], xmm18  
	vzeroupper
	call	rax
	vmovapd	xmm18, xmmword ptr [rsp + 192]  
	vxorpd	xmm17, xmm17, xmm17
	vxorpd	xmm16, xmm16, xmm16
	vxorpd	xmm15, xmm15, xmm15
	vmovapd	zmm14, zmmword ptr [rsp + 704]  
	vmovapd	xmm13, xmmword ptr [rsp + 688]  
	vmovsd	xmm0, qword ptr [rsp + 40]      
	jmp	.LBB0_N
	mov	rdi, qword ptr [rsp + 112]      
	cmp	rax, qword ptr [rdi]
	jae	.LBB0_N
	mov	rdi, qword ptr [rsp + 48]       
	mov	r10, qword ptr [rsp + 488]      
	lea	rbx, [rdi + r10]
	add	rbx, r8
	mov	qword ptr [rsp + 104], rbx      
	mov	r10, qword ptr [rsp + 264]      
	lea	r11, [r10 + rbx]
	add	r11, -8
	mov	rdi, qword ptr [rsp + 480]      
	sub	rdi, r9
	add	r8, qword ptr [rsp + 472]       
	add	rbx, r10
	imul	rax, qword ptr [rsp + 232]      
	shl	rax, 4
	add	rax, qword ptr [rsp + 240]      
	mov	r10, qword ptr [rsp + 80]       
	test	r10, r10
	sets	byte ptr [rsp + 224]            
	add	rdi, qword ptr [rsp + 192]      
	imul	rdi, r10
	mov	r9, r11
	add	r9, rdi
	mov	qword ptr [rsp + 216], r9       
	add	rdi, rbx
	cmp	rcx, qword ptr [rsp + 64]       
	setb	bl
	mov	r11, qword ptr [rsp + 152]      
	cmp	r15, r11
	setb	r10b
	and	r10b, bl
	cmp	rcx, r11
	setb	bl
	or	bl, r10b
	mov	byte ptr [rsp + 23], bl         
	cmp	rcx, r9
	setb	r10b
	mov	rbx, qword ptr [rsp + 104]      
	cmp	rbx, r11
	mov	r9, r15
	setb	r15b
	and	r15b, r10b
	or	r15b, byte ptr [rsp + 224]      
	cmp	rcx, rdi
	setb	cl
	cmp	r8, r11
	setb	r10b
	and	r10b, cl
	or	r10b, byte ptr [rsp + 23]       
	or	r10b, r15b
	mov	r11, qword ptr [rsp + 64]       
	cmp	r9, r11
	setb	cl
	cmp	r9, qword ptr [rsp + 216]       
	mov	r15, r9
	setb	r9b
	cmp	rbx, r11
	mov	rbx, r11
	setb	r11b
	and	r11b, r9b
	or	r11b, cl
	cmp	r15, rdi
	setb	cl
	cmp	r8, rbx
	setb	dil
	and	dil, cl
	or	dil, r11b
	or	dil, r10b
	mov	byte ptr [rsp + 64], dil        
	mov	r8, qword ptr [rsp + 424]       
	mov	r9, qword ptr [rsp + 408]       
	xor	r10d, r10d
	jmp	.LBB0_N
	lea	rcx, [r12 + 1]
	inc	r10
	mov	r11, qword ptr [rsp + 80]       
	add	r9, r11
	add	r8, r11
	cmp	r12, qword ptr [rsp + 192]      
	mov	r12, rcx
	je	.LBB0_N
	lea	rcx, [r12 - 1]
	cmp	rcx, rdx
	jae	.LBB0_N
	mov	r11, qword ptr [rsp + 24]       
	cmp	r11, qword ptr [rsp + 184]      
	seta	r11b
	cmp	rsi, 24
	setb	bl
	mov	r15, qword ptr [rsp + 80]       
	imul	r15, r10
	add	r15, qword ptr [rsp + 104]      
	mov	rdi, r12
	shl	r12, 4
	vmovsd	xmm11, qword ptr [rax + r12 - 16] 
	vmovsd	xmm1, qword ptr [rax + r12 - 8] 
	vxorpd	xmm2, xmm13, xmm1
	mov	rsi, qword ptr [rsp + 456]      
	lea	r12, [r15 + rsi]
	cmp	r12, r15
	setb	r15b
	or	bl, r11b
	or	bl, byte ptr [rsp + 64]         
	or	bl, r15b
	test	bl, 1
	je	.LBB0_N
	xor	r15d, r15d
	mov	rsi, qword ptr [rsp + 8]        
	mov	r12, rdi
	jmp	.LBB0_N
	vbroadcastsd	ymm3, xmm11
	vbroadcastsd	ymm4, xmm2
	vbroadcastsd	ymm5, xmm1
	mov	r11, qword ptr [rsp + 48]       
	mov	r15, qword ptr [rsp + 176]      
	vmovupd	ymm6, ymmword ptr [r11 + r13]
	vmovupd	ymm7, ymmword ptr [r11 + r13 + 32]
	vperm2f128	ymm8, ymm6, ymm7, 49    
	vperm2f128	ymm6, ymm6, ymm7, 32    
	vunpcklpd	ymm7, ymm6, ymm8        
	vunpckhpd	ymm6, ymm6, ymm8        
	vmovupd	ymm8, ymmword ptr [r11 + r9]
	vmovupd	ymm9, ymmword ptr [r11 + r9 + 32]
	vperm2f128	ymm10, ymm8, ymm9, 49   
	vperm2f128	ymm8, ymm8, ymm9, 32    
	vunpcklpd	ymm9, ymm8, ymm10       
	vunpckhpd	ymm8, ymm8, ymm10       
	vfmadd231pd	ymm7, ymm3, ymm9        
	vfmadd231pd	ymm7, ymm4, ymm8        
	vfmadd231pd	ymm6, ymm3, ymm8        
	vfmadd231pd	ymm6, ymm5, ymm9        
	vpermt2pd	zmm7, zmm14, zmm6
	vmovupd	zmmword ptr [r11 + r13], zmm7
	add	r11, 64
	add	r15, -4
	jne	.LBB0_N
	mov	r11, qword ptr [rsp + 176]      
	mov	r15, r11
	mov	rsi, qword ptr [rsp + 8]        
	cmp	rsi, r11
	mov	r12, rdi
	je	.LBB0_N
	mov	r11, r15
	test	sil, 1
	je	.LBB0_N
	imul	rcx, qword ptr [rsp + 72]       
	shl	rcx, 4
	mov	rdx, qword ptr [rsp + 48]       
	add	rcx, rdx
	mov	r11, r15
	or	r11, 1
	mov	rsi, qword ptr [rsp + 448]      
	lea	rbx, [r15 + rsi]
	mov	r12, r15
	shl	r12, 4
	shl	rbx, 4
	vmovupd	xmm3, xmmword ptr [rcx + r12]
	mov	r12, rdi
	mov	rsi, qword ptr [rsp + 8]        
	vshufpd	xmm4, xmm3, xmm3, 1             
	vmovddup	xmm5, xmm11                     
	vfmadd213pd	xmm5, xmm3, xmmword ptr [rdx + rbx] 
	vunpcklpd	xmm3, xmm2, xmm1        
	vfmadd213pd	xmm3, xmm4, xmm5        
	vmovupd	xmmword ptr [rdx + rbx], xmm3
	mov	rdx, qword ptr [rsp + 168]      
	cmp	qword ptr [rsp + 24], r15       
	je	.LBB0_N
	mov	rcx, rsi
	sub	rcx, r11
	shl	r11, 4
	vmovddup	xmm4, xmm11                     
	vunpcklpd	xmm1, xmm2, xmm1        
	vmovupd	xmm2, xmmword ptr [r8 + r11 - 16]
	vshufpd	xmm3, xmm2, xmm2, 1             
	vfmadd213pd	xmm2, xmm4, xmmword ptr [r14 + r11] 
	vfmadd231pd	xmm2, xmm1, xmm3        
	vmovupd	xmmword ptr [r14 + r11], xmm2
	vmovupd	xmm2, xmmword ptr [r8 + r11]
	vshufpd	xmm3, xmm2, xmm2, 1             
	vfmadd213pd	xmm2, xmm4, xmmword ptr [r14 + r11 + 16] 
	vfmadd231pd	xmm2, xmm1, xmm3        
	vmovupd	xmmword ptr [r14 + r11 + 16], xmm2
	add	r11, 32
	add	rcx, -2
	jne	.LBB0_N
	jmp	.LBB0_N
	cmp	rdx, rsi
	cmovb	rsi, rdx
	mov	qword ptr [rsp + 120], rsi      
	movabs	rax, offset .LCPI0_N
	vmovsd	xmm1, qword ptr [rax]           
	vmovsd	qword ptr [rsp + 24], xmm1      
	jmp	.LBB0_N
	cmp	r12, 1
	mov	r12, r14
	mov	rdx, r13
	je	.LBB0_N
	mov	r13, rdx
	lea	rdx, [r12 - 1]
	test	r15b, 1
	jne	.LBB0_N
	cmp	rdx, qword ptr [rsp + 120]      
	jae	.LBB0_N
	mov	qword ptr [rsp + 296], 1
	mov	rax, qword ptr [rsp + 160]      
	mov	qword ptr [rsp + 304], rax
	mov	qword ptr [rsp + 312], r12
	mov	rax, rdx
	imul	rax, rdi
	vmovupd	xmm1, xmmword ptr [rbx]
	vmovapd	xmmword ptr [rsp + 272], xmm1
	mov	rcx, qword ptr [rbx + 16]
	mov	qword ptr [rsp + 288], rcx
	mov	qword ptr [rsp + 320], rax
	mov	qword ptr [rsp + 328], 1
	test	rdx, rdx
	mov	eax, 1
	cmovle	rax, r12
	cmp	rdx, 1
	cmove	rax, rdx
	mov	r14, rdx
	cmp	rdx, rax
	jl	.LBB0_N
	mov	rcx, qword ptr [rsp + 112]      
	mov	rdx, r14
	cmp	r14, qword ptr [rcx]
	jae	.LBB0_N
	neg	rax
	mov	rcx, rdx
	lea	rdx, [rcx - 1]
	cmp	rdx, r13
	jae	.LBB0_N
	lea	rsi, [rax + rdx]
	mov	rcx, rdx
	cmp	rsi, -1
	jne	.LBB0_N
	vucomisd	xmm0, qword ptr [rsp + 24]      
	jne	.LBB0_N
	jnp	.LBB0_N
	lea	rdi, [rsp + 272]
	mov	rsi, qword ptr [rsp + 8]        
	movabs	rax, offset "j_scal_kernel!_N"
	call	rax
	mov	rdi, qword ptr [rsp + 72]       
	vmovsd	xmm0, qword ptr [rsp + 40]      
	jmp	.LBB0_N
	cmp	rdx, rsi
	cmovb	rsi, rdx
	mov	qword ptr [rsp + 120], rsi      
	movabs	rax, offset .LCPI0_N
	vmovsd	xmm1, qword ptr [rax]           
	vmovsd	qword ptr [rsp + 24], xmm1      
	jmp	.LBB0_N
	cmp	r10, qword ptr [rsp + 248]      
	mov	r10, r14
	je	.LBB0_N
	mov	r12, rdx
	lea	rax, [r10 - 1]
	test	r15b, 1
	jne	.LBB0_N
	cmp	rax, qword ptr [rsp + 120]      
	jae	.LBB0_N
	mov	qword ptr [rsp + 296], 1
	mov	rcx, qword ptr [rsp + 160]      
	mov	qword ptr [rsp + 304], rcx
	mov	qword ptr [rsp + 312], r10
	mov	rcx, rax
	imul	rcx, rdi
	vmovupd	xmm1, xmmword ptr [rbx]
	vmovapd	xmmword ptr [rsp + 272], xmm1
	mov	rdx, qword ptr [rbx + 16]
	mov	qword ptr [rsp + 288], rdx
	mov	qword ptr [rsp + 320], rcx
	mov	qword ptr [rsp + 328], 1
	lea	rdx, [r10 + 1]
	mov	rcx, qword ptr [rsp + 96]       
	cmp	rdx, rcx
	cmovg	rcx, r10
	mov	r14, rdx
	cmp	rcx, rdx
	mov	rdx, r12
	jl	.LBB0_N
	mov	rsi, qword ptr [rsp + 112]      
	cmp	rax, qword ptr [rsi]
	jae	.LBB0_N
	mov	rax, r10
	cmp	rax, rdx
	jae	.LBB0_N
	inc	rax
	cmp	rcx, rax
	jne	.LBB0_N
	vucomisd	xmm0, qword ptr [rsp + 24]      
	jne	.LBB0_N
	jnp	.LBB0_N
	lea	rdi, [rsp + 272]
	mov	rsi, qword ptr [rsp + 8]        
	mov	r13, r10
	movabs	rax, offset "j_scal_kernel!_N"
	call	rax
	mov	rdx, r12
	mov	r10, r13
	mov	rdi, qword ptr [rsp + 72]       
	vmovsd	xmm0, qword ptr [rsp + 40]      
	jmp	.LBB0_N
	lea	rsp, [rbp - 40]
	pop	rbx
	pop	r12
	pop	r13
	pop	r14
	pop	r15
	pop	rbp
	vzeroupper
	ret
	mov	r10, qword ptr [rsp + 32]       
	jmp	.LBB0_N
	mov	r10, qword ptr [rsp + 32]       
	jmp	.LBB0_N
	mov	r10, r12
	mov	r12, rcx
	jmp	.LBB0_N
	inc	rax
	mov	r12, rax
	mov	qword ptr [rsp + 592], r12
	mov	qword ptr [rsp + 600], r10
	movabs	rax, offset j_throw_boundserror_N
	lea	rsi, [rsp + 592]
	mov	rdi, qword ptr [rsp + 136]      
	vzeroupper
	call	rax
	mov	qword ptr [rsp + 616], r13
	movabs	rax, offset j_throw_boundserror_N
	lea	rsi, [rsp + 608]
	mov	rdi, qword ptr [rsp + 56]       
	call	rax
	mov	r10, r12
	mov	qword ptr [rsp + 584], r10
	mov	qword ptr [rsp + 576], r10
	movabs	rax, offset j_throw_boundserror_N
	lea	rsi, [rsp + 576]
	mov	rdi, qword ptr [rsp + 136]      
	vzeroupper
	call	rax
	mov	r10, qword ptr [rsp + 32]       
	jmp	.LBB0_N
	mov	r12, rax
	mov	r10, qword ptr [rsp + 32]       
	jmp	.LBB0_N
	mov	r10, r12
	mov	r12, rdx
	jmp	.LBB0_N
	mov	r12, r14
	jmp	.LBB0_N
