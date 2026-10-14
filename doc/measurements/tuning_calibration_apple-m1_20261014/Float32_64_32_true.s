	.build_version macos, 14, 0
	.section	__TEXT,__text,regular,pure_instructions
	.globl	_julia_load_chains_4652         ; -- Begin function julia_load_chains_4652
	.p2align	2
_julia_load_chains_4652:                ; @julia_load_chains_4652
; Function Signature: load_chains(Type{SIMD.Vec{16, Float32}}, Array{Float32, 1}, Int64, Base.Val{32}, Base.Val{true})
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
	sub	sp, sp, #2048
	str	xzr, [sp]
	cmp	x1, #1
	b.lt	LBB0_3
; %bb.1:                                ; %L49.preheader
	ldr	x8, [x0, #16]
	movi.2d	v0, #0000000000000000
	movi.2d	v3, #0000000000000000
	movi.2d	v2, #0000000000000000
	cmp	x8, #512
	b.ge	LBB0_4
; %bb.2:
	stur	q2, [x29, #-256]                ; 16-byte Folded Spill
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	movi.2d	v6, #0000000000000000
	str	q2, [sp, #1856]                 ; 16-byte Folded Spill
	movi.2d	v1, #0000000000000000
	str	q2, [sp, #1840]                 ; 16-byte Folded Spill
	str	q2, [sp, #1808]                 ; 16-byte Folded Spill
	str	q2, [sp, #1824]                 ; 16-byte Folded Spill
	str	q2, [sp, #1792]                 ; 16-byte Folded Spill
	str	q2, [sp, #1776]                 ; 16-byte Folded Spill
	str	q2, [sp, #1728]                 ; 16-byte Folded Spill
	str	q2, [sp, #1760]                 ; 16-byte Folded Spill
	str	q2, [sp, #1712]                 ; 16-byte Folded Spill
	str	q2, [sp, #1744]                 ; 16-byte Folded Spill
	str	q2, [sp, #1696]                 ; 16-byte Folded Spill
	str	q2, [sp, #1680]                 ; 16-byte Folded Spill
	str	q2, [sp, #1664]                 ; 16-byte Folded Spill
	str	q2, [sp, #1648]                 ; 16-byte Folded Spill
	str	q2, [sp, #1632]                 ; 16-byte Folded Spill
	str	q2, [sp, #1616]                 ; 16-byte Folded Spill
	str	q2, [sp, #1568]                 ; 16-byte Folded Spill
	str	q2, [sp, #1584]                 ; 16-byte Folded Spill
	str	q2, [sp, #1600]                 ; 16-byte Folded Spill
	str	q2, [sp, #1504]                 ; 16-byte Folded Spill
	str	q2, [sp, #1520]                 ; 16-byte Folded Spill
	str	q2, [sp, #1552]                 ; 16-byte Folded Spill
	str	q2, [sp, #1536]                 ; 16-byte Folded Spill
	str	q2, [sp, #1488]                 ; 16-byte Folded Spill
	str	q2, [sp, #1472]                 ; 16-byte Folded Spill
	str	q2, [sp, #1456]                 ; 16-byte Folded Spill
	str	q2, [sp, #1440]                 ; 16-byte Folded Spill
	str	q2, [sp, #1424]                 ; 16-byte Folded Spill
	str	q2, [sp, #1392]                 ; 16-byte Folded Spill
	str	q2, [sp, #1408]                 ; 16-byte Folded Spill
	str	q2, [sp, #1376]                 ; 16-byte Folded Spill
	str	q2, [sp, #1360]                 ; 16-byte Folded Spill
	str	q2, [sp, #1312]                 ; 16-byte Folded Spill
	str	q2, [sp, #1328]                 ; 16-byte Folded Spill
	str	q2, [sp, #1344]                 ; 16-byte Folded Spill
	str	q2, [sp, #1248]                 ; 16-byte Folded Spill
	str	q2, [sp, #1264]                 ; 16-byte Folded Spill
	str	q2, [sp, #1296]                 ; 16-byte Folded Spill
	str	q2, [sp, #1280]                 ; 16-byte Folded Spill
	str	q2, [sp, #1232]                 ; 16-byte Folded Spill
	str	q2, [sp, #1216]                 ; 16-byte Folded Spill
	str	q2, [sp, #1200]                 ; 16-byte Folded Spill
	str	q2, [sp, #1184]                 ; 16-byte Folded Spill
	str	q2, [sp, #1168]                 ; 16-byte Folded Spill
	str	q2, [sp, #1136]                 ; 16-byte Folded Spill
	str	q2, [sp, #1152]                 ; 16-byte Folded Spill
	str	q2, [sp, #1120]                 ; 16-byte Folded Spill
	str	q2, [sp, #1104]                 ; 16-byte Folded Spill
	str	q2, [sp, #1072]                 ; 16-byte Folded Spill
	str	q2, [sp, #1088]                 ; 16-byte Folded Spill
	str	q2, [sp, #1056]                 ; 16-byte Folded Spill
	stp	q2, q2, [sp, #1008]             ; 32-byte Folded Spill
	str	q2, [sp, #1040]                 ; 16-byte Folded Spill
	stp	q2, q2, [sp, #944]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #976]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #912]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #880]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #848]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #816]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #784]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #752]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #720]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #688]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #656]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #624]              ; 32-byte Folded Spill
	str	q2, [sp, #592]                  ; 16-byte Folded Spill
	stur	q2, [x29, #-192]                ; 16-byte Folded Spill
	str	q2, [sp, #576]                  ; 16-byte Folded Spill
	str	q2, [sp, #608]                  ; 16-byte Folded Spill
	stur	q2, [x29, #-208]                ; 16-byte Folded Spill
	stp	q2, q2, [sp, #544]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #512]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #480]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #448]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #384]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #352]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #320]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #288]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #256]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #224]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #192]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #160]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #96]               ; 32-byte Folded Spill
	stp	q2, q2, [sp, #128]              ; 32-byte Folded Spill
	str	q2, [sp, #80]                   ; 16-byte Folded Spill
	stur	q2, [x29, #-224]                ; 16-byte Folded Spill
	str	q2, [sp, #432]                  ; 16-byte Folded Spill
	stur	q2, [x29, #-240]                ; 16-byte Folded Spill
	stp	q2, q2, [sp, #48]               ; 32-byte Folded Spill
	str	q2, [sp, #416]                  ; 16-byte Folded Spill
	stp	q2, q2, [sp, #16]               ; 32-byte Folded Spill
	str	q2, [sp]                        ; 16-byte Folded Spill
	b	LBB0_8
LBB0_3:
	movi.2d	v0, #0000000000000000
	movi.2d	v3, #0000000000000000
	movi.2d	v2, #0000000000000000
	stur	q2, [x29, #-256]                ; 16-byte Folded Spill
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	movi.2d	v6, #0000000000000000
	str	q2, [sp, #1856]                 ; 16-byte Folded Spill
	movi.2d	v1, #0000000000000000
	str	q2, [sp, #1840]                 ; 16-byte Folded Spill
	str	q2, [sp, #1808]                 ; 16-byte Folded Spill
	str	q2, [sp, #1824]                 ; 16-byte Folded Spill
	str	q2, [sp, #1792]                 ; 16-byte Folded Spill
	str	q2, [sp, #1776]                 ; 16-byte Folded Spill
	str	q2, [sp, #1728]                 ; 16-byte Folded Spill
	str	q2, [sp, #1760]                 ; 16-byte Folded Spill
	str	q2, [sp, #1712]                 ; 16-byte Folded Spill
	str	q2, [sp, #1744]                 ; 16-byte Folded Spill
	str	q2, [sp, #1696]                 ; 16-byte Folded Spill
	str	q2, [sp, #1680]                 ; 16-byte Folded Spill
	str	q2, [sp, #1664]                 ; 16-byte Folded Spill
	str	q2, [sp, #1648]                 ; 16-byte Folded Spill
	str	q2, [sp, #1632]                 ; 16-byte Folded Spill
	str	q2, [sp, #1616]                 ; 16-byte Folded Spill
	str	q2, [sp, #1568]                 ; 16-byte Folded Spill
	str	q2, [sp, #1584]                 ; 16-byte Folded Spill
	str	q2, [sp, #1600]                 ; 16-byte Folded Spill
	str	q2, [sp, #1504]                 ; 16-byte Folded Spill
	str	q2, [sp, #1520]                 ; 16-byte Folded Spill
	str	q2, [sp, #1552]                 ; 16-byte Folded Spill
	str	q2, [sp, #1536]                 ; 16-byte Folded Spill
	str	q2, [sp, #1488]                 ; 16-byte Folded Spill
	str	q2, [sp, #1472]                 ; 16-byte Folded Spill
	str	q2, [sp, #1456]                 ; 16-byte Folded Spill
	str	q2, [sp, #1440]                 ; 16-byte Folded Spill
	str	q2, [sp, #1424]                 ; 16-byte Folded Spill
	str	q2, [sp, #1392]                 ; 16-byte Folded Spill
	str	q2, [sp, #1408]                 ; 16-byte Folded Spill
	str	q2, [sp, #1376]                 ; 16-byte Folded Spill
	str	q2, [sp, #1360]                 ; 16-byte Folded Spill
	str	q2, [sp, #1312]                 ; 16-byte Folded Spill
	str	q2, [sp, #1328]                 ; 16-byte Folded Spill
	str	q2, [sp, #1344]                 ; 16-byte Folded Spill
	str	q2, [sp, #1248]                 ; 16-byte Folded Spill
	str	q2, [sp, #1264]                 ; 16-byte Folded Spill
	str	q2, [sp, #1296]                 ; 16-byte Folded Spill
	str	q2, [sp, #1280]                 ; 16-byte Folded Spill
	str	q2, [sp, #1232]                 ; 16-byte Folded Spill
	str	q2, [sp, #1216]                 ; 16-byte Folded Spill
	str	q2, [sp, #1200]                 ; 16-byte Folded Spill
	str	q2, [sp, #1184]                 ; 16-byte Folded Spill
	str	q2, [sp, #1168]                 ; 16-byte Folded Spill
	str	q2, [sp, #1136]                 ; 16-byte Folded Spill
	str	q2, [sp, #1152]                 ; 16-byte Folded Spill
	str	q2, [sp, #1120]                 ; 16-byte Folded Spill
	str	q2, [sp, #1104]                 ; 16-byte Folded Spill
	str	q2, [sp, #1072]                 ; 16-byte Folded Spill
	str	q2, [sp, #1088]                 ; 16-byte Folded Spill
	str	q2, [sp, #1056]                 ; 16-byte Folded Spill
	stp	q2, q2, [sp, #1008]             ; 32-byte Folded Spill
	str	q2, [sp, #1040]                 ; 16-byte Folded Spill
	stp	q2, q2, [sp, #944]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #976]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #912]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #880]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #848]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #816]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #784]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #752]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #720]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #688]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #656]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #624]              ; 32-byte Folded Spill
	str	q2, [sp, #592]                  ; 16-byte Folded Spill
	stur	q2, [x29, #-192]                ; 16-byte Folded Spill
	str	q2, [sp, #576]                  ; 16-byte Folded Spill
	str	q2, [sp, #608]                  ; 16-byte Folded Spill
	stur	q2, [x29, #-208]                ; 16-byte Folded Spill
	stp	q2, q2, [sp, #544]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #512]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #480]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #448]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #384]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #352]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #320]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #288]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #256]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #224]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #192]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #160]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #96]               ; 32-byte Folded Spill
	stp	q2, q2, [sp, #128]              ; 32-byte Folded Spill
	str	q2, [sp, #80]                   ; 16-byte Folded Spill
	stur	q2, [x29, #-224]                ; 16-byte Folded Spill
	str	q2, [sp, #432]                  ; 16-byte Folded Spill
	stur	q2, [x29, #-240]                ; 16-byte Folded Spill
	stp	q2, q2, [sp, #48]               ; 32-byte Folded Spill
	str	q2, [sp, #416]                  ; 16-byte Folded Spill
	stp	q2, q2, [sp, #16]               ; 32-byte Folded Spill
	str	q2, [sp]                        ; 16-byte Folded Spill
	b	LBB0_8
LBB0_4:                                 ; %L49.preheader1
	stur	q2, [x29, #-256]                ; 16-byte Folded Spill
	bic	x9, x1, x1, asr #63
	ldr	x10, [x0]
	mov	w11, #1                         ; =0x1
	movi.2d	v4, #0000000000000000
	movi.2d	v5, #0000000000000000
	movi.2d	v6, #0000000000000000
	str	q2, [sp, #1856]                 ; 16-byte Folded Spill
	movi.2d	v1, #0000000000000000
	str	q2, [sp, #1840]                 ; 16-byte Folded Spill
	str	q2, [sp, #1808]                 ; 16-byte Folded Spill
	str	q2, [sp, #1824]                 ; 16-byte Folded Spill
	str	q2, [sp, #1792]                 ; 16-byte Folded Spill
	str	q2, [sp, #1776]                 ; 16-byte Folded Spill
	str	q2, [sp, #1728]                 ; 16-byte Folded Spill
	str	q2, [sp, #1760]                 ; 16-byte Folded Spill
	str	q2, [sp, #1712]                 ; 16-byte Folded Spill
	str	q2, [sp, #1744]                 ; 16-byte Folded Spill
	str	q2, [sp, #1696]                 ; 16-byte Folded Spill
	str	q2, [sp, #1680]                 ; 16-byte Folded Spill
	str	q2, [sp, #1664]                 ; 16-byte Folded Spill
	str	q2, [sp, #1648]                 ; 16-byte Folded Spill
	str	q2, [sp, #1632]                 ; 16-byte Folded Spill
	str	q2, [sp, #1616]                 ; 16-byte Folded Spill
	str	q2, [sp, #1568]                 ; 16-byte Folded Spill
	str	q2, [sp, #1584]                 ; 16-byte Folded Spill
	str	q2, [sp, #1600]                 ; 16-byte Folded Spill
	str	q2, [sp, #1504]                 ; 16-byte Folded Spill
	str	q2, [sp, #1520]                 ; 16-byte Folded Spill
	str	q2, [sp, #1552]                 ; 16-byte Folded Spill
	str	q2, [sp, #1536]                 ; 16-byte Folded Spill
	str	q2, [sp, #1488]                 ; 16-byte Folded Spill
	str	q2, [sp, #1472]                 ; 16-byte Folded Spill
	str	q2, [sp, #1456]                 ; 16-byte Folded Spill
	str	q2, [sp, #1440]                 ; 16-byte Folded Spill
	str	q2, [sp, #1424]                 ; 16-byte Folded Spill
	str	q2, [sp, #1392]                 ; 16-byte Folded Spill
	str	q2, [sp, #1408]                 ; 16-byte Folded Spill
	str	q2, [sp, #1376]                 ; 16-byte Folded Spill
	str	q2, [sp, #1360]                 ; 16-byte Folded Spill
	str	q2, [sp, #1312]                 ; 16-byte Folded Spill
	str	q2, [sp, #1328]                 ; 16-byte Folded Spill
	str	q2, [sp, #1344]                 ; 16-byte Folded Spill
	str	q2, [sp, #1248]                 ; 16-byte Folded Spill
	str	q2, [sp, #1264]                 ; 16-byte Folded Spill
	str	q2, [sp, #1296]                 ; 16-byte Folded Spill
	str	q2, [sp, #1280]                 ; 16-byte Folded Spill
	str	q2, [sp, #1232]                 ; 16-byte Folded Spill
	str	q2, [sp, #1216]                 ; 16-byte Folded Spill
	str	q2, [sp, #1200]                 ; 16-byte Folded Spill
	str	q2, [sp, #1184]                 ; 16-byte Folded Spill
	str	q2, [sp, #1168]                 ; 16-byte Folded Spill
	str	q2, [sp, #1136]                 ; 16-byte Folded Spill
	str	q2, [sp, #1152]                 ; 16-byte Folded Spill
	str	q2, [sp, #1120]                 ; 16-byte Folded Spill
	str	q2, [sp, #1104]                 ; 16-byte Folded Spill
	str	q2, [sp, #1072]                 ; 16-byte Folded Spill
	str	q2, [sp, #1088]                 ; 16-byte Folded Spill
	str	q2, [sp, #1056]                 ; 16-byte Folded Spill
	stp	q2, q2, [sp, #1008]             ; 32-byte Folded Spill
	str	q2, [sp, #1040]                 ; 16-byte Folded Spill
	stp	q2, q2, [sp, #944]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #976]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #912]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #880]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #848]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #816]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #784]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #752]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #720]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #688]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #656]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #624]              ; 32-byte Folded Spill
	str	q2, [sp, #592]                  ; 16-byte Folded Spill
	stur	q2, [x29, #-192]                ; 16-byte Folded Spill
	str	q2, [sp, #576]                  ; 16-byte Folded Spill
	str	q2, [sp, #608]                  ; 16-byte Folded Spill
	stur	q2, [x29, #-208]                ; 16-byte Folded Spill
	stp	q2, q2, [sp, #544]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #512]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #480]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #448]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #384]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #352]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #320]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #288]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #256]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #224]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #192]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #160]              ; 32-byte Folded Spill
	stp	q2, q2, [sp, #96]               ; 32-byte Folded Spill
	stp	q2, q2, [sp, #128]              ; 32-byte Folded Spill
	str	q2, [sp, #80]                   ; 16-byte Folded Spill
	stur	q2, [x29, #-224]                ; 16-byte Folded Spill
	str	q2, [sp, #432]                  ; 16-byte Folded Spill
	stur	q2, [x29, #-240]                ; 16-byte Folded Spill
	stp	q2, q2, [sp, #48]               ; 32-byte Folded Spill
	str	q2, [sp, #416]                  ; 16-byte Folded Spill
	stp	q2, q2, [sp, #16]               ; 32-byte Folded Spill
	str	q2, [sp]                        ; 16-byte Folded Spill
LBB0_5:                                 ; %L49
                                        ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_6 Depth 2
	stp	q1, q6, [x29, #-176]            ; 32-byte Folded Spill
	stp	q5, q4, [x29, #-144]            ; 32-byte Folded Spill
	stur	q3, [x29, #-112]                ; 16-byte Folded Spill
	mov	w12, #512                       ; =0x200
	mov	x13, x10
	ldp	q29, q17, [x29, #-208]          ; 32-byte Folded Reload
	ldp	q14, q13, [sp, #384]            ; 32-byte Folded Reload
	ldp	q18, q15, [sp, #352]            ; 32-byte Folded Reload
	ldp	q19, q2, [sp, #320]             ; 32-byte Folded Reload
	ldp	q20, q3, [sp, #288]             ; 32-byte Folded Reload
	ldp	q21, q7, [sp, #256]             ; 32-byte Folded Reload
	ldp	q22, q4, [sp, #224]             ; 32-byte Folded Reload
	ldp	q23, q5, [sp, #192]             ; 32-byte Folded Reload
	ldp	q24, q6, [sp, #160]             ; 32-byte Folded Reload
	ldp	q25, q16, [sp, #128]            ; 32-byte Folded Reload
	ldp	q27, q26, [sp, #96]             ; 32-byte Folded Reload
	ldp	q31, q28, [sp, #64]             ; 32-byte Folded Reload
	ldp	q30, q1, [x29, #-240]           ; 32-byte Folded Reload
	ldp	q9, q8, [sp, #32]               ; 32-byte Folded Reload
	ldp	q12, q10, [sp]                  ; 32-byte Folded Reload
LBB0_6:                                 ; %L185
                                        ;   Parent Loop BB0_5 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	stur	q0, [x29, #-96]                 ; 16-byte Folded Spill
	prfm	pldl1keep, [x13, #2048]
	ldr	q0, [x13, #32]
	add.4s	v9, v0, v9
	ldr	q0, [x13, #16]
	add.4s	v11, v0, v10
	ldr	q0, [x13]
	mov.16b	v10, v9
	mov.16b	v9, v8
	mov.16b	v8, v31
	ldr	q31, [sp, #416]                 ; 16-byte Folded Reload
	add.4s	v31, v0, v31
	str	q31, [sp, #416]                 ; 16-byte Folded Spill
	mov.16b	v31, v8
	mov.16b	v8, v9
	mov.16b	v9, v10
	mov.16b	v10, v11
	ldr	q0, [x13, #48]
	add.4s	v12, v0, v12
	prfm	pldl1keep, [x13, #2112]
	ldr	q0, [x13, #112]
	add.4s	v8, v0, v8
	ldr	q0, [x13, #96]
	add.4s	v31, v0, v31
	ldr	q0, [x13, #80]
	add.4s	v30, v0, v30
	stur	q30, [x29, #-240]               ; 16-byte Folded Spill
	ldr	q0, [x13, #64]
	ldr	q30, [sp, #432]                 ; 16-byte Folded Reload
	add.4s	v30, v0, v30
	str	q30, [sp, #432]                 ; 16-byte Folded Spill
	prfm	pldl1keep, [x13, #2176]
	ldr	q0, [x13, #176]
	add.4s	v1, v0, v1
	stur	q1, [x29, #-224]                ; 16-byte Folded Spill
	ldp	q0, q1, [x13, #144]
	add.4s	v28, v1, v28
	add.4s	v25, v0, v25
	ldr	q0, [x13, #128]
	add.4s	v16, v0, v16
	prfm	pldl1keep, [x13, #2240]
	ldp	q0, q1, [x13, #224]
	add.4s	v26, v1, v26
	add.4s	v27, v0, v27
	ldp	q0, q1, [x13, #192]
	add.4s	v23, v1, v23
	add.4s	v6, v0, v6
	prfm	pldl1keep, [x13, #2304]
	ldp	q0, q1, [x13, #288]
	add.4s	v24, v1, v24
	add.4s	v5, v0, v5
	ldp	q0, q1, [x13, #256]
	add.4s	v22, v1, v22
	add.4s	v21, v0, v21
	prfm	pldl1keep, [x13, #2368]
	ldp	q0, q1, [x13, #352]
	add.4s	v4, v1, v4
	add.4s	v7, v0, v7
	ldp	q0, q1, [x13, #320]
	add.4s	v20, v1, v20
	add.4s	v19, v0, v19
	prfm	pldl1keep, [x13, #2432]
	ldp	q0, q1, [x13, #416]
	add.4s	v3, v1, v3
	add.4s	v2, v0, v2
	ldp	q0, q1, [x13, #384]
	add.4s	v18, v1, v18
	add.4s	v14, v0, v14
	prfm	pldl1keep, [x13, #2496]
	ldp	q0, q1, [x13, #480]
	add.4s	v15, v1, v15
	add.4s	v13, v0, v13
	ldr	q0, [x13, #464]
	ldr	q1, [sp, #448]                  ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #448]                  ; 16-byte Folded Spill
	ldr	q0, [x13, #448]
	ldr	q1, [sp, #480]                  ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #480]                  ; 16-byte Folded Spill
	prfm	pldl1keep, [x13, #2560]
	ldr	q0, [x13, #560]
	ldr	q1, [sp, #464]                  ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #464]                  ; 16-byte Folded Spill
	ldr	q0, [x13, #544]
	ldr	q1, [sp, #496]                  ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #496]                  ; 16-byte Folded Spill
	ldr	q0, [x13, #528]
	ldr	q1, [sp, #512]                  ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #512]                  ; 16-byte Folded Spill
	ldr	q0, [x13, #512]
	ldr	q1, [sp, #528]                  ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #528]                  ; 16-byte Folded Spill
	prfm	pldl1keep, [x13, #2624]
	ldr	q0, [x13, #624]
	ldr	q1, [sp, #544]                  ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #544]                  ; 16-byte Folded Spill
	ldr	q0, [x13, #608]
	mov.16b	v1, v28
	mov.16b	v28, v27
	mov.16b	v27, v26
	mov.16b	v26, v25
	mov.16b	v25, v16
	mov.16b	v16, v24
	mov.16b	v24, v6
	mov.16b	v6, v23
	mov.16b	v23, v5
	mov.16b	v5, v22
	mov.16b	v22, v4
	mov.16b	v4, v21
	mov.16b	v21, v7
	mov.16b	v7, v20
	mov.16b	v20, v3
	mov.16b	v3, v19
	mov.16b	v19, v2
	mov.16b	v2, v18
	mov.16b	v18, v15
	ldr	q30, [sp, #560]                 ; 16-byte Folded Reload
	add.4s	v30, v0, v30
	str	q30, [sp, #560]                 ; 16-byte Folded Spill
	ldur	q30, [x29, #-240]               ; 16-byte Folded Reload
	mov.16b	v15, v18
	mov.16b	v18, v2
	ldr	q0, [x13, #592]
	add.4s	v29, v0, v29
	stur	q29, [x29, #-208]               ; 16-byte Folded Spill
	ldr	q0, [x13, #576]
	ldr	q29, [sp, #608]                 ; 16-byte Folded Reload
	add.4s	v29, v0, v29
	str	q29, [sp, #608]                 ; 16-byte Folded Spill
	prfm	pldl1keep, [x13, #2688]
	ldr	q0, [x13, #688]
	ldr	q29, [sp, #576]                 ; 16-byte Folded Reload
	add.4s	v29, v0, v29
	str	q29, [sp, #576]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #672]
	add.4s	v17, v0, v17
	stur	q17, [x29, #-192]               ; 16-byte Folded Spill
	ldr	q0, [x13, #656]
	ldr	q17, [sp, #592]                 ; 16-byte Folded Reload
	add.4s	v17, v0, v17
	str	q17, [sp, #592]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #640]
	ldr	q2, [sp, #656]                  ; 16-byte Folded Reload
	add.4s	v2, v0, v2
	str	q2, [sp, #656]                  ; 16-byte Folded Spill
	prfm	pldl1keep, [x13, #2752]
	ldr	q0, [x13, #752]
	ldr	q2, [sp, #624]                  ; 16-byte Folded Reload
	add.4s	v2, v0, v2
	str	q2, [sp, #624]                  ; 16-byte Folded Spill
	ldr	q0, [x13, #736]
	ldr	q2, [sp, #640]                  ; 16-byte Folded Reload
	add.4s	v2, v0, v2
	str	q2, [sp, #640]                  ; 16-byte Folded Spill
	ldr	q0, [x13, #720]
	ldr	q2, [sp, #672]                  ; 16-byte Folded Reload
	add.4s	v2, v0, v2
	str	q2, [sp, #672]                  ; 16-byte Folded Spill
	ldr	q0, [x13, #704]
	ldr	q2, [sp, #704]                  ; 16-byte Folded Reload
	add.4s	v2, v0, v2
	str	q2, [sp, #704]                  ; 16-byte Folded Spill
	prfm	pldl1keep, [x13, #2816]
	ldr	q0, [x13, #816]
	ldr	q2, [sp, #688]                  ; 16-byte Folded Reload
	add.4s	v2, v0, v2
	str	q2, [sp, #688]                  ; 16-byte Folded Spill
	ldr	q0, [x13, #800]
	ldr	q2, [sp, #720]                  ; 16-byte Folded Reload
	add.4s	v2, v0, v2
	str	q2, [sp, #720]                  ; 16-byte Folded Spill
	mov.16b	v2, v19
	mov.16b	v19, v3
	mov.16b	v3, v20
	mov.16b	v20, v7
	mov.16b	v7, v21
	mov.16b	v21, v4
	mov.16b	v4, v22
	mov.16b	v22, v5
	mov.16b	v5, v23
	mov.16b	v23, v6
	mov.16b	v6, v24
	mov.16b	v24, v16
	mov.16b	v16, v25
	mov.16b	v25, v26
	mov.16b	v26, v27
	mov.16b	v27, v28
	mov.16b	v28, v1
	ldr	q0, [x13, #784]
	ldr	q17, [sp, #736]                 ; 16-byte Folded Reload
	add.4s	v29, v0, v17
	ldr	q0, [x13, #768]
	ldr	q17, [sp, #768]                 ; 16-byte Folded Reload
	add.4s	v17, v0, v17
	str	q17, [sp, #768]                 ; 16-byte Folded Spill
	prfm	pldl1keep, [x13, #2880]
	ldr	q0, [x13, #880]
	ldr	q17, [sp, #752]                 ; 16-byte Folded Reload
	add.4s	v17, v0, v17
	stp	q29, q17, [sp, #736]            ; 32-byte Folded Spill
	ldr	q0, [x13, #864]
	ldr	q17, [sp, #784]                 ; 16-byte Folded Reload
	add.4s	v29, v0, v17
	ldr	q0, [x13, #848]
	ldr	q17, [sp, #800]                 ; 16-byte Folded Reload
	add.4s	v17, v0, v17
	stp	q29, q17, [sp, #784]            ; 32-byte Folded Spill
	ldr	q0, [x13, #832]
	ldr	q17, [sp, #832]                 ; 16-byte Folded Reload
	add.4s	v29, v0, v17
	prfm	pldl1keep, [x13, #2944]
	ldr	q0, [x13, #944]
	ldr	q17, [sp, #816]                 ; 16-byte Folded Reload
	add.4s	v17, v0, v17
	stp	q17, q29, [sp, #816]            ; 32-byte Folded Spill
	ldr	q0, [x13, #928]
	ldr	q17, [sp, #848]                 ; 16-byte Folded Reload
	add.4s	v29, v0, v17
	ldr	q0, [x13, #912]
	ldr	q17, [sp, #864]                 ; 16-byte Folded Reload
	add.4s	v17, v0, v17
	stp	q29, q17, [sp, #848]            ; 32-byte Folded Spill
	ldr	q0, [x13, #896]
	ldr	q17, [sp, #880]                 ; 16-byte Folded Reload
	add.4s	v29, v0, v17
	prfm	pldl1keep, [x13, #3008]
	ldr	q0, [x13, #1008]
	ldr	q17, [sp, #896]                 ; 16-byte Folded Reload
	add.4s	v17, v0, v17
	stp	q29, q17, [sp, #880]            ; 32-byte Folded Spill
	ldr	q0, [x13, #992]
	ldp	q29, q1, [sp, #912]             ; 32-byte Folded Reload
	add.4s	v29, v0, v29
	ldr	q0, [x13, #976]
	add.4s	v1, v0, v1
	stp	q29, q1, [sp, #912]             ; 32-byte Folded Spill
	ldr	q0, [x13, #960]
	ldr	q1, [sp, #976]                  ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #976]                  ; 16-byte Folded Spill
	prfm	pldl1keep, [x13, #3072]
	ldr	q0, [x13, #1072]
	ldr	q1, [sp, #944]                  ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #944]                  ; 16-byte Folded Spill
	ldr	q0, [x13, #1056]
	ldr	q1, [sp, #992]                  ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #992]                  ; 16-byte Folded Spill
	ldr	q0, [x13, #1040]
	ldr	q1, [sp, #960]                  ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #960]                  ; 16-byte Folded Spill
	ldr	q0, [x13, #1024]
	ldr	q1, [sp, #1040]                 ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #1040]                 ; 16-byte Folded Spill
	prfm	pldl1keep, [x13, #3136]
	ldr	q0, [x13, #1136]
	ldr	q1, [sp, #1008]                 ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #1008]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #1120]
	ldr	q1, [sp, #1024]                 ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #1024]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #1104]
	ldr	q1, [sp, #1056]                 ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #1056]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #1088]
	ldr	q1, [sp, #1088]                 ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #1088]                 ; 16-byte Folded Spill
	prfm	pldl1keep, [x13, #3200]
	ldr	q0, [x13, #1200]
	ldr	q1, [sp, #1072]                 ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #1072]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #1184]
	ldr	q1, [sp, #1104]                 ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #1104]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #1168]
	ldr	q1, [sp, #1120]                 ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #1120]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #1152]
	ldr	q1, [sp, #1152]                 ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #1152]                 ; 16-byte Folded Spill
	prfm	pldl1keep, [x13, #3264]
	ldr	q0, [x13, #1264]
	ldr	q1, [sp, #1136]                 ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #1136]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #1248]
	ldr	q1, [sp, #1168]                 ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #1168]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #1232]
	ldr	q1, [sp, #1184]                 ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #1184]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #1216]
	ldr	q1, [sp, #1200]                 ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #1200]                 ; 16-byte Folded Spill
	prfm	pldl1keep, [x13, #3328]
	ldr	q0, [x13, #1328]
	ldr	q1, [sp, #1216]                 ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #1216]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #1312]
	ldr	q29, [sp, #1232]                ; 16-byte Folded Reload
	add.4s	v29, v0, v29
	str	q29, [sp, #1232]                ; 16-byte Folded Spill
	ldur	q29, [x29, #-208]               ; 16-byte Folded Reload
	ldr	q0, [x13, #1296]
	ldr	q1, [sp, #1280]                 ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #1280]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #1280]
	ldr	q1, [sp, #1296]                 ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #1296]                 ; 16-byte Folded Spill
	prfm	pldl1keep, [x13, #3392]
	ldr	q0, [x13, #1392]
	ldr	q1, [sp, #1264]                 ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #1264]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #1376]
	ldr	q1, [sp, #1248]                 ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #1248]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #1360]
	ldr	q1, [sp, #1344]                 ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #1344]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #1344]
	ldr	q1, [sp, #1328]                 ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #1328]                 ; 16-byte Folded Spill
	prfm	pldl1keep, [x13, #3456]
	ldr	q0, [x13, #1456]
	ldr	q1, [sp, #1312]                 ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #1312]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #1440]
	ldr	q1, [sp, #1360]                 ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #1360]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #1424]
	ldr	q1, [sp, #1376]                 ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #1376]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #1408]
	ldr	q1, [sp, #1408]                 ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #1408]                 ; 16-byte Folded Spill
	prfm	pldl1keep, [x13, #3520]
	ldr	q0, [x13, #1520]
	ldr	q1, [sp, #1392]                 ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #1392]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #1504]
	ldr	q1, [sp, #1424]                 ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #1424]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #1488]
	ldr	q17, [sp, #1440]                ; 16-byte Folded Reload
	add.4s	v17, v0, v17
	str	q17, [sp, #1440]                ; 16-byte Folded Spill
	ldr	q0, [x13, #1472]
	ldr	q1, [sp, #1456]                 ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #1456]                 ; 16-byte Folded Spill
	prfm	pldl1keep, [x13, #3584]
	ldr	q0, [x13, #1584]
	ldr	q1, [sp, #1472]                 ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #1472]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #1568]
	ldr	q1, [sp, #1488]                 ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #1488]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #1552]
	ldr	q1, [sp, #1536]                 ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #1536]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #1536]
	ldr	q1, [sp, #1552]                 ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #1552]                 ; 16-byte Folded Spill
	prfm	pldl1keep, [x13, #3648]
	ldr	q0, [x13, #1648]
	ldr	q1, [sp, #1520]                 ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #1520]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #1632]
	ldr	q1, [sp, #1504]                 ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #1504]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #1616]
	ldr	q1, [sp, #1600]                 ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #1600]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #1600]
	ldr	q1, [sp, #1584]                 ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #1584]                 ; 16-byte Folded Spill
	prfm	pldl1keep, [x13, #3712]
	ldr	q0, [x13, #1712]
	ldr	q1, [sp, #1568]                 ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #1568]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #1696]
	ldr	q1, [sp, #1616]                 ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #1616]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #1680]
	ldr	q1, [sp, #1632]                 ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #1632]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #1664]
	ldr	q1, [sp, #1648]                 ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #1648]                 ; 16-byte Folded Spill
	prfm	pldl1keep, [x13, #3776]
	ldr	q0, [x13, #1776]
	ldr	q1, [sp, #1664]                 ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #1664]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #1760]
	ldr	q1, [sp, #1680]                 ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #1680]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #1744]
	ldr	q1, [sp, #1696]                 ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #1696]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #1728]
	ldr	q1, [sp, #1744]                 ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #1744]                 ; 16-byte Folded Spill
	prfm	pldl1keep, [x13, #3840]
	ldr	q0, [x13, #1840]
	ldr	q1, [sp, #1712]                 ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #1712]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #1824]
	ldr	q1, [sp, #1760]                 ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #1760]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #1808]
	ldr	q1, [sp, #1728]                 ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #1728]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #1792]
	ldr	q1, [sp, #1776]                 ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #1776]                 ; 16-byte Folded Spill
	prfm	pldl1keep, [x13, #3904]
	ldr	q0, [x13, #1904]
	ldr	q1, [sp, #1792]                 ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #1792]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #1888]
	ldr	q1, [sp, #1824]                 ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #1824]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #1872]
	ldr	q1, [sp, #1808]                 ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #1808]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #1856]
	ldr	q1, [sp, #1840]                 ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #1840]                 ; 16-byte Folded Spill
	prfm	pldl1keep, [x13, #3968]
	ldr	q0, [x13, #1968]
	ldur	q1, [x29, #-176]                ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	stur	q1, [x29, #-176]                ; 16-byte Folded Spill
	ldr	q0, [x13, #1952]
	ldr	q1, [sp, #1856]                 ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	str	q1, [sp, #1856]                 ; 16-byte Folded Spill
	ldr	q0, [x13, #1936]
	ldur	q1, [x29, #-160]                ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	stur	q1, [x29, #-160]                ; 16-byte Folded Spill
	ldr	q0, [x13, #1920]
	ldur	q1, [x29, #-144]                ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	stur	q1, [x29, #-144]                ; 16-byte Folded Spill
	prfm	pldl1keep, [x13, #4032]
	ldr	q0, [x13, #2032]
	ldp	q1, q17, [x29, #-128]           ; 32-byte Folded Reload
	add.4s	v1, v0, v1
	stur	q1, [x29, #-128]                ; 16-byte Folded Spill
	ldr	q0, [x13, #2016]
	ldur	q1, [x29, #-256]                ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	stur	q1, [x29, #-256]                ; 16-byte Folded Spill
	ldr	q0, [x13, #2000]
	add.4s	v17, v0, v17
	stur	q17, [x29, #-112]               ; 16-byte Folded Spill
	ldur	q17, [x29, #-192]               ; 16-byte Folded Reload
	ldr	q0, [x13, #1984]
	ldur	q1, [x29, #-96]                 ; 16-byte Folded Reload
	add.4s	v1, v0, v1
	stur	q1, [x29, #-96]                 ; 16-byte Folded Spill
	ldur	q1, [x29, #-224]                ; 16-byte Folded Reload
	ldur	q0, [x29, #-96]                 ; 16-byte Folded Reload
	add	x13, x13, #2048
	add	x12, x12, #512
	cmp	x12, x8
	b.le	LBB0_6
; %bb.7:                                ; %L114.L291_crit_edge
                                        ;   in Loop: Header=BB0_5 Depth=1
	stp	q12, q10, [sp]                  ; 32-byte Folded Spill
	stp	q9, q8, [sp, #32]               ; 32-byte Folded Spill
	stp	q31, q28, [sp, #64]             ; 32-byte Folded Spill
	stp	q27, q26, [sp, #96]             ; 32-byte Folded Spill
	stp	q25, q16, [sp, #128]            ; 32-byte Folded Spill
	stp	q24, q6, [sp, #160]             ; 32-byte Folded Spill
	stp	q23, q5, [sp, #192]             ; 32-byte Folded Spill
	stp	q22, q4, [sp, #224]             ; 32-byte Folded Spill
	stp	q21, q7, [sp, #256]             ; 32-byte Folded Spill
	stp	q20, q3, [sp, #288]             ; 32-byte Folded Spill
	stp	q19, q2, [sp, #320]             ; 32-byte Folded Spill
	stp	q18, q15, [sp, #352]            ; 32-byte Folded Spill
	stp	q14, q13, [sp, #384]            ; 32-byte Folded Spill
	ldp	q1, q6, [x29, #-176]            ; 32-byte Folded Reload
	ldp	q5, q4, [x29, #-144]            ; 32-byte Folded Reload
	ldur	q3, [x29, #-112]                ; 16-byte Folded Reload
	add	x12, x11, #1
	cmp	x11, x9
	mov	x11, x12
	b.ne	LBB0_5
LBB0_8:                                 ; %L301
	add.4s	v2, v6, v3
	add.4s	v6, v1, v4
	add.4s	v4, v5, v0
	ldur	q0, [x29, #-256]                ; 16-byte Folded Reload
	ldr	q1, [sp, #1856]                 ; 16-byte Folded Reload
	add.4s	v3, v1, v0
	ldr	q0, [sp, #1808]                 ; 16-byte Folded Reload
	ldr	q1, [sp, #1728]                 ; 16-byte Folded Reload
	add.4s	v0, v0, v1
	add.4s	v2, v2, v0
	ldr	q0, [sp, #1792]                 ; 16-byte Folded Reload
	ldr	q1, [sp, #1712]                 ; 16-byte Folded Reload
	add.4s	v0, v0, v1
	add.4s	v5, v6, v0
	ldr	q0, [sp, #1840]                 ; 16-byte Folded Reload
	ldr	q1, [sp, #1776]                 ; 16-byte Folded Reload
	add.4s	v0, v0, v1
	add.4s	v4, v4, v0
	ldr	q0, [sp, #1824]                 ; 16-byte Folded Reload
	ldr	q1, [sp, #1760]                 ; 16-byte Folded Reload
	add.4s	v0, v0, v1
	add.4s	v3, v3, v0
	ldr	q0, [sp, #1696]                 ; 16-byte Folded Reload
	ldr	q1, [sp, #1632]                 ; 16-byte Folded Reload
	add.4s	v7, v0, v1
	ldr	q0, [sp, #1664]                 ; 16-byte Folded Reload
	ldr	q1, [sp, #1568]                 ; 16-byte Folded Reload
	add.4s	v6, v0, v1
	ldr	q0, [sp, #1744]                 ; 16-byte Folded Reload
	ldr	q1, [sp, #1648]                 ; 16-byte Folded Reload
	add.4s	v16, v0, v1
	ldr	q0, [sp, #1680]                 ; 16-byte Folded Reload
	ldr	q1, [sp, #1616]                 ; 16-byte Folded Reload
	add.4s	v0, v0, v1
	ldr	q1, [sp, #1504]                 ; 16-byte Folded Reload
	add.4s	v0, v0, v1
	add.4s	v3, v3, v0
	ldr	q0, [sp, #1584]                 ; 16-byte Folded Reload
	add.4s	v0, v16, v0
	add.4s	v4, v4, v0
	ldr	q0, [sp, #1520]                 ; 16-byte Folded Reload
	add.4s	v0, v6, v0
	add.4s	v6, v5, v0
	ldr	q0, [sp, #1600]                 ; 16-byte Folded Reload
	add.4s	v0, v7, v0
	add.4s	v7, v2, v0
	ldr	q0, [sp, #1488]                 ; 16-byte Folded Reload
	ldr	q1, [sp, #1424]                 ; 16-byte Folded Reload
	add.4s	v2, v0, v1
	ldr	q0, [sp, #1552]                 ; 16-byte Folded Reload
	ldr	q1, [sp, #1456]                 ; 16-byte Folded Reload
	add.4s	v5, v0, v1
	ldr	q0, [sp, #1472]                 ; 16-byte Folded Reload
	ldr	q1, [sp, #1392]                 ; 16-byte Folded Reload
	add.4s	v17, v0, v1
	ldr	q0, [sp, #1536]                 ; 16-byte Folded Reload
	ldr	q1, [sp, #1440]                 ; 16-byte Folded Reload
	add.4s	v0, v0, v1
	ldr	q1, [sp, #1376]                 ; 16-byte Folded Reload
	add.4s	v16, v0, v1
	ldr	q0, [sp, #1312]                 ; 16-byte Folded Reload
	add.4s	v17, v17, v0
	ldr	q0, [sp, #1408]                 ; 16-byte Folded Reload
	add.4s	v5, v5, v0
	ldr	q0, [sp, #1360]                 ; 16-byte Folded Reload
	add.4s	v0, v2, v0
	ldr	q1, [sp, #1248]                 ; 16-byte Folded Reload
	add.4s	v0, v0, v1
	add.4s	v2, v3, v0
	ldr	q0, [sp, #1328]                 ; 16-byte Folded Reload
	add.4s	v0, v5, v0
	add.4s	v5, v4, v0
	ldr	q0, [sp, #1264]                 ; 16-byte Folded Reload
	add.4s	v0, v17, v0
	add.4s	v4, v6, v0
	ldr	q0, [sp, #1344]                 ; 16-byte Folded Reload
	add.4s	v0, v16, v0
	add.4s	v3, v7, v0
	ldr	q0, [sp, #1232]                 ; 16-byte Folded Reload
	ldr	q1, [sp, #1168]                 ; 16-byte Folded Reload
	add.4s	v6, v0, v1
	ldr	q0, [sp, #1296]                 ; 16-byte Folded Reload
	ldr	q1, [sp, #1200]                 ; 16-byte Folded Reload
	add.4s	v16, v0, v1
	ldr	q0, [sp, #1216]                 ; 16-byte Folded Reload
	ldr	q1, [sp, #1136]                 ; 16-byte Folded Reload
	add.4s	v17, v0, v1
	ldr	q0, [sp, #1280]                 ; 16-byte Folded Reload
	ldr	q1, [sp, #1184]                 ; 16-byte Folded Reload
	add.4s	v0, v0, v1
	ldr	q1, [sp, #1120]                 ; 16-byte Folded Reload
	add.4s	v7, v0, v1
	ldr	q0, [sp, #1072]                 ; 16-byte Folded Reload
	add.4s	v17, v17, v0
	ldr	q0, [sp, #1152]                 ; 16-byte Folded Reload
	add.4s	v16, v16, v0
	ldr	q0, [sp, #1104]                 ; 16-byte Folded Reload
	add.4s	v0, v6, v0
	ldr	q1, [sp, #1024]                 ; 16-byte Folded Reload
	add.4s	v6, v0, v1
	ldr	q0, [sp, #1088]                 ; 16-byte Folded Reload
	add.4s	v16, v16, v0
	ldr	q0, [sp, #1008]                 ; 16-byte Folded Reload
	add.4s	v17, v17, v0
	ldr	q0, [sp, #1056]                 ; 16-byte Folded Reload
	add.4s	v0, v7, v0
	ldr	q1, [sp, #960]                  ; 16-byte Folded Reload
	add.4s	v0, v0, v1
	add.4s	v3, v3, v0
	ldr	q0, [sp, #944]                  ; 16-byte Folded Reload
	add.4s	v0, v17, v0
	add.4s	v4, v4, v0
	ldr	q0, [sp, #1040]                 ; 16-byte Folded Reload
	add.4s	v0, v16, v0
	add.4s	v7, v5, v0
	ldr	q0, [sp, #992]                  ; 16-byte Folded Reload
	add.4s	v0, v6, v0
	add.4s	v2, v2, v0
	ldr	q0, [sp, #928]                  ; 16-byte Folded Reload
	ldr	q1, [sp, #864]                  ; 16-byte Folded Reload
	add.4s	v5, v0, v1
	ldr	q0, [sp, #896]                  ; 16-byte Folded Reload
	ldr	q1, [sp, #816]                  ; 16-byte Folded Reload
	add.4s	v16, v0, v1
	ldr	q0, [sp, #976]                  ; 16-byte Folded Reload
	ldr	q1, [sp, #880]                  ; 16-byte Folded Reload
	add.4s	v17, v0, v1
	ldr	q0, [sp, #912]                  ; 16-byte Folded Reload
	ldr	q1, [sp, #848]                  ; 16-byte Folded Reload
	add.4s	v0, v0, v1
	ldr	q1, [sp, #784]                  ; 16-byte Folded Reload
	add.4s	v6, v0, v1
	ldr	q0, [sp, #832]                  ; 16-byte Folded Reload
	add.4s	v17, v17, v0
	ldp	q1, q0, [sp, #736]              ; 32-byte Folded Reload
	add.4s	v16, v16, v0
	ldr	q0, [sp, #800]                  ; 16-byte Folded Reload
	add.4s	v0, v5, v0
	add.4s	v5, v0, v1
	ldr	q0, [sp, #688]                  ; 16-byte Folded Reload
	add.4s	v18, v16, v0
	ldr	q0, [sp, #768]                  ; 16-byte Folded Reload
	add.4s	v17, v17, v0
	ldr	q0, [sp, #720]                  ; 16-byte Folded Reload
	add.4s	v0, v6, v0
	ldr	q1, [sp, #640]                  ; 16-byte Folded Reload
	add.4s	v16, v0, v1
	ldr	q0, [sp, #704]                  ; 16-byte Folded Reload
	add.4s	v17, v17, v0
	ldr	q0, [sp, #624]                  ; 16-byte Folded Reload
	add.4s	v6, v18, v0
	ldr	q0, [sp, #672]                  ; 16-byte Folded Reload
	add.4s	v0, v5, v0
	ldr	q1, [sp, #592]                  ; 16-byte Folded Reload
	add.4s	v0, v0, v1
	add.4s	v5, v3, v0
	ldr	q0, [sp, #576]                  ; 16-byte Folded Reload
	add.4s	v0, v6, v0
	add.4s	v6, v4, v0
	ldr	q0, [sp, #656]                  ; 16-byte Folded Reload
	add.4s	v0, v17, v0
	add.4s	v7, v7, v0
	ldur	q0, [x29, #-192]                ; 16-byte Folded Reload
	add.4s	v0, v16, v0
	add.4s	v16, v2, v0
	ldur	q0, [x29, #-208]                ; 16-byte Folded Reload
	ldr	q1, [sp, #512]                  ; 16-byte Folded Reload
	add.4s	v3, v0, v1
	ldr	q0, [sp, #544]                  ; 16-byte Folded Reload
	ldr	q1, [sp, #464]                  ; 16-byte Folded Reload
	add.4s	v4, v0, v1
	ldr	q0, [sp, #608]                  ; 16-byte Folded Reload
	ldr	q1, [sp, #528]                  ; 16-byte Folded Reload
	add.4s	v2, v0, v1
	ldr	q0, [sp, #560]                  ; 16-byte Folded Reload
	ldr	q1, [sp, #496]                  ; 16-byte Folded Reload
	add.4s	v0, v0, v1
	ldr	q1, [sp, #400]                  ; 16-byte Folded Reload
	add.4s	v0, v0, v1
	ldr	q1, [sp, #480]                  ; 16-byte Folded Reload
	add.4s	v2, v2, v1
	ldr	q1, [sp, #368]                  ; 16-byte Folded Reload
	add.4s	v4, v4, v1
	ldr	q1, [sp, #448]                  ; 16-byte Folded Reload
	add.4s	v1, v3, v1
	ldr	q3, [sp, #352]                  ; 16-byte Folded Reload
	add.4s	v1, v1, v3
	ldr	q3, [sp, #304]                  ; 16-byte Folded Reload
	add.4s	v4, v4, v3
	ldr	q3, [sp, #384]                  ; 16-byte Folded Reload
	add.4s	v2, v2, v3
	ldr	q3, [sp, #336]                  ; 16-byte Folded Reload
	add.4s	v0, v0, v3
	ldr	q3, [sp, #272]                  ; 16-byte Folded Reload
	add.4s	v0, v0, v3
	ldr	q3, [sp, #320]                  ; 16-byte Folded Reload
	add.4s	v2, v2, v3
	ldr	q3, [sp, #240]                  ; 16-byte Folded Reload
	add.4s	v3, v4, v3
	ldr	q4, [sp, #288]                  ; 16-byte Folded Reload
	add.4s	v1, v1, v4
	ldr	q4, [sp, #224]                  ; 16-byte Folded Reload
	add.4s	v1, v1, v4
	ldr	q4, [sp, #160]                  ; 16-byte Folded Reload
	add.4s	v3, v3, v4
	ldr	q4, [sp, #256]                  ; 16-byte Folded Reload
	add.4s	v2, v2, v4
	ldr	q4, [sp, #208]                  ; 16-byte Folded Reload
	add.4s	v0, v0, v4
	ldr	q4, [sp, #96]                   ; 16-byte Folded Reload
	add.4s	v0, v0, v4
	add.4s	v0, v16, v0
	ldr	q4, [sp, #176]                  ; 16-byte Folded Reload
	add.4s	v2, v2, v4
	add.4s	v2, v7, v2
	ldr	q4, [sp, #112]                  ; 16-byte Folded Reload
	add.4s	v3, v3, v4
	add.4s	v3, v6, v3
	ldr	q4, [sp, #192]                  ; 16-byte Folded Reload
	add.4s	v1, v1, v4
	add.4s	v1, v5, v1
	ldp	q5, q4, [sp, #64]               ; 32-byte Folded Reload
	add.4s	v4, v4, v5
	ldr	q5, [sp, #144]                  ; 16-byte Folded Reload
	ldr	q6, [sp, #432]                  ; 16-byte Folded Reload
	add.4s	v5, v5, v6
	ldp	q16, q6, [x29, #-240]           ; 32-byte Folded Reload
	ldr	q7, [sp, #48]                   ; 16-byte Folded Reload
	add.4s	v6, v6, v7
	ldr	q7, [sp, #128]                  ; 16-byte Folded Reload
	add.4s	v7, v7, v16
	ldr	q16, [sp, #16]                  ; 16-byte Folded Reload
	add.4s	v7, v7, v16
	add.4s	v1, v1, v7
	ldr	q7, [sp]                        ; 16-byte Folded Reload
	add.4s	v6, v6, v7
	add.4s	v3, v3, v6
	ldr	q6, [sp, #416]                  ; 16-byte Folded Reload
	add.4s	v5, v5, v6
	add.4s	v2, v2, v5
	ldr	q5, [sp, #32]                   ; 16-byte Folded Reload
	add.4s	v4, v4, v5
	add.4s	v0, v0, v4
	add.4s	v0, v2, v0
	add.4s	v1, v1, v3
	add.4s	v0, v0, v1
	addv.4s	s0, v0
	fmov	w0, s0
	add	sp, sp, #2048
	ldp	x29, x30, [sp, #80]             ; 16-byte Folded Reload
	ldp	x28, x27, [sp, #64]             ; 16-byte Folded Reload
	ldp	d9, d8, [sp, #48]               ; 16-byte Folded Reload
	ldp	d11, d10, [sp, #32]             ; 16-byte Folded Reload
	ldp	d13, d12, [sp, #16]             ; 16-byte Folded Reload
	ldp	d15, d14, [sp], #96             ; 16-byte Folded Reload
	ret
                                        ; -- End function
.subsections_via_symbols
