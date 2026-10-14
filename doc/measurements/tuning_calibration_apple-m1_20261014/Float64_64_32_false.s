	.build_version macos, 14, 0
	.section	__TEXT,__text,regular,pure_instructions
	.globl	_julia_load_chains_7771         ; -- Begin function julia_load_chains_7771
	.p2align	2
_julia_load_chains_7771:                ; @julia_load_chains_7771
; Function Signature: load_chains(Type{SIMD.Vec{8, Float64}}, Array{Float64, 1}, Int64, Base.Val{32}, Base.Val{false})
; %bb.0:                                ; %top
	;DEBUG_VALUE: load_chains:x <- [$x0+0]
	;DEBUG_VALUE: load_chains:x <- [$x0+0]
	;DEBUG_VALUE: load_chains:reps <- $x1
	;DEBUG_VALUE: load_chains:reps <- $x1
	stp	d15, d14, [sp, #-96]!           ; 16-byte Folded Spill
	stp	d13, d12, [sp, #16]             ; 16-byte Folded Spill
	stp	d11, d10, [sp, #32]             ; 16-byte Folded Spill
	stp	d9, d8, [sp, #48]               ; 16-byte Folded Spill
	stp	x28, x27, [sp, #64]             ; 16-byte Folded Spill
	stp	x29, x30, [sp, #80]             ; 16-byte Folded Spill
	add	x29, sp, #80
	sub	sp, sp, #2032
	str	xzr, [sp]
	cmp	x1, #1
	b.lt	LBB0_3
; %bb.1:                                ; %L49.preheader
	ldr	x8, [x0, #16]
	movi.2d	v0, #0000000000000000
	cmp	x8, #256
	b.ge	LBB0_4
; %bb.2:
	stp	q0, q0, [x29, #-112]            ; 32-byte Folded Spill
	stp	q0, q0, [sp, #416]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #384]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #352]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #320]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #288]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #256]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #224]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #192]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #160]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #128]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #96]               ; 32-byte Folded Spill
	stp	q0, q0, [sp, #64]               ; 32-byte Folded Spill
	stp	q0, q0, [x29, #-144]            ; 32-byte Folded Spill
	stp	q0, q0, [x29, #-176]            ; 32-byte Folded Spill
	stp	q0, q0, [x29, #-208]            ; 32-byte Folded Spill
	stp	q0, q0, [x29, #-240]            ; 32-byte Folded Spill
	stur	q0, [x29, #-256]                ; 16-byte Folded Spill
	str	q0, [sp, #1840]                 ; 16-byte Folded Spill
	str	q0, [sp, #1824]                 ; 16-byte Folded Spill
	str	q0, [sp, #1808]                 ; 16-byte Folded Spill
	str	q0, [sp, #1792]                 ; 16-byte Folded Spill
	str	q0, [sp, #1776]                 ; 16-byte Folded Spill
	str	q0, [sp, #1760]                 ; 16-byte Folded Spill
	str	q0, [sp, #1744]                 ; 16-byte Folded Spill
	str	q0, [sp, #1728]                 ; 16-byte Folded Spill
	str	q0, [sp, #1712]                 ; 16-byte Folded Spill
	str	q0, [sp, #1696]                 ; 16-byte Folded Spill
	str	q0, [sp, #1680]                 ; 16-byte Folded Spill
	str	q0, [sp, #1664]                 ; 16-byte Folded Spill
	str	q0, [sp, #1648]                 ; 16-byte Folded Spill
	str	q0, [sp, #1632]                 ; 16-byte Folded Spill
	str	q0, [sp, #1616]                 ; 16-byte Folded Spill
	str	q0, [sp, #1600]                 ; 16-byte Folded Spill
	str	q0, [sp, #1584]                 ; 16-byte Folded Spill
	str	q0, [sp, #1568]                 ; 16-byte Folded Spill
	str	q0, [sp, #1552]                 ; 16-byte Folded Spill
	str	q0, [sp, #1536]                 ; 16-byte Folded Spill
	str	q0, [sp, #1520]                 ; 16-byte Folded Spill
	str	q0, [sp, #1504]                 ; 16-byte Folded Spill
	str	q0, [sp, #1488]                 ; 16-byte Folded Spill
	str	q0, [sp, #1472]                 ; 16-byte Folded Spill
	str	q0, [sp, #1456]                 ; 16-byte Folded Spill
	str	q0, [sp, #1440]                 ; 16-byte Folded Spill
	str	q0, [sp, #1424]                 ; 16-byte Folded Spill
	str	q0, [sp, #1408]                 ; 16-byte Folded Spill
	str	q0, [sp, #1392]                 ; 16-byte Folded Spill
	str	q0, [sp, #1376]                 ; 16-byte Folded Spill
	str	q0, [sp, #1360]                 ; 16-byte Folded Spill
	str	q0, [sp, #1344]                 ; 16-byte Folded Spill
	str	q0, [sp, #1328]                 ; 16-byte Folded Spill
	str	q0, [sp, #1312]                 ; 16-byte Folded Spill
	str	q0, [sp, #1296]                 ; 16-byte Folded Spill
	str	q0, [sp, #1280]                 ; 16-byte Folded Spill
	str	q0, [sp, #1264]                 ; 16-byte Folded Spill
	str	q0, [sp, #1248]                 ; 16-byte Folded Spill
	str	q0, [sp, #1232]                 ; 16-byte Folded Spill
	str	q0, [sp, #1216]                 ; 16-byte Folded Spill
	str	q0, [sp, #1200]                 ; 16-byte Folded Spill
	str	q0, [sp, #1184]                 ; 16-byte Folded Spill
	str	q0, [sp, #1168]                 ; 16-byte Folded Spill
	str	q0, [sp, #1152]                 ; 16-byte Folded Spill
	str	q0, [sp, #1136]                 ; 16-byte Folded Spill
	str	q0, [sp, #1120]                 ; 16-byte Folded Spill
	str	q0, [sp, #1104]                 ; 16-byte Folded Spill
	str	q0, [sp, #1088]                 ; 16-byte Folded Spill
	str	q0, [sp, #1072]                 ; 16-byte Folded Spill
	str	q0, [sp, #1056]                 ; 16-byte Folded Spill
	str	q0, [sp, #1040]                 ; 16-byte Folded Spill
	stp	q0, q0, [sp, #1008]             ; 32-byte Folded Spill
	stp	q0, q0, [sp, #976]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #944]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #912]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #880]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #848]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #816]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #784]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #752]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #720]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #688]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #656]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #624]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #592]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #560]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #528]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #496]              ; 32-byte Folded Spill
	movi.2d	v13, #0000000000000000
	movi.2d	v1, #0000000000000000
	stp	q1, q0, [sp, #464]              ; 32-byte Folded Spill
	stp	q1, q1, [sp, #32]               ; 32-byte Folded Spill
	stp	q1, q1, [sp]                    ; 32-byte Folded Spill
	b	LBB0_8
LBB0_3:
	movi.2d	v0, #0000000000000000
	stp	q0, q0, [x29, #-112]            ; 32-byte Folded Spill
	stp	q0, q0, [sp, #416]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #384]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #352]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #320]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #288]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #256]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #224]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #192]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #160]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #128]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #96]               ; 32-byte Folded Spill
	stp	q0, q0, [sp, #64]               ; 32-byte Folded Spill
	stp	q0, q0, [x29, #-144]            ; 32-byte Folded Spill
	stp	q0, q0, [x29, #-176]            ; 32-byte Folded Spill
	stp	q0, q0, [x29, #-208]            ; 32-byte Folded Spill
	stp	q0, q0, [x29, #-240]            ; 32-byte Folded Spill
	stur	q0, [x29, #-256]                ; 16-byte Folded Spill
	str	q0, [sp, #1840]                 ; 16-byte Folded Spill
	str	q0, [sp, #1824]                 ; 16-byte Folded Spill
	str	q0, [sp, #1808]                 ; 16-byte Folded Spill
	str	q0, [sp, #1792]                 ; 16-byte Folded Spill
	str	q0, [sp, #1776]                 ; 16-byte Folded Spill
	str	q0, [sp, #1760]                 ; 16-byte Folded Spill
	str	q0, [sp, #1744]                 ; 16-byte Folded Spill
	str	q0, [sp, #1728]                 ; 16-byte Folded Spill
	str	q0, [sp, #1712]                 ; 16-byte Folded Spill
	str	q0, [sp, #1696]                 ; 16-byte Folded Spill
	str	q0, [sp, #1680]                 ; 16-byte Folded Spill
	str	q0, [sp, #1664]                 ; 16-byte Folded Spill
	str	q0, [sp, #1648]                 ; 16-byte Folded Spill
	str	q0, [sp, #1632]                 ; 16-byte Folded Spill
	str	q0, [sp, #1616]                 ; 16-byte Folded Spill
	str	q0, [sp, #1600]                 ; 16-byte Folded Spill
	str	q0, [sp, #1584]                 ; 16-byte Folded Spill
	str	q0, [sp, #1568]                 ; 16-byte Folded Spill
	str	q0, [sp, #1552]                 ; 16-byte Folded Spill
	str	q0, [sp, #1536]                 ; 16-byte Folded Spill
	str	q0, [sp, #1520]                 ; 16-byte Folded Spill
	str	q0, [sp, #1504]                 ; 16-byte Folded Spill
	str	q0, [sp, #1488]                 ; 16-byte Folded Spill
	str	q0, [sp, #1472]                 ; 16-byte Folded Spill
	str	q0, [sp, #1456]                 ; 16-byte Folded Spill
	str	q0, [sp, #1440]                 ; 16-byte Folded Spill
	str	q0, [sp, #1424]                 ; 16-byte Folded Spill
	str	q0, [sp, #1408]                 ; 16-byte Folded Spill
	str	q0, [sp, #1392]                 ; 16-byte Folded Spill
	str	q0, [sp, #1376]                 ; 16-byte Folded Spill
	str	q0, [sp, #1360]                 ; 16-byte Folded Spill
	str	q0, [sp, #1344]                 ; 16-byte Folded Spill
	str	q0, [sp, #1328]                 ; 16-byte Folded Spill
	str	q0, [sp, #1312]                 ; 16-byte Folded Spill
	str	q0, [sp, #1296]                 ; 16-byte Folded Spill
	str	q0, [sp, #1280]                 ; 16-byte Folded Spill
	str	q0, [sp, #1264]                 ; 16-byte Folded Spill
	str	q0, [sp, #1248]                 ; 16-byte Folded Spill
	str	q0, [sp, #1232]                 ; 16-byte Folded Spill
	str	q0, [sp, #1216]                 ; 16-byte Folded Spill
	str	q0, [sp, #1200]                 ; 16-byte Folded Spill
	str	q0, [sp, #1184]                 ; 16-byte Folded Spill
	str	q0, [sp, #1168]                 ; 16-byte Folded Spill
	str	q0, [sp, #1152]                 ; 16-byte Folded Spill
	str	q0, [sp, #1136]                 ; 16-byte Folded Spill
	str	q0, [sp, #1120]                 ; 16-byte Folded Spill
	str	q0, [sp, #1104]                 ; 16-byte Folded Spill
	str	q0, [sp, #1088]                 ; 16-byte Folded Spill
	str	q0, [sp, #1072]                 ; 16-byte Folded Spill
	str	q0, [sp, #1056]                 ; 16-byte Folded Spill
	str	q0, [sp, #1040]                 ; 16-byte Folded Spill
	stp	q0, q0, [sp, #1008]             ; 32-byte Folded Spill
	stp	q0, q0, [sp, #976]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #944]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #912]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #880]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #848]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #816]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #784]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #752]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #720]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #688]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #656]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #624]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #592]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #560]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #528]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #496]              ; 32-byte Folded Spill
	movi.2d	v13, #0000000000000000
	movi.2d	v1, #0000000000000000
	stp	q1, q0, [sp, #464]              ; 32-byte Folded Spill
	stp	q1, q1, [sp, #32]               ; 32-byte Folded Spill
	stp	q1, q1, [sp]                    ; 32-byte Folded Spill
	b	LBB0_8
LBB0_4:                                 ; %L49.preheader1
	stp	q0, q0, [x29, #-112]            ; 32-byte Folded Spill
	stp	q0, q0, [sp, #416]              ; 32-byte Folded Spill
	bic	x9, x1, x1, asr #63
	ldr	x10, [x0]
	mov	w11, #1                         ; =0x1
	stp	q0, q0, [sp, #384]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #352]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #320]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #288]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #256]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #224]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #192]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #160]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #128]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #96]               ; 32-byte Folded Spill
	stp	q0, q0, [sp, #64]               ; 32-byte Folded Spill
	stp	q0, q0, [x29, #-144]            ; 32-byte Folded Spill
	stp	q0, q0, [x29, #-176]            ; 32-byte Folded Spill
	stp	q0, q0, [x29, #-208]            ; 32-byte Folded Spill
	stp	q0, q0, [x29, #-240]            ; 32-byte Folded Spill
	stur	q0, [x29, #-256]                ; 16-byte Folded Spill
	str	q0, [sp, #1840]                 ; 16-byte Folded Spill
	str	q0, [sp, #1824]                 ; 16-byte Folded Spill
	str	q0, [sp, #1808]                 ; 16-byte Folded Spill
	str	q0, [sp, #1792]                 ; 16-byte Folded Spill
	str	q0, [sp, #1776]                 ; 16-byte Folded Spill
	str	q0, [sp, #1760]                 ; 16-byte Folded Spill
	str	q0, [sp, #1744]                 ; 16-byte Folded Spill
	str	q0, [sp, #1728]                 ; 16-byte Folded Spill
	str	q0, [sp, #1712]                 ; 16-byte Folded Spill
	str	q0, [sp, #1696]                 ; 16-byte Folded Spill
	str	q0, [sp, #1680]                 ; 16-byte Folded Spill
	str	q0, [sp, #1664]                 ; 16-byte Folded Spill
	str	q0, [sp, #1648]                 ; 16-byte Folded Spill
	str	q0, [sp, #1632]                 ; 16-byte Folded Spill
	str	q0, [sp, #1616]                 ; 16-byte Folded Spill
	str	q0, [sp, #1600]                 ; 16-byte Folded Spill
	str	q0, [sp, #1584]                 ; 16-byte Folded Spill
	str	q0, [sp, #1568]                 ; 16-byte Folded Spill
	str	q0, [sp, #1552]                 ; 16-byte Folded Spill
	str	q0, [sp, #1536]                 ; 16-byte Folded Spill
	str	q0, [sp, #1520]                 ; 16-byte Folded Spill
	str	q0, [sp, #1504]                 ; 16-byte Folded Spill
	str	q0, [sp, #1488]                 ; 16-byte Folded Spill
	str	q0, [sp, #1472]                 ; 16-byte Folded Spill
	str	q0, [sp, #1456]                 ; 16-byte Folded Spill
	str	q0, [sp, #1440]                 ; 16-byte Folded Spill
	str	q0, [sp, #1424]                 ; 16-byte Folded Spill
	str	q0, [sp, #1408]                 ; 16-byte Folded Spill
	str	q0, [sp, #1392]                 ; 16-byte Folded Spill
	str	q0, [sp, #1376]                 ; 16-byte Folded Spill
	str	q0, [sp, #1360]                 ; 16-byte Folded Spill
	str	q0, [sp, #1344]                 ; 16-byte Folded Spill
	str	q0, [sp, #1328]                 ; 16-byte Folded Spill
	str	q0, [sp, #1312]                 ; 16-byte Folded Spill
	str	q0, [sp, #1296]                 ; 16-byte Folded Spill
	str	q0, [sp, #1280]                 ; 16-byte Folded Spill
	str	q0, [sp, #1264]                 ; 16-byte Folded Spill
	str	q0, [sp, #1248]                 ; 16-byte Folded Spill
	str	q0, [sp, #1232]                 ; 16-byte Folded Spill
	str	q0, [sp, #1216]                 ; 16-byte Folded Spill
	str	q0, [sp, #1200]                 ; 16-byte Folded Spill
	str	q0, [sp, #1184]                 ; 16-byte Folded Spill
	str	q0, [sp, #1168]                 ; 16-byte Folded Spill
	str	q0, [sp, #1152]                 ; 16-byte Folded Spill
	str	q0, [sp, #1136]                 ; 16-byte Folded Spill
	str	q0, [sp, #1120]                 ; 16-byte Folded Spill
	str	q0, [sp, #1104]                 ; 16-byte Folded Spill
	str	q0, [sp, #1088]                 ; 16-byte Folded Spill
	str	q0, [sp, #1072]                 ; 16-byte Folded Spill
	str	q0, [sp, #1056]                 ; 16-byte Folded Spill
	str	q0, [sp, #1040]                 ; 16-byte Folded Spill
	stp	q0, q0, [sp, #1008]             ; 32-byte Folded Spill
	stp	q0, q0, [sp, #976]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #944]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #912]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #880]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #848]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #816]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #784]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #752]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #720]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #688]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #656]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #624]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #592]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #560]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #528]              ; 32-byte Folded Spill
	stp	q0, q0, [sp, #496]              ; 32-byte Folded Spill
	movi.2d	v13, #0000000000000000
	movi.2d	v1, #0000000000000000
	stp	q1, q0, [sp, #464]              ; 32-byte Folded Spill
	stp	q1, q1, [sp, #32]               ; 32-byte Folded Spill
	stp	q1, q1, [sp]                    ; 32-byte Folded Spill
LBB0_5:                                 ; %L49
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_6 Depth 2
	mov	w12, #256                       ; =0x100
	mov	x13, x10
	ldp	q6, q7, [sp, #416]              ; 32-byte Folded Reload
	ldp	q16, q17, [sp, #384]            ; 32-byte Folded Reload
	ldp	q18, q19, [sp, #352]            ; 32-byte Folded Reload
	ldp	q20, q21, [sp, #320]            ; 32-byte Folded Reload
	ldp	q22, q23, [sp, #288]            ; 32-byte Folded Reload
	ldp	q24, q25, [sp, #256]            ; 32-byte Folded Reload
	ldp	q26, q27, [sp, #224]            ; 32-byte Folded Reload
	ldp	q28, q29, [sp, #192]            ; 32-byte Folded Reload
	ldp	q30, q31, [sp, #160]            ; 32-byte Folded Reload
	ldp	q8, q9, [sp, #128]              ; 32-byte Folded Reload
	ldp	q10, q11, [sp, #96]             ; 32-byte Folded Reload
	ldp	q12, q14, [sp, #64]             ; 32-byte Folded Reload
	ldp	q1, q15, [sp, #32]              ; 32-byte Folded Reload
	mov.16b	v2, v0
	ldp	q4, q3, [sp]                    ; 32-byte Folded Reload
LBB0_6:                                 ; %L185
                                        ;   Parent Loop BB0_5 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	prfm	pldl1keep, [x13, #2048]
	ldp	q0, q5, [x13, #16]
	fadd.2d	v3, v3, v5
	fadd.2d	v2, v2, v0
	ldr	q0, [x13]
	fadd.2d	v1, v1, v0
	ldr	q0, [x13, #48]
	fadd.2d	v5, v4, v0
	prfm	pldl1keep, [x13, #2112]
	ldp	q0, q4, [x13, #96]
	fadd.2d	v15, v15, v4
	mov.16b	v4, v3
	mov.16b	v3, v2
	mov.16b	v2, v1
	mov.16b	v1, v15
	ldr	q15, [sp, #464]                 ; 16-byte Folded Reload
	fadd.2d	v15, v15, v0
	str	q15, [sp, #464]                 ; 16-byte Folded Spill
	mov.16b	v15, v1
	mov.16b	v1, v2
	mov.16b	v2, v3
	mov.16b	v3, v4
	mov.16b	v4, v5
	ldr	q0, [x13, #80]
	fadd.2d	v13, v13, v0
	str	q13, [sp, #448]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #64]
	ldr	q13, [sp, #480]                 ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #480]                 ; 16-byte Folded Spill
	prfm	pldl1keep, [x13, #2176]
	ldr	q0, [x13, #176]
	ldr	q13, [sp, #496]                 ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #496]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #160]
	ldr	q13, [sp, #512]                 ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #512]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #144]
	ldr	q13, [sp, #528]                 ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #528]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #128]
	ldr	q13, [sp, #544]                 ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #544]                 ; 16-byte Folded Spill
	prfm	pldl1keep, [x13, #2240]
	ldr	q0, [x13, #240]
	ldr	q13, [sp, #560]                 ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #560]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #224]
	ldr	q13, [sp, #576]                 ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #576]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #208]
	ldr	q13, [sp, #592]                 ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #592]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #192]
	ldr	q13, [sp, #608]                 ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #608]                 ; 16-byte Folded Spill
	prfm	pldl1keep, [x13, #2304]
	ldr	q0, [x13, #304]
	ldr	q13, [sp, #624]                 ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #624]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #288]
	ldr	q13, [sp, #640]                 ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #640]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #272]
	ldr	q13, [sp, #656]                 ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #656]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #256]
	ldr	q13, [sp, #672]                 ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #672]                 ; 16-byte Folded Spill
	prfm	pldl1keep, [x13, #2368]
	ldr	q0, [x13, #368]
	ldr	q13, [sp, #688]                 ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #688]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #352]
	ldr	q13, [sp, #704]                 ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #704]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #336]
	ldr	q13, [sp, #720]                 ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #720]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #320]
	ldr	q13, [sp, #736]                 ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #736]                 ; 16-byte Folded Spill
	prfm	pldl1keep, [x13, #2432]
	ldr	q0, [x13, #432]
	ldr	q13, [sp, #752]                 ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #752]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #416]
	ldr	q13, [sp, #768]                 ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #768]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #400]
	ldr	q13, [sp, #784]                 ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #784]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #384]
	ldr	q13, [sp, #800]                 ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #800]                 ; 16-byte Folded Spill
	prfm	pldl1keep, [x13, #2496]
	ldr	q0, [x13, #496]
	ldr	q13, [sp, #816]                 ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #816]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #480]
	ldr	q13, [sp, #832]                 ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #832]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #464]
	ldr	q13, [sp, #848]                 ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #848]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #448]
	ldr	q13, [sp, #864]                 ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #864]                 ; 16-byte Folded Spill
	prfm	pldl1keep, [x13, #2560]
	ldr	q0, [x13, #560]
	ldr	q13, [sp, #880]                 ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #880]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #544]
	ldr	q13, [sp, #896]                 ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #896]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #528]
	ldr	q13, [sp, #912]                 ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #912]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #512]
	ldr	q13, [sp, #928]                 ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #928]                 ; 16-byte Folded Spill
	prfm	pldl1keep, [x13, #2624]
	ldr	q0, [x13, #624]
	ldr	q13, [sp, #944]                 ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #944]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #608]
	ldr	q13, [sp, #960]                 ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #960]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #592]
	ldr	q13, [sp, #976]                 ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #976]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #576]
	ldr	q13, [sp, #992]                 ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #992]                 ; 16-byte Folded Spill
	prfm	pldl1keep, [x13, #2688]
	ldr	q0, [x13, #688]
	ldr	q13, [sp, #1008]                ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #1008]                ; 16-byte Folded Spill
	ldr	q0, [x13, #672]
	ldr	q13, [sp, #1024]                ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #1024]                ; 16-byte Folded Spill
	ldr	q0, [x13, #656]
	ldr	q13, [sp, #1040]                ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #1040]                ; 16-byte Folded Spill
	ldr	q0, [x13, #640]
	ldr	q13, [sp, #1056]                ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #1056]                ; 16-byte Folded Spill
	prfm	pldl1keep, [x13, #2752]
	ldr	q0, [x13, #752]
	ldr	q13, [sp, #1072]                ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #1072]                ; 16-byte Folded Spill
	ldr	q0, [x13, #736]
	ldr	q13, [sp, #1088]                ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #1088]                ; 16-byte Folded Spill
	ldr	q0, [x13, #720]
	ldr	q13, [sp, #1104]                ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #1104]                ; 16-byte Folded Spill
	ldr	q0, [x13, #704]
	ldr	q13, [sp, #1120]                ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #1120]                ; 16-byte Folded Spill
	prfm	pldl1keep, [x13, #2816]
	ldr	q0, [x13, #816]
	ldr	q13, [sp, #1136]                ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #1136]                ; 16-byte Folded Spill
	ldr	q0, [x13, #800]
	ldr	q13, [sp, #1152]                ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #1152]                ; 16-byte Folded Spill
	ldr	q0, [x13, #784]
	ldr	q13, [sp, #1168]                ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #1168]                ; 16-byte Folded Spill
	ldr	q0, [x13, #768]
	ldr	q13, [sp, #1184]                ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #1184]                ; 16-byte Folded Spill
	prfm	pldl1keep, [x13, #2880]
	ldr	q0, [x13, #880]
	ldr	q13, [sp, #1200]                ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #1200]                ; 16-byte Folded Spill
	ldr	q0, [x13, #864]
	ldr	q13, [sp, #1216]                ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #1216]                ; 16-byte Folded Spill
	ldr	q0, [x13, #848]
	ldr	q13, [sp, #1232]                ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #1232]                ; 16-byte Folded Spill
	ldr	q0, [x13, #832]
	ldr	q13, [sp, #1248]                ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #1248]                ; 16-byte Folded Spill
	prfm	pldl1keep, [x13, #2944]
	ldr	q0, [x13, #944]
	ldr	q13, [sp, #1264]                ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #1264]                ; 16-byte Folded Spill
	ldr	q0, [x13, #928]
	ldr	q13, [sp, #1280]                ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #1280]                ; 16-byte Folded Spill
	ldr	q0, [x13, #912]
	ldr	q13, [sp, #1296]                ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #1296]                ; 16-byte Folded Spill
	ldr	q0, [x13, #896]
	ldr	q13, [sp, #1312]                ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #1312]                ; 16-byte Folded Spill
	prfm	pldl1keep, [x13, #3008]
	ldr	q0, [x13, #1008]
	ldr	q13, [sp, #1328]                ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #1328]                ; 16-byte Folded Spill
	ldr	q0, [x13, #992]
	ldr	q13, [sp, #1344]                ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #1344]                ; 16-byte Folded Spill
	ldr	q0, [x13, #976]
	ldr	q13, [sp, #1360]                ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #1360]                ; 16-byte Folded Spill
	ldr	q0, [x13, #960]
	ldr	q13, [sp, #1376]                ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #1376]                ; 16-byte Folded Spill
	prfm	pldl1keep, [x13, #3072]
	ldr	q0, [x13, #1072]
	ldr	q13, [sp, #1392]                ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #1392]                ; 16-byte Folded Spill
	ldr	q0, [x13, #1056]
	ldr	q13, [sp, #1408]                ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #1408]                ; 16-byte Folded Spill
	ldr	q0, [x13, #1040]
	ldr	q13, [sp, #1424]                ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #1424]                ; 16-byte Folded Spill
	ldr	q0, [x13, #1024]
	ldr	q13, [sp, #1440]                ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #1440]                ; 16-byte Folded Spill
	prfm	pldl1keep, [x13, #3136]
	ldr	q0, [x13, #1136]
	ldr	q13, [sp, #1456]                ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #1456]                ; 16-byte Folded Spill
	ldr	q0, [x13, #1120]
	ldr	q13, [sp, #1472]                ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #1472]                ; 16-byte Folded Spill
	ldr	q0, [x13, #1104]
	ldr	q13, [sp, #1488]                ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #1488]                ; 16-byte Folded Spill
	ldr	q0, [x13, #1088]
	ldr	q13, [sp, #1504]                ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #1504]                ; 16-byte Folded Spill
	prfm	pldl1keep, [x13, #3200]
	ldr	q0, [x13, #1200]
	ldr	q13, [sp, #1520]                ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #1520]                ; 16-byte Folded Spill
	ldr	q0, [x13, #1184]
	ldr	q13, [sp, #1536]                ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #1536]                ; 16-byte Folded Spill
	ldr	q0, [x13, #1168]
	ldr	q13, [sp, #1552]                ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #1552]                ; 16-byte Folded Spill
	ldr	q0, [x13, #1152]
	ldr	q13, [sp, #1568]                ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #1568]                ; 16-byte Folded Spill
	prfm	pldl1keep, [x13, #3264]
	ldr	q0, [x13, #1264]
	ldr	q13, [sp, #1584]                ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #1584]                ; 16-byte Folded Spill
	ldr	q0, [x13, #1248]
	ldr	q13, [sp, #1600]                ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #1600]                ; 16-byte Folded Spill
	ldr	q0, [x13, #1232]
	ldr	q13, [sp, #1616]                ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #1616]                ; 16-byte Folded Spill
	ldr	q0, [x13, #1216]
	ldr	q13, [sp, #1632]                ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #1632]                ; 16-byte Folded Spill
	prfm	pldl1keep, [x13, #3328]
	ldr	q0, [x13, #1328]
	ldr	q13, [sp, #1648]                ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #1648]                ; 16-byte Folded Spill
	ldr	q0, [x13, #1312]
	ldr	q13, [sp, #1664]                ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #1664]                ; 16-byte Folded Spill
	ldr	q0, [x13, #1296]
	ldr	q13, [sp, #1680]                ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #1680]                ; 16-byte Folded Spill
	ldr	q0, [x13, #1280]
	ldr	q13, [sp, #1696]                ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #1696]                ; 16-byte Folded Spill
	prfm	pldl1keep, [x13, #3392]
	ldr	q0, [x13, #1392]
	ldr	q13, [sp, #1712]                ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #1712]                ; 16-byte Folded Spill
	ldr	q0, [x13, #1376]
	ldr	q13, [sp, #1728]                ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #1728]                ; 16-byte Folded Spill
	ldr	q0, [x13, #1360]
	ldr	q13, [sp, #1744]                ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #1744]                ; 16-byte Folded Spill
	ldr	q0, [x13, #1344]
	ldr	q13, [sp, #1760]                ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #1760]                ; 16-byte Folded Spill
	prfm	pldl1keep, [x13, #3456]
	ldr	q0, [x13, #1456]
	ldr	q13, [sp, #1776]                ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #1776]                ; 16-byte Folded Spill
	ldr	q0, [x13, #1440]
	ldr	q13, [sp, #1792]                ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #1792]                ; 16-byte Folded Spill
	ldr	q0, [x13, #1424]
	ldr	q13, [sp, #1808]                ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #1808]                ; 16-byte Folded Spill
	ldr	q0, [x13, #1408]
	ldr	q13, [sp, #1824]                ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #1824]                ; 16-byte Folded Spill
	prfm	pldl1keep, [x13, #3520]
	ldr	q0, [x13, #1520]
	ldr	q13, [sp, #1840]                ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	str	q13, [sp, #1840]                ; 16-byte Folded Spill
	ldr	q0, [x13, #1504]
	ldur	q13, [x29, #-256]               ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	stur	q13, [x29, #-256]               ; 16-byte Folded Spill
	ldr	q0, [x13, #1488]
	ldur	q13, [x29, #-240]               ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	stur	q13, [x29, #-240]               ; 16-byte Folded Spill
	ldr	q0, [x13, #1472]
	ldur	q13, [x29, #-224]               ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	stur	q13, [x29, #-224]               ; 16-byte Folded Spill
	prfm	pldl1keep, [x13, #3584]
	ldr	q0, [x13, #1584]
	ldur	q13, [x29, #-208]               ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	stur	q13, [x29, #-208]               ; 16-byte Folded Spill
	ldr	q0, [x13, #1568]
	ldur	q13, [x29, #-192]               ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	stur	q13, [x29, #-192]               ; 16-byte Folded Spill
	ldr	q0, [x13, #1552]
	ldur	q13, [x29, #-176]               ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	stur	q13, [x29, #-176]               ; 16-byte Folded Spill
	ldr	q0, [x13, #1536]
	ldur	q13, [x29, #-160]               ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	stur	q13, [x29, #-160]               ; 16-byte Folded Spill
	prfm	pldl1keep, [x13, #3648]
	ldr	q0, [x13, #1648]
	ldur	q13, [x29, #-144]               ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	stur	q13, [x29, #-144]               ; 16-byte Folded Spill
	ldr	q0, [x13, #1632]
	ldur	q13, [x29, #-128]               ; 16-byte Folded Reload
	fadd.2d	v13, v13, v0
	stur	q13, [x29, #-128]               ; 16-byte Folded Spill
	ldr	q0, [x13, #1616]
	fadd.2d	v12, v12, v0
	ldr	q0, [x13, #1600]
	fadd.2d	v13, v14, v0
	prfm	pldl1keep, [x13, #3712]
	ldr	q0, [x13, #1712]
	fadd.2d	v10, v10, v0
	ldr	q0, [x13, #1696]
	fadd.2d	v11, v11, v0
	ldr	q0, [x13, #1680]
	fadd.2d	v8, v8, v0
	ldr	q0, [x13, #1664]
	fadd.2d	v9, v9, v0
	prfm	pldl1keep, [x13, #3776]
	ldr	q0, [x13, #1776]
	fadd.2d	v30, v30, v0
	ldr	q0, [x13, #1760]
	fadd.2d	v31, v31, v0
	ldr	q0, [x13, #1744]
	fadd.2d	v28, v28, v0
	ldr	q0, [x13, #1728]
	fadd.2d	v29, v29, v0
	prfm	pldl1keep, [x13, #3840]
	ldr	q0, [x13, #1840]
	fadd.2d	v26, v26, v0
	ldr	q0, [x13, #1824]
	fadd.2d	v27, v27, v0
	ldr	q0, [x13, #1808]
	fadd.2d	v24, v24, v0
	ldr	q0, [x13, #1792]
	fadd.2d	v25, v25, v0
	prfm	pldl1keep, [x13, #3904]
	ldr	q0, [x13, #1904]
	fadd.2d	v22, v22, v0
	ldr	q0, [x13, #1888]
	fadd.2d	v23, v23, v0
	ldr	q0, [x13, #1872]
	fadd.2d	v20, v20, v0
	ldr	q0, [x13, #1856]
	fadd.2d	v21, v21, v0
	prfm	pldl1keep, [x13, #3968]
	ldr	q0, [x13, #1968]
	fadd.2d	v18, v18, v0
	ldr	q0, [x13, #1952]
	fadd.2d	v19, v19, v0
	ldr	q0, [x13, #1936]
	fadd.2d	v16, v16, v0
	ldr	q0, [x13, #1920]
	fadd.2d	v17, v17, v0
	prfm	pldl1keep, [x13, #4032]
	ldr	q0, [x13, #2032]
	fadd.2d	v6, v6, v0
	ldr	q0, [x13, #2016]
	fadd.2d	v7, v7, v0
	ldr	q0, [x13, #2000]
	mov.16b	v14, v12
	mov.16b	v12, v11
	mov.16b	v11, v10
	mov.16b	v10, v9
	mov.16b	v9, v8
	mov.16b	v8, v31
	mov.16b	v31, v30
	mov.16b	v30, v29
	mov.16b	v29, v28
	mov.16b	v28, v27
	mov.16b	v27, v26
	mov.16b	v26, v25
	mov.16b	v25, v24
	mov.16b	v24, v23
	mov.16b	v23, v22
	mov.16b	v22, v21
	mov.16b	v21, v20
	mov.16b	v20, v19
	mov.16b	v19, v18
	mov.16b	v18, v17
	mov.16b	v17, v16
	ldur	q5, [x29, #-112]                ; 16-byte Folded Reload
	fadd.2d	v5, v5, v0
	stur	q5, [x29, #-112]                ; 16-byte Folded Spill
	ldur	q5, [x29, #-96]                 ; 16-byte Folded Reload
	mov.16b	v16, v17
	mov.16b	v17, v18
	mov.16b	v18, v19
	mov.16b	v19, v20
	mov.16b	v20, v21
	mov.16b	v21, v22
	mov.16b	v22, v23
	mov.16b	v23, v24
	mov.16b	v24, v25
	mov.16b	v25, v26
	mov.16b	v26, v27
	mov.16b	v27, v28
	mov.16b	v28, v29
	mov.16b	v29, v30
	mov.16b	v30, v31
	mov.16b	v31, v8
	mov.16b	v8, v9
	mov.16b	v9, v10
	mov.16b	v10, v11
	mov.16b	v11, v12
	mov.16b	v12, v14
	mov.16b	v14, v13
	ldr	q13, [sp, #448]                 ; 16-byte Folded Reload
	ldr	q0, [x13, #1984]
	fadd.2d	v5, v5, v0
	stur	q5, [x29, #-96]                 ; 16-byte Folded Spill
	add	x13, x13, #2048
	add	x12, x12, #256
	cmp	x12, x8
	b.le	LBB0_6
; %bb.7:                                ; %L114.L291_crit_edge
                                        ;   in Loop: Header=BB0_5 Depth=1
	stp	q4, q3, [sp]                    ; 32-byte Folded Spill
	mov.16b	v0, v2
	stp	q1, q15, [sp, #32]              ; 32-byte Folded Spill
	stp	q12, q14, [sp, #64]             ; 32-byte Folded Spill
	stp	q10, q11, [sp, #96]             ; 32-byte Folded Spill
	stp	q8, q9, [sp, #128]              ; 32-byte Folded Spill
	stp	q30, q31, [sp, #160]            ; 32-byte Folded Spill
	stp	q28, q29, [sp, #192]            ; 32-byte Folded Spill
	stp	q26, q27, [sp, #224]            ; 32-byte Folded Spill
	stp	q24, q25, [sp, #256]            ; 32-byte Folded Spill
	stp	q22, q23, [sp, #288]            ; 32-byte Folded Spill
	stp	q20, q21, [sp, #320]            ; 32-byte Folded Spill
	stp	q18, q19, [sp, #352]            ; 32-byte Folded Spill
	stp	q16, q17, [sp, #384]            ; 32-byte Folded Spill
	stp	q6, q7, [sp, #416]              ; 32-byte Folded Spill
	add	x12, x11, #1
	cmp	x11, x9
	mov	x11, x12
	b.ne	LBB0_5
LBB0_8:                                 ; %L301
	fadd.2d	v0, v13, v0
	ldr	q1, [sp, #48]                   ; 16-byte Folded Reload
	ldr	q2, [sp]                        ; 16-byte Folded Reload
	fadd.2d	v9, v1, v2
	ldp	q1, q3, [sp, #464]              ; 32-byte Folded Reload
	ldp	q2, q4, [sp, #16]               ; 32-byte Folded Reload
	fadd.2d	v8, v3, v4
	fadd.2d	v10, v1, v2
	ldr	q1, [sp, #512]                  ; 16-byte Folded Reload
	fadd.2d	v30, v1, v10
	ldr	q1, [sp, #544]                  ; 16-byte Folded Reload
	fadd.2d	v28, v1, v8
	ldr	q1, [sp, #496]                  ; 16-byte Folded Reload
	fadd.2d	v31, v1, v9
	ldr	q1, [sp, #528]                  ; 16-byte Folded Reload
	fadd.2d	v0, v1, v0
	ldr	q1, [sp, #592]                  ; 16-byte Folded Reload
	fadd.2d	v0, v1, v0
	ldr	q1, [sp, #560]                  ; 16-byte Folded Reload
	fadd.2d	v25, v1, v31
	ldr	q1, [sp, #608]                  ; 16-byte Folded Reload
	fadd.2d	v24, v1, v28
	ldr	q1, [sp, #576]                  ; 16-byte Folded Reload
	fadd.2d	v26, v1, v30
	ldr	q1, [sp, #640]                  ; 16-byte Folded Reload
	fadd.2d	v22, v1, v26
	ldr	q1, [sp, #672]                  ; 16-byte Folded Reload
	fadd.2d	v20, v1, v24
	ldr	q1, [sp, #624]                  ; 16-byte Folded Reload
	fadd.2d	v23, v1, v25
	ldr	q1, [sp, #656]                  ; 16-byte Folded Reload
	fadd.2d	v0, v1, v0
	ldr	q1, [sp, #720]                  ; 16-byte Folded Reload
	fadd.2d	v0, v1, v0
	ldr	q1, [sp, #688]                  ; 16-byte Folded Reload
	fadd.2d	v17, v1, v23
	ldr	q1, [sp, #736]                  ; 16-byte Folded Reload
	fadd.2d	v16, v1, v20
	ldr	q1, [sp, #704]                  ; 16-byte Folded Reload
	fadd.2d	v18, v1, v22
	ldr	q1, [sp, #768]                  ; 16-byte Folded Reload
	fadd.2d	v6, v1, v18
	ldr	q1, [sp, #800]                  ; 16-byte Folded Reload
	fadd.2d	v4, v1, v16
	ldr	q1, [sp, #752]                  ; 16-byte Folded Reload
	fadd.2d	v7, v1, v17
	ldr	q1, [sp, #784]                  ; 16-byte Folded Reload
	fadd.2d	v0, v1, v0
	ldp	q1, q2, [sp, #848]              ; 32-byte Folded Reload
	fadd.2d	v0, v1, v0
	ldr	q1, [sp, #816]                  ; 16-byte Folded Reload
	fadd.2d	v1, v1, v7
	fadd.2d	v3, v2, v4
	ldr	q2, [sp, #832]                  ; 16-byte Folded Reload
	fadd.2d	v2, v2, v6
	ldr	q4, [sp, #896]                  ; 16-byte Folded Reload
	fadd.2d	v2, v4, v2
	ldr	q4, [sp, #928]                  ; 16-byte Folded Reload
	fadd.2d	v3, v4, v3
	ldr	q4, [sp, #880]                  ; 16-byte Folded Reload
	fadd.2d	v1, v4, v1
	ldr	q4, [sp, #912]                  ; 16-byte Folded Reload
	fadd.2d	v0, v4, v0
	ldr	q4, [sp, #976]                  ; 16-byte Folded Reload
	fadd.2d	v0, v4, v0
	ldr	q4, [sp, #944]                  ; 16-byte Folded Reload
	fadd.2d	v1, v4, v1
	ldr	q4, [sp, #992]                  ; 16-byte Folded Reload
	fadd.2d	v3, v4, v3
	ldr	q4, [sp, #960]                  ; 16-byte Folded Reload
	fadd.2d	v2, v4, v2
	ldr	q4, [sp, #1024]                 ; 16-byte Folded Reload
	fadd.2d	v2, v4, v2
	ldr	q4, [sp, #1056]                 ; 16-byte Folded Reload
	fadd.2d	v3, v4, v3
	ldr	q4, [sp, #1008]                 ; 16-byte Folded Reload
	fadd.2d	v1, v4, v1
	ldr	q4, [sp, #1040]                 ; 16-byte Folded Reload
	fadd.2d	v0, v4, v0
	ldr	q4, [sp, #1104]                 ; 16-byte Folded Reload
	fadd.2d	v0, v4, v0
	ldr	q4, [sp, #1072]                 ; 16-byte Folded Reload
	fadd.2d	v1, v4, v1
	ldr	q4, [sp, #1120]                 ; 16-byte Folded Reload
	fadd.2d	v3, v4, v3
	ldr	q4, [sp, #1088]                 ; 16-byte Folded Reload
	fadd.2d	v2, v4, v2
	ldr	q4, [sp, #1152]                 ; 16-byte Folded Reload
	fadd.2d	v2, v4, v2
	ldr	q4, [sp, #1184]                 ; 16-byte Folded Reload
	fadd.2d	v3, v4, v3
	ldr	q4, [sp, #1136]                 ; 16-byte Folded Reload
	fadd.2d	v1, v4, v1
	ldr	q4, [sp, #1168]                 ; 16-byte Folded Reload
	fadd.2d	v0, v4, v0
	ldr	q4, [sp, #1232]                 ; 16-byte Folded Reload
	fadd.2d	v0, v4, v0
	ldr	q4, [sp, #1200]                 ; 16-byte Folded Reload
	fadd.2d	v1, v4, v1
	ldr	q4, [sp, #1248]                 ; 16-byte Folded Reload
	fadd.2d	v3, v4, v3
	ldr	q4, [sp, #1216]                 ; 16-byte Folded Reload
	fadd.2d	v2, v4, v2
	ldr	q4, [sp, #1280]                 ; 16-byte Folded Reload
	fadd.2d	v2, v4, v2
	ldr	q4, [sp, #1312]                 ; 16-byte Folded Reload
	fadd.2d	v3, v4, v3
	ldr	q4, [sp, #1264]                 ; 16-byte Folded Reload
	fadd.2d	v1, v4, v1
	ldr	q4, [sp, #1296]                 ; 16-byte Folded Reload
	fadd.2d	v0, v4, v0
	ldr	q4, [sp, #1360]                 ; 16-byte Folded Reload
	fadd.2d	v0, v4, v0
	ldr	q4, [sp, #1328]                 ; 16-byte Folded Reload
	fadd.2d	v1, v4, v1
	ldr	q4, [sp, #1376]                 ; 16-byte Folded Reload
	fadd.2d	v3, v4, v3
	ldr	q4, [sp, #1344]                 ; 16-byte Folded Reload
	fadd.2d	v2, v4, v2
	ldr	q4, [sp, #1408]                 ; 16-byte Folded Reload
	fadd.2d	v2, v4, v2
	ldr	q4, [sp, #1440]                 ; 16-byte Folded Reload
	fadd.2d	v3, v4, v3
	ldr	q4, [sp, #1392]                 ; 16-byte Folded Reload
	fadd.2d	v1, v4, v1
	ldr	q4, [sp, #1424]                 ; 16-byte Folded Reload
	fadd.2d	v0, v4, v0
	ldr	q4, [sp, #1488]                 ; 16-byte Folded Reload
	fadd.2d	v0, v4, v0
	ldr	q4, [sp, #1456]                 ; 16-byte Folded Reload
	fadd.2d	v1, v4, v1
	ldr	q4, [sp, #1504]                 ; 16-byte Folded Reload
	fadd.2d	v3, v4, v3
	ldr	q4, [sp, #1472]                 ; 16-byte Folded Reload
	fadd.2d	v2, v4, v2
	ldr	q4, [sp, #1536]                 ; 16-byte Folded Reload
	fadd.2d	v2, v4, v2
	ldr	q4, [sp, #1568]                 ; 16-byte Folded Reload
	fadd.2d	v3, v4, v3
	ldr	q4, [sp, #1520]                 ; 16-byte Folded Reload
	fadd.2d	v1, v4, v1
	ldr	q4, [sp, #1552]                 ; 16-byte Folded Reload
	fadd.2d	v0, v4, v0
	ldr	q4, [sp, #1616]                 ; 16-byte Folded Reload
	fadd.2d	v0, v4, v0
	ldr	q4, [sp, #1584]                 ; 16-byte Folded Reload
	fadd.2d	v1, v4, v1
	ldr	q4, [sp, #1632]                 ; 16-byte Folded Reload
	fadd.2d	v3, v4, v3
	ldr	q4, [sp, #1600]                 ; 16-byte Folded Reload
	fadd.2d	v2, v4, v2
	ldr	q4, [sp, #1664]                 ; 16-byte Folded Reload
	fadd.2d	v2, v4, v2
	ldr	q4, [sp, #1696]                 ; 16-byte Folded Reload
	fadd.2d	v3, v4, v3
	ldr	q4, [sp, #1648]                 ; 16-byte Folded Reload
	fadd.2d	v1, v4, v1
	ldr	q4, [sp, #1680]                 ; 16-byte Folded Reload
	fadd.2d	v0, v4, v0
	ldr	q4, [sp, #1744]                 ; 16-byte Folded Reload
	fadd.2d	v0, v4, v0
	ldr	q4, [sp, #1712]                 ; 16-byte Folded Reload
	fadd.2d	v1, v4, v1
	ldr	q4, [sp, #1760]                 ; 16-byte Folded Reload
	fadd.2d	v3, v4, v3
	ldr	q4, [sp, #1728]                 ; 16-byte Folded Reload
	fadd.2d	v2, v4, v2
	ldr	q4, [sp, #1792]                 ; 16-byte Folded Reload
	fadd.2d	v2, v4, v2
	ldr	q4, [sp, #1824]                 ; 16-byte Folded Reload
	fadd.2d	v3, v4, v3
	ldr	q4, [sp, #1776]                 ; 16-byte Folded Reload
	fadd.2d	v1, v4, v1
	ldr	q4, [sp, #1808]                 ; 16-byte Folded Reload
	fadd.2d	v0, v4, v0
	ldur	q4, [x29, #-240]                ; 16-byte Folded Reload
	fadd.2d	v0, v4, v0
	ldr	q4, [sp, #1840]                 ; 16-byte Folded Reload
	fadd.2d	v1, v4, v1
	ldur	q4, [x29, #-224]                ; 16-byte Folded Reload
	fadd.2d	v3, v4, v3
	ldur	q4, [x29, #-256]                ; 16-byte Folded Reload
	fadd.2d	v2, v4, v2
	ldur	q4, [x29, #-192]                ; 16-byte Folded Reload
	fadd.2d	v2, v4, v2
	ldur	q4, [x29, #-160]                ; 16-byte Folded Reload
	fadd.2d	v3, v4, v3
	ldur	q4, [x29, #-208]                ; 16-byte Folded Reload
	fadd.2d	v1, v4, v1
	ldur	q4, [x29, #-176]                ; 16-byte Folded Reload
	fadd.2d	v0, v4, v0
	ldr	q4, [sp, #64]                   ; 16-byte Folded Reload
	fadd.2d	v0, v4, v0
	ldur	q4, [x29, #-144]                ; 16-byte Folded Reload
	fadd.2d	v1, v4, v1
	ldr	q4, [sp, #80]                   ; 16-byte Folded Reload
	fadd.2d	v3, v4, v3
	ldur	q4, [x29, #-128]                ; 16-byte Folded Reload
	fadd.2d	v2, v4, v2
	ldr	q4, [sp, #112]                  ; 16-byte Folded Reload
	fadd.2d	v2, v4, v2
	ldr	q4, [sp, #144]                  ; 16-byte Folded Reload
	fadd.2d	v3, v4, v3
	ldr	q4, [sp, #96]                   ; 16-byte Folded Reload
	fadd.2d	v1, v4, v1
	ldr	q4, [sp, #128]                  ; 16-byte Folded Reload
	fadd.2d	v0, v4, v0
	ldr	q4, [sp, #192]                  ; 16-byte Folded Reload
	fadd.2d	v0, v4, v0
	ldr	q4, [sp, #160]                  ; 16-byte Folded Reload
	fadd.2d	v1, v4, v1
	ldr	q4, [sp, #208]                  ; 16-byte Folded Reload
	fadd.2d	v3, v4, v3
	ldr	q4, [sp, #176]                  ; 16-byte Folded Reload
	fadd.2d	v2, v4, v2
	ldr	q4, [sp, #240]                  ; 16-byte Folded Reload
	fadd.2d	v2, v4, v2
	ldr	q4, [sp, #272]                  ; 16-byte Folded Reload
	fadd.2d	v3, v4, v3
	ldr	q4, [sp, #224]                  ; 16-byte Folded Reload
	fadd.2d	v1, v4, v1
	ldr	q4, [sp, #256]                  ; 16-byte Folded Reload
	fadd.2d	v0, v4, v0
	ldr	q4, [sp, #320]                  ; 16-byte Folded Reload
	fadd.2d	v0, v4, v0
	ldr	q4, [sp, #288]                  ; 16-byte Folded Reload
	fadd.2d	v1, v4, v1
	ldr	q4, [sp, #336]                  ; 16-byte Folded Reload
	fadd.2d	v3, v4, v3
	ldr	q4, [sp, #304]                  ; 16-byte Folded Reload
	fadd.2d	v2, v4, v2
	ldr	q4, [sp, #368]                  ; 16-byte Folded Reload
	fadd.2d	v2, v4, v2
	ldr	q4, [sp, #400]                  ; 16-byte Folded Reload
	fadd.2d	v3, v4, v3
	ldr	q4, [sp, #352]                  ; 16-byte Folded Reload
	fadd.2d	v1, v4, v1
	ldr	q4, [sp, #384]                  ; 16-byte Folded Reload
	fadd.2d	v0, v4, v0
	ldur	q4, [x29, #-112]                ; 16-byte Folded Reload
	fadd.2d	v0, v4, v0
	ldr	q4, [sp, #416]                  ; 16-byte Folded Reload
	fadd.2d	v1, v4, v1
	ldur	q4, [x29, #-96]                 ; 16-byte Folded Reload
	fadd.2d	v3, v4, v3
	ldr	q4, [sp, #432]                  ; 16-byte Folded Reload
	fadd.2d	v2, v4, v2
	fadd.2d	v2, v3, v2
	fadd.2d	v0, v0, v1
	fadd.2d	v0, v2, v0
	faddp.2d	d0, v0
	movi	d1, #0000000000000000
	fadd	d0, d0, d1
	add	sp, sp, #2032
	ldp	x29, x30, [sp, #80]             ; 16-byte Folded Reload
	ldp	x28, x27, [sp, #64]             ; 16-byte Folded Reload
	ldp	d9, d8, [sp, #48]               ; 16-byte Folded Reload
	ldp	d11, d10, [sp, #32]             ; 16-byte Folded Reload
	ldp	d13, d12, [sp, #16]             ; 16-byte Folded Reload
	ldp	d15, d14, [sp], #96             ; 16-byte Folded Reload
	ret
                                        ; -- End function
	.section	__DATA,__const
	.p2align	3, 0x0                          ; @"+Core.Float64#7773"
"l_+Core.Float64#7773":
	.quad	"l_+Core.Float64#7773.jit"

.set "l_+Core.Float64#7773.jit", 4741214176
.subsections_via_symbols
