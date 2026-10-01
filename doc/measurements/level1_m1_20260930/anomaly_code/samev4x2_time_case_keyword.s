	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	_julia_time_case_6369           ; -- Begin function julia_time_case_6369
	.p2align	2
_julia_time_case_6369:                  ; @julia_time_case_6369
; Function Signature: kwcall(NamedTuple{(:seconds,), Tuple{Float64}}, typeof(Main.time_case), Main.AlgorithmBackend{InnerBLAS.Vectorized{4, 2}}, Main.Case{Main.AxpbyKernel, Base.Complex{Float64}, Base.Complex{Float64}, Base.Complex{Float64}}, NamedTuple{(:x, :y, :y0), Tuple{Array{Base.Complex{Float64}, 1}, Array{Base.Complex{Float64}, 1}, Array{Base.Complex{Float64}, 1}}})
; %bb.0:                                ; %top
	;DEBUG_VALUE: time_case: <- [$x1+0]
	;DEBUG_VALUE: time_case: <- [$x1+0]
	;DEBUG_VALUE: time_case:c <- [$x2+0]
	;DEBUG_VALUE: time_case:c <- [$x2+0]
	;DEBUG_VALUE: time_case:ops <- [$x3+0]
	;DEBUG_VALUE: time_case:ops <- [$x3+0]
	sub	sp, sp, #96
	stp	x20, x19, [sp, #64]             ; 16-byte Folded Spill
	stp	x29, x30, [sp, #80]             ; 16-byte Folded Spill
	mov	x19, x0
	mov	x20, x8
	str	xzr, [sp]
	ldr	d0, [x1]
	add	x8, sp, #8
	mov	x0, sp
	mov	w1, #0                          ; =0x0
	;DEBUG_VALUE: time_case:ops <- [$x3+0]
	;DEBUG_VALUE: time_case:c <- [$x2+0]
	bl	"_j_#time_case#152_6372"
	ldr	x8, [sp]
	ldur	q0, [sp, #8]
	ldur	q1, [sp, #24]
	stp	q0, q1, [x20]
	ldur	q0, [sp, #40]
	str	q0, [x20, #32]
	ldr	x9, [sp, #56]
	str	x9, [x20, #48]
	str	x8, [x19]
	ldp	x29, x30, [sp, #80]             ; 16-byte Folded Reload
	ldp	x20, x19, [sp, #64]             ; 16-byte Folded Reload
	add	sp, sp, #96
	ret
                                        ; -- End function
	.section	__DATA,__const
	.p2align	3, 0x0                          ; @"+Main.Timing#6371"
"l_+Main.Timing#6371":
	.quad	"l_+Main.Timing#6371.jit"

.set "l_+Main.Timing#6371.jit", 4546319248
.subsections_via_symbols
