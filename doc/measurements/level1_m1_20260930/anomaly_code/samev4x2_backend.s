	.section	__TEXT,__text,regular,pure_instructions
	.build_version macos, 14, 0
	.globl	"_julia_bl_axpby!_6355"         ; -- Begin function julia_bl_axpby!_6355
	.p2align	2
"_julia_bl_axpby!_6355":                ; @"julia_bl_axpby!_6355"
; Function Signature: bl_axpby!(Main.AlgorithmBackend{InnerBLAS.Vectorized{4, 2}}, Base.Complex{Float64}, Array{Base.Complex{Float64}, 1}, Base.Complex{Float64}, Array{Base.Complex{Float64}, 1})
; %bb.0:                                ; %top
	;DEBUG_VALUE: bl_axpby!:a <- [$x0+0]
	;DEBUG_VALUE: bl_axpby!:a <- [$x0+0]
	;DEBUG_VALUE: bl_axpby!:x <- [$x1+0]
	;DEBUG_VALUE: bl_axpby!:x <- [$x1+0]
	;DEBUG_VALUE: bl_axpby!:d <- [$x2+0]
	;DEBUG_VALUE: bl_axpby!:d <- [$x2+0]
	;DEBUG_VALUE: bl_axpby!:y <- [$x3+0]
	;DEBUG_VALUE: bl_axpby!:y <- [$x3+0]
	;DEBUG_VALUE: bl_axpby!:y <- [$x3+0]
	;DEBUG_VALUE: bl_axpby!:d <- [$x2+0]
	;DEBUG_VALUE: bl_axpby!:x <- [$x1+0]
	;DEBUG_VALUE: bl_axpby!:a <- [$x0+0]
	stp	x29, x30, [sp, #-16]!           ; 16-byte Folded Spill
	bl	"_j_axpby!_6357"
	ldp	x29, x30, [sp], #16             ; 16-byte Folded Reload
	ret
                                        ; -- End function
.subsections_via_symbols
