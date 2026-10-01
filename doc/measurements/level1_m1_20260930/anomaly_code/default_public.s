	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	"_julia_axpby!_6154"            ; -- Begin function julia_axpby!_6154
	.p2align	2
"_julia_axpby!_6154":                   ; @"julia_axpby!_6154"
; Function Signature: axpby!(Base.Complex{Float64}, Array{Base.Complex{Float64}, 1}, Base.Complex{Float64}, Array{Base.Complex{Float64}, 1})
; %bb.0:                                ; %top
	;DEBUG_VALUE: axpby!:α <- [$x0+0]
	;DEBUG_VALUE: axpby!:α <- [$x0+0]
	;DEBUG_VALUE: axpby!:x <- [$x1+0]
	;DEBUG_VALUE: axpby!:x <- [$x1+0]
	;DEBUG_VALUE: axpby!:β <- [$x2+0]
	;DEBUG_VALUE: axpby!:β <- [$x2+0]
	;DEBUG_VALUE: axpby!:y <- [$x3+0]
	;DEBUG_VALUE: axpby!:y <- [$x3+0]
	;DEBUG_VALUE: axpby!:y <- [$x3+0]
	;DEBUG_VALUE: axpby!:β <- [$x2+0]
	;DEBUG_VALUE: axpby!:x <- [$x1+0]
	;DEBUG_VALUE: axpby!:α <- [$x0+0]
	stp	x29, x30, [sp, #-16]!           ; 16-byte Folded Spill
	bl	"_j_axpby!_6156"
	ldp	x29, x30, [sp], #16             ; 16-byte Folded Reload
	ret
                                        ; -- End function
.subsections_via_symbols
