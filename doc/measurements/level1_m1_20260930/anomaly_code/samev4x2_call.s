	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	"_julia_call!_6349"             ; -- Begin function julia_call!_6349
	.p2align	2
"_julia_call!_6349":                    ; @"julia_call!_6349"
; Function Signature: call!(Main.AlgorithmBackend{InnerBLAS.Vectorized{4, 2}}, Main.Case{Main.AxpbyKernel, Base.Complex{Float64}, Base.Complex{Float64}, Base.Complex{Float64}}, NamedTuple{(:x, :y, :y0), Tuple{Array{Base.Complex{Float64}, 1}, Array{Base.Complex{Float64}, 1}, Array{Base.Complex{Float64}, 1}}})
; %bb.0:                                ; %top
	;DEBUG_VALUE: call!:c <- [$x0+0]
	;DEBUG_VALUE: call!:ops <- [$x1+0]
	;DEBUG_VALUE: call!:ops <- [$x1+0]
	stp	x29, x30, [sp, #-16]!           ; 16-byte Folded Spill
	mov	x8, x0
	;DEBUG_VALUE: call!:c <- [$x8+0]
	ldp	x9, x3, [x1]
	add	x0, x0, #32
	add	x2, x8, #48
	mov	x1, x9
	bl	"_j_axpby!_6351"
	ldp	x29, x30, [sp], #16             ; 16-byte Folded Reload
	ret
                                        ; -- End function
.subsections_via_symbols
